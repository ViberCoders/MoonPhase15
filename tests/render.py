# Draws every animation with the same C code the phone uses, and saves a GIF.
import ctypes as C, os, subprocess, sys, tempfile
from PIL import Image, ImageChops, ImageDraw, ImageFont
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.join(here, "..")
so = os.path.join(tempfile.mkdtemp(), "fx.so")
subprocess.check_call(["clang", "-shared", "-fPIC", "-Wall", "-Werror", os.path.join(root, "MPEffects.c"), "-o", so, "-lm"])
fx = C.CDLL(so)
POLY = C.CFUNCTYPE(None, C.POINTER(C.c_double), C.c_int, C.c_int, C.c_double)
LINE = C.CFUNCTYPE(None, *([C.c_double] * 5), C.c_int, C.c_double)
TINT = C.CFUNCTYPE(None, C.c_double, C.c_double, C.c_double, C.c_int, C.c_double)
class Canvas(C.Structure): _fields_ = [("poly", POLY), ("line", LINE), ("tint", TINT)]
fx.MPEffectFade.restype = fx.MPEffectScale.restype = C.c_double
fx.MPEffectFade.argtypes = [C.c_double]; fx.MPEffectScale.argtypes = [C.c_int, C.c_double]
for f in (fx.MPEffectTint, fx.MPEffectShapes): f.argtypes = [C.c_int, C.c_double, C.POINTER(Canvas)]

S, D = 3, 144; P = D * S
photos = os.path.join(root, "layout/Library/Application Support/MoonPhase15")
def moon(n): return Image.open(f"{photos}/{n:05d}.jpg").convert("RGB").crop((4, 7, 466, 469)).resize((P, P))
full, new = moon(115), moon(1)
disc = Image.new("L", (P, P), 0); ImageDraw.Draw(disc).ellipse((0, 0, P - 1, P - 1), fill=255)
def rgba(rgb, a): return (rgb >> 16, rgb >> 8 & 255, rgb & 255, int(255 * max(0, min(1, a))))

def frame(kind, t):
    base = (new if kind == 17 else full).convert("RGBA")
    layer = Image.new("RGBA", (P, P), (0, 0, 0, 0))
    def over(draw):
        o = Image.new("RGBA", (P, P), (0, 0, 0, 0)); draw(ImageDraw.Draw(o)); layer.alpha_composite(o)
    def poly(xy, n, rgb, a): over(lambda d: d.polygon([(xy[2*i] * P, xy[2*i+1] * P) for i in range(n)], fill=rgba(rgb, a)))
    def line(x1, y1, x2, y2, w, rgb, a):
        def go(d):
            r = w * P / 2
            d.line((x1 * P, y1 * P, x2 * P, y2 * P), fill=rgba(rgb, a), width=max(1, int(2 * r)))
            for x, y in ((x1, y1), (x2, y2)): d.ellipse((x*P - r, y*P - r, x*P + r, y*P + r), fill=rgba(rgb, a))
        over(go)
    def tint(x, y, r, rgb, amount):
        mask = Image.new("L", (P, P), 0)
        ImageDraw.Draw(mask).ellipse(((x - r) * P, (y - r) * P, (x + r) * P, (y + r) * P), fill=int(255 * amount))
        base.paste(ImageChops.multiply(base, Image.new("RGBA", (P, P), rgba(rgb, 1))), (0, 0), mask)
    canvas = Canvas(POLY(poly), LINE(line), TINT(tint))
    fx.MPEffectTint(kind, t, canvas); fx.MPEffectShapes(kind, t, canvas)
    layer.putalpha(layer.getchannel("A").point(lambda v: int(v * fx.MPEffectFade(t))))
    base.alpha_composite(layer)
    base.putalpha(disc)
    return base

names = ["Wolf (Jan)", "Snow (Feb)", "Worm (Mar)", "Pink (Apr)", "Flower (May)", "Strawberry (Jun)", "Buck (Jul)", "Sturgeon (Aug)",
    "Corn (Sep)", "Hunter's", "Beaver (Nov)", "Cold (Dec)", "Harvest", "Blue", "Total lunar", "Partial lunar", "Penumbral lunar",
    "Solar eclipse", "Super"]
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 15)
N, cols, cell = 36, 4, 168
def sheet(t):
    im = Image.new("RGB", (cols * cell, 5 * (cell + 26)), (16, 12, 30)); d = ImageDraw.Draw(im)
    for k, name in enumerate(names):
        cx, cy = k % cols * cell + cell // 2, k // cols * (cell + 26) + 8 + cell // 2
        size = int(D * fx.MPEffectScale(k == 18, t))
        m = frame(k, t).resize((size, size), Image.LANCZOS); im.paste(m, (cx - size // 2, cy - size // 2), m)
        d.text((cx, cy + D // 2 + 18), name, fill=(235, 235, 245), font=font, anchor="mm")
    return im
frames = [sheet(min(i / (N - 1), 1)) for i in range(N)]
frames[0].save(sys.argv[1], save_all=True, append_images=frames[1:], duration=int(3000 / N), loop=0)
for i in (12, 24): frames[i].save(os.path.join(sys.argv[2], f"f{i}.png")) if len(sys.argv) > 2 else None
