with  __dbt__cte__kso_crm_lead as (
select 
      ecl.id,
      ecl.type_data_partner AS kh_cu_moi,
      ecl.overseas_vietnamese AS vk,
      ecl.contact_name AS ten_khach,
      ecl.code_customer AS ma_kh,
      ecl.phone AS sdt,
      date(ecl.arrival_date + '07:00:00'::interval) AS ngay_den_cua,
      ecl.type_crm_id AS loai_ban_ghi,
      date(ecl.create_date + '07:00:00'::interval) AS ngay_tao,
      date(ecl.arrival_date + '07:00:00'::interval) AS ngay_dc,
      date(ecl.booking_date + '07:00:00'::interval) AS ngay_hl,
      ecl.name AS ma_booking,
      ecl.create_by_department AS phong_ban_nguoi_tao,
      ecl.source_id AS nguon_bk_id,
      ecl.ticket_id,
      ecl.active,
      ecl.company_id,
      ecl.stage_id,
      ecl.state_id, 
      ecl.brand_etl,
      ecl.create_uid,
      ecl.reason_cancel_booking
      ----ecl.type_crm_id
  from "new_product"."public"."crm_lead" ecl
  where brand_etl =1
  and active is true
),  __dbt__cte__kso_company as (
select id,
        name,
        brand_etl
from "new_product"."public"."m_res_company"
where brand_etl =1
),  __dbt__cte__kso_cline as (
select 
        ecl2.id AS line_id,
        ecl2.total_received AS tong_tien,
        ecl2.product_id,
        ecl2.crm_id,
        ecl2.brand_etl
from "new_product"."public"."crm_line" ecl2
where brand_etl =1
union all 
select id as line_id,
        total_received as tong_tien,
        product_id,
        booking_id,
        brand_etl
from "new_product"."public"."crm_line_product"
where brand_etl =1
),  __dbt__cte__kso_product as (
select product ten_dv,
    product_id,
    product_category nhom_dv,
 sp.default_code AS id_dv,
 sp.his_service_type,
            sp.surgery_type,
            brand_etl
from "new_product"."public"."view_stag_products" sp
where brand_etl =1
),  __dbt__cte__kso_spt as (
select
        payment_date as ngay_tt,
        payment AS doanh_so,
        ma_phieu AS vao_so, --lấy mã phiếu nhưng code đang để vao_so
        company_id,
        brand_etl,
        brand_id,
        crm_id,
        clineid,
        product_id
from "new_product"."public"."stag_payment_transfer" 
where payment_date >='2025-08-01' and brand_etl =1
),  __dbt__cte__kso_employees as (
select 
        se.employee as nhan_vien,
        se.work_email,
        se.user_id,
        se.brand_etl
from "new_product"."public"."view_stag_employees_user" se
where brand_etl =1
),  __dbt__cte__kso_crm_stage as (
select id,
        name as trang_thai, 
        brand_etl 
from "new_product"."public"."crm_stage" ecs
where brand_etl =1
),  __dbt__cte__kso_country_state as (
select 
        id,
        brand_etl,
        name tinh
from "new_product"."public"."res_country_state"
where brand_etl =1
),  __dbt__cte__kso_source as (
select  old_id ,
        source nguon_moi,
        ss.category_source AS nhom_nguon_moi

from "new_product"."public"."stag_sources" ss
),  __dbt__cte__stg_kso_map as (
with mapping as (
select
        row_number() over(partition by cl.id order by cl2.line_id) thu_tu,
        cl.kh_cu_moi,
        cl.vk,
        cl.ten_khach,
        cl2.line_id,
        cl.id,
        cl.ma_kh,
        cl.sdt,
        cl.ngay_den_cua,
        cl.loai_ban_ghi,
        cl.ngay_tao,
        cl.ngay_dc,
        cl.ngay_hl,
        spt.ngay_tt,
        case 
        when cl.ngay_dc is not null then cl.ngay_dc
        when cl.ngay_dc is null then cl.ngay_tao
        else null::date 
        end as date_time,
        cl.ma_booking,
        se.nhan_vien,
        se.work_email,
        spt.doanh_so,
        cl2.tong_tien,
        spt.vao_so,
        cs.trang_thai,
        sp.nhom_dv,
        sp.ten_dv,
        cl.phong_ban_nguoi_tao,
        ss.nguon_moi,
        ss.nhom_nguon_moi,
        cl.nguon_bk_id,
        sp.id_dv,
        cl2.product_id,
        case 
        when spt.company_id is null then cl.company_id
        else spt.company_id
        end as chinhanhphanquyen_old,
        case when spt.company_id is null then mrc2.name
        else mrc3.name
        end as chinhanh_old,
        rcs.tinh,
        cl.ticket_id::text,
        sp.his_service_type,
        sp.surgery_type,
        cl.reason_cancel_booking,
        cl.active--,
       --- m."tên" page
from __dbt__cte__kso_crm_lead cl
left join __dbt__cte__kso_company mrc2 on mrc2.id = cl.company_id
left join __dbt__cte__kso_cline cl2 on cl.id =cl2.crm_id
left join __dbt__cte__kso_product sp  on sp.product_id = cl2.product_id
left join __dbt__cte__kso_spt spt on spt.clineid = cl2.line_id and spt.crm_id = cl2.crm_id
and spt.product_id = cl2.product_id and spt.crm_id = cl2.crm_id 
left join __dbt__cte__kso_company mrc3 on mrc3.id = spt.company_id
left join __dbt__cte__kso_employees se on se.user_id = cl.create_uid
left join __dbt__cte__kso_crm_stage cs on cs.id = cl.stage_id
left join __dbt__cte__kso_country_state rcs on rcs.id = cl.state_id
left join __dbt__cte__kso_source ss on ss.old_id = cl.nguon_bk_id
---left join (select * from "new_product"."public"."cs_chat_api" where brand_id=1) cca on text(cca.ticket_id) = text(cl.ticket_id)
---left join "new_product"."public"."m_facebook_page_kangnam" m on m.id = cca.facebook_page_id
where sp.nhom_dv <> 'SAN PHAM' and sp.nhom_dv IS NOT NULL
)
select * ,
case 
					when sh.arrival_company_id is not null 
					and sh.arrival_company_id <> m.chinhanhphanquyen_old 
					then sh.arrival_company
					else m.chinhanh_old
				end chinhanh,
				
				case 
					when sh.arrival_company_id is not null 
					and sh.arrival_company_id <> m.chinhanhphanquyen_old 
					then sh.arrival_company_id
					else m.chinhanhphanquyen_old 
				end chinhanhphanquyen

from mapping m 
left join (
        select * 
        from "new_product"."public"."stag_crm_booking_arrival_company" 
       where brand_etl =1) sh 
on m.id =sh.crm_id
),  __dbt__cte__stg_kso_lead as (
select  'page' as page,
        'ad' ad_id,
        'Lead_total'  as bang,
        stks.ticket_id,
        stks.sdt,
        upper(tts.name) as nhan_vien_tts,
        tts.group_name as nhom_nv,
        tts.group team_id,
        date(stks.ngay_tao) date,
        stks.nguon_moi nguon ,
        stks.chinhanh as chi_nhanh,
        stks.nhom_dv,
        stks.his_service_type,
        stks.work_email,
        stks.ten_khach,
        stks.ma_kh,
        stks.ma_booking,
        stks.surgery_type,
        stks.tinh,
        stks.chinhanhphanquyen chinhanhphanquyen,
        stks.ten_dv,
        stks.vao_so ma_phieu
from (select * from __dbt__cte__stg_kso_map  stks 
where stks.trang_thai  in ('Tiềm năng', 'Tham khảo', 'Đặt lịch') and loai_ban_ghi=1) stks
	left join lateral(
		select sc."name",sc."group_name" ,sc.group, sc.work_email 
		from table_team_sale_trans_field sc 
		where sc.work_email = stks.work_email 
		and date(sc.expiration_date) >= date(stks.ngay_tao) 
		order by expiration_date limit 1) tts on true
),  __dbt__cte__stg_kso_bk as (
select  'page' as page,
        'ad' ad_id,
        'BK' as bang,
        stks.ticket_id,
        stks.sdt,
        upper(tts.name) as nhan_vien_tts,
        tts.group_name as nhom_nv,
        tts.group team_id,
        date(stks.ngay_tao) date,
        stks.nguon_moi nguon ,
        stks.chinhanh as chi_nhanh,
        stks.nhom_dv,
        stks.his_service_type,
        stks.work_email,
        stks.ten_khach,
        stks.ma_kh,
        stks.ma_booking,
        stks.surgery_type,
        stks.tinh,
        stks.chinhanhphanquyen chinhanhphanquyen,
        stks.ten_dv,
        stks.vao_so ma_phieu
from (select * from __dbt__cte__stg_kso_map  stks 
where loai_ban_ghi= 2 
and (reason_cancel_booking not in ('tao_booking_bh') 
 or  reason_cancel_booking is null)
 ) stks
	left join lateral(
		select sc."name",sc."group_name" ,sc.group, sc.work_email 
		from table_team_sale_trans_field sc 
		where sc.work_email = stks.work_email 
		and date(sc.expiration_date) >= date(stks.ngay_tao) 
		order by expiration_date limit 1) tts on true
),  __dbt__cte__stg_kso_hl as (
select  'page' as page,
        'ad' ad_id,
        'HL' as bang,
        stks.ticket_id,
        stks.sdt,
        upper(tts.name) as nhan_vien_tts,
        tts.group_name as nhom_nv,
        tts.group team_id,
        date(stks.ngay_hl) date,
        stks.nguon_moi nguon ,
        stks.chinhanh as chi_nhanh,
        stks.nhom_dv,
        stks.his_service_type,
        stks.work_email,
        stks.ten_khach,
        stks.ma_kh,
        stks.ma_booking,
        stks.surgery_type,
        stks.tinh,
        stks.chinhanhphanquyen chinhanhphanquyen,
        stks.ten_dv,
        stks.vao_so ma_phieu
from (select * from __dbt__cte__stg_kso_map  stks 
where loai_ban_ghi= 2
and (reason_cancel_booking not in ('tao_booking_bh') 
 or  reason_cancel_booking is null)
) stks
	left join lateral(
		select sc."name",sc."group_name" ,sc.group, sc.work_email 
		from table_team_sale_trans_field sc 
		where sc.work_email = stks.work_email 
		and date(sc.expiration_date) >= date(stks.ngay_hl) 
		order by expiration_date limit 1) tts on true
),  __dbt__cte__stg_kso_dc as (
select  'page' as page,
        'ad' ad_id,
        'DC' as bang,
        stks.ticket_id,
        stks.sdt,
        upper(tts.name) as nhan_vien_tts,
        tts.group_name as nhom_nv,
        tts.group team_id,
        date(stks.ngay_den_cua) date,
        stks.nguon_moi nguon ,
        stks.chinhanh as chi_nhanh,
        stks.nhom_dv,
        stks.his_service_type,
        stks.work_email,
        stks.ten_khach,
        stks.ma_kh,
        stks.ma_booking,
        stks.surgery_type,
        stks.tinh,
        stks.chinhanhphanquyen chinhanhphanquyen,
        stks.ten_dv,
        stks.vao_so ma_phieu
from (select * from __dbt__cte__stg_kso_map  stks 
where loai_ban_ghi= 2 
and (reason_cancel_booking not in ('tao_booking_bh') 
 or  reason_cancel_booking is null)
) stks
	left join lateral(
		select sc."name",sc."group_name" ,sc.group, sc.work_email 
		from table_team_sale_trans_field sc 
		where sc.work_email = stks.work_email 
		and date(sc.expiration_date) >= date(stks.ngay_den_cua) 
		order by expiration_date limit 1) tts on true
),  __dbt__cte__stg_kso_tc as (
select 'page' as page,
        'ad' ad_id,
        'TC' as bang,
        stks.ticket_id,
        stks.sdt,
        upper(tts.name) as nhan_vien_tts,
        tts.group_name as nhom_nv,
        tts.group team_id,
        date(stks.ngay_den_cua) date,
        stks.nguon_moi nguon ,
        stks.chinhanh as chi_nhanh,
        stks.nhom_dv,
        stks.his_service_type,
        stks.work_email,
        stks.ten_khach,
        stks.ma_kh,
        stks.ma_booking,
        stks.surgery_type,
        stks.tinh,
        stks.chinhanhphanquyen chinhanhphanquyen,
        stks.ten_dv,
        stks.vao_so ma_phieu
from (select * from __dbt__cte__stg_kso_map  stks 
where loai_ban_ghi= 2 and tong_tien > 0
and (reason_cancel_booking not in ('tao_booking_bh') 
 or  reason_cancel_booking is null)
) stks
	left join lateral(
		select sc."name",sc."group_name" ,sc.group, sc.work_email 
		from table_team_sale_trans_field sc 
		where sc.work_email = stks.work_email 
		and date(sc.expiration_date) >= date(stks.ngay_den_cua) 
		order by expiration_date limit 1) tts on true
),  __dbt__cte__stg_kso_ds as (
select  'page' as page,
        'ad' ad_id,
        'DS' as bang,
        stks.ticket_id,
        stks.doanh_so::text,
        upper(tts.name) as nhan_vien_tts,
        tts.group_name as nhom_nv,
        tts.group team_id,
        date(stks.ngay_tt) date,
        stks.nguon_moi nguon ,
        stks.chinhanh_old as chi_nhanh,
        stks.nhom_dv,
        stks.his_service_type,
        stks.work_email,
        stks.ten_khach,
        stks.ma_kh,
        stks.ma_booking,
        stks.surgery_type,
        stks.tinh,
        stks.chinhanhphanquyen_old chinhanhphanquyen,
        stks.ten_dv,
        stks.vao_so ma_phieu
from (select * from __dbt__cte__stg_kso_map  stks 
where loai_ban_ghi= 2
---and (trang_thai <>'Hủy'
 ---and reason_cancel_booking not in ('tao_booking_bh') )
) stks 
	left join lateral(
		select sc."name",sc."group_name" ,sc.group, sc.work_email 
		from table_team_sale_trans_field sc 
		where sc.work_email = stks.work_email 
		and date(sc.expiration_date) >= date(stks.ngay_tt) 
		order by expiration_date limit 1) tts on true
), a as (
		select * from __dbt__cte__stg_kso_lead
	union all select * from __dbt__cte__stg_kso_bk 
	union all select * from __dbt__cte__stg_kso_hl
	 union all select * from __dbt__cte__stg_kso_dc
		union all select * from __dbt__cte__stg_kso_tc
	 union all 
	 select * from __dbt__cte__stg_kso_ds where ma_phieu is not null
	)
	select * from a--- where nhom_dv <> 'SAN PHAM'