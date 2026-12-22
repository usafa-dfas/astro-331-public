"""Build every deliverable: SVG, PNG and PDF for the slide, letter and poster versions,
the parts reference sheet, and the README parts list.

Run:  python3 publish.py   (needs Inter + JetBrains Mono fonts, segno, Pillow, and Node Playwright)
"""
import os, json, subprocess, tempfile
from html import escape
from build import svg_doc, VERSIONS
from parts import PARTS
from diagram import PANEL

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("KDIAG_OUT", os.path.join(HERE, ".."))   # outputs go next to source/
TMP = tempfile.mkdtemp()
os.makedirs(OUT, exist_ok=True)
STEM = "KestrelSAT_block-diagram"
SUBSYS = {1: "EPS", 2: "EPS", 3: "EPS", 4: "EPS", 5: "EPS", 6: "CDH", 7: "COMM", 8: "GND", 9: "GND",
          10: "ADCS", 11: "ADCS", 12: "ADCS", 13: "ADCS", 14: "ADCS", 15: "ADCS", 16: "PAY"}
SUBNAME = {"EPS": "Power", "CDH": "C&DH", "COMM": "Comm", "GND": "Ground", "ADCS": "ADCS", "PAY": "Payload"}

# ---------------------------------------------------------------- parts reference (HTML page)
def parts_table_html():
    rows = []
    for n, p in PARTS.items():
        key = SUBSYS[n]
        ink = PANEL[key][2]
        specs = "".join(f"<li>{escape(s)}</li>" for s in p["specs"])
        links = " · ".join(f'<a href="{escape(u)}">{escape(l)}</a>' for l, u in p["links"]) or '<span class="na">—</span>'
        rows.append(f"""<tr>
          <td><span class="badge" style="background:{ink}">{n}</span></td>
          <td><b>{escape(p['func'])}</b><div class="sub" style="color:{ink}">{SUBNAME[key]}</div></td>
          <td>{escape(p['name'])}<div class="pn">{escape(p['pn'])}</div></td>
          <td><ul>{specs}</ul></td>
          <td>{escape(p['iface'])}</td>
          <td class="links">{links}</td></tr>""")
    return f"""
<section class="parts">
  <h1>KestrelSAT Parts Reference</h1>
  <p class="lede">Numbers match the block diagram. Links are clickable in the PDF.</p>
  <table>
    <thead><tr><th>#</th><th>Function</th><th>Part</th><th>Key specs</th><th>Interface</th><th>Links</th></tr></thead>
    <tbody>{''.join(rows)}</tbody>
  </table>
  <p class="foot">Also in the power path: a power switch on the 5 V output and a Schottky diode feeding the Adalogger's USB pin
  (blocks back-feed when a USB cable is plugged in). The motor encoder (11) runs from the Adalogger's 3.3 V pin, just below Pololu's 3.5 V minimum; it has worked in the lab and keeps the A/B outputs at 3.3 V. Specs are vendor figures; check the datasheet before relying on a limit.</p>
</section>"""

PARTS_CSS = """
.parts { font-family: Inter, Arial, sans-serif; color:#1F2937; }
.parts h1 { font-size: 17pt; font-weight: 800; margin: 0 0 2pt; color:#0F172A; }
.parts .lede { margin: 0 0 6pt; font-size: 8.5pt; color:#4B5563; }
.parts table { border-collapse: collapse; width: 100%; font-size: 7.2pt; line-height: 1.25; }
.parts th { text-align: left; font-size: 7pt; text-transform: uppercase; letter-spacing: .06em; color:#334155;
            border-bottom: 1.5pt solid #334155; padding: 3pt 4pt; }
.parts td { vertical-align: top; padding: 2.6pt 4pt; border-bottom: .5pt solid #E5E7EB; }
.parts tr:nth-child(even) td { background:#F8FAFC; }
.parts ul { margin: 0; padding-left: 9pt; }
.parts .badge { display:inline-block; width:14pt; height:14pt; border-radius:7pt; color:#fff; font-weight:700;
                text-align:center; line-height:14pt; font-size:7.5pt; }
.parts .sub { font-size: 6.5pt; font-weight: 600; text-transform: uppercase; letter-spacing:.05em; }
.parts .pn { font-family: 'JetBrains Mono', monospace; font-size: 6.6pt; color:#374151; margin-top:1pt; }
.parts .links a { color:#1D4ED8; text-decoration: none; white-space: nowrap; }
.parts .na { color:#9CA3AF; }
.parts .foot { font-size: 7pt; color:#4B5563; margin-top: 6pt; }
"""

def page_html(pages, w_in, h_in, margin_in):
    body = "".join(f'<div class="page">{p}</div>' for p in pages)
    return f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>
