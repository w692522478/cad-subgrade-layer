;;; ============================================================
;;; LJFC.LSP —— 路基分层插件（AutoCAD / 中望 / 浩辰 通用）
;;; 操作步骤与 qtools「路基分层」一致：
;;;   拾取区顶线 → 设分层参数 → 绘制分层线 → 自动标注 → 提取分层数据
;;; 命令：LJFC
;;; 依赖：同目录 ljfc.dcl
;;; ============================================================

(vl-load-com)

;;; ---------- 全局配置（对话框回填） ----------
(setq *ljfc-cfg*
  (list
    (cons 'thick   0.3)
    (cons 'station "K0+000")
    (cons 'prefix  "第")
    (cons 'suffix  "层")
    (cons 'auto-center 1)
    (cons 'center-x 0.0)
    (cons 'pos-left 1)
    (cons 'pos-mid  1)
    (cons 'pos-right 1)
    (cons 'pos-node 0)
    (cons 'do-draw  1)
    (cons 'do-annotate 1)
    (cons 'do-export 1)
    (cons 'out-path "")
    (cons 'layer-line "LJFC-LINE")
    (cons 'layer-text "LJFC-TEXT")
  )
)

(defun ljfc-cfg (key) (cdr (assoc key *ljfc-cfg*)))
(defun ljfc-cfg-set (key val)
  (setq *ljfc-cfg* (subst (cons key val) (assoc key *ljfc-cfg*) *ljfc-cfg*))
)

;;; ---------- 数值/字符串工具 ----------
(defun ljfc-abs (x) (if (< x 0) (- x) x))

(defun ljfc-num (str / v)
  ;; 字符串转实数，失败返回 nil
  (if (and str (/= str ""))
    (progn
      (setq v (distof str 2))
      (if v v nil)
    )
    nil
  )
)

(defun ljfc-fmt (x n / f)
  ;; 保留 n 位小数的字符串
  (setq f (strcat "%." (itoa n) "f"))
  (rtos x 2 n)
)

(defun ljfc-trim (s)
  (vl-string-trim " \t\r\n" s)
)

;;; ---------- 多段线顶点提取 ----------
;;; 用 ActiveX Coordinates 读取，兼容 LWPOLYLINE(2D) 与 POLYLINE(3D)
(defun ljfc-get-vertices (ename / obj typ coords flat verts i step)
  (setq typ (cdr (assoc 0 (entget ename))))
  (if (not (member typ '("LWPOLYLINE" "POLYLINE")))
    (setq verts nil)
    (progn
      (setq obj (vlax-ename->vla-object ename)
            flat (vlax-safearray->list
                   (vlax-variant-value (vlax-get-property obj 'Coordinates)))
            step (if (= typ "LWPOLYLINE") 2 3)
            verts nil
            i 0
      )
      (while (< (+ i step) (length flat))
        (setq verts (cons
          (list (nth i flat) (nth (1+ i) flat)) verts))
        (setq i (+ i step))
      )
      (setq verts (reverse verts))
    )
  )
  verts
)

;;; ---------- 水平线求交（等价 Python horizontal_intersections） ----------
(defun ljfc-horizontal-intersections (verts y / xs n i a b x1 y1 x2 y2 lo hi tparam eps)
  (setq xs nil n (length verts) eps 1e-9 i 0)
  (while (< i (1- n))
    (setq a (nth i verts)
          b (nth (1+ i) verts)
          x1 (car a) y1 (cadr a)
          x2 (car b) y2 (cadr b)
    )
    (if (<= (ljfc-abs (- y2 y1)) eps)
      ;; 水平段
      (if (<= (ljfc-abs (- y y1)) eps)
        (setq xs (cons x1 xs) xs (cons x2 xs))
      )
      ;; 一般段：y 落在 [lo-eps, hi+eps] 内即求交（含端点，兼容地面线高程）
      (progn
        (setq lo (if (< y1 y2) y1 y2)
              hi (if (< y1 y2) y2 y1)
        )
        (if (and (>= y (- lo eps)) (<= y (+ hi eps)))
          (progn
            (setq tparam (/ (- y y1) (- y2 y1)))
            (setq xs (cons (+ x1 (* tparam (- x2 x1))) xs))
          )
        )
      )
    )
    (setq i (1+ i))
  )
  ;; 去重排序
  (ljfc-dedup-sort xs eps)
)

(defun ljfc-dedup-sort (xs eps / sorted out x)
  (setq sorted (vl-sort xs '<) out nil)
  (foreach x sorted
    (if (or (null out) (> (ljfc-abs (- x (car out))) eps))
      (setq out (cons x out))
    )
  )
  (reverse out)
)

;;; ---------- 分层高程带（等价 Python layer_thicknesses） ----------
(defun ljfc-layer-bands (y-top y-bot t / bands y bottom eps)
  (setq bands nil y y-top eps 1e-9)
  (while (> y (+ y-bot eps))
    (setq bottom (- y t))
    (if (< bottom y-bot) (setq bottom y-bot))
    (setq bands (cons (list y bottom) bands))
    (setq y bottom)
    (if (<= bottom (+ y-bot eps)) (setq y y-bot))
  )
  ;; bands 自下往上累积，反转成自上往下
  (reverse bands)
)

;;; ---------- 核心：计算分层数据 ----------
;;; 返回层表：每层为 (顶层高 底层高 层厚 顶宽 底宽 面积 底左X 底右X)
(defun ljfc-compute-layers (verts thick y-top y-bot center-x / bands band
                             etop ebot top-xs bot-xs xl-top xr-top xl-bot xr-bot
                             w-top w-bot area result)
  (setq bands (ljfc-layer-bands y-top y-bot thick)
        result nil
  )
  (foreach band bands
    (setq etop (car band) ebot (cadr band))
    (setq top-xs (ljfc-horizontal-intersections verts etop)
          bot-xs (ljfc-horizontal-intersections verts ebot)
    )
    (if (>= (length bot-xs) 2)
      (progn
        (setq xl-top (car top-xs)   xr-top (last top-xs)
              xl-bot (car bot-xs)   xr-bot (last bot-xs)
              w-top  (- xr-top xl-top)
              w-bot  (- xr-bot xl-bot)
              area   (* (/ (+ w-top w-bot) 2.0) (- etop ebot))
        )
        (setq result (cons
          (list etop ebot (- etop ebot) w-top w-bot area xl-bot xr-bot xl-top xr-top)
          result))
      )
    )
  )
  (reverse result)
)

;;; ---------- 图层工具 ----------
(defun ljfc-ensure-layer (lay col / lt)
  (if (null (tblsearch "LAYER" lay))
    (progn
      (setq lt (entmakex
        (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord")
              '(100 . "AcDbLayerTableRecord") (cons 2 lay)
              '(70 . 0) (cons 62 col) '(6 . "CONTINUOUS"))
      ))
    )
  )
  lay
)

;;; ---------- 绘制分层线 ----------
(defun ljfc-draw-lines (layers lay)
  (foreach lyr layers
    (entmakex
      (list
        '(0 . "LINE")
        (cons 8 lay)
        (list 10 (nth 6 lyr) (nth 1 lyr) 0.0)
        (list 11 (nth 7 lyr) (nth 1 lyr) 0.0)
      )
    )
  )
)

;;; ---------- 标注（每层在指定位置写文字） ----------
(defun ljfc-add-text (str x y h lay)
  (entmakex
    (list
      '(0 . "TEXT")
      (cons 8 lay)
      (cons 10 (list x y 0.0))
      (cons 40 h)
      (cons 1 str)
      (cons 7 "Standard")
      (cons 50 0.0)
    )
  )
)

(defun ljfc-annotate (layers lay t-station prefix suffix center-x / idx lyr
                      etop ebot area xl xr tx str)
  (setq idx 1)
  (foreach lyr layers
    (setq etop (nth 0 lyr) ebot (nth 1 lyr) area (nth 5 lyr)
          xl (nth 6 lyr) xr (nth 7 lyr)
          tx (/ (+ xl xr) 2.0)
          str (strcat t-station " " prefix (itoa idx) suffix
                      " h=" (ljfc-fmt (- etop ebot) 2)
                      " H=" (ljfc-fmt ebot 2)
                      " A=" (ljfc-fmt area 2))
    )
    (ljfc-add-text str tx (+ ebot 0.1) 0.25 lay)
    (setq idx (1+ idx))
  )
)

;;; ---------- 提取点数据（等价 Python compute_layers.points） ----------
(defun ljfc-extract-points (lyr verts center-x pos-flags / ebot xl xr pts v)
  (setq ebot (nth 1 lyr) xl (nth 6 lyr) xr (nth 7 lyr) pts nil)
  (if (= (car pos-flags) 1)
    (setq pts (cons (list "左" xl xl ebot) pts))
  )
  (if (= (cadr pos-flags) 1)
    (setq pts (cons (list "中" center-x center-x ebot) pts))
  )
  (if (= (caddr pos-flags) 1)
    (setq pts (cons (list "右" xr xr ebot) pts))
  )
  ;; 节点（区顶线顶点落在底高程上的）
  (if (= (cadddr pos-flags) 1)
    (progn
      (setq v verts)
      (foreach p v
        (if (<= (ljfc-abs (- (cadr p) ebot)) 1e-9)
          (setq pts (cons (list "节点" (car p) (car p) ebot) pts))
        )
      )
    )
  )
  (reverse pts)
)

;;; ---------- CSV 导出 ----------
(defun ljfc-export-csv (layers verts center-x / path station prefix suffix
                        pos-flags fp idx lyr pts p row)
  (setq path (ljfc-cfg 'out-path)
        station (ljfc-cfg 'station)
        prefix (ljfc-cfg 'prefix)
        suffix (ljfc-cfg 'suffix)
        pos-flags (list (ljfc-cfg 'pos-left) (ljfc-cfg 'pos-mid)
                        (ljfc-cfg 'pos-right) (ljfc-cfg 'pos-node))
        idx 1
  )
  (if (or (null path) (= path ""))
    (setq path (strcat (getvar "DWGPREFIX") "ljfc_data.csv"))
  )
  (setq fp (open path "w"))
  (if fp
    (progn
      (write-line "桩号,填筑层名称,层厚,偏距,高程,层面积,X坐标,Y坐标,提取位置" fp)
      (foreach lyr layers
        (setq pts (ljfc-extract-points lyr verts center-x pos-flags))
        (foreach p pts
          (setq row
            (strcat
              station ","
              prefix (itoa idx) suffix ","
              (ljfc-fmt (nth 2 lyr) 4) ","
              (ljfc-fmt (- (cadr p) center-x) 4) ","
              (ljfc-fmt (cadddr p) 4) ","
              (ljfc-fmt (nth 5 lyr) 4) ","
              (ljfc-fmt (caddr p) 4) ","
              (ljfc-fmt (cadddr p) 4) ","
              (car p)
            )
          )
          (write-line row fp)
        )
        (setq idx (1+ idx))
      )
      (close fp)
      (princ (strcat "\n  数据已导出: " path))
    )
    (princ (strcat "\n  [警告] 无法写入文件: " path))
  )
)

;;; ---------- 对话框 ----------
(defun ljfc-set-tile (key val)
  (if (set_tile key val) t)
)

(defun ljfc-load-cfg-to-dlg (/ dcl)
  (ljfc-set-tile "t_layer" (rtos (ljfc-cfg 'thick) 2 4))
  (ljfc-set-tile "t_station" (ljfc-cfg 'station))
  (ljfc-set-tile "t_prefix" (ljfc-cfg 'prefix))
  (ljfc-set-tile "t_suffix" (ljfc-cfg 'suffix))
  (set_tile "cb_auto_center" (itoa (ljfc-cfg 'auto-center)))
  (ljfc-set-tile "t_center_x" (rtos (ljfc-cfg 'center-x) 2 4))
  (set_tile "cb_left"  (itoa (ljfc-cfg 'pos-left)))
  (set_tile "cb_mid"   (itoa (ljfc-cfg 'pos-mid)))
  (set_tile "cb_right" (itoa (ljfc-cfg 'pos-right)))
  (set_tile "cb_node"  (itoa (ljfc-cfg 'pos-node)))
  (set_tile "cb_draw"  (itoa (ljfc-cfg 'do-draw)))
  (set_tile "cb_annotate" (itoa (ljfc-cfg 'do-annotate)))
  (set_tile "cb_export" (itoa (ljfc-cfg 'do-export)))
  (ljfc-set-tile "t_path" (ljfc-cfg 'out-path))
  (ljfc-set-tile "t_layer_line" (ljfc-cfg 'layer-line))
  (ljfc-set-tile "t_layer_text" (ljfc-cfg 'layer-text))
)

(defun ljfc-read-dlg (/ th st pre suf ac cx pl pm pr pn dr an ex ly lt)
  (setq th (ljfc-num (get_tile "t_layer"))
        st (ljfc-trim (get_tile "t_station"))
        pre (ljfc-trim (get_tile "t_prefix"))
        suf (ljfc-trim (get_tile "t_suffix"))
        ac (atoi (get_tile "cb_auto_center"))
        cx (ljfc-num (get_tile "t_center_x"))
        pl (atoi (get_tile "cb_left"))
        pm (atoi (get_tile "cb_mid"))
        pr (atoi (get_tile "cb_right"))
        pn (atoi (get_tile "cb_node"))
        dr (atoi (get_tile "cb_draw"))
        an (atoi (get_tile "cb_annotate"))
        ex (atoi (get_tile "cb_export"))
        ly (ljfc-trim (get_tile "t_layer_line"))
        lt (ljfc-trim (get_tile "t_layer_text"))
  )
  (if (null th) (setq th (ljfc-cfg 'thick)))
  (if (null cx) (setq cx (ljfc-cfg 'center-x)))
  (if (= st "") (setq st (ljfc-cfg 'station)))
  (if (= pre "") (setq pre (ljfc-cfg 'prefix)))
  (if (= suf "") (setq suf (ljfc-cfg 'suffix)))
  (if (= ly "") (setq ly (ljfc-cfg 'layer-line)))
  (if (= lt "") (setq lt (ljfc-cfg 'layer-text)))

  (ljfc-cfg-set 'thick th)
  (ljfc-cfg-set 'station st)
  (ljfc-cfg-set 'prefix pre)
  (ljfc-cfg-set 'suffix suf)
  (ljfc-cfg-set 'auto-center ac)
  (ljfc-cfg-set 'center-x cx)
  (ljfc-cfg-set 'pos-left pl)
  (ljfc-cfg-set 'pos-mid pm)
  (ljfc-cfg-set 'pos-right pr)
  (ljfc-cfg-set 'pos-node pn)
  (ljfc-cfg-set 'do-draw dr)
  (ljfc-cfg-set 'do-annotate an)
  (ljfc-cfg-set 'do-export ex)
  (ljfc-cfg-set 'layer-line ly)
  (ljfc-cfg-set 'layer-text lt)
)

(defun ljfc-show-help (/ dcl)
  (setq dcl (load_dialog "ljfc.dcl"))
  (if (> dcl 0)
    (progn
      (new_dialog "ljfc_help" dcl)
      (action_tile "accept" "(done_dialog 1)")
      (start_dialog)
      (unload_dialog dcl)
    )
    (princ "\n  [错误] 找不到 ljfc.dcl")
  )
)

(defun ljfc-dialog (/ dcl dlgret rc)
  (setq dcl (load_dialog "ljfc.dcl"))
  (if (< dcl 0)
    (progn (princ "\n  [错误] 找不到 ljfc.dcl，请确认与 ljfc.lsp 在同一目录") nil)
    (progn
      (if (not (new_dialog "ljfc_main" dcl))
        (progn (unload_dialog dcl) (princ "\n  [错误] 对话框定义失败") nil)
        (progn
          (ljfc-load-cfg-to-dlg)
          (action_tile "btn_help" "(ljfc-show-help)")
          (action_tile "btn_browse" "(ljfc-pick-path)")
          (action_tile "accept" "(ljfc-read-dlg) (done_dialog 1)")
          (action_tile "cancel" "(done_dialog 0)")
          (setq dlgret (start_dialog))
          (unload_dialog dcl)
          (= dlgret 1)
        )
      )
    )
  )
)

(defun ljfc-pick-path (/ p)
  (if (setq p (getfiled "选择数据输出文件" (ljfc-cfg 'out-path) "csv" 1))
    (progn
      (ljfc-cfg-set 'out-path p)
      (set_tile "t_path" p)
    )
  )
)

;;; ---------- 主命令 ----------
(defun C:LJFC (/ ename verts y-top y-bot ys center-x layers thick
                ly-line ly-text pos-flags center-x-val total-area)
  (princ "\n=== 路基分层 LJFC ===")
  (if (not (ljfc-dialog))
    (princ "\n  已取消。")
    (progn
      ;; 拾取区顶线
      (setq ename (car (entsel "\n请拾取区顶线（填方区顶面多段线）: ")))
      (if (null ename)
        (princ "\n  未选择对象，已退出。")
        (progn
          (setq verts (ljfc-get-vertices ename))
          (if (or (null verts) (< (length verts) 2))
            (princ "\n  [错误] 所选对象不是多段线或顶点不足。")
            (progn
              (setq ys (mapcar 'cadr verts)
                    y-top (apply 'max ys)
                    y-bot (apply 'min ys)
                    thick (ljfc-cfg 'thick)
                    ly-line (ljfc-cfg 'layer-line)
                    ly-text (ljfc-cfg 'layer-text)
              )
              ;; 中桩 X
              (if (= (ljfc-cfg 'auto-center) 1)
                (progn
                  (setq center-x-val
                    (/ (+ (apply 'min
                              (mapcar 'car
                                (vl-remove-if-not
                                  '(lambda (p) (<= (ljfc-abs (- (cadr p) y-top)) 1e-9))
                                  verts)))
                          (apply 'max
                              (mapcar 'car
                                (vl-remove-if-not
                                  '(lambda (p) (<= (ljfc-abs (- (cadr p) y-top)) 1e-9))
                                  verts))))
                       2.0)
                  )
                )
                (setq center-x-val (ljfc-cfg 'center-x))
              )
              (setq center-x center-x-val)

              ;; 计算
              (setq layers (ljfc-compute-layers verts thick y-top y-bot center-x))
              (setq total-area (apply '+ (mapcar '(lambda (L) (nth 5 L)) layers)))

              ;; 绘制
              (if (= (ljfc-cfg 'do-draw) 1)
                (progn (ljfc-ensure-layer ly-line 1) (ljfc-draw-lines layers ly-line))
              )
              ;; 标注
              (if (= (ljfc-cfg 'do-annotate) 1)
                (progn
                  (ljfc-ensure-layer ly-text 2)
                  (ljfc-annotate layers ly-text (ljfc-cfg 'station)
                                 (ljfc-cfg 'prefix) (ljfc-cfg 'suffix) center-x)
                )
              )
              ;; 导出
              (if (= (ljfc-cfg 'do-export) 1)
                (ljfc-export-csv layers verts center-x)
              )

              (princ (strcat "\n  完成：共 " (itoa (length layers))
                             " 层，总面积 " (ljfc-fmt total-area 2) " m2"))
            )
          )
        )
      )
    )
  )
  (princ)
)

(princ "\n路基分层插件已加载。命令：LJFC")
(princ)
