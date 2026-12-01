

with __dbt__cte__stg_rvdkk_res_users as (
select * from "new_product"."public"."res_users" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_res_partner as (
select * from "new_product"."public"."res_partner" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_hr_employee as (
select * from "new_product"."public"."hr_employee" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_hr_department as (
select * from "new_product"."public"."hr_department" where brand_etl = 1
),  __dbt__cte__int_rvdkk_tu_van1 as (
-- Tương đương bảng tạm tv1 trong func_data_vong_doi_khach_hang
-- brand_etl = 1 đã được lọc tại tầng stg

select
    ru2.id,
    ru2.partner_id,
    rp3."name"                                                                      as nv,
    case when hd2."name" is null then hd3."name" else hd2."name" end                as pb,
    case when hd2."name" is null then hd3.id     else hd2.id     end                as id_pb
from __dbt__cte__stg_rvdkk_res_users      ru2
left join __dbt__cte__stg_rvdkk_res_partner    rp3 on rp3.id = ru2.partner_id
left join __dbt__cte__stg_rvdkk_hr_employee    he  on he.user_id = ru2.id
left join __dbt__cte__stg_rvdkk_hr_department  hd2 on hd2.id = he.department_id
left join __dbt__cte__stg_rvdkk_hr_employee    he2 on lower(he2.work_email) = lower(ru2.login)
left join __dbt__cte__stg_rvdkk_hr_department  hd3 on hd3.id = he2.department_id
),  __dbt__cte__stg_rvdkk_crm_lead as (
select * from "new_product"."public"."crm_lead" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_crm_category_source as (
select * from "new_product"."public"."crm_category_source" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_stag_sources as (
select * from "new_product"."public"."stag_sources" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_crm_stage as (
select * from "new_product"."public"."crm_stage" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_crm_line as (
select * from "new_product"."public"."crm_line" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_stag_products as (
select * from "new_product"."public"."stag_products"
),  __dbt__cte__stg_rvdkk_crm_type as (
select * from "new_product"."public"."crm_type" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_stag_payment_transfer as (
select * from "new_product"."public"."stag_payment_transfer" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_crm_information_consultant as (
select * from "new_product"."public"."crm_information_consultant" where "role" = 'recept' and brand_etl = 1
),  __dbt__cte__stg_rvdkk_m_res_company as (
select * from "new_product"."public"."m_res_company" where brand_etl = 1
),  __dbt__cte__stg_rvdkk_res_brand as (
select * from "new_product"."public"."res_brand" where brand_etl = 1
),  __dbt__cte__int_rvdkk_data_final as (
-- Tương đương bảng tạm data_final trong func_data_vong_doi_khach_hang
-- brand_etl = 1 đã được lọc tại tầng stg
-- stag_products không có brand_etl filter (đúng như gốc)
-- crm_information_consultant lọc thêm role = 'recept' tại đây (brand_etl đã lọc ở stg)

with tv1 as (
    select * from __dbt__cte__int_rvdkk_tu_van1
)

select
    cl.id                                                                               as id_lead,
    cl.partner_id,
    cl."name"                                                                           as booking,
    cl.contact_name                                                                     as ten_kh,
    cl.code_customer                                                                    as ma_kh,
    cl.phone,
    cl.company_id                                                                       as chinhanh_id_book,
    ccs."name"                                                                          as nhom_nguon,
    us."source"                                                                         as nguon_booking,
    cl.arrival_date + '7hours'::interval                                                as ngay_den_cua,
    cs.name                                                                             as trang_thai_book,
    cl.brand_id                                                                         as brand_id_book,
    cl.type_crm_id,
    ct."name"                                                                           as crm_type,
    cl2.id                                                                              as id_line,
    cl2.product_id,
    cl2.stage                                                                           as trang_thai_dv,
    sp.product,
    sp.product_category,
    sp.his_service_type,
    spt.id                                                                              as id_tt,
    spt.ma_phieu,
    spt.payment                                                                         as doanh_so,
    spt.payment_date                                                                    as ngay_tt,
    spt.company_id                                                                      as chinhanh_tt,
    mrc."name"                                                                          as chi_nhanh,
    mrc.brand_id,
    rb."name"                                                                           as thuong_hieu,
    case when cl2.consultants_1 is null then cic.user_id else cl2.consultants_1 end     as tu_van1_id,
    case when tv2.nv is null then tv3.nv else tv2.nv end                                as tu_van1,
    case when tv2.pb is null then tv3.pb else tv2.pb end                                as pb_tu_van1,
    case when tv2.id_pb is null then tv3.id_pb else tv2.id_pb end                       as pb_tu_van1_id,
    cl2.total_received,
    case when sum(spt.payment) over (partition by cl2.id) > 0
         then 'DV thành công'
    end                                                                                 as dv_tc
from __dbt__cte__stg_rvdkk_crm_lead                   cl
left join __dbt__cte__stg_rvdkk_crm_category_source   ccs on ccs.id = cl.category_source_id
left join __dbt__cte__stg_rvdkk_stag_sources          us  on us.old_id = cl.source_id
left join __dbt__cte__stg_rvdkk_crm_stage             cs  on cs.id = cl.stage_id
left join __dbt__cte__stg_rvdkk_crm_line              cl2 on cl2.crm_id = cl.id
left join __dbt__cte__stg_rvdkk_stag_products         sp  on sp.product_id = cl2.product_id
left join __dbt__cte__stg_rvdkk_crm_type              ct  on ct.id = cl.type_crm_id
left join __dbt__cte__stg_rvdkk_stag_payment_transfer spt on spt.crm_id = cl.id and spt.clineid = cl2.id
left join tv1                                          tv2 on tv2.id = cl2.consultants_1
left join __dbt__cte__stg_rvdkk_crm_information_consultant cic on cic.crm_line_id = cl2.id
left join tv1                                          tv3 on tv3.id = cic.user_id
left join __dbt__cte__stg_rvdkk_m_res_company         mrc on mrc.id = spt.company_id
left join __dbt__cte__stg_rvdkk_res_brand             rb  on rb.id = mrc.brand_id
),  __dbt__cte__int_rvdkk_data1 as (
-- Tương đương bảng tạm data1 trong func_data_vong_doi_khach_hang
-- Lọc: bỏ Lead new và những booking chưa đến cửa

select *
from __dbt__cte__int_rvdkk_data_final
where crm_type not in ('Lead new')
  and ngay_den_cua is not null
),  __dbt__cte__int_rvdkk_data2 as (
-- Tương đương bảng tạm data2 trong func_data_vong_doi_khach_hang
-- Thêm: tong_da_nhan_book, book_tc, ma_kh_new

select
    data1.*,
    sum(data1.doanh_so) over (partition by data1.id_lead)                           as tong_da_nhan_book,
    case when sum(data1.doanh_so) over (partition by data1.id_lead) > 0
         then 'Book thành công'
    end                                                                             as book_tc,
    case when data1.ma_kh is null then data1.phone else data1.ma_kh end             as ma_kh_new
from __dbt__cte__int_rvdkk_data1 data1
),  __dbt__cte__int_rvdkk_data3 as (
-- Tương đương bảng tạm data3 trong func_data_vong_doi_khach_hang
-- nhánh 1: khách Book thành công → tính rnk, ngay_dc_truoc, min_dc
-- nhánh 2: khách chưa Book thành công → giữ null cho 3 cột window

-- nhánh 1
select
    data2.*,
    dense_rank() over (partition by data2.brand_id, data2.ma_kh_new order by data2.ngay_den_cua) as rnk,
    lag(data2.ngay_den_cua)  over (partition by data2.brand_id, data2.ma_kh_new order by data2.ngay_den_cua) as ngay_dc_truoc,
    min(data2.ngay_den_cua)  over (partition by data2.brand_id, data2.ma_kh_new)                  as min_dc
from __dbt__cte__int_rvdkk_data2 data2
where book_tc = 'Book thành công'

union all

-- nhánh 2
select
    data2.*,
    null as rnk,
    null as ngay_dc_truoc,
    null as min_dc
from __dbt__cte__int_rvdkk_data2 data2
where book_tc is null
),  __dbt__cte__int_rvdkk_data3_1111 as (
-- Tương đương bảng tạm data3_1111 trong func_data_vong_doi_khach_hang
-- Lọc DV thành công từ data3, gắn thêm key kh_tv

select
    data3.*,
    concat(ma_kh_new, '-', tu_van1_id) as kh_tv
from __dbt__cte__int_rvdkk_data3 data3
where dv_tc = 'DV thành công'
),  __dbt__cte__int_rvdkk_tv_rnk1 as (
-- Tương đương bảng tạm tv_rnk1 trong func_data_vong_doi_khach_hang
-- Lấy ra key kh_tv của những tư vấn viên có DV thành công ngay ở lần đến cửa đầu tiên (rnk = 1)

select concat(ma_kh_new, '-', tu_van1_id) as kh_tv
from __dbt__cte__int_rvdkk_data3
where dv_tc = 'DV thành công'
  and rnk = 1
),  __dbt__cte__int_rvdkk_data4 as (
-- Tương đương bảng tạm data4 trong func_data_vong_doi_khach_hang
-- Đánh dấu check_tv_rk1:
--   'T' nếu tư vấn viên (kh_tv) đã từng có DV TC ở lần đến cửa đầu tiên
--   'F' nếu không

select *, 'T' as check_tv_rk1
from __dbt__cte__int_rvdkk_data3_1111 d
where exists (
    select 1 from __dbt__cte__int_rvdkk_tv_rnk1 t
    where d.kh_tv = t.kh_tv
)

union all

select *, 'F' as check_tv_rk1
from __dbt__cte__int_rvdkk_data3_1111 d
where not exists (
    select 1 from __dbt__cte__int_rvdkk_tv_rnk1 t
    where d.kh_tv = t.kh_tv
)
),  __dbt__cte__int_rvdkk_data5 as (
-- Tương đương bảng tạm data5 trong func_data_vong_doi_khach_hang
-- Đánh dấu check_rnk_ago:
--   'F' nếu rank bị nhảy cóc (gãy chuỗi liên tục với tư vấn viên trước)
--   'T' nếu rank liên tục

select
    data4.*,
    case when rnk - coalesce(lead(rnk, 1) over (partition by kh_tv order by rnk desc), 0) > 1
         then 'F'
         else 'T'
    end as check_rnk_ago
from __dbt__cte__int_rvdkk_data4 data4
where check_tv_rk1 = 'T'

union all

select data4.*, 'F' as check_rnk_ago
from __dbt__cte__int_rvdkk_data4 data4
where check_tv_rk1 = 'F'
),  __dbt__cte__int_rvdkk_stt_table as (
-- Tương đương bảng tạm stt_table trong func_data_vong_doi_khach_hang
-- Đánh số thứ tự (stt) trong mỗi nhóm kh_tv, sắp xếp theo rnk rồi check_rnk_ago

select
    *,
    row_number() over (partition by kh_tv order by rnk, check_rnk_ago) as stt
from __dbt__cte__int_rvdkk_data5
),  __dbt__cte__int_rvdkk_min_false as (
-- Tương đương bảng tạm min_false trong func_data_vong_doi_khach_hang
-- Tìm stt nhỏ nhất có check_rnk_ago = 'F' (điểm gãy đầu tiên) cho mỗi kh_tv

select
    kh_tv,
    min(stt) as min_value
from __dbt__cte__int_rvdkk_stt_table
where check_rnk_ago = 'F'
group by kh_tv
),  __dbt__cte__int_rvdkk_data_dv_tc as (
-- Tương đương bảng tạm data_dv_tc trong func_data_vong_doi_khach_hang
-- Gắn final_result:
--   'F' = từ điểm gãy trở đi (không còn tính cho tư vấn viên này)
--   'T' = trước điểm gãy (hợp lệ)

select stt_table.*, 'F' as final_result
from __dbt__cte__int_rvdkk_stt_table stt_table
where exists (
    select 1 from __dbt__cte__int_rvdkk_min_false min_false
    where stt_table.kh_tv = min_false.kh_tv
      and stt_table.stt  >= min_false.min_value
)

union all

select stt_table.*, 'T' as final_result
from __dbt__cte__int_rvdkk_stt_table stt_table
where not exists (
    select 1 from __dbt__cte__int_rvdkk_min_false min_false
    where stt_table.kh_tv = min_false.kh_tv
      and stt_table.stt  >= min_false.min_value
)
) -- Tương đương bảng tạm data_up trong func_data_vong_doi_khach_hang
-- Gộp:
--   1. Toàn bộ DV thành công (đã có final_result) từ data_dv_tc
--   2. Các dòng dv_tc = null từ data3 (chưa có DV thành công)

select * from __dbt__cte__int_rvdkk_data_dv_tc

union all

select
    *,
    null as kh_tv,
    null as check_tv_rk1,
    null as check_rnk_ago,
    null::integer as stt,
    null as final_result
from __dbt__cte__int_rvdkk_data3
where dv_tc is null