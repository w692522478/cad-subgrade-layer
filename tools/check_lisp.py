# -*- coding: utf-8 -*-
"""AutoLISP 静态检查：括号/引号配对、函数定义与调用、DCL 键匹配、
对话框回调交互函数禁令。"""

import os
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..")
LSP = os.path.join(ROOT, "lisp", "ljfc.lsp")
DCL = os.path.join(ROOT, "lisp", "ljfc.dcl")


def strip_comments_and_strings(text: str):
    """返回 (清理后文本, 字符串字面量列表)，跳过 ; 注释与 \"...\" 字符串。"""
    out = []
    strings = []
    i = 0
    n = len(text)
    in_str = False
    cur = []
    while i < n:
        c = text[i]
        if in_str:
            if c == '\\' and i + 1 < n:
                cur.append(text[i + 1])
                i += 2
                continue
            if c == '"':
                strings.append(''.join(cur))
                # 保留空引号占位，避免 (ssget "X" ...) 被剥离成 (ssget ...)
                # 导致程序化选择被误判为交互式
                out.append('""')
                in_str = False
                cur = []
            i += 1
            continue
        if c == '"':
            in_str = True
            cur = []
            i += 1
            continue
        if c == ';':
            while i < n and text[i] != '\n':
                i += 1
            continue
        out.append(c)
        i += 1
    return ''.join(out), strings


def check_parens(clean: str, label: str) -> int:
    depth = 0
    for idx, c in enumerate(clean):
        if c == '(':
            depth += 1
        elif c == ')':
            depth -= 1
            if depth < 0:
                print(f"[FAIL] {label}: 第 {idx} 处出现多余右括号")
                return 1
    if depth != 0:
        print(f"[FAIL] {label}: 括号未闭合，深度={depth}")
        return 1
    print(f"[OK] {label}: 括号配对正确")
    return 0


def check_functions(lsp_text: str, clean: str) -> int:
    errs = 0
    # 自定义函数定义（defun / defun-q）
    defs = set(re.findall(r'\(defun(?:-q)?\s+([^\s()]+)', clean, re.I))
    print(f"[INFO] 自定义函数 {len(defs)} 个: {', '.join(sorted(defs))}")

    # 关键函数必须存在
    required = {"C:LJFC", "C:DM", "ljfc-compute-layers", "ljfc-horizontal-intersections",
                "ljfc-build-bands", "ljfc-export-all", "ljfc-get-vertices",
                "ljfc-parse-thicks", "ljfc-number-layers"}
    missing = required - defs
    if missing:
        print(f"[FAIL] 缺少关键函数: {missing}")
        errs += 1
    else:
        print("[OK] 关键函数齐全")

    # 检查调用 ljfc-* 是否已定义
    called = set(re.findall(r'\((ljfc-[a-z0-9-]+)', clean, re.I))
    undef = called - defs - {"ljfc-cfg"}  # ljfc-cfg 是 local 变量用法，非调用定义
    # ljfc-cfg 确实定义为 defun，故上面无需排除；修正：
    undef = called - defs
    if undef:
        print(f"[FAIL] 调用了未定义的 ljfc-* 函数: {sorted(undef)}")
        errs += 1
    else:
        print("[OK] 所有 ljfc-* 调用均有定义")
    return errs


def check_dcl_keys(lsp_text: str, dcl_text: str, clean: str) -> int:
    errs = 0
    keys = set(re.findall(r'key\s*=\s*"([^"]+)"', dcl_text))
    used = set(re.findall(r'(?:get_tile|set_tile|action_tile)\s+"([^"]+)"', lsp_text))
    # 排除对话框名等非 key 用途
    used -= {"ljfc_main", "ljfc_help"}
    missing = used - keys
    if missing:
        print(f"[FAIL] LISP 引用了 DCL 中不存在的 key: {sorted(missing)}")
        errs += 1
    else:
        print(f"[OK] DCL key 匹配（定义了 {len(keys)} 个，使用 {len(used)} 个）")
    return errs


