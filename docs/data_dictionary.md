# Data dictionary

Every table and column in `raw\cpv.db` that this project uses: what it holds, its unit and how many values are missing.

- Units and meanings come from the paper (Zagar & Mihelic 2022): Table 4 for `lab`, Table 5 for `ts_raw`, Table 6 for `process_features`. Where the paper doesn't give a unit, I say so.
- Type is what SQLite actually stores (number or text). DB Browser guessed the declared types (e.g. INTEGER for columns with decimals), so I don't go by those. `clean.sql` checks there's no text in the numeric `ts_raw` columns.
- NULL counts for `ts_raw` come from `clean.sql`. The others come from `SUM(col IS NULL)` on each table.

## 1. ts_raw (time series)

4,720,208 rows, one row every 10 s, 25 files loaded into one table (assumptions 3). Rows inside a batch are ordered by `rowid`.

| Column | Type | Unit | Meaning | NULLs |
|---|---|---|---|---|
| `timestamp` | text | n/a | Timestamp as it was in the file. 2 formats (assumptions 3) | 0 |
| `ts_iso` | text | n/a | Timestamp rebuilt as `YYYY-MM-DD HH:MM:SS` (or `HH:MM` for files 13, 15, 17, 23). Added in `clean.sql` | 0 |
| `campaign` | number | n/a | Campaign no. A campaign is 5 to 15 batches made one after the other (187 campaigns) | 0 |
| `batch` | number | n/a | Batch no. Same batch numbers as `lab` (1,005) | 0 |
| `code` | number | n/a | Product code (sub-family). One code per file (25 codes) | 0 |
| `tbl_speed` | number | tablets/h | Tablet press speed. 0 means the press is stopped | 2,206 |
| `fom` | number | rpm | Filling device speed | 17,291 |
| `main_comp` | number | kN | Main compression force, mean | 2,205 |
| `tbl_fill` | number | mm | Tablet fill depth | 2,191 |
| `SREL` | number | % | Relative standard deviation of the main compression force, calculated by the press | 2,244 |
| `pre_comp` | number | kN | Pre-compression force. The paper says it isn't really used for this product | 2,207 |
| `produced` | number | tablets | Good tablets made so far (running total). 0 = start-up (assumptions 6) | 2,494 |
| `waste` | number | tablets | Rejected tablets so far (running total) | 2,197 |
| `cyl_main` | number | mm | Cylindrical height of the tablet, main compression station | 2,301 |
| `cyl_pre` | number | mm | Cylindrical height of the tablet, pre-compression station | 2,494 |
| `stiffness` | number | N | Bottom punch stiffness. An equipment parameter | 2,207 |
| `ejection` | number | N | Max tablet ejection force. Rising values can mean the tablets are sticking to the tooling | 2,254 |

- 2,154 rows are blank in all 12 measurement columns (`explore.sql` query 5). I leave them out of every feature (assumptions 4).
- The paper gives `tbl_speed` in tablets/hour, but the values sit around 120 (e.g. batch 765). I think the real unit is thousands of tablets per hour, but the paper doesn't say, so I keep tablets/h.

## 2. lab (Laboratory.csv)

1,005 rows, one per batch. Grouped the same way as paper Table 4.

**Genealogy**

| Column | Type | Unit | Meaning | NULLs |
|---|---|---|---|---|
| `batch` | number | n/a | Batch no. | 0 |
| `code` | number | n/a | Product code (sub-family) | 0 |
| `strength` | text | mg/tablet | Strength label: `5MG`, `10M`, `20M`, `40M` (249 / 213 / 445 / 98 batches) | 0 |
| `size` | number | tablets | Target no. of tablets per batch. Codes 14 and 16 conflict with `normalization` (assumptions 7) | 0 |
| `start` | text | n/a | Start month as `mon.yy` with Slovenian month names, e.g. `nov.18`, `maj` = May, `avg` = Aug, `okt` = Oct | 0 |
| `api_code`, `api_batch` | number | n/a | API material code and batch no. | 0 |
| `smcc_batch`, `lactose_batch`, `starch_batch` | number | n/a | Excipient batch nos. | 0 |

**Incoming raw materials**

| Column | Type | Unit | Meaning | NULLs |
|---|---|---|---|---|
| `api_water` | number | % | Water in the API (loss on drying) | 26 |
| `api_total_impurities` | number | % | Total impurities in the API (HPLC) | 67 |
| `api_l_impurity` | number | % | Impurity L in the API (HPLC). Left out of the regression (assumptions 10) | 370 |
| `api_content` | number | % | Active ingredient content of the API | 2 |
| `api_ps01`, `api_ps05`, `api_ps09` | number | µm | API particle size at 10%, 50% and 90% cumulative volume | 26 each |
| `lactose_water` | number | % | Water in lactose (loss on drying) | 0 |
| `lactose_sieve0045`, `lactose_sieve015`, `lactose_sieve025` | number | % | Lactose left on the 0.045, 0.15 and 0.25 mm sieves | 0 |
| `smcc_water` | number | % | Water in silicified microcrystalline cellulose (SMCC) | 0 |
| `smcc_td`, `smcc_bd` | number | g/ml | SMCC tapped and bulk density | 0 |
| `smcc_ps01`, `smcc_ps05`, `smcc_ps09` | number | µm | SMCC particle size at 10%, 50% and 90% | 0 |
| `starch_ph` | number | n/a | Starch pH | 0 |
| `starch_water` | number | % | Water in starch (loss on drying) | 0 |

