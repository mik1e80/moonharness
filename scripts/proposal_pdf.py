"""Regenerate the one-page proposal from the tracked Markdown with OFL Noto CJK.
Requires Python, PyMuPDF and fonttools; no external downloads.
"""
from pathlib import Path
import hashlib
import io
import re
import fitz
from fontTools import subset
from fontTools.ttLib import TTCollection

ROOT = Path(__file__).resolve().parents[1]
FONTS = Path("/usr/share/fonts/opentype/noto")
FONT_SOURCES = {
    "Regular": "b76b0433203017ca80401b2ee0dd69350349871c4b19d504c34dbdd80541690a",
    "Bold": "faa5f3656a78b2e2d450d27fe8382c778bc2b6bb5ea29c986664a6a435056ceb",
}

def text_only(line):
    return re.sub(r"\[([^]]+)\]\([^)]*\)", r"\1", line).replace("**", "")

lines = []
for raw in (ROOT / "docs/PROPOSAL.md").read_text().splitlines():
    if raw.startswith("# "):
        lines.append((text_only(raw[2:]), "Bold", 20, 25))
    elif raw.startswith("## "):
        lines.append((text_only(raw[3:]), "Bold", 13, 18))
    elif raw:
        lines.append((text_only(raw), "Regular", 11.1, 17))
    else:
        lines.append(("", "Regular", 11.1, 7))
text = "".join(x[0] for x in lines) + "字体：Noto Sans CJK SC（OFL 1.1）"
fonts = {}
doc = fitz.open()
page = doc.new_page(width=595, height=842)
for weight, digest in FONT_SOURCES.items():
    path = FONTS / f"NotoSansCJK-{weight}.ttc"
    assert hashlib.sha256(path.read_bytes()).hexdigest() == digest, f"Unreviewed font: {path}"
    collection = TTCollection(path)
    font = next(f for f in collection.fonts if f["name"].getDebugName(1) == "Noto Sans CJK SC")
    assert "SIL Open Font License" in font["name"].getDebugName(13)
    sub = subset.Subsetter(options=subset.Options(retain_gids=True))
    sub.populate(text=text)
    sub.subset(font)
    out = io.BytesIO()
    font.save(out)
    buf = out.getvalue()
    fonts[weight] = fitz.Font(fontbuffer=buf)
    page.insert_font(fontname=weight, fontbuffer=buf)
y = 63
for value, weight, size, height in lines:
    if not value:
        y += height
        continue
    chunks = []
    chunk = ""
    for c in value:
        if chunk and fonts[weight].text_length(chunk + c, fontsize=size) > 495:
            chunks.append(chunk)
            chunk = ""
        chunk += c
    if chunk:
        chunks.append(chunk)
    for chunk in chunks:
        page.insert_text((50,y), chunk, fontname=weight, fontsize=size,
                         color=(.08,.20,.32) if weight == "Bold" else (.12,.14,.18))
        y += height
assert y < 780, "Proposal no longer fits one A4 page"
page.insert_text((50,804), "字体：Noto Sans CJK SC（OFL 1.1）", fontname="Regular",
                 fontsize=9, color=(.38,.42,.46))
doc.set_metadata({"title":"MoonHarness 项目申报说明", "author":"MoonHarness",
                  "creator":"scripts/proposal_pdf.py", "producer":"PyMuPDF"})
doc.save(ROOT / "output/pdf/moonharness-proposal.pdf", garbage=4, deflate=True, no_new_id=True)
