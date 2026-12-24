#!/usr/bin/env python3
# /// script
# dependencies = ["python-docx>=1.1.0"]
# ///
"""
build_cv.py — Build ATS-friendly DOCX from CV markdown.

Usage:
    uv run .agents/skills/job-hunt/scripts/build_cv.py -i companies/company/cv/v1.md [-o out.docx] [-s ats|human]

Styles:
    human — navy/blue palette, visual hierarchy, hyperlinks (default)
    ats   — black text, no colour, maximum ATS compatibility

Markdown format:
    ---
    YAML frontmatter (ignored)
    ---

    # Full Name
    Email | Phone | LinkedIn | Location

    ---

    ## Section Title

    ### Company | Division | Period | Location

    #### Role Title
    - bullet

    Plain paragraph text.
"""

import argparse
import re
import sys
from pathlib import Path

from docx import Document
from docx.shared import Pt, Cm, RGBColor
from docx.enum.text import WD_TAB_ALIGNMENT, WD_LINE_SPACING
from docx.oxml.ns import qn
from docx.oxml import OxmlElement


# ── Palettes ──────────────────────────────────────────────────────────────────

PALETTE = {
    "ats": {
        "name":      RGBColor(0x00, 0x00, 0x00),
        "contact":   RGBColor(0x33, 0x33, 0x33),
        "section":   RGBColor(0x00, 0x00, 0x00),
        "company":   RGBColor(0x00, 0x00, 0x00),
        "role":      RGBColor(0x00, 0x00, 0x00),
        "body":      RGBColor(0x00, 0x00, 0x00),
        "rule":      "000000",
        "name_size": 18,
        "section_size": 10,
        "body_size": 10,
        "role_italic": False,
    },
    "human": {
        "name":      RGBColor(0x17, 0x36, 0x5D),
        "contact":   RGBColor(0x44, 0x44, 0x44),
        "section":   RGBColor(0x17, 0x36, 0x5D),
        "company":   RGBColor(0x17, 0x36, 0x5D),
        "role":      RGBColor(0x26, 0x53, 0x8A),
        "body":      RGBColor(0x1A, 0x1A, 0x1A),
        "rule":      "17365D",
        "name_size": 20,
        "section_size": 10,
        "body_size": 10,
        "role_italic": True,
    },
}


# ── Document setup ─────────────────────────────────────────────────────────────

def setup_document(style: str) -> Document:
    doc = Document()
    for section in doc.sections:
        section.page_width    = Cm(21.0)
        section.page_height   = Cm(29.7)
        section.top_margin    = Cm(1.5)
        section.bottom_margin = Cm(1.5)
        section.left_margin   = Cm(1.8)
        section.right_margin  = Cm(1.8)

    normal = doc.styles["Normal"]
    normal.font.name       = "Calibri"
    normal.font.size       = Pt(PALETTE[style]["body_size"])
    normal.font.color.rgb  = PALETTE[style]["body"]
    pf = normal.paragraph_format
    pf.space_before = Pt(0)
    pf.space_after  = Pt(2)
    pf.line_spacing = Pt(13)

    return doc


# ── XML helpers ────────────────────────────────────────────────────────────────

def add_hyperlink(para, text: str, url: str, size_pt: float, color: RGBColor):
    """Add a clickable hyperlink run to a paragraph."""
    r_id = para.part.relate_to(
        url,
        "http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink",
        is_external=True,
    )
    hyperlink = OxmlElement("w:hyperlink")
    hyperlink.set(qn("r:id"), r_id)
    r_elem = OxmlElement("w:r")
    rPr = OxmlElement("w:rPr")

    rStyle = OxmlElement("w:rStyle")
    rStyle.set(qn("w:val"), "Hyperlink")
    rPr.append(rStyle)

    color_elem = OxmlElement("w:color")
    color_elem.set(qn("w:val"), f"{color[0]:02X}{color[1]:02X}{color[2]:02X}")
    rPr.append(color_elem)

    sz_elem = OxmlElement("w:sz")
    sz_elem.set(qn("w:val"), str(int(size_pt * 2)))
    rPr.append(sz_elem)

    font_elem = OxmlElement("w:rFonts")
    font_elem.set(qn("w:ascii"), "Calibri")
    font_elem.set(qn("w:hAnsi"), "Calibri")
    rPr.append(font_elem)

    r_elem.append(rPr)
    t = OxmlElement("w:t")
    t.text = text
    r_elem.append(t)
    hyperlink.append(r_elem)
    para._p.append(hyperlink)


def add_bottom_border(para, color_hex: str = "000000", sz: int = 6):
    """Paragraph bottom border rendered as a thin rule. ATS-safe."""
    pPr = para._p.get_or_add_pPr()
    pBdr = OxmlElement("w:pBdr")
    bottom = OxmlElement("w:bottom")
    bottom.set(qn("w:val"),   "single")
    bottom.set(qn("w:sz"),    str(sz))
    bottom.set(qn("w:space"), "1")
    bottom.set(qn("w:color"), color_hex)
    pBdr.append(bottom)
    pPr.append(pBdr)


