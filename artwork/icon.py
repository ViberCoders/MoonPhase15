# Draws the icon: a large moon, one third lit at the bottom left, three small stars top right.
# Run from the project folder. Writes artwork/icon.svg and every PNG (needs cairosvg).
import math, cairosvg
r, cx, cy, lit, tilt = 47.0, 50.0, 50.0, 1 / 3, 135
e = 1 - 2 * lit                       # how far the shadow line bulges
moon = f"M {cx} {cy-r} A {r} {r} 0 0 1 {cx} {cy+r} A {r*e} {r} 0 0 0 {cx} {cy-r} Z"
stars = ''.join(f'<circle cx="{x}" cy="{y}" r="{s}" fill="#70C8FF"/>' for x, y, s in ((78.5, 7.4, 1.2), (88.2, 11.8, 2.4), (93, 22.4, 1.5)))
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="1024" height="1024">
<defs><linearGradient id="purple" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A974FC"/><stop offset="1" stop-color="#5E28C8"/></linearGradient>
<clipPath id="tile"><rect width="100" height="100" rx="22.4"/></clipPath></defs>
<g clip-path="url(#tile)"><rect width="100" height="100" fill="url(#purple)"/>
<g transform="rotate({tilt} {cx} {cy})">
<circle cx="{cx}" cy="{cy}" r="{r}" fill="#2A0F66" fill-opacity="0.28"/>
<clipPath id="moon"><path d="{moon}"/></clipPath>
<path d="{moon}" fill="#FFFFFF"/>
<path d="{moon}" fill="none" stroke="#70C8FF" stroke-width="5.4" clip-path="url(#moon)"/>
</g>{stars}</g></svg>'''
open("artwork/icon.svg", "w").write(svg)
for px, path in ((29, "prefs/Resources/icon.png"), (58, "prefs/Resources/icon@2x.png"), (87, "prefs/Resources/icon@3x.png"),
                 (180, "prefs/Resources/package.png"), (1024, "artwork/MoonPhase15-icon.png")):
    cairosvg.svg2png(bytestring=svg.encode(), write_to=path, output_width=px, output_height=px)
