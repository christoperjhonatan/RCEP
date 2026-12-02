import openpyxl
import xlrd
import csv
import os


class XlrdSheetWrapper:
    """Minimal wrapper so xlrd sheets support the same iter_rows(values_only=True) API."""
    def __init__(self, sheet):
        self.sheet = sheet

    def iter_rows(self, min_row=1, max_row=None, values_only=True):
        nrows = self.sheet.nrows
        end = nrows if max_row is None else min(max_row, nrows)
        for r in range(min_row - 1, end):
            yield tuple(self.sheet.row_values(r))


class XlrdWorkbookWrapper:
    def __init__(self, path):
        self.wb = xlrd.open_workbook(path)

    @property
    def sheetnames(self):
        return self.wb.sheet_names()

    def __getitem__(self, name):
        return XlrdSheetWrapper(self.wb.sheet_by_name(name))

    def close(self):
        pass


def open_workbook_any(path):
    if path.lower().endswith(".xls"):
        return XlrdWorkbookWrapper(path)
    return openpyxl.load_workbook(path, read_only=True, data_only=True)

BASE = r"G:\My Drive\RCEP\RCEP Tariff Schedules"

ASEAN = ["BRN","KHM","IDN","LAO","MYS","MMR","PHL","SGP","THA","VNM"]
ALL15 = ["BRN","KHM","IDN","LAO","MYS","MMR","PHL","SGP","THA","VNM","AUS","CHN","JPN","KOR","NZL"]

# (reporter, filename, list_of_counterparts_this_schedule_applies_to)
FILES = [
    ("AUS", "recp-schedule-of-australia.xlsx", [c for c in ALL15 if c != "AUS"]),
    ("BRN", "recp-schedule-of-brunei-darussalam.xlsx", [c for c in ALL15 if c != "BRN"]),
    ("KHM", "recp-schedule-of-cambodia.xlsx", [c for c in ALL15 if c != "KHM"]),
    ("CHN", "recp-schedule-of-china-for-asean.xls", [c for c in ASEAN if c != "CHN"]),
    ("CHN", "recp-schedule-of-china-for-australia.xls", ["AUS"]),
    ("CHN", "recp-schedule-of-china-for-japan.xls", ["JPN"]),
    ("CHN", "recp-schedule-of-china-for-korea.xls", ["KOR"]),
    ("CHN", "recp-schedule-of-china-for-nz.xls", ["NZL"]),
    ("IDN", "recp-schedule-of-indonesia-for-asean.xlsx", [c for c in ASEAN if c != "IDN"]),
    ("IDN", "recp-schedule-of-indonesia-for-australia.xlsx", ["AUS"]),
    ("IDN", "recp-schedule-of-indonesia-for-china.xlsx", ["CHN"]),
    ("IDN", "recp-schedule-of-indonesia-for-japan.xlsx", ["JPN"]),
    ("IDN", "recp-schedule-of-indonesia-for-korea.xlsx", ["KOR"]),
    ("IDN", "recp-schedule-of-indonesia-for-new-zealand.xlsx", ["NZL"]),
    ("JPN", "recp-schedule-of-japan.xlsx", [c for c in ALL15 if c != "JPN"]),
    ("KOR", "recp-schedule-of-korea-for-asean.xlsx", [c for c in ASEAN if c != "KOR"]),
    ("KOR", "recp-schedule-of-korea-for-australia.xlsx", ["AUS"]),
    ("KOR", "recp-schedule-of-korea-for-china.xlsx", ["CHN"]),
    ("KOR", "recp-schedule-of-korea-for-japan.xlsx", ["JPN"]),
    ("KOR", "recp-schedule-of-korea-for-new-zealand.xlsx", ["NZL"]),
    ("LAO", "recp-schedule-of-lao-pdr.xlsx", [c for c in ALL15 if c != "LAO"]),
    ("MYS", "recp-schedule-of-malaysia.xlsx", [c for c in ALL15 if c != "MYS"]),
    ("MMR", "recp-schedule-of-myanmar.xlsx", [c for c in ALL15 if c != "MMR"]),
    ("NZL", "recp-schedule-of-new-zealand.xlsx", [c for c in ALL15 if c != "NZL"]),
    ("PHL", "recp-schedule-of-philippines-for-common-concession.xlsx", [c for c in ALL15 if c != "PHL"]),
    ("THA", "recp-schedule-of-thailand.xlsx", [c for c in ALL15 if c != "THA"]),
    ("VNM", "recp-schedule-of-vietnam-for-asean.xlsx", [c for c in ASEAN if c != "VNM"]),
    ("VNM", "recp-schedule-of-vietnam-for-australia.xlsx", ["AUS"]),
    ("VNM", "recp-schedule-of-vietnam-for-china.xlsx", ["CHN"]),
    ("VNM", "recp-schedule-of-vietnam-for-japan.xlsx", ["JPN"]),
    ("VNM", "recp-schedule-of-vietnam-for-korea.xlsx", ["KOR"]),
    ("VNM", "recp-schedule-of-vietnam-for-new-zealand.xlsx", ["NZL"]),
]

