import 'package:flutter/material.dart';
import 'package:flutter_core/helper/services/odoo_rpc_service.dart';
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
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> with UIMixin {
  String _query = '';
  bool _isLoading = true;
  String? _error;
  List<OdooPartner> _partners = [];

  OdooPartner? _selectedPartner;
  bool _isLoadingOrders = false;
  String? _ordersError;
  List<OdooSaleOrder> _orders = [];

  @override
  void initState() {
    super.initState();
    _loadPartners();
  }

  Future<void> _loadPartners() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await OdooRpcService.instance.fetchPartners(limit: 50);
      if (!mounted) return;
      setState(() {
        _partners = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _openPartnerDetail(OdooPartner partner) async {
    setState(() {
      _selectedPartner = partner;
      _isLoadingOrders = true;
      _ordersError = null;
      _orders = [];
    });

    try {
      final list = await OdooRpcService.instance.fetchPartnerOrders(partner.id);
      if (!mounted) return;
      setState(() {
        _orders = list;
        _isLoadingOrders = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ordersError = e.toString().replaceFirst('Exception: ', '');
        _isLoadingOrders = false;
      });
    }
  }

  List<OdooPartner> get _filteredPartners {
    if (_query.isEmpty) return _partners;
    return _partners.where((p) {
      return p.name.toLowerCase().contains(_query) ||
          p.code.toLowerCase().contains(_query) ||
          p.phone.toLowerCase().contains(_query) ||
          p.email.toLowerCase().contains(_query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppNotifier>();

    return Layout(
      child: _selectedPartner == null
          ? _buildCustomersView()
          : _buildCustomerDetailView(_selectedPartner!),
    );
  }

  Widget _buildCustomersView() {
    final items = _filteredPartners;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            MyText.titleMedium('Khách hàng', fontSize: 18, fontWeight: 600),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _isLoading ? null : _loadPartners,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: contentTheme.onBackground,
                    side: BorderSide(color: contentTheme.cardBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(RemixIcons.refresh_line, size: 16),
                  label: const Text('Làm mới'),
                ),
              ],
            ),
          ],
        ),
        MySpacing.height(flexSpacing),
        MyCard(
          shadow: MyShadow(elevation: 0.4),
          borderRadiusAll: 12,
          paddingAll: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyText.titleMedium(
                            'Danh sách khách hàng (Odoo · res.partner)',
                            fontWeight: 600,
                          ),
                          MySpacing.height(2),
                          MyText.bodySmall(
                            _isLoading
                                ? 'Đang tải dữ liệu thật từ Odoo...'
                                : 'Tổng ${items.length} khách hàng. Chọn một dòng để xem đơn hàng từ Odoo.',
                            muted: true,
                          ),
                        ],
                      ),
                      SizedBox(
                        width: 280,
                        child: AppInput(
                          hintText: 'Tìm theo tên, mã KH, SĐT, email...',
                          fontSize: 12.5,
                          onChanged: (value) =>
                              setState(() => _query = value.trim().toLowerCase()),
                          prefixIcon: Icon(
                            RemixIcons.search_line,
                            size: 16,
                            color: contentTheme.cardTextMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: MySpacing.all(20),
                child: _buildPartnersBody(items),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPartnersBody(List<OdooPartner> items) {
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            children: [
              CircularProgressIndicator(color: contentTheme.primary),
              MySpacing.height(12),
              MyText.bodySmall('Đang kết nối Odoo ERP (res.partner)...',
                  muted: true),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return MyContainer.bordered(
        paddingAll: 20,
        borderRadiusAll: 8,
        borderColor: contentTheme.danger.withValues(alpha: 0.4),
        color: contentTheme.danger.withValues(alpha: 0.06),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(RemixIcons.error_warning_line, color: contentTheme.danger),
                MySpacing.width(8),
                Expanded(
                  child: MyText.titleSmall(
                    'Không tải được danh sách từ Odoo',
                    color: contentTheme.danger,
                    fontWeight: 700,
                  ),
                ),
              ],
            ),
            MySpacing.height(6),
            MyText.bodySmall(_error!),
            MySpacing.height(12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _loadPartners,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: contentTheme.primary,
                    foregroundColor: contentTheme.onPrimary,
                    elevation: 0,
                  ),
                  icon: const Icon(RemixIcons.refresh_line, size: 16),
                  label: const Text('Thử lại'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Get.toNamed('/settings'),
                  icon: const Icon(RemixIcons.settings_3_line, size: 16),
                  label: const Text('Kiểm tra cấu hình Odoo'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (items.isEmpty) {
      return MyContainer.bordered(
        width: double.infinity,
        paddingAll: 32,
        borderRadiusAll: 8,
        child: Center(
          child: MyText.bodyMedium(
            'Không tìm thấy khách hàng nào phù hợp.',
            muted: true,
          ),
        ),
      );
    }

    return MyContainer.bordered(
      width: double.infinity,
      paddingAll: 0,
      borderRadiusAll: 8,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              showCheckboxColumn: false,
              columnSpacing: 24,
              horizontalMargin: 20,
              columns: [
                DataColumn(
                  label: MyText.titleSmall('Khách hàng', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Mã KH', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Số điện thoại', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Email', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Loại', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Thao tác', fontWeight: 600),
                ),
              ],
              rows: items.map((partner) {
                return DataRow(
                  onSelectChanged: (_) => _openPartnerDetail(partner),
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor:
                                contentTheme.primary.withValues(alpha: 0.14),
                            child: MyText.labelSmall(
                              partner.initials,
                              color: contentTheme.primary,
                              fontWeight: 700,
                            ),
                          ),
                          MySpacing.width(12),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: MyText.bodySmall(
                              partner.name,
                              fontWeight: 600,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(MyText.bodySmall(partner.code)),
                    DataCell(
                      MyText.bodySmall(
                        partner.phone.isNotEmpty ? partner.phone : '—',
                      ),
                    ),
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 200),
                        child: MyText.bodySmall(
                          partner.email.isNotEmpty ? partner.email : '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(
                      MyContainer(
                        padding: MySpacing.xy(10, 4),
                        borderRadiusAll: 100,
                        color: (partner.isCompany
                                ? contentTheme.info
                                : contentTheme.primary)
                            .withValues(alpha: 0.14),
                        child: MyText.labelSmall(
                          partner.isCompany ? 'Công ty' : 'Cá nhân',
                          color: partner.isCompany
                              ? contentTheme.info
                              : contentTheme.primary,
                          fontWeight: 600,
                        ),
                      ),
                    ),
                    DataCell(
                      IconButton(
                        tooltip: 'Xem đơn hàng',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openPartnerDetail(partner),
                        icon: Icon(
                          RemixIcons.eye_line,
                          size: 18,
                          color: contentTheme.primary,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCustomerDetailView(OdooPartner partner) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _selectedPartner = null),
              style: OutlinedButton.styleFrom(
                foregroundColor: contentTheme.onBackground,
                side: BorderSide(color: contentTheme.cardBorder),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(RemixIcons.arrow_left_line, size: 17),
              label: const Text('Quay lại'),
            ),
            MySpacing.width(12),
            Expanded(
              child: MyText.titleMedium(
                partner.name,
                fontSize: 18,
                fontWeight: 600,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        MySpacing.height(flexSpacing),
        MyCard(
          shadow: MyShadow(elevation: 0.4),
          borderRadiusAll: 12,
          paddingAll: 20,
          child: MyFlex(
            contentPadding: false,
            children: [
              MyFlexItem(
                sizes: 'lg-6 md-12',
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor:
                          contentTheme.primary.withValues(alpha: 0.14),
                      child: MyText.titleMedium(
                        partner.initials,
                        color: contentTheme.primary,
                        fontWeight: 700,
                      ),
                    ),
                    MySpacing.width(16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              MyText.titleMedium(
                                partner.name,
                                fontWeight: 700,
                              ),
                              MyContainer(
                                padding: MySpacing.xy(10, 4),
                                borderRadiusAll: 100,
                                color: contentTheme.primary.withValues(
                                  alpha: 0.14,
                                ),
                                child: MyText.labelSmall(
                                  partner.isCompany ? 'Công ty' : 'Cá nhân',
                                  color: contentTheme.primary,
                                  fontWeight: 600,
                                ),
                              ),
                            ],
                          ),
                          MySpacing.height(6),
                          MyText.bodySmall(
                            'ID Odoo: ${partner.id}  •  ${partner.phone.isNotEmpty ? partner.phone : 'Chưa có SĐT'}',
                            muted: true,
                          ),
                          MySpacing.height(2),
                          MyText.bodySmall(
                            partner.email.isNotEmpty
                                ? partner.email
                                : 'Chưa có email',
                            muted: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              MyFlexItem(
                sizes: 'lg-6 md-12',
                child: Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    _buildInfoStat(
                      'Địa chỉ',
                      partner.address.isNotEmpty
                          ? partner.address
                          : 'Chưa cập nhật',
                    ),
                    _buildInfoStat('Mã KH', partner.code),
                    _buildInfoStat('Số đơn hàng', '${_orders.length} đơn'),
                  ],
                ),
              ),
            ],
          ),
        ),
        MySpacing.height(flexSpacing),
        MyCard(
          shadow: MyShadow(elevation: 0.4),
          borderRadiusAll: 12,
          paddingAll: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: MyText.titleMedium(
                  'Danh sách đơn hàng trên Odoo (${_orders.length})',
                  fontWeight: 600,
                ),
              ),
              Padding(
                padding: MySpacing.all(20),
                child: _buildOrdersBody(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersBody() {
    if (_isLoadingOrders) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: CircularProgressIndicator(color: contentTheme.primary),
        ),
      );
    }

    if (_ordersError != null) {
      return MyText.bodySmall(
        'Không tải được đơn hàng: $_ordersError',
        color: contentTheme.danger,
      );
    }

    if (_orders.isEmpty) {
      return MyContainer.bordered(
        width: double.infinity,
        paddingAll: 24,
        borderRadiusAll: 8,
        child: Center(
          child: MyText.bodySmall(
            'Khách hàng này chưa có đơn hàng nào trên Odoo (sale.order).',
            muted: true,
          ),
        ),
      );
    }

    final currency = NumberFormat('#,##0', 'en_US');

    return MyContainer.bordered(
      width: double.infinity,
      paddingAll: 0,
      borderRadiusAll: 8,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              columnSpacing: 24,
              horizontalMargin: 20,
              columns: [
                DataColumn(
                  label: MyText.titleSmall('Mã đơn', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Ngày tạo', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Tổng tiền', fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleSmall('Trạng thái', fontWeight: 600),
                ),
              ],
              rows: _orders.map((order) {
                final statusColor = _statusColor(order.state);
                return DataRow(
                  cells: [
                    DataCell(MyText.bodySmall(order.name, fontWeight: 600)),
                    DataCell(MyText.bodySmall(order.dateOrder)),
                    DataCell(
                      MyText.bodySmall(
                        '${currency.format(order.amountTotal.round())} ₫',
                        fontWeight: 600,
                      ),
                    ),
                    DataCell(
                      MyContainer(
                        padding: MySpacing.xy(10, 4),
                        borderRadiusAll: 100,
                        color: statusColor.withValues(alpha: 0.16),
                        child: MyText.labelSmall(
                          _statusLabel(order.state),
                          color: statusColor,
                          fontWeight: 600,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        MyText.labelSmall(label, muted: true),
        MySpacing.height(4),
        MyText.bodyMedium(value, fontWeight: 600),
      ],
    );
  }

  Color _statusColor(String state) {
    switch (state) {
      case 'sale':
      case 'done':
        return contentTheme.success;
      case 'sent':
      case 'booked':
        return contentTheme.info;
      case 'draft':
      case 'to_book':
        return contentTheme.warning;
      case 'cancel':
      case 'book_refused':
        return contentTheme.danger;
      default:
        return contentTheme.secondary;
    }
  }

  String _statusLabel(String state) {
    switch (state) {
      case 'draft':
        return 'Nháp (draft)';
      case 'sent':
        return 'Đã gửi (sent)';
      case 'to_book':
        return 'Chờ duyệt (to_book)';
      case 'booked':
        return 'Đã duyệt (booked)';
      case 'sale':
        return 'Đã chốt (sale)';
      case 'done':
        return 'Hoàn tất (done)';
      case 'cancel':
        return 'Đã hủy';
      default:
        return state.isNotEmpty ? state : 'Không rõ';
    }
  }
}
