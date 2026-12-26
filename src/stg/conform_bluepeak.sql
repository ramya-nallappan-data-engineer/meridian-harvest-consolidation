-- Step 3: source codes to global IDs, quantity to MT, collect every reason
CREATE OR REPLACE VIEW conform_bluepeak AS
SELECT *,
    list_filter([
        CASE WHEN global_company_id      IS NULL THEN 'UNMAPPED_COMPANY'      END,
        CASE WHEN global_counterparty_id IS NULL THEN 'UNMAPPED_COUNTERPARTY' END,
        CASE WHEN global_commodity_id    IS NULL THEN 'UNMAPPED_COMMODITY'    END,
        CASE WHEN side                   IS NULL THEN 'NO_SIDE'               END,
        CASE WHEN status                 IS NULL THEN 'UNKNOWN_STATUS'        END,
        CASE WHEN trade_date             IS NULL THEN 'BAD_TRADE_DATE'        END,
        CASE WHEN delivery_start         IS NULL THEN 'BAD_DELIVERY_PERIOD'   END,
        CASE WHEN quantity               IS NULL THEN 'MISSING_QUANTITY'      END,
        CASE WHEN global_commodity_id IS NOT NULL AND factor_to_mt IS NULL
             THEN 'NO_UOM_FACTOR' END
    ], lambda x: x IS NOT NULL) AS dq_reasons
FROM (
    SELECT
        h.*,
        h.version_no = max(h.version_no) OVER (PARTITION BY h.contract_id) AS is_current,
        co.global_company_id,
        cp.global_counterparty_id,
        cm.global_commodity_id,
        cpm.is_internal,
        cpm.status AS counterparty_status,
        try_cast(coalesce(u.factor_to_mt, uc.factor_to_mt) AS DOUBLE) AS factor_to_mt,
        h.quantity * try_cast(coalesce(u.factor_to_mt, uc.factor_to_mt) AS DOUBLE) AS quantity_mt
    FROM stg_bluepeak_history h
    LEFT JOIN ref_company_aliases co
           ON upper(co.source_system) = upper(h.source_system)
          AND upper(trim(co.source_code)) = h.company_code
    LEFT JOIN ref_counterparty_aliases cp
           ON upper(cp.source_system) = upper(h.source_system)
          AND upper(trim(cp.source_code)) = h.counterparty_code
    LEFT JOIN ref_counterparty_master cpm
           ON cpm.global_counterparty_id = cp.global_counterparty_id
    LEFT JOIN ref_commodity_aliases cm
           ON upper(cm.source_system) = upper(h.source_system)
          AND upper(trim(cm.source_code)) = h.commodity_code
    LEFT JOIN ref_uom_reference u
           ON upper(trim(u.unit_code)) = h.uom
    LEFT JOIN ref_uom_commodity_conversion uc
           ON upper(trim(uc.unit_code)) = h.uom
          AND uc.global_commodity_id = cm.global_commodity_id
);
