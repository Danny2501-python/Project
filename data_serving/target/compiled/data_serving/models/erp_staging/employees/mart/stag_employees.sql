

-- Tương đương write_stag_employees() trong quentk_1_stag_crm_New_sys.py.
-- Alias 'stag_employees_dbt' để không ghi đè bảng stag_employees đang chạy Python cho tới khi được
-- đối chiếu/duyệt (xem models/erp_staging/products/LOGIC.md, mục Cutover, cho quy trình chung).
--
-- UNION ALL với seed import_stag_employee_null: write_stag_employees() chỉ DELETE FROM stag_employees
-- WHERE id > 0 mỗi lần chạy -> các dòng id <= 0 (nhân sự "ảo"/thiếu data ERP, tài khoản hệ thống...)
-- KHÔNG BAO GIỜ được ghi lại bởi get_data_employee(), chỉ tồn tại nhờ 1 lần import thủ công trước đây.
-- Seed hiện khớp 100% (0 lệch id cả 2 chiều) với tập id<=0 của bảng stag_employees thật tại thời điểm
-- đối chiếu -- xem knowledge.md.
with  __dbt__cte__stg_stem_hr_employee as (
select *
from "new_product"."public"."hr_employee"
),  __dbt__cte__stg_stem_stag_phongbanphanquyen_id as (
select *
from "new_product"."public"."stag_phongbanphanquyen_id"
),  __dbt__cte__stg_stem_hr_department as (
select *
from "new_product"."public"."hr_department"
),  __dbt__cte__stg_stem_m_res_company as (
select *
from "new_product"."public"."m_res_company"
),  __dbt__cte__stg_stem_res_brand as (
select *
from "new_product"."public"."res_brand"
),  __dbt__cte__stg_stem_hr_department_sector as (
select *
from "new_product"."public"."hr_department_sector"
),  __dbt__cte__stg_stem_hr_team as (
select *
from "new_product"."public"."hr_team"
),  __dbt__cte__stg_stem_hr_job as (
select *
from "new_product"."public"."hr_job"
),  __dbt__cte__stg_stem_hr_group_job as (
select *
from "new_product"."public"."hr_group_job"
),  __dbt__cte__int_stem_base as (
-- Tương đương query_emp trong quentk_1_stag_crm_New_sys.py.
-- KHÔNG join res_users/res_partner như bản gốc: 2 join đó không SELECT cột nào ra (dead join thuần
-- tuý trong code Python) và join key (id, đã xác nhận duy nhất theo (id, brand_etl)) không thể fan-out,
-- nên bỏ đi không đổi kết quả.
with he as (
    select * from __dbt__cte__stg_stem_hr_employee where brand_etl = 7
),

-- Bảng map phòng ban "cũ" (theo department_id) sang tên phòng ban chuẩn hoá (new_name)
spi as (
    select * from __dbt__cte__stg_stem_stag_phongbanphanquyen_id
),

-- Phòng ban chuẩn hoá brand_etl in (0,7), lấy id lớn nhất nếu trùng tên
hdc as (
    select max(id) as id, name
    from __dbt__cte__stg_stem_hr_department
    where brand_etl in (0, 7)
    group by name
),

hd as (
    select * from __dbt__cte__stg_stem_hr_department where brand_etl = 7
),

-- Nhân viên cùng employee_code ở brand kn/pr/hh (lấy id, user_id nhỏ nhất nếu trùng employee_code)
hekn as (
    select min(id) as id, min(user_id) as user_id, employee_code
    from __dbt__cte__stg_stem_hr_employee
    where brand_etl = 1
    group by employee_code
),
hepr as (
    select min(id) as id, min(user_id) as user_id, employee_code
    from __dbt__cte__stg_stem_hr_employee
    where brand_etl = 3
    group by employee_code
),
hehh as (
    select min(id) as id, min(user_id) as user_id, employee_code
    from __dbt__cte__stg_stem_hr_employee
    where brand_etl = 4
    group by employee_code
),
hethv as (
    select min(id) as id, min(user_id) as user_id, employee_code
    from __dbt__cte__stg_stem_hr_employee
    where brand_etl = 8
    group by employee_code
)

select
    he.id, he.user_id, he.employee_code, he.name as employee, he.gender,
    he.job_id, hj.name as job, he.group_job as group_job_id, hgj.name as group_job, hd.name as department,
    he.team_id, ht.name as team, he.sector_id, hds.name as sector,
    coalesce(hdc.id, he.department_id) as department_id, he.department_id as old_department_id, he.company_id,
    he.staff_level, he.area, he.birthday, he.place_of_birth, he.identification_id, he.barcode, he.mobile_phone, he.work_email,
    he.create_date + interval '7 hours' as create_date,
    he.write_date + interval '7 hours' as write_date,
    he.active, he.resign_date, he.reason_resign,
    rc.name as company, he.brand_id,
    hekn.id as kn_id, hekn.user_id as kn_user_id,
    hepr.id as pr_id, hepr.user_id as pr_user_id,
    hehh.id as hh_id, hehh.user_id as hh_user_id,
    hethv.id as thv_id, hethv.user_id as thv_user_id
from he
inner join __dbt__cte__stg_stem_m_res_company rc on he.company_id = rc.id and rc.brand_etl = he.brand_etl
inner join __dbt__cte__stg_stem_res_brand rb on rc.brand_id = rb.id and rb.brand_etl = rc.brand_etl
left join __dbt__cte__stg_stem_hr_department_sector hds on he.sector_id = hds.id and he.brand_etl = hds.brand_etl
left join __dbt__cte__stg_stem_hr_team ht on he.team_id = ht.id and ht.brand_etl = he.brand_etl
left join __dbt__cte__stg_stem_hr_job hj on he.job_id = hj.id and he.brand_etl = hj.brand_etl
left join __dbt__cte__stg_stem_hr_group_job hgj on he.group_job = hgj.id and he.brand_etl = hgj.brand_etl
left join spi on he.department_id = spi.department_id
left join hdc on spi.new_name = hdc.name
left join hd on coalesce(hdc.id, he.department_id) = hd.id
left join hekn on he.employee_code = hekn.employee_code
left join hepr on he.employee_code = hepr.employee_code
left join hehh on he.employee_code = hehh.employee_code
left join hethv on he.employee_code = hethv.employee_code
where rc.brand_etl = 7 and rb.brand_etl = 7
),  __dbt__cte__int_stem_processed as (
-- Tương đương phần xử lý sau query_emp trong get_data_employee() (v2):
-- phongbanphanquyen (gán tạm phân quyền phòng ban), backfill user_id/id brand kn/pr/hh/thv cho tài khoản
-- admin/hệ thống (user_id nhỏ hoặc null) -- v2: for b in list(dict_brand_etl.values())[1:-1] giờ chạy qua
-- 4 brand (kn/pr/hh/thv) thay vì 3 (kn/pr/hh) vì dict_brand_etl có thêm thv, map job_lv2 (dùng seed
-- import_stag_employee_doctor thay vì hard-code lại dict_job/dict_emp), và dedup theo employee_code.
with base as (
    select * from __dbt__cte__int_stem_base
),

flagged as (
    select
        base.*,
        -- company_id=4 & department_id=2599: xử lý tạm phân quyền phòng ban BS Đoàn Hùng Thịnh
        -- (BV KNSG - Chuyên khoa PTTM)
        case
            when coalesce(department_id, 0) = 2635
                or id = 3337
                or (coalesce(company_id, 0) = 4 and coalesce(department_id, 0) = 2599)
            then 2602
            else department_id
        end as phongbanphanquyen,
        -- Tài khoản admin/hệ thống (user_id null hoặc < 10): nếu chưa map được sang brand kn/pr/hh
        -- qua employee_code thì backfill bằng chính id/user_id của dòng brand sci này.
        coalesce(user_id, 0) < 10 as is_user_admin
    from base
),

job_lv2_map as (
    select id as employee_id, job_name as job_lv2
    from "new_product"."public"."import_stag_employee_doctor"
),

with_job_lv2 as (
    select
        flagged.*,
        coalesce(job_lv2_map.job_lv2, flagged.job) as job_lv2,
        case when flagged.kn_user_id is null and flagged.is_user_admin then flagged.user_id else flagged.kn_user_id end as kn_user_id_final,
        case when flagged.kn_id is null and flagged.is_user_admin then flagged.id else flagged.kn_id end as kn_id_final,
        case when flagged.pr_user_id is null and flagged.is_user_admin then flagged.user_id else flagged.pr_user_id end as pr_user_id_final,
        case when flagged.pr_id is null and flagged.is_user_admin then flagged.id else flagged.pr_id end as pr_id_final,
        case when flagged.hh_user_id is null and flagged.is_user_admin then flagged.user_id else flagged.hh_user_id end as hh_user_id_final,
        case when flagged.hh_id is null and flagged.is_user_admin then flagged.id else flagged.hh_id end as hh_id_final,
        case when flagged.thv_user_id is null and flagged.is_user_admin then flagged.user_id else flagged.thv_user_id end as thv_user_id_final,
        case when flagged.thv_id is null and flagged.is_user_admin then flagged.id else flagged.thv_id end as thv_id_final
    from flagged
    left join job_lv2_map on job_lv2_map.employee_id = flagged.id
),

deduped as (
    select
        *,
        row_number() over (partition by employee_code order by active asc, create_date asc) as rn
    from with_job_lv2
)

select
    id, user_id, employee_code, employee, gender,
    job_id, job, group_job_id, group_job, department,
    team_id, team, sector_id, sector,
    department_id, old_department_id, company_id,
    staff_level, area, birthday, place_of_birth, identification_id, barcode, mobile_phone, work_email,
    create_date, write_date,
    active, resign_date, reason_resign,
    company, brand_id,
    job_lv2, phongbanphanquyen,
    kn_id_final as kn_id, kn_user_id_final as kn_user_id,
    pr_id_final as pr_id, pr_user_id_final as pr_user_id,
    hh_id_final as hh_id, hh_user_id_final as hh_user_id,
    thv_id_final as thv_id, thv_user_id_final as thv_user_id
from deduped
where rn = 1
), processed as (
    select * from __dbt__cte__int_stem_processed
),

