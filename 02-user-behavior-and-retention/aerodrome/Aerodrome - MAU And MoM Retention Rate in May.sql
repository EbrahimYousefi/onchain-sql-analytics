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
                VALUE:"Total Number of Transactions" AS "Total Number of Transactions"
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
   FROM AERODROME_MOM_RETENTION_RATE_FOR_FIRST_MONTH),
     FINAL_RESULTS AS
  (SELECT "Date",
          "Total Number of Users",
          "Total Number of Transactions",
          COALESCE("Retained Users", 0) AS "Retained Users",
          COALESCE("MoM Retention Rate", 0) AS "MoM Retention Rate"
   FROM AERODROME_MOM_RETENTION_RATE
   FULL OUTER JOIN AERODROME_MAU_RETENTION_RATE USING("Date")
   ORDER BY "Date"),
     MAY_RESULTS AS
  (SELECT *
   FROM FINAL_RESULTS QUALIFY ROW_NUMBER() OVER (
                                                 ORDER BY "Date" DESC) = 1),
     APRIL_RESULTS AS
  (SELECT *
   FROM FINAL_RESULTS QUALIFY ROW_NUMBER() OVER (
                                                 ORDER BY "Date" DESC) = 2),
     FINAL_RESULTS_LAST_MONTH AS
  (SELECT MAY."Total Number of Users",
          ((MAY."Total Number of Users" - APRIL."Total Number of Users") / APRIL."Total Number of Users") * 100 AS "Users Changes",
          MAY."Total Number of Transactions",
          ((MAY."Total Number of Transactions" - APRIL."Total Number of Transactions") / APRIL."Total Number of Transactions") * 100 AS "Transactions Changes",
          MAY."MoM Retention Rate",
          ((MAY."MoM Retention Rate" - APRIL."MoM Retention Rate") / APRIL."MoM Retention Rate") * 100 AS "MoM Retention Rate Changes",
          MAY."Retained Users",
          ((MAY."Retained Users" - APRIL."Retained Users") / APRIL."Retained Users") * 100 AS "Retained Users Changes"
   FROM MAY_RESULTS MAY
   FULL OUTER JOIN APRIL_RESULTS APRIL),
     FINAL_RESULTS_LAST_MONTH_FIXED AS
  (SELECT CASE
              WHEN "Total Number of Users" < 1000 THEN CONCAT('', ROUND("Total Number of Users", 2)::STRING)
              WHEN "Total Number of Users" >= 1000
                   AND "Total Number of Users" < 1000000 THEN CONCAT('', ROUND("Total Number of Users" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Total Number of Users" >= 1000000 THEN CONCAT('', ROUND("Total Number of Users" * POW(10, -6), 2)::STRING, 'M')
          END AS "Total Number of Users Fixed",
          CASE
              WHEN "Users Changes" < 0 THEN CONCAT('(MoM Change: ', ROUND("Users Changes", 2), '%)')
              WHEN "Users Changes" > 0 THEN CONCAT('(MoM Change: ', ROUND("Users Changes", 2), '%)')
              ELSE CONCAT('(MoM Change: ', ROUND("Users Changes", 2), '%)')
          END AS "Users Changes Fixed",
          CASE
              WHEN "Total Number of Transactions" < 1000 THEN CONCAT('', ROUND("Total Number of Transactions", 2)::STRING)
              WHEN "Total Number of Transactions" >= 1000
                   AND "Total Number of Transactions" < 1000000 THEN CONCAT('', ROUND("Total Number of Transactions" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Total Number of Transactions" >= 1000000 THEN CONCAT('', ROUND("Total Number of Transactions" * POW(10, -6), 2)::STRING, 'M')
          END AS "Total Number of Transactions Fixed",
          CASE
              WHEN "Transactions Changes" < 0 THEN CONCAT('(MoM Change: ', ROUND("Transactions Changes", 2), '%)')
              WHEN "Transactions Changes" > 0 THEN CONCAT('(MoM Change: ', ROUND("Transactions Changes", 2), '%)')
              ELSE CONCAT('(MoM Change: ', ROUND("Transactions Changes", 2), '%)')
          END AS "Transactions Changes Fixed",
          CASE
              WHEN "MoM Retention Rate" < 1000 THEN CONCAT('', ROUND("MoM Retention Rate", 2)::STRING)
              WHEN "MoM Retention Rate" >= 1000
                   AND "MoM Retention Rate" < 1000000 THEN CONCAT('', ROUND("MoM Retention Rate" * POW(10, -3), 2)::STRING, 'K')
              WHEN "MoM Retention Rate" >= 1000000 THEN CONCAT('', ROUND("MoM Retention Rate" * POW(10, -6), 2)::STRING, 'M')
          END AS "MoM Retention Rate Fixed",
          CASE
              WHEN "MoM Retention Rate Changes" < 0 THEN CONCAT('(MoM Change: ', ROUND("MoM Retention Rate Changes", 2), '%)')
              WHEN "MoM Retention Rate Changes" > 0 THEN CONCAT('(MoM Change: ', ROUND("MoM Retention Rate Changes", 2), '%)')
              ELSE CONCAT('(MoM Change: ', ROUND("MoM Retention Rate Changes", 2), '%)')
          END AS "MoM Retention Rate Changes Fixed",
          CASE
              WHEN "Retained Users" < 1000 THEN CONCAT('', ROUND("Retained Users", 2)::STRING)
              WHEN "Retained Users" >= 1000
                   AND "Retained Users" < 1000000 THEN CONCAT('', ROUND("Retained Users" * POW(10, -3), 2)::STRING, 'K')
              WHEN "Retained Users" >= 1000000 THEN CONCAT('', ROUND("Retained Users" * POW(10, -6), 2)::STRING, 'M')
          END AS "Retained Users Fixed",
          CASE
              WHEN "Retained Users Changes" < 0 THEN CONCAT('(MoM Change: ', ROUND("Retained Users Changes", 2), '%)')
              WHEN "Retained Users Changes" > 0 THEN CONCAT('(MoM Change: ', ROUND("Retained Users Changes", 2), '%)')
              ELSE CONCAT('(MoM Change: ', ROUND("Retained Users Changes", 2), '%)')
          END AS "Retained Users Changes Fixed"
   FROM FINAL_RESULTS_LAST_MONTH)
SELECT *
FROM FINAL_RESULTS_LAST_MONTH_FIXED