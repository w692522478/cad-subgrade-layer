# -*- coding: utf-8 -*-
"""护栏自测：确认静态检查器能拦截模态对话框内的交互函数。"""
import os
import sys
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..")
sys.path.insert(0, os.path.join(ROOT, "tools"))
from check_lisp import check_dialog_interaction, check_dxf_point_safety


class TestDialogInteractionGuard(unittest.TestCase):

    def test_direct_entsel_in_callback_is_rejected(self):
        """回调里直接写 (entsel) 必须报错"""
        code = '(action_tile "btn_pick" "(entsel)")'
        self.assertGreater(check_dialog_interaction(code), 0)

    def test_indirect_entsel_in_callee_is_rejected(self):
        """回调调用的函数体内含 entsel 也必须报错（旧版 bug 形态）"""
        code = '''(defun ljfc-pick-layer (tile / e)
  (setq e (car (entsel)))
)
(action_tile "btn_pick" "(ljfc-pick-layer \\"t_layer\\")")'''
        self.assertGreater(check_dialog_interaction(code), 0)

    def test_getfiled_in_callback_is_rejected(self):
        """getfiled 同样是命令行交互函数"""
        code = '(action_tile "btn_browse" "(getfiled \\"dir\\" \\"\\" \\"csv\\" 1)")'
        self.assertGreater(check_dialog_interaction(code), 0)

    def test_apply_pattern_passes(self):
        """正确写法：回调只 done_dialog，交互在 start_dialog 返回后执行"""
        code = '''(defun ljfc-pick-layer-apply (cfg / e)
  (setq e (car (entsel)))
  (ljfc-cfg-set cfg e)
)
(defun ljfc-dialog (dcl / r)
  (action_tile "btn_pick" "(done_dialog 10)")
  (setq r (start_dialog))
  (if (= r 10) (ljfc-pick-layer-apply 'top-layer))
)'''
        self.assertEqual(check_dialog_interaction(code), 0)

    def test_alert_in_callback_chain_is_rejected(self):
        """alert 在回调链里弹第二个模态框，必须报错"""
        code = '''(defun ljfc-read-main ()
  (alert "层数不足")
)
(action_tile "accept" "(ljfc-read-main) (done_dialog 1)")'''
        self.assertGreater(check_dialog_interaction(code), 0)

    def test_deep_chain_entsel_is_rejected(self):
        """递归传递闭包：回调→A→B→C 三层，C 含 entsel 也必须报错"""
        code = '''(defun ljfc-a () (ljfc-b))
(defun ljfc-b () (ljfc-c))
(defun ljfc-c () (entsel))
(action_tile "btn" "(ljfc-a)")'''
        self.assertGreater(check_dialog_interaction(code), 0)

    def test_programmatic_ssget_is_allowed(self):
        """程序化 ssget "X" / "C" 不提示用户，不得误报"""
        code = '''(defun ljfc-scan ()
  (ssget "X" '((0 . "LWPOLYLINE")))
  (ssget "C" '(0 0 0) '(10 10 0))
)
(action_tile "btn" "(ljfc-scan)")'''
        self.assertEqual(check_dialog_interaction(code), 0)

    def test_interactive_ssget_is_rejected(self):
        """交互式 ssget（无参数/过滤表）提示用户选对象，必须报错"""
        code = '''(defun ljfc-pick ()
  (ssget '((0 . "LWPOLYLINE")))
)
(action_tile "btn" "(ljfc-pick)")'''
        self.assertGreater(check_dialog_interaction(code), 0)

    def test_real_source_passes(self):
        """真实源码必须通过"""
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            self.assertEqual(check_dialog_interaction(f.read()), 0)


class TestDxfPointSafetyGuard(unittest.TestCase):
    """护栏：DXF 坐标组码不得裸用（点样式 (x y z) 会被当数字 -> numberp）"""

    def test_bare_assoc10_is_rejected(self):
        """函数里直接 (cdr (assoc 10 ed)) 参与运算必须报错"""
        code = '''(defun ljfc-bad (ed)
  (setq x (cdr (assoc 10 ed)))
  (- x 1.0)
)'''
        self.assertGreater(check_dxf_point_safety(code), 0)

    def test_bare_assoc11_is_rejected(self):
        code = '''(defun ljfc-bad (ed)
  (list (cdr (assoc 11 ed)) (cdr (assoc 21 ed)))
)'''
        self.assertGreater(check_dxf_point_safety(code), 0)

    def test_robust_helpers_are_allowed(self):
        """健壮函数 ljfc-pt10/pt11 内部读组码是合法的"""
        code = '''(defun ljfc-pt10 (ed / g10)
  (setq g10 (cdr (assoc 10 ed)))
  (if (listp g10) (list (car g10) (cadr g10)) g10)
)
(defun ljfc-pt11 (ed / g11)
  (setq g11 (cdr (assoc 11 ed)))
  (if (listp g11) (list (car g11) (cadr g11)) g11)
)'''
        self.assertEqual(check_dxf_point_safety(code), 0)

    def test_real_source_passes(self):
        with open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8") as f:
            self.assertEqual(check_dxf_point_safety(f.read()), 0)


if __name__ == "__main__":
    unittest.main()
