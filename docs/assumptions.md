# Assumptions and Data Decisions

This file lists every choice I made about the data before analysing it. Most of these explain differences between my numbers and the authors' numbers, so I wrote them down first.

I confirmed the choices in sections 4, 7, 8, 9, 10 and 11 on 2026-12-06, before writing any feature queries.

## 1. Data source

- Dataset: Zagar, J. & Mihelic, J. (2022). Big data collection in pharmaceutical manufacturing and its use for product quality predictions. *Scientific Data* 9, 99. https://doi.org/10.1038/s41597-022-01203-x
- Files: figshare collection https://doi.org/10.6084/m9.figshare.c.5645578 (collection version 3, each file version 1), downloaded 2026-12-05.
- Files used: `Laboratory.csv`, `Process.csv`, `Normalization.csv`, `Process.zip` (25 time-series files, one per product code), `Code availability.docx`.
- Figshare does not list a license for the data, so this repo does not include any raw or derived data files. Anyone reproducing this needs to download the files from the link above.

## 2. Specification limits

The paper does not give the spec limits in the text. They do show up on the capability plots (Fig. 1 and Fig. 2), so I took them from there:

| Attribute | LSL (%) | USL (%) | Published Ppk | Where from |
|---|---|---|---|---|
| `dissolution_av` | 80 | ~105 | 1.05 | Fig. 1 |
| `dissolution_min` | 60 | ~105 | 1.52 | Fig. 2 |

- The LSL lines sit right on axis ticks (80 and 60), so I'm confident about those.
- The USL line sits between the last tick (104) and the edge of the plot, so I read it as 105. It could be off by about 1%. This mainly matters for `dissolution_min`, where the upper side gives the lower Ppk.
- Check: before splitting by strength, I ran capability on all 1,005 batches with these limits and got Ppk = 1.05 and 1.53 (paper 1.05 and 1.52), so my limits and data match the paper. The small gap on the second one comes from reading the USL off the plot.
- The paper only reports Ppk for all strengths pooled. I'm assuming the same limits apply to each strength (5, 10, 20, 40 mg) because the paper doesn't give separate ones.

## 3. Time-series import and timestamps

- All files use `;` as the separator.
- I loaded all 25 time-series files into one table because they have the same 16 columns.
- 21 files use `YYYY-MM-DD HH:MM:SS`. Files 13, 15, 17 and 23 use `DDMMYYYY HH:MM` with no seconds. I converted these to `YYYY-MM-DD HH:MM`. The seconds can't be recovered, so about 6 rows share each minute in those files. Run lengths for batches in these files can be off by up to 1 minute, which doesn't matter when batches run for hours.
- Because of this, I order rows inside a batch by `rowid` (the original file order), not by timestamp. File order is already in time order apart from 2 places (one in file 16, one in file 17).

## 4. Empty values and gaps

- DB Browser 3.13.1 imported blank cells as NULL. I checked this with counts (`tbl_speed` 2,206 NULL, `fom` 17,291, `lab.api_l_impurity` 370, and 0 empty strings), so blanks don't get read as 0.
- Rows where every measurement is blank (about 2,150 rows) are left out of all features. The paper says gaps were removed, but these rows are still in the files.
- Rows with only some blanks are kept. SQL's `AVG`, `MIN` and `MAX` skip NULLs, so they don't affect those features.
- Gaps: in the 21 files with seconds, a gap is anything over 10 s between rows. In the 4 files without seconds, I can only detect gaps over 1 min.

## 5. Dates outside the paper's range

- The paper says Nov 2018 to Apr 2021. 44 batches have timestamps outside that range (query 7 in `explore.sql`):
  - 7 batches dated 12 May or 12 June 2018: 64, 65, 67, 68 (file 10) and 73, 75, 76 (file 23).
  - 37 batches dated May to Dec 2021, all between batch 840 and 1005 (files 13, 17 and 23). The latest is 3 Dec 2021 (batch 928).
- In all 44 batches the day is 12 or less, so the day and month could be swapped. Swapping them puts the dates back inside the range or just after it (the last batches move to early May 2021). For example, 2018-05-12 becomes 5 Dec 2018, and the lab `start` column says dec.18 for batches 64 to 68. Also, batch 1001 starts at 2021-06-05 00:20, three minutes after batch 1000 ends at 2021-05-06 00:17. That only makes sense if 1001 really started on 6 May.
- So I think some dates got their day and month swapped before the files were shared, maybe when they were saved in Excel. I can't confirm that, so I didn't change any dates.
- Swapped dates that still land inside the range can't be found this way, so I don't trust any absolute date.
- Run lengths are not affected. If a batch mixed swapped and normal dates, its run length would be weeks or months, but the longest batch is 116 h (batch 277, which runs over a weekend).
- For control charts, I use batch number as the time order instead of dates. Batch number follows the lab `start` month in 1,003 of 1,004 steps, so it's a reliable order.
- The lab `start` column uses Slovenian month abbreviations: maj = May, avg = Aug, okt = Oct.

## 6. Start-up vs production phase

