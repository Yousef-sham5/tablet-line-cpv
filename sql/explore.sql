/*

Run order: after clean.sql, before features.sql
explore.sql is read-only and safe to re-run.

The import was done in DB Browser for SQLite.

OVERALL STEPS:
Matching batch sets -> rows per batch stats -> run length per batch stats ->
zero-speed rows per batch stats -> no. of fully empty rows ->
gaps stats -> no. of batches outside date range

*/

-- MATCHING BATCH SETS WITH TS_RAW & LAB TABLES
	SELECT COUNT(DISTINCT batch)
	FROM ts_raw;
	-- 1005
	
	WITH batch_join AS (
		SELECT ts.batch AS ts_batch, l.batch AS lab_batch
		FROM (SELECT DISTINCT batch FROM ts_raw) AS ts
		FULL OUTER JOIN lab AS l
			ON ts.batch = l.batch)
	SELECT SUM(CASE WHEN ts_batch IS NULL THEN 1 ELSE 0 END) AS missing_in_ts, 
           SUM(CASE WHEN lab_batch IS NULL THEN 1 ELSE 0 END) AS missing_in_lab
	FROM batch_join;
	-- missing_in_ts 0, missing_in_lab 0


-- ROWS PER BATCH STATS
    SELECT MIN(n_per_batch) AS min_n_per_batch, 
           MAX(n_per_batch) AS max_n_per_batch, 
           ROUND(AVG(n_per_batch), 2) AS avg_n_per_batch
    FROM (
        SELECT COUNT(*) AS n_per_batch
        FROM ts_raw
        GROUP BY batch
    );
    -- min_n_per_batch 993, max_n_per_batch 41710, avg_n_per_batch 4696.72

    -- MEDIAN OF ROWS PER BATCH
    SELECT COUNT(*) AS median_n_per_batch
    FROM ts_raw
    GROUP BY batch
    ORDER BY COUNT(*) LIMIT 1 OFFSET 502;
    -- median_n_per_batch 3228
    -- mean > median so a few very long batches pull the avg up


-- RUN LENGTH FOR SHORTEST AND LONGEST BATCH (HOURS)
	WITH batch_durations AS (
		SELECT batch, ROUND((julianday(MAX(ts_iso)) - julianday(MIN(ts_iso))) * 24, 3) AS hours_per_batch
		FROM ts_raw
		GROUP BY batch
	)
	SELECT batch, hours_per_batch AS shortest_and_longest_batch_hrs
	FROM batch_durations
	WHERE hours_per_batch = (SELECT MIN(hours_per_batch) FROM batch_durations) OR
		  hours_per_batch = (SELECT MAX(hours_per_batch) FROM batch_durations);
	-- batch 34: 2.756 hours, batch 277: 115.858 hours

-- AVG RUN LENGTH PER BATCH & NO. OF BATCHES OVER 20H
	WITH batch_durations AS (
		SELECT batch, ROUND((julianday(MAX(ts_iso)) - julianday(MIN(ts_iso))) * 24, 3) AS hours_per_batch
		FROM ts_raw
		GROUP BY batch
	)
	SELECT ROUND(AVG(hours_per_batch), 3) AS avg_hours_per_batch, 
		   SUM(hours_per_batch > 20) AS n_batches_over_20h
	FROM batch_durations;
	-- avg_hours_per_batch 13.059, n_batches_over_20h 78


-- ZERO-SPEED ROWS PER BATCH STATS
	WITH zero_speed_rows AS (
		SELECT batch, SUM(tbl_speed = 0) AS n_tbl_speed_0
		FROM ts_raw
		GROUP BY batch
	)
	SELECT MIN(n_tbl_speed_0) AS min_n_tbl_speed_0,
		   MAX(n_tbl_speed_0) AS max_n_tbl_speed_0,
		   SUM(n_tbl_speed_0) AS total_n_tbl_speed_0
	FROM zero_speed_rows;
	-- min_n_tbl_speed_0 126, max_n_tbl_speed_0 36074, total_n_tbl_speed_0 1472054
	
	
-- NO. OF FULLY EMPTY ROWS
	SELECT COUNT(*) AS fully_empty_rows
	FROM ts_raw
	WHERE COALESCE(tbl_speed, fom, main_comp, tbl_fill, SREL, pre_comp, produced, waste, cyl_main, cyl_pre ,stiffness, ejection) IS NULL;
	-- fully_empty_rows 2154
	

-- GAPS STATS (NO. OF GAPS, NO. OF BACKWARD STEPS, NO. OF BATCHES WITH ATLEAST ONE GAP)
	WITH lagged AS (
		SELECT rowid, batch, ts_iso, 
			   LAG(ts_iso) OVER (PARTITION BY batch ORDER BY rowid) AS prev
		FROM ts_raw
	),
	gaps AS (
		SELECT batch, ts_iso,
			   ROUND((julianday(ts_iso) - julianday(prev)) * 86400) AS gap_seconds
		FROM lagged
	)
	SELECT SUM(length(ts_iso) = 19 AND gap_seconds > 10) AS n_gaps_length_19_rows,
		   SUM(length(ts_iso) = 16 AND gap_seconds > 60) AS n_gaps_length_16_rows,
		   SUM(gap_seconds < 0) AS n_backward_steps,
		   COUNT(DISTINCT CASE WHEN ((length(ts_iso) = 19 AND gap_seconds > 10) OR
									 (length(ts_iso) = 16 AND gap_seconds > 60))
				THEN batch END
		   ) AS n_batches_atleast_one_gap
	FROM gaps;
	-- n_gaps_length_19_rows 25, n_gaps_length_16_rows 13, n_backward_steps 2, n_batches_atleast_one_gap 24
	-- 38 gaps in 4.7M rows (25+13)
	

-- BATCHES WHERE DATES OUTSIDE NOV 2018 - APR 2021
	WITH n_early_late_batches AS (
		SELECT COUNT(DISTINCT CASE WHEN ts_iso < '2018-11-01' THEN batch END) AS n_early_batches,
			   COUNT(DISTINCT CASE WHEN ts_iso >= '2021-05-01' THEN batch END) AS n_late_batches
		FROM ts_raw
	)
	SELECT n_early_batches, n_late_batches, (n_early_batches + n_late_batches) AS n_batches_outside_date_range
	FROM n_early_late_batches;
	-- n_early_batches 7, n_late_batches 37, n_batches_outside_date_range 44
	-- safe to add: no batch can be in both (longest batch 116 h)
	

	
	
	
	