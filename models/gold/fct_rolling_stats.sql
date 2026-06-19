-- models/gold/fct_rolling_stats.sql
{{
  config(materialized = 'table')
}}

SELECT
    hex,
    flight,
    aircraft_type,
    snapshot_ts,
    alt_baro,
    gs,
    mach,
    baro_rate,
    vertical_trend,

    -- 5-snapshot rolling average altitude per aircraft
    AVG(alt_baro) OVER (
        PARTITION BY hex
        ORDER BY snapshot_ts
        ROWS BETWEEN 4 PRECEDING AND CURRENT ROW
    ) AS rolling_avg_altitude,

    -- 5-snapshot rolling average speed per aircraft
    AVG(gs) OVER (
        PARTITION BY hex
        ORDER BY snapshot_ts
        ROWS BETWEEN 4 PRECEDING AND CURRENT ROW
    ) AS rolling_avg_speed,

    -- Max altitude this aircraft has reached
    MAX(alt_baro) OVER (
        PARTITION BY hex
    ) AS session_max_altitude,

    -- Rank by speed within each snapshot
    RANK() OVER (
        PARTITION BY snapshot_minute
        ORDER BY gs DESC
    ) AS speed_rank_in_snapshot

FROM {{ ref('fct_flights') }}