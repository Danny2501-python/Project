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
), base as (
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