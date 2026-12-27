# One task as a comic strip: six panels in reading order, joined by one red thread.
W, H = 1600, 1300
PW, PH = 470, 420
xs = [66, 565, 1064]; ys = [270, 790]
panels = [
 ("You ask.", "Before anything else the spine runs the tests, so the starting point is a fact.",
  '<span class="r">❯</span> <span class="w">The tests are failing. Find the</span>\n<span class="w">  causes and fix them.</span>\n<span class="d">  tests before: 8 of 28 tests fail</span>'),
 ("The brain plans.", "It cannot open a file or run a command. It asks a leg to look.",
  '<span class="r">●</span> <span class="w">leg_read</span>  <span class="d">storehouse/pricing.py ·</span>\n<span class="d">  bulk_discount_rate and line_total</span>'),
 ("A leg points.", "A small model answers with line numbers. The spine quotes those lines from the file, so a leg cannot misquote code.",
  '<span class="d">  ⎿ 2.2s  in=1637 out=48  (apfel)</span>\n<span class="d">  ⎿ 1.3s  in=588 out=84  (apfel)</span>'),
 ("A hand drafts.", "One narrow job in a fresh context: a small replacement in one file.",
  '<span class="w">--- a/storehouse/pricing.py</span>\n<span class="r">-        if qty &gt; minimum:</span>\n<span class="w">+        if qty &gt;= minimum:</span>'),
 ("The gate decides.", "You say yes or no. Then the tests run, and an edit that breaks more of them is undone.",
  '<span class="w">Apply this change?</span>\n<span class="r">❯</span> 1. Yes\n<span class="d">  ⎿ kept: changed storehouse/pricing.py</span>\n<span class="d">    · all 28 tests pass</span>'),
 ("Finished means the tests agree.", "The brain says it is done. The spine runs the tests once more before it believes that.",
  '<span class="d">  tests</span>  all 28 tests pass\n<span class="d">         (before: 8 of 28 tests fail)</span>\n<span class="d">  work </span>  9 turns, 2 edits kept, 109 s'),
]
cards = ""; centres = []
for i, (title, text, term) in enumerate(panels):
    x, y = xs[i % 3], ys[i // 3]
    centres.append((x + PW / 2, y + PH / 2))
    cards += '''<div class="card panel" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx"><div class="num">%d</div><h3>%s</h3><p>%s</p><pre class="term">%s</pre></div>''' % (x, y, PW, PH, i + 1, title, text, term)
# The thread: along the top row, down the right side, back along the bottom row.
c = centres
gap = (ys[0] + PH + ys[1]) / 2 + 4
path = "M%d %d L%d %d L%d %d L%d %d L%d %d L%d %d L%d %d L%d %d" % (c[0][0], c[0][1], c[1][0], c[1][1], c[2][0], c[2][1], c[2][0], gap, c[3][0], gap, c[3][0], c[3][1], c[4][0], c[4][1], c[5][0], c[5][1])
html = '''<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="base.css"><style>
.page{width:%dpx;height:%dpx}
.title{position:absolute;left:70px;top:52px;font-size:104px}
.deck{position:absolute;left:74px;top:168px;width:1250px}
.panel{padding:20px 24px 20px;display:flex;flex-direction:column}
.panel h3{font-size:44px;padding-right:64px;min-height:88px}
.panel p{font-size:24.5px;line-height:1.24;margin-top:6px;flex:1}
.panel .term{white-space:pre;border-width:0;margin:0 -24px -20px;padding:14px 24px;font-size:17.5px;line-height:1.5;height:136px;overflow:hidden}
.num{position:absolute;right:-22px;top:-22px;width:68px;height:68px;border-radius:50%%;background:var(--blood);color:#fff;border:4px solid #000;display:flex;align-items:center;justify-content:center;font-family:"Futura-CondensedExtraBold","Futura",sans-serif;font-size:40px}
.foot{position:absolute;left:70px;right:70px;top:1232px;font-size:24px;font-weight:500;border-top:4px solid #000;padding-top:14px}
.foot b{color:var(--blood)}
</style></head><body><div class="page">
<svg width="%d" height="%d"><path d="%s" stroke="#d70000" stroke-width="7" fill="none" stroke-linejoin="round" stroke-linecap="round"/></svg>
<div class="head title">One task, panel by panel.</div>
<div class="deck">How a task moves through the body. The lines on black are the screen’s own, from a recorded run.</div>
%s
<div class="foot"><b>Three ways to work.</b> Read-only: nothing is changed. Ask: every edit and command waits for your yes. Auto: the gate still runs the tests and undoes what breaks them. Esc stops the work; /undo puts every file back.</div>
</div></body></html>''' % (W, H, W, H, path, cards)
open("task.html", "w").write(html)
