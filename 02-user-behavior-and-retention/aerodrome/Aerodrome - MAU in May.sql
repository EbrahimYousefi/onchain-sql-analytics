WITH AVERAGE_MAU AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/ec1b5ca4-5de0-4086-a75e-2a0998dc9294/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     AVERAGE_MAU_FIXED AS
  (SELECT TO_DATE(VALUE:"Date") AS "Date",
          (VALUE:"Volume Bucket")::STRING AS "Volume Bucket",
          (VALUE:"Number of Users")::FLOAT AS "Number of Users"
   FROM AVERAGE_MAU),
     AVERAGE_MAY_VOLUME AS
  (SELECT *
   FROM AVERAGE_MAU_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Volume Bucket"
                                                     ORDER BY "Date" DESC) = 1),
     AVERAGE_APRIL_VOLUME AS
  (SELECT *
   FROM AVERAGE_MAU_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Volume Bucket"
                                                     ORDER BY "Date" DESC) = 2),
     FINAL_RESULTS_LAST_MONTH AS
  (SELECT MAY."Volume Bucket",
          MAY."Number of Users",
          ((MAY."Number of Users" - APRIL."Number of Users") / APRIL."Number of Users") * 100 AS "Change %"
   FROM AVERAGE_MAY_VOLUME MAY
   FULL OUTER JOIN AVERAGE_APRIL_VOLUME APRIL USING("Volume Bucket")),
     FINAL_RESULTS_LAST_MONTH_FIXED AS
  (SELECT RANK() OVER (
                       ORDER BY "Number of Users" DESC) AS RANK,
          "Volume Bucket" AS "Volume Segment",
          CASE
              WHEN "Number of Users" < 1000 THEN CONCAT('', ROUND("Number of Users", 2)::STRING)
              WHEN "Number of Users" >= 1000
                   AND "Number of Users" < 1000000 THEN CONCAT('', ROUND("Number of Users" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Number of Users" >= 1000000 THEN CONCAT('', ROUND("Number of Users" * POW(10, -6), 2)::STRING, 'M')
          END AS "Number of Users (May)",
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