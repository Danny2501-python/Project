with __dbt__cte__rtr_nhom_nguoigioithieu as (
-- Dimension: người giới thiệu (THV) + nhóm hoa hồng native (join qua
-- dm_hoahongnguoigioithieu_nguoigioithieuid) + nhóm nguồn báo cáo / nhóm MD-ML
-- suy ra bằng rule tên. Tách riêng model này để rtr_ehc_payment_service và
-- rtr_ehc_payment_medicine cùng dùng chung 1 chỗ, không lặp code.
--
-- Rule nhom_nguon_baocao theo nguoigioithieuname (THỨ TỰ ƯU TIÊN quan trọng,
-- không đổi):
-- 0. Ngoại lệ chỉ định riêng theo nguoigioithieuid (ưu tiên cao nhất):
--    85 "ML-Display/Tiktok/Facebook..." -> MD  (tên/nhóm native chứa "ML"
--       nhưng xếp MD theo yêu cầu, khớp dữ liệu mapping tay cũ)
--    45 "N - Đối ngoại"                 -> CBNV
--    39 "MO - Trade"                    -> MO  (nhóm báo cáo MỚI, ngoài 7
--       nhóm gốc — xem cảnh báo nhom_md_ml_baocao bên dưới)
-- 1. chứa "38"                                                  -> PK38
-- 2. chứa "CBNV" NHƯNG KHÔNG chứa "CTV"                          -> CBNV
--    (vd "N - CBNV", "N - Người nhà CBNV"; còn "CTV - CBNV nội bộ
--    giới thiệu" có cả "CTV" nên rơi xuống rule 7 -> ĐTKD - MGM)
-- 3. "Khách hàng cũ quay lại (loyalty)" / "ML- Campaign Loyalty" -> Loyalty
-- 4. "MD - Phát triển cộng đồng"                                 -> MD_Seeding
-- 5. chứa "Vãng lai"                                             -> VL
-- 6. chứa "MD"                                                   -> MD
-- 7. chứa "CTV" hoặc "Khách hàng giới thiệu khách hàng",
--    trừ chứa "CTV-MD"/"CTV-ML"                                   -> ĐTKD - MGM
-- 8. (fallback) không phải CTV-MD/CTV-ML, và nhóm native
--    (dm_hoahongnguoigioithieu_nguoigioithieuname) không chứa "MD"/"ML"
--                                                                   -> ĐTKD - MGM
-- Không khớp rule nào -> nhom_nguon_baocao NULL.
--
-- nhom_md_ml_baocao suy từ nhom_nguon_baocao (khớp 100% dữ liệu mapping tay
-- cũ): CBNV->CBNV, {MD,MD_Seeding,VL}->MD, {PK38,ĐTKD-MGM,Loyalty}->ML.

with ng as (
    select * from "new_product"."public"."ehc_tb_nguoigioithieu_thv"
),

hh as (
    select * from "new_product"."public"."ehc_tb_dm_hoahongnguoigioithieu_nguoigioithieu_thv"
),

base as (
    select
        ng.nguoigioithieuid,
        ng.nguoigioithieuname,
        ng.nguoigioithieuremark,
        ng.nguoigioithieuaddress,
        hh.dm_hoahongnguoigioithieu_nguoigioithieuid,
        hh.dm_hoahongnguoigioithieu_nguoigioithieuname,
        case
            when ng.nguoigioithieuid = 85 then 'MD'
            when ng.nguoigioithieuid = 45 then 'CBNV'
            when ng.nguoigioithieuid = 39 then 'MO'
            when ng.nguoigioithieuname ilike '%38%' then 'PK38'
            when ng.nguoigioithieuname ilike '%CBNV%' and ng.nguoigioithieuname not ilike '%CTV%' then 'CBNV'
            when ng.nguoigioithieuname ilike '%Khách hàng cũ quay lại (loyalty)%'
              or ng.nguoigioithieuname ilike '%ML- Campaign Loyalty%' then 'Loyalty'
            when ng.nguoigioithieuname ilike '%MD - Phát triển cộng đồng%' then 'MD_Seeding'
            when ng.nguoigioithieuname ilike '%Vãng lai%' then 'VL'
            when ng.nguoigioithieuname ilike '%MD%' then 'MD'
            when (ng.nguoigioithieuname ilike '%CTV%' or ng.nguoigioithieuname ilike '%Khách hàng giới thiệu khách hàng%')
                 and ng.nguoigioithieuname not ilike '%CTV-MD%'
                 and ng.nguoigioithieuname not ilike '%CTV-ML%'
                 then 'ĐTKD - MGM'
            when ng.nguoigioithieuname not ilike '%CTV-MD%'
                 and ng.nguoigioithieuname not ilike '%CTV-ML%'
                 and coalesce(hh.dm_hoahongnguoigioithieu_nguoigioithieuname, '') not ilike '%MD%'
                 and coalesce(hh.dm_hoahongnguoigioithieu_nguoigioithieuname, '') not ilike '%ML%'
                 then 'ĐTKD - MGM'
            else null
        end as nhom_nguon_baocao
    from ng
    left join hh on ng.dm_hoahongnguoigioithieu_nguoigioithieuid = hh.dm_hoahongnguoigioithieu_nguoigioithieuid
)

select
    base.*,
    case
        when base.nhom_nguon_baocao = 'CBNV' then 'CBNV'
        when base.nhom_nguon_baocao = 'MO' then 'MO'  -- tạm để riêng, chưa gộp MD/ML
        when base.nhom_nguon_baocao in ('MD', 'MD_Seeding', 'VL') then 'MD'
        when base.nhom_nguon_baocao in ('PK38', 'ĐTKD - MGM', 'Loyalty') then 'ML'
        else null
    end as nhom_md_ml_baocao
from base
),  __dbt__cte__rtr_ehc_payment_service as (
with ds as (
    select
    etn.nguoigioithieuid,
etn.nguoigioithieuname source_ehc, ---nguồn khách hàng
etp.id_booking,
date(iv.invoicedate) invoicedate , --ngày thanh toán
case
	when (dm_invoice_typeid = 4 or dm_invoice_typeid = 2)
Then -sotienphieu else sotienphieu end as
sotienphieu,
invoiceremark,
---invoicedate,
Case when dm_invoice_typeid = 1 Then 'Phiếu thu'
when dm_invoice_typeid = 2 Then 'Hoàn tiền'
when dm_invoice_typeid = 3 Then 'Tạm ứng'
when dm_invoice_typeid = 4 Then 'Hoàn ứng'
when dm_invoice_typeid = 5 Then 'Miễn giảm'
when dm_invoice_typeid = 6 Then 'Thu 0đ'
when dm_invoice_typeid = 7 Then 'Chi BHYT'
else 'Chưa rõ' end as loaiphieu,
concat(invoicegroupcode,'/',invoicestt) as sophieu,
etp.patientphone ,
etp.patientname ,
iv.patientrecordid,
etn.nguoigioithieuremark,
etn.nguoigioithieuaddress,
ngg.dm_hoahongnguoigioithieu_nguoigioithieuid,
ngg.dm_hoahongnguoigioithieu_nguoigioithieuname,
ngg.nhom_nguon_baocao as nhom_nguon_baocao_ehc,
ngg.nhom_md_ml_baocao as nhom_md_ml_baocao_ehc
from "new_product"."public"."ehc_tb_invoice_thv" iv
left join "new_product"."public"."ehc_tb_patientrecord_thv" etp
on iv.patientrecordid = etp.patientrecordid
left join "new_product"."public"."ehc_tb_nguoigioithieu_thv" etn
 on etp.nguoigioithieuid =etn.nguoigioithieuid
left join __dbt__cte__rtr_nhom_nguoigioithieu ngg
 on etn.nguoigioithieuid = ngg.nguoigioithieuid
where
  huyphieu_status = 0
--and  etp.id_booking ='BOOK-260717-00038'
--and date(iv.invoicedate) between '20260601' and '20260630'
)
select * from ds
),  __dbt__cte__rtr_ehc_payment_medicine as (
-- Doanh thu nhà thuốc (THV), cột đặt tên tương ứng với rtr_ehc_payment_service
-- (source_ehc/id_booking/invoicedate/sotienphieu/invoiceremark/loaiphieu/sophieu/
-- patientphone/patientname/patientrecordid) để 2 model có thể union/so sánh sau
-- này. loaiphieu chỉ có 1 giá trị thật (type=1) — theo đúng cách cũ của
-- view_thuchi1 cho nhánh tb_invoicemedicine, không có logic đảo dấu hoàn
-- tiền/hoàn ứng như bên invoice chính (chưa xác nhận nhà thuốc có phát sinh
-- loại phiếu hoàn/huỷ khác type=1 hay không).
--
-- patientname ở đây lấy từ ehc_tb_medicinebill_thv.khachlename (tên khách mua
-- thuốc), KHÔNG phải ehc_tb_patientrecord_thv.patientname như bên service —
-- join qua medicinebillid (1-1, an toàn), không dùng patientrecordid vì 1
-- patientrecordid có thể ứng nhiều dòng medicinebill (fan-out).
--
-- nhom_nguon_baocao_ehc/nhom_md_ml_baocao_ehc lấy từ model dùng chung
-- rtr_nhom_nguoigioithieu (cùng rule với rtr_ehc_payment_service, không lặp
-- code CASE ở đây nữa). Hậu tố "_ehc" vì đây là nhóm tính riêng theo dữ liệu
-- EHC — bản cuối cùng (có đối chiếu ERP) nằm ở rtr_combine, cột không có hậu tố.
--
-- FALLBACK người giới thiệu khi ehc_tb_invoicemedicine_thv.patientrecordid = 0
-- (lỗi liên kết ở nguồn — xác nhận qua vd BÙI THỊ HẰNG NGA/BÙI TUẤN MẠNH...:
-- có hồ sơ bệnh nhân + người giới thiệu hợp lệ ở chỗ khác, nhưng riêng phiếu
-- này không được gán patientrecordid). Áp dụng 2 tầng, chỉ nhận khi KHÔNG mơ
-- hồ (unique candidate) — thà để NULL còn hơn gán nhầm referrer:
--   1. Khớp tên (khachlename) + số điện thoại (khachle_phone = patientphone)
--      với ehc_tb_patientrecord_thv, ra đúng 1 nguoigioithieuid.
--   2. Không có số điện thoại (hoặc không khớp) -> khớp theo tên, CHỈ nhận
--      nếu mọi hồ sơ trùng tên đều cùng 1 nguoigioithieuid (nhiều người
--      trùng tên — vd "NGUYỄN THỊ HUYỀN" có tới 9 người giới thiệu khác nhau
--      — sẽ bị bỏ qua, không đoán).
-- Verify: giải quyết được 30/50 dòng "không nguồn" của tháng 8 theo cách này.

with base as (
    select
        i.invoicemedicineid,
        i.medicinebillid,
        i.patientrecordid,
        i.sotienphieu,
        i.invoicemedicinedate,
        i.invoicemedicineremark,
        i.invoicemedicinegroupcode,
        i.invoicemedicinestt,
        i.dm_invoice_typeid,
        mb.khachlename,
        nullif(mb.khachle_phone, '') as khachle_phone
    from "new_product"."public"."ehc_tb_invoicemedicine_thv" i
    left join "new_product"."public"."ehc_tb_medicinebill_thv" mb
           on mb.medicinebillid = i.medicinebillid
    where i.huyphieu_status = 0
),

pr_direct as (
    select
        base.invoicemedicineid,
        pr.nguoigioithieuid,
        pr.id_booking,
        pr.patientphone
    from base
    left join "new_product"."public"."ehc_tb_patientrecord_thv" pr
           on pr.patientrecordid = base.patientrecordid
),

need_fallback as (
    select base.invoicemedicineid, base.khachlename, base.khachle_phone
    from base
    join pr_direct on pr_direct.invoicemedicineid = base.invoicemedicineid
    where pr_direct.nguoigioithieuid is null
),

phone_match_dedup as (
    select invoicemedicineid, min(nguoigioithieuid) as nguoigioithieuid, count(distinct nguoigioithieuid) as n_candidate
    from (
        select nf.invoicemedicineid, pr.nguoigioithieuid
        from need_fallback nf
        join "new_product"."public"."ehc_tb_patientrecord_thv" pr
               on pr.patientname = nf.khachlename
              and pr.patientphone = nf.khachle_phone
        where nf.khachle_phone is not null
        group by nf.invoicemedicineid, pr.nguoigioithieuid
    ) t
    group by invoicemedicineid
),

name_match_dedup as (
    select invoicemedicineid, min(nguoigioithieuid) as nguoigioithieuid, count(distinct nguoigioithieuid) as n_candidate
    from (
        select nf.invoicemedicineid, pr.nguoigioithieuid
        from need_fallback nf
        join "new_product"."public"."ehc_tb_patientrecord_thv" pr
               on pr.patientname = nf.khachlename
        group by nf.invoicemedicineid, pr.nguoigioithieuid
    ) t
    group by invoicemedicineid
),

resolved as (
    select
        pr_direct.invoicemedicineid,
        coalesce(
            pr_direct.nguoigioithieuid,
            case when pmd.n_candidate = 1 then pmd.nguoigioithieuid end,
            case when nmd.n_candidate = 1 then nmd.nguoigioithieuid end
        ) as nguoigioithieuid,
        pr_direct.id_booking,
        pr_direct.patientphone
    from pr_direct
    left join phone_match_dedup pmd on pmd.invoicemedicineid = pr_direct.invoicemedicineid
    left join name_match_dedup nmd on nmd.invoicemedicineid = pr_direct.invoicemedicineid
),

a as (
    select
        resolved.nguoigioithieuid,
        ng.nguoigioithieuname as source_ehc,
        resolved.id_booking,
        date(base.invoicemedicinedate) as invoicedate,
        base.sotienphieu,
        base.invoicemedicineremark as invoiceremark,
        case base.dm_invoice_typeid
            when 1 then 'Thu tiền nhà thuốc'
            else 'Chưa xác định'
        end as loaiphieu,
        concat(base.invoicemedicinegroupcode, '/', base.invoicemedicinestt) as sophieu,
        resolved.patientphone,
        base.khachlename as patientname,
        base.patientrecordid,
        ng.nguoigioithieuremark,
        ng.nguoigioithieuaddress,
        ngg.dm_hoahongnguoigioithieu_nguoigioithieuid,
        ngg.dm_hoahongnguoigioithieu_nguoigioithieuname,
        ngg.nhom_nguon_baocao as nhom_nguon_baocao_ehc,
        ngg.nhom_md_ml_baocao as nhom_md_ml_baocao_ehc
    from base
    join resolved on resolved.invoicemedicineid = base.invoicemedicineid
    left join "new_product"."public"."ehc_tb_nguoigioithieu_thv" ng
           on ng.nguoigioithieuid = resolved.nguoigioithieuid
    left join __dbt__cte__rtr_nhom_nguoigioithieu ngg
           on ng.nguoigioithieuid = ngg.nguoigioithieuid
)
select * from a
),  __dbt__cte__rtr_lead as (
-- Lead/booking CRM (THV, brand_etl = 8) — dùng để lấy nguồn booking trên ERP
-- theo lead_booking (map với id_booking bên EHC qua rtr_ehc_payment_service/
-- medicine). Base giống hệt tso_lead.sql của report_thv_sale_online.
--
-- old_source_name/new_source_name lấy qua m_utm_source_old_new_map
-- (brand_etl = 8, đã xác nhận có dữ liệu — xem models/master_data):
--   - old_source_id (map) join source_id (crm_lead)      -> 1-1, an toàn
--   - new_source_id (map) join new_source_id (crm_lead)  -> new_source_id
--     KHÔNG unique trong map (nhiều old gộp về 1 new, xem comment gốc của
--     m_utm_source_old_new_map) nên phải dedup (distinct new_source_id,
--     new_source_name) trước khi join, tránh fan-out. Đã verify: mỗi
--     new_source_id chỉ ứng đúng 1 new_source_name (brand_etl = 8).

with lead as (
    select
        id,
        name lead_booking,
        create_uid,
        source_id,
        new_source_id,
        date(create_date + '7 hour') create_date,
        date(arrival_date + '7 hour') arrival_date,
        date(booking_date + '7 hour') booking_date,
        create_by_department,
        type_data_partner,
        overseas_vietnamese,
        code_customer,
        contact_name,
        phone,
        ticket_id,
        stage_id,
        company_id,
        state_id,
        type,
        type_crm_id,
        customer_come,
        reason_cancel_booking
    from "new_product"."public"."crm_lead"
    where brand_etl = 8 and active = true
),

utm_map as (
    select *
    from "new_product"."public"."m_utm_source_old_new_map"
    where brand_etl = 8
),

old_map as (
    select distinct old_source_id, old_source_name
    from utm_map
),

new_map as (
    select distinct new_source_id, new_source_name
    from utm_map
)

select
    lead.*,
    old_map.old_source_name,
    new_map.new_source_name
from lead
left join old_map on old_map.old_source_id = lead.source_id
left join new_map on new_map.new_source_id = lead.new_source_id
),  __dbt__cte__rtr_combine as (
-- Gộp doanh thu dịch vụ (rtr_ehc_payment_service) và doanh thu nhà thuốc
-- (rtr_ehc_payment_medicine) thành 1 bảng phân tích, giống cách
-- report_thv_sale_online/report_hh_sale_online gộp qua tso_combine/hso_combine.
-- 2 model nguồn đã được thiết kế cùng 1 bộ cột (17 cột, cùng tên/thứ tự) nên
-- union all trực tiếp được, không cần map lại cột.
--
-- Sau union, join thêm rtr_lead (booking bên ERP/CRM) theo id_booking =
-- lead_booking để lấy nguồn ERP (erp_old_source_name/erp_new_source_name, từ
-- crm_lead + m_utm_source_old_new_map). Join an toàn, không fan-out:
-- id_booking luôn dạng "BOOK-..." và trong rtr_lead (brand_etl=8) các dòng
-- dạng "BOOK-..." không trùng mã nào cả.
--
-- nguon_ehc/nguon_erp/nguon_sau_mapping: 3 cột so sánh trực quan. Đối chiếu
-- ERP CHỈ áp dụng cho nguon_doanh_thu = 'dich_vu' — nhà thuốc (nha_thuoc)
-- không map sang crm_lead/m_utm_source_old_new_map.
--
-- Nhà thuốc dùng rule riêng cho nhom_nguon_baocao/nhom_md_ml_baocao (khác
-- dich_vu): CÓ nguồn (nguon_ehc/dm_hoahongnguoigioithieu_nguoigioithieuname
-- khác NULL, bất kể là PK38/ĐTKD-MGM/Loyalty/CBNV/VL/MD gì) -> gom hết vào
-- MD. KHÔNG có nguồn nào cả -> giữ NULL, không đoán (đã thử mặc định VL/MD
-- cho trường hợp này nhưng đối chiếu danh sách MD thật của người dùng thì
-- sai — xem lịch sử sửa bên dưới).
--
-- Với dich_vu, nguon_sau_mapping so khớp text erp_old_source_name với
-- dm_hoahongnguoigioithieu_nguoigioithieuname (nhóm người giới thiệu native
-- bên EHC, của CHÍNH dòng đó) — 2 cột này cùng gốc vocab (old_source_name chỉ
-- thêm tiền tố "DG - " ở nhiều dòng, còn lại viết y hệt), nên contains-match
-- đáng tin hơn nhiều so với so khớp thẳng erp_new_source_name (vocab hoàn
-- toàn khác: "Facebook", "Partner_CTV (Cộng tác viên KD)"...).
--   - Khớp (chứa nhau)  -> lấy dm_hoahongnguoigioithieu_nguoigioithieuname
--     (tin EHC, vì bản chất đang nói cùng 1 nguồn).
--   - Không khớp        -> lấy erp_new_source_name (ERP đúng hơn EHC ở đây,
--     xem ví dụ BOOK-260829-00015: EHC ghi "Khách hàng cũ quay lại (loyalty)"
--     nhưng ERP old/new đều chỉ ra Facebook — đã xác nhận với người dùng
--     booking này tính vào nhóm MD).
--   - Không có gì để so (không có booking bên ERP) -> rơi về source_ehc.
--
-- nhom_nguon_baocao/nhom_md_ml_baocao (bản chốt): nguon_sau_mapping đổi nguồn
-- thì nhóm tính theo tên người giới thiệu EHC (nhom_nguon_baocao_ehc/
-- nhom_md_ml_baocao_ehc — vẫn giữ trong bảng, hậu tố "_ehc") không còn đúng
-- nữa cho các dòng lệch — phải map lại theo đúng vocab ERP.
--   - Dòng khớp EHC/không có ERP: giữ nguyên nhom_nguon_baocao_ehc/
--     nhom_md_ml_baocao_ehc cũ (đã đúng).
--   - Dòng lệch (dùng ERP): map qua erp_map bên dưới (18 giá trị
--     erp_new_source_name distinct, brand_etl=8, đối chiếu theo đúng nghĩa
--     với 8 nhóm báo cáo đã có — vd Facebook/Hotline/Tiktok/Youtube/Zalo/
--     Google_Ads/Google_SEO/QR_Event -> MD; Community_Group -> MD_Seeding;
--     Partner_CTV/Partner_B2B/Referral_Customer/Referral_Staff -> ĐTKD-MGM;
--     Return_Customer -> Loyalty; Walk_In -> VL; K_CBNV/K_Đối ngoại/
--     K_Người nhà CBNV -> CBNV). Partner_B2B và QR_Event chưa có tiền lệ dữ
--     liệu cũ để đối chiếu — map theo suy đoán hợp lý nhất, CẦN NGƯỜI DÙNG
--     XÁC NHẬN LẠI nếu 2 giá trị này xuất hiện nhiều.

with combine as (
    select
        'dich_vu' as nguon_doanh_thu,
        *
    from __dbt__cte__rtr_ehc_payment_service

    union all

    select
        'nha_thuoc' as nguon_doanh_thu,
        *
    from __dbt__cte__rtr_ehc_payment_medicine
),

lead as (
    select * from __dbt__cte__rtr_lead
),

joined as (
    select
        combine.*,
        lead.source_id as erp_old_source_id,
        lead.old_source_name as erp_old_source_name,
        lead.new_source_id as erp_new_source_id,
        lead.new_source_name as erp_new_source_name
    from combine
    left join lead on lead.lead_booking = combine.id_booking
),

matched as (
    select
        joined.*,
        (
            joined.erp_old_source_name ilike '%' || joined.dm_hoahongnguoigioithieu_nguoigioithieuname || '%'
            or joined.dm_hoahongnguoigioithieu_nguoigioithieuname ilike '%' || joined.erp_old_source_name || '%'
        ) as ehc_khop_erp_old
    from joined
),

erp_map (erp_new_source_name, nhom_nguon_baocao_erp) as (
    values
    ('Facebook', 'MD'),
    ('Google_Ads', 'MD'),
    ('Google_SEO', 'MD'),
    ('Hotline', 'MD'),
    ('Tiktok', 'MD'),
    ('Youtube', 'MD'),
    ('Zalo', 'MD'),
    ('QR_Event', 'MD'),
    ('Community_Group', 'MD_Seeding'),
    ('K_CBNV', 'CBNV'),
    ('K_Đối ngoại', 'CBNV'),
    ('K_Người nhà CBNV', 'CBNV'),
    ('Partner_CTV (Cộng tác viên KD)', 'ĐTKD - MGM'),
    ('Partner_B2B (Đối tác B2B)', 'ĐTKD - MGM'),
    (E'Referral_Customer\n(KH giới thiệu KH)', 'ĐTKD - MGM'),
    (E'Referral_Staff \n(CBNV giới thiệu KH)', 'ĐTKD - MGM'),
    (E'Return_Customer\n(KH cũ quay lại)', 'Loyalty'),
    ('Walk_In (Vãng lai)', 'VL')
),

grouped as (
    select
        matched.*,
        -- 3 cột để so sánh trực quan: nguồn EHC (native) / nguồn ERP (mới) /
        -- nguồn sau khi mapping. Vẫn tính đủ để tham khảo, nhưng KHÔNG dùng
        -- để suy ra nhom_nguon_baocao/nhom_md_ml_baocao nữa (xem ghi chú dưới).
        matched.dm_hoahongnguoigioithieu_nguoigioithieuname as nguon_ehc,
        matched.erp_new_source_name as nguon_erp,
        case
            when matched.nguon_doanh_thu <> 'dich_vu' then matched.source_ehc
            when matched.ehc_khop_erp_old then matched.dm_hoahongnguoigioithieu_nguoigioithieuname
            else coalesce(matched.erp_new_source_name, matched.source_ehc)
        end as nguon_sau_mapping,
        -- TẠM THỜI (theo yêu cầu) bỏ qua tầng đối chiếu ERP, chỉ tính tới
        -- tầng EHC cho CẢ dich_vu lẫn nha_thuoc — dùng thẳng
        -- nhom_nguon_baocao_ehc/nhom_md_ml_baocao_ehc, KHÔNG mặc định MD nữa
        -- khi không có nguồn (kể cả nha_thuoc) — hoàn toàn không có nguồn thì
        -- giữ NULL, giống nguoigioithieu (source_ehc) cũng đang NULL trong
        -- trường hợp này. Muốn bật lại ERP-override cho dich_vu thì xem lịch
        -- sử git (đã revert phần dùng erp_map ở đây).
        matched.nhom_nguon_baocao_ehc as nhom_nguon_baocao_raw,
        matched.nhom_md_ml_baocao_ehc as nhom_md_ml_baocao_raw
    from matched
    left join erp_map on erp_map.erp_new_source_name = matched.erp_new_source_name
)

select
    grouped.*,
    -- Cột tham chiếu cho dễ check: tên người giới thiệu CÁ NHÂN (khác nguon_ehc
    -- là nhóm hoa hồng native) — cùng giá trị source_ehc, đặt tên rõ nghĩa hơn
    -- để đối chiếu trực tiếp với nguoigioithieuname bên EHC.
    grouped.source_ehc as nguoigioithieu,
    -- Nhóm hoa hồng native (cấp trên của nguoigioithieu, vd nhiều người cùng
    -- thuộc "CTV - Hợp tác") — cùng giá trị nguon_ehc, đặt tên rõ nghĩa hơn.
    grouped.dm_hoahongnguoigioithieu_nguoigioithieuname as nhom_nguoigioithieu,
    -- Hoàn toàn không có nguồn (nguon_ehc/nguoigioithieu NULL) -> giữ NULL,
    -- không đoán/mặc định nhóm nào cả (áp dụng cho cả dich_vu và nha_thuoc).
    grouped.nhom_nguon_baocao_raw as nhom_nguon_baocao,
    grouped.nhom_md_ml_baocao_raw as nhom_md_ml_baocao
from grouped
) -- Output cuối của report_thv_revenue: doanh số dịch vụ + nhà thuốc (THV) đã
-- gộp ở stag/rtr_combine, kèm nhóm nguồn báo cáo / nhóm MD-ML. Không cần thêm
-- cột dedup (row_number) như report_thv_sale_online — rtr_combine không có
-- rủi ro fan-out (mỗi dòng int model join 1-1 theo patientrecordid/medicinebillid,
-- không phải join nhiều-nhiều như bên booking/line).

select * from __dbt__cte__rtr_combine