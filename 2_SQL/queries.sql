-- PayNest SQL extracts and analytical queries

-- Dataset: even-archway-471603-n9.paynest_cap

-- Includes transaction and settlement extracts, plus Q1-Q3.

-- Data cleaning is performed in the Python stage.

-- 20_Extract_Transactions

-- Q: Extract 2025 transactions with merchant and fee details

      SELECT  t.txn_id, t.merchant_id, t.txn_ts, t.amount, t.bank, t.mode, 

              t.status,t.fail_reason, m.merchant_name, m.city, m.category,

              m.kyc_status, f.mdr_pct

      FROM

           `even-archway-471603-n9.paynest_cap.transactions` AS t

      LEFT JOIN

           `even-archway-471603-n9.paynest_cap.merchants` AS m

      ON   t.merchant_id = m.merchant_id

      LEFT JOIN

           `even-archway-471603-n9.paynest_cap.fee_rates` AS f

      ON t.mode = f.mode

      WHERE EXTRACT(YEAR FROM t.txn_ts) = 2025;

-- 21_Verify_Transaction_Extract_Count

SELECT   COUNT(*) AS total_extract_rows,

 	     COUNTIF(merchant_name IS NULL) AS missing_merchant_names,

 	     COUNTIF(mdr_pct IS NULL) AS missing_fee_rates

    FROM (

  	   SELECT  t.txn_id, m.merchant_name,f.mdr_pct

 	   FROM

   	 	`even-archway-471603-n9.paynest_cap.transactions` AS t

  	    LEFT JOIN

   		 `even-archway-471603-n9.paynest_cap.merchants` AS m

    	    ON t.merchant_id = m.merchant_id

  	    LEFT JOIN

  		  `even-archway-471603-n9.paynest_cap.fee_rates` AS f

    	    ON t.mode = f.mode

  	    WHERE EXTRACT(YEAR FROM t.txn_ts) = 2025);

-- 22_Extract_Settlements

-- Q: Extract all settlement records	

	SELECT settlement_id, merchant_id, month, settled_amount

	FROM

 	    `even-archway-471603-n9.paynest_cap.settlements`;

-- 23_Verify_Settlement_Extract_Count

SELECT   COUNT(*) AS total_settlement_rows,

  	     COUNTIF(settlement_id IS NULL) AS missing_settlement_ids,

 	     COUNTIF(merchant_id IS NULL) AS missing_merchant_ids,

  	     COUNTIF(settled_amount IS NULL) AS missing_settled_amounts

    FROM

 	 `even-archway-471603-n9.paynest_cap.settlements`;

-- 24_Q1_Failure_Rate_By_Mode

-- Q1: Which payment mode has the highest failure rate?

       WITH dedup AS (

  		SELECT * EXCEPT(rn)

 		FROM (

 		      SELECT *,

   			     ROW_NUMBER() OVER (

        			PARTITION BY txn_id

        			ORDER BY txn_ts) AS rn

    		      FROM

    			  `even-archway-471603-n9.paynest_cap.transactions`)

 		WHERE rn = 1),

       mode_summary AS (

  		      SELECT mode,

      			     COUNT(*) AS attempts,

    			     COUNTIF(UPPER(TRIM(status)) = 'FAILED') AS failed,

    			     SAFE_DIVIDE(

     				 COUNTIF(UPPER(TRIM(status)) = 'FAILED'),

      				 COUNT(*)) AS failure_rate

  		      FROM dedup

 		      GROUP BY mode)

	SELECT  mode, attempts, failed,

         	ROUND(failure_rate * 100, 2) AS failure_percentage,

  		RANK() OVER (ORDER BY failure_rate DESC) AS rnk

	FROM mode_summary

	ORDER BY rnk;

-- 25_Q2_Monthly_Failed_Amount_Change

-- Q2: How does the failed transaction amount change month to month?

       WITH dedup AS (

  		SELECT * EXCEPT(rn)

  		FROM (

    		     SELECT  *,

     			     ROW_NUMBER() OVER (

        				PARTITION BY txn_id

        				ORDER BY txn_ts) AS rn

    		      FROM `even-archway-471603-n9.paynest_cap.transactions` )

  		WHERE rn = 1),m AS (

  		SELECT  FORMAT_TIMESTAMP('%Y-%m', txn_ts) AS month,

    			SUM(amount) AS failed_amount

  		FROM dedup

  		WHERE UPPER(TRIM(status)) = 'FAILED'

  		GROUP BY month)

	SELECT   month,

 		 ROUND(failed_amount, 2) AS failed_amount,

  		ROUND(failed_amount - LAG(failed_amount) 

	OVER (ORDER BY month), 2

  	) AS month_on_month_change

	FROM m

	ORDER BY month;



-- 26_Q3_Merchant_Months_Below_Category
-- Q3: Count merchant-months at least 10 percentage points
-- below their standardised category's average success rate.

WITH dedup AS (
    SELECT * EXCEPT(rn)
    FROM (
        SELECT *,
            ROW_NUMBER() OVER (
                PARTITION BY txn_id
                ORDER BY txn_ts
            ) AS rn
        FROM `even-archway-471603-n9.paynest_cap.transactions`
    )
    WHERE rn = 1
),

mm AS (
    SELECT
        d.merchant_id,
        INITCAP(TRIM(m.category)) AS category,
        FORMAT_TIMESTAMP('%Y-%m', d.txn_ts) AS month,
        SAFE_DIVIDE(
            COUNTIF(UPPER(TRIM(d.status)) = 'SUCCESS'),
            COUNT(*)
        ) AS success_rate
    FROM dedup AS d
    INNER JOIN `even-archway-471603-n9.paynest_cap.merchants` AS m
        ON d.merchant_id = m.merchant_id
    WHERE UPPER(TRIM(m.merchant_name)) != 'TEST MERCHANT'
    GROUP BY
        d.merchant_id,
        category,
        month
),

cat AS (
    SELECT
        category,
        month,
        AVG(success_rate) AS category_avg_success_rate
    FROM mm
    GROUP BY
        category,
        month
)

SELECT
    COUNT(*) AS merchant_months_below_category
FROM mm
INNER JOIN cat
    ON mm.category = cat.category
    AND mm.month = cat.month
WHERE mm.success_rate <= cat.category_avg_success_rate - 0.10;
