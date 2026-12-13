WITH AERODROME_ALL_SWAPS AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          EVENT_INDEX,
          TX_TO,
          SENDER,
          ORIGIN_FROM_ADDRESS AS WALLET,
          CONTRACT_ADDRESS AS POOL_ADDRESS,
          POOL_NAME,
          TOKEN_IN AS TOKEN_IN_ADDRESS,
          SYMBOL_IN AS TOKEN_IN_SYMBOL,
          AMOUNT_IN,
          AMOUNT_IN_USD,
          TOKEN_OUT AS TOKEN_OUT_ADDRESS,
          SYMBOL_OUT AS TOKEN_OUT_SYMBOL,
          AMOUNT_OUT,
          AMOUNT_OUT_USD
   FROM base.defi.ez_dex_swaps SWAPS
   WHERE ORIGIN_TO_ADDRESS = '0x6cb442acf35158d5eda88fe602221b67b400be3e' --> Aerodrome: Universal Router

     AND PLATFORM ILIKE 'aerodrome%'
     AND EVENT_NAME = 'Swap'
     AND (AMOUNT_IN IS NOT NULL
          AND AMOUNT_OUT IS NOT NULL)
     AND NOT EXISTS
       (SELECT 1
        FROM base.core.dim_contracts CONTRACTS
        WHERE CONTRACTS.ADDRESS = SWAPS.ORIGIN_FROM_ADDRESS)
     AND BLOCK_TIMESTAMP::DATE < '2025-06-01'),
     AERODROME_FIRST_SWAP_RECORD AS
  (SELECT *
   FROM AERODROME_ALL_SWAPS QUALIFY ROW_NUMBER() OVER (PARTITION BY TX_HASH
                                                       ORDER BY EVENT_INDEX) = 1),
     AERODROME_LAST_SWAP_RECORD AS
  (SELECT *
   FROM AERODROME_ALL_SWAPS QUALIFY ROW_NUMBER() OVER (PARTITION BY TX_HASH
                                                       ORDER BY EVENT_INDEX DESC) = 1),
     AERODROME_FIRST_AND_LAST_SWAP AS
  (SELECT FIRST_RECORD.BLOCK_TIMESTAMP,
          FIRST_RECORD.TX_HASH,
          FIRST_RECORD.WALLET,
          FIRST_RECORD.TOKEN_IN_ADDRESS AS TOKEN_IN,
          FIRST_RECORD.TOKEN_IN_SYMBOL AS SYMBOL_IN,
          FIRST_RECORD.AMOUNT_IN AS AMOUNT_IN,
          FIRST_RECORD.AMOUNT_IN_USD AS AMOUNT_IN_USD,
          LAST_RECORD.TOKEN_OUT_ADDRESS AS TOKEN_OUT,
          LAST_RECORD.TOKEN_OUT_SYMBOL AS SYMBOL_OUT,
          LAST_RECORD.AMOUNT_OUT AS AMOUNT_OUT,
          LAST_RECORD.AMOUNT_OUT_USD AS AMOUNT_OUT_USD,
          CONCAT(SYMBOL_IN, ' / ', SYMBOL_OUT) AS PAIR
   FROM AERODROME_FIRST_SWAP_RECORD FIRST_RECORD
   JOIN AERODROME_LAST_SWAP_RECORD LAST_RECORD USING(TX_HASH)),
     AERODROME_FIRST_AND_LAST_SWAP_MISSING AS
  (SELECT *
   FROM AERODROME_FIRST_AND_LAST_SWAP
   WHERE AMOUNT_IN_USD IS NULL
     AND AMOUNT_OUT_USD IS NULL),
     AERODROME_SWAP_MISSING_COINS_LIST_WITHOUT_STABLECOINS AS (
                                                                 (SELECT DISTINCT TOKEN_IN AS MISSING_TOKEN_ADDRESS
                                                                  FROM AERODROME_FIRST_AND_LAST_SWAP_MISSING
                                                                  WHERE TOKEN_IN NOT IN ('0x833589fcd6edb6e08f4c7c32d4f71b54bda02913',
                                                                                         '0x35e5db674d8e93a03d814fa0ada70731efe8a4b9',
                                                                                         '0x526728dbc96689597f85ae4cd716d4f7fccbae9d',
                                                                                         '0xfde4c96c8593536e31f229ea8f37b2ada2699bb2',
                                                                                         '0x368181499736d0c0cc614dbb145e2ec1ac86b8c6',
                                                                                         '0xd9aaec86b65d86f6a7b5b1b0c42ffa531710b6ca',
                                                                                         '0xcfa3ef56d303ae4faaba0592388f19d7c3399fb4',
                                                                                         '0x1217bfe6c773eec6cc4a38b5dc45b92292b6e189',
                                                                                         '0x50c5725949a6f0c72e6c4a641f24049a917db0cb',
                                                                                         '0x65a2508c429a6078a7bc2f7df81ab575bd9d9275',
                                                                                         '0xb79dd08ea68a908a97220c76d19a6aa9cbde4376',
                                                                                         '0xa3a34a0d9a08ccddb6ed422ac0a28a06731335aa',
                                                                                         '0x05fc76666676f3afa90504e2ebc820612287a82f'))
                                                               UNION
                                                                 (SELECT DISTINCT TOKEN_OUT AS MISSING_TOKEN_ADDRESS
                                                                  FROM AERODROME_FIRST_AND_LAST_SWAP_MISSING
                                                                  WHERE TOKEN_OUT NOT IN ('0x833589fcd6edb6e08f4c7c32d4f71b54bda02913',
                                                                                          '0x35e5db674d8e93a03d814fa0ada70731efe8a4b9',
                                                                                          '0x526728dbc96689597f85ae4cd716d4f7fccbae9d',
                                                                                          '0xfde4c96c8593536e31f229ea8f37b2ada2699bb2',
                                                                                          '0x368181499736d0c0cc614dbb145e2ec1ac86b8c6',
                                                                                          '0xd9aaec86b65d86f6a7b5b1b0c42ffa531710b6ca',
                                                                                          '0xcfa3ef56d303ae4faaba0592388f19d7c3399fb4',
                                                                                          '0x1217bfe6c773eec6cc4a38b5dc45b92292b6e189',
                                                                                          '0x50c5725949a6f0c72e6c4a641f24049a917db0cb',
                                                                                          '0x65a2508c429a6078a7bc2f7df81ab575bd9d9275',
                                                                                          '0xb79dd08ea68a908a97220c76d19a6aa9cbde4376',
                                                                                          '0xa3a34a0d9a08ccddb6ed422ac0a28a06731335aa',
                                                                                          '0x05fc76666676f3afa90504e2ebc820612287a82f'))),
     MISSING_COINS_PRICE AS
  (SELECT HOUR::DATE AS DAYS,
          TOKEN_ADDRESS,
          AVG(PRICE) AS PRICE_USD
   FROM base.price.ez_prices_hourly PRICES
   WHERE EXISTS
       (SELECT 1
        FROM AERODROME_SWAP_MISSING_COINS_LIST_WITHOUT_STABLECOINS MISSING
        WHERE MISSING.MISSING_TOKEN_ADDRESS = PRICES.TOKEN_ADDRESS)
     AND HOUR::DATE < '2025-06-01'
   GROUP BY 1,
            2),
     AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_WITH_STABLECOIN AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          TOKEN_IN,
          SYMBOL_IN,
          AMOUNT_IN,
          AMOUNT_IN AS AMOUNT_IN_USD,
          TOKEN_OUT,
          SYMBOL_OUT,
          AMOUNT_OUT,
          AMOUNT_IN AS AMOUNT_OUT_USD,
          PAIR
   FROM AERODROME_FIRST_AND_LAST_SWAP_MISSING
   WHERE TOKEN_IN IN ('0x833589fcd6edb6e08f4c7c32d4f71b54bda02913',
                      '0x35e5db674d8e93a03d814fa0ada70731efe8a4b9',
                      '0x526728dbc96689597f85ae4cd716d4f7fccbae9d',
                      '0xfde4c96c8593536e31f229ea8f37b2ada2699bb2',
                      '0x368181499736d0c0cc614dbb145e2ec1ac86b8c6',
                      '0xd9aaec86b65d86f6a7b5b1b0c42ffa531710b6ca',
                      '0xcfa3ef56d303ae4faaba0592388f19d7c3399fb4',
                      '0x1217bfe6c773eec6cc4a38b5dc45b92292b6e189',
                      '0x50c5725949a6f0c72e6c4a641f24049a917db0cb',
                      '0x65a2508c429a6078a7bc2f7df81ab575bd9d9275',
                      '0xb79dd08ea68a908a97220c76d19a6aa9cbde4376')),
     AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_WITH_OTHERS_COIN AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          TOKEN_IN,
          SYMBOL_IN,
          AMOUNT_IN,
          TOKEN_OUT,
          SYMBOL_OUT,
          AMOUNT_OUT,
          PAIR
   FROM AERODROME_FIRST_AND_LAST_SWAP_MISSING SWAPS
   WHERE EXISTS
       (SELECT 1
        FROM AERODROME_SWAP_MISSING_COINS_LIST_WITHOUT_STABLECOINS MISSING
        WHERE MISSING.MISSING_TOKEN_ADDRESS = SWAPS.TOKEN_IN)
     AND NOT EXISTS
       (SELECT 1
        FROM AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_WITH_STABLECOIN STABLECOIN
        WHERE STABLECOIN.TX_HASH = SWAPS.TX_HASH)),
     AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_WITH_OTHERS_COIN_WITH_PRICE AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          TOKEN_IN,
          SYMBOL_IN,
          AMOUNT_IN,
          AMOUNT_IN * PRICE_USD AS AMOUNT_IN_USD,
          TOKEN_OUT,
          SYMBOL_OUT,
          AMOUNT_OUT,
          AMOUNT_IN * PRICE_USD AS AMOUNT_OUT_USD,
          PAIR
   FROM AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_WITH_OTHERS_COIN
   JOIN MISSING_COINS_PRICE ON (BLOCK_TIMESTAMP::DATE = DAYS
                                AND TOKEN_IN = TOKEN_ADDRESS)),
     COLLECT_AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_FIXED AS
  (SELECT *
   FROM AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_WITH_OTHERS_COIN_WITH_PRICE
   UNION ALL SELECT *
   FROM AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_WITH_STABLECOIN),
     AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_WITH_STABLECOIN AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          TOKEN_IN,
          SYMBOL_IN,
          AMOUNT_IN,
          AMOUNT_OUT AS AMOUNT_IN_USD,
          TOKEN_OUT,
          SYMBOL_OUT,
          AMOUNT_OUT,
          AMOUNT_OUT AS AMOUNT_OUT_USD,
          PAIR
   FROM AERODROME_FIRST_AND_LAST_SWAP_MISSING SWAPS
   WHERE TOKEN_OUT IN ('0x833589fcd6edb6e08f4c7c32d4f71b54bda02913',
                       '0x35e5db674d8e93a03d814fa0ada70731efe8a4b9',
                       '0x526728dbc96689597f85ae4cd716d4f7fccbae9d',
                       '0xfde4c96c8593536e31f229ea8f37b2ada2699bb2',
                       '0x368181499736d0c0cc614dbb145e2ec1ac86b8c6',
                       '0xd9aaec86b65d86f6a7b5b1b0c42ffa531710b6ca',
                       '0xcfa3ef56d303ae4faaba0592388f19d7c3399fb4',
                       '0x1217bfe6c773eec6cc4a38b5dc45b92292b6e189',
                       '0x50c5725949a6f0c72e6c4a641f24049a917db0cb',
                       '0x65a2508c429a6078a7bc2f7df81ab575bd9d9275',
                       '0xb79dd08ea68a908a97220c76d19a6aa9cbde4376')
     AND NOT EXISTS
       (SELECT 1
        FROM COLLECT_AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_FIXED COLLECT
        WHERE COLLECT.TX_HASH = SWAPS.TX_HASH)),
     AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_WITH_OTHERS_COIN AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          TOKEN_IN,
          SYMBOL_IN,
          AMOUNT_IN,
          TOKEN_OUT,
          SYMBOL_OUT,
          AMOUNT_OUT,
          PAIR
   FROM AERODROME_FIRST_AND_LAST_SWAP_MISSING SWAPS
   WHERE EXISTS
       (SELECT 1
        FROM AERODROME_SWAP_MISSING_COINS_LIST_WITHOUT_STABLECOINS MISSING
        WHERE MISSING.MISSING_TOKEN_ADDRESS = SWAPS.TOKEN_OUT)
     AND NOT EXISTS
       (SELECT 1
        FROM COLLECT_AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_FIXED COLLECT
        WHERE COLLECT.TX_HASH = SWAPS.TX_HASH)
     AND NOT EXISTS
       (SELECT 1
        FROM AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_WITH_STABLECOIN STABLECOIN
        WHERE STABLECOIN.TX_HASH = SWAPS.TX_HASH)),
     AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_WITH_OTHERS_COIN_WITH_PRICE AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          TOKEN_IN,
          SYMBOL_IN,
          AMOUNT_IN,
          AMOUNT_OUT * PRICE_USD AS AMOUNT_IN_USD,
          TOKEN_OUT,
          SYMBOL_OUT,
          AMOUNT_OUT,
          AMOUNT_OUT * PRICE_USD AS AMOUNT_OUT_USD,
          PAIR
   FROM AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_WITH_OTHERS_COIN
   JOIN MISSING_COINS_PRICE ON (BLOCK_TIMESTAMP::DATE = DAYS
                                AND TOKEN_OUT = TOKEN_ADDRESS)),
     COLLECT_AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_FIXED AS
  (SELECT *
   FROM AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_WITH_OTHERS_COIN_WITH_PRICE
   UNION ALL SELECT *
   FROM AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_WITH_STABLECOIN),
     COLLECT_AERODROME_FIRST_AND_LAST_SWAP_ALL_MISSING_FIXED AS
  (SELECT *
   FROM COLLECT_AERODROME_FIRST_AND_LAST_SWAP_OUT_SIDE_MISSING_FIXED
   UNION ALL SELECT *
   FROM COLLECT_AERODROME_FIRST_AND_LAST_SWAP_IN_SIDE_MISSING_FIXED),
     AERODROME_FIRST_AND_LAST_SWAP_WITHOUT_MISSING AS
  (SELECT BLOCK_TIMESTAMP,
          TX_HASH,
          WALLET,
          TOKEN_IN,
          SYMBOL_IN,
          AMOUNT_IN,
          IFF(AMOUNT_IN_USD IS NULL, AMOUNT_OUT_USD, AMOUNT_IN_USD) AS AMOUNT_IN_USD,
          TOKEN_OUT,
          SYMBOL_OUT,
          AMOUNT_OUT,
          IFF(AMOUNT_OUT_USD IS NULL, AMOUNT_IN_USD, AMOUNT_OUT_USD) AS AMOUNT_OUT_USD,
          PAIR
   FROM AERODROME_FIRST_AND_LAST_SWAP SWAPS
   WHERE NOT EXISTS
       (SELECT 1
        FROM AERODROME_FIRST_AND_LAST_SWAP_MISSING MISSING
        WHERE MISSING.TX_HASH = SWAPS.TX_HASH)
     AND (AMOUNT_IN_USD IS NOT NULL
          OR AMOUNT_OUT_USD IS NOT NULL)),
     AERODROME_SWAP_FIXED_FINAL_RESULTS AS
  (SELECT *
   FROM AERODROME_FIRST_AND_LAST_SWAP_WITHOUT_MISSING
   UNION ALL SELECT *
   FROM COLLECT_AERODROME_FIRST_AND_LAST_SWAP_ALL_MISSING_FIXED),
     HISTORICAL_SNAPSHOTS AS
  (SELECT DATEADD(MONTH, seq4(), DATE '2024-05-31') AS SNAPSHOT_DATE
   FROM TABLE(GENERATOR(ROWCOUNT => 13))), -- CURRENT_SNAPSHOT AS (
--   SELECT CURRENT_DATE AS SNAPSHOT_DATE
-- ),
 ALL_SNAPSHOTS AS
  (SELECT *
   FROM HISTORICAL_SNAPSHOTS -- UNION ALL
 -- SELECT * FROM CURRENT_SNAPSHOT
),
 WINDOWS AS
  (SELECT SNAPSHOT_DATE,
          GREATEST(DATE '2024-05-01', DATEADD(DAY, -59, SNAPSHOT_DATE)) AS WINDOW_START,
          SNAPSHOT_DATE AS WINDOW_END
   FROM ALL_SNAPSHOTS),
 USER_SWAP_COUNT AS
  (SELECT W.SNAPSHOT_DATE,
          F.WALLET,
          COUNT(*) AS TOTAL_SWAPS_IN_WINDOW
   FROM AERODROME_SWAP_FIXED_FINAL_RESULTS F
   JOIN WINDOWS W ON CAST(F.BLOCK_TIMESTAMP AS DATE) BETWEEN W.WINDOW_START AND W.WINDOW_END
   GROUP BY 1,
            2),
 SWAP_ACTIVITY AS
  (SELECT DISTINCT W.SNAPSHOT_DATE,
                   F.WALLET,
                   CAST(F.BLOCK_TIMESTAMP AS DATE) AS ACTIVITY_DATE,
                   DATEDIFF(DAY, CAST(F.BLOCK_TIMESTAMP AS DATE), W.SNAPSHOT_DATE) AS DISTANCE_TO_END
   FROM AERODROME_SWAP_FIXED_FINAL_RESULTS F
   JOIN WINDOWS W ON CAST(F.BLOCK_TIMESTAMP AS DATE) BETWEEN W.WINDOW_START AND W.WINDOW_END),
 USER_MEDIAN_SWAP_SIZE AS
  (SELECT W.SNAPSHOT_DATE,
          F.WALLET,
          ROUND(MEDIAN(F.AMOUNT_IN_USD), 3) AS MEDIAN_SWAP_SIZE,
          ROUND(SUM(F.AMOUNT_IN_USD), 3) AS TOTAL_VOLUME
   FROM AERODROME_SWAP_FIXED_FINAL_RESULTS F
   JOIN WINDOWS W ON CAST(F.BLOCK_TIMESTAMP AS DATE) BETWEEN W.WINDOW_START AND W.WINDOW_END
   GROUP BY 1,
            2),
 USER_AGG AS
  (SELECT SNAPSHOT_DATE,
          WALLET,
          COUNT(DISTINCT ACTIVITY_DATE) AS ACTIVE_DAYS,
          ARRAY_AGG(DISTANCE_TO_END) AS DISTANCES
   FROM SWAP_ACTIVITY
   GROUP BY SNAPSHOT_DATE,
            WALLET),
 VALID_USERS AS
  (SELECT *
   FROM USER_AGG
   WHERE ACTIVE_DAYS >= 2),
 SQRT_DENOMINATOR AS
  (SELECT SUM(SQRT(60 - SEQ4())) AS TOTAL
   FROM TABLE(GENERATOR(ROWCOUNT => 60))),
 USER_SCORES AS
  (SELECT VU.SNAPSHOT_DATE,
          VU.WALLET,
          SUM(SQRT(60 - FLATTENED.VALUE)) AS NUMERATOR,
   FROM VALID_USERS VU,
        TABLE(FLATTEN(INPUT => VU.DISTANCES)) FLATTENED
   GROUP BY VU.SNAPSHOT_DATE,
            VU.WALLET),
 TWAD_SQRT_MODEL AS
  (SELECT US.SNAPSHOT_DATE,
          US.WALLET,
          ROUND(US.NUMERATOR / D.TOTAL, 2) AS TWAD,
          SWAPS.TOTAL_SWAPS_IN_WINDOW,
          AGG.ACTIVE_DAYS,
          MSS.MEDIAN_SWAP_SIZE,
          MSS.TOTAL_VOLUME
   FROM USER_SCORES US
   CROSS JOIN SQRT_DENOMINATOR D
   LEFT JOIN USER_SWAP_COUNT SWAPS ON US.SNAPSHOT_DATE = SWAPS.SNAPSHOT_DATE
   AND US.WALLET = SWAPS.WALLET
   LEFT JOIN USER_AGG AGG ON US.SNAPSHOT_DATE = AGG.SNAPSHOT_DATE
   AND US.WALLET = AGG.WALLET
   LEFT JOIN USER_MEDIAN_SWAP_SIZE MSS ON US.SNAPSHOT_DATE = MSS.SNAPSHOT_DATE
   AND US.WALLET = MSS.WALLET),
 LABELED AS
  (SELECT SNAPSHOT_DATE,
          WALLET,
          TWAD,
          TOTAL_SWAPS_IN_WINDOW,
          ACTIVE_DAYS,
          MEDIAN_SWAP_SIZE,
          TOTAL_VOLUME,
          LEAST(MEDIAN_SWAP_SIZE, 1500) / 1500 AS MSS_SCORE,
          LEAST(TOTAL_SWAPS_IN_WINDOW / ACTIVE_DAYS, 4) / 4 AS TAD_SCORE,
          ROUND((TWAD * 4) + (MSS_SCORE * 3.5) + (TAD_SCORE * 2.5), 3) AS USER_SCORE,
   FROM TWAD_SQRT_MODEL),
 FINAL_RESULTS AS
  (SELECT *,
          CASE
              WHEN USER_SCORE >= 7.0 THEN 'Elite Strategist User'
              WHEN USER_SCORE >= 4.5 THEN 'Core Value Contributor User'
              WHEN USER_SCORE >= 2.5 THEN 'Emerging High-Potential User'
              ELSE 'Low-Depth Participant User'
          END AS USERS_TIER
   FROM LABELED
   WHERE SNAPSHOT_DATE =
       (SELECT MAX(SNAPSHOT_DATE)
        FROM LABELED))
SELECT *
FROM FINAL_RESULTS