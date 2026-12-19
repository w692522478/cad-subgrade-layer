# -*- coding: utf-8 -*-
"""
等价性验证：把 AutoLISP 主程序的计算逻辑用 Python 忠实复刻，
与 geometry_ref.py 参考实现逐项比对，确保移植无偏差。

覆盖：
  1. 交点/面积几何内核（等厚分层，与参考实现比对）
  2. V4.0 新增：层厚组合串解析、96/95/94/93 分区层带构建、层号编排
  3. 分区分层面积合计 == 精确断面面积
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from geometry_ref import (  # noqa: E402
    compute_layers as ref_compute,
    make_trapezoid_section,
    trapezoid_area,
)

ROOT = os.path.join(os.path.dirname(__file__), "..")
EPS = 1e-9


# ---------- 忠实复刻 AutoLISP 计算逻辑 ----------
def lisp_dedup_sort(xs, eps=EPS):
    out = []
    for x in sorted(xs):
        if not out or abs(x - out[-1]) > eps:
            out.append(x)
    return out


def lisp_horizontal_intersections(verts, y, eps=EPS):
    xs = []
    for i in range(len(verts) - 1):
        x1, y1 = verts[i]
        x2, y2 = verts[i + 1]
        if abs(y2 - y1) <= eps:
            if abs(y - y1) <= eps:
                xs += [x1, x2]
        else:
            lo, hi = (y1, y2) if y1 < y2 else (y2, y1)
            if y >= lo - eps and y <= hi + eps:
                t = (y - y1) / (y2 - y1)
                xs.append(x1 + t * (x2 - x1))
    return lisp_dedup_sort(xs, eps)


def lisp_parse_thicks(s):
    """支持乘数写法：'0.2+0.3+0.25' -> [0.2,0.3,0.25]；'0.3*2+0.2' -> [0.3,0.3,0.2]"""
    out = []
    for part in s.split("+"):
        part = part.strip()
        if not part:
            continue
        if "*" in part:
            a, n = part.split("*", 1)
            v, cnt = float(a), int(n)
            if v > EPS and 0 < cnt < 1000:
                out.extend([v] * cnt)
        else:
            v = float(part)
            if v > EPS:
                out.append(v)
    return out


def lisp_build_bands(y_top, y_bot, cfg):
    """自上而下 96->95->94->93，返回 [(etop, ebot, thick, zone, color)]"""
    y = y_top
    out = []
    for zone_key, zone_no in (("z96", 96), ("z95", 95), ("z94", 94)):
        seq = lisp_parse_thicks(cfg.get(zone_key, ""))
        for thick in seq:
            if y - y_bot <= EPS:
                break
            d = min(thick, y - y_bot)
            out.append((y, y - d, d, zone_no, cfg.get("c" + str(zone_no), 7)))
            y -= d
    thicks93 = lisp_parse_thicks(cfg.get("z93", ""))
    thick93 = thicks93[0] if thicks93 else 0.3
    while y - y_bot > EPS:
        d = min(thick93, y - y_bot)
        out.append((y, y - d, d, 93, cfg.get("c93", 7)))
        y -= d
    return out


def lisp_compute(verts, bands):
    """按分区带计算层数据；层记录索引与 LISP 一致"""
    result = []
    for etop, ebot, thick, zone, color in bands:
        top_xs = lisp_horizontal_intersections(verts, etop)
        bot_xs = lisp_horizontal_intersections(verts, ebot)
        if len(bot_xs) >= 2:
            xl_top, xr_top = top_xs[0], top_xs[-1]
            xl_bot, xr_bot = bot_xs[0], bot_xs[-1]
            w_top, w_bot = xr_top - xl_top, xr_bot - xl_bot
            area = (w_top + w_bot) / 2.0 * (etop - ebot)
            result.append((etop, ebot, etop - ebot, w_top, w_bot,
                           area, xl_bot, xr_bot, xl_top, xr_top, zone, color))
    return result


def lisp_number_layers(layers, start):
    """自下而上编号：93区底层 = start；返回追加层号的层记录"""
    n = len(layers)
    out = []
    for i, L in enumerate(layers):
        out.append(tuple(list(L) + [start + (n - 1 - i)]))
    return out


def lisp_parse_cm(s):
    """V8.0 自定义层厚序列：cm、半角/全角逗号分隔、支持 * 乘数 -> 米列表"""
    for ch in (",", "，", ";", "；", " "):
        s = s.replace(ch, "+")
    return [v / 100.0 for v in lisp_parse_thicks(s)]


def lisp_build_bands_v80(y_top, y_bot, cfg):
    """V8.0 层带构建（忠实复刻 ljfc-build-bands）"""
    y = y_top
    out = []
    struct = cfg.get("struct", 0.0)
    if struct and struct > EPS:
        y = max(y_bot, y - struct)
    uniform = cfg.get("uniform", 0)
    l96 = (lisp_parse_cm(cfg.get("c96-list", "")) if cfg.get("custom96")
           else lisp_parse_thicks(cfg.get("z96", "")))
    l95 = lisp_parse_thicks(cfg.get("z95", ""))
    l94 = (lisp_parse_cm(cfg.get("c94-list", "")) if cfg.get("custom94")
           else lisp_parse_thicks(cfg.get("z94", "")))
    l93 = lisp_parse_cm(cfg.get("c93-list", "")) if cfg.get("custom93") else []
    if uniform:
        l96 = l95 = l94 = l93 = []
    for seq, zone in ((l96, 96), (l95, 95), (l94, 94)):
        for thick in seq:
            if y - y_bot <= EPS:
                break
            d = min(thick, y - y_bot)
            out.append((y, y - d, d, zone, cfg.get("c" + str(zone), 7)))
            y -= d
    parsed = lisp_parse_thicks(cfg.get("z93", ""))
    thick = parsed[0] if parsed else cfg.get("z93cm", 25.0) / 100.0
    if thick <= EPS:
        thick = 0.25
    last, seq, n, max93 = thick, list(l93), 0, cfg.get("max93", 0)
    while y - y_bot > EPS:
        if seq:
            thick = seq.pop(0)
            last = thick
        else:
            thick = last if l93 else thick
        if max93 > 0 and n >= max93 - 1:
            thick = y - y_bot
        d = min(thick, y - y_bot)
        if d <= EPS:
            d = y - y_bot
        out.append((y, y - d, d, 93, cfg.get("c93", 7)))
        y -= d
        n += 1
        if max93 > 0 and n >= max93:
            y = y_bot
    return out


def lisp_layer_bands(y_top, y_bot, t, eps=EPS):
    """旧版等厚层带（几何内核验证用）"""
    bands = []
    y = y_top
    while y > y_bot + eps:
        bottom = max(y - t, y_bot)
        bands.append((y, bottom))
        y = bottom
        if bottom <= y_bot + eps:
            y = y_bot
    return bands


def lisp_compute_equal(verts, thick, center_x):
    """旧版等厚分层（与参考实现比对）"""
    ys = [p[1] for p in verts]
    result = []
    for etop, ebot in lisp_layer_bands(max(ys), min(ys), thick):
        top_xs = lisp_horizontal_intersections(verts, etop)
        bot_xs = lisp_horizontal_intersections(verts, ebot)
        if len(bot_xs) >= 2:
            xl_top, xr_top = top_xs[0], top_xs[-1]
            xl_bot, xr_bot = bot_xs[0], bot_xs[-1]
            w_top, w_bot = xr_top - xl_top, xr_bot - xl_bot
            area = (w_top + w_bot) / 2.0 * (etop - ebot)
            result.append((etop, ebot, etop - ebot, w_top, w_bot,
                           area, xl_bot, xr_bot, xl_top, xr_top))
    return result


# ---------- 验证 ----------
def verify_equal(poly, thick, station="K1+200"):
    ref = ref_compute(poly, thick, station=station)
    lisp = lisp_compute_equal(poly, thick, 0.0)
    assert len(ref) == len(lisp), f"等厚层数不一致: {len(ref)} vs {len(lisp)}"
    for r, L in zip(ref, lisp):
        for name, a, b in (
            ("顶高程", r.elev_top, L[0]), ("底高程", r.elev_bot, L[1]),
            ("层厚", r.thickness, L[2]), ("顶宽", r.width_top, L[3]),
            ("底宽", r.width_bot, L[4]), ("面积", r.area, L[5]),
            ("底左X", r.x_left_bot, L[6]), ("底右X", r.x_right_bot, L[7]),
        ):
            assert abs(a - b) < 1e-9, f"{name} 不一致: ref={a} lisp={b}"
    total = sum(x[5] for x in lisp)
    print(f"[OK] 几何内核等价性：{len(lisp)} 层逐项一致，面积合计={total:.4f} m2")
    return lisp


def verify_thick_multiplier():
    """V7.2 层厚乘数写法 0.3*2+0.2 解析验证"""
    cases = [
        ("0.2+0.3+0.25", [0.2, 0.3, 0.25]),
        ("0.3*2+0.2", [0.3, 0.3, 0.2]),
        ("0.2*3+0.15*2", [0.2, 0.2, 0.2, 0.15, 0.15]),
        ("0.25", [0.25]),
    ]
    for s, expected in cases:
        got = lisp_parse_thicks(s)
        assert len(got) == len(expected), f"{s}: 层数 {len(got)} != {len(expected)}"
        for a, b in zip(got, expected):
            assert abs(a - b) < 1e-9, f"{s}: {got} != {expected}"
    print("[OK] 层厚乘数解析：0.3*2+0.2 → [0.3,0.3,0.2] 等 4 组用例通过")


def verify_zone_multiplier(poly, exact):
    """V7.2 默认配置（乘数写法）分区分层验证"""
    cfg = {
        "z96": "0.3*2+0.2", "c96": 1,
        "z95": "", "c95": 6,
        "z94": "0.2*2+0.3", "c94": 2,
        "z93": "0.3", "c93": 3,
    }
    ys = [p[1] for p in poly]
    bands = lisp_build_bands(max(ys), min(ys), cfg)
    layers = lisp_number_layers(lisp_compute(poly, bands), 1)

    zones = [L[10] for L in layers]
    n96, n94, n93 = zones.count(96), zones.count(94), zones.count(93)
    # 96区 0.3+0.3+0.2=0.8m → 3层；94区 0.2+0.2+0.3=0.7m → 3层；余 2.5m/0.3 → 9层(末层0.1)
    assert n96 == 3, f"96区应3层，实得{n96}"
    assert n94 == 3, f"94区应3层，实得{n94}"
    assert n93 == 9, f"93区应9层，实得{n93}"

    nos = [L[12] for L in layers]
    assert nos == list(range(len(layers), 0, -1)), f"层号编排错误: {nos}"
    assert all(L[11] == 1 for L in layers[:3]), "96区颜色错误"
    assert all(L[11] == 2 for L in layers[3:6]), "94区颜色错误"
    assert all(L[11] == 3 for L in layers[6:]), "93区颜色错误"

    total = sum(L[5] for L in layers)
    assert abs(total - exact) < 1e-6, f"分区面积合计 {total} != 精确值 {exact}"
    assert abs(layers[-1][1] - 0.0) < 1e-9, "末层未落到地面线"

    print(f"[OK] V7.2分区分层：96区{n96}/94区{n94}/93区{n93}层，"
          f"共{len(layers)}层，面积合计={total:.4f} m2（精确值 {exact:.4f}）")
    return layers


def verify_zones(poly, exact):
    cfg = {
        "z96": "0.2+0.2+0.2+0.2", "c96": 1,
        "z95": "", "c95": 6,
        "z94": "0.25+0.25+0.25", "c94": 2,
        "z93": "0.3", "c93": 3,
    }
    ys = [p[1] for p in poly]
    bands = lisp_build_bands(max(ys), min(ys), cfg)
    layers = lisp_number_layers(lisp_compute(poly, bands), 1)

    zones = [L[10] for L in layers]
    n96, n94, n93 = zones.count(96), zones.count(94), zones.count(93)
    assert n96 == 4, f"96区应4层，实得{n96}"
    assert n94 == 3, f"94区应3层，实得{n94}"
    assert n93 == 9, f"93区应9层，实得{n93}"

    nos = [L[12] for L in layers]
    assert nos == list(range(len(layers), 0, -1)), f"层号编排错误: {nos}"
    assert zones[:4] == [96] * 4 and zones[4:7] == [94] * 3
    assert zones[7:] == [93] * 9, f"93区顺序错误: {zones[7:]}"
    assert all(L[11] == 1 for L in layers[:4]), "96区颜色错误"
    assert all(L[11] == 2 for L in layers[4:7]), "94区颜色错误"
    assert all(L[11] == 3 for L in layers[7:]), "93区颜色错误"

    total = sum(L[5] for L in layers)
    assert abs(total - exact) < 1e-6, f"分区面积合计 {total} != 精确值 {exact}"
    assert abs(layers[-1][1] - 0.0) < 1e-9, "末层未落到地面线"

    print(f"[OK] 分区层带等价性：96区{n96}层/94区{n94}层/93区{n93}层，"
          f"共{len(layers)}层，层号{ nos[-1] }→{ nos[0] }，"
          f"面积合计={total:.4f} m2（精确值 {exact:.4f}）")
    return layers


def verify_v80_custom93(poly, exact):
    """V8.0：93区自定义分层 / 最大层数 / 统一层厚 / 结构层厚扣除"""
    base = {
        "z96": "0.2+0.2+0.2+0.2", "z94": "0.23+0.23+0.24", "z93": "0.25",
        "c96": 1, "c94": 5, "c93": 3, "z93cm": 25.0, "struct": 0.0,
        "custom96": 1, "c96-list": "20,20,20,20",
        "custom94": 1, "c94-list": "23,23,24",
        "custom93": 1, "c93-list": "25,30,20", "max93": 0, "uniform": 0,
    }
    ys = [p[1] for p in poly]
    ytop, ybot = max(ys), min(ys)

    # 1) 93区自定义层厚序列 + 序列用完按末层厚续分
    bands = lisp_build_bands_v80(ytop, ybot, base)
    layers = lisp_compute(poly, bands)
    z93 = [b[2] for b in bands if b[3] == 93]
    assert len([b for b in bands if b[3] == 96]) == 4, "96区应4层"
    assert len([b for b in bands if b[3] == 94]) == 3, "94区应3层"
    assert z93[:3] == [0.25, 0.30, 0.20], f"93区自定义层厚错误: {z93[:3]}"
    assert all(abs(t - 0.20) < 1e-9 for t in z93[3:-1]), "序列用完后未按末层厚续分"
    assert abs(sum(L[5] for L in layers) - exact) < 1e-6, "面积合计不等于精确断面面积"
    assert abs(bands[-1][1] - ybot) < 1e-9, "末层未落到地面线"
    print(f"[OK] 93区自定义分层：96区4/94区3/93区{len(z93)}层，"
          f"厚度序列{z93[:3]}→末层续分，面积={exact:.4f} m2")

    # 2) 本段落93区最大层数
    cfg = dict(base, max93=3)
    bands = lisp_build_bands_v80(ytop, ybot, cfg)
    assert len([b for b in bands if b[3] == 93]) == 3, "93区最大层数限制失效"
    assert abs(bands[-1][1] - ybot) < 1e-9, "限层后末层未补足到地面线"
    print("[OK] 93区最大层数：限3层且末层补足到地面线")

    # 3) 统一层厚分层
    cfg = dict(base, uniform=1, custom93=0)
    bands = lisp_build_bands_v80(ytop, ybot, cfg)
    assert all(b[3] == 93 for b in bands), "统一层厚分层应全部归93区"
    assert all(abs(b[2] - 0.25) < 1e-9 for b in bands[:-1]), "统一层厚未生效"
    print(f"[OK] 统一层厚分层：{len(bands)}层，全部按93区层厚0.25m")

    # 4) 结构层厚扣除（分层从路基顶开始）
    cfg = dict(base, struct=0.68)
    bands = lisp_build_bands_v80(ytop, ybot, cfg)
    assert abs(bands[0][0] - (ytop - 0.68)) < 1e-9, "结构层厚未从设计顶面扣除"
    print(f"[OK] 结构层厚扣除：顶层由 {ytop}m 降至 {bands[0][0]:.2f}m（路基顶）")

    # 5) cm 序列解析
    assert lisp_parse_cm("20,20,20,20") == [0.2] * 4
    assert lisp_parse_cm("25*4+20") == [0.25] * 4 + [0.2]
    assert lisp_parse_cm("23，23，24") == [0.23, 0.23, 0.24]
    print("[OK] 自定义层厚cm解析：半角/全角逗号、乘数写法均正确")
    return layers


def export_sample_csv(layers, poly, center_x, path, station="K1+200"):
    lines = ["桩号,区,层号,层厚,偏距,高程,层面积,提取位置"]
    for L in layers:
        etop, ebot, th, area, xl, xr, zone, no = (
            L[0], L[1], L[2], L[5], L[6], L[7], L[10], L[12])
        for pos, x in (("左", xl), ("中", center_x), ("右", xr)):
            lines.append(
                f"{station},{zone}区-第{no}层,{th:.4f},{x-center_x:.4f},"
                f"{ebot:.4f},{area:.4f},{x:.4f},{pos}"
            )
    with open(path, "w", encoding="utf-8-sig") as f:
        f.write("\n".join(lines))
    print(f"[OK] 样例 CSV 已生成: {path}")


def main():
    poly = make_trapezoid_section(h=4.0, top_w=12.0, slope=1.5)
    exact = trapezoid_area(poly + [poly[0]])
    print(f"标准梯形断面：上底12 下底24 高4，精确面积={exact:.4f} m2\n")

    print("1) 等厚分层（几何内核回归）")
    verify_equal(poly, 0.4)
    verify_equal(poly, 0.3)

    print("\n2) 分区层厚组合（V4.0 逻辑）")
    verify_zones(poly, exact)

    print("\n3) V7.2 层厚乘数写法")
    verify_thick_multiplier()
    layers = verify_zone_multiplier(poly, exact)

    print("\n4) V8.0 93区自定义分层/最大层数/统一层厚/结构层厚")
    verify_v80_custom93(poly, exact)

    out = os.path.join(ROOT, "samples", "sample_layer_data.csv")
    export_sample_csv(layers, poly, 0.0, out)
    print("\n全部等价性验证通过")


if __name__ == "__main__":
    main()
