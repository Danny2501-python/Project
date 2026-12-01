# A14 · Danh mục schema offline

## Phạm vi đã đối chiếu

Đã kiểm kê đủ 3.536 tệp SQL trong DDL của spark-001-project-sync-vtb-prod (1).zip. Tập đường dẫn và SHA-256 nội dung trùng với bản giải nén spark-001-project-sync-vtb-prod trong Downloads/src_20261130. Đã đọc 289 thành viên văn bản của OneDrive_1_1-12-2026.zip để tìm khai báo CREATE TABLE/VIEW. Hai workbook cây luồng trong gói EDW là nguồn mô tả luồng. Một bảng chỉ được nhắc trong câu truy vấn có thể thiếu DDL vật lý trong hai nguồn này.

| Nguồn | Khai báo bảng | Khai báo view | Tên đối tượng phân biệt | Lượt trường bảng |
|---|---:|---:|---:|---:|
| DDL lake | 3.498 | 53 | 3.549 | 107.012 |
| Văn bản gói EDW | 101 | 0 | 87 | 2.501 |

Toàn bộ 196 khai báo bảng và 5.809 trường của catalog cũ khớp đường dẫn, dòng và tên trong catalog mới. Danh mục cũ chỉ bao phủ một phần snapshot.

## Tra cứu

- SOURCE_FILES.csv ghi SHA-256 cho từng tệp đã quét. Với source lake, nối path vào thư mục spark-001-project-sync-vtb-prod. Với edw_pack, path là thành viên trong OneDrive_1_1-12-2026.zip.
- TABLES.csv phân biệt các khai báo cùng tên qua đường dẫn và dòng. Tồn tại hai tên lake được khai báo ở hai tệp khác nhau, gồm privacy.gold_pii.fact_customer_relate_enriched và silver.base.dim_corporate_taxpayer_status. Cần đọc cả hai DDL trước khi sử dụng trường liên quan.
- FIELDS.csv nối từng trường với dòng DDL và dòng khai báo đối tượng. Kiểu để trống khi DDL bỏ trống. Kiểu của bốn trường chưa xác định, gồm overdue_day trong archive.customer360.c360_overdue_loan và rel_aa, rel_bal_ln, rel_delin_debt_cls trong một khai báo privacy.gold_pii.fact_customer_relate_enriched.
- VIEW_FIELDS.csv liệt kê 2.144 lượt trường đầu ra của 53 view. Có 851 trường kế thừa qua dấu sao và 411 mục projection ghi tường minh. Với 882 trường của nhánh đầu tiên trong UNION, tên theo nhánh đầu, kiểu kết quả cần đối chiếu các nhánh. Các trường biểu thức chưa truy được kiểu thì để trống.
- DDL_EXCEPTIONS.csv liệt kê các vị trí cần đọc lại. Có một tệp rỗng, hai khai báo thiếu dấu đóng, tám trường hợp dấu phẩy cuối, bốn trường thiếu kiểu và các chú thích sai cú pháp. Trạng thái REVIEW giữ lại bằng chứng có thể đọc trong các DDL này.

Khai báo EDW phản ánh cách ghi trong gói tài liệu. Một số tệp tự mô tả là bản dựng lại từ dataflow, với tiền tố schema đã lược bỏ. Khi ghép với Silver/Gold cần thêm bằng chứng biểu thức từ job, khóa nối và grain. Không có kết quả kiểm chứng trên dữ liệu chạy thực tế.
