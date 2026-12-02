*==============================================================================
* ANALISIS PERDAGANGAN RCEP -- KITA SENDIRI (level HS6) -- rcep15_MASTER_LONG.dta
*
* Do-file TUNGGAL, end-to-end, utk seluruh analisis perdagangan (bukan versi
* replikasi rekan -- itu ada di analysis_colleague_replication.do terpisah).
* Pakai data KITA SENDIRI yg jauh lebih detail: level HS6 (6 digit; rekan
* cuma HS2/2 digit) dan tarif per-tahun ASLI (bukan dibekukan di beberapa
* titik tahun spt versi rekan). Cakupannya jg lebih luas: semua mitra dagang
* Indonesia di seluruh dunia (bukan cuma yg RCEP relevan).
*
* Isi:
*   PART 1 -- PPML + event study, Indonesia HS6
*   PART 2 -- Synthetic DiD (paket resmi Stata), 15 negara RCEP
*   PART 3 -- Intensive/extensive margin + trade creation/diversion (impor)
*   PART 4 -- Efek RCEP per sektor (HS2, hasil AGREGASI dari HS6 kita sendiri)
*   PART 5 -- Kompilasi tabel RTF bersih (uncensored/censored, PPML+margin)
*             utk dipakai langsung oleh build_full_report.py
*
* Sumber data utama: rcep15_MASTER_LONG.dta (panel tarif-dagang HS6 x tahun
* x pasangan negara, sudah mencakup gravity/RTA yg relevan).
*==============================================================================
clear all
set more off
set type double

* Folder kerja: letakkan keempat file data (lihat README) di folder ini.
* Ubah path di bawah sesuai komputer Anda.
global WORK   "C:\Users\chris\RCEP_local"
cd "$WORK"
capture log close
log using "analysis_trade_final.log", replace text

global TREAT_YEAR = 2023
global REF_YEAR   = 2022
local rcep14 "BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"
local rcep15 "IDN BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"

*##############################################################################
* PART 1 -- Indonesia HS6 PPML + Event Study
*##############################################################################
di as txt "############################################################"
di as txt "# PART 1 -- Indonesia HS6 PPML + Event Study"
di as txt "############################################################"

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

capture erase "ppml_results.rtf"

di as txt "=== PPML utama -- takterensor (utama) ==="
ppmlhdfe exports dose_unc, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
outreg2 using "ppml_results.rtf", replace word ///
    ctitle(PPML utama - takterensor) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    title(Dampak RCEP terhadap ekspor Indonesia HS6 - PPML 3-way FE) ///
    keep(dose_unc dose_cen)

di as txt "=== PPML utama -- tersensor (robustness) ==="
ppmlhdfe exports dose_cen, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
outreg2 using "ppml_results.rtf", append word ///
    ctitle(PPML robustness - tersensor) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    keep(dose_unc dose_cen)

bysort fe_pm (year): egen dose_final_unc = max(dose_unc)
di as txt "=== EVENT STUDY takterensor ==="
ppmlhdfe exports c.dose_final_unc#ib${REF_YEAR}.year, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
outreg2 using "ppml_results.rtf", append word ///
    ctitle(Event study - takterensor) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    title(Event study - interaksi dose x tahun, basis tahun 2022)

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

*==============================================================================
* PART 2 -- SDID DISATUKAN dgn desain PPML: dosis kontinu + staggered per
* negara, bukan lagi dua metode terpisah (SDID biner/tahun-tunggal vs PPML
* dosis-kontinu/staggered). Untuk tiap dari 15 negara RCEP sbg "home country":
*   (a) sampel donor dibentuk PERSIS spt SDID asli (filter volume dagang,
*       cek pre-trend) -- ini bagian "synthetic-control-style sample" yg
*       dipertahankan dari desain SDID;
*   (b) tahun perlakuan memakai tanggal efektif RCEP MILIK NEGARA ITU SENDIRI
*       (staggered, sama persis dgn tabel yg dipakai analysis_fdi_final.do),
*       bukan satu tahun global 2023 utk semua negara;
*   (c) treatment diukur sbg margin preferensi tarif riil (dose_unc/dose_cen),
*       sama definisinya dgn dose_unc/dose_cen di Part 1, bukan dummy treat
*       biner 0/1.
* Command `sdid` resmi tetap dijalankan sbg cross-check/ATT biner (kolom
* terpisah di output), tapi hasil UTAMA Part 2 sekarang adalah koefisien
* dosis-respons pada sampel donor yg sama, memakai efek tetap unit+tahun
* (reghdfe) -- inilah "satu kesatuan" PPML kontinu-staggered dan SDID yg
* diminta, bukan lagi dua analisis paralel yg berdiri sendiri-sendiri.
*==============================================================================
di as txt ""
di as txt "# PART 2 -- SDID + dosis kontinu staggered (satu kesatuan), 15 negara"

