/*

Run order: after features.sql, before batch_765.sql
validation.sql script runs once but can be re-run.

The import was done in DB Browser for SQLite.

Tolerance: 1e-6 (assumptions 12)

OVERALL STEPS:
Create long-format view with batch_features & process_features
->
agreement per feature -> tolerance check fails (mismatch list) -> gap summary

*/

-- CREATE LONG-FORMAT VIEW
    DROP VIEW IF EXISTS features_view;

    CREATE VIEW features_view AS
        SELECT b.batch, 'tbl_speed_mean' AS feature_name, b.tbl_speed_mean AS my_value, p.tbl_speed_mean AS authors_value
        FROM batch_features AS b
        LEFT JOIN process_features AS p
            ON b.batch = p.batch
        UNION ALL

        SELECT b.batch, 'tbl_speed_0_duration', b.tbl_speed_0_duration, p.tbl_speed_0_duration
        FROM batch_features AS b
        LEFT JOIN process_features AS p
            ON b.batch = p.batch
        UNION ALL

        SELECT b.batch, 'startup_waste', b.startup_waste, p.startup_waste
        FROM batch_features AS b
        LEFT JOIN process_features AS p
            ON b.batch = p.batch
        UNION ALL

        SELECT b.batch, 'tbl_speed_change', b.tbl_speed_change, p.tbl_speed_change
        FROM batch_features AS b
        LEFT JOIN process_features AS p
            ON b.batch = p.batch;

	-- Check:
	SELECT COUNT(*) AS n_rows_features_view,
		   SUM(my_value IS NULL) as null_my_value,
		   SUM(authors_value IS NULL) as null_authors_value
	FROM features_view;
	-- n_rows_features_view 4020 (1005 x 4), null_my_value 0, null_authors_value 0



-- AGREEMENT PER FEATURE (EXPORTS TO AGREEMENT_TABLE)
	WITH feature_agreement AS (
		SELECT feature_name,
			   COUNT(DISTINCT batch) AS n_batches,
			   SUM(CASE WHEN ABS(my_value - authors_value) <= (1e-6 * ABS(authors_value)) THEN 1 ELSE 0 END) AS n_match
		FROM features_view
		GROUP BY feature_name
	)
	SELECT feature_name, n_batches, n_match,
		   ROUND((n_match * 1.0 / n_batches * 100), 3) AS pct_match
	FROM feature_agreement
	ORDER BY n_match;
	-- pct_match for tbl_speed_change 0.0%, pct_match for tbl_speed_0_duration 94.527% (950/1005 * 100), 
	-- pct_match for startup_waste & tbl_speed_mean 100.0%
	

-- MISMATCH LIST (FEATURES X BATCH)
	DROP VIEW IF EXISTS mismatch_view;
	
	CREATE VIEW mismatch_view AS
		SELECT f.feature_name, f.batch, p.code, p.weekend, f.my_value, f.authors_value,
			   ROUND((f.authors_value - f.my_value) * n."Normalisation factor", 2) AS raw_gap
		FROM features_view AS f
		JOIN process_features AS p
			ON f.batch = p.batch
		JOIN normalization AS n
			ON p.code = n."Product code"
		WHERE NOT (ABS(f.my_value - f.authors_value) <= 1e-6 * ABS(f.authors_value));
	
	-- Check: (count of feature_name & weekend when tolerance isnt met)
	SELECT feature_name, weekend, COUNT(*) AS n_feature_x_weekend
	FROM mismatch_view
	GROUP BY feature_name, weekend;
	-- tbl_speed_change / no / 950, yes / 55
	-- tbl_speed_0_duration / yes / 55 (theres no 'no' row)

	
-- GAP SUMMARY (only tbl_speed_0_duration & tbl_speed_change as they didnt pass tolerance)
	DROP VIEW IF EXISTS gap_summary_view;
	
	CREATE VIEW gap_summary_view AS
		SELECT feature_name, raw_gap, COUNT(*) AS n_batches,
			   CASE WHEN feature_name = 'tbl_speed_0_duration' THEN ROUND(raw_gap * 10 / 3600, 3) END AS gap_hours
		FROM mismatch_view
		GROUP BY feature_name, raw_gap;
	-- no. of batches with the same raw_gap and how long the gap is in hours for tbl_speed_0_duration only
	
	-- Checks:
		-- no. of batches AND distinct gaps per feature in gap_summary_view
		SELECT feature_name, SUM(n_batches) AS total_n_batches, COUNT(*) AS n_distinct_gaps
		FROM gap_summary_view
		GROUP BY feature_name;
		-- tbl_speed_0_duration	/ 55 / 15, tbl_speed_change	/ 1005 / 43
		
		-- top gap per feature and count of it
		SELECT feature_name, raw_gap, MAX(n_batches) AS top_n_batches
		FROM gap_summary_view
		GROUP BY feature_name;
		-- tbl_speed_0_duration	/ gap -17280.0 / batches 33, tbl_speed_change / gap 1.0 / batches 947
		