legacy_seeded as (
    select * from "new_product"."public"."import_stag_employee_null"
)

select
    id,
    nullif(employee_code, '') as employee_code,
    nullif(employee, '') as employee,
    nullif(gender, '') as gender,
    nullif(job, '') as job,
    nullif(department, '') as department,
    nullif(company, '') as company,
    nullif(staff_level, '') as staff_level,
    nullif(area, '') as area,
    birthday,
    nullif(place_of_birth, '') as place_of_birth,
    nullif(identification_id, '') as identification_id,
    nullif(barcode, '') as barcode,
    nullif(mobile_phone, '') as mobile_phone,
    nullif(work_email, '') as work_email,
    create_date,
    write_date,
    active,
    resign_date,
    nullif(reason_resign, '') as reason_resign,
    nullif(job_lv2, '') as job_lv2,
    group_job_id,
    nullif(group_job, '') as group_job,
    team_id,
    nullif(team, '') as team,
    sector_id,
    nullif(sector, '') as sector,
    user_id,
    job_id,
    department_id,
    company_id,
    brand_id,
    old_department_id,
    phongbanphanquyen,
    kn_id,
    kn_user_id,
    pr_id,
    pr_user_id,
    hh_id,
    hh_user_id,
    thv_id,
    thv_user_id
