"""Draws the KestrelSAT block diagram as SVG.

draw(level) returns the SVG markup (no outer <svg>) for a 1600 x 880 canvas.
level 1 = slide (function + part name), 2 = letter (adds part numbers, addresses, pins),
level 3 = poster (adds key specs).
"""
from html import escape
from PIL import ImageFont
import segno
from parts import PARTS, PARTS_URL

W, H = 1600, 880
FONT_DIR = "/usr/share/fonts/opentype/inter/"
_fonts = {}


def font(size, weight="Regular"):
    key = (round(size * 4), weight)
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(FONT_DIR + f"Inter-{weight}.otf", round(size * 4))
    return _fonts[key]


MONO = "/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Medium.ttf"


def text_w(s, size, weight="Regular"):
    if weight == "Mono":
        key = (round(size * 4), "Mono")
        if key not in _fonts:
            _fonts[key] = ImageFont.truetype(MONO, round(size * 4))
        return _fonts[key].getlength(s) / 4
    return font(size, weight).getlength(s) / 4


def wrap(s, size, maxw, weight="Regular"):
    words, lines, cur = s.split(" "), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if text_w(t, size, weight) <= maxw or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


# ---------------------------------------------------------------- palette
C = dict(
    ink="#1F2937", sub="#4B5563", faint="#6B7280", line="#9CA3AF",
    v5="#DC2626", vbat="#EA580C", vsol="#D97706", gnd="#111827",
    qt_gnd="#111111", qt_v="#E11D48", qt_sda="#2563EB", qt_scl="#EAB308", v33="#9F1239",
    uart="#059669", spi="#7C3AED", pwm="#DB2777", enc="#0891B2", motor="#374151",
    analog="#65A30D", usb="#475569", rf="#0284C7",
)
PANEL = {  # fill, stroke, header ink
    "EPS": ("#FFF7ED", "#FDBA74", "#9A3412"),
    "CDH": ("#EEF2FF", "#A5B4FC", "#3730A3"),
    "COMM": ("#ECFDF5", "#6EE7B7", "#065F46"),
    "ADCS": ("#ECFEFF", "#67E8F9", "#155E75"),
    "PAY": ("#FAF5FF", "#D8B4FE", "#6B21A8"),
    "GND": ("#F8FAFC", "#CBD5E1", "#334155"),
}


TOP = 152          # height of the title / legend / ground-segment band (base units)
BASE_BOTTOM = 870  # bottom of the spacecraft boundary (base units)


