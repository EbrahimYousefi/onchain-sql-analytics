WITH AVERAGE_MAU_AND_VOLUME_AND_VOLUME AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/b295e3a4-8e70-4caf-9f68-c5ab6d34bef0/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     AVERAGE_MAU_AND_VOLUME_FIXED AS
  (SELECT TO_DATE(VALUE:"Date") AS "Date",
          (VALUE:"Swap Count Range")::STRING AS "Swap Count Range",
          (VALUE:"Number of Users")::FLOAT AS "Number of Users",
          (VALUE:"Avg. Volume per User")::FLOAT AS "Avg. Volume per User"
   FROM AVERAGE_MAU_AND_VOLUME_AND_VOLUME),
     AVERAGE_MAY_VOLUME AS
  (SELECT *
   FROM AVERAGE_MAU_AND_VOLUME_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Swap Count Range"
                                                                ORDER BY "Date" DESC) = 1),
     AVERAGE_APRIL_VOLUME AS
  (SELECT *
   FROM AVERAGE_MAU_AND_VOLUME_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Swap Count Range"
                                                                ORDER BY "Date" DESC) = 2),
     FINAL_RESULTS_LAST_MONTH AS
  (SELECT MAY."Swap Count Range",
          MAY."Number of Users",
          ((MAY."Number of Users" - APRIL."Number of Users") / APRIL."Number of Users") * 100 AS "Change User %",
          MAY."Avg. Volume per User",
          ((MAY."Avg. Volume per User" - APRIL."Avg. Volume per User") / APRIL."Avg. Volume per User") * 100 AS "Change Volume %"
   FROM AVERAGE_MAY_VOLUME MAY
   FULL OUTER JOIN AVERAGE_APRIL_VOLUME APRIL USING("Swap Count Range")),
     FINAL_RESULTS_LAST_MONTH_FIXED AS
  (SELECT RANK() OVER (
                       ORDER BY "Number of Users" DESC, "Avg. Volume per User") AS RANK,
          "Swap Count Range" AS "Swap Count Segment",
          CASE
              WHEN "Number of Users" < 1000 THEN CONCAT('', ROUND("Number of Users", 2)::STRING)
              WHEN "Number of Users" >= 1000
                   AND "Number of Users" < 1000000 THEN CONCAT('', ROUND("Number of Users" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Number of Users" >= 1000000 THEN CONCAT('', ROUND("Number of Users" * POW(10, -6), 2)::STRING, 'M')
          END AS "Number of Users (May)",
          CASE
              WHEN "Change User %" IS NULL THEN CONCAT('🟢 ', '∞ %')
              WHEN "Change User %" < 0 THEN CONCAT('🔴 ', ROUND("Change User %", 2), '%')
              WHEN "Change User %" > 0 THEN CONCAT('🟢 ', ROUND("Change User %", 2), '%')
              ELSE CONCAT('⚪ ', ROUND("Change User %", 2), '%')
          END AS "MAU MoM Change",
          CASE
              WHEN "Avg. Volume per User" < 1000 THEN CONCAT('$', ROUND("Avg. Volume per User", 2)::STRING)
              WHEN "Avg. Volume per User" >= 1000
                   AND "Avg. Volume per User" < 1000000 THEN CONCAT('$', ROUND("Avg. Volume per User" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Avg. Volume per User" >= 1000000 THEN CONCAT('$', ROUND("Avg. Volume per User" * POW(10, -6), 2)::STRING, 'M')
          END AS "Avg. Volume per User (May)",
          CASE
              WHEN "Change Volume %" IS NULL THEN CONCAT('🟢 ', '∞ %')
              WHEN "Change Volume %" < 0 THEN CONCAT('🔴 ', ROUND("Change Volume %", 2), '%')
              WHEN "Change Volume %" > 0 THEN CONCAT('🟢 ', ROUND("Change Volume %", 2), '%')
              ELSE CONCAT('⚪ ', ROUND("Change Volume %", 2), '%')
          END AS "Volume MoM Change"
   FROM FINAL_RESULTS_LAST_MONTH)
SELECT *
FROM FINAL_RESULTS_LAST_MONTH_FIXED
ORDER BY RANK