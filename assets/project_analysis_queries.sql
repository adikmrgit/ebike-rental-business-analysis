-- 1. DATA OVERVIEW
SELECT 
	(SELECT COUNT(*) FROM rides r) AS total_rides,
	(SELECT COUNT(*) FROM stations s)  AS total_stations,
	(SELECT COUNT(*) FROM users u) AS total_users

	
-- 2. DATA QUALITY CHECKS
-- Missing values check
SELECT 
    COUNT(*) FILTER (WHERE ride_id IS NULL) AS null_ride_ids,
    COUNT(*) FILTER (WHERE user_id IS NULL) AS null_user_ids,
    COUNT(*) FILTER (WHERE start_time IS NULL) AS null_start_time,
    COUNT(*) FILTER (WHERE end_time IS NULL) AS null_end_time
FROM rides;

-- Identify anomalous rides
WITH ride_metrics AS (
    SELECT *,
           EXTRACT(EPOCH FROM (end_time - start_time)) / 60 AS duration_mins
    FROM rides
)
SELECT 
    COUNT(*) FILTER (WHERE duration_mins < 2) AS short_duration_rides,
    COUNT(*) FILTER (WHERE distance_km = 0) AS zero_distance_rides
FROM ride_metrics;


-- 3. SUMMARY STATISTICS
WITH ride_metrics AS (
    SELECT *,
           EXTRACT(EPOCH FROM (end_time - start_time)) / 60 AS duration_mins
    FROM rides
)
SELECT
    ROUND(MIN(distance_km)::numeric, 2) AS min_distance_km,
    ROUND(MAX(distance_km)::numeric, 2) AS max_distance_km,
    ROUND(AVG(distance_km)::numeric, 2) AS avg_distance_km,
    ROUND(MIN(duration_mins), 2) AS min_duration_mins,
    ROUND(MAX(duration_mins), 2) AS max_duration_mins,
    ROUND(AVG(duration_mins), 2) AS avg_duration_mins
FROM ride_metrics;


-- 4. USER BEHAVIOR ANALYSIS
WITH ride_metrics AS (
    SELECT *,
           EXTRACT(EPOCH FROM (end_time - start_time)) / 60 AS duration_mins
    FROM rides
)
SELECT
    u.membership_level,
    COUNT(r.ride_id) AS total_rides,
    ROUND(AVG(r.distance_km)::numeric, 2) AS avg_distance_km,
    ROUND(AVG(rm.duration_mins), 2) AS avg_duration_mins
FROM rides r
JOIN users u 
    ON r.user_id = u.user_id
JOIN ride_metrics rm
    ON r.ride_id = rm.ride_id
GROUP BY u.membership_level
ORDER BY total_rides DESC;


-- 5. PEAK DEMAND ANALYSIS
SELECT 
    EXTRACT(HOUR FROM start_time) AS hour_of_day,
    TO_CHAR(start_time, 'HH12 AM') AS hour_label,
    COUNT(*) AS ride_count
FROM rides
GROUP BY 1, 2
ORDER BY 1;


-- 6. STATION DEMAND ANALYSIS
-- Top start stations
SELECT 
    s.station_name,
    COUNT(r.ride_id) AS ride_count
FROM rides r
JOIN stations s 
    ON r.start_station_id = s.station_id
GROUP BY s.station_name
ORDER BY ride_count DESC
LIMIT 10;

-- Top end stations
SELECT 
    s.station_name,
    COUNT(r.ride_id) AS ride_count
FROM rides r
JOIN stations s 
    ON r.end_station_id = s.station_id
GROUP BY s.station_name
ORDER BY ride_count DESC
LIMIT 10;


-- 7. RIDE DURATION SEGMENTATION
WITH ride_metrics AS (
    SELECT *,
           EXTRACT(EPOCH FROM (end_time - start_time)) / 60 AS duration_mins
    FROM rides
)
SELECT
    CASE 
        WHEN duration_mins <= 10 THEN 'Short (<10 min)'
        WHEN duration_mins <= 30 THEN 'Medium (10–30 min)'
        ELSE 'Long (>30 min)'
    END AS ride_category,
    COUNT(*) AS ride_count
FROM ride_metrics
GROUP BY ride_category
ORDER BY ride_count DESC;


-- 8. STATION NET FLOW ANALYSIS
WITH departures AS (
    SELECT 
        start_station_id,
        COUNT(*) AS total_departures
    FROM rides
    GROUP BY start_station_id
),
arrivals AS (
    SELECT 
        end_station_id,
        COUNT(*) AS total_arrivals
    FROM rides
    GROUP BY end_station_id
)
SELECT
    s.station_name,
    d.total_departures,
    a.total_arrivals,
    (a.total_arrivals - d.total_departures) AS net_flow
FROM stations s
JOIN departures d 
    ON s.station_id = d.start_station_id
JOIN arrivals a 
    ON s.station_id = a.end_station_id
ORDER BY net_flow;


-- 9. USER GROWTH (MONTH-OVER-MONTH)
WITH monthly_signups AS (
    SELECT
        DATE_TRUNC('month', created_at) AS signup_month,
        COUNT(user_id) AS new_users
    FROM users
    GROUP BY signup_month
)
SELECT 
    signup_month,
    new_users,
    LAG(new_users) OVER (ORDER BY signup_month) AS previous_month,
    (new_users - LAG(new_users) OVER (ORDER BY signup_month)) * 100.0 /
    NULLIF(LAG(new_users) OVER (ORDER BY signup_month), 0) AS mom_growth_pct
FROM monthly_signups
ORDER BY signup_month;