from processed

union all

select
    id,
    nullif(employee_code, '') as employee_code,
    nullif(employee, '') as employee,
    nullif(gender, '') as gender,
    nullif(job, '') as job,
    nullif(department, '') as department,
    nullif(company, '') as company,
    nullif(staff_level, '') as staff_level,
    nullif(area, '') as area,
    birthday,
    nullif(place_of_birth, '') as place_of_birth,
    nullif(identification_id, '') as identification_id,
    nullif(barcode, '') as barcode,
    nullif(mobile_phone, '') as mobile_phone,
    nullif(work_email, '') as work_email,
    create_date,
    write_date,
    active,
    resign_date,
    nullif(reason_resign, '') as reason_resign,
    nullif(job_lv2, '') as job_lv2,
    group_job_id,
    nullif(group_job, '') as group_job,
    team_id,
    nullif(team, '') as team,
    sector_id,
    nullif(sector, '') as sector,
    user_id,
    job_id,
    department_id,
    company_id,
    brand_id,
    old_department_id,
    phongbanphanquyen,
    kn_id,
    kn_user_id,
    pr_id,
    pr_user_id,
    hh_id,
    hh_user_id,
    -- Seed import_stag_employee_null (import CSV thủ công cũ) không có cột thv_id/thv_user_id (được thêm
    -- vào bảng thật sau này) -- toàn bộ 316 dòng id<=0 của bảng thật đều NULL ở 2 cột này, cast NULL literal
    -- để khớp.
    cast(null as int) as thv_id,
    cast(null as int) as thv_user_id
from legacy_seeded