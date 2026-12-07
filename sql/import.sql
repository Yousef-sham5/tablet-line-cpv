/*

import.sql
Run order: this is the first file. Next: clean.sql

The import was done in DB Browser for SQLite (GUI), not with SQL, so this file
records the settings. The COUNT queries at the bottom check the import.


DATA SOURCE:
Zagar & Mihelic (2022), Scientific Data 9:99
Figshare collection: https://doi.org/10.6084/m9.figshare.c.5645578
Downloaded: 2026-12-05


TOOL:
DB Browser for SQLite, version 3.13.1


DATABASE:
raw\cpv.db (kept outside this repo)


FILE -> TABLE:
Laboratory.csv          -> lab
Process.csv             -> process_features
Normalization.csv       -> normalization
Process\1.csv to 25.csv -> ts_raw (all 25 files in one table)


IMPORT SETTINGS (File > Import > Table from CSV file):
Separator: ;
Quote character: "
Header row (column names in first line): ticked
Encoding: UTF-8
Trim fields: on
Separate tables: off
Imported 13.csv first (largest file, took about 3 s), then the other 24 files
in one go, answering "Yes to All" when asked to import into the existing ts_raw table.

*/

-- Row count checks
SELECT 'ts_raw' AS table_name, COUNT(*) AS row_count FROM ts_raw
UNION ALL
SELECT 'lab', COUNT(*) FROM lab
UNION ALL
SELECT 'process_features', COUNT(*) FROM process_features
UNION ALL
SELECT 'normalization', COUNT(*) FROM normalization;
-- ts_raw 4720208, lab 1005, process_features 1005, normalization 25