class Canvas:
    """Collects SVG in layers. Every drawing call takes BASE coordinates (1600 x 880 layout);
    Y() stretches them vertically so one layout fits slide, letter and poster aspect ratios,
    and fs scales every font so small prints stay readable."""

    def __init__(self, level, height, fs):
        self.level, self.H, self.fs = level, height, fs
        self.kt = fs
        self.k = (height - 10 - TOP * self.kt) / (BASE_BOTTOM - TOP)
        self.layers = {k: [] for k in ("panel", "wire", "block", "label", "top")}
        self.overflow = []

    def Y(self, y):
        return y * self.kt if y <= TOP else TOP * self.kt + (y - TOP) * self.k

    def add(self, layer, s):
        self.layers[layer].append(s)

    def svg(self):
        return "\n".join("\n".join(self.layers[k]) for k in self.layers)

    # ---------------------------------------------------------- primitives
    def text(self, x, y, s, size, weight="Regular", fill=None, anchor="start", layer="label",
             family="Inter", extra="", raw=False):
        """y is a base coordinate unless raw=True. size is scaled by fs."""
        fill = fill or C["ink"]
        fam = "'JetBrains Mono', monospace" if family == "mono" else "Inter, 'Helvetica Neue', Arial, sans-serif"
        wt = {"Regular": 400, "Medium": 500, "SemiBold": 600, "Bold": 700, "ExtraBold": 800}[weight]
        yy = y if raw else self.Y(y)
        self.add(layer, f'<text x="{x:.1f}" y="{yy:.1f}" font-family="{fam}" font-size="{size * self.fs:.2f}" '
                        f'font-weight="{wt}" fill="{fill}" text-anchor="{anchor}" {extra}>{escape(s)}</text>')

    def label(self, x, wire_y, s, size, weight, fill, anchor="start", above=True):
        """Text just above (or below) a horizontal wire at base y = wire_y."""
        yy = self.Y(wire_y) + (-4 * self.fs if above else (size * self.fs + 3))
        self.text(x, yy, s, size, weight, fill, anchor, raw=True)

    def path(self, pts, color, width=2.0, dash=None, layer="wire", cap="round", raw=False):
        d = "M" + " L".join(f"{x:.1f},{(y if raw else self.Y(y)):.1f}" for x, y in pts)
        da = f' stroke-dasharray="{dash}"' if dash else ""
        self.add(layer, f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}"'
                        f' stroke-linejoin="round" stroke-linecap="{cap}"{da}/>')

    def dot(self, x, y, color, r=3.2, layer="label"):
        self.add(layer, f'<circle cx="{x:.1f}" cy="{self.Y(y):.1f}" r="{r}" fill="{color}"/>')

    def pill(self, x, y, s, color, size=10.5, raw=False, layer="label"):
        """A small rounded label sitting on a wire, centred at (x, y)."""
        size *= self.fs
        yy = y if raw else self.Y(y)
        w = text_w(s, size, "SemiBold") + 10
        h = size + 6
        self.add(layer, f'<rect x="{x - w / 2:.1f}" y="{yy - h / 2:.1f}" width="{w:.1f}" height="{h:.1f}" '
                        f'rx="{h / 2:.1f}" fill="#FFFFFF" stroke="{color}" stroke-width="1.2"/>')
        self.add(layer, f'<text x="{x:.1f}" y="{yy + size * 0.36:.1f}" font-family="Inter, Arial, sans-serif" '
                        f'font-size="{size:.2f}" font-weight="600" fill="{color}" text-anchor="middle">{escape(s)}</text>')

    def vpill(self, x, y, s, color, size=10):
        """Pill rotated to sit on a vertical wire."""
        size *= self.fs
        w = text_w(s, size, "Bold") + 12
        h = size + 6
        self.add("label", f'<g transform="translate({x:.1f} {self.Y(y):.1f}) rotate(-90)">'
                          f'<rect x="{-w / 2:.1f}" y="{-h / 2:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{h / 2:.1f}" '
                          f'fill="#FFF" stroke="{color}" stroke-width="1.1"/>'
                          f'<text x="0" y="{size * 0.36:.1f}" font-family="Inter, Arial, sans-serif" font-size="{size:.2f}" '
                          f'font-weight="700" fill="{color}" text-anchor="middle">{escape(s)}</text></g>')

    def rect(self, x, y, w, h, layer="block", **attrs):
        y0, y1 = self.Y(y), self.Y(y + h)
        a = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in attrs.items())
        self.add(layer, f'<rect x="{x:.1f}" y="{y0:.1f}" width="{w:.1f}" height="{y1 - y0:.1f}" {a}/>')

    def panel(self, x, y, w, h, key, title):
        fill, stroke, ink = PANEL[key]
        self.rect(x, y, w, h, "panel", rx=14, fill=fill, stroke=stroke, stroke_width=1.5)
        self.text(x + 14, self.Y(y) + 21 * self.fs, title.upper(), 12.5 * min(1.0, 1.08 / self.fs), "Bold", ink, layer="panel",
                  extra='letter-spacing="1.2"', raw=True)

    def ground(self, x, y, color=None, raw=False):
        """Ground symbol whose top is at base (x, y)."""
        c = color or C["gnd"]
        y0 = y if raw else self.Y(y)
        self.path([(x, y0), (x, y0 + 8)], c, 1.6, layer="block", raw=True)
        for i, half in enumerate((8, 5, 2)):
            yy = y0 + 8 + i * 3.5
            self.path([(x - half, yy), (x + half, yy)], c, 1.6, layer="block", raw=True)

    def badge(self, x, y, n, color, raw=False):
        yy = y if raw else self.Y(y)
        r = 11 * max(1, self.fs * 0.9)
        self.add("top", f'<circle cx="{x}" cy="{yy:.1f}" r="{r:.1f}" fill="{color}" stroke="#FFFFFF" stroke-width="2"/>')
        self.text(x, yy + 4 * self.fs, str(n), 11.5, "Bold", "#FFFFFF", "middle", layer="top", raw=True)

    # ---------------------------------------------------------- blocks
    def block(self, n, x, y, w, h, key, maxlv=3):
        """A part block: badge, function, part name, part number, interface, specs."""
        p = PARTS[n]
        lv = min(self.level, maxlv)
        _, stroke, ink = PANEL[key]
        y0, y1 = self.Y(y), self.Y(y + h)
        hh = y1 - y0
        self.add("block", f'<rect x="{x}" y="{y0:.1f}" width="{w}" height="{hh:.1f}" rx="8" fill="#FFFFFF" '
                          f'stroke="{ink}" stroke-width="1.6" filter="url(#shadow)"/>')
        self.add("block", f'<rect x="{x}" y="{y0:.1f}" width="{w}" height="5" rx="2" fill="{ink}"/>')
        self.badge(x + 2, y0 + 2, n, ink, raw=True)
        pad = 12
        maxw = w - 2 * pad
        f = self.fs
        sizes = {1: (17, 13.5, 0, 0, 0), 2: (15.5, 12, 10.5, 10.5, 0), 3: (14.5, 11.5, 10, 10, 10)}[lv]
        f_func, f_name, f_pn, f_if, f_spec = [s * f for s in sizes]
        lines = []  # (text, size, weight, color, family)
        for t in wrap(p["func"], f_func, maxw, "Bold"):
            lines.append((t, f_func, "Bold", C["ink"], "Inter"))
        for t in wrap(p["name"], f_name, maxw, "Regular"):
            lines.append((t, f_name, "Regular", C["sub"], "Inter"))
        if lv >= 2:
            for t in wrap(p["pn"], f_pn, maxw, "Mono"):
                lines.append((t, f_pn, "Medium", ink, "mono"))
            for t in wrap(p["iface"], f_if, maxw, "Regular"):
                lines.append((t, f_if, "Regular", C["faint"], "Inter"))
        if lv >= 3:
            for s in p["specs"]:
                for i, t in enumerate(wrap(s, f_spec, maxw - 10, "Regular")):
                    lines.append((("• " if i == 0 else "   ") + t, f_spec, "Regular", C["sub"], "Inter"))
        total = sum(l[1] * 1.28 for l in lines) + 3 * sum(1 for i in range(1, len(lines)) if lines[i][1] != lines[i - 1][1])
        cy = y0 + 5 + max(6, (hh - 5 - total) / 2)
        for i, (t, sz, wt, col, fam) in enumerate(lines):
            cy += sz * 1.28 + (3 if (i > 0 and lines[i - 1][1] != sz) else 0)
            self.add("block", f'<text x="{(x + w / 2) if lv == 1 else (x + pad):.1f}" y="{cy - sz * 0.28:.1f}" '
                              f'font-family="{"JetBrains Mono, monospace" if fam == "mono" else "Inter, Arial, sans-serif"}" '
                              f'font-size="{sz:.2f}" font-weight="{ {"Regular": 400, "Medium": 500, "Bold": 700}[wt]}" '
                              f'fill="{col}" text-anchor="{"middle" if lv == 1 else "start"}">{escape(t)}</text>')
        if cy > y1 - 3:
            self.overflow.append((n, round(cy - y1 + 3, 1)))
        if p["links"]:
            url = escape(p["links"][0][1])
            self.add("top", f'<a href="{url}" target="_blank"><rect x="{x}" y="{y0:.1f}" width="{w}" height="{hh:.1f}" '
                            f'fill="#000" fill-opacity="0"/></a>')


