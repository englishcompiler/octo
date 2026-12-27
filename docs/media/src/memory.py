# Turn-taking: two large models on a small machine, never in memory together.
W, H = 1600, 930
X0, X1 = 520, 1510           # the time axis
def x(f): return X0 + (X1 - X0) * f
lanes = [("brain", "a large model", 360), ("hands", "a second large model", 500), ("legs", "a small model", 640)]
spans = {  # lane -> [(from, to, kind)]
 "brain": [(0.00, 0.40, "on"), (0.40, 0.66, "rest"), (0.66, 1.00, "on")],
 "hands": [(0.40, 0.66, "on")],
 "legs":  [(0.00, 1.00, "small")],
}
bars = ""
for name, sub, y in lanes:
    for a, b, kind in spans[name]:
        h = 30 if kind == "small" else 84
        fill = {"on": "#d70000", "rest": "url(#hatch)", "small": "#000"}[kind]
        bars += '<rect x="%.0f" y="%.0f" width="%.0f" height="%d" fill="%s" stroke="#000" stroke-width="4"/>' % (x(a), y - h / 2, x(b) - x(a), h, fill)
labels = "".join('<div class="lane" style="top:%dpx"><b>%s</b><span>%s</span></div>' % (y - 44, n, s) for n, s, y in lanes)
marks = [(0.20, "The brain thinks"), (0.53, "A hand writes the edit"), (0.83, "The brain reads the result")]
ticks = "".join('<div class="mark" style="left:%.0fpx">%s</div>' % (x(f), t) for f, t in marks)
html = '''<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="base.css"><style>
.page{width:%dpx;height:%dpx}
.title{position:absolute;left:70px;top:52px;font-size:104px}
.deck{position:absolute;left:74px;top:168px;width:1300px}
.lane{position:absolute;left:74px;width:420px;height:88px;display:flex;flex-direction:column;justify-content:center}
.lane b{font-family:"Futura-CondensedExtraBold","Futura",sans-serif;font-size:46px;line-height:1}
.lane span{font-size:24px;font-weight:500}
.mark{position:absolute;top:268px;transform:translateX(-50%%);font-size:24px;font-weight:700;white-space:nowrap}
.note{position:absolute;font-size:23px;font-weight:600;color:#000;white-space:nowrap}
.key{position:absolute;left:70px;right:70px;top:760px;display:flex;gap:44px;border-top:4px solid #000;padding-top:16px}
.key div{flex:1;font-size:24px;line-height:1.26;font-weight:500}
.key b{color:var(--blood)}
</style></head><body><div class="page">
<svg width="%d" height="%d">
 <defs><pattern id="hatch" width="14" height="14" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="14" height="14" fill="#fff"/><rect width="5" height="14" fill="#d70000"/></pattern></defs>
 <line x1="%d" y1="700" x2="%d" y2="700" stroke="#000" stroke-width="4"/><path d="M%d 700 l-18 -10 v20 z" fill="#000"/>
 %s
 <g stroke="#000" stroke-width="3" stroke-dasharray="6 8"><line x1="%.0f" y1="300" x2="%.0f" y2="700"/><line x1="%.0f" y1="300" x2="%.0f" y2="700"/></g>
</svg>
<div class="head title">Two big models, one laptop.</div>
<div class="deck">octo starts a model’s server when a task needs it and stops it afterwards. Two large models are never in memory at the same moment.</div>
%s%s
<div class="note" style="left:%.0fpx;top:341px;transform:translateX(-50%%);background:#fff;border:3px solid #000;padding:2px 12px">gives its memory back</div>
<div class="note" style="left:%dpx;top:706px">one task, start to finish</div>
<div class="key">
 <div><b>You start nothing.</b> No server to launch, no port to remember. /up, /ps and /down are there when you want the brain kept warm.</div>
 <div><b>It fits.</b> In the tour’s coding task, on 16 GB of memory, free memory never fell below 25%%.</div>
 <div><b>Any runtime.</b> A model is a URL that speaks the OpenAI-style chat API. Setup finds the runtimes and models you already have.</div>
</div>
</div></body></html>''' % (W, H, W, H, X0, X1 + 30, X1 + 34, bars, x(0.40), x(0.40), x(0.66), x(0.66), labels, ticks, x(0.53), X0)
open("memory.html", "w").write(html)
