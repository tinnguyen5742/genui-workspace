import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OdooConfig {
  final String url;
  final String db;
  final int uid;
  final String apiKey;
  final int? companyId;
  final String companyName;
  final bool enabled;

  const OdooConfig({
    required this.url,
    required this.db,
    required this.uid,
    required this.apiKey,
    this.companyId,
    this.companyName = '',
    this.enabled = true,
  });

  static const _storageKey = 'paia_ai_config';

  static Future<OdooConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    String url = '';
    String db = '';
    String uidStr = '';
    String apiKey = '';
    int? companyId;
    String companyName = '';
    bool enabled = true;

    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        url = (data['odooUrl'] as String?)?.trim() ?? '';
        db = (data['odooDb'] as String?)?.trim() ?? '';
        uidStr = (data['odooUid'] as String?)?.trim() ?? '';
        apiKey = (data['odooApiKey'] as String?)?.trim() ?? '';
        companyId = (data['odooCompanyId'] as num?)?.toInt();
        companyName = (data['odooCompanyName'] as String?)?.trim() ?? '';
        enabled = data['enableOdoo'] as bool? ?? true;
      } catch (_) {
        // Fallback to defaults if stored config is invalid.
      }
    }

    final resolvedDb = db.isNotEmpty ? db : 'PAT';
    const apiProxyUrl = String.fromEnvironment('API_PROXY_URL');
    final resolvedUrl = kIsWeb
        ? (apiProxyUrl.isNotEmpty
              ? '$apiProxyUrl/jsonrpc'
              : (url.isNotEmpty ? url : 'http://localhost:8063/jsonrpc'))
        : (url.isNotEmpty ? url : 'https://odoo66.duckdns.org:8066/jsonrpc');

    return OdooConfig(
      url: resolvedUrl,
      db: resolvedDb,
      uid: int.tryParse(uidStr) ?? 2,
      apiKey: apiKey.isNotEmpty
          ? apiKey
          : '057d489c33d2ea26b2bc1614fd9e63f2a8448a09',
      companyId: companyId,
      companyName: companyName,
      enabled: enabled,
    );
  }
}

class OdooRpcService {
  OdooRpcService._();

  static final OdooRpcService instance = OdooRpcService._();
  final GetConnect _client = GetConnect(timeout: const Duration(seconds: 20));

  Future<dynamic> executeKw({
    required String model,
    required String method,
    List<dynamic> args = const [],
    Map<String, dynamic> kwargs = const {},
  }) async {
    final config = await OdooConfig.load();
    if (!config.enabled) {
      throw Exception('Kết nối Odoo ERP đang tắt trong mục Cấu hình.');
    }

    final mergedKwargs = Map<String, dynamic>.from(kwargs);
    if (config.companyId != null && model != 'res.company') {
      final existingContext = mergedKwargs['context'];
      final ctxMap = existingContext is Map
          ? Map<String, dynamic>.from(existingContext)
          : <String, dynamic>{};
      ctxMap['allowed_company_ids'] = [config.companyId];
      mergedKwargs['context'] = ctxMap;
    }

    final payload = {
      'jsonrpc': '2.0',
      'method': 'call',
      'params': {
        'service': 'object',
        'method': 'execute_kw',
        'args': [
          config.db,
          config.uid,
          config.apiKey,
          model,
          method,
          args,
          mergedKwargs,
        ],
      },
      'id': DateTime.now().millisecondsSinceEpoch,
    };

    debugPrint(
      '[OdooRPC] POST ${config.url} | db=${config.db} | uid=${config.uid} | company=${config.companyId ?? "default"} | model=$model | method=$method',
    );

    final response = await _client.post(
      config.url,
      payload,
      headers: {'Content-Type': 'application/json'},
    );

    debugPrint('[OdooRPC] Response ${response.statusCode} ($model.$method)');

    if (response.status.hasError) {
      final statusText = response.statusText ?? '';
      if (statusText.contains('XMLHttpRequest')) {
        throw Exception(
          'Trình duyệt chặn CORS khi gọi Odoo qua ${config.url}.\n'
          'Chạy `python3 tool/odoo_proxy.py` rồi cấu hình URL proxy:\n'
          '• Local web: `http://localhost:8063/jsonrpc`\n'
          '• Web qua tunnel: URL HTTPS của tunnel proxy tới cổng 8063.',
        );
      }
      throw Exception(
        statusText.isNotEmpty
            ? statusText
            : 'Không kết nối được Odoo (${response.statusCode})',
      );
    }

    final body = response.body;
    if (body is! Map) {
      throw Exception('Phản hồi từ Odoo không đúng định dạng JSON.');
    }

    if (body['error'] != null) {
      final err = body['error'];
      if (err is Map) {
        final data = err['data'];
        final msg = (data is Map ? data['message'] : null) ?? err['message'];
        throw Exception(msg?.toString() ?? 'Lỗi Odoo API');
      }
      throw Exception(err.toString());
    }

    return body['result'];
  }

