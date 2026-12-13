WITH V2_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS AS
  (SELECT LIVEQUERY.LIVE.UDF_API('POST', 'https://the-graph.icecreamswap.com/subgraphs/name/icecreamswap/exchange-v2-core', {'Content-Type': 'application/json'}, { 'query': '{
          pairs(
            orderBy: trackedReserveETH
            orderDirection: desc
            first: 30
            skip: 0
          ) 
          {
            id
            reserveUSD
            trackedReserveETH
          }
        }' }) AS RESPONSE),
     V2_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS_RESULTS AS
  (SELECT VALUE:id AS POOL_ADDRESS
   FROM V2_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS,
        LATERAL FLATTEN(INPUT => RESPONSE:DATA:DATA:pairs)),
     V2_CURRENT_VALID_POOLS AS
  (SELECT POOL_ADDRESS,
          'V2' AS VERSION
   FROM V2_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS_RESULTS),
     V3_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS AS
  (SELECT LIVEQUERY.LIVE.UDF_API('POST', 'https://the-graph.icecreamswap.com/subgraphs/name/icecreamswap/exchange-v3-core', {'Content-Type': 'application/json'}, { 'query': '{
          pools(
            orderBy: totalValueLockedUSD
            orderDirection: desc
            first: 50
            where: {volumeUSD_gt: "0"}
          ) 
          {
            id
            totalValueLockedUSD
          }
        }' }) AS RESPONSE),
     V3_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS_RESULTS AS
  (SELECT VALUE:id AS POOL_ADDRESS
   FROM V3_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS,
        LATERAL FLATTEN(INPUT => RESPONSE:DATA:DATA:pools)),
     V3_CURRENT_VALID_POOLS AS
  (SELECT POOL_ADDRESS,
          'V3' AS VERSION
   FROM V3_API_REQUESTS_TO_THE_GRAPH_FOR_VALID_POOLS_RESULTS),
     VALID_POOLS AS
  (SELECT *
   FROM V2_CURRENT_VALID_POOLS
   UNION SELECT *
   FROM V3_CURRENT_VALID_POOLS)
SELECT *
FROM VALID_POOLS
WHERE POOL_ADDRESS NOT IN ('0x0c98b37ed00f042dc7cb61be04c21b909a309057',
                           '0x6786ac480b494e4ff77487d176e65c12a8ce928d',
                           '0x9c12d7178d5bc8cb9842e945e9edfd8d6346a65a')
