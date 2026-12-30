# Đặc tả API Webhook Zalo & Proxy cho dự án PAIA

Tài liệu này mô tả đầy đủ các endpoint, định dạng dữ liệu và yêu cầu kỹ thuật để team Backend xây dựng **API Webhook Zalo OA** và **Proxy trung gian** kết nối với ứng dụng Flutter Web **PAIA** (`https://admin.patsoft.io.vn`).

---

## 1. Bối cảnh & Mục tiêu

- Hiện tại frontend (`lib/helper/services/zalo_oa_service.dart`) đang lấy tin nhắn bằng cơ chế polling (`/v2.0/oa/listrecentchat` và `/v2.0/oa/conversation`).
- Cần xây dựng Backend đặt tại **IP Việt Nam** (để tránh lỗi Zalo OA `-501: Personal information is limited due to IP address`) đảm nhận 3 việc:
  1. **Nhận Webhook** real-time từ Zalo OA (`POST /webhook/zalo`).
  2. **Lưu trữ & cung cấp sự kiện mới** cho frontend `/chat` (thay thế polling trực tiếp sang Zalo).
  3. **Proxy trung gian** chuyển tiếp các lời gọi từ frontend tới Zalo OA OpenAPI, Zalo OAuth v4 và Odoo JSON-RPC (giữ tương thích với code Flutter hiện tại).

---

## 2. Yêu cầu kỹ thuật bắt buộc

1. **HTTPS hợp lệ** cho URL Webhook khai báo trên Zalo Developers (Zalo không chấp nhận HTTP).
2. **Phản hồi nhanh (`< 2 giây`)**: `POST /webhook/zalo` luôn trả về `HTTP 200` sớm nhất có thể; mọi xử lý nặng (gọi AI, đồng bộ Odoo, gọi `user/detail`) nên chạy bất đồng bộ ở background worker.
3. **Xác thực chữ ký Webhook (`X-ZEvent-Signature`)**:
   - Công thức: `mac = sha256(appId + rawBody + timestamp + oaSecretKey)`
   - Header Zalo gửi: `X-ZEvent-Signature: mac=<hex_string>`
   - Nếu có cấu hình `ZALO_OA_SECRET` mà chữ ký không khớp → trả `401`.
4. **Chống trùng sự kiện (Idempotency)**: Deduplicate theo `msg_id` (Zalo có thể retry webhook nếu mạng chậm).
5. **Giới hạn IP / CORS**:
   - Server gọi ra `https://openapi.zalo.me` phải dùng **IP Việt Nam** (và thêm vào IP Whitelist trên Zalo Developers nếu có bật).
   - Cho phép CORS từ `https://admin.patsoft.io.vn` (và `http://localhost:*` khi dev).
6. **Không hardcode `ZALO_ACCESS_TOKEN`**: Token do người dùng/hệ thống cấu hình và có cơ chế gia hạn qua OAuth v4 (`refresh_token` chỉ dùng được **1 lần**, mỗi lần refresh phải lưu lại cặp token mới nhất).

---

## 3. Danh sách Endpoint cần xây dựng

### 3.1. Nhóm A — Webhook nhận từ Zalo OA & Health Check

#### `GET /health`
Kiểm tra trạng thái dịch vụ.
- **Response `200 OK`**:
```json
{
  "status": "ok",
  "service": "paia-webhook",
  "events_buffered": 12
}
```

#### `POST /webhook/zalo`
Endpoint khai báo trên **Zalo Developers → Webhook**.
- **Headers**:
  - `Content-Type: application/json`
  - `X-ZEvent-Signature: mac=<sha256>`
- **Các `event_name` cần xử lý**:
  - `user_send_text` (khách nhắn văn bản / hỏi giá / báo chuyển khoản)
  - `user_send_image` (khách gửi ảnh biên lai chuyển khoản)
  - `user_send_file` (khách gửi tệp)
  - `oa_send_text` (đồng bộ tin nhắn nhân viên gửi từ Zalo OA Manager)
