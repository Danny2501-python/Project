

-- Tương đương write_stag_products() trong quentk_1_stag_crm_New_sys_v2.py.
-- Alias 'stag_products_dbt' để không ghi đè bảng stag_products đang chạy Python cho tới khi được đối chiếu/duyệt.
-- v2: pr/hh/thv/sci_{product_tmpl_id,product_ctg_id,smhcsid} giờ tính thẳng trong int_stps_product_map
-- (cùng lúc với {br}_product_id, theo đúng logic dfmap1(dfo)/dfmap2(dfmerge_code)/dfmap3 mới), không cần
-- join ngược lại int_stps_flags theo {br}_product_id như bản v1 nữa.
with  __dbt__cte__stg_stps_import_product_service_analyst as (
select *
from "new_product"."public"."import_product_service_analyst"
),  __dbt__cte__stg_stps_product_product as (
select *
from "new_product"."public"."product_product"
),  __dbt__cte__stg_stps_sh_medical_health_center_service as (
select *
from "new_product"."public"."sh_medical_health_center_service"
),  __dbt__cte__stg_stps_sh_medical_health_center_service_category as (
select *
from "new_product"."public"."sh_medical_health_center_service_category"
),  __dbt__cte__stg_stps_product_category as (
select *
from "new_product"."public"."product_category"
),  __dbt__cte__stg_stps_product_template as (
select *
from "new_product"."public"."product_template"
),  __dbt__cte__stg_stps_uom_uom as (
select *
from "new_product"."public"."uom_uom"
),  __dbt__cte__int_stps_base as (
-- Tương đương query_pd trong quentk_1_stag_crm_New_sys_v2.py, gộp 5 brand (kn/pr/hh/thv/sci) trong 1 lượt quét
-- thay vì chạy lại query 5 lần với brand_etl khác nhau như bản Python.
with pimp as (
    select *
    from __dbt__cte__stg_stps_import_product_service_analyst
    where product_category <> 'SAN PHAM'
)

select
    smhcs.id as smhcsid
    , coalesce(smhcs.his_service_type, case when pp.default_code like 'TDL%' then 'Card' end) as his_service_type
    , smhcs.surgery_type
    , smhcsc.product_cat_id as product_ctg_id
    , smhcs.kpi_first_time
    , trim(coalesce(
        regexp_replace(pc.name, '\s+', ' ', 'g')
        , case when smhcs.his_service_type is not null then 'PTTM KHÁC'
            when pp.default_code like 'TDL%' then 'THẺ DA LIỄU'
            else 'SAN PHAM' end)) as product_category
    , pimp.product_category_paris, pimp.product_category_new
    , pp.id as product_id, pp.default_code, trim(pt.name) as product, pt.list_price, pp.product_tmpl_id
    , pimp.is_main_service, pimp.group_id::int as group_id, pimp.product_id_kn, pimp.is_vip, pimp.qty_service
    , case when smhcs.kpi_point = 0 then null else smhcs.kpi_point end as kpi_point
    , case when smhcs.kpi_point_num = 0 then 1 else coalesce(smhcs.kpi_point_num, 1) end as kpi_point_num
    , pt.uom_id, uu.name as uom
    , pp.create_date, greatest(pp.write_date, smhcs.write_date) as write_date
    , case when pp.default_code like 'TDL%' then 1
        when coalesce(pc.name, smhcs.his_service_type) is null or pc.name ~* 'TPM' then null
        when pc.name ~* 'pttm.*mắt' then 3
        when pc.name ~* 'pttm.*mũi' then 8
        when pc.name ~* 'ngực|mông' then 5
        when pc.name ~* '(pttm.*mỡ)|hút mỡ' then 6
        when pc.name ~* 'hàm mặt' then 7
        when pc.name ~* 'gội đầu|dưỡng sinh|phun xăm|triệt lô|tắm trắ' or pc.name = 'ĐIỀU TRỊ MỤN' then 2
        when pc.name ~* 'căng (chỉ|da)' then 4
        when smhcs.his_service_type in ('Laser', 'Spa') then 1
        else 4
    end as kdtc_product_ctg_id
    , pp.brand_etl
    , case pp.brand_etl when 1 then 'kn' when 3 then 'pr' when 4 then 'hh' when 8 then 'thv' when 7 then 'sci' end as br
from __dbt__cte__stg_stps_product_product pp
left join __dbt__cte__stg_stps_sh_medical_health_center_service smhcs
    on smhcs.product_id = pp.id and smhcs.brand_etl = pp.brand_etl
left join __dbt__cte__stg_stps_sh_medical_health_center_service_category smhcsc
    on smhcs.service_category = smhcsc.id and smhcs.brand_etl = smhcsc.brand_etl
left join __dbt__cte__stg_stps_product_category pc
    on smhcsc.product_cat_id = pc.id and smhcs.brand_etl = pc.brand_etl
left join __dbt__cte__stg_stps_product_template pt
    on pp.product_tmpl_id = pt.id and pp.brand_etl = pt.brand_etl
left join __dbt__cte__stg_stps_uom_uom uu
    on pt.uom_id = uu.id and uu.brand_etl = pt.brand_etl
left join pimp
    on (case when pp.brand_etl < 2 then pp.id end) = pimp.product_id
where pp.brand_etl in (1, 3, 4, 8, 7)
),  __dbt__cte__int_stps_flags as (
-- Tương đương phần đầu get_data_product(): cvl_unique/cvl_iunique/cpname, is_no_kpi,
-- điền kpi_point còn thiếu từ product_id_kn (chuỗi id cách nhau dấu phẩy), và gr_bh_id (nhóm bảo hành).
with base as (
    select * from __dbt__cte__int_stps_base
),

-- Postgres không hỗ trợ COUNT(DISTINCT ..) OVER(..), nên tính riêng qua GROUP BY rồi join lại
cvl_unique_agg as (
    select default_code, count(distinct product) as cvl_unique
    from base
    group by default_code
),
-- v2: cvl_iunique đổi nghĩa từ "số tên product khác nhau trong (default_code, product_id)"
-- sang "số product_id khác nhau trong (default_code, br)" -- tức độ ổn định của default_code
-- TRONG PHẠM VI 1 THƯƠNG HIỆU (br), dùng làm điều kiện có nên tự động gộp qua default_code hay không.
cvl_iunique_agg as (
    select default_code, br, count(distinct product_id) as cvl_iunique
    from base
    group by default_code, br
),

flagged as (
    select
        base.*,
        cvl_unique_agg.cvl_unique,
        cvl_iunique_agg.cvl_iunique,
        count(*) over (partition by base.default_code, base.product) as cpname,
        case when base.product_id in (
            10801, 8207, 8194, 10252, 10254, 10255, 10716, 16836, 17097,
            20306, 20881, 20890, 20090, 20290, 20279, 20280, 20282
        ) then true end as is_no_kpi
    from base
    left join cvl_unique_agg on cvl_unique_agg.default_code = base.default_code
    left join cvl_iunique_agg
        on cvl_iunique_agg.default_code = base.default_code
        and cvl_iunique_agg.br = base.br
),

-- Sản phẩm chưa có kpi_point riêng nhưng có product_id_kn (map sang 1 hoặc nhiều id Kangnam)
fkpi_source as (
    select distinct on (product_id)
        product_id, product_id_kn
    from flagged
    where kpi_point is null
        and product_id is not null
        and coalesce(nullif(trim(product_id_kn), ''), '0') not in ('0', '0.0')
    order by product_id, default_code, brand_etl
),

-- Điểm kpi_point của từng product_id (lấy dòng đầu tiên theo default_code/brand_etl nếu trùng id)
kpi_lookup as (
    select distinct on (product_id)
        product_id, kpi_point
    from flagged
    where product_id is not null
    order by product_id, default_code, brand_etl
),

fkpi_exploded as (
    select
        s.product_id,
        nullif(trim(regexp_replace(pid_kn_txt, '\.0', '', 'g')), '')::int as product_id_kn_single
    from fkpi_source s
    cross join lateral unnest(string_to_array(s.product_id_kn, ',')) as pid_kn_txt
),

kpi_fill as (
    -- COALESCE(SUM(..),0): pandas Series.sum() trên nhóm toàn NaN trả về 0.0 (không phải NaN như Postgres
    -- SUM() trên nhóm toàn NULL) -- xảy ra khi product_id_kn trỏ tới 1 product_id không tồn tại/không tìm thấy.
    select
        e.product_id,
        coalesce(sum(kl.kpi_point), 0) as kpi_point_filled
    from fkpi_exploded e
    left join kpi_lookup kl on kl.product_id = e.product_id_kn_single
    group by e.product_id
),

with_kpi as (
    select
        flagged.*,
        case
            when coalesce(flagged.kpi_point, 0) = 0 then kpi_fill.kpi_point_filled
            else flagged.kpi_point
        end as kpi_point_filled
    from flagged
    left join kpi_fill on kpi_fill.product_id = flagged.product_id
)

select
    smhcsid, his_service_type, surgery_type, product_ctg_id, kpi_first_time,
    product_category, product_category_paris, product_category_new,
    product_id, default_code, product, list_price, product_tmpl_id,
    is_main_service, group_id, product_id_kn, is_vip, qty_service,
    kpi_point_filled as kpi_point,
    kpi_point_num, uom_id, uom, create_date, write_date, kdtc_product_ctg_id,
    brand_etl, br, cvl_unique, cvl_iunique, cpname, is_no_kpi,
    -- Gắn id nhóm Bảo hành DV laser-Spa theo cơ chế Doanh thu (ưu tiên theo thứ tự các nhóm dưới đây).
    -- Regex chạy trên split_part(product, chr(10), 1) (chỉ dòng đầu) chứ không phải product gốc:
    -- bản Python dùng product.str.match('.*(...).*') (re.match, KHÔNG có DOTALL) -> '.' không khớp '\n',
    -- nên nếu product có xuống dòng, phần match chỉ "nhìn thấy" được đến hết dòng đầu tiên. Postgres ~*
    -- không có giới hạn này nên phải mô phỏng thủ công, nếu không sẽ match được cả phần sau '\n' mà bản
    -- gốc bỏ sót (case thực tế: product_id=10506 "Phun xăm...\n(CB+NC+CS)...điêu khắc" -> gr_bh_id phải
    -- là NULL vì "điêu khắc" nằm sau dấu xuống dòng, không phải 4).
    coalesce(
        case when product_ctg_id in (411, 454, 1334, 1336, 1394)
            or split_part(product, chr(10), 1) ~* '(tàn nhang| nám |ban vàng| chàm |u tuyến bã|trị.*đồi mồi|bớt (sùi)?)' then 2 end,
        case when product_ctg_id in (419, 466, 1345, 1396)
            or split_part(product, chr(10), 1) ~* '(mụn (thịt|cơm)|tẩy nốt ruồi)' then 3 end,
        case when product_ctg_id in (424, 425, 475, 485, 1344, 1361, 426, 1302, 1351)
            or split_part(product, chr(10), 1) ~* '(xóa (hình )?xăm|phun (môi|mày|mí|thêu)|điêu khắc|hair stro)' then 4 end,
        case when product_ctg_id in (428, 484, 1350)
            or split_part(product, chr(10), 1) ~* '(triệt (lông|râu|ria))' then 5 end,
        case when split_part(product, chr(10), 1) ~* '(botox|botul|(nhăn|mặt).*aller)' then 6 end,
        case when his_service_type in ('Laser', 'Spa') then 1 end
    ) as gr_bh_id
from with_kpi
),  __dbt__cte__int_stps_product_map as (
-- Tương đương phần sau get_data_product() trong quentk_1_stag_crm_New_sys_v2.py: 3 nhánh dfmap1(dfo)/dfmap2(dfmerge_code)/dfmap3
-- (thay cho 4 nhánh dfmap1..dfmap4 + map_productid() ở bản v1 -- xem git history) gộp id sản phẩm
-- (product_id, product_ctg_id, product_tmpl_id, smhcsid) qua 5 brand (kn/pr/hh/thv/sci) theo default_code.
-- map_productid() vẫn còn định nghĩa trong file Python v2 nhưng KHÔNG còn được gọi ở đâu (dead code, không dịch).
with base as (
    select
        *,
        coalesce(
            product_id in (13083, 13077, 13096, 13106, 25446, 30368, 30369)
            or default_code in (
                'TH001002', 'TH001004', 'VT003539', 'VT003758', 'VT003769', 'VT003770',
                'EHC-NSTHTNT0025', 'EHC-NSTHTNT0033', 'EHC-NSTHTNT0038',
                'TH001005', 'TH001006', 'TH001007', 'TH001008', 'TH001009', 'TH001010', 'TH001011',
                'TH001012', 'TH001013', 'TH001014', 'TH001015', 'TH001016', 'TH001017', 'TH001018',
                'TH001019', 'TH001020', 'TH001021',
                'VT003761', 'VT003762', 'VT003763', 'VT003764', 'VT003765', 'VT003766',
                'VT003832', 'VT003833', 'VT003834', 'VT003835', 'VT003836', 'VT003837', 'VT003838',
                'VT003839', 'VT003840', 'VT003841', 'VT003842', 'VT003843', 'VT003844', 'VT003845',
                'VT003846', 'VT003847', 'VT003848', 'VT003849', 'VT003850', 'VT003851', 'VT003852',
                'VT003853', 'VT003854', 'VT003855', 'VT003856', 'VT003857', 'VT003858', 'VT003859',
                'VT003860', 'VT003861', 'VT003862', 'VT003863', 'VT003864', 'VT003865', 'VT003866',
                'VT003867', 'VT003868', 'VT003869', 'VT003870', 'VT003871', 'VT003872', 'VT003873',
                'VT003874', 'VT003875',
                'VT003915', 'VT003916', 'VT003917', 'VT003918', 'VT003919', 'VT003920', 'VT003921', 'VT003922'
            ),
            false
        ) as is_difn
    from __dbt__cte__int_stps_flags
),

-- dfo (Python: dfmap1 = product_id <= 31842, lọc tiếp br = 'kn'): product_id "cũ" dùng chung giữa các brand
-- trước 01/08/2025 -> 1 product_id = 1 Product của mọi brand. Chỉ dòng br='kn' được giữ làm output; dòng
-- brand khác cùng product_id cũ bị loại bỏ hẳn khỏi kết quả (không rơi vào dfmap3, vì dfmap3 chỉ lấy phần
-- product_id > 31842).
dfo as (
    select
        base.*,
        product_id      as kn_product_id,  product_ctg_id  as kn_product_ctg_id,  product_tmpl_id as kn_product_tmpl_id,  smhcsid as kn_smhcsid,
        product_id      as pr_product_id,  product_ctg_id  as pr_product_ctg_id,  product_tmpl_id as pr_product_tmpl_id,  smhcsid as pr_smhcsid,
        product_id      as hh_product_id,  product_ctg_id  as hh_product_ctg_id,  product_tmpl_id as hh_product_tmpl_id,  smhcsid as hh_smhcsid,
        product_id      as thv_product_id, product_ctg_id  as thv_product_ctg_id, product_tmpl_id as thv_product_tmpl_id, smhcsid as thv_smhcsid,
        product_id      as sci_product_id, product_ctg_id  as sci_product_ctg_id, product_tmpl_id as sci_product_tmpl_id, smhcsid as sci_smhcsid
    from base
    where product_id <= 31842 and br = 'kn'
),

-- dfmap2_src (Python dfmap2 điều kiện): id mới (> 31842), không đặc thù, có default_code, và default_code
-- ổn định trong phạm vi từng brand (cvl_iunique = 1) -> đủ tin cậy để tự động gộp theo default_code.
-- (điều kiện `df.cpname` trong Python luôn đúng vì cpname = size nhóm luôn >= 1 -- vô nghĩa, không dịch.)
dfmap2_src as (
    select *
    from base
    where product_id > 31842
        and not is_difn
        and default_code is not null
        and cvl_iunique = 1
),
-- dfgr_code: 1 dòng "đại diện" mỗi default_code, mang các cột mô tả (kpi_point, category...) vào output,
-- ưu tiên brand_etl nhỏ nhất (kn=1 < pr=3 < hh=4 < sci=7 < thv=8).
-- Python: dfmap2.sort_values('brand_etl').drop_duplicates('default_code', keep='first').
dfgr_code as (
    select *
    from (
        select *, row_number() over (partition by default_code order by brand_etl, product_id) as rn
        from dfmap2_src
    ) t
    where rn = 1
),
-- {br}_{id}: MIN() độc lập theo (default_code, br) -- không phụ thuộc dòng nào được chọn làm đại diện ở dfgr_code.
dfmap2_kn as (
    select default_code, min(product_id) as kn_product_id, min(product_ctg_id) as kn_product_ctg_id, min(product_tmpl_id) as kn_product_tmpl_id, min(smhcsid) as kn_smhcsid
    from dfmap2_src where br = 'kn' group by default_code
),
dfmap2_pr as (
    select default_code, min(product_id) as pr_product_id, min(product_ctg_id) as pr_product_ctg_id, min(product_tmpl_id) as pr_product_tmpl_id, min(smhcsid) as pr_smhcsid
    from dfmap2_src where br = 'pr' group by default_code
),
dfmap2_hh as (
    select default_code, min(product_id) as hh_product_id, min(product_ctg_id) as hh_product_ctg_id, min(product_tmpl_id) as hh_product_tmpl_id, min(smhcsid) as hh_smhcsid
    from dfmap2_src where br = 'hh' group by default_code
),
dfmap2_thv as (
    select default_code, min(product_id) as thv_product_id, min(product_ctg_id) as thv_product_ctg_id, min(product_tmpl_id) as thv_product_tmpl_id, min(smhcsid) as thv_smhcsid
    from dfmap2_src where br = 'thv' group by default_code
),
dfmap2_sci as (
    select default_code, min(product_id) as sci_product_id, min(product_ctg_id) as sci_product_ctg_id, min(product_tmpl_id) as sci_product_tmpl_id, min(smhcsid) as sci_smhcsid
    from dfmap2_src where br = 'sci' group by default_code
),
dfmerge_code as (
    select
        g.*,
        kn.kn_product_id,   kn.kn_product_ctg_id,   kn.kn_product_tmpl_id,   kn.kn_smhcsid,
        pr.pr_product_id,   pr.pr_product_ctg_id,   pr.pr_product_tmpl_id,   pr.pr_smhcsid,
        hh.hh_product_id,   hh.hh_product_ctg_id,   hh.hh_product_tmpl_id,   hh.hh_smhcsid,
        thv.thv_product_id, thv.thv_product_ctg_id, thv.thv_product_tmpl_id, thv.thv_smhcsid,
        sci.sci_product_id, sci.sci_product_ctg_id, sci.sci_product_tmpl_id, sci.sci_smhcsid
    from dfgr_code g
    left join dfmap2_kn  kn  on kn.default_code = g.default_code
    left join dfmap2_pr  pr  on pr.default_code = g.default_code
    left join dfmap2_hh  hh  on hh.default_code = g.default_code
    left join dfmap2_thv thv on thv.default_code = g.default_code
    left join dfmap2_sci sci on sci.default_code = g.default_code
),

-- dfmap3 (Python): phần còn lại (id mới nhưng đặc thù / default_code null / không ổn định trong 1 brand)
-- -> KHÔNG gộp, mỗi dòng chỉ giữ id của chính brand mình, brand khác NULL.
dfmap3 as (
    select
        base.*,
        case when br = 'kn'  then product_id end as kn_product_id,  case when br = 'kn'  then product_ctg_id end as kn_product_ctg_id,  case when br = 'kn'  then product_tmpl_id end as kn_product_tmpl_id,  case when br = 'kn'  then smhcsid end as kn_smhcsid,
        case when br = 'pr'  then product_id end as pr_product_id,  case when br = 'pr'  then product_ctg_id end as pr_product_ctg_id,  case when br = 'pr'  then product_tmpl_id end as pr_product_tmpl_id,  case when br = 'pr'  then smhcsid end as pr_smhcsid,
        case when br = 'hh'  then product_id end as hh_product_id,  case when br = 'hh'  then product_ctg_id end as hh_product_ctg_id,  case when br = 'hh'  then product_tmpl_id end as hh_product_tmpl_id,  case when br = 'hh'  then smhcsid end as hh_smhcsid,
        case when br = 'thv' then product_id end as thv_product_id, case when br = 'thv' then product_ctg_id end as thv_product_ctg_id, case when br = 'thv' then product_tmpl_id end as thv_product_tmpl_id, case when br = 'thv' then smhcsid end as thv_smhcsid,
        case when br = 'sci' then product_id end as sci_product_id, case when br = 'sci' then product_ctg_id end as sci_product_ctg_id, case when br = 'sci' then product_tmpl_id end as sci_product_tmpl_id, case when br = 'sci' then smhcsid end as sci_smhcsid
    from base
    where product_id > 31842
        and (is_difn or default_code is null or cvl_iunique <> 1)
),

unioned as (
    select
        smhcsid, his_service_type, surgery_type, product_ctg_id, kpi_first_time, product_category,
        product_category_paris, product_category_new, product_id, default_code, product, list_price,
        product_tmpl_id, is_main_service, group_id, product_id_kn, is_vip, qty_service, kpi_point,
        kpi_point_num, uom_id, uom, create_date, write_date, kdtc_product_ctg_id, brand_etl, br,
        cvl_unique, cvl_iunique, cpname, is_no_kpi, gr_bh_id,
        kn_product_id, kn_product_ctg_id, kn_product_tmpl_id, kn_smhcsid,
        pr_product_id, pr_product_ctg_id, pr_product_tmpl_id, pr_smhcsid,
        hh_product_id, hh_product_ctg_id, hh_product_tmpl_id, hh_smhcsid,
        thv_product_id, thv_product_ctg_id, thv_product_tmpl_id, thv_smhcsid,
        sci_product_id, sci_product_ctg_id, sci_product_tmpl_id, sci_smhcsid
    from dfo
    union all
    select
        smhcsid, his_service_type, surgery_type, product_ctg_id, kpi_first_time, product_category,
        product_category_paris, product_category_new, product_id, default_code, product, list_price,
        product_tmpl_id, is_main_service, group_id, product_id_kn, is_vip, qty_service, kpi_point,
        kpi_point_num, uom_id, uom, create_date, write_date, kdtc_product_ctg_id, brand_etl, br,
        cvl_unique, cvl_iunique, cpname, is_no_kpi, gr_bh_id,
        kn_product_id, kn_product_ctg_id, kn_product_tmpl_id, kn_smhcsid,
        pr_product_id, pr_product_ctg_id, pr_product_tmpl_id, pr_smhcsid,
        hh_product_id, hh_product_ctg_id, hh_product_tmpl_id, hh_smhcsid,
        thv_product_id, thv_product_ctg_id, thv_product_tmpl_id, thv_smhcsid,
        sci_product_id, sci_product_ctg_id, sci_product_tmpl_id, sci_smhcsid
    from dfmerge_code
    union all
    select
        smhcsid, his_service_type, surgery_type, product_ctg_id, kpi_first_time, product_category,
        product_category_paris, product_category_new, product_id, default_code, product, list_price,
        product_tmpl_id, is_main_service, group_id, product_id_kn, is_vip, qty_service, kpi_point,
        kpi_point_num, uom_id, uom, create_date, write_date, kdtc_product_ctg_id, brand_etl, br,
        cvl_unique, cvl_iunique, cpname, is_no_kpi, gr_bh_id,
        kn_product_id, kn_product_ctg_id, kn_product_tmpl_id, kn_smhcsid,
        pr_product_id, pr_product_ctg_id, pr_product_tmpl_id, pr_smhcsid,
        hh_product_id, hh_product_ctg_id, hh_product_tmpl_id, hh_smhcsid,
        thv_product_id, thv_product_ctg_id, thv_product_tmpl_id, thv_smhcsid,
        sci_product_id, sci_product_ctg_id, sci_product_tmpl_id, sci_smhcsid
    from dfmap3
)

-- dfnew[lsid] = dfnew['kn_'+lsid] với lsid = [product_id, product_ctg_id, product_tmpl_id, smhcsid] (v2 mở
-- rộng so với v1 -- v1 chỉ ghi đè product_id, còn product_ctg_id/product_tmpl_id/smhcsid vẫn giữ giá trị gốc
-- của dòng): output 4 cột này LUÔN LÀ giá trị bên KangNam (canonical); NULL nếu dòng không xác định được
-- kn_* (dfmap2/dfmap3 không có dòng kn cho default_code/id đó).
select
    his_service_type, surgery_type, kpi_first_time, product_category, product_category_paris,
    product_category_new, default_code, product, list_price, is_main_service, group_id, product_id_kn,
    is_vip, qty_service, kpi_point, kpi_point_num, uom_id, uom, create_date, write_date,
    kdtc_product_ctg_id, brand_etl, br, cvl_unique, cvl_iunique, cpname, is_no_kpi, gr_bh_id,
    kn_product_id as product_id,
    kn_product_ctg_id as product_ctg_id,
    kn_product_tmpl_id as product_tmpl_id,
    kn_smhcsid as smhcsid,
    pr_product_id, pr_product_ctg_id, pr_product_tmpl_id, pr_smhcsid,
    hh_product_id, hh_product_ctg_id, hh_product_tmpl_id, hh_smhcsid,
    thv_product_id, thv_product_ctg_id, thv_product_tmpl_id, thv_smhcsid,
    sci_product_id, sci_product_ctg_id, sci_product_tmpl_id, sci_smhcsid
from unioned
), combined as (
    select * from __dbt__cte__int_stps_product_map
),

