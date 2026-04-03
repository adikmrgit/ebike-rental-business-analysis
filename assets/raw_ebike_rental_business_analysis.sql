--- EBIKES RENTAL BUSINESS ANALYSIS ---

-- # Preview data
SELECT * FROM rides r ;
SELECT * FROM stations s  ;
SELECT * FROM users u ;
-- all tables loading fine


-- # get count of rows per table
SELECT 
	(SELECT COUNT(*) FROM rides r) AS total_rides,
	(SELECT COUNT(*) FROM stations s)  AS total_stations,
	(SELECT COUNT(*) FROM users u) AS total_users
-- total_rides = 15000, total_stations = 25, total_users = 1000


-- # checking for missing values 
SELECT 
	COUNT(*) FILTER (WHERE ride_id IS NULL) AS null_ride_ids,
	COUNT(*) FILTER (WHERE user_id IS NULL) AS null_user_ids,
	COUNT(*) FILTER (WHERE start_time IS NULL) AS null_start_time,
	COUNT(*) FILTER (WHERE end_time IS NULL) AS null_end_time
FROM rides r 
-- 0 missing values


-- # summary statistics
SELECT
	ROUND (min (r.distance_km )::numeric, 2) AS min_dist,
	ROUND (max (r.distance_km )::numeric, 2) AS max_dist,
	ROUND (avg (r.distance_km )::numeric, 2) AS avg_dist,
	ROUND (min (EXTRACT(EPOCH FROM (end_time-start_time))/ 60), 2) AS min_duration_mins,
	ROUND (max (EXTRACT(EPOCH FROM (end_time-start_time))/ 60), 2) AS max_duration_mins,
	ROUND (avg (EXTRACT(EPOCH FROM (end_time-start_time))/ 60), 2) AS avg_duration_mins
FROM rides r 
-- min_dist = 0, does not seem right for analysis
-- max_dist = 19.37 
-- avg_dist = 5.85
-- min_duration_mins = 0, does not seem right analysis
-- max_duration_mins = 96.87
-- avg_duration_mins = 29.24



-- # checking for fasle starts of rides
SELECT 
	COUNT (*) FILTER (WHERE EXTRACT(EPOCH FROM(end_time-start_time)) /60 < 2) AS short_duration_rides,
	COUNT (*) FILTER (WHERE distance_km = 0) AS zero_dist_rides
-- alt way using CASE WHEN
--	SUM (CASE WHEN end_time - start_time < INTERVAL '2 minutes' THEN 1 ELSE 0 END) AS short_duration_trips,
--	SUM(CASE WHEN distance_km = 0 THEN 1 ELSE 0 END) AS zero_dist_trips
FROM rides r 
-- short_duration_ride = 106, 
-- zero_dist_ride = 1



-- # types of users
SELECT
	u.membership_level ,
	count(r.ride_id ) AS total_rides,
	ROUND(avg(r.distance_km )::numeric, 2) AS avg_ride_dist_km,
	ROUND(avg(EXTRACT(EPOCH FROM(r.end_time - r.start_time) / 60 )), 2) AS avg_ride_duration
FROM rides r
JOIN users u 
	ON r.user_id = u.user_id 
GROUP BY u.membership_level
ORDER BY total_rides DESC
-- casual users - total_rides = 10676, avg_ride_dist_km = 7, avg_ride_duration = 35.02. Hence, are riding for longer time and dist
-- subscribed users - total_rides = 4324, avg_ride_dist_km = 2.99, avg_ride_duration = 14.97. Hence, are riding for shorter time and dist



-- # peak hours
SELECT 
	EXTRACT(HOUR FROM start_time) AS hour_of_day,
	TO_CHAR(start_time, 'HH12 AM') AS hour_ampm,
-- alt way
--	CASE WHEN EXTRACT(HOUR FROM start_time) = 0 THEN 24 ELSE EXTRACT(HOUR FROM start_time) END AS hr_of_day,
	COUNT(*) AS ride_count
FROM rides r
GROUP BY 1, 2
ORDER BY 1
-- >1000 rides seen at 7 and 13-16 hour of day



-- # check for popular start stations
SELECT 
	s.station_name AS start_station,
	COUNT(r.ride_id ) AS ride_count
FROM rides r
JOIN stations s 
	ON r.start_station_id = s.station_id 
GROUP BY 1
ORDER  BY 2 DESC 
LIMIT 10
-- 1. Jennifer Land St 648, 2. Megan Manors St 634, 3. King Harbors St 634


