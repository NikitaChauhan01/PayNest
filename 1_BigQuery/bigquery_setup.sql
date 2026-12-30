-- PayNest BigQuery setup and validation
-- Project: even-archway-471603-n9
-- Dataset: paynest_cap
-- Location: asia-south1
--
-- This file documents the BigQuery layer only.
-- Data cleaning and transactions_clean are intentionally not included here;
-- those steps belong in the Python stage.
--
-- IMPORTANT:
-- The transactions table already exists in the project. The CREATE TABLE
-- statement below is for reproducibility in a fresh/empty dataset. If the
-- table already exists, do not drop or recreate it just to run this file.

-- 1. Create the partitioned and clustered transactions table
CREATE TABLE IF NOT EXISTS
  `even-archway-471603-n9.paynest_cap.transactions`
PARTITION BY DATE(txn_ts)
CLUSTER BY merchant_id
AS
SELECT *
FROM `even-archway-471603-n9.paynest_cap.transactions_raw`;


-- 2. Verify the table list and row counts
SELECT 'merchants' AS table_name, COUNT(*) AS row_count
FROM `even-archway-471603-n9.paynest_cap.merchants`

UNION ALL

SELECT 'settlements', COUNT(*)
FROM `even-archway-471603-n9.paynest_cap.settlements`

UNION ALL

SELECT 'fee_rates', COUNT(*)
FROM `even-archway-471603-n9.paynest_cap.fee_rates`

UNION ALL

SELECT 'category_targets', COUNT(*)
FROM `even-archway-471603-n9.paynest_cap.category_targets`

UNION ALL

SELECT 'transactions_raw', COUNT(*)
FROM `even-archway-471603-n9.paynest_cap.transactions_raw`

UNION ALL

SELECT 'transactions', COUNT(*)
FROM `even-archway-471603-n9.paynest_cap.transactions`

ORDER BY table_name;


-- 3. Verify the transactions table schema
SELECT
  column_name,
  data_type
FROM
  `even-archway-471603-n9.paynest_cap.INFORMATION_SCHEMA.COLUMNS`
WHERE
  table_name = 'transactions'
ORDER BY
  ordinal_position;


-- 4. Verify transaction date range and row count
SELECT
  MIN(txn_ts) AS earliest_transaction,
  MAX(txn_ts) AS latest_transaction,
  COUNT(*) AS total_rows
FROM
  `even-archway-471603-n9.paynest_cap.transactions`;


-- 5. Inspect transaction partitions
SELECT
  partition_id,
  total_rows,
  total_logical_bytes
FROM
  `even-archway-471603-n9.paynest_cap.INFORMATION_SCHEMA.PARTITIONS`
WHERE
  table_name = 'transactions'
ORDER BY
  partition_id;