def set_tab_stop(para, pos_cm: float):
    """Add a left tab stop at pos_cm."""
    pPr = para._p.get_or_add_pPr()
    tabs = pPr.find(qn("w:tabs"))
    if tabs is None:
        tabs = OxmlElement("w:tabs")
        pPr.append(tabs)
    tab = OxmlElement("w:tab")
    tab.set(qn("w:val"), "left")
    tab.set(qn("w:pos"), str(int(Cm(pos_cm).pt * 20)))
    tabs.append(tab)


# ── Inline markdown parser ─────────────────────────────────────────────────────

_INLINE = re.compile(r"\*\*(.+?)\*\*|\*(.+?)\*|([^*]+)", re.DOTALL)
_EMAIL_RE = re.compile(r"[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}")
_URL_RE   = re.compile(r"https?://\S+|linkedin\.com/\S+")


def add_inline(para, text: str, size_pt: float, color: RGBColor,
               bold: bool = False, italic: bool = False):
    """Parse **bold** / *italic* and add styled runs to para."""
    text = re.sub(r"\[([^\]]+)\]\([^\)]+\)", r"\1", text)
    for m in _INLINE.finditer(text):
        if m.group(1):
            r = para.add_run(m.group(1)); r.bold = True;  r.italic = italic
        elif m.group(2):
            r = para.add_run(m.group(2)); r.bold = bold;  r.italic = True
        else:
            r = para.add_run(m.group(3)); r.bold = bold;  r.italic = italic
        r.font.size      = Pt(size_pt)
        r.font.color.rgb = color
        r.font.name      = "Calibri"


# ── Section renderers ──────────────────────────────────────────────────────────

def render_header(doc, name: str, contact: str, style: str):
    pal = PALETTE[style]

    p = doc.add_paragraph()
    p.paragraph_format.space_before      = Pt(0)
    p.paragraph_format.space_after       = Pt(2)
    p.paragraph_format.line_spacing_rule = WD_LINE_SPACING.SINGLE
    r = p.add_run(name)
    r.bold           = True
    r.font.size      = Pt(pal["name_size"])
    r.font.color.rgb = pal["name"]
    r.font.name      = "Calibri"

    if contact:
        p2 = doc.add_paragraph()
        p2.paragraph_format.space_before      = Pt(0)
        p2.paragraph_format.space_after       = Pt(4)
        p2.paragraph_format.line_spacing_rule = WD_LINE_SPACING.SINGLE

        parts = [x.strip() for x in contact.split("|")]
        for i, part in enumerate(parts):
            if i > 0:
                sep_r = p2.add_run("  |  ")
                sep_r.font.size      = Pt(9.0)
                sep_r.font.color.rgb = pal["contact"]
                sep_r.font.name      = "Calibri"
            if _EMAIL_RE.fullmatch(part):
                add_hyperlink(p2, part, f"mailto:{part}", 9.0, pal["contact"])
            elif _URL_RE.search(part):
                url = part if part.startswith("http") else f"https://{part}"
                add_hyperlink(p2, part, url, 9.0, pal["contact"])
            else:
                rr = p2.add_run(part)
                rr.font.size      = Pt(9.0)
                rr.font.color.rgb = pal["contact"]
                rr.font.name      = "Calibri"

    sep = doc.add_paragraph()
    sep.paragraph_format.space_before = Pt(0)
    sep.paragraph_format.space_after  = Pt(4)
    add_bottom_border(sep, pal["rule"], sz=8)


def render_section_heading(doc, text: str, style: str):
    pal = PALETTE[style]
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(7)
    p.paragraph_format.space_after  = Pt(3)
    r = p.add_run(text.upper())
    r.bold           = True
    r.font.size      = Pt(pal["section_size"])
    r.font.color.rgb = pal["section"]
    r.font.name      = "Calibri"
    add_bottom_border(p, pal["rule"], sz=4)


def render_company(doc, text: str, style: str):
    pal = PALETTE[style]
    parts = [x.strip() for x in text.split("|")]
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(10)
    p.paragraph_format.space_after  = Pt(0)
    for i, part in enumerate(parts):
        r = p.add_run(part)
        r.bold           = (i == 0)
        r.font.size      = Pt(10)
        r.font.color.rgb = pal["company"] if i == 0 else pal["contact"]
        r.font.name      = "Calibri"
        if i < len(parts) - 1:
            sep = p.add_run("  |  ")
            sep.font.size      = Pt(10)
            sep.font.color.rgb = pal["contact"]
            sep.font.name      = "Calibri"


def render_role(doc, text: str, style: str):
    pal = PALETTE[style]
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after  = Pt(1)
    r = p.add_run(text)
    r.bold           = True
    r.italic         = pal["role_italic"]
    r.font.size      = Pt(9.5)
    r.font.color.rgb = pal["role"]
    r.font.name      = "Calibri"


