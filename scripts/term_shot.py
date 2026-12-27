#!/usr/bin/env python3
"""Turn what a terminal showed into a picture: an SVG of one screen, or an animated SVG of many.

Why this exists: the pictures in the README are the real screen of the real program, not
drawings of it. The screen is captured as text with its colour codes (`tmux capture-pane -e -p`)
and this script draws that text, cell by cell, as SVG. Nothing here knows about octo.

    term_shot.py still SCREEN.ansi OUT.svg [--title TEXT] [--cols N] [--rows N]
    term_shot.py film  FRAMES_DIR  OUT.svg [--title TEXT] [--cols N]

For `film`, FRAMES_DIR holds 0000.ansi, 0001.ansi, ... and times.txt: one line per frame with
the seconds that frame stays on screen. Rows that repeat between frames are stored once.
It needs only Python 3.
"""
import html
import os
import re
import sys
import unicodedata

CW, CH, PAD, BAR = 8.4, 18.0, 16.0, 30.0      # cell width and height, padding, title bar
BG, FG, CHROME = "#0e0e10", "#e8e6e3", "#1a1a1d"
FONT = "ui-monospace,'SF Mono',Menlo,Consolas,'DejaVu Sans Mono','Liberation Mono',monospace"
BASIC = ["#1c1c1c", "#d70000", "#5faf5f", "#d7af5f", "#5f87d7", "#af5faf", "#5fafaf", "#c6c6c6",
         "#767676", "#ff5f5f", "#87d787", "#ffd787", "#87afff", "#d787d7", "#87d7d7", "#ffffff"]


def colour256(n):
    if n < 16:
        return BASIC[n]
    if n < 232:
        n -= 16
        r, g, b = n // 36, (n // 6) % 6, n % 6
        lv = [0, 95, 135, 175, 215, 255]
        return "#%02x%02x%02x" % (lv[r], lv[g], lv[b])
    v = 8 + (n - 232) * 10
    return "#%02x%02x%02x" % (v, v, v)


def width(ch):
    if unicodedata.combining(ch):
        return 0
    return 2 if unicodedata.east_asian_width(ch) in ("W", "F") else 1


def cells(line):
    """One row of terminal text with colour codes -> [(char, column, colour, bold, dim)]."""
    out, col = [], 0
    fg, bold, dim = None, False, False
    i = 0
    while i < len(line):
        m = re.match(r"\x1b\[([0-9;]*)m", line[i:])
        if m:
            codes = [int(c) if c else 0 for c in m.group(1).split(";")] if m.group(1) else [0]
            k = 0
            while k < len(codes):
                c = codes[k]
                if c == 0:
                    fg, bold, dim = None, False, False
                elif c == 1:
                    bold = True
                elif c == 2:
                    dim = True
                elif c == 22:
                    bold, dim = False, False
                elif c == 39:
                    fg = None
                elif 30 <= c <= 37:
                    fg = BASIC[c - 30]
                elif 90 <= c <= 97:
                    fg = BASIC[c - 90 + 8]
                elif c == 38 and k + 2 < len(codes) and codes[k + 1] == 5:
                    fg = colour256(codes[k + 2])
                    k += 2
                elif c == 38 and k + 4 < len(codes) and codes[k + 1] == 2:
                    fg = "#%02x%02x%02x" % tuple(codes[k + 2:k + 5])
                    k += 4
                k += 1
            i += m.end()
            continue
        m = re.match(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b[()][0-9A-Za-z]|\x1b.", line[i:])
        if m:                                   # any other control sequence: not drawn
            i += m.end()
            continue
        ch = line[i]
        i += 1
        if ch in "\r\n":
            continue
        w = width(ch)
        if ch != " " and w:
            out.append((ch, col, fg, bold, dim))
        col += w
    return out


def row_svg(line):
    """A row as SVG text. Plain letters of one style go together; every other sign is placed on
    its own column, so box-drawing and symbols stay on the grid whatever font draws them."""
    runs, cur = [], None
    for ch, col, fg, bold, dim in cells(line):
        style = (fg, bold, dim)
        plain = ch.isascii()
        if cur and plain and cur["plain"] and cur["style"] == style and cur["col"] + len(cur["text"]) == col:
            cur["text"] += ch
        else:
            cur = {"text": ch, "col": col, "style": style, "plain": plain}
            runs.append(cur)
    parts = []
    for r in runs:
        fg, bold, dim = r["style"]
        attrs = ['x="%.1f"' % (r["col"] * CW)]
        if fg:
            attrs.append('fill="%s"' % fg)
        if bold:
            attrs.append('font-weight="700"')
        if dim:
            attrs.append('opacity="0.55"')
        if r["plain"] and len(r["text"]) > 1:
            attrs.append('textLength="%.1f"' % (len(r["text"]) * CW))
        parts.append("<tspan %s>%s</tspan>" % (" ".join(attrs), html.escape(r["text"])))
    return "".join(parts)


def chrome(w, h, title):
    dots = "".join('<circle cx="%d" cy="15" r="5.5" fill="%s"/>' % (20 + 18 * i, c)
                   for i, c in enumerate(["#d70000", "#8a8a8a", "#e8e6e3"]))
    label = '<text x="%.1f" y="19.5" fill="#8a8a8a" text-anchor="middle" font-size="12">%s</text>' % (w / 2, html.escape(title))
    return ('<rect width="%.0f" height="%.0f" rx="10" fill="%s"/>' % (w, h, BG)
            + '<path d="M0 10a10 10 0 0 1 10-10h%.0fa10 10 0 0 1 10 10v%.0fh-%.0fz" fill="%s"/>' % (w - 20, BAR - 10, w, CHROME)
            + dots + label)


def trim(rows):
    while rows and not cells(rows[-1]):
        rows.pop()
    return rows


def still(src, dst, title, cols, tall=0):
    rows = trim(open(src, encoding="utf-8", errors="replace").read().split("\n"))
    w = cols * CW + 2 * PAD
    h = BAR + max(len(rows), tall) * CH + 2 * PAD
    body = "".join('<text y="%.1f">%s</text>' % (BAR + PAD + (i + 0.75) * CH, row_svg(r)) for i, r in enumerate(rows) if cells(r))
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %.0f %.0f" width="%.0f" height="%.0f" font-family="%s" font-size="14">'
           % (w, h, w, h, FONT)
           + chrome(w, h, title)
           + '<g fill="%s" transform="translate(%.0f 0)" xml:space="preserve">%s</g></svg>' % (FG, PAD, body))
    open(dst, "w", encoding="utf-8").write(svg)
    print("%s: %d rows, %d bytes" % (dst, len(rows), len(svg)))


