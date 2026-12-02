*==============================================================================
* ANALISIS DAMPAK RCEP TERHADAP FDI INWARD -- 15 negara RCEP
* Do-file TUNGGAL, end-to-end: import data mentah -> panel -> Callaway &
* Sant'Anna staggered DiD -> dose-response tarif riil -> robustness FE 3-arah
* -> efek per negara -> dekomposisi ekuitas vs utang -> kompilasi tabel bersih
* utk dipakai langsung oleh build_full_report.py.
*
* Sumber data:
*   - FDI    : IMF DIP (formerly CDIS), download manual dari data.imf.org,
*              disimpan di Downloads (lihat PART 0 & PART 1)
*   - RTA/FTA: Mario Larch's Regional Trade Agreements Database (BUKAN
*              penanda RCEP -- RCEP tdk tercatat di database ini, dipakai
*              hanya sbg kontrol FTA lain yg sdh ada sblm RCEP)
*   - Gravity: CEPII Gravity_V202211.dta (jarak, contiguity, bahasa, GDP, dll)
*   - Tarif  : rcep15_MASTER_LONG.dta (staging tarif RCEP HS6 x tahun x
*              pasangan negara -- basis "dose" kontinu, sama logika dgn
*              dose_unc/dose_cen di analysis_trade_final.do)
*
* CATATAN: tanggal efektif RCEP Filipina & Myanmar sdh dikonfirmasi via
*          dokumen resmi General Notes RCEP (folder "RCEP Tariff Schedules")
*          -- semua negara efektif 2022 atau 2023, TIDAK ADA yg 2024.
*
* Isi:
*   PART 0  -- Import mentah IMF DIP, SEMUA indikator (dipakai khusus utk
*              dekomposisi ekuitas/utang di PART 11)
*   PART 1  -- Import & dedup FDI mentah, indikator TOTAL saja
*   PART 2  -- Variabel treatment RCEP per negara (staggered timing)
*   PART 3  -- RTA/FTA (kontrol) + Gravity controls
*   PART 4  -- Dose kontinu: pengurangan tarif RCEP riil
*   PART 5  -- Bangun panel gabungan penuh (FDI + RTA + Gravity)
*   PART 6  -- Struktur panel csdid (treatment staggered per pasangan + dose)
*   PART 7  -- Uji parallel trends
*   PART 8  -- Estimasi utama ATT (Callaway-Sant'Anna) + event-study dinamis
*   PART 9  -- Dose-response + robustness FE tiga arah
*   PART 10 -- Efek per negara (reporter)
*   PART 11 -- Dekomposisi ekuitas vs utang (pooled + Indonesia)
*   PART 12 -- Kompilasi tabel bersih (fdi_pooled_att/event, equity_debt_summary)
*==============================================================================
clear all
set more off
set type double
* Folder kerja: letakkan keempat file data (lihat README) di folder ini.
* Ubah path di bawah sesuai komputer Anda.
global WORK   "C:\Users\chris\RCEP_local"
cd "$WORK"
capture log close
log using "analysis_fdi_final.log", replace text

local rcep15 "BRN KHM IDN LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"

capture ssc install csdid
capture ssc install drdid

*##############################################################################
* PART 0 -- Import mentah IMF DIP, SEMUA indikator (utk dekomposisi ekuitas/
*           utang di PART 11 -- indikator debt INWD_D_NETLA_FL_ALL cuma ada
*           di sini, krn PART 1 di bawah langsung memfilter ke indikator TOTAL)
*##############################################################################
di as txt "############################################################"
di as txt "# PART 0 -- Import mentah IMF DIP (semua indikator)"
di as txt "############################################################"

di as txt "=== Import raw CSV dari IMF DIP (data.imf.org) ==="
import delimited "dataset_2026-09-15T12_33_51.315651810Z_DEFAULT_INTEGRATION_IMF.STA_DIP_12.0.1.csv", ///
    clear varnames(1) case(preserve) stringcols(_all) encoding("utf-8")
di as txt "N (raw, wide) = " _N

gen str20 reporter        = ""
gen str20 dvt              = ""
gen str40 indicator_code   = ""
gen str20 counterpart      = ""
gen str5  freq              = ""
split SERIES_CODE, parse(".") gen(sc_part)
replace reporter       = sc_part1
replace dvt              = sc_part2
replace indicator_code   = sc_part3
replace counterpart      = sc_part4
replace freq              = sc_part5
drop sc_part*

gen byte reporter_is_rcep15 = 0
foreach c of local rcep15 {
    replace reporter_is_rcep15 = 1 if reporter == "`c'"
}
keep if reporter_is_rcep15 == 1
drop reporter_is_rcep15
di as txt "N (setelah filter reporter = 15 RCEP) = " _N

rename (v4 v5 v6 v7 v8 v9 v10 v11) (y2017 y2018 y2019 y2020 y2021 y2022 y2023 y2024)
gen long obsid = _n
reshape long y, i(obsid) j(year)
rename y value
destring value, replace force
drop obsid

label var reporter       "Negara pelapor (reporting economy, ISO3)"
label var dvt              "Derived variable type"
label var indicator_code   "Kode indikator DIP (arah + instrumen)"
label var counterpart      "Negara mitra/counterpart"
label var freq              "Frekuensi (A=annual)"
label var year              "Tahun"
label var value              "Nilai posisi investasi langsung (juta USD)"

order reporter counterpart year indicator_code dvt freq value
compress
save "fdi_dip_rcep15.dta", replace
di as txt "N final (long) = " _N

*##############################################################################
* PART 1 -- Import & dedup data FDI mentah, indikator TOTAL saja
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 1 -- Import & dedup FDI (indikator TOTAL)"
di as txt "############################################################"

use "fdi_dip_rcep15.dta", clear
keep if indicator_code == "INWD_D_NETLA_FALL_ALL"
keep reporter counterpart dvt year value
rename value fdi_inward_musd

di as txt "=== Dedup: prioritas dvt==O (data langsung), fallback SCC (data cermin) ==="
gen byte prio = (dvt == "O")
gsort reporter counterpart year -prio
by reporter counterpart year: keep if _n == 1
drop prio dvt
duplicates report reporter counterpart year
di as txt "N (setelah dedup) = " _N

label var fdi_inward_musd "Posisi FDI inward total (juta USD); prioritas data langsung, fallback data cermin"
save "fdi_inward_total_rcep15.dta", replace

*##############################################################################
* PART 2 -- Variabel treatment RCEP per negara (staggered timing)
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 2 -- Treatment year RCEP per negara"
di as txt "############################################################"
di as txt "Tanggal efektif dikonfirmasi via General Notes resmi RCEP di folder"
di as txt "'RCEP Tariff Schedules' -- semua negara 2022 atau 2023, TIDAK ADA 2024."

clear
input str3 iso3 str10 effective_date
"BRN" "2022-01-01"
"KHM" "2022-01-01"
"LAO" "2022-01-01"
"SGP" "2022-01-01"
"THA" "2022-01-01"
"VNM" "2022-01-01"
"AUS" "2022-01-01"
"CHN" "2022-01-01"
"JPN" "2022-01-01"
"NZL" "2022-01-01"
"KOR" "2022-02-01"
"MYS" "2022-03-18"
"IDN" "2023-01-02"
"PHL" "2023-06-02"
"MMR" "2023-01-02"
end

gen date_eff = date(effective_date, "YMD")
format date_eff %td
gen year_eff = year(date_eff)
gen month_eff = month(date_eff)
gen treatment_year = year_eff
replace treatment_year = year_eff + 1 if month_eff > 6
list iso3 effective_date treatment_year, sep(0)

rename iso3 reporter
keep reporter treatment_year effective_date
save "rcep_treatment_year.dta", replace

di as txt ""
di as txt "=== Tempelkan treatment_year ke data FDI ==="
use "fdi_inward_total_rcep15.dta", clear
merge m:1 reporter using "rcep_treatment_year.dta", keepusing(treatment_year)
tab _merge
drop _merge

gen byte post_rcep = (year >= treatment_year)
gen int event_time  = year - treatment_year
label var treatment_year "Tahun RCEP mulai berlaku efektif bagi reporter"
label var post_rcep      "1 jika tahun ini >= tahun RCEP efektif bagi reporter"
label var event_time     "Tahun relatif thd RCEP efektif (0 = tahun treatment)"
order reporter counterpart year treatment_year post_rcep event_time fdi_inward_musd
sort reporter counterpart year
save "fdi_inward_total_rcep15_treat.dta", replace
di as txt "N = " _N

*##############################################################################
* PART 3 -- RTA/FTA (kontrol FTA lain, BUKAN penanda RCEP) + Gravity controls
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 3 -- RTA (kontrol) + Gravity controls"
di as txt "############################################################"

di as txt "=== 3a. RTA DATA -> filter reporter=RCEP15 (counterpart semua negara) ==="
use "RTA DATA.dta", clear
gen byte imp_is_rcep = 0
foreach c of local rcep15 {
    replace imp_is_rcep = 1 if importer == "`c'"
}
keep if imp_is_rcep == 1 & year >= 2010
drop imp_is_rcep
rename (exporter importer) (counterpart reporter)
save "rta_rcep15.dta", replace
di as txt "N = " _N

di as txt ""
di as txt "=== 3b. Gravity: copy lokal Gravity_V202211.dta HARUS sdh ada di folder ini ==="
di as txt "    (file 1.4GB -- kalau blm ada, copy dulu manual dari G:\...\Ex Ante\Datasets\)"
capture confirm file "Gravity_V202211_local.dta"
if _rc {
    di as error "Gravity_V202211_local.dta tdk ditemukan -- copy dulu dari:"
    di as error "G:\.shortcut-targets-by-id\...\Handover RCEP\Ex Ante\Datasets\Gravity_V202211.dta"
    error 601
}
use "Gravity_V202211_local.dta", clear
gen byte d_is_rcep = 0
foreach c of local rcep15 {
    replace d_is_rcep = 1 if iso3_d == "`c'"
}
keep if d_is_rcep == 1 & year >= 2010
drop d_is_rcep
* atasi duplikat country_id (mis. IDN.1 vs IDN.2 -- split historis CEPII)
gen int _miss_score = missing(gdp_o) + missing(gdp_d) + missing(distw_harmonic) ///
                      + missing(contig) + missing(comlang_off)
bysort iso3_o iso3_d year (_miss_score): keep if _n == 1
drop _miss_score
keep iso3_o iso3_d year distw_harmonic contig comlang_off comlang_ethno ///
     col_dep_ever comcol gdp_o gdp_d gdpcap_o gdpcap_d wto_o wto_d eu_o eu_d
save "Gravity_rcep15_clean.dta", replace
di as txt "N = " _N

*##############################################################################
* PART 4 -- Dose kontinu: pengurangan tarif RCEP riil (dari master trade panel)
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 4 -- Dose kontinu dari rcep15_MASTER_LONG.dta (tarif riil)"
di as txt "############################################################"
di as txt "    (sama logika dgn dose_unc/dose_cen di analysis_trade_final.do:"
di as txt "     margin preferensi = baseline tarif (AHS/MFN) - rcep_staged)"

capture confirm file "rcep15_MASTER_LONG.dta"
if _rc {
    di as error "rcep15_MASTER_LONG.dta tdk ditemukan di folder ini."
    error 601
}
use home_iso3 partner_iso3 hs6 year mfn ahs rcep_staged using "rcep15_MASTER_LONG.dta", clear
gen byte partner_is_rcep15 = 0
foreach c of local rcep15 {
    replace partner_is_rcep15 = 1 if partner_iso3 == "`c'"
}
keep if partner_is_rcep15 == 1
drop partner_is_rcep15

gen double baseline_tariff = ahs
replace baseline_tariff = mfn if missing(baseline_tariff)
gen double pref_margin = baseline_tariff - rcep_staged
replace pref_margin = 0 if pref_margin < 0
replace pref_margin = . if missing(baseline_tariff) | missing(rcep_staged)

collapse (mean) pref_margin baseline_tariff rcep_staged (count) n_hs6=pref_margin, ///
    by(home_iso3 partner_iso3 year)
rename (home_iso3 partner_iso3) (counterpart reporter)
label var pref_margin "Rata2 margin preferensi RCEP (baseline tarif - rcep_staged), lintas HS6"
save "tariff_dose_from_master.dta", replace
di as txt "N = " _N

*##############################################################################
* PART 5 -- Bangun panel gabungan penuh (FDI + RTA + Gravity)
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 5 -- Panel gabungan (FDI + RTA + Gravity)"
di as txt "############################################################"
use "fdi_inward_total_rcep15_treat.dta", clear
di as txt "N awal = " _N

merge m:1 reporter counterpart year using "rta_rcep15.dta", keepusing(rta fta psa eia)
tab _merge
drop if _merge == 2
drop _merge

rename (reporter counterpart) (iso3_d iso3_o)
merge m:1 iso3_o iso3_d year using "Gravity_rcep15_clean.dta"
tab _merge
drop if _merge == 2
drop _merge
rename (iso3_o iso3_d) (counterpart reporter)

order reporter counterpart year fdi_inward_musd rta fta psa eia ///
      distw_harmonic contig comlang_off comlang_ethno col_dep_ever comcol ///
      gdp_o gdp_d gdpcap_o gdpcap_d wto_o wto_d eu_o eu_d
compress
save "fdi_panel_rcep15_full.dta", replace
di as txt "N = " _N

*##############################################################################
* PART 6 -- Struktur panel utk csdid: treatment staggered per PASANGAN + dose
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 6 -- Struktur panel csdid (treatment staggered per pasangan)"
di as txt "############################################################"
di as txt "    treated pair : reporter DAN counterpart sama2 RCEP ->"
di as txt "                    pair_treat_year = max(treatment_year kedua pihak)"
di as txt "    control pair : counterpart BUKAN RCEP -> never-treated"

gen byte counterpart_is_rcep = 0
foreach c of local rcep15 {
    replace counterpart_is_rcep = 1 if counterpart == "`c'"
}

preserve
    use "rcep_treatment_year.dta", clear
    rename (reporter treatment_year) (counterpart counterpart_treat_year)
    tempfile ctreat
    save `ctreat'
restore
merge m:1 counterpart using `ctreat', keepusing(counterpart_treat_year)
tab _merge
drop if _merge == 2
drop _merge

gen int pair_treat_year = .
replace pair_treat_year = max(treatment_year, counterpart_treat_year) if counterpart_is_rcep == 1
replace pair_treat_year = 0 if counterpart_is_rcep == 0
label var pair_treat_year "Tahun RCEP efektif bagi PASANGAN ini (0=never-treated/control)"

* --- dose = margin preferensi tarif riil di tahun treatment pasangan itu ---
merge m:1 reporter counterpart year using "tariff_dose_from_master.dta", keepusing(pref_margin n_hs6)
tab _merge
drop if _merge == 2
drop _merge

bysort reporter counterpart: egen double dose_at_treat = total(pref_margin * (year==pair_treat_year)), missing
bysort reporter counterpart: egen double dose_avg = mean(pref_margin)
gen double dose = dose_at_treat
replace dose = dose_avg if missing(dose) & counterpart_is_rcep==1
replace dose = . if counterpart_is_rcep == 0
drop dose_at_treat dose_avg n_hs6 pref_margin
label var dose "Dose: rata2 pengurangan tarif RCEP (poin persentase, AHS/MFN - rcep_staged)"

gen double ihs_fdi = asinh(fdi_inward_musd)
label var ihs_fdi "asinh(fdi_inward_musd) -- tahan nilai negatif/nol"

egen long pair_id = group(reporter counterpart)
xtset pair_id year

di as txt ""
di as txt "--- Distribusi pair_treat_year ---"
preserve
    bysort reporter counterpart (year): keep if _n==1
    tab pair_treat_year
restore

save "fdi_panel_csdid.dta", replace
di as txt "N = " _N

*##############################################################################
* PART 7 -- UJI PARALLEL TRENDS (Callaway-Sant'Anna, notyet-treated control)
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 7 -- Uji Parallel Trends"
di as txt "############################################################"
csdid ihs_fdi, ivar(pair_id) time(year) gvar(pair_treat_year) notyet
estat event
di as txt "=== Pre_avg p-value di atas: p>0.05 -> parallel trends TIDAK ditolak ==="

*##############################################################################
* PART 8 -- ESTIMASI UTAMA: ATT staggered + event-study dinamis
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 8 -- Estimasi utama ATT (Callaway-Sant'Anna)"
di as txt "############################################################"
csdid ihs_fdi, ivar(pair_id) time(year) gvar(pair_treat_year) notyet
estat simple
estat event
estat group

*##############################################################################
* PART 9 -- DOSE-RESPONSE + ROBUSTNESS: FE tiga arah (pair + reporter#tahun +
*           counterpart#tahun) -- analog fe_pm/fe_py/fe_my di analisis trade,
*           menyerap guncangan makro spesifik negara-tahun (mis. perlambatan
*           China 2022, pengetatan moneter global) dari KEDUA sisi
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 9 -- Dose-response & robustness FE tiga arah"
di as txt "############################################################"
gen byte pair_post = (pair_treat_year > 0 & year >= pair_treat_year)
gen double pair_post_dose = pair_post * dose

capture erase "fdi_dose_response.rtf"

di as txt "--- (9a) Baseline: FE pair + tahun ---"
reghdfe ihs_fdi pair_post pair_post_dose, absorb(pair_id year) vce(cluster reporter)
outreg2 using "fdi_dose_response.rtf", replace word ///
    ctitle(9a - Baseline FE pair+tahun) ///
    addstat(R-squared, e(r2), N obs, e(N)) ///
    addtext(FE pasangan, YES, FE tahun, YES, FE reporter x tahun, NO, FE counterpart x tahun, NO) ///
    title(FDI: Dose-response RCEP - baseline vs robustness FE tiga arah)

di as txt ""
di as txt "--- (9b) ROBUSTNESS: FE tiga arah (pair + reporter#tahun + counterpart#tahun) ---"
encode reporter, gen(reporter_id)
encode counterpart, gen(counterpart_id)
reghdfe ihs_fdi pair_post pair_post_dose, ///
    absorb(pair_id reporter_id#year counterpart_id#year) vce(cluster reporter)
outreg2 using "fdi_dose_response.rtf", append word ///
    ctitle(9b - Robustness FE tiga arah) ///
    addstat(R-squared, e(r2), N obs, e(N)) ///
    addtext(FE pasangan, YES, FE tahun, NO, FE reporter x tahun, YES, FE counterpart x tahun, YES)

di as txt ""
di as txt "--- (9c) ROBUSTNESS ATT pooled (pair_post saja) dgn FE tiga arah, sampel penuh ---"
reghdfe ihs_fdi pair_post, ///
    absorb(pair_id reporter_id#year counterpart_id#year) vce(cluster reporter)
outreg2 using "fdi_dose_response.rtf", append word ///
    ctitle(9c - ATT pooled, sampel penuh) ///
    addstat(R-squared, e(r2), N obs, e(N)) ///
    addtext(FE pasangan, YES, FE tahun, NO, FE reporter x tahun, YES, FE counterpart x tahun, YES)
di as txt ""
di as txt "Interpretasi (9a) vs (9c): kalau efek pair_post MENGECIL/HILANG stlh FE tiga"
di as txt "arah ditambahkan -> indikasi kuat ATT pooled di PART 8 terkontaminasi"
di as txt "guncangan makro negara-tahun (bukan efek RCEP murni)."

*##############################################################################
* PART 10 -- EFEK PER NEGARA (reporter): loop csdid utk tiap 15 negara RCEP
*##############################################################################
di as txt ""
di as txt "############################################################"
di as txt "# PART 10 -- Efek per negara"
di as txt "############################################################"
tempname results
postfile `results' str3 reporter double att double se double p long n_treated_pairs long n_control_pairs ///
    using "fdi_did_per_country.dta", replace

foreach r of local rcep15 {
    di as txt ""
    di as txt "=== Reporter: `r' ==="
    quietly count if reporter == "`r'" & pair_treat_year > 0
    local n_t = r(N)
    quietly count if reporter == "`r'" & pair_treat_year == 0
    local n_c = r(N)

    if `n_t' < 20 {
        di as txt "  -- dilewati: observasi treated terlalu sedikit (N=`n_t')"
        post `results' ("`r'") (.) (.) (.) (`n_t') (`n_c')
        continue
    }
    capture csdid ihs_fdi if reporter == "`r'", ivar(pair_id) time(year) gvar(pair_treat_year) notyet
    if _rc {
        di as txt "  -- csdid gagal utk `r'"
        post `results' ("`r'") (.) (.) (.) (`n_t') (`n_c')
        continue
    }
    quietly estat simple
    matrix S = r(table)
    local b  = S[1,1]
    local se = S[2,1]
    local pv = S[4,1]
    di as txt "  ATT = " %6.3f `b' "   SE = " %6.3f `se' "   p = " %5.3f `pv'
    post `results' ("`r'") (`b') (`se') (`pv') (`n_t') (`n_c')
}
postclose `results'

di as txt ""
di as txt "=== Ringkasan ATT per negara ==="
preserve
    use "fdi_did_per_country.dta", clear
    gen str1 sig = ""
    replace sig = "*" if p < .1
    replace sig = "**" if p < .05
    replace sig = "***" if p < .01
    gsort -att
    list reporter att se p sig n_treated_pairs n_control_pairs, sep(0) noobs
    export excel using "fdi_did_per_country.xlsx", firstrow(variables) replace
restore

*==============================================================================
* PART 11 -- Dekomposisi EKUITAS vs UTANG utk FDI inward -- pakai indikator
* DIP yg tersedia:
*   INWD_D_NETLA_FALL_ALL = total (semua instrumen)  -- sdh dipakai PART 1
*   INWD_D_NETLA_FL_ALL   = instrumen UTANG (loans/debt) saja, semua entitas
*   EKUITAS = TOTAL - UTANG (turunan, krn tdk ada kode ekuitas murni di data)
*==============================================================================
di as txt ""
di as txt "############################################################"
di as txt "# PART 11 -- Dekomposisi ekuitas vs utang"
di as txt "############################################################"

di as txt "=== Ambil indikator debt (INWD_D_NETLA_FL_ALL), dedup sama spt total ==="
use "fdi_dip_rcep15.dta", clear
keep if indicator_code == "INWD_D_NETLA_FL_ALL"
keep reporter counterpart year dvt value

gen byte prio = (dvt == "O")
gsort reporter counterpart year -prio
by reporter counterpart year: keep if _n == 1
drop prio dvt
rename value fdi_debt_musd
label var fdi_debt_musd "Posisi FDI inward -- instrumen UTANG/loan saja (juta USD)"
save "fdi_debt_rcep15.dta", replace
di as txt "N (debt) = " _N

di as txt ""
di as txt "=== Gabungkan total + debt, hitung equity = total - debt ==="
use "fdi_inward_total_rcep15.dta", clear
merge 1:1 reporter counterpart year using "fdi_debt_rcep15.dta"
tab _merge
* simpan baris yg py TOTAL (utama), debt boleh missing (anggap 0 kalau tdk dilaporkan)
keep if _merge != 2
drop _merge
replace fdi_debt_musd = 0 if missing(fdi_debt_musd) & !missing(fdi_inward_musd)
gen double fdi_equity_musd = fdi_inward_musd - fdi_debt_musd
label var fdi_equity_musd "Posisi FDI inward -- EKUITAS (turunan: total - debt), juta USD"

di as txt ""
di as txt "--- Cek kewajaran: berapa % baris dgn equity negatif (disinvestasi/aneh)? ---"
count if !missing(fdi_equity_musd)
count if fdi_equity_musd < 0 & !missing(fdi_equity_musd)

merge m:1 reporter using "rcep_treatment_year.dta", keepusing(treatment_year)
drop if _merge == 2
drop _merge
gen byte post_rcep = (year >= treatment_year)
gen int event_time  = year - treatment_year

order reporter counterpart year treatment_year post_rcep event_time ///
      fdi_inward_musd fdi_debt_musd fdi_equity_musd
sort reporter counterpart year
save "fdi_inward_equity_debt_rcep15.dta", replace
di as txt "N final = " _N

di as txt ""
di as txt "=== Tempelkan equity/debt ke fdi_panel_csdid.dta ==="
use "fdi_panel_csdid.dta", clear
merge 1:1 reporter counterpart year using "fdi_inward_equity_debt_rcep15.dta", ///
    keepusing(fdi_debt_musd fdi_equity_musd)
tab _merge
drop if _merge == 2
drop _merge

gen double ihs_fdi_debt   = asinh(fdi_debt_musd)
gen double ihs_fdi_equity = asinh(fdi_equity_musd)
label var ihs_fdi_debt   "asinh(fdi_debt_musd)"
label var ihs_fdi_equity "asinh(fdi_equity_musd)"

save "fdi_panel_csdid_equitydebt.dta", replace
di as txt "N = " _N

di as txt ""
di as txt "############################################################"
di as txt "# ATT pooled -- EKUITAS"
di as txt "############################################################"
csdid ihs_fdi_equity, ivar(pair_id) time(year) gvar(pair_treat_year) notyet
estat simple
estat event

di as txt ""
di as txt "############################################################"
di as txt "# ATT pooled -- UTANG (debt)"
di as txt "############################################################"
csdid ihs_fdi_debt, ivar(pair_id) time(year) gvar(pair_treat_year) notyet
estat simple
estat event

di as txt ""
di as txt "############################################################"
di as txt "# INDONESIA SAJA -- ekuitas vs utang"
di as txt "############################################################"

di as txt "--- Indonesia: EKUITAS ---"
quietly count if reporter=="IDN" & pair_treat_year>0
di as txt "N pasangan treated = " r(N)
capture noisily csdid ihs_fdi_equity if reporter=="IDN", ivar(pair_id) time(year) gvar(pair_treat_year) notyet
if !_rc {
    estat simple
}

di as txt ""
di as txt "--- Indonesia: UTANG ---"
capture noisily csdid ihs_fdi_debt if reporter=="IDN", ivar(pair_id) time(year) gvar(pair_treat_year) notyet
if !_rc {
    estat simple
}

di as txt ""
di as txt "--- Indonesia: TOTAL (pembanding, sdh pernah dihitung sblmnya) ---"
capture noisily csdid ihs_fdi if reporter=="IDN", ivar(pair_id) time(year) gvar(pair_treat_year) notyet
if !_rc {
    estat simple
}

*==============================================================================
* PART 12 -- Kompilasi tabel bersih (postfile, bukan diketik manual) utk
* dipakai langsung oleh jtable() di build_full_report.py.
*==============================================================================
di as txt ""
di as txt "############################################################"
di as txt "# PART 12 -- Kompilasi tabel bersih (ATT pooled, event study, equity/debt)"
di as txt "############################################################"

use "fdi_panel_csdid.dta", clear
csdid ihs_fdi, ivar(pair_id) time(year) gvar(pair_treat_year) notyet

* --- simpan ATT keseluruhan (estat simple) ---
quietly estat simple
matrix S = r(table)
tempname res1
postfile `res1' str20 label double coef double se double p using "fdi_pooled_att.dta", replace
post `res1' ("ATT keseluruhan") (S[1,1]) (S[2,1]) (S[4,1])
postclose `res1'

* --- simpan event study (estat event): Pre_avg, Post_avg, Tm5..Tm1, Tp0..Tp2 ---
quietly estat event
matrix E = r(table)
local enames : colnames E
tempname res2
postfile `res2' str20 label double coef double se double p using "fdi_pooled_event.dta", replace
local i = 1
foreach nm of local enames {
    post `res2' ("`nm'") (E[1,`i']) (E[2,`i']) (E[4,`i'])
    local i = `i' + 1
}
postclose `res2'

di as txt "=== fdi_pooled_att.dta & fdi_pooled_event.dta tersimpan ==="
preserve
    use "fdi_pooled_att.dta", clear
    list
    use "fdi_pooled_event.dta", clear
    list
restore

use "fdi_panel_csdid_equitydebt.dta", clear

tempname res3
postfile `res3' str20 sampel str20 jenis double att double se double p using "fdi_equity_debt_summary.dta", replace

foreach samp in "pooled" "IDN" {
    if "`samp'" == "pooled" {
        local cond ""
    }
    else {
        local cond `"if reporter=="IDN""'
    }

    foreach jenis in "equity" "debt" "total" {
        if "`jenis'" == "equity" local yvar ihs_fdi_equity
        if "`jenis'" == "debt"   local yvar ihs_fdi_debt
        if "`jenis'" == "total"  local yvar ihs_fdi

        capture noisily csdid `yvar' `cond', ivar(pair_id) time(year) gvar(pair_treat_year) notyet
        if _rc {
            post `res3' ("`samp'") ("`jenis'") (.) (.) (.)
            continue
        }
        quietly estat simple
        matrix S2 = r(table)
        post `res3' ("`samp'") ("`jenis'") (S2[1,1]) (S2[2,1]) (S2[4,1])
    }
}
postclose `res3'

di as txt ""
di as txt "=== fdi_equity_debt_summary.dta tersimpan ==="
preserve
    use "fdi_equity_debt_summary.dta", clear
    list
restore

di as txt ""
di as txt "############################################################"
di as txt "# SELESAI: analysis_fdi_final.do"
di as txt "############################################################"
log close
