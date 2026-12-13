WITH POOLS_DETAILS AS
  (SELECT *
   FROM $query('9a3a6c29-8595-4e4c-a06e-4677f13d1b5a')),
     FINAL_RESULTS_UNKNOWN_POOLS AS
  (SELECT *
   FROM POOLS_DETAILS
   WHERE CATEGORY = 'Unknown'),
     UNKNOWN_POOLS_TOKENS AS (
                                (SELECT DISTINCT TOKEN_0_ADDRESS AS TOKEN_ADDRESS
                                 FROM FINAL_RESULTS_UNKNOWN_POOLS)
                              UNION
                                (SELECT DISTINCT TOKEN_1_ADDRESS AS TOKEN_ADDRESS
                                 FROM FINAL_RESULTS_UNKNOWN_POOLS)),
     FINAL_RESULTS_UNKNOWN_POOLS_TOKENS AS
  (SELECT DISTINCT TOKEN_ADDRESS
   FROM UNKNOWN_POOLS_TOKENS),
     REQUESTS AS
  (SELECT ROW_NUMBER() OVER (
                             ORDER BY TOKEN_ADDRESS) AS REQUESTS_NUMBER,
          TOKEN_ADDRESS
   FROM FINAL_RESULTS_UNKNOWN_POOLS_TOKENS),
     V2_API_REQUESTS_TO_THE_GRAPH AS
  (SELECT LIVEQUERY.LIVE.UDF_API('POST', 'https://the-graph.icecreamswap.com/subgraphs/name/icecreamswap/exchange-v2-core', {'Content-Type': 'application/json'}, { 'query': '{
          tokenDayDatas(
            orderBy: date
            orderDirection: asc
            skip: ' || ((REQUESTS_NUMBER - 1) * 1000) || '
            first: 1000
            where: {priceUSD_gt: "0", priceUSD_lt: "110000", token_: {id_in: ["' ||
                                   (SELECT LISTAGG(TOKEN_ADDRESS, '","')
                                    FROM FINAL_RESULTS_UNKNOWN_POOLS_TOKENS) || '"]}}
          )
          {
            token {
              id
              symbol
            }
            date
            priceUSD
          }
        }' }) AS RESPONSE
   FROM REQUESTS
   WHERE REQUESTS_NUMBER <= 50),
     V2_API_REQUESTS_FROM_THE_GRAPH_RESULT AS
  (SELECT TO_TIMESTAMP(VALUE:date) AS BLOCK_TIMESTAMP,
          (VALUE:token:id)::STRING AS TOKEN_ADDRESS,
          (VALUE:token:symbol)::STRING AS SYMBOL,
          (VALUE:priceUSD)::FLOAT AS PRICE_USD
   FROM V2_API_REQUESTS_TO_THE_GRAPH,
        LATERAL FLATTEN(INPUT => RESPONSE:DATA:DATA:tokenDayDatas)),
     V3_API_REQUESTS_TO_THE_GRAPH AS
  (SELECT LIVEQUERY.LIVE.UDF_API('POST', 'https://the-graph.icecreamswap.com/subgraphs/name/icecreamswap/exchange-v3-core', {'Content-Type': 'application/json'}, { 'query': '{
          tokenDayDatas(
            orderBy: date
            orderDirection: asc
            skip: ' || ((REQUESTS_NUMBER - 1) * 1000) || '
            first: 1000
            where: {priceUSD_gt: "0", priceUSD_lt: "110000", token_: {id_in: ["' ||
                                   (SELECT LISTAGG(TOKEN_ADDRESS, '","')
                                    FROM FINAL_RESULTS_UNKNOWN_POOLS_TOKENS) || '"]}}
          )
          {
            token {
              id
              symbol
            }
            date
            priceUSD
          }
        }' }) AS RESPONSE
   FROM REQUESTS
   WHERE REQUESTS_NUMBER <= 50),
     V3_API_REQUESTS_FROM_THE_GRAPH_RESULT AS
  (SELECT TO_TIMESTAMP(VALUE:date) AS BLOCK_TIMESTAMP,
          (VALUE:token:id)::STRING AS TOKEN_ADDRESS,
          (VALUE:token:symbol)::STRING AS SYMBOL,
          (VALUE:priceUSD)::FLOAT AS PRICE_USD
   FROM V3_API_REQUESTS_TO_THE_GRAPH,
        LATERAL FLATTEN(INPUT => RESPONSE:DATA:DATA:tokenDayDatas)),
     API_REQUESTS_FROM_THE_GRAPH_RESULT AS
  (SELECT *
   FROM V3_API_REQUESTS_FROM_THE_GRAPH_RESULT
   UNION ALL SELECT *
   FROM V2_API_REQUESTS_FROM_THE_GRAPH_RESULT),
     UNKNOWN_POOLS_TOKENS_PRICE_FINAL_RESULT AS
  (SELECT BLOCK_TIMESTAMP::DATE AS DATE,
          TOKEN_ADDRESS,
          SYMBOL AS TOKEN_SYMBOL,
          AVG(PRICE_USD) AS PRICE_USD
   FROM API_REQUESTS_FROM_THE_GRAPH_RESULT
   GROUP BY 1,
            2,
            3),
     NATIVE_CORE_PRICE_REQUESTS_TO_THE_GRAPH AS
  (SELECT LIVEQUERY.LIVE.UDF_API('POST', 'https://the-graph.icecreamswap.com/subgraphs/name/icecreamswap/exchange-v3-core', {'Content-Type': 'application/json'}, { 'query': '{
          tokenDayDatas(
            where: {token_: {id_in: ["0xb0788b601c0d712702bc829b52771199ad8e33ff"]}, priceUSD_gt: "0"}
            orderBy: date
            orderDirection: asc
            first: 1000
            skip: 0
          ) {
              date
              priceUSD
            }
        }' }) AS RESPONSE),
     NATIVE_CORE_PRICE_REQUESTS_TO_THE_GRAPH_RESULT AS
  (SELECT TO_TIMESTAMP(VALUE:date) AS DATE,
          (VALUE:priceUSD)::FLOAT AS PRICE_USD
   FROM NATIVE_CORE_PRICE_REQUESTS_TO_THE_GRAPH,
        LATERAL FLATTEN(INPUT => RESPONSE:DATA:DATA:tokenDayDatas)),
     NATIVE_CORE_PRICE_FROM_FLIPSIDE AS
  (SELECT HOUR::DATE AS DATE,
          AVG(PRICE) AS PRICE_USD
   FROM CORE.PRICE.EZ_PRICES_HOURLY
   WHERE TOKEN_ADDRESS IS NULL
     AND IS_NATIVE = TRUE
     AND SYMBOL = 'CORE'
     AND (DATE BETWEEN '2023-02-01' AND '2024-01-20')
   GROUP BY 1),
     CORE_ASSET_PRICE_FINAL_RESULT_GRAPH_RESULT AS
  (SELECT *
   FROM NATIVE_CORE_PRICE_FROM_FLIPSIDE
   UNION ALL SELECT *
   FROM NATIVE_CORE_PRICE_REQUESTS_TO_THE_GRAPH_RESULT),
     CORE_ASSET_PRICE_FINAL_RESULT AS
  (SELECT DATE, NULL AS TOKEN_ADDRESS,
                'CORE' AS TOKEN_SYMBOL,
                AVG(PRICE_USD) AS PRICE_USD
   FROM CORE_ASSET_PRICE_FINAL_RESULT_GRAPH_RESULT
   GROUP BY 1),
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
   WHERE LOGS.TOPIC_0 = '0xd78ad95fa46c994b6551d0da85fc275fe613ce37657fb8d5e3d130840159d822'
     AND LOGS.TX_SUCCEEDED = TRUE
     AND POOLS.VERSION = 'V2'
     AND LOGS.BLOCK_TIMESTAMP::DATE >= '2023-02-08'),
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
     STABLECOIN_SWAPS_TRANSACTION_DETAILS_0 AS
  (SELECT *,
          CASE
              WHEN TOKEN_IN_ADDRESS IN ('0x81bcea03678d1cef4830942227720d542aa15817',
                                        '0xa4151b2b3e269645181dccf2d426ce75fcbdeca9',
                                        '0x900101d06a7426441ae63e9ab3b9b0f63be145f1') THEN 1
              ELSE AMOUNT_OUT / AMOUNT_IN
          END AS TOKEN_IN_PRICE_USD,
          TOKEN_IN_PRICE_USD * AMOUNT_IN AS AMOUNT_IN_USD,
          CASE
              WHEN TOKEN_OUT_ADDRESS IN ('0x81bcea03678d1cef4830942227720d542aa15817',
                                         '0xa4151b2b3e269645181dccf2d426ce75fcbdeca9',
                                         '0x900101d06a7426441ae63e9ab3b9b0f63be145f1') THEN 1
              ELSE AMOUNT_IN / AMOUNT_OUT
          END AS TOKEN_OUT_PRICE_USD,
          TOKEN_OUT_PRICE_USD * AMOUNT_OUT AS AMOUNT_OUT_USD
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS
   WHERE CATEGORY = 'Stablecoin'),
     STABLECOIN_SWAPS_TRANSACTION_DETAILS AS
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
   FROM STABLECOIN_SWAPS_TRANSACTION_DETAILS_0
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
                                                         JOIN CORE_ASSET_PRICE_FINAL_RESULT ON (DATE = BLOCK_TIMESTAMP::DATE)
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
                                                         JOIN CORE_ASSET_PRICE_FINAL_RESULT ON (DATE = BLOCK_TIMESTAMP::DATE)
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
     UNKNOWN_SWAPS_TRANSACTION_DETAILS AS
  (SELECT PD.*
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS PD
   WHERE CATEGORY = 'Unknown'),
     UNKNOWN_SWAPS_TRANSACTION_DETAILS_WITH_PRICES_0 AS (
                                                           (SELECT SWAPS.*,
                                                                   PRICE_USD AS TOKEN_IN_PRICE_USD,
                                                                   TOKEN_IN_PRICE_USD * AMOUNT_IN AS AMOUNT_IN_USD,
                                                                   (AMOUNT_IN / AMOUNT_OUT) * PRICE_USD AS TOKEN_OUT_PRICE_USD,
                                                                   TOKEN_OUT_PRICE_USD * AMOUNT_OUT AS AMOUNT_OUT_USD
                                                            FROM UNKNOWN_SWAPS_TRANSACTION_DETAILS SWAPS
                                                            JOIN UNKNOWN_POOLS_TOKENS_PRICE_FINAL_RESULT ON (TOKEN_IN_ADDRESS = TOKEN_ADDRESS
                                                                                                             AND DATE = BLOCK_TIMESTAMP::DATE))
                                                         UNION
                                                           (SELECT SWAPS.*,
                                                                   (AMOUNT_OUT / AMOUNT_IN) * PRICE_USD AS TOKEN_IN_PRICE_USD,
                                                                   TOKEN_IN_PRICE_USD * AMOUNT_IN AS AMOUNT_IN_USD,
                                                                   PRICE_USD AS TOKEN_OUT_PRICE_USD,
                                                                   TOKEN_OUT_PRICE_USD * AMOUNT_OUT AS AMOUNT_OUT_USD,
                                                            FROM UNKNOWN_SWAPS_TRANSACTION_DETAILS SWAPS
                                                            JOIN UNKNOWN_POOLS_TOKENS_PRICE_FINAL_RESULT ON (TOKEN_OUT_ADDRESS = TOKEN_ADDRESS
                                                                                                             AND DATE = BLOCK_TIMESTAMP::DATE))),
     UNKNOWN_SWAPS_TRANSACTION_DETAILS_WITH_PRICES AS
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
   FROM UNKNOWN_SWAPS_TRANSACTION_DETAILS_WITH_PRICES_0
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
     SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS_WITH_PRICES AS
  (SELECT *
   FROM STABLECOIN_SWAPS_TRANSACTION_DETAILS
   UNION SELECT *
   FROM CORE_SWAPS_TRANSACTION_DETAILS_WITH_PRICES
   UNION SELECT *
   FROM UNKNOWN_SWAPS_TRANSACTION_DETAILS_WITH_PRICES),
     TOKEN_IN_PRICE_USD_FIXED AS
  (SELECT BLOCK_TIMESTAMP::DATE AS DATE,
          TOKEN_IN_ADDRESS AS TOKEN_ADDRESS,
          TOKEN_IN_SYMBOL AS TOKEN_SYMBOL,
          MEDIAN(TOKEN_IN_PRICE_USD) AS PRICE_USD
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS_WITH_PRICES
   WHERE TOKEN_IN_PRICE_USD <= 110000
   GROUP BY 1,
            2,
            3),
     TOKEN_OUT_PRICE_USD_FIXED AS
  (SELECT BLOCK_TIMESTAMP::DATE AS DATE,
          TOKEN_OUT_ADDRESS AS TOKEN_ADDRESS,
          TOKEN_OUT_SYMBOL AS TOKEN_SYMBOL,
          MEDIAN(TOKEN_OUT_PRICE_USD) AS PRICE_USD
   FROM SWAPS_TRANSACTION_DETAILS_FINAL_RESULTS_WITH_PRICES
   WHERE TOKEN_OUT_PRICE_USD <= 110000
   GROUP BY 1,
            2,
            3),
     ALL_ASSETS_PRICE AS
  (SELECT *
   FROM TOKEN_OUT_PRICE_USD_FIXED
   UNION SELECT *
   FROM TOKEN_IN_PRICE_USD_FIXED
   UNION SELECT *
   FROM CORE_ASSET_PRICE_FINAL_RESULT
   UNION SELECT *
   FROM UNKNOWN_POOLS_TOKENS_PRICE_FINAL_RESULT),
     ALL_ASSETS_PRICE_FINAL_RESULTS AS
  (SELECT DATE, TOKEN_ADDRESS,
                TOKEN_SYMBOL,
                MEDIAN(PRICE_USD) AS PRICE_USD
   FROM ALL_ASSETS_PRICE
   GROUP BY 1,
            2,
            3),
     DAYS_GENERATOR AS
  (SELECT '2023-02-01'::DATE + X AS DAYS
   FROM
     (SELECT ROW_NUMBER() OVER (
                                ORDER BY 0) X
      FROM TABLE (GENERATOR(ROWCOUNT => 1000)))
   WHERE DAYS <= CURRENT_DATE),
     DAILY_PRICES_REMOVE_GAP_DAYS AS
  (SELECT DATE, TOKEN_ADDRESS,
                TOKEN_SYMBOL,
                PRICE_USD,
                LAG(PRICE_USD, 1, 0) OVER (PARTITION BY TOKEN_ADDRESS, TOKEN_SYMBOL
                                           ORDER BY DATE) AS PREVIOUS_PRICE,
                LEAD(PRICE_USD, 1, 0) OVER (PARTITION BY TOKEN_ADDRESS, TOKEN_SYMBOL
                                            ORDER BY DATE) AS NEXT_PRICE,
                COALESCE(PRICE_USD, PREVIOUS_PRICE, NEXT_PRICE) AS VALID_PRICE,
                LEAD(DATE, 1, CURRENT_DATE + 1) OVER (PARTITION BY TOKEN_ADDRESS, TOKEN_SYMBOL
                                                      ORDER BY DATE) AS NEXT_DAYS
   FROM ALL_ASSETS_PRICE_FINAL_RESULTS),
     FILLED_DAILY_PRICES AS
  (SELECT GENERATOR.DAYS AS DATE,
          TOKEN_ADDRESS,
          TOKEN_SYMBOL,
          MIN(VALID_PRICE) AS PRICE_USD
   FROM DAILY_PRICES_REMOVE_GAP_DAYS GAP
   INNER JOIN DAYS_GENERATOR GENERATOR ON GAP.DATE <= GENERATOR.DAYS
   AND GENERATOR.DAYS < GAP.NEXT_DAYS
   GROUP BY 1,
            2,
            3)
SELECT DATE, TOKEN_ADDRESS,
             PRICE_USD
FROM FILLED_DAILY_PRICES
WHERE DATE >= '2023-02-01'
