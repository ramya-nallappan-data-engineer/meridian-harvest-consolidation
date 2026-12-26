CREATE OR REPLACE VIEW stg_astertrade_history AS
SELECT * EXCLUDE (rn)
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY contract_id, version_no
               ORDER BY modified_at DESC NULLS LAST, extract_date DESC
           ) AS rn
    FROM stg_astertrade
)
WHERE rn = 1;

CREATE OR REPLACE VIEW stg_astertrade_current AS
SELECT * EXCLUDE (rn)
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY contract_id
               ORDER BY version_no DESC
           ) AS rn
    FROM stg_astertrade_history
)
WHERE rn = 1;