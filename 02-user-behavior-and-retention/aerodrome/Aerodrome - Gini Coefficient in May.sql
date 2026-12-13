WITH AVERAGE_GINI_COEFFICIENT AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/b5a566dc-dd8a-4a59-9d21-d42901232b49/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     AVERAGE_GINI_COEFFICIENT_FIXED AS
  (SELECT TO_DATE(VALUE:"Date") AS "Date",
          (VALUE:"Gini Coefficient")::FLOAT AS "Gini Coefficient"
   FROM AVERAGE_GINI_COEFFICIENT),
     AVERAGE_MAY_GINI_COEFFICIENT AS
  (SELECT *
   FROM AVERAGE_GINI_COEFFICIENT_FIXED QUALIFY ROW_NUMBER() OVER (
                                                                  ORDER BY "Date" DESC) = 1),
     AVERAGE_APRIL_GINI_COEFFICIENT AS
  (SELECT *
   FROM AVERAGE_GINI_COEFFICIENT_FIXED QUALIFY ROW_NUMBER() OVER (
                                                                  ORDER BY "Date" DESC) = 2),
     FINAL_RESULTS_LAST_MONTH AS
  (SELECT MAY."Gini Coefficient",
          ((MAY."Gini Coefficient" - APRIL."Gini Coefficient") / APRIL."Gini Coefficient") * 100 AS "Change %"
   FROM AVERAGE_MAY_GINI_COEFFICIENT MAY
   FULL OUTER JOIN AVERAGE_APRIL_GINI_COEFFICIENT APRIL),
     FINAL_RESULTS_LAST_MONTH_FIXED AS
  (SELECT CASE
              WHEN "Gini Coefficient" < 1000 THEN CONCAT('', ROUND("Gini Coefficient", 2)::STRING)
              WHEN "Gini Coefficient" >= 1000
                   AND "Gini Coefficient" < 1000000 THEN CONCAT('', ROUND("Gini Coefficient" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Gini Coefficient" >= 1000000 THEN CONCAT('', ROUND("Gini Coefficient" * POW(10, -6), 2)::STRING, 'M')
          END AS "Gini Coefficient (May)",
          CASE
              WHEN "Change %" < 0 THEN CONCAT('(MoM Change: ', ROUND("Change %", 2), '%)')
              WHEN "Change %" > 0 THEN CONCAT('(MoM Change: ', ROUND("Change %", 2), '%)')
              ELSE CONCAT('(MoM Change: ', ROUND("Change %", 2), '%)')
          END AS "MoM Change"
   FROM FINAL_RESULTS_LAST_MONTH)
SELECT *
FROM FINAL_RESULTS_LAST_MONTH_FIXED