/*

Run order: after batch_765.sql, before Minitab
export.sql runs once but can be re-run.

The import was done in DB Browser for SQLite.

OVERALL STEPS:
minitab_view (join lab + batch_features + process_features + campaign)
-> checks -> export to data/minitab.csv

*/

-- JOINING RELEVANT COLS FROM lab, batch_features & process_features
    -- one row per batch, ordered by batch
	DROP VIEW IF EXISTS minitab_view;
	
	CREATE VIEW minitab_view AS
		WITH campaign_table AS (
			SELECT DISTINCT batch, campaign
			FROM ts_raw
		)
			   -- ID & Grouping
		SELECT l.batch, l.code, l.strength, 				
			   (CASE 
					WHEN l.strength = '5MG' THEN 5
					WHEN l.strength = '10M' THEN 10
					WHEN l.strength = '20M' THEN 20
					WHEN l.strength = '40M' THEN 40
				END) AS strength_num,
				c.campaign, p.weekend,
				-- Outcomes
				l.dissolution_av, l.dissolution_min,
				-- Raw materials
				l.api_water, l.api_total_impurities, l.api_content, 
				l.api_ps01, l.api_ps05, l.api_ps09,
				l.lactose_water, l.lactose_sieve0045, l.lactose_sieve015, l.lactose_sieve025,
				l.smcc_water, l.smcc_td, l.smcc_bd, l.smcc_ps01, l.smcc_ps05, l.smcc_ps09,
				l.starch_ph, l.starch_water,
				-- Tablet properties
				l.tbl_tensile, l.tbl_rsd_weight,
				-- My features
				b.tbl_speed_mean,
				(CASE WHEN p.weekend = 'yes' THEN NULL ELSE b.tbl_speed_0_duration END) AS tbl_speed_0_duration, 
				b.startup_waste, b.tbl_speed_change,
				-- Press parameters
				p."main_CompForce mean" AS main_comp_force_mean, p.tbl_fill_mean, p.ejection_mean, p.stiffness_mean
		FROM lab AS l
		LEFT JOIN batch_features AS b
			ON l.batch = b.batch
		LEFT JOIN process_features AS p
			ON l.batch = p.batch
		LEFT JOIN campaign_table AS c
			ON l.batch = c.batch
		ORDER BY l.batch;
	
	-- Checks:
	SELECT COUNT(*) AS n_rows
	FROM minitab_view;
	-- 1005 (rows)
	
	SELECT COUNT(DISTINCT batch) AS n_batches
	FROM minitab_view;
	-- 1005 (batches)
	
	SELECT COUNT(*) AS n_columns
	FROM pragma_table_info('minitab_view');	
	-- 36 (cols)
	
	SELECT SUM(tbl_speed_0_duration IS NULL) AS null_tbl_speed_0_duration
	FROM minitab_view;
	-- 55 (ensuring that tbl_speed_0_duration has NULL for weekends)
	
	SELECT SUM(strength_num IS NULL) AS null_strength_num
	FROM minitab_view;
	-- 0 (ensuring that strength_num was created correctly)
	
	SELECT COUNT(DISTINCT campaign) AS n_campaigns
	FROM minitab_view;
	-- 187
	
	SELECT strength, COUNT(*) AS n_strength
	FROM minitab_view
	GROUP BY strength
	ORDER BY strength;
	-- 10M 213, 20M 445, 40M 98, 5MG 249
	
	SELECT SUM(api_water IS NULL) AS null_api_water, 
		   SUM(api_total_impurities IS NULL) AS null_api_total_impurities, 
		   SUM(api_content IS NULL) AS null_api_content, 
		   SUM(api_ps01 IS NULL) AS null_api_ps01, 
		   SUM(api_ps05 IS NULL) AS null_api_ps05, 
		   SUM(api_ps09 IS NULL) AS null_api_ps09
	FROM minitab_view;
	-- api_water 26, api_total_impurities 67, api_content 2, api_ps01/05/09 26
	

-- EXPORT (data/minitab.csv)
	SELECT *
	FROM minitab_view
	ORDER BY batch;
	-- 1,005 rows, 36 columns, batch 1 first and 1005 last
	
	