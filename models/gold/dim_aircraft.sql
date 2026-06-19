-- models/gold/dim_aircraft.sql
{{
  config(
    materialized = 'table'
  )
}}

SELECT DISTINCT
    aircraft_type,

    -- Manufacturer: purely from first 1-2 chars, no hardcoding
    CASE
        WHEN LEFT(aircraft_type, 2) = 'DH' THEN 'De Havilland'
        WHEN LEFT(aircraft_type, 2) = 'AT' THEN 'ATR'
        WHEN LEFT(aircraft_type, 1) = 'A'  THEN 'Airbus'
        WHEN LEFT(aircraft_type, 1) = 'B'  THEN 'Boeing'
        WHEN LEFT(aircraft_type, 1) = 'E'  THEN 'Embraer'
        WHEN LEFT(aircraft_type, 1) = 'F'  THEN 'Dassault'
        WHEN LEFT(aircraft_type, 1) = 'C'  THEN 'Cessna'
        WHEN LEFT(aircraft_type, 1) = 'P'  THEN 'Piper'
        ELSE 'Unknown'
    END AS manufacturer,

    -- Family: just first 3 chars groups same base model
    -- e.g. A320, A20N → "A32" / "A20" — no need to list every variant
    LEFT(aircraft_type, 3) AS family_code,

    -- Category label: comes directly from API, no hardcoding needed
    CASE
        WHEN category = 'A1' THEN 'Light'
        WHEN category = 'A2' THEN 'Small'
        WHEN category = 'A3' THEN 'Medium'
        WHEN category = 'A4' THEN 'Large'
        WHEN category = 'A5' THEN 'Heavy'
        WHEN category = 'A6' THEN 'High Vortex'
        WHEN category = 'A7' THEN 'Rotorcraft'
        WHEN category = 'B1' THEN 'Glider'
        WHEN category = 'B2' THEN 'Lighter than air'
        WHEN category = 'B3' THEN 'Parachutist'
        WHEN category = 'B4' THEN 'Ultralight'
        WHEN category = 'B6' THEN 'UAV'
        WHEN category = 'C1' THEN 'Surface Vehicle'
        ELSE 'Unknown'
    END AS category_label,

    -- Wide body: purely from category — A5 (Heavy) are widebodies
    -- No need to list every aircraft type
    CASE
        WHEN category = 'A5' THEN TRUE
        ELSE FALSE
    END AS wide_body,

    -- Engine type: from category, no hardcoding aircraft types
    CASE
        WHEN category = 'A7' THEN 'Rotorcraft'
        WHEN category IN ('A1','A2') THEN 'Piston/Turboprop'
        WHEN category IN ('A3','A4','A5') THEN 'Turbofan'
        ELSE 'Unknown'
    END AS engine_type,

    -- These come directly from API — no derivation needed
    -- Just aggregate stats from your actual data
    COUNT(*)                        AS total_observations,
    COUNT(DISTINCT hex)             AS unique_aircraft_seen,
    COUNT(DISTINCT flight)          AS unique_flights_seen,
    ROUND(AVG(alt_baro), 0)         AS avg_cruise_altitude_ft,
    ROUND(AVG(gs), 1)               AS avg_cruise_speed_kts,
    ROUND(AVG(mach), 3)             AS avg_mach_number,
    MIN(snapshot_ts)                AS first_seen,
    MAX(snapshot_ts)                AS last_seen

FROM {{ source('staging', 'stg_flights') }}
WHERE aircraft_type IS NOT NULL

GROUP BY
    aircraft_type,
    manufacturer,
    family_code,
    category_label,
    wide_body,
    engine_type