# Hướng dẫn lấy và tích hợp API Zalo OA (Đọc tin nhắn, Khách hàng & Trả lời tự động)

Tài liệu này hướng dẫn quy trình từ bước tạo ứng dụng trên **Zalo for Developers**, cấp quyền, lấy Token xác thực cho đến danh sách các API Endpoint để tích hợp vào ứng dụng web/hệ thống ERP của bạn.

---

## Điều kiện tiên quyết

* Tài khoản Zalo Official Account (OA) đã **Xác thực**.
* Đã đăng ký gói dịch vụ trả phí (ví dụ: **Gói OA Tăng trưởng**) để mở đầy đủ quyền gọi API.
* Tài khoản Zalo thao tác phải giữ vai trò **Quản trị viên (Admin)** của OA.

---

## Bước 1: Tạo và kích hoạt ứng dụng trên Zalo for Developers

1. Truy cập <https://developers.zalo.me/> và đăng nhập bằng tài khoản Admin của OA.
2. Nhấn **Thêm ứng dụng mới**, nhập tên ứng dụng (ví dụ: *Patsoft AI Assistant*).
3. Trong mục **Tổng quan → Cài đặt**:
   * Lưu lại **ID ứng dụng (App ID)** (ví dụ: `2750941391123114102`).
   * Lưu lại **Khóa bí mật của ứng dụng (App Secret Key)**.
   * Cập nhật đầy đủ thông tin bắt buộc: **Icon ứng dụng (512x512)**, **Điện thoại**, **Email**, **Danh mục**, **Mô tả**.
   * Nhấn **Lưu thay đổi**.
4. Gạt công tắc trạng thái ở góc trên bên phải từ **Chưa kích hoạt** sang **Đang hoạt động (Kích hoạt)**.

> **Lưu ý bảo mật:** Trong giai đoạn thử nghiệm (dev/test), bạn có thể tạm tắt tùy chọn *Yêu cầu kiểm tra app secret proof*. Khi đưa lên môi trường chính thức (production), nên bật lên để tăng cường bảo mật.

---

## Bước 2: Liên kết ứng dụng với Zalo OA

1. Ở menu bên trái, chọn **Sản phẩm → Official Account**.
2. Chọn **Thiết lập chung** (hoặc *Quản lý Official Account*).
3. Thực hiện liên kết ứng dụng vừa tạo với OA của bạn (ví dụ: OA ID `653902103428052990`).

---

## Bước 3: Đăng ký và xét duyệt quyền sử dụng API

Ở menu bên trái, chọn **API và Cấp quyền → Đăng ký sử dụng API**.

Tại mục **Official Account API**, đảm bảo đã gạt bật và gửi xét duyệt các nhóm quyền sau:

* **Quản lý tin nhắn người dùng** (bắt buộc để đọc danh sách hội thoại và lịch sử tin nhắn).
* **Gửi tin nhắn** (bắt buộc để trả lời tin nhắn khách hàng).
* **Quản lý người dùng** (bắt buộc để lấy danh sách và thông tin chi tiết khách hàng).
* **Quản lý trường thông tin người dùng** (nếu cần lấy thông tin tùy biến/nhãn khách hàng).
* **Quản lý thông tin OA**.

Cuộn xuống dưới khung **Official Account API** và nhấn **Nộp xét duyệt**. Chờ trạng thái chuyển sang **Đã được duyệt**.

---

## Bước 4: Lấy OA Access Token và Refresh Token (OAuth v4)

Mọi request gọi API Zalo OA đều bắt buộc truyền `access_token` trong HTTP Header.

* **OA Access Token:** Có hiệu lực khoảng **25 giờ**.
* **Refresh Token:** Có hiệu lực khoảng **3 tháng** (dùng để backend tự động xin cấp lại `access_token` mới).

### Cách 1: Lấy nhanh để test bằng API Explorer

1. Trên `developers.zalo.me`, vào **Công cụ (Tools) → API Explorer**.
2. Chọn ứng dụng của bạn (*Patsoft AI Assistant*).
3. Chọn loại token là **OA Access Token**.
4. Chọn OA cần cấp quyền và xác nhận để nhận cặp `access_token` & `refresh_token`.

### Cách 2: Tự động gia hạn Access Token từ Backend

Khi `access_token` sắp hết hạn, ứng dụng web của bạn gửi request `POST` để lấy cặp token mới:

```http
POST https://oauth.zaloapp.com/v4/oa/access_token
Content-Type: application/x-www-form-urlencoded
secret_key: <APP_SECRET_KEY>

refresh_token=<REFRESH_TOKEN>&app_id=<APP_ID>&grant_type=refresh_token
```

---

## Bước 5: Cấu hình Webhook (Nhận tin nhắn theo thời gian thực)

Thay vì gọi API liên tục (polling) để kiểm tra tin nhắn mới, bạn nên cấu hình Webhook:

1. Ở menu bên trái, vào **API và Cấp quyền → Webhook**.
2. Nhập **Webhook URL** (một endpoint `POST` trên server của bạn, ví dụ: `https://your-domain.com/api/zalo/webhook`).
3. Bật các sự kiện cần nhận:
   * `user_send_text` (Khách gửi tin nhắn văn bản)
   * `user_send_image` (Khách gửi hình ảnh)
   * `user_send_file` (Khách gửi tập tin)
   * `follow` / `unfollow` (Khách quan tâm / bỏ quan tâm OA)

> **Lưu ý:** Server của bạn nên lưu lại `OA Secret Key` / `App Secret Key` để kiểm tra chữ ký (`X-ZEvent-Signature`) đảm bảo request gửi đến Webhook đúng là từ Zalo.

---

## Bước 6: Danh sách các API Endpoint thường dùng

Tất cả các request dưới đây đều yêu cầu Header:

```http
access_token: <OA_ACCESS_TOKEN>
```

### 1. Lấy danh sách hội thoại gần nhất

```http
GET https://openapi.zalo.me/v2.0/oa/listrecentchat?data={"offset":0,"count":5}
```

* *Tham số `count`: Số lượng hội thoại mỗi lần lấy (tối đa thường là 10).*

### 2. Lấy lịch sử tin nhắn với một khách hàng cụ thể

```http
GET https://openapi.zalo.me/v2.0/oa/conversation?data={"user_id":"<USER_ID>","offset":0,"count":5}
```

### 3. Lấy thông tin chi tiết khách hàng

```http
GET https://openapi.zalo.me/v3.0/oa/user/detail?data={"user_id":"<USER_ID>"}
```

* *Trả về tên hiển thị, ảnh đại diện và thông tin chia sẻ (nếu khách hàng đã cung cấp).*

### 4. Lấy danh sách người dùng đã quan tâm OA

```http
GET https://openapi.zalo.me/v3.0/oa/user/getlist?data={"offset":0,"count":50}
```

### 5. Trả lời tin nhắn tư vấn khách hàng (Văn bản)

```http
POST https://openapi.zalo.me/v3.0/oa/message/cs
Content-Type: application/json
access_token: <OA_ACCESS_TOKEN>

{
  "recipient": {
    "user_id": "<USER_ID_KHACH_HANG>"
  },
  "message": {
    "text": "Chào bạn, Patsoft có thể hỗ trợ gì cho bạn ạ?"
  }
}
```