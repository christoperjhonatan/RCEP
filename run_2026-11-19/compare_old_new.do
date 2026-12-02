clear all
set more off
set type double
cd "C:\Users\chris\RCEP_local\run_2026-11-19"
capture log close
log using "cmp2.log", replace text

* NEW
use "rcep15_MASTER_LONG.dta", clear
describe, short
di "NEW total rows: " _N
count if flow=="X"
tab home_iso3 if flow=="X", missing
keep if home_iso3=="IDN" & flow=="X"
keep partner_iso3 hs6 year value_usd ahs mfn rcep_staged rcep_day_one rcep_end tariff_flag
foreach v in value_usd ahs mfn rcep_staged rcep_day_one rcep_end tariff_flag {
    rename `v' `v'_new
}
tempfile newd
save `newd'

* OLD
use "C:\Users\chris\RCEP_local\rcep15_MASTER_LONG.dta", clear
di "OLD total rows: " _N
keep if home_iso3=="IDN" & flow=="X"
keep partner_iso3 hs6 year value_usd ahs mfn rcep_staged rcep_day_one rcep_end tariff_flag
foreach v in value_usd ahs mfn rcep_staged rcep_day_one rcep_end tariff_flag {
    rename `v' `v'_old
}
merge 1:1 partner_iso3 hs6 year using `newd'
tab _merge
di "--- trade value identik? ---"
count if _merge==3 & abs(value_usd_old-value_usd_new)>0.5
di "--- tarif berubah (baris IDN-X yg match) ---"
foreach v in ahs mfn rcep_staged rcep_day_one rcep_end tariff_flag {
    qui count if _merge==3 & (`v'_old!=`v'_new | (missing(`v'_old)!=missing(`v'_new)))
    di "`v' berubah: " r(N)
}
gen byte chg = (rcep_staged_old!=rcep_staged_new | missing(rcep_staged_old)!=missing(rcep_staged_new)) | (ahs_old!=ahs_new | missing(ahs_old)!=missing(ahs_new)) | (mfn_old!=mfn_new | missing(mfn_old)!=missing(mfn_new))
tab partner_iso3 if chg==1 & _merge==3
tab year if chg==1 & _merge==3
log close

