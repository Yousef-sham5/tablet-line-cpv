/*

Run order: after explore.sql, before validation.sql
features.sql script runs once but can be re-run.

The import was done in DB Browser for SQLite.

OVERALL STEPS:
	4 FEATURES *ALL PER BATCH*: tbl_speed_mean, tbl_speed_0_duration, startup_waste, tbl_speed_change
	->
	batch_features table with the 4 features

*/

-- MEAN OF tbl_speed WHERE ROWS ARE NOT 0 
    SELECT batch, ROUND(AVG(tbl_speed), 8) AS tbl_speed_mean
    FROM ts_raw
    WHERE tbl_speed <> 0 -- not equal
    GROUP BY batch
    ORDER BY batch;
	

-- NO. OF ROWS WHERE tbl_speed IS 0 (WITH NORMALIZATION)
	WITH zero_speed_rows AS (
		SELECT batch, code, SUM(tbl_speed = 0) AS n_tbl_speed_0
		FROM ts_raw
		GROUP BY batch, code
	)
	SELECT z.batch, ROUND(z.n_tbl_speed_0 * 1.0 / n."Normalisation factor", 8) AS tbl_speed_0_duration
	FROM zero_speed_rows as z
	LEFT JOIN normalization AS n
		ON z.code = n."Product code"
	ORDER BY batch;
	-- '* 1.0' stops integer division from cutting off decimals
	
	
-- NO. OF TABLETS WASTED ON STARTUP
	SELECT batch, MAX(waste) AS startup_waste
	FROM ts_raw
	WHERE produced = 0
	GROUP BY batch
	ORDER BY batch;
	

-- NO. OF SPEED CHANGES (WITH NORMALIZATION)
	WITH lagged AS (
		SELECT batch, code, tbl_speed,
			   LAG(tbl_speed) OVER (PARTITION BY batch ORDER BY rowid) as prev_speed
		FROM ts_raw
		WHERE tbl_speed IS NOT NULL
	),
	speed_changes AS (
		SELECT batch, code, SUM(tbl_speed <> prev_speed) AS n_speed_changes
		FROM lagged
		GROUP BY batch, code
	)
	SELECT s.batch, ROUND(s.n_speed_changes * 1.0 / n."Normalisation factor", 8) AS tbl_speed_change
	FROM speed_changes AS s
	LEFT JOIN normalization AS n
		ON s.code = n."Product code"
	ORDER BY batch;
	-- batch 34: 2.08333333
	
	-- Check with process_features:
	SELECT tbl_speed_change
	FROM process_features
	WHERE batch = 34;
	-- batch 34: 2.5
	
	-- 5 vs 6 changes (x 2.4) <- normalization factor: author counted the first row but I didnt
	

	
-- batch_features TABLE (LEFT JOIN ON THE 4 EARLIER QUERIES)
	DROP TABLE IF EXISTS batch_features;
	
	CREATE TABLE batch_features AS
	WITH 
	speed_mean AS (
		SELECT batch, ROUND(AVG(tbl_speed), 8) AS tbl_speed_mean
		FROM ts_raw
		WHERE tbl_speed <> 0 -- not equal
		GROUP BY batch
	),
	speed_0 AS (
		WITH zero_speed_rows AS (
			SELECT batch, code, SUM(tbl_speed = 0) AS n_tbl_speed_0
			FROM ts_raw
			GROUP BY batch, code
		)
		SELECT z.batch, ROUND(z.n_tbl_speed_0 * 1.0 / n."Normalisation factor", 8) AS tbl_speed_0_duration
		FROM zero_speed_rows as z
		LEFT JOIN normalization AS n
			ON z.code = n."Product code"
	),
	startup AS (
		SELECT batch, MAX(waste) AS startup_waste
		FROM ts_raw
		WHERE produced = 0
		GROUP BY batch
	),
	speed_change AS (
		WITH lagged AS (
			SELECT batch, code, tbl_speed,
				   LAG(tbl_speed) OVER (PARTITION BY batch ORDER BY rowid) as prev_speed
			FROM ts_raw
			WHERE tbl_speed IS NOT NULL
		),
		speed_changes AS (
			SELECT batch, code, SUM(tbl_speed <> prev_speed) AS n_speed_changes
			FROM lagged
			GROUP BY batch, code
		)
		SELECT s.batch, ROUND(s.n_speed_changes * 1.0 / n."Normalisation factor", 8) AS tbl_speed_change
		FROM speed_changes AS s
		LEFT JOIN normalization AS n
			ON s.code = n."Product code"
	)
	SELECT b.batch,
		   speed_mean.tbl_speed_mean,
		   speed_0.tbl_speed_0_duration,
		   startup.startup_waste,
		   speed_change.tbl_speed_change
	FROM (SELECT DISTINCT batch FROM ts_raw) AS b
	LEFT JOIN speed_mean ON b.batch = speed_mean.batch
	LEFT JOIN speed_0 ON b.batch = speed_0.batch
	LEFT JOIN startup ON b.batch = startup.batch
	LEFT JOIN speed_change ON b.batch = speed_change.batch
	ORDER BY b.batch;
	
	-- Checks:
		SELECT COUNT(*) AS n_rows, 
			   SUM(tbl_speed_mean IS NULL) AS null_speed_mean,
			   SUM(tbl_speed_0_duration IS NULL) AS null_speed_0,
			   SUM(startup_waste IS NULL) AS null_startup,
			   SUM(tbl_speed_change IS NULL) AS null_speed_change
		FROM batch_features;
		-- n_rows 1005, null_speed_mean 0, null_speed_0 0, null_startup 0, null_speed_change 0

		
		
-- SPOT-CHECK SPECIFIC BATCHES
	SELECT b.batch, 
		   b.tbl_speed_mean AS my_tbl_speed_mean, p.tbl_speed_mean AS authors_tbl_speed_mean,
		   b.tbl_speed_0_duration AS my_tbl_speed_0_duration, p.tbl_speed_0_duration AS authors_tbl_speed_0_duration,
		   b.startup_waste AS my_startup_waste, p.startup_waste AS authors_startup_waste,
		   b.tbl_speed_change AS my_tbl_speed_change, p.tbl_speed_change AS authors_tbl_speed_change
	FROM batch_features AS b
	LEFT JOIN process_features AS p
		ON b.batch = p.batch
	WHERE b.batch in (34, 277, 430, 188);
	-- Spot-check results (batches 34, 188, 277, 430):
	
	-- tbl_speed_mean, startup_waste: match the authors for all 4 batches
	
	-- tbl_speed_0_duration: matches for 34, 188, 430 (70.0 vs 70 is the same value)
	--   277 is a weekend batch: 1878.85 vs 78.85
	--   the author took off weekend/holiday downtime but I didnt (assumptions 8)
	
	-- tbl_speed_change: mine is 1 raw change lower in all 4 batches
	--   34: 5 vs 6, 188: 27 vs 28, 277: 152 vs 153, 430: 17 vs 18 (count x norm factor)
	--   pandas diff() counts the first row as a change but I didnt (assumptions 9)
	
	
	