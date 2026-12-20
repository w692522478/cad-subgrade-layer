# -*- coding: utf-8 -*-
"""V8.6 回归：插件实际运行表现与演示/说明一致。

修正 3 处「视频/面板说法」与「插件实际行为」不一致：
  1. 主面板 DCL 默认勾选「自定义93区层厚cm」，但 ljfc-cfg 初值 custom93=0，
     ljfc-load-main 会把勾选覆盖为未勾选 —— 统一为默认 1；
  2. 面板数值原用 rtos 固定小数位，显示 -2.00 / 25.00 / 0.680 / 1.0000 / 0.000，
     与面板默认值文案(-2/25/0.68/1/0)不符 —— 改用 ljfc-fmt 去掉尾随 0；
  3. 实例图为闭合轮廓多段线（边界内已含地面线），旧诊断输出「地面线:未识别(用顶面闭合)」，
     易被误读为识别失败 —— 识别时记录闭合标志，诊断输出「已识别(闭合轮廓)」。
"""
import os
import re
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..")


class TestV86Consistency(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        cls.lsp = open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8").read()
        cls.dcl = open(os.path.join(ROOT, "lisp", "ljfc.dcl"), encoding="gbk").read()

    def body(self, name, size=1600):
        start = self.lsp.index("(defun %s " % name)
        m = re.search(r"\n\(defun |\n;;; =+", self.lsp[start + 10:])
        end = start + 10 + m.start() if m else start + size
        return self.lsp[start:end]

    def test_version_is_v86(self):
        self.assertIn('(setq *ljfc-version* "V8.6")', self.lsp)
        self.assertNotIn("V8.5", self.lsp)

    def test_custom93_default_matches_dcl_toggle(self):
        # DCL 默认勾选，配置初值也必须为 1，否则 load-main 会把勾去掉
        self.assertRegex(self.dcl, r'key = "cb_c93"[^\n]*value = "1"')
        cfg = self.lsp[self.lsp.index("(setq *ljfc-cfg*"):self.lsp.index("(defun ljfc-cfg ")]
        self.assertRegex(cfg, r"\(cons 'custom93\s+1\)")
        # reset-defaults 同样为 1
        rd = self.body("ljfc-reset-defaults", 4000)
        self.assertRegex(rd, r"\(cons 'custom93 1\)")

    def test_panel_numeric_tiles_strip_trailing_zeros(self):
        b = self.body("ljfc-load-main", 2600)
        for key, cfg, dec in [("t_slope_l", "slope-l", "2"), ("t_slope_r", "slope-r", "2"),
                              ("t_scale_x", "plot-x", "4"), ("t_scale_y", "plot-y", "4"),
                              ("t93cm", "z93cm", "2"), ("t_struct", "struct", "3"),
                              ("t_midoff", "midoff", "3")]:
            self.assertIn('(ljfc-set-tile "%s" (ljfc-fmt (ljfc-cfg \'%s) %s 0))' % (key, cfg, dec), b)
        for key in ("t_slope_l", "t_scale_x", "t93cm", "t_struct", "t_midoff"):
            self.assertNotRegex(b, r'\(ljfc-set-tile "%s" \(rtos' % key)

    def test_panel_default_values_match_dcl(self):
        b = self.body("ljfc-load-main", 2600)
        # 默认值来源与 DCL 一致：-2/-2, 25, 0.68, 0, 25,25,25,25
        self.assertIn("(cons 'slope-l      -2.0)", self.lsp)
        self.assertIn("(cons 'slope-r      -2.0)", self.lsp)
        self.assertIn("(cons 'z93cm        25.0)", self.lsp)
        self.assertIn("(cons 'struct       0.68)", self.lsp)
        self.assertIn("(cons 'midoff       0.0)", self.lsp)
        self.assertIn("(cons 'c93-list     \"25,25,25,25\")", self.lsp)
        self.assertIn('(ljfc-set-tile "t_c93" (ljfc-cfg \'c93-list))', b)

    def test_recognize_records_closed_flag(self):
        b = self.body("ljfc-recognize-sections", 1800)
        self.assertIn("(logand 1 (cdr (assoc 70 ed)))", b)
        self.assertIn("(list tv gv elev station midx closed)", b)

    def test_process_section_closed_diagnostic(self):
        b = self.body("ljfc-process-section", 6000)
        self.assertIn("closed (nth 5 sec)", b)
        self.assertIn("(cond (ground-verts \"已识别\")", b)
        self.assertIn('(closed "已识别(闭合轮廓)")', b)
        self.assertIn('(T "未识别(用顶面闭合)")', b)


if __name__ == "__main__":
    unittest.main()
