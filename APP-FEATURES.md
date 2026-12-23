# PAIA — Tài liệu Tính năng & Kiến trúc Dự án

**PAIA (Patsoft AI Assistant)** là ứng dụng quản trị bán hàng và chăm sóc khách hàng đa kênh (Flutter Web / Desktop / Mobile), kết nối trực tiếp **Zalo Official Account (OA)**, **Odoo ERP (JSON-RPC)** và **Google Gemini AI**, kết hợp giao diện **GenUI** dựng widget động.

---

## 1. Cấu trúc điều hướng chính (LeftBar)

Thanh điều hướng bên trái (`lib/views/layout/left_bar.dart`) gồm 4 phân hệ chính:

1. **Tổng quan (`/dashboard`)** — `lib/views/ui/dashboard_screen.dart`
   - Hiển thị số liệu thực tế từ Odoo (`OdooRpcService.fetchDashboardSummary()`):
     - Tổng số khách hàng (`res.partner`, `customer_rank > 0`).
     - Tổng số sản phẩm (`product.template`).
     - Tổng số đơn hàng & tỷ lệ đơn đã chốt (`sale.order`).
     - Tổng doanh thu & doanh thu đơn đã chốt (`sale` / `done`).
   - Biểu đồ kết hợp Cột + Đường (`SfCartesianChart`) hiển thị doanh thu (triệu VNĐ) và số đơn hàng theo 12 tháng (`T1`–`T12`), cùng thống kê chi tiết đơn đã chốt vs báo giá/chờ xử lý.
   - Bản đồ địa lý được giữ trong mã nguồn (tạm ẩn khỏi giao diện chính).

