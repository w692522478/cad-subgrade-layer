# -*- coding: utf-8 -*-
"""V8.1 参照线分层（复刻 路基分层2.0之参照线分层 视频）回归测试。

覆盖：
  1. 界面：重复工具条已删除（识别/图层设置、断面/输出设置、首层填筑设置、恢复默认、帮助、取消）
  2. 流程：命令行 5 步提示顺序与视频一致，参照线分层按钮直达该流程
  3. 几何：梳状参照线识别、层界深度提取、按深度分层与分区配色、普通顶面线回退
"""
import os
import re
import sys
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..")
sys.path.insert(0, os.path.join(ROOT, "tools"))

from geometry_ref import (  # noqa: E402
    horizontal_intersections,
    make_trapezoid_section,
)

PROMPTS = [
    "请选择横断面多段线对象<退出键取消选择>:",
    "请选择原地面多段线对象<退出键取消选择>:",
    "请点选设计横断面路中线参照点>",
    "请选择参照标准分层多段线对象<退出键取消选择>:",
    "请点选分层参照标准线基准点>:",
]


# ---------------- LISP 逻辑的 Python 镜像 ----------------
def is_comb(verts, eps=1e-6):
    n = len(verts)
    if n < 3:
        return False
    hcnt = 0
    lev = []
    for i in range(n - 1):
        a, b = verts[i], verts[i + 1]
        if abs(b[1] - a[1]) <= eps:
            hcnt += 1
        if not any(abs(y - a[1]) <= eps for y in lev):
            lev.append(a[1])
    return hcnt >= 2 and len(lev) >= 2 and 2 * hcnt >= n - 1


def ref_depths(verts, base_y, eps=1e-6):
    out = []
    for v in verts:
        d = base_y - v[1]
        if d > eps and not any(abs(x - d) <= eps for x in out):
            out.append(d)
    return sorted(out)


def build_comb(poly, base_top, depths):
    """把层界深度列表转成梳状参照线（与 LISP ljfc-save-refpoly 生成顺序一致）。"""
    pts = []
    for d in depths:
        y = base_top - d
        xs = horizontal_intersections(poly, y)
        if len(xs) >= 2:
            pts.append((xs[0], y))
            pts.append((xs[-1], y))
    return pts


def zone_of(depth, struct=0.68, sum96=0.8, sum94=0.7, uniform=False):
    if depth < struct - 1e-6:
        return None
    if uniform:
        return (93, 3)
    rel = depth - struct
    if rel < sum96 - 1e-6:
        return (96, 1)
    if rel < sum96 + sum94 - 1e-6:
        return (94, 5)
    return (93, 3)


