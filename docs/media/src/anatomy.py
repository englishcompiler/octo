# The body as a web: eight parts on eight threads, held together by the spine's rings.
import math
W, H = 1600, 1290
hub = (800, 690)
parts = [  # key, centre, size, title, line, rule, red?
    ("brain",        (800, 395),  (470, 150), "brain",        "Plans and decides.", "No files, no shell: it can only call a limb.", True),
    ("hand_write",   (1352, 540), (380, 146), "hand_write",   "Edits one file.", "Every edit passes the gate.", False),
    ("hand_run",     (1352, 740), (380, 146), "hand_run",     "Picks the command.", "Every command passes the gate.", False),
    ("tentacle_act", (1245, 950), (400, 146), "tentacle_act", "One click or keystroke.", "You approve every action.", False),
    ("ear",          (800, 1010), (400, 146), "ear",          "Your voice, as text.", "Only you open it. No model can.", False),
    ("tentacle_see", (355, 950),  (400, 146), "tentacle_see", "What is on screen?", "One app: the one you opened.", False),
    ("leg_read",     (248, 740),  (380, 146), "leg_read",     "Which lines?", "It points; the spine quotes the file.", False),
    ("leg_find",     (248, 540),  (380, 146), "leg_find",     "Where is it?", "Looks only. Never touches.", False),
]
def along(c, f): return (hub[0] + (c[0] - hub[0]) * f, hub[1] + (c[1] - hub[1]) * f)
threads = "".join('<line x1="%d" y1="%d" x2="%d" y2="%d"/>' % (hub[0], hub[1], p[1][0], p[1][1]) for p in parts)
def ring(f):
    pts = [along(p[1], f) for p in parts]
    return '<polygon points="%s"/>' % " ".join("%.0f,%.0f" % q for q in pts)
def mid(f, i, j):
    a, b = along(parts[i][1], f), along(parts[j][1], f)
    return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
inner, outer = 0.30, 0.52
gate = mid(outer, 0, 1); reflex = mid(inner, 7, 0)
cards = ""
for key, c, (w, h), title, line, rule, red in parts:
    cards += '<div class="card%s" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx"><h3>%s</h3><p>%s <span class="rule">%s</span></p></div>' % (
        " red" if red else "", c[0] - w / 2, c[1] - h / 2, w, h, title, line, rule)
html = '''<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="base.css"><style>
.page{width:%dpx;height:%dpx}
.title{position:absolute;left:70px;top:52px;font-size:104px}
.deck{position:absolute;left:74px;top:168px;width:980px}
.balloon{position:absolute;left:1080px;top:300px;width:430px;border:4px solid #000;border-radius:44px;padding:20px 28px;font-size:27px;font-weight:600;line-height:1.2;background:#fff}
.you{position:absolute;left:1108px;top:258px;font-size:24px;font-weight:700}
.hub{position:absolute;left:%dpx;top:%dpx;width:196px;height:196px;border-radius:50%%;background:#000;color:#fff;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}
.hub b{font-family:"Futura-CondensedExtraBold","Futura",sans-serif;font-size:54px;line-height:1}
.hub span{font-size:21px;font-weight:600;margin-top:4px;line-height:1.15}
.pill{position:absolute;background:#fff;border:3px solid var(--blood);color:var(--blood);font-weight:700;font-size:23px;padding:3px 14px;border-radius:30px;transform:translate(-50%%,-50%%);white-space:nowrap}
.key{position:absolute;left:70px;right:70px;top:1122px;display:flex;gap:44px;border-top:4px solid #000;padding-top:16px}
.key div{flex:1;font-size:23px;line-height:1.25;font-weight:500}
.key b{color:var(--blood)}
</style></head><body><div class="page">
<svg width="%d" height="%d" viewBox="0 0 %d %d">
 <defs><pattern id="dots" width="16" height="16" patternUnits="userSpaceOnUse" patternTransform="rotate(30)"><circle cx="8" cy="8" r="3.4" fill="#d70000"/></pattern>
 <radialGradient id="fade"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="0.7" stop-color="#fff" stop-opacity="0.9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
 <mask id="m"><circle cx="%d" cy="%d" r="330" fill="url(#fade)"/></mask></defs>
 <circle cx="%d" cy="%d" r="330" fill="url(#dots)" opacity="0.22" mask="url(#m)"/>
 <g stroke="#d70000" stroke-width="5" stroke-linecap="round" fill="none">%s%s%s</g>
 <path d="M1084 352 L1040 378 L1090 384" fill="#fff" stroke="#000" stroke-width="4" stroke-linejoin="round"/>
</svg>
<div class="head title">Eight parts, one spine.</div>
<div class="deck">The brain decides, and cannot touch anything. Whatever it wants done travels down a thread, through the spine, to a limb.</div>
<div class="you">you</div><div class="balloon">The tests are failing. Find the causes and fix them.</div>
%s
<div class="hub" style=""><b>spine</b><span>plain code,<br>no model</span></div>
<div class="pill" style="left:%dpx;top:%dpx">the gate</div>
<div class="pill" style="left:%dpx;top:%dpx">reflexes</div>
<div class="key">
 <div><b>Reflexes.</b> An exact request, such as “show this file”, is answered by code. No model is asked.</div>
 <div><b>The gate.</b> Permission first, then the tests after every edit. An edit that breaks more is undone.</div>
 <div><b>Turn-taking.</b> Two large models are never in memory together, so it runs on a small laptop.</div>
</div>
</div></body></html>''' % (W, H, hub[0] - 98, hub[1] - 98, W, H, W, H, hub[0], hub[1], hub[0], hub[1], threads, ring(inner), ring(outer), cards, gate[0], gate[1], reflex[0], reflex[1])
open("anatomy.html", "w").write(html)
print(W, H)
