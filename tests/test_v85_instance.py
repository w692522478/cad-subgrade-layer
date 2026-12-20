# -*- coding: utf-8 -*-
"""V8.5 回归：实例图纸「路基分层实例.dwg」实测暴露的 5 个识别/输出缺陷。

实测断面（handle 2B9，闭合 6 顶点多段线，图面 Y≈3,283,923 为投影北坐标）：
  顶面设计标高文字 3678.51、桩号文字 K7+480~K7+580、中线 LINE x=625815.5036、
  旧分层线图层上的 7 顶点水平多段线 2BB（全在顶面高程，高度 0）。
V8.4 及以前在该图上的表现：
  1. 设计顶标高 3678.51 被直接当作 ytop -> ytop<ybot -> 分层数为 0，一条线都不画；
  2. 高程文字 "3678.51" 被当成桩号 -> K3+678.51；
  3. 未配置中线图层时中线识别直接跳过 -> 中桩回退顶面均值 625816.724（错 1.22m）；
  4. ljfc-y-at-x 不算闭合边 -> 闭合断面顶面线取不到，参照线分层 ytop 落到内坡 920.168；
  5. 旧「分层线」图层的多段线未纳入自身图层过滤。
"""
import os
import re
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..")

# 实例图纸实测顶点
SECTION = [
    (625810.9642, 3283923.5857),
    (625812.8442, 3283921.7057),
    (625814.2736, 3283921.7057),
    (625815.7536, 3283919.8557),
    (625818.7536, 3283919.8557),
    (625822.4836, 3283923.5857),
]
CL_X = 625815.5036
ELEV_LABEL = 3678.51
YOFF = ELEV_LABEL - 3283923.5857  # -3280245.0757


# ---------- Python 镜像 ----------
def leading_num(s):
    out = ""
    for ch in s:
        if ch in "0123456789.":
            out += ch
        else:
            break
    return out


def parse_station_text(txt):
    up = txt.strip().upper()
    if "+" in up:
        idx = up.index("+")            # 与 vl-string-search 一致：0 基下标 = "+" 前字符数
        kpart = up[:idx]
        mpart = leading_num(up[idx + 1:])
        ks = kpart.replace("K", "")
        try:
            km = float(ks)
            m = float(mpart)
        except ValueError:
            return None
        if not mpart:
            return None
        return "K%d+%s" % (int(km), fmt_m(m))
    try:
        plain = float(up)
    except ValueError:
        return None
    if plain >= 100.0:
        km = int(plain / 1000.0)
        m = plain - km * 1000.0
        return "K%d+%s" % (km, fmt_m(m))
    return None


def fmt_m(m):
    # 对应 ljfc-fmt m 3 0：3 位小数后去掉尾部 0 与小数点（不依赖 DIMZIN）
    s = ("%.3f" % m).rstrip("0").rstrip(".")
    return s if s else "0"


def find_station(texts):
    found, found_score = None, None
    for txt in texts:
        res = parse_station_text(txt)
        if not res:
            continue
        up = txt.upper()
        strong = ("+" in txt) or up.startswith(("K", "DK", "DYK"))
        score = 0 if strong else 1
        if found is None or score < found_score:
            found, found_score = res, score
    return found


def apply_design_elev(geom_top, elev, tol=2.0):
    """返回 (ytop, yoff)：同基准覆盖 ytop；投影坐标只记偏移用于输出标高。"""
    if elev is None:
        return geom_top, 0.0
    if abs(elev - geom_top) <= tol:
        return elev, 0.0
    return geom_top, elev - geom_top


def xs_at_y(verts, y, closed=True, eps=1e-9):
    xs = []
    n = len(verts)
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        x1, y1 = verts[i]
        x2, y2 = verts[(i + 1) % n]
        if abs(y2 - y1) <= eps:
            if abs(y - y1) <= eps:
                xs += [x1, x2]
        elif min(y1, y2) - eps <= y <= max(y1, y2) + eps:
            t = (y - y1) / (y2 - y1)
            xs.append(x1 + t * (x2 - x1))
    out = []
    for x in sorted(xs):
        if not out or abs(x - out[-1]) > eps:
            out.append(x)
    return out


