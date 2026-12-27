# The banner at the top of the README, and the cards between the scenes of the video.
import sys
def web(cx, cy, ux, uy, stroke=7, colour="#d70000"):
    """The eight-thread web of the terminal panel, drawn as clean lines: rings at 2 and 3, tips at 4."""
    seg = []
    def L(x0, y0, x1, y1): seg.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (cx + x0 * ux, cy + y0 * uy, cx + x1 * ux, cy + y1 * uy))
    L(-9, 0, 9, 0); L(0, -4.5, 0, 4.5); L(-4.5, -4.5, 4.5, 4.5); L(-4.5, 4.5, 4.5, -4.5)
    for r in (2, 3):
        pts = [(-r, -r), (r, -r), (2 * r, 0), (r, r), (-r, r), (-2 * r, 0)]
        for a, b in zip(pts, pts[1:] + pts[:1]): L(a[0], a[1], b[0], b[1])
    return '<g stroke="%s" stroke-width="%s" stroke-linecap="round">%s</g>' % (colour, stroke, "".join(seg))
def hero():
    W, H = 1600, 700
    return W, H, '''<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="base.css"><style>
.page{width:%dpx;height:%dpx}
.word{position:absolute;left:560px;top:26px;font-size:330px;letter-spacing:-6px}
.say{position:absolute;left:574px;top:356px;font-size:50px;font-weight:700;line-height:1.1;width:960px}
.sub{position:absolute;left:574px;top:428px;font-size:29px;line-height:1.3;font-weight:500;width:960px}
.cmd{position:absolute;left:574px;top:560px;font-size:17.5px;padding:14px 20px;box-shadow:8px 8px 0 #d70000;white-space:pre}
</style></head><body><div class="page">
<svg width="%d" height="%d"><defs><pattern id="dots" width="16" height="16" patternUnits="userSpaceOnUse" patternTransform="rotate(30)"><circle cx="8" cy="8" r="3.4" fill="#d70000"/></pattern>
<radialGradient id="fade"><stop offset="0" stop-color="#fff"/><stop offset="0.75" stop-color="#fff" stop-opacity="0.85"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient><mask id="m"><circle cx="290" cy="350" r="300" fill="url(#fade)"/></mask></defs>
<circle cx="290" cy="350" r="300" fill="url(#dots)" opacity="0.2" mask="url(#m)"/>%s</svg>
<div class="head word">octo</div>
<div class="say">A local AI agent built like a body.</div>
<div class="sub">A brain that cannot touch anything, two hands, two legs, two tentacles, an ear, and a spine of plain code that keeps the rules. Every part can be a free model on your own machine.</div>
<div class="term cmd"><span class="r">$</span> curl -fsSL https://raw.githubusercontent.com/englishcompiler/octo/main/install.sh | sh
<span class="r">$</span> <span class="w">octo</span></div>
</div></body></html>''' % (W, H, W, H, web(290, 350, 28, 60))
def card(n, title, line, cmd=False):
    W, H = 872, 638
    num = '<div class="n">%s</div>' % n if n else ""
    return W, H, '''<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="base.css"><style>
.page{width:%dpx;height:%dpx}
.n{position:absolute;left:64px;top:150px;width:92px;height:92px;border-radius:50%%;background:var(--blood);color:#fff;border:4px solid #000;display:flex;align-items:center;justify-content:center;font-family:"Futura-CondensedExtraBold","Futura",sans-serif;font-size:56px}
.t{position:absolute;left:64px;top:%dpx;font-size:%dpx;width:640px}
.l{position:absolute;left:66px;top:%dpx;font-size:30px;font-weight:500;line-height:1.3;width:600px}
.cmd{position:absolute;left:66px;top:440px;font-size:15.5px;padding:12px 16px;box-shadow:6px 6px 0 #d70000;white-space:pre}
</style></head><body><div class="page">
<svg width="%d" height="%d">%s</svg>%s
<div class="head t">%s</div><div class="l">%s</div>%s
</div></body></html>''' % (W, H, 268 if n else 96, 92 if n else 210, 470 if n else 330, W, H, web(760, 150, 17, 36, 4.5), num, title, line,
        "" if not cmd else '<div class="term cmd"><span class="r">$</span> curl -fsSL https://raw.githubusercontent.com/englishcompiler/octo/main/install.sh | sh\n<span class="r">$</span> <span class="w">octo</span></div>')
if __name__ == "__main__":
    W, H, page = hero(); open("hero.html", "w").write(page)
    # The cards between the scenes of the tour: card0 opens it, card7 closes it.
    cards = [("", "octo", "A local AI agent built like a body. Six scenes, all of them the real screen.", False),
             ("1", "Set up with one question.", "octo looks at the models you already have and builds the body.", False),
             ("2", "Say what you want done.", "The brain plans and the hands act. You approve each change.", False),
             ("3", "Stay in charge.", "One command puts every file back. Three modes decide how much it asks.", False),
             ("4", "It runs its own models.", "Servers start when a task needs them and stop afterwards.", False),
             ("5", "Or just say it.", "What it heard lands in your input line first. Recorded with a synthetic voice file.", False),
             ("6", "It can use your computer.", "One app, and it asks before every action. Recorded with a stand-in notes app.", False),
             ("", "octo", "Free models, on your own machine.", True)]
    for i, (n, t, l, c) in enumerate(cards):
        W2, H2, page = card(n, t, l, c); open("card%d.html" % i, "w").write(page)
    print("ok")
