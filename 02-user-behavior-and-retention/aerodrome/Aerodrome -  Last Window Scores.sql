WITH USERS_SCORES AS
  (SELECT *
   FROM $query('dbb4bc95-d091-42b2-8807-b463838351db')),
     LABELED_FIXED AS
  (SELECT RANK() OVER (
                       ORDER BY USER_SCORE DESC) AS RANK,
          TO_VARCHAR(SNAPSHOT_DATE::DATE) AS "Snapshot Date",
          CONCAT('https://basescan.org/address/', WALLET) AS "Wallet Address",
          WALLET AS "Wallet",
          '│' AS " ",
          CASE
              WHEN TOTAL_VOLUME < 1000 THEN CONCAT('$', ROUND(TOTAL_VOLUME, 3)::STRING)
              WHEN TOTAL_VOLUME >= 1000
                   AND TOTAL_VOLUME < 1000000 THEN CONCAT('$', ROUND(TOTAL_VOLUME * POW(10, -3), 3)::STRING, 'K')
              WHEN TOTAL_VOLUME >= 1000000 THEN CONCAT('$', ROUND(TOTAL_VOLUME * POW(10, -6), 3)::STRING, 'M')
          END AS "Total Volume",
          CASE
              WHEN TOTAL_SWAPS_IN_WINDOW < 1000 THEN CONCAT('', ROUND(TOTAL_SWAPS_IN_WINDOW, 3)::STRING)
              WHEN TOTAL_SWAPS_IN_WINDOW >= 1000
                   AND TOTAL_SWAPS_IN_WINDOW < 1000000 THEN CONCAT('', ROUND(TOTAL_SWAPS_IN_WINDOW * POW(10, -3), 3)::STRING, 'K')
              WHEN TOTAL_SWAPS_IN_WINDOW >= 1000000 THEN CONCAT('', ROUND(TOTAL_SWAPS_IN_WINDOW * POW(10, -6), 3)::STRING, 'M')
          END AS "Total Swap Count",
          CASE
              WHEN MEDIAN_SWAP_SIZE < 1000 THEN CONCAT('$', ROUND(MEDIAN_SWAP_SIZE, 3)::STRING)
              WHEN MEDIAN_SWAP_SIZE >= 1000
                   AND MEDIAN_SWAP_SIZE < 1000000 THEN CONCAT('$', ROUND(MEDIAN_SWAP_SIZE * POW(10, -3), 3)::STRING, 'K')
              WHEN MEDIAN_SWAP_SIZE >= 1000000 THEN CONCAT('$', ROUND(MEDIAN_SWAP_SIZE * POW(10, -6), 3)::STRING, 'M')
          END AS "Median Swap Size",
          ACTIVE_DAYS AS "Active Days",
          '│' AS "   ",
          ROUND(TWAD, 3) AS "TWAD Score",
          ROUND(MSS_SCORE, 3) AS "MSS Score",
          ROUND(TAD_SCORE, 3) AS "TAD Score",
          '│' AS "     ",
          ROUND(USER_SCORE, 3) AS "Behavioral Composite Score",
          USERS_TIER AS "Tier"
   FROM USERS_SCORES)
SELECT *
FROM LABELED_FIXED
ORDER BY RANK