def check_dialog_interaction(lsp_text: str) -> int:
    """防止在模态对话框回调里调用命令行交互函数或弹出模态框。

    AutoCAD 在 start_dialog 期间会忽略 entsel/ssget/getfiled 等函数，
    表现为「按钮点了没反应」；alert 则会叠加第二个模态框打断流程。
    检查范围：action_tile 回调字符串本身 + 回调调用链上的所有函数
    （递归传递闭包，捕获多层间接调用）。

    ssget 判定：无参数或带过滤表 = 交互式（禁用）；
    ssget "X" / "C" / "CP" / "F" / "W" 等带模式字符串 = 程序化选择（安全）。
    """
    errs = 0
    # 无条件禁用的命令行交互函数 / 模态弹窗
    forbidden = ("entsel", "getfiled", "getpoint", "getstring", "getreal",
                 "getint", "getkword", "getangle", "getdist", "getcorner",
                 "getorient", "alert")

    # 1. 建立 defun 函数体索引（顶格 (defun 开始）
    lines = lsp_text.split("\n")
    starts = [i for i, l in enumerate(lines) if l.startswith("(defun ")]
    bodies = {}
    for k, s in enumerate(starts):
        e = starts[k + 1] if k + 1 < len(starts) else len(lines)
        m = re.match(r'\(defun\s+([^\s()]+)', lines[s])
        if m:
            body = "\n".join(lines[s:e])
            bodies[m.group(1)] = strip_comments_and_strings(body)[0]

    # 2. 提取所有 action_tile 回调字符串
    callbacks = re.findall(r'action_tile\s+"[^"]*"\s+"((?:[^"\\]|\\.)*)"', lsp_text)

    def bad_fns(code: str):
        bad = [f for f in forbidden if re.search(r'\(\s*' + f + r'\b', code, re.I)]
        # ssget：交互式形式（无参数 / 过滤表，含 ' 前缀）禁用；程序化模式字符串放行
        if re.search(r'\(\s*ssget\s*\)', code, re.I) or \
           re.search(r'\(\s*ssget\s+\'?\s*\(', code, re.I):
            bad.append("ssget(交互式)")
        return bad

    def called_fns(code: str):
        # 函数名后可能是空格或无参调用的直接右括号
        return re.findall(r'\(([A-Za-z][\w:*\-]*)(?=[\s\)])', code)

    for cb in callbacks:
        # 直接调用
        direct = bad_fns(cb)
        if direct:
            print(f"[FAIL] action_tile 回调直接调用交互函数 {direct}: {cb[:70]}")
            errs += 1
        # 递归传递闭包：沿回调调用链向下追踪所有函数
        visited = set()
        stack = [fn for fn in called_fns(cb) if fn in bodies]
        while stack:
            fn = stack.pop()
            if fn in visited:
                continue
            visited.add(fn)
            body = bodies[fn]
            bad = bad_fns(body)
            if bad:
                print(f"[FAIL] action_tile 回调链上的 {fn} 含交互函数 {bad}")
                errs += 1
            # 继续向下追踪该函数调用的函数
            for sub in called_fns(body):
                if sub in bodies and sub not in visited:
                    stack.append(sub)

    if errs == 0:
        print(f"[OK] 对话框回调链无交互函数（检查 {len(callbacks)} 个 action_tile，"
              f"递归 {len(bodies)} 个函数定义）")
    return errs


