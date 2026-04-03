# 🚲 E-Bike Rental Business Analysis (SQL + Power BI Project)

## 📌 Project Overview

This project analyzes an e-bike rental dataset to uncover insights into user behavior, demand patterns, operational efficiency, and growth trends.

The project simulates a real-world analytics workflow:

* **SQL** for data extraction and analysis
* **Power BI** for data modeling and visualization

### 🎯 Problem Statement

An e-bike rental company aims to optimize operations and drive user growth but lacks visibility into:

* Differences in user behavior across segments
* Peak demand hours
* Station-level supply-demand imbalances
* Ride usage patterns
* User growth trends

> **Objective:**
Use data analysis to generate actionable insights that improve operational efficiency and support business decision-making.

---

## 🗂️ Data Structure

The dataset consists of three relational tables: `rides`, `stations`, and `users`.

### 🚲 Rides Table

| Column Name      | Data Type | Description            |
| ---------------- | --------- | ---------------------- |
| ride_id          | INT       | Unique ride identifier |
| user_id          | INT       | User reference         |
| start_station_id | INT       | Start station ID       |
| end_station_id   | INT       | End station ID         |
| start_time       | TIMESTAMP | Ride start time        |
| end_time         | TIMESTAMP | Ride end time          |
| distance_km      | FLOAT     | Distance traveled      |

![Rides Table](/images/0a_rides.png)

---

### 📍 Stations Table

| Column Name  | Data Type | Description        |
| ------------ | --------- | ------------------ |
| station_id   | INT       | Station identifier |
| station_name | VARCHAR   | Station name       |
| capacity     | INT       | Station capacity   |
| lat          | FLOAT     | Latitude           |
| lon          | FLOAT     | Longitude          |

![Stations Table](/images/0b_stations.png)

---

### 👤 Users Table

| Column Name      | Data Type | Description           |
| ---------------- | --------- | --------------------- |
| user_id          | INT       | User identifier       |
| username         | VARCHAR   | Username              |
| age              | INT       | User age              |
| membership_level | VARCHAR   | Membership type       |
| created_at       | DATE      | Account creation date |

![Users Table](/images/0c_users.png)

---

### 🔗 Entity Relationships

* `rides.user_id` → `users.user_id`
* `rides.start_station_id` → `stations.station_id`
* `rides.end_station_id` → `stations.station_id`

**Relationship Type:**

* One user → Many rides
* One station → Many ride starts and ends

---

## 🧹 Data Cleaning & Validation

> Data overview

```sql
SELECT 
    (SELECT COUNT(*) FROM rides r) AS total_rides,
    (SELECT COUNT(*) FROM stations s)  AS total_stations,
    (SELECT COUNT(*) FROM users u) AS total_users
```

![Data Overview](/images/1_data_overview.png)

> Statistics

```sql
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
```

![Stats](/images/3_summary_statistics.png)

> Missing values check

```sql
SELECT 
    COUNT(*) FILTER (WHERE ride_id IS NULL) AS null_ride_ids,
    COUNT(*) FILTER (WHERE user_id IS NULL) AS null_user_ids,
    COUNT(*) FILTER (WHERE start_time IS NULL) AS null_start_time,
    COUNT(*) FILTER (WHERE end_time IS NULL) AS null_end_time
FROM rides;
```

![Missing Values Check](/images/2a_missing_values_check.png)

* No missing values detected

> Identify anomalous rides

```sql
WITH ride_metrics AS (
    SELECT *,
           EXTRACT(EPOCH FROM (end_time - start_time)) / 60 AS duration_mins
    FROM rides
)
SELECT 
    COUNT(*) FILTER (WHERE duration_mins < 2) AS short_duration_rides,
    COUNT(*) FILTER (WHERE distance_km = 0) AS zero_distance_rides
FROM ride_metrics;
```

![Anomalous Data Check](/images/2b_anomalous_rides_check.png)

* Identified anomalies:

  * 106 rides under 2 minutes
  * 1 ride with zero distance

**Action:**
Filtered anomalous rides to ensure accurate KPI calculations.

---

## 🔍 SQL Analysis & Key Insights

### 👥 User Behavior

```sql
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
```

![image](/images/4_user_behaviour_analysis.png)

* Casual users:

  * ~35 min average duration
  * ~7 km average distance
* Subscribers:

  * ~15 min duration
  * ~3 km distance

👉 Casual users ride **2x longer and farther**

---

### ⏰ Peak Demand

```sql
SELECT 
    EXTRACT(HOUR FROM start_time) AS hour_of_day,
    TO_CHAR(start_time, 'HH12 AM') AS hour_label,
    COUNT(*) AS ride_count
FROM rides
GROUP BY 1, 2
ORDER BY 1;
```

![image](/images/5_peak_demand_analysis.png)

* Peak hours:

  * **7 AM (morning commute)**
  * **1–4 PM (afternoon usage)**

👉 Demand aligns with commuting patterns

---

### 📍 Station Analysis

```sql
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
```

![image](/images/6a_top_start_stations.png)
![image](/images/6b_top_end_stations.png)

* Certain stations dominate ride activity
* Indicates concentrated demand zones

---

### Ride Duration Segmentation

```sql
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
```

![image](/images/7_ride_duration_segmentation.png)

Rides categorized into:

* Short (<10 min)
* Medium (10–30 min)
* Long (>30 min)

👉 Most rides fall into **medium and long durations**, indicating sustained usage rather than quick trips.

---

### ⚖️ Station Imbalance (Net Flow)

```sql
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
```

![image](/images/8_station_net_flow_analysis.png)

