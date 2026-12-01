-- Doanh số khách hàng PTTM (Phòng khám Phẫu thuật thẩm mỹ = roomid 94) —
-- khác với rhh_doanh_so_tpm.sql (theo NHÓM NGUỒN "[TPM]Thuê phòng mổ").
--
-- QUAN TRỌNG: không lọc trực tiếp WHERE roomid = 94, vì:
--   1. 1 khách hàng thực tế (patientcode) có thể có nhiều patientrecordid/
--      booking qua các lần khám khác nhau, mỗi lần phát sinh phiếu ở roomid
--      khác nhau.
--   2. Room của khách nằm ở CẢ 2 chỗ: roomid (của từng phiếu, ehc_tb_invoice)
--      VÀ roomid_kb (của hồ sơ bệnh nhân, ehc_tb_patientrecord) — có khách
--      chỉ dính room qua roomid_kb, không phiếu nào có roomid=94 (đã gặp case
--      này ở rhh_doanh_so_lgbt, room 276 — áp dụng chung rule cho chắc).
--
-- Cách tính (đã verify khớp thực tế tháng 7: 563,740,000/19 dòng, tháng 8:
-- 48,000,000/2 dòng — trước khi thêm điều kiện roomid_kb; PTTM không có case
-- roomid_kb-only nên số không đổi khi thêm điều kiện này):
--   1. Trong TỪNG THÁNG, tìm tập patientcode có ÍT NHẤT 1 phiếu roomid = 94
--      HOẶC roomid_kb = 94.
--   2. Lấy TOÀN BỘ doanh thu TRONG THÁNG ĐÓ của các patientcode đó (mọi
--      phiếu, mọi roomid).
-- Gán theo TỪNG THÁNG riêng (không phải theo lịch sử toàn thời gian).

