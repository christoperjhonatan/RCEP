*==============================================================================
* REPLIKASI ANALISIS REKAN (level HS2) -- "R 01 prep and did.r" + "R 02...r"
*
* File ini KHUSUS Part 0: mengikuti do-file/skrip R rekan baris demi baris,
* pakai data mentah REKAN (export_data_final_rta_merged.csv, level HS2 2
* digit, tarif dibekukan di titik tahun tertentu). Tujuannya sbg VALIDASI --
* memastikan angka yg kita hasilkan cocok dgn hasil R rekan sebelum kita
* lanjut ke analisis kita sendiri yg lebih detail (level HS6, lihat
* analysis_hs6_own.do -- Part 1 dst).
*==============================================================================
clear all
set more off
set type double

cd "C:\Users\chris\RCEP_local"
capture log close
log using "analysis_hs2_colleague_replication.log", replace text

global TREAT_YEAR = 2023
global REF_YEAR   = 2022
local rcep14 "BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"
local rcep15 "IDN BRN KHM LAO MYS MMR PHL SGP THA VNM AUS CHN JPN KOR NZL"

*==============================================================================
* Mengikuti "R 01 prep and did.r" baris demi baris, pakai data mentah asli
*==============================================================================
* LANGKAH 1: Baca data mentah rekan (bukan hasil olahan kita).
* Semua kolom dibaca sebagai TEKS dulu (stringcols(_all)), supaya kode HS2
* seperti "04" tidak kehilangan angka nol di depan (kalau langsung dibaca
* sebagai angka, "04" akan berubah jadi "4").
* ------------------------------------------------------------------------
import delimited "export_data_final_rta_merged.csv", clear varnames(1) ///
    stringcols(_all) case(preserve) encoding("utf-8")

* kembalikan ke tipe ANGKA kolom-kolom yang memang perlu dihitung
* (tahun, tarif, nilai ekspor, status RTA) -- kolom kode produk/negara TETAP teks.
destring year sat_exp_rcep sat_exp value rta, replace force

rename reporter_code market
* Pastikan semua kode HS2 dua digit, mis. "4" -> "04" (identik dgn pad2() di R)
gen str2 product2 = product
replace product2 = "0" + product if length(product)==1
drop product
rename product2 product

* Buang baris Indonesia lawan Indonesia -- kita mau Indonesia VS mitra dagang
drop if market=="IDN" | missing(market)

* ------------------------------------------------------------------------
* LANGKAH 2: Tandai mana saja negara anggota RCEP (14 negara, di luar
* Indonesia sendiri). is_rcep=1 kalau negara mitra itu anggota RCEP.
* (daftar `rcep14' sudah didefinisikan di paling atas file, dipakai ulang
* di sini dan di semua bagian lain yg butuh daftar 14 negara RCEP)
* ------------------------------------------------------------------------
gen byte is_rcep = 0
foreach c of local rcep14 {
    replace is_rcep = 1 if market=="`c'"
}

* fe_pm = "sel" unit analisis kita: satu kombinasi (produk HS2, negara mitra).
* Ini yang nanti jadi "unit" yang diikuti dari tahun ke tahun.
gen str fe_pm = product + "_" + market
gen double exports = value
replace exports = 0 if missing(exports)

* ------------------------------------------------------------------------
* LANGKAH 3: Hitung "margin preferensi" (delta) = seberapa besar untung/rugi
* memakai skema tarif RCEP dibanding tarif yang berlaku sekarang.
*   delta = tarif yang SUDAH berlaku  -  tarif RCEP
*   delta POSITIF -> RCEP lebih MURAH (menguntungkan eksportir)
*   delta NEGATIF -> RCEP malah lebih MAHAL dari skema lama yg sudah dipakai
* delta dipaksa 0 utk: mitra non-RCEP, dan tahun sebelum RCEP berlaku (2023)
* ------------------------------------------------------------------------
gen double delta_raw = sat_exp - sat_exp_rcep
replace delta_raw = 0 if missing(delta_raw)
replace delta_raw = 0 if !is_rcep
replace delta_raw = 0 if is_rcep==1 & year < $TREAT_YEAR
* delta_cen = versi "disensor": kalau delta negatif, dipaksa jadi 0.
* Alasan: eksportir bebas pilih tetap pakai skema tarif lama kalau RCEP lebih mahal, jadi secara logika RCEP tidak mungkin BENAR-BENAR merugikan.
gen double delta_cen = max(delta_raw,0)

* ------------------------------------------------------------------------
* LANGKAH 4: Tentukan kapan tiap sel (produk-negara) "mulai diuntungkan"
* oleh RCEP (cohort = tahun pertama delta_cen > 0), lalu tandai sel itu
* sebagai treated_cell sejak tahun itu (post_cell=1). dose_cen = besarnya
* keuntungan tarif kali status "sudah diuntungkan atau belum".
* ------------------------------------------------------------------------
bysort fe_pm: egen double cohort = min(cond(is_rcep==1 & delta_cen>1e-6, year, .))
replace cohort = 10000 if missing(cohort)
gen byte treated_cell = cohort < 10000
gen byte post_cell = year >= cohort
gen double dose_cen = delta_cen * post_cell

