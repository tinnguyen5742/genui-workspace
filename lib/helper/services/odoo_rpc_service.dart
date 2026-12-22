import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OdooConfig {
  final String url;
  final String db;
  final int uid;
  final String apiKey;
  final bool enabled;

  const OdooConfig({
    required this.url,
    required this.db,
    required this.uid,
    required this.apiKey,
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
    bool enabled = true;

    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        url = (data['odooUrl'] as String?)?.trim() ?? '';
        db = (data['odooDb'] as String?)?.trim() ?? '';
        uidStr = (data['odooUid'] as String?)?.trim() ?? '';
        apiKey = (data['odooApiKey'] as String?)?.trim() ?? '';
        enabled = data['enableOdoo'] as bool? ?? true;
      } catch (_) {
        // Fallback to defaults if stored config is invalid.
      }
    }

    final resolvedDb = db.isNotEmpty ? db : 'PAT';
    final isHostedWeb =
        kIsWeb &&
        Uri.base.host.isNotEmpty &&
        Uri.base.host != 'localhost' &&
        Uri.base.host != '127.0.0.1';

    String resolvedUrl = url.isNotEmpty
        ? url
        : 'http://42.1.111.50:8066/jsonrpc';
    if (isHostedWeb && resolvedUrl.startsWith('http://42.1.111.50:8066')) {
      resolvedUrl = '/odoo-api/jsonrpc?db=$resolvedDb';
    }

    return OdooConfig(
      url: resolvedUrl,
      db: resolvedDb,
      uid: int.tryParse(uidStr) ?? 2,
      apiKey: apiKey.isNotEmpty
          ? apiKey
          : '057d489c33d2ea26b2bc1614fd9e63f2a8448a09',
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
          kwargs,
        ],
      },
      'id': DateTime.now().millisecondsSinceEpoch,
    };

    final response = await _client.post(
      config.url,
      payload,
      headers: {'Content-Type': 'application/json'},
    );

    if (response.status.hasError) {
      final statusText = response.statusText ?? '';
      if (statusText.contains('XMLHttpRequest')) {
        throw Exception(
          'Trình duyệt chặn CORS khi gọi trực tiếp ${config.url} từ localhost.\n'
          '• Nếu test ở máy: chạy `python3 tool/odoo_proxy.py` rồi đổi Odoo URL trong Cấu hình thành `http://localhost:8063/jsonrpc`.\n'
          '• Nếu chạy trên Vercel: dùng `/odoo-api/jsonrpc?db=${config.db}` (đã cấu hình sẵn proxy trong vercel.json).',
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

  /// Lấy danh sách khách hàng thật từ model `res.partner` (lọc `customer_rank > 0` giống bộ lọc "Hóa đơn bán hàng" trên Odoo, loại bỏ nhân viên nội bộ).
  Future<List<OdooPartner>> fetchPartners({int limit = 50}) async {
    final result = await executeKw(
      model: 'res.partner',
      method: 'search_read',
      args: const [
        [
          ['customer_rank', '>', 0],
        ],
      ],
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

  /// Lấy dữ liệu tổng hợp thật từ Odoo cho trang Dashboard.
  Future<OdooDashboardSummary> fetchDashboardSummary() async {
    final results = await Future.wait([
      executeKw(
        model: 'res.partner',
        method: 'search_count',
        args: const [
          [
            ['customer_rank', '>', 0],
          ],
        ],
      ),
      executeKw(
        model: 'product.template',
        method: 'search_count',
        args: const [[]],
      ),
      executeKw(
        model: 'sale.order',
        method: 'search_read',
        args: const [[]],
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
        'fields': ['id', 'customer_rank'],
        'limit': 1,
      },
    );

    if (existing is List && existing.isNotEmpty && existing.first is Map) {
      final map = existing.first as Map;
      final id = (map['id'] as num).toInt();
      final rank = (map['customer_rank'] as num?)?.toInt() ?? 0;
      if (rank < 1) {
        await executeKw(
          model: 'res.partner',
          method: 'write',
          args: [
            [id],
            {'customer_rank': 1},
          ],
        );
      }
      return id;
    }

    final values = <String, dynamic>{
      'name': name,
      'customer_rank': 1,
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

  Future<int> _resolveFirstProductId() async {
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

  /// Tạo mới Báo giá (`sale.order` ở trạng thái `draft`) trên Odoo.
  Future<OdooCreatedOrder> createQuotation({
    int? partnerId,
    required String productName,
    required double quantity,
    required double unitPrice,
  }) async {
    final resolvedPartnerId = partnerId ?? await _resolveDefaultPartnerId();
    final productId = await _resolveFirstProductId();

    final createdId = await executeKw(
      model: 'sale.order',
      method: 'create',
      args: [
        {
          'partner_id': resolvedPartnerId,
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
        },
      ],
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

class OdooSaleOrder {
  final int id;
  final String name;
  final String dateOrder;
  final double amountTotal;
  final String state;

  const OdooSaleOrder({
    required this.id,
    required this.name,
    required this.dateOrder,
    required this.amountTotal,
    required this.state,
  });

  factory OdooSaleOrder.fromJson(Map<String, dynamic> json) {
    String clean(dynamic v) => (v == null || v == false) ? '' : v.toString();

    return OdooSaleOrder(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: clean(json['name']),
      dateOrder: clean(json['date_order']),
      amountTotal: (json['amount_total'] as num?)?.toDouble() ?? 0,
      state: clean(json['state']),
    );
  }
}
