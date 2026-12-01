

with __dbt__cte__stg_shs_sh_surgery_specialty_service_rel as (
select * from "new_product"."public"."sh_surgery_specialty_service_rel"
),  __dbt__cte__stg_shs_sh_medical_specialty_supply as (
select * from "new_product"."public"."sh_medical_specialty_supply"
),  __dbt__cte__stg_shs_sh_medical_specialty as (
select * from "new_product"."public"."sh_medical_specialty"
),  __dbt__cte__int_shs_specialty_supply as (
with ssssr as (
    select * from __dbt__cte__stg_shs_sh_surgery_specialty_service_rel
),
smss as (
    select * from __dbt__cte__stg_shs_sh_medical_specialty_supply
),
sms as (
    select * from __dbt__cte__stg_shs_sh_medical_specialty
)

select
    'specialty' as data_union, smss.id, smss.name, smss.qty, smss.uom_id, smss.supply, smss.notes, smss.qty_used,
    smss.location_id, smss.medicament_type, smss.sequence, smss.create_uid, smss.create_date, smss.write_uid, smss.write_date,
    smss.picking_id, smss.explanation_supply, sms.id as form_id, sms.name as form_name, sms.services_date, sms.patient,
    ssssr.sh_medical_health_center_service_id as service_id, sms.walkin as walkinid,
    sms.department as ward_id, sms.perform_room as room_id, sms.institution, sms.department_type,
    ssssr.brand_etl
from ssssr
left join smss on ssssr.sh_medical_specialty_supply_id = smss.id and ssssr.brand_etl = smss.brand_etl
left join sms on smss.name = sms.id and sms.brand_etl = smss.brand_etl
where sms.state = 'Done' and ssssr.brand_etl <> 0
),  __dbt__cte__stg_shs_sh_surgery_supply_service_rel as (
select * from "new_product"."public"."sh_surgery_supply_service_rel"
),  __dbt__cte__stg_shs_sh_medical_surgery_supply as (
select * from "new_product"."public"."sh_medical_surgery_supply"
),  __dbt__cte__stg_shs_sh_medical_surgery as (
select * from "new_product"."public"."sh_medical_surgery"
),  __dbt__cte__int_shs_surgery_supply as (
with ssurgssr as (
    select * from __dbt__cte__stg_shs_sh_surgery_supply_service_rel
),
smssurg as (
    select * from __dbt__cte__stg_shs_sh_medical_surgery_supply
),
smsurg as (
    select * from __dbt__cte__stg_shs_sh_medical_surgery
)

select
    'surgery' as data_union, smssurg.id, smssurg.name, smssurg.qty, smssurg.uom_id, smssurg.supply, smssurg.notes, smssurg.qty_used,
    smssurg.location_id, smssurg.medicament_type, smssurg.sequence, smssurg.create_uid, smssurg.create_date, smssurg.write_uid, smssurg.write_date,
    smssurg.picking_id, smssurg.explanation_supply, smsurg.id as form_id, smsurg.name as form_name, smsurg.surgery_date as services_date, smsurg.patient,
    ssurgssr.sh_medical_health_center_service_id as service_id, smsurg.walkin as walkinid,
    smsurg.department as ward_id, smsurg.operating_room as room_id, smsurg.institution, smsurg.department_type,
    ssurgssr.brand_etl
from ssurgssr
left join smssurg on ssurgssr.sh_medical_surgery_supply_id = smssurg.id and ssurgssr.brand_etl = smssurg.brand_etl
left join smsurg on smssurg.name = smsurg.id and smssurg.brand_etl = smsurg.brand_etl
where smsurg.state = 'Done' and ssurgssr.brand_etl <> 0
),  __dbt__cte__stg_shs_sh_evaluation_supply_service_rel as (
select * from "new_product"."public"."sh_evaluation_supply_service_rel"
),  __dbt__cte__stg_shs_sh_medical_evaluation_supply as (
select * from "new_product"."public"."sh_medical_evaluation_supply"
),  __dbt__cte__stg_shs_sh_medical_evaluation as (
select * from "new_product"."public"."sh_medical_evaluation"
),  __dbt__cte__int_shs_evaluation_supply as (
with sessr as (
    select * from __dbt__cte__stg_shs_sh_evaluation_supply_service_rel
),
smes as (
    select * from __dbt__cte__stg_shs_sh_medical_evaluation_supply
),
sme as (
    select * from __dbt__cte__stg_shs_sh_medical_evaluation
)

select
    'evaluation' as data_union, smes.id, smes.name, smes.qty, smes.uom_id, smes.supply, smes.notes, smes.qty_used,
    smes.location_id, smes.medicament_type, smes.sequence, smes.create_uid, smes.create_date, smes.write_uid, smes.write_date,
    smes.picking_id, null as explanation_supply, sme.id as form_id, sme.name as form_name, sme.evaluation_start_date as services_date, sme.patient,
    sessr.sh_medical_health_center_service_id as service_id, sme.walkin as walkinid,
    sme.ward as ward_id, sme.room as room_id, sme.institution, 'Surgery'::character varying as department_type,
    sessr.brand_etl
from sessr
left join smes on sessr.sh_medical_evaluation_supply_id = smes.id and sessr.brand_etl = smes.brand_etl
left join sme on smes.name = sme.id and sme.brand_etl = smes.brand_etl
where sme.state = 'Completed' and sessr.brand_etl <> 0
),  __dbt__cte__stg_shs_sh_medical_patient_rounding_medicines as (
select * from "new_product"."public"."sh_medical_patient_rounding_medicines"
),  __dbt__cte__stg_shs_sh_medical_patient_rounding as (
select * from "new_product"."public"."sh_medical_patient_rounding"
),  __dbt__cte__stg_shs_sh_rounding_service_rel as (
select * from "new_product"."public"."sh_rounding_service_rel"
),  __dbt__cte__stg_shs_sh_medical_inpatient as (
select * from "new_product"."public"."sh_medical_inpatient"
),  __dbt__cte__int_shs_inpatient_supply as (
with smprm as (
    select
        id, name, qty, uom_id, medicine as supply, notes, qty as qty_used,
        location_id, medicament_type, sequence, create_uid, create_date, write_uid, write_date,
        picking_id, dosage as explanation_supply, brand_etl
    from __dbt__cte__stg_shs_sh_medical_patient_rounding_medicines
    where brand_etl <> 0
),
smpr as (
    select * from __dbt__cte__stg_shs_sh_medical_patient_rounding
),
srsr as (
    select * from __dbt__cte__stg_shs_sh_rounding_service_rel
),
smi as (
    select * from __dbt__cte__stg_shs_sh_medical_inpatient
)

select
    'inpatient' as data_union, smprm.id, smprm.name, smprm.qty, smprm.uom_id, smprm.supply, smprm.notes, smprm.qty_used,
    smprm.location_id, smprm.medicament_type, smprm.sequence, smprm.create_uid, smprm.create_date, smprm.write_uid, smprm.write_date,
    smprm.picking_id, smprm.explanation_supply, smpr.id as form_id, smpr.name as form_name, smpr.evaluation_end_date as services_date, smpr.patient,
    srsr.sh_medical_health_center_service_id as service_id,
    smpr.walkin as walkinid, smi.ward as ward_id, smi.room as room_id, smi.institution, 'Surgery'::character varying as department_type,
    smprm.brand_etl
from smprm
left join smpr on smpr.id = smprm.name and smpr.brand_etl = smprm.brand_etl
left join srsr on srsr.sh_medical_patient_rounding_id = smpr.id and srsr.brand_etl = smpr.brand_etl
left join smi on smi.id = smpr.inpatient_id and smi.brand_etl = smpr.brand_etl
where smpr.state = 'Completed'
),  __dbt__cte__stg_shs_sh_medical_lab_test_material as (
select * from "new_product"."public"."sh_medical_lab_test_material"
),  __dbt__cte__stg_shs_sh_medical_lab_test as (
select * from "new_product"."public"."sh_medical_lab_test"
),  __dbt__cte__int_shs_lab_test_supply as (
with smltm as (
    select
        id, lab_test_id as name, init_quantity as qty, uom_id, product_id as supply, notes, quantity as qty_used,
        location_id, medicament_type, sequence, create_uid, create_date, write_uid, write_date,
        picking_id, '' as explanation_supply, brand_etl
    from __dbt__cte__stg_shs_sh_medical_lab_test_material
    where brand_etl <> 0
),
smlt as (
    select * from __dbt__cte__stg_shs_sh_medical_lab_test
)

select
    'lab_test' as data_union, smltm.id, smltm.name, smltm.qty, smltm.uom_id, smltm.supply, smltm.notes, smltm.qty_used,
    smltm.location_id, smltm.medicament_type, smltm.sequence, smltm.create_uid, smltm.create_date, smltm.write_uid, smltm.write_date,
    smltm.picking_id, smltm.explanation_supply, smlt.id as form_id, smlt.name as form_name, smlt.date_done as services_date, smlt.patient,
    null::integer as service_id, smlt.walkin as walkinid,
    smlt.department as ward_id, smlt.perform_room as room_id, smlt.institution, 'Surgery'::character varying as department_type,
    smltm.brand_etl
from smltm
left join smlt on smlt.id = smltm.name and smlt.brand_etl = smltm.brand_etl
where smlt.state = 'Completed'
),  __dbt__cte__int_shs_supplies_union as (
select * from __dbt__cte__int_shs_specialty_supply
union all
select * from __dbt__cte__int_shs_surgery_supply
union all
select * from __dbt__cte__int_shs_evaluation_supply
union all
select * from __dbt__cte__int_shs_inpatient_supply
union all
select * from __dbt__cte__int_shs_lab_test_supply
),  __dbt__cte__stg_shs_sh_medical_medicines as (
select * from "new_product"."public"."sh_medical_medicines"
),  __dbt__cte__stg_shs_uom_uom as (
select * from "new_product"."public"."uom_uom"
),  __dbt__cte__stg_shs_sh_medical_appointment_register_walkin as (
select * from "new_product"."public"."sh_medical_appointment_register_walkin"
),  __dbt__cte__stg_shs_sh_medical_health_center as (
select * from "new_product"."public"."sh_medical_health_center"
),  __dbt__cte__stg_shs_stock_location as (
select * from "new_product"."public"."stock_location"
),  __dbt__cte__stg_shs_crm_lead as (
select * from "new_product"."public"."crm_lead"
),  __dbt__cte__stg_shs_sh_medical_health_center_service as (
select * from "new_product"."public"."sh_medical_health_center_service"
),  __dbt__cte__stg_shs_stock_picking as (
select * from "new_product"."public"."stock_picking"
),  __dbt__cte__int_shs_form_supply as (
with s as (
    select * from __dbt__cte__int_shs_supplies_union
),
smm as (
    select * from __dbt__cte__stg_shs_sh_medical_medicines
),
uu as (
    select * from __dbt__cte__stg_shs_uom_uom
),
smarw as (
    select * from __dbt__cte__stg_shs_sh_medical_appointment_register_walkin
),
smhc as (
    select * from __dbt__cte__stg_shs_sh_medical_health_center
),
sl as (
    select * from __dbt__cte__stg_shs_stock_location
),
slw as (
    select * from __dbt__cte__stg_shs_stock_location
),
cl as (
    select * from __dbt__cte__stg_shs_crm_lead
),
smhcs as (
    select * from __dbt__cte__stg_shs_sh_medical_health_center_service
),
sp3 as (
    select * from __dbt__cte__stg_shs_stock_picking
)

select
    s.brand_etl, s.data_union, s.id form_supply_id,
    row_number() over (partition by s.brand_etl, s.data_union, s.id) as rn_form_supply,
    s.name form_id, cl.id crm_id, cl.name booking, smarw.name walkin, cl.code_customer, cl.contact_name, s.form_name, s.services_date,
    case when smm.medicament_type = 'Medicine' then 'THUỐC' else 'VẬT TƯ' end supply_category,
    smm.name_use supply, uu.name uom, s.uom_id, s.qty_used, s.qty, s.explanation_supply, s.notes, sl.name "location",
    slw.name location_department, s.department_type, smhc.company_name company,
    s.service_id, smhcs.product_id, s.supply supply_id, smm.product_id supply_product_id,
    s.patient, s.walkinid, s.ward_id, s.room_id, s.location_id, s.picking_id, sp3."name" picking, smhc.his_company company_id,
    s.data_union || '-' || coalesce(s.id::text, '0') || '-' || coalesce(smhcs.product_id::text, '0')
        || '-' || coalesce(smm.product_id::text, '0') || '-' || coalesce(s.brand_etl::text, '0') as id_etl
from s
left join smm on s.supply = smm.id and smm.brand_etl = s.brand_etl
left join uu on s.uom_id = uu.id and s.brand_etl = uu.brand_etl
left join smarw on s.walkinid = smarw.id and smarw.brand_etl = s.brand_etl
left join smhc on s.institution = smhc.id and smhc.brand_etl = s.brand_etl
left join sl on s.location_id = sl.id and sl.brand_etl = s.brand_etl
left join slw on sl.location_id = slw.id and slw.brand_etl = sl.brand_etl
left join cl on smarw.booking_id = cl.id and smarw.brand_etl = cl.brand_etl
left join smhcs on s.service_id = smhcs.id and smhcs.brand_etl = s.brand_etl
left join sp3 on sp3.id = s.picking_id and sp3.brand_etl = s.brand_etl
) select * from __dbt__cte__int_shs_form_supply