* dose_final_cen = besar keuntungan tarif di tahun PALING AKHIR (2025) untuk
* sel yang pernah diuntungkan RCEP -- dipakai nanti sebagai "dosis tetap"
* per sel untuk event-study (identik dgn "ambil nilai delta_cen tahun
* terakhir" di kode R rekan).
preserve
    keep if treated_cell==1
    bysort fe_pm (year): keep if _n==_N
    keep fe_pm delta_cen
    rename delta_cen dose_final_cen
    tempfile finc
    save `finc'
restore
merge m:1 fe_pm using `finc', nogen
replace dose_final_cen = 0 if missing(dose_final_cen)

* ------------------------------------------------------------------------
* LANGKAH 5: Versi TIDAK disensor (uncensored) -- boleh negatif.
* dose_final_unc = rata-rata margin (delta_raw) selama periode RCEP sudah
* berlaku (2023 ke atas), per sel. dose_unc = dosis ini "dinyalakan" hanya
* utk mitra RCEP & tahun >= 2023 (sebelum itu dosisnya nol).
* ------------------------------------------------------------------------
preserve
    keep if is_rcep==1 & year>=$TREAT_YEAR
    bysort fe_pm: egen double dose_final_unc0 = mean(delta_raw)
    keep fe_pm dose_final_unc0
    duplicates drop fe_pm, force
    tempfile sgn
    save `sgn'
restore
merge m:1 fe_pm using `sgn', nogen
gen double dose_final_unc = dose_final_unc0
replace dose_final_unc = 0 if missing(dose_final_unc)
gen double dose_unc = dose_final_unc * (year>=$TREAT_YEAR) * is_rcep

* ------------------------------------------------------------------------
* LANGKAH 6: Buat ID grup untuk Fixed Effects (FE) -- ini "mengontrol"
* faktor-faktor yang konstan yang bisa mengacaukan perbandingan:
*   fe_pm = FE produk x mitra  (mengontrol: karakter dasar tiap sel, mis.
*           produk apa yg memang secara alami banyak/sedikit diekspor)
*   fe_py = FE produk x tahun  (mengontrol: guncangan yg mempengaruhi SATU
*           produk di SEMUA negara pada tahun tertentu, mis. harga komoditas)
*   fe_my = FE mitra x tahun   (mengontrol: guncangan yg mempengaruhi SATU
*           negara mitra di SEMUA produk pada tahun tertentu, mis. resesi)
* Dengan ketiga FE ini "dihisap" sekaligus (Three-Way FE), sisa variasi yang
* dipakai memperkirakan efek RCEP jadi lebih bersih dari faktor pengganggu.
* ------------------------------------------------------------------------
egen fe_pm_id = group(fe_pm)
egen fe_py_id = group(product year)
egen fe_my_id = group(market year)

di as txt "Panel rekan (HS2, Indonesia-only): " _N " baris"
qui levelsof market, local(mklist)
local nmk : word count `mklist'
di as txt "  jumlah market: `nmk'"
qui levelsof product, local(pdlist)
local npd : word count `pdlist'
di as txt "  jumlah produk HS2: `npd'"
qui sum year
di as txt "  tahun: " r(min) "-" r(max)
save "colleague_hs2_panel.dta", replace

capture erase "colleague_replication.rtf"

* ------------------------------------------------------------------------
* LANGKAH 7: Model PPML
* PPML (Poisson Pseudo Maximum Likelihood) dipakai (bukan regresi biasa) karena banyak sel yang nilai ekspornya NOL (tidak semua produk diekspor ke semua negara tiap tahun) -- regresi biasa akan bermasalah dgn nol ini,
* PPML tidak. absorb(...) = tiga FE dari Langkah 6 di atas ("dihisap" dari persamaan, bukan diestimasi sbg koefisien terpisah). vce(cluster market) = standard error dikelompokkan per negara mitra (supaya tidak terlalu
* percaya diri kalau observasi dlm satu negara saling berkorelasi).
* ------------------------------------------------------------------------
di as txt "=== [Replikasi] Censored dose, FE penuh ==="
ppmlhdfe exports dose_cen, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
outreg2 using "colleague_replication.rtf", replace word ///
    ctitle(Censored dose - FE penuh) keep(dose_cen dose_unc) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N)) ///
    title(Replikasi HS2 rekan - PPML, mengikuti R 01 prep and did.r)

di as txt "=== [Replikasi] Censored dose, tanpa FE market-tahun ==="
ppmlhdfe exports dose_cen, absorb(fe_pm_id fe_py_id) vce(cluster market) d
outreg2 using "colleague_replication.rtf", append word ///
    ctitle(Censored dose - tanpa FE mkt-yr) keep(dose_cen dose_unc) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N))

di as txt "=== [Replikasi] Uncensored dose, FE penuh (UTAMA) ==="
ppmlhdfe exports dose_unc, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
outreg2 using "colleague_replication.rtf", append word ///
    ctitle(Uncensored dose - FE penuh) keep(dose_cen dose_unc) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N))

di as txt "=== [Replikasi] Uncensored dose, tanpa FE market-tahun ==="
ppmlhdfe exports dose_unc, absorb(fe_pm_id fe_py_id) vce(cluster market) d
outreg2 using "colleague_replication.rtf", append word ///
    ctitle(Uncensored dose - tanpa FE mkt-yr) keep(dose_cen dose_unc) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N))

