# -*- coding: utf-8 -*-
"""Fondasi builder naskah PUSAKA JATENG — format persis spec juara.
A4, Times New Roman 12pt, spasi single, margin kiri 3cm / atas-kanan-bawah 2.5cm.
Helper: heading bab/subbab, body (dengan penanda *italic* utk istilah asing),
persamaan (render matplotlib), gambar+caption, placeholder, tabel jurnal (booktabs)."""
import re, os
from docx import Document
from docx.shared import Pt, Cm, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING, WD_TAB_ALIGNMENT
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

FONT="Times New Roman"; BASE=12
EQDIR="eq_img"; os.makedirs(EQDIR, exist_ok=True)

# --- Persamaan native Word (OMML): LaTeX -> MathML -> OMML (bukan gambar) ---
import latex2mathml.converter as _L2M
from lxml import etree as _ET
from copy import deepcopy as _dc
_MML2OMML=r"C:\Program Files\Microsoft Office\root\Office16\MML2OMML.XSL"
_XSLT=None
_M_NS="http://schemas.openxmlformats.org/officeDocument/2006/math"
_W_NS="http://schemas.openxmlformats.org/wordprocessingml/2006/main"

def _force_math_font(omath_el):
    """MML2OMML.XSL tidak menyisipkan w:rFonts pd tiap <m:r>, sehingga glyph
    matematika (subscript/superscript/huruf Yunani miring) ikut mewarisi font
    dokumen (Times New Roman) alih-alih Cambria Math -- Times New Roman tidak
    py varian miring-matematis utk banyak simbol ini, hasilnya tampak
    berantakan/kotak-kotak di Word. Suntik <w:rPr><w:rFonts .../></w:rPr>
    eksplisit ke tiap <m:r> supaya math selalu pakai Cambria Math, apa pun
    font body dokumennya."""
    for r in omath_el.iter(f"{{{_M_NS}}}r"):
        if r.find(f"{{{_W_NS}}}rPr") is not None:
            continue
        rpr = _ET.SubElement(r, f"{{{_W_NS}}}rPr")
        rfonts = _ET.SubElement(rpr, f"{{{_W_NS}}}rFonts")
        for attr in ("ascii", "hAnsi", "cs"):
            rfonts.set(f"{{{_W_NS}}}{attr}", "Cambria Math")
        mrpr = r.find(f"{{{_M_NS}}}rPr")
        if mrpr is not None:
            mrpr.addnext(rpr)
        else:
            r.insert(0, rpr)
    return omath_el

def _omath(latex):
    global _XSLT
    if _XSLT is None: _XSLT=_ET.XSLT(_ET.parse(_MML2OMML))
    el = _dc(_XSLT(_ET.fromstring(_L2M.convert(latex).encode())).getroot())
    return _force_math_font(el)

def new_doc():
    d=Document()
    s=d.sections[0]
    s.page_width=Cm(21); s.page_height=Cm(29.7)
    s.left_margin=Cm(2.54); s.top_margin=Cm(2.54); s.right_margin=Cm(2.54); s.bottom_margin=Cm(2.54)
    n=d.styles["Normal"]; n.font.name=FONT; n.font.size=Pt(BASE)
    n.paragraph_format.line_spacing_rule=WD_LINE_SPACING.ONE_POINT_FIVE
    n.paragraph_format.space_after=Pt(0); n.paragraph_format.space_before=Pt(0)
    # pastikan east-asian font juga TNR
    rpr=n.element.get_or_add_rPr(); rf=rpr.get_or_add_rFonts()
    rf.set(qn("w:ascii"),FONT); rf.set(qn("w:hAnsi"),FONT); rf.set(qn("w:cs"),FONT)
    return d

def _subscript_runs(p, text, bold=False, italic=False):
    """Tulis text; ~...~ dicetak sbg subscript OOXML asli (w:vertAlign),
    mis. "beta~s~" -> beta_s dgn s turun sungguhan, bukan underscore literal
    -- dipakai utk notasi variabel (beta_s, alpha_i, dst.) di prosa biasa,
    terpisah dari persamaan bernomor yg sudah pakai equation()/OOXML math."""
    for k, seg in enumerate(re.split(r"~(.+?)~", text)):
        if seg == "":
            continue
        r = p.add_run(seg); r.font.name = FONT; r.font.size = Pt(BASE)
        r.bold = bold; r.italic = italic
        if k % 2 == 1: r.font.subscript = True

