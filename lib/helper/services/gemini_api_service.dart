import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_core/helper/services/odoo_rpc_service.dart';
import 'package:flutter_core/helper/services/zalo_bridge.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GeminiConfig {
  final String apiKey;
  final String endpoint;
  final String modelName;
  final String contextAi;
  final double temperature;
  final int maxTokens;
  final String responseLanguage;

  const GeminiConfig({
    required this.apiKey,
    required this.endpoint,
    required this.modelName,
    required this.contextAi,
    required this.temperature,
    required this.maxTokens,
    required this.responseLanguage,
  });

  static const _storageKey = 'paia_ai_config';

  String get resolvedModelId {
    final lower = modelName.toLowerCase();
    if (lower.contains('3.5 pro')) return 'gemini-3.5-pro';
    if (lower.contains('3.5 flash lite')) return 'gemini-3.5-flash-lite';
    if (lower.contains('3.5 flash')) return 'gemini-3.5-flash';
    return 'gemini-3.5-flash-lite';
  }

  static Future<GeminiConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        return GeminiConfig(
          apiKey: (data['apiKey'] as String?)?.trim() ?? '',
          endpoint: ((data['endpoint'] as String?)?.trim().isNotEmpty ?? false)
              ? (data['endpoint'] as String).trim()
              : 'https://generativelanguage.googleapis.com/v1beta',
          modelName:
              (data['model'] as String?)?.trim() ?? 'Gemini 3.5 Flash Lite',
          contextAi:
              (data['contextAi'] as String?)?.trim() ??
              'Bạn là trợ lý AI của PAIA. Hãy trả lời ngắn gọn, lịch sự bằng tiếng Việt.',
          temperature: (data['temperature'] as num?)?.toDouble() ?? 0.7,
          maxTokens:
              int.tryParse((data['maxTokens'] as String?)?.trim() ?? '') ??
              2048,
          responseLanguage:
              (data['language'] as String?)?.trim() ?? 'Tiếng Việt',
        );
      } catch (_) {
        // Fallback to defaults if stored config is malformed.
      }
    }

    return const GeminiConfig(
      apiKey: '',
      endpoint: 'https://generativelanguage.googleapis.com/v1beta',
      modelName: 'Gemini 3.5 Flash Lite',
      contextAi:
          'Bạn là trợ lý AI của PAIA. Hãy trả lời ngắn gọn, lịch sự bằng tiếng Việt.',
      temperature: 0.7,
      maxTokens: 2048,
      responseLanguage: 'Tiếng Việt',
    );
  }
}

class GeminiApiService {
  GeminiApiService._();

  static final GeminiApiService instance = GeminiApiService._();
  final GetConnect _client = GetConnect(timeout: const Duration(seconds: 30));

  Future<String> _callGenerateContent({
    required GeminiConfig config,
    required String systemInstruction,
    required List<Map<String, dynamic>> contents,
    String? responseMimeType,
  }) async {
    if (config.apiKey.isEmpty) {
      throw Exception(
        'Chưa nhập Gemini API Key trong trang Cấu hình (/settings).',
      );
    }

    final base = config.endpoint.endsWith('/')
        ? config.endpoint.substring(0, config.endpoint.length - 1)
        : config.endpoint;
    final url =
        '$base/models/${config.resolvedModelId}:generateContent?key=${config.apiKey}';

    final effectiveMaxTokens = config.maxTokens < 4096
        ? 4096
        : config.maxTokens;
    final generationConfig = <String, dynamic>{
      'temperature': config.temperature,
      'maxOutputTokens': effectiveMaxTokens,
      if (responseMimeType != null) 'responseMimeType': responseMimeType,
    };

    final payload = {
      'system_instruction': {
        'parts': [
          {'text': systemInstruction},
        ],
      },
      'contents': contents,
      'generationConfig': generationConfig,
    };

    final safeEndpoint =
        '$base/models/${config.resolvedModelId}:generateContent?key=***';
    debugPrint(
      '[GeminiAPI] POST $safeEndpoint | model=${config.resolvedModelId} | temp=${config.temperature} | maxTokens=${config.maxTokens}',
    );

    final response = await _client.post(
      url,
      payload,
      headers: {'Content-Type': 'application/json'},
    );

    debugPrint('[GeminiAPI] Response ${response.statusCode}');

    if (response.status.hasError) {
      final body = response.body;
      if (body is Map && body['error'] is Map) {
        final msg = (body['error'] as Map)['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          throw Exception('Gemini API lỗi: $msg');
        }
      }
      throw Exception(
        response.statusText ?? 'Lỗi gọi Gemini API (${response.statusCode})',
      );
    }

    final body = response.body;
    if (body is! Map) {
      throw Exception('Phản hồi từ Gemini không hợp lệ.');
    }

    final candidates = body['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final first = candidates.first;
      if (first is Map && first['content'] is Map) {
        final finishReason = first['finishReason']?.toString() ?? 'unknown';
        final parts = (first['content'] as Map)['parts'];
        if (parts is List && parts.isNotEmpty) {
          final buffer = StringBuffer();
          for (final part in parts) {
            if (part is Map && part['thought'] != true) {
              final chunk = part['text']?.toString() ?? '';
              if (chunk.isNotEmpty) buffer.write(chunk);
            }
          }
          final fullText = buffer.toString().trim();
          debugPrint(
            '[GeminiAPI] finishReason=$finishReason | parts=${parts.length} | chars=${fullText.length}',
          );
          if (fullText.isNotEmpty) return fullText;
        }
      }
    }

    throw Exception('Gemini không trả về nội dung phản hồi.');
  }

