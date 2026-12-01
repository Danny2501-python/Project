

with __dbt__cte__stg_rpcas_phone_call_history as (
-- Bảng stg_rpcas_phone_call_history: Bảng lịch sử phone call
select
    cpch.*,
    case
        when cpch.phone_call_id is null then cpch.res_id
        else cpch.phone_call_id
    end as id_phonecall
from
    "new_product"."public"."crm_phone_call_history" cpch
where
    cpch.phone_call_id is not null
    or cpch.res_model = 'crm.phone.call'
),  __dbt__cte__stg_rpcas_data_tk as (
-- Bảng stg_rpcas_data_tk: Data tái khám
select 
    sme.id as id_tk, 
    sme."name" as tk, 
    sme.walkin as id_pk,
    smarw."name" as pk, 
    rp."name" as ten_kh, 
    rp.code_customer as ma_kh, 
    sme.evaluation_start_date + '7hours' as time_bat_dau, 
    sme.evaluation_end_date + '7hours' as time_ket_thuc, 
    date(sme.evaluation_start_date + '7hours') as ngay_tk, 
    sme.state , 
    smes."name" as loai_tk, 
    'Đúng lịch' as dung_sai_lich 
from "new_product"."public"."sh_medical_evaluation" sme 
    left join "new_product"."public"."sh_medical_appointment_register_walkin" smarw on smarw.id = sme.walkin and smarw.brand_etl = sme.brand_etl 
    left join "new_product"."public"."sh_medical_patient" smp on smp.id = sme.patient and smp.brand_etl = sme.brand_etl 
    left join "new_product"."public"."res_partner" rp on rp.id = smp.partner_id and rp.brand_etl = smp.brand_etl 
    left join "new_product"."public"."sh_evaluation_services_type_rel" sestr on sestr.evaluation_id = sme.id and sestr.brand_etl = sme.brand_etl 
    left join "new_product"."public"."sh_medical_evaluation_services" smes on smes.id = sestr.evaluation_services_id and smes.brand_etl = sestr.brand_etl 
where 
    sme.state = 'Completed' 
    and exists (
        select 1 
        from "new_product"."public"."crm_phone_call" cpc 
        where 
            sme.walkin = cpc.medical_id and sme.brand_etl = cpc.brand_etl 
            and date(cpc.booking_date + '7hours') = date(sme.evaluation_start_date + '7hours')
    )
),  __dbt__cte__stg_rpcas_crm_line_info as (
-- Bảng stg_rpcas_crm_line_info: bảng thông tin booking line
SELECT 
    vseu2.employee                                  as ng_tao,
    cl2.stage                                       as tt_line_ps,
    cl2.id                                          as id_line_ps,
    sp2.product                                     as dv,
    smhcs.product_id                                as ma_dv,
    vseu.employee                                   as tu_van1,
    vseu.department                                 as pb_tu_van1,
    cl.create_by_department                        as pb_ng_tao,
    ss."source"                                     as nguon_book_ps,
    cl.code_customer                                as ma_kh, 
    cl.id                                           as id_crm_lead_ps, 
    vseu2.department_id                             as ma_pb_tu_van1, 
    cl."name"                                       as booking_ps , 
    date(cl2.create_date + '07:00:00'::interval)    as ngay_tao, 
    cs."name"                                       as tt_book , 
    spt.ma_phieu                                    as ma_phieu, 
    spt.payment_date                                as payment_date, 
    spt.payment                                     as doanh_so, 
    spt.company_id                                  as company_id , 
    spt.id                                          as id
FROM
    "new_product"."public"."crm_lead" cl
    left join "new_product"."public"."crm_stage" cs on cl.stage_id = cs.id and cl.brand_etl = cs.brand_etl
    left join "new_product"."public"."stag_sources" ss on cl.source_id = ss.old_id and cl.brand_etl = ss.brand_etl
    left join "new_product"."public"."crm_line" cl2 on cl.id = cl2.crm_id and cl.brand_etl = cl2.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu on cl.create_by = vseu.user_id and cl.brand_etl = vseu.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu2 on cl2.consultants_1 = vseu2.user_id and cl2.brand_etl = vseu2.brand_etl
    left join "new_product"."public"."sh_medical_health_center_service" smhcs on smhcs.id = cl2.service_id and smhcs.brand_etl = cl2.brand_etl
    left join "new_product"."public"."view_stag_products" sp2 on sp2.product_id = smhcs.product_id and sp2.brand_etl = smhcs.brand_etl
    left join "new_product"."public"."stag_payment_transfer" spt on spt.crm_id = cl.id and spt.clineid = cl2.id and spt.brand_etl = cl.brand_etl and spt.brand_etl = cl2.brand_etl
WHERE cl2.stage <> 'cancel' and cl.type_crm_id = 2
),  __dbt__cte__stg_rpcas_crm_line_product_info as (
-- Bảng stg_rpcas_crm_line_info: bảng thông tin booking line
select 
    vseu."employee"                                     as ng_tao, 
    clp.stage_line_product                              as tt_line_ps, 
    clp.id                                              as id_line_ps, 
    sp2.product                                         as dv, 
    clp.product_id                                      as ma_dv, 
    vseu2."employee"                                    as tu_van1, 
    vseu2."department"                                  as pb_tu_van1, 
    cl.create_by_department                             as pb_ng_tao, 
    us."source"                                         as nguon_book_ps, 
    cl.code_customer                                    as ma_kh, 
    cl.id                                               as id_crm_lead_ps, 
    vseu2.department_id                                 as ma_pb_tu_van1, 
    cl."name"                                           as booking_ps , 
    date(clp.create_date + '07:00:00'::interval)        as ngay_tao, 
    cs."name"                                           as tt_book , 
    spt.ma_phieu                                        as ma_phieu, 
    spt.payment_date                                    as payment_date, 
    spt.payment                                         as doanh_so, 
    spt.company_id                                      as company_id , 
    spt.id                                              as id
from "new_product"."public"."crm_lead" cl 
    left join "new_product"."public"."crm_stage" cs on cs.id = cl.stage_id and cs.brand_etl = cl.brand_etl
    left join "new_product"."public"."stag_sources" us on us.old_id = cl.source_id and us.brand_etl = cl.brand_etl
    left join "new_product"."public"."crm_line_product" clp on clp.booking_id = cl.id and clp.brand_etl = cl.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu on cl.create_by = vseu.user_id and vseu.brand_etl = cl.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu2 on vseu2.user_id = clp.consultants_1 and vseu2.brand_etl = clp.brand_etl
    left join "new_product"."public"."view_stag_products" sp2 on sp2.product_id = clp.product_id and sp2.brand_etl = clp.brand_etl
    left join "new_product"."public"."stag_payment_transfer" spt 
        on spt.crm_id = cl.id 
        and spt.clineid = clp.id 
        and spt.brand_etl = cl.brand_etl 
        and spt.brand_etl = clp.brand_etl
where clp.stage_line_product <> 'cancel' and cl.type_crm_id = 2
),  __dbt__cte__int_rpcas_ps as (
-- Bảng int_rpcas_ps: union bảng stg_rpcas_crm_line_info và stg_rpcas_crm_line_product_info 
SELECT * FROM __dbt__cte__stg_rpcas_crm_line_info 

UNION ALL 

SELECT * FROM __dbt__cte__stg_rpcas_crm_line_product_info
) select
	cpc.id 																					as id_phonecall,
	rp."name" 																				as ten_kh,
	cpc.phone 																				as sdt,
	cpc.code_customer 																		as ma_kh,
	cpc.call_date + '7hours' 																as ngay_goi,
	cpc.booking_date + '7hours' 															as ngay_hl,
	cpc.state 																				as trang_thai,
	cpc.brand_id,
	cpc.company_id,
	mrc."name" 																				as chi_nhanh,
	rb."name" 																				as thuong_hieu,
	cpc.crm_id 																				as id_book,
	cl."name" 																				as booking,
	so."name" 																				as so,
	cpc.order_id,
	cpc.medical_id 																			as id_pk,
	smarw."name" 																			as pk,
	cpc.care_type 																			as don_vi_cham_soc,
	cpc.type_pc 																			as loai,
	sp.product_id,
	sp.product,
	sp.product_category,
	sp.his_service_type,
	cpc."desc" 																				as mo_ta,
	cpc.note 																				as ghi_chu,
	cpch.ticket_id,
	cca.id 																					as id_cs_call,
	cpch.call_id,
	cca.caller ,
	cca.start_time 																			as time_bat_dau,
	cca.end_time 																			as time_ket_thuc,
	date(cca.start_time)																	as ngay_goi_thuc_te,
	cca.start_time 																			as ngay_goi_thuc_te_fulltime,
	cca.talk_time 																			as time_goi,
	extract(EPOCH from cca.talk_time::interval)												as giay_goi,
	case
		when cca.caller = cpc.phone then true
		else false
	end 																					as check_db,
	case
		when extract(EPOCH from cca.talk_time::interval) >= 15 then 'Kết nối'
		else 'Không kết nối'
	end 																					as loai_ket_noi,
	cca.call_status,
	cca.agent_id 																			as id_ng_goi,
	caa.username 																			as ng_goi,
	case
		when dt.dung_sai_lich is null then 'Sai lịch'
		else dt.dung_sai_lich
	end 																					as dung_sai_lich,
	ce.id 																					as id_calendar,
	ce.start_datetime + '7hours' 															as henlich_calendar,
	cpc.type_crm_id,
	he.id 																					as id_ng_goi_erp,
	he.employee 																			as ten_ng_goi_erp,
	he.department_id																		as id_pb_ng_goi_erp,
	he.department																			as pb_ng_goi_erp,
	he.employee_code ,
	ps.id_line_ps,
	ps.booking_ps 																			as booking_ps,
	ps.id_crm_lead_ps,
	ps.ngay_tao 																			as ngay_tao_line_ps,
	ps.doanh_so 																			as payment_ps,
	ps.payment_date 																		as ngay_tt_ps,
	ps.id 																					as id_phieu_ps,
	ps.ma_phieu 																			as ma_phieu_ps,
	ps.dv 																					as dv_ps