def _runs(p, text):
    """Tulis text; **...** dicetak tebal (penekanan/simpulan kunci), *...*
    dicetak miring (istilah asing), ~...~ dicetak subscript asli (notasi
    variabel spt beta~s~). Ditangani berurutan (bold, lalu italic, lalu
    subscript di tiap segmen tersisa) supaya ketiga penanda tidak bentrok."""
    for j, chunk in enumerate(re.split(r"\*\*(.+?)\*\*", text)):
        if chunk == "":
            continue
        if j % 2 == 1:
            _subscript_runs(p, chunk, bold=True)
            continue
        for i, seg in enumerate(re.split(r"\*(.+?)\*", chunk)):
            if seg == "":
                continue
            _subscript_runs(p, seg, italic=(i % 2 == 1))

def bab(d, text):
    p=d.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.LEFT
    p.paragraph_format.space_before=Pt(0); p.paragraph_format.space_after=Pt(0)
    r=p.add_run(text.upper()); r.bold=True; r.font.name=FONT; r.font.size=Pt(12)
    return p

def sub(d, text, level=2):
    p=d.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.LEFT
    p.paragraph_format.space_before=Pt(0); p.paragraph_format.space_after=Pt(0)
    r=p.add_run(text); r.bold=True; r.font.name=FONT; r.font.size=Pt(12); r.italic=False
    return p

def body(d, text, justify=True, indent=True, after=0):
    p=d.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.JUSTIFY if justify else WD_ALIGN_PARAGRAPH.LEFT
    if indent: p.paragraph_format.first_line_indent=Cm(1)
    p.paragraph_format.space_after=Pt(after); p.paragraph_format.space_before=Pt(0)
    _runs(p, text); return p

def caption(d, text, italic_no=False):
    p=d.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before=Pt(0); p.paragraph_format.space_after=Pt(0)
    p.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
    _runs(p, text)
    for r in p.runs: r.font.size=Pt(10)
    return p

def equation(d, latex, number=None, size=16):
    p=d.add_paragraph(); p.paragraph_format.space_before=Pt(0); p.paragraph_format.space_after=Pt(0)
    if number is not None:
        p.alignment=WD_ALIGN_PARAGRAPH.LEFT
        p.paragraph_format.tab_stops.add_tab_stop(Cm(7.96), WD_TAB_ALIGNMENT.CENTER)
        p.paragraph_format.tab_stops.add_tab_stop(Cm(15.92), WD_TAB_ALIGNMENT.RIGHT)
        p.add_run("\t"); p._p.append(_omath(latex))
        rn=p.add_run(f"\t({number})"); rn.font.name=FONT; rn.font.size=Pt(BASE)
    else:
        p.alignment=WD_ALIGN_PARAGRAPH.CENTER; p._p.append(_omath(latex))
    return p

def _small(p):
    """Paragraf kecil: 10pt, spasi tunggal, before/after 0, rata tengah."""
    p.alignment=WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before=Pt(0); p.paragraph_format.space_after=Pt(0)
    p.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
    return p

def figure(d, img_path, number, judul, sumber="diolah tim penulis", width_cm=13, placeholder=False, catatan=None):
    p=_small(d.add_paragraph())
    if placeholder or not os.path.exists(img_path):
        r=p.add_run(f"[ PENANDA GAMBAR {number} — {judul.replace('*','')} — disisipkan manual ]")
        r.font.size=Pt(10); r.italic=True; r.font.color.rgb=RGBColor(0x88,0x88,0x88)
    else:
        p.add_run().add_picture(img_path, width=Cm(width_cm))
    cap=_small(d.add_paragraph())
    rb=cap.add_run(f"Gambar {number}. "); rb.bold=True; rb.font.size=Pt(10); rb.font.name=FONT
    _runs(cap, judul)
    for r in cap.runs[1:]: r.font.size=Pt(10)
    if catatan:
        cn=_small(d.add_paragraph())
        rr=cn.add_run("Catatan: "); rr.bold=True; rr.font.size=Pt(10); rr.font.name=FONT
        _runs(cn, catatan)
        for r in cn.runs[1:]: r.font.size=Pt(10)
    sp=_small(d.add_paragraph())
    rs=sp.add_run(f"Sumber: {sumber}"); rs.font.size=Pt(10); rs.italic=True; rs.font.name=FONT

