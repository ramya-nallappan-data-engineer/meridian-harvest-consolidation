-- Gold: one consolidated model. Grain = one row per contract line per version.
-- Onboarding a new system = add its silver and quarantine views to the unions below.
CREATE OR REPLACE VIEW silver_all AS
SELECT * REPLACE ('AsterTrade' AS source_system), 1 AS line_no FROM silver_astertrade
UNION ALL BY NAME
SELECT *, 1 AS line_no FROM silver_bluepeak
UNION ALL BY NAME
SELECT * FROM silver_cinderflow;

CREATE OR REPLACE TABLE fact_contract_history AS
SELECT s.source_system, s.contract_id, s.line_no, s.version_no, s.is_current,
       s.global_company_id,      co.legal_name     AS company_name,
       s.global_counterparty_id, cp.legal_name     AS counterparty_name,
       s.is_internal,            s.counterparty_status,
       s.global_commodity_id,    cm.commodity_name,
       s.side, s.status, s.trade_date, s.delivery_start, s.delivery_end,
       s.quantity, s.uom, s.quantity_mt,
       -- only BluePeak states what the price is per. For MT lines we assume per MT, otherwise unknown
       s.unit_price,
       coalesce(s.price_unit, CASE WHEN s.uom = 'MT' THEN concat(s.currency, '/MT') END) AS price_unit,
       s.currency,
       concat_ws(' | ',
           s.dq_flags,
           CASE WHEN s.delivery_end < s.delivery_start THEN 'DELIVERY_END_BEFORE_START' END) AS dq_flags,
       s.modified_at, s.extract_date
FROM silver_all s
LEFT JOIN ref_company_master co      ON co.global_company_id      = s.global_company_id
LEFT JOIN ref_counterparty_master cp ON cp.global_counterparty_id = s.global_counterparty_id
LEFT JOIN ref_commodity_master cm    ON cm.global_commodity_id    = s.global_commodity_id;

-- What analysts use: latest version only
CREATE OR REPLACE TABLE fact_commercial_contract AS
SELECT * EXCLUDE (is_current) FROM fact_contract_history WHERE is_current;

CREATE OR REPLACE TABLE dq_quarantine AS
SELECT * REPLACE ('AsterTrade' AS source_system) FROM quarantine_astertrade
UNION ALL BY NAME
SELECT * FROM quarantine_bluepeak
UNION ALL BY NAME
SELECT * FROM quarantine_cinderflow;

CREATE OR REPLACE TABLE dq_summary AS
SELECT source_system, reason,
       count(*) AS rows_affected,
       count(*) FILTER (WHERE is_current) AS current_rows_affected
FROM (SELECT source_system, is_current, unnest(string_split(reasons, ' | ')) AS reason FROM dq_quarantine)
GROUP BY ALL
ORDER BY source_system, rows_affected DESC, reason;
