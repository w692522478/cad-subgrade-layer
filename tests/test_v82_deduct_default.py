# -*- coding: utf-8 -*-
"""V8.2 回归：区域扣除默认关闭 + 仅作用于当前断面范围。

问题：默认 deduct=1 且全图扫描「挡墙块」图层闭合多段线，
会把其它断面的挡墙块也拿来裁剪当前断面分层线，导致线被截成一截一截。
"""
import os
import re
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..")


class TestDeductDefaultOff(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            cls.lsp = f.read()

    def test_default_config_deduct_off(self):
        # 初始配置与恢复默认都必须关闭区域扣除
        zeros = re.findall(r"\(cons 'deduct\s+0\)", self.lsp)
        self.assertEqual(len(zeros), 2)
        self.assertIsNone(re.search(r"\(cons 'deduct\s+1\)", self.lsp))

    def test_deduct_polys_accept_bbox(self):
        m = re.search(r"\(defun ljfc-get-deduct-polys \(([^)]*)\)", self.lsp)
        self.assertIsNotNone(m)
        for var in ("layer", "xmin", "xmax", "ymin", "ymax"):
            self.assertIn(var, m.group(1).split(), m.group(1))

    def test_deduct_polys_filtered_by_section_bbox(self):
        start = self.lsp.index("(defun ljfc-get-deduct-polys ")
        end = self.lsp.index("(defun ljfc-cut-segments ", start)
        body = self.lsp[start:end]
        self.assertIn("use-bbox", body)
        self.assertIn("(<= pxmin (+ xmax 1e-6))", body)
        self.assertIn("(>= pymax (- ymin 1e-6))", body)

    def test_all_call_sites_pass_section_bounds(self):
        # process-section 与参照线分层两处调用都要传断面范围
        calls = re.findall(r"\(ljfc-get-deduct-polys \(ljfc-cfg 'deduct-layer\)", self.lsp)
        self.assertEqual(len(calls), 2)
        self.assertEqual(
            self.lsp.count("(apply 'min (mapcar 'car verts))"), 1)
        self.assertEqual(
            self.lsp.count("(apply 'min (mapcar 'car merged))"), 1)

    def test_lines_still_full_width_when_no_deduct(self):
        # 扣除关闭时 compute-layers 必须以 [xl-bot, xr-bot] 整段作为绘制段
        start = self.lsp.index("(defun ljfc-compute-layers ")
        end = self.lsp.index("(defun ljfc-number-layers ", start)
        body = self.lsp[start:end]
        self.assertIn("(setq segs (list (list xl-bot xr-bot)))", body)
        self.assertIn("(if deduct-polys", body)


if __name__ == "__main__":
    unittest.main()
