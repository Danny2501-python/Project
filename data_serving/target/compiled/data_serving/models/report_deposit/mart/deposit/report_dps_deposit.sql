with  __dbt__cte__dps_crm_lead as (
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
),  __dbt__cte__dps_tv as (
select user_id,
		brand_etl,
		employee,
		department,
		department_id
from "new_product"."public"."view_stag_employees_user"
),  __dbt__cte__dps_cic as (
select user_id,
crm_line_id,
brand_etl
from "new_product"."public"."crm_information_consultant" cic
where "role" = 'recept'
),  __dbt__cte__stag_dps_mapping as (
select 
        cl.arrival_date as ngay_dc,
        cl.contact_name as ten_khach,
        cl2.stage, 
        cl.code_customer  as "Mã Khách",
        cl."name" as "Booking",
        cl.phone as dienthoai,
        cl2.id as "Line_id",
        tv1.employee  as "Nhân Viên",
       -- sp.product as "Tên DV",
        cl2.total_received as tien_con,
        sp.product as "Tên DV", ---
        sp.product_category as "Nhóm Dịch Vụ",
        ---cl2.total_received as tien_con, --
        cl2.total/1000 as "Doanh Thu Kì Vọng",
        (cl2.total- cl2.total_received) as cong_no,
        case 
	        when cl2.consultants_1 is null then cic.user_id
	        else cl2.consultants_1
        end  as tu_van1_id,
        case
            when tv2.employee  is null 
            then tv3.employee 
            else tv2.employee 
	    end as tu_van1,
        case when tv2.department  is null then tv3.department else tv2.department end as pb_tu_van1,
        case when tv2.department_id  is null then tv3.department_id else tv2.department_id end as pb_tu_van1_id,
        cl2.create_date as ngay_tao_line,
        cl.id as id_lead,
        sp.default_code ,
        cl.brand_etl brand_etl_cl,
        cl2.brand_etl brand_etl_cl2,
        cl.source_id    
from (select * from __dbt__cte__dps_crm_lead where type_crm_id=2) cl 
left join (select * from __dbt__cte__dps_cline where number_used =0) cl2 on cl2.crm_id = cl.id and cl2.brand_etl = cl.brand_etl
left join __dbt__cte__dps_tv tv1 on tv1.user_id = cl.create_by and tv1.brand_etl = cl.brand_etl
left join __dbt__cte__dps_tv tv2 on tv2.user_id = cl2.consultants_1 and tv2.brand_etl = cl2.brand_etl
left join __dbt__cte__dps_cic cic on cic.crm_line_id  = cl2.id and cic.brand_etl =cl2.brand_etl
left join __dbt__cte__dps_tv tv3 on tv3.user_id = cic.user_id and cic.brand_etl = tv3.brand_etl
left join "new_product"."public"."view_stag_products" sp on sp.product_id = cl2.product_id and sp.brand_etl = cl2.brand_etl
),  __dbt__cte__dps_capd as (
SELECT crm_line_id, 
    account_payment_id, 
    prepayment_amount,
     company_id, 
     brand_etl
    FROM "new_product"."public"."crm_account_payment_detail" 
    WHERE prepayment_amount <> 0
),  __dbt__cte__dps_ap as (
select  id, 
        brand_etl,
        payment_date, 
        payment_type,
        communication, 
        name
    from "new_product"."public"."account_payment" 
    where state = 'posted' and payment_date >= '20250801'
),  __dbt__cte__dps_source as (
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
),  __dbt__cte__stag_dps_combine_payment_and_transfer as (
select 
        s.ngay_dc,
        s.ten_khach,
        s.stage,
        ap.payment_date ngay_thu_tien,
        s."Mã Khách",
        s."Booking",
        s.dienthoai,
        s."Line_id",
        s."Tên DV",
        rb.name "Thương Hiệu",
        rb.id thuonghieuphanquyen,
        rc.id chinhanhphanquyen,
        s."Nhân Viên",
        s."Nhóm Dịch Vụ",
        s.tien_con,
        case when ap.payment_type  = 'inbound' then capd.prepayment_amount 
else -capd.prepayment_amount  end as "Tiền Cọc",
s."Doanh Thu Kì Vọng",
        coalesce (
             case when capd.brand_etl = 1 then ss.category_source end,
            case when capd.brand_etl = 3 then ss.category_source_ss end
        )  as "Kênh Truyền Thông",
        ss.newcat_source as "Nhom_nguon",
        s.cong_no,
        case 
	when capd.brand_etl =1 then ss.source
	when capd.brand_etl =3 then ss.org_source
    end as nguon_book,
        s.tu_van1_id,
        s.tu_van1,
        s.pb_tu_van1,
        s.pb_tu_van1_id,
        s.ngay_tao_line,
        s.id_lead,
        ss.channel as kenh,
        ss.category_channel,
        s.default_code,
        case when ap.payment_type  = 'inbound' then 'Nhận tiền' 
        else 'Hoàn tiền'  
        end as data_type,
        ap.communication as nd_tt,
        ap.id::text as id_tt,
        ap."name" ma_phieu ,
        rc.name "Chi nhánh",
           rc.brand_etl
from __dbt__cte__stag_dps_mapping s
join __dbt__cte__dps_capd capd on capd.crm_line_id  = s."Line_id" and capd.brand_etl = s.brand_etl_cl2
join __dbt__cte__dps_ap ap on ap.id = capd.account_payment_id and ap.brand_etl = capd.brand_etl
join __dbt__cte__dps_source ss  on ss.old_id = s.source_id
join "new_product"."public"."m_res_company" rc on rc.id = capd.company_id and capd.brand_etl = rc.brand_etl
left join "new_product"."public"."res_brand" rb on rb.id = rc.brand_id and rb.brand_etl = rc.brand_etl
where ap.payment_date is not null
union all
select 
        s.ngay_dc,
        s.ten_khach,
        s.stage,
        spt.payment_date ngay_thu_tien,
        s."Mã Khách",
        s."Booking",
        s.dienthoai,
        spt.clineid "Line_id",
        s."Tên DV",
        rb.name "Thương Hiệu",
        rb.id thuonghieuphanquyen,
        mrc.id chinhanhphanquyen,
        s."Nhân Viên",
        s."Nhóm Dịch Vụ",
        s.tien_con,
        spt.payment "Tiền Cọc",
        s."Doanh Thu Kì Vọng",
        coalesce(
        case when spt.brand_etl = 1 then ss.category_source end,
            case when spt.brand_etl = 3 then ss.category_source_ss end
        ) as "Kênh Truyền Thông",
        ss.newcat_source  as "Nhom_nguon",
        s.cong_no,
        case 
        when spt.brand_etl =1 then ss.source
        when spt.brand_etl =3 then ss.org_source
        end as nguon_book,
        s.tu_van1_id,
        s.tu_van1,
       s.pb_tu_van1,
        s.pb_tu_van1_id,
        s.ngay_tao_line,
        s.id_lead,
        ss.channel as kenh,
        ss.category_channel,
        s.default_code ,
        'Điều chuyển' data_type,
        'Điều chuyển dịch vụ' nd_tt,
        spt.id as id_tt,
        spt.ma_phieu ,
        mrc.name "Chi nhánh",
        mrc.brand_etl
from (select * from __dbt__cte__dps_payment where ma_phieu like 'PDC%') spt 
join __dbt__cte__stag_dps_mapping s on spt.clineid = s."Line_id" 
and spt.crm_id = s.id_lead and spt.brand_etl = s.brand_etl_cl2
join "new_product"."public"."m_res_company" mrc on mrc.id = spt.company_id and spt.brand_etl = mrc.brand_etl
join "new_product"."public"."res_brand" rb on rb.id = mrc.brand_id and rb.brand_etl = mrc.brand_etl
left join __dbt__cte__dps_source ss  on ss.old_id = s.source_id
), data_final as (
select  a.ngay_dc,
a.ten_khach,
a.stage,
a.ngay_thu_tien,
a."Mã Khách",
a."Booking",
a.dienthoai,
a."Line_id" line_id,
a."Tên DV",
a."Thương Hiệu",
a.thuonghieuphanquyen,
a.chinhanhphanquyen,
a."Nhân Viên",
a."Nhóm Dịch Vụ",
a.tien_con,
a."Tiền Cọc",
a."Doanh Thu Kì Vọng",
a."Kênh Truyền Thông",
a."Nhom_nguon",
a.cong_no,
a.nguon_book,
a.tu_van1_id,
a.tu_van1,
a.pb_tu_van1,
a.pb_tu_van1_id,
a.ngay_tao_line,
a.id_lead,
a.kenh,
a.category_channel,
a.default_code,
a.data_type,
a.nd_tt,
a.id_tt,
a.ma_phieu,
0 as thuonghieuphanquyenfinal, 
'pb_new.pb' as pb_tu_van1_sld, 
a."Chi nhánh" ,
row_number() over(partition by a.id_lead order by a.ngay_thu_tien desc) as rk_tt,
min(a.ngay_thu_tien) over(partition by a."Line_id", a.brand_etl) as min_tt,
dense_rank() over(partition by a."Line_id" order by a.ngay_thu_tien desc) as rk_line_tt,
a.brand_etl
 from __dbt__cte__stag_dps_combine_payment_and_transfer  a
/*left join lateral (select rctf.id, rctf."name" as pb 
from hr_department_trans_field rctf
where date(rctf.expiration_date) > a.ngay_tao_line
and rctf.id = a.pb_tu_van1_id order by rctf.expiration_date limit 1) pb_new
on true*/
)
select * from data_final 

---where min_tt >= '20230101'