  String _buildCustomerSearchQuery(
    String customerName,
    List<ZaloBridgeMessage> history,
  ) {
    final texts = history
        .where((m) => m.fromZalo && m.text.trim().isNotEmpty)
        .map((m) => m.text.trim())
        .toList();
    if (texts.isEmpty) return customerName;
    return texts.reversed.take(4).toList().reversed.join(' ');
  }

  List<String> _extractOrderCodesFromHistory(List<ZaloBridgeMessage> history) {
    final codes = <String>{};
    final regex = RegExp(r'\b(S\d{3,}|SO\d{3,})\b', caseSensitive: false);
    for (final msg in history) {
      for (final match in regex.allMatches(msg.text)) {
        final code = match.group(1);
        if (code != null) codes.add(code.toUpperCase());
      }
    }
    return codes.toList();
  }

  /// Sinh câu trả lời tự nhiên từ Gemini dựa trên ngữ cảnh `/settings`, dữ liệu Odoo ERP và lịch sử chat Zalo.
  Future<String> generateZaloReply({
    required String customerName,
    required List<ZaloBridgeMessage> history,
  }) async {
    final config = await GeminiConfig.load();
    final orderCodes = _extractOrderCodesFromHistory(history);
    final results = await Future.wait([
      OdooRpcService.instance.buildOdooContextForAi(
        searchQuery: _buildCustomerSearchQuery(customerName, history),
      ),
      OdooRpcService.instance.buildCustomerOrderContextForAi(
        customerName: customerName,
        orderCodes: orderCodes,
      ),
    ]);
    final odooContext = results[0];
    final orderContext = results[1];

    final systemBuffer = StringBuffer()
      ..writeln(config.contextAi)
      ..writeln('Ngôn ngữ phản hồi ưu tiên: ${config.responseLanguage}.')
      ..writeln('Tên khách hàng đang nhắn trên Zalo: $customerName.')
      ..writeln(
        'QUY TẮC BẮT BUỘC KHI TRẢ LỜI ZALO:\n'
        '0. BỘ LỌC CHỦ ĐỀ (ƯU TIÊN CAO NHẤT): Nếu khách hàng hỏi về phần mềm, ERP, giải pháp công nghệ, triển khai hệ thống, bảo trì/lỗi kỹ thuật, website/app, tuyển dụng, hợp tác, hoặc bất kỳ chủ đề nào KHÔNG liên quan đến mua bán/tư vấn sản phẩm hàng hóa & đơn hàng thì CHỈ trả về đúng chuỗi `[SKIP_REPLY]` (không kèm thêm chữ nào khác) để hệ thống không tự động trả lời.\n'
        '   Nếu khách chỉ chào hỏi chung chung (ví dụ "hi", "xin chào"), hãy hỏi ngắn gọn anh/chị đang muốn tư vấn sản phẩm nào ạ.\n'
        '1. Chỉ trả lời bằng văn bản thuần túy, TUYỆT ĐỐI KHÔNG xuất JSON hay khối code ```json.\n'
        '2. Nếu khách CHƯA nêu rõ số lượng cần mua (khi hỏi báo giá mới): KHÔNG được gửi báo giá hay tổng tiền, hãy hỏi rõ số lượng khách cần trước.\n'
        '3. Khi khách đã nêu số lượng hoặc trả giá: KHÔNG tự gửi báo giá chính thức hay chốt đơn; chỉ tóm tắt lại (Tên sản phẩm, Số lượng, Giá đề xuất) và báo khách chờ Giám đốc duyệt trên hệ thống trước khi gửi báo giá chính thức.\n'
        '4. Khi khách hỏi về đơn hàng đã tạo hoặc trạng thái giao hàng: LUÔN đọc kỹ mã đơn trong lịch sử chat và phần THÔNG TIN ĐƠN HÀNG & TRẠNG THÁI GIAO HÀNG THỰC TẾ bên dưới. Tuyệt đối KHÔNG hỏi lại mã đơn nếu mã đơn đã có trong hội thoại, và báo đúng trạng thái thực tế (đặc biệt nếu đơn đã ở trạng thái ĐÃ CHỐT ĐƠN (sale) thì không báo nhầm là đang chờ duyệt hay chờ cọc).',
      );

    if (orderContext.isNotEmpty) {
      systemBuffer
        ..writeln()
        ..writeln(orderContext);
    }

    if (odooContext.isNotEmpty) {
      systemBuffer
        ..writeln()
        ..writeln(
          'Khi khách hỏi về sản phẩm, danh mục hoặc báo giá, hãy sử dụng chính xác tên sản phẩm và đơn giá từ dữ liệu Odoo bên dưới (không tự bịa giá khác):',
        )
        ..writeln(odooContext);
    }

    final contents = history.map((msg) {
      return {
        'role': msg.fromZalo ? 'user' : 'model',
        'parts': [
          {'text': msg.text},
        ],
      };
    }).toList();

    return _callGenerateContent(
      config: config,
      systemInstruction: systemBuffer.toString(),
      contents: contents,
    );
  }