from
	"new_product"."public"."crm_phone_call" cpc
left join "new_product"."public"."res_partner" rp on
	rp.id = cpc.partner_id and rp.brand_etl = cpc.brand_etl 
left join "new_product"."public"."m_res_company" mrc on
	mrc.id = cpc.company_id and mrc.brand_etl = cpc.brand_etl
left join res_brand rb on
	rb.id = mrc.brand_id and rb.brand_etl = mrc.brand_etl
left join "new_product"."public"."crm_lead" cl on
	cl.id = cpc.crm_id and cl.brand_etl = cpc.brand_etl
left join "new_product"."public"."sale_order" so on
	so.id = cpc.order_id and so.brand_etl = cpc.brand_etl
left join "new_product"."public"."sh_medical_appointment_register_walkin" smarw on
	smarw.id = cpc.medical_id and smarw.brand_etl = cpc.brand_etl
left join "new_product"."public"."sh_walkin_service_rel" swsr on
	swsr.walkin_id = smarw.id and swsr.brand_etl = smarw.brand_etl
left join "new_product"."public"."sh_medical_health_center_service" smhcs on
	smhcs.id = swsr.service_id and smhcs.brand_etl = swsr.brand_etl
left join "new_product"."public"."view_stag_products" sp on
	sp.product_id = smhcs.product_id and sp.brand_etl = smhcs.brand_etl