class TestDialogCleanup(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        with open(os.path.join(ROOT, "lisp", "ljfc.dcl"), "rb") as f:
            cls.dcl = f.read().decode("gbk")
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            cls.lsp = f.read()
        m = re.search(r"ljfc_main\s*:\s*dialog\s*\{(.*?)^\}", cls.dcl, re.S | re.M)
        cls.main = m.group(1) if m else ""

    def test_duplicate_toolbar_removed(self):
        for key in ("btn_recognize", "btn_output", "btn_first",
                    "btn_default", "btn_help"):
            self.assertNotIn(f'key = "{key}"', self.main, key)

    def test_main_buttons_kept(self):
        for key in ("btn_draw", "btn_ref", "btn_extract", "btn_data"):
            self.assertIn(f'key = "{key}"', self.main, key)

    def test_main_dialog_only_one_button_row(self):
        # 4 个主功能按钮 + 1 个 DCL 必需的 is_cancel 小关闭按钮
        self.assertEqual(self.main.count(": button "), 5)
        self.assertIn('key = "cancel"', self.main)
        self.assertIn("is_cancel = true", self.main)

    def test_lsp_no_dead_action_tiles(self):
        for key in ("btn_recognize", "btn_output", "btn_first",
                    "btn_default", "btn_help"):
            self.assertNotIn(f'(action_tile "{key}"', self.lsp, key)
            self.assertNotIn(f'(get_tile "{key}")', self.lsp, key)

    def test_main_has_cancel_action_tile(self):
        # DCL 要求对话框必须有 is_cancel 按钮，主面板关闭按钮必须接线返回 0
        start = self.lsp.index("(defun ljfc-dialog (")
        end = self.lsp.index(";;; ==================== 处理单个断面", start)
        body = self.lsp[start:end]
        self.assertIn('(action_tile "cancel" "(done_dialog 0)")', body)

    def test_every_dialog_has_ok_or_cancel_button(self):
        # 防止再犯「对话框既无确定又无取消按钮」的加载错误
        dialogs = {}
        for m in re.finditer(r"([a-zA-Z_][a-zA-Z0-9_]*)\s*:\s*dialog\s*\{", self.dcl):
            i = m.end() - 1
            depth = 0
            for j in range(i, len(self.dcl)):
                if self.dcl[j] == "{":
                    depth += 1
                elif self.dcl[j] == "}":
                    depth -= 1
                    if depth == 0:
                        dialogs[m.group(1)] = self.dcl[i:j + 1]
                        break
        self.assertTrue(dialogs)
        for name, body in dialogs.items():
            ok = re.search(r'is_cancel\s*=\s*true', body) or re.search(r'is_default\s*=\s*true', body) \
                 or re.search(r":\s*(ok_button|ok_cancel|ok_cancel_help)\b", body)
            self.assertIsNotNone(ok, f"{name} 缺少 is_cancel/is_default 按钮")


class TestRefFlowText(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            cls.lsp = f.read()
        start = cls.lsp.index("(defun ljfc-ref-layering ")
        end = cls.lsp.index(";;; ==================== 主命令", start)
        cls.body = cls.lsp[start:end]

    def test_prompts_in_video_order(self):
        idx = [self.body.index(p) for p in PROMPTS]
        self.assertEqual(idx, sorted(idx), idx)

    def test_startup_tips_present(self):
        for tip in ("原地面、横断面线必须分别为一条完整的多段线且必须相交",
                    "多段线顶点顺序必须为从左向右",
                    "软件分层后自己检查分层厚度"):
            self.assertIn(tip, self.lsp, tip)

    def test_pick_polyline_uses_entsel_outside_dialog(self):
        self.assertIn("(defun ljfc-pick-polyline", self.lsp)
        self.assertIn("(entsel msg)", self.lsp)

    def test_ref_button_dispatches_to_interactive_flow(self):
        main = self.lsp[self.lsp.index("(defun C:LJFC "):]
        self.assertIn("(if (= (ljfc-cfg 'run-mode) 1)", main)
        self.assertIn("(ljfc-ref-layering)", main)
        self.assertIn('(action_tile "btn_ref"', self.lsp)

    def test_helper_functions_defined(self):
        for fn in ("ljfc-print-ref-tips", "ljfc-pick-polyline", "ljfc-y-at-x",
                   "ljfc-ref-is-comb", "ljfc-ref-depths", "ljfc-ref-zone",
                   "ljfc-save-refpoly", "ljfc-ref-layers", "ljfc-ref-layering"):
            self.assertIn(f"(defun {fn} ", self.lsp, fn)

    def test_keepref_saves_comb_polyline(self):
        self.assertIn('(ljfc-save-refpoly layers "LJFC-REF")', self.body)
        self.assertIn('"LWPOLYLINE"', self.lsp)


class TestRefGeometry(unittest.TestCase):

    def setUp(self):
        self.poly = make_trapezoid_section(h=4.0, top_w=12.0, slope=1.5)
        self.top = 4.0
        self.depths = [0.68, 0.88, 1.08, 1.28, 1.48, 1.71, 1.94, 2.18,
                       2.48, 2.78, 3.08]

    def test_trapezoid_outline_is_not_comb(self):
        self.assertFalse(is_comb(self.poly))

    def test_comb_roundtrip_depths(self):
        comb = build_comb(self.poly, self.top, self.depths)
        self.assertTrue(is_comb(comb))
        got = ref_depths(comb, self.top)
        self.assertEqual(len(got), len(self.depths))
        for a, b in zip(got, self.depths):
            self.assertAlmostEqual(a, b, places=6)

    def test_zone_classification_matches_reference_section(self):
        self.assertIsNone(zone_of(0.50))            # 结构层内不画
        self.assertEqual(zone_of(0.88), (96, 1))    # 96区 红
        self.assertEqual(zone_of(1.46), (96, 1))    # 96区内
        self.assertEqual(zone_of(1.48), (94, 5))    # 96区底界(0.68+0.8)归94区
        self.assertEqual(zone_of(1.71), (94, 5))    # 94区 蓝
        self.assertEqual(zone_of(2.16), (94, 5))    # 94区内
        self.assertEqual(zone_of(2.18), (93, 3))    # 94区底界(0.68+0.8+0.7)归93区
        self.assertEqual(zone_of(2.48), (93, 3))    # 93区 绿
        self.assertEqual(zone_of(2.48, uniform=True), (93, 3))

    def test_lines_at_depths_clipped_to_section(self):
        widths = []
        for d in self.depths:
            xs = horizontal_intersections(self.poly, self.top - d)
            self.assertGreaterEqual(len(xs), 2, d)
            widths.append(xs[-1] - xs[0])
        # 越往下越宽（1:1.5 边坡），且水平线关于中桩对称
        for a, b in zip(widths, widths[1:]):
            self.assertGreater(b, a)
        xs = horizontal_intersections(self.poly, self.top - 0.88)
        self.assertAlmostEqual((xs[0] + xs[-1]) / 2.0, 0.0, places=6)

    def test_depth_below_ground_dropped(self):
        xs = horizontal_intersections(self.poly, self.top - 5.0)
        self.assertLess(len(xs), 2)


if __name__ == "__main__":
    unittest.main()
