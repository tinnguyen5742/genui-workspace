import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_core/helper/services/odoo_rpc_service.dart';
import 'package:flutter_core/helper/services/zalo_oa_service.dart';
import 'package:flutter_core/helper/theme/app_notifier.dart';
import 'package:flutter_core/helper/utils/my_shadow.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/widgets/my_card.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_flex.dart';
import 'package:flutter_core/helper/widgets/my_flex_item.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/helper/widgets/responsive.dart';
import 'package:flutter_core/views/layout/layout.dart';
import 'package:flutter_core/widgets/app_input.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AiConfigScreen extends StatefulWidget {
  const AiConfigScreen({super.key});

  @override
  State<AiConfigScreen> createState() => _AiConfigScreenState();
}

class _AiConfigScreenState extends State<AiConfigScreen> with UIMixin {
  static const _storageKey = 'paia_ai_config';

  final _apiKeyController = TextEditingController();
  final _endpointController = TextEditingController(
    text: 'https://generativelanguage.googleapis.com/v1beta',
  );
  final _contextController = TextEditingController(
    text:
        'Bạn là trợ lý AI của PAIA. Hãy trả lời ngắn gọn, chính xác bằng tiếng Việt và đề xuất giao diện trực quan khi phù hợp.',
  );
  final _maxTokensController = TextEditingController(text: '2048');

  final _odooUrlController = TextEditingController(
    text: kIsWeb
        ? 'http://localhost:8063/jsonrpc'
        : 'https://odoo66.duckdns.org:8066/jsonrpc',
  );
  final _odooDbController = TextEditingController(text: 'PAT');
  final _odooUidController = TextEditingController(text: '2');
  final _odooApiKeyController = TextEditingController(
    text: '057d489c33d2ea26b2bc1614fd9e63f2a8448a09',
  );
  final _odooModelController = TextEditingController(text: 'res.partner');

  final _zaloAppIdController = TextEditingController();
  final _zaloAppSecretController = TextEditingController();
  final _zaloAccessTokenController = TextEditingController();
  final _zaloRefreshTokenController = TextEditingController();
  final _zaloOaSecretController = TextEditingController();

  bool _hideApiKey = true;
  bool _hideOdooApiKey = true;
  bool _hideZaloAppSecret = true;
  bool _hideZaloAccessToken = true;
  bool _hideZaloRefreshToken = true;
  bool _hideZaloOaSecret = true;
  bool _enableOdoo = true;
  bool _enableZaloOa = false;
  bool _enableGenUi = true;
  bool _enableMemory = true;
  bool _isSaving = false;
  bool _isTestingOdoo = false;
  bool _isLoadingCompanies = false;
  bool _isTestingZalo = false;
  bool _isRefreshingZalo = false;
  double _temperature = 0.7;
  String _selectedModel = 'Gemini 3.5 Flash Lite';
  String _responseLanguage = 'Tiếng Việt';

  List<OdooCompany> _companies = [];
  int? _selectedCompanyId;
  String _selectedCompanyName = '';

  static const _models = [
    'Gemini 3.5 Flash Lite',
    'Gemini 3.5 Flash',
    'Gemini 3.5 Pro',
    'GPT-4o',
    'Claude 3.7 Sonnet',
  ];

