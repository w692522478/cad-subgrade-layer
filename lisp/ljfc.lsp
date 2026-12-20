;;; ============================================================
;;; LJFC.LSP —— 路基横断面分层插件 V8.6（分层工具3.0/3.3 界面 + 2.0参照线分层流程）
;;; 命令：LJFC 或 DM
;;; 界面/操作与「横断面路基分层3.3」一致：
;;;   分层线设置 → 数据导出设置 → 画分层线/参照线分层/提取数据/出资料
;;;   新增：93区自定义分层（半角逗号分隔 cm 层厚序列）
;;;   参照线分层（复刻 2.0 视频）：横断面线→原地面线→路中参照点→参照标准分层线→基准点
;;; 依赖：同目录 ljfc.dcl
;;; ============================================================

(vl-load-com)

;;; 版本变量（供 acaddoc / 现场排查确认实际加载到的版本）
(setq *ljfc-version* "V8.6")

;;; ---------- 全局配置 ----------
(setq *ljfc-cfg*
  (list
    (cons 'mode         1)
    ;; 分区默认层厚（m）——与断面参考图一致：96区4层红 / 94区3层蓝 / 93区绿
    (cons 'z96          "0.2+0.2+0.2+0.2")
    (cons 'z95          "")
    (cons 'z94          "0.23+0.23+0.24")
    (cons 'z93          "0.25")
    (cons 'c96          1)
    (cons 'c95          6)
    (cons 'c94          5)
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
    ;; V7.2 识别/扣除（保留在二级设置里）
    (cons 'batch        1)
    (cons 'multi-mode   0)
    (cons 'deduct       0)    ; 区域扣除默认关闭（避免自动裁剪分层线）
    (cons 'deduct-layer "挡墙块")
    (cons 'top-layer    "")
    (cons 'ground-layer "")
    (cons 'elev-layer   "")
    (cons 'sta-layer    "")
    (cons 'mid-layer    "")
    (cons 'sta-radius   15.0)
    (cons 'random       0)
    (cons 'rand-min     0.25)
    (cons 'rand-max     0.3)
    (cons 'lno-mode     0)
    (cons 'top-no       20)
    (cons 'bot-no       1)
    (cons 'modify93     0)
    (cons 'first-top    nil)
    (cons 'first-bot    nil)
    (cons 'first-no     1)
    ;; V8.0 分层工具3.0/3.3 界面参数
    (cons 'slope-mode   1)      ; 1=横坡双面坡 2=横坡单面坡
    (cons 'slope-l      -2.0)   ; 左幅坡度
    (cons 'slope-r      -2.0)   ; 右幅坡度
    (cons 'plot-x       1.0)    ; 横向比例
    (cons 'plot-y       1.0)    ; 纵向比例
    (cons 'z93cm        25.0)   ; 93区层厚(cm)
    (cons 'struct       0.68)   ; 需扣除的路面结构层厚(m)，分层从路基顶开始
    (cons 'custom96     0)
    (cons 'c96-list     "20,20,20,20")
    (cons 'custom94     0)
    (cons 'c94-list     "23,23,24")
    (cons 'custom93     1)      ; ★ 93区自定义分层开关（默认开启，与 DCL 勾选状态一致）
    (cons 'c93-list     "25,25,25,25")  ; ★ 93区自定义层厚序列(cm)
    (cons 'midoff-on    1)      ; 参照距路中偏距开关
    (cons 'midoff       0.0)    ; 参照距路中偏距（左负右正）
    (cons 'keepref      1)      ; 保存参照线对象
    (cons 'uniform      0)      ; 统一层厚分层：所有分区按93区层厚
    (cons 'zone-export  0)      ; 数据导出区：0所有 1=96 2=94 3=93
    (cons 'max93        0)      ; 本段落93区最大层数，0=不限
    (cons 'singlepick   0)      ; 单选方式选择分层线
    (cons 'bylayer      1)      ; 图层为分层线（按区建图层）
    (cons 'run-mode     0)      ; 0画分层线 1参照线分层 2提取数据 3出资料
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

;;; ---------- 自定义层厚序列（cm，半角逗号分隔） ----------
;;; "20,20,20,20" -> (0.2 0.2 0.2 0.2)
;;; "25*4+20"     -> (0.25 0.25 0.25 0.25 0.2)  支持乘数写法
;;; 全角逗号也兼容，避免中英文输入法混用导致解析为空
(defun ljfc-cm-to-plus (s / i ch out)
  (setq out "" i 1)
  (while (<= i (strlen s))
    (setq ch (substr s i 1))
    (if (or (= ch ",") (= ch "，") (= ch ";") (= ch "；") (= ch " "))
      (setq out (strcat out "+"))
      (setq out (strcat out ch))
    )
    (setq i (1+ i))
  )
  out
)

(defun ljfc-parse-cm (s / out)
  (setq out
    (mapcar '(lambda (v) (/ v 100.0))
            (ljfc-parse-thicks (ljfc-cm-to-plus s)))
  )
  out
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
;;; V8.0：支持结构层厚扣除、96/94/93 区自定义 cm 层厚序列、
;;;       统一层厚分层、93区最大层数限制
(defun ljfc-build-bands (y-top y-bot / bands y t96 t95 t94 t93 c96 c95 c94 c93
                         l96 l95 l94 l93 seq thick d struct uniform max93 n93 last93)
  (setq y y-top bands nil
        t96 (ljfc-cfg 'z96) t95 (ljfc-cfg 'z95)
        t94 (ljfc-cfg 'z94) t93 (ljfc-cfg 'z93)
        c96 (ljfc-cfg 'c96) c95 (ljfc-cfg 'c95)
        c94 (ljfc-cfg 'c94) c93 (ljfc-cfg 'c93)
        struct (ljfc-cfg 'struct)
        uniform (ljfc-cfg 'uniform)
        max93 (ljfc-cfg 'max93)
  )
  ;; 结构层厚 = 需要扣除的路面结构层厚度，分层从路基顶开始
  (if (and struct (> struct 1e-9))
    (setq y (if (> (- y struct) y-bot) (- y struct) y-bot))
  )
  ;; 各区层厚序列（m）；自定义开关打开时用 cm 序列
  (setq l96 (if (= (ljfc-cfg 'custom96) 1)
              (ljfc-parse-cm (ljfc-cfg 'c96-list))
              (ljfc-parse-thicks t96))
        l95 (ljfc-parse-thicks t95)
        l94 (if (= (ljfc-cfg 'custom94) 1)
              (ljfc-parse-cm (ljfc-cfg 'c94-list))
              (ljfc-parse-thicks t94))
        ;; ★ 93区自定义分层
        l93 (if (= (ljfc-cfg 'custom93) 1)
              (ljfc-parse-cm (ljfc-cfg 'c93-list))
              nil)
  )
  ;; 统一层厚分层：所有分区按 93 区层厚分层
  (if (= uniform 1) (setq l96 nil l95 nil l94 nil l93 nil))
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
  ;; 93 区：自定义序列优先，序列用完按末层厚续分；否则按 93区层厚 重复
  (setq thick (car (ljfc-parse-thicks t93)))
  (if (null thick)
    (setq thick (/ (if (ljfc-cfg 'z93cm) (ljfc-cfg 'z93cm) 25.0) 100.0))
  )
  (if (<= thick 1e-9) (setq thick 0.25))
  (setq seq l93 n93 0 last93 thick)
  (while (> (- y y-bot) 1e-9)
    (if seq
      (setq thick (car seq) last93 thick seq (cdr seq))
      (setq thick (if l93 last93 thick))
    )
    ;; 93区最大层数：最后一层自动补足到地面线，不留空隙
    (if (and (> max93 0) (>= n93 (1- max93)))
      (setq thick (- y y-bot))
    )
    (setq d (if (> thick (- y y-bot)) (- y y-bot) thick))
    (if (<= d 1e-9) (setq d (- y y-bot)))
    (setq bands (cons (list y (- y d) d 93 c93) bands))
    (setq y (- y d) n93 (1+ n93))
    (if (and (> max93 0) (>= n93 max93)) (setq y y-bot))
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
;;; 「图层为分层线」勾选时按区建图层 LJFC-LINE-96/94/93，便于按图层选取
(defun ljfc-draw-lines (layers lay / lyr segs seg lay2)
  (foreach lyr layers
    (setq segs (nth 12 lyr))
    (if (null segs)
      (setq segs (list (list (nth 6 lyr) (nth 7 lyr))))
    )
    (setq lay2 (if (= (ljfc-cfg 'bylayer) 1)
                 (strcat lay "-" (itoa (nth 10 lyr)))
                 lay)
    )
    (ljfc-ensure-layer lay2 (nth 11 lyr))
    (foreach seg segs
      (entmakex
        (list
          '(0 . "LINE")
          (cons 8 lay2)
          (cons 62 (nth 11 lyr))
          (list 10 (car seg) (nth 1 lyr) 0.0)
          (list 11 (cadr seg) (nth 1 lyr) 0.0)
        )
      )
    )
  )
)

;;; ---------- 参照线对象（保存参照线对象） ----------
(defun ljfc-draw-refline (cx ytop ybot / pad)
  (setq pad (* 0.06 (- ytop ybot)))
  (if (<= pad 0.0) (setq pad 0.5))
  (ljfc-ensure-layer "LJFC-REF" 8)
  (entmakex
    (list '(0 . "LINE") '(8 . "LJFC-REF") '(62 . 8) '(6 . "DASHED")
          (list 10 cx (+ ytop pad) 0.0)
          (list 11 cx (- ybot pad) 0.0))
  )
)

;;; ---------- 数据导出区过滤 ----------
;;; zone-export: 0=所有区 1=96区 2=94区 3=93区
(defun ljfc-filter-zone (layers / zm zs out lyr)
  (setq zm (ljfc-cfg 'zone-export))
  (if (= zm 0)
    layers
    (progn
      (setq zs (nth (1- zm) '(96 94 93)) out nil)
      (foreach lyr layers
        (if (= (nth 10 lyr) zs) (setq out (cons lyr out)))
      )
      (reverse out)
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
(defun ljfc-annotate (layers lay station yoff / lyr idx etop ebot area tx str
                      pad dec-e dec-a text-color text-h align zone)
  (setq idx 1
        pad (ljfc-cfg 'nozero)
        dec-e (ljfc-cfg 'dec-elev)
        dec-a (ljfc-cfg 'dec-area)
        text-color (ljfc-cfg 'text-color)
        text-h (ljfc-cfg 'text-h)
        align (ljfc-cfg 'align)
        yoff (if yoff yoff 0.0)
  )
  (foreach lyr layers
    (setq etop (nth 0 lyr) ebot (nth 1 lyr) area (nth 5 lyr)
          zone (nth 10 lyr)
          tx (/ (+ (nth 6 lyr) (nth 7 lyr)) 2.0)
          str (strcat
                (itoa zone) "区-" (itoa (nth 13 lyr)) "层"
                " H=" (ljfc-fmt (+ ebot yoff) dec-e pad)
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
;;; 支持：K6+700 / K6+700.00 / K7+480~K7+580（取区间起点）/ 6700 / 6700.00 / 6+700
(defun ljfc-leading-num (s / i n ch out)
  (setq i 1 n (strlen s) out "")
  (while (and (<= i n)
              (member (setq ch (substr s i 1))
                      '("0" "1" "2" "3" "4" "5" "6" "7" "8" "9" ".")))
    (setq out (strcat out ch) i (1+ i))
  )
  out
)
;;; 桩号米数格式化：固定 3 位小数后去掉尾零（不依赖 DIMZIN：整数串绝不截尾）
(defun ljfc-fmt-m (m / s)
  (setq s (rtos m 2 3))
  (if (vl-string-search "." s)
    (progn
      (while (and (> (strlen s) 0) (= (substr s (strlen s) 1) "0"))
        (setq s (substr s 1 (1- (strlen s))))
      )
      (if (and (> (strlen s) 0) (= (substr s (strlen s) 1) "."))
        (setq s (substr s 1 (1- (strlen s))))
      )
    )
  )
  (if (= s "") "0" s)
)
(defun ljfc-parse-station-text (txt / up idx kpart mpart km m plain)
  (setq up (strcase (ljfc-trim txt)))
  (setq idx (vl-string-search "+" up))
  (cond
    ;; 带 + 号：K6+700 / 6+700 / K7+480~K7+580（"+" 后截到非数字为止）
    ;; 注：vl-string-search 返回 0 基下标，"+" 前的字符数 = idx
    (idx
      (setq kpart (substr up 1 idx)
            mpart (ljfc-leading-num (substr up (+ idx 2)))
            km (ljfc-num (vl-string-subst "" "K" kpart))
            m (ljfc-num mpart)
      )
      (if (and km m (>= (strlen mpart) 1))
        (strcat "K" (itoa (fix km)) "+" (ljfc-fmt-m m))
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
          (strcat "K" (itoa km) "+" (ljfc-fmt-m m))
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
        (list (cons 0 (if typ-filter typ-filter "LINE,LWPOLYLINE,POLYLINE"))
              (cons 8 layer))))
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
                          gr score radius lay good)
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
            (if (and gv (>= (length gv) 2)
                     (ljfc-x-monotone gv)
                     (not (ljfc-ref-is-comb gv))
                     (ljfc-xrange-overlap top-range (ljfc-xrange gv) radius))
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
                  lay (cdr (assoc 8 (entget e)))
                  gv (if (not (ljfc-own-layer-p lay)) (ljfc-get-vertices e))
            )
            ;; 排除插件自身图层、梳状参照线、x 折返的非地形线
            (setq good (and gv (>= (length gv) 2)
                            (ljfc-x-monotone gv)
                            (not (ljfc-ref-is-comb gv))))
            (if good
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

;;; ③识别设计顶标高：从断面上方文字读取高程
;;; 只接收纯数字高程文字；跳过桩号（含 + / K / ~）、区层标注等非高程文字。
;;; 多个数字文字时：优先与图面顶面 Y 接近者（同一基准），否则取第一个。
(defun ljfc-find-design-elev (verts / xs ys xmin xmax ymin ymax ss i e txt v
                              radius lyr-filter up best best-d ymax)
  (setq xs (mapcar 'car verts) ys (mapcar 'cadr verts)
        xmin (apply 'min xs) xmax (apply 'max xs)
        ymin (apply 'min ys) ymax (apply 'max ys)
        radius (if (ljfc-cfg 'sta-radius) (ljfc-cfg 'sta-radius) 15.0)
        lyr-filter (ljfc-trim (ljfc-cfg 'elev-layer))
        best nil best-d nil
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
      (while (< i (sslength ss))
        (setq e (ssname ss i)
              txt (ljfc-trim (cdr (assoc 1 (entget e))))
              up (strcase txt)
              v nil
        )
        ;; 排除桩号/标注类文字：含 + ~ = 空格 或含中文/字母
        (if (and (/= txt "")
                 (not (vl-string-search "+" txt))
                 (not (vl-string-search "~" txt))
                 (not (vl-string-search "=" txt))
                 (not (vl-string-search " " txt))
                 (not (vl-string-search "区" txt))
                 (not (vl-string-search "层" txt))
                 (not (vl-string-search "K" up)))
          (progn
            (setq v (ljfc-num txt))
            (if v
              (progn
                (setq v (float v))
                (if (or (null best) (< (abs (- v ymax)) best-d))
                  (setq best v best-d (abs (- v ymax)))
                )
              )
            )
          )
        )
        (setq i (1+ i))
      )
    )
  )
  best
)

;;; ---------- 自身生成对象过滤（防止插件产物被再次当作断面/地面线） ----------
;;; 分层线、参照线(LJFC-REF 梳状多段线)、标注、填筑范围线都是插件自己画进图里的；
;;; 若再次被框选/误点成「横断面线」或「原地面线」，会把上次的短线段当成断面边界，
;;; 越跑越短（自锁死循环）。所有识别/拾取入口统一排除这些图层。
(defun ljfc-own-layer-p (lay / ll)
  (if (or (null lay) (= lay ""))
    nil
    (progn
      (setq ll (strcase (vl-string-trim " \t\r\n" lay)))
      (or (wcmatch ll "LJFC*")
          ;; 旧版/第三方路基分层软件生成的分层线图层，同样不是断面轮廓
          (= ll "分层线")
          (= ll (strcase (ljfc-trim (ljfc-cfg 'layer-line))))
          (= ll (strcase (ljfc-trim (ljfc-cfg 'layer-text)))))
    )
  )
)

;;; 顶点 X 是否沿多段线单调（不折返）：地形/地面线应为单值线，梳状参照线会正负交替
(defun ljfc-x-monotone (verts / n i a b d ok haspos hasneg)
  (setq ok T n (length verts) i 0)
  (while (and ok (< i (1- n)))
    (setq a (car (nth i verts)) b (car (nth (1+ i) verts)) d (- b a))
    (cond
      ((> d 1e-6) (if hasneg (setq ok nil) (setq haspos T)))
      ((< d -1e-6) (if haspos (setq ok nil) (setq hasneg T)))
    )
    (setq i (1+ i))
  )
  ok
)

;;; 判断实体能否作为断面轮廓：非插件图层、≥3 顶点、非梳状参照线、
;;; 且包围盒有一定尺寸（过滤高程三角符号等小标记，宽≥1m 且高≥0.3m）
(defun ljfc-section-candidate-p (e / ed lay tv xs ys)
  (if (and e (setq ed (entget e)) (member (cdr (assoc 0 ed)) '("LWPOLYLINE" "POLYLINE")))
    (progn
      (setq lay (cdr (assoc 8 ed))
            tv (if (not (ljfc-own-layer-p lay)) (ljfc-get-vertices e)))
      (if (and tv (>= (length tv) 3) (not (ljfc-ref-is-comb tv)))
        (progn
          (setq xs (mapcar 'car tv) ys (mapcar 'cadr tv))
          (if (and (>= (- (apply 'max xs) (apply 'min xs)) 1.0)
                   (>= (- (apply 'max ys) (apply 'min ys)) 0.3))
            tv
            nil
          )
        )
      )
    )
    nil
  )
)

;;; 过滤断面选择集：去掉插件自身图层、少于3个顶点的线、梳状参照线、小标记
(defun ljfc-filter-section-ss (ss / i e out)
  (setq out (ssadd) i 0)
  (if ss
    (repeat (sslength ss)
      (setq e (ssname ss i))
      (if (ljfc-section-candidate-p e) (ssadd e out))
      (setq i (1+ i))
    )
  )
  out
)

;;; 合并设计顶面线 + 原地面线为闭合断面顶点
;;; 顶面线正序 + 地面线反序，构成填筑区边界；
;;; 地面线必须沿 x 单调（地形线），否则视为误选（如梳状参照线），忽略地面线只用顶面线。
(defun ljfc-merge-section (top-verts ground-verts / gx sorted)
  (if (and ground-verts (>= (length ground-verts) 2) (ljfc-x-monotone ground-verts))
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
(defun ljfc-recognize-sections (ss / i e ed lay tv gv elev station midx closed out tl)
  (setq out nil i 0
        tl (ljfc-trim (ljfc-cfg 'top-layer))
  )
  (repeat (sslength ss)
    (setq e (ssname ss i)
          ed (entget e)
          tv (ljfc-section-candidate-p e)
          ;; 闭合轮廓多段线：边界本身包含地面线，诊断信息据实显示
          closed (and ed (logand 1 (cdr (assoc 70 ed))))
    )
    (if tv
      (progn
        ;; ②地面线
        (setq gv (ljfc-match-ground tv))
        ;; ③设计顶标高
        (setq elev (ljfc-find-design-elev tv))
        ;; ④里程桩号
        (setq station (ljfc-find-station tv))
        ;; ⑤道路中线（中桩 X，偏距基准）
        (setq midx (ljfc-find-center-x tv))
        (setq out (cons (list tv gv elev station midx closed) out))
      )
    )
    (setq i (1+ i))
  )
  (reverse out)
)

;;; ---------- 桩号识别：断面附近文字 ----------
;;; 桩号文字优先：含 "+" 或以 K/DK/DYK 开头（如 K7+480~K7+580）；
;;; 纯数字文字（容易被高程标注如 3678.51 误命中）只作次选。
(defun ljfc-find-station (verts / xs ys xmin xmax ymin ymax ss i e txt found
                          radius lyr-filter res up score found-score)
  (setq xs (mapcar 'car verts) ys (mapcar 'cadr verts)
        xmin (apply 'min xs) xmax (apply 'max xs)
        ymin (apply 'min ys) ymax (apply 'max ys)
        radius (if (ljfc-cfg 'sta-radius) (ljfc-cfg 'sta-radius) 15.0)
        found nil found-score nil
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
      (while (< i (sslength ss))
        (setq e (ssname ss i)
              txt (ljfc-trim (cdr (assoc 1 (entget e))))
              res (ljfc-parse-station-text txt)
        )
        (if res
          (progn
            (setq up (strcase txt)
                  score (if (or (vl-string-search "+" txt)
                                (wcmatch up "K*,DK*,DYK*"))
                          0 1))
            (if (or (null found) (< score found-score))
              (setq found res found-score score)
            )
          )
        )
        (setq i (1+ i))
      )
    )
  )
  found
)

;;; ---------- 区域扣除：从挡墙图层读取闭合多段线 ----------
(defun ljfc-get-deduct-polys (layer xmin xmax ymin ymax / ss i e verts out
                              use-bbox pxmin pxmax pymin pymax xs ys)
  (setq out nil layer (ljfc-trim layer)
        use-bbox (and xmin xmax ymin ymax))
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
              (progn
                (setq pxmin nil)
                (if use-bbox
                  (progn
                    (setq xs (mapcar 'car verts) ys (mapcar 'cadr verts)
                          pxmin (apply 'min xs) pxmax (apply 'max xs)
                          pymin (apply 'min ys) pymax (apply 'max ys))
                  )
                )
                ;; 只取与当前断面范围相交的扣除块，避免其它断面/图块误裁剪
                (if (or (not use-bbox)
                        (and (<= pxmin (+ xmax 1e-6)) (>= pxmax (- xmin 1e-6))
                             (<= pymin (+ ymax 1e-6)) (>= pymax (- ymin 1e-6))))
                  (setq out (cons verts out))
                )
              )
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
      (strcat "K" (itoa (fix km)) "+" (ljfc-fmt-m m))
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
;;; 指定中线图层时只在该图层找；未指定（默认）时全图找近竖直的线，
;;; 要求落在断面 X 范围内、竖向范围与断面相交，排除插件自身图层；
;;; 取最接近断面顶面中点的那条线的 X。识别不到返回 nil（回退顶面均值）。
(defun ljfc-find-center-x (top-verts / ml ss i e ed typ lay verts xs ys
                           xmin xmax ymin ymax cx-mid best best-dist d p
                           lx1 lx2 ly1 ly2 pvx pvy)
  (setq ml (ljfc-trim (ljfc-cfg 'mid-layer)))
  (setq xs (mapcar 'car top-verts) ys (mapcar 'cadr top-verts)
        xmin (apply 'min xs) xmax (apply 'max xs)
        ymin (apply 'min ys) ymax (apply 'max ys)
        cx-mid (/ (+ xmin xmax) 2.0)
        best nil best-dist nil
  )
  (if (and (/= ml "") (tblsearch "LAYER" ml))
    ;; 按图层取直线与多段线
    (setq ss (ssget "X" (list '(0 . "LINE,LWPOLYLINE,POLYLINE") (cons 8 ml))))
    ;; 未指定中线图层：全图搜索（后面排除插件自身图层与非竖直对象）
    (setq ss (ssget "X" '((0 . "LINE,LWPOLYLINE,POLYLINE"))))
  )
  (if ss
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) ed (entget e)
              typ (cdr (assoc 0 ed)) lay (cdr (assoc 8 ed)) p nil)
        (if (not (ljfc-own-layer-p lay))
          (cond
            ((= typ "LINE")
              ;; 只认近竖直线：两端 X 差小于两端 Y 差，且竖向与断面范围相交
              ;; 关键：组码 10/11 可能是标量(X)或点(x y z)，统一用健壮提取
              (setq verts (list (ljfc-pt10 ed) (ljfc-pt11 ed)))
              (if (and (car verts) (cadr verts))
                (progn
                  (setq lx1 (car (car verts)) ly1 (cadr (car verts))
                        lx2 (car (cadr verts)) ly2 (cadr (cadr verts)))
                  (if (and (<= (ljfc-abs (- lx1 lx2)) (ljfc-abs (- ly1 ly2)))
                           (<= (min ly1 ly2) (+ ymax 1e-6))
                           (>= (max ly1 ly2) (- ymin 1e-6)))
                    (setq p (list (/ (+ lx1 lx2) 2.0) (/ (+ ly1 ly2) 2.0)))
                  )
                )
              )
            )
            ((or (= typ "LWPOLYLINE") (= typ "POLYLINE"))
              ;; 多段线中线：x 方向近乎竖直（宽度 ≤ 0.05m）且竖向与断面相交
              (setq verts (ljfc-get-vertices e))
              (if (and verts (>= (length verts) 2)
                       (not (ljfc-ref-is-comb verts)))
                (progn
                  (setq pvx (mapcar 'car verts) pvy (mapcar 'cadr verts))
                  (if (and (<= (- (apply 'max pvx) (apply 'min pvx)) 0.05)
                           (<= (apply 'min pvy) (+ ymax 1e-6))
                           (>= (apply 'max pvy) (- ymin 1e-6)))
                    (setq p (list (car (nth 0 verts)) (cadr (nth 0 verts))))
                  )
                )
              )
            )
            (T (setq p nil))
          )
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
                        pad dec-o dec-e dec-c dec-a f ys factor yoff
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
        (setq sta (car res) layers (cadr res)
              yoff (if (nth 4 res) (nth 4 res) 0.0))
        (foreach lyr layers
          (ljfc-write-line fp
            (list sta
              (strcat (itoa (nth 10 lyr)) "区")
              (itoa (nth 13 lyr))
              (ljfc-fmt (nth 2 lyr) dec-e pad)
              (ljfc-fmt (+ (nth 0 lyr) yoff) dec-e pad)
              (ljfc-fmt (+ (nth 1 lyr) yoff) dec-e pad)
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
        (setq sta (car res) layers (cadr res) verts (caddr res) cx (cadddr res)
              yoff (if (nth 4 res) (nth 4 res) 0.0))
        (foreach lyr layers
          (setq pts (ljfc-extract-points lyr verts cx
                      (if (= (ljfc-cfg 'mode) 2) 1 0)))
          (foreach p pts
            (ljfc-write-line fp
              (list sta
                (itoa (nth 13 lyr))
                (car p)
                (ljfc-fmt (- (cadr p) cx) dec-o pad)
                (ljfc-fmt (+ (caddr p) yoff) dec-e pad)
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
        (setq sta (car res) layers (cadr res)
              yoff (if (nth 4 res) (nth 4 res) 0.0))
        (foreach lyr layers
          (ljfc-write-line fp
            (list (itoa (nth 13 lyr)) sta (strcat (itoa (nth 10 lyr)) "区")
              (ljfc-fmt (+ (nth 0 lyr) yoff) dec-e pad)
              (ljfc-fmt (+ (nth 1 lyr) yoff) dec-e pad)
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
        (setq sta (car res) layers (cadr res)
              yoff (if (nth 4 res) (nth 4 res) 0.0))
        (foreach lyr layers
          (ljfc-write-line fp
            (list sta (itoa (nth 13 lyr)) (strcat (itoa (nth 10 lyr)) "区")
              (ljfc-fmt (+ (nth 0 lyr) yoff) dec-e pad)
              (ljfc-fmt (+ (nth 1 lyr) yoff) dec-e pad)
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
        (setq sta (car res) layers (cadr res) verts (caddr res)
              yoff (if (nth 4 res) (nth 4 res) 0.0))
        (setq ys (mapcar 'cadr verts))
        (ljfc-write-line fp
          (list sta (itoa (length verts))
            (ljfc-fmt (+ (apply 'max ys) yoff) dec-e pad)
            (ljfc-fmt (+ (apply 'min ys) yoff) dec-e pad)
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
            (setq sta (car res) layers (cadr res) verts (caddr res) cx (cadddr res)
                  yoff (if (nth 4 res) (nth 4 res) 0.0))
            (foreach lyr layers
              (setq pts (ljfc-extract-points lyr verts cx
                          (if (= (ljfc-cfg 'mode) 2) 1 0)))
              (foreach p pts
                (ljfc-write-line fp
                  (list sta (itoa (nth 13 lyr)) (car p)
                    (ljfc-fmt (- (cadr p) cx) dec-o pad)
                    (ljfc-fmt (* (cadr p) factor) dec-c pad)
                    (ljfc-fmt (* (caddr p) factor) dec-c pad)
                    (ljfc-fmt (+ (caddr p) yoff) dec-e pad)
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
        (setq sta (car res) layers (cadr res) cx (cadddr res)
              yoff (if (nth 4 res) (nth 4 res) 0.0))
        (setq lyr-sorted (vl-sort layers
          '(lambda (a b) (> (nth 0 a) (nth 0 b)))))  ; 顶→底排序
        (setq total (length lyr-sorted) seq 0)
        (foreach lyr lyr-sorted
          (setq seq (1+ seq)
                zone (nth 10 lyr)
                no (- total (1- seq))                ; 顶层=总层数，底层=1
                thick (nth 2 lyr)
                elev (+ (nth 0 lyr) yoff)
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

(defun ljfc-load-main ()
  ;; 横坡
  (set_tile "rb_slope2" (if (= (ljfc-cfg 'slope-mode) 1) "1" "0"))
  (set_tile "rb_slope1" (if (= (ljfc-cfg 'slope-mode) 2) "1" "0"))
  (ljfc-set-tile "t_slope_l" (ljfc-fmt (ljfc-cfg 'slope-l) 2 0))
  (ljfc-set-tile "t_slope_r" (ljfc-fmt (ljfc-cfg 'slope-r) 2 0))
  (ljfc-set-tile "t_scale_x" (ljfc-fmt (ljfc-cfg 'plot-x) 4 0))
  (ljfc-set-tile "t_scale_y" (ljfc-fmt (ljfc-cfg 'plot-y) 4 0))
  ;; 93区层厚 / 结构层厚
  (ljfc-set-tile "t93cm" (ljfc-fmt (ljfc-cfg 'z93cm) 2 0))
  (ljfc-set-tile "t_struct" (ljfc-fmt (ljfc-cfg 'struct) 3 0))
  ;; 自定义 96/94/93 区层厚（cm，半角逗号分隔）
  (set_tile "cb_c96" (itoa (ljfc-cfg 'custom96)))
  (ljfc-set-tile "t_c96" (ljfc-cfg 'c96-list))
  (set_tile "cb_c94" (itoa (ljfc-cfg 'custom94)))
  (ljfc-set-tile "t_c94" (ljfc-cfg 'c94-list))
  (set_tile "cb_c93" (itoa (ljfc-cfg 'custom93)))
  (ljfc-set-tile "t_c93" (ljfc-cfg 'c93-list))
  ;; 参照偏距 / 参照线 / 统一层厚
  (set_tile "cb_midoff" (itoa (ljfc-cfg 'midoff-on)))
  (ljfc-set-tile "t_midoff" (ljfc-fmt (ljfc-cfg 'midoff) 3 0))
  (set_tile "cb_keepref" (itoa (ljfc-cfg 'keepref)))
  (set_tile "cb_uniform" (itoa (ljfc-cfg 'uniform)))
  ;; 数据导出设置
  (set_tile "rb_zone_all" (if (= (ljfc-cfg 'zone-export) 0) "1" "0"))
  (set_tile "rb_zone_96"  (if (= (ljfc-cfg 'zone-export) 1) "1" "0"))
  (set_tile "rb_zone_94"  (if (= (ljfc-cfg 'zone-export) 2) "1" "0"))
  (set_tile "rb_zone_93"  (if (= (ljfc-cfg 'zone-export) 3) "1" "0"))
  (ljfc-set-tile "t_max93" (if (> (ljfc-cfg 'max93) 0)
                             (itoa (ljfc-cfg 'max93)) ""))
  (set_tile "cb_singlepick" (itoa (ljfc-cfg 'singlepick)))
  (set_tile "cb_bylayer"    (itoa (ljfc-cfg 'bylayer)))
)

(defun ljfc-read-main (/ v cm)
  (ljfc-cfg-set 'slope-mode (if (= (get_tile "rb_slope1") "1") 2 1))
  (setq v (ljfc-num (get_tile "t_slope_l")))
  (if v (ljfc-cfg-set 'slope-l v))
  (setq v (ljfc-num (get_tile "t_slope_r")))
  (if v (ljfc-cfg-set 'slope-r v))
  (setq v (ljfc-num (get_tile "t_scale_x")))
  (if (and v (> v 1e-9)) (ljfc-cfg-set 'plot-x v))
  (setq v (ljfc-num (get_tile "t_scale_y")))
  (if (and v (> v 1e-9)) (ljfc-cfg-set 'plot-y v))
  ;; 93区层厚 cm -> m
  (setq cm (ljfc-num (get_tile "t93cm")))
  (if (and cm (> cm 1e-9))
    (progn
      (ljfc-cfg-set 'z93cm cm)
      (ljfc-cfg-set 'z93 (rtos (/ cm 100.0) 2 4))
    )
  )
  (setq v (ljfc-num (get_tile "t_struct")))
  (if (and v (>= v 0.0)) (ljfc-cfg-set 'struct v))
  ;; 自定义层厚序列
  (ljfc-cfg-set 'custom96 (atoi (get_tile "cb_c96")))
  (ljfc-cfg-set 'c96-list (ljfc-trim (get_tile "t_c96")))
  (ljfc-cfg-set 'custom94 (atoi (get_tile "cb_c94")))
  (ljfc-cfg-set 'c94-list (ljfc-trim (get_tile "t_c94")))
  (ljfc-cfg-set 'custom93 (atoi (get_tile "cb_c93")))
  (ljfc-cfg-set 'c93-list (ljfc-trim (get_tile "t_c93")))
  ;; 自定义93区开启但序列为空时给出命令行提示，并回落到93区层厚
  (if (and (= (ljfc-cfg 'custom93) 1)
           (null (ljfc-parse-cm (ljfc-cfg 'c93-list))))
    (progn
      (princ "\n  [提示] 自定义93区层厚序列为空，已按 93区层厚 均分。")
      (ljfc-cfg-set 'custom93 0)
    )
  )
  ;; 参照偏距 / 参照线 / 统一层厚
  (ljfc-cfg-set 'midoff-on (atoi (get_tile "cb_midoff")))
  (setq v (ljfc-num (get_tile "t_midoff")))
  (if v (ljfc-cfg-set 'midoff v))
  (ljfc-cfg-set 'keepref (atoi (get_tile "cb_keepref")))
  (ljfc-cfg-set 'uniform (atoi (get_tile "cb_uniform")))
  ;; 数据导出设置
  (ljfc-cfg-set 'zone-export
    (cond
      ((= (get_tile "rb_zone_96") "1") 1)
      ((= (get_tile "rb_zone_94") "1") 2)
      ((= (get_tile "rb_zone_93") "1") 3)
      (T 0)
    )
  )
  (setq v (ljfc-int (get_tile "t_max93") 0))
  (ljfc-cfg-set 'max93 (if (> v 0) v 0))
  (ljfc-cfg-set 'singlepick (atoi (get_tile "cb_singlepick")))
  (ljfc-cfg-set 'bylayer    (atoi (get_tile "cb_bylayer")))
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
      (cons 'mode 1) (cons 'z96 "0.2+0.2+0.2+0.2") (cons 'z95 "")
      (cons 'z94 "0.23+0.23+0.24") (cons 'z93 "0.25")
      (cons 'c96 1) (cons 'c95 6) (cons 'c94 5) (cons 'c93 3)
      (cons 'align 1) (cons 'text-color 4)
      (cons 'scale-x 1000.0) (cons 'scale-y 1000.0)
      (cons 'dec-off 3) (cons 'dec-elev 3) (cons 'start-layer 1)
      (cons 'sta-start 0.0) (cons 'dec-coord 3) (cons 'dec-area 3)
      (cons 'do-range 1) (cons 'do-coord 1) (cons 'do-area 1)
      (cons 'append 0) (cons 'midang 1) (cons 'nozero 1)
      (cons 'station "K0+000") (cons 'step 20.0) (cons 'outdir "")
      (cons 'layer-line "LJFC-LINE") (cons 'layer-text "LJFC-TEXT")
      (cons 'text-h 0.3) (cons 'do-draw 1) (cons 'do-annotate 1) (cons 'do-export 1)
      (cons 'batch 1) (cons 'multi-mode 0) (cons 'deduct 0) (cons 'deduct-layer "挡墙块")
      (cons 'top-layer "") (cons 'ground-layer "") (cons 'elev-layer "") (cons 'sta-layer "")
      (cons 'mid-layer "") (cons 'sta-radius 15.0)
      (cons 'random 0) (cons 'rand-min 0.25) (cons 'rand-max 0.3)
      (cons 'lno-mode 0) (cons 'top-no 20) (cons 'bot-no 1) (cons 'modify93 0)
      (cons 'first-top nil) (cons 'first-bot nil) (cons 'first-no 1)
      ;; V8.0
      (cons 'slope-mode 1) (cons 'slope-l -2.0) (cons 'slope-r -2.0)
      (cons 'plot-x 1.0) (cons 'plot-y 1.0)
      (cons 'z93cm 25.0) (cons 'struct 0.68)
      (cons 'custom96 0) (cons 'c96-list "20,20,20,20")
      (cons 'custom94 0) (cons 'c94-list "23,23,24")
      (cons 'custom93 1) (cons 'c93-list "25,25,25,25")
      (cons 'midoff-on 1) (cons 'midoff 0.0)
      (cons 'keepref 1) (cons 'uniform 0)
      (cons 'zone-export 0) (cons 'max93 0)
      (cons 'singlepick 0) (cons 'bylayer 1) (cons 'run-mode 0)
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
            ;; 四个主功能按钮：先保存面板输入，再记录运行模式退出
            (action_tile "btn_draw"     "(ljfc-read-main) (ljfc-cfg-set 'run-mode 0) (done_dialog 1)")
            (action_tile "btn_ref"      "(ljfc-read-main) (ljfc-cfg-set 'run-mode 1) (done_dialog 1)")
            (action_tile "btn_extract"  "(ljfc-read-main) (ljfc-cfg-set 'run-mode 2) (done_dialog 1)")
            (action_tile "btn_data"     "(ljfc-read-main) (ljfc-cfg-set 'run-mode 3) (done_dialog 7)")
            ;; 底部最小「关闭」按钮（DCL 必须有 is_cancel 按钮，否则面板无法加载）
            (action_tile "cancel" "(done_dialog 0)")
            ;; 右上角 × 关闭 → start_dialog 返回 0
            (setq ret (start_dialog))
            (cond
              ((= ret 1) (setq ok T  go nil))
              ((= ret 7) (ljfc-dialog-sub-output dcl) (setq ok T go nil))
              ((= ret 0) (setq ok nil go nil))
              (t         (setq ok nil go nil))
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
(defun ljfc-process-section (sec idx / top-verts ground-verts elev station midx closed
                             verts ys ytop ybot bands layers cx deduct-polys
                             start-no results yoff)
  (setq top-verts (nth 0 sec)
        ground-verts (nth 1 sec)
        elev (nth 2 sec)
        station (nth 3 sec)
        midx (nth 4 sec)
        closed (nth 5 sec)
        yoff 0.0
  )
  (if (and top-verts (>= (length top-verts) 2))
    (progn
      ;; 合并顶面+地面为闭合断面
      (setq verts (ljfc-merge-section top-verts ground-verts))
      (setq ys (mapcar 'cadr verts)
            ytop (apply 'max ys)
            ybot (apply 'min ys)
      )
      ;; ③设计顶标高：文字高程与图面 Y 同一基准（相差 ≤2m）时覆盖顶面高程；
      ;; 图面 Y 为投影北坐标（如 3283923.6，高程文字 3678.51，差一个常数偏移）时：
      ;; 几何计算仍用图面 Y，仅把偏移量用于标注/导出的标高列，
      ;; 否则把 ytop 改成 3678 会小于 ybot 导致分层数为 0、一条线都画不出。
      (if elev
        (if (<= (abs (- elev ytop)) 2.0)
          (setq ytop elev)
          (setq yoff (- elev ytop))
        )
      )
      ;; 首层填筑设置：覆盖顶/底高程
      (if (ljfc-cfg 'first-top) (setq ytop (ljfc-cfg 'first-top)))
      (if (ljfc-cfg 'first-bot) (setq ybot (ljfc-cfg 'first-bot)))
      ;; ⑤中桩 X：优先用识别到的道路中线，否则回退顶面顶点均值
      (setq cx (if midx midx (ljfc-center-x top-verts)))
      ;; 横坡为单面坡且未识别中线时，中桩取顶面最左点
      (if (and (null midx) (= (ljfc-cfg 'slope-mode) 2))
        (setq cx (apply 'min (mapcar 'car top-verts)))
      )
      ;; 参照距路中偏距（左负右正）
      (if (= (ljfc-cfg 'midoff-on) 1)
        (setq cx (+ cx (if (ljfc-cfg 'midoff) (ljfc-cfg 'midoff) 0.0)))
      )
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
          (ljfc-get-deduct-polys (ljfc-cfg 'deduct-layer)
            (apply 'min (mapcar 'car verts)) (apply 'max (mapcar 'car verts))
            (apply 'min (mapcar 'cadr verts)) (apply 'max (mapcar 'cadr verts)))
          nil)
      )
      ;; 分区层带 → 计算层 → 编号
      (setq bands (ljfc-build-bands ytop ybot))
      (setq layers (ljfc-compute-layers verts bands deduct-polys))
      (setq layers (ljfc-number-layers layers start-no))

      ;; 绘制（提取数据/出资料模式只算不画）
      (if (and (= (ljfc-cfg 'do-draw) 1) (< (ljfc-cfg 'run-mode) 2))
        (progn
          (ljfc-ensure-layer (ljfc-cfg 'layer-line) (ljfc-cfg 'c93))
          (ljfc-draw-lines layers (ljfc-cfg 'layer-line))
        )
      )
      ;; 参照线对象（对应断面图中中桩位置虚线）
      (if (and (= (ljfc-cfg 'keepref) 1) (< (ljfc-cfg 'run-mode) 2))
        (ljfc-draw-refline cx ytop ybot)
      )
      ;; 填筑范围线（顶面线）
      (if (and (= (ljfc-cfg 'do-range) 1) (< (ljfc-cfg 'run-mode) 2))
        (progn
          (ljfc-ensure-layer "LJFC-RANGE" 8)
          (ljfc-draw-range top-verts "LJFC-RANGE")
        )
      )
      ;; 标注
      (if (and (= (ljfc-cfg 'do-annotate) 1) (< (ljfc-cfg 'run-mode) 2))
        (progn
          (ljfc-ensure-layer (ljfc-cfg 'layer-text) (ljfc-cfg 'text-color))
          (ljfc-annotate layers (ljfc-cfg 'layer-text) station yoff)
        )
      )
      (setq results (list station layers verts cx yoff))
      ;; 诊断：地面线有无、中桩来源、层数——便于定位"不画线"问题
      (princ (strcat "\n  [" station "] 地面线:"
                     (cond (ground-verts "已识别")
                           (closed "已识别(闭合轮廓)")
                           (T "未识别(用顶面闭合)"))
                     " 中桩:" (if midx "中线" "顶面均值")
                     " 顶点:" (itoa (length verts))
                     " 层:" (itoa (length layers))
                     " 面积:"
                     (ljfc-fmt (apply '+ (mapcar '(lambda (L) (nth 5 L)) layers))
                               (ljfc-cfg 'dec-area) (ljfc-cfg 'nozero)) " m2"))
      (if (> (abs yoff) 1e-9)
        (princ (strcat "\n    [提示] 图面Y为投影坐标，标高按文字换算(偏移 "
                       (rtos yoff 2 3) " m)，几何按图面坐标绘制"))
      )
      (if (= (length layers) 0)
        (princ "\n    [警告] 层数为0：检查层厚配置与顶面线是否为闭合断面")
      )
    )
    (princ "\n  [警告] 断面顶点不足，已跳过")
  )
  results
)

;;; ==================== 参照线分层（复刻「路基分层2.0之参照线分层」流程） ====================
;;; 视频命令行步骤（逐断面，循环直至退出）：
;;;   启动提示三条注意事项
;;;   ① 请选择横断面多段线对象<退出键取消选择>:        —— 设计顶面线
;;;   ② 请选择原地面多段线对象<退出键取消选择>:        —— 原地面线
;;;   ③ 请点选设计横断面路中线参照点>                  —— 路中顶标高基准
;;;   ④ 请选择参照标准分层多段线对象<退出键取消选择>:  —— 已分层的“参照线”对象
;;;   ⑤ 请点选分层参照标准线基准点>:                   —— 参照线上的路基顶基准点
;;; 参照线为水平层线首尾相连的折线（梳状多段线）时：读取各顶点标高相对基准点的深度，
;;; 在目标断面上按相同深度水平分层；参照线不是梳状（如选的是普通顶面线）时：
;;; 回退按面板层厚参数（93区层厚/自定义96/94/93区/结构层厚）分层。

;;; 启动提示（同视频命令首帧）
(defun ljfc-print-ref-tips ()
  (princ "\n  1、原地面、横断面线必须分别为一条完整的多段线且必须相交。")
  (princ "\n  2、多段线顶点顺序必须为从左向右，否则软件可能出错！")
  (princ "\n  3. 软件分层后自己检查分层厚度，如有不符的手动修改！")
)

;;; 命令行选择多段线对象；回车/右键/ESC 返回 nil（取消）
;;; allow-own: T=允许选插件生成的分层/参照线（仅「参照标准分层多段线」这一步）
;;; min-v: 最少顶点数（断面轮廓至少 3 个顶点，过滤 2 顶点旧分层线/中心线）
(defun ljfc-pick-polyline (msg allow-own min-v / e ed typ lay done res v)
  (setq done nil res nil)
  (while (not done)
    (setq e (entsel msg))
    (if (null e)
      (setq done T res nil)
      (progn
        (setq ed (entget (car e))
              typ (cdr (assoc 0 ed))
              lay (cdr (assoc 8 ed))
              v nil)
        (cond
          ((not (member typ '("LWPOLYLINE" "POLYLINE")))
            (princ "\n  所选对象不是多段线，请重新选择。"))
          ((and (not allow-own) (ljfc-own-layer-p lay))
            (princ "\n  所选对象是软件生成的线条（分层线/参照线），请选择图纸上的断面轮廓多段线。"))
          (T
            (setq v (ljfc-get-vertices (car e)))
            (cond
              ((and v (not allow-own) (ljfc-ref-is-comb v))
                (princ "\n  所选对象是分层参照线（梳状折线），请选择图纸上的断面轮廓多段线。"))
              ((and min-v (or (null v) (< (length v) min-v)))
                (princ "\n  所选多段线顶点不足，请选择完整断面轮廓多段线。"))
              (T (setq done T res (car e)))
            )
          )
        )
      )
    )
  )
  res
)

;;; 多段线上给定 X 处的标高（用于把点选点投影到线上）
;;; 同时检查闭合边（末点→首点）：闭合断面多段线的设计顶面线正是这条闭合边；
;;; 同一 X 有多个交点时取与点选点 click-y 最接近者（未给 click-y 时取最高点）。
(defun ljfc-y-at-x (verts x click-y / n i a b x1 y1 x2 y2 lo hi cand d best best-d)
  (setq n (length verts) i 0 cand nil)
  (if (>= n 2)
    (progn
      (while (<= i (1- n))
        (setq a (nth i verts)
              b (nth (rem (1+ i) n) verts)
              x1 (car a) y1 (cadr a) x2 (car b) y2 (cadr b))
        (setq lo (if (< x1 x2) x1 x2) hi (if (< x1 x2) x2 x1))
        (if (and (>= x (+ lo -1e-6)) (<= x (+ hi 1e-6)))
          (if (<= (abs (- x2 x1)) 1e-9)
            (setq cand (cons (if (> y1 y2) y1 y2) cand))
            (setq cand (cons (+ y1 (* (/ (- x x1) (- x2 x1)) (- y2 y1))) cand))
          )
        )
        (setq i (1+ i))
      )
    )
  )
  (cond
    ((null cand) nil)
    ((and click-y (> (length cand) 1))
      (setq best nil best-d nil)
      (foreach d cand
        (if (or (null best-d) (< (abs (- d click-y)) best-d))
          (setq best d best-d (abs (- d click-y)))
        )
      )
      best
    )
    (click-y (car cand))
    (T (apply 'max cand))
  )
)

;;; 判断是否为“梳状”参照线（水平层线首尾相连）：水平段占比 >= 50% 且至少 2 个层界标高
(defun ljfc-ref-is-comb (verts / n i a b hcnt lev)
  (setq n (length verts) i 0 hcnt 0 lev nil)
  (while (< i (1- n))
    (setq a (nth i verts) b (nth (1+ i) verts))
    (if (<= (abs (- (cadr b) (cadr a))) 1e-6) (setq hcnt (1+ hcnt)))
    (if (null (vl-some '(lambda (y) (< (abs (- y (cadr a))) 1e-6)) lev))
      (setq lev (cons (cadr a) lev))
    )
    (setq i (1+ i))
  )
  (and (>= hcnt 2) (>= (length lev) 2) (>= (* hcnt 2) (1- n)))
)

;;; 提取参照线层界深度：各顶点相对基准点(=base-y)的垂直深度，去重升序
(defun ljfc-ref-depths (rverts base-y / out v d)
  (foreach v rverts
    (setq d (- base-y (cadr v)))
    (if (> d 1e-6)
      (if (null (vl-some '(lambda (x) (< (abs (- x d)) 1e-6)) out))
        (setq out (cons d out))
      )
    )
  )
  (vl-sort out '<)
)

;;; 按深度判定分区与颜色：结构层内不画；96→94→93（统一层厚时全为93）
(defun ljfc-ref-zone (d ytop / z96 z94 struct l96 l94 sum96 sum94 rel c96 c94 c93)
  (setq struct (if (ljfc-cfg 'struct) (ljfc-cfg 'struct) 0.0)
        c96 (ljfc-cfg 'c96) c94 (ljfc-cfg 'c94) c93 (ljfc-cfg 'c93))
  (if (< d (- struct 1e-6))
    nil
    (if (= (ljfc-cfg 'uniform) 1)
      (list 93 c93)
      (progn
        (setq l96 (if (= (ljfc-cfg 'custom96) 1)
                    (ljfc-parse-cm (ljfc-cfg 'c96-list)) (ljfc-parse-thicks (ljfc-cfg 'z96)))
              l94 (if (= (ljfc-cfg 'custom94) 1)
                    (ljfc-parse-cm (ljfc-cfg 'c94-list)) (ljfc-parse-thicks (ljfc-cfg 'z94)))
              sum96 (if l96 (apply '+ l96) 0.0)
              sum94 (if l94 (apply '+ l94) 0.0)
              rel (- d struct))
        (cond
          ((< rel (- sum96 1e-6)) (list 96 c96))
          ((< rel (- (+ sum96 sum94) 1e-6)) (list 94 c94))
          (T (list 93 c93))
        )
      )
    )
  )
)

;;; 保存参照线对象：把本次分层线首尾连成一条梳状多段线（供后续“参照标准分层多段线”选用）
(defun ljfc-save-refpoly (layers lay / pts lyr segs y)
  (setq pts nil)
  (foreach lyr layers
    (setq segs (nth 12 lyr) y (nth 1 lyr))
    (if segs
      (foreach seg segs
        (setq pts (cons (list (car seg) y) pts)
              pts (cons (list (cadr seg) y) pts))
      )
    )
  )
  (setq pts (reverse pts))
  (if (> (length pts) 1)
    (progn
      (ljfc-ensure-layer lay 8)
      (entmakex
        (append
          (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(62 . 8)
                '(100 . "AcDbPolyline") (cons 90 (length pts)) '(70 . 0))
          (mapcar '(lambda (p) (cons 10 p)) pts)
        )
      )
    )
  )
)

;;; 由参照线深度序列生成层记录（裁剪于 顶面线+地面线 围合区域）
(defun ljfc-ref-layers (depths ytop merged deduct-polys
                        / out depth elev zone zs col xs xl xr segs lyr)
  (foreach depth depths
    (setq zone (ljfc-ref-zone depth ytop))
    (if zone
      (progn
        (setq elev (- ytop depth)
              xs (ljfc-horizontal-intersections merged elev))
        (if (>= (length xs) 2)
          (progn
            (setq xl (car xs) xr (last xs))
            (setq segs (if deduct-polys
                         (ljfc-cut-segments xl xr elev deduct-polys)
                         (list (list xl xr))))
            (if segs
              (progn
                (setq zs (car zone) col (cadr zone))
                (setq lyr (list elev elev nil nil nil nil xl xr xl xr zs col segs))
                (setq out (cons lyr out))
              )
            )
          )
        )
      )
    )
  )
  (reverse out)
)

;;; 参照线分层主流程（按钮「参照线分层」进入）
(defun ljfc-ref-layering (/ go top-e gnd-e top-v gnd-v cpt base-e ref-v basept
                           ytop yb merged ys ybot depths layers deduct-polys cnt)
  (ljfc-print-ref-tips)
  (princ "\n  参照线分层：横断面线 → 原地面线 → 路中参照点 → 参照标准分层线 → 基准点（逐步点选，回车或右键退出）")
  (setq go T cnt 0)
  (while go
    (setq top-e (ljfc-pick-polyline "\n请选择横断面多段线对象<退出键取消选择>:" nil 3))
    (if (null top-e)
      (progn (princ "\n  已取消选择。") (setq go nil))
      (progn
        (setq top-v (ljfc-get-vertices top-e))
        (setq gnd-e (ljfc-pick-polyline "请选择原地面多段线对象<退出键取消选择>:" nil 2))
        (if (null gnd-e)
          (progn (princ "\n  已取消选择。") (setq go nil))
          (progn
            (setq gnd-v (ljfc-get-vertices gnd-e))
            (setq cpt (getpoint "\n请点选设计横断面路中线参照点>"))
            (if (null cpt)
              (progn (princ "\n  已取消选择。") (setq go nil))
              (progn
                (setq base-e (ljfc-pick-polyline "\n请选择参照标准分层多段线对象<退出键取消选择>:" T 2))
                (if (null base-e)
                  (progn (princ "\n  已取消选择。") (setq go nil))
                  (progn
                    (setq ref-v (ljfc-get-vertices base-e))
                    (setq basept (getpoint "\n请点选分层参照标准线基准点>:"))
                    (if (null basept)
                      (progn (princ "\n  已取消选择。") (setq go nil))
                      (progn
                        ;; 顶面线上的路中参照标高（点选点投影到顶面线）
                        (setq ytop (ljfc-y-at-x top-v (car cpt) (cadr cpt)))
                        (if (null ytop) (setq ytop (cadr cpt)))
                        ;; 合并断面
                        (setq merged (ljfc-merge-section top-v gnd-v))
                        (setq ys (mapcar 'cadr merged)
                              ybot (apply 'min ys))
                        (setq deduct-polys
                          (if (= (ljfc-cfg 'deduct) 1)
                            (ljfc-get-deduct-polys (ljfc-cfg 'deduct-layer)
                              (apply 'min (mapcar 'car merged)) (apply 'max (mapcar 'car merged))
                              (apply 'min (mapcar 'cadr merged)) (apply 'max (mapcar 'cadr merged)))
                            nil))
                        (if (ljfc-ref-is-comb ref-v)
                          ;; 参照线为分层参照线：按其层界深度分层
                          (progn
                            (setq yb (ljfc-y-at-x ref-v (car basept) (cadr basept)))
                            (if (null yb) (setq yb (cadr basept)))
                            (setq depths (ljfc-ref-depths ref-v yb))
                            (setq layers (ljfc-ref-layers depths ytop merged deduct-polys))
                          )
                          ;; 参照线为普通断面线：回退按面板层厚参数分层
                          (progn
                            (princ "\n  [提示] 参照线不是分层线对象，按面板层厚参数分层。")
                            (setq layers (ljfc-compute-layers merged
                                          (ljfc-build-bands ytop ybot) deduct-polys))
                          )
                        )
                        (if layers
                          (progn
                            (ljfc-ensure-layer (ljfc-cfg 'layer-line) (ljfc-cfg 'c93))
                            (ljfc-draw-lines layers (ljfc-cfg 'layer-line))
                            ;; 保存参照线对象：生成梳状参照线供后续断面选用
                            (if (= (ljfc-cfg 'keepref) 1)
                              (ljfc-save-refpoly layers "LJFC-REF"))
                            (setq cnt (1+ cnt))
                            (princ (strcat "\n  已分层：共 " (itoa (length layers))
                                           " 层，层线 " (itoa (length layers)) " 条"
                                           (if (= (ljfc-cfg 'keepref) 1) "；已保存参照线对象(LJFC-REF)" "")))
                          )
                          (princ "\n  [提示] 未生成分层线（参照线无有效层界或断面范围不足）。")
                        )
                        ;; 继续下一个断面（回车/ESC 退出）
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
  (princ (strcat "\n  参照线分层结束：本次完成 " (itoa cnt) " 个断面。"))
  (princ)
)

;;; ==================== 主命令 ====================
;;; 「图层为分层线」时统计已画好的分层线对象（提取数据/出资料模式）
(defun ljfc-report-layer-lines (/ z n cnt)
  (setq cnt 0)
  (foreach z '(96 94 93 95)
    (setq n (length (ljfc-ents-by-layer
                      (strcat (ljfc-cfg 'layer-line) "-" (itoa z)) "LINE")))
    (setq cnt (+ cnt n))
  )
  (princ (strcat "\n  分层线图层对象: " (itoa cnt) " 条（按区图层）"))
)

(defun C:LJFC (/ ss i sec results res total top-layer e export-results)
  (princ "\n=== 路基横断面分层 V8.6（分层工具3.0/3.3 界面 + 2.0参照线分层流程）===")
  (if (not (ljfc-dialog))
    (princ "\n  已取消。")
    (if (= (ljfc-cfg 'run-mode) 1)
      ;; 参照线分层：按 2.0 视频命令行逐步选择
      (ljfc-ref-layering)
      (progn
      (princ (strcat "\n  运行模式: "
        (nth (ljfc-cfg 'run-mode) '("画分层线" "参照线分层" "提取数据" "出资料"))
        "  横向比例 1:" (rtos (ljfc-cfg 'plot-x) 2 2)
        "  纵向比例 1:" (rtos (ljfc-cfg 'plot-y) 2 2)))
      ;; 提取数据/出资料：先报告已有分层线对象（图层为分层线）
      (if (and (= (ljfc-cfg 'bylayer) 1) (>= (ljfc-cfg 'run-mode) 2))
        (ljfc-report-layer-lines)
      )
      ;; ①识别设计顶面多段线：单选方式 / 按图层 / 框选
      (setq top-layer (ljfc-trim (ljfc-cfg 'top-layer)))
      (cond
        ((= (ljfc-cfg 'singlepick) 1)
          (princ "\n请单选设计顶面多段线: ")
          (setq e (car (entsel)))
          (setq ss (if e (ssadd e (ssadd)) nil))
        )
        ((/= top-layer "")
          (setq ss (ssget "X" (list '(0 . "LWPOLYLINE,POLYLINE") (cons 8 top-layer))))
        )
        (T (setq ss (ssget '((0 . "LWPOLYLINE,POLYLINE")))))
      )
      ;; 过滤掉插件自己生成的图层（LJFC-LINE*/LJFC-REF/LJFC-TEXT...）、
      ;; 2 顶点旧分层线、梳状参照线，避免把上次的分层产物当成断面
      (setq ss (ljfc-filter-section-ss ss))
      (if (or (null ss) (= (sslength ss) 0))
        (princ "\n  未识别到断面，请检查顶面线图层或框选断面。")
        (progn
          ;; 按 ①②③④⑤ 顺序识别断面
          (setq results nil total 0 i 0)
          (foreach sec (ljfc-recognize-sections ss)
            (setq res (ljfc-process-section sec i))
            (if res (setq results (cons res results)))
            (setq i (1+ i))
          )
          (setq results (reverse results))
          ;; 数据导出区过滤（所有区 / 96区 / 94区 / 93区）
          (setq export-results
            (if (= (ljfc-cfg 'zone-export) 0)
              results
              (mapcar
                '(lambda (r) (list (car r) (ljfc-filter-zone (cadr r))
                                    (caddr r) (nth 3 r) (nth 4 r)))
                results)
            )
          )
          (if (= (ljfc-cfg 'do-export) 1)
            (if export-results (ljfc-export-all export-results))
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
  )
  (princ)
)

;;; 清理插件自己生成的图元（分层线/标注/参照线/填筑范围线），便于重跑前清场
(defun C:LJFCCLEAN (/ layers lyr ss i e n)
  (princ "\n=== 清理插件生成的分层线/参照线（V8.6）===")
  (setq layers '("LJFC-LINE" "LJFC-LINE-96" "LJFC-LINE-94" "LJFC-LINE-93"
                 "LJFC-TEXT" "LJFC-REF" "LJFC-RANGE")
        n 0)
  (if (ljfc-cfg 'layer-line)
    (setq layers (cons (ljfc-cfg 'layer-line) layers)))
  (if (ljfc-cfg 'layer-text)
    (setq layers (cons (ljfc-cfg 'layer-text) layers)))
  (foreach lyr layers
    (if (tblsearch "LAYER" lyr)
      (progn
        (setq ss (ssget "X" (list (cons 8 lyr))))
        (if ss
          (progn
            (setq i 0)
            (repeat (sslength ss)
              (setq e (ssname ss i))
              (if (entdel e) (setq n (1+ n)))
              (setq i (1+ i))
            )
          )
        )
      )
    )
  )
  (princ (strcat "\n  已删除 " (itoa n) " 个插件生成的图元。"))
  (princ)
)

;;; DM 快捷键（与 QTools 一致）
(defun C:DM () (C:LJFC))

(princ "\n路基横断面分层 V8.6 已加载。命令：LJFC 或 DM（清理旧线：LJFCCLEAN）")
(princ)
