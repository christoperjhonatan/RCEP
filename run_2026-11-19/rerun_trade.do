*==============================================================================
* RERUN 2026-11-19 -- data tarif diperbarui (Thailand + Jepang 3 jadwal)
* Turunan dari analysis_trade_final.do: Part 1 (build panel), Part 5 (tabel
* utama + margin), kontras/Wald, Part 4 (HS2, takterensor saja).
* Part 2 (SDID) & Part 3b dilewati: tidak bergantung pada tarif.
*==============================================================================
clear all
set more off
set type double

cd "C:\Users\chris\RCEP_local\run_2026-11-19"
capture log close
log using "rerun_main.log", replace text
global TREAT_YEAR = 2023
global REF_YEAR   = 2022
local rcep14 "BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"
local rcep15 "IDN BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"
use "rcep15_MASTER_LONG.dta", clear
keep if home_iso3=="IDN" & flow=="X"
di as txt "IDN raw export rows: " _N

preserve
    keep partner_iso3 hs6 year ahs mfn rcep_staged rcep_day_one rcep_end tariff_flag
    tempfile tref
    save `tref'
restore
drop ahs mfn rcep_staged rcep_day_one rcep_end tariff_flag

fillin hs6 partner_iso3 year
replace value_usd = 0 if _fillin==1
rename value_usd exports
drop _fillin
di as txt "grid rows (zero-filled): " _N

merge m:1 partner_iso3 hs6 year using `tref', nogen

bysort hs6 partner_iso3 (year): replace ahs = ahs[_n-1] if missing(ahs) & _n>1
bysort hs6 partner_iso3 (year): replace mfn = mfn[_n-1] if missing(mfn) & _n>1

gen byte is_rcep = 0
foreach c of local rcep14 {
    replace is_rcep = 1 if partner_iso3=="`c'"
}
gen double comp = ahs
replace comp = mfn if missing(comp)

gen double delta_raw = comp - rcep_staged
replace delta_raw = 0 if missing(delta_raw)
replace delta_raw = 0 if !(is_rcep==1 & year>=$TREAT_YEAR)
gen double dose_cen = max(delta_raw,0)
gen double dose_unc = delta_raw * is_rcep * (year>=$TREAT_YEAR)

egen fe_pm = group(hs6 partner_iso3)
egen fe_py = group(hs6 year)
egen fe_my = group(partner_iso3 year)

compress
save "idn_panel_from_master.dta", replace
use "idn_panel_from_master.dta", clear

*------------------------------------------------------------------------
* MAIN (uncensored): PPML utama + event study uncensored
*------------------------------------------------------------------------
capture erase "ppml_main_uncensored.rtf"

di as txt "=== MAIN: PPML utama -- takterensor ==="
ppmlhdfe exports dose_unc, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
outreg2 using "ppml_main_uncensored.rtf", replace word ///
    ctitle(PPML utama - takterensor) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    title(Dampak RCEP thd ekspor Indonesia HS6 - PPML utama (dosis takterensor)) ///
    keep(dose_unc)

bysort fe_pm (year): egen dose_final_unc = max(dose_unc)
di as txt "=== MAIN: Event study -- takterensor ==="
ppmlhdfe exports c.dose_final_unc#ib${REF_YEAR}.year, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
outreg2 using "ppml_main_uncensored.rtf", append word ///
    ctitle(Event study - takterensor) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES)