def refpar(d, text):
    """Satu entri daftar pustaka: indentasi gantung, spasi tunggal, before/after 0."""
    p=d.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.JUSTIFY
    p.paragraph_format.left_indent=Cm(1.0); p.paragraph_format.first_line_indent=Cm(-1.0)
    p.paragraph_format.space_before=Pt(0); p.paragraph_format.space_after=Pt(6)
    p.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
    _runs(p, text); return p

def slot(d, kind, number, judul, sumber="diolah tim penulis", catatan=None):
    """Penanda tempat output Stata (kind='Tabel' atau 'Gambar') yang akan disisipkan manual.
    Caption di ATAS untuk Tabel, di BAWAH untuk Gambar; catatan+sumber 10pt tunggal."""
    capsize = 11 if kind=="Tabel" else 10
    def _cap():
        c=_small(d.add_paragraph())
        rb=c.add_run(f"{kind} {number}. "); rb.bold=True; rb.font.size=Pt(capsize); rb.font.name=FONT
        _runs(c, judul)
        for r in c.runs[1:]: r.font.size=Pt(capsize)
    if kind=="Tabel": _cap()
    ph=_small(d.add_paragraph())
    rr=ph.add_run(f"[ {kind.upper()} {number} DISISIPKAN DI SINI — output Stata ]")
    rr.italic=True; rr.font.size=Pt(10); rr.font.name=FONT; rr.font.color.rgb=RGBColor(0x88,0x88,0x88)
    if kind=="Gambar": _cap()
    if catatan:
        cn=_small(d.add_paragraph()); r=cn.add_run("Catatan: "); r.bold=True; r.font.size=Pt(10); r.font.name=FONT
        _runs(cn, catatan)
        for x in cn.runs[1:]: x.font.size=Pt(10)
    sp=_small(d.add_paragraph()); rs=sp.add_run(f"Sumber: {sumber}"); rs.font.size=Pt(10); rs.italic=True; rs.font.name=FONT

def vartable(d, number, judul, headers, groups, sumber="diolah tim penulis", note=None):
    """Tabel operasional variabel bergaya jurnal (referensi): kolom penuh
    (mis. Variabel/Definisi/Satuan/Sumber) dengan BARIS SEKSI ber-span
    (Variabel Dependen/Independen/Kontrol) dicetak miring-tebal di tengah.
    `groups` = list of (judul_seksi, rows) dengan rows = list baris (list sel).
    Nama variabel & istilah asing pakai penanda *...* untuk italic."""
    ncol=len(headers)
    cap=d.add_paragraph(); cap.alignment=WD_ALIGN_PARAGRAPH.CENTER
    cap.paragraph_format.space_before=Pt(6); cap.paragraph_format.space_after=Pt(2)
    rb=cap.add_run(f"Tabel {number}. "); rb.bold=True; rb.font.size=Pt(11); rb.font.name=FONT
    _runs(cap, judul)
    for r in cap.runs[1:]: r.font.size=Pt(11)
    t=d.add_table(rows=1, cols=ncol); t.alignment=WD_ALIGN_PARAGRAPH.CENTER
    hdr=t.rows[0].cells
    for i,h in enumerate(headers):
        hdr[i].text=""; pp=hdr[i].paragraphs[0]; pp.alignment=WD_ALIGN_PARAGRAPH.CENTER
        rr=pp.add_run(h); rr.bold=True; rr.font.size=Pt(10); rr.font.name=FONT
        _set_border(hdr[i], top=8, bottom=6)
    for gjudul, rows in groups:
        # baris seksi ber-span
        srow=t.add_row().cells
        a=srow[0]
        for c in srow[1:]: a=a.merge(c)
        a.text=""; pp=a.paragraphs[0]; pp.alignment=WD_ALIGN_PARAGRAPH.CENTER
        rr=pp.add_run(gjudul); rr.bold=True; rr.italic=True; rr.font.size=Pt(10); rr.font.name=FONT
        for row in rows:
            cells=t.add_row().cells
            for i,v in enumerate(row):
                cells[i].text=""; pp=cells[i].paragraphs[0]
                pp.alignment=WD_ALIGN_PARAGRAPH.LEFT if i in (0,1) else WD_ALIGN_PARAGRAPH.CENTER
                _runs(pp, str(v))
                for r in pp.runs: r.font.size=Pt(10); r.font.name=FONT
    for c in t.rows[-1].cells: _set_border(c, bottom=8)
    if note:
        ns=d.add_paragraph(); ns.paragraph_format.space_before=Pt(0); ns.paragraph_format.space_after=Pt(0)
        ns.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
        rn=ns.add_run("Catatan: "); rn.bold=True; rn.font.size=Pt(10); rn.font.name=FONT
        _runs(ns, note)
        for r in ns.runs[1:]: r.font.size=Pt(10)
    ss=d.add_paragraph(); ss.paragraph_format.space_before=Pt(0); ss.paragraph_format.space_after=Pt(0)
    ss.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
    rs=ss.add_run(f"Sumber: {sumber}"); rs.font.size=Pt(10); rs.italic=True; rs.font.name=FONT


