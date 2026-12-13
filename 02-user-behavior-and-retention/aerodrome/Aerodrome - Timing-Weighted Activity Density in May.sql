WITH MONTHLY_TWAD AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/593db773-5c82-4942-ab16-1eb48a7d6f6c/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     MONTHLY_TWAD_FIXED AS
  (SELECT TO_DATE(VALUE:"Date") AS "Date",
          (VALUE:"Category")::STRING AS "Category",
          (VALUE:"User Count")::FLOAT AS "User Count"
   FROM MONTHLY_TWAD),
     MONTHLY_MAY_TWAD AS
  (SELECT *
   FROM MONTHLY_TWAD_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Category"
                                                      ORDER BY "Date" DESC) = 1),
     MONTHLY_APRIL_TWAD AS
  (SELECT *
   FROM MONTHLY_TWAD_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Category"
                                                      ORDER BY "Date" DESC) = 2),
     FINAL_RESULTS_LAST_MONTH AS
  (SELECT MAY."Category",
          MAY."User Count",
          ((MAY."User Count" - APRIL."User Count") / APRIL."User Count") * 100 AS "Change %"
   FROM MONTHLY_MAY_TWAD MAY
   FULL OUTER JOIN MONTHLY_APRIL_TWAD APRIL USING("Category")),
     FINAL_RESULTS_LAST_MONTH_FIXED AS
  (SELECT RANK() OVER (
                       ORDER BY "User Count" DESC) AS RANK,
          "Category",
          CASE
              WHEN "User Count" < 1000 THEN CONCAT('', ROUND("User Count", 2)::STRING)
              WHEN "User Count" >= 1000
                   AND "User Count" < 1000000 THEN CONCAT('', ROUND("User Count" * POW(10, -3), 2)::STRING, 'K')
              WHEN "User Count" >= 1000000 THEN CONCAT('', ROUND("User Count" * POW(10, -6), 2)::STRING, 'M')
          END AS "User Count (May)",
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