- Start-up = rows where `produced` = 0, meaning no good tablets made yet. This comes from the paper and the authors' code.
- Production = rows where `produced` > 0. The paper doesn't define this exactly, so this is my assumption.
- `waste` is a running total, so start-up waste = the largest `waste` value during start-up (same as the authors' code).

## 7. Normalization by batch size

- Speed changes, time at speed 0 and total waste get divided by the product code's factor from `Normalization.csv` (factor = batch size / 100,000). This matches the authors' code.
- Conflict: for product codes 14 and 16, `Laboratory.csv` says the batch size is 4,800,000 tablets, but `Normalization.csv` says 480,000 (factor 4.8). I used 4.8 to match the authors. If the lab value is the correct one, my normalized features for those codes would be 10x too high.
- `tbl_speed_0_duration` is a count of 10-second rows divided by the factor. Multiplying by 10 gives seconds (per factor).

## 8. Weekends and holidays

- The paper says weekend and holiday downtime was subtracted from time at speed 0, but it doesn't say how they found that time, and the shared code doesn't do it.
- I don't subtract it. All 55 batches with `weekend` = yes miss the authors' `tbl_speed_0_duration` and every other batch matches (`validation/mismatches.md` section 2). In Minitab I left this feature blank for the weekend batches.

## 9. Speed-change count

- The authors count a change wherever `diff()` is not 0 in pandas. That also counts the first row of each batch and any row next to a blank as a change.
- I count a change only when the speed is different from the previous non-blank row. My counts may come out slightly lower, and this is a known reason for mismatches.

## 10. Laboratory data

- Missing values: `api_l_impurity` 370, `api_total_impurities` 67, `api_water` / `api_ps01` / `api_ps05` / `api_ps09` 26 each, `tbl_min_weight` and `tbl_max_weight` 10, `api_content` 2. The paper says the missing API results all come from one API supplier.
- I leave `api_l_impurity` out of the regression because 37% of it is missing. For the others, I give N for each analysis.
- `dissolution_min` is always a whole number (all 1,005 values), so its histogram looks spiky and a normality test might fail even if the process is fine. The Anderson-Darling test did fail for all 4 strengths (p < 0.05), so the README gives the per-strength Ppk values as approximate.
- The solvent column is spelled `resodual_solvent` in the file. I kept the original name.
- `Process.csv` has the Excel error text `#N/A` in all 6 quality columns (drug release average and min, residual solvent, total impurities, impurity O, impurity L) for batches 988 to 1005. `Laboratory.csv` has real values for these batches. I found this with a `typeof()` check (18 text values per column). Because of this, I always take dissolution and the other quality results from the `lab` table, never from `process_features`.

## 11. Features I'm reproducing

| Feature | Definition | Normalized? |
|---|---|---|
| `tbl_speed_mean` | Mean press speed, ignoring rows where speed = 0 | No |
| `tbl_speed_change` | Number of speed changes in the batch | Yes |
| `tbl_speed_0_duration` | Number of rows with speed = 0 | Yes |
| `startup_waste` | Max `waste` while `produced` = 0 | No |

## 12. Validation tolerance

I set this on 2026-12-08, before running `validation.sql`.

- I compare my 4 features to the authors' values in `Process.csv` using a small relative tolerance. Exact `=` would fail on numbers that really are the same, because the authors' file stores about 10 significant digits (for example 99.86465621) and I rounded mine to 8 decimals.
- A batch matches if `ABS(mine - authors) <= 0.000001 * ABS(authors)`, which is 0.0001% relative. I wrote it as a multiplication so an authors' value of 0 can't cause a divide by zero.
- Why this size: rounding to 10 significant digits changes a value by less than 1 part in a billion. The smallest real difference is one 10 s row or one speed change. The biggest batch has 41,710 rows, so one extra row is at least 1/41,710 = 0.0024% of a count. 0.0001% sits between the two, so rounding differences pass and real differences fail.
- I didn't use 1%. With 1%, a batch with a lot of speed changes would pass even when it's 1 change off, while a batch with few changes would fail. I want every real difference to show up so I can explain it in `validation/mismatches.md`.
- For the two normalized features I also check the raw gap, `(authors - mine) * factor`, which turns the difference back into rows or changes.

## 13. Regression

The data is observational (normal production, no planned experiments), so regression results only show associations between variables.

- Response: `dissolution_min`. Inputs: the 18 raw-material results, `tbl_tensile`, `tbl_rsd_weight`, `main_comp_force_mean` and 3 of my features (`tbl_speed_mean`, `tbl_speed_change`, `startup_waste`). Strength goes in as a categorical term (`strength_num`) because each strength has its own average.
- Left out: `api_l_impurity` (37% missing, section 10), `tbl_speed_0_duration` (blank for the 55 weekend batches, section 8), `tbl_fill_mean` (it mostly reflects tablet size), and `ejection_mean` and `stiffness_mean` (not in my plan).
- N = 936, because 69 batches miss at least one API result.
- I cut the inputs down with backward elimination at α = 0.05. This is a screening step, so I treat the kept inputs as things to watch.
