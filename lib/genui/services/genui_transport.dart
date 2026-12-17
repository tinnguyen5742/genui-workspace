import 'dart:convert';
import 'dart:io';

import 'package:flutter_core/genui/models/genui_models.dart';

class GenUiTransportResponse {
  final String text;
  final GenUiSurfacePayload? surface;

  const GenUiTransportResponse({required this.text, this.surface});
}

/// Interface giao tiếp giữa GenUI Controller và AI Backend / Mock.
abstract class GenUiTransport {
  String get modeLabel;

  Future<GenUiTransportResponse> sendMessage({
    required String prompt,
    required List<GenUiMessage> history,
    GenUiUserAction? action,
  });
}

/// Transport giả lập (Mock/Demo) trả về các payload GenUI động theo ngữ cảnh.
class MockGenUiTransport implements GenUiTransport {
  @override
  String get modeLabel => 'Demo (Mock)';

  @override
  Future<GenUiTransportResponse> sendMessage({
    required String prompt,
    required List<GenUiMessage> history,
    GenUiUserAction? action,
  }) async {
    await Future.delayed(const Duration(milliseconds: 650));

    // 1. Xử lý khi người dùng tương tác trực tiếp trên UI do AI sinh ra (Submit form / bấm nút)
    if (action != null) {
      if (action.actionId == 'submit_task_form') {
        final title = action.payload['title']?.toString().trim() ?? '';
        final priority = action.payload['priority']?.toString() ?? 'Trung bình';
        final assignee = action.payload['assignee']?.toString().trim() ?? '';

        return GenUiTransportResponse(
          text: 'Đã tiếp nhận dữ liệu từ form tương tác của bạn:',
          surface: GenUiSurfacePayload(
            surfaceId: 'form_result_${DateTime.now().millisecondsSinceEpoch}',
            components: [
              GenUiComponentNode(
                type: 'info_banner',
                props: {
                  'variant': 'success',
                  'title': 'Tạo công việc thành công',
                  'message':
                      'Tiêu đề: ${title.isEmpty ? "(Chưa nhập)" : title}\n'
                      'Mức độ: $priority\n'
                      'Phụ trách: ${assignee.isEmpty ? "Tự động phân công" : assignee}',
                },
              ),
              const GenUiComponentNode(
                type: 'quick_actions',
                props: {
                  'title': 'Bước tiếp theo',
                  'actions': [
                    {'label': 'Xem Lịch (Calendar)', 'route': '/app/calendar'},
                    {'label': 'Về Office chat', 'route': '/chat'},
                  ],
                },
              ),
            ],
          ),
        );
      }

      return GenUiTransportResponse(
        text: 'Đã xử lý hành động "${action.label}".',
        surface: GenUiSurfacePayload(
          surfaceId: 'action_${DateTime.now().millisecondsSinceEpoch}',
          components: [
            GenUiComponentNode(
              type: 'info_banner',
              props: {
                'variant': 'info',
                'title': 'Phản hồi sự kiện',
                'message': 'Payload nhận được: ${jsonEncode(action.payload)}',
              },
            ),
          ],
        ),
      );
    }

    final q = prompt.toLowerCase();

    // 2. Kịch bản KPI & Biểu đồ
    if (q.contains('kpi') ||
        q.contains('doanh thu') ||
        q.contains('biểu đồ') ||
        q.contains('thống kê') ||
        q.contains('báo cáo')) {
      return GenUiTransportResponse(
        text:
            'Dưới đây là tổng hợp KPI và biểu đồ doanh thu tuần vừa qua được dựng bằng GenUI:',
        surface: GenUiSurfacePayload(
          surfaceId: 'kpi_chart_${DateTime.now().millisecondsSinceEpoch}',
          components: const [
            GenUiComponentNode(
              type: 'kpi_grid',
              props: {
                'items': [
                  {
                    'label': 'Doanh thu tháng',
                    'value': '1.28 tỷ',
                    'delta': '+14.2%',
                    'positive': true,
                  },
                  {
                    'label': 'Đơn hoàn thành',
                    'value': '342',
                    'delta': '+8.5%',
                    'positive': true,
                  },
                  {
                    'label': 'Tỷ lệ lỗi',
                    'value': '1.2%',
                    'delta': '-0.4%',
                    'positive': true,
                  },
                  {
                    'label': 'Khách hàng mới',
                    'value': '58',
                    'delta': '+12%',
                    'positive': true,
                  },
                ],
              },
            ),
            GenUiComponentNode(
              type: 'bar_chart',
              props: {
                'title': 'Sản lượng theo ngày (Triệu VNĐ)',
                'points': [
                  {'x': 'T2', 'y': 145},
                  {'x': 'T3', 'y': 190},
                  {'x': 'T4', 'y': 168},
                  {'x': 'T5', 'y': 230},
                  {'x': 'T6', 'y': 265},
                  {'x': 'T7', 'y': 210},
                ],
              },
            ),
          ],
        ),
      );
    }

    // 3. Kịch bản Bảng dữ liệu (Data Table)
    if (q.contains('đơn hàng') ||
        q.contains('danh sách') ||
        q.contains('bảng') ||
        q.contains('table') ||
        q.contains('nhân viên')) {
      return GenUiTransportResponse(
        text:
            'Mình đã tổng hợp danh sách đơn hàng gần nhất dưới dạng bảng động:',
        surface: GenUiSurfacePayload(
          surfaceId: 'table_${DateTime.now().millisecondsSinceEpoch}',
          components: const [
            GenUiComponentNode(
              type: 'data_table',
              props: {
                'title': 'Đơn hàng cần xử lý hôm nay',
                'columns': ['Mã đơn', 'Khách hàng', 'Giá trị', 'Trạng thái'],
                'rows': [
                  ['ORD-1024', 'Bao bì Minh Anh', '45.2M', 'Hoàn thành'],
                  ['ORD-1025', 'Thực phẩm An Phát', '78.0M', 'Đang giao'],
                  ['ORD-1026', 'Siêu thị EcoMart', '31.5M', 'Chờ duyệt'],
                  ['ORD-1027', 'Vận tải Phương Nam', '62.8M', 'Hoàn thành'],
                ],
              },
            ),
            GenUiComponentNode(
              type: 'quick_actions',
              props: {
                'title': 'Thao tác nhanh',
                'actions': [
                  {'label': 'Xem Biểu đồ', 'prompt': 'Xem KPI & Biểu đồ'},
                  {'label': 'Mở Table Screen', 'route': '/components/table'},
                ],
              },
            ),
          ],
        ),
      );
    }

    // 4. Kịch bản Form tương tác động
    if (q.contains('form') ||
        q.contains('tạo') ||
        q.contains('lịch') ||
        q.contains('việc') ||
        q.contains('nhập')) {
      return GenUiTransportResponse(
        text:
            'Mình đã tạo nhanh biểu mẫu giao việc. Bạn nhập thông tin và bấm Gửi để xem GenUI phản hồi:',
        surface: GenUiSurfacePayload(
          surfaceId: 'form_${DateTime.now().millisecondsSinceEpoch}',
          components: const [
            GenUiComponentNode(
              type: 'action_form',
              props: {
                'actionId': 'submit_task_form',
                'title': 'Tạo công việc mới',
                'submitLabel': 'Gửi cho AI xử lý',
                'fields': [
                  {
                    'key': 'title',
                    'label': 'Tên công việc',
                    'hint': 'VD: Kiểm tra tiến độ lô hàng A1',
                    'type': 'text',
                  },
                  {
                    'key': 'assignee',
                    'label': 'Người phụ trách',
                    'hint': 'VD: Nguyễn Văn A',
                    'type': 'text',
                  },
                  {
                    'key': 'priority',
                    'label': 'Mức độ ưu tiên',
                    'type': 'select',
                    'options': ['Thấp', 'Trung bình', 'Cao', 'Khẩn cấp'],
                    'defaultValue': 'Cao',
                  },
                ],
              },
            ),
          ],
        ),
      );
    }

    // 5. Kịch bản Điều hướng nhanh trong FlutterCore
    if (q.contains('mở') ||
        q.contains('chức năng') ||
        q.contains('menu') ||
        q.contains('điều hướng')) {
      return GenUiTransportResponse(
        text: 'Bạn có thể chuyển nhanh tới các phân hệ có sẵn trong ứng dụng:',
        surface: GenUiSurfacePayload(
          surfaceId: 'nav_${DateTime.now().millisecondsSinceEpoch}',
          components: const [
            GenUiComponentNode(
              type: 'quick_actions',
              props: {
                'title': 'Điều hướng nhanh',
                'actions': [
                  {'label': 'Office chat', 'route': '/chat'},
                  {'label': 'Calendar', 'route': '/app/calendar'},
                  {'label': 'Email Inbox', 'route': '/email/inbox'},
                  {'label': 'Charts', 'route': '/components/chart'},
                ],
              },
            ),
          ],
        ),
      );
    }

    // 6. Mặc định: giới thiệu khả năng của GenUI Demo
    return GenUiTransportResponse(
      text:
          'Mình đang chạy ở chế độ GenUI Demo. Bạn thử chọn một yêu cầu bên dưới để xem AI tự lắp ghép Widget động nhé:',
      surface: GenUiSurfacePayload(
        surfaceId: 'welcome_${DateTime.now().millisecondsSinceEpoch}',
        components: [
          GenUiComponentNode(
            type: 'info_banner',
            props: {
              'variant': 'info',
              'title': 'Bạn vừa hỏi: "$prompt"',
              'message':
                  'Thay vì chỉ trả lời text, GenUI trả về JSON cấu trúc (KPI, Biểu đồ, Bảng, Form, Nút điều hướng) và Flutter render thành Widget thật.',
            },
          ),
          const GenUiComponentNode(
            type: 'quick_actions',
            props: {
              'title': 'Thử ngay các mẫu GenUI',
              'actions': [
                {'label': 'Xem KPI & Biểu đồ', 'prompt': 'Xem KPI & Biểu đồ'},
                {'label': 'Danh sách đơn hàng', 'prompt': 'Danh sách đơn hàng'},
                {'label': 'Tạo form công việc', 'prompt': 'Tạo form công việc'},
                {'label': 'Mở nhanh chức năng', 'prompt': 'Mở nhanh chức năng'},
              ],
            },
          ),
        ],
      ),
    );
  }
}

