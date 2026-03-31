-- Replace <database_name> and <table_name> if needed.

-- 1. Total billed amount by region
SELECT region,
       ROUND(SUM(CAST(billed_amount AS DOUBLE)), 2) AS total_billed
FROM claims_data
GROUP BY region
ORDER BY total_billed DESC;

-- 2. Total approved amount by provider type
SELECT provider_type,
       ROUND(SUM(CAST(approved_amount AS DOUBLE)), 2) AS total_approved
FROM claims_data
GROUP BY provider_type
ORDER BY total_approved DESC;

-- 3. Denied claims count by diagnosis group
SELECT diagnosis_group,
       COUNT(*) AS denied_claims
FROM claims_data
WHERE claim_status = 'DENIED'
GROUP BY diagnosis_group
ORDER BY denied_claims DESC;

-- 4. Approval ratio by region
SELECT region,
       ROUND(SUM(CAST(approved_amount AS DOUBLE)) / NULLIF(SUM(CAST(billed_amount AS DOUBLE)), 0), 4) AS approval_ratio
FROM claims_data
GROUP BY region
ORDER BY approval_ratio DESC;

-- 5. Monthly claim volume
SELECT substr(service_date, 1, 7) AS service_month,
       COUNT(*) AS total_claims
FROM claims_data
GROUP BY substr(service_date, 1, 7)
ORDER BY service_month;
