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
   WHERE LOGS.TOPIC_0 = '0x19b47279256b2a23a1665c810c8d55a1758940ee09377d4f8d26497a3577dc83'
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
     ICECREAMSWAP_SWAPS AS
  (SELECT WALLET,
          TX_HASH,
          AMOUNT_OUT_USD
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS_WITH_PRICES
   WHERE WALLET NOT IN ('0x3fae167f8d9bb5167b05e952dab4ac19f01b24c6',
                        '0x528e7af33043da06ca3dd407626a71dbbd3173d6',
                        '0x53377880189ecfd75662e03698d855a570afdf00',
                        '0xeb84b07dfcddc1b29b02d926c90ff12b6cec0f08',
                        '0x586b10e9cd201a30507ec65dd149584cd0eee725',
                        '0x80b80c80cf04a8d4b4882f0af2bfd0dc8f8ab0ca',
                        '0xda44a1ed127691decb80d8a6072e8b7957fa6ab6',
                        '0xa2352ad7a63b35e9429b9e779c6a13bd16774e63')),
     ICECREAMSWAP_TOP_SWAPPERS AS
  (SELECT WALLET,
          SUM(AMOUNT_OUT_USD) AS TOTAL_SWAP_VOLUME,
          COUNT(TX_HASH) AS NUMBER_OF_SWAPS,
          TOTAL_SWAP_VOLUME / NUMBER_OF_SWAPS AS AVG_SWAP_VOLUME
   FROM ICECREAMSWAP_SWAPS
   GROUP BY 1
   ORDER BY 2 DESC
   LIMIT 10)
SELECT WALLET AS "Address",
       CASE
           WHEN TOTAL_SWAP_VOLUME < 1000 THEN CONCAT('$', ROUND(TOTAL_SWAP_VOLUME, 2)::STRING)
           WHEN TOTAL_SWAP_VOLUME >= 1000
                AND TOTAL_SWAP_VOLUME < 1000000 THEN CONCAT('$', ROUND(TOTAL_SWAP_VOLUME * POW(10, -3), 2)::STRING, 'K')
           WHEN TOTAL_SWAP_VOLUME >= 1000000 THEN CONCAT('$', ROUND(TOTAL_SWAP_VOLUME * POW(10, -6), 2)::STRING, 'M')
       END AS "Total Swap Volume",
       CASE
           WHEN NUMBER_OF_SWAPS < 1000 THEN CONCAT('', ROUND(NUMBER_OF_SWAPS, 2)::STRING)
           WHEN NUMBER_OF_SWAPS >= 1000
                AND NUMBER_OF_SWAPS < 1000000 THEN CONCAT('', ROUND(NUMBER_OF_SWAPS * POW(10, -3), 2)::STRING, 'K')
           WHEN NUMBER_OF_SWAPS >= 1000000 THEN CONCAT('', ROUND(NUMBER_OF_SWAPS * POW(10, -6), 2)::STRING, 'M')
       END AS "Number of Swpas",
       CASE
           WHEN AVG_SWAP_VOLUME < 1000 THEN CONCAT('$', ROUND(AVG_SWAP_VOLUME, 2)::STRING)
           WHEN AVG_SWAP_VOLUME >= 1000
                AND AVG_SWAP_VOLUME < 1000000 THEN CONCAT('$', ROUND(AVG_SWAP_VOLUME * POW(10, -3), 2)::STRING, 'K')
           WHEN AVG_SWAP_VOLUME >= 1000000 THEN CONCAT('$', ROUND(AVG_SWAP_VOLUME * POW(10, -6), 2)::STRING, 'M')
       END AS "Avg. Swap Size"
FROM ICECREAMSWAP_TOP_SWAPPERS
