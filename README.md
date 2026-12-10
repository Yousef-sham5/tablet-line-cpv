# Continued Process Verification of a Commercial Tablet Line

## Overview

After a drug is approved, the FDA expects the manufacturer to keep checking that the process stays in control (Continued Process Verification, CPV). I applied CPV to a public dataset of 1,005 real production batches of a film-coated tablet in 4 strengths (5, 10, 20, 40 mg). The paper that shared the data is about quality prediction, so the CPV framing is mine. My quality attribute is dissolution, the % of drug released in 30 minutes.

Using SQL (SQLite), Minitab and Excel, I:

1. Cleaned 4.72 million rows of 10-second tablet press data and rebuilt 4 of the authors' per-batch features.
2. Checked my features against the authors' values and explained every mismatch.
3. Reproduced the paper's capability results (Ppk) and repeated them per strength.
4. Ran I-MR control charts on dissolution and on two press settings.
5. Fit a regression to find which inputs move with dissolution, and wrote a monitoring plan.

**Key results**

- My features match the authors on all 1,005 batches for press speed and start-up waste and on 950 for time at speed 0 (all 55 misses are weekend batches).
- Pooled Ppk matches the paper: 1.05 for average dissolution and 1.53 for minimum dissolution (paper 1.52).
- Per strength, average dissolution has Ppk 1.10 for 20 mg and 1.02 for 40 mg, below the common 1.33 target. The pooled number hides this.
- No batch failed spec, but 14 minimum dissolution results fall outside the control limits (11 in 20 mg), and 13 of them happen mid-campaign.
- Strength plus 8 inputs explain 32.9% of the variation in minimum dissolution (associations only).

**Setup:** data from Zagar & Mihelic (2022), *Scientific Data* 9, 99. Spec limits from the paper's Figs 1 and 2: `dissolution_av` 80 to 105%, `dissolution_min` 60 to 105% (the 105 was read off the plot). Tools: DB Browser for SQLite 3.13.1, Minitab, Excel. My data choices are in [`docs/assumptions.md`](docs/assumptions.md) and the columns in [`docs/data_dictionary.md`](docs/data_dictionary.md).

## Data and SQL pipeline

The data has lab results per batch, the press time series (25 files, 4,720,208 rows) and the authors' per-batch features. Problems I found and handled: two timestamp formats (4 files have no seconds), 44 batches with day/month-swapped dates (so I use batch number as the time order), 2,154 fully empty rows, SQLite integer division on the batch-size factors, and `#N/A` text in the authors' quality columns (so dissolution always comes from the lab table).

| File | What it does |
|---|---|
| `import.sql`, `clean.sql` | Load the files, check NULLs and types, build one ISO timestamp column |
| `explore.sql` | 7 checks: rows per batch, run length, stops, empty rows, gaps, dates |
| `features.sql` | Build `batch_features` (1,005 rows x 4 features) |
| `validation.sql` | Compare my features with the authors' |
| `batch_765.sql` | Pull one batch for an Excel hand check |
| `export.sql` | Join everything into one 1,005 x 36 table for Minitab |

## Feature check against the authors

A batch matches if `ABS(mine - authors) <= 1e-6 x ABS(authors)`, chosen before the check so that rounding passes but one extra row or speed change fails.

| Feature | Matched |
|---|---|
| `tbl_speed_mean` (mean press speed) | 1005 / 1005 |
| `startup_waste` (rejects before the first good tablet) | 1005 / 1005 |
| `tbl_speed_0_duration` (time at speed 0) | 950 / 1005 |
| `tbl_speed_change` (number of speed changes) | 0 / 1005 |

1. **Time at speed 0** misses only the 55 weekend batches. The authors subtracted weekend downtime with a rule I couldn't reproduce, so I left these 55 out in Minitab.
2. **Speed changes** differ only in counting. The authors' pandas `diff()` counts the first row (947 batches off by 1) and blank readings (58 batches off by more).
3. **Excel hand check** of batch 765 (3,249 rows) reproduces all 4 features: 15 speed changes by my rule and 18 by the pandas rule.

Details: [`validation/mismatches.md`](validation/mismatches.md).

## Capability (Ppk)

Ppk is the distance from the average to the nearest spec limit in standard deviations, divided by 3. Ppk 1 means 3 standard deviations of room; 1.33 is a common target. Minitab Capability Analysis (Normal), subgroup size 1.

| Ppk | Pooled | 5 mg | 10 mg | 20 mg | 40 mg |
|---|---|---|---|---|---|
| `dissolution_av` | 1.05 (paper 1.05) | 1.38 | 1.46 | **1.10** | **1.02** |
| `dissolution_min` | 1.53 (paper 1.52) | 1.50 | 1.78 | 1.94 | 1.90 |
| N | 1005 | 249 | 213 | 445 | 98 |

| Average, per strength | Minimum, per strength |
|---|---|
| ![Figure 1](figures/09_cap_av_by_strength.png) | ![Figure 2](figures/10_cap_min_by_strength.png) |

*Figures 1 and 2. Capability per strength. Pooled versions: `figures/01` and `02`.*

1. **The risk sits in 20 and 40 mg.** Both are below 1.33 on the lower spec side, because their averages are the lowest (89.2 and 88.1%).
2. **No batch was out of spec.** The Ppk values are predictions from the fitted curve.
3. **Normality fails for most groups** (Anderson-Darling p < 0.05 in 6 of 8; `figures/07`, `08`), mostly because `dissolution_min` is reported in whole numbers. I kept normal Ppk like the paper and read the per-strength values as approximate.

## Stability (I-MR of minimum dissolution)