  static const _languages = [
    'Tiếng Việt',
    'English',
    'Tự động theo người dùng',
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedConfig();
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _endpointController.dispose();
    _contextController.dispose();
    _maxTokensController.dispose();
    _odooUrlController.dispose();
    _odooDbController.dispose();
    _odooUidController.dispose();
    _odooApiKeyController.dispose();
    _odooModelController.dispose();
    _zaloAppIdController.dispose();
    _zaloAppSecretController.dispose();
    _zaloAccessTokenController.dispose();
    _zaloRefreshTokenController.dispose();
    _zaloOaSecretController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty || !mounted) return;

    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      debugPrint(
        '[Settings] Cấu hình đã lưu trong SharedPreferences:\n${const JsonEncoder.withIndent('  ').convert(data)}',
      );
      setState(() {
        _apiKeyController.text = data['apiKey'] as String? ?? '';
        _endpointController.text =
            data['endpoint'] as String? ?? _endpointController.text;
        _contextController.text =
            data['contextAi'] as String? ?? _contextController.text;
        _maxTokensController.text =
            data['maxTokens'] as String? ?? _maxTokensController.text;
        _temperature = (data['temperature'] as num?)?.toDouble() ?? 0.7;
        final model = data['model'] as String?;
        if (model != null && _models.contains(model)) _selectedModel = model;
        final lang = data['language'] as String?;
        if (lang != null && _languages.contains(lang)) {
          _responseLanguage = lang;
        }
        _enableGenUi = data['enableGenUi'] as bool? ?? true;
        _enableMemory = data['enableMemory'] as bool? ?? true;

        _odooUrlController.text =
            data['odooUrl'] as String? ?? _odooUrlController.text;
        _odooDbController.text =
            data['odooDb'] as String? ?? _odooDbController.text;
        _odooUidController.text =
            data['odooUid'] as String? ?? _odooUidController.text;
        final savedOdooKey = data['odooApiKey'] as String? ?? '';
        if (savedOdooKey.isNotEmpty) {
          _odooApiKeyController.text = savedOdooKey;
        }
        _odooModelController.text =
            data['odooModel'] as String? ?? _odooModelController.text;
        _enableOdoo = data['enableOdoo'] as bool? ?? true;
        _selectedCompanyId = (data['odooCompanyId'] as num?)?.toInt();
        _selectedCompanyName =
            (data['odooCompanyName'] as String?)?.trim() ?? '';
        if (_selectedCompanyId != null && _selectedCompanyName.isNotEmpty) {
          _companies = [
            OdooCompany(id: _selectedCompanyId!, name: _selectedCompanyName),
          ];
        }

        _enableZaloOa = data['enableZaloOa'] as bool? ?? false;
        _zaloAppIdController.text = data['zaloAppId'] as String? ?? '';
        _zaloAppSecretController.text = data['zaloAppSecret'] as String? ?? '';
        _zaloAccessTokenController.text =
            data['zaloAccessToken'] as String? ?? '';
        _zaloRefreshTokenController.text =
            data['zaloRefreshToken'] as String? ?? '';
        _zaloOaSecretController.text = data['zaloOaSecret'] as String? ?? '';
      });
    } catch (_) {
      // Keep default values if stored JSON is malformed.
    }
  }

  Future<void> _persistConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'apiKey': _apiKeyController.text.trim(),
      'endpoint': _endpointController.text.trim(),
      'contextAi': _contextController.text.trim(),
      'maxTokens': _maxTokensController.text.trim(),
      'temperature': _temperature,
      'model': _selectedModel,
      'language': _responseLanguage,
      'enableGenUi': _enableGenUi,
      'enableMemory': _enableMemory,
      'odooUrl': _odooUrlController.text.trim(),
      'odooDb': _odooDbController.text.trim(),
      'odooUid': _odooUidController.text.trim(),
      'odooApiKey': _odooApiKeyController.text.trim(),
      'odooModel': _odooModelController.text.trim(),
      'odooCompanyId': _selectedCompanyId,
      'odooCompanyName': _selectedCompanyName,
      'enableOdoo': _enableOdoo,
      'enableZaloOa': _enableZaloOa,
      'zaloAppId': _zaloAppIdController.text.trim(),
      'zaloAppSecret': _zaloAppSecretController.text.trim(),
      'zaloAccessToken': _zaloAccessTokenController.text.trim(),
      'zaloRefreshToken': _zaloRefreshTokenController.text.trim(),
      'zaloOaSecret': _zaloOaSecretController.text.trim(),
    };
    await prefs.setString(_storageKey, jsonEncode(payload));
    debugPrint(
      '[Settings] Đã lưu cấu hình: Odoo=${payload['enableOdoo']}, Zalo OA=${payload['enableZaloOa']}',
    );
  }

  Future<void> _saveConfig() async {
    setState(() => _isSaving = true);
    try {
      await _persistConfig();
      if (!mounted) return;
      _showToast('Đã lưu cấu hình AI & Odoo thành công!', contentTheme.primary);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _loadOdooCompanies() async {
    setState(() => _isLoadingCompanies = true);
    try {
      await _persistConfig();
      final list = await OdooRpcService.instance.fetchCompanies();
      if (!mounted) return;
      setState(() {
        _companies = list;
        if (_selectedCompanyId != null &&
            !_companies.any((c) => c.id == _selectedCompanyId)) {
          _selectedCompanyId = null;
          _selectedCompanyName = '';
        }
      });
      _showToast(
        'Đã tải ${list.length} công ty từ Odoo!',
        contentTheme.success,
      );
    } catch (e) {
      if (!mounted) return;
      _showToast(
        'Không tải được danh sách công ty: ${e.toString().replaceFirst('Exception: ', '')}',
        contentTheme.danger,
      );
    } finally {
      if (mounted) setState(() => _isLoadingCompanies = false);
    }
  }

  Future<void> _testOdooConnection() async {
    setState(() => _isTestingOdoo = true);
    try {
      await _persistConfig();
      await OdooRpcService.instance.fetchPartners(limit: 1);
      if (!mounted) return;
      _showToast('Kết nối Odoo thành công!', contentTheme.success);
    } catch (e) {
      if (!mounted) return;
      _showToast(
        'Lỗi kết nối Odoo: ${e.toString().replaceFirst('Exception: ', '')}',
        contentTheme.danger,
      );
    } finally {
      if (mounted) setState(() => _isTestingOdoo = false);
    }
  }

  Future<void> _testZaloConnection() async {
    setState(() => _isTestingZalo = true);
    try {
      await _persistConfig();
      final info = await ZaloOaService.instance.getOaInfo();
      if (!mounted) return;
      final oaName = info['name']?.toString() ?? 'Zalo OA';
      _showToast('Kết nối thành công: $oaName!', contentTheme.success);
    } catch (e) {
      if (!mounted) return;
      _showToast(
        'Lỗi kết nối Zalo OA: ${e.toString().replaceFirst('Exception: ', '')}',
        contentTheme.danger,
      );
    } finally {
      if (mounted) setState(() => _isTestingZalo = false);
    }
  }

  Future<void> _refreshZaloToken() async {
    setState(() => _isRefreshingZalo = true);
    try {
      await _persistConfig();
      final tokens = await ZaloOaService.instance.refreshAccessToken();
      if (!mounted) return;
      setState(() {
        _zaloAccessTokenController.text = tokens.accessToken;
        _zaloRefreshTokenController.text = tokens.refreshToken;
      });
      _showToast('Đã gia hạn OA Access Token mới!', contentTheme.success);
    } catch (e) {
      if (!mounted) return;
      _showToast(
        e.toString().replaceFirst('Exception: ', ''),
        contentTheme.danger,
      );
    } finally {
      if (mounted) setState(() => _isRefreshingZalo = false);
    }
  }

  void _resetDefaults() {
    setState(() {
      _apiKeyController.clear();
      _endpointController.text =
          'https://generativelanguage.googleapis.com/v1beta';
      _contextController.text =
          'Bạn là trợ lý AI của PAIA. Hãy trả lời ngắn gọn, chính xác bằng tiếng Việt và đề xuất giao diện trực quan khi phù hợp.';
      _maxTokensController.text = '2048';
      _temperature = 0.7;
      _selectedModel = _models.first;
      _responseLanguage = _languages.first;
      _enableGenUi = true;
      _enableMemory = true;
      _odooUrlController.text = kIsWeb
          ? 'http://localhost:8063/jsonrpc'
          : 'https://odoo66.duckdns.org:8066/jsonrpc';
      _odooDbController.text = 'PAT';
      _odooUidController.text = '2';
      _odooApiKeyController.text = '057d489c33d2ea26b2bc1614fd9e63f2a8448a09';
      _odooModelController.text = 'res.partner';
      _selectedCompanyId = null;
      _selectedCompanyName = '';
      _companies = [];
      _enableOdoo = true;
      _enableZaloOa = false;
      _zaloAppIdController.clear();
      _zaloAppSecretController.clear();
      _zaloAccessTokenController.clear();
      _zaloRefreshTokenController.clear();
      _zaloOaSecretController.clear();
    });
  }

  void _showToast(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppNotifier>();

    return Layout(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              MyText.titleMedium(
                'Cấu hình AI & Odoo ERP',
                fontSize: 18,
                fontWeight: 600,
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _resetDefaults,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: contentTheme.cardText,
                      side: BorderSide(color: contentTheme.cardBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(RemixIcons.refresh_line, size: 16),
                    label: const Text('Khôi phục mặc định'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveConfig,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: contentTheme.primary,
                      foregroundColor: contentTheme.onPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: _isSaving
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: contentTheme.onPrimary,
                            ),
                          )
                        : const Icon(RemixIcons.save_3_line, size: 16),
                    label: Text(_isSaving ? 'Đang lưu...' : 'Lưu cấu hình'),
                  ),
                ],
              ),
            ],
          ),
          MySpacing.height(flexSpacing),
          MyFlex(
            children: [
              MyFlexItem(sizes: 'lg-7', child: _buildAiCard()),
              MyFlexItem(sizes: 'lg-5', child: _buildParametersCard()),
              MyFlexItem(sizes: 'lg-12', child: _buildOdooCard()),
              MyFlexItem(sizes: 'lg-12', child: _buildZaloOaCard()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiCard() {
    return MyCard(
      shadow: MyShadow(elevation: 0.4),
      borderRadiusAll: 12,
      paddingAll: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.titleMedium('Kết nối & Ngữ cảnh AI', fontWeight: 600),
          MySpacing.height(4),
          MyText.bodySmall(
            'Thiết lập khóa API, mô hình và ngữ cảnh hệ thống cho trợ lý AI.',
            muted: true,
          ),
          MySpacing.height(18),
          AppInput(
            controller: _apiKeyController,
            label: 'API Key',
            hintText: 'Nhập khóa API (ví dụ: AIza... hoặc sk-...)',
            obscureText: _hideApiKey,
            prefixIcon: Icon(
              RemixIcons.key_2_line,
              size: 17,
              color: contentTheme.cardTextMuted,
            ),
            suffixIcon: IconButton(
              tooltip: _hideApiKey ? 'Hiện API Key' : 'Ẩn API Key',
              onPressed: () => setState(() => _hideApiKey = !_hideApiKey),
              icon: Icon(
                _hideApiKey ? RemixIcons.eye_line : RemixIcons.eye_off_line,
                size: 17,
                color: contentTheme.cardTextMuted,
              ),
            ),
          ),
          MySpacing.height(14),
          MyFlex(
            contentPadding: false,
            children: [
              MyFlexItem(
                sizes: 'lg-6 md-6',
                child: _buildDropdown(
                  label: 'Mô hình AI (Model)',
                  value: _selectedModel,
                  items: _models,
                  icon: RemixIcons.robot_2_line,
                  onChanged: (value) {
                    if (value != null) setState(() => _selectedModel = value);
                  },
                ),
              ),
              MyFlexItem(
                sizes: 'lg-6 md-6',
                child: AppInput(
                  controller: _endpointController,
                  label: 'Endpoint API',
                  hintText: 'https://...',
                  prefixIcon: Icon(
                    RemixIcons.link_m,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
              ),
            ],
          ),
          MySpacing.height(14),
          AppInput(
            controller: _contextController,
            label: 'Context AI (System Prompt)',
            hintText: 'Nhập vai trò, phong cách trả lời và nghiệp vụ cho AI...',
            minLines: 4,
            maxLines: 7,
          ),
        ],
      ),
    );
  }

  Widget _buildParametersCard() {
    return MyCard(
      shadow: MyShadow(elevation: 0.4),
      borderRadiusAll: 12,
      paddingAll: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.titleMedium('Tham số & Hành vi', fontWeight: 600),
          MySpacing.height(4),
          MyText.bodySmall(
            'Tinh chỉnh mức độ sáng tạo và giới hạn phản hồi.',
            muted: true,
          ),
          MySpacing.height(18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              MyText.labelMedium('Độ sáng tạo (Temperature)', fontWeight: 600),
              MyContainer(
                padding: MySpacing.xy(10, 4),
                borderRadiusAll: 100,
                color: contentTheme.primary.withValues(alpha: 0.14),
                child: MyText.labelSmall(
                  _temperature.toStringAsFixed(1),
                  color: contentTheme.primary,
                  fontWeight: 600,
                ),
              ),
            ],
          ),
          Slider(
            value: _temperature,
            min: 0.0,
            max: 1.0,
            divisions: 10,
            onChanged: (value) => setState(() => _temperature = value),
          ),
          MySpacing.height(10),
          AppInput(
            controller: _maxTokensController,
            label: 'Giới hạn Token tối đa',
            hintText: '2048',
            keyboardType: TextInputType.number,
            prefixIcon: Icon(
              RemixIcons.hashtag,
              size: 16,
              color: contentTheme.cardTextMuted,
            ),
          ),
          MySpacing.height(14),
          _buildDropdown(
            label: 'Ngôn ngữ phản hồi mặc định',
            value: _responseLanguage,
            items: _languages,
            icon: RemixIcons.translate_2,
            onChanged: (value) {
              if (value != null) setState(() => _responseLanguage = value);
            },
          ),
          MySpacing.height(14),
          Divider(color: contentTheme.cardBorder),
          MySpacing.height(8),
          _buildSwitchRow(
            title: 'Tự động sinh giao diện (GenUI)',
            subtitle: 'Cho phép AI dựng biểu đồ, bảng và form tương tác.',
            value: _enableGenUi,
            onChanged: (val) => setState(() => _enableGenUi = val),
          ),
          MySpacing.height(10),
          _buildSwitchRow(
            title: 'Ghi nhớ ngữ cảnh hội thoại',
            subtitle: 'Giữ lại lịch sử các câu hỏi trước trong phiên.',
            value: _enableMemory,
            onChanged: (val) => setState(() => _enableMemory = val),
          ),
        ],
      ),
    );
  }

  Widget _buildOdooCard() {
    return MyCard(
      shadow: MyShadow(elevation: 0.4),
      borderRadiusAll: 12,
      paddingAll: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MyText.titleMedium('Cấu hình Odoo ERP', fontWeight: 600),
                  MySpacing.height(4),
                  MyText.bodySmall(
                    'Thông số JSON-RPC kết nối Odoo dùng cho Khách hàng, Tổng quan và tạo Báo giá/SO.',
                    muted: true,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isTestingOdoo ? null : _testOdooConnection,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: contentTheme.primary,
                      side: BorderSide(
                        color: contentTheme.primary.withValues(alpha: 0.5),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: _isTestingOdoo
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: contentTheme.primary,
                            ),
                          )
                        : const Icon(RemixIcons.plug_line, size: 16),
                    label: Text(
                      _isTestingOdoo ? 'Đang kiểm tra...' : 'Kiểm tra kết nối',
                    ),
                  ),
                  MySpacing.width(12),
                  Switch(
                    value: _enableOdoo,
                    activeThumbColor: contentTheme.primary,
                    onChanged: (val) => setState(() => _enableOdoo = val),
                  ),
                ],
              ),
            ],
          ),
          MySpacing.height(18),
          MyFlex(
            contentPadding: false,
            children: [
              MyFlexItem(
                sizes: 'lg-6 md-6',
                child: AppInput(
                  controller: _odooUrlController,
                  label: 'Odoo JSON-RPC URL',
                  hintText: kIsWeb
                      ? 'http://localhost:8063/jsonrpc'
                      : 'https://odoo66.duckdns.org:8066/jsonrpc',
                  prefixIcon: Icon(
                    RemixIcons.server_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-3 md-6',
                child: AppInput(
                  controller: _odooDbController,
                  label: 'Database (db)',
                  hintText: 'PAT',
                  prefixIcon: Icon(
                    RemixIcons.database_2_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-3 md-6',
                child: AppInput(
                  controller: _odooUidController,
                  label: 'User ID (uid)',
                  hintText: '2',
                  keyboardType: TextInputType.number,
                  prefixIcon: Icon(
                    RemixIcons.user_settings_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-6 md-6',
                child: AppInput(
                  controller: _odooApiKeyController,
                  label: 'Odoo API Key',
                  hintText: 'Nhập API Key từ Odoo',
                  obscureText: _hideOdooApiKey,
                  prefixIcon: Icon(
                    RemixIcons.key_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _hideOdooApiKey
                        ? 'Hiện Odoo API Key'
                        : 'Ẩn Odoo API Key',
                    onPressed: () =>
                        setState(() => _hideOdooApiKey = !_hideOdooApiKey),
                    icon: Icon(
                      _hideOdooApiKey
                          ? RemixIcons.eye_line
                          : RemixIcons.eye_off_line,
                      size: 17,
                      color: contentTheme.cardTextMuted,
                    ),
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-6 md-6',
                child: AppInput(
                  controller: _odooModelController,
                  label: 'Model mặc định',
                  hintText: 'res.partner',
                  prefixIcon: Icon(
                    RemixIcons.table_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
              ),
              MyFlexItem(sizes: 'lg-12', child: _buildCompanySelector()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompanySelector() {
    final dropdownValue = _companies.any((c) => c.id == _selectedCompanyId)
        ? _selectedCompanyId
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyText.labelMedium('Công ty / Tổ chức (res.company)', fontWeight: 600),
        MySpacing.height(6),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int?>(
                initialValue: dropdownValue,
                hint: Text(
                  _companies.isEmpty
                      ? 'Bấm "Tải công ty" để lấy danh sách từ Odoo'
                      : 'Tất cả công ty (Mặc định)',
                  style: TextStyle(
                    fontSize: 13,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
                style: TextStyle(
                  fontSize: 13,
                  color: contentTheme.onBackground,
                ),
                dropdownColor: contentTheme.cardBackground,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: contentTheme.background,
                  isDense: true,
                  prefixIcon: Icon(
                    RemixIcons.building_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: contentTheme.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: contentTheme.cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: contentTheme.primary,
                      width: 1.2,
                    ),
                  ),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Tất cả công ty (Mặc định)'),
                  ),
                  ..._companies.map(
                    (company) => DropdownMenuItem<int?>(
                      value: company.id,
                      child: Text(
                        '${company.name} (ID: ${company.id})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedCompanyId = value;
                    _selectedCompanyName =
                        _companies
                            .where((c) => c.id == value)
                            .map((c) => c.name)
                            .firstOrNull ??
                        '';
                  });
                },
              ),
            ),
            MySpacing.width(10),
            OutlinedButton.icon(
              onPressed: _isLoadingCompanies ? null : _loadOdooCompanies,
              style: OutlinedButton.styleFrom(
                foregroundColor: contentTheme.onBackground,
                side: BorderSide(color: contentTheme.cardBorder),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isLoadingCompanies
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: contentTheme.primary,
                      ),
                    )
                  : const Icon(RemixIcons.download_cloud_2_line, size: 16),
              label: Text(_isLoadingCompanies ? 'Đang tải...' : 'Tải công ty'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildZaloOaCard() {
    return MyCard(
      shadow: MyShadow(elevation: 0.4),
      borderRadiusAll: 12,
      paddingAll: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MyText.titleMedium('Cấu hình Zalo OA', fontWeight: 600),
                  MySpacing.height(4),
                  MyText.bodySmall(
                    'Thông số kết nối Zalo Official Account thật (App ID, Secret Key, OA Access Token & Refresh Token).',
                    muted: true,
                  ),
                ],
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isRefreshingZalo ? null : _refreshZaloToken,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: contentTheme.cardText,
                      side: BorderSide(color: contentTheme.cardBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: _isRefreshingZalo
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: contentTheme.primary,
                            ),
                          )
                        : const Icon(RemixIcons.refresh_line, size: 16),
                    label: Text(
                      _isRefreshingZalo ? 'Đang gia hạn...' : 'Gia hạn Token',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isTestingZalo ? null : _testZaloConnection,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xff0088ff),
                      side: BorderSide(
                        color: const Color(0xff0088ff).withValues(alpha: 0.5),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: _isTestingZalo
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xff0088ff),
                            ),
                          )
                        : const Icon(RemixIcons.plug_line, size: 16),
                    label: Text(
                      _isTestingZalo ? 'Đang kiểm tra...' : 'Kiểm tra kết nối',
                    ),
                  ),
                  Switch(
                    value: _enableZaloOa,
                    activeThumbColor: const Color(0xff0088ff),
                    onChanged: (val) => setState(() => _enableZaloOa = val),
                  ),
                ],
              ),
            ],
          ),
          MySpacing.height(18),
          MyFlex(
            contentPadding: false,
            children: [
              MyFlexItem(
                sizes: 'lg-4 md-6',
                child: AppInput(
                  controller: _zaloAppIdController,
                  label: 'App ID',
                  hintText: 'Ví dụ: 2750941391123114102',
                  keyboardType: TextInputType.number,
                  prefixIcon: Icon(
                    RemixIcons.apps_2_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-4 md-6',
                child: AppInput(
                  controller: _zaloAppSecretController,
                  label: 'App Secret Key',
                  hintText: 'Nhập App Secret Key',
                  obscureText: _hideZaloAppSecret,
                  prefixIcon: Icon(
                    RemixIcons.shield_keyhole_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _hideZaloAppSecret ? 'Hiện' : 'Ẩn',
                    onPressed: () => setState(
                      () => _hideZaloAppSecret = !_hideZaloAppSecret,
                    ),
                    icon: Icon(
                      _hideZaloAppSecret
                          ? RemixIcons.eye_line
                          : RemixIcons.eye_off_line,
                      size: 17,
                      color: contentTheme.cardTextMuted,
                    ),
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-4 md-12',
                child: AppInput(
                  controller: _zaloOaSecretController,
                  label: 'OA Secret Key (Webhook)',
                  hintText: 'Tùy chọn (dùng xác thực Webhook)',
                  obscureText: _hideZaloOaSecret,
                  prefixIcon: Icon(
                    RemixIcons.lock_password_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _hideZaloOaSecret ? 'Hiện' : 'Ẩn',
                    onPressed: () =>
                        setState(() => _hideZaloOaSecret = !_hideZaloOaSecret),
                    icon: Icon(
                      _hideZaloOaSecret
                          ? RemixIcons.eye_line
                          : RemixIcons.eye_off_line,
                      size: 17,
                      color: contentTheme.cardTextMuted,
                    ),
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-6 md-6',
                child: AppInput(
                  controller: _zaloAccessTokenController,
                  label: 'OA Access Token (hiệu lực ~25 giờ)',
                  hintText: 'Dán OA Access Token từ API Explorer',
                  obscureText: _hideZaloAccessToken,
                  prefixIcon: Icon(
                    RemixIcons.key_2_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _hideZaloAccessToken ? 'Hiện' : 'Ẩn',
                    onPressed: () => setState(
                      () => _hideZaloAccessToken = !_hideZaloAccessToken,
                    ),
                    icon: Icon(
                      _hideZaloAccessToken
                          ? RemixIcons.eye_line
                          : RemixIcons.eye_off_line,
                      size: 17,
                      color: contentTheme.cardTextMuted,
                    ),
                  ),
                ),
              ),
              MyFlexItem(
                sizes: 'lg-6 md-6',
                child: AppInput(
                  controller: _zaloRefreshTokenController,
                  label: 'Refresh Token (hiệu lực ~3 tháng)',
                  hintText: 'Dán Refresh Token để tự động gia hạn',
                  obscureText: _hideZaloRefreshToken,
                  prefixIcon: Icon(
                    RemixIcons.restart_line,
                    size: 17,
                    color: contentTheme.cardTextMuted,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _hideZaloRefreshToken ? 'Hiện' : 'Ẩn',
                    onPressed: () => setState(
                      () => _hideZaloRefreshToken = !_hideZaloRefreshToken,
                    ),
                    icon: Icon(
                      _hideZaloRefreshToken
                          ? RemixIcons.eye_line
                          : RemixIcons.eye_off_line,
                      size: 17,
                      color: contentTheme.cardTextMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> items,
    required IconData icon,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyText.labelMedium(label, fontWeight: 600),
        MySpacing.height(6),
        DropdownButtonFormField<String>(
          initialValue: value,
          onChanged: onChanged,
          style: TextStyle(fontSize: 13, color: contentTheme.onBackground),
          dropdownColor: contentTheme.cardBackground,
          decoration: InputDecoration(
            filled: true,
            fillColor: contentTheme.background,
            isDense: true,
            prefixIcon: Icon(icon, size: 17, color: contentTheme.cardTextMuted),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: contentTheme.cardBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: contentTheme.cardBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: contentTheme.primary, width: 1.2),
            ),
          ),
          items: items
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text(item, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildSwitchRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MyText.bodySmall(title, fontWeight: 600),
              MySpacing.height(2),
              MyText.labelSmall(subtitle, muted: true),
            ],
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: contentTheme.primary,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