def _set_border(cell, **edges):
    tcPr=cell._tc.get_or_add_tcPr(); tb=OxmlElement("w:tcBorders")
    for edge in ("top","bottom"):
        if edge in edges:
            e=OxmlElement(f"w:{edge}"); e.set(qn("w:val"),"single"); e.set(qn("w:sz"),str(edges[edge]))
            e.set(qn("w:space"),"0"); e.set(qn("w:color"),"000000"); tb.append(e)
    tcPr.append(tb)

def _fixed_layout(table):
    """Paksa tblLayout=fixed supaya lebar kolom yg diset manual tidak diabaikan
    Word (default autofit-to-content bisa menimpa cell.width)."""
    tbl = table._tbl
    tblPr = tbl.tblPr
    layout = OxmlElement("w:tblLayout"); layout.set(qn("w:type"), "fixed")
    tblPr.append(layout)

def _no_wrap(cell):
    """Cegah teks dalam sel dipatah di tengah token (mis. '-0.108**' jangan
    sampai '-' terpisah ke baris sendiri krn kolom sempit)."""
    tcPr = cell._tc.get_or_add_tcPr()
    nw = OxmlElement("w:noWrap"); tcPr.append(nw)

def _repeat_header(row):
    """Tandai baris ini sbg header yg berulang di tiap halaman baru (w:tblHeader)
    -- penting utk tabel panjang (mis. lampiran 80+ baris) spy label kolom
    tidak hilang begitu tabel terpotong ke halaman berikutnya."""
    trPr = row._tr.get_or_add_trPr()
    th = OxmlElement("w:tblHeader"); th.set(qn("w:val"), "true")
    trPr.append(th)

def _tight_margins(cell, lr_cm=0.06, tb_cm=0.02):
    """Perkecil margin dalam sel (default python-docx ~0.19cm kiri/kanan)
    supaya kolom sempit di tabel 9-kolom masih muat menampung "0.133***"."""
    tcPr = cell._tc.get_or_add_tcPr()
    mar = OxmlElement("w:tcMar")
    for side, cm in (("top",tb_cm),("bottom",tb_cm),("left",lr_cm),("right",lr_cm)):
        e = OxmlElement(f"w:{side}")
        e.set(qn("w:w"), str(int(cm*567)))  # 567 twip/cm
        e.set(qn("w:type"), "dxa")
        mar.append(e)
    tcPr.append(mar)

