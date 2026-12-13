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
     DAILY_USERS_RAW AS
  (SELECT DATE, COUNT(USER) AS USERS
   FROM
     (SELECT DATE_TRUNC('DAY', MIN(BLOCK_TIMESTAMP)) AS DATE,
             WALLET AS USER
      FROM AERODROME_SWAP_FIXED_FINAL_RESULTS
      GROUP BY 2)
   GROUP BY 1),
     DAILY_USERS AS
  (SELECT DATE, SUM(USERS) OVER (
                                 ORDER BY DATE) AS TOTAL_USERS
   FROM DAILY_USERS_RAW),
     MIN_MAX_TOTAL_USERS AS
  (SELECT MIN(TOTAL_USERS) AS MIN_TOTAL_USERS,
          MAX(TOTAL_USERS) AS MAX_TOTAL_USERS
   FROM DAILY_USERS),
     DAILY_VELOCITY AS
  (SELECT DU.DATE,
          DU.TOTAL_USERS,
          DU.TOTAL_USERS - LAG(DU.TOTAL_USERS) OVER (
                                                     ORDER BY DU.DATE) AS DAILY_USER_VELOCITY,
          (DU.TOTAL_USERS - MM.MIN_TOTAL_USERS) / (MM.MAX_TOTAL_USERS - MM.MIN_TOTAL_USERS) AS NORMALIZED_TOTAL_USERS
   FROM DAILY_USERS DU,
        MIN_MAX_TOTAL_USERS MM),
     NORMALIZED_DAILY_STATS AS
  (SELECT DATE, TOTAL_USERS,
                NORMALIZED_TOTAL_USERS,
                DAILY_USER_VELOCITY,
                DAILY_USER_VELOCITY - LAG(DAILY_USER_VELOCITY) OVER (
                                                                     ORDER BY DATE) AS DAILY_USER_ACCELERATION
   FROM DAILY_VELOCITY),
     MONTHLY_AVERAGES AS
  (SELECT EXTRACT(YEAR
                  FROM DATE) AS YEAR,
          EXTRACT(MONTH
                  FROM DATE) AS MONTH,
          AVG(DAILY_USER_VELOCITY) AS AVG_MONTHLY_VELOCITY,
          AVG(DAILY_USER_ACCELERATION) AS AVG_MONTHLY_ACCELERATION
   FROM NORMALIZED_DAILY_STATS
   GROUP BY EXTRACT(YEAR
                    FROM DATE),
            EXTRACT(MONTH
                    FROM DATE)),
     WEEKLY_AVERAGES AS
  (SELECT EXTRACT(YEAR
                  FROM DATE) AS YEAR,
          EXTRACT(WEEK
                  FROM DATE) AS WEEK,
          AVG(DAILY_USER_VELOCITY) AS AVG_WEEKLY_VELOCITY,
          AVG(DAILY_USER_ACCELERATION) AS AVG_WEEKLY_ACCELERATION
   FROM NORMALIZED_DAILY_STATS
   GROUP BY EXTRACT(YEAR
                    FROM DATE),
            EXTRACT(WEEK
                    FROM DATE))
SELECT NDS.DATE AS "Date",
       ROUND(MA.AVG_MONTHLY_VELOCITY, 2) AS "Avg. Monthly Velocity",
       ROUND(MA.AVG_MONTHLY_ACCELERATION, 2) AS "Avg. Monthly Acceleration"
FROM NORMALIZED_DAILY_STATS NDS
LEFT JOIN MONTHLY_AVERAGES MA ON EXTRACT(YEAR
                                         FROM NDS.DATE) = MA.YEAR
AND EXTRACT(MONTH
            FROM NDS.DATE) = MA.MONTH
LEFT JOIN WEEKLY_AVERAGES WA ON EXTRACT(YEAR
                                        FROM NDS.DATE) = WA.YEAR
AND EXTRACT(WEEK
            FROM NDS.DATE) = WA.WEEK
ORDER BY NDS.DATE