  /// Lấy danh sách công ty (`res.company`) từ Odoo để chọn trong cấu hình.
  Future<List<OdooCompany>> fetchCompanies() async {
    final result = await executeKw(
      model: 'res.company',
      method: 'search_read',
      args: const [[]],
      kwargs: const {
        'fields': ['id', 'name'],
        'order': 'id asc',
      },
    );

    if (result is! List) return const [];
    return result
        .whereType<Map>()
        .map((e) => OdooCompany.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Lấy danh sách khách hàng thật từ model `res.partner` (lọc `customer_rank > 0` giống bộ lọc "Hóa đơn bán hàng" trên Odoo, loại bỏ nhân viên nội bộ).
  Future<List<OdooPartner>> fetchPartners({int limit = 50}) async {
    final config = await OdooConfig.load();
    final domain = <dynamic>[
      ['customer_rank', '>', 0],
      if (config.companyId != null)
        [
          'company_id',
          'in',
          [config.companyId, false],
        ],
    ];

    final result = await executeKw(
      model: 'res.partner',
      method: 'search_read',
      args: [domain],
      kwargs: {
        'fields': [
          'id',
          'name',
          'phone',
          'email',
          'street',
          'city',
          'is_company',
          'ref',
        ],
        'limit': limit,
        'order': 'id desc',
      },
    );

    if (result is! List) return const [];
    return result
        .whereType<Map>()
        .map((e) => OdooPartner.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Lấy danh sách sản phẩm thật (`product.template`) từ Odoo.
  /// Nếu có [searchQuery], ưu tiên tìm theo từ khóa trong câu hỏi của khách để không bị sót khi kho có nhiều SP.
  Future<List<OdooProduct>> fetchProducts({
    int limit = 200,
    String? searchQuery,
  }) async {
    final config = await OdooConfig.load();
    final baseDomain = <dynamic>[
      ['sale_ok', '=', true],
      if (config.companyId != null)
        [
          'company_id',
          'in',
          [config.companyId, false],
        ],
    ];

    const stopWords = {
      'chào',
      'chao',
      'hello',
      'hi',
      'bạn',
      'ban',
      'bên',
      'ben',
      'shop',
      'sản',
      'san',
      'phẩm',
      'pham',
      'hàng',
      'hang',
      'mẫu',
      'mau',
      'nhiêu',
      'nhieu',
      'tiền',
      'tien',
      'còn',
      'vậy',
      'vay',
      'nhỉ',
      'nhi',
      'thế',
      'the',
      'nào',
      'nao',
      'xem',
      'tư',
      'tu',
      'vấn',
      'van',
      'cho',
      'mình',
      'minh',
      'anh',
      'chị',
      'chi',
      'em',
      'tôi',
      'toi',
      'xin',
      'báo',
      'bao',
      'giá',
      'gia',
      'cái',
      'cai',
      'chiếc',
      'chiec',
      'bộ',
      'bo',
      'con',
      'tấn',
      'tan',
      'muốn',
      'muon',
      'đặt',
      'dat',
      'mua',
      'cần',
      'can',
      'hỏi',
      'hoi',
      'giúp',
      'giup',
      'nhé',
      'nhe',
      'nha',
      'với',
      'voi',
      'của',
      'cua',
      'loại',
      'loai',
      'này',
      'nay',
      'kia',
      'có',
      'co',
      'không',
      'khong',
      'được',
      'duoc',
      'lấy',
      'lay',
      'gửi',
      'gui',
      'thì',
      'thi',
      'là',
      'la',
      'và',
      'va',
    };

    final List<OdooProduct> matched = [];
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final keywords = searchQuery
          .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), ' ')
          .split(RegExp(r'\s+'))
          .where((w) {
            final lw = w.toLowerCase();
            final hasDigit = RegExp(r'\d').hasMatch(w);
            return (w.length >= 3 || hasDigit) &&
                !stopWords.contains(lw) &&
                !RegExp(r'^\d+$').hasMatch(w);
          })
          .toList();

      final specificTokens = keywords
          .where((w) => RegExp(r'\d').hasMatch(w))
          .toList();
      final textTokens = keywords
          .where((w) => !RegExp(r'\d').hasMatch(w))
          .take(6)
          .toList();
      final orderedKeywords = [
        ...specificTokens,
        ...textTokens,
      ].take(8).toList();

      debugPrint('[OdooRPC] fetchProducts keywords=$orderedKeywords');

      // 1a. Nếu có token kích thước / mã SP (vd: 600x400x400mm), tìm thẳng theo token đó
      for (final token in specificTokens.take(2)) {
        final specResult = await executeKw(
          model: 'product.template',
          method: 'search_read',
          args: [
            [
              ...baseDomain,
              '|',
              ['name', 'ilike', token],
              ['default_code', 'ilike', token],
            ],
          ],
          kwargs: {
            'fields': [
              'id',
              'name',
              'default_code',
              'list_price',
              'uom_id',
              'qty_available',
            ],
            'limit': 20,
            'context': {'lang': 'vi_VN'},
          },
        );
        if (specResult is List) {
          matched.addAll(
            specResult.whereType<Map>().map(
              (e) => OdooProduct.fromJson(Map<String, dynamic>.from(e)),
            ),
          );
        }
      }

      // 1b. Ưu tiên tìm AND theo 2 từ khóa tên sản phẩm đầu (vd: "Thùng" AND "Carton")
      if (textTokens.length >= 2) {
        final andDomain = <dynamic>[
          ...baseDomain,
          ['name', 'ilike', textTokens[0]],
          ['name', 'ilike', textTokens[1]],
        ];
        final andResult = await executeKw(
          model: 'product.template',
          method: 'search_read',
          args: [andDomain],
          kwargs: {
            'fields': [
              'id',
              'name',
              'default_code',
              'list_price',
              'uom_id',
              'qty_available',
            ],
            'limit': 30,
            'context': {'lang': 'vi_VN'},
          },
        );
        if (andResult is List) {
          matched.addAll(
            andResult.whereType<Map>().map(
              (e) => OdooProduct.fromJson(Map<String, dynamic>.from(e)),
            ),
          );
        }
      }

      if (orderedKeywords.isNotEmpty) {
        final orDomain = <dynamic>[
          ...baseDomain,
          for (var i = 0; i < orderedKeywords.length - 1; i++) '|',
          for (final kw in orderedKeywords) ['name', 'ilike', kw],
        ];
        final kwResult = await executeKw(
          model: 'product.template',
          method: 'search_read',
          args: [orDomain],
          kwargs: {
            'fields': [
              'id',
              'name',
              'default_code',
              'list_price',
              'uom_id',
              'qty_available',
            ],
            'limit': 80,
            'order': 'id desc',
            'context': {'lang': 'vi_VN'},
          },
        );
        if (kwResult is List) {
          matched.addAll(
            kwResult.whereType<Map>().map(
              (e) => OdooProduct.fromJson(Map<String, dynamic>.from(e)),
            ),
          );
        }
      }
    }

    final result = await executeKw(
      model: 'product.template',
      method: 'search_read',
      args: [baseDomain],
      kwargs: {
        'fields': [
          'id',
          'name',
          'default_code',
          'list_price',
          'uom_id',
          'qty_available',
        ],
        'limit': limit,
        'order': 'id desc',
        'context': {'lang': 'vi_VN'},
      },
    );

    final byId = <int, OdooProduct>{for (final p in matched) p.id: p};
    if (result is List) {
      for (final item in result.whereType<Map>()) {
        final p = OdooProduct.fromJson(Map<String, dynamic>.from(item));
        byId.putIfAbsent(p.id, () => p);
      }
    }
    return byId.values.toList();
  }

  /// Tạo chuỗi ngữ cảnh danh sách sản phẩm + giá thật từ Odoo để nạp cho Gemini.
  Future<String> buildOdooContextForAi({
    int limit = 200,
    String? searchQuery,
  }) async {
    try {
      final config = await OdooConfig.load();
      if (!config.enabled) return '';

      final products = await fetchProducts(
        limit: limit,
        searchQuery: searchQuery,
      );
      debugPrint(
        '[OdooRPC] buildOdooContextForAi -> nạp ${products.length} SP (company=${config.companyId ?? "default"}): ${products.take(5).map((e) => e.name).join(" | ")}',
      );
      if (products.isEmpty) return '';

      final lines = products
          .map((p) {
            final codePart = p.defaultCode.isNotEmpty
                ? ' | Mã: ${p.defaultCode}'
                : '';
            final uomPart = p.uomName.isNotEmpty ? ' / ${p.uomName}' : '';
            return '- [ID:${p.id}] ${p.name}$codePart | Giá bán: ${p.listPrice.round()} đ$uomPart | Tồn kho: ${p.qtyAvailable.toStringAsFixed(0)}';
          })
          .join('\n');

      return 'DỮ LIỆU SẢN PHẨM & GIÁ THẬT TỪ ODOO ERP:\n$lines';
    } catch (e) {
      debugPrint('[OdooRPC] buildOdooContextForAi lỗi: $e');
      return '';
    }
  }

  /// Lấy thông tin đơn hàng & trạng thái giao hàng thực tế của khách hàng từ Odoo cho Gemini.
  Future<String> buildCustomerOrderContextForAi({
    required String customerName,
    List<String> orderCodes = const [],
  }) async {
    try {
      final config = await OdooConfig.load();
      if (!config.enabled) return '';

      final cleanCodes = orderCodes
          .map((e) => e.trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();

      final List<dynamic> domain;
      if (cleanCodes.isNotEmpty && customerName.trim().isNotEmpty) {
        domain = [
          '|',
          ['name', 'in', cleanCodes],
          ['partner_id.name', 'ilike', customerName.trim()],
        ];
      } else if (cleanCodes.isNotEmpty) {
        domain = [
          ['name', 'in', cleanCodes],
        ];
      } else if (customerName.trim().isNotEmpty) {
        domain = [
          ['partner_id.name', 'ilike', customerName.trim()],
        ];
      } else {
        return '';
      }

      final rawOrders = await executeKw(
        model: 'sale.order',
        method: 'search_read',
        args: [domain],
        kwargs: const {
          'fields': ['id', 'name', 'state', 'date_order', 'amount_total'],
          'limit': 5,
          'order': 'id desc',
        },
      );

      if (rawOrders is! List || rawOrders.isEmpty) return '';

      final orders = rawOrders
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final orderNames = orders
          .map((o) => o['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList();

      // Tra cứu thêm phiếu xuất kho / giao hàng (stock.picking) nếu module Kho được cài.
      final Map<String, List<Map<String, dynamic>>> pickingsByOrigin = {};
      if (orderNames.isNotEmpty) {
        try {
          final rawPickings = await executeKw(
            model: 'stock.picking',
            method: 'search_read',
            args: [
              [
                ['origin', 'in', orderNames],
              ],
            ],
            kwargs: const {
              'fields': [
                'name',
                'origin',
                'state',
                'scheduled_date',
                'date_done',
              ],
              'limit': 10,
              'order': 'id desc',
            },
          );
          if (rawPickings is List) {
            for (final item in rawPickings.whereType<Map>()) {
              final p = Map<String, dynamic>.from(item);
              final origin = p['origin']?.toString() ?? '';
              if (origin.isNotEmpty) {
                pickingsByOrigin.putIfAbsent(origin, () => []).add(p);
              }
            }
          }
        } catch (_) {
          // Bỏ qua nếu DB chưa cài module stock hoặc không có quyền đọc stock.picking.
        }
      }

      String orderStateText(String state) => switch (state) {
        'draft' => 'Báo giá mới tạo (draft)',
        'to_book' => 'Chờ Giám đốc duyệt (to_book)',
        'booked' => 'Đã duyệt báo giá, chờ đặt cọc 30% (booked)',
        'sent' => 'Đã gửi báo giá (sent)',
        'sale' => 'ĐÃ CHỐT ĐƠN & ĐÃ XÁC NHẬN CỌC (sale)',
        'done' => 'Hoàn tất (done)',
        'cancel' => 'Đã hủy (cancel)',
        _ => state,
      };

      String pickingStateText(String state) => switch (state) {
        'draft' => 'Phiếu xuất nháp (chưa xử lý)',
        'waiting' || 'confirmed' => 'Đang chờ chuẩn bị hàng tại kho',
        'assigned' => 'Đã giữ hàng, sẵn sàng xuất kho giao hàng',
        'done' => 'Đã xuất kho / Đã bàn giao giao hàng',
        'cancel' => 'Đã hủy giao hàng',
        _ => state,
      };

      final buf = StringBuffer(
        'THÔNG TIN ĐƠN HÀNG & TRẠNG THÁI GIAO HÀNG THỰC TẾ TRÊN ODOO:\n',
      );
      for (final o in orders) {
        final name = o['name']?.toString() ?? '';
        final state = o['state']?.toString() ?? '';
        final dateOrder = o['date_order']?.toString() ?? '';
        final amount = (o['amount_total'] as num?)?.round() ?? 0;
        buf.writeln(
          '- Đơn $name | Trạng thái: ${orderStateText(state)} | Tổng tiền: $amount đ | Ngày đặt: $dateOrder',
        );

        final pickings = pickingsByOrigin[name] ?? const [];
        if (pickings.isEmpty) {
          if (state == 'sale' || state == 'done') {
            buf.writeln(
              '  + Giao hàng: Đã chốt đơn, đang chờ kho tạo/xuất phiếu giao hàng.',
            );
          }
        } else {
          for (final p in pickings) {
            final pName = p['name']?.toString() ?? '';
            final pState = p['state']?.toString() ?? '';
            final scheduled =
                (p['scheduled_date'] == false || p['scheduled_date'] == null)
                ? ''
                : p['scheduled_date'].toString();
            final done = (p['date_done'] == false || p['date_done'] == null)
                ? ''
                : p['date_done'].toString();
            final timeInfo = done.isNotEmpty
                ? ' | Hoàn thành lúc: $done'
                : (scheduled.isNotEmpty ? ' | Ngày dự kiến: $scheduled' : '');
            buf.writeln(
              '  + Phiếu giao $pName: ${pickingStateText(pState)}$timeInfo',
            );
          }
        }
      }

      debugPrint(
        '[OdooRPC] buildCustomerOrderContextForAi -> ${orders.length} đơn (${orderNames.join(", ")})',
      );
      return buf.toString().trim();
    } catch (e) {
      debugPrint('[OdooRPC] buildCustomerOrderContextForAi lỗi: $e');
      return '';
    }
  }

  /// Lấy danh sách đơn hàng (`sale.order`) của một khách hàng theo `partner_id`.
  Future<List<OdooSaleOrder>> fetchPartnerOrders(
    int partnerId, {
    int limit = 30,
  }) async {
    final result = await executeKw(
      model: 'sale.order',
      method: 'search_read',
      args: [
        [
          ['partner_id', '=', partnerId],
        ],
      ],
      kwargs: {
        'fields': ['id', 'name', 'date_order', 'amount_total', 'state'],
        'limit': limit,
        'order': 'id desc',
      },
    );

    if (result is! List) return const [];
    return result
        .whereType<Map>()
        .map((e) => OdooSaleOrder.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Lấy danh sách đơn hàng gần nhất từ Odoo (dùng cho PAIA Assistant).
  Future<List<OdooSaleOrder>> fetchRecentOrders({int limit = 10}) async {
    final config = await OdooConfig.load();
    final orderDomain = <dynamic>[
      if (config.companyId != null) ['company_id', '=', config.companyId],
    ];
    final result = await executeKw(
      model: 'sale.order',
      method: 'search_read',
      args: [orderDomain],
      kwargs: {
        'fields': [
          'id',
          'name',
          'partner_id',
          'date_order',
          'amount_total',
          'state',
        ],
        'limit': limit,
        'order': 'date_order desc, id desc',
      },
    );

    if (result is! List) return const [];
    return result
        .whereType<Map>()
        .map((e) => OdooSaleOrder.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Lấy dữ liệu tổng hợp thật từ Odoo cho trang Dashboard.
  Future<OdooDashboardSummary> fetchDashboardSummary() async {
    final config = await OdooConfig.load();
    final partnerDomain = <dynamic>[
      ['customer_rank', '>', 0],
      if (config.companyId != null)
        [
          'company_id',
          'in',
          [config.companyId, false],
        ],
    ];
    final productDomain = <dynamic>[
      if (config.companyId != null)
        [
          'company_id',
          'in',
          [config.companyId, false],
        ],
    ];
    final orderDomain = <dynamic>[
      if (config.companyId != null) ['company_id', '=', config.companyId],
    ];

    final results = await Future.wait([
      executeKw(
        model: 'res.partner',
        method: 'search_count',
        args: [partnerDomain],
      ),
      executeKw(
        model: 'product.template',
        method: 'search_count',
        args: [productDomain],
      ),
      executeKw(
        model: 'sale.order',
        method: 'search_read',
        args: [orderDomain],
        kwargs: const {
          'fields': ['id', 'name', 'date_order', 'amount_total', 'state'],
          'limit': 200,
          'order': 'date_order desc',
        },
      ),
    ]);

    final customerCount = (results[0] as num?)?.toInt() ?? 0;
    final productCount = (results[1] as num?)?.toInt() ?? 0;
    final rawOrders = results[2];
    final orders = rawOrders is List
        ? rawOrders
              .whereType<Map>()
              .map((e) => OdooSaleOrder.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <OdooSaleOrder>[];

    return OdooDashboardSummary(
      customerCount: customerCount,
      productCount: productCount,
      orders: orders,
    );
  }

  /// Tạo mới khách hàng (`res.partner`) trên Odoo với `customer_rank = 1`.
  /// Nếu đã tồn tại khách hàng trùng tên thì trả về ID hiện có.
  Future<int> createCustomer({
    required String name,
    String phone = '',
    String email = '',
  }) async {
    final existing = await executeKw(
      model: 'res.partner',
      method: 'search_read',
      args: [
        [
          ['name', '=', name],
        ],
      ],
      kwargs: const {
        'fields': ['id', 'customer_rank', 'phone'],
        'limit': 1,
      },
    );

    if (existing is List && existing.isNotEmpty && existing.first is Map) {
      final map = existing.first as Map;
      final id = (map['id'] as num).toInt();
      final rank = (map['customer_rank'] as num?)?.toInt() ?? 0;
      final existingPhone = (map['phone'] == null || map['phone'] == false)
          ? ''
          : map['phone'].toString().trim();
      final updates = <String, dynamic>{
        if (rank < 1) 'customer_rank': 1,
        if (phone.isNotEmpty && existingPhone.isEmpty) 'phone': phone,
      };
      if (updates.isNotEmpty) {
        await executeKw(
          model: 'res.partner',
          method: 'write',
          args: [
            [id],
            updates,
          ],
        );
      }
      return id;
    }

    final config = await OdooConfig.load();
    final values = <String, dynamic>{
      'name': name,
      'customer_rank': 1,
      if (config.companyId != null) 'company_id': config.companyId,
      if (phone.isNotEmpty) 'phone': phone,
      if (email.isNotEmpty) 'email': email,
    };

    final createdId = await executeKw(
      model: 'res.partner',
      method: 'create',
      args: [values],
    );
    return (createdId as num).toInt();
  }

  Future<int> _resolveProductId(String productName) async {
    if (productName.trim().isNotEmpty) {
      final matched = await executeKw(
        model: 'product.product',
        method: 'search_read',
        args: [
          [
            ['sale_ok', '=', true],
            ['name', 'ilike', productName.trim()],
          ],
        ],
        kwargs: const {
          'fields': ['id'],
          'limit': 1,
        },
      );
      if (matched is List && matched.isNotEmpty && matched.first is Map) {
        return ((matched.first as Map)['id'] as num).toInt();
      }
    }

    final products = await executeKw(
      model: 'product.product',
      method: 'search_read',
      args: const [
        [
          ['sale_ok', '=', true],
        ],
      ],
      kwargs: const {
        'fields': ['id'],
        'limit': 1,
      },
    );
    if (products is List && products.isNotEmpty && products.first is Map) {
      return ((products.first as Map)['id'] as num).toInt();
    }

    final anyProducts = await executeKw(
      model: 'product.product',
      method: 'search_read',
      args: const [[]],
      kwargs: const {
        'fields': ['id'],
        'limit': 1,
      },
    );
    if (anyProducts is List &&
        anyProducts.isNotEmpty &&
        anyProducts.first is Map) {
      return ((anyProducts.first as Map)['id'] as num).toInt();
    }
    throw Exception('Không tìm thấy sản phẩm nào trên Odoo (product.product).');
  }

  Future<int> _resolveDefaultPartnerId() async {
    final partners = await executeKw(
      model: 'res.partner',
      method: 'search_read',
      args: const [
        [
          ['customer_rank', '>', 0],
        ],
      ],
      kwargs: const {
        'fields': ['id'],
        'limit': 1,
      },
    );
    if (partners is List && partners.isNotEmpty && partners.first is Map) {
      return ((partners.first as Map)['id'] as num).toInt();
    }
    return createCustomer(name: 'Khách hàng Zalo');
  }

  Future<String> _readOrderName(int orderId) async {
    final rows = await executeKw(
      model: 'sale.order',
      method: 'read',
      args: [
        [orderId],
        ['name'],
      ],
    );
    if (rows is List && rows.isNotEmpty && rows.first is Map) {
      final name = (rows.first as Map)['name']?.toString() ?? '';
      if (name.isNotEmpty) return name;
    }
    return 'SO#$orderId';
  }

  Future<int?> findQuotationIdByName(String orderName) async {
    final trimmed = orderName.trim();
    if (trimmed.isEmpty) return null;
    final rows = await executeKw(
      model: 'sale.order',
      method: 'search_read',
      args: [
        [
          ['name', '=', trimmed],
        ],
      ],
      kwargs: const {
        'fields': ['id'],
        'limit': 1,
      },
    );
    if (rows is List && rows.isNotEmpty && rows.first is Map) {
      return ((rows.first as Map)['id'] as num?)?.toInt();
    }
    return null;
  }

  /// Tạo mới Báo giá (`sale.order` ở trạng thái `draft`) trên Odoo.
  Future<OdooCreatedOrder> createQuotation({
    int? partnerId,
    required String productName,
    required double quantity,
    required double unitPrice,
  }) async {
    final config = await OdooConfig.load();
    final resolvedPartnerId = partnerId ?? await _resolveDefaultPartnerId();
    final productId = await _resolveProductId(productName);

    final orderValues = <String, dynamic>{
      'partner_id': resolvedPartnerId,
      if (config.companyId != null) 'company_id': config.companyId,
      'order_line': [
        [
          0,
          0,
          {
            'product_id': productId,
            'name': productName,
            'product_uom_qty': quantity,
            'price_unit': unitPrice,
          },
        ],
      ],
    };

    final createdId = await executeKw(
      model: 'sale.order',
      method: 'create',
      args: [orderValues],
    );

    final orderId = (createdId as num).toInt();

    // Chuyển trạng thái đơn sang 'booked' (nếu DB có cài ps_sale_approval),
    // nếu DB chuẩn chưa có 'booked' thì fallback sang 'sent'.
    try {
      await executeKw(
        model: 'sale.order',
        method: 'write',
        args: [
          [orderId],
          {'state': 'booked'},
        ],
      );
    } catch (_) {
      try {
        await executeKw(
          model: 'sale.order',
          method: 'write',
          args: [
            [orderId],
            {'state': 'sent'},
          ],
        );
      } catch (_) {
        // Giữ nguyên draft nếu không cho phép ghi trực tiếp state.
      }
    }

    final orderName = await _readOrderName(orderId);
    return OdooCreatedOrder(
      id: orderId,
      name: orderName,
      partnerId: resolvedPartnerId,
    );
  }

  /// Tạo mới hoặc xác nhận Đơn bán hàng (`sale.order` → trạng thái `sale`) trên Odoo.
  Future<OdooCreatedOrder> createSaleOrder({
    required int partnerId,
    required String productName,
    required double quantity,
    required double unitPrice,
    int? existingQuotationId,
  }) async {
    late final int orderId;
    if (existingQuotationId != null) {
      orderId = existingQuotationId;
      await executeKw(
        model: 'sale.order',
        method: 'write',
        args: [
          [orderId],
          {'partner_id': partnerId},
        ],
      );
    } else {
      final quotation = await createQuotation(
        partnerId: partnerId,
        productName: productName,
        quantity: quantity,
        unitPrice: unitPrice,
      );
      orderId = quotation.id;
    }

    await executeKw(
      model: 'sale.order',
      method: 'action_confirm',
      args: [
        [orderId],
      ],
    );

    final orderName = await _readOrderName(orderId);
    return OdooCreatedOrder(id: orderId, name: orderName, partnerId: partnerId);
  }
}

class OdooCompany {
  final int id;
  final String name;

  const OdooCompany({required this.id, required this.name});

  factory OdooCompany.fromJson(Map<String, dynamic> json) {
    return OdooCompany(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
    );
  }
}

class OdooCreatedOrder {
  final int id;
  final String name;
  final int partnerId;

  const OdooCreatedOrder({
    required this.id,
    required this.name,
    required this.partnerId,
  });
}

class OdooDashboardSummary {
  final int customerCount;
  final int productCount;
  final List<OdooSaleOrder> orders;

  const OdooDashboardSummary({
    required this.customerCount,
    required this.productCount,
    required this.orders,
  });
}

class OdooPartner {
  final int id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final String ref;
  final bool isCompany;

  const OdooPartner({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.ref,
    required this.isCompany,
  });

  factory OdooPartner.fromJson(Map<String, dynamic> json) {
    String clean(dynamic v) => (v == null || v == false) ? '' : v.toString();

    final street = clean(json['street']);
    final city = clean(json['city']);
    final addressParts = [street, city].where((s) => s.isNotEmpty).toList();

    return OdooPartner(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: clean(json['name']).isNotEmpty ? clean(json['name']) : 'Không tên',
      phone: clean(json['phone']),
      email: clean(json['email']),
      address: addressParts.join(', '),
      ref: clean(json['ref']),
      isCompany: json['is_company'] == true,
    );
  }

  String get code => ref.isNotEmpty ? ref : 'KH-$id';

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }
}

class OdooProduct {
  final int id;
  final String name;
  final String defaultCode;
  final double listPrice;
  final double qtyAvailable;
  final String uomName;

  const OdooProduct({
    required this.id,
    required this.name,
    required this.defaultCode,
    required this.listPrice,
    required this.qtyAvailable,
    required this.uomName,
  });

  factory OdooProduct.fromJson(Map<String, dynamic> json) {
    String clean(dynamic v) => (v == null || v == false) ? '' : v.toString();

    String uom = '';
    final rawUom = json['uom_id'];
    if (rawUom is List && rawUom.length >= 2) {
      uom = clean(rawUom[1]);
    }

    return OdooProduct(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: clean(json['name']),
      defaultCode: clean(json['default_code']),
      listPrice: (json['list_price'] as num?)?.toDouble() ?? 0,
      qtyAvailable: (json['qty_available'] as num?)?.toDouble() ?? 0,
      uomName: uom,
    );
  }
}

class OdooSaleOrder {
  final int id;
  final String name;
  final String partnerName;
  final String dateOrder;
  final double amountTotal;
  final String state;

  const OdooSaleOrder({
    required this.id,
    required this.name,
    this.partnerName = '',
    required this.dateOrder,
    required this.amountTotal,
    required this.state,
  });

  factory OdooSaleOrder.fromJson(Map<String, dynamic> json) {
    String clean(dynamic v) => (v == null || v == false) ? '' : v.toString();

    String partner = '';
    final rawPartner = json['partner_id'];
    if (rawPartner is List && rawPartner.length >= 2) {
      partner = clean(rawPartner[1]);
    }

    return OdooSaleOrder(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: clean(json['name']),
      partnerName: partner,
      dateOrder: clean(json['date_order']),
      amountTotal: (json['amount_total'] as num?)?.toDouble() ?? 0,
      state: clean(json['state']),
    );
  }
}
