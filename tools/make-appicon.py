#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成 App 图标（1024×1024 PNG）—— 纯 Python，不依赖 PIL/numpy。

为什么手写：
    开发机是 Windows，没有 Xcode，也就没有 actool 能把图片转成 AppIcon。
    干脆用 SDF（有向距离场）自己画一张 —— 圆角、折角、文字线都能解析式抗锯齿，
    不用超采样。

画的是什么：
    白底渐变方块 + 一张带折角的白色文档 + 一行蓝色标题线 + 两行灰色正文线。
    简洁、对比强，小尺寸（桌面图标 60pt）下也认得出。

用法：
    python tools/make-appicon.py
    # 产物：App/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png
"""

import math
import os
import struct
import sys
import zlib

SIZE = 1024

# ---- 配色 ----
BG_TOP = (0x60, 0xA5, 0xFA)      # 浅蓝
BG_BOTTOM = (0x1D, 0x4E, 0xD8)   # 深蓝
DOC = (0xFF, 0xFF, 0xFF)         # 文档白
FOLD = (0xBF, 0xDB, 0xFE)        # 折角浅蓝
TITLE_LINE = (0x25, 0x63, 0xEB)  # 标题线：品牌蓝
BODY_LINE = (0xCB, 0xD5, 0xE1)   # 正文线：灰

# ---- 版面（画布 1024）----
DOC_L, DOC_R = 292, 732
DOC_T, DOC_B = 236, 788
DOC_RADIUS = 44
FOLD_SIZE = 128

LINES = [
    # (左, 上, 右, 下, 圆角, 颜色)
    (352, 400, 672, 444, 22, TITLE_LINE),
    (352, 492, 648, 536, 22, BODY_LINE),
    (352, 584, 600, 628, 22, BODY_LINE),
]


def clamp01(v):
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def sd_rounded_rect(px, py, left, top, right, bottom, radius):
    """圆角矩形的有向距离场：内部为负、外部为正。"""
    cx = (left + right) / 2.0
    cy = (top + bottom) / 2.0
    hw = (right - left) / 2.0 - radius
    hh = (bottom - top) / 2.0 - radius
    qx = abs(px - cx) - hw
    qy = abs(py - cy) - hh
    ax = qx if qx > 0 else 0.0
    ay = qy if qy > 0 else 0.0
    inner = qx if qx > qy else qy
    if inner > 0:
        inner = 0.0
    return math.sqrt(ax * ax + ay * ay) + inner - radius


def write_png(path, width, height, rgba):
    """把 RGBA 字节写成 PNG。rgba 长度必须是 width*height*4。"""
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # 每行的 filter 字节：0 = None
        raw += rgba[y * stride:(y + 1) * stride]

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def render():
    n = SIZE
    buf = bytearray(n * n * 4)

    # 1) 背景：对角渐变
    last = n - 1
    for y in range(n):
        row = y * n * 4
        for x in range(n):
            t = (x + y) / float(2 * last)
            r = int(BG_TOP[0] + (BG_BOTTOM[0] - BG_TOP[0]) * t)
            g = int(BG_TOP[1] + (BG_BOTTOM[1] - BG_TOP[1]) * t)
            b = int(BG_TOP[2] + (BG_BOTTOM[2] - BG_TOP[2]) * t)
            i = row + x * 4
            buf[i] = r
            buf[i + 1] = g
            buf[i + 2] = b
            buf[i + 3] = 255

    def blend(x, y, color, coverage):
        if coverage <= 0.0:
            return
        a = clamp01(coverage)
        i = (y * n + x) * 4
        inv = 1.0 - a
        buf[i] = int(buf[i] * inv + color[0] * a)
        buf[i + 1] = int(buf[i + 1] * inv + color[1] * a)
        buf[i + 2] = int(buf[i + 2] * inv + color[2] * a)
        buf[i + 3] = 255

    # 2) 文档：圆角矩形，减去右上角一个折角切口
    #    折角切口是一条从 (DOC_R-FOLD_SIZE, DOC_T) 到 (DOC_R, DOC_T+FOLD_SIZE) 的斜线。
    cut_x1 = DOC_R - FOLD_SIZE
    cut_y1 = DOC_T + FOLD_SIZE
    inv_sqrt2 = 1.0 / math.sqrt(2.0)

    for y in range(DOC_T - 2, DOC_B + 2):
        for x in range(DOC_L - 2, DOC_R + 2):
            d_rect = sd_rounded_rect(x + 0.5, y + 0.5, DOC_L, DOC_T, DOC_R, DOC_B, DOC_RADIUS)
            # 到折角斜线的有向距离（正值 = 切口外）
            d_cut = ((x + 0.5) - cut_x1) * inv_sqrt2 + ((y + 0.5) - DOC_T) * (-inv_sqrt2)
            d = d_rect if d_rect > d_cut else d_cut
            coverage = clamp01(0.5 - d)
            if coverage > 0.0:
                blend(x, y, DOC, coverage)

    # 3) 折角：被切掉的那个三角形，画成浅蓝
    for y in range(DOC_T - 2, cut_y1 + 2):
        for x in range(cut_x1 - 2, DOC_R + 2):
            px = x + 0.5
            py = y + 0.5
            d_top = DOC_T - py          # 上边以内
            d_right = px - DOC_R        # 右边以内
            d_cut = ((px - cut_x1) * inv_sqrt2 + (py - DOC_T) * (-inv_sqrt2))
            d = max(d_top, d_right, -d_cut)
            coverage = clamp01(0.5 - d)
            if coverage > 0.0:
                blend(x, y, FOLD, coverage)

    # 4) 文字线
    for (l, t, r, b, radius, color) in LINES:
        for y in range(t - 2, b + 2):
            for x in range(l - 2, r + 2):
                d = sd_rounded_rect(x + 0.5, y + 0.5, l, t, r, b, radius)
                coverage = clamp01(0.5 - d)
                if coverage > 0.0:
                    blend(x, y, color, coverage)

    return buf


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out_dir = os.path.join(
        os.path.dirname(here), "App", "Resources", "Assets.xcassets", "AppIcon.appiconset"
    )
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "icon-1024.png")

    print("画图标…")
    buf = render()
    write_png(out, SIZE, SIZE, buf)
    print("写到 %s（%.0f KB）" % (out, os.path.getsize(out) / 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main())