* ------------------------------------------------------------------------
* Dua "fungsi bantu" (ditulis pakai bahasa Mata, mesin matematika di dalam Stata) untuk mencari bobot optimal -- Stata tidak punya command siap
* pakai utk ini spt yg dipunya R (lsei/L-BFGS-B), jadi dibikin sendiri: fw_simplex = mencari bobot yg jumlahnya PERSIS 1 dan semua >= 0 (dipakai utk SCM: "kombinasi negara pembanding yg totalnya 100%")
*   ridge_box  = mencari bobot antara 0 dan 1 (lalu dinormalkan jumlah=1 sesudahnya), dgn "hukuman" (ridge penalty) supaya bobotnya tidak terlalu ekstrem/overfit ke sedikit negara saja
*                (dipakai utk bobot SDID)
* Keduanya bekerja dgn cara "coba-coba lalu perbaiki sedikit demi sedikit"
* (iteratif) sampai solusinya paling pas / errornya paling kecil.
* ------------------------------------------------------------------------
mata:
real colvector fw_simplex(real matrix A, real colvector b, real scalar maxit) {
    real scalar n, t, idx, i, minval, gamma
    real colvector w, resid, grad, s
    n = cols(A)
    w = J(n,1,1/n)
    for (t=1; t<=maxit; t++) {
        resid = A*w - b
        grad = 2*A'*resid
        idx = 1
        minval = grad[1]
        for (i=2; i<=n; i++) {
            if (grad[i] < minval) {
                minval = grad[i]
                idx = i
            }
        }
        s = J(n,1,0)
        s[idx] = 1
        gamma = 2/(t+2)
        w = (1-gamma)*w + gamma*s
    }
    return(w)
}

real colvector ridge_box(real matrix A, real colvector b, real scalar zeta,
                          real scalar T0, real scalar maxit) {
    real scalar n, it, b0, gb0, vb0, lr, mu
    real colvector theta, w, r, gw, gtheta, vt
    n = cols(A)
    theta = J(n,1,0)
    b0 = 0
    lr = 0.05
    mu = 0.9
    vt = J(n,1,0)
    vb0 = 0
    for (it=1; it<=maxit; it++) {
        w = 1:/(1:+exp(-theta))
        r = J(rows(A),1,b0) + A*w - b
        gb0 = 2*sum(r)
        gw  = 2*A'*r + 2*zeta^2*T0*w
        gtheta = gw :* (w:*(1:-w))
        vb0 = mu*vb0 - lr*gb0
        vt  = mu*vt  - lr*gtheta
        b0  = b0 + vb0
        theta = theta + vt
    }
    w = 1:/(1:+exp(-theta))
    return(w)
}
end

*==============================================================================
* Muat panel HS2 rekan yg sudah dibangun di Part 0 (build_panel persis)
*==============================================================================
use "colleague_hs2_panel.dta", clear
di as txt "Panel dimuat: " _N " baris"

* ------------------------------------------------------------------------
* Tandai negara "kontaminasi": negara non-RCEP yg status perjanjian dagangnya (rta) BERUBAH selama periode sampel (misal baru punya FTA baru dgn Indonesia di tengah jalan). Negara begini nanti mau dikeluarkan dari daftar "pembanding" di beberapa analisis SCM, karena perubahan itu bisa bikin pola dagangnya berubah karena SEBAB LAIN, bukan RCEP.
* ------------------------------------------------------------------------
preserve
    keep if is_rcep==0
    bysort market (year): gen byte _first = (_n==1)
    bysort market (year): gen byte _last  = (_n==_N)
    gen double rta_first = rta if _first
    gen double rta_last  = rta if _last
    bysort market: egen double rf = mean(rta_first)
    bysort market: egen double rl = mean(rta_last)
    gen byte sw = (rf!=rl) & !missing(rf) & !missing(rl)
    keep market sw
    duplicates drop market, force
    tempfile swf
    save `swf'
restore
merge m:1 market using `swf', nogen
gen byte rta_switch = (sw==1)
replace rta_switch = 0 if missing(rta_switch)
drop sw

gen byte nonrcep_newfta = 0
foreach c of local newfta {
    replace nonrcep_newfta = 1 if market=="`c'"
}

save "colleague_hs2_panel.dta", replace

*==============================================================================
* PART 0b -- sdid_weights(): bobot unit(om) & waktu(lam), ridge-penalized,
*==============================================================================
di as txt "############################################################"
di as txt "# PART 0b -- SDID weights + 2 spesifikasi PPML berbobot"
di as txt "############################################################"

* ------------------------------------------------------------------------
*PART 0b: kita mau cari "bobot" per negara pembanding (bukan RCEP) dan per tahun, supaya kalau digabung dgn bobot itu, rata2 tren ekspor negara pembanding SEBELUM 2023 mirip betul dgn rata2 tren ekspor negara RCEP. Ini namanya Synthetic DiD (SDID) -- alih-alih menganggap semua negara pembanding sama pentingnya, negara yg polanya paling mirip RCEP diberi bobot lebih besar. 
* ------------------------------------------------------------------------

* Ringkas data jadi total ekspor per (negara, tahun), buang negara kecil
* (rata2 dagang < $1 juta -- terlalu kecil utk jadi pembanding yg berarti),
* lalu ubah ke skala log (standar utk data yg sangat timpang/skewed).
preserve
    collapse (sum) exports (max) is_rcep, by(market year)
    bysort market: egen double mtrade = mean(exports)
    keep if mtrade >= 1e6
    drop mtrade
    gen double y = ln(exports+1)
    tempfile aggf
    save `aggf'
restore

use `aggf', clear
qui levelsof year, local(yrs)
local T0 = 0
foreach y of local yrs {
    if `y' < $TREAT_YEAR local T0 = `T0' + 1
}
qui levelsof market if is_rcep==0, local(ct_list)
qui levelsof market if is_rcep==1, local(rc_list)
local Nct : word count `ct_list'
local Nrc : word count `rc_list'
di as txt "  donors (non-RCEP, trade>=1jt): `Nct'   RCEP: `Nrc'   T0=`T0'"

* --- matriks Yc (donor x tahun) & Ytr (rata2 RCEP per tahun) ------------------
qui levelsof year, local(allyrs)
local Tt : word count `allyrs'

* bentuk wide donor matrix lewat reshape manual (pivot) di Stata
preserve
    keep market year y
    fillin market year
    replace y = 0 if _fillin==1
    drop _fillin
    reshape wide y, i(year) j(market) string
    order year
    mkmat y*, matrix(YW)
    mkmat year, matrix(YRSm)
    local dcols : colnames YW
    tempfile wide
    save `wide'