def rtftable(d, number, judul, rows, sumber="diolah tim penulis", note=None, header_rows=1, page_w_cm=None):
    """Sisipkan tabel PERSIS seperti hasil esttab/outreg2 (.rtf) Stata -- `rows`
    adalah list-of-list mentah hasil rtf_table_parser.parse_rtf_tables(), TANPA
    diubah nilainya. Mendukung header berjenjang (mgroups, mis. Tabel 2 dgn
    grup NTL/LOS/Kunjungan di atas sub-header radius) via merge sel kosong
    berurutan pada baris header. `header_rows` = jumlah baris pertama yg
    diperlakukan sbg header (bold, digabung bila sel kosong berturutan).
    Tabel lebar (>=6 kolom, spt dosis-respons 9-kolom) otomatis pakai font
    lebih kecil + lebar kolom tetap + no-wrap per sel, supaya nilai seperti
    "-0.108**" tidak terpotong jadi dua baris akibat kolom terlalu sempit."""
    ncol = max(len(r) for r in rows)
    rows = [list(r) + ['']*(ncol-len(r)) for r in rows]
    wide = ncol >= 6
    fsz = Pt(8) if wide else Pt(10)
    cap=d.add_paragraph(); cap.alignment=WD_ALIGN_PARAGRAPH.CENTER; cap.paragraph_format.space_before=Pt(6); cap.paragraph_format.space_after=Pt(2)
    rb=cap.add_run(f"Tabel {number}. "); rb.bold=True; rb.font.size=Pt(11); rb.font.name=FONT
    _runs(cap, judul)
    for r in cap.runs[1:]: r.font.size=Pt(11)
    t=d.add_table(rows=0, cols=ncol); t.alignment=WD_ALIGN_PARAGRAPH.CENTER
    if wide:
        _fixed_layout(t)
        if page_w_cm is None:
            page_w_cm = 21 - 2*2.54      # A4 potrait dikurangi margin kiri+kanan
        first_w = min(3.2, page_w_cm*0.20)
        other_w = (page_w_cm - first_w) / (ncol-1)
        colwidths = [Cm(first_w)] + [Cm(other_w)]*(ncol-1)
    for ridx, row in enumerate(rows):
        cells=t.add_row().cells
        is_header = ridx < header_rows
        if wide:
            # set lebar SEBELUM isi teks/noWrap ditambahkan -- urutan child
            # wajib w:tcW mendahului w:noWrap di tcPr, kalau terbalik Word
            # diam-diam mengabaikan noWrap & sel tetap wrap character-by-character.
            for i, cc in enumerate(cells):
                cc.width = colwidths[min(i, len(colwidths)-1)]
                _tight_margins(cc)
        c = 0
        while c < ncol:
            val = row[c]
            if wide and not is_header and val and " " not in val and re.search(r"\d", val):
                # w:noWrap ternyata tak konsisten dicegah Word/LibreOffice utk
                # token pendek spt "-0.108**"/"(0.043)" -- sisipkan WORD JOINER
                # (U+2060, lebar nol, TAK terlihat) di antara setiap karakter
                # supaya seluruh token jadi satu unit tak-terpatahkan, TANPA
                # mengubah tampilan/nilai sedikit pun.
                val = "⁠".join(val)
            span = 1
            if is_header and val != "":
                while c+span < ncol and row[c+span] == "":
                    span += 1
            cell = cells[c]
            if span > 1:
                for k in range(1, span):
                    cell = cell.merge(cells[c+k])
            cell.text=""; pp=cell.paragraphs[0]
            pp.alignment = WD_ALIGN_PARAGRAPH.LEFT if (c==0 and not is_header) else WD_ALIGN_PARAGRAPH.CENTER
            rr=pp.add_run(val); rr.font.size=fsz; rr.font.name=FONT
            rr.bold = is_header
            if wide and c > 0:
                _no_wrap(cell)
            c += span
        if ridx == 0:
            for cc in cells: _set_border(cc, top=8)
        if ridx == header_rows-1:
            for cc in cells: _set_border(cc, bottom=6)
    for c in t.rows[-1].cells: _set_border(c, bottom=8)
    if note:
        # CATATAN: notes tabel statistik lazim memuat bintang signifikansi
        # literal (* p<0.10, ** p<0.05, ***), yang BENTROK dgn konvensi
        # *...* penanda italic di _runs(). Maka teks polos (add_run biasa),
        # BUKAN _runs(), supaya tanda bintang tidak termakan jadi delimiter.
        ns=d.add_paragraph(); ns.paragraph_format.space_before=Pt(0); ns.paragraph_format.space_after=Pt(0); ns.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
        rn=ns.add_run("Catatan: "); rn.bold=True; rn.font.size=Pt(10); rn.font.name=FONT
        rt=ns.add_run(note); rt.font.size=Pt(10); rt.font.name=FONT
    ss=d.add_paragraph(); ss.paragraph_format.space_before=Pt(0); ss.paragraph_format.space_after=Pt(0); ss.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
    rs=ss.add_run(f"Sumber: {sumber}"); rs.font.size=Pt(10); rs.italic=True; rs.font.name=FONT


