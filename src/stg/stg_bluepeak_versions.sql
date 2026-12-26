-- Step 2: one row per (trade, version). BluePeak has no version number,
-- so the version clock is coalesce(revised_ts, entered_ts).
CREATE OR REPLACE VIEW stg_bluepeak_history AS
SELECT *,
       row_number() OVER (PARTITION BY contract_id ORDER BY modified_at) AS version_no
FROM (
    SELECT *
    FROM stg_bluepeak
    QUALIFY row_number() OVER (
        PARTITION BY contract_id, modified_at
        ORDER BY extract_date DESC
    ) = 1
);
