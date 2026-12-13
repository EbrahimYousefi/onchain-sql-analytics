WITH USERS_SCORES AS
  (SELECT *
   FROM $query('dbb4bc95-d091-42b2-8807-b463838351db')),
     BASE_QUERY AS
  (SELECT WALLET,
          USER_SCORE,
          TOTAL_VOLUME,
          TOTAL_SWAPS_IN_WINDOW,
          CASE
              WHEN USER_SCORE >= 7.0 THEN 'Elite Strategist User'
              WHEN USER_SCORE >= 4.5 THEN 'Core Value Contributor User'
              WHEN USER_SCORE >= 2.5 THEN 'Emerging High-Potential User'
              ELSE 'Low-Depth Participant User'
          END AS USER_TIER
   FROM USERS_SCORES),
     AGG AS
  (SELECT USER_TIER,
          COUNT(*) AS USER_COUNT,
          SUM(TOTAL_VOLUME) AS TOTAL_VOLUME,
          SUM(TOTAL_SWAPS_IN_WINDOW) AS TOTAL_SWAPS
   FROM BASE_QUERY
   GROUP BY USER_TIER),
     FINAL_RESULTS AS
  (SELECT SUM(USER_COUNT) AS TOTAL_USERS,
          SUM(TOTAL_VOLUME) AS ALL_VOLUME,
          SUM(TOTAL_SWAPS) AS ALL_SWAPS
   FROM AGG),
     FINAL_RESULTS_1 AS
  (SELECT a.USER_TIER AS "Tier",
          a.USER_COUNT AS NUMBER_OF_WALLET,
          ROUND(a.USER_COUNT * 100.0 / t.TOTAL_USERS, 2) AS "% of Users",
          a.TOTAL_VOLUME AS TOTAL_VOLUME,
          ROUND(a.TOTAL_VOLUME * 100.0 / t.ALL_VOLUME, 2) AS "% of Total Volume",
          a.TOTAL_SWAPS AS TOTAL_SWAPS,
          ROUND(a.TOTAL_SWAPS * 100.0 / t.ALL_SWAPS, 2) AS "% of Total Swaps"
   FROM AGG a,
        FINAL_RESULTS t
   ORDER BY "% of Users"),
     FINAL_RESULTS_FIXED AS
  (SELECT RANK() OVER (
                       ORDER BY TOTAL_VOLUME DESC) AS RANK,
          "Tier",
          CASE
              WHEN NUMBER_OF_WALLET < 1000 THEN CONCAT('', ROUND(NUMBER_OF_WALLET, 2)::STRING)
              WHEN NUMBER_OF_WALLET >= 1000
                   AND NUMBER_OF_WALLET < 1000000 THEN CONCAT('', ROUND(NUMBER_OF_WALLET * POW(10, -3), 2)::STRING, 'K')
              WHEN NUMBER_OF_WALLET >= 1000000 THEN CONCAT('', ROUND(NUMBER_OF_WALLET * POW(10, -6), 2)::STRING, 'M')
          END AS "User Count",
          "% of Users",
          CASE
              WHEN TOTAL_VOLUME < 1000 THEN CONCAT('$', ROUND(TOTAL_VOLUME, 2)::STRING)
              WHEN TOTAL_VOLUME >= 1000
                   AND TOTAL_VOLUME < 1000000 THEN CONCAT('$', ROUND(TOTAL_VOLUME * POW(10, -3), 2)::STRING, 'K')
              WHEN TOTAL_VOLUME >= 1000000 THEN CONCAT('$', ROUND(TOTAL_VOLUME * POW(10, -6), 2)::STRING, 'M')
          END AS "Total Volume",
          "% of Total Volume",
          CASE
              WHEN TOTAL_SWAPS < 1000 THEN CONCAT('', ROUND(TOTAL_SWAPS, 2)::STRING)
              WHEN TOTAL_SWAPS >= 1000
                   AND TOTAL_SWAPS < 1000000 THEN CONCAT('', ROUND(TOTAL_SWAPS * POW(10, -3), 2)::STRING, 'K')
              WHEN TOTAL_SWAPS >= 1000000 THEN CONCAT('', ROUND(TOTAL_SWAPS * POW(10, -6), 2)::STRING, 'M')
          END AS "Total Swap Count",
          "% of Total Swaps"
   FROM FINAL_RESULTS_1)
SELECT *
FROM FINAL_RESULTS_FIXED
ORDER BY RANK