left join __dbt__cte__stg_rpcas_phone_call_history cpch on
	cpch.id_phonecall = cpc.id and cpch.brand_etl = cpc.brand_etl
left join "new_product"."public"."view_stag_employees_user" he on
	he.user_id = cpch.write_uid and he.brand_etl = cpch.brand_etl
-- left join hr_department hd on
-- 	hd.id = he.department_id
left join "new_product"."public"."cs_call_api" cca on
	cca.ticket_id = cpch.ticket_id::numeric
left join "new_product"."public"."cs_agents_api" caa on
	caa.agent_id = cca.agent_id
left join __dbt__cte__stg_rpcas_data_tk dt on
	dt.id_pk = cpc.medical_id
	and date(cpc.booking_date + '7hours') = dt.ngay_tk
left join "new_product"."public"."calendar_event" ce on
	ce.phonecall = cpc.id
left join __dbt__cte__int_rpcas_ps ps on
	ps.ngay_tao = date(cpc.booking_date + '7hours')
	-- ngày tạo line = ngày đến tk, tbcc, liệu trình 			
	and ps.ma_kh = cpc.code_customer -- cùng mã khách hàng 
where cpc.type_pc in 
    ('Change','Change1','Change2','Change3','Change4','Change5','ReCheck','ReCheck1','ReCheck4','ReCheck5', 
    'ReCheck6','ReCheck7','ReCheck8','ReCheck11',
	'ReCheck9', --tái khám 
    'ReCheck10') -- liệu trình 
and date(cpc.call_date + '7hours') >= '2023-08-01' 
and cpc.active = true