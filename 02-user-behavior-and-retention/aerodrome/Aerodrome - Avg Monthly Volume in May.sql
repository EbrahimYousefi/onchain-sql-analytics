WITH SMALL_AND_MID_USERS AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/b90108e7-b9e8-4917-b44d-5f558eb5af6c/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     POWER_AND_WHALES_USERS AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/1bc14eda-492e-4ec0-9186-8dba7d542b01/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     AVERAGE_MONTHLY_VOLUME AS
  (SELECT *
   FROM SMALL_AND_MID_USERS
   UNION ALL SELECT *
   FROM POWER_AND_WHALES_USERS),
     AVERAGE_MONTHLY_VOLUME_FIXED AS
  (SELECT TO_DATE(VALUE:"Date") AS "Date",
          (VALUE:"Volume Bucket")::STRING AS "Volume Bucket",
          (VALUE:"Avg. Volume per User")::FLOAT AS "Avg. Volume per User"
   FROM AVERAGE_MONTHLY_VOLUME),
     AVERAGE_MAY_VOLUME AS
  (SELECT *
   FROM AVERAGE_MONTHLY_VOLUME_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Volume Bucket"
                                                                ORDER BY "Date" DESC) = 1),
     AVERAGE_APRIL_VOLUME AS
  (SELECT *
   FROM AVERAGE_MONTHLY_VOLUME_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Volume Bucket"
                                                                ORDER BY "Date" DESC) = 2),
     FINAL_RESULTS_LAST_MONTH AS
  (SELECT MAY."Volume Bucket",
          MAY."Avg. Volume per User",
          ((MAY."Avg. Volume per User" - APRIL."Avg. Volume per User") / APRIL."Avg. Volume per User") * 100 AS "Change %"
   FROM AVERAGE_MAY_VOLUME MAY
   FULL OUTER JOIN AVERAGE_APRIL_VOLUME APRIL USING("Volume Bucket")),
     FINAL_RESULTS_LAST_MONTH_FIXED AS
  (SELECT RANK() OVER (
                       ORDER BY "Avg. Volume per User" DESC) AS RANK,
          "Volume Bucket" AS "Volume Segment",
          CASE
              WHEN "Avg. Volume per User" < 1000 THEN CONCAT('$', ROUND("Avg. Volume per User", 2)::STRING)
              WHEN "Avg. Volume per User" >= 1000
                   AND "Avg. Volume per User" < 1000000 THEN CONCAT('$', ROUND("Avg. Volume per User" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Avg. Volume per User" >= 1000000 THEN CONCAT('$', ROUND("Avg. Volume per User" * POW(10, -6), 2)::STRING, 'M')
          END AS "Avg. Volume per User (May)",
          CASE
              WHEN "Change %" IS NULL THEN CONCAT('🟢 ', '∞ %')
              WHEN "Change %" < 0 THEN CONCAT('🔴 ', ROUND("Change %", 2), '%')
              WHEN "Change %" > 0 THEN CONCAT('🟢 ', ROUND("Change %", 2), '%')
              ELSE CONCAT('⚪ ', ROUND("Change %", 2), '%')
          END AS "MoM Change"
   FROM FINAL_RESULTS_LAST_MONTH)
SELECT *
FROM FINAL_RESULTS_LAST_MONTH_FIXED
ORDER BY RANK