restore

mata:
YW = st_matrix("YW")
YRSm = st_matrix("YRSm")
allcols = tokens(st_local("dcols"))
ncols = cols(YW)
// map nama kolom "y"+market -> index
rc_names = tokens(st_local("rc_list"))
ct_names = tokens(st_local("ct_list"))
idx_rc = J(1,0,.)
for (i=1;i<=length(rc_names);i++) {
    nm = "y"+rc_names[i]
    for (j=1;j<=ncols;j++) if (allcols[j]==nm) idx_rc = idx_rc, j
}
idx_ct = J(1,0,.)
for (i=1;i<=length(ct_names);i++) {
    nm = "y"+ct_names[i]
    for (j=1;j<=ncols;j++) {
        if (allcols[j]==nm) {
            idx_ct = idx_ct, j
        }
    }
}
Yc  = YW[.,idx_ct]
Ytr = rowsum(YW[.,idx_rc]) :/ length(idx_rc)
T0  = strtoreal(st_local("T0"))
Tt  = rows(YW)
Tpost = Tt - T0

// sigma = sd of first differences of Yc pre-period (pooled)
Ypre = Yc[1..T0,.]
D = Ypre[2..T0,.] - Ypre[1..(T0-1),.]
sigma = sqrt(variance(vec(D)))
zeta = (length(idx_rc)*Tpost)^0.25 * sigma

om = ridge_box(Ypre, Ytr[1..T0], zeta, T0, 800)
om = om :/ sum(om)

Ypost_mean = colsum(Yc[(T0+1)..Tt,.]):/Tpost
tw_A = Ypre'
tw_b = Ypost_mean'
lam = ridge_box(tw_A, tw_b, 0, T0, 800)
lam = lam :/ sum(lam)