-- Backfill thủ công (xem seeds/seeds.yml: stag_product_backfill_sandbox) cho ~9.209 sản phẩm brand EHC
-- bị int_stps_product_map loại khỏi output trên target new_product vì thiếu dòng brand_etl=1 (kn) tương
-- ứng trong public.product_product của new_product (gap đồng bộ ERP, xem knowledge.md). Anti-join theo
-- product_id: một khi new_product được đồng bộ đủ, dòng thật từ combined sẽ tự thắng, dòng backfill này
-- tự động không còn được chọn -> không sợ trùng/đè dữ liệu thật.
backfill as (
    select b.*
    from "new_product"."public"."stag_product_backfill_sandbox" b
    where b.product_id not in (
        select product_id from combined where product_id is not null
    )
),

unioned as (
    -- group_id::text: combined.group_id là integer (xem int_stps_base.sql: pimp.group_id::int), còn
    -- backfill.group_id đã là varchar (seed) -> ép kiểu cho khớp trước khi union all.
    select
        smhcsid, product_id, his_service_type, surgery_type, product_category,
        product_category_paris, product_category_new, default_code, product,
        list_price, group_id::text as group_id, kpi_point, kpi_point_num, product_id_kn,
        product_ctg_id, is_main_service, uom_id, uom, is_no_kpi, kdtc_product_ctg_id,
        create_date, write_date, is_vip, kpi_first_time, gr_bh_id, qty_service,
        pr_product_id, hh_product_id, sci_product_id, thv_product_id,
        product_tmpl_id, pr_product_tmpl_id, hh_product_tmpl_id, sci_product_tmpl_id, thv_product_tmpl_id,
        pr_product_ctg_id, hh_product_ctg_id, sci_product_ctg_id, thv_product_ctg_id,
        pr_smhcsid, hh_smhcsid, sci_smhcsid, thv_smhcsid
    from combined
    union all
    select
        smhcsid, product_id, his_service_type, surgery_type, product_category,
        product_category_paris, product_category_new, default_code, product,
        list_price, group_id, kpi_point, kpi_point_num, product_id_kn,
        product_ctg_id, is_main_service, uom_id, uom, is_no_kpi, kdtc_product_ctg_id,
        create_date, write_date, is_vip, kpi_first_time, gr_bh_id, qty_service,
        pr_product_id, hh_product_id, sci_product_id, thv_product_id,
        product_tmpl_id, pr_product_tmpl_id, hh_product_tmpl_id, sci_product_tmpl_id, thv_product_tmpl_id,
        pr_product_ctg_id, hh_product_ctg_id, sci_product_ctg_id, thv_product_ctg_id,
        pr_smhcsid, hh_smhcsid, sci_smhcsid, thv_smhcsid
    from backfill
)

