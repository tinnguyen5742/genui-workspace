import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_core/helper/services/zalo_bridge.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ZaloOaConfig {
  final bool enabled;
  final String appId;
  final String appSecret;
  final String accessToken;
  final String refreshToken;
  final String oaSecret;

  const ZaloOaConfig({
    this.enabled = false,
    this.appId = '',
    this.appSecret = '',
    this.accessToken = '',
    this.refreshToken = '',
    this.oaSecret = '',
  });

  static const _storageKey = 'paia_ai_config';

  static Future<ZaloOaConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const ZaloOaConfig();

    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return ZaloOaConfig(
        enabled: data['enableZaloOa'] as bool? ?? false,
        appId: (data['zaloAppId'] as String?)?.trim() ?? '',
        appSecret: (data['zaloAppSecret'] as String?)?.trim() ?? '',
        accessToken: (data['zaloAccessToken'] as String?)?.trim() ?? '',
        refreshToken: (data['zaloRefreshToken'] as String?)?.trim() ?? '',
        oaSecret: (data['zaloOaSecret'] as String?)?.trim() ?? '',
      );
    } catch (_) {
      return const ZaloOaConfig();
    }
  }

  static Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    final Map<String, dynamic> data = (raw != null && raw.isNotEmpty)
        ? jsonDecode(raw)
        : {};
    data['zaloAccessToken'] = accessToken;
    if (refreshToken.isNotEmpty) {
      data['zaloRefreshToken'] = refreshToken;
    }
    await prefs.setString(_storageKey, jsonEncode(data));
  }
}

class ZaloOaService {
  ZaloOaService._();

  static final ZaloOaService instance = ZaloOaService._();
  final GetConnect _client = GetConnect(timeout: const Duration(seconds: 20));

  static const _apiProxyUrl = String.fromEnvironment('API_PROXY_URL');

  String get _proxyBase =>
      _apiProxyUrl.isNotEmpty ? _apiProxyUrl : 'http://localhost:8063';

  String get _openApiBase => kIsWeb
      ? '${_apiProxyUrl.isNotEmpty ? _apiProxyUrl : 'http://localhost:8063'}/zalo-api'
      : 'https://openapi.zalo.me';

  String get _oauthBase => kIsWeb
      ? '${_apiProxyUrl.isNotEmpty ? _apiProxyUrl : 'http://localhost:8063'}/zalo-oauth'
      : 'https://oauth.zaloapp.com';

