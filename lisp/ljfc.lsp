;;; ============================================================
;;; LJFC.LSP —— 路基分层插件 V7.2（QTOOLS 操作复刻版）
;;; 命令：LJFC 或 DM
;;; 操作流程与 QTools.路基分层 V7.2 一致：
;;;   批量识别断面 → 区域扣除 → 分区层厚设置 → 绘制分层线 → 自动标注 → 导出成果表
;;; 依赖：同目录 ljfc.dcl
;;; ============================================================

(vl-load-com)

;;; ---------- 全局配置 ----------
(setq *ljfc-cfg*
  (list
    (cons 'mode         1)
    (cons 'z96          "0.2+0.2+0.2+0.2")
    (cons 'z95          "")
    (cons 'z94          "0.25+0.25+0.25")
    (cons 'z93          "0.3")
    (cons 'c96          1)
    (cons 'c95          6)
    (cons 'c94          2)
    (cons 'c93          3)
    (cons 'align        1)
    (cons 'text-color   4)
    (cons 'scale-x      1000.0)
    (cons 'scale-y      1000.0)
    (cons 'dec-off      3)
    (cons 'dec-elev     3)
    (cons 'start-layer  1)
    (cons 'sta-start    0.0)
    (cons 'dec-coord    3)
    (cons 'dec-area     3)
    (cons 'do-range     0)
    (cons 'do-coord     0)
    (cons 'do-area      0)
    (cons 'append       0)
    (cons 'midang       1)
    (cons 'nozero       1)
    (cons 'station      "K0+000")
    (cons 'step         20.0)
    (cons 'outdir       "")
    (cons 'layer-line   "LJFC-LINE")
    (cons 'layer-text   "LJFC-TEXT")
    (cons 'text-h       0.3)
    (cons 'do-draw      1)
    (cons 'do-annotate  1)
    (cons 'do-export    1)
    ;; V7.2 新增
    (cons 'batch        1)     ; 批量多断面图
    (cons 'multi-mode   0)     ; 同断面多区域：0=各区域独立分层
    (cons 'deduct       1)     ; 扣除挡墙等闭合区域
    (cons 'deduct-layer "挡墙块")
    (cons 'top-layer    "")    ; ①设计顶面多段线图层
    (cons 'ground-layer "")    ; ②原地面线图层
    (cons 'elev-layer   "")    ; ③设计顶标高文字图层
    (cons 'sta-layer    "")    ; ④里程桩号文字图层
    (cons 'mid-layer    "")    ; ⑤道路中线图层（偏距基准，中桩X）
    (cons 'sta-radius   15.0)  ; 文字识别半径
    (cons 'random       0)     ; 区间随机厚度
    (cons 'rand-min     0.25)
    (cons 'rand-max     0.3)
    (cons 'lno-mode     0)     ; 93区层号：0=自动 1=指定顶层 2=指定底层
    (cons 'top-no       20)
    (cons 'bot-no       1)
    (cons 'modify93     0)
    (cons 'first-top    nil)   ; 首层顶高程
    (cons 'first-bot    nil)   ; 首层底高程
    (cons 'first-no     1)
  )
)

;;; 文字对正表：(水平72, 垂直73)
;;; 0左上 1中上 2右上 3左中 4中心 5右中 6左下 7中下 8右下
(setq *ljfc-align* '((0 3) (1 3) (2 3) (0 2) (1 2) (2 2) (0 1) (1 1) (2 1)))
(setq *ljfc-align-label*
  '("1.左上" "2.中上" "3.右上" "4.左中" "5.中心"
    "6.右中" "7.左下" "8.中下" "9.右下"))

(defun ljfc-cfg (key) (cdr (assoc key *ljfc-cfg*)))
(defun ljfc-cfg-set (key val)
  (setq *ljfc-cfg* (subst (cons key val) (assoc key *ljfc-cfg*) *ljfc-cfg*))
)

;;; ---------- 数值/字符串工具 ----------
(defun ljfc-abs (x) (if (< x 0) (- x) x))

(defun ljfc-num (str / v)
  (if (and str (/= str ""))
    (progn
      (setq v (distof str 2))
      (if v v nil)
    )
    nil
  )
)

(defun ljfc-int (str dflt / v)
  (if (and str (/= str ""))
    (progn (setq v (atoi str)) (if (/= v 0) v (if (= (substr str 1 1) "0") 0 dflt)))
    dflt
  )
)

(defun ljfc-trim (s) (vl-string-trim " \t\r\n" s))

;;; ---------- 健壮的 DXF 坐标读取 ----------
;;; AutoCAD 实体组码有两种编码方式，历史上都出现过：
;;;   A) 标量式：group 10 = X（数）, group 20 = Y（数）, group 11 = X2, group 21 = Y2
;;;      —— 典型于 LINE、TEXT 的常规 entget
;;;   B) 点样式：group 10 = (X Y Z)（list）, group 11 = (X2 Y2 Z2)（list）
;;;      —— 部分版本/OBJECTARX 写入的 LINE、POINT、INSERT
;;; 若把 B 的 (X Y Z) 当数字参与 (- a b)，会触发 "参数类型错误: numberp"。
;;; 以下函数统一返回 2D 点 (x y)，屏蔽两种编码差异。
(defun ljfc-pt10 (ed / g10 g20)
  (setq g10 (cdr (assoc 10 ed)) g20 (cdr (assoc 20 ed)))
  (cond
    ((and g10 (listp g10)) (list (car g10) (cadr g10)))       ; 点样式 (x y z)
    ((and g10 (numberp g10))
      (list g10 (if (numberp g20) g20 0.0)))                  ; 标量式 10=X 20=Y
    (T nil)
  )
)

(defun ljfc-pt11 (ed / g11 g21)
  (setq g11 (cdr (assoc 11 ed)) g21 (cdr (assoc 21 ed)))
  (cond
    ((and g11 (listp g11)) (list (car g11) (cadr g11)))       ; 点样式 (x2 y2 z2)
    ((and g11 (numberp g11))
      (list g11 (if (numberp g21) g21 0.0)))                  ; 标量式 11=X2 21=Y2
    (T nil)
  )
)

;;; 小数格式化：pad=1 补零，pad=0 去尾零
(defun ljfc-fmt (x n pad / s lastch)
  (setq s (rtos x 2 n))
  (if (= pad 0)
    (progn
      (while (and (> (strlen s) 0) (= (substr s (strlen s) 1) "0"))
        (setq s (substr s 1 (1- (strlen s))))
      )
      (if (> (strlen s) 0)
        (if (= (substr s (strlen s) 1) ".")
          (setq s (substr s 1 (1- (strlen s))))
        )
      )
      (if (or (= s "") (= s "-")) (setq s "0"))
    )
  )
  s
)

;;; 图面→实际换算因子：1000 表示图面 mm 制，1 单位 = 1 米
(defun ljfc-scale-factor (ratio)
  (if (and ratio (> ratio 1e-9)) (/ ratio 1000.0) 1.0)
)

;;; 解析层厚组合串，支持乘数写法：
;;;   "0.2+0.3+0.25"  -> (0.2 0.3 0.25)
;;;   "0.3*2+0.2"     -> (0.3 0.3 0.2)
;;;   "0.2*3+0.15*2"  -> (0.2 0.2 0.2 0.15 0.15)
(defun ljfc-parse-thicks (s / out segs seg star v n k)
  (setq out nil)
  (foreach seg (ljfc-split s "+")
    (setq seg (ljfc-trim seg))
    (if (/= seg "")
      (progn
        (setq star (vl-string-search "*" seg))
        (if star
          (progn
            (setq v (atof (substr seg 1 star))
                  n (atoi (substr seg (+ star 2)))
            )
            (if (and (> v 1e-9) (> n 0) (< n 1000))
              (progn
                (setq k 0)
                (while (< k n)
                  (setq out (cons v out))
                  (setq k (1+ k))
                )
              )
              ;; 乘数非法时按普通数值处理
              (if (> v 1e-9) (setq out (cons v out)))
            )
          )
          (progn
            (setq v (atof seg))
            (if (> v 1e-9) (setq out (cons v out)))
          )
        )
      )
    )
  )
  (reverse out)
)

;;; 字符串按分隔符拆分为列表
(defun ljfc-split (s sep / out cur i ch)
  (setq out nil cur "" i 1)
  (while (<= i (strlen s))
    (setq ch (substr s i 1))
    (if (= ch sep)
      (progn (setq out (cons cur out)) (setq cur ""))
      (setq cur (strcat cur ch))
    )
    (setq i (1+ i))
  )
  (setq out (cons cur out))
  (reverse out)
)

;;; ---------- 多段线顶点提取（ActiveX，兼容 LWPOLYLINE/POLYLINE） ----------
(defun ljfc-get-vertices (ename / obj typ coords flat verts i step)
  (setq typ (cdr (assoc 0 (entget ename))))
  (if (not (member typ '("LWPOLYLINE" "POLYLINE")))
    (setq verts nil)
    (progn
      (setq obj (vlax-ename->vla-object ename)
            flat (vlax-safearray->list
                   (vlax-variant-value (vlax-get-property obj 'Coordinates)))
            step (if (= typ "LWPOLYLINE") 2 3)
            verts nil i 0
      )
      (while (< (+ i step) (length flat))
        (setq verts (cons (list (nth i flat) (nth (1+ i) flat)) verts))
        (setq i (+ i step))
      )
      (setq verts (reverse verts))
    )
  )
  verts
)

;;; ---------- 水平线求交（已验证算法） ----------
(defun ljfc-horizontal-intersections (verts y / xs n i a b x1 y1 x2 y2 lo hi tparam eps)
  (setq xs nil n (length verts) eps 1e-9 i 0)
  (while (< i (1- n))
    (setq a (nth i verts) b (nth (1+ i) verts)
          x1 (car a) y1 (cadr a) x2 (car b) y2 (cadr b)
    )
    (if (<= (ljfc-abs (- y2 y1)) eps)
      (if (<= (ljfc-abs (- y y1)) eps)
        (setq xs (cons x1 xs) xs (cons x2 xs))
      )
      (progn
        (setq lo (if (< y1 y2) y1 y2) hi (if (< y1 y2) y2 y1))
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

;;; ---------- 分区层带构建：自上而下 96→95→94→93 ----------
;;; 每条带：(顶高程 底高程 层厚 区号 颜色号)
(defun ljfc-build-bands (y-top y-bot / bands y t96 t95 t94 t93 c96 c95 c94 c93
                         l96 l95 l94 seq thick d z)
  (setq y y-top bands nil
        t96 (ljfc-cfg 'z96) t95 (ljfc-cfg 'z95)
        t94 (ljfc-cfg 'z94) t93 (ljfc-cfg 'z93)
        c96 (ljfc-cfg 'c96) c95 (ljfc-cfg 'c95)
        c94 (ljfc-cfg 'c94) c93 (ljfc-cfg 'c93)
        l96 (ljfc-parse-thicks t96)
        l95 (ljfc-parse-thicks t95)
        l94 (ljfc-parse-thicks t94)
  )
  ;; 96 区
  (if l96
    (progn
      (setq seq l96)
      (while (and seq (> (- y y-bot) 1e-9))
        (setq thick (car seq))
        (if (> thick (- y y-bot)) (setq thick (- y y-bot)))
        (setq bands (cons (list y (- y thick) thick 96 c96) bands))
        (setq y (- y thick) seq (cdr seq))
      )
    )
  )
  ;; 95 区
  (if l95
    (progn
      (setq seq l95)
      (while (and seq (> (- y y-bot) 1e-9))
        (setq thick (car seq))
        (if (> thick (- y y-bot)) (setq thick (- y y-bot)))
        (setq bands (cons (list y (- y thick) thick 95 c95) bands))
        (setq y (- y thick) seq (cdr seq))
      )
    )
  )
  ;; 94 区
  (if l94
    (progn
      (setq seq l94)
      (while (and seq (> (- y y-bot) 1e-9))
        (setq thick (car seq))
        (if (> thick (- y y-bot)) (setq thick (- y y-bot)))
        (setq bands (cons (list y (- y thick) thick 94 c94) bands))
        (setq y (- y thick) seq (cdr seq))
      )
    )
  )
  ;; 93 区：固定层厚重复至地面线
  (setq thick (car (ljfc-parse-thicks t93)))
  (if (null thick) (setq thick 0.3))
  (while (> (- y y-bot) 1e-9)
    (setq d (if (> thick (- y y-bot)) (- y y-bot) thick))
    (setq bands (cons (list y (- y d) d 93 c93) bands))
    (setq y (- y d))
  )
  (reverse bands)
)

;;; ---------- 核心：按分区带计算各层数据（支持区域扣除） ----------
;;; 层记录：顶高 底高 层厚 顶宽 底宽 面积 底左X 底右X 顶左X 顶右X 区号 颜色号 有效段
(defun ljfc-compute-layers (verts bands deduct-polys / result band etop ebot thick
                             zone color top-xs bot-xs xl-top xr-top xl-bot xr-bot
                             w-top w-bot area segs seg eff-w)
  (setq result nil)
  (foreach band bands
    (setq etop (nth 0 band) ebot (nth 1 band) thick (nth 2 band)
          zone (nth 3 band) color (nth 4 band)
    )
    (setq top-xs (ljfc-horizontal-intersections verts etop)
          bot-xs (ljfc-horizontal-intersections verts ebot)
    )
    (if (>= (length bot-xs) 2)
      (progn
        (setq xl-top (car top-xs)   xr-top (last top-xs)
              xl-bot (car bot-xs)   xr-bot (last bot-xs)
        )
        ;; 区域扣除：按层底高程求有效段
        (if deduct-polys
          (setq segs (ljfc-cut-segments xl-bot xr-bot ebot deduct-polys))
          (setq segs (list (list xl-bot xr-bot)))
        )
        (if segs
          (progn
            (setq eff-w 0.0)
            (foreach seg segs (setq eff-w (+ eff-w (- (cadr seg) (car seg)))))
            (setq w-top  (- xr-top xl-top)
                  w-bot  eff-w
                  area   (* (/ (+ w-top w-bot) 2.0) (- etop ebot))
            )
            (setq result (cons
              (list etop ebot (- etop ebot) w-top w-bot area
                    xl-bot xr-bot xl-top xr-top zone color segs)
              result))
          )
        )
      )
    )
  )
  (reverse result)
)

;;; ---------- 层号编排：自下而上，93区底层 = start-layer ----------
(defun ljfc-number-layers (layers start / n i out L)
  (setq n (length layers) i 0 out nil)
  (foreach L layers
    (setq out (cons (append L (list (+ start (- n 1 i)))) out))
    (setq i (1+ i))
  )
  (reverse out)
)

;;; ---------- 图层工具 ----------
(defun ljfc-ensure-layer (lay col / lt)
  (if (null (tblsearch "LAYER" lay))
    (entmakex
      (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord")
            '(100 . "AcDbLayerTableRecord") (cons 2 lay)
            '(70 . 0) (cons 62 col) '(6 . "CONTINUOUS"))
    )
  )
  lay
)

;;; ---------- 绘制分层线（按区颜色，支持有效段裁剪） ----------
(defun ljfc-draw-lines (layers lay / lyr segs seg)
  (foreach lyr layers
    (setq segs (nth 12 lyr))
    (if (null segs)
      (setq segs (list (list (nth 6 lyr) (nth 7 lyr))))
    )
    (foreach seg segs
      (entmakex
        (list
          '(0 . "LINE")
          (cons 8 lay)
          (cons 62 (nth 11 lyr))
          (list 10 (car seg) (nth 1 lyr) 0.0)
          (list 11 (cadr seg) (nth 1 lyr) 0.0)
        )
      )
    )
  )
)

;;; ---------- 绘制填筑范围线 ----------
(defun ljfc-draw-range (verts lay / p rest)
  (if (>= (length verts) 2)
    (progn
      (entmakex
        (append
          (list '(0 . "LWPOLYLINE") (cons 100 "AcDbEntity") (cons 8 lay)
                '(100 . "AcDbPolyline") (cons 90 (length verts)) (cons 70 1))
          (mapcar '(lambda (p) (cons 10 (list (car p) (cadr p)))) verts)
        )
      )
    )
  )
)

;;; ---------- 参数化文字 ----------
(defun ljfc-add-text (str x y h lay color align / ha va ap)
  (setq ap (nth align *ljfc-align*)
        ha (car ap) va (cadr ap))
  (entmakex
    (list
      '(0 . "TEXT")
      (cons 8 lay)
      (cons 62 color)
      (cons 10 (list x y 0.0))
      (cons 11 (list x y 0.0))
      (cons 40 h)
      (cons 1 str)
      (cons 7 "Standard")
      (cons 72 ha)
      (cons 73 va)
      (cons 50 0.0)
    )
  )
)

;;; ---------- 自动标注 ----------
(defun ljfc-annotate (layers lay station / lyr idx etop ebot area tx str
                      pad dec-e dec-a text-color text-h align zone)
  (setq idx 1
        pad (ljfc-cfg 'nozero)
        dec-e (ljfc-cfg 'dec-elev)
        dec-a (ljfc-cfg 'dec-area)
        text-color (ljfc-cfg 'text-color)
        text-h (ljfc-cfg 'text-h)
        align (ljfc-cfg 'align)
  )
  (foreach lyr layers
    (setq etop (nth 0 lyr) ebot (nth 1 lyr) area (nth 5 lyr)
          zone (nth 10 lyr)
          tx (/ (+ (nth 6 lyr) (nth 7 lyr)) 2.0)
          str (strcat
                (itoa zone) "区-" (itoa (nth 13 lyr)) "层"
                " H=" (ljfc-fmt ebot dec-e pad)
                " A=" (ljfc-fmt area dec-a pad)
              )
    )
    (ljfc-add-text str tx (+ ebot (* text-h 0.4)) text-h lay text-color align)
    (setq idx (1+ idx))
  )
)

;;; ---------- 提取点（左/中/右/交点/节点） ----------
(defun ljfc-extract-points (lyr verts center-x with-node / ebot xl xr pts p)
  (setq ebot (nth 1 lyr) xl (nth 6 lyr) xr (nth 7 lyr) pts nil)
  (setq pts (list
    (list "左" xl ebot)
    (list "中" center-x ebot)
    (list "右" xr ebot)
  ))
  (if (= with-node 1)
    (foreach p verts
      (if (<= (ljfc-abs (- (cadr p) ebot)) 1e-9)
        (setq pts (cons (list "节点" (car p) ebot) pts))
      )
    )
  )
  (reverse pts)
)

;;; ---------- 桩号文字解析 ----------
;;; 支持：K6+700 / K6+700.00 / 6700 / 6700.00 / 6+700
(defun ljfc-parse-station-text (txt / up idx kpart mpart km m plain)
  (setq up (strcase (ljfc-trim txt)))
  (setq idx (vl-string-search "+" up))
  (cond
    ;; 带 + 号：K6+700 或 6+700
    (idx
      (setq kpart (substr up 1 idx)
            mpart (substr up (+ idx 2))
            km (ljfc-num (vl-string-subst "" "K" kpart))
            m (ljfc-num mpart)
      )
      (if (and km m)
        (strcat "K" (itoa (fix km)) "+" (ljfc-fmt m 3 1))
        nil
      )
    )
    ;; 纯数字里程：6700 -> K6+700
    (T
      (setq plain (ljfc-num up))
      (if (and plain (>= plain 100.0))
        (progn
          (setq km (fix (/ plain 1000.0))
                m (- plain (* km 1000.0))
          )
          (strcat "K" (itoa km) "+" (ljfc-fmt m 3 1))
        )
        nil
      )
    )
  )
)

;;; ==================== 断面识别（按 QTools 顺序） ====================
;;; ①识别设计顶面多段线 → ②识别原地面线 → ③识别设计顶标高 → ④识别里程桩号

;;; 从图层读取所有多段线实体名
(defun ljfc-ents-by-layer (layer typ-filter / ss i e out ed)
  (setq out nil layer (ljfc-trim layer))
  (if (and (/= layer ""))
    (progn
      (setq ss (ssget "X"
        (list '(0 . "LWPOLYLINE,POLYLINE") (cons 8 layer))))
      (if ss
        (progn
          (setq i 0)
          (repeat (sslength ss)
            (setq e (ssname ss i))
            (setq out (cons e out))
            (setq i (1+ i))
          )
        )
      )
    )
  )
  (reverse out)
)

;;; 顶点列表 X 包围盒
(defun ljfc-xrange (verts / xs)
  (setq xs (mapcar 'car verts))
  (if xs (list (apply 'min xs) (apply 'max xs)) nil)
)

;;; 判断两断面 X 范围是否重叠（用于顶面线与地面线配对）
(defun ljfc-xrange-overlap (r1 r2 tol)
  (and r1 r2
       (<= (car r1) (+ (cadr r2) tol))
       (<= (car r2) (+ (cadr r1) tol)))
)

;;; ②识别原地面线：为顶面线找匹配的地面线顶点
;;; 策略：优先按 X 范围重叠匹配；无图层时用顶面 X 范围内最低的多段线
(defun ljfc-match-ground (top-verts / top-range ss i e gv best best-score
                          gr score radius)
  (setq top-range (ljfc-xrange top-verts)
        radius (if (ljfc-cfg 'sta-radius) (ljfc-cfg 'sta-radius) 15.0)
        best nil best-score nil
  )
  (setq gr (ljfc-trim (ljfc-cfg 'ground-layer)))
  (if (/= gr "")
    ;; 按图层找地面线
    (progn
      (setq ss (ssget "X" (list '(0 . "LWPOLYLINE,POLYLINE") (cons 8 gr))))
      (if ss
        (progn
          (setq i 0)
          (while (< i (sslength ss))
            (setq e (ssname ss i)
                  gv (ljfc-get-vertices e)
            )
            (if (and gv (ljfc-xrange-overlap top-range (ljfc-xrange gv) radius))
              (setq best gv best-score (ljfc-xrange gv) i (sslength ss))
            )
            (setq i (1+ i))
          )
        )
      )
    )
    ;; 无图层：用顶面 X 范围内的多段线，取与顶面最低点最接近的
    (progn
      (setq ss (ssget "C"
        (list (- (car top-range) radius) (- (apply 'min (mapcar 'cadr top-verts)) radius) 0.0)
        (list (+ (cadr top-range) radius) (+ (apply 'max (mapcar 'cadr top-verts)) radius) 0.0)
        '((0 . "LWPOLYLINE,POLYLINE"))
      ))
      (if ss
        (progn
          (setq i 0)
          (while (< i (sslength ss))
            (setq e (ssname ss i)
                  gv (ljfc-get-vertices e)
            )
            (if (and gv (/= (length gv) 0))
              ;; score = 顶面最低点 - 地面最低点；>0 表示地面确实低于顶面
              (setq score (- (apply 'min (mapcar 'cadr top-verts))
                             (apply 'min (mapcar 'cadr gv))))
              (setq score nil)
            )
            ;; 取地面最低点最低者（真正的地面线）；忽略顶面线自身(score≈0)
            (if (and score (> score 1e-6) (or (null best-score) (> score best-score)))
              (setq best gv best-score score)
            )
            (setq i (1+ i))
          )
        )
      )
    )
  )
  best
)

;;; ③识别设计顶标高：从顶面上方文字读取高程
(defun ljfc-find-design-elev (verts / xs ys xmin xmax ymin ymax ss i e txt v
                              radius lyr-filter)
  (setq xs (mapcar 'car verts) ys (mapcar 'cadr verts)
        xmin (apply 'min xs) xmax (apply 'max xs)
        ymin (apply 'min ys) ymax (apply 'max ys)
        radius (if (ljfc-cfg 'sta-radius) (ljfc-cfg 'sta-radius) 15.0)
        lyr-filter (ljfc-trim (ljfc-cfg 'elev-layer))
        v nil
  )
  (setq ss
    (if (/= lyr-filter "")
      (ssget "C"
        (list (- xmin radius) (- ymin radius) 0.0)
        (list (+ xmax radius) (+ ymax radius) 0.0)
        (list '(0 . "TEXT,MTEXT") (cons 8 lyr-filter)))
      (ssget "C"
        (list (- xmin radius) (- ymin radius) 0.0)
        (list (+ xmax radius) (+ ymax radius) 0.0)
        '((0 . "TEXT,MTEXT")))
    )
  )
  (if ss
    (progn
      (setq i 0)
      (while (and (< i (sslength ss)) (null v))
        (setq e (ssname ss i)
              txt (cdr (assoc 1 (entget e)))
        )
        ;; 纯数字高程（如 285.36）
        (setq v (ljfc-num txt))
        (setq i (1+ i))
      )
    )
  )
  v
)

;;; 合并设计顶面线 + 原地面线为闭合断面顶点
;;; 顶面线正序 + 地面线反序，构成填筑区边界
(defun ljfc-merge-section (top-verts ground-verts / gx sorted)
  (if ground-verts
    (progn
      ;; 地面线按 X 排序后反转，使首尾与顶面线两端衔接
      (setq gx (vl-sort ground-verts
                 '(lambda (a b) (< (car a) (car b)))))
      (append top-verts (reverse gx))
    )
    top-verts
  )
)

;;; ①识别设计顶面多段线：返回断面列表
;;; 每个断面 = (顶面顶点 地面顶点 设计顶标高 桩号 中线X)
(defun ljfc-recognize-sections (ss / i e tv gv elev station midx out tl)
  (setq out nil i 0
        tl (ljfc-trim (ljfc-cfg 'top-layer))
  )
  (repeat (sslength ss)
    (setq e (ssname ss i)
          tv (ljfc-get-vertices e)
    )
    (if (and tv (>= (length tv) 2))
      (progn
        ;; ②地面线
        (setq gv (ljfc-match-ground tv))
        ;; ③设计顶标高
        (setq elev (ljfc-find-design-elev tv))
        ;; ④里程桩号
        (setq station (ljfc-find-station tv))
        ;; ⑤道路中线（中桩 X，偏距基准）
        (setq midx (ljfc-find-center-x tv))
        (setq out (cons (list tv gv elev station midx) out))
      )
    )
    (setq i (1+ i))
  )
  (reverse out)
)

;;; ---------- 桩号识别：断面附近文字 ----------
(defun ljfc-find-station (verts / xs ys xmin xmax ymin ymax ss i e txt found
                          radius lyr-filter)
  (setq xs (mapcar 'car verts) ys (mapcar 'cadr verts)
        xmin (apply 'min xs) xmax (apply 'max xs)
        ymin (apply 'min ys) ymax (apply 'max ys)
        radius (if (ljfc-cfg 'sta-radius) (ljfc-cfg 'sta-radius) 15.0)
        found nil
  )
  ;; 若指定桩号图层则按图层过滤，否则按窗口选择
  (setq lyr-filter (ljfc-trim (ljfc-cfg 'sta-layer)))
  (setq ss
    (if (/= lyr-filter "")
      (ssget "C"
        (list (- xmin radius) (- ymin radius) 0.0)
        (list (+ xmax radius) (+ ymax radius) 0.0)
        (list '(0 . "TEXT,MTEXT") (cons 8 lyr-filter))
      )
      (ssget "C"
        (list (- xmin radius) (- ymin radius) 0.0)
        (list (+ xmax radius) (+ ymax radius) 0.0)
        '((0 . "TEXT,MTEXT"))
      )
    )
  )
  (if ss
    (progn
      (setq i 0)
      (while (and (< i (sslength ss)) (null found))
        (setq e (ssname ss i)
              txt (cdr (assoc 1 (entget e)))
        )
        (setq found (ljfc-parse-station-text txt))
        (setq i (1+ i))
      )
    )
  )
  found
)

;;; ---------- 区域扣除：从挡墙图层读取闭合多段线 ----------
(defun ljfc-get-deduct-polys (layer / ss i e verts out)
  (setq out nil layer (ljfc-trim layer))
  (if (and (/= layer "") (tblsearch "LAYER" layer))
    (progn
      (setq ss (ssget "X" (list '(0 . "LWPOLYLINE,POLYLINE") (cons 8 layer))))
      (if ss
        (progn
          (setq i 0)
          (repeat (sslength ss)
            (setq e (ssname ss i)
                  verts (ljfc-get-vertices e)
            )
            (if (and verts (>= (length verts) 3))
              (setq out (cons verts out))
            )
            (setq i (1+ i))
          )
        )
      )
    )
  )
  (reverse out)
)

;;; 求水平线 y 与闭合多边形 verts 的交点 X 列表
(defun ljfc-poly-xs-at-y (verts y / xs n i a b x1 y1 x2 y2 lo hi tparam eps)
  (setq xs nil n (length verts) eps 1e-9 i 0)
  (while (< i n)
    (setq a (nth i verts)
          b (nth (rem (1+ i) n) verts)
          x1 (car a) y1 (cadr a) x2 (car b) y2 (cadr b)
    )
    (if (> (ljfc-abs (- y2 y1)) eps)
      (progn
        (setq lo (if (< y1 y2) y1 y2) hi (if (< y1 y2) y2 y1))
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
  (ljfc-dedup-sort xs eps)
)

;;; 从区间 [xl,xr] 中扣除挡墙占据的 X 段，返回剩余有效段列表
;;; 每段为 (段左X 段右X)；用于分层线裁剪与面积修正
(defun ljfc-cut-segments (xl xr y deduct-polys / blocks xs j k pa pb kept segs)
  (setq blocks nil)
  (foreach pa deduct-polys
    (setq xs (ljfc-poly-xs-at-y pa y))
    ;; 两两配对成遮挡区间
    (setq j 0)
    (while (>= (length xs) (+ j 2))
      (setq blocks (cons (list (nth j xs) (nth (1+ j) xs)) blocks))
      (setq j (+ j 2))
    )
  )
  ;; 裁剪 [xl,xr]：逐个遮挡区间切分
  (setq segs (list (list xl xr)))
  (foreach b blocks
    (setq kept nil)
    (foreach s segs
      (setq pa (car s) pb (cadr s))
      (cond
        ;; 遮挡区间完全在段外
        ((or (<= (cadr b) pa) (>= (car b) pb))
          (setq kept (cons s kept))
        )
        ;; 遮挡从左侧切入
        ((and (<= (car b) pa) (< (cadr b) pb))
          (setq kept (cons (list (cadr b) pb) kept))
        )
        ;; 遮挡从右侧切入
        ((and (> (car b) pa) (>= (cadr b) pb))
          (setq kept (cons (list pa (car b)) kept))
        )
        ;; 遮挡完全在段内，一分为二
        ((and (> (car b) pa) (< (cadr b) pb))
          (setq kept (cons (list (cadr b) pb) kept))
          (setq kept (cons (list pa (car b)) kept))
        )
      )
    )
    (setq segs (reverse kept))
  )
  (vl-remove-if '(lambda (s) (<= (- (cadr s) (car s)) 1e-6)) segs)
)

;;; ---------- 桩号递增 ----------
(defun ljfc-next-station (sta step / up idx kpart mpart km m s)
  (setq up (vl-string->list (strcase sta)))
  (setq idx (vl-position 43 up)) ; "+" ascii 43
  (if idx
    (progn
      (setq kpart (substr sta 1 idx)
            mpart (substr sta (+ idx 2))
            km (ljfc-num (vl-string-subst "" "K" (strcase kpart)))
            m (ljfc-num mpart)
      )
      (if (null km) (setq km 0.0))
      (if (null m) (setq m 0.0))
      (setq m (+ m step))
      (if (>= m 1000.0) (progn (setq km (+ km (fix (/ m 1000.0)))) (setq m (rem m 1000.0))))
      (strcat "K" (itoa (fix km)) "+" (ljfc-fmt m 3 1))
    )
    sta
  )
)

;;; ---------- 中桩 X：路床顶顶点 X 均值（无中线时的回退） ----------
(defun ljfc-center-x (verts / ys ytop topxs)
  (setq ys (mapcar 'cadr verts)
        ytop (apply 'max ys)
        topxs (mapcar 'car
          (vl-remove-if-not
            '(lambda (p) (<= (ljfc-abs (- (cadr p) ytop)) 1e-9)) verts))
  )
  (if topxs (/ (apply '+ topxs) (length topxs)) 0.0)
)

;;; ---------- ⑤识别道路中线，返回中桩 X ----------
;;; 优先按中线图层查找；中线为竖直线/近竖直多段线，取其在断面
;;; X 范围内、且最接近顶面中点的那条线的 X。识别不到返回 nil（回退顶面均值）。
(defun ljfc-find-center-x (top-verts / ml ss i e ed typ verts xs xmin xmax
                           cx-mid best best-dist d p)
  (setq ml (ljfc-trim (ljfc-cfg 'mid-layer)))
  (setq xs (mapcar 'car top-verts)
        xmin (apply 'min xs) xmax (apply 'max xs)
        cx-mid (/ (+ xmin xmax) 2.0)
        best nil best-dist nil
  )
  (if (and (/= ml "") (tblsearch "LAYER" ml))
    (progn
      ;; 按图层取直线与多段线
      (setq ss (ssget "X" (list '(0 . "LINE,LWPOLYLINE,POLYLINE") (cons 8 ml))))
      (if ss
        (progn
          (setq i 0)
          (repeat (sslength ss)
            (setq e (ssname ss i) ed (entget e) typ (cdr (assoc 0 ed)))
            (cond
              ((= typ "LINE")
                ;; 只认近竖直线：两端 X 差小于两端 Y 差
                ;; 关键：组码 10/11 可能是标量(X)或点(x y z)，统一用健壮提取
                (setq verts (list (ljfc-pt10 ed) (ljfc-pt11 ed)))
                (if (and (car verts) (cadr verts))
                  (if (<= (ljfc-abs (- (car (car verts)) (car (cadr verts))))
                          (ljfc-abs (- (cadr (car verts)) (cadr (cadr verts)))))
                    (setq p (list (/ (+ (car (car verts)) (car (cadr verts))) 2.0)
                                  (/ (+ (cadr (car verts)) (cadr (cadr verts))) 2.0)))
                    (setq p nil)
                  )
                  (setq p nil)
                )
              )
              ((or (= typ "LWPOLYLINE") (= typ "POLYLINE"))
                (setq verts (ljfc-get-vertices e))
                (if (and verts (>= (length verts) 2))
                  (setq p (list (car (nth 0 verts)) (cadr (nth 0 verts))))
                  (setq p nil)
                )
              )
              (T (setq p nil))
            )
            ;; 候选点须落在断面 X 范围内（放宽 2%），取最接近断面中点者
            (if (and p (>= (car p) (- xmin (* 0.02 (- xmax xmin))))
                     (<= (car p) (+ xmax (* 0.02 (- xmax xmin)))))
              (progn
                (setq d (ljfc-abs (- (car p) cx-mid)))
                (if (or (null best-dist) (< d best-dist))
                  (setq best (car p) best-dist d)
                )
              )
            )
            (setq i (1+ i))
          )
        )
      )
    )
  )
  best
)

;;; ---------- 成果表导出 ----------
(defun ljfc-open-csv (path append / fp)
  (if append
    (setq fp (open path "a"))
    (setq fp (open path "w"))
  )
  fp
)

(defun ljfc-write-line (fp vals / s v first)
  (setq s "" first T)
  (foreach v vals
    (if first (setq first nil) (setq s (strcat s ",")))
    (setq s (strcat s (if (= (type v) 'STR) v (vl-prin1-to-string v))))
  )
  (write-line s fp)
)

(defun ljfc-export-all (results / dir prefix fp i res sta layers verts cx lyr pts
                        pad dec-o dec-e dec-c dec-a f ys factor
                        lyr-sorted seq no zone thick elev xl xr)
  (setq dir (ljfc-cfg 'outdir))
  (if (or (null dir) (= dir "")) (setq dir (getvar "DWGPREFIX")))
  (if (/= (substr dir (strlen dir) 1) "\\")
    (if (/= (substr dir (strlen dir) 1) "/") (setq dir (strcat dir "\\")))
  )
  (setq pad (ljfc-cfg 'nozero)
        dec-o (ljfc-cfg 'dec-off)
        dec-e (ljfc-cfg 'dec-elev)
        dec-c (ljfc-cfg 'dec-coord)
        dec-a (ljfc-cfg 'dec-area)
        f (ljfc-cfg 'append)
        factor (ljfc-scale-factor (ljfc-cfg 'scale-x))
        prefix (strcat dir "ljfc_")
  )

  ;; 1. 分层汇总表
  (setq fp (ljfc-open-csv (strcat prefix "分层汇总表.csv") f))
  (if fp
    (progn
      (if (= f 0)
        (ljfc-write-line fp '("桩号" "区" "层号" "层厚" "顶高程" "底高程" "顶宽" "底宽" "面积"))
      )
      (foreach res results
        (setq sta (car res) layers (cadr res))
        (foreach lyr layers
          (ljfc-write-line fp
            (list sta
              (strcat (itoa (nth 10 lyr)) "区")
              (itoa (nth 13 lyr))
              (ljfc-fmt (nth 2 lyr) dec-e pad)
              (ljfc-fmt (nth 0 lyr) dec-e pad)
              (ljfc-fmt (nth 1 lyr) dec-e pad)
              (ljfc-fmt (nth 3 lyr) dec-o pad)
              (ljfc-fmt (nth 4 lyr) dec-o pad)
              (ljfc-fmt (nth 5 lyr) dec-a pad)
            )
          )
        )
      )
      (close fp)
    )
  )

  ;; 2. 节点明细表
  (setq fp (ljfc-open-csv (strcat prefix "节点明细表.csv") f))
  (if fp
    (progn
      (if (= f 0)
        (ljfc-write-line fp '("桩号" "层号" "位置" "偏距" "高程" "X坐标" "Y坐标"))
      )
      (foreach res results
        (setq sta (car res) layers (cadr res) verts (caddr res) cx (cadddr res))
        (foreach lyr layers
          (setq pts (ljfc-extract-points lyr verts cx
                      (if (= (ljfc-cfg 'mode) 2) 1 0)))
          (foreach p pts
            (ljfc-write-line fp
              (list sta
                (itoa (nth 13 lyr))
                (car p)
                (ljfc-fmt (- (cadr p) cx) dec-o pad)
                (ljfc-fmt (caddr p) dec-e pad)
                (ljfc-fmt (* (cadr p) factor) dec-c pad)
                (ljfc-fmt (* (caddr p) factor) dec-c pad)
              )
            )
          )
        )
      )
      (close fp)
    )
  )

  ;; 3. 按层填筑台账
  (setq fp (ljfc-open-csv (strcat prefix "按层填筑台账.csv") f))
  (if fp
    (progn
      (if (= f 0)
        (ljfc-write-line fp '("层号" "桩号" "区" "层顶高程" "层底高程" "层厚" "层面积"))
      )
      (foreach res results
        (setq sta (car res) layers (cadr res))
        (foreach lyr layers
          (ljfc-write-line fp
            (list (itoa (nth 13 lyr)) sta (strcat (itoa (nth 10 lyr)) "区")
              (ljfc-fmt (nth 0 lyr) dec-e pad)
              (ljfc-fmt (nth 1 lyr) dec-e pad)
              (ljfc-fmt (nth 2 lyr) dec-e pad)
              (ljfc-fmt (nth 5 lyr) dec-a pad)
            )
          )
        )
      )
      (close fp)
    )
  )

  ;; 4. 分层标高参照表
  (setq fp (ljfc-open-csv (strcat prefix "分层标高参照表.csv") f))
  (if fp
    (progn
      (if (= f 0)
        (ljfc-write-line fp '("桩号" "层号" "区" "层顶高程" "层底高程" "累计面积"))
      )
      (foreach res results
        (setq sta (car res) layers (cadr res))
        (foreach lyr layers
          (ljfc-write-line fp
            (list sta (itoa (nth 13 lyr)) (strcat (itoa (nth 10 lyr)) "区")
              (ljfc-fmt (nth 0 lyr) dec-e pad)
              (ljfc-fmt (nth 1 lyr) dec-e pad)
              (ljfc-fmt (nth 5 lyr) dec-a pad)
            )
          )
        )
      )
      (close fp)
    )
  )

  ;; 5. 识别诊断表
  (setq fp (ljfc-open-csv (strcat prefix "识别诊断表.csv") f))
  (if fp
    (progn
      (if (= f 0)
        (ljfc-write-line fp '("桩号" "顶点数" "区顶高程" "地面高程" "层数" "总面积" "状态"))
      )
      (foreach res results
        (setq sta (car res) layers (cadr res) verts (caddr res))
        (setq ys (mapcar 'cadr verts))
        (ljfc-write-line fp
          (list sta (itoa (length verts))
            (ljfc-fmt (apply 'max ys) dec-e pad)
            (ljfc-fmt (apply 'min ys) dec-e pad)
            (itoa (length layers))
            (ljfc-fmt (apply '+ (mapcar '(lambda (L) (nth 5 L)) layers)) dec-a pad)
            "OK"
          )
        )
      )
      (close fp)
    )
  )

  ;; 6. 实地坐标表（可选）
  (if (= (ljfc-cfg 'do-coord) 1)
    (progn
      (setq fp (ljfc-open-csv (strcat prefix "实地坐标表.csv") f))
      (if fp
        (progn
          (if (= f 0)
            (ljfc-write-line fp '("桩号" "层号" "位置" "偏距" "实地X" "实地Y" "高程"))
          )
          (foreach res results
            (setq sta (car res) layers (cadr res) verts (caddr res) cx (cadddr res))
            (foreach lyr layers
              (setq pts (ljfc-extract-points lyr verts cx
                          (if (= (ljfc-cfg 'mode) 2) 1 0)))
              (foreach p pts
                (ljfc-write-line fp
                  (list sta (itoa (nth 13 lyr)) (car p)
                    (ljfc-fmt (- (cadr p) cx) dec-o pad)
                    (ljfc-fmt (* (cadr p) factor) dec-c pad)
                    (ljfc-fmt (* (caddr p) factor) dec-c pad)
                    (ljfc-fmt (caddr p) dec-e pad)
                  )
                )
              )
            )
          )
          (close fp)
        )
      )
    )
  )

  ;; 7. 横断面分层数据成果表（格式对齐现场 Excel：每层左/右两行）
  ;;    列：桩号 偏距 标高 层厚 层数 区域 备注 填筑日期
  ;;    偏距左负右正；标高取层顶高程；层厚为该层厚度；
  ;;    层数"第N层"(顶=总数)；区域按区号；备注/日期为人工施工信息，留空待填。
  (setq fp (ljfc-open-csv (strcat prefix "横断面分层数据成果表.csv") f))
  (if fp
    (progn
      (ljfc-write-line fp '("横断面分层数据成果表"))
      (ljfc-write-line fp
        '("桩号" "偏距" "标高" "层厚" "层数" "区域" "备注" "填筑日期"))
      (foreach res results
        (setq sta (car res) layers (cadr res) cx (cadddr res))
        (setq lyr-sorted (vl-sort layers
          '(lambda (a b) (> (nth 0 a) (nth 0 b)))))  ; 顶→底排序
        (setq total (length lyr-sorted) seq 0)
        (foreach lyr lyr-sorted
          (setq seq (1+ seq)
                zone (nth 10 lyr)
                no (- total (1- seq))                ; 顶层=总层数，底层=1
                thick (nth 2 lyr)
                elev (nth 0 lyr)
                xl (nth 8 lyr) xr (nth 9 lyr))        ; 层顶左/右 X
          ;; 左侧（偏距为负）
          (ljfc-write-line fp
            (list sta
              (ljfc-fmt (- xl cx) 2 0)
              (ljfc-fmt elev 2 0)
              (ljfc-fmt thick 2 0)
              (strcat "第" (itoa no) "层")
              (strcat (itoa zone) "区") "" ""))
          ;; 右侧（偏距为正）
          (ljfc-write-line fp
            (list sta
              (ljfc-fmt (- xr cx) 2 0)
              (ljfc-fmt elev 2 0)
              (ljfc-fmt thick 2 0)
              (strcat "第" (itoa no) "层")
              (strcat (itoa zone) "区") "" ""))
        )
      )
      (close fp)
    )
  )

  (princ (strcat "\n  成果表已导出至: " dir))
)

;;; ==================== 对话框 ====================
(defun ljfc-set-tile (key val) (if (set_tile key val) t))

(defun ljfc-load-main (/ al)
  (set_tile "cb_batch" (itoa (ljfc-cfg 'batch)))
  (start_list "pop_multi")
  (add_list "各区域独立分层")
  (add_list "整体统一分层")
  (end_list)
  (set_tile "pop_multi" (itoa (ljfc-cfg 'multi-mode)))
  (set_tile "cb_deduct" (itoa (ljfc-cfg 'deduct)))
  (ljfc-set-tile "t_deduct_layer" (ljfc-cfg 'deduct-layer))
  (set_tile "rb_mode1" (if (= (ljfc-cfg 'mode) 1) "1" "0"))
  (set_tile "rb_mode2" (if (= (ljfc-cfg 'mode) 2) "1" "0"))
  (ljfc-set-tile "t96" (ljfc-cfg 'z96))
  (ljfc-set-tile "t95" (ljfc-cfg 'z95))
  (ljfc-set-tile "t94" (ljfc-cfg 'z94))
  (ljfc-set-tile "t93" (ljfc-cfg 'z93))
  (ljfc-set-tile "c96" (itoa (ljfc-cfg 'c96)))
  (ljfc-set-tile "c95" (itoa (ljfc-cfg 'c95)))
  (ljfc-set-tile "c94" (itoa (ljfc-cfg 'c94)))
  (ljfc-set-tile "c93" (itoa (ljfc-cfg 'c93)))
  (set_tile "cb_random" (itoa (ljfc-cfg 'random)))
  (ljfc-set-tile "t_rand_min" (rtos (ljfc-cfg 'rand-min) 2 3))
  (ljfc-set-tile "t_rand_max" (rtos (ljfc-cfg 'rand-max) 2 3))
  ;; 93区层号三模式
  (set_tile "rb_lno_auto" (if (= (ljfc-cfg 'lno-mode) 0) "1" "0"))
  (set_tile "rb_lno_top"  (if (= (ljfc-cfg 'lno-mode) 1) "1" "0"))
  (set_tile "rb_lno_bot"  (if (= (ljfc-cfg 'lno-mode) 2) "1" "0"))
  (ljfc-set-tile "t_top_no" (itoa (ljfc-cfg 'top-no)))
  (ljfc-set-tile "t_bot_no" (itoa (ljfc-cfg 'bot-no)))
  (set_tile "cb_modify93" (itoa (ljfc-cfg 'modify93)))
  ;; 其他参数
  (start_list "pop_align")
  (foreach al *ljfc-align-label* (add_list al))
  (end_list)
  (set_tile "pop_align" (itoa (ljfc-cfg 'align)))
  (ljfc-set-tile "t_text_color" (itoa (ljfc-cfg 'text-color)))
  (ljfc-set-tile "t_scale_x" (rtos (ljfc-cfg 'scale-x) 2 4))
  (ljfc-set-tile "t_scale_y" (rtos (ljfc-cfg 'scale-y) 2 4))
  (ljfc-set-tile "t_dec_off" (itoa (ljfc-cfg 'dec-off)))
  (ljfc-set-tile "t_dec_elev" (itoa (ljfc-cfg 'dec-elev)))
  (ljfc-set-tile "t_dec_coord" (itoa (ljfc-cfg 'dec-coord)))
  (ljfc-set-tile "t_sta_start" (rtos (ljfc-cfg 'sta-start) 2 3))
  (ljfc-set-tile "t_dec_area" (itoa (ljfc-cfg 'dec-area)))
  (ljfc-set-tile "t_outdir" (ljfc-cfg 'outdir))
  (set_tile "cb_range" (itoa (ljfc-cfg 'do-range)))
  (set_tile "cb_coord" (itoa (ljfc-cfg 'do-coord)))
  (set_tile "cb_area"  (itoa (ljfc-cfg 'do-area)))
  (set_tile "cb_append" (itoa (ljfc-cfg 'append)))
  (set_tile "cb_midang" (itoa (ljfc-cfg 'midang)))
  (set_tile "cb_nozero" (itoa (ljfc-cfg 'nozero)))
  (set_tile "cb_export" (itoa (ljfc-cfg 'do-export)))
)

(defun ljfc-read-main (/ mode z96 z95 z94 z93 c96 c95 c94 c93 al rmin rmax)
  (setq mode (if (= (get_tile "rb_mode2") "1") 2 1)
        z96 (ljfc-trim (get_tile "t96"))
        z95 (ljfc-trim (get_tile "t95"))
        z94 (ljfc-trim (get_tile "t94"))
        z93 (ljfc-trim (get_tile "t93"))
        c96 (ljfc-int (get_tile "c96") 1)
        c95 (ljfc-int (get_tile "c95") 6)
        c94 (ljfc-int (get_tile "c94") 2)
        c93 (ljfc-int (get_tile "c93") 3)
        al  (atoi (get_tile "pop_align"))
        rmin (ljfc-num (get_tile "t_rand_min"))
        rmax (ljfc-num (get_tile "t_rand_max"))
  )
  ;; 不能在对话框回调里用 alert 弹第二个模态框，改为命令行提示
  (if (and (= z96 "") (= z95 "") (= z94 "") (= z93 ""))
    (progn
      (princ "\n  [提示] 未填写分区层厚，93区已按默认 0.3m 处理。")
      (setq z93 "0.3")
    )
  )
  (ljfc-cfg-set 'mode mode)
  (ljfc-cfg-set 'z96 z96)
  (ljfc-cfg-set 'z95 z95)
  (ljfc-cfg-set 'z94 z94)
  (ljfc-cfg-set 'z93 z93)
  (ljfc-cfg-set 'c96 c96)
  (ljfc-cfg-set 'c95 c95)
  (ljfc-cfg-set 'c94 c94)
  (ljfc-cfg-set 'c93 c93)
  (ljfc-cfg-set 'align (if (and (>= al 0) (<= al 8)) al 1))
  (ljfc-cfg-set 'text-color (ljfc-int (get_tile "t_text_color") 4))
  (ljfc-cfg-set 'scale-x (ljfc-num (get_tile "t_scale_x")))
  (ljfc-cfg-set 'scale-y (ljfc-num (get_tile "t_scale_y")))
  (ljfc-cfg-set 'dec-off (ljfc-int (get_tile "t_dec_off") 3))
  (ljfc-cfg-set 'dec-elev (ljfc-int (get_tile "t_dec_elev") 3))
  (ljfc-cfg-set 'dec-coord (ljfc-int (get_tile "t_dec_coord") 3))
  (ljfc-cfg-set 'sta-start (ljfc-num (get_tile "t_sta_start")))
  (ljfc-cfg-set 'dec-area (ljfc-int (get_tile "t_dec_area") 3))
  (ljfc-cfg-set 'outdir (ljfc-trim (get_tile "t_outdir")))
  (ljfc-cfg-set 'do-range (atoi (get_tile "cb_range")))
  (ljfc-cfg-set 'do-coord (atoi (get_tile "cb_coord")))
  (ljfc-cfg-set 'do-area  (atoi (get_tile "cb_area")))
  (ljfc-cfg-set 'append  (atoi (get_tile "cb_append")))
  (ljfc-cfg-set 'midang  (atoi (get_tile "cb_midang")))
  (ljfc-cfg-set 'nozero  (atoi (get_tile "cb_nozero")))
  (ljfc-cfg-set 'do-export (atoi (get_tile "cb_export")))
  ;; V7.2
  (ljfc-cfg-set 'batch (atoi (get_tile "cb_batch")))
  (ljfc-cfg-set 'multi-mode (atoi (get_tile "pop_multi")))
  (ljfc-cfg-set 'deduct (atoi (get_tile "cb_deduct")))
  (ljfc-cfg-set 'deduct-layer (ljfc-trim (get_tile "t_deduct_layer")))
  (ljfc-cfg-set 'random (atoi (get_tile "cb_random")))
  (if rmin (ljfc-cfg-set 'rand-min rmin))
  (if rmax (ljfc-cfg-set 'rand-max rmax))
  (cond
    ((= (get_tile "rb_lno_top") "1") (ljfc-cfg-set 'lno-mode 1))
    ((= (get_tile "rb_lno_bot") "1") (ljfc-cfg-set 'lno-mode 2))
    (T (ljfc-cfg-set 'lno-mode 0))
  )
  (ljfc-cfg-set 'top-no (ljfc-int (get_tile "t_top_no") 20))
  (ljfc-cfg-set 'bot-no (ljfc-int (get_tile "t_bot_no") 1))
  (ljfc-cfg-set 'modify93 (atoi (get_tile "cb_modify93")))
)

(defun ljfc-load-output ()
  (ljfc-set-tile "t_station" (ljfc-cfg 'station))
  (ljfc-set-tile "t_step" (rtos (ljfc-cfg 'step) 2 1))
  (ljfc-set-tile "t_outdir2" (ljfc-cfg 'outdir))
  (ljfc-set-tile "t_layer_line" (ljfc-cfg 'layer-line))
  (ljfc-set-tile "t_layer_text" (ljfc-cfg 'layer-text))
  (ljfc-set-tile "t_text_h" (rtos (ljfc-cfg 'text-h) 2 2))
  (set_tile "cb_draw" (itoa (ljfc-cfg 'do-draw)))
  (set_tile "cb_annotate" (itoa (ljfc-cfg 'do-annotate)))
)

(defun ljfc-read-output (/ st sp)
  (setq st (ljfc-trim (get_tile "t_station"))
        sp (ljfc-num (get_tile "t_step"))
  )
  (if (= st "") (setq st "K0+000"))
  (if (null sp) (setq sp 20.0))
  (ljfc-cfg-set 'station st)
  (ljfc-cfg-set 'step sp)
  (ljfc-cfg-set 'outdir (ljfc-trim (get_tile "t_outdir2")))
  (ljfc-cfg-set 'layer-line (ljfc-trim (get_tile "t_layer_line")))
  (ljfc-cfg-set 'layer-text (ljfc-trim (get_tile "t_layer_text")))
  (ljfc-cfg-set 'text-h (ljfc-num (get_tile "t_text_h")))
  (ljfc-cfg-set 'do-draw (atoi (get_tile "cb_draw")))
  (ljfc-cfg-set 'do-annotate (atoi (get_tile "cb_annotate")))
)

;;; ---------- 识别 / 图层设置对话框 ----------
(defun ljfc-load-recognize ()
  (ljfc-set-tile "t_top_line_layer" (ljfc-cfg 'top-layer))
  (ljfc-set-tile "t_ground_layer" (ljfc-cfg 'ground-layer))
  (ljfc-set-tile "t_elev_layer" (ljfc-cfg 'elev-layer))
  (ljfc-set-tile "t_sta_layer" (ljfc-cfg 'sta-layer))
  (ljfc-set-tile "t_mid_layer" (ljfc-cfg 'mid-layer))
  (ljfc-set-tile "t_sta_radius" (rtos (ljfc-cfg 'sta-radius) 2 1))
)

(defun ljfc-read-recognize (/ r)
  (ljfc-cfg-set 'top-layer (ljfc-trim (get_tile "t_top_line_layer")))
  (ljfc-cfg-set 'ground-layer (ljfc-trim (get_tile "t_ground_layer")))
  (ljfc-cfg-set 'elev-layer (ljfc-trim (get_tile "t_elev_layer")))
  (ljfc-cfg-set 'sta-layer (ljfc-trim (get_tile "t_sta_layer")))
  (ljfc-cfg-set 'mid-layer (ljfc-trim (get_tile "t_mid_layer")))
  (setq r (ljfc-num (get_tile "t_sta_radius")))
  (if r (ljfc-cfg-set 'sta-radius r))
)

;;; 从图中拾取对象，读取其图层名写入配置
;;; 关键：必须在 start_dialog 返回后调用（对话框已关闭），
;;; 模态对话框期间调用 entsel 会被系统忽略 —— 表现为"点拾取无反应"
(defun ljfc-pick-layer-apply (cfg-key / e ed lay)
  (princ "\n请在图纸上点选对象以读取图层名: ")
  (if (setq e (car (entsel)))
    (progn
      (setq ed (entget e)
            lay (cdr (assoc 8 ed))
      )
      (if lay
        (progn
          (ljfc-cfg-set cfg-key lay)
          (princ (strcat "\n  已读取图层名: " lay))
        )
        (princ "\n  该对象无图层信息，未修改。")
      )
    )
    (princ "\n  未点选对象，未修改。")
  )
  (princ)
)

;;; ---------- 首层填筑设置对话框 ----------
(defun ljfc-load-first ()
  (if (ljfc-cfg 'first-top)
    (ljfc-set-tile "t_first_top" (rtos (ljfc-cfg 'first-top) 2 3)))
  (if (ljfc-cfg 'first-bot)
    (ljfc-set-tile "t_first_bot" (rtos (ljfc-cfg 'first-bot) 2 3)))
  (ljfc-set-tile "t_first_no" (itoa (ljfc-cfg 'first-no)))
)

(defun ljfc-read-first (/ v)
  (setq v (ljfc-num (get_tile "t_first_top")))
  (ljfc-cfg-set 'first-top v)
  (setq v (ljfc-num (get_tile "t_first_bot")))
  (ljfc-cfg-set 'first-bot v)
  (ljfc-cfg-set 'first-no (ljfc-int (get_tile "t_first_no") 1))
)

;;; 对话框关闭后调用：选择成果输出目录，写入配置
;;; 同 entsel —— getfiled 也不能在对话框显示期间调用
(defun ljfc-pick-outdir-apply (/ p)
  (princ "\n请选择成果输出目录（在文件对话框中任选一个 CSV 文件）: ")
  (if (setq p (getfiled "选择成果输出目录" (ljfc-cfg 'outdir) "csv" 1))
    (progn
      (ljfc-cfg-set 'outdir (vl-filename-directory p))
      (princ (strcat "\n  已设置输出目录: " (ljfc-cfg 'outdir)))
    )
    (princ "\n  未选择，未修改。")
  )
  (princ)
)

;;; 二级对话框：不能在 action 回调里嵌套 start_dialog，
;;; 也不能在对话框显示期间调用 entsel/getfiled。
;;; 统一用「返回码 + 外层循环」串行切换：拾取时先退出对话框 → 命令行交互 → 重开回填。
(defun ljfc-dialog-sub-output (dcl / r)
  (setq r 0)
  (while (and (>= r 0) (/= r 1))
    (if (new_dialog "ljfc_output" dcl)
      (progn
        (ljfc-load-output)
        ;; 浏览按钮：先保存当前输入（避免重开时丢失），再退出对话框选目录
        (action_tile "btn_browse2" "(ljfc-read-output) (done_dialog 10)")
        (action_tile "accept" "(ljfc-read-output) (done_dialog 1)")
        (action_tile "cancel" "(done_dialog 0)")
        (setq r (start_dialog))
        (if (= r 10) (ljfc-pick-outdir-apply))
      )
      (setq r -1)
    )
  )
  (if (= r 1) 1 0)
)

(defun ljfc-dialog-sub-recognize (dcl / r)
  (setq r 0)
  (while (and (>= r 0) (/= r 1))
    (if (new_dialog "ljfc_recognize" dcl)
      (progn
        (ljfc-load-recognize)
        ;; 拾取按钮：先保存当前输入（避免重开对话框时丢失），再退出对话框到命令行拾取
        ;; 不能在 start_dialog 期间直接 entsel —— 模态对话框会阻塞命令行交互
      (action_tile "btn_pick_top"    "(ljfc-read-recognize) (done_dialog 10)")
      (action_tile "btn_pick_ground" "(ljfc-read-recognize) (done_dialog 11)")
      (action_tile "btn_pick_elev"   "(ljfc-read-recognize) (done_dialog 12)")
      (action_tile "btn_pick_sta"    "(ljfc-read-recognize) (done_dialog 13)")
      (action_tile "btn_pick_mid"    "(ljfc-read-recognize) (done_dialog 14)")
      (action_tile "accept" "(ljfc-read-recognize) (done_dialog 1)")
      (action_tile "cancel" "(done_dialog 0)")
      (setq r (start_dialog))
      (cond
        ((= r 10) (ljfc-pick-layer-apply 'top-layer))
        ((= r 11) (ljfc-pick-layer-apply 'ground-layer))
        ((= r 12) (ljfc-pick-layer-apply 'elev-layer))
        ((= r 13) (ljfc-pick-layer-apply 'sta-layer))
        ((= r 14) (ljfc-pick-layer-apply 'mid-layer))
      )
      )
      (setq r -1)
    )
  )
  (if (= r 1) 1 0)
)

(defun ljfc-dialog-sub-first (dcl / r)
  (if (new_dialog "ljfc_first" dcl)
    (progn
      (ljfc-load-first)
      (action_tile "accept" "(ljfc-read-first) (done_dialog 1)")
      (action_tile "cancel" "(done_dialog 0)")
      (setq r (start_dialog))
    )
    (setq r -1)
  )
  r
)

(defun ljfc-dialog-help (dcl / r)
  (if (new_dialog "ljfc_help" dcl)
    (progn
      (action_tile "accept" "(done_dialog 1)")
      (setq r (start_dialog))
    )
    (setq r -1)
  )
  r
)

(defun ljfc-reset-defaults (/)
  (setq *ljfc-cfg*
    (list
      (cons 'mode 1) (cons 'z96 "0.3*2+0.2") (cons 'z95 "")
      (cons 'z94 "0.2*2+0.3") (cons 'z93 "0.3")
      (cons 'c96 1) (cons 'c95 6) (cons 'c94 2) (cons 'c93 3)
      (cons 'align 1) (cons 'text-color 4)
      (cons 'scale-x 1000.0) (cons 'scale-y 1000.0)
      (cons 'dec-off 3) (cons 'dec-elev 3) (cons 'start-layer 1)
      (cons 'sta-start 0.0) (cons 'dec-coord 3) (cons 'dec-area 3)
      (cons 'do-range 1) (cons 'do-coord 1) (cons 'do-area 1)
      (cons 'append 0) (cons 'midang 1) (cons 'nozero 1)
      (cons 'station "K0+000") (cons 'step 20.0) (cons 'outdir "")
      (cons 'layer-line "LJFC-LINE") (cons 'layer-text "LJFC-TEXT")
      (cons 'text-h 0.3) (cons 'do-draw 1) (cons 'do-annotate 1) (cons 'do-export 1)
      (cons 'batch 1) (cons 'multi-mode 0) (cons 'deduct 1) (cons 'deduct-layer "挡墙块")
      (cons 'top-layer "") (cons 'ground-layer "") (cons 'elev-layer "") (cons 'sta-layer "")
      (cons 'mid-layer "") (cons 'sta-radius 15.0)
      (cons 'random 0) (cons 'rand-min 0.25) (cons 'rand-max 0.3)
      (cons 'lno-mode 0) (cons 'top-no 20) (cons 'bot-no 1) (cons 'modify93 0)
      (cons 'first-top nil) (cons 'first-bot nil) (cons 'first-no 1)
    )
  )
)

(defun ljfc-dialog (/ dcl ret go ok)
  (setq dcl (load_dialog "ljfc.dcl"))
  (if (< dcl 0)
    (progn (princ "\n  [错误] 找不到 ljfc.dcl，请确认与 ljfc.lsp 在同一目录") nil)
    (progn
      (setq go T ret 0 ok nil)
      (while go
        (if (not (new_dialog "ljfc_main" dcl))
          (progn (setq go nil) (princ "\n  [错误] 对话框定义失败"))
          (progn
            (ljfc-load-main)
            (action_tile "btn_output"    "(ljfc-read-main) (done_dialog 2)")
            (action_tile "btn_recognize" "(ljfc-read-main) (done_dialog 4)")
            (action_tile "btn_first"     "(ljfc-read-main) (done_dialog 5)")
            (action_tile "btn_help"      "(done_dialog 3)")
            (action_tile "btn_default"   "(ljfc-reset-defaults) (done_dialog 6)")
            (action_tile "accept" "(ljfc-read-main) (done_dialog 1)")
            (action_tile "cancel" "(done_dialog 0)")
            (setq ret (start_dialog))
            (cond
              ((= ret 1) (setq ok T  go nil))
              ((= ret 0) (setq ok nil go nil))
              ((= ret 2) (ljfc-dialog-sub-output dcl))
              ((= ret 3) (ljfc-dialog-help dcl))
              ((= ret 4) (ljfc-dialog-sub-recognize dcl))
              ((= ret 5) (ljfc-dialog-sub-first dcl))
              ((= ret 6) nil)
              (t         (setq go nil))
            )
          )
        )
      )
      (unload_dialog dcl)
      ok
    )
  )
)
;;; ==================== 处理单个断面 ====================
;;; 处理单个断面：sec = (顶面顶点 地面顶点 设计顶标高 桩号)
(defun ljfc-process-section (sec idx / top-verts ground-verts elev station midx
                             verts ys ytop ybot bands layers cx deduct-polys
                             start-no results)
  (setq top-verts (nth 0 sec)
        ground-verts (nth 1 sec)
        elev (nth 2 sec)
        station (nth 3 sec)
        midx (nth 4 sec)
  )
  (if (and top-verts (>= (length top-verts) 2))
    (progn
      ;; 合并顶面+地面为闭合断面
      (setq verts (ljfc-merge-section top-verts ground-verts))
      (setq ys (mapcar 'cadr verts)
            ytop (apply 'max ys)
            ybot (apply 'min ys)
      )
      ;; ③设计顶标高：识别到则覆盖顶面高程
      (if elev (setq ytop elev))
      ;; 首层填筑设置：覆盖顶/底高程
      (if (ljfc-cfg 'first-top) (setq ytop (ljfc-cfg 'first-top)))
      (if (ljfc-cfg 'first-bot) (setq ybot (ljfc-cfg 'first-bot)))
      ;; ⑤中桩 X：优先用识别到的道路中线，否则回退顶面顶点均值
      (setq cx (if midx midx (ljfc-center-x top-verts)))
      ;; ④桩号：识别不到按序号+中线起始里程推算
      (if (null station)
        (setq station (ljfc-next-station
          (ljfc-cfg 'station)
          (* idx (if (ljfc-cfg 'step) (ljfc-cfg 'step) 20.0))))
      )
      ;; 93区层号三模式
      (setq start-no
        (cond
          ((= (ljfc-cfg 'lno-mode) 1)
            ;; 指定顶层层号：顶层为 top-no，自下而上递增
            (- (ljfc-cfg 'top-no) (1- (length (ljfc-build-bands ytop ybot)))))
          ((= (ljfc-cfg 'lno-mode) 2) (ljfc-cfg 'bot-no))
          (T (ljfc-cfg 'start-layer)))
      )
      ;; 区域扣除
      (setq deduct-polys
        (if (= (ljfc-cfg 'deduct) 1)
          (ljfc-get-deduct-polys (ljfc-cfg 'deduct-layer))
          nil)
      )
      ;; 分区层带 → 计算层 → 编号
      (setq bands (ljfc-build-bands ytop ybot))
      (setq layers (ljfc-compute-layers verts bands deduct-polys))
      (setq layers (ljfc-number-layers layers start-no))

      ;; 绘制
      (if (= (ljfc-cfg 'do-draw) 1)
        (progn
          (ljfc-ensure-layer (ljfc-cfg 'layer-line) (ljfc-cfg 'c93))
          (ljfc-draw-lines layers (ljfc-cfg 'layer-line))
        )
      )
      ;; 填筑范围线（顶面线）
      (if (= (ljfc-cfg 'do-range) 1)
        (progn
          (ljfc-ensure-layer "LJFC-RANGE" 8)
          (ljfc-draw-range top-verts "LJFC-RANGE")
        )
      )
      ;; 标注
      (if (= (ljfc-cfg 'do-annotate) 1)
        (progn
          (ljfc-ensure-layer (ljfc-cfg 'layer-text) (ljfc-cfg 'text-color))
          (ljfc-annotate layers (ljfc-cfg 'layer-text) station)
        )
      )
      (setq results (list station layers verts cx))
      ;; 诊断：地面线有无、中桩来源、层数——便于定位"不画线"问题
      (princ (strcat "\n  [" station "] 地面线:"
                     (if ground-verts "已识别" "未识别(用顶面闭合)")
                     " 中桩:" (if midx "中线" "顶面均值")
                     " 顶点:" (itoa (length verts))
                     " 层:" (itoa (length layers))
                     " 面积:"
                     (ljfc-fmt (apply '+ (mapcar '(lambda (L) (nth 5 L)) layers))
                               (ljfc-cfg 'dec-area) (ljfc-cfg 'nozero)) " m2"))
      (if (= (length layers) 0)
        (princ "\n    [警告] 层数为0：检查层厚配置与顶面线是否为闭合断面")
      )
    )
    (princ "\n  [警告] 断面顶点不足，已跳过")
  )
  results
)

;;; ==================== 主命令 ====================
(defun C:LJFC (/ ss i sec results res total top-layer)
  (princ "\n=== 路基分层 V7.2（QTools 操作复刻）===")
  (if (not (ljfc-dialog))
    (princ "\n  已取消。")
    (progn
      ;; ①识别设计顶面多段线：按顶面图层过滤，否则框选
      (setq top-layer (ljfc-trim (ljfc-cfg 'top-layer)))
      (if (/= top-layer "")
        (setq ss (ssget "X" (list '(0 . "LWPOLYLINE,POLYLINE") (cons 8 top-layer))))
        (setq ss (ssget '((0 . "LWPOLYLINE,POLYLINE"))))
      )
      (if (null ss)
        (princ "\n  未识别到断面，请检查顶面线图层或框选断面。")
        (progn
          ;; 按 ①②③④ 顺序识别断面
          (setq results nil total 0 i 0)
          (foreach sec (ljfc-recognize-sections ss)
            (setq res (ljfc-process-section sec i))
            (if res (setq results (cons res results)))
            (setq i (1+ i))
          )
          (setq results (reverse results))
          (if (= (ljfc-cfg 'do-export) 1)
            (if results (ljfc-export-all results))
          )
          (if results
            (progn
              (setq total (apply '+ (mapcar
                '(lambda (r) (apply '+ (mapcar '(lambda (L) (nth 5 L)) (cadr r)))) results)))
              (princ (strcat "\n  完成：共 " (itoa (length results)) " 个断面，总面积 "
                             (ljfc-fmt total (ljfc-cfg 'dec-area) (ljfc-cfg 'nozero)) " m2"))
            )
            (princ "\n  未生成有效分层，请检查断面识别结果。")
          )
        )
      )
    )
  )
  (princ)
)

;;; DM 快捷键（与 QTools 一致）
(defun C:DM () (C:LJFC))

(princ "\n路基分层 V7.2 已加载。命令：LJFC 或 DM")
(princ)