def film(src, dst, title, cols, tall=0):
    names = sorted(n for n in os.listdir(src) if n.endswith(".ansi"))
    times = [float(x) for x in open(os.path.join(src, "times.txt")).read().split()]
    frames = [open(os.path.join(src, n), encoding="utf-8", errors="replace").read().split("\n") for n in names]
    height = max(tall, max(len(trim(list(f))) for f in frames))
    w = cols * CW + 2 * PAD
    h = BAR + height * CH + 2 * PAD
    seen, defs, groups = {}, [], []
    for fi, rows in enumerate(frames):
        uses = []
        for i, r in enumerate(rows[:height]):
            if not cells(r):
                continue
            if r not in seen:
                seen[r] = len(seen)
                defs.append('<text id="r%d">%s</text>' % (seen[r], row_svg(r)))
            uses.append('<use href="#r%d" y="%.1f"/>' % (seen[r], BAR + PAD + (i + 0.75) * CH))
        groups.append('<g transform="translate(%.0f 0)">%s</g>' % (fi * w, "".join(uses)))
    total = sum(times[:len(frames)])
    keys, at = [], 0.0
    for fi in range(len(frames)):
        keys.append("%.4f%%{transform:translateX(-%.0fpx)}" % (100.0 * at / total, fi * w))
        at += times[fi]
    css = "@keyframes play{%s}#reel{animation:play %.2fs step-end infinite}" % ("".join(keys), total)
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %.0f %.0f" width="%.0f" height="%.0f" font-family="%s" font-size="14">'
           % (w, h, w, h, FONT)
           + "<style>%s</style>" % css
           + chrome(w, h, title)
           + '<defs><clipPath id="win"><rect x="0" y="%.0f" width="%.0f" height="%.0f"/></clipPath>%s</defs>' % (BAR, w, h - BAR, "".join(defs))
           + '<g clip-path="url(#win)"><g id="reel" fill="%s" xml:space="preserve"><g transform="translate(%.0f 0)">%s</g></g></g></svg>'
           % (FG, PAD, "".join(groups)))
    open(dst, "w", encoding="utf-8").write(svg)
    print("%s: %d frames, %.1f s, %d different rows, %d bytes" % (dst, len(frames), total, len(seen), len(svg)))


def main():
    args = sys.argv[1:]
    title, cols, tall = "octo", 100, 0
    for flag in ("--title", "--cols", "--rows"):
        if flag in args:
            i = args.index(flag)
            value = args[i + 1]
            del args[i:i + 2]
            if flag == "--title":
                title = value
            elif flag == "--cols":
                cols = int(value)
            else:
                tall = int(value)
    if len(args) != 3 or args[0] not in ("still", "film"):
        sys.exit(__doc__)
    (still if args[0] == "still" else film)(args[1], args[2], title, cols, tall)


if __name__ == "__main__":
    main()
