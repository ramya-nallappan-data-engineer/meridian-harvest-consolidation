-- Step 1: clean columns. One row in, one row out. Raw values kept for quarantine.
CREATE OR REPLACE VIEW stg_bluepeak AS
WITH parsed AS (
    SELECT *,
        -- dd/mm first, mm/dd only if that fails, then ISO
        coalesce(try_strptime(booked_on, '%d/%m/%Y'),
                 try_strptime(booked_on, '%m/%d/%Y'),
                 try_strptime(booked_on, '%Y-%m-%d'))::DATE AS trade_date,
        CASE
            WHEN delivery_period LIKE 'Q%' THEN
                make_date(CAST(substr(delivery_period, 4, 4) AS INT),
                          (CAST(substr(delivery_period, 2, 1) AS INT) - 1) * 3 + 1, 1)
            WHEN try_strptime(delivery_period, '%Y-%m') IS NOT NULL THEN
                try_strptime(delivery_period, '%Y-%m')::DATE
            ELSE try_strptime(delivery_period, '%b-%y')::DATE
        END AS delivery_start
    FROM raw_bluepeak
)
SELECT
    'BluePeak'                        AS source_system,
    trim(trade_no)                    AS contract_id,
    upper(trim(legal_entity))         AS company_code,
    upper(trim(commodity_label))      AS commodity_code,
    upper(trim(customer_account))     AS counterparty_code,
    CASE
        WHEN upper(trim(buy_sell_flag)) IN ('B', 'BUY', 'P') THEN 'BUY'
        WHEN upper(trim(buy_sell_flag)) IN ('S', 'SELL')     THEN 'SELL'
    END                               AS side,
    CASE upper(trim(lifecycle))
        WHEN 'LIVE'   THEN 'OPEN'
        WHEN 'CLOSED' THEN 'SETTLED'
        WHEN 'VOID'   THEN 'CANCELLED'
    END                               AS status,
    trade_date,
    booked_on                         AS trade_date_raw,
    try_cast(volume AS DOUBLE)        AS quantity,
    upper(trim(volume_uom))           AS uom,
    try_cast(agreed_rate AS DOUBLE)   AS unit_price,
    trim(rate_unit)                   AS price_unit,
    -- currency: fix US$, and fall back to the prefix of the rate unit
    CASE
        WHEN upper(trim(currency_code)) = 'US$' THEN 'USD'
        WHEN nullif(trim(currency_code), '') IS NULL THEN upper(split_part(trim(rate_unit), '/', 1))
        ELSE upper(trim(currency_code))
    END                               AS currency,
    delivery_start,
    CASE
        WHEN delivery_period LIKE 'Q%' THEN last_day((delivery_start + INTERVAL 2 MONTH)::DATE)
        ELSE last_day(delivery_start)
    END                               AS delivery_end,
    delivery_period                   AS delivery_period_raw,
    try_cast(coalesce(nullif(trim(revised_ts), ''), entered_ts) AS TIMESTAMP) AS modified_at,
    source_file,
    extract_date
FROM parsed;
