# -*- coding: utf-8 -*-
"""验证中桩基准、地面线匹配符号、成果表格式三项逻辑（与 LISP 等价的纯函数）。"""
import unittest

EPS = 1e-6


def center_from_midline(candidates, xmin, xmax):
    """⑤中线识别：候选 X 中落在断面范围内、最接近断面中点者；无则 None。"""
    cx_mid = (xmin + xmax) / 2.0
    pad = 0.02 * (xmax - xmin)
    best, best_d = None, None
    for x in candidates:
        if xmin - pad <= x <= xmax + pad:
            d = abs(x - cx_mid)
            if best_d is None or d < best_d:
                best, best_d = x, d
    return best


def center_from_top(top_verts):
    """回退：路床顶（最高点）顶点 X 均值。"""
    ytop = max(p[1] for p in top_verts)
    topxs = [p[0] for p in top_verts if abs(p[1] - ytop) <= 1e-9]
    return sum(topxs) / len(topxs) if topxs else 0.0


def match_ground(top_verts, candidates):
    """②地面线匹配：score=顶面最低-地面最低，取 >0 且最大者（地面最低）。"""
    top_min = min(p[1] for p in top_verts)
    best, best_score = None, None
    for gv in candidates:
        score = top_min - min(p[1] for p in gv)
        if score > EPS and (best_score is None or score > best_score):
            best, best_score = gv, score
    return best


def build_result_table(layers, cx):
    """成果表：顶→底排序，每层左(负)右(正)两行，8 列。"""
    rows = []
    sorted_layers = sorted(layers, key=lambda L: L[0], reverse=True)  # L[0]=顶高程
    total = len(sorted_layers)
    for seq, L in enumerate(sorted_layers, 1):
        etop, xl, xr, zone, no = L[0], L[8], L[9], L[10], total - (seq - 1)
        rows.append(("", f"{xl - cx:.2f}", f"{etop:.2f}", "thick",
                     f"第{no}层", f"{zone}区", "", ""))
        rows.append(("", f"{xr - cx:.2f}", f"{etop:.2f}", "thick",
                     f"第{no}层", f"{zone}区", "", ""))
    return rows


class TestCenterAndGround(unittest.TestCase):

    def test_midline_wins_when_present(self):
        mid = center_from_midline([3.1, 6.05, 20.0], 0, 12)
        self.assertIsNotNone(mid)
        self.assertAlmostEqual(mid, 6.05)  # 最接近断面中点6.0

    def test_midline_outside_range_rejected(self):
        self.assertIsNone(center_from_midline([50.0, 60.0], 0, 12))

    def test_fallback_to_top(self):
        top = [(-6, 4), (-3, 4), (3, 4), (6, 4)]
        self.assertAlmostEqual(center_from_top(top), 0.0)

    def test_ground_below_top_is_matched(self):
        """回归：符号修复后，低于顶面的地面线必须被识别"""
        top = [(-6, 4), (6, 4)]
        ground = [(-8, 0), (8, 0)]
        g = match_ground(top, [ground])
        self.assertEqual(g, ground)

    def test_ground_above_top_is_rejected(self):
        """高于顶面的线不能被当成地面线（旧 bug 会误匹配）"""
        top = [(-6, 4), (6, 4)]
        above = [(-8, 8), (8, 8)]
        self.assertIsNone(match_ground(top, [above]))

    def test_result_table_two_rows_per_layer(self):
        """成果表：每层左右两行，层数自顶向下递减"""
        # 层记录简化：(顶高程, _, _, _, _, _, _, _, 顶左X, 顶右X, 区号)
        layers = [
            (4.0, 0, 0, 0, 0, 0, 0, 0, -6.0, 6.0, 95),
            (3.5, 0, 0, 0, 0, 0, 0, 0, -5.5, 5.5, 95),
            (3.0, 0, 0, 0, 0, 0, 0, 0, -5.0, 5.0, 93),
        ]
        rows = build_result_table(layers, 0.0)
        self.assertEqual(len(rows), 6)  # 3层×2
        self.assertEqual(len(rows[0]), 8)  # 8列
        self.assertEqual(rows[0][4], "第3层")
        self.assertEqual(rows[-1][4], "第1层")
        # 左负右正
        self.assertTrue(float(rows[0][1]) < 0)
        self.assertTrue(float(rows[1][1]) > 0)


if __name__ == "__main__":
    unittest.main()