@page {{ size: {w_in}in {h_in}in; margin: 0; }}
html, body {{ margin: 0; padding: 0; }}
.page {{ width: {w_in}in; height: {h_in}in; padding: {margin_in}in; box-sizing: border-box; page-break-after: always;
        overflow: hidden; }}
.page:last-child {{ page-break-after: auto; }}
.page > svg {{ width: 100%; height: 100%; display: block; }}
{PARTS_CSS}
</style></head><body>{body}</body></html>"""

# ---------------------------------------------------------------- jobs for the renderer
jobs = []
svgs = {}
for name in VERSIONS:
    svg = svg_doc(name)
    svgs[name] = svg
    open(f"{OUT}/{STEM}_{name}.svg", "w").write(svg)

# slide: 13.333 x 7.5 in, no margin; letter: 11 x 8.5 with 0.25 in margins; poster: 17 x 11 with 0.25 in margins
specs = {
    "slide": (13.333, 7.5, 0.0, [svgs["slide"]], 4800),
    "letter": (11, 8.5, 0.25, [svgs["letter"], parts_table_html()], 3300),
    "poster": (17, 11, 0.25, [svgs["poster"]], 5100),
}
names = {"slide": f"{STEM}_slide-16x9", "letter": f"{STEM}_letter", "poster": f"{STEM}_poster-11x17"}
for k, (w, h, m, pages, px) in specs.items():
    html = page_html(pages, w, h, m)
    path = os.path.join(TMP, f"{k}.html")
    open(path, "w").write(html)
    jobs.append(dict(html=path, pdf=os.path.abspath(f"{OUT}/{names[k]}.pdf"),
                     png=os.path.abspath(f"{OUT}/{names[k]}.png"), w=w, h=h, px=px))
# parts reference alone, as its own letter PDF
html = page_html([parts_table_html()], 11, 8.5, 0.4)
path = os.path.join(TMP, "parts.html"); open(path, "w").write(html)
jobs.append(dict(html=path, pdf=os.path.abspath(f"{OUT}/KestrelSAT_parts-reference.pdf"), png=None, w=11, h=8.5, px=0))
json.dump(jobs, open(os.path.join(TMP, "jobs.json"), "w"))
subprocess.run(["node", os.path.join(HERE, "pdf.js"), os.path.join(TMP, "jobs.json")], check=True)

# ---------------------------------------------------------------- README parts list
md = ["# KestrelSAT block diagram", "",
      "System block diagram of KestrelSAT, the ASTRO 331 engineering-model satellite, in three sizes:", "",
      "| File | Use |", "|---|---|",
      f"| `{names['slide']}.png` / `.pdf` / `.svg` | 16:9 slide: function and part name for each block |",
      f"| `{names['letter']}.pdf` | Letter landscape: adds part numbers, pins and I²C addresses; page 2 is the parts reference |",
      f"| `{names['poster']}.pdf` | 11×17 lab poster: adds key specs for every part |",
      "| `KestrelSAT_parts-reference.pdf` | Parts reference table on its own (clickable links) |", "",
      "The diagram is generated from `source/` (`cd source && python3 publish.py`), so edit `source/parts.py` to change a part and rebuild "
      "rather than editing the images. Needs Python 3 with `Pillow` and `segno`, Node with `playwright`, and the Inter and JetBrains Mono fonts.", "",
      "## Parts list", "",
      "| # | Function | Part | Part number | Key specs | Links |", "|---|---|---|---|---|---|"]
for n, p in PARTS.items():
    links = ", ".join(f"[{l}]({u})" for l, u in p["links"]) or "—"
    md.append(f"| {n} | {p['func']} | {p['name']} | {p['pn']} | {'; '.join(p['specs'])} | {links} |")
md += ["", "## Wiring colors", "",
       "| Color | Signal |", "|---|---|",
       "| Red (thick) | +5 V bus from the power manager, after the power switch |",
       "| Dark red | +3.3 V from the Adalogger to the motor encoder |",
       "| Orange | Battery (3.0–4.2 V) |", "| Amber | Solar array (≈6 V) |",
       "| Black / red / blue / yellow cable | STEMMA QT (Qwiic) I²C: GND / 3.3 V / SDA / SCL |",
       "| Green | UART serial to the XBee |", "| Violet | SPI to the camera |", "| Pink | PWM motor commands |",
       "| Teal | Encoder A/B from the reaction wheel motor |", "| Dark gray | Motor drive (OUT1/OUT2) |",
       "| Lime | Analog sun sensor voltages |", "| Dashed slate | USB |", "| Dashed blue | 2.4 GHz RF link |", ""]
open(f"{OUT}/README.md", "w").write("\n".join(md))
print("done")
