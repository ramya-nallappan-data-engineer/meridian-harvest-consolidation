-- Step 3: global IDs, MT, header-to-lines check, and every reason
CREATE OR REPLACE VIEW conform_cinderflow AS
WITH joined AS (
    SELECT h.*,
           co.global_company_id,
           cp.global_counterparty_id,
           cm.global_commodity_id,
           cpm.is_internal,
           cpm.status AS counterparty_status,
           try_cast(coalesce(u.factor_to_mt, uc.factor_to_mt) AS DOUBLE) AS factor_to_mt
    FROM stg_cf_history h
    LEFT JOIN ref_company_aliases co
           ON upper(co.source_system) = upper(h.source_system) AND upper(trim(co.source_code)) = h.company_code
    LEFT JOIN ref_counterparty_aliases cp
           ON upper(cp.source_system) = upper(h.source_system) AND upper(trim(cp.source_code)) = h.counterparty_code
    LEFT JOIN ref_counterparty_master cpm
           ON cpm.global_counterparty_id = cp.global_counterparty_id
    LEFT JOIN ref_commodity_aliases cm
           ON upper(cm.source_system) = upper(h.source_system) AND upper(trim(cm.source_code)) = h.commodity_code
    LEFT JOIN ref_uom_reference u
           ON upper(trim(u.unit_code)) = h.uom
    LEFT JOIN ref_uom_commodity_conversion uc
           ON upper(trim(uc.unit_code)) = h.uom AND uc.global_commodity_id = cm.global_commodity_id
),
totals AS (
    SELECT *,
           quantity * factor_to_mt AS quantity_mt,
           sum(quantity * factor_to_mt) OVER w AS lines_total_mt,
           -- same total but reading TON as a metric tonne, which is what the header appears to do
           sum(quantity * CASE WHEN uom = 'TON' THEN 1 ELSE factor_to_mt END) OVER w AS lines_total_ton_as_mt,
           bool_or(is_conflict) OVER w         AS event_conflict
    FROM joined
    WINDOW w AS (PARTITION BY contract_id, version_no)
)
SELECT *,
    list_filter([
        CASE WHEN global_company_id      IS NULL THEN 'UNMAPPED_COMPANY'      END,
        CASE WHEN global_counterparty_id IS NULL THEN 'UNMAPPED_COUNTERPARTY' END,
        CASE WHEN line_no IS NULL THEN 'NO_LINES' END,
        CASE WHEN line_no IS NOT NULL AND global_commodity_id IS NULL THEN 'UNMAPPED_COMMODITY' END,
        CASE WHEN side       IS NULL THEN 'NO_SIDE'        END,
        CASE WHEN status     IS NULL THEN 'UNKNOWN_STATUS' END,
        CASE WHEN trade_date IS NULL THEN 'BAD_TRADE_DATE' END,
        CASE WHEN line_no IS NOT NULL AND (delivery_start IS NULL OR delivery_end IS NULL) THEN 'BAD_DELIVERY_PERIOD' END,
        CASE WHEN delivery_end < delivery_start THEN 'BAD_DELIVERY_WINDOW' END,
        CASE WHEN line_no IS NOT NULL AND quantity IS NULL THEN 'MISSING_QUANTITY' END,
        CASE WHEN global_commodity_id IS NOT NULL AND factor_to_mt IS NULL THEN 'NO_UOM_FACTOR' END,
        CASE WHEN event_conflict THEN 'CONFLICTING_DUPLICATE_LINE' END,
        -- fails only if neither reading of TON explains the header
        CASE WHEN abs(header_qty_mt - lines_total_mt) > 1
              AND abs(header_qty_mt - lines_total_ton_as_mt) > 1 THEN 'HEADER_LINE_MISMATCH' END
    ], lambda x: x IS NOT NULL) AS dq_reasons,
    nullif(concat_ws(' | ',
        CASE WHEN missing_new    THEN 'MISSING_NEW_EVENT' END,
        CASE WHEN unit_price = 0 THEN 'ZERO_PRICE' END,
        CASE WHEN abs(header_qty_mt - lines_total_mt) > 1
              AND abs(header_qty_mt - lines_total_ton_as_mt) <= 1 THEN 'HEADER_TREATS_TON_AS_MT' END), '') AS dq_flags
FROM totals;