  Future<Map<String, dynamic>> _getOpenApi(String pathWithQuery) async {
    final config = await ZaloOaConfig.load();
    if (config.accessToken.isEmpty) {
      throw Exception(
        'Chưa nhập OA Access Token trong mục Cấu hình (/settings).',
      );
    }

    final url = '$_openApiBase$pathWithQuery';
    debugPrint('[ZaloOA] GET $url');
    Map map;
    if (kIsWeb) {
      final response = await http.post(
        Uri.parse('$_proxyBase/zalo-proxy'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'path': pathWithQuery,
          'accessToken': config.accessToken,
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Lỗi kết nối Zalo OA (${response.statusCode})');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw Exception('Phản hồi từ Zalo OA không đúng định dạng JSON.');
      }
      map = decoded;
    } else {
      final response = await _client.get(
        url,
        headers: {
          'access_token': config.accessToken,
          'Authorization': 'Bearer ${config.accessToken}',
        },
      );
      if (response.status.hasError) {
        throw Exception(
          response.statusText ?? 'Lỗi kết nối Zalo OA (${response.statusCode})',
        );
      }
      final body = response.body;
      map = body is Map ? body : (body is String ? jsonDecode(body) : const {});
    }
    final errorCode = (map['error'] as num?)?.toInt() ?? 0;
    if (errorCode != 0) {
      throw Exception('Zalo OA lỗi ($errorCode): ${map['message'] ?? ''}');
    }
    return Map<String, dynamic>.from(map);
  }

  /// Kiểm tra kết nối và lấy thông tin Zalo OA hiện tại.
  Future<Map<String, dynamic>> getOaInfo() async {
    final res = await _getOpenApi('/v2.0/oa/getoa');
    final data = res['data'];
    return data is Map ? Map<String, dynamic>.from(data) : res;
  }

  /// Lấy danh sách hội thoại gần nhất.
  Future<List<Map<String, dynamic>>> getRecentChats({
    int offset = 0,
    int count = 10,
  }) async {
    final encoded = Uri.encodeComponent(
      jsonEncode({'offset': offset, 'count': count}),
    );
    final res = await _getOpenApi('/v2.0/oa/listrecentchat?data=$encoded');
    final data = res['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Lấy lịch sử tin nhắn với một khách hàng theo `user_id`.
  Future<List<Map<String, dynamic>>> getConversation(
    String userId, {
    int offset = 0,
    int count = 10,
  }) async {
    final safeCount = count.clamp(1, 10);
    final encoded = Uri.encodeComponent(
      jsonEncode({'user_id': userId, 'offset': offset, 'count': safeCount}),
    );
    final res = await _getOpenApi('/v2.0/oa/conversation?data=$encoded');
    final data = res['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Lấy thông tin chi tiết khách hàng theo `user_id`.
  Future<Map<String, dynamic>> getUserDetail(String userId) async {
    final encoded = Uri.encodeComponent(jsonEncode({'user_id': userId}));
    final res = await _getOpenApi('/v3.0/oa/user/detail?data=$encoded');
    final data = res['data'];
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }

  /// Gửi tin nhắn văn bản tư vấn tới khách hàng qua Zalo OA.
  Future<void> sendTextMessage({
    required String userId,
    required String text,
  }) async {
    final config = await ZaloOaConfig.load();
    if (config.accessToken.isEmpty) {
      throw Exception(
        'Chưa nhập OA Access Token trong mục Cấu hình (/settings).',
      );
    }

    final url = '$_openApiBase/v3.0/oa/message/cs';
    debugPrint('[ZaloOA] POST $url -> user_id=$userId');

    if (kIsWeb) {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${config.accessToken}',
        },
        body: jsonEncode({
          'recipient': {'user_id': userId},
          'message': {'text': text},
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Lỗi gửi tin Zalo OA (${response.statusCode})');
      }
      final map = jsonDecode(response.body);
      if (map is Map) {
        final errorCode = (map['error'] as num?)?.toInt() ?? 0;
        if (errorCode != 0) {
          throw Exception('Zalo OA lỗi ($errorCode): ${map['message'] ?? ''}');
        }
      }
      return;
    }

    final response = await _client.post(
      url,
      {
        'recipient': {'user_id': userId},
        'message': {'text': text},
      },
      headers: {
        'Content-Type': 'application/json',
        'access_token': config.accessToken,
        'Authorization': 'Bearer ${config.accessToken}',
      },
    );

    if (response.status.hasError) {
      throw Exception(
        response.statusText ?? 'Lỗi gửi tin Zalo OA (${response.statusCode})',
      );
    }

    final body = response.body;
    final map = body is String ? jsonDecode(body) : body;
    if (map is Map) {
      final errorCode = (map['error'] as num?)?.toInt() ?? 0;
      if (errorCode != 0) {
        throw Exception('Zalo OA lỗi ($errorCode): ${map['message'] ?? ''}');
      }
    }
  }

  /// Gia hạn cặp OA Access Token + Refresh Token mới (OAuth v4).
  Future<({String accessToken, String refreshToken})>
  refreshAccessToken() async {
    final config = await ZaloOaConfig.load();
    if (config.appId.isEmpty ||
        config.appSecret.isEmpty ||
        config.refreshToken.isEmpty) {
      throw Exception(
        'Cần nhập đủ App ID, App Secret Key và Refresh Token để gia hạn.',
      );
    }

    final url = '$_oauthBase/v4/oa/access_token';
    debugPrint('[ZaloOA] POST $url (refresh_token)');

    final bodyStr =
        'refresh_token=${Uri.encodeQueryComponent(config.refreshToken)}'
        '&app_id=${Uri.encodeQueryComponent(config.appId)}'
        '&grant_type=refresh_token';

    final response = await _client.post(
      url,
      bodyStr,
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        'secret_key': config.appSecret,
      },
    );

    if (response.status.hasError) {
      throw Exception(
        response.statusText ?? 'Lỗi gia hạn token (${response.statusCode})',
      );
    }

    final raw = response.body;
    final map = raw is String ? jsonDecode(raw) : raw;
    if (map is! Map || map['access_token'] == null) {
      throw Exception(
        'Gia hạn token thất bại: ${map is Map ? map['error_description'] ?? map['error'] : raw}',
      );
    }

    final newAccess = map['access_token'].toString();
    final newRefresh = map['refresh_token']?.toString() ?? config.refreshToken;
    await ZaloOaConfig.updateTokens(
      accessToken: newAccess,
      refreshToken: newRefresh,
    );
    return (accessToken: newAccess, refreshToken: newRefresh);
  }

  /// Lấy danh sách hội thoại thật từ Zalo OA đã chuẩn hóa cho màn hình `/chat`.
  Future<List<ZaloOaThread>> fetchRecentThreads({int count = 10}) async {
    final items = await getRecentChats(count: count);
    final threads = <ZaloOaThread>[];
    final seenUserIds = <String>{};

    for (final item in items) {
      final src = (item['src'] as num?)?.toInt() ?? 1;
      // src == 1: khách gửi cho OA -> from_id là khách; src == 0: OA gửi cho khách -> to_id là khách
      final userId =
          (src == 1 ? item['from_id'] : item['to_id'])?.toString() ??
          item['from_id']?.toString() ??
          '';
      if (userId.isEmpty || !seenUserIds.add(userId)) continue;

      String displayName =
          (src == 1 ? item['from_display_name'] : item['to_display_name'])
              ?.toString() ??
          '';
      String avatar =
          (src == 1 ? item['from_avatar'] : item['to_avatar'])?.toString() ??
          '';

      if (displayName.isEmpty) {
        try {
          final detail = await getUserDetail(userId);
          displayName = detail['display_name']?.toString() ?? '';
          if (avatar.isEmpty) avatar = detail['avatar']?.toString() ?? '';
        } catch (_) {
          // Bỏ qua nếu chưa có quyền user/detail.
        }
      }

      if (displayName.isEmpty) displayName = 'Khách Zalo ($userId)';

      final msgText = item['message']?.toString() ?? '';
      final ts = (item['time'] as num?)?.toInt() ?? 0;

      threads.add(
        ZaloOaThread(
          userId: userId,
          displayName: displayName,
          avatarUrl: avatar,
          lastMessage: msgText.isNotEmpty ? msgText : '[Tệp / Hình ảnh]',
          lastTimeText: _formatTimestamp(ts),
        ),
      );
    }

    return threads;
  }

  /// Lấy lịch sử tin nhắn của 1 khách hàng trên Zalo OA (hỗ trợ phân trang > 10 tin)
  /// và chuyển sang `ZaloBridgeMessage`.
  Future<List<ZaloBridgeMessage>> fetchThreadMessages(
    String userId,
    String displayName, {
    int count = 30,
  }) async {
    final targetCount = count.clamp(1, 50);
    final allItems = <Map<String, dynamic>>[];
    final seenIds = <String>{};

    for (var offset = 0; offset < targetCount; offset += 10) {
      final batchSize = (targetCount - offset).clamp(1, 10);
      final page = await getConversation(
        userId,
        offset: offset,
        count: batchSize,
      );
      if (page.isEmpty) break;

      for (final item in page) {
        final ts = (item['time'] as num?)?.toInt() ?? 0;
        final rawId = item['message_id']?.toString() ?? '';
        final id = rawId.isNotEmpty ? rawId : '${userId}_$ts';
        if (seenIds.add(id)) {
          allItems.add(item);
        }
      }

      if (page.length < batchSize) break;
    }

    final messages = allItems.map((item) {
      final src = (item['src'] as num?)?.toInt() ?? 1;
      final ts = (item['time'] as num?)?.toInt() ?? 0;
      final rawText = item['message']?.toString() ?? '';
      final type = item['type']?.toString() ?? 'text';
      final text = rawText.isNotEmpty ? rawText : '[$type]';
      final rawId = item['message_id']?.toString() ?? '';

      return ZaloBridgeMessage(
        id: rawId.isNotEmpty ? rawId : '${userId}_$ts',
        senderName: displayName,
        text: text,
        time: _formatTimestamp(ts),
        fromZalo: src == 1,
        timestampMs: ts,
      );
    }).toList();

    // Zalo trả về mới nhất trước -> đảo lại để hiển thị từ trên xuống dưới.
    return messages.reversed.toList();
  }

  String _formatTimestamp(int millis) {
    if (millis <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

class ZaloOaThread {
  final String userId;
  final String displayName;
  final String avatarUrl;
  final String lastMessage;
  final String lastTimeText;

  const ZaloOaThread({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    required this.lastMessage,
    required this.lastTimeText,
  });

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return displayName
        .substring(0, displayName.length >= 2 ? 2 : 1)
        .toUpperCase();
  }
}
