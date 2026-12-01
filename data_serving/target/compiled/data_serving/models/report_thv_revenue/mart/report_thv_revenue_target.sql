-- Báo cáo doanh số theo mẫu người dùng cung cấp (thay cho bản target đơn giản
-- trước đó). Toàn bộ số liệu KHÔNG bao gồm CBNV (loại nhom_nguon_baocao =
-- 'CBNV' khỏi mọi phép tính, đúng ghi chú "Không bao gồm DS CBNV" trên mẫu).
-- Đã verify khớp khá chính xác với mẫu tháng 8 (nghìn đồng):
--   1   Tổng (trừ CBNV)                     5,253,852
--   1.1 Doanh số dịch vụ                    4,385,727
--   1.2 Doanh số nhà thuốc                    868,125
--   2.1 MD gồm nhà thuốc                    4,003,366
--       MD không gồm nhà thuốc              3,319,932 (= MKT Digital+Seeding+Vãng lai)
--       Nhà thuốc (MD, phần còn lại)          683,434 (= nhà thuốc - nhà thuốc ML)
--   2.2 Nguồn cơ sở                         1,250,486 (= ĐTKD-MGM+Loyalty+38PM+Khác+Nhà thuốc ML)
--       Nhà thuốc (ML)                        184,691
-- LƯU Ý: "Nhà thuốc (MD)"/"Nhà thuốc (ML)" ở đây tính theo CÔNG THỨC PHẦN DƯ
-- (nhà thuốc - nhà thuốc ML = nhà thuốc MD), độc lập với việc bảng chi tiết
-- report_thv_revenue đang để NULL cho các dòng nhà thuốc không rõ nguồn — ở
-- báo cáo tổng hợp này các dòng NULL đó vẫn rơi vào "Nhà thuốc (MD)" (phần
-- dư), giống đúng cách mẫu tính (chỉ có 2 rổ MD/ML cho nhà thuốc, không có ô
-- "không rõ nguồn" riêng).
-- "Khác" = nhóm MO (dịch vụ) — hiện các tháng có dữ liệu đều ra 0, khớp mẫu.
-- "38PM" = nhóm PK38 (dịch vụ).
-- Target: chỉ 4 dòng có target thật (tong/md_gom_nt/md_khong_nt/dtkd_mgm/
-- loyalty/nguon_co_so theo rtr_target); các dòng chi tiết còn lại (MKT
-- Digital/Seeding/Vãng lai/Nhà thuốc MD/38PM/Khác/Nhà thuốc ML) không có
-- target riêng trong kế hoạch gốc -> để NULL, giống mẫu (ô trống).

with  __dbt__cte__rtr_nhom_nguoigioithieu as (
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
),  __dbt__cte__rtr_target_latest as (
-- Lấy bản target ĐANG HIỆU LỰC theo từng (ngay_dau_thang, chi_tieu) từ seed
-- rtr_target (giữ đầy đủ lịch sử các lần đổi target). Khi target thay đổi:
-- thêm 1 dòng mới active=true, đồng thời sửa dòng active=true cũ (cùng
-- ngay_dau_thang+chi_tieu) thành active=false — không xoá dòng cũ.
-- Nếu lỡ có >1 dòng active=true cùng (ngay_dau_thang, chi_tieu) (nhập sai,
-- quên tắt active dòng cũ) thì ưu tiên ngay_cap_nhat mới nhất, không lỗi.

with active_rows as (
    select * from "new_product"."public"."rtr_target"
    where active = true
),

ranked as (
    select
        *,
        row_number() over (
            partition by ngay_dau_thang, chi_tieu
            order by ngay_cap_nhat desc
        ) as rn
    from active_rows
)

select ngay_dau_thang, chi_tieu, target, ngay_cap_nhat
from ranked
where rn = 1
), combine as (
    select * from __dbt__cte__rtr_combine
),

cb as (
    -- loại CBNV khỏi toàn bộ báo cáo này theo đúng mẫu
    select * from combine
    where coalesce(nhom_nguon_baocao, '') <> 'CBNV'
),

cbnv_total as (
    -- riêng dòng "3" lấy TỪ combine (chưa loại CBNV) chỉ phần CBNV, cả dịch
    -- vụ lẫn nhà thuốc, đối lập với cb (đã loại CBNV) dùng cho mọi dòng khác.
    select
        date_trunc('month', invoicedate)::date as ngay_dau_thang,
        sum(sotienphieu) as cbnv
    from combine
    where nhom_nguon_baocao = 'CBNV'
    group by 1
),

m as (
    select
        date_trunc('month', invoicedate)::date as ngay_dau_thang,
        sum(sotienphieu) as tong,
        sum(sotienphieu) filter (where nguon_doanh_thu = 'dich_vu') as dich_vu,
        sum(sotienphieu) filter (where nguon_doanh_thu = 'nha_thuoc') as nha_thuoc,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_nguon_baocao = 'MD'
        ) as mkt_digital,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_nguon_baocao = 'MD_Seeding'
        ) as seeding,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_nguon_baocao = 'VL'
        ) as vang_lai,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_md_ml_baocao = 'MD'
        ) as md_khong_nt,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'nha_thuoc' and nhom_md_ml_baocao = 'ML'
        ) as nha_thuoc_ml,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_nguon_baocao = 'ĐTKD - MGM'
        ) as dtkd_mgm,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_nguon_baocao = 'Loyalty'
        ) as loyalty,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_nguon_baocao = 'PK38'
        ) as pk38,
        sum(sotienphieu) filter (
            where nguon_doanh_thu = 'dich_vu' and nhom_nguon_baocao = 'MO'
        ) as khac
    from cb
    group by 1
),

