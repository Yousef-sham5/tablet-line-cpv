# Mismatches: my features vs the authors'

This file explains every difference between my 4 features (`batch_features`) and the authors' values in `Process.csv` (`process_features`). All numbers come from `sql/validation.sql`.

- Batches compared: 1005
- Match rule: `ABS(mine - authors) <= 1e-6 * ABS(authors)` (assumptions 12)
- Summary: `validation/agreement_table.csv`

## Summary

| Feature | Matched | % | Reason for misses |
|---|---|---|---|
| `tbl_speed_mean` | 1005 / 1005 | 100.0 | none |
| `startup_waste` | 1005 / 1005 | 100.0 | none |
| `tbl_speed_0_duration` | 950 / 1005 | 94.527 | weekend downtime (section 2) |
| `tbl_speed_change` | 0 / 1005 | 0.0 | first row and blank rows (section 1) |

To compare raw counts, I multiplied each difference by the normalization factor: `raw_gap = (authors - mine) x factor` in `mismatch_view`. For `tbl_speed_change` the gap is in speed changes, and for `tbl_speed_0_duration` it's in 10 s rows.

## 1. tbl_speed_change (0 / 1005)

Mine is lower than the authors' in every batch. There are 43 different gaps (query 3).

**Gap of 1 (947 batches).** The authors count changes with pandas `diff() != 0`. On the first row of a batch, `diff()` gives NaN because there's no row before it, and NaN != 0 is true, so the first row counts as a change. I start comparing from the second row, so my count is 1 lower.

**Gap above 1 (58 batches, gaps from 3 to 305).** These batches have blank `tbl_speed` rows. pandas counts a change on the blank row and again on the row after it, since both give NaN in `diff()`. I skip blank rows and compare to the last non-blank speed (assumptions 9), so a blank only counts for me if the speed is different on each side of it.

Example, batch 765 (code 17, factor 9.6, 3249 rows):
- mine 1.5625 x 9.6 = 15 changes, authors 1.875 x 9.6 = 18 changes, gap 3
- row 2 is blank, with speed 0 before and after it
- gap = 1 (first row) + 1 (blank row) + 1 (row after the blank) = 3

I recomputed all 4 features for batch 765 in Excel. Mean, speed-0 time and start-up waste match my SQL and the authors. For speed changes, my rule gives 15 and the pandas rule gives 18, and the 3 extra are the first row, the blank row and the row after it.

Bigger gaps come with more blank rows. Batch 154 has 304 blank speed rows and a gap of 305.

I kept my rule. A blank row is a missing reading, so I don't count it as the press changing speed.

## 2. tbl_speed_0_duration (950 / 1005)

All 55 misses have `weekend` = yes, and there are 55 weekend batches in total. So every weekend batch misses and every other batch matches (query 2 check: no 'no' row). Mine is always higher, which is why `raw_gap` is negative.

The paper says weekend and holiday downtime was taken off the time at speed 0, but the shared code doesn't show how. I didn't subtract it (assumptions 8).

Size of the gaps (query 3, `gap_hours = raw_gap x 10 / 3600`):
- 35 batches are whole days: 33 x 48 h (17280 rows), batch 956 72 h, batch 277 96 h
- 5 batches are 48 h + 1 row (17281 rows)
- 15 batches aren't whole days, between 33 h and 69 h

So for most batches the authors took off whole weekend days. For the other 15 I couldn't work out the rule. 4 of them (241, 678, 729, 740) have the exact same gap of 14764.8 rows (41.01 h), which isn't a whole no. of rows, so it looks like a fixed amount of time was taken off. I'm leaving this as an open point because that part of the code isn't shared.

## 3. What matched

- `tbl_speed_mean` and `startup_waste` match on all 1005 batches.
- Factor 4.8 for codes 14 and 16: all 9 non-weekend batches with these codes match on `tbl_speed_0_duration`. With the lab batch size (factor 48) they would be 10x off, so the authors used 4.8 as well (assumptions 7).

## 4. What this means for the analysis

- `tbl_speed_mean` and `startup_waste` can be used as they are.
- `tbl_speed_change`: the difference comes only from the counting rule. Most batches shift by 1 change, and the 58 batches with blank rows shift by more, so the authors' values over-count changes in those batches.
- `tbl_speed_0_duration`: for the 55 weekend batches, mine includes the weekend downtime. In Minitab I use [my values / the authors' values / leave out the weekend batches] for this feature.
