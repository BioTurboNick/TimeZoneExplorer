# Renders the year chart alone in headless Chrome and saves social-preview.png
# (1200x630, the og:image). Run after build.sh: python tools/make_social_preview.py
#
# The chart canvas is pinned to the viewport's top-left at about its desktop width,
# and the viewport cuts it off after the first half of the year: the top axis plus
# Jan-Jun of the 730px-tall plot is ~1.91:1 at this width, so nothing is stretched.
# Rendered at 2x and scaled down for crisp lines.
import os, subprocess, tempfile
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHROME = r"C:/Program Files/Google/Chrome/Application/chrome.exe"
TOP, PLOT_H = 24, 730     # chart top margin and desktop plot height, CSS px
H = TOP + PLOT_H // 2     # top axis + Jan-Jun
W = round(H * 1200 / 630) # canvas width for a 1.91:1 crop
OUT_W, OUT_H = 1200, 630

html = open(os.path.join(ROOT, "index.html"), encoding="utf-8").read()
pin = ("<style>.chart-wrap{position:fixed!important;left:0;top:0;width:%dpx;"
       "z-index:9999;background:var(--card)}</style>\n</head>" % W)
tmp = tempfile.mkdtemp()
page = os.path.join(tmp, "index.html")
open(page, "w", encoding="utf-8").write(html.replace("</head>", pin, 1))

shot = os.path.join(tmp, "shot.png")
subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                "--force-device-scale-factor=2", "--window-size=%d,%d" % (max(W, 1000), H),
                "--virtual-time-budget=5000", "--screenshot=" + shot,
                "file:///" + page.replace("\\", "/")], check=True)

# viewport stays wider than the 760px narrow-layout breakpoint (which halves the
# plot height); crop back to the pinned canvas
img = Image.open(shot).convert("RGB").crop((0, 0, 2 * W, 2 * H)).resize((OUT_W, OUT_H), Image.LANCZOS)
out = os.path.join(ROOT, "social-preview.png")
img.save(out, optimize=True)
print("wrote", out)
