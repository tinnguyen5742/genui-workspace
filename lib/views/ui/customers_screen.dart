import 'package:flutter/material.dart';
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
import 'package:flutter_core/images.dart';
import 'package:flutter_core/views/layout/layout.dart';
import 'package:flutter_core/widgets/app_input.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> with UIMixin {
  String _query = '';
  _Customer? _selectedCustomer;

  late final List<_Customer> _customers = [
    _Customer(
      id: 'KH-1001',
      name: 'Nguyễn Minh Triết',
      avatar: Images.users[0],
      phone: '0903 456 789',
      email: 'triet.nguyen@minhtrietfarm.vn',
      address: '128 Nguyễn Văn Cừ, Ninh Kiều, Cần Thơ',
      tier: 'VIP Kim Cương',
      totalSpent: '148,500,000 ₫',
      orders: const [
        _CustomerOrder(
          orderId: 'DH-24091',
          product: 'Cá giống Tra thương phẩm (5,000 con)',
          date: '15/12/2026',
          amount: '45,000,000 ₫',
          status: _OrderStatus.completed,
        ),
        _CustomerOrder(
          orderId: 'DH-24078',
          product: 'Thức ăn thủy sản cao đạm (40 bao)',
          date: '08/12/2026',
          amount: '62,400,000 ₫',
          status: _OrderStatus.shipping,
        ),
        _CustomerOrder(
          orderId: 'DH-24052',
          product: 'Men vi sinh xử lý nước ao nuôi',
          date: '29/11/2026',
          amount: '41,100,000 ₫',
          status: _OrderStatus.completed,
        ),
      ],
    ),
    _Customer(
      id: 'KH-1002',
      name: 'Trần Thảo Vy',
      avatar: Images.users[2],
      phone: '0918 234 512',
      email: 'vy.tran@mekongfoods.vn',
      address: '45 Lê Lợi, Quận 1, TP. Hồ Chí Minh',
      tier: 'Khách hàng Vàng',
      totalSpent: '96,200,000 ₫',
      orders: const [
        _CustomerOrder(
          orderId: 'DH-24095',
          product: 'Cá điêu hồng giống loại 1 (3,000 con)',
          date: '16/12/2026',
          amount: '38,200,000 ₫',
          status: _OrderStatus.pending,
        ),
        _CustomerOrder(
          orderId: 'DH-24064',
          product: 'Gói tư vấn vận hành trại giống AI',
          date: '02/12/2026',
          amount: '58,000,000 ₫',
          status: _OrderStatus.completed,
        ),
      ],
    ),
    _Customer(
      id: 'KH-1003',
      name: 'Lê Hoàng Nam',
      avatar: Images.users[3],
      phone: '0987 612 340',
      email: 'nam.le@dongthapaqua.vn',
      address: '210 Hùng Vương, Cao Lãnh, Đồng Tháp',
      tier: 'Khách hàng Bạc',
      totalSpent: '54,800,000 ₫',
      orders: const [
        _CustomerOrder(
          orderId: 'DH-24088',
          product: 'Hệ thống cảm biến đo pH & Oxy hòa tan',
          date: '12/12/2026',
          amount: '34,800,000 ₫',
          status: _OrderStatus.shipping,
        ),
        _CustomerOrder(
          orderId: 'DH-24041',
          product: 'Cá lóc giống (2,000 con)',
          date: '21/11/2026',
          amount: '20,000,000 ₫',
          status: _OrderStatus.completed,
        ),
      ],
    ),
    _Customer(
      id: 'KH-1004',
      name: 'Phạm Ngọc Hân',
      avatar: Images.users[4],
      phone: '0932 198 765',
      email: 'han.pham@angiangseafood.vn',
      address: '19 Trần Hưng Đạo, Long Xuyên, An Giang',
      tier: 'Khách hàng Vàng',
      totalSpent: '112,000,000 ₫',
      orders: const [
        _CustomerOrder(
          orderId: 'DH-24090',
          product: 'Cá rô phi đơn tính (6,000 con)',
          date: '14/12/2026',
          amount: '52,000,000 ₫',
          status: _OrderStatus.completed,
        ),
        _CustomerOrder(
          orderId: 'DH-24070',
          product: 'Khoáng tạt tăng sức đề kháng (25 thùng)',
          date: '05/12/2026',
          amount: '35,000,000 ₫',
          status: _OrderStatus.completed,
        ),
        _CustomerOrder(
          orderId: 'DH-24033',
          product: 'Bộ test nhanh chất lượng nước',
          date: '18/11/2026',
          amount: '25,000,000 ₫',
          status: _OrderStatus.cancelled,
        ),
      ],
    ),
    _Customer(
      id: 'KH-1005',
      name: 'Võ Quốc Bảo',
      avatar: Images.users[7],
      phone: '0971 555 820',
      email: 'bao.vo@vinhlongfish.vn',
      address: '72 Phạm Thái Bường, TP. Vĩnh Long',
      tier: 'Khách hàng Mới',
      totalSpent: '29,500,000 ₫',
      orders: const [
        _CustomerOrder(
          orderId: 'DH-24081',
          product: 'Cá thác lác cườm giống (1,500 con)',
          date: '10/12/2026',
          amount: '29,500,000 ₫',
          status: _OrderStatus.completed,
        ),
      ],
    ),
  ];

  List<_Customer> get _filteredCustomers {
    if (_query.isEmpty) return _customers;
    return _customers.where((c) {
      return c.name.toLowerCase().contains(_query) ||
          c.id.toLowerCase().contains(_query) ||
          c.phone.toLowerCase().contains(_query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppNotifier>();

    return Layout(
      child: _selectedCustomer == null
          ? _buildCustomersView()
          : _buildCustomerDetailView(_selectedCustomer!),
    );
  }

  Widget _buildCustomersView() {
    final items = _filteredCustomers;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyText.titleMedium('Khách hàng', fontSize: 18, fontWeight: 600),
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
                            'Danh sách khách hàng',
                            fontWeight: 600,
                          ),
                          MySpacing.height(2),
                          MyText.bodySmall(
                            'Chọn một khách hàng để xem thông tin chi tiết và lịch sử đơn hàng.',
                            muted: true,
                          ),
                        ],
                      ),
                      SizedBox(
                        width: 280,
                        child: AppInput(
                          hintText: 'Tìm theo tên, mã KH, SĐT...',
                          fontSize: 12.5,
                          onChanged: (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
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
                child: MyContainer.bordered(
                  width: double.infinity,
                  paddingAll: 0,
                  borderRadiusAll: 8,
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: DataTable(
                          showCheckboxColumn: false,
                          columnSpacing: 24,
                          horizontalMargin: 20,
                          columns: [
                            DataColumn(
                              label: MyText.titleSmall(
                                'Khách hàng',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Mã KH',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Số điện thoại',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Tổng chi tiêu',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Đơn hàng',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Thao tác',
                                fontWeight: 600,
                              ),
                            ),
                          ],
                          rows: items.map((customer) {
                            return DataRow(
                              onSelectChanged: (_) =>
                                  setState(() => _selectedCustomer = customer),
                              cells: [
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        backgroundImage: AssetImage(
                                          customer.avatar,
                                        ),
                                        radius: 16,
                                      ),
                                      MySpacing.width(12),
                                      MyText.bodySmall(
                                        customer.name,
                                        fontWeight: 600,
                                      ),
                                    ],
                                  ),
                                ),
                                DataCell(MyText.bodySmall(customer.id)),
                                DataCell(MyText.bodySmall(customer.phone)),
                                DataCell(
                                  MyText.bodySmall(
                                    customer.totalSpent,
                                    fontWeight: 600,
                                  ),
                                ),
                                DataCell(
                                  MyContainer(
                                    padding: MySpacing.xy(10, 4),
                                    borderRadiusAll: 100,
                                    color: contentTheme.primary.withValues(
                                      alpha: 0.14,
                                    ),
                                    child: MyText.labelSmall(
                                      '${customer.orders.length} đơn',
                                      color: contentTheme.primary,
                                      fontWeight: 600,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Xem đơn hàng',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => setState(
                                          () => _selectedCustomer = customer,
                                        ),
                                        icon: Icon(
                                          RemixIcons.eye_line,
                                          size: 18,
                                          color: contentTheme.primary,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Xóa khách hàng',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => setState(
                                          () => _customers.remove(customer),
                                        ),
                                        icon: Icon(
                                          RemixIcons.delete_bin_line,
                                          size: 18,
                                          color: contentTheme.cardTextMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCustomerDetailView(_Customer customer) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _selectedCustomer = null),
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
            MyText.titleMedium(customer.name, fontSize: 18, fontWeight: 600),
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
                      backgroundImage: AssetImage(customer.avatar),
                      radius: 30,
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
                                customer.name,
                                fontWeight: 700,
                              ),
                              MyContainer(
                                padding: MySpacing.xy(10, 4),
                                borderRadiusAll: 100,
                                color: contentTheme.primary.withValues(
                                  alpha: 0.14,
                                ),
                                child: MyText.labelSmall(
                                  customer.tier,
                                  color: contentTheme.primary,
                                  fontWeight: 600,
                                ),
                              ),
                            ],
                          ),
                          MySpacing.height(6),
                          MyText.bodySmall(
                            'Mã KH: ${customer.id}  •  ${customer.phone}',
                            muted: true,
                          ),
                          MySpacing.height(2),
                          MyText.bodySmall(customer.email, muted: true),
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
                    _buildInfoStat('Địa chỉ', customer.address),
                    _buildInfoStat(
                      'Tổng đơn hàng',
                      '${customer.orders.length} đơn',
                    ),
                    _buildInfoStat('Tổng chi tiêu', customer.totalSpent),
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
                  'Danh sách đơn hàng (${customer.orders.length})',
                  fontWeight: 600,
                ),
              ),
              Padding(
                padding: MySpacing.all(20),
                child: MyContainer.bordered(
                  width: double.infinity,
                  paddingAll: 0,
                  borderRadiusAll: 8,
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: DataTable(
                          columnSpacing: 24,
                          horizontalMargin: 20,
                          columns: [
                            DataColumn(
                              label: MyText.titleSmall(
                                'Mã đơn',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Sản phẩm / Dịch vụ',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Ngày đặt',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Tổng tiền',
                                fontWeight: 600,
                              ),
                            ),
                            DataColumn(
                              label: MyText.titleSmall(
                                'Trạng thái',
                                fontWeight: 600,
                              ),
                            ),
                          ],
                          rows: customer.orders.map((order) {
                            final statusColor = _statusColor(order.status);
                            return DataRow(
                              cells: [
                                DataCell(
                                  MyText.bodySmall(
                                    order.orderId,
                                    fontWeight: 600,
                                  ),
                                ),
                                DataCell(
                                  MyText.bodySmall(
                                    order.product,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DataCell(MyText.bodySmall(order.date)),
                                DataCell(
                                  MyText.bodySmall(
                                    order.amount,
                                    fontWeight: 600,
                                  ),
                                ),
                                DataCell(
                                  MyContainer(
                                    padding: MySpacing.xy(10, 4),
                                    borderRadiusAll: 100,
                                    color: statusColor.withValues(alpha: 0.16),
                                    child: MyText.labelSmall(
                                      _statusLabel(order.status),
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
                ),
              ),
            ],
          ),
        ),
      ],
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

  Color _statusColor(_OrderStatus status) {
    switch (status) {
      case _OrderStatus.completed:
        return contentTheme.success;
      case _OrderStatus.shipping:
        return contentTheme.info;
      case _OrderStatus.pending:
        return contentTheme.warning;
      case _OrderStatus.cancelled:
        return contentTheme.danger;
    }
  }

  String _statusLabel(_OrderStatus status) {
    switch (status) {
      case _OrderStatus.completed:
        return 'Hoàn thành';
      case _OrderStatus.shipping:
        return 'Đang giao';
      case _OrderStatus.pending:
        return 'Chờ xử lý';
      case _OrderStatus.cancelled:
        return 'Đã hủy';
    }
  }
}

enum _OrderStatus { completed, shipping, pending, cancelled }

class _Customer {
  final String id;
  final String name;
  final String avatar;
  final String phone;
  final String email;
  final String address;
  final String tier;
  final String totalSpent;
  final List<_CustomerOrder> orders;

  const _Customer({
    required this.id,
    required this.name,
    required this.avatar,
    required this.phone,
    required this.email,
    required this.address,
    required this.tier,
    required this.totalSpent,
    required this.orders,
  });
}

class _CustomerOrder {
  final String orderId;
  final String product;
  final String date;
  final String amount;
  final _OrderStatus status;

  const _CustomerOrder({
    required this.orderId,
    required this.product,
    required this.date,
    required this.amount,
    required this.status,
  });
}
