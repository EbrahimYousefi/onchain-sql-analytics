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
     MONTHLY_USERS AS
  (SELECT DATE_TRUNC('MONTH', BLOCK_TIMESTAMP) AS MONTH,
          WALLET AS USER
   FROM AERODROME_SWAP_FIXED_FINAL_RESULTS
   GROUP BY 1,
            2),
     RETAINED_USERS AS
  (SELECT CURRENT_MONTH.MONTH AS MONTH,
          NEXT_MONTH.MONTH AS NEXT_MONTH,
          COUNT(DISTINCT CURRENT_MONTH.USER) AS RETAINED_USERS
   FROM MONTHLY_USERS CURRENT_MONTH
   JOIN MONTHLY_USERS NEXT_MONTH ON CURRENT_MONTH.USER = NEXT_MONTH.USER
   AND NEXT_MONTH.MONTH = CURRENT_MONTH.MONTH + INTERVAL '1 MONTH'
   GROUP BY 1,
            2),
     TOTAL_USERS_MONTHLY AS
  (SELECT MONTH,
          COUNT(DISTINCT USER) AS TOTAL_NUMBER_OF_USERS
   FROM MONTHLY_USERS
   GROUP BY 1),
     TOTAL_TRANSACTIONS_MONTHLY AS
  (SELECT DATE_TRUNC('MONTH', BLOCK_TIMESTAMP) AS MONTH,
          COUNT(DISTINCT TX_HASH) AS TOTAL_NUMBER_OF_TRANSACTIONS
   FROM AERODROME_SWAP_FIXED_FINAL_RESULTS
   GROUP BY 1),
     FINAL_RESULTS_RETAINED_USERS AS
  (SELECT USERS.MONTH AS "Month",
          COALESCE(RETENTION.NEXT_MONTH, DATEADD(MONTH, 1, USERS.MONTH)) AS "Next Month",
          USERS.TOTAL_NUMBER_OF_USERS AS "Total Number of Users",
          COALESCE(RETENTION.RETAINED_USERS, 0) AS "Retained Users",
          ROUND(100.0 * COALESCE(RETENTION.RETAINED_USERS, 0) / USERS.TOTAL_NUMBER_OF_USERS, 2) AS "MoM Retention Rate",
          TRANSACTIONS.TOTAL_NUMBER_OF_TRANSACTIONS AS "Total Number of Transactions",
          TRANSACTIONS.TOTAL_NUMBER_OF_TRANSACTIONS / USERS.TOTAL_NUMBER_OF_USERS AS "Rate"
   FROM TOTAL_USERS_MONTHLY USERS
   LEFT JOIN RETAINED_USERS RETENTION ON USERS.MONTH = RETENTION.MONTH
   LEFT JOIN TOTAL_TRANSACTIONS_MONTHLY TRANSACTIONS ON USERS.MONTH = TRANSACTIONS.MONTH
   ORDER BY USERS.MONTH),
     DAILY_ACTIVE_USERS_FOR_STICKINESS AS
  (SELECT DATE_TRUNC('DAY', BLOCK_TIMESTAMP) AS ACTIVITY_DAY,
          WALLET AS USER_ADDRESS
   FROM AERODROME_SWAP_FIXED_FINAL_RESULTS
   GROUP BY 1,
            2),
     MONTHLY_ACTIVE_USERS_FOR_STICKINESS AS
  (SELECT DATE_TRUNC('MONTH', ACTIVITY_DAY) AS ACTIVITY_MONTH,
          COUNT(DISTINCT USER_ADDRESS) AS MAU
   FROM DAILY_ACTIVE_USERS_FOR_STICKINESS
   GROUP BY 1),
     DAILY_ACTIVE_USERS_FOR_STICKINESS_IN_MONTH AS
  (SELECT DATE_TRUNC('MONTH', ACTIVITY_DAY) AS ACTIVITY_MONTH,
          ACTIVITY_DAY,
          COUNT(DISTINCT USER_ADDRESS) AS DAU
   FROM DAILY_ACTIVE_USERS_FOR_STICKINESS
   GROUP BY 1,
            2),
     STICKINESS_CALC AS
  (SELECT DM.ACTIVITY_MONTH,
          AVG(DM.DAU) AS AVERAGE_DAU_FOR_MONTH,
          MAU.MAU,
          (AVG(DM.DAU) * 1.0 / NULLIF(MAU.MAU, 0)) * 100 AS STICKINESS_PERCENTAGE
   FROM DAILY_ACTIVE_USERS_FOR_STICKINESS_IN_MONTH AS DM
   JOIN MONTHLY_ACTIVE_USERS_FOR_STICKINESS AS MAU ON DM.ACTIVITY_MONTH = MAU.ACTIVITY_MONTH
   GROUP BY DM.ACTIVITY_MONTH,
            MAU.MAU
   ORDER BY DM.ACTIVITY_MONTH),
     FINAL_RESULTS_STICKINESS AS
  (SELECT ACTIVITY_MONTH,
          MAU,
          AVERAGE_DAU_FOR_MONTH,
          STICKINESS_PERCENTAGE
   FROM STICKINESS_CALC),
     FINAL_RESULT AS
  (SELECT RETAINED_USERS.*,
          ROUND(STICKINESS.STICKINESS_PERCENTAGE, 2) AS "Stickiness Ratio"
   FROM FINAL_RESULTS_RETAINED_USERS RETAINED_USERS
   JOIN FINAL_RESULTS_STICKINESS STICKINESS ON STICKINESS.ACTIVITY_MONTH = RETAINED_USERS."Month")
SELECT *
FROM FINAL_RESULT