2. **Chat (`/chat`)** — `lib/views/ui/chat_screen.dart`
   - **Tích hợp Zalo OA Thật (`ZaloOaService`)** song song với **Zalo Mockup (`ZaloBridge` / `/zalo`)**:
     - Tự động tải danh sách hội thoại gần nhất (`/v2.0/oa/listrecentchat`) và thông tin người dùng (`/v3.0/oa/user/detail`) ngay khi mở `/chat`.
     - Hỗ trợ phân trang lịch sử tin nhắn (`/v2.0/oa/conversation` với `offset`), tải mặc định **30 tin gần nhất** (tối đa 50) khi mở hội thoại và ghép nối tin mới khi polling.
     - **Polling thông minh (chưa cần Webhook)**:
       - Chu kỳ cơ sở 5 giây, tự giãn lên 10s → 15s → 30s khi không có tin mới (adaptive backoff).
       - Chỉ gọi `/conversation` khi phát hiện `lastTimeText | lastMessage` của hội thoại thay đổi.
       - Tự tạm dừng khi ẩn tab / xuống nền (`WidgetsBindingObserver`) và chạy lại khi quay về app.
       - Chống trùng trả lời toàn cục (`_globalAutoRepliedOaMsgIds`, `_globalInFlightOaThreads`).
   - **AI Tự động đọc Odoo & trả lời Zalo OA**:
     - Nút bật/tắt nhanh **`AI tự động` / `AI tạm tắt`** trên thanh tiêu đề.
     - Khi có tin nhắn mới từ khách, hệ thống tự động nạp danh mục sản phẩm từ Odoo (`buildOdooContextForAi`), gọi **Gemini AI** soạn câu trả lời theo tồn kho/giá thực tế và gửi thẳng sang Zalo OA của khách.
     - Nút **`AI gợi ý`** ở khung nhập cho phép AI soạn nháp vào ô chat để nhân viên xem/sửa trước khi gửi.
   - **Luồng Trình Giám đốc duyệt giá & Chốt đơn Odoo**:
     - Tự động trích xuất sản phẩm, số lượng, đơn giá đề xuất từ hội thoại (`extractQuoteForApproval`) và hiển thị thẻ **Trình Giám đốc duyệt giá**.
     - Khi bấm **`Duyệt & Gửi Báo Giá + VietQR`**:
       1. Trích xuất SĐT khách hàng từ nội dung chat hoặc `shared_info.phone` của Zalo OA.
       2. Tạo/lấy khách hàng trên Odoo (`createCustomer`) theo đúng tên contact Zalo + SĐT.
       3. Tạo báo giá trên Odoo (`createQuotation`, chuyển trạng thái sang `booked`/`sent`).
       4. Gửi tin nhắn báo giá chính thức kèm thông tin đặt cọc 30% và cú pháp `COC <Mã SO>` sang Zalo khách hàng.
     - **Xác nhận cọc & Chốt đơn (`sale`)**:
       - Nếu khách gửi ảnh biên lai (luồng mockup/Vision): hiển thị thẻ `Gemini Vision · Đối soát biên lai cọc`.
       - Nếu khách chỉ nhắn xác nhận chuyển khoản bằng text (không gửi ảnh): hiển thị thẻ **`Nhắc kiểm tra chuyển khoản · <Mã SO>`** để Admin/Sếp đối soát tài khoản ngân hàng và bấm **`Duyệt chốt sale (<Mã SO>)`**.
       - Trên thẻ báo giá đã duyệt cũng có nút **`Xác nhận đã nhận cọc & Chốt đơn`** để chốt trực tiếp bất kỳ lúc nào.
       - Khi chốt: tự động tra cứu đúng `id` báo giá theo mã `S00...` (`findQuotationIdByName`), xác nhận thành Sales Order (`sale`) trên Odoo và gửi tin nhắn hoàn tất sang Zalo OA.
       - Trạng thái đơn hàng (`draft` → `to_book` → `booked` → `verifying` → `sale`) được nhận diện bền vững ngay cả sau khi reload trang.
   - **Patsoft AI Assistant (PAIA - GenUI)** (`lib/genui/`):
     - Trợ lý nội bộ gắn trong danh sách phòng chat (`/chat`), hỗ trợ render UI động (`kpi_grid`, `bar_chart`, `data_table`, `quick_actions`, `info_banner`).
     - 2 tác vụ chính gọi dữ liệu thật từ Odoo:
       - **`Xem doanh thu`**: Gọi `OdooRpcService.fetchDashboardSummary()`, vẽ biểu đồ doanh thu 12 tháng từ Odoo.
       - **`Xem đơn hàng gần nhất`**: Gọi `OdooRpcService.fetchRecentOrders(limit: 10)`, hiển thị bảng 10 đơn hàng gần nhất (`Mã đơn`, `Khách hàng`, `Ngày đặt`, `Giá trị`, `Trạng thái`).

3. **Khách hàng (`/customers`)** — `lib/views/ui/customers_screen.dart`
   - Lấy danh sách khách hàng thật từ Odoo (`res.partner` với `customer_rank > 0`, lọc theo `company_id` đang chọn) hiển thị dạng bảng full-width có viền.
   - Hỗ trợ tìm kiếm và bấm vào từng khách hàng để xem thông tin chi tiết cùng danh sách đơn hàng (`sale.order`) của khách hàng đó.

4. **Cấu hình (`/settings`)** — `lib/views/ui/ai_config_screen.dart`
   - Lưu cấu hình vào `SharedPreferences` (`paia_ai_config`):
     - **Google Gemini AI**: API Key, Model (`gemini-2.5-flash`, `gemini-2.5-pro`, v.v.), System Context / Prompt kịch bản tư vấn, Temperature, Max Output Tokens.
     - **Odoo ERP**: URL server, Database, Username, Password / API Key, nút tải danh sách & chọn Công ty (`res.company`).
     - **Zalo Official Account (OA)**: Bật/tắt tích hợp, App ID, App Secret Key, OA Access Token, Refresh Token, OA Secret, nút kiểm tra kết nối (`getoa`) và gia hạn token (`refreshAccessToken`).

5. **Zalo Mockup (`/zalo`)** — `lib/views/ui/zalo_screen.dart`
   - Màn hình mô phỏng giao diện Zalo dùng để test đa tab real-time (`ZaloBridge` qua `BroadcastChannel` / `localStorage` trên Web) cùng các kịch bản mẫu (gửi báo giá, gửi ảnh chuyển khoản giả lập).

