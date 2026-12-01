with  __dbt__cte__prs_crm_lead as (
select 
        date(cl.arrival_date + interval '7 hour') arrival_date,
        date( cl.booking_date  + interval '7 hour') booking_date,
		date( cl.day_expire  + interval '7 hour') expire_date,
        cl.brand_id thuonghieu,
        cl.company_id lead_company,
        cl.id crm_id,
        cl.create_by_department,
        cl.customer_come,
        cl.name booking,
        cl.code_customer,
        cl.amount_paid,
        cl.type_crm_id,
        cl.type_data_partner,
        cl.contact_name,
        cl.source_id,
        cl.reason_out_sold,
        cl.reason_cancel_booking, 
        cl.stage_id
from  "new_product"."public"."crm_lead" cl
where brand_etl =3 and active is true
),  __dbt__cte__prs_cline as (
select 
        cl.id clineid,
        cl.product_id,
        cl.stage,
        cl.reason_line_cancel,
        cl.cancel_user,
        cl.crm_id
from "new_product"."public"."crm_line" cl
where brand_etl=3
union all
select 
        cl.id clineid,
        cl.product_id,
        cl.stage_line_product,
        '' reason_line_cancel,
        null cancel_user,
        cl.booking_id
from "new_product"."public"."crm_line_product" cl
where brand_etl=3
),  __dbt__cte__prs_convert_case_when as (
select 	*
from "new_product"."public"."dm_convert_case_when" dccw 
where  table_name = 'crm_lead' and brand_etl = 3
),  __dbt__cte__prs_source as (
select 
        ss.old_id,
		ss."source" ,
		ss.category_source ,
		ss.channel ,
		ss.category_channel,
		ss.newcat_source ,
		ss2.org_source ,
		ss2.category_source category_source_ss
from "new_product"."public"."stag_sources" ss 
left join "new_product"."public"."stag_sources"  ss2 on ss.id_pr = ss2.old_id
),  __dbt__cte__prs_payment as (
select 
        payment_date,
        id id_phieu,
        ma_phieu,
        payment_method,
        quantity,
        payment,
        payment_type,
        company_id,
        crm_id,
        clineid,
        product_id
from "new_product"."public"."stag_payment_transfer"
where brand_etl =3
),  __dbt__cte__stg_prs_combine as (
select 
        cl.arrival_date,
        cl.booking_date,
        cl.expire_date,
        spt.payment_date,
        cl.thuonghieu,
        cl.lead_company,
        mrc.name company,
        cl.crm_id,
        cl.create_by_department,
        cl.customer_come,
        cl.booking,
        dc.result reason_out_sold,
        dc1.result reason_cancel_booking,
        cl.amount_paid,
        cl.type_crm_id,
        cl.type_data_partner,
        cl.code_customer,
        cl.contact_name,
        cs.name crm_stage,
        cl2.clineid,
        cl.source_id,
        ss.source,
        ss.category_source_ss category_source,
        sp.default_code,
        ad.nhom_dv_trongtam dd_trong_tam,
        sp.product_category,
        cl2.product_id,
        sp.product,
        cl2.stage,
        cl2.reason_line_cancel,
        cl2.cancel_user,
        cic.id cic,
        se.employee,
        se.job,
        	case 
				when cic.role = 'recept' then 1
				when cic.role = 'doctor' then 2
				when  cic.role = 'support' then 3
			end as "role",
        cic.user_id,
        spt.id_phieu,
        spt.ma_phieu,
        spt.payment_method,
        spt.quantity,
        spt.payment,
        spt.payment_type,
        spt.company_id,
        se1.company_id "cty_cancel",
        se.company_id "cty_tv",
        ss.org_source 
from __dbt__cte__prs_crm_lead cl
left join __dbt__cte__prs_cline cl2 on cl.crm_id = cl2.crm_id
left join (select  * from  __dbt__cte__prs_convert_case_when 
where  column_name = 'reason_out_sold') dc 
on dc.value_case_when = cl.reason_out_sold 
left join (select  * from  __dbt__cte__prs_convert_case_when
where  column_name = 'reason_cancel_booking') dc1
on dc1.value_case_when = cl.reason_cancel_booking 
left join __dbt__cte__prs_source ss on ss.old_id = cl.source_id
left join  (select * from "new_product"."public"."view_stag_products" where brand_etl=3) sp 
on sp.product_id= cl2.product_id
left join __dbt__cte__prs_payment spt on spt.crm_id = cl.crm_id
 and spt.clineid = cl2.clineid and spt.product_id = cl2.product_id
left join (select * 
from  "new_product"."public"."crm_information_consultant" 
where brand_etl =3) cic 
on cic.crm_line_id = cl2.clineid
left join (select * from "new_product"."public"."view_stag_employees_user" where brand_etl =3) se 
on se.user_id = cic.user_id
left join (select * from "new_product"."public"."view_stag_employees_user" where brand_etl =3) se1
on se.user_id = cl2.cancel_user
left join (select * from "new_product"."public"."crm_stage" where brand_etl =3) cs on cs.id = cl.stage_id
left join (select * from "new_product"."public"."m_res_company" where brand_etl =3 ) mrc 
on mrc.id = cl.lead_company
left join m_nhom_dv_adnet_paris ad on ad.default_code = sp.default_code
), ds as (
select a.*,
	row_number() over (partition by  booking, clineid, id_phieu, payment_date
	order by role) as no_clineid
from __dbt__cte__stg_prs_combine a
left join  (select  *  from m_res_company where brand_etl = 3) mrc2 
on a.company_id = mrc2.id 
----where mrc2.brand_id = 3 or thuonghieu =3
),
ds1 as (
select *,
case 
	when cancel_user is not null and cty_cancel <>1 and cty_tv is null then cty_cancel 
	---when cty_tv is not null  then cty_tv
	when cty_tv = company_id then company_id 
	when /*( cty_tv is  1 or cty_tv =2 or cty_tv =37 or  cty_tv =10 )*/ 
	cty_tv in (1,2,4,5,6,7,8,10,11,12,27,29,30,34,37,40,50) and  cty_tv <> lead_company then lead_company
	
	when /*( cty_tv is  1 or cty_tv =2 or cty_tv =37 or  cty_tv =10 )*/ 
	cty_tv in (1,2,4,5,6,7,8,10,11,12,27,29,30,34,37,40,50) and  cty_tv = lead_company then company_id
	
	when cty_tv is not null and /*(cty_tv <> 1 or cty_tv <>2 or  cty_tv <>37 or  cty_tv <> 10) */ cty_tv not in  (1,2,4,5,6,7,8,10,11,12,27,29,30,34,37,40,50) then cty_tv
	when cty_tv <> company_id and company_id = lead_company then company_id 
	when cty_tv is null and company_id is not null then company_id 
	when cty_tv is null and (cty_cancel is null or cty_cancel = 100 )and  lead_company is not null and company_id is null then lead_company
	--when cty_tv is not null and lead_company is not null and company_id is null then  lead_company
end  chinhanhphanquyen

from ds
),
 ds2 as (
(select 'hl' as type,
		booking_date dim_date,
		 extract('week' from booking_date) as week,
		ds1.*
from ds1
where booking_date is not null

) union all
 (
select 'dc' as type,
		arrival_date dim_date,
		 extract('week' from arrival_date ) as week,
		ds1.*
from ds1 
where arrival_date is not null
)
union all
(
select 'pm' as type,
		payment_date dim_date,
		 extract('week' from payment_date ) as week,
		ds1.*
from ds1 
where payment_date is not null
))
select ds2.*, /*rb.id thuonghieuphanquyen,*/ mrc.name "chinhanh",
case when cty_cancel is null then 'G'
	when cty_cancel  = 100 then 'K'
	else 'G'
	end

from ds2 
left join (
    select 
      * 
    from 
      "new_product"."public"."m_res_company" mrc 
    where 
      brand_etl = 3
  )  mrc  on ds2.chinhanhphanquyen = mrc.id