* Some stations:

  * High departures → shortages
* Others:

  * High arrivals → surplus

👉 Requires bike redistribution strategy

---

### 📈 Growth Trends

```sql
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
```

![image](/images/9_user_growth_mom.png)

* Initial surge in user growth
* Fluctuating month-over-month trend

👉 Indicates inconsistent user acquisition

---

#### 📊 Key Insights Summary

* Casual users ride ~2x longer and farther than subscribers  
* Ride demand peaks during commute hours (7 AM, 1–4 PM)  
* Significant station imbalance exists, requiring redistribution  
* User growth is inconsistent, with fluctuating MoM trends  

#### 💡 Business Recommendations

* Convert casual users to subscribers via targeted plans
* Optimize bike distribution using net flow insights
* Increase bike availability during peak hours
* Improve retention strategies to stabilize growth

---

#### 🛠️ SQL Implementation

* Used **PostgreSQL**, **DBeaver**
* Applied:

  * CTEs
  * Window functions (`LAG`)
  * Aggregations
  * Joins

📎 SQL File:
`/assets/project_analysis_queries.sql`

---

## 📊 Power BI Dashboard

An interactive dashboard to translate SQL insights into business-friendly visuals.

---

### 👥 User Behavior Overview

![User Behavior](/images/pbi_1_user_behavior.png)

**Insights:**

* Majority rides from casual users (~71%)
* Casual users ride longer and farther
* Clear behavioral segmentation

---

### 📍 Operations & Station Analysis

![Station Analysis](/images/pbi_2_operations.png)

**Insights:**

* High-demand stations identified
* Net flow reveals surplus vs deficit stations

👉 Enables operational optimization

---

### 📈 User Growth & Monthly Trends

![Growth](/images/pbi_3_growth_.png)

**Insights:**

* Growth volatility observed
* MoM analysis highlights inconsistent trends

---

### 🧠 Data Modeling (Power BI)

* Implemented **star schema**:

    ![data model](/images/pbi_0_data_model.png)

  * Fact: `rides`
  * Dimensions: `users`, `stations`, `calendar`, `hour`

* Created:

  * Date dimension (Calendar table)

  ```m
  Calendar = 
    ADDCOLUMNS (
    CALENDARAUTO (),
    "Year", YEAR ( [Date] ),
    "Month Number", MONTH ( [Date] ),
    "Month", FORMAT ( [Date], "MMM" ),
    "Quarter", FORMAT([Date],"\QQ"),
    "Day", DAY ( [Date] ),
    "Day of Week", FORMAT ( [Date], "DDD" ),
    "Day of Week Number", WEEKDAY ( [Date], 2 ), -- 2 makes Monday=1, Sunday=7
    "Week Number", WEEKNUM ( [Date], 2 ), -- 2 makes week start on Monday
    "Week", "W-" & WEEKNUM ( [Date], 2 ),
    "Year-Month", FORMAT ( [Date], "YYYY-MMM" ),
    "Year-Month Sort", VALUE ( FORMAT ( [Date], "YYYYMM"))
    )
  ```

  * Hour dimension for time-based analysis

  ```m
  Hour Table = 
    ADDCOLUMNS(
    GENERATESERIES(0, 23, 1),
    "Hour Label", FORMAT(TIME([Value], 0, 0), "hh AM/PM")
    )
  ```

* Used advanced DAX:

  * KPI measures

  ```m
  # Total Rides = COUNT('rides'[ride_id])
  ```

  ```m
  # Total Users = COUNT('rides'[user_id])
  ```

  ```m
  # Avg Ride Distance = AVERAGE('rides'[distance_km])
  ```

  ```m
  # Avg Ride Duration = AVERAGE('rides'[_Ride Duration (mins)])
  ```

  ```m
  _Ride Duration (mins) = DATEDIFF('rides'[start_time], 'rides'[end_time], MINUTE)
  ```

  * Net flow calculations

  ```m
  Arrivals = 
    CALCULATE(
        COUNT('rides'[ride_id]),
        USERELATIONSHIP('rides'[end_station_id], stations[station_id])
    )
  ```

  ```m
  Departures = 
    CALCULATE(
    COUNT('rides'[ride_id]),
    USERELATIONSHIP('rides'[start_station_id], stations[station_id])
    )
  ```

  ```m
  Net Flow = [Arrivals] - [Departures]
  ```

  * MoM growth

  ```m
  MoM Growth % = 
    VAR CurrentMonth = [New Users (Calendar)]
    VAR PrevMonth = 
    CALCULATE(
        [New Users (Calendar)],
        PREVIOUSMONTH('Calendar'[Date])
        )
    RETURN
    DIVIDE(CurrentMonth - PrevMonth, PrevMonth)
  ```

  * `USERELATIONSHIP` for handling multiple date contexts

  ```m
  New Users (Calendar) = 
    CALCULATE(
    COUNT('users'[user_id]),
    USERELATIONSHIP('users'[created_at], Calendar[Date])
    )
  ```

  ```m
  Total Rides (End Station) = 
  CALCULATE(
        COUNT('rides'[ride_id]),
        USERELATIONSHIP('rides'[end_station_id], 
        station [station_id])
    )
  ```

📎 PBIX File:
`/assets/business_analysis_powerbi.pbix`

---

## 🚀 Key Takeaway

This project demonstrates an end-to-end analytics workflow:

* Transforming raw data using SQL
* Building a scalable data model
* Delivering actionable insights through Power BI

---
---

**Author:** Aditya Kumar  
Connect with me on **[Linkedin ↗️](https://www.linkedin.com/in/adikmr/)**
