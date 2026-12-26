-- Step 1: clean headers (one row per deal event) and lines (one row per event line)
CREATE OR REPLACE VIEW stg_cf_headers AS
SELECT
    trim(ticket)                  AS contract_id,
    CAST(event_seq AS INTEGER)    AS version_no,
    upper(trim(event_type))       AS event_type,
    upper(trim(branch))           AS company_code,
    upper(trim(partner))          AS counterparty_code,
    CASE
        WHEN upper(trim(deal_type)) IN ('PURCHASE', 'BUY') THEN 'BUY'
        WHEN upper(trim(deal_type)) IN ('SALE', 'SELL')    THEN 'SELL'
    END                           AS side,
    CASE upper(trim(state))
        WHEN 'ACTIVE'    THEN 'OPEN'
        WHEN 'COMPLETED' THEN 'SETTLED'
        WHEN 'CANCELLED' THEN 'CANCELLED'
    END                           AS status,
    -- trade date in UTC
    (try_cast(execution_time AS TIMESTAMPTZ) AT TIME ZONE 'UTC')::DATE AS trade_date,
    execution_time                AS trade_date_raw,
    upper(trim(denomination))     AS currency,
    try_cast(header_qty_total AS DOUBLE) AS header_qty_mt,
    try_cast(audit_changed AS TIMESTAMP) AS modified_at,
    extract_date
FROM raw_cinderflow_headers
-- one row per event: the latest change wins
QUALIFY row_number() OVER (
    PARTITION BY trim(ticket), CAST(event_seq AS INTEGER)
    ORDER BY try_cast(audit_changed AS TIMESTAMP) DESC, extract_date DESC
) = 1;

CREATE OR REPLACE VIEW stg_cf_lines AS
WITH typed AS (
    SELECT DISTINCT
        trim(ticket)                  AS contract_id,
        CAST(event_seq AS INTEGER)    AS line_seq,
        CAST(line_no AS INTEGER)      AS line_no,
        upper(trim(material))         AS commodity_code,
        try_cast(line_qty AS DOUBLE)  AS quantity,
        CASE upper(trim(qty_unit)) WHEN 'M/T' THEN 'MT' ELSE upper(trim(qty_unit)) END AS uom,
        try_cast(settlement_price AS DOUBLE) AS unit_price,
        try_strptime(laycan_from, '%Y%m%d')::DATE AS delivery_start,
        try_strptime(laycan_to, '%Y%m%d')::DATE   AS delivery_end,
        concat(laycan_from, ' to ', laycan_to)    AS delivery_period_raw,
        extract_date
    FROM raw_cinderflow_lines
),
latest_file AS (
    SELECT * FROM typed
    QUALIFY rank() OVER (PARTITION BY contract_id, line_seq, line_no ORDER BY extract_date DESC) = 1
)
-- two different versions of the same line in the same file = a conflict we will not guess
SELECT *,
       count(*) OVER (PARTITION BY contract_id, line_seq, line_no) > 1 AS is_conflict
FROM latest_file
QUALIFY row_number() OVER (PARTITION BY contract_id, line_seq, line_no ORDER BY quantity) = 1;