- **Payload mẫu từ Zalo**:
```json
{
  "app_id": "2750941391123114102",
  "event_name": "user_send_text",
  "timestamp": "1798600000000",
  "sender": { "id": "2324604497612693499" },
  "recipient": { "id": "653902105428632996" },
  "message": {
    "msg_id": "abc123",
    "text": "Cho mình xin báo giá 500 hộp carton",
    "attachments": []
  }
}
```
- **Response `200 OK`**:
```json
{ "status": "received" }
```

---

### 3.2. Nhóm B — API trả sự kiện & lịch sử cho Frontend (`/chat`)

#### `GET /api/zalo/events?since_ts={timestamp_ms}`
Trả về các tin nhắn/sự kiện mới hơn `since_ts` (phục vụ real-time). *(Khuyến nghị về lâu dài nâng cấp thêm SSE `/api/zalo/stream` hoặc WebSocket `/ws/zalo`).*
- **Response `200 OK`**:
```json
{
  "events": [
    {
      "event_name": "user_send_text",
      "sender_id": "2324604497612693499",
      "recipient_id": "653902105428632996",
      "msg_id": "abc123",
      "text": "Cho mình xin báo giá 500 hộp carton",
      "attachments": [],
      "timestamp": 1798600000000
    }
  ]
}
```

#### `GET /api/zalo/threads` *(Khuyến nghị)*
Lấy danh sách hội thoại từ DB/storage của Backend (thay cho `/v2.0/oa/listrecentchat`), kèm `user_id`, `display_name`, `avatar`, `last_message`, `last_timestamp`.

#### `GET /api/zalo/threads/{user_id}/messages?limit=50&before_ts=...` *(Khuyến nghị)*
Lấy lịch sử tin nhắn đã lưu từ DB (giải quyết giới hạn `count <= 10` tin/lần gọi của Zalo API).

---

### 3.3. Nhóm C — Proxy tương thích với code Flutter hiện tại

Các endpoint sau đang được Flutter Web gọi trực tiếp qua cùng origin (`https://admin.patsoft.io.vn/...`, xem `lib/helper/services/zalo_oa_service.dart`, `lib/helper/services/odoo_rpc_service.dart` và `tool/odoo_proxy.py`):

#### `POST /zalo-proxy`
Chuyển tiếp request `GET` tới `https://openapi.zalo.me{path}`.
- **Request Body**:
```json
{
  "path": "/v2.0/oa/getoa",
  "accessToken": "<oa_access_token_tu_settings>"
}
```
- **Upstream**: `GET https://openapi.zalo.me{path}` với header `access_token: <accessToken>`.
- **Validation**: `path` phải bắt đầu bằng `/`, `accessToken` không được rỗng.
- **Response**: Trả nguyên status code, `Content-Type` và body JSON từ Zalo.

#### `ALL /zalo-api/{path}`
Chuyển tiếp tới `https://openapi.zalo.me/{path}` (giữ nguyên method, query string, body và các header `Content-Type`, `access_token`, `Authorization: Bearer ...` → map sang `access_token` nếu thiếu).
- Endpoint Flutter gọi chính: **`POST /zalo-api/v3.0/oa/message/cs`**
```json
{
  "recipient": { "user_id": "2324604497612693499" },
  "message": { "text": "Dạ em gửi anh báo giá ạ!" }
}
```

#### `ALL /zalo-oauth/{path}`
Chuyển tiếp tới `https://oauth.zaloapp.com/{path}` (giữ nguyên header `secret_key`, `Content-Type: application/x-www-form-urlencoded` và body).
- Endpoint Flutter gọi chính: **`POST /zalo-oauth/v4/oa/access_token`**
- Body: `refresh_token=...&app_id=...&grant_type=refresh_token`

#### `POST /jsonrpc`
Chuyển tiếp tới Odoo JSON-RPC (`https://odoo66.duckdns.org:8066/jsonrpc`).
- Body JSON-RPC 2.0 chuẩn (`service: "object"`, `method: "execute_kw"`).
- **Models Odoo đang dùng**:
  - `res.company` (`search_read`)
  - `res.partner` (`search_read`, `search_count`, `create`, `write`)
  - `product.template` / `product.product` (`search_read`, `search_count`)
  - `sale.order` (`search_read`, `read`, `create`, `write`, `action_confirm`)
  - `stock.picking` (`search_read` theo `origin`)

