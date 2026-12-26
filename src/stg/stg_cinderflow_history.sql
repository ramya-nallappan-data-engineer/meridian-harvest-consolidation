-- Step 2: state comes from each event, quantities from the latest NEW or AMEND up to that event
CREATE OR REPLACE VIEW stg_cf_history AS
WITH events AS (
    SELECT h.*,
           (SELECT max(l.line_seq) FROM stg_cf_lines l
             WHERE l.contract_id = h.contract_id AND l.line_seq <= h.version_no) AS line_seq,
           h.version_no = max(h.version_no) OVER (PARTITION BY h.contract_id) AS is_current,
           count(*) FILTER (WHERE h.event_type = 'NEW') OVER (PARTITION BY h.contract_id) = 0 AS missing_new
    FROM stg_cf_headers h
)
SELECT 'CinderFlow' AS source_system,
       e.* EXCLUDE (line_seq, extract_date),
       l.line_no, l.commodity_code, l.quantity, l.uom, l.unit_price,
       l.delivery_start, l.delivery_end, l.delivery_period_raw,
       coalesce(l.is_conflict, false) AS is_conflict,
       e.extract_date
FROM events e
LEFT JOIN stg_cf_lines l
       ON l.contract_id = e.contract_id AND l.line_seq = e.line_seq;
