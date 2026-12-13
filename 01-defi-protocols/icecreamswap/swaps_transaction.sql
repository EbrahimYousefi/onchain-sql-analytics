WITH POOLS_DETAILS AS
  (SELECT *
   FROM $query('9a3a6c29-8595-4e4c-a06e-4677f13d1b5a')),
     ICECREAMSWAP_ASSETS_PRICE_USD AS
  (SELECT *
   FROM $query('571d4059-8f4c-40c5-a071-58b1338fde7a')),
     V2_SWAPS_TRANSACTION_EXTRACTED_AMOUNTS AS
  (SELECT LOGS.BLOCK_TIMESTAMP,
          LOGS.TX_HASH,
          LOGS.ORIGIN_FROM_ADDRESS AS WALLET,
          LOGS.CONTRACT_ADDRESS AS POOL_ADDRESS,
          POOLS.PAIR,
          POOLS.VERSION,
          POOLS.CATEGORY,
          (UTILS.UDF_HEX_TO_INT(SUBSTR(LOGS.DATA, 3 + 64 * 0, 64)))::FLOAT AS RAW_AMOUNT_0_IN,
          (UTILS.UDF_HEX_TO_INT(SUBSTR(LOGS.DATA, 3 + 64 * 1, 64)))::FLOAT AS RAW_AMOUNT_1_IN,
          (UTILS.UDF_HEX_TO_INT(SUBSTR(LOGS.DATA, 3 + 64 * 2, 64)))::FLOAT AS RAW_AMOUNT_0_OUT,
          (UTILS.UDF_HEX_TO_INT(SUBSTR(LOGS.DATA, 3 + 64 * 3, 64)))::FLOAT AS RAW_AMOUNT_1_OUT,
          POOLS.TOKEN_0_ADDRESS,
          POOLS.TOKEN_1_ADDRESS,
          POOLS.TOKEN_0_SYMBOL,
          POOLS.TOKEN_1_SYMBOL,
          POOLS.TOKEN_0_DECIMALS,
          POOLS.TOKEN_1_DECIMALS
   FROM CORE.CORE.FACT_EVENT_LOGS LOGS
   JOIN POOLS_DETAILS POOLS ON POOLS.POOL_ADDRESS = LOGS.CONTRACT_ADDRESS
   WHERE LOGS.TOPIC_0 IN ('0xd78ad95fa46c994b6551d0da85fc275fe613ce37657fb8d5e3d130840159d822')
     AND LOGS.TX_SUCCEEDED = TRUE
     AND LOGS.BLOCK_TIMESTAMP::DATE >= '2023-02-08'
     AND POOLS.VERSION = 'V2'),
     V2_SWAPS_TRANSACTION_CALCULATEDA_MOUNTS AS
  (SELECT *,
          IFF(RAW_AMOUNT_0_IN > 0, TOKEN_0_ADDRESS, TOKEN_1_ADDRESS) AS TOKEN_IN_ADDRESS,
          IFF(RAW_AMOUNT_0_IN > 0, TOKEN_0_SYMBOL, TOKEN_1_SYMBOL) AS TOKEN_IN_SYMBOL,
          IFF(RAW_AMOUNT_0_IN > 0, TOKEN_0_DECIMALS, TOKEN_1_DECIMALS) AS TOKEN_IN_DECIMALS,
          IFF(RAW_AMOUNT_0_OUT > 0, TOKEN_0_ADDRESS, TOKEN_1_ADDRESS) AS TOKEN_OUT_ADDRESS,
          IFF(RAW_AMOUNT_0_OUT > 0, TOKEN_0_SYMBOL, TOKEN_1_SYMBOL) AS TOKEN_OUT_SYMBOL,
          IFF(RAW_AMOUNT_0_OUT > 0, TOKEN_0_DECIMALS, TOKEN_1_DECIMALS) AS TOKEN_OUT_DECIMALS,
          ABS(IFF(RAW_AMOUNT_0_IN > 0, (RAW_AMOUNT_0_IN * POW(10, -TOKEN_0_DECIMALS)), (RAW_AMOUNT_1_IN * POW(10, -TOKEN_1_DECIMALS)))) AS AMOUNT_IN,
          ABS(IFF(RAW_AMOUNT_0_OUT > 0, (RAW_AMOUNT_0_OUT * POW(10, -TOKEN_0_DECIMALS)), (RAW_AMOUNT_1_OUT * POW(10, -TOKEN_1_DECIMALS)))) AS AMOUNT_OUT
   FROM V2_SWAPS_TRANSACTION_EXTRACTED_AMOUNTS),
     V3_SWAPS_TRANSACTION_EXTRACTED_AMOUNTS AS
  (SELECT LOGS.BLOCK_TIMESTAMP,
          LOGS.TX_HASH,
          LOGS.ORIGIN_FROM_ADDRESS AS WALLET,
          LOGS.CONTRACT_ADDRESS AS POOL_ADDRESS,
          POOLS.PAIR,
          POOLS.VERSION,
          POOLS.CATEGORY,
          (UTILS.UDF_HEX_TO_INT('s2c', SUBSTR(LOGS.DATA, 3 + 64 * 0, 64)))::FLOAT AS RAW_AMOUNT_0,
          (UTILS.UDF_HEX_TO_INT('s2c', SUBSTR(LOGS.DATA, 3 + 64 * 1, 64)))::FLOAT AS RAW_AMOUNT_1,
          POOLS.TOKEN_0_ADDRESS,
          POOLS.TOKEN_1_ADDRESS,
          POOLS.TOKEN_0_SYMBOL,
          POOLS.TOKEN_1_SYMBOL,
          POOLS.TOKEN_0_DECIMALS,
          POOLS.TOKEN_1_DECIMALS
   FROM CORE.CORE.FACT_EVENT_LOGS LOGS
   JOIN POOLS_DETAILS POOLS ON (POOLS.POOL_ADDRESS = LOGS.CONTRACT_ADDRESS)
   WHERE LOGS.BLOCK_TIMESTAMP::DATE > '2023-11-23'
     AND LOGS.TOPIC_0 = '0x19b47279256b2a23a1665c810c8d55a1758940ee09377d4f8d26497a3577dc83'
     AND LOGS.TX_SUCCEEDED = TRUE
     AND POOLS.VERSION = 'V3'),
     V3_SWAPS_TRANSACTION_CALCULATEDA_MOUNTS AS
  (SELECT *,
          IFF(RAW_AMOUNT_0 > 0, TOKEN_0_ADDRESS, TOKEN_1_ADDRESS) AS TOKEN_IN_ADDRESS,
          IFF(RAW_AMOUNT_0 > 0, TOKEN_0_SYMBOL, TOKEN_1_SYMBOL) AS TOKEN_IN_SYMBOL,
          IFF(RAW_AMOUNT_0 > 0, TOKEN_0_DECIMALS, TOKEN_1_DECIMALS) AS TOKEN_IN_DECIMALS,
          IFF(RAW_AMOUNT_0 < 0, TOKEN_0_ADDRESS, TOKEN_1_ADDRESS) AS TOKEN_OUT_ADDRESS,
          IFF(RAW_AMOUNT_0 < 0, TOKEN_0_SYMBOL, TOKEN_1_SYMBOL) AS TOKEN_OUT_SYMBOL,
          IFF(RAW_AMOUNT_0 < 0, TOKEN_0_DECIMALS, TOKEN_1_DECIMALS) AS TOKEN_OUT_DECIMALS,
          ABS(IFF(RAW_AMOUNT_0 > 0, (RAW_AMOUNT_0 * POW(10, -TOKEN_0_DECIMALS)), (RAW_AMOUNT_1 * POW(10, -TOKEN_1_DECIMALS)))) AS AMOUNT_IN,
          ABS(IFF(RAW_AMOUNT_0 < 0, (RAW_AMOUNT_0 * POW(10, -TOKEN_0_DECIMALS)), (RAW_AMOUNT_1 * POW(10, -TOKEN_1_DECIMALS)))) AS AMOUNT_OUT
   FROM V3_SWAPS_TRANSACTION_EXTRACTED_AMOUNTS),
     SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS AS (
                                                   (SELECT BLOCK_TIMESTAMP,
                                                           TX_HASH,
                                                           WALLET,
                                                           POOL_ADDRESS,
                                                           PAIR,
                                                           VERSION,
                                                           CATEGORY,
                                                           TOKEN_IN_ADDRESS,
                                                           TOKEN_IN_SYMBOL,
                                                           AMOUNT_IN,
                                                           TOKEN_OUT_ADDRESS,
                                                           TOKEN_OUT_SYMBOL,
                                                           AMOUNT_OUT
                                                    FROM V2_SWAPS_TRANSACTION_CALCULATEDA_MOUNTS)
                                                 UNION
                                                   (SELECT BLOCK_TIMESTAMP,
                                                           TX_HASH,
                                                           WALLET,
                                                           POOL_ADDRESS,
                                                           PAIR,
                                                           VERSION,
                                                           CATEGORY,
                                                           TOKEN_IN_ADDRESS,
                                                           TOKEN_IN_SYMBOL,
                                                           AMOUNT_IN,
                                                           TOKEN_OUT_ADDRESS,
                                                           TOKEN_OUT_SYMBOL,
                                                           AMOUNT_OUT
                                                    FROM V3_SWAPS_TRANSACTION_CALCULATEDA_MOUNTS)),
     CORE_SWAPS_TRANSACTION_DETAILS AS
  (SELECT PD.*
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS PD
   WHERE CATEGORY = 'Core'),
     CORE_SWAPS_TRANSACTION_DETAILS_WITH_PRICES_0 AS (
                                                        (SELECT SWAPS.*,
                                                                PRICE_USD AS TOKEN_IN_PRICE_USD,
                                                                TOKEN_IN_PRICE_USD * AMOUNT_IN AS AMOUNT_IN_USD,
                                                                (AMOUNT_IN / AMOUNT_OUT) * PRICE_USD AS TOKEN_OUT_PRICE_USD,
                                                                TOKEN_OUT_PRICE_USD * AMOUNT_OUT AS AMOUNT_OUT_USD
                                                         FROM CORE_SWAPS_TRANSACTION_DETAILS SWAPS
                                                         JOIN ICECREAMSWAP_ASSETS_PRICE_USD PRICES ON (DATE = BLOCK_TIMESTAMP::DATE
                                                                                                       AND PRICES.TOKEN_ADDRESS IS NULL)
                                                         WHERE TOKEN_IN_ADDRESS IN ('0xb0788b601c0d712702bc829b52771199ad8e33ff',
                                                                                    '0x191e94fa59739e188dce837f7f6978d84727ad01',
                                                                                    '0x40375c92d9faf44d2f9db9bd9ba41a3317a2404f'))
                                                      UNION
                                                        (SELECT SWAPS.*,
                                                                (AMOUNT_OUT / AMOUNT_IN) * PRICE_USD AS TOKEN_IN_PRICE_USD,
                                                                TOKEN_IN_PRICE_USD * AMOUNT_IN AS AMOUNT_IN_USD,
                                                                PRICE_USD AS TOKEN_OUT_PRICE_USD,
                                                                TOKEN_OUT_PRICE_USD * AMOUNT_OUT AS AMOUNT_OUT_USD,
                                                         FROM CORE_SWAPS_TRANSACTION_DETAILS SWAPS
                                                         JOIN ICECREAMSWAP_ASSETS_PRICE_USD PRICES ON (DATE = BLOCK_TIMESTAMP::DATE
                                                                                                       AND PRICES.TOKEN_ADDRESS IS NULL)
                                                         WHERE TOKEN_OUT_ADDRESS IN ('0xb0788b601c0d712702bc829b52771199ad8e33ff',
                                                                                     '0x191e94fa59739e188dce837f7f6978d84727ad01',
                                                                                     '0x40375c92d9faf44d2f9db9bd9ba41a3317a2404f'))),
     CORE_SWAPS_TRANSACTION_DETAILS_WITH_PRICES AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          POOL_ADDRESS,
          PAIR,
          VERSION,
          CATEGORY,
          TOKEN_IN_ADDRESS,
          TOKEN_IN_SYMBOL,
          AMOUNT_IN,
          TOKEN_OUT_ADDRESS,
          TOKEN_OUT_SYMBOL,
          AMOUNT_OUT,
          AVG(TOKEN_IN_PRICE_USD) AS TOKEN_IN_PRICE_USD,
          AVG(AMOUNT_IN_USD) AS AMOUNT_IN_USD,
          AVG(TOKEN_OUT_PRICE_USD) AS TOKEN_OUT_PRICE_USD,
          AVG(AMOUNT_OUT_USD) AS AMOUNT_OUT_USD
   FROM CORE_SWAPS_TRANSACTION_DETAILS_WITH_PRICES_0
   GROUP BY 1,
            2,
            3,
            4,
            5,
            6,
            7,
            8,
            9,
            10,
            11,
            12,
            13),
     OTHERS_SWAPS_TRANSACTION_DETAILS AS
  (SELECT PD.*
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS PD
   WHERE CATEGORY != 'Core'),
     OTHERS_SWAPS_TRANSACTION_DETAILS_WITH_PRICES_0 AS
  (SELECT SWAPS.*,
          PRICES_1.PRICE_USD AS TOKEN_IN_PRICE_USD,
          TOKEN_IN_PRICE_USD * AMOUNT_IN AS AMOUNT_IN_USD,
          PRICES_2.PRICE_USD AS TOKEN_OUT_PRICE_USD,
          TOKEN_OUT_PRICE_USD * AMOUNT_OUT AS AMOUNT_OUT_USD
   FROM OTHERS_SWAPS_TRANSACTION_DETAILS SWAPS
   LEFT JOIN ICECREAMSWAP_ASSETS_PRICE_USD PRICES_1 ON (SWAPS.TOKEN_IN_ADDRESS = PRICES_1.TOKEN_ADDRESS
                                                        AND PRICES_1.DATE = BLOCK_TIMESTAMP::DATE
                                                        AND PRICES_1.TOKEN_ADDRESS IS NOT NULL)
   LEFT JOIN ICECREAMSWAP_ASSETS_PRICE_USD PRICES_2 ON (SWAPS.TOKEN_OUT_ADDRESS = PRICES_2.TOKEN_ADDRESS
                                                        AND PRICES_2.DATE = BLOCK_TIMESTAMP::DATE
                                                        AND PRICES_2.TOKEN_ADDRESS IS NOT NULL)),
     OTHERS_SWAPS_TRANSACTION_DETAILS_WITH_PRICES AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          POOL_ADDRESS,
          PAIR,
          VERSION,
          CATEGORY,
          TOKEN_IN_ADDRESS,
          TOKEN_IN_SYMBOL,
          AMOUNT_IN,
          TOKEN_OUT_ADDRESS,
          TOKEN_OUT_SYMBOL,
          AMOUNT_OUT,
          TOKEN_IN_PRICE_USD,
          AMOUNT_IN_USD,
          TOKEN_OUT_PRICE_USD,
          AMOUNT_OUT_USD
   FROM OTHERS_SWAPS_TRANSACTION_DETAILS_WITH_PRICES_0),
     SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS_WITH_PRICES AS
  (SELECT *
   FROM CORE_SWAPS_TRANSACTION_DETAILS_WITH_PRICES
   UNION SELECT *
   FROM OTHERS_SWAPS_TRANSACTION_DETAILS_WITH_PRICES),
     DAILY_ICECREAMSWAP_SWAPS AS
  (SELECT BLOCK_TIMESTAMP::DATE AS "Date",
          VERSION,
          POOL_ADDRESS,
          PAIR,
          SUM(AMOUNT_OUT_USD) AS DAILY_SWAP_VOLUME_USD
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS_WITH_PRICES
   GROUP BY 1,
            2,
            3,
            4),
     DAILY_ICECREAMSWAP_SWAPS_REMOVE_GAP_DAYS AS
  (SELECT "Date",
          VERSION,
          POOL_ADDRESS,
          PAIR,
          SUM(DAILY_SWAP_VOLUME_USD) OVER (PARTITION BY VERSION, POOL_ADDRESS, PAIR
                                           ORDER BY "Date") AS TOTAL_SWAP_VOLUME,
          LEAD("Date", 1, CURRENT_DATE + 1) OVER (PARTITION BY VERSION, POOL_ADDRESS, PAIR
                                                  ORDER BY "Date") AS NEXT_DAYS
   FROM DAILY_ICECREAMSWAP_SWAPS),
     DAYS_GENERATOR AS
  (SELECT '2023-02-01'::DATE + X AS DAYS
   FROM
     (SELECT ROW_NUMBER() OVER (
                                ORDER BY 0) X
      FROM TABLE (GENERATOR(ROWCOUNT => 1000)))
   WHERE DAYS <= CURRENT_DATE),
     COMMUTATIVE_SWAPS AS
  (SELECT GENERATOR.DAYS AS "Date",
          VERSION,
          POOL_ADDRESS,
          PAIR,
          SUM(TOTAL_SWAP_VOLUME) AS COMMUTATIVE_SWAP_VOLUME_USD
   FROM DAILY_ICECREAMSWAP_SWAPS_REMOVE_GAP_DAYS GAP
   INNER JOIN DAYS_GENERATOR GENERATOR ON GAP."Date" <= GENERATOR.DAYS
   AND GENERATOR.DAYS < GAP.NEXT_DAYS
   GROUP BY 1,
            2,
            3,
            4),
     COMMUTATIVE_SWAPS_WITH_DAILY_METRICS AS
  (SELECT "Date",
          VERSION,
          POOL_ADDRESS,
          PAIR,
          IFF(DAILY_SWAP_VOLUME_USD IS NULL, 0, DAILY_SWAP_VOLUME_USD) AS DAILY_SWAP_VOLUME_USD,
          COMMUTATIVE_SWAP_VOLUME_USD
   FROM COMMUTATIVE_SWAPS
   FULL OUTER JOIN DAILY_ICECREAMSWAP_SWAPS REMOVE_FROM_POOL USING ("Date",
                                                                    VERSION,
                                                                    POOL_ADDRESS,
                                                                    PAIR))
SELECT *
FROM COMMUTATIVE_SWAPS_WITH_DAILY_METRICS
