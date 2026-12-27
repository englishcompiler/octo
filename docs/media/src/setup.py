# Setup as a flow: five steps on one thread, with the one branch (no model on the machine yet).
W, H = 1600, 1010
steps = [
 ("Install.", "One line. It checks the download against its published checksum.", '<span class="r">$</span> curl -fsSL …/install.sh\n    | sh'),
 ("Type octo.", "No config yet, so it offers to build the body.", '<span class="w">No body on this machine yet.</span>\n<span class="w">Build one now?</span>'),
 ("It looks around.", "Which runtimes are installed, which models are on disk, how much memory there is.", 'Inkling-2-Mini   <span class="d">fits</span>\nneutrino-2       <span class="d">fits</span>\n<span class="d">16 GB memory</span>'),
 ("One question.", "It shows the body it would build and why, then asks once.", '<span class="w">Build this body?</span>\n<span class="r">❯</span> 1. Yes'),
 ("It proves the brain.", "One real start: the model answers and can call tools. Then the config is written.", '<span class="d">it answers</span>\n<span class="d">it calls tools</span>\n<span class="w">The body is ready.</span>'),
]
PW, PH, GAP, X0, Y0 = 272, 430, 26, 70, 270
cards = ""
for i, (t, p, term) in enumerate(steps):
    x = X0 + i * (PW + GAP)
    cards += '<div class="card step" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx"><div class="num">%d</div><h3>%s</h3><p>%s</p><pre class="term">%s</pre></div>' % (x, Y0, PW, PH, i + 1, t, p, term)
thread_y = Y0 + PH / 2
bx = X0 + 2 * (PW + GAP) + PW / 2          # the branch leaves step 3
html = '''<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="base.css"><style>
.page{width:%dpx;height:%dpx}
.title{position:absolute;left:70px;top:52px;font-size:104px}
.deck{position:absolute;left:74px;top:168px;width:1300px}
.step{padding:18px 18px 18px;display:flex;flex-direction:column}
.step h3{font-size:39px;padding-right:44px;min-height:78px}
.step p{font-size:22px;line-height:1.24;flex:1}
.step .term{white-space:pre;border-width:0;margin:0 -18px -18px;padding:12px 16px;font-size:14.5px;line-height:1.5;height:96px;overflow:hidden}
.num{position:absolute;right:-20px;top:-20px;width:60px;height:60px;border-radius:50%%;background:var(--blood);color:#fff;border:4px solid #000;display:flex;align-items:center;justify-content:center;font-family:"Futura-CondensedExtraBold","Futura",sans-serif;font-size:36px}
.branch{left:%dpx;top:790px;width:900px;height:132px;padding:16px 22px}
.branch h3{font-size:36px}
.branch p{font-size:23px;margin-top:4px}
.foot{position:absolute;left:70px;top:820px;width:420px;font-size:23px;font-weight:500;line-height:1.26}
.foot b{color:var(--blood)}
</style></head><body><div class="page">
<svg width="%d" height="%d"><g stroke="#d70000" stroke-width="7" fill="none" stroke-linecap="round" stroke-linejoin="round">
<path d="M%d %d L%d %d"/><path d="M%d %d L%d 790"/></g></svg>
<div class="head title">One command, one question.</div>
<div class="deck">Nothing is installed or downloaded without your yes.</div>
%s
<div class="card branch"><h3>No model on this machine yet?</h3><p>octo names one that fits your memory and asks once more: <span class="rule">Get it now?</span> It downloads the model, then carries on with step 5.</p></div>
<div class="foot"><b>Later.</b> Type /setup to rebuild the body, /model to put another model in a slot, /models to see what fits.</div>
</div></body></html>''' % (W, H, bx - 180, W, H, X0 + 20, thread_y, X0 + 5 * (PW + GAP) - GAP - 20, thread_y, bx, Y0 + PH, bx, cards)
open("setup.html", "w").write(html)
