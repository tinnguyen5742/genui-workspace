import 'dart:convert';
import 'dart:io';

import 'package:flutter_core/genui/models/genui_models.dart';
import 'package:flutter_core/helper/services/odoo_rpc_service.dart';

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

    // 2. Kịch bản Xem doanh thu 12 tháng từ Odoo
    if (q.contains('kpi') ||
        q.contains('doanh thu') ||
        q.contains('biểu đồ') ||
        q.contains('thống kê') ||
        q.contains('báo cáo')) {
      try {
        final summary = await OdooRpcService.instance.fetchDashboardSummary();
        final monthlyTotals = List<double>.filled(12, 0);
        double totalRevenue = 0;
        int confirmedCount = 0;
        double confirmedRevenue = 0;

        for (final order in summary.orders) {
          totalRevenue += order.amountTotal;
          if (order.state == 'sale' || order.state == 'done') {
            confirmedCount++;
            confirmedRevenue += order.amountTotal;
          }
          final dt = DateTime.tryParse(order.dateOrder.replaceFirst(' ', 'T'));
          if (dt != null && dt.month >= 1 && dt.month <= 12) {
            monthlyTotals[dt.month - 1] += order.amountTotal / 1000000.0;
          }
        }

        String formatMillion(double v) {
          if (v >= 1000000000) {
            return '${(v / 1000000000).toStringAsFixed(2)} tỷ';
          }
          return '${(v / 1000000).toStringAsFixed(1)} tr';
        }

        final points = List.generate(
          12,
          (i) => {
            'x': 'T${i + 1}',
            'y': double.parse(monthlyTotals[i].toStringAsFixed(1)),
          },
        );

        return GenUiTransportResponse(
          text:
              'Dữ liệu doanh thu 12 tháng mới nhất được lấy trực tiếp từ Odoo (${summary.orders.length} đơn hàng):',
          surface: GenUiSurfacePayload(
            surfaceId: 'kpi_chart_${DateTime.now().millisecondsSinceEpoch}',
            components: [
              GenUiComponentNode(
                type: 'kpi_grid',
                props: {
                  'items': [
                    {
                      'label': 'Tổng doanh thu',
                      'value': formatMillion(totalRevenue),
                      'delta': '${summary.orders.length} đơn',
                      'positive': true,
                    },
                    {
                      'label': 'Đã chốt (sale)',
                      'value': formatMillion(confirmedRevenue),
                      'delta': '$confirmedCount đơn',
                      'positive': true,
                    },
                    {
                      'label': 'Khách hàng',
                      'value': '${summary.customerCount}',
                      'delta': 'Odoo',
                      'positive': true,
                    },
                    {
                      'label': 'Sản phẩm',
                      'value': '${summary.productCount}',
                      'delta': 'Odoo',
                      'positive': true,
                    },
                  ],
                },
              ),
              GenUiComponentNode(
                type: 'bar_chart',
                props: {
                  'title': 'Doanh thu 12 tháng từ Odoo (Triệu VNĐ)',
                  'points': points,
                },
              ),
              const GenUiComponentNode(
                type: 'quick_actions',
                props: {
                  'title': 'Thao tác tiếp theo',
                  'actions': [
                    {
                      'label': 'Xem đơn hàng gần nhất',
                      'prompt': 'Xem đơn hàng gần nhất',
                    },
                    {'label': 'Mở Dashboard', 'route': '/dashboard'},
                  ],
                },
              ),
            ],
          ),
        );
      } catch (e) {
        return GenUiTransportResponse(
          text: 'Không lấy được dữ liệu doanh thu từ Odoo.',
          surface: GenUiSurfacePayload(
            surfaceId: 'odoo_err_${DateTime.now().millisecondsSinceEpoch}',
            components: [
              GenUiComponentNode(
                type: 'info_banner',
                props: {
                  'variant': 'warning',
                  'title': 'Lỗi kết nối Odoo',
                  'message': e.toString().replaceFirst('Exception: ', ''),
                },
              ),
            ],
          ),
        );
      }
    }

    // 3. Kịch bản Xem 10 đơn hàng gần nhất từ Odoo
    if (q.contains('đơn hàng') ||
        q.contains('gần nhất') ||
        q.contains('danh sách') ||
        q.contains('bảng') ||
        q.contains('table')) {
      try {
        final orders = await OdooRpcService.instance.fetchRecentOrders(
          limit: 10,
        );

        String formatMoney(double v) {
          final rounded = v.round().toString();
          final buf = StringBuffer();
          for (var i = 0; i < rounded.length; i++) {
            final rev = rounded.length - i;
            buf.write(rounded[i]);
            if (rev > 1 && rev % 3 == 1) buf.write(',');
          }
          return '$buf đ';
        }

        String stateLabel(String s) => switch (s) {
          'sale' => 'Đã chốt (sale)',
          'done' => 'Hoàn thành',
          'sent' => 'Đã gửi BG',
          'cancel' => 'Đã hủy',
          _ => 'Báo giá (draft)',
        };

        final rows = orders.map((o) {
          final dateStr = o.dateOrder.length >= 10
              ? o.dateOrder.substring(0, 10)
              : o.dateOrder;
          return [
            o.name,
            o.partnerName.isNotEmpty ? o.partnerName : 'Khách lẻ',
            dateStr,
            formatMoney(o.amountTotal),
            stateLabel(o.state),
          ];
        }).toList();

        return GenUiTransportResponse(
          text:
              'Đây là ${orders.length} đơn hàng gần nhất được lấy trực tiếp từ Odoo:',
          surface: GenUiSurfacePayload(
            surfaceId: 'table_${DateTime.now().millisecondsSinceEpoch}',
            components: [
              GenUiComponentNode(
                type: 'data_table',
                props: {
                  'title': '10 đơn hàng gần nhất (Odoo)',
                  'columns': [
                    'Mã đơn',
                    'Khách hàng',
                    'Ngày đặt',
                    'Giá trị',
                    'Trạng thái',
                  ],
                  'rows': rows,
                },
              ),
              const GenUiComponentNode(
                type: 'quick_actions',
                props: {
                  'title': 'Thao tác nhanh',
                  'actions': [
                    {'label': 'Xem doanh thu', 'prompt': 'Xem doanh thu'},
                    {'label': 'Mở Khách hàng', 'route': '/customers'},
                  ],
                },
              ),
            ],
          ),
        );
      } catch (e) {
        return GenUiTransportResponse(
          text: 'Không lấy được danh sách đơn hàng từ Odoo.',
          surface: GenUiSurfacePayload(
            surfaceId: 'odoo_err_${DateTime.now().millisecondsSinceEpoch}',
            components: [
              GenUiComponentNode(
                type: 'info_banner',
                props: {
                  'variant': 'warning',
                  'title': 'Lỗi kết nối Odoo',
                  'message': e.toString().replaceFirst('Exception: ', ''),
                },
              ),
            ],
          ),
        );
      }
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
              'title': 'Thử ngay các chức năng PAIA',
              'actions': [
                {'label': 'Xem doanh thu', 'prompt': 'Xem doanh thu'},
                {
                  'label': 'Xem đơn hàng gần nhất',
                  'prompt': 'Xem đơn hàng gần nhất',
                },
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
