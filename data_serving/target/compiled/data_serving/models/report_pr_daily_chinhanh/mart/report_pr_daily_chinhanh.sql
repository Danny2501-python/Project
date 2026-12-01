
with __dbt__cte__stg_rpdc_lead_book as (

-- =============================================================================
-- stg_rpdc_lead
-- Lead: khách tạo mới có trạng thái Tiềm năng/Tham khảo/Đặt lịch.
-- Nguồn: stg_common_tongquan_khachhang_sm_pr (brand_etl = 3, Paris).
-- TẠM: filter theo đúng loai_ban_ghi/trang_thai, chưa thêm business rule khác.
-- =============================================================================
SELECT
    'lead' type_report ,
    chinhanhphanquyen,
    chinhanh,
    note,
     ngay_tao,
     ten_khach,
     ma_kh,
     ma_booking,
     phan_loai_dv,
     nhom_dv,
     nhom_dv_dc,
       dv_trong_tam,
     loai_ban_ghi,
     nguon_moi nguon,
     source_new,
     sdt,
     tong_tien,
     ctg_source_new
FROM "new_product"."public"."stg_common_tongquan_khachhang_sm_pr" stks
WHERE ngay_tao is not null
--and note not ilike ('%liệu trình%')
),  __dbt__cte__stg_rpdc_den_cua as (

-- =============================================================================
-- stg_rpdc_den_cua
-- Đến cửa (TC): khách có doanh_so > 0, date = ngay_den_cua.
-- Nguồn: stg_common_tongquan_khachhang_sm_pr (brand_etl = 3, Paris).
-- TẠM: filter theo đúng loai_ban_ghi/doanh_so, chưa thêm business rule khác.
-- =============================================================================
SELECT
    'dc' type_report,
    chinhanhphanquyen,
    chinhanh,
    note,
     ngay_den_cua,
     ten_khach,
     ma_kh,
     ma_booking,
     phan_loai_dv,
     nhom_dv,
     nhom_dv_dc,
     dv_trong_tam,
     loai_ban_ghi,
     nguon_moi nguon,
     source_new,
     sdt,
     tong_tien,
     ctg_source_new
FROM "new_product"."public"."stg_common_tongquan_khachhang_sm_pr" stks
WHERE ngay_den_cua is not null
---and note not ilike ('%liệu trình%')
),  __dbt__cte__stg_rpdc_doanh_so as (

-- =============================================================================
-- stg_rpdc_doanh_so
-- Doanh số (DS): metric = doanh_so, date = ngay_tt (ngày thanh toán).
-- Nguồn: stg_common_tongquan_khachhang_sm_pr (brand_etl = 3, Paris).
-- TẠM: filter theo đúng loai_ban_ghi, chưa thêm business rule khác.
-- =============================================================================
SELECT
    'ds' type_report ,
    chinhanhphanquyen,
    chinhanh,
    note,
     ngay_tt,
     ten_khach,
     ma_kh,
     ma_booking,
     phan_loai_dv,
     nhom_dv,
     nhom_dv_dc,
       dv_trong_tam,
     loai_ban_ghi,
     nguon_moi nguon,
     source_new,
     sdt,
     doanh_so,
     ctg_source_new
FROM "new_product"."public"."stg_common_tongquan_khachhang_sm_pr" stks
WHERE /*note not ilike ('%liệu trình%')
and*/ ngay_tt is not NULL
),  __dbt__cte__stg_rpdc_hen_lich as (

-- =============================================================================
-- stg_rpdc_hen_lich
-- Hẹn lịch (HL): loại trừ bản ghi Lead, date = ngay_hl.
-- Nguồn: stg_common_tongquan_khachhang_sm_pr (brand_etl = 3, Paris).
-- TẠM: filter theo đúng loai_ban_ghi, chưa thêm business rule khác.
-- =============================================================================
SELECT
    'hl' type_report ,
    chinhanhphanquyen,
    chinhanh,
    note,
     ngay_hl,
     ten_khach,
     ma_kh,
     ma_booking,
     phan_loai_dv,
     nhom_dv,
     nhom_dv_dc,
       dv_trong_tam,
     loai_ban_ghi,
     nguon_moi nguon,
     source_new,
     sdt,
     tong_tien,
     ctg_source_new
FROM "new_product"."public"."stg_common_tongquan_khachhang_sm_pr" stks
WHERE ngay_hl is not null
  AND loai_ban_ghi <> 1
--and note not ilike ('%liệu trình%')
),  __dbt__cte__stg_rpdc_cost_fb as (

select
'cost' type_report,
0 chinhanhphanquyen,
'chinhanh' chinhanh,
'note' note,
date,
'ten_khach' ten_khach,
'ma_kh' ma_kh,
'ma_booking' ma_booking,
'phan_loai_dv' phan_loai_dv,
'nhom_dv'  nhom_dv,
case 
 	when cfi.ad_campaign_name ilike ('%nieng%') or cfi.ad_campaign_name ilike ('%nr%') then 'Niềng răng'
 	when cfi.ad_campaign_name ilike ('%su%') then 'Răng sứ'
 	when cfi.ad_campaign_name ilike ('%implant%') then 'Implant'
 	when cfi.ad_campaign_name ilike ('%ham%') then 'Hàm mặt'
 	else 'DV còn lại'
 end  nhom_dv_dc,
'dv_trong_tam'  dv_trong_tam,
0 loai_ban_ghi,
'MD - Facebook' nguon,
'Facebook' source_new,
'sdt' sdt,
spend,
'Online' ctg_source_new
from "new_product"."public"."cs_facebook_insight" cfi
where brand_etl =3
),  __dbt__cte__stg_rpdc_cost_gg as (

select
'cost' type_report,
0 chinhanhphanquyen,
'chinhanh' chinhanh,
'note' note,
date::date,
'ten_khach' ten_khach,
'ma_kh' ma_kh,
'ma_booking' ma_booking,
'phan_loai_dv' phan_loai_dv,
'nhom_dv' nhom_dv,
case 
	when campaign ilike ('%niềng%') or  campaign ilike ('%nieng%')then  'Niềng răng'
	when campaign ilike ('%implant%') then 'Implant'
	when campaign ilike ('%sứ%') or campaign ilike ('%su%') then 'Răng sứ'
	when campaign ilike ('%thuong%') or campaign ilike ('%thương%') then 'Thương hiệu'
	when campaign ilike ('%hàm%') or campaign ilike ('ham') then 'Hàm mặt'
  else 'DV còn lại'
	end  nhom_dv_dc,
'dv_trong_tam'  dv_trong_tam,
0 loai_ban_ghi,
'MD - Search' nguon,
'Google_Ads' source_new,
'sdt' sdt,
cost,
'Online' ctg_source_new
from "new_product"."public"."google_ad_paris"
),  __dbt__cte__stg_rpdc_cost_tiktok as (

select
'cost' type_report,
0 chinhanhphanquyen,
'chinhanh' chinhanh,
'note' note,
"date created"::date,
'ten_khach' ten_khach,
'ma_kh' ma_kh,
'ma_booking' ma_booking,
'phan_loai_dv' phan_loai_dv,
'nhom_dv'  nhom_dv,
case 
 	when "tên chiến dịch" ilike ('%nieng%') or "tên chiến dịch" ilike ('%nr%') then 'Niềng răng'
 	when "tên chiến dịch" ilike ('%su%') then 'Răng sứ'
 	when "tên chiến dịch" ilike ('%implant%') then 'Implant'
 	when "tên chiến dịch" ilike ('%ham%') then 'Hàm mặt'
 	else 'DV còn lại' 
 	end  nhom_dv_dc,
'dv_trong_tam'  dv_trong_tam,
0 loai_ban_ghi,
'MD - Tiktok' nguon,
'Tiktok' source_new,
'sdt' sdt,
"chi phí" cost,
'Online' ctg_source_new
from "new_product"."public"."tiktok_raw_ad"
) -- =============================================================================
-- mart_rpdc_daily_chinhanh
-- Gộp 7 stag: lead_book / den_cua / doanh_so / hen_lich / cost_fb / cost_gg / cost_tiktok.
-- =============================================================================
SELECT * FROM __dbt__cte__stg_rpdc_lead_book
UNION ALL
SELECT * FROM __dbt__cte__stg_rpdc_den_cua
UNION ALL
SELECT * FROM __dbt__cte__stg_rpdc_doanh_so
UNION ALL
SELECT * FROM __dbt__cte__stg_rpdc_hen_lich
UNION ALL
SELECT * FROM __dbt__cte__stg_rpdc_cost_fb
UNION ALL
SELECT * FROM __dbt__cte__stg_rpdc_cost_gg
UNION ALL
SELECT * FROM __dbt__cte__stg_rpdc_cost_tiktok