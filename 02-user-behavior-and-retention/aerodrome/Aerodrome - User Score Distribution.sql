WITH USERS_SCORES AS
  (SELECT *
   FROM $query('dbb4bc95-d091-42b2-8807-b463838351db')),
     MEDIAN_SCORES AS
  (SELECT ROUND(MEDIAN(USER_SCORE), 1) AS MEDIAN_SCORE
   FROM USERS_SCORES),
     BINNED AS
  (SELECT FLOOR(USER_SCORE * 4) / 4 AS "Score Range",
          CASE
              WHEN MEDIAN_SCORE = "Score Range" THEN 'User Count in Median Score '
              ELSE 'User Count '
          END AS "Score Type",
          COUNT(*) AS "User Count"
   FROM USERS_SCORES,
        MEDIAN_SCORES
   GROUP BY 1,
            2)
SELECT "Score Range",
       "Score Type",
       "User Count"
FROM BINNED
ORDER BY 1