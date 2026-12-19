# -*- coding: utf-8 -*-
"""验证 DXF 组码 10/11 两种编码的点提取（与 LISP ljfc-pt10/pt11 等价的纯函数）。

根因回放：用户图纸中线 LINE 的 group 10 = (625541.0 3283620.0 0.0)（点样式），
旧代码把该 list 当标量 X 参与 (- a b)，触发 numberp 错误。
"""
import unittest


def pt10(g10, g20):
    """LISP ljfc-pt10 的 Python 等价：group10 可能是点 list 或标量 X。"""
    if isinstance(g10, (list, tuple)):
        return (g10[0], g10[1])
    if isinstance(g10, (int, float)):
        return (g10, g20 if isinstance(g20, (int, float)) else 0.0)
    return None


def pt11(g11, g21):
    """LISP ljfc-pt11 的 Python 等价。"""
    if isinstance(g11, (list, tuple)):
        return (g11[0], g11[1])
    if isinstance(g11, (int, float)):
        return (g11, g21 if isinstance(g21, (int, float)) else 0.0)
    return None


def midline_x_from_line(p1, p2, xmin, xmax):
    """中线识别：近竖直线两端点 X 均值；点须落在断面范围内。"""
    if p1 is None or p2 is None:
        return None
    dx = abs(p1[0] - p2[0])
    dy = abs(p1[1] - p2[1])
    if dx > dy:  # 非近竖直，拒绝
        return None
    cx = (p1[0] + p2[0]) / 2.0
    pad = 0.02 * (xmax - xmin)
    if xmin - pad <= cx <= xmax + pad:
        return cx
    return None


class TestDxfPointExtraction(unittest.TestCase):

    def test_point_style_group10(self):
        """点样式：(625541 3283620 0) -> (625541, 3283620)"""
        self.assertEqual(pt10((625541.0, 3283620.0, 0.0), None),
                         (625541.0, 3283620.0))

    def test_scalar_style_group10(self):
        """标量式：group10=X, group20=Y -> (X, Y)"""
        self.assertEqual(pt10(625541.0, 3283620.0), (625541.0, 3283620.0))

    def test_scalar_style_missing_g20(self):
        """标量式缺 group20 -> Y 取 0"""
        self.assertEqual(pt10(625541.0, None), (625541.0, 0.0))

    def test_point_style_group11(self):
        self.assertEqual(pt11((625542.0, 3283700.0, 0.0), None),
                         (625542.0, 3283700.0))

    def test_midline_with_point_style_does_not_crash(self):
        """用户真实场景：点样式中线 LINE，应正常算出中桩 X，不抛类型错误。"""
        p1 = pt10((625541.0, 3283620.0, 0.0), None)
        p2 = pt11((625541.0, 3283700.0, 0.0), None)
        cx = midline_x_from_line(p1, p2, 625500.0, 625580.0)
        self.assertIsNotNone(cx)
        self.assertAlmostEqual(cx, 625541.0, places=6)

    def test_midline_with_scalar_style(self):
        p1 = pt10(625541.0, 3283620.0)
        p2 = pt11(625541.0, 3283700.0)
        cx = midline_x_from_line(p1, p2, 625500.0, 625580.0)
        self.assertAlmostEqual(cx, 625541.0, places=6)

    def test_non_vertical_line_rejected(self):
        """水平线不是中线，拒绝"""
        p1 = pt10((625541.0, 3283620.0, 0.0), None)
        p2 = pt11((625560.0, 3283620.0, 0.0), None)
        self.assertIsNone(midline_x_from_line(p1, p2, 625500.0, 625580.0))

    def test_out_of_range_line_rejected(self):
        p1 = pt10((625700.0, 3283620.0, 0.0), None)
        p2 = pt11((625700.0, 3283700.0, 0.0), None)
        self.assertIsNone(midline_x_from_line(p1, p2, 625500.0, 625580.0))


if __name__ == "__main__":
    unittest.main()
