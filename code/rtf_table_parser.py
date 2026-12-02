# -*- coding: utf-8 -*-
"""Parser RTF tabel outreg2 (Stata) -> list-of-list Python, utk isi rtftable()
docxkit. TANPA mengubah layout/nilai (dibaca persis apa adanya dari file .rtf).
Disesuaikan dgn format outreg2 versi ini: sel TIDAK dibungkus {..} sblm \\cell,
dan \\trowd (definisi kolom/border) HANYA muncul di baris PERTAMA tiap segmen
bergaris (header/footer) -- baris data di antaranya TIDAK mengulang \\trowd,
jadi parsing harus per-\\row (bukan per-\\trowd...\\row)."""
import re

def _clean_cell(text):
    t = re.sub(r'\\qc|\\ql|\\qr|\\intbl|\\trqc', '', text)
    t = re.sub(r'\\super\s*(\*+)', r'\1', t)
    t = t.replace('\\par', '').replace('\\', '')
    return t.strip()

def parse_rtf_tables(path):
    """Kembalikan list of tables; tiap table = list of rows; tiap row = list sel (str)."""
    txt = open(path, encoding='latin1').read()

    blocks = re.split(r'(?=\\pard\\qc)', txt)
    tables = []
    for blk in blocks:
        if '\\trowd' not in blk:
            continue
        m = re.search(r'\\pard\\qc\\?b?\s*\n?(.*?)\\par', blk)
        title = _clean_cell(m.group(1)) if m else ''

        # ambil isi tabel: dari \trowd pertama sampai akhir blok
        start = blk.find('\\trowd')
        table_txt = blk[start:]
        row_segments = table_txt.split('\\row')

        rows = []
        for seg in row_segments:
            if '\\cell' not in seg:
                continue
            # buang semua token definisi kolom (\trowd, \trgaph, \trleft, \cellxNNNN,
            # \clbrdrX, \brdrs, \intbl, \trqc) yg muncul SEBELUM cell pertama --
            # boleh diselingi whitespace/newline (baris trowd bisa berulang tanpa \row)
            body = re.sub(r'^(?:\s|\\(?:trowd|trgaph\d*|trleft-?\d*|intbl|trqc|clbrdr[a-z]|trbrdr[a-z]|brdrs|cellx\d+))+', '', seg)
            body = re.sub(r'\\cellx\d+', '', body)
            cells = body.split('\\cell')
            clean = [_clean_cell(c) for c in cells]
            while clean and clean[-1] == '':
                clean.pop()
            if any(x.strip() for x in clean):
                rows.append(clean)
        if rows:
            tables.append({'title': title, 'rows': rows})
    return tables


if __name__ == '__main__':
    import sys
    for t in parse_rtf_tables(sys.argv[1]):
        print('=== TITLE:', t['title'])
        for r in t['rows']:
            print(r)
        print()
