{{
  config(
    materialized     = 'incremental',
    unique_key       = ['hex', 'snapshot_ts'],
    on_schema_change = 'sync_all_columns'
  )
}}

SELECT
    -- Identity
    f.hex,
    f.flight,
    f.registration,
    f.aircraft_type,
    f.aircraft_desc,
    f.category,

    -- Position
    f.latitude,
    f.longitude,
    f.alt_baro,
    f.alt_geom,

    -- Speed & Movement
    f.gs,
    f.ias,
    f.tas,
    f.mach,
    f.track,
    f.baro_rate,
    f.geom_rate,
    f.roll,

    -- Atmospheric
    f.wind_dir,
    f.wind_speed,
    f.oat,
    f.tat,
    (f.tat - f.oat)                                AS temp_rise,

    -- Navigation
    f.squawk,
    f.emergency,
    f.nav_altitude,
    f.nav_heading,
    f.nav_qnh,

    -- Signal
    f.nic,
    f.rssi,
    f.messages,
    f.seen,
    f.dst,

    -- Pre-computed derived (from Lambda)
    f.flight_phase,
    f.vertical_trend,
    f.speed_category,
    f.is_heavy,
    f.grid_cell,
    f.grid_lat,
    f.grid_lon,

    -- Extra derived in dbt
    (f.alt_geom - f.alt_baro)                      AS geom_baro_diff,
    CASE
        WHEN f.squawk IN ('7500','7600','7700')
        THEN TRUE ELSE FALSE
    END                                            AS is_special_squawk,
    CASE
        WHEN f.emergency != 'none'
         AND f.emergency IS NOT NULL
        THEN TRUE ELSE FALSE
    END                                            AS is_emergency,
    EXTRACT(HOUR FROM f.snapshot_ts)               AS hour_of_day,
    DAYNAME(f.snapshot_ts)                         AS day_of_week,
    DATE_TRUNC('minute', f.snapshot_ts)            AS snapshot_minute,
    f.snapshot_ts,
    f.processed_time,

    -- ── dim_aircraft enrichment ──────────────────
    da.manufacturer,
    da.family_code                                 AS aircraft_family,
    da.category_label,
    da.wide_body,
    da.engine_type,
    
    -- ── dim_regions enrichment ───────────────────
    dr.state_name                                  AS indian_state,

    -- ── dim_airports enrichment ──────────────────
    ap.iata_code                                   AS nearest_airport_iata,
    ap.name                                        AS nearest_airport_name,
    ap.municipality                                AS nearest_airport_city,
    ap.type                                        AS nearest_airport_type,
    ap.elevation_ft                                AS nearest_airport_elevation_ft,
    ROUND(
        SQRT(
            POWER(f.latitude  - ap.latitude_deg,  2) +
            POWER(f.longitude - ap.longitude_deg, 2)
        ) * 111.32
    , 1)                                           AS dist_to_nearest_airport_km

FROM {{ source('staging', 'stg_flights') }} f

-- ── dim_aircraft ─────────────────────────────────
LEFT JOIN {{ ref('dim_aircraft') }} da
    ON f.aircraft_type = da.aircraft_type

-- ── dim_regions ──────────────────────────────────
LEFT JOIN {{ source('reference', 'dim_regions') }} dr
    ON  f.latitude  BETWEEN dr.min_lat AND dr.max_lat
    AND f.longitude BETWEEN dr.min_lon AND dr.max_lon

-- ── dim_airports (nearest airport per flight) ────
LEFT JOIN {{ source('reference', 'dim_airports') }} ap
    ON  ap.latitude_deg  BETWEEN f.latitude  - 2 AND f.latitude  + 2
    AND ap.longitude_deg BETWEEN f.longitude - 2 AND f.longitude + 2

WHERE f.latitude  IS NOT NULL
  AND f.longitude IS NOT NULL
  AND f.hex       IS NOT NULL

{% if is_incremental() %}
  AND f.snapshot_ts >
      (
          SELECT COALESCE(MAX(snapshot_ts), '1900-01-01'::TIMESTAMP)
          FROM {{ this }}
      )
{% endif %}

QUALIFY ROW_NUMBER() OVER (
    PARTITION BY f.hex, f.snapshot_ts
    ORDER BY 
        COALESCE(
            POWER(f.latitude  - ap.latitude_deg,  2) + 
            POWER(f.longitude - ap.longitude_deg, 2), 
            99999999
        ) ASC
) = 1