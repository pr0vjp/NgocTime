# NgọcTime — Ứng dụng Camera đóng dấu Ngày Giờ & GPS cho iOS

**NgọcTime** là ứng dụng iOS Native (SwiftUI + AVFoundation + CoreLocation + MapKit) mang trải nghiệm tương tự **Timemark**, hỗ trợ iOS 16.0+ (ARM64), tối ưu để **ký bằng chứng chỉ cá nhân/doanh nghiệp trên iPhone** (không chứa entitlements hạn chế).

## Tính năng chính
- **Chụp ảnh & Quay video đóng dấu trực tiếp**: Dấu thời gian, ngày thứ tiếng Việt, địa chỉ GPS, tọa độ kinh độ/vĩ độ, độ cao, bản đồ mini, tên dự án, người chụp, ghi chú, logo tùy chỉnh.
- **Đồng hồ video nhảy từng giây**: Tự động ghép watermark lên video bằng CoreAnimation và xuất `.mp4` chất lượng cao.
- **5 mẫu Watermark chuyên nghiệp**: Timemark Cổ điển, Báo cáo Công trường, Giao hàng / Check-in, Thẻ Bản đồ lớn, Tối giản.
- **Chỉnh sửa thủ công Thời gian & Vị trí**:
  - Chọn ngày giờ, từng giây (`00..59`), chọn chạy tiếp từ mốc chỉnh tay hoặc khóa cứng giờ.
  - Chọn vị trí trực quan trên Bản đồ (tìm kiếm địa điểm, kéo ghim, chuyển bản đồ thường/vệ tinh), sửa trực tiếp chữ địa chỉ, lưu danh sách địa điểm hay dùng.
- **Đóng dấu lên ảnh có sẵn (Import)**: Nhập ảnh từ Thư viện, tự động đọc EXIF ngày giờ & GPS gốc của ảnh (áp dụng chỉ với 1 chạm) hoặc dùng cấu hình hiện tại.

## Xuất file `NgocTime.ipa` qua GitHub Actions
1. Đẩy mã nguồn lên GitHub (nhánh `main`).
2. Vào tab **Actions** → chọn workflow **Build NgocTime IPA** (hoặc tải trực tiếp từ mục **Releases**).
3. Tải về file `NgocTime.ipa`.

## Hướng dẫn cài đặt bằng chứng chỉ trên iPhone
1. Tải `NgocTime.ipa` về iPhone (ứng dụng Tệp / Files).
2. Mở công cụ ký chứng chỉ trên iPhone: **ESign**, **GBox**, **Feather**, **KSign** hoặc **Scarlet**.
3. Nhập `NgocTime.ipa` vào ứng dụng ký.
4. Chọn chứng chỉ `.p12` + `.mobileprovision` của bạn → bấm **Ký (Sign)** → **Cài đặt (Install)**.
   *(Lưu ý: Nếu dùng chứng chỉ chia sẻ/doanh nghiệp lần đầu, vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** để Tin cậy chứng chỉ).*
5. Khi mở **NgọcTime** lần đầu, cấp quyền **Camera**, **Micro**, **Vị trí (Khi dùng ứng dụng)** và **Thư viện ảnh** để hoạt động đầy đủ.