I-MR charts per strength in batch order, with tests 1 (point beyond 3 sigma), 2 (9 in a row on one side), 5 and 6.

| Strength | N | Center | Control limits | Test 1 points | MR test 1 points |
|---|---|---|---|---|---|
| 5 mg | 249 | 89.20 | 79.92 to 98.48 | 2 | 2 |
| 10 mg | 213 | 85.75 | 76.22 to 95.29 | 0 | 2 |
| 20 mg | 445 | 84.11 | 75.74 to 92.48 | 11 | 6 |
| 40 mg | 98 | 82.78 | 70.66 to 94.89 | 1 | 2 |

![Figure 3](figures/05_imr_min_20m.png)

*Figure 3. I-MR of minimum dissolution for 20 mg. Other strengths: `figures/03`, `04`, `06`.*

1. **In spec while flagged.** The lowest result is 74% against a 60% limit, yet every strength has flagged points. 20 mg has the most, spread over the whole run.
2. **Most flags are mid-campaign.** A campaign is a run of back-to-back batches of one product. 13 of the 14 test 1 points are mid-campaign, so most of the variation builds up during runs.
3. **One clear 5 mg event:** in campaign 109, batches 446 to 451 run at 96 to 100%, then drop to 86% with the same raw-material lots.

## Press parameters

Compression force and fill depth (the authors' features), charted for one product code because codes in the same strength run at different settings. Code 17 is the biggest (207 batches, 20 mg).

| Code 17 | Center | Control limits | Test 1 points |
|---|---|---|---|
| Compression force (kN) | 6.57 | 5.26 to 7.87 | 26 |
| Fill depth (mm) | 6.53 | 6.32 to 6.75 | 74 |

| Compression force | Fill depth |
|---|---|
| ![Figure 4](figures/11_imr_force_code17.png) | ![Figure 5](figures/12_imr_fill_code17.png) |

1. **These are adjusted parameters.** Fill depth looks like a staircase: it is reset between campaigns to hold tablet weight, and force follows. The batch-to-batch wobble is tiny, so every reset gets flagged.
2. **One force outlier:** batch 789 at 17.6 kN, but its tensile strength and dissolution look normal, so it may be a recording problem.

## What moves dissolution (regression)

`dissolution_min` against 18 raw-material results, tensile strength, weight RSD, compression force and 3 of my SQL features, with strength as a categorical term (N = 936; 69 batches miss an API result). Backward elimination then removed inputs one at a time until all had p ≤ 0.05.

| Model | Inputs | R² | R²(adj) | R²(pred) |
|---|---|---|---|---|
| Full | 24 + strength | 34.4% | 32.5% | 30.1% |
| Reduced | 8 + strength | 32.9% | 32.2% | 31.1% |

Kept (coefficient, % per unit): strength 10/20/40 mg vs 5 mg -4.70/-4.60/-4.76, `lactose_sieve0045` +0.65, `lactose_sieve015` -0.39, `starch_ph` -4.34, `starch_water` +0.76, `tbl_tensile` +3.64, `tbl_rsd_weight` +0.42, `tbl_speed_mean` +0.027, `startup_waste` +0.00008. All p < 0.05.

| Residuals | Effects |
|---|---|
| ![Figure 6](figures/13_regression_residuals.png) | ![Figure 7](figures/14_regression_pareto.png) |

*Figure 7: Z (cut off in the legend) is `strength_num`.*

1. **Strength is the biggest term.** The other inputs add little: going from 24 inputs to 8 only drops R² from 34.4 to 32.9%.
2. **The residuals look random** (no funnel, no drift with batch order).
3. **One odd sign:** harder tablets go with higher dissolution. Tensile strength overlaps with strength (VIF 6.3), so it probably stands in for it.

## Monitoring plan

| What to watch | How | Rule |
|---|---|---|
| `dissolution_min`, each strength | I-MR, tests 1, 2, 5, 6 | Limits from the stability table |
| `dissolution_av`, each strength | Ppk every 50 batches | Act below 1.33 (20 and 40 mg already are) |
| Force and fill depth, each code | I-MR inside each campaign | Flag drift within a campaign; log planned resets |
| Lactose sieve fractions, starch pH and water | Run chart per incoming lot | Review lots outside the range seen so far |

## Limitations

- The upper spec limit was read off a plot, and I assumed the same limits for every strength.
- Whole-number dissolution makes the per-strength Ppk values approximate.
- Production data with no planned experiments, so the regression only shows associations, and backward elimination could keep 1 input by chance.
- Press features are the authors', and only one product code was charted.
- Figshare lists no license, so this repo holds no raw or derived data.

## Reproducing

Download the files from the figshare collection below, import them into DB Browser for SQLite as described in `sql/import.sql`, run the `.sql` files in the table order, export `minitab_view` to `data/minitab.csv` and open it in Minitab.

## Repository structure

<details>
<summary>Show folder layout</summary>

```
tablet-line-cpv/
├── sql/          # 7 queries, run in order
├── docs/         # assumptions.md, data_dictionary.md
├── validation/   # agreement_table.csv, mismatches.md
├── figures/      # 01 to 14, Minitab outputs
└── README.md
```

</details>

## Sources

- Zagar, J. & Mihelic, J. *Scientific Data* 2022, 9, 99: https://doi.org/10.1038/s41597-022-01203-x
- Data: https://doi.org/10.6084/m9.figshare.c.5645578
- FDA. Process Validation: General Principles and Practices (2011): https://www.fda.gov/media/71021/download

## Author

Yousef Shamsaldeen | [LinkedIn](https://www.linkedin.com/in/yshamsaldeen/)