/// Template kết nối API thật (REST / Backend A2UI Agent) khi sẵn sàng chuyển từ Mock sang API.
class ApiGenUiTransport implements GenUiTransport {
  final String endpointUrl;
  final String? bearerToken;

  ApiGenUiTransport({required this.endpointUrl, this.bearerToken});

  @override
  String get modeLabel => 'API';

  @override
  Future<GenUiTransportResponse> sendMessage({
    required String prompt,
    required List<GenUiMessage> history,
    GenUiUserAction? action,
  }) async {
    final client = HttpClient();
    try {
      final uri = Uri.parse(endpointUrl);
      final request = await client.postUrl(uri);
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      if (bearerToken != null && bearerToken!.isNotEmpty) {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $bearerToken',
        );
      }

      final payload = {
        'prompt': prompt,
        if (action != null) 'action': action.toJson(),
        'history': history
            .map(
              (m) => {'role': m.isUser ? 'user' : 'assistant', 'text': m.text},
            )
            .toList(),
      };
      request.add(utf8.encode(jsonEncode(payload)));

      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final rawBody = await response.transform(utf8.decoder).join();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}: $rawBody');
      }

      final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
      final text = decoded['text']?.toString() ?? '';
      final surfaceJson = decoded['surface'];
      return GenUiTransportResponse(
        text: text,
        surface: surfaceJson is Map
            ? GenUiSurfacePayload.fromJson(
                Map<String, dynamic>.from(surfaceJson),
              )
            : null,
      );
    } finally {
      client.close(force: true);
    }
  }
}