---

## 2. Kiến trúc Service & Backend Proxy

| Thành phần | Đường dẫn | Vai trò |
| :--- | :--- | :--- |
| **Odoo RPC Service** | `lib/helper/services/odoo_rpc_service.dart` | Gọi JSON-RPC tới Odoo (`res.partner`, `res.company`, `product.template`, `product.product`, `sale.order`); tạo KH, báo giá, chốt SO; cung cấp context sản phẩm cho AI. |
| **Zalo OA Service** | `lib/helper/services/zalo_oa_service.dart` | Kết nối Zalo OA Open API v2/v3 (`getoa`, `listrecentchat`, `conversation` phân trang, `user/detail`, `message/cs`) và OAuth v4 (`refreshAccessToken`). |
| **Gemini API Service** | `lib/helper/services/gemini_api_service.dart` | Gọi Google Gemini `generateContent` kèm ngữ cảnh sản phẩm Odoo, lịch sử hội thoại và trích xuất JSON báo giá. |
| **Zalo AI API Service** | `lib/helper/services/zalo_ai_api_service.dart` | Lớp trung gian điều phối AI cho luồng Zalo ↔ Chat (xử lý tin nhắn khách, trích xuất form báo giá, đối soát biên lai, tạo mẫu tin nhắn duyệt/từ chối/chốt đơn). |
| **Zalo Bridge** | `lib/helper/services/zalo_bridge*.dart` | Đồng bộ tin nhắn real-time giữa `/zalo` và `/chat` trên Web (mockup) và định nghĩa model `ZaloBridgeMessage`. |
| **GenUI Module** | `lib/genui/` | Kiến trúc render UI động (`GenUiChatDrawer`, `GenUiChatController`, `MockGenUiTransport`, catalog widget biểu đồ/bảng/KPI). |
| **Local CORS Proxy** | `tool/odoo_proxy.py` | Proxy Python local tại `http://localhost:8063` chuyển tiếp request sang Odoo (`:8066`), `/zalo-api` (`openapi.zalo.me`), `/zalo-oauth` (`oauth.zaloapp.com`), có `Access-Control-Max-Age: 86400` để cache CORS preflight. |
| **Vercel Config** | `vercel.json` | Cấu hình rewrite route khi deploy Web lên Vercel (`/jsonrpc`, `/zalo-api/*`, `/zalo-oauth/*`, SPA fallback). |

---

## 3. Giao diện, Theme & Đa ngôn ngữ

- **Màu chủ đạo**: `#EE1C4A` (cấu hình trong hệ thống theme `lib/helper/theme/`).
- **Chế độ Sáng / Tối (Light / Dark Mode)**: Hỗ trợ chuyển đổi mượt mà trên toàn bộ màn hình (`AppNotifier`, `ThemeCustomizer`), kể cả khung chat và thanh bên trái.
- **Widget dùng chung**: `AppInput` (`lib/widgets/app_input.dart`) chuẩn hóa kiểu dáng input/textarea trên `/chat` và `/settings`.
- **Responsive**: Tối ưu hiển thị cả Desktop và Mobile (TopBar, LeftBar thu gọn, chuyển đổi danh sách ↔ khung chat trên màn hình nhỏ).

---

## 4. Hướng dẫn chạy môi trường Dev

1. **Chạy Local CORS Proxy** (để Flutter Web gọi được Odoo & Zalo OA không bị lỗi CORS):
   ```bash
   python3 tool/odoo_proxy.py
   ```
2. **Chạy ứng dụng Flutter Web ở port cố định `8080`**:
   ```bash
   flutter run -d chrome --web-port 8080
   ```
3. Mở `/settings` để nhập thông tin **Odoo**, **Gemini API Key** và **Zalo OA Access Token**, bấm **Lưu cấu hình**, sau đó sử dụng tại `/dashboard`, `/chat`, `/customers`.
