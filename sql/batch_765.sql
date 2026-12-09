/*

Run order: after validation.sql, before export.sql
batch_765.sql is read-only and safe to re-run.

The import was done in DB Browser for SQLite.

Columns are ts_rowid, ts_iso, tbl_speed, produced and waste for batch 765.

Exported to validation/hand_check_765.csv and worked in validation/hand_check_765.xlsx

*/

SELECT rowid AS ts_rowid, ts_iso, tbl_speed, produced, waste
FROM ts_raw
WHERE batch = 765
ORDER BY rowid;

-- Checks:
	SELECT COUNT(*) AS row_count
	FROM ts_raw
	WHERE batch = 765;
	-- row_count 3249
	
