# Data

The scripts expect the files below at these paths. None of them is produced by
this repository.

## Public sources

| Path | Contents | Source |
|---|---|---|
| `UK-MPD.xlsx` | UK Monetary Policy Event-Study Database: window surprises and the target, path and QE factors | Braun, Miranda-Agrippino and Saha (2025), Bank of England |
| `raw/dl_ea/EA-MPD.xlsx` | Euro Area Monetary Policy Event-Study Database | Altavilla et al. (2019) |
| `raw/dl_us/USMPD.xlsx` | US Monetary Policy Event-Study Database | Federal Reserve Bank of San Francisco |
| `UKMD/UKMD_March_2026/raw_uk_md.csv` | UK-MD monthly macroeconomic dataset, March 2026 vintage | UK-MD |
| `data.csv` | Replication file of Jarocinski and Karadi (2020) | the authors |
| `derived/uk_yc_real_daily.csv`, `derived/uk_yc_short_daily.csv` | Bank of England daily yield curves (nominal, real, implied inflation; short end and bank liability curve), one column per series, keyed by `date` | Bank of England |
| `derived/uk_eri_daily.csv` | Sterling effective exchange rate index, daily | Bank of England |
| `derived/uk_corp_oas_boe.csv` | UK corporate bond spread | Bank of England |
| `derived/us_gsw_daily.csv` | US Treasury yields from the Gurkaynak-Sack-Wright curve, daily | Federal Reserve Board |
| `derived/ea_md.csv` | Euro-area monthly macroeconomic series | EA-MD |
| `raw/dl_fx/ecb/eurofxref-hist.csv` | ECB euro reference exchange rates, daily | ECB |

`add_ecb_same_day.py` adds a column `ECB_same_day` to the `surprises` and
`factors` sheets of `UK-MPD.xlsx` (1 on the day of an ECB decision). The scripts
do not need that column: they take the ECB dates from the EA-MPD.

## Licensed sources (not in the repository)

Place these in `data/licensed/`, which `.gitignore` excludes.

| Path | Contents | Used by |
|---|---|---|
| `licensed/lseg_daily.csv` | Daily exchange rates, stock indices, German and US government bond yields (LSEG Workspace) | daily checks on stock prices, sterling, Treasury yields |
| `licensed/bbg_lc61.csv` | UK corporate bond spread (Bloomberg) | `uk_braun_var` |
| `licensed/ea_daily.csv` | Euro-area daily series: 1-year Bund, CISS, Euro Stoxx 50 (LSEG Workspace) | `ea_proxy_var` |
| `licensed/brent_daily.csv` | Brent oil price, daily (LSEG Workspace) | `uk_ecb_inflation` |