**Intermediate product (tablet cores and film-coated tablets)**

| Column | Type | Unit | Meaning | NULLs |
|---|---|---|---|---|
| `tbl_min_thickness`, `tbl_max_thickness` | number | mm | Core thickness, min and max | 0 |
| `fct_min_thickness`, `fct_max_thickness` | number | mm | Film-coated tablet thickness, min and max | 0 |
| `tbl_max_diameter`, `fct_max_diameter` | number | mm | Max diameter of cores and coated tablets. Not listed in Table 4; values 5.0 to 11.2, so mm | 0 |
| `tbl_min_weight`, `tbl_max_weight` | number | mg | Core weight, min and max | 10 each |
| `tbl_rsd_weight` | number | % | Core weight RSD. Comparable across strengths | 0 |
| `fct_rsd_weight` | number | % | Coated tablet weight RSD | 0 |
| `tbl_min_hardness`, `tbl_max_hardness`, `tbl_av_hardness` | number | N | Core hardness, min, max, average | 0 |
| `fct_min_hardness`, `fct_max_hardness`, `fct_av_hardness` | number | N | Coated tablet hardness, min, max, average | 0 |
| `tbl_tensile`, `fct_tensile` | number | N/mm² | Tensile strength, σ = 2F / (π t d) with hardness F in N and thickness t, diameter d in mm. The paper lists no unit; N/mm² follows from the formula. Comparable across strengths | 0 |
| `tbl_yield`, `batch_yield` | number | % | Yield of the compression step and of the whole batch | 0 |

**Final product (outcomes)**

| Column | Type | Unit | Meaning | NULLs |
|---|---|---|---|---|
| `dissolution_av` | number | % | Average % of API released in 30 min. Spec 80 to ~105 (assumptions 2) | 0 |
| `dissolution_min` | number | % | Minimum % of API released in 30 min. Always a whole number. Spec 60 to ~105 | 0 |
| `resodual_solvent` | number | % | Residual solvent (GC). Name spelled this way in the file | 0 |
| `impurities_total` | number | % | Total impurities in the final product (HPLC) | 0 |
| `impurity_o` | number | % | Impurity O (HPLC) | 0 |
| `impurity_l` | number | % | Impurity L (HPLC) | 0 |

All outcomes come from this table, never from `process_features` (assumptions 10).

## 3. process_features (Process.csv)

1,005 rows x 35 columns, the authors' per-batch features. I only use the columns below, to check my own features. The other 25 are features I didn't reproduce.

| Column | Type | Unit | Meaning | NULLs |
|---|---|---|---|---|
| `batch` | number | n/a | Batch no. | 0 |
| `code` | number | n/a | Product code. Used to join `normalization` | 0 |
| `tbl_speed_mean` | number | tablets/h | Authors' mean press speed, speed 0 excluded | 0 |
| `tbl_speed_change` | number | changes / factor | Authors' no. of speed changes, normalized | 0 |
| `tbl_speed_0_duration` | number | 10 s rows / factor | Authors' time at speed 0, normalized, weekends taken off | 0 |
| `startup_waste` | number | tablets | Authors' rejected tablets during start-up | 0 |
| `weekend` | text | n/a | `yes` (55 batches) or `no` (950) | 0 |

- The 6 outcome columns (`Drug release average (%)` and so on) hold the text `#N/A` for batches 988 to 1005, 108 values in total (assumptions 10). I don't use them.

## 4. normalization (Normalization.csv)

25 rows, one per product code. Column names have spaces, so they need double quotes in SQL.

| Column | Type | Unit | Meaning | NULLs |
|---|---|---|---|---|
| `"Product code"` | number | n/a | Product code, joins to `code` | 0 |
| `"Batch Size (tablets)"` | number | tablets | Batch size for the code | 0 |
| `"Normalisation factor"` | number | n/a | Batch size / 100,000. From 2.4 to 24 | 0 |

- Factors 11, 12 and 24 are stored as whole numbers, so dividing by them needs `* 1.0` (assumptions 7).

## 5. batch_features (mine, from features.sql)

1,005 rows, one per batch.

| Column | Type | Unit | Meaning | Range | NULLs |
|---|---|---|---|---|---|
| `batch` | number | n/a | Batch no. | 1 to 1005 | 0 |
| `tbl_speed_mean` | number | tablets/h | Mean press speed, rows with speed 0 left out | 60.22 to 271.68 | 0 |
| `tbl_speed_0_duration` | number | 10 s rows / factor | No. of rows with speed 0, divided by the factor. x 10 gives seconds | 10.0 to 4583.96 | 0 |
| `startup_waste` | number | tablets | Max `waste` while `produced` = 0 | 32 to 33,257 | 0 |
| `tbl_speed_change` | number | changes / factor | No. of speed changes vs the last non-blank speed, divided by the factor | 0.3125 to 111.875 | 0 |

## 6. Views (from validation.sql and export.sql)

| View | Rows | What it holds |
|---|---|---|
| `features_view` | 4,020 | My value and the authors' value for each batch x feature (1,005 x 4) |
| `mismatch_view` | 1,060 | Batch x feature rows that fail the tolerance, with `code`, `weekend` and `raw_gap` |
| `gap_summary_view` | 58 | No. of batches per `raw_gap` value for each feature, plus `gap_hours` for speed-0 time |
| `minitab_view` | 1,005 | One row per batch, 36 columns: lab results, my 4 features (speed-0 time blank for weekend batches), the authors' press features and campaign. Exported to `data/minitab.csv` for Minitab |