def offset_path(pts, d):
    """Offset an orthogonal polyline sideways by d (positive = left of travel direction)."""
    def normal(a, b):
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = (dx * dx + dy * dy) ** 0.5
        return (dy / L, -dx / L)
    out = []
    for i, p in enumerate(pts):
        ns = []
        if i > 0:
            ns.append(normal(pts[i - 1], p))
        if i < len(pts) - 1:
            ns.append(normal(p, pts[i + 1]))
        if len(ns) == 2 and abs(ns[0][0] * ns[1][0] + ns[0][1] * ns[1][1]) < 1e-6:
            nx, ny = ns[0][0] + ns[1][0], ns[0][1] + ns[1][1]
        else:
            nx, ny = ns[0]
        out.append((p[0] + nx * d, p[1] + ny * d))
    return out


def ribbon(cv, pts, colors, pitch=3.6, width=2.4, raw=False):
    """Draw a multi-wire cable along an orthogonal path, one coloured line per wire."""
    if not raw:
        pts = [(x, cv.Y(y)) for x, y in pts]
    n = len(colors)
    cv.path(pts, "#FFFFFF", pitch * n + 3, cap="butt", raw=True)   # white casing
    for i, col in enumerate(colors):
        cv.path(offset_path(pts, (i - (n - 1) / 2) * pitch), col, width, cap="butt", raw=True)