di as txt "=== KONTRAS vs 2022 + Wald gabungan pra-treatment ==="
foreach y in 2016 2017 2018 2019 2020 2021 2023 2024 2025 {
    di as txt "--- `y' vs 2022 ---"
    lincom `y'.year#c.dose_final_unc - 2022.year#c.dose_final_unc
}
test (2016.year#c.dose_final_unc = 2022.year#c.dose_final_unc) ///
     (2017.year#c.dose_final_unc = 2022.year#c.dose_final_unc) ///
     (2018.year#c.dose_final_unc = 2022.year#c.dose_final_unc) ///
     (2019.year#c.dose_final_unc = 2022.year#c.dose_final_unc) ///
     (2020.year#c.dose_final_unc = 2022.year#c.dose_final_unc) ///
     (2021.year#c.dose_final_unc = 2022.year#c.dose_final_unc)

*------------------------------------------------------------------------
* ROBUSTNESS (censored): PPML robustness + event study censored
*------------------------------------------------------------------------
capture erase "ppml_robustness_censored.rtf"

di as txt "=== ROBUSTNESS: PPML -- tersensor ==="
ppmlhdfe exports dose_cen, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
outreg2 using "ppml_robustness_censored.rtf", replace word ///
    ctitle(PPML robustness - tersensor) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    title(Dampak RCEP thd ekspor Indonesia HS6 - robustness (dosis tersensor)) ///
    keep(dose_cen)

bysort fe_pm (year): egen dose_final_cen = max(dose_cen)
di as txt "=== ROBUSTNESS: Event study -- tersensor ==="
ppmlhdfe exports c.dose_final_cen#ib${REF_YEAR}.year, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
outreg2 using "ppml_robustness_censored.rtf", append word ///
    ctitle(Event study - tersensor) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES)

*------------------------------------------------------------------------
* MAIN (uncensored): extensive + intensive margin
*------------------------------------------------------------------------
capture erase "margins_main_uncensored.rtf"
gen byte has_trade = (exports>0)
gen double log_exports = ln(exports) if exports>0

di as txt "=== MAIN: Extensive margin -- dose_unc ==="
reghdfe has_trade dose_unc, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_main_uncensored.rtf", replace word ///
    ctitle(Extensive - dose_unc) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    title(Dekomposisi Intensive vs Extensive Margin - Indonesia HS6 (takterensor))

di as txt "=== MAIN: Intensive margin -- dose_unc ==="
reghdfe log_exports dose_unc if exports>0, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_main_uncensored.rtf", append word ///
    ctitle(Intensive - dose_unc) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES)

*------------------------------------------------------------------------
* ROBUSTNESS (censored): extensive + intensive margin
*------------------------------------------------------------------------
capture erase "margins_robustness_censored.rtf"

di as txt "=== ROBUSTNESS: Extensive margin -- dose_cen ==="
reghdfe has_trade dose_cen, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_robustness_censored.rtf", replace word ///
    ctitle(Extensive - dose_cen) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    title(Dekomposisi Intensive vs Extensive Margin - Indonesia HS6 (tersensor))

di as txt "=== ROBUSTNESS: Intensive margin -- dose_cen ==="
reghdfe log_exports dose_cen if exports>0, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_robustness_censored.rtf", append word ///
    ctitle(Intensive - dose_cen) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES)

di as txt ""
di as txt "############################################################"
di as txt "# SELESAI: analysis_trade_final.do"
di as txt "############################################################"


* PART 4 -- Efek RCEP per SEKTOR (HS2) utk Indonesia
*
* GAMBARAN BESAR: Part 1 kasih SATU angka dampak RCEP utk SELURUH ekspor
* Indonesia (semua produk digabung). Bagian ini memecah data HS6 yg sama
* (dari Part 1, idn_panel_from_master.dta) jadi 2-digit HS2 (bab/kelompok
* produk), lalu ulangi regresi PPML yg SAMA per HS2.
*==============================================================================
di as txt ""
di as txt "############################################################"
di as txt "# PART 4 -- Efek RCEP per sektor (HS2) untuk Indonesia"
di as txt "############################################################"

use "idn_panel_from_master.dta", clear
gen str2 hs2 = substr(hs6, 1, 2)
di as txt "Jumlah kategori HS2: "
qui levelsof hs2, local(hs2list)
di as txt `: word count `hs2list''

* label HS2 pakai deskripsi bab (kalau ada di master; kalau tdk ada, kosongkan)
capture confirm variable hs02_desc
if !_rc {
    preserve
        keep hs6 hs02_desc
        gen str2 hs2 = substr(hs6,1,2)
        bysort hs2: keep if _n==1
        keep hs2 hs02_desc
        tempfile hs2lab
        save `hs2lab'
    restore
}