---

## 4. Tổng hợp 6 API gốc của Zalo OA dự án đang dùng

| # | Method | Zalo Endpoint | Chức năng trong PAIA | Lưu ý |
| :--- | :--- | :--- | :--- | :--- |
| 1 | `GET` | `/v2.0/oa/getoa` | Kiểm tra kết nối OA ở `/settings` | Không bị chặn `-501` theo IP |
| 2 | `GET` | `/v2.0/oa/listrecentchat` | Lấy danh sách hội thoại gần nhất | Chặn `-501` nếu IP ngoài VN |
| 3 | `GET` | `/v2.0/oa/conversation` | Lấy lịch sử tin nhắn 1 khách hàng | Bắt buộc **`count <= 10`** mỗi lần gọi (lỗi `-210` nếu vượt), dùng `offset` để phân trang |
| 4 | `GET` | `/v3.0/oa/user/detail` | Lấy tên, avatar, `shared_info.phone` | Chặn `-501` nếu IP ngoài VN |
| 5 | `POST` | `/v3.0/oa/message/cs` | Gửi tin nhắn tư vấn / báo giá / chốt đơn | Cần OA Access Token còn hạn |
| 6 | `POST` | `/v4/oa/access_token` | Gia hạn Access Token bằng Refresh Token | `refresh_token` chỉ dùng 1 lần |

---

## 5. Quy tắc nghiệp vụ & an toàn khi chạy trên OA công ty thật

- **Tránh trả lời xen vào khách hàng ERP/phần mềm thật**:
  - Hiện tại ứng dụng đang kết nối chung Zalo OA của công ty phần mềm/ERP.
  - Ở phía frontend đang lọc 2 lớp: bỏ qua tự động trả lời nếu tin nhắn chứa từ khóa `erp`, `phần mềm`, `odoo`, `triển khai`, `chuyển đổi số`, `crm`, `hrm`, `wms`, `mes`, `webhook`, `tích hợp api`, `source code`, `server`, `hosting`, `website`, `mobile app`, `tuyển dụng`, `bảo trì hệ thống`, `lỗi hệ thống`, `demo hệ thống` — **hoặc** khi AI trả về đúng chuỗi `[SKIP_REPLY]`.
  - Nếu Backend sau này tự xử lý gọi AI trong `POST /webhook/zalo`, cần giữ nguyên quy tắc lọc này (chỉ auto-reply khi là nhu cầu mua bán/tra cứu sản phẩm & đơn hàng; không gửi tin khi `[SKIP_REPLY]`).

---

## 6. Triển khai & Tích hợp với Docker hiện tại

- Stack hiện tại trong [docker-compose.yml](file:///Users/tinn/Documents/Coding/genui-workspace/docker-compose.yml):
  - `paia-app` (image `paia-app:latest`): chạy Nginx cổng `8080` + `odoo_proxy.py` cổng `8063`.
  - `paia-tunnel` (`cloudflare/cloudflared:latest`): route `https://admin.patsoft.io.vn` → `http://paia-app:8080`.
- Khi Backend webhook sẵn sàng, chỉ cần:
  1. Deploy Backend kèm HTTPS (hoặc thêm route `/webhook/` & `/api/` vào Nginx trong [Dockerfile](file:///Users/tinn/Documents/Coding/genui-workspace/Dockerfile)).
  2. Khai báo `https://<domain>/webhook/zalo` trên **Zalo Developers → Webhook** và bật các sự kiện `user_send_text`, `user_send_image`, `user_send_file`, `oa_send_text`.
  3. Cập nhật `lib/helper/services/zalo_oa_service.dart` và `lib/views/ui/chat_screen.dart` chuyển từ polling Zalo sang đọc `/api/zalo/events` (hoặc SSE/WebSocket).
