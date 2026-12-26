CREATE OR REPLACE VIEW stg_astertrade AS
SELECT
    'ASTERTRADE'                                   AS source_system,
    contract_id                                    AS contract_id,
    try_cast(revision AS INTEGER)                  AS version_no,
    upper(trim(company_code))                      AS company_code,
    upper(trim(product_code))                      AS commodity_code,
    upper(trim(counterparty_ref))                  AS counterparty_code,
    CASE upper(trim(side))
         WHEN 'BUY'  THEN 'BUY'  WHEN 'B' THEN 'BUY'
         WHEN 'SELL' THEN 'SELL' WHEN 'S' THEN 'SELL'
         ELSE NULL END                             AS side,
    trade_date                                     AS trade_date_raw,
    try_cast(trade_date AS DATE)                   AS trade_date,
    try_cast(quantity AS DOUBLE)                   AS quantity,
    CASE upper(trim(uom)) WHEN 'M/T' THEN 'MT'
         ELSE upper(trim(uom)) END                 AS uom,
    try_cast(unit_price AS DOUBLE)                 AS unit_price,
    upper(trim(currency))                          AS currency,
    try_cast(delivery_start AS DATE)               AS delivery_start,
    try_cast(delivery_end AS DATE)                 AS delivery_end,
    upper(trim(status))                            AS status,
    try_cast(modified_at AS TIMESTAMP)             AS modified_at,
    extract_date
FROM raw_astertrade;