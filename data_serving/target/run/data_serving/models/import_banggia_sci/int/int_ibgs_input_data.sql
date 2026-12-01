
  
    

  create  table "new_product"."public"."int_ibgs_input_data__dbt_tmp"
  
  
    as
  
  (
    with __dbt__cte__stg_ibgs_import_bang_gia_chi_tiet_sci as (
-- Nguồn nhập liệu: seed import_bang_gia_chi_tiet_sci_seed (business user export Excel -> CSV UTF-8,
-- ghi đè seeds/import_bang_gia_chi_tiet_sci_seed.csv, chạy `dbt seed --select import_bang_gia_chi_tiet_sci_seed`
-- trước khi `dbt run`) thay vì bảng ERP import_bang_gia_chi_tiet_sci trực tiếp -- xem LOGIC.md.
select
    stt,
    id,
    pricelist_id,
    "pricelist_id/id",
    "product_id/id",
    product_id,
    "fixed_price - giá gốc",
    "fixed_price - giá min",
    applied_on,
    "bảng giá trong khoảng",
    max_discount_mkt,
    max_discount_increase_local,
    discount_old_customer,
    deep_discount,
    ghi_chu,
    brand
from "new_product"."public"."import_bang_gia_chi_tiet_sci_seed"
) select
    idds.stt,
    idds.id,
    idds.pricelist_id,
    idds."pricelist_id/id",
    case
        when idds."product_id/id" is not null then null
    end "product_id/id",
    case
        when idds.product_id is null then idds."product_id/id"
        else idds.product_id
    end as product_id,
    idds."fixed_price - giá gốc"::numeric,
    idds."fixed_price - giá min"::numeric,
    idds.applied_on,
    idds."bảng giá trong khoảng",
    idds.max_discount_mkt::numeric * 100 as max_discount_mkt,
    idds.max_discount_increase_local::numeric * 100 as max_discount_increase_local,
    idds.discount_old_customer::numeric * 100 as discount_old_customer,
    idds.deep_discount::numeric * 100 as deep_discount,
    idds.ghi_chu,
    idds.brand
from __dbt__cte__stg_ibgs_import_bang_gia_chi_tiet_sci idds
  );
  