  /// Nhờ Gemini phân tích tin nhắn khách hàng để trích xuất thông tin tạo Form Báo Giá.
  Future<Map<String, dynamic>?> extractQuoteJson({
    required List<ZaloBridgeMessage> history,
  }) async {
    final config = await GeminiConfig.load();
    if (config.apiKey.isEmpty) return null;

    final odooContext = await OdooRpcService.instance.buildOdooContextForAi(
      searchQuery: _buildCustomerSearchQuery('', history),
    );
    final transcript = history
        .map((m) => '${m.fromZalo ? "Khách" : "AI"}: ${m.text}')
        .join('\n');

    final prompt =
        'Phân tích toàn bộ đoạn hội thoại Zalo sau và chú ý ĐẶC BIỆT tới TIN NHẮN MỚI NHẤT của khách hàng để trả về JSON thuần (KHÔNG bọc ```json) theo mẫu:\n'
        '{\n'
        '  "hasQuantity": boolean (true CHỈ KHI khách đã nêu rõ số lượng cần mua trong hội thoại),\n'
        '  "shouldCreateQuote": boolean (true CHỈ KHI tin nhắn MỚI NHẤT của khách là hỏi báo giá có số lượng, trả giá/đề xuất giá mới, hoặc chốt/đặt hàng; PHẢI LÀ false nếu tin nhắn mới nhất chỉ hỏi tình trạng giao hàng, hỏi tiến độ đơn đã chốt, báo đã chuyển khoản, hoặc chào hỏi/cảm ơn),\n'
        '  "product": string (tên sản phẩm chính xác khớp với danh sách Odoo nếu có),\n'
        '  "quantity": number (số lượng thực tế khách muốn mua, ví dụ 200; KHÔNG lấy nhầm đơn giá tiền như 57000đ làm số lượng),\n'
        '  "unitPrice": number (đơn giá VNĐ khách đề xuất mới nhất nếu đang trả giá, hoặc giá niêm yết Odoo nếu khách chưa trả giá, số nguyên),\n'
        '  "listedPrice": number (giá niêm yết gốc của sản phẩm trên Odoo, số nguyên)\n'
        '}\n\n'
        '${odooContext.isNotEmpty ? "$odooContext\n\n" : ""}'
        'Hội thoại:\n$transcript';

    var rawJson = await _callGenerateContent(
      config: config,
      systemInstruction:
          'Bạn là bộ trích xuất dữ liệu đơn hàng chính xác. Chỉ trả về duy nhất 1 JSON object hợp lệ, không markdown.',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      responseMimeType: 'application/json',
    );

    rawJson = rawJson.trim();
    if (rawJson.startsWith('```')) {
      rawJson = rawJson
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }

    final decoded = jsonDecode(rawJson);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return null;
  }
}