-- # check for popular end stations
SELECT 
	s.station_name AS end_station,
	COUNT(r.ride_id ) AS ride_count
FROM rides r
JOIN stations s 
	ON r.end_station_id = s.station_id 
GROUP BY 1
ORDER  BY 2 DESC
LIMIT 10
-- 1. Jimenez Summit St 659, Espinoza Pines St 636, Samuel Extension St 631


-- # categosizing rides into short, medium and long
SELECT
	CASE 
		WHEN EXTRACT(EPOCH FROM(r.end_time - r.start_time)/ 60) <= 10 THEN 'Short (<10min)'
		WHEN EXTRACT(EPOCH FROM(r.end_time - r.start_time)/ 60) <= 30 THEN 'Medium (10-30min)' 
		--CASE seperates data as per conditions and does not overlap data met prev conditions
		ELSE 'Long (>30min)'
	END AS ride_category,
	COUNT(*) AS count_of_rides	
FROM rides r
GROUP BY 1
ORDER BY 2 DESC
-- Medium (10-30min) 7124, Long (>30min) 6747, Short (<10min) 1129


-- # net flow for each stations
WITH departures AS 
(
SELECT 
	r.start_station_id , 
	COUNT(*) AS total_departures
FROM rides r 
GROUP BY 1
ORDER BY 2 DESC
),
arrivals AS 
(
SELECT 
	r.end_station_id , 
	COUNT(*) AS total_arrivals
FROM rides r 
GROUP BY 1
ORDER BY 2 DESC
)
SELECT
	s.station_name ,
	d.total_departures ,
	a.total_arrivals ,
	(a.total_arrivals - d.total_departures ) AS net_flow
FROM stations s 
JOIN departures d ON d.start_station_id = s.station_id 
JOIN arrivals a ON a.end_station_id = s.station_id 
ORDER BY net_flow
/*
station_name | total_departures | total_arrivals | net_flows
Jennifer Land St	648	582	-66
King Harbors St	634	578	-56
Smith Light St	615	562	-53
Michael Shores St	608	561	-47
Megan Manors St	634	588	-46
Nancy Spring St	596	561	-35
Harper Well St	628	605	-23
Samuel Manor St	607	594	-13
Rhonda Ports St	627	617	-10
Christine Orchard St	592	583	-9
Christy Valley St	595	587	-8
Fisher Stravenue St	621	616	-5
Brown Shoal St	581	586	5
Ryan Islands St	582	589	7
Samuel Extension St	623	631	8
Stephanie Summit St	570	583	13
Krystal Village St	586	601	15
Bell Villages St	602	626	24
Taylor Fall St	565	593	28
Edwards Drive St	583	612	29
Andrew Ranch St	560	596	36
Espinoza Pines St	594	636	42
Richard Haven St	581	629	48
Jimenez Summit St	609	659	50
Amy Park St	559	625	66
*/


-- # user retention
WITH monthly_signups AS 
(
SELECT
	date_trunc('MONTH', u.created_at) AS signup_month,
	count(u.user_id ) AS new_user_count
FROM users u 
GROUP BY signup_month 
)
SELECT 
	signup_month,
	new_user_count,
	LAG(ms.new_user_count ) OVER (ORDER BY ms.signup_month ) AS previous_month_count,
	(ms.new_user_count - LAG(ms.new_user_count ) OVER (ORDER BY ms.signup_month )) *100 /
	(NULLIF (LAG(ms.new_user_count) OVER(ORDER BY signup_month), 0)) AS mom_growth
FROM monthly_signups ms
ORDER BY ms.signup_month 
/*
signup_month | new_user_count | previous_month_count | mom_growth
2024-01-01 00:00:00.000 +0530	26	NULL NULL	
2024-02-01 00:00:00.000 +0530	83	26	219
2024-03-01 00:00:00.000 +0530	74	83	-10
2024-04-01 00:00:00.000 +0530	79	74	6
2024-05-01 00:00:00.000 +0530	97	79	22
2024-06-01 00:00:00.000 +0530	89	97	-8
2024-07-01 00:00:00.000 +0530	72	89	-19
2024-08-01 00:00:00.000 +0530	87	72	20
2024-09-01 00:00:00.000 +0530	85	87	-2
2024-10-01 00:00:00.000 +0530	76	85	-10
2024-11-01 00:00:00.000 +0530	81	76	6
2024-12-01 00:00:00.000 +0530	81	81	0
2025-01-01 00:00:00.000 +0530	70	81	-13
*/

-- end
