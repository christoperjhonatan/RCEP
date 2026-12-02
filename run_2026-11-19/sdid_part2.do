clear all
set more off
set type double

cd "C:\Users\chris\RCEP_local\run_2026-11-19"
capture log close
log using "sdid_new.log", replace text

global TREAT_YEAR = 2023
global REF_YEAR   = 2022
local rcep14 "BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"
local rcep15 "IDN BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"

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

log close
exit, clear
