WITH AVERAGE_MONTHLY_VOLUME AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/5018d9ad-15db-44fd-8f44-829cbd0aa745/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     AVERAGE_MONTHLY_VOLUME_FIXED AS
  (SELECT TO_DATE(VALUE:"Date") AS "Date",
          (VALUE:"Volume Segment")::STRING AS "Volume Segment",
          (VALUE:"Avg. Swap per User")::FLOAT AS "Avg. Swap per User"
   FROM AVERAGE_MONTHLY_VOLUME),
     AVERAGE_MAY_VOLUME AS
  (SELECT *
   FROM AVERAGE_MONTHLY_VOLUME_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Volume Segment"
                                                                ORDER BY "Date" DESC) = 1),
     AVERAGE_APRIL_VOLUME AS
  (SELECT *
   FROM AVERAGE_MONTHLY_VOLUME_FIXED QUALIFY ROW_NUMBER() OVER (PARTITION BY "Volume Segment"
                                                                ORDER BY "Date" DESC) = 2),
     FINAL_RESULTS_LAST_MONTH AS
  (SELECT MAY."Volume Segment",
          MAY."Avg. Swap per User",
          ((MAY."Avg. Swap per User" - APRIL."Avg. Swap per User") / APRIL."Avg. Swap per User") * 100 AS "Change %"
   FROM AVERAGE_MAY_VOLUME MAY
   FULL OUTER JOIN AVERAGE_APRIL_VOLUME APRIL USING("Volume Segment")),
     FINAL_RESULTS_LAST_MONTH_FIXED AS
  (SELECT RANK() OVER (
                       ORDER BY "Avg. Swap per User" DESC) AS RANK,
          "Volume Segment",
          CASE
              WHEN "Avg. Swap per User" < 1000 THEN CONCAT('', ROUND("Avg. Swap per User", 2)::STRING)
              WHEN "Avg. Swap per User" >= 1000
                   AND "Avg. Swap per User" < 1000000 THEN CONCAT('', ROUND("Avg. Swap per User" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Avg. Swap per User" >= 1000000 THEN CONCAT('', ROUND("Avg. Swap per User" * POW(10, -6), 2)::STRING, 'M')
          END AS "Avg. Swap per User (May)",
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