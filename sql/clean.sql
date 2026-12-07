/*

clean.sql

Run order: after import.sql, before explore.sql
clean.sql script runs once.

The import was done in DB Browser for SQLite.
DB Browser 3.13.1 imported blanks as NULL.

OVERALL STEPS:
Null checks per col -> timestamp conversion -> typeof() check -> creating index: batch

*/

-- NULL CHECKS
    -- COUNT NULLS IN NON-KEY COLUMNS
    SELECT SUM(tbl_speed IS NULL) AS null_tbl_speed,
           SUM(fom IS NULL) AS null_fom,
           SUM(main_comp IS NULL) AS null_main_comp,
           SUM(tbl_fill IS NULL) AS null_tbl_fill,
           SUM(SREL IS NULL) AS null_SREL,
           SUM(stiffness IS NULL) AS null_stiffness,
           SUM(pre_comp IS NULL) AS null_pre_comp,
           SUM(produced IS NULL) AS null_produced,
           SUM(waste IS NULL) AS null_waste,
           SUM(cyl_main IS NULL) AS null_cyl_main,
           SUM(cyl_pre IS NULL) AS null_cyl_pre,
           SUM(ejection IS NULL) AS null_ejection
    FROM ts_raw;
    -- 2206, 17291, 2205, 2191, 2244, 2207, 2207, 2494, 2197, 2301, 2494, 2254


    -- NULL CHECK ON KEY COLUMNS
    SELECT SUM(timestamp IS NULL) AS null_timestamp,
           SUM(batch IS NULL) AS null_batch,
           SUM(code IS NULL) AS null_code
    FROM ts_raw;
    -- null_timestamp 0, null_batch 0, null_code 0


-- TIMESTAMP CONVERSION TO ISO 8601
    SELECT length(timestamp) AS length_of_timestamp, COUNT(*) AS n_timestamp
    FROM ts_raw
    GROUP BY length(timestamp)
    ORDER BY length(timestamp);
    -- 14: 3003033, 19: 1717175

    ALTER TABLE ts_raw
        ADD COLUMN ts_iso TEXT;

    UPDATE ts_raw -- affects 1717175 rows
        SET ts_iso = timestamp
        WHERE length(timestamp) = 19;

    UPDATE ts_raw -- affects 3003033 rows
        SET ts_iso = (substr(timestamp, 5, 4) || '-' || substr(timestamp, 3, 2) || '-' || substr(timestamp, 1, 2) || ' ' || substr(timestamp, 10, 5))
        WHERE length(timestamp) = 14;

    -- Checks:
        SELECT SUM(ts_iso IS NULL) AS null_ts_iso FROM ts_raw;
        -- 0

        SELECT MIN(ts_iso) AS earliest_date, MAX(ts_iso) AS latest_date FROM ts_raw;
        -- 2018-05-12 00:22:52, 2021-12-03 17:29

        SELECT SUM(julianday(ts_iso) IS NULL) AS n_wrong_dates FROM ts_raw;
        -- 0

        SELECT ts_iso 
        FROM ts_raw
        WHERE timestamp = '07052019 20:14' 
        LIMIT 1;
        -- 2019-05-07 20:14

        SELECT length(ts_iso) AS length_of_ts_iso, COUNT(*) AS n_ts_iso
        FROM ts_raw
        GROUP BY length(ts_iso)
        ORDER BY length(ts_iso);
        -- 16: 3003033, 19: 1717175


-- typeof() CHECK
    SELECT SUM(typeof(campaign) IS 'text') AS n_campaign_text,
           SUM(typeof(batch) IS 'text') AS n_batch_text,
           SUM(typeof(code) IS 'text') AS n_code_text,
           SUM(typeof(tbl_speed) IS 'text') AS n_tbl_speed_text,
           SUM(typeof(fom) IS 'text') AS n_fom_text,
           SUM(typeof(main_comp) IS 'text') AS n_main_comp_text,
           SUM(typeof(tbl_fill) IS 'text') AS n_tbl_fill_text,
           SUM(typeof(SREL) IS 'text') AS n_SREL_text,
           SUM(typeof(pre_comp) IS 'text') AS n_pre_comp_text,
           SUM(typeof(produced) IS 'text') AS n_produced_text,
           SUM(typeof(waste) IS 'text') AS n_waste_text,
           SUM(typeof(cyl_main) IS 'text') AS n_cyl_main_text,
           SUM(typeof(cyl_pre) IS 'text') AS n_cyl_pre_text,
           SUM(typeof(stiffness) IS 'text') AS n_stiffness_text,
           SUM(typeof(ejection) IS 'text') AS n_ejection_text
    FROM ts_raw;
    -- 0 for every column


-- CREATING INDEX: BATCH
    CREATE INDEX IF NOT EXISTS index_ts_raw_batch
    ON ts_raw (batch);

    -- Check
	EXPLAIN QUERY PLAN 
	SELECT * FROM ts_raw
	-- detail: SEARCH ts_raw USING INDEX index_ts_raw_batch (batch=?)
	WHERE batch = 26;