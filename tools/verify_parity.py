# -*- coding: utf-8 -*-
"""
等价性验证：把 AutoLISP 主程序的计算逻辑用 Python 忠实复刻，
与 geometry_ref.py 参考实现逐项比对，确保移植无偏差。

同时生成样例断面的分层数据 CSV，供人工核对。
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


# ---- 忠实复刻 AutoLISP ljfc.lsp 的计算逻辑 ----
def lisp_dedup_sort(xs, eps=1e-9):
    out = []
    for x in sorted(xs):
        if not out or abs(x - out[-1]) > eps:
            out.append(x)
    return out


def lisp_horizontal_intersections(verts, y, eps=1e-9):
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


def lisp_layer_bands(y_top, y_bot, t, eps=1e-9):
    bands = []
    y = y_top
    while y > y_bot + eps:
        bottom = y - t
        if bottom < y_bot:
            bottom = y_bot
        bands.append((y, bottom))
        y = bottom
        if bottom <= y_bot + eps:
            y = y_bot
    return bands


def lisp_compute(verts, thick, center_x):
    ys = [p[1] for p in verts]
    y_top, y_bot = max(ys), min(ys)
    result = []
    for etop, ebot in lisp_layer_bands(y_top, y_bot, thick):
        top_xs = lisp_horizontal_intersections(verts, etop)
        bot_xs = lisp_horizontal_intersections(verts, ebot)
        if len(bot_xs) >= 2:
            xl_top, xr_top = top_xs[0], top_xs[-1]
            xl_bot, xr_bot = bot_xs[0], bot_xs[-1]
            w_top = xr_top - xl_top
            w_bot = xr_bot - xl_bot
            area = (w_top + w_bot) / 2.0 * (etop - ebot)
            result.append((etop, ebot, etop - ebot, w_top, w_bot,
                           area, xl_bot, xr_bot, xl_top, xr_top))
    return result


def verify(verts, thick, center_x=None, station="K1+200"):
    ref = ref_compute(verts, thick, station=station)
    if center_x is None:
        center_x = ref[0].midpoint_x
    lisp = lisp_compute(verts, thick, center_x)

    assert len(ref) == len(lisp), f"层数不一致: {len(ref)} vs {len(lisp)}"
    for r, L in zip(ref, lisp):
        pairs = [
            ("顶高程", r.elev_top, L[0]),
            ("底高程", r.elev_bot, L[1]),
            ("层厚", r.thickness, L[2]),
            ("顶宽", r.width_top, L[3]),
            ("底宽", r.width_bot, L[4]),
            ("面积", r.area, L[5]),
            ("底左X", r.x_left_bot, L[6]),
            ("底右X", r.x_right_bot, L[7]),
        ]
        for name, a, b in pairs:
            assert abs(a - b) < 1e-9, f"{name} 不一致: ref={a} lisp={b}"
    total = sum(x[5] for x in lisp)
    print(f"[OK] 等价性通过：{len(lisp)} 层，逐项数值一致，面积合计={total:.4f} m2")
    return lisp


def export_sample_csv(lisp, verts, center_x, path, station="K1+200"):
    lines = ["桩号,填筑层名称,层厚,偏距,高程,层面积,X坐标,Y坐标,提取位置"]
    for idx, L in enumerate(lisp, start=1):
        etop, ebot, th, wt, wb, area, xl, xr = L[:8]
        for pos, x in (("左", xl), ("中", center_x), ("右", xr)):
            lines.append(
                f"{station},第{idx}层,{th:.4f},{x-center_x:.4f},{ebot:.4f},"
                f"{area:.4f},{x:.4f},{ebot:.4f},{pos}"
            )
    with open(path, "w", encoding="utf-8-sig") as f:
        f.write("\n".join(lines))
    print(f"[OK] 样例 CSV 已生成: {path}")


def main():
    poly = make_trapezoid_section(h=4.0, top_w=12.0, slope=1.5)
    exact = trapezoid_area(poly + [poly[0]])
    print(f"标准梯形断面：上底12 下底24 高4，精确面积={exact:.4f} m2")

    lisp = verify(poly, 0.4, station="K1+200")
    total = sum(x[5] for x in lisp)
    assert abs(total - exact) < 1e-6, "分层面积合计与精确面积不符"

    # 非整除层厚（末层截断）
    print("\n非整除层厚 0.3m 验证：")
    lisp2 = verify(poly, 0.3, station="K2+050")
    assert abs(lisp2[-1][1] - 0.0) < 1e-9, "末层底高程应截到地面"

    out = os.path.join(ROOT, "samples", "sample_layer_data.csv")
    export_sample_csv(lisp, poly, 0.0, out)
    print("\n全部等价性验证通过")


if __name__ == "__main__":
    main()
