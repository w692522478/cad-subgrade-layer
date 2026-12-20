# -*- coding: utf-8 -*-
"""V8.4 回归：防止插件自己生成的分层线/梳状参照线被再次当作断面或地面线。

现场问题（实测图纸 3678.51 断面 16F4C）：
  参照线分层生成的 LJFC-REF 梳状多段线（32 顶点、16 层）被误选为横断面线/原地面线后，
  merged 变成“短线段 + 折返连接边”，右边界落在 815.504→818.754 的斜线上，
  分层线每次都被截短；保存的参照线再把短段带回下一次，形成自锁循环（越跑越短）。
期望：拒绝插件自身图层(LJFC*)与梳状线作为断面/地面线；地面线必须 x 单调；提供 LJFCCLEAN 清场。
"""
import os
import re
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..")


def slice_xs(verts, y):
    """水平线 y 与折线 verts 各边求交，升序去重"""
    xs = []
    for i in range(len(verts) - 1):
        x1, y1 = verts[i]
        x2, y2 = verts[i + 1]
        if abs(y2 - y1) < 1e-9:
            if abs(y - y1) < 1e-9:
                xs += [x1, x2]
        elif min(y1, y2) - 1e-9 <= y <= max(y1, y2) + 1e-9:
            t = (y - y1) / (y2 - y1)
            xs.append(x1 + t * (x2 - x1))
    out = []
    for x in sorted(xs):
        if not out or abs(x - out[-1]) > 1e-9:
            out.append(x)
    return out


def merge_like_lisp(top, gnd):
    if gnd and len(gnd) >= 2 and x_monotone(gnd):
        return list(top) + list(reversed(sorted(gnd, key=lambda p: p[0])))
    return list(top)


def x_monotone(verts):
    haspos = hasneg = False
    for i in range(len(verts) - 1):
        d = verts[i + 1][0] - verts[i][0]
        if d > 1e-6:
            if hasneg:
                return False
            haspos = True
        elif d < -1e-6:
            if haspos:
                return False
            hasneg = True
    return True


# 实测断面 16F4C（活动图纸自存副本提取）
SECTION_16F4C = [
    (625810.964, 3283923.586),
    (625812.844, 3283921.706),
    (625814.274, 3283921.706),
    (625815.754, 3283919.856),
    (625818.754, 3283919.856),
    (625822.484, 3283923.586),
]
# 实测被误选的 LJFC-REF 梳状线顶点（前 6 层，左右交替）
COMB_REF = [
    (625811.164, 3283923.386), (625815.678, 3283923.386),
    (625811.364, 3283923.186), (625815.852, 3283923.186),
    (625811.564, 3283922.986), (625816.026, 3283922.986),
    (625811.764, 3283922.786), (625816.201, 3283922.786),
    (625811.994, 3283922.556), (625816.401, 3283922.556),
    (625812.224, 3283922.326), (625816.601, 3283922.326),
]


class TestV84Geometry(unittest.TestCase):
    def test_comb_is_detected_not_monotone(self):
        self.assertFalse(x_monotone(COMB_REF))
        self.assertTrue(x_monotone(SECTION_16F4C))

    def test_comb_ground_ignored(self):
        merged = merge_like_lisp(SECTION_16F4C, COMB_REF)
        self.assertEqual(len(merged), len(SECTION_16F4C))

    def test_section_alone_spans_full_width(self):
        # 底层 y=3283919.906：左内坡 x≈815.713，右坡 x≈818.804
        xs = slice_xs(SECTION_16F4C, 3283919.906)
        self.assertAlmostEqual(xs[0], 625815.713, places=2)
        self.assertAlmostEqual(xs[-1], 625818.804, places=2)
        # 顶层 y=3283922.706：左外坡 x≈811.844，右坡 x≈821.604（整宽 9.76m）
        xs = slice_xs(SECTION_16F4C, 3283922.706)
        self.assertAlmostEqual(xs[0], 625811.844, places=2)
        self.assertAlmostEqual(xs[-1], 625821.604, places=2)

    def test_comb_as_top_truncates_reproduces_bug(self):
        # 记录旧行为：拿梳状线当断面，右边界只有 815.678（被截短）
        xs = slice_xs(merge_like_lisp(COMB_REF, None), 3283923.386)
        self.assertAlmostEqual(xs[-1], 625815.678, places=2)


class TestV84LispGuards(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            cls.lsp = f.read()

    def body(self, name, size=900):
        start = self.lsp.index("(defun %s " % name)
        return self.lsp[start:start + size]

    def test_own_layer_helper(self):
        b = self.body("ljfc-own-layer-p")
        self.assertIn('"LJFC*"', b)
        self.assertIn("layer-line", b)
        self.assertIn("layer-text", b)

    def test_x_monotone_helper(self):
        self.assertIn("(defun ljfc-x-monotone ", self.lsp)

    def test_merge_requires_monotone_ground(self):
        b = self.body("ljfc-merge-section")
        self.assertIn("ljfc-x-monotone", b)

    def test_pick_rejects_own_and_comb(self):
        b = self.body("ljfc-pick-polyline")
        self.assertIn("ljfc-own-layer-p", b)
        self.assertIn("ljfc-ref-is-comb", b)
        self.assertIn("min-v", b)

    def test_ref_layering_pick_flags(self):
        self.assertRegex(self.lsp, r'ljfc-pick-polyline "[^"]*横断面[^"]*" nil 3\)')
        self.assertRegex(self.lsp, r'ljfc-pick-polyline "[^"]*原地面[^"]*" nil 2\)')
        self.assertRegex(self.lsp, r'ljfc-pick-polyline "[^"]*参照标准分层[^"]*" T 2\)')

    def test_match_ground_skips_own_layers(self):
        b = self.body("ljfc-match-ground", 2800)
        self.assertIn("ljfc-own-layer-p", b)
        self.assertIn("ljfc-x-monotone", b)
        self.assertIn("ljfc-ref-is-comb", b)

    def test_section_filter_wired_into_command(self):
        self.assertIn("ljfc-filter-section-ss", self.lsp)
        start = self.lsp.index("(defun C:LJFC ")
        self.assertIn("ljfc-filter-section-ss", self.lsp[start:start + 3000])
        b = self.body("ljfc-section-candidate-p")
        self.assertIn("ljfc-own-layer-p", b)
        self.assertIn("ljfc-ref-is-comb", b)
        self.assertIn("0.3", b)

    def test_clean_command(self):
        self.assertIn("(defun C:LJFCCLEAN ", self.lsp)
        b = self.body("C:LJFCCLEAN")
        self.assertIn("LJFC-REF", b)
        self.assertIn("entdel", b)

    def test_version_bumped(self):
        self.assertIn("V8.6", self.lsp)
        self.assertNotIn("V8.4", self.lsp)


if __name__ == "__main__":
    unittest.main()
