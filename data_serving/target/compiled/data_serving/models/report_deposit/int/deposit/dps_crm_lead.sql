SELECT 
        id,
        arrival_date, 
        contact_name, 
        code_customer, 
        name, 
        phone, 
        type_crm_id ,
        create_by, 
        source_id, 
        brand_etl,
        partner_id
    FROM "new_product"."public"."crm_lead" 
    WHERE type_crm_id <>3