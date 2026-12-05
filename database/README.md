# Chia database cho 2 người

Mỗi người chạy file SQL được giao trên MySQL của máy mình. Các database tạo ra độc lập; dữ liệu không tự đồng bộ giữa hai máy.

| Người phụ trách | File SQL | Phần việc | Số bảng |
|---|---|---|---:|
| Người 1 | `01_nguoi_1_tai_khoan_lop_hoc.sql` | Tài khoản và lớp học | 11 |
| Người 2 | `02_nguoi_2_cau_hoi_thi_thong_ke.sql` | Ngân hàng câu hỏi, bài thi, thống kê và thông báo | 11 |

Chạy bằng MySQL Workbench: mở file được giao, chọn **Execute**. Hoặc chạy từ terminal:

```sh
mysql -u root -p < 01_nguoi_1_tai_khoan_lop_hoc.sql
```

Đổi tên file trong lệnh theo phần được giao. Mỗi file tạo các database riêng theo service; tham chiếu giữa các service dùng ID, không dùng khóa ngoại chéo database.
