# D-Alexios – Theo dõi giao hàng

App web theo dõi tiến độ giao hàng cho từng đơn của SatiCus: 11 bước từ hợp đồng với khách đến tổng chi phí phát sinh.

- Giao diện: `index.html` tĩnh, chạy trên GitHub Pages, dùng được trên điện thoại và laptop. Giao diện theo Alexios Work Space.
- Dữ liệu và đăng nhập: dùng chung Supabase project và tài khoản với Alexios (giống T-Alexios).
- Bảng riêng: `dlv_orders`, `dlv_members` (`supabase/001_don_giao_hang.sql`, đã chạy).
- Nhập đơn từ Alexios: đọc các máy có trạng thái "Đã chốt" qua hàm `dlv_won_machines()`.

## 11 bước

Hợp đồng khách hàng → Giấy tờ đầu vào → Hợp đồng với hãng → Vận chuyển (ngày mong muốn hàng về, gợi ý hình thức) → Hàng về ở đâu → Thời gian giao hàng → Thông báo giao hàng → Biên bản giao hàng → Biên bản nghiệm thu → Xuất hóa đơn VAT → Tổng chi phí phát sinh.

Mỗi bước có thể thêm giấy tờ tự đặt tên và nhập chi phí phát sinh (không gồm giá mua hãng).

## Quyền

Phân quyền riêng của D-Alexios (`dlv_members`), không phụ thuộc vai trò trong Alexios. Tài khoản chưa được thêm vào `dlv_members` không vào được app.

| | Super Admin | CEO, CTO/COO | Manager | Sales |
|---|---|---|---|---|
| Xem mọi đơn | ✓ | ✓ | ✓ | ✓ |
| Tạo đơn | ✓ | ✓ | ✓ | ✓ |
| Sửa đơn | Mọi đơn | Mọi đơn | Mọi đơn | Đơn mình phụ trách |
| Đổi người phụ trách, xoá đơn | ✓ | ✓ | ✓ | |
| Thêm, gỡ thành viên, đổi vai trò | ✓ | | | |