tempname results
postfile `results' str2 hs2 double coef_unc double se_unc double p_unc ///
    double coef_cen double se_cen double p_cen long n_obs long n_fe_pm ///
    using "idn_hs2_effects.dta", replace

foreach h of local hs2list {
    di as txt ""
    di as txt "=== HS2: `h' ==="
    quietly count if hs2 == "`h'"
    local n = r(N)
    quietly levelsof fe_pm if hs2 == "`h'", local(pmlist)
    local n_pm : word count `pmlist'

    if `n' < 200 | `n_pm' < 5 {
        di as txt "  -- dilewati: observasi/sel produk-mitra terlalu sedikit (N=`n', sel=`n_pm')"
        post `results' ("`h'") (.) (.) (.) (.) (.) (.) (`n') (`n_pm')
        continue
    }

    capture noisily ppmlhdfe exports dose_unc if hs2=="`h'", ///
        absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
    if _rc {
        di as txt "  -- ppmlhdfe (unc) gagal utk HS2 `h'"
        local b_u = .
        local se_u = .
        local p_u = .
    }
    else {
        local b_u  = _b[dose_unc]
        local se_u = _se[dose_unc]
        local p_u  = 2*ttail(e(N)-e(rank), abs(`b_u'/`se_u'))
    }

    local b_c = .
    local se_c = .
    local p_c = .

    di as txt "  dose_unc: b=" %6.4f `b_u' "  p=" %5.3f `p_u' "   |   dose_cen: b=" %6.4f `b_c' "  p=" %5.3f `p_c'
    post `results' ("`h'") (`b_u') (`se_u') (`p_u') (`b_c') (`se_c') (`p_c') (`n') (`n_pm')
}
postclose `results'
di as txt ""
di as txt "=== Ringkasan efek RCEP per sektor (HS2), Indonesia ==="
preserve
    use "idn_hs2_effects.dta", clear
    capture merge 1:1 hs2 using `hs2lab'
    capture drop _merge

    gen double pct_unc = 100*(exp(coef_unc)-1)
    gen str1 sig_unc = ""
    replace sig_unc = "*"   if p_unc < .1
    replace sig_unc = "**"  if p_unc < .05
    replace sig_unc = "***" if p_unc < .01
    label var pct_unc "Efek RCEP thd ekspor (%), versi takterensor"

    gsort -pct_unc
    di as txt ""
    di as txt "--- 10 sektor dgn efek POSITIF terbesar ---"
    list hs2 pct_unc p_unc sig_unc n_obs in 1/10, sep(0) noobs

    gsort pct_unc
    di as txt ""
    di as txt "--- 10 sektor dgn efek NEGATIF terbesar ---"
    list hs2 pct_unc p_unc sig_unc n_obs in 1/10, sep(0) noobs

    di as txt ""
    di as txt "--- Jumlah sektor signifikan (unc, p<0.05) ---"
    count if p_unc < .05 & !missing(p_unc)
    di as txt "  positif signifikan: "
    count if p_unc < .05 & coef_unc > 0
    di as txt "  negatif signifikan: "
    count if p_unc < .05 & coef_unc < 0

    capture order hs2 hs02_desc coef_unc se_unc p_unc sig_unc pct_unc coef_cen se_cen p_cen n_obs n_fe_pm
    if _rc {
        order hs2 coef_unc se_unc p_unc sig_unc pct_unc coef_cen se_cen p_cen n_obs n_fe_pm
    }
    export excel using "idn_hs2_effects.xlsx", firstrow(variables) replace

di as txt "# SELESAI rerun_trade.do"
log close