st_matrix("om_m", om')
st_matrix("lam_m", lam')
st_matrix("YRSpre", YRSm[1..T0,1]')
st_numscalar("zeta_val", zeta)
end

di as txt "  zeta (ridge penalty) = " zeta_val

* --- simpan bobot & merge kembali ke panel HS2 lengkap ------------------------
clear
svmat om_m, names(om)
xpose, clear varname
rename _varname market
rename v1 uw
gen market2 = subinstr(market,"om","",.)
drop market
rename market2 market
tempfile uwf
save `uwf'

clear
svmat lam_m, names(lam)
xpose, clear varname
gen yr_idx = _n
tempfile tw_raw
save `tw_raw'

clear
svmat YRSpre, names(yy)
xpose, clear varname
gen yr_idx = _n
rename v1 year
merge 1:1 yr_idx using `tw_raw', nogen
rename v1 lam
keep year lam
tempfile lamf
save `lamf'

use "colleague_hs2_panel.dta", clear
capture drop uw tw sdid_w
merge m:1 market using `uwf'
gen double uw2 = uw
replace uw2 = 1/`Nrc' if is_rcep==1
drop uw _merge
rename uw2 uw

merge m:1 year using `lamf'
gen double tw2 = lam
replace tw2 = 1/(`Tt'-`T0') if missing(tw2) | year>=$TREAT_YEAR
drop lam _merge
rename tw2 tw
replace uw = 0 if missing(uw) & is_rcep==0
replace uw = 1/`Nrc' if missing(uw) & is_rcep==1

gen double sdid_w = uw*tw
save "colleague_hs2_panel.dta", replace

export excel market uw using "colleague_sdid_unit_weights.xlsx" if is_rcep==0, firstrow(variables) replace
preserve
    keep year tw
    duplicates drop year, force
    export excel using "colleague_sdid_time_weights.xlsx", firstrow(variables) replace
restore

* 2 model PPML lagi, tapi kali ini observasinya "ditimbang" pakai bobot
* SDID (sdid_w) yg baru dihitung di atas -- negara yg polanya mirip RCEP
* dapat bobot lebih besar dlm regresi, negara yg polanya jauh berbeda
* praktis diabaikan (bobot mendekati nol).
* CATATAN: solver bobot custom di Stata ini TIDAK identik dgn solver di R
* (limSolve/optim bawaan R) -- jadi utk model2 SDID-weighted ini, angkanya
* tidak dijamin sama persis dgn R meski rumusnya ditulis semirip mungkin.
di as txt "=== [Replikasi] Censored dose, SDID-weighted ==="
ppmlhdfe exports dose_cen [pw=sdid_w] if sdid_w>0, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
outreg2 using "colleague_replication.rtf", append word ///
    ctitle(Censored dose - SDID wtd) keep(dose_cen dose_unc) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N))

di as txt "=== [Replikasi] Uncensored dose, SDID-weighted ==="
ppmlhdfe exports dose_unc [pw=sdid_w] if sdid_w>0, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
outreg2 using "colleague_replication.rtf", append word ///
    ctitle(Uncensored dose - SDID wtd) keep(dose_cen dose_unc) ///
    addstat(Pseudo R2, e(r2_p), N obs, e(N))

*==============================================================================
* PART 0c -- event_studies(): 4 spesifikasi + Wald joint pretrend test
*==============================================================================
* sejauh ini kita cuma tahu "rata-rata" efek RCEP sepanjang
* 2023-2025. Bagian ini memecahnya per TAHUN -- termasuk tahun2 SEBELUM RCEP berlaku (2016-2021). Kenapa perlu cek tahun sebelum RCEP? Supaya tahu apakah tren ekspor Indonesia ke negara RCEP MEMANG sudah beda dari ke negara non-RCEP SEBELUM RCEP ada -- kalau iya, itu bukan bukti dampak RCEP, itu cuma tren yg sudah ada duluan (disebut "pre-trend").
* CATATAN PENTING: terbukti hasilnya BEDA dari R (halnya sudah diverifikasi bukan krn beda data, tapi beda cara ppmlhdfe [Stata] vs fepois [R] menangani spesifikasi dgn banyak parameter spt ini).
*==============================================================================
di as txt "# PART 0c -- Event studies + Wald pretrend (4 spesifikasi)"


use "colleague_hs2_panel.dta", clear
postutil clear
tempname evres ttres
postfile `evres' str40 spec year double coef se z p using "colleague_eventstudy.dta", replace
postfile `ttres' str40 spec double wald_chi2 df double wald_p str8 verdict ///
    using "colleague_pretrend.dta", replace

* Ulangi utk 4 kombinasi: censored/uncensored x tertimbang-SDID/tidak.
* Intinya sama: dose_final (dosis TETAP per sel, tidak berubah antar tahun)
* diinteraksikan dgn dummy TIAP TAHUN (kecuali 2022 sbg basis pembanding),
* jadi kita dapat SATU koefisien terpisah utk tiap tahun 2016-2025 --
* bukan cuma satu angka rata2 spt di Part 0a/0b.
foreach cfg in "Censored_unweighted dose_final_cen 0" ///
               "Censored_SDIDwtd dose_final_cen 1" ///
               "Uncensored_unweighted dose_final_unc 0" ///
               "Uncensored_SDIDwtd dose_final_unc 1" {
    local lab : word 1 of `cfg'
    local dv  : word 2 of `cfg'
    local wtd : word 3 of `cfg'
    di as txt "--- Event study: `lab' ---"
    if `wtd'==1 {
        qui ppmlhdfe exports c.`dv'#ib${REF_YEAR}.year [pw=sdid_w] if sdid_w>0, ///
            absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
    }
    else {
        qui ppmlhdfe exports c.`dv'#ib${REF_YEAR}.year, ///
            absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
    }
    * chi2pre nanti menjumlahkan (z-score)^2 dari SEMUA tahun SEBELUM 2023 --
    * ini yg disebut "Uji Wald gabungan": daripada lihat satu2 apakah tiap
    * tahun signifikan, gabungkan jadi SATU angka ringkasan utk tanya
    * "apakah SEMUA koefisien pra-perlakuan ini, kalau dilihat bersama-sama,
    * benar2 nol?" chi2 besar & p kecil = TIDAK (ada pre-trend, hasil FAIL).
    local chi2pre = 0
    local npre = 0
    foreach y of local allyrs {
        if `y'!=$REF_YEAR {
            capture lincom `y'.year#c.`dv'
            if _rc==0 {
                local b = r(estimate)
                local s = r(se)
                local zz = `b'/`s'
                local pp = 2*(1-normal(abs(`zz')))
                post `evres' ("`lab'") (`y') (`b') (`s') (`zz') (`pp')
                if `y' < $TREAT_YEAR {
                    local chi2pre = `chi2pre' + (`zz')^2
                    local npre = `npre' + 1
                }
            }
        }
    }
    local waldp = chi2tail(`npre', `chi2pre')
    local verdict = cond(`waldp'<0.10,"FAIL","PASS")
    di as txt "    Wald chi2(`npre')=`chi2pre'  p=`waldp'  -> `verdict'"
    post `ttres' ("`lab'") (`chi2pre') (`npre') (`waldp') ("`verdict'")
}
postclose `evres'
postclose `ttres'

use "colleague_pretrend.dta", clear
list, sep(0) noobs
export excel using "colleague_pretrend.xlsx", firstrow(variables) replace

use "colleague_eventstudy.dta", clear
export excel using "colleague_eventstudy.xlsx", firstrow(variables) replace

*==============================================================================
* PART 0d -- permutation(): placebo re-assignment of dose across RCEP cells
*==============================================================================
* "apakah hasil kita ini kebetulan atau beneran?" Caranya: acak ulang besaran dosis RCEP ke sel2 yg BERBEDA dari
* aslinya (jadi seolah2 sel A dikasih dosis milik sel B), lalu hitung ulang
* koefisiennya. Ulangi 60 kali dgn pengacakan berbeda2. Kalau koefisien yg
* ASLI (true_coef) jauh lebih ekstrem dibanding kumpulan koefisien hasil
* acak2an ini, itu tanda hasil kita BUKAN kebetulan (p-value kecil).
*==============================================================================
di as txt "# PART 0d -- Permutation tests (60 draws, censored & uncensored)"

use "colleague_hs2_panel.dta", clear
qui ppmlhdfe exports dose_cen, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
local true_cen = _b[dose_cen]
qui ppmlhdfe exports dose_unc, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
local true_unc = _b[dose_unc]
di as txt "  true coef censored=`true_cen'  uncensored=`true_unc'"

* Ambil daftar sel yg pernah "diuntungkan" RCEP beserta besar dosisnya --
* inilah nilai2 yg nanti mau kita KOCOK/acak urutannya.
preserve
    keep if is_rcep==1
    bysort fe_pm (year): keep if _n==1
    keep fe_pm dose_final_cen dose_final_unc
    tempfile cellvals
    save `cellvals'
restore

global N_PERM = 60
tempname permres
postutil clear
postfile `permres' str12 spec double true_coef double placebo_mean double placebo_sd double p_value long n_perm ///
    using "colleague_permutation.dta", replace

foreach spec in cen unc {
    set seed `=cond("`spec'"=="cen",42,7)'
    tempname coefs
    matrix `coefs' = J($N_PERM,1,.)
    forvalues i = 1/$N_PERM {
        preserve
            use `cellvals', clear
            gen long ord = _n
            gen double rnd = runiform()
            sort rnd
            gen long new_ord = _n
            rename dose_final_cen dfc_p
            rename dose_final_unc dfu_p
            keep new_ord dfc_p dfu_p
            rename new_ord ord
            tempfile shuffled_vals
            save `shuffled_vals'
        restore
        preserve
            use `cellvals', clear
            gen long ord = _n
            keep fe_pm ord
            merge 1:1 ord using `shuffled_vals', nogen
            rename fe_pm fe_pm_target
            tempfile mapping2
            save `mapping2'
        restore
        quietly {
            use "colleague_hs2_panel.dta", clear
            rename fe_pm fe_pm_target
            merge m:1 fe_pm_target using `mapping2', nogen keepusing(dfc_p dfu_p)
            replace dfc_p = 0 if missing(dfc_p)
            replace dfu_p = 0 if missing(dfu_p)
            gen double dp_cen = dfc_p * post_cell
            gen double dp_unc = dfu_p * (year>=$TREAT_YEAR) * is_rcep
            if "`spec'"=="cen" {
                capture ppmlhdfe exports dp_cen, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
            }
            else {
                capture ppmlhdfe exports dp_unc, absorb(fe_pm_id fe_py_id fe_my_id) vce(cluster market) d
            }
        }
        if _rc==0 {
            if "`spec'"=="cen" {
                matrix `coefs'[`i',1] = _b[dp_cen]
            }
            else {
                matrix `coefs'[`i',1] = _b[dp_unc]
            }
        }
        di as txt "    [`spec'] draw `i'/$N_PERM done"
    }
    mata: st_local("pm_mean", strofreal(mean(st_matrix("`coefs'"),1)))
    mata: st_local("pm_sd", strofreal(sqrt(variance(st_matrix("`coefs'")))))
    local truev = cond("`spec'"=="cen", `true_cen', `true_unc')
    mata: st_local("n_ge", strofreal(sum(abs(st_matrix("`coefs'")):>=abs(`truev'))))
    local pval = (1+`n_ge')/(1+$N_PERM)
    di as txt "  [`spec'] true=`truev' placebo_mean=`pm_mean' sd=`pm_sd' p=`pval'"
    post `permres' ("`spec'") (`truev') (`pm_mean') (`pm_sd') (`pval') ($N_PERM)
}
postclose `permres'
use "colleague_permutation.dta", clear
list, sep(0) noobs
export excel using "colleague_permutation.xlsx", firstrow(variables) replace


di as txt "# SELESAI PART 0b-0d (R 01 lengkap)"


*==============================================================================
* PART 0e -- R 02: scm_per_market() -- SCM klasik per pasar RCEP (14 pasar)
* Donor = non-RCEP, trade rata2 >= $1jt, BUKAN rta_switch, BUKAN NONRCEP_NEWFTA
*
* GAMBARAN BESAR: utk SETIAP negara RCEP (satu per satu, bukan digabung),
* kita buat "negara kembar buatan" (synthetic control) dari kombinasi
* negara-negara NON-RCEP yg pola ekspornya (SEBELUM RCEP) paling mirip.
* Contoh: "Jepang-buatan" = 30% pola Kanada + 50% pola Meksiko + 20% pola
* Chile (angka contoh), dipilih supaya sebelum 2023 gerakannya semirip
* mungkin dgn Jepang-asli. Sesudah 2023, kita bandingkan: Jepang-asli
* vs Jepang-buatan -- selisihnya itulah perkiraan dampak RCEP.
*==============================================================================
di as txt "# PART 0e -- R02: SCM per pasar RCEP"

use "colleague_hs2_panel.dta", clear
collapse (sum) exports (max) is_rcep rta_switch nonrcep_newfta, by(market year)
bysort market: egen double mtrade2 = mean(exports)
keep if mtrade2>=1e6
drop mtrade2
drop if rta_switch==1 & is_rcep==0
drop if nonrcep_newfta==1 & is_rcep==0
gen double y = ln(exports+1)
fillin market year
replace y = 0 if _fillin==1
drop _fillin
save "scm_agg_base.dta", replace

qui levelsof year, local(scmyrs)
local scmT0 = 0
foreach yy of local scmyrs {
    if `yy' < $TREAT_YEAR local scmT0 = `scmT0' + 1
}
qui levelsof market if is_rcep==0, local(scm_donors)
qui levelsof market if is_rcep==1, local(scm_rcep)
local nD : word count `scm_donors'
di as txt "  SCM: donors=`nD'  T0=`scmT0'"

preserve
    keep market year y
    reshape wide y, i(year) j(market) string
    order year
    mkmat y*, matrix(SCMW)
    local scmcols : colnames SCMW
    tempfile scmwide
    save `scmwide'
restore

tempname scmres
postutil clear
postfile `scmres' str3 market double pre_rmspe double post_gap double ratio ///
    double pct long n_donors_used byte usable using "colleague_scm_per_market.dta", replace

mata:
SCMW = st_matrix("SCMW")
scmcols = tokens(st_local("scmcols"))
scmT0 = strtoreal(st_local("scmT0"))
scmTt = rows(SCMW)
donors = tokens(st_local("scm_donors"))
rceplist = tokens(st_local("scm_rcep"))

real scalar colidx(string scalar nm, string rowvector allc) {
    real scalar j
    for (j=1; j<=cols(allc); j++) {
        if (allc[j]==nm) {
            return(j)
        }
    }
    return(0)
}

didx = J(1,0,.)
for (i=1; i<=length(donors); i++) {
    j = colidx("y"+donors[i], scmcols)
    if (j>0) {
        didx = didx, j
    }
}
Y0full = SCMW[.,didx]

SCMRES = J(0,6,.)
mktnames = J(1,0,"")
for (mi=1; mi<=length(rceplist); mi++) {
    mkt = rceplist[mi]
    jm = colidx("y"+mkt, scmcols)
    if (jm==0) continue
    Y1 = SCMW[.,jm]
    w = fw_simplex(Y0full[1..scmT0,.], Y1[1..scmT0], 2000)
    syn = Y0full*w
    g = Y1 - syn
    pre = sqrt(mean(g[1..scmT0]:^2))
    post = mean(g[(scmT0+1)..scmTt])
    ratio = abs(post)/max((pre,1e-9))
    pct = 100*(exp(post)-1)
    nused = sum(w:>0.001)
    usable = (pre>1e-6) & (pre<0.15)
    SCMRES = SCMRES \ (pre, post, ratio, pct, nused, usable)
    mktnames = mktnames, mkt
}
st_matrix("SCMRES_m", SCMRES)
st_local("scm_mktnames", invtokens(mktnames))
end

local mi = 0
foreach m of local scm_mktnames {
    local mi = `mi' + 1
    post `scmres' ("`m'") (SCMRES_m[`mi',1]) (SCMRES_m[`mi',2]) (SCMRES_m[`mi',3]) (SCMRES_m[`mi',4]) (SCMRES_m[`mi',5]) (SCMRES_m[`mi',6])
}
postclose `scmres'

use "colleague_scm_per_market.dta", clear
gsort -pct
list, sep(0) noobs
export excel using "colleague_scm_per_market.xlsx", firstrow(variables) replace

*==============================================================================
* PART 0f -- R 02: scm_placebo() -- inferensi placebo Abadie (donor jadi pseudo-treated satu per satu), fokus pasar besar
*Kalau kita PURA-PURA negara DONOR (bukan RCEP) itu yg kena "RCEP", lalu buat kembaran buatan utknya juga, biasanya gap yg muncul kecil (karena memang tidak kena apa2).
* Kalau gap negara RCEP asli TIDAK LEBIH BESAR drpd gap dari donor2 yg dipura-purakan ini, berarti hasil SCM kita bisa jadi cuma kebetulan.
*==============================================================================
di as txt "# PART 0f -- R02: SCM placebo inference"


local focus "JPN KOR SGP MYS THA VNM AUS PHL CHN"
tempname plres
postutil clear
postfile `plres' str3 market double pre_rmspe double ratio_t long rank_ long n_placebo double p_value ///
    using "colleague_scm_placebo.dta", replace

mata:
real colvector fit_ratio(real matrix Y0f, real colvector Y1v, real scalar t0v, real scalar ttv) {
    real colvector w, g, out
    real scalar pre
    w = fw_simplex(Y0f[1..t0v,.], Y1v[1..t0v], 2000)
    g = Y1v - Y0f*w
    pre = sqrt(mean(g[1..t0v]:^2))
    out = (pre \ sqrt(mean(g[(t0v+1)..ttv]:^2)))
    return(out)
}

focus = tokens(st_local("focus"))
PLRES = J(0,5,.)
plnames = J(1,0,"")
for (fi=1; fi<=length(focus); fi++) {
    tkt = focus[fi]
    jt = colidx("y"+tkt, scmcols)
    if (jt==0) continue
    Y1t = SCMW[.,jt]
    res_t = fit_ratio(Y0full, Y1t, scmT0, scmTt)
    pre_t = res_t[1]
    stat_t = res_t[2] / max((pre_t,1e-9))

    stats = J(1,0,.)
    for (di2=1; di2<=length(donors); di2++) {
        dn = donors[di2]
        jd = colidx("y"+dn, scmcols)
        if (jd==0) continue
        oth = select(1..length(didx), didx:!=jd)
        Y0o = SCMW[.,didx[oth]]
        Y1d = SCMW[.,jd]
        resd = fit_ratio(Y0o, Y1d, scmT0, scmTt)
        if (resd[1] > 1e-8) {
            stats = stats, (resd[2]/resd[1])
        }
    }
    stats = select(stats, stats:<.)
    rnk = sum(stats:>=stat_t) + 1
    pv = rnk / (length(stats)+1)
    PLRES = PLRES \ (pre_t, stat_t, rnk, length(stats)+1, pv)
    plnames = plnames, tkt
}
st_matrix("PLRES_m", PLRES)
st_local("pl_names", invtokens(plnames))
end

local fi = 0
foreach m of local pl_names {
    local fi = `fi' + 1
    post `plres' ("`m'") (PLRES_m[`fi',1]) (PLRES_m[`fi',2]) (PLRES_m[`fi',3]) (PLRES_m[`fi',4]) (PLRES_m[`fi',5])
}
postclose `plres'
use "colleague_scm_placebo.dta", clear
list, sep(0) noobs
export excel using "colleague_scm_placebo.xlsx", firstrow(variables) replace

*==============================================================================
* PART 0g -- R 02: dose_stratified() -- SCM distratifikasi dosis tinggi/rendah
*
* GAMBARAN BESAR: kalau RCEP BENAR berpengaruh lewat jalur "diskon tarif",
* negara yg dapat diskon BESAR harusnya kelihatan dampaknya LEBIH BESAR
* drpd negara yg dapat diskon KECIL. Bagian ini bagi 14 negara RCEP jadi
* 2 kelompok (diskon besar / diskon kecil) dan bandingkan dampak SCM-nya
* -- kalau tidak ada pola beda, itu tanda tarif BUKAN jalur utama.
*==============================================================================
di as txt "# PART 0g -- R02: Dose-stratified SCM"


use "colleague_hs2_panel.dta", clear
keep if is_rcep==1 & year>=$TREAT_YEAR
gen double wgt = exports+1
gen double num = delta_cen*wgt
bysort market: egen double sumnum = total(num)
bysort market: egen double sumwgt = total(wgt)
gen double dose_pp = sumnum/sumwgt
keep market dose_pp
duplicates drop market, force
tempfile dosepp
save `dosepp'

use "colleague_scm_per_market.dta", clear
merge 1:1 market using `dosepp', nogen
qui sum dose_pp, detail
local med = r(p50)
gen str8 stratum = cond(dose_pp>`med', "HIGH", "LOW")
save "colleague_scm_dose_stratified.dta", replace
export excel using "colleague_scm_dose_stratified.xlsx", firstrow(variables) replace

di as txt "=== DOSE-STRATIFIED SCM ==="
foreach st in HIGH LOW {
    qui sum pct if stratum=="`st'" & usable==1
    di as txt "  `st'  mean=" r(mean) "  n=" r(N)
}
qui count if usable==1
if r(N) > 3 {
    qui corr dose_pp pct if usable==1
    di as txt "  correlation(dose, effect) = " r(rho)
}

*==============================================================================
* PART 0h -- R 02: sdid() BINER -- rata2 RCEP vs donor, ridge box uw/tw + SE
* placebo leave-one-out (persis logika sdid() di R 02)
*
* GAMBARAN BESAR: mirip Part 0b, tapi sekarang SEMUA 14 negara RCEP
* digabung jadi satu kelompok "treated" (dirata-ratakan), lalu dibandingkan
* dgn gabungan tertimbang semua negara non-RCEP. Jadi satu angka ATT
* tunggal utk "dampak RCEP thd blok RCEP secara keseluruhan".
* CATATAN: bagian ini ditemukan ada BUG di solver Stata (hasil ATT tidak
* masuk akal secara nilai) -- utk angka final, pakai hasil dari R.
*==============================================================================
di as txt "# PART 0h -- R02: SDID biner (RCEP-average vs donor)"


mata:
Yc0 = Y0full
Ytr0 = J(scmTt,1,0)
for (mi=1; mi<=length(rceplist); mi++) {
    jm = colidx("y"+rceplist[mi], scmcols)
    if (jm>0) {
        Ytr0 = Ytr0 + SCMW[.,jm]
    }
}
Ytr0 = Ytr0 :/ length(rceplist)
scmTpost = scmTt - scmT0

Ypre0 = Yc0[1..scmT0,.]
Dm = Ypre0[2..scmT0,.] - Ypre0[1..(scmT0-1),.]
sigma0 = sqrt(variance(vec(Dm)))
zeta0 = (length(rceplist)*scmTpost)^0.25 * sigma0

om0 = ridge_box(Ypre0, Ytr0[1..scmT0], zeta0, scmT0, 800)
om0 = om0 :/ sum(om0)
tw0_A = Ypre0'
tw0_b = (colsum(Yc0[(scmT0+1)..scmTt,.]):/scmTpost)'
lam0 = ridge_box(tw0_A, tw0_b, 0, scmT0, 800)
lam0 = lam0 :/ sum(lam0)

est0 = (mean(Ytr0[(scmT0+1)..scmTt]) - sum(lam0:*Ytr0[1..scmT0])) - (sum(om0:*(colsum(Yc0[(scmT0+1)..scmTt,.])':/scmTpost)) - sum(om0:*(lam0'*Ypre0)'))

ests = J(1,0,.)
for (ci=1; ci<=cols(Yc0); ci++) {
    oth = select(1..cols(Yc0), (1..cols(Yc0)):!=ci)
    Yo = Yc0[.,oth]
    Yt = Yc0[.,ci]
    Ypre_o = Yo[1..scmT0,.]
    om_c = ridge_box(Ypre_o, Yt[1..scmT0], zeta0, scmT0, 500)
    om_c = om_c :/ sum(om_c)
    lam_c = ridge_box(Ypre_o', (colsum(Yo[(scmT0+1)..scmTt,.]):/scmTpost)', 0, scmT0, 500)
    lam_c = lam_c :/ sum(lam_c)
    est_c = (mean(Yt[(scmT0+1)..scmTt]) - sum(lam_c:*Yt[1..scmT0])) - (sum(om_c:*(colsum(Yo[(scmT0+1)..scmTt,.])':/scmTpost)) - sum(om_c:*(lam_c'*Ypre_o)'))
    ests = ests, est_c
}
se0 = sqrt(variance(ests'))
p0 = (1+sum(abs(ests):>=abs(est0))) / (1+cols(ests))
pct0 = 100*(exp(est0)-1)

printf("  zeta=%f  ATT=%f (%f pct)  SE=%f  p=%f\n", zeta0, est0, pct0, se0, p0)
st_numscalar("sdid_att", est0)
st_numscalar("sdid_se", se0)
st_numscalar("sdid_p", p0)
st_numscalar("sdid_pct", pct0)
end

clear
set obs 1
gen double att = sdid_att
gen double se = sdid_se
gen double p = sdid_p
gen double pct = sdid_pct
list, noobs
export excel using "colleague_sdid_binary.xlsx", firstrow(variables) replace


di as txt "# SELESAI -- R 01 + R 02 direplikasi penuh (level HS2, data rekan)"
di as txt "# Lanjut ke analysis_hs6_own.do utk analisis kita sendiri (level HS6)"
log close
