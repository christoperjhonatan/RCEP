# -*- coding: utf-8 -*-
"""Buat 3 gambar event-study (2 dari data trade PPML uncensored/censored --
nilainya identik krn penyensoran hanya mengubah dose_final di sel dgn
preferensi negatif, tdk pernah kena di titik tahun manapun -- dan 1 dari
data FDI Callaway-Sant'Anna) utk disisipkan sblm tabel event-study terkait."""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.font_manager as fm
import pandas as pd
import numpy as np

plt.rcParams["font.family"] = "Times New Roman"
plt.rcParams["font.size"] = 11
plt.rcParams["axes.edgecolor"] = "#444444"
plt.rcParams["axes.linewidth"] = 0.8

NAVY = "#1E3A5F"
GRAY = "#888888"

def event_study_plot(t_rel, coefs, ses, outfile, ylabel, drop_t=None):
    """Format SERAGAM utk ketiga gambar event-study: sumbu-x selalu berupa
    WAKTU RELATIF thd titik dasar (t=0), bukan tahun kalender -- supaya
    Gambar 1-3 dapat dibandingkan langsung scr visual apa adanya."""
    drop_t = drop_t or []
    t_rel = list(t_rel); coefs = list(coefs); ses = list(ses)
    keep = [i for i, t in enumerate(t_rel) if t not in drop_t]
    t_rel = [t_rel[i] for i in keep]
    coefs = [coefs[i] for i in keep]
    ses = [ses[i] for i in keep]
    ci = [1.96 * s for s in ses]

    fig, ax = plt.subplots(figsize=(7.2, 4.0), dpi=200)
    ax.axhline(0, color=GRAY, linewidth=0.9, linestyle="-", zorder=1)
    ax.axvline(0, color=GRAY, linewidth=0.9, linestyle="--", zorder=1)
    ax.errorbar(t_rel, coefs, yerr=ci, fmt="o-", color=NAVY, ecolor=NAVY,
                elinewidth=1.3, capsize=3.5, markersize=5.5, linewidth=1.4, zorder=3)
    ax.set_xticks(t_rel)
    ax.set_xlabel("Waktu relatif thd titik dasar (t)")
    ax.set_ylabel(ylabel)
    ax.text(0, ax.get_ylim()[1]*0.92, " t = 0 (titik dasar)", color=GRAY, fontsize=9, va="top")
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.grid(axis="y", color="#DDDDDD", linewidth=0.6, zorder=0)
    fig.tight_layout()
    fig.savefig(outfile, bbox_inches="tight")
    plt.close(fig)
    print("saved", outfile)


# --- 1 & 2: Trade event study (uncensored & censored -- nilai identik) ---
# sumbu-x dikonversi ke waktu relatif thd 2022 (t=year-2022) spy format sama
# dgn Gambar 3 (FDI, yg sumbu-x aslinya sdh relatif thd tahun perlakuan)
years = [2016, 2017, 2018, 2019, 2020, 2021, 2022, 2023, 2024, 2025]
t_rel_trade = [y - 2022 for y in years]
coefs = [0.00869, -0.0000556, -0.00127, 0.00518, 0.00141, 0.00229, 0.0, 0.00547, 0.00436, 0.0]
ses   = [0.0115,  0.00838,    0.00668,  0.00746, 0.00622, 0.00656, 0.0, 0.00584, 0.00521, 0.0]
# t=+3 (thn 2025) = kategori terisap/omitted (koefisien & SE persis 0) -> bukan estimasi asli, dibuang dari plot
event_study_plot(t_rel_trade, coefs, ses,
    outfile="fig_event_trade_unc.png",
    ylabel="Koefisien interaksi dosis x tahun",
    drop_t=[3])

event_study_plot(t_rel_trade, coefs, ses,
    outfile="fig_event_trade_cen.png",
    ylabel="Koefisien interaksi dosis x tahun",
    drop_t=[3])

# --- 3: FDI dynamic event study (Callaway-Sant'Anna, Tm5..Tp2) ---
ev = pd.read_stata("fdi_pooled_event.dta")
dyn = ev[ev["label"].str.match(r"^T[mp]\d$")].copy()
order = {"Tm5": -5, "Tm4": -4, "Tm3": -3, "Tm2": -2, "Tm1": -1, "Tp0": 0, "Tp1": 1, "Tp2": 2}
dyn["t_rel"] = dyn["label"].map(order)
dyn = dyn.sort_values("t_rel")
event_study_plot(dyn["t_rel"].tolist(), dyn["coef"].tolist(), dyn["se"].tolist(),
    outfile="fig_event_fdi.png",
    ylabel="Koefisien ATT dinamis (asinh FDI)")
