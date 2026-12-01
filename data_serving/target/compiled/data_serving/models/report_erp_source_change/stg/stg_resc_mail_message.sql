with source as (
    select * from "new_product"."public"."stag_mail_message_erp"
)
select * from source where type_data = 'changed_source'