def y_at_x(verts, x, click_y=None):
    """镜像 ljfc-y-at-x：含闭合边；多交点取离 click_y 最近（无 click_y 取最高）。"""
    cand = []
    n = len(verts)
    for i in range(n):
        x1, y1 = verts[i]
        x2, y2 = verts[(i + 1) % n]
        if x1 <= x2:
            lo, hi = x1, x2
        else:
            lo, hi = x2, x1
        if lo - 1e-6 <= x <= hi + 1e-6:
            if abs(x2 - x1) <= 1e-9:
                cand.append(max(y1, y2))
            else:
                cand.append(y1 + (x - x1) / (x2 - x1) * (y2 - y1))
    if not cand:
        return None
    if click_y is not None:
        return min(cand, key=lambda d: abs(d - click_y))
    return max(cand)


def y_at_x_open(verts, x):
    """旧实现：只算相邻顶点边，不含闭合边。"""
    res = None
    for i in range(len(verts) - 1):
        x1, y1 = verts[i]
        x2, y2 = verts[i + 1]
        if min(x1, x2) - 1e-6 <= x <= max(x1, x2) + 1e-6:
            if abs(x2 - x1) <= 1e-9:
                res = max(y1, y2)
            else:
                res = y1 + (x - x1) / (x2 - x1) * (y2 - y1)
            break
    return res


def build_layers(verts, ytop, ybot, struct=0.68):
    y = ytop - struct if struct > 1e-9 else ytop
    bands = []
    for t in [0.2] * 4:
        bands.append((y, y - t, 96))
        y -= t
    for t in [0.23, 0.23, 0.24]:
        bands.append((y, y - t, 94))
        y -= t
    while y - ybot > 1e-9:
        t = min(0.25, y - ybot)
        bands.append((y, y - t, 93))
        y -= t
    layers = []
    for etop, ebot, zone in bands:
        tx = xs_at_y(verts, etop, closed=False)
        bx = xs_at_y(verts, ebot, closed=False)
        w_top = tx[-1] - tx[0]
        w_bot = bx[-1] - bx[0]
        area = (w_top + w_bot) / 2.0 * (etop - ebot)
        layers.append(dict(etop=etop, ebot=ebot, zone=zone,
                           xl_bot=bx[0], xr_bot=bx[-1], area=area))
    return layers


class TestInstanceGeometry(unittest.TestCase):

    def test_station_text_parsing(self):
        self.assertEqual(parse_station_text("K7+480~K7+580"), "K7+480")
        self.assertEqual(parse_station_text("K6+700.00"), "K6+700")
        self.assertEqual(parse_station_text("6+700"), "K6+700")
        self.assertEqual(parse_station_text("6700"), "K6+700")
        self.assertIsNone(parse_station_text("3678.51K"))  # 非数字后缀直接拒绝

    def test_station_prefers_chainage_over_elevation(self):
        # 窗口内先扫到高程文字也不得误判
        self.assertEqual(find_station(["3678.51", "K7+480~K7+580"]), "K7+480")
        self.assertEqual(find_station(["K7+480~K7+580", "3678.51"]), "K7+480")

    def test_old_station_parsing_bug_reproduced(self):
        # 旧写法 substr up 1 (1- idx)：idx=2 时只取到 "K"，kpart 解析失败返回 nil，
        # 于是窗口内高程文字 "3678.51" 被纯数字分支误判成 K3+678.51
        up = "K7+480~K7+580"
        idx = up.index("+")          # 2（0 基下标）
        self.assertEqual(up[:idx - 1], "K")
        self.assertIsNone(parse_station_text("K"))

    def test_design_elev_projected_y_keeps_geometry(self):
        ytop, yoff = apply_design_elev(3283923.5857, ELEV_LABEL)
        self.assertAlmostEqual(ytop, 3283923.5857, places=6)
        self.assertAlmostEqual(yoff, YOFF, places=4)
        # 换算后的标高：设计顶 3678.51，第一层底 3677.63，地面 3674.78
        self.assertAlmostEqual(3283922.7057 + yoff, 3677.63, places=2)
        self.assertAlmostEqual(3283919.8557 + yoff, 3674.78, places=2)

    def test_design_elev_same_datum_overrides_top(self):
        ytop, yoff = apply_design_elev(3678.46, 3678.51)
        self.assertAlmostEqual(ytop, 3678.51, places=6)
        self.assertEqual(yoff, 0.0)

    def test_y_at_x_includes_closing_edge(self):
        self.assertAlmostEqual(y_at_x(SECTION, CL_X, 3283923.5857), 3283923.5857, places=6)
        self.assertAlmostEqual(y_at_x(SECTION, CL_X, 3283920.2), 3283920.1682, places=3)
        self.assertAlmostEqual(y_at_x(SECTION, CL_X), 3283923.5857, places=6)
        # 旧实现只取到内坡交点
        self.assertAlmostEqual(y_at_x_open(SECTION, CL_X), 3283920.1682, places=3)

    def test_layering_on_instance_matches_hand_calc(self):
        layers = build_layers(SECTION, 3283923.5857, 3283919.8557)
        self.assertEqual(len(layers), 14)
        zones = {}
        for L in layers:
            zones[L["zone"]] = zones.get(L["zone"], 0) + 1
        self.assertEqual(zones, {96: 4, 94: 3, 93: 7})
        self.assertAlmostEqual(sum(L["area"] for L in layers), 19.3039, places=3)
        top, bot = layers[0], layers[-1]
        self.assertAlmostEqual(top["xl_bot"], 625811.8442, places=3)
        self.assertAlmostEqual(top["xr_bot"], 625821.6036, places=3)
        self.assertAlmostEqual(top["area"], 1.9919, places=3)
        self.assertAlmostEqual(bot["xl_bot"], 625815.7536, places=3)
        self.assertAlmostEqual(bot["xr_bot"], 625818.7536, places=3)
        self.assertAlmostEqual(bot["area"], 0.1522, places=3)


