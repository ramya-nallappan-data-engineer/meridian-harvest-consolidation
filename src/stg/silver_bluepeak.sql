-- Step 4: clean rows go to silver, the rest to quarantine. Nothing is dropped.
CREATE OR REPLACE VIEW silver_bluepeak AS
SELECT source_system, contract_id, version_no, is_current,
       global_company_id, global_counterparty_id, global_commodity_id,
       is_internal, counterparty_status,
       side, trade_date, quantity, uom, quantity_mt,
       unit_price, price_unit, currency, delivery_start, delivery_end,
       status, modified_at, extract_date
FROM conform_bluepeak
WHERE len(dq_reasons) = 0;

CREATE OR REPLACE VIEW quarantine_bluepeak AS
SELECT source_system, contract_id, version_no, is_current,
       array_to_string(dq_reasons, ' | ') AS reasons,
       company_code, counterparty_code, commodity_code,
       trade_date_raw, delivery_period_raw, quantity, uom, extract_date
FROM conform_bluepeak
WHERE len(dq_reasons) > 0;