* --- 2.0 Tahun perlakuan RCEP per negara (identik dgn rcep_treatment_year.dta
*     di analysis_fdi_final.do, supaya staggered timing KONSISTEN lintas
*     model trade dan FDI) ---
preserve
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
    gen year_eff = year(date_eff)
    gen month_eff = month(date_eff)
    gen treatment_year = year_eff
    replace treatment_year = year_eff + 1 if month_eff > 6
    rename iso3 home_iso3
    keep home_iso3 treatment_year
    tempfile treat_by_home
    save `treat_by_home'
restore

* --- 2.1 Dosis kontinu home x partner x tahun, dari master tarif -- generalisasi
*     dari Part 1 (yg cuma utk home==IDN) ke SELURUH 15 negara sbg home ---
preserve
    use home_iso3 partner_iso3 hs6 year mfn ahs rcep_staged using "rcep15_MASTER_LONG.dta", clear
    gen byte home_is_rcep15 = 0
    foreach c of local rcep15 {
        replace home_is_rcep15 = 1 if home_iso3=="`c'"
    }
    keep if home_is_rcep15==1
    drop home_is_rcep15
    gen double baseline_tariff = ahs
    replace baseline_tariff = mfn if missing(baseline_tariff)
    gen double pref_margin_unc = baseline_tariff - rcep_staged
    gen double pref_margin_cen = max(pref_margin_unc, 0)
    collapse (mean) pref_margin_unc pref_margin_cen, by(home_iso3 partner_iso3 year)
    tempfile dose_hp
    save `dose_hp'
restore

use "rcep15_MASTER_LONG.dta", clear

gen byte keep15 = 0
foreach c of local rcep15 {
    replace keep15 = 1 if home_iso3=="`c'"
}
keep if flow=="X" & keep15==1
drop keep15

collapse (sum) value_usd, by(home_iso3 partner_iso3 year)
di as txt "    collapsed rows: " _N
compress
save "sdid_agg_base.dta", replace

