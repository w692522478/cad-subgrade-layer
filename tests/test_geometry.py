# -*- coding: utf-8 -*-
"""几何算法单元测试：验证分层线/高程/面积/偏距的数值正确性。"""

import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))

from geometry_ref import (  # noqa: E402
    compute_layers,
    horizontal_intersections,
    layer_thicknesses,
    make_trapezoid_section,
    trapezoid_area,
)


class TestHorizontalIntersections(unittest.TestCase):
    def test_left_slope(self):
        poly = make_trapezoid_section()  # (-12,0)(-6,4)(6,4)(12,0)
        xs = horizontal_intersections(poly, 2.0)
        self.assertEqual(len(xs), 2)
        self.assertAlmostEqual(xs[0], -9.0, places=8)   # 左坡 x=-12+1.5*y
        self.assertAlmostEqual(xs[1], 9.0, places=8)    # 右坡 x=12-1.5*y

    def test_top_horizontal_segment(self):
        poly = make_trapezoid_section()
        xs = horizontal_intersections(poly, 4.0)
        self.assertAlmostEqual(xs[0], -6.0, places=8)
        self.assertAlmostEqual(xs[1], 6.0, places=8)

    def test_no_intersection(self):
        poly = make_trapezoid_section()
        self.assertEqual(horizontal_intersections(poly, 5.0), [])


class TestLayerBands(unittest.TestCase):
    def test_even_split(self):
        bands = layer_thicknesses(4.0, 0.0, 0.4)
        self.assertEqual(len(bands), 10)
        self.assertAlmostEqual(bands[0][0], 4.0)
        self.assertAlmostEqual(bands[-1][1], 0.0)

    def test_last_layer_truncated(self):
        bands = layer_thicknesses(4.0, 0.0, 0.3)
        self.assertEqual(len(bands), 14)
        self.assertAlmostEqual(bands[-1][0], 0.1)
        self.assertAlmostEqual(bands[-1][1], 0.0)
        self.assertAlmostEqual(bands[-1][0] - bands[-1][1], 0.1)

    def test_invalid_thickness(self):
        with self.assertRaises(ValueError):
            layer_thicknesses(4.0, 0.0, 0.0)


class TestComputeLayers(unittest.TestCase):
    def setUp(self):
        self.poly = make_trapezoid_section()
        self.layers = compute_layers(self.poly, 0.4, station="K1+200")

    def test_layer_count_and_bounds(self):
        self.assertEqual(len(self.layers), 10)
        self.assertAlmostEqual(self.layers[0].elev_top, 4.0)
        self.assertAlmostEqual(self.layers[-1].elev_bot, 0.0)

    def test_sum_area_matches_exact(self):
        total = sum(L.area for L in self.layers)
        # 梯形精确面积: (上底12 + 下底24)/2 * 4 = 72
        exact = trapezoid_area(self.poly + [self.poly[0]])
        self.assertAlmostEqual(exact, 72.0, places=6)
        self.assertAlmostEqual(total, exact, places=6)

    def test_single_layer_area(self):
        # 第1层: 顶宽12, 底宽=12+2*1.5*0.4=13.2, 面积=(12+13.2)/2*0.4=5.04
        self.assertAlmostEqual(self.layers[0].width_top, 12.0, places=6)
        self.assertAlmostEqual(self.layers[0].width_bot, 13.2, places=6)
        self.assertAlmostEqual(self.layers[0].area, 5.04, places=6)

    def test_center_and_offsets(self):
        self.assertAlmostEqual(self.layers[0].midpoint_x, 0.0, places=6)
        pts = {p["pos"]: p for p in self.layers[0].points}
        self.assertAlmostEqual(pts["左"]["offset"], -6.6, places=6)
        self.assertAlmostEqual(pts["中"]["offset"], 0.0, places=6)
        self.assertAlmostEqual(pts["右"]["offset"], 6.6, places=6)

    def test_data_row_fields(self):
        row = self.layers[0].as_row()[0]
        for key in ("桩号", "填筑层名称", "层厚", "偏距", "高程",
                    "层面积", "X坐标", "Y坐标"):
            self.assertIn(key, row)
        self.assertEqual(row["桩号"], "K1+200")

    def test_custom_center(self):
        # center_x 是偏距基准（中桩），"中"点始终落在中桩上，偏距恒为 0；
        # 左右点偏距随基准右移 3.0 而整体减少 3.0。
        layers = compute_layers(self.poly, 0.4, center_x=3.0)
        pts = {p["pos"]: p for p in layers[0].points}
        self.assertAlmostEqual(pts["中"]["offset"], 0.0, places=6)
        self.assertAlmostEqual(pts["左"]["offset"], -9.6, places=6)
        self.assertAlmostEqual(pts["右"]["offset"], 3.6, places=6)


if __name__ == "__main__":
    unittest.main(verbosity=2)
