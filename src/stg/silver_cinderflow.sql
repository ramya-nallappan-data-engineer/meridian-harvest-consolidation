-- Step 4: one bad line holds back the whole deal version, so no deal is half reported
CREATE OR REPLACE VIEW silver_cinderflow AS
WITH bad AS (
    SELECT DISTINCT contract_id, version_no FROM conform_cinderflow WHERE len(dq_reasons) > 0
)
SELECT source_system, contract_id, version_no, is_current, line_no,
       global_company_id, global_counterparty_id, global_commodity_id,
       is_internal, counterparty_status,
       side, trade_date, quantity, uom, quantity_mt,
       unit_price, currency, delivery_start, delivery_end,
       status, modified_at, extract_date, dq_flags
FROM conform_cinderflow c
WHERE NOT EXISTS (SELECT 1 FROM bad b WHERE b.contract_id = c.contract_id AND b.version_no = c.version_no);

CREATE OR REPLACE VIEW quarantine_cinderflow AS
SELECT source_system, contract_id, version_no, is_current, line_no,
       CASE WHEN len(dq_reasons) = 0 THEN 'OTHER_LINE_IN_DEAL_FAILED'
            ELSE array_to_string(dq_reasons, ' | ') END AS reasons,
       company_code, counterparty_code, commodity_code,
       trade_date_raw, delivery_period_raw, quantity, uom, extract_date
FROM conform_cinderflow c
WHERE EXISTS (SELECT 1 FROM conform_cinderflow b
              WHERE b.contract_id = c.contract_id AND b.version_no = c.version_no AND len(b.dq_reasons) > 0)
UNION ALL
-- lines whose event has no header
SELECT 'CinderFlow', l.contract_id, l.line_seq, NULL, l.line_no,
       'ORPHAN_LINE_NO_HEADER', NULL, NULL, l.commodity_code,
       NULL, l.delivery_period_raw, l.quantity, l.uom, l.extract_date
FROM stg_cf_lines l
WHERE NOT EXISTS (SELECT 1 FROM stg_cf_headers h
                  WHERE h.contract_id = l.contract_id AND h.version_no = l.line_seq);
