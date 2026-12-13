WITH AERODROME_MAU_AND_MOM_RETENTION_RATE AS
  (SELECT *
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/47805200-29a2-4a59-a036-a3b5ba70772f/data/latest'):data AS OUTPUTS) RES,
        TABLE(FLATTEN(INPUT => RES.OUTPUTS)) RETENTION_RATE),
     AERODROME_MOM_RETENTION_RATE AS
  (SELECT TO_DATE(VALUE:"Next Month") AS "Date",
          VALUE:"Retained Users" AS "Retained Users",
                VALUE:"MoM Retention Rate" AS "MoM Retention Rate"
   FROM AERODROME_MAU_AND_MOM_RETENTION_RATE
   WHERE "Date"::DATE < '2025-06-01'),
     AERODROME_MAU_RETENTION_RATE AS
  (SELECT TO_DATE(VALUE:"Month") AS "Date",
          VALUE:"Total Number of Users" AS "Total Number of Users",
                VALUE:"Total Number of Transactions" AS "Total Number of Transactions",
                      VALUE:"Stickiness Ratio" AS "Stickiness Ratio"
   FROM AERODROME_MAU_AND_MOM_RETENTION_RATE),
     AERODROME_MOM_RETENTION_RATE_FOR_FIRST_MONTH AS
  (SELECT COLUMN1 AS "Date",
          COLUMN2 AS "Retained Users",
          COLUMN3 AS "MoM Retention Rate"
   FROM (
         VALUES (TO_DATE('2024-05-01'),
                 0,
                 0))),
     AERODROME_MAU_AND_MOM_RETENTION_RATE_FINAL_RESULTS AS
  (SELECT *
   FROM AERODROME_MOM_RETENTION_RATE
   UNION ALL SELECT *
   FROM AERODROME_MOM_RETENTION_RATE_FOR_FIRST_MONTH)
SELECT "Date",
       "Total Number of Users",
       "Total Number of Transactions",
       COALESCE("Retained Users", 0) AS "Retained Users",
       COALESCE("MoM Retention Rate", 0) AS "MoM Retention Rate",
       "Stickiness Ratio"
FROM AERODROME_MOM_RETENTION_RATE
FULL OUTER JOIN AERODROME_MAU_RETENTION_RATE USING("Date")
ORDER BY "Date"