def render_bullet(doc, text: str, style: str):
    pal = PALETTE[style]
    p = doc.add_paragraph()
    p.paragraph_format.space_before      = Pt(0)
    p.paragraph_format.space_after       = Pt(1.5)
    p.paragraph_format.left_indent       = Cm(0.45)
    p.paragraph_format.first_line_indent = Cm(-0.3)
    bullet_r = p.add_run("• ")
    bullet_r.font.size      = Pt(pal["body_size"])
    bullet_r.font.color.rgb = pal["body"]
    bullet_r.font.name      = "Calibri"
    add_inline(p, text.lstrip("- ").strip(), pal["body_size"], pal["body"])


def render_body(doc, text: str, style: str):
    pal = PALETTE[style]
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after  = Pt(2)
    add_inline(p, text, pal["body_size"], pal["body"])


def render_competencies_grid(doc, items: list, style: str, cols: int = 2):
    """Render skill items as a tab-stop grid (no tables, ATS-safe)."""
    pal = PALETTE[style]
    col_width = (21.0 - 3.6) / cols

    for i in range(0, len(items), cols):
        row_items = items[i: i + cols]
        p = doc.add_paragraph()
        p.paragraph_format.space_before = Pt(0)
        p.paragraph_format.space_after  = Pt(1)
        if cols > 1:
            set_tab_stop(p, col_width)
        for j, item in enumerate(row_items):
            if j > 0:
                p.add_run("\t")
            r = p.add_run("▪ " + item.strip())
            r.font.size      = Pt(pal["body_size"])
            r.font.color.rgb = pal["body"]
            r.font.name      = "Calibri"


# ── Markdown tokeniser ─────────────────────────────────────────────────────────

def tokenise(md: str):
    md = re.sub(r"^---\n.*?\n---\n?", "", md, flags=re.DOTALL).strip()
    tokens = []
    for line in md.splitlines():
        s = line.strip()
        if not s:
            continue
        if s == "---":
            tokens.append(("rule", ""))
        elif s.startswith("#### "):
            tokens.append(("h4", s[5:].strip()))
        elif s.startswith("### "):
            tokens.append(("h3", s[4:].strip()))
        elif s.startswith("## "):
            tokens.append(("h2", s[3:].strip()))
        elif s.startswith("# "):
            tokens.append(("h1", s[2:].strip()))
        elif s.startswith("- "):
            tokens.append(("bullet", s))
        else:
            tokens.append(("text", s))
    return tokens


# ── Document builder ───────────────────────────────────────────────────────────

GRID_SECTIONS = {"core competencies", "competencies", "skills", "key skills", "top skills"}


def build(tokens: list, style: str) -> Document:
    doc = setup_document(style)

    # Extract header (h1 + first text line as contact)
    i = 0
    name = ""
    contact = ""
    for j, (t, v) in enumerate(tokens):
        if t == "h1":
            name = v
            if j + 1 < len(tokens) and tokens[j + 1][0] == "text":
                contact = tokens[j + 1][1]
                i = j + 2
            else:
                i = j + 1
            break

    render_header(doc, name, contact, style)

    current_section = ""
    while i < len(tokens):
        t, v = tokens[i]

        if t == "rule":
            pass

        elif t == "h2":
            current_section = v.lower().strip()
            render_section_heading(doc, v, style)

        elif t == "h3":
            render_company(doc, v, style)

        elif t == "h4":
            render_role(doc, v, style)

        elif t == "bullet":
            render_bullet(doc, v, style)

        elif t == "text":
            render_body(doc, v, style)

        i += 1

    return doc


# ── Entry point ────────────────────────────────────────────────────────────────

def main():
    ap = argparse.ArgumentParser(description="Build CV DOCX from markdown")
    ap.add_argument("-i", "--input",  required=True, help="Input CV .md file")
    ap.add_argument("-o", "--output", help="Output .docx path (default: input with .docx suffix)")
    ap.add_argument("-s", "--style",  choices=["ats", "human"], default="human",
                    help="human = colour/visual (default), ats = black/plain (submission)")
    args = ap.parse_args()

    # Safety: this script only reads and writes inside the repo's companies/ folder.
    # Paths are fully resolved first (symlinks followed), so a link cannot lead outside.
    root = Path(__file__).resolve().parents[4] / "companies"

    def inside_companies(p: Path) -> Path:
        r = p.resolve()
        if root != r and root not in r.parents:
            sys.exit(f"Error: {p} is outside {root}. build_cv.py only works inside companies/.")
        return r

    src = inside_companies(Path(args.input))
    if src.suffix.lower() != ".md" or not src.is_file():
        sys.exit(f"Error: input must be an existing .md file: {args.input}")

    dst = inside_companies(Path(args.output) if args.output else src.with_suffix(".docx"))
    if dst.suffix.lower() != ".docx":
        sys.exit(f"Error: output must end in .docx: {args.output}")
    dst.parent.mkdir(parents=True, exist_ok=True)

    md     = src.read_text(encoding="utf-8")
    tokens = tokenise(md)
    doc    = build(tokens, args.style)
    doc.save(dst)

    lines    = sum(1 for l in md.splitlines() if l.strip())
    estimate = "~2 pages" if lines <= 80 else ("~3 pages" if lines <= 120 else ">3 pages — consider trimming")
    print(f"✓  [{args.style.upper()}] {dst}  ({lines} content lines, {estimate})")


if __name__ == "__main__":
    main()
