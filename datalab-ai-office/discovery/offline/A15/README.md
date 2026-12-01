# A15 · Đối chiếu job và lineage tĩnh

Nguồn là thư mục Downloads/src_20261130/spark-001-project-sync-vtb-prod/jobs/src. Hai bản thư mục có cùng tập 4.133 YAML và giống nhau từng byte. JOBS.csv lưu đường dẫn tương đối từ gốc source, SHA-256 nội dung YAML UTF-8, mã job, bảng đích và dòng khai báo. Khi YAML dùng alias, dòng bằng chứng trỏ tới anchor chứa giá trị.

| Kết quả | Số lượng |
|---|---:|
| File YAML | 4.133 |
| Khai báo job, gồm 7 khai báo lồng trong external_ingestion.yaml | 4.138 |
| Mã job phân biệt | 4.132 |
| Mã khai báo hai lần, liệt kê từng đường dẫn tại DUPLICATE_JOB_CODES.csv | 6 |
| Khai báo phụ thuộc job cha trong PARENTS.csv | 2.272 |
| Lượt tham chiếu tới mã cha chưa tìm thấy trong các khai báo YAML | 89 (74 mã) |
| Quan sát nguồn trong LINEAGE.csv | 7.401 |

LINEAGE.csv ghi từng lần xuất hiện, gồm 6.848 tham chiếu SQL có qualifier, 9 tham chiếu SQL thiếu qualifier cần kiểm tra, 200 lần đọc temp view và 344 nguồn S3, MongoDB hoặc streaming. Trường scope phân biệt SQL đầu ra và từng bước pipeline. Với bước trung gian, output ghi đúng tên temp view hoặc bảng vật lý của bước. Tên temp view chỉ có nghĩa trong cùng job. Cột line đã được đối chiếu với vị trí FROM/JOIN trong file cho mọi tham chiếu SQL vật lý ghi nhận. Quy trình đọc cây YAML có xử lý anchor, lọc comment và chuỗi literal trong SQL, lấy FROM/JOIN tường minh và loại tên CTE nhận diện được.

GAPS.csv ghi 7 khai báo HDFS thiếu path nguồn và 1 YAML rỗng/thuần comment. Ba job không sinh cạnh đọc bảng vật lý vì SQL dùng dãy giá trị nội tại (fact_cdv_term_scale, ref_credit_card_fee_name, ref_retail_ib_transaction). Đối chiếu 630 dòng trong STATIC_LINEAGE.csv cũ theo đường dẫn, dòng, nguồn và đích cho 529 dòng trùng cả bốn thuộc tính. PREVIOUS_EDGE_REVIEW.csv giữ 101 dòng còn lại để rà từng trường hợp, gồm cả đích cũ không giải được qua alias.

Đây là kiểm kê toàn bộ khai báo YAML trong cây jobs/src. Phân tích SQL ở mức tham chiếu tường minh còn giới hạn với cú pháp dấu phẩy, SQL sinh động, bảng qua hàm và che khuất tên trong scope lồng. RUNNERS.csv định danh 11 file Python và một gói tài sản nén để truy xuất tiếp phần chạy động. Các cạnh chưa chứng minh thứ tự chạy thực tế, tên database mặc định của tham chiếu một thành phần hoặc lineage cấp trường. Mã cha thiếu có thể phụ thuộc hệ thống điều phối ngoài snapshot. Cần căn cứ bổ sung trước khi dùng các trường hợp đó để duyệt mapping.
