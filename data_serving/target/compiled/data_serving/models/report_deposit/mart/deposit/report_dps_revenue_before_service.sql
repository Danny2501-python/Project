with  __dbt__cte__dps_smarw as (
select 
       name,
        (date + '7:00:00'::interval) date,
        (service_date_start + '7:00:00'::interval) service_date_start  ,
        state,
        brand_etl,
        booking_id,
        id, 
        sale_order_id
from "new_product"."public"."sh_medical_appointment_register_walkin"
),  __dbt__cte__dps_crm_lead as (
SELECT 
        id,
        arrival_date, 
        contact_name, 
        code_customer, 
        name, 
        phone, 
        type_crm_id ,
        create_by, 
        source_id, 
        brand_etl,
        partner_id
    FROM "new_product"."public"."crm_lead" 
    WHERE type_crm_id <>3
),  __dbt__cte__dps_cline as (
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
),  __dbt__cte__stag_dps_combine_walkin as (
--Merge để lấy thông tin liên quan bảng phiếu khám
select 
        smarw."name" as pk, 
        smarw.date as ngay_kham,
        case when smarw.service_date_start is null then smarw.date
        else smarw.service_date_start
        end as ngay_lam_dv, 
        smarw.booking_id,
        smarw.state as trang_thai,
        cl."name" as bk, 
        smarw.id as walkin_id,
        sp.product as sp,
        sp.product_id ,
        sol.crm_line_id,
        cl2.number_used,
        sp.product_category ,
        cl2.stage , 
        cl2.total as tien_phai_thu,
        cl2.total_received as tien_da_thu,
        cl.code_customer as ma_kh,
        cl2.consultants_1,
        cl.partner_id,
        cl2.brand_etl brand_etl_cl2,
        smarw.brand_etl  brand_etl_smarw,
        cl2.id clineid
from __dbt__cte__dps_smarw smarw
left join __dbt__cte__dps_crm_lead cl on smarw.booking_id = cl.id and smarw.brand_etl=cl.brand_etl
left join "new_product"."public"."sh_walkin_service_rel" swsr  on swsr.walkin_id = smarw.id and smarw.brand_etl = swsr.brand_etl
left join  "new_product"."public"."sh_medical_health_center_service" smhcs on smhcs.id = swsr.service_id and smhcs.brand_etl = swsr.brand_etl
left join  "new_product"."public"."sale_order_line" sol on sol.order_id = smarw.sale_order_id and sol.brand_etl = smarw.brand_etl
left join __dbt__cte__dps_cline cl2 on cl2.id = sol.crm_line_id and cl2.brand_etl = sol.brand_etl 
left join "new_product"."public"."view_stag_products"  sp on sp.product_id = cl2.product_id and sp.brand_etl = cl2.brand_etl
where smarw.state ='Completed'
),  __dbt__cte__dps_tv as (
select user_id,
		brand_etl,
		employee,
		department,
		department_id
from "new_product"."public"."view_stag_employees_user"
),  __dbt__cte__stag_dps_transfer_revenue_service as (
select 
        wk.pk,
        wk.ngay_kham,
        wk.ngay_lam_dv,
        wk.booking_id,
        wk.trang_thai,
        wk.bk,
        wk.walkin_id,
        wk.sp,
        wk.product_id,
        wk.crm_line_id,
        wk.number_used,
        wk.product_category,
        wk.stage,
        wk.tien_phai_thu,
        wk.tien_da_thu,
        wk.ma_kh,
        rp.name ten_kh,
        case
        when wk.consultants_1 is null then cic.user_id
        else wk.consultants_1
        end as tu_van1_id,
        case
        when wk.consultants_1 is null then tv3.employee
        else tv2.employee
        end as tu_van1,
        case
        when tv2.department is null then tv3.department
        else tv2.department
        end as pb_tu_van1,
         case
        when tv2.department_id is null then tv3.department_id
        else tv2.department_id
        end as pb_tu_van1_id,
        wk.brand_etl_smarw brand_etl,
        row_number() over(partition by wk.crm_line_id order by wk.ngay_lam_dv asc) rnk
from __dbt__cte__stag_dps_combine_walkin wk 
left join "new_product"."public"."res_partner" rp on rp.id = wk.partner_id
left join __dbt__cte__dps_tv tv2 on tv2.user_id = wk.consultants_1
and wk.brand_etl_cl2 = tv2.brand_etl
left join  (select * from "new_product"."public"."crm_information_consultant"  cic where "role" = 'recept'  ) cic 
on cic.crm_line_id = wk.clineid and cic.brand_etl = wk.brand_etl_cl2
left join __dbt__cte__dps_tv tv3
 on tv3.user_id = cic.user_id and tv3.brand_etl = cic.brand_etl
),  __dbt__cte__dps_payment as (
select 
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
), d as (
select 
    r.walkin_id,
    r.pk,
    r.ngay_lam_dv,
    r.booking_id,
    r.bk,
    r.crm_line_id,
    r.sp,
    r.product_id,
    r.number_used,
    r.product_category,
    r.stage,
    r.tien_phai_thu,
    r.tien_da_thu,
    r.brand_etl,
    r.rnk,
    spt.payment,
    spt.payment_date as max_tt_trc_dv,
    row_number() over(partition by crm_line_id order by spt.payment_date desc) rk2,
    sum(spt.payment) over(partition by r.crm_line_id) as tien_tra_trc_dv
from __dbt__cte__stag_dps_transfer_revenue_service r
left join __dbt__cte__dps_payment spt on spt.crm_id = r.booking_id and spt.clineid = r.crm_line_id
and spt.brand_etl = r.brand_etl
where r.rnk =1 and date(r.ngay_lam_dv) > spt.payment_date
)
select d.walkin_id as walkin_id_2, 
d.crm_line_id as line_id,
d.max_tt_trc_dv
, d.tien_tra_trc_dv,
d.brand_etl
from d
where rk2 = 1