tempname results
postutil clear
postfile `results' str3 home double att_bin double se_bin ///
    double coef_dose_unc double se_dose_unc double p_dose_unc ///
    double coef_dose_cen double se_dose_cen double p_dose_cen ///
    int treatment_year long ntreated long ndonors ///
    double pretrend_gap byte flag_unreliable ///
    using "sdid_results.dta", replace

foreach h of local rcep15 {
    di as txt "=========================================="
    di as txt "=== SDID+dosis home=`h' ==="
    di as txt "=========================================="
    use "sdid_agg_base.dta", clear
    keep if home_iso3=="`h'"

    * --- tahun perlakuan MILIK `h' SENDIRI (staggered) ---
    merge m:1 home_iso3 using `treat_by_home', keepusing(treatment_year) nogen keep(match)
    local treat_year_h = treatment_year[1]
    di as txt "    tahun perlakuan `h' = `treat_year_h'"

    gen byte treated_partner = 0
    foreach c of local rcep15 {
        if "`c'" != "`h'" {
            replace treated_partner = 1 if partner_iso3=="`c'"
        }
    }

    bysort partner_iso3: egen mtrade = mean(value_usd)
    keep if mtrade >= 1000000
    drop mtrade
    qui levelsof partner_iso3, local(keepmk)
    local nmk : word count `keepmk'
    di as txt "    mitra lolos filter trade: `nmk'"

    if `nmk' < 6 {
        di as txt "    SKIP -- donor terlalu sedikit"
        continue
    }

    fillin partner_iso3 year
    replace value_usd = 0 if _fillin==1
    drop _fillin
    replace treated_partner = 0 if missing(treated_partner)
    bysort partner_iso3: egen tp2 = max(treated_partner)
    replace treated_partner = tp2
    drop tp2
    replace treatment_year = `treat_year_h' if missing(treatment_year)

    * ---------------------------------------------------------------------
    * CEK PRE-TREND: apakah kelompok mitra-RCEP dan kelompok donor sudah
    * bergerak beda arah SEBELUM RCEP berlaku bagi `h' (tahun sebelum
    * treat_year_h vs treat_year_h itu sendiri)? Kalau gap-nya besar,
    * estimasi utk negara ini kurang bisa dipercaya, sekalipun hasil
    * akhirnya "signifikan" -- dihitung terpisah, tanpa mengubah data yg
    * dipakai di bawah (pakai preserve/restore).
    * ---------------------------------------------------------------------
    local pretrend_gap = .
    local pre_year = `treat_year_h' - 3
    preserve
        keep if inlist(year, `pre_year', `treat_year_h')
        gen double ly = ln(value_usd+1)
        collapse (mean) ly, by(treated_partner year)
        qui count
        if r(N)==4 {
            qui sum ly if treated_partner==1 & year==`pre_year'
            local t19 = r(mean)
            qui sum ly if treated_partner==1 & year==`treat_year_h'
            local t22 = r(mean)
            qui sum ly if treated_partner==0 & year==`pre_year'
            local d19 = r(mean)
            qui sum ly if treated_partner==0 & year==`treat_year_h'
            local d22 = r(mean)
            local pretrend_gap = (`t22'-`t19') - (`d22'-`d19')
        }
    restore
    * ditandai "flag_unreliable" kalau gap pra-perlakuan besar (>0.15 di
    * skala log, ekuivalen ~16%+ divergensi) ATAU jumlah donor terlalu
    * sedikit (<50) -- dua indikator kualitas donor/kecocokan yg lemah.
    local flag_unreliable = 0
    if `nmk' < 50 local flag_unreliable = 1
    if "`pretrend_gap'" != "." {
        if abs(`pretrend_gap') > 0.15 local flag_unreliable = 1
    }
    di as txt "    pretrend_gap=`pretrend_gap'  flag_unreliable=`flag_unreliable'"

    gen double y = ln(value_usd+1)
    gen byte treat = treated_partner * (year>=`treat_year_h')
    egen id = group(partner_iso3)

    qui count if treated_partner==1
    local ntr = r(N)/10
    qui count
    local ntot = r(N)/10
    di as txt "    treated units: `ntr'  total units: `ntot'  (10 tahun/unit)"

    * --- 2a. SDID biner RESMI (Arkhangelsky dkk. 2021) -- dipertahankan sbg
    *     cross-check/ATT biner, TIDAK lagi jadi satu-satunya hasil Part 2.
    *     seed TETAP per negara supaya SE/p dari vce(placebo) reproducible. ---
    local hidx : list posof "`h'" in rcep15
    set seed `=20230000+`hidx''
    cap noisily sdid y id year treat, vce(placebo) reps(50) method(sdid)
    local att_bin = .
    local se_bin = .
    if _rc == 0 {
        local att_bin = e(ATT)
        local se_bin  = e(se)
        di as txt "    ATT biner (cross-check)=`att_bin'  SE=`se_bin'"
        capture outreg2 using "sdid_results.rtf", `=cond("`h'"=="IDN","replace","append")' word ///
            ctitle(SDID home=`h') addtext(N treated, `ntr', N total, `ntot')
    }
    else {
        di as error "    sdid (cross-check biner) FAILED for `h', rc=" _rc
    }

    * --- 2b. HASIL UTAMA: dosis kontinu + staggered, pada SAMPEL DONOR yg
    *     sama dgn SDID di atas (filter volume dagang identik) -- inilah
    *     penyatuan PPML kontinu-staggered dgn desain sampel SDID. ---
    merge m:1 home_iso3 partner_iso3 year using `dose_hp', keep(master match) nogen
    replace pref_margin_unc = 0 if missing(pref_margin_unc) | treat==0
    replace pref_margin_cen = 0 if missing(pref_margin_cen) | treat==0

    local coef_u = .
    local se_u   = .
    local p_u    = .
    capture noisily reghdfe y pref_margin_unc, absorb(id year) vce(cluster id)
    if !_rc {
        local coef_u = _b[pref_margin_unc]
        local se_u   = _se[pref_margin_unc]
        local p_u    = 2*ttail(e(N)-e(rank), abs(`coef_u'/`se_u'))
        di as txt "    dosis taktersensor (staggered): b=" %6.4f `coef_u' "  p=" %5.3f `p_u'
    }

    local coef_c = .
    local se_c   = .
    local p_c    = .
    capture noisily reghdfe y pref_margin_cen, absorb(id year) vce(cluster id)
    if !_rc {
        local coef_c = _b[pref_margin_cen]
        local se_c   = _se[pref_margin_cen]
        local p_c    = 2*ttail(e(N)-e(rank), abs(`coef_c'/`se_c'))
        di as txt "    dosis tersensor (staggered): b=" %6.4f `coef_c' "  p=" %5.3f `p_c'
    }

    post `results' ("`h'") (`att_bin') (`se_bin') ///
        (`coef_u') (`se_u') (`p_u') (`coef_c') (`se_c') (`p_c') ///
        (`treat_year_h') (`ntr') (`ntot') (`pretrend_gap') (`flag_unreliable')
}
postclose `results'

* Hitung p-value dua-sisi utk ATT biner (z = att_bin/se_bin), plus koreksi
* multiple-testing krn kita menguji 15 negara sekaligus. Kolom dosis-respons
* (coef_dose_unc/cen) sudah bawa p-value masing2 dari reghdfe di atas.
use "sdid_results.dta", clear
gen double z_bin = att_bin/se_bin
gen double p_bin = 2*(1-normal(abs(z_bin)))
sort p_dose_unc
gen double bonf_p_dose_unc = min(p_dose_unc*15,1)
gen long rank_p = _n
gen double bh_thresh = 0.05*rank_p/15
gen byte bh_sig_dose_unc = p_dose_unc <= bh_thresh & !missing(p_dose_unc)
gen double pct_dose_unc = 100*(exp(coef_dose_unc)-1)
order home treatment_year coef_dose_unc se_dose_unc p_dose_unc bonf_p_dose_unc ///
    bh_sig_dose_unc pct_dose_unc coef_dose_cen se_dose_cen p_dose_cen ///
    att_bin se_bin z_bin p_bin ntreated ndonors pretrend_gap flag_unreliable
label var pretrend_gap "Gap tren pra-perlakuan (mitra RCEP vs donor, skala log, 3 thn sblm treatment_year)"
label var flag_unreliable "1=donor<50 atau |pretrend_gap|>0.15 -- hasil kurang reliabel"
label var att_bin "ATT SDID biner (cross-check, Arkhangelsky dkk. 2021), bukan hasil utama"
label var coef_dose_unc "Koefisien dosis-respons taktersensor, staggered per negara (HASIL UTAMA)"
di as txt "=== PERINGATAN: negara dgn flag_unreliable=1 sebaiknya tidak"
di as txt "    dijadikan andalan utama krn kualitas donor/pre-trend lemah ==="
list home treatment_year coef_dose_unc p_dose_unc att_bin p_bin flag_unreliable, sep(0) noobs
export excel using "sdid_results_full.xlsx", firstrow(variables) replace

*==============================================================================
* PART 3 -- Mekanisme: intensive/extensive margin (Indonesia) & uji trade
* creation vs trade diversion (15 pasar RCEP, sisi impor)
*==============================================================================
di as txt "############################################################"
di as txt "# PART 3 -- Intensive/Extensive margin + Trade creation/diversion"
di as txt "############################################################"

*------------------------------------------------------------------------
* PART 3a -- Intensive vs Extensive margin (Indonesia, HS6, dari Part 1)
*------------------------------------------------------------------------
di as txt "=== PART 3a: Intensive vs Extensive margin (Indonesia HS6) ==="
use "idn_panel_from_master.dta", clear
gen byte has_trade = (exports>0)
gen double log_exports = ln(exports) if exports>0

capture erase "margins_results.rtf"

di as txt "--- Extensive margin (has_trade), uncensored dose ---"
reghdfe has_trade dose_unc, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_results.rtf", replace word ///
    ctitle(Extensive - dose_unc) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES) ///
    title(Dekomposisi Intensive vs Extensive Margin - Indonesia HS6)

di as txt "--- Extensive margin (has_trade), censored dose ---"
reghdfe has_trade dose_cen, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_results.rtf", append word ///
    ctitle(Extensive - dose_cen) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES)

di as txt "--- Intensive margin (log exports | exports>0), uncensored dose ---"
reghdfe log_exports dose_unc if exports>0, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_results.rtf", append word ///
    ctitle(Intensive - dose_unc) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES)

di as txt "--- Intensive margin (log exports | exports>0), censored dose ---"
reghdfe log_exports dose_cen if exports>0, absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3)
outreg2 using "margins_results.rtf", append word ///
    ctitle(Intensive - dose_cen) addstat(N obs, e(N)) ///
    addtext(FE produk-mitra, YES, FE produk-tahun, YES, FE mitra-tahun, YES)

*------------------------------------------------------------------------
* PART 3b -- Trade creation vs trade diversion (15 pasar RCEP, sisi impor)
*
* Logika (Viner 1950): lihat IMPOR 15 negara RCEP dari SEMUA sumber. Kalau
* impor dari sesama RCEP naik TANPA impor dari luar-RCEP (ROW) turun ->
* CREATION. Kalau impor dari sesama RCEP naik SEIRING impor dari ROW turun
* (pangsa RCEP naik, total impor tetap) -> DIVERSION.
*------------------------------------------------------------------------
di as txt "=== PART 3b: Trade creation vs diversion (impor 15 pasar RCEP) ==="
use "rcep15_MASTER_LONG.dta", clear

gen byte home_is_rcep15 = 0
foreach c of local rcep15 {
    replace home_is_rcep15 = 1 if home_iso3=="`c'"
}
keep if flow=="M" & home_is_rcep15==1
drop home_is_rcep15

gen byte partner_is_rcep = 0
foreach c of local rcep15 {
    replace partner_is_rcep = 1 if partner_iso3=="`c'"
}

collapse (sum) value_usd, by(year partner_is_rcep)
save "creation_diversion_agg.dta", replace
export excel using "creation_diversion_agg.xlsx", firstrow(variables) replace

* --- ringkasan pertumbuhan pra vs pasca-2023 + pangsa RCEP -------------------
gen double ly = ln(value_usd+1)
keep if inlist(year, 2022, 2023, 2024)
reshape wide value_usd ly, i(partner_is_rcep) j(year)

gen double growth_2223_24 = ((ly2023+ly2024)/2) - ly2022
di as txt ""
di as txt "  Pertumbuhan impor (log-skala) 2022 -> rata2 2023-24:"
qui sum growth_2223_24 if partner_is_rcep==1
local g_rcep = r(mean)
qui sum growth_2223_24 if partner_is_rcep==0
local g_row = r(mean)
di as txt "    Dari sesama RCEP : " %6.3f `g_rcep' "  (" %5.1f 100*(exp(`g_rcep')-1) "%)"
di as txt "    Dari luar RCEP   : " %6.3f `g_row'  "  (" %5.1f 100*(exp(`g_row')-1)  "%)"

qui sum value_usd2022 if partner_is_rcep==1
local rcep2022 = r(mean)
qui sum value_usd2022 if partner_is_rcep==0
local row2022 = r(mean)
local share2022 = 100*`rcep2022'/(`rcep2022'+`row2022')

qui sum value_usd2024 if partner_is_rcep==1
local rcep2024 = r(mean)
qui sum value_usd2024 if partner_is_rcep==0
local row2024 = r(mean)
local share2024 = 100*`rcep2024'/(`rcep2024'+`row2024')