def jtable(d, number, judul, headers, rows, sumber="diolah tim penulis", note=None, page_w_cm=None):
    """Tabel berbasis data Python (bukan RTF mentah). Sejak perbaikan ini,
    selalu memakai tblLayout=fixed + lebar kolom eksplisit (spt rtftable()
    utk tabel lebar) -- tanpa ini, Word bisa mengabaikan lebar default
    autofit-to-content pd tabel berkolom banyak & membuatnya tampak seperti
    daftar vertikal satu kolom saat dikonversi ke PDF."""
    ncol = len(headers)
    cap=d.add_paragraph(); cap.alignment=WD_ALIGN_PARAGRAPH.CENTER; cap.paragraph_format.space_before=Pt(6); cap.paragraph_format.space_after=Pt(2)
    rb=cap.add_run(f"Tabel {number}. "); rb.bold=True; rb.font.size=Pt(11); rb.font.name=FONT
    _runs(cap, judul)
    for r in cap.runs[1:]: r.font.size=Pt(11)
    t=d.add_table(rows=1, cols=ncol); t.alignment=WD_ALIGN_PARAGRAPH.CENTER
    _fixed_layout(t)
    if page_w_cm is None:
        page_w_cm = 21 - 2*2.54
    first_w = min(4.5, page_w_cm*0.28)
    other_w = (page_w_cm - first_w) / (ncol-1) if ncol > 1 else page_w_cm
    colwidths = [Cm(first_w)] + [Cm(other_w)]*(ncol-1)
    hdr=t.rows[0].cells
    for i,h in enumerate(headers):
        hdr[i].width = colwidths[min(i, len(colwidths)-1)]
        hdr[i].text=""; pp=hdr[i].paragraphs[0]; pp.alignment=WD_ALIGN_PARAGRAPH.CENTER
        rr=pp.add_run(h); rr.bold=True; rr.font.size=Pt(10); rr.font.name=FONT
        _set_border(hdr[i], top=8, bottom=6)
    _repeat_header(t.rows[0])
    for row in rows:
        cells=t.add_row().cells
        for i,v in enumerate(row):
            cells[i].width = colwidths[min(i, len(colwidths)-1)]
            cells[i].text=""; pp=cells[i].paragraphs[0]
            pp.alignment=WD_ALIGN_PARAGRAPH.LEFT if i==0 else WD_ALIGN_PARAGRAPH.CENTER
            rr=pp.add_run(str(v)); rr.font.size=Pt(10); rr.font.name=FONT
    for c in t.rows[-1].cells: _set_border(c, bottom=8)
    if note:
        # teks polos (bukan _runs) -- catatan tabel statistik lazim memuat
        # bintang signifikansi literal yg bentrok dgn konvensi *...* italic.
        ns=d.add_paragraph(); ns.paragraph_format.space_before=Pt(0); ns.paragraph_format.space_after=Pt(0); ns.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
        rn=ns.add_run("Catatan: "); rn.bold=True; rn.font.size=Pt(10); rn.font.name=FONT
        rt=ns.add_run(note); rt.font.size=Pt(10); rt.font.name=FONT
    ss=d.add_paragraph(); ss.paragraph_format.space_before=Pt(0); ss.paragraph_format.space_after=Pt(0); ss.paragraph_format.line_spacing_rule=WD_LINE_SPACING.SINGLE
    rs=ss.add_run(f"Sumber: {sumber}"); rs.font.size=Pt(10); rs.italic=True; rs.font.name=FONT
