# BoE and ECB meetings

What happens to the high-frequency surprise of a Bank of England announcement when
the ECB decides on the same day, or shortly before? MATLAB code for the checks
behind that question, built on the UK Monetary Policy Event-Study Database
(UK-MPD) and the proxy VAR of Braun, Miranda-Agrippino and Saha (2025).

In 1997-2019, 126 of the 256 MPC announcements fall on the day of an ECB
decision. The MPC speaks at 12:00 London time and the ECB at 12:45, so the
30-minute window around the MPC closes before the ECB is heard.

## How to run

Open a script from the repository root in MATLAB, choose the settings at the top
and press Run (F5). Each script adds the function folders to the path itself,
prints its tables, and writes figures to `results/figures/` and tables to
`results/output/`. The code has been tested in GNU Octave; it uses base MATLAB
only.

## Scripts

### The calendar and the surprises

| Script | Question |
|---|---|
| `ecb_overlap.m` | When did the MPC decide on the same day as the ECB? Timeline, day of the month, announcement time, counts by year; the two sets of surprises on those days; mean and dispersion of the surprises by maturity on shared and other days. |
| `ecb_shared_days.m` | What is different on shared days: correlation of the two surprises, and the response of sterling in the window, over the day and after. |
| `boe_predicts_ecb.m` | Do the Bank of England surprises predict those of the ECB that follow 45 minutes later? |
| `ecb_channel.m` | Five checks for a channel from the ECB to the Bank of England surprise, and whether UK markets hold back on shared days. |
| `ecb_order.m` | The order of the decisions: size of the surprise by the time since the last ECB decision, and the target shock by group of events (shared day, ECB earlier in the month, neither). |
| `ecb_inflation.m` | Does the bank that speaks first reveal news about inflation? Break-evens, real yields and the oil price by the order of the decisions. |
| `fed_order.m` | The same ordering checks with the FOMC. |

### How much of the surprise is in the close

| Script | Question |
|---|---|
| `ecb_level_timing.m` | The level and the timing of the surprise on shared days; how much of every window move is in the price at the close; the target shock from the surprises that held and from those taken back. |
| `fomc_taken_back.m` | The same check for scheduled FOMC statements, drawn next to the United Kingdom. |

### The proxy VAR

| Script | What it does |
|---|---|
| `braun_var.m` | The monthly proxy VAR of Braun, Miranda-Agrippino and Saha (2025), with the option of leaving out the events on the day of an ECB decision. |
| `braun_var_zero.m` | The shared days set to zero in the instrument. |
| `braun_var_reextract.m` | The target, path and QE factors extracted again without the shared days. |
| `braun_var_target_ecb.m` | The target shock from the shared days only and from the other days only. |
| `braun_var_ecb_period.m` | The shared days and the years 2001-2008; contribution of each month to the responses. |
| `braun_var_jk.m` | The poor man's sign restriction of Jarocinski and Karadi (2020) on shared and other days. |
| `braun_var_ecb_news.m` | A wider UK surprise that adds the news on ECB decision days. |
| `braun_var_timing.m` | The level and the timing of the surprise as separate instruments. |
| `braun_var_daily.m` | The target, path and QE factors rebuilt from the change of the same seven rates over the whole day of each event (`factors = 'daily'` in `uk_braun_var`; `uk_daily_surprises`, `uk_daily_factor_check`), compared with the window factors and used as the instrument on shared days, on the baseline and on all events. |
| `braun_var_sterling.m` | The window change of the pound as the instrument in place of the target factor, on shared days, on the baseline and on all events (`instrument = 'sterling_usd'` or `'sterling_eur'` in `uk_braun_var`). A robustness check: the pound is a weak instrument at monthly frequency. |
| `ea_var.m` | The counterpart for the euro area, with the option of leaving out the ECB decisions on the day of an MPC announcement. |
| `ea_var_factors.m` | The ECB target, timing, forward-guidance and QE factors rebuilt from the EA-MPD as in Altavilla et al. (2019) (`ea_factors`), each used as the instrument with every ECB decision, without the days shared with the MPC, and with those days only. |

## Layout

```
*.m                  settings scripts (one per question)
matlab/diagnostics   the checks: uk_ecb_*.m, uk_fed_order.m, us_taken_back.m, uk_boe_predicts_ecb.m
matlab/uk            uk_braun_var.m (the proxy VAR) and its helpers, uk_mpd.m (reader of the UK-MPD)
matlab/us            ea_proxy_var.m, read_mpd_sheet.m (reader of the EA-MPD and US-MPD)
matlab/core          proxy_var_run.m
matlab/util, plot    small helpers
data/                see data/README.md
```

## Data

The scripts read the files listed in `data/README.md`. Series from LSEG
Workspace and Bloomberg are licensed and are not in the repository; the scripts
that need them say so and skip the parts that depend on them where they can.

## Notes

- `matlab/util/ecb_rate_changes.m` is a hand-written list of ECB rate changes,
  1999-2019. Its dates are all EA-MPD dates, but the sizes have not been checked
  against the ECB's official record.
- The EA-MPD stores its dates from December 2023 as text; the reader skips those
  rows. This does not affect any run that ends in 2019.

## References

Altavilla, C., L. Brugnolini, R. Gurkaynak, R. Motto and G. Ragusa (2019),
"Measuring euro area monetary policy", Journal of Monetary Economics.

Braun, R., S. Miranda-Agrippino and T. Saha (2025), "Measuring monetary policy in
the UK: the UK Monetary Policy Event-Study Database", Journal of Monetary Economics.

Jarocinski, M. and P. Karadi (2020), "Deconstructing monetary policy surprises:
the role of information shocks", American Economic Journal: Macroeconomics.