def check_dxf_point_safety(lsp_text: str) -> int:
    """防止 DXF 坐标组码被当标量使用导致 numberp 崩溃。

    group 10/11 在不同 CAD/实体下可能是标量 X 或点 (x y z)：
    直接 (cdr (assoc 10 ed)) 参与减法会把点当数字 -> 参数类型错误 numberp。
    规则：除健壮提取函数 ljfc-pt10/ljfc-pt11 的定义本身外，
    任何函数体不得直接出现 (cdr (assoc 10/11 ...))；必须调用 ljfc-pt10/pt11。
    """
    errs = 0
    lines = lsp_text.split("\n")
    starts = [i for i, l in enumerate(lines) if l.startswith("(defun ")]
    allowed = {"ljfc-pt10", "ljfc-pt11"}
    pat = re.compile(r'\(cdr\s*\(assoc\s+(10|11)\b', re.I)
    for k, s in enumerate(starts):
        m = re.match(r'\(defun\s+([^\s()]+)', lines[s])
        if not m:
            continue
        fn = m.group(1)
        if fn in allowed:
            continue
        e = starts[k + 1] if k + 1 < len(starts) else len(lines)
        body = "\n".join(lines[s:e])
        body_clean, _ = strip_comments_and_strings(body)
        hits = pat.findall(body_clean)
        if hits:
            print(f"[FAIL] {fn} 直接读取 DXF 组码 {hits}（应改用 ljfc-pt10/pt11）")
            errs += 1
    if errs == 0:
        print("[OK] DXF 坐标读取全部经健壮函数（无裸 cdr-assoc 10/11）")
    return errs


def check_v80_features(lsp_text: str, dcl_text: str) -> int:
    """V8.0 界面与 93区自定义分层护栏：防止改版回退/控件丢失。"""
    errs = 0
    dcl_keys = ["cb_c93", "t_c93", "cb_c96", "t_c96", "cb_c94", "t_c94",
                "t93cm", "t_struct", "t_max93", "btn_draw", "btn_ref",
                "btn_extract", "btn_data", "rb_zone_93", "cb_uniform",
                "cb_bylayer", "cb_keepref", "cb_midoff"]
    missing = [k for k in dcl_keys if f'key = "{k}"' not in dcl_text]
    if missing:
        print(f"[FAIL] V8.0 界面缺少控件: {missing}")
        errs += 1
    else:
        print(f"[OK] V8.0 界面控件齐全（{len(dcl_keys)} 项，含93区自定义分层）")
    lsp_marks = ["ljfc-parse-cm", "'custom93", "'c93-list", "'max93",
                 "'run-mode", "'zone-export", "ljfc-filter-zone",
                 "ljfc-draw-refline", "(cons 'c94          5)"]
    absent = [m for m in lsp_marks if m not in lsp_text]
    if absent:
        print(f"[FAIL] LISP 缺少 V8.0 逻辑: {absent}")
        errs += 1
    else:
        print("[OK] LISP V8.0 逻辑齐全（93区自定义/最大层数/导出区过滤/参照线）")
    return errs


def check_algorithm_parity(lsp_clean: str) -> int:
    """核对 AutoLISP 与 Python 参考算法的关键常量/公式一致。"""
    errs = 0
    checks = [
        (r'\(\/\s*\(\+\s*w-top\s*w-bot\)\s*2\.0\)', '梯形面积公式 (w-top+w-bot)/2'),
        (r'\(\-\s*etop\s*ebot\)', '面积乘以层厚 (etop-ebot)'),
        (r'1e-9', '交点容差 1e-9'),
    ]
    for pat, desc in checks:
        if re.search(pat, lsp_clean, re.I):
            print(f"[OK] {desc}")
        else:
            print(f"[FAIL] 未找到 {desc}")
            errs += 1
    return errs


def main():
    total = 0
    with open(LSP, encoding="utf-8") as f:
        lsp_text = f.read()
    with open(DCL, encoding="gbk") as f:
        dcl_text = f.read()

    lsp_clean, _ = strip_comments_and_strings(lsp_text)
    dcl_clean, _ = strip_comments_and_strings(dcl_text)

    total += check_parens(lsp_clean, "ljfc.lsp")
    total += check_parens(dcl_clean, "ljfc.dcl")
    total += check_functions(lsp_text, lsp_clean)
    total += check_dcl_keys(lsp_text, dcl_text, lsp_text)
    total += check_dialog_interaction(lsp_text)
    total += check_dxf_point_safety(lsp_text)
    total += check_v80_features(lsp_text, dcl_text)
    total += check_algorithm_parity(lsp_clean)

    print("\n" + ("=" * 40))
    if total == 0:
        print("静态检查全部通过")
    else:
        print(f"静态检查发现 {total} 处问题")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
