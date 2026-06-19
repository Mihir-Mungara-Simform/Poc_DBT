-- models/gold/fct_airspace_density.sql
{{
  config(
    materialized = 'incremental',
    unique_key   = ['snapshot_minute', 'grid_cell', 'flight_phase']
  )
}}

SELECT
    snapshot_minute,
    grid_cell,
    grid_lat,
    grid_lon,
    flight_phase,

    COUNT(*)                                              AS aircraft_count,
    COUNT(DISTINCT aircraft_type)                         AS unique_aircraft_types,
    COUNT(DISTINCT CASE WHEN is_heavy THEN hex END)       AS heavy_count,
    COUNT(DISTINCT CASE WHEN is_emergency THEN hex END)   AS emergency_count,

    ROUND(AVG(alt_baro), 0)                               AS avg_altitude_ft,
    ROUND(AVG(gs), 1)                                     AS avg_ground_speed,
    ROUND(AVG(mach), 3)                                   AS avg_mach,
    ROUND(MAX(gs), 1)                                     AS max_ground_speed,

    ROUND(AVG(oat), 1)                                    AS avg_oat,
    ROUND(AVG(wind_speed), 1)                             AS avg_wind_speed,
    ROUND(AVG(rssi), 1)                                   AS avg_signal_rssi,

    SUM(CASE WHEN vertical_trend = 'Climbing'
             THEN 1 ELSE 0 END)                           AS climbing_count,
    SUM(CASE WHEN vertical_trend = 'Descending'
             THEN 1 ELSE 0 END)                           AS descending_count,
    SUM(CASE WHEN vertical_trend = 'Level'
             THEN 1 ELSE 0 END)                           AS level_count

FROM {{ ref('fct_flights') }}

{% if is_incremental() %}
WHERE snapshot_minute > (SELECT MAX(snapshot_minute) FROM {{ this }})
{% endif %}

GROUP BY 1,2,3,4,5