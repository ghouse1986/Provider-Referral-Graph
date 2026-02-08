// Interview-ready analytics queries.

// 1) Top referral hubs by total in/out volume.
MATCH (p:Provider)
OPTIONAL MATCH (:Provider)-[inR:REFERS_TO]->(p)
WITH p, count(inR) AS inbound_referrals
OPTIONAL MATCH (p)-[outR:REFERS_TO]->(:Provider)
RETURN
  p.provider_id AS provider_id,
  p.provider_name AS provider_name,
  p.provider_role AS provider_role,
  p.specialty AS specialty,
  inbound_referrals,
  count(outR) AS outbound_referrals,
  inbound_referrals + count(outR) AS total_referrals
ORDER BY total_referrals DESC
LIMIT 10;

// 2) Leakage by source department.
MATCH (fromP:Provider)-[r:REFERS_TO]->(toP:Provider)
WHERE r.is_leakage = true OR toP.network_status = 'OUT_OF_NETWORK'
MATCH (fromP)-[:BELONGS_TO]->(d:Department)
RETURN
  d.department_name AS from_department,
  count(r) AS leakage_referrals
ORDER BY leakage_referrals DESC
LIMIT 10;

// 3) Explicit loop chains from synthetic dataset.
MATCH ()-[r:REFERS_TO]->()
WHERE r.is_loop_edge = true AND r.loop_chain_id IS NOT NULL
RETURN
  r.loop_chain_id AS loop_chain_id,
  count(*) AS edges_in_chain
ORDER BY edges_in_chain DESC, loop_chain_id
LIMIT 20;

// 4) Multi-hop cycles (path-based detection, no loop flags required).
MATCH p = (start:Provider)-[:REFERS_TO*3..6]->(start)
RETURN
  start.provider_id AS start_provider_id,
  start.provider_name AS start_provider_name,
  length(p) AS hop_count
LIMIT 25;

// 5) PCP leakage paths up to 3 hops.
MATCH p = (pcp:Provider {provider_role: 'PCP'})-[:REFERS_TO*1..3]->(target:Provider)
WHERE target.network_status = 'OUT_OF_NETWORK'
RETURN
  pcp.provider_id AS pcp_provider_id,
  target.provider_id AS out_network_provider_id,
  target.specialty AS out_network_specialty,
  length(p) AS hops
ORDER BY hops ASC
LIMIT 25;
