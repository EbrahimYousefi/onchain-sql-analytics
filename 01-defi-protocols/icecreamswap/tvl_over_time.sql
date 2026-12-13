WITH V3_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH AS
  (SELECT LIVEQUERY.LIVE.UDF_API('POST', 'https://the-graph.icecreamswap.com/subgraphs/name/icecreamswap/exchange-v3-core', {'Content-Type': 'application/json'}, { 'query': '{
            pancakeDayDatas(
              orderBy: date
              orderDirection: asc
              first: 1000
              where: {tvlUSD_gt: "0"}
            ) 
            {
              date
              tvlUSD
            }
        }' }) AS RESPONSE),
     V3_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH_RESULTS AS
  (SELECT TO_TIMESTAMP(VALUE:date)::DATE AS "Date",
          'V3' AS VERSION,
          (VALUE:tvlUSD)::FLOAT AS TVL_USD
   FROM V3_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH,
        LATERAL FLATTEN(INPUT => RESPONSE:DATA:DATA:pancakeDayDatas)),
     V2_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH AS
  (SELECT LIVEQUERY.LIVE.UDF_API('POST', 'https://the-graph.icecreamswap.com/subgraphs/name/icecreamswap/exchange-v2-core', {'Content-Type': 'application/json'}, { 'query': '{
            pancakeDayDatas(
              orderBy: date
              orderDirection: asc
              first: 1000
              where: {totalLiquidityUSD_gt: "0"}
            ) 
            {
              date
              totalLiquidityUSD
            }
        }' }) AS RESPONSE),
     V2_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH_RESULTS AS
  (SELECT TO_TIMESTAMP(VALUE:date)::DATE AS "Date",
          'V2' AS VERSION,
          (VALUE:totalLiquidityUSD)::FLOAT AS TVL_USD
   FROM V2_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH,
        LATERAL FLATTEN(INPUT => RESPONSE:DATA:DATA:pancakeDayDatas)),
     ICECREAMSWAP_TVL_FINAL_RESULTS AS
  (SELECT *
   FROM V2_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH_RESULTS
   UNION ALL SELECT *
   FROM V3_PANCAKE_DAY_DATES_API_REQUESTS_TO_THE_GRAPH_RESULTS)
SELECT *
FROM ICECREAMSWAP_TVL_FINAL_RESULTS
WHERE VERSION = 'V2'
