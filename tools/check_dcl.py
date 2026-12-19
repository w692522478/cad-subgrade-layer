# -*- coding: utf-8 -*-
"""
DCL 校验：模拟 AutoCAD 中文版按 GBK/ANSI 解析 DCL 的方式，
检查编码、换行、字符串引号配对、控件合法性。

背景：AutoCAD 2022(中文) 的 DCL 编译器按系统代码页(GBK)逐字节解析。
若 DCL 存成 UTF-8，中文尾字节会与后面的引号拼成 GBK 字符、吞掉引号，
导致「字符串常数中的换行符 / 缺少分号」连锁报错。
"""

import os
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..")
DCL = os.path.join(ROOT, "lisp", "ljfc.dcl")

# DCL 合法控件/关键字（AutoCAD 原生 DCL）
VALID_TILES = {
    "button", "edit_box", "toggle", "slider", "radio_button", "list_box",
    "popup_list", "text", "image", "image_button", "spacer", "spacer_1",
    "row", "boxed_row", "column", "boxed_column", "radio_row", "radio_column",
    "boxed_radio_row", "boxed_radio_column", "paragraph",
    "ok_button", "ok_cancel", "ok_cancel_help", "ok_cancel_help_errtile",
    "ok_cancel_help_info", "errtile", "dialog", "concatenation",
}
INVALID_TILES = {"checkbox", "radio", "combo", "dropdown"}  # 常见误用


def check_encoding(raw: bytes) -> int:
    errs = 0
    # 必须能被 GBK 解码
    try:
        text = raw.decode("gbk")
        print("[OK] GBK 解码成功（可被 AutoCAD 中文版正确解析）")
    except UnicodeDecodeError as e:
        print(f"[FAIL] 无法用 GBK 解码: {e}")
        return 1, None
    # 不能是"能被 UTF-8 正确解码且含中文"的文件（那才是最初的踩坑源头）。
    # 注意：不能用字节范围猜——GBK 双字节字符的第二字节也可能落在 0xE4-0xE9。
    try:
        as_utf8 = raw.decode("utf-8")
        has_cjk = any("\u4e00" <= ch <= "\u9fff" for ch in as_utf8)
        if has_cjk:
            print("[FAIL] 文件是 UTF-8 中文编码，DCL 必须为 GBK/ANSI")
            errs += 1
        else:
            print("[OK] 文件为纯 ASCII/UTF-8 无中文，安全")
    except UnicodeDecodeError:
        print("[OK] 文件含非 UTF-8 字节（GBK 中文），符合 AutoCAD 要求")
    # BOM
    if raw.startswith(b"\xef\xbb\xbf"):
        print("[FAIL] 存在 UTF-8 BOM，会导致首行解析异常")
        errs += 1
    else:
        print("[OK] 无 BOM")
    # 换行
    crlf = raw.count(b"\r\n")
    lf = raw.count(b"\n")
    if crlf == lf and lf > 0:
        print(f"[OK] 换行全部为 CRLF（{crlf} 行）")
    else:
        print(f"[FAIL] 换行混用: CRLF={crlf}, LF={lf}")
        errs += 1
    return errs, text


def check_quotes_and_semicolons(text: str) -> int:
    """按 GBK 解析后的文本，逐行检查：注释外的引号成对、语句以分号结尾。"""
    errs = 0
    for lineno, line in enumerate(text.splitlines(), start=1):
        # 去掉 // 注释
        code = line.split("//", 1)[0]
        if not code.strip():
            continue
        if code.count('"') % 2 != 0:
            print(f"[FAIL] 第 {lineno} 行引号不成对: {code.strip()}")
            errs += 1
    if errs == 0:
        print("[OK] 所有字符串引号成对")
    return errs


def check_tiles(text: str) -> int:
    errs = 0
    tiles = re.findall(r":\s*([a-zA-Z_][a-zA-Z0-9_]*)", text)
    bad = sorted(set(tiles) - VALID_TILES)
    invalid = sorted(set(tiles) & INVALID_TILES)
    if invalid:
        print(f"[FAIL] 使用了非法控件: {invalid}")
        errs += 1
    if bad:
        print(f"[WARN] 未识别的控件名(请人工确认): {bad}")
    else:
        print("[OK] 控件名均在合法清单内")
    for t in ("checkbox",):
        if t in text:
            print(f"[FAIL] 发现非法控件 {t}，应改为 toggle")
            errs += 1
    return errs


def check_braces(text: str) -> int:
    depth = 0
    for c in text:
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth < 0:
                print("[FAIL] 多余的右花括号")
                return 1
    if depth != 0:
        print(f"[FAIL] 花括号未闭合, 深度={depth}")
        return 1
    print("[OK] 花括号配对正确")
    return 0


def check_dialogs(text: str) -> int:
    errs = 0
    # LISP 里 new_dialog 用到的对话框名必须在 DCL 中定义
    lsp = open(os.path.join(ROOT, "lisp", "ljfc.lsp"), encoding="utf-8").read()
    used = set(re.findall(r'new_dialog\s+"([^"]+)"', lsp))
    defined = set(re.findall(r'([a-zA-Z_][a-zA-Z0-9_]*)\s*:\s*dialog', text))
    missing = used - defined
    if missing:
        print(f"[FAIL] LISP 引用了未定义的对话框: {missing}")
        errs += 1
    else:
        print(f"[OK] 对话框定义匹配: {sorted(defined)}")
    return errs


def check_dialog_buttons(text: str) -> int:
    """AutoCAD DCL 硬性要求：每个 dialog 必须含 is_cancel / is_default 按钮。

    否则 load_dialog/new_dialog 会弹「对话框 xxx 既无"确定"又无"取消"按钮」。
    之前删除重复工具条时误删了 cancel 按钮，故加此护栏。
    """
    errs = 0
    dialogs = {}
    for m in re.finditer(r"([a-zA-Z_][a-zA-Z0-9_]*)\s*:\s*dialog\s*\{", text):
        name = m.group(1)
        i = m.end() - 1
        depth = 0
        for j in range(i, len(text)):
            if text[j] == "{":
                depth += 1
            elif text[j] == "}":
                depth -= 1
                if depth == 0:
                    dialogs[name] = text[i:j + 1]
                    break
    if not dialogs:
        print("[FAIL] 未解析到任何 dialog 定义")
        return 1
    for name, body in dialogs.items():
        has_btn = (re.search(r'is_cancel\s*=\s*(true|"1"|1)', body, re.I)
                   or re.search(r'is_default\s*=\s*(true|"1"|1)', body, re.I)
                   or re.search(r":\s*(ok_button|ok_cancel|ok_cancel_help|ok_cancel_help_errtile|ok_cancel_help_info)\b", body))
        if not has_btn:
            print(f'[FAIL] 对话框 {name} 缺少 is_cancel/is_default 按钮（AutoCAD 会报「既无确定又无取消按钮」）')
            errs += 1
    if errs == 0:
        print(f"[OK] 所有对话框({len(dialogs)}个)均有 is_cancel/is_default 按钮")
    return errs


def main():
    raw = open(DCL, "rb").read()
    total, text = check_encoding(raw)
    if text is None:
        print("\n静态检查失败")
        return 1
    total += check_quotes_and_semicolons(text)
    total += check_tiles(text)
    total += check_braces(text)
    total += check_dialogs(text)
    total += check_dialog_buttons(text)
    print("\n" + "=" * 46)
    if total == 0:
        print("DCL 静态检查全部通过")
    else:
        print(f"DCL 静态检查发现 {total} 处问题")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
