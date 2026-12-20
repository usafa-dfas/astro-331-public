import sys
from diagram import draw, legend, DEFS, W

VERSIONS = {            # name: (detail level, canvas height, font scale)
    "slide":  (1, 900, 1.1),
    "letter": (2, 1219, 1.3),
    "poster": (3, 1018, 1.0),
}

def svg_doc(name):
    lv, H, fs = VERSIONS[name]
    cv = draw(lv, H, fs)
    legend(cv)
    if cv.overflow:
        print("OVERFLOW", name, cv.overflow, file=sys.stderr)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">{DEFS}'
            f'<rect width="{W}" height="{H}" fill="#FFFFFF"/>{cv.svg()}</svg>')

