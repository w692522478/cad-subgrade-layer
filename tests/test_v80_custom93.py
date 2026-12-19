# -*- coding: utf-8 -*-
"""V8.0 界面与 93区自定义分层的回归测试。

对照「分层工具3.0/3.3」界面：自定义96/94/93区层厚(cm)、
93区最大层数、统一层厚分层、结构层厚扣除、数据导出区过滤。
"""
import os
import sys
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..")
sys.path.insert(0, os.path.join(ROOT, "tools"))

from geometry_ref import make_trapezoid_section, trapezoid_area  # noqa: E402
from verify_parity import (  # noqa: E402
    lisp_build_bands_v80,
    lisp_compute,
    lisp_parse_cm,
)

BASE = {
    "z96": "0.2+0.2+0.2+0.2", "z94": "0.23+0.23+0.24", "z93": "0.25",
    "c96": 1, "c94": 5, "c93": 3, "z93cm": 25.0, "struct": 0.0,
    "custom96": 1, "c96-list": "20,20,20,20",
    "custom94": 1, "c94-list": "23,23,24",
    "custom93": 1, "c93-list": "25,30,20", "max93": 0, "uniform": 0,
}


def bands(cfg):
    poly = make_trapezoid_section(h=4.0, top_w=12.0, slope=1.5)
    ys = [p[1] for p in poly]
    return poly, lisp_build_bands_v80(max(ys), min(ys), cfg)


class TestCmParse(unittest.TestCase):

    def test_halfwidth_comma(self):
        self.assertEqual(lisp_parse_cm("20,20,20,20"), [0.2] * 4)

    def test_fullwidth_comma_and_spaces(self):
        self.assertEqual(lisp_parse_cm("23，23, 24"), [0.23, 0.23, 0.24])

    def test_multiplier_in_cm(self):
        self.assertEqual(lisp_parse_cm("25*4+20"), [0.25] * 4 + [0.2])

    def test_empty_is_empty(self):
        self.assertEqual(lisp_parse_cm(""), [])


class TestCustom93(unittest.TestCase):

    def test_zone_counts_match_reference_section(self):
        """断面参考图：96区4层红 / 94区3层蓝 / 93区绿"""
        _, bs = bands(BASE)
        self.assertEqual(len([b for b in bs if b[3] == 96]), 4)
        self.assertEqual(len([b for b in bs if b[3] == 94]), 3)
        self.assertTrue(all(b[4] == 1 for b in bs if b[3] == 96))
        self.assertTrue(all(b[4] == 5 for b in bs if b[3] == 94))
        self.assertTrue(all(b[4] == 3 for b in bs if b[3] == 93))

    def test_custom93_sequence_then_repeat_last(self):
        _, bs = bands(BASE)
        t93 = [b[2] for b in bs if b[3] == 93]
        self.assertEqual(t93[:3], [0.25, 0.30, 0.20])
        self.assertTrue(all(abs(t - 0.20) < 1e-9 for t in t93[3:-1]))

    def test_custom93_off_uses_uniform_93_thickness(self):
        cfg = dict(BASE, custom93=0)
        _, bs = bands(cfg)
        t93 = [b[2] for b in bs if b[3] == 93]
        self.assertTrue(all(abs(t - 0.25) < 1e-9 for t in t93[:-1]))

    def test_area_sum_equals_exact_and_last_layer_lands_on_ground(self):
        poly, bs = bands(BASE)
        layers = lisp_compute(poly, bs)
        exact = trapezoid_area(poly + [poly[0]])
        self.assertAlmostEqual(sum(L[5] for L in layers), exact, places=6)
        self.assertAlmostEqual(bs[-1][1], 0.0, places=9)


class TestV80Options(unittest.TestCase):

    def test_max93_caps_layers_and_fills_gap(self):
        _, bs = bands(dict(BASE, max93=3))
        self.assertEqual(len([b for b in bs if b[3] == 93]), 3)
        self.assertAlmostEqual(bs[-1][1], 0.0, places=9)

    def test_uniform_uses_93_thickness_for_all_zones(self):
        _, bs = bands(dict(BASE, uniform=1, custom93=0))
        self.assertTrue(all(b[3] == 93 for b in bs))
        self.assertTrue(all(abs(b[2] - 0.25) < 1e-9 for b in bs[:-1]))

    def test_struct_offset_starts_at_subgrade_top(self):
        _, bs = bands(dict(BASE, struct=0.68))
        self.assertAlmostEqual(bs[0][0], 3.32, places=9)

    def test_struct_zero_keeps_design_top(self):
        _, bs = bands(BASE)
        self.assertAlmostEqual(bs[0][0], 4.0, places=9)


class TestInterfaceParity(unittest.TestCase):
    """界面与护栏：防止改版时丢失 93区自定义分层控件。"""

    def setUp(self):
        with open(os.path.join(ROOT, "lisp", "ljfc.dcl"), "rb") as f:
            self.dcl = f.read().decode("gbk")
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            self.lsp = f.read()

    def test_main_dialog_label(self):
        self.assertIn('label = "路基横断面分层3.3', self.dcl)

    def test_required_tiles(self):
        for key in ("cb_c93", "t_c93", "cb_c96", "t_c96", "cb_c94", "t_c94",
                    "t93cm", "t_struct", "t_max93", "btn_draw", "btn_ref",
                    "btn_extract", "btn_data", "rb_zone_93", "cb_uniform"):
            self.assertIn(f'key = "{key}"', self.dcl, key)

    def test_four_main_buttons_have_actions(self):
        for key in ("btn_draw", "btn_ref", "btn_extract", "btn_data"):
            self.assertIn(f'(action_tile "{key}"', self.lsp, key)

    def test_93_custom_logic_present(self):
        for mark in ("ljfc-parse-cm", "'custom93", "'c93-list", "'max93"):
            self.assertIn(mark, self.lsp, mark)

    def test_no_legacy_main_keys(self):
        """旧主面板 key 不应再被读写，避免 DCL key 不匹配"""
        for key in ("t96", "cb_batch", "cb_export", "rb_lno_auto"):
            self.assertNotIn(f'(get_tile "{key}")', self.lsp, key)
            self.assertNotIn(f'(set_tile "{key}"', self.lsp, key)


if __name__ == "__main__":
    unittest.main()