m2 as (
    select
        *,
        coalesce(nha_thuoc, 0) - coalesce(nha_thuoc_ml, 0) as nha_thuoc_md,
        coalesce(md_khong_nt, 0) + (coalesce(nha_thuoc, 0) - coalesce(nha_thuoc_ml, 0)) as md_gom_nt,
        coalesce(dtkd_mgm, 0) + coalesce(loyalty, 0) + coalesce(pk38, 0) + coalesce(khac, 0) + coalesce(nha_thuoc_ml, 0) as nguon_co_so
    from m
),

target_by_month as (
    select
        ngay_dau_thang,
        max(target) filter (where chi_tieu = 'ds') as t_tong,
        max(target) filter (where chi_tieu = 'md') as t_md,
        sum(target) filter (where chi_tieu in ('dtkd', 'mgm')) as t_dtkd_mgm,
        max(target) filter (where chi_tieu = 'loyalty') as t_loyalty,
        max(target) filter (where chi_tieu = 'ml') as t_nguon_co_so
    from __dbt__cte__rtr_target_latest
    group by 1
),

rows as (
    select m2.ngay_dau_thang, 1  as thu_tu, '1'   as stt, 1 as cap, 'Doanh số Nội soi tiêu hóa Việt'         as noi_dung, t.t_tong        as chi_tieu, m2.tong          as doanh_so_thuc_te, 'Không bao gồm DS CBNV' as ghi_chu from m2 join target_by_month t using (ngay_dau_thang)
    union all select m2.ngay_dau_thang, 2,  '1.1', 2, 'Doanh số dịch vụ',                                    null,            m2.dich_vu,       null from m2
    union all select m2.ngay_dau_thang, 3,  '1.2', 2, 'Doanh số bán SP (nhà thuốc)',                         null,            m2.nha_thuoc,     null from m2
    union all select m2.ngay_dau_thang, 4,  '2',   1, 'Doanh số theo Nguồn',                                 t.t_tong,        m2.tong,          'Không bao gồm DS CBNV' from m2 join target_by_month t using (ngay_dau_thang)
    union all select m2.ngay_dau_thang, 5,  '2.1', 2, 'Nguồn MKT (MD)_gồm nhà thuốc',                        t.t_md,          m2.md_gom_nt,     null from m2 join target_by_month t using (ngay_dau_thang)
    union all select m2.ngay_dau_thang, 6,  '2.1.1',   3, 'Nguồn MKT (MD)_không gồm nhà thuốc',              t.t_md,          m2.md_khong_nt,   null from m2 join target_by_month t using (ngay_dau_thang)
    union all select m2.ngay_dau_thang, 7,  '2.1.1.1', 4, 'MKT Digital',                                     null,            m2.mkt_digital,   null from m2
    union all select m2.ngay_dau_thang, 8,  '2.1.1.2', 4, 'Seeding',                                         null,            m2.seeding,       null from m2
    union all select m2.ngay_dau_thang, 9,  '2.1.1.3', 4, 'Vãng lai',                                        null,            m2.vang_lai,      null from m2
    union all select m2.ngay_dau_thang, 10, '2.1.2',   3, 'Nhà thuốc (MD)',                                  null,            m2.nha_thuoc_md,  null from m2
    union all select m2.ngay_dau_thang, 11, '2.2',     2, 'Nguồn cơ sở',                                     t.t_nguon_co_so, m2.nguon_co_so,   null from m2 join target_by_month t using (ngay_dau_thang)
    union all select m2.ngay_dau_thang, 12, '2.2.1',   3, 'ĐTKD - MGM',                                      t.t_dtkd_mgm,    m2.dtkd_mgm,      null from m2 join target_by_month t using (ngay_dau_thang)
    union all select m2.ngay_dau_thang, 13, '2.2.2',   3, 'Loyalty',                                         t.t_loyalty,     m2.loyalty,       null from m2 join target_by_month t using (ngay_dau_thang)
    union all select m2.ngay_dau_thang, 14, '2.2.3',   3, '38PM',                                            null,            m2.pk38,          null from m2
    union all select m2.ngay_dau_thang, 15, '2.2.4',   3, 'Khác',                                            null,            m2.khac,          null from m2
    union all select m2.ngay_dau_thang, 16, '2.2.5',   3, 'Nhà thuốc (ML)',                                  null,            m2.nha_thuoc_ml,  null from m2
    union all select ngay_dau_thang,     17, '3',      1, 'Doanh số nguồn đối ngoại, CBNV',                  null,            cbnv,             null from cbnv_total
),

grand_total as (
    select ngay_dau_thang, doanh_so_thuc_te as tong_thang
    from rows
    where thu_tu = 1
)

select
    rows.ngay_dau_thang,
    rows.stt,
    rows.cap,
    rows.noi_dung,
    rows.chi_tieu::bigint as chi_tieu,
    rows.doanh_so_thuc_te,
    -- Để dạng tỉ lệ (0-1), KHÔNG nhân 100 -> tool hiển thị tự format %.
    round((rows.doanh_so_thuc_te::numeric / nullif(rows.chi_tieu, 0)), 4) as pct_hoan_thanh,
    -- Dòng "3" (CBNV) là 1 tổng độc lập, không nằm trong tong_thang (đã trừ
    -- CBNV) -> tự so với chính nó, luôn ra 100%.
    case
        when rows.stt = '3' then 1.0
        else round((rows.doanh_so_thuc_te::numeric / nullif(gt.tong_thang::numeric, 0)), 4)
    end as ty_le_dong_gop,
    rows.ghi_chu
from rows
join grand_total gt using (ngay_dau_thang)
order by rows.ngay_dau_thang, rows.thu_tu