with  __dbt__cte__rhh_ehc_payment_service as (
-- Doanh thu dịch vụ (HH), gộp doanh thu chính (ds) + khoản cọc (dc), theo
-- code gốc người dùng cung cấp. Model nền dùng chung cho các model tính
-- doanh số cụ thể phía sau (rhh_doanh_so_tpm, rhh_doanh_so_pttm...), không
-- lặp lại code ds/dc ở từng model con.
--
-- ds: doanh thu từ ehc_tb_invoice, loại trừ các invoiceid đã nằm trong
-- ehc_tb_invoicerequest (để không đếm trùng với phần cọc dc).
-- dc: khoản cọc từ ehc_tb_invoicerequest.
--
-- Join nhóm hoa hồng người giới thiệu (dm_hoahongnguoigioithieu_nguoigioithieuname)
-- qua dm_hoahongnguoigioithieu_nguoigioithieuid = ...id (ĐÃ VERIFY: không dùng
-- ...dbid — join theo dbid cho kết quả sai, vd nhóm id=2 ra "Bảo hiểm y tế"
-- thay vì đúng phải là "BP Kinh Doanh").
--
-- roomid lấy theo iv.roomid (ds) / mặc định 0 (dc, vì ehc_tb_invoicerequest
-- không có cột roomid riêng) — phòng của TỪNG PHIẾU. roomid_kb lấy từ
-- ehc_tb_patientrecord — phòng khám gán cho hồ sơ bệnh nhân đó (patientrecordid),
-- không đổi theo từng phiếu như roomid. CHỈ để tham khảo/lọc thô, KHÔNG dùng
-- riêng 1 trong 2 cột để xác định khách thuộc phòng nào — đã verify (case
-- LGBT/room 276) có khách CHỈ xuất hiện qua roomid_kb (không phiếu nào có
-- iv.roomid=276 cả) — phải check CẢ HAI (roomid = X or roomid_kb = X), xem
-- rhh_doanh_so_pttm.sql/rhh_doanh_so_lgbt.sql. Ngoài ra 1 khách (patientcode)
-- có thể có nhiều patientrecordid/booking qua các lần khám, mỗi lần 1 cặp
-- roomid/roomid_kb khác nhau — nên bước 2 (cộng doanh thu) phải gộp theo
-- patientcode, không lọc roomid trực tiếp trên kết quả cuối.
--
-- patientcode: mã bệnh nhân ổn định qua nhiều patientrecordid/booking của
-- cùng 1 người — dùng để nhận diện đúng 1 khách hàng thực tế.

with ds as (
    select
        etn.nguoigioithieuname as source_ehc,
        etp.id_booking,
        date(iv.invoicedate) as invoicedate,
        case
            when (dm_invoice_typeid = 4 or dm_invoice_typeid = 2)
                then -sotienphieu else sotienphieu
        end as sotienphieu,
        invoiceremark,
        case
            when dm_invoice_typeid = 1 then 'Phiếu thu'
            when dm_invoice_typeid = 2 then 'Hoàn tiền'
            when dm_invoice_typeid = 3 then 'Tạm ứng'
            when dm_invoice_typeid = 4 then 'Hoàn ứng'
            when dm_invoice_typeid = 5 then 'Miễn giảm'
            when dm_invoice_typeid = 6 then 'Thu 0đ'
            when dm_invoice_typeid = 7 then 'Chi BHYT'
            else 'Chưa rõ'
        end as loaiphieu,
        concat(invoicegroupcode, '/', invoicestt) as sophieu,
        etp.patientphone,
        etp.patientname,
        etp.patientcode,
        iv.patientrecordid,
        iv.invoiceid,
        dgt.dm_hoahongnguoigioithieu_nguoigioithieuname,
        iv.roomid,
        etp.roomid_kb,
        'DT trừ cọc trong tháng' as pl
    from "new_product"."public"."ehc_tb_invoice" iv
    left join "new_product"."public"."ehc_tb_patientrecord" etp
           on iv.patientrecordid = etp.patientrecordid
    left join "new_product"."public"."ehc_tb_nguoigioithieu" etn
           on etp.nguoigioithieuid = etn.nguoigioithieuid
    left join "new_product"."public"."ehc_tb_dm_hoahongnguoigioithieu_nguoigioithieu" dgt
           on dgt.dm_hoahongnguoigioithieu_nguoigioithieuid = etn.dm_hoahongnguoigioithieu_nguoigioithieuid
    where huyphieu_status = 0
      and invoiceid not in (select invoiceid from "new_product"."public"."ehc_tb_invoicerequest")
),

dc as (
    select
        etn.nguoigioithieuname as source_ehc,
        etp.id_booking,
        etit.ngayyeucau::date as invoicedate,
        etit.sotien as sotienphieu,
        'Thu tiền' as invoiceremark,
        'Phiếu thu' as loaiphieu,
        etit.payment_code as sophieu,
        etp.patientphone,
        etp.patientname,
        etp.patientcode,
        etit.patientrecordid,
        etit.invoiceid,
        dgt.dm_hoahongnguoigioithieu_nguoigioithieuname,
        0 as roomid,
        etp.roomid_kb,
        'Cọc trong tháng' as pl
    from "new_product"."public"."ehc_tb_invoicerequest" etit
    left join "new_product"."public"."ehc_tb_patientrecord" etp
           on etit.patientrecordid = etp.patientrecordid
    left join "new_product"."public"."ehc_tb_nguoigioithieu" etn
           on etp.nguoigioithieuid = etn.nguoigioithieuid
    left join "new_product"."public"."ehc_tb_dm_hoahongnguoigioithieu_nguoigioithieu" dgt
           on dgt.dm_hoahongnguoigioithieu_nguoigioithieuid = etn.dm_hoahongnguoigioithieu_nguoigioithieuid
)

select * from ds
union all
select * from dc
), base as (
    select
        *,
        date_trunc('month', invoicedate)::date as thang
    from __dbt__cte__rhh_ehc_payment_service
),

pttm_patientcode as (
    select distinct thang, patientcode
    from base
    where (roomid = 94 or roomid_kb = 94) and patientcode is not null
)

select base.*
from base
join pttm_patientcode
       on pttm_patientcode.patientcode = base.patientcode
      and pttm_patientcode.thang = base.thang