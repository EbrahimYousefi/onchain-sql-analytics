WITH TWAD AS
  (SELECT VALUE:"Date" AS "Date",
                TO_VARCHAR(VALUE:"Category") AS "TWAD Category",
                VALUE:"User Count"::INT AS "TWAD User Count"
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/593db773-5c82-4942-ab16-1eb48a7d6f6c/data/latest'):data AS RESULTS) RES,
        TABLE(FLATTEN(INPUT => RES.RESULTS)) TWAD_RESULTS),
     TAD AS
  (SELECT VALUE:"Date" AS "Date",
                TO_VARCHAR(VALUE:"Category") AS "TAD Category",
                VALUE:"User Count"::INT AS "TAD User Count"
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/7ecd666b-ec6c-4aa6-8e6f-e9d83b3c81c2/data/latest'):data AS RESULTS) RES,
        TABLE(FLATTEN(INPUT => RES.RESULTS)) TAD_RESULTS),
     MSS AS
  (SELECT VALUE:"Date" AS "Date",
                TO_VARCHAR(VALUE:"Category") AS "MSS Category",
                VALUE:"User Count"::INT AS "MSS User Count"
   FROM
     (SELECT LIVEQUERY.LIVE.UDF_API ('https://flipsidecrypto.xyz/api/v1/queries/975c4dba-3556-4871-8881-f357703156ad/data/latest'):data AS RESULTS) RES,
        TABLE(FLATTEN(INPUT => RES.RESULTS)) MSS_RESULTS),
     JOIN_DATA AS
  (SELECT TWAD."Date",
          TWAD."TWAD Category",
          TAD."TAD Category",
          TWAD."TWAD User Count",
          TAD."TAD User Count"
   FROM TWAD
   JOIN TAD ON TWAD."Date" = TAD."Date")
SELECT "TWAD Category",
       "TAD Category",
       ROUND(CORR("TWAD User Count", "TAD User Count"), 2) AS "Correlation"
FROM JOIN_DATA
GROUP BY 1,
         2
ORDER BY 3 DESC