di as txt "  Pangsa impor dari sesama RCEP: " %5.1f `share2022' "% (2022) -> " %5.1f `share2024' "% (2024)"

* verdict sederhana: pangsa RCEP naik cukup besar (>1pp) sesudah 2023 & impor
* dari RCEP tumbuh lebih cepat drpd ROW -> sinyal DIVERSION; kalau keduanya
* sama2 turun/naik serupa & pangsa relatif stabil -> TIDAK ADA sinyal jelas.
local share_delta = `share2024' - `share2022'
if `share_delta' > 1 & `g_rcep' > `g_row' {
    di as txt "  >>> SINYAL: TRADE DIVERSION (pangsa RCEP naik, RCEP tumbuh lbh cepat dari ROW)"
}
else if `g_rcep' > 0 & `g_row' <= 0 {
    di as txt "  >>> SINYAL: TRADE CREATION (impor RCEP naik TANPA ROW turun)"
}
else {
    di as txt "  >>> TIDAK ADA sinyal jelas creation maupun diversion -- kemungkinan"
    di as txt "      besar mencerminkan faktor makro bersama (bukan efek RCEP spesifik)"
}

export excel using "creation_diversion_summary.xlsx", firstrow(variables) replace

*==============================================================================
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

    capture noisily ppmlhdfe exports dose_cen if hs2=="`h'", ///
        absorb(fe_pm fe_py fe_my) vce(cluster partner_iso3) d
    if _rc {
        di as txt "  -- ppmlhdfe (cen) gagal utk HS2 `h'"
        local b_c = .
        local se_c = .
        local p_c = .
    }
    else {
        local b_c  = _b[dose_cen]
        local se_c = _se[dose_cen]
        local p_c  = 2*ttail(e(N)-e(rank), abs(`b_c'/`se_c'))
    }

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
restore

*==============================================================================
* PART 5 -- Kompilasi tabel RTF bersih (dipakai langsung oleh
* build_full_report.py): pisah uncensored/censored, PPML utama + event study,
* dan dekomposisi margin ekstensif/intensif.
*==============================================================================
di as txt ""
di as txt "############################################################"
di as txt "# PART 5 -- Kompilasi tabel RTF (uncensored/censored)"
di as txt "############################################################"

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
log close