class TestV85LispGuards(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            cls.lsp = f.read()

    def body(self, name, size=1200):
        start = self.lsp.index("(defun %s " % name)
        # 截到下一个顶格 defun 或注释块，避免跨函数误判
        m = re.search(r"\n\(defun |\n;;; =+", self.lsp[start + 10:])
        end = start + 10 + m.start() if m else start + size
        return self.lsp[start:end]

    def test_design_elev_offset_guard(self):
        b = self.body("ljfc-process-section", 4000)
        self.assertIn("(<= (abs (- elev ytop)) 2.0)", b)
        self.assertIn("(setq yoff (- elev ytop))", b)
        self.assertIn("(list station layers verts cx yoff)", b)

    def test_annotate_and_export_apply_yoff(self):
        a = self.body("ljfc-annotate", 2000)
        self.assertIn("(defun ljfc-annotate (layers lay station yoff", a)
        self.assertIn("(+ ebot yoff)", a)
        e = self.body("ljfc-export-all", 12000)
        self.assertIn("(+ (nth 0 lyr) yoff)", e)
        self.assertIn("(+ (nth 1 lyr) yoff)", e)
        self.assertIn("(+ (caddr p) yoff)", e)
        self.assertIn("(nth 4 res)", e)

    def test_station_parser_fixed(self):
        b = self.body("ljfc-parse-station-text", 1500)
        self.assertIn("ljfc-leading-num", b)
        self.assertIn("(substr up 1 idx)", b)
        self.assertNotIn("(substr up 1 (1- idx))", b)
        self.assertIn("(defun ljfc-leading-num ", self.lsp)

    def test_station_ranking(self):
        b = self.body("ljfc-find-station", 2200)
        self.assertIn("found-score", b)
        self.assertIn('wcmatch up "K*,DK*,DYK*"', b)

    def test_design_elev_skips_station_text(self):
        b = self.body("ljfc-find-design-elev", 2600)
        self.assertIn('(vl-string-search "+" txt)', b)
        self.assertIn('(vl-string-search "K" up)', b)

    def test_centerline_autodetect_without_layer(self):
        b = self.body("ljfc-find-center-x", 4000)
        self.assertIn("ljfc-own-layer-p", b)
        self.assertIn("(ssget \"X\" '((0 . \"LINE,LWPOLYLINE,POLYLINE\")))", b)
        self.assertRegex(b, r"y-offset|ly1 ly2|\(min ly1 ly2\)")

    def test_y_at_x_handles_closing_edge(self):
        b = self.body("ljfc-y-at-x", 1800)
        self.assertIn("(rem (1+ i) n)", b)
        self.assertIn("click-y", b)
        self.assertIn("(ljfc-y-at-x top-v (car cpt) (cadr cpt))", self.lsp)
        self.assertIn("(ljfc-y-at-x ref-v (car basept) (cadr basept))", self.lsp)

    def test_own_layer_includes_legacy_layer(self):
        b = self.body("ljfc-own-layer-p", 900)
        self.assertIn('"分层线"', b)

    def test_version_bumped(self):
        self.assertIn("V8.6", self.lsp)
        self.assertNotIn("V8.4", self.lsp)


if __name__ == "__main__":
    unittest.main()
