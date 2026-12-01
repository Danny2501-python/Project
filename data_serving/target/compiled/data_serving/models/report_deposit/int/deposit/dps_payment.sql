with __dbt__cte__dps_cline as (
select 
	id, 
	crm_id,
	brand_etl, 
	consultants_1, 
	product_id, 
	total,
	total_received,
	create_date, 
	stage, 
	number_used 
from  "new_product"."public"."crm_line" 
---where number_used = 0
) select 
	payment_date,
clineid,
payment,
brand_etl,
ma_phieu,
product_id,
crm_id,
---clineid,
company_id,
id
from  "new_product"."public"."stag_payment_transfer" spt
where payment_date >= '2025-01-01'
----join  (select * from __dbt__cte__dps_cline where number_used = 0) cl
---where number_used = 0