def norm(v):
    if v is None:
        return ""
    return " ".join(str(v).replace("\n", " ").split()).strip().lower()

def find_header_row(ws, max_scan=15):
    for i, row in enumerate(ws.iter_rows(min_row=1, max_row=max_scan, values_only=True)):
        vals = [norm(v) for v in row]
        if any("base rate" in v for v in vals) and any(v.startswith("year 1") for v in vals):
            return i + 1, row
    return None, None

def to_float(x):
    if x is None:
        return None
    if isinstance(x, (int, float)):
        return float(x)
    s = str(x).strip()
    if s == "" or s.upper() in ("U", "N/A", "-", "TRQ"):
        return None
    if s.lower() == "free":
        return 0.0
    s = s.replace("%", "")
    try:
        return float(s)
    except ValueError:
        return None

results = []
for reporter, fname, counterparts in FILES:
    path = os.path.join(BASE, fname)
    if not os.path.exists(path):
        print("MISSING FILE:", fname)
        continue
    try:
        wb = open_workbook_any(path)
    except Exception as e:
        print("ERROR opening", fname, e)
        continue

    total_cut = 0.0
    total_base = 0.0
    n_lines = 0
    n_free_base = 0

    for sheetname in wb.sheetnames:
        ws = wb[sheetname]
        hdr_idx, hdr_row = find_header_row(ws)
        if hdr_idx is None:
            continue
        base_col = None
        y1_col = None
        for i, v in enumerate(hdr_row):
            nv = norm(v)
            if "base rate" in nv and base_col is None:
                base_col = i
            if nv.startswith("year 1") and y1_col is None:
                y1_col = i
        if base_col is None or y1_col is None:
            continue
        for row in ws.iter_rows(min_row=hdr_idx + 1, values_only=True):
            if base_col >= len(row) or y1_col >= len(row):
                continue
            base = to_float(row[base_col])
            y1 = to_float(row[y1_col])
            if base is None:
                continue
            n_lines += 1
            if base == 0:
                n_free_base += 1
                continue
            if y1 is None:
                # 'U' = unbound/excluded from cut -> treat cut as 0
                y1 = base
            cut = max(0.0, base - y1)
            total_cut += cut
            total_base += base
    wb.close()

    avg_cut_pct = (total_cut / total_base * 100) if total_base > 0 else None
    results.append((reporter, fname, ",".join(counterparts), n_lines, n_free_base, avg_cut_pct))
    print(f"{reporter:4s} {fname:55s} lines={n_lines:6d} free_base={n_free_base:6d} avg_cut%={avg_cut_pct}")

with open(r"C:\Users\chris\RCEP_local\tariff_dose_raw.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["reporter","file","counterparts","n_lines","n_free_base","avg_cut_pct"])
    for r in results:
        w.writerow(r)

print("DONE. Wrote tariff_dose_raw.csv")