QT = [C["qt_gnd"], C["qt_v"], C["qt_sda"], C["qt_scl"]]


def qt_port(cv, x, y):
    """Small JST-SH connector marker on a block's left or right edge."""
    cv.add("top", f'<rect x="{x - 4}" y="{cv.Y(y) - 10:.1f}" width="8" height="20" rx="2" fill="#111827"/>')


MAXLV = {8: 1, 9: 1}


def draw(level, height=880, fs=1.0):
    cv = Canvas(level, height, fs)
    L, A, T, Y = level, cv.add, cv.text, cv.Y

    # ------------------------------------------------ spacecraft boundary
    cv.rect(10, TOP, 1580, BASE_BOTTOM - TOP, "panel", rx=22, fill="none", stroke="#94A3B8",
            stroke_width=2, stroke_dasharray="10 6")
    lw = text_w("KESTRELSAT SPACECRAFT", 11.5 * fs, "Bold") + 32
    A("panel", f'<rect x="30" y="{Y(TOP) - 11 * fs:.1f}" width="{lw:.1f}" height="{22 * fs:.1f}" rx="{11 * fs:.1f}" '
               f'fill="#FFFFFF" stroke="#94A3B8" stroke-width="1.5"/>')
    T(30 + lw / 2, Y(TOP) + 4.2 * fs, "KESTRELSAT SPACECRAFT", 11.5, "Bold", "#334155", "middle", layer="panel",
      extra='letter-spacing="1"', raw=True)

    # ------------------------------------------------ subsystem panels
    cv.panel(25, 178, 470, 680, "EPS", "Electrical Power (EPS)")
    cv.panel(550, 178, 340, 147, "COMM", "Communications")
    cv.panel(550, 372, 340, 278, "CDH", "Command & Data Handling")
    cv.panel(925, 372, 660, 278, "ADCS", "Attitude Control")
    cv.panel(550, 668, 645, 190, "ADCS", "Attitude Determination")
    cv.panel(1215, 668, 370, 190, "PAY", "Payload")
    cv.panel(545, 10, 455, 128, "GND", "Ground Segment")
    cv.panel(925, 178, 660, 147, "GND", "I²C Addresses & Notes")

    # blocks: base (x, y, w, h)
    B = {
        1: (45, 216, 200, 125), 2: (280, 216, 190, 125),
        3: (45, 430, 290, 165),
        4: (45, 712, 200, 125), 5: (280, 712, 190, 125),
        7: (575, 206, 290, 102),
        6: (575, 420, 285, 200),
        8: (560, 44, 200, 88), 9: (775, 44, 210, 88),
        10: (1000, 412, 200, 160), 11: (1250, 412, 200, 160),
        13: (570, 705, 180, 135), 14: (795, 705, 180, 135), 15: (1015, 705, 165, 135),
        16: (1235, 705, 220, 135),
    }
    keys = {1: "EPS", 2: "EPS", 3: "EPS", 4: "EPS", 5: "EPS", 6: "CDH", 7: "COMM", 8: "GND", 9: "GND",
            10: "ADCS", 11: "ADCS", 13: "ADCS", 14: "ADCS", 15: "ADCS", 16: "PAY"}

    # ------------------------------------------------ power wiring
    cv.path([(245, 262), (280, 262)], C["vsol"], 3.4)                # solar array -> INA238 VIN+
    cv.path([(300, 341), (300, 430)], C["vsol"], 3.4)                # INA238 VIN- -> SOLAR IN
    cv.path([(245, 760), (280, 760)], C["vbat"], 3.4)                # battery -> INA238 VIN+
    cv.path([(300, 712), (300, 595)], C["vbat"], 3.4)                # INA238 VIN- -> BAT
    sw = 392                                                         # power switch
    cv.path([(335, 470), (sw, 470)], C["v5"], 3.6)
    cv.path([(sw + 34, 470), (517, 470), (517, 345), (1565, 345), (1565, 772), (1455, 772)], C["v5"], 3.6)
    cv.dot(sw, 470, C["v5"], 3.6, layer="block")
    cv.dot(sw + 34, 470, C["v5"], 3.6, layer="block")
    cv.path([(sw, Y(470)), (sw + 31, Y(470) - 16)], C["v5"], 3, layer="block", raw=True)
    T(sw + 17, Y(470) - 22 * fs, "Power switch", 10.5, "SemiBold", C["v5"], "middle", raw=True)
    for x, y2 in [(851, 420), (690, 308), (1150, 412), (1180, 412)]:   # 5 V drops
        cv.path([(x, 345), (x, y2)], C["v5"], 3.0)
        cv.dot(x, 345, C["v5"], 4.2)
    dx, dyy = 851, Y(345) + (Y(420) - Y(345)) * 0.45                 # diode, pointing down
    A("block", f'<path d="M{dx - 8},{dyy - 7:.1f} L{dx + 8},{dyy - 7:.1f} L{dx},{dyy + 5:.1f} Z" fill="{C["v5"]}"/>')
    cv.path([(dx - 9, dyy + 6), (dx + 9, dyy + 6)], C["v5"], 2.6, layer="block", raw=True)
    T(dx + 10, dyy + 3, "Diode", 10, "Bold", C["v5"], raw=True)
    cv.pill(1000, 345, "+5 V bus", C["v5"], 11)
    cv.pill(1500, 345, "+5 V bus", C["v5"], 11)
    if L >= 2:
        T(dx + 10, dyy + 3 + 12 * fs, "≈4.7 V", 9.5, "Medium", C["sub"], raw=True)
        T(306, 392, "SOLAR IN", 9.5, "Bold", C["vsol"])
        T(306, 392 + 13 / cv.k * fs, "≈6 V", 9.5, "Medium", C["vsol"])
        T(306, 642, "BAT", 9.5, "Bold", C["vbat"])
        T(306, 642 + 13 / cv.k * fs, "3.0–4.2 V", 9.5, "Medium", C["vbat"])
        cv.label(340, 470, "5 V OUT", 9.5, "Bold", C["v5"], above=False)
        T(696, Y(330), "5 V", 9.5, "Bold", C["v5"], raw=True)
        T(1146, Y(412) - 5, "VIN", 9, "Bold", C["v5"], "end", raw=True)
        T(1186, Y(412) - 5, "VCC", 9, "Bold", C["v5"], raw=True)
        cv.label(1462, 772, "5 V", 9.5, "Bold", C["v5"])

    # ------------------------------------------------ STEMMA QT daisy chain (I2C)
    ribbon(cv, [(575, 595), (535, 595), (535, 250), (470, 250)], QT)
    ribbon(cv, [(470, 305), (500, 305), (500, 755), (470, 755)], QT)
    ribbon(cv, [(470, 812), (500, 812), (500, 850), (535, 850), (535, 772), (570, 772)], QT)
    ribbon(cv, [(750, 772), (795, 772)], QT)
    for (x, y) in ((575, 595), (470, 250), (470, 305), (470, 755), (470, 812), (570, 772), (750, 772), (795, 772)):
        qt_port(cv, x, y)
    cv.vpill(535, 520, "I²C · QT", "#111827")

    # ------------------------------------------------ data wiring
    cv.path([(817, 420), (817, 308)], C["uart"], 2.3)                # UART to XBee
    cv.path([(831, 420), (831, 308)], C["uart"], 2.3)
    cv.pill(824, 326, "UART (GP0/GP1)" if L >= 2 else "UART", C["uart"], 10)
    cv.path([(860, 488), (1000, 488)], C["pwm"], 2.3)                # PWM to motor driver
    cv.path([(860, 502), (1000, 502)], C["pwm"], 2.3)
    cv.pill(962, 495, "PWM", C["pwm"], 10)
    cv.path([(1330, 572), (1330, 612), (975, 612), (975, 556), (860, 556)], C["enc"], 2.3)   # encoder
    cv.path([(1344, 572), (1344, 626), (961, 626), (961, 570), (860, 570)], C["enc"], 2.3)
    cv.pill(1160, 619, "Encoder A / B", C["enc"], 10)
    # 3.3 V from the Adalogger's 3V3 pin to the encoder's VCC (motor block bottom)
    cv.path([(860, 594), (947, 594), (947, 640), (1358, 640), (1358, 572)], C["v33"], 2.6)
    cv.pill(1250, 640, "3.3 V", C["v33"], 9.5)
    if L >= 2:
        cv.label(866, 594, "3V3 out", 9.5, "SemiBold", C["v33"], above=False)
    if L >= 2:
        cv.label(866, 488, "GP9 → PWM1", 9.5, "SemiBold", C["pwm"])
        cv.label(866, 502, "GP10 → PWM2", 9.5, "SemiBold", C["pwm"], above=False)
        cv.label(866, 556, "GP11 ← A", 9.5, "SemiBold", C["enc"])
        cv.label(866, 570, "GP12 ← B", 9.5, "SemiBold", C["enc"], above=False)
    cv.path([(1200, 478), (1250, 478)], C["motor"], 3.6)              # motor drive
    cv.path([(1200, 494), (1250, 494)], C["motor"], 3.6)
    if L >= 2:
        cv.label(1225, 478, "OUT1/2", 9, "Bold", C["motor"], "middle")
    wy = Y(490)                                                       # shaft + wheel
    cv.path([(1450, wy), (1475, wy)], "#6B7280", 8, cap="butt", raw=True)
    cv.path([(1450, wy), (1475, wy)], "#E5E7EB", 3.5, cap="butt", raw=True)
    wx, wr = 1515, 40
    A("block", f'<circle cx="{wx}" cy="{wy:.1f}" r="{wr}" fill="#F3F4F6" stroke="#155E75" stroke-width="2.4"/>'
               f'<circle cx="{wx}" cy="{wy:.1f}" r="{wr - 9}" fill="none" stroke="#9CA3AF" stroke-width="1.2"/>'
               f'<circle cx="{wx}" cy="{wy:.1f}" r="6" fill="#155E75"/>'
               f'<path d="M{wx - 22},{wy - 30:.1f} A 37 37 0 0 1 {wx + 30},{wy - 20:.1f}" fill="none" stroke="#155E75" '
               f'stroke-width="2" marker-end="url(#arrow)"/>')
    cv.badge(wx - 34, wy - 34, 12, "#155E75", raw=True)
    T(wx, wy + wr + 20 * fs, "Reaction Wheel", 12, "Bold", C["ink"], "middle", raw=True)
    T(wx, wy + wr + 35 * fs, "flywheel", 11, "Regular", C["sub"], "middle", raw=True)

    ribbon(cv, [(720, 620), (720, 657), (1205, 657), (1205, 772), (1235, 772)], [C["spi"]] * 4, pitch=4.2, width=2.0)
    cv.pill(1000, 657, "SPI", C["spi"], 10)
    if L >= 2:
        T(1030, Y(657) - 11, "SCK · MOSI · MISO · CS (GP25)", 9, "SemiBold", C["spi"], raw=True)
    ribbon(cv, [(1015, 772), (975, 772)], [C["analog"]] * 4, pitch=5, width=2.0)   # sun sensors
    if L >= 2:
        T(995, Y(772) - 14, "A0–A3", 9, "Bold", C["analog"], "middle", raw=True)
    ly = Y(730)                                                       # M12 lens icon
    A("block", f'<rect x="1455" y="{ly - 13:.1f}" width="22" height="26" rx="3" fill="#6B21A8"/>'
               f'<rect x="1477" y="{ly - 17:.1f}" width="10" height="34" rx="2" fill="#A855F7"/>')
    T(1495, ly + 4, "M12 lens", 9.5, "SemiBold", "#6B21A8", raw=True)

    # ------------------------------------------------ ground segment + RF link
    cv.path([(760, 88), (775, 88)], C["usb"], 3)
    zx, zy = 735, Y(170)
    cv.path([(zx, 132), (zx, 210)], C["rf"], 2.2, dash="4 5")
    for r in (9, 16, 23):
        for s in (1, -1):
            A("wire", f'<path d="M{zx - r * 0.7:.1f},{zy - s * r * 0.7:.1f} A {r} {r} 0 0 {1 if s > 0 else 0} '
                      f'{zx + r * 0.7:.1f},{zy - s * r * 0.7:.1f}" fill="none" stroke="{C["rf"]}" '
                      f'stroke-width="2" stroke-linecap="round"/>')
    cv.dot(zx, 170, C["rf"], 4)
    cv.pill(zx + 18 + text_w("2.4 GHz RF link", 10 * fs, "SemiBold") / 2 + 6, 170, "2.4 GHz RF link", C["rf"], 10)

    # ------------------------------------------------ notes panel
    addr = [("0x40", "Solar power monitor", 2), ("0x41", "Battery power monitor", 5),
            ("0x48", "Sun sensor ADC", 14), ("0x69", "IMU", 13)]
    y0, dy = Y(178) + 46 * fs, (Y(325) - Y(178) - 56 * fs) / 3.4
    for i, (a, nm, n) in enumerate(addr):
        y = y0 + i * dy
        T(945, y, a, 12, "Bold", "#0F172A", family="mono", raw=True)
        T(945 + 46 * fs, y, nm, 12, "Medium", C["ink"], raw=True)
        T(945 + 46 * fs + text_w(nm, 12 * fs, "Medium") + 6, y, f"({n})", 11, "Regular", C["faint"], raw=True)
    notes = ["All grounds are common.",
             "MCU pins are 3.3 V only.",
             "QT boards daisy-chain the I²C bus.",
             "Numbers match the parts list."]
    nx = 945 + 46 * fs + text_w("Battery power monitor", 12 * fs, "Medium") + 40 * fs
    lines = []
    for s_ in notes:
        for j, t in enumerate(wrap(s_, 12 * fs, 1572 - 120 - nx - 18 * fs)):
            lines.append(("•  " if j == 0 else "    ") + t)
    ly0, lh = Y(178) + 46 * fs, 16 * fs
    if len(lines) > 4:
        lh = min(1.45 * 12 * fs, (Y(325) - 12 - ly0) / (len(lines) - 1))
    else:
        lh = dy
    for i, t in enumerate(lines):
        cont = t.startswith("    ")
        T(nx + (text_w("•  ", 12 * fs) if cont else 0), ly0 + i * lh, t.strip(), 12, "Regular", C["ink"], raw=True)

    # QR code to the parts list (README with product pages and datasheets)
    q = segno.make(PARTS_URL, error="m")
    qs = min(Y(325) - Y(178) - 40 * fs, 104)
    qx, qy = 1572 - qs, Y(178) + 12
    mod = qs / (q.symbol_size(border=0)[0])
    cells = []
    for r, row in enumerate(q.matrix):
        for c_, v in enumerate(row):
            if v:
                cells.append(f"M{qx + c_ * mod:.2f},{qy + r * mod:.2f}h{mod:.2f}v{mod:.2f}h{-mod:.2f}z")
    A("top", f'<a href="{PARTS_URL}" target="_blank"><rect x="{qx - 4}" y="{qy - 4}" width="{qs + 8}" height="{qs + 8}" '
             f'fill="#FFF"/><path d="{"".join(cells)}" fill="#0F172A" shape-rendering="crispEdges"/></a>')
    T(qx + qs / 2, qy + qs + 12 * fs, "Scan for datasheets", 8.5, "SemiBold", C["sub"], "middle", raw=True)

    # ------------------------------------------------ grounds
    for (x, y, b) in ((140, 341, 1), (140, 837, 4), (190, 595, 3), (660, 620, 6), (600, 308, 7), (1100, 572, 10),
                      (1400, 572, 11), (1345, 840, 16), (1097, 840, 15)):
        cv.ground(x, y + 1)

    # ------------------------------------------------ blocks on top
    for n, (x, y, w, h) in B.items():
        cv.block(n, x, y, w, h, keys[n], maxlv=MAXLV.get(n, 3))
    x, y, w, h = B[6]
    sy = Y(y + h) - 42 * fs
    A("top", f'<rect x="{x + w - 12 - 84 * fs:.1f}" y="{sy:.1f}" width="{84 * fs:.1f}" height="{32 * fs:.1f}" rx="5" '
             f'fill="#EEF2FF" stroke="#6366F1" stroke-width="1.2"/>')
    T(x + w - 12 - 42 * fs, sy + 14 * fs, "microSD", 11, "Bold", "#3730A3", "middle", layer="top", raw=True)
    T(x + w - 12 - 42 * fs, sy + 27 * fs, "data logging", 9, "Regular", "#3730A3", "middle", layer="top", raw=True)
    return cv


