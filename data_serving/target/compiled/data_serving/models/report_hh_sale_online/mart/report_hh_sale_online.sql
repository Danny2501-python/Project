with __dbt__cte__hso_lead as (
select id,
	   name lead_booking,
	   create_uid ,
	   source_id ,
	   new_source_id ,
	   date(create_date +'7 hour') create_date,
	   date(arrival_date  +'7 hour') arrival_date,
	   date(booking_date  +'7 hour') booking_date,
	   create_by_department ,
	   type_data_partner ,
	   overseas_vietnamese ,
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
	  -- create_uid,
	   reason_cancel_booking
from "new_product"."public"."crm_lead"
where brand_etl =4  and active = true
),  __dbt__cte__hso_cline as (
with cline as  (
select
        ecl2.id clineid,
        ecl2.total_received,
        ecl2.product_id,
        ecl2.crm_id,
        ecl2.brand_etl,
        ecl2.stage
from "new_product"."public"."crm_line" ecl2
where ecl2.brand_etl = 4
union all
select
        clp.id clineid,
        clp.total_received,
        clp.product_id,
        clp.booking_id as crm_id,
        clp.brand_etl,
        clp.stage_line_product as stage
from "new_product"."public"."crm_line_product" clp
where clp.brand_etl = 4
),
product as (
select
pp.id product_id,
pp.default_code ,
pp.product_tmpl_id ,
pt.name product,
pc.name product_ctg
from (select * from "new_product"."public"."product_product" where brand_etl =4) pp
left join (select * from  "new_product"."public"."product_template" where brand_etl =4) pt on pt.id = pp.product_tmpl_id
left join (select * from "new_product"."public"."product_category" where brand_etl =4) pc
on pc.id = pt.categ_id
)
select row_number() over(partition by crm_id  order  by  clineid) rnk_line ,
cl2.* ---, p.product
, p.product_ctg
from cline cl2
left join product p on p.product_id = cl2.product_id
),  __dbt__cte__hso_payment as (
select
        id,
        payment_date,
        payment,
        ma_phieu, --lấy mã phiếu nhưng code đang để vao_so
        company_id,
        brand_etl,
        brand_id,
        crm_id,
        clineid,
        product_id
 from "new_product"."public"."stag_payment_transfer" spt
 where brand_etl =4
),  __dbt__cte__hso_company as (
select *
from "new_product"."public"."m_res_company"
where brand_etl =4
),  __dbt__cte__hso_se as (
with se as (
    select
        se.employee,
        se.work_email,
        se.user_id,
        se.brand_etl,
        row_number() over (
            partition by se.user_id
            order by case when se.brand_etl = 4 then 0 else 1 end
        ) as rnk
    from "new_product"."public"."view_stag_employees_user" se
    where brand_id = 4
)
select employee, work_email, user_id, brand_etl
from se
where rnk = 1
/*
select se.name employee,
        se.work_email,
        se.user_id,
        se.brand_etl
from "new_product"."public"."hr_employee" se where brand_etl =4*/


/*select   se.employee,
        se.work_email,
        se.user_id,
        se.brand_etl
from "new_product"."public"."view_stag_employees_user" se
where brand_id =4*/
),  __dbt__cte__hso_ehc_payment as (
with ds as (
    select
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
iv.invoiceid as invoiceid,
'DT trừ cọc trong tháng' pl 
from "new_product"."public"."ehc_tb_invoice" iv
left join "new_product"."public"."ehc_tb_patientrecord" etp
on iv.patientrecordid = etp.patientrecordid
left join "new_product"."public"."ehc_tb_nguoigioithieu" etn
 on etp.nguoigioithieuid =etn.nguoigioithieuid
where
  huyphieu_status = 0
  and  invoiceid not in (select invoiceid from "new_product"."public"."ehc_tb_invoicerequest") 
--and  etp.id_booking ='BOOK-260717-00038'
--and date(iv.invoicedate) between '20260601' and '20260630'
),
dc as (
    select
        etn.nguoigioithieuname source_ehc,
        etp.id_booking,
        etit.ngayyeucau::date invoicedate,--invoicedate ngày khách cọc
        etit.sotien sotienphieu,
        'Thu tiền' invoiceremark,
        'Phiếu thu' loaiphieu,
        etit.payment_code sophieu,
        etp.patientphone,
        etp.patientname,
        etit.patientrecordid,
        etit.invoiceid,
        'Cọc trong tháng' pl
    from "new_product"."public"."ehc_tb_invoicerequest" etit
    left join "new_product"."public"."ehc_tb_patientrecord" etp on etit.patientrecordid = etp.patientrecordid
    left join "new_product"."public"."ehc_tb_nguoigioithieu" etn on etp.nguoigioithieuid =etn.nguoigioithieuid
)
select * from ds
union all
select * from dc
),  __dbt__cte__hso_country_state as (
select
        id,
        brand_etl,
        name tinh
from "new_product"."public"."res_country_state"
where brand_etl =4
),  __dbt__cte__hso_combine as (
--- xác định lead cũ / mới

with
lead as (
    select * from __dbt__cte__hso_lead
),

utm_source as (
    select *
    from "new_product"."public"."utm_source"
    where brand_etl = 4
),

cline as (
    select * from __dbt__cte__hso_cline
),

view_stag_products as (
    select *
    from "new_product"."public"."view_stag_products"
    where brand_etl = 4
),

payment as (
    select * from __dbt__cte__hso_payment
),

team_group as (
    select * from "new_product"."public"."table_team_sale_trans_field"
),
company as (
   select * from __dbt__cte__hso_company
),
stag_sources as (
    select * from "new_product"."public"."stag_sources"
),
ctg_sources as (
    select * from "new_product"."public"."crm_category_source" where brand_etl =4
)
select



    se.employee                                 as create_user,
    ---cl.create_by_department,
    cl.*,
    coalesce(sp.product_category, 'Chưa xác định dịch vụ') as product_category,
    coalesce(sp.product, 'Chưa xác định dịch vụ') as product,
    cl2.*,
    c.name chinhanh,
   --- p.page_name,
  --  sp.his_service_type,
   -- sp.surgery_type,
    rcs.tinh,
    ss.source,
    ep.*
from lead cl
left join __dbt__cte__hso_se se on se.user_id = cl.create_uid
left join company c on c.id =cl.company_id
left join stag_sources ss on ss.old_id =cl.source_id
left join utm_source us on cl.new_source_id = us.id
left join ctg_sources cs on cs.id = us.category_id
left join cline cl2 on cl.id = cl2.crm_id ---and cl2.rnk_line = 1
left join view_stag_products sp on sp.product_id = cl2.product_id
full outer join __dbt__cte__hso_ehc_payment ep on ep.id_booking = cl.lead_booking
left join __dbt__cte__hso_country_state rcs on rcs.id = cl.state_id
) select b.* ,
row_number() over(partition by patientphone, sophieu order by sophieu) rnk_ds,
row_number() over(partition by  clineid  ) rnk_line_new
from __dbt__cte__hso_combine b