select
    unioned.smhcsid,
    unioned.product_id,
    -- NULLIF(..,'') trên mọi cột varchar: bảng gốc do Python nạp qua df.to_csv() -> COPY ... CSV,
    -- và COPY CSV mặc định coi field rỗng KHÔNG quote là NULL (không phải chuỗi rỗng ''). TRIM()/regex
    -- ở đây có thể ra '' hợp lệ về SQL nhưng khác với dữ liệu gốc nếu không bù lại. Xem knowledge.md.
    -- Áp dụng luôn cho nhánh backfill (vô hại, đã sạch từ seed) để giữ 1 logic chung cho cả 2 nguồn.
    nullif(unioned.his_service_type, '') as his_service_type,
    nullif(unioned.surgery_type, '') as surgery_type,
    nullif(unioned.product_category, '') as product_category,
    nullif(unioned.product_category_paris, '') as product_category_paris,
    nullif(unioned.product_category_new, '') as product_category_new,
    nullif(unioned.default_code, '') as default_code,
    nullif(unioned.product, '') as product,
    unioned.list_price,
    nullif(unioned.group_id, '') as group_id,
    unioned.kpi_point,
    unioned.kpi_point_num,
    nullif(unioned.product_id_kn, '') as product_id_kn,
    unioned.product_ctg_id,
    unioned.is_main_service,
    unioned.uom_id,
    nullif(unioned.uom, '') as uom,
    unioned.is_no_kpi,
    unioned.kdtc_product_ctg_id,
    unioned.create_date,
    unioned.write_date,
    unioned.is_vip,
    unioned.kpi_first_time,
    unioned.gr_bh_id,
    unioned.qty_service,
    unioned.pr_product_id,
    unioned.hh_product_id,
    unioned.sci_product_id,
    unioned.thv_product_id,
    unioned.product_tmpl_id,
    unioned.pr_product_tmpl_id,
    unioned.hh_product_tmpl_id,
    unioned.sci_product_tmpl_id,
    unioned.thv_product_tmpl_id,
    unioned.pr_product_ctg_id,
    unioned.hh_product_ctg_id,
    unioned.sci_product_ctg_id,
    unioned.thv_product_ctg_id,
    unioned.pr_smhcsid,
    unioned.hh_smhcsid,
    unioned.sci_smhcsid,
    unioned.thv_smhcsid
from unioned