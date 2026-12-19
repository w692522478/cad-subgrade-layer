# -*- coding: utf-8 -*-
"""
路基分层核心几何算法 —— Python 参考实现

用途：
  1. 作为 AutoLISP 主程序 (lisp/ljfc.lsp) 的等价性验证基准；
  2. 生成测试断面，校验分层线、高程、面积、偏距、坐标的数值正确性。

坐标约定（与 CASS / 横断面图一致）：
  - X 轴：偏距方向，中桩为 0，向左为负、向右为正；
  - Y 轴：高程方向，向上为正；
  - 图面坐标即实地坐标（横断面图按实地坐标绘制）。

算法要点：
  - 分层线为水平线段：高程自区顶线最高点起，每降一个层厚 t 画一条；
  - 每条分层线与区顶线（多段线）求交，取最左/最右交点作为该层左右边坡点；
  - 每层面积用梯形公式 (上宽 + 下宽) / 2 * t，对单峰梯形断面为精确值；
  - 提取点支持：左交点 / 中桩 / 右交点 / 区顶线节点。
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import List, Optional, Tuple

Point = Tuple[float, float]


@dataclass
class Layer:
    """单个分层断面的计算结果。"""

    index: int                 # 层序号，自顶部路床往下 1..n
    name: str                  # 层名称，如「第1层」
    elev_top: float            # 层顶高程
    elev_bot: float            # 层底高程
    thickness: float           # 层厚
    width_top: float           # 层顶宽度
    width_bot: float           # 层底宽度
    area: float                # 层面积（梯形法）
    x_left_bot: float          # 层底左交点 X
    x_right_bot: float         # 层底右交点 X
    x_left_top: float          # 层顶左交点 X
    x_right_top: float         # 层顶右交点 X
    station: str               # 桩号
    midpoint_x: float          # 中桩 X（偏距基准）
    points: List[dict]         # 提取点集合

    def as_row(self) -> dict:
        """把本层按每个提取点展开成数据行。"""
        rows = []
        for p in self.points:
            rows.append({
                "桩号": self.station,
                "填筑层名称": self.name,
                "层厚": round(self.thickness, 4),
                "偏距": round(p["offset"], 4),
                "高程": round(p["elev"], 4),
                "层面积": round(self.area, 4),
                "X坐标": round(p["x"], 4),
                "Y坐标": round(p["y"], 4),
                "提取位置": p["pos"],
            })
        return rows


def _dedup(xs: List[float], eps: float = 1e-9) -> List[float]:
    """去重并排序交点 X。"""
    out: List[float] = []
    for x in sorted(xs):
        if not out or abs(x - out[-1]) > eps:
            out.append(x)
    return out


def horizontal_intersections(polyline: List[Point], y: float,
                             eps: float = 1e-9) -> List[float]:
    """
    计算水平线 Y=y 与折线 polyline 的所有交点 X（已排序去重）。

    对每一段 (x1,y1)-(x2,y2)：
      - 水平段（y1==y2）：仅当 y 与该段高程相等时，纳入该段两个端点；
      - 一般段：当 y 落在 [min(y1,y2), max(y1,y2)] 内时线性插值求 X。
    """
    xs: List[float] = []
    n = len(polyline)
    for i in range(n - 1):
        x1, y1 = polyline[i]
        x2, y2 = polyline[i + 1]
        if abs(y2 - y1) <= eps:
            if abs(y - y1) <= eps:
                xs.extend((x1, x2))
            continue
        lo, hi = (y1, y2) if y1 < y2 else (y2, y1)
        if lo - eps <= y <= hi + eps:
            t = (y - y1) / (y2 - y1)
            xs.append(x1 + t * (x2 - x1))
    return _dedup(xs, eps)


def layer_thicknesses(y_top: float, y_bot: float, t: float,
                      eps: float = 1e-9) -> List[Tuple[float, float]]:
    """生成逐层 (层顶高程, 层底高程)；末层不足 t 时截到 y_bot。"""
    if t <= 0:
        raise ValueError("层厚必须大于 0")
    if y_top <= y_bot:
        raise ValueError("区顶线最高点必须高于最低点")
    bands: List[Tuple[float, float]] = []
    y = y_top
    while y > y_bot + eps:
        bottom = max(y - t, y_bot)
        bands.append((y, bottom))
        y = bottom
        if bottom <= y_bot + eps:
            break
    return bands


def compute_layers(polyline: List[Point], thickness: float,
                   station: str = "K0+000",
                   name_prefix: str = "第", name_suffix: str = "层",
                   center_x: Optional[float] = None,
                   eps: float = 1e-9) -> List[Layer]:
    """
    主算法：由区顶线（多段线）与层厚计算所有分层及提取数据。

    center_x 为空时取区顶线最高点区段的中点作为中桩（偏距基准）。
    """
    if len(polyline) < 2:
        raise ValueError("区顶线至少需要 2 个顶点")
    if thickness <= 0:
        raise ValueError("层厚必须大于 0")

    ys = [p[1] for p in polyline]
    y_top, y_bot = max(ys), min(ys)

    # 中桩：取最高点（路床顶）水平区段的中点
    if center_x is None:
        top_xs = [p[0] for p in polyline if abs(p[1] - y_top) <= eps]
        center_x = (min(top_xs) + max(top_xs)) / 2.0

    bands = layer_thicknesses(y_top, y_bot, thickness, eps)
    layers: List[Layer] = []

    for idx, (etop, ebot) in enumerate(bands, start=1):
        top_xs = horizontal_intersections(polyline, etop, eps)
        bot_xs = horizontal_intersections(polyline, ebot, eps)
        if len(bot_xs) < 2:
            continue  # 该高程已超出边坡范围，跳过

        xl_top, xr_top = top_xs[0], top_xs[-1]
        xl_bot, xr_bot = bot_xs[0], bot_xs[-1]
        w_top = xr_top - xl_top
        w_bot = xr_bot - xl_bot
        actual_t = etop - ebot
        area = (w_top + w_bot) / 2.0 * actual_t

        # 提取点：左交点 / 中桩 / 右交点 / 区顶线节点（落在本层底高程上的）
        pos_defs = [
            ("左", xl_bot),
            ("中", center_x),
            ("右", xr_bot),
        ]
        for vx, vy in polyline:
            if abs(vy - ebot) <= eps:
                pos_defs.append(("节点", vx))

        points = []
        for pos, x in pos_defs:
            points.append({
                "pos": pos,
                "x": x,
                "y": ebot,
                "offset": x - center_x,
                "elev": ebot,
            })

        layers.append(Layer(
            index=idx,
            name=f"{name_prefix}{idx}{name_suffix}",
            elev_top=etop,
            elev_bot=ebot,
            thickness=actual_t,
            width_top=w_top,
            width_bot=w_bot,
            area=area,
            x_left_bot=xl_bot,
            x_right_bot=xr_bot,
            x_left_top=xl_top,
            x_right_top=xr_top,
            station=station,
            midpoint_x=center_x,
            points=points,
        ))

    return layers


def trapezoid_area(polyline: List[Point]) -> float:
    """用鞋带公式计算闭合折线（区顶线 + 地面基线）围成的精确面积。"""
    a = 0.0
    n = len(polyline)
    for i in range(n):
        x1, y1 = polyline[i]
        x2, y2 = polyline[(i + 1) % n]
        a += x1 * y2 - x2 * y1
    return abs(a) / 2.0


def make_trapezoid_section(h: float = 4.0, top_w: float = 12.0,
                           slope: float = 1.5) -> List[Point]:
    """构造标准梯形填方断面：路床顶宽 top_w，边坡 1:slope，填高 h。"""
    half = top_w / 2.0
    foot = half + slope * h
    return [(-foot, 0.0), (-half, h), (half, h), (foot, 0.0)]


def demo() -> None:
    """演示：标准梯形断面，验证分层面积之和 == 精确梯形面积。"""
    poly = make_trapezoid_section()
    layers = compute_layers(poly, thickness=0.4, station="K1+200")
    total = sum(L.area for L in layers)
    exact = trapezoid_area(poly + [poly[0]])
    print(f"层数={len(layers)}")
    print(f"分层面积合计={total:.4f} m2")
    print(f"鞋带公式精确面积={exact:.4f} m2")
    print(f"误差={abs(total - exact):.6f} m2")
    rows = layers[0].as_row()
    print("第1层提取数据（首行示例）:")
    print(rows[0])


if __name__ == "__main__":
    demo()