def legend(cv, title=True):
    """Title block + wiring legend in the top band."""
    A, T, fs = cv.add, cv.text, cv.fs
    if title:
        T(20, 46, "KestrelSAT System Block Diagram", 29 / fs, "ExtraBold", "#0F172A", layer="top")
        T(21, 72, "ASTRO 331 Space Systems Engineering  ·  Spring 2027  ·  USAFA DFAS", 13.5 / fs * min(fs, 1.12),
          "Medium", C["sub"], layer="top")
    x0, y0 = 22, 98
    T(x0, y0, "STEMMA QT / Qwiic I²C cable", 11.5, "Bold", C["ink"], layer="top")
    names = [("GND", C["qt_gnd"]), ("3.3 V", C["qt_v"]), ("SDA", C["qt_sda"]), ("SCL", C["qt_scl"])]
    yy = cv.Y(y0) + 20 * fs
    ribbon(cv, [(x0, yy), (x0 + 56, yy)], [c for _, c in names], raw=True)
    xx = x0 + 66
    for nm, col in names:
        T(xx, yy + 4 * fs, nm, 10.5, "Bold", col if nm != "SCL" else "#A16207", layer="top", raw=True)
        xx += text_w(nm, 10.5 * fs, "Bold") + 14 * fs
    T(xx + 4, yy + 4 * fs, "(4-pin JST SH, daisy-chained)", 10, "Regular", C["faint"], layer="top", raw=True)

    items = [
        ("+5 V bus", C["v5"], 3.6, None), ("+3.3 V", C["v33"], 2.6, None), ("Battery", C["vbat"], 3.2, None),
        ("Solar array", C["vsol"], 3.2, None), ("Motor drive", C["motor"], 3.4, None),
        ("UART serial", C["uart"], 2.2, None), ("SPI bus", C["spi"], 2.2, None),
        ("PWM command", C["pwm"], 2.2, None), ("Encoder A/B", C["enc"], 2.2, None),
        ("Analog (sun)", C["analog"], 2.2, None), ("USB", C["usb"], 2.4, "5 4"),
        ("RF link", C["rf"], 2.2, "4 5"), ("Ground (common)", None, 0, None),
    ]
    bx, by, bw, bh = 1030, 10, 555, 128
    cv.rect(bx, by, bw, bh, "top", rx=12, fill="#FFFFFF", stroke="#E5E7EB", stroke_width=1.2)
    T(bx + 14, cv.Y(by) + 21 * fs, "WIRING KEY", 12.5, "Bold", "#334155", layer="top", raw=True,
      extra='letter-spacing="1.2"')
    colw = (bw - 28) / 3
    r0 = cv.Y(by) + 42 * fs
    rowh = (cv.Y(by + bh) - r0 - 4) / 5
    for k, (nm, col, wd, dash) in enumerate(items):
        c, r = divmod(k, 5)
        x, y = bx + 16 + c * colw, r0 + r * rowh + 2
        if col is None:
            g = len(cv.layers["block"])
            cv.ground(x + 16, y - 9, raw=True)
            cv.layers["top"].extend(cv.layers["block"][g:])
            del cv.layers["block"][g:]
        else:
            da = f' stroke-dasharray="{dash}"' if dash else ""
            A("top", f'<path d="M{x},{y:.1f} L{x + 32},{y:.1f}" stroke="{col}" stroke-width="{wd}" stroke-linecap="round"{da}/>')
        T(x + 42, y + 4 * fs, nm, 11, "Medium", C["ink"], layer="top", raw=True)


DEFS = """
<defs>
  <filter id="shadow" x="-5%" y="-5%" width="110%" height="115%">
    <feDropShadow dx="0" dy="1.5" stdDeviation="1.8" flood-color="#0F172A" flood-opacity="0.14"/>
  </filter>
  <marker id="arrow" viewBox="0 0 10 10" refX="6" refY="5" markerWidth="5" markerHeight="5" orient="auto-start-reverse">
    <path d="M0,0 L10,5 L0,10 z" fill="#155E75"/>
  </marker>
</defs>
"""
