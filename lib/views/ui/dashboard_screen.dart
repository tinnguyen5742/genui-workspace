import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:syncfusion_flutter_maps/maps.dart';
import 'package:flutter_core/controller/ui/dashboard_controller.dart';
import 'package:flutter_core/helper/theme/app_notifier.dart';
import 'package:flutter_core/helper/utils/my_shadow.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/widgets/my_card.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_flex.dart';
import 'package:flutter_core/helper/widgets/my_flex_item.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/helper/widgets/my_text_style.dart';
import 'package:flutter_core/helper/widgets/responsive.dart';
import 'package:flutter_core/views/layout/layout.dart';

import '../../models/chart_model.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with UIMixin {
  static const bool _showLocationMap = false;
  late DashboardController controller;

  @override
  void initState() {
    controller = Get.put(DashboardController());
    super.initState();
  }

  String _formatMoney(double value) {
    if (value >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(2)} tỷ ₫';
    }
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)} tr ₫';
    }
    final fmt = NumberFormat('#,##0', 'en_US');
    return '${fmt.format(value.round())} ₫';
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppNotifier>();
    return GetBuilder(
      init: controller,
      builder: (controller) {
        final confirmedRatio = controller.totalOrders == 0
            ? 0.0
            : (controller.confirmedOrdersCount / controller.totalOrders) * 100;

        return Layout(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  MyText.titleMedium(
                    "Tổng quan",
                    fontSize: 18,
                    fontWeight: 600,
                  ),
                  OutlinedButton.icon(
                    onPressed: controller.isLoadingOdoo
                        ? null
                        : controller.loadOdooDashboard,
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
                    label: Text(
                      controller.isLoadingOdoo ? 'Đang tải...' : 'Làm mới',
                    ),
                  ),
                ],
              ),
              if (controller.odooError != null) ...[
                MySpacing.height(12),
                MyContainer.bordered(
                  width: double.infinity,
                  paddingAll: 14,
                  borderRadiusAll: 10,
                  borderColor: contentTheme.danger.withValues(alpha: 0.4),
                  color: contentTheme.danger.withValues(alpha: 0.06),
                  child: Row(
                    children: [
                      Icon(
                        RemixIcons.error_warning_line,
                        color: contentTheme.danger,
                        size: 18,
                      ),
                      MySpacing.width(10),
                      Expanded(
                        child: MyText.bodySmall(
                          controller.odooError!,
                          color: contentTheme.danger,
                        ),
                      ),
                      TextButton(
                        onPressed: () => Get.toNamed('/settings'),
                        child: const Text('Cấu hình'),
                      ),
                    ],
                  ),
                ),
              ],
              MySpacing.height(flexSpacing),
              MyFlex(
                children: [
                  MyFlexItem(
                    sizes: 'lg-3 md-6',
                    child: stats(
                      controller.customerCount > 0 ? 100 : 0,
                      'Khách hàng (res.partner)',
                      NumberFormat(
                        '#,##0',
                        'en_US',
                      ).format(controller.customerCount),
                      'Odoo',
                      RemixIcons.arrow_right_up_line,
                      subtitleNote: 'từ hệ thống Odoo',
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-3 md-6',
                    child: stats(
                      controller.productCount > 0 ? 100 : 0,
                      'Sản phẩm (product.template)',
                      NumberFormat(
                        '#,##0',
                        'en_US',
                      ).format(controller.productCount),
                      'Odoo',
                      RemixIcons.arrow_right_up_line,
                      subtitleNote: 'đang kinh doanh',
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-3 md-6',
                    child: stats(
                      confirmedRatio,
                      'Đơn hàng (sale.order)',
                      NumberFormat(
                        '#,##0',
                        'en_US',
                      ).format(controller.totalOrders),
                      '${controller.confirmedOrdersCount} chốt',
                      RemixIcons.arrow_right_up_line,
                      subtitleNote: 'đã xác nhận sale',
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-3 md-6',
                    child: stats(
                      confirmedRatio,
                      'Tổng doanh thu đơn',
                      _formatMoney(controller.totalRevenue),
                      _formatMoney(controller.confirmedRevenue),
                      RemixIcons.arrow_right_up_line,
                      subtitleNote: 'đã chốt sale',
                    ),
                  ),
                  MyFlexItem(
                    sizes: _showLocationMap ? 'lg-8' : 'lg-12',
                    child: MyCard(
                      shadow: MyShadow(elevation: 0.4),
                      borderRadiusAll: 12,
                      child: overview(),
                    ),
                  ),
                  if (_showLocationMap)
                    MyFlexItem(sizes: 'lg-4', child: revenueByLocation()),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget stats(
    double percent,
    String title,
    String subTitle,
    String percentile,
    IconData icon, {
    String subtitleNote = 'so với kỳ trước',
  }) {
    final isDown = icon == RemixIcons.arrow_right_down_line;
    final trendColor = isDown ? contentTheme.danger : contentTheme.success;

    return MyCard(
      shadow: MyShadow(elevation: 0.3),
      borderRadiusAll: 12,
      paddingAll: 16,
      child: Row(
        children: [
          CircularPercentIndicator(
            radius: 30.0,
            lineWidth: 5.5,
            percent: (percent / 100).clamp(0.0, 1.0),
            center: MyText.labelMedium(
              '${percent.toStringAsFixed(0)}%',
              fontWeight: 600,
            ),
            progressColor: contentTheme.primary,
            backgroundColor: contentTheme.primary.withValues(alpha: 0.12),
            circularStrokeCap: CircularStrokeCap.round,
          ),
          MySpacing.width(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                MyText.bodySmall(
                  title,
                  muted: true,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                MySpacing.height(4),
                MyText.titleMedium(subTitle, fontWeight: 700, fontSize: 19),
                MySpacing.height(4),
                Row(
                  children: [
                    MyText.labelSmall(
                      percentile,
                      color: trendColor,
                      fontWeight: 600,
                    ),
                    MySpacing.width(4),
                    Icon(icon, size: 14, color: trendColor),
                    MySpacing.width(6),
                    Expanded(
                      child: MyText.labelSmall(
                        subtitleNote,
                        muted: true,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget overview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              MyText.titleMedium('Tổng quan doanh thu', fontWeight: 600),
              // Wrap(
              //   spacing: 8.0,
              //   runSpacing: 8.0,
              //   children: TimeRange.values.map((range) {
              //     final isSelected = controller.selectedRange == range;
              //     final badgeColor = isSelected
              //         ? contentTheme.primary
              //         : contentTheme.secondary;
              //     return MyContainer(
              //       onTap: () => controller.onSelectTime(range),
              //       padding: MySpacing.xy(12, 6),
              //       borderRadiusAll: 100,
              //       color: badgeColor.withValues(
              //         alpha: isSelected ? 0.2 : 0.12,
              //       ),
              //       child: MyText.labelMedium(
              //         controller.labelFor(range),
              //         fontWeight: 600,
              //         color: badgeColor,
              //       ),
              //     );
              //   }).toList(),
              // ),
            ],
          ),
        ),
        MySpacing.height(14),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: controller.randomizeChartData,
          child: SfCartesianChart(
            primaryXAxis: CategoryAxis(),
            tooltipBehavior: controller.chart,
            legend: const Legend(isVisible: true, position: LegendPosition.top),
            axes: <ChartAxis>[
              NumericAxis(
                numberFormat: NumberFormat.compact(),
                majorGridLines: const MajorGridLines(width: 0),
                opposedPosition: true,
                name: 'yAxis1',
                minimum: 0,
              ),
            ],
            series: [
              ColumnSeries<ChartSampleData, String>(
                animationDuration: 800,
                width: 0.48,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(5),
                  topRight: Radius.circular(5),
                ),
                color: contentTheme.primary,
                dataSource: controller.chartData,
                xValueMapper: (ChartSampleData data, _) => data.x,
                yValueMapper: (ChartSampleData data, _) => data.y,
                onPointTap: (_) => controller.randomizeChartData(),
                name: 'Doanh thu (tr ₫)',
              ),
              LineSeries<ChartSampleData, String>(
                animationDuration: 1000,
                color: contentTheme.info,
                dataSource: controller.chartData,
                xValueMapper: (ChartSampleData data, _) => data.x,
                yValueMapper: (ChartSampleData data, _) => data.yValue,
                yAxisName: 'yAxis1',
                markerSettings: const MarkerSettings(isVisible: true),
                onPointTap: (_) => controller.randomizeChartData(),
                name: 'Số đơn hàng',
              ),
            ],
          ),
        ),
        Divider(color: contentTheme.cardBorder),
        MySpacing.height(8),
        Row(
          children: [
            Expanded(
              child: _buildStatItem(
                context,
                label: 'Đơn đã chốt (sale)',
                color: contentTheme.success,
                amount: _formatMoney(controller.confirmedRevenue),
                percent: '${controller.confirmedOrdersCount} đơn',
                percentColor: contentTheme.success,
              ),
            ),
            Expanded(
              child: _buildStatItem(
                context,
                label: 'Báo giá / Chờ xử lý',
                color: contentTheme.info,
                amount: _formatMoney(controller.pendingRevenue),
                percent:
                    '${controller.totalOrders - controller.confirmedOrdersCount} đơn',
                percentColor: contentTheme.info,
              ),
            ),
            Expanded(
              child: _buildStatItem(
                context,
                label: 'Tổng giá trị đơn',
                color: contentTheme.primary,
                amount: _formatMoney(controller.totalRevenue),
                percent: '${controller.totalOrders} đơn',
                percentColor: contentTheme.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatItem(
    BuildContext context, {
    required String label,
    required Color color,
    required String amount,
    required String percent,
    required Color percentColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.circle, size: 9, color: color),
            MySpacing.width(6),
            Flexible(
              child: MyText.bodySmall(
                label,
                muted: true,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        MySpacing.height(6),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            MyText.bodyLarge(amount, fontWeight: 700),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_drop_up, color: percentColor, size: 18),
                MyText.bodySmall(percent, color: percentColor, fontWeight: 600),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget socialSource() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: MyText.titleMedium("Social Source", fontWeight: 600),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(6),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: controller.selectedMonth,
                  isDense: true,
                  isExpanded: false,
                  icon: Icon(Icons.keyboard_arrow_down),
                  style: MyTextStyle.labelMedium(),
                  items: controller.months.entries.map((entry) {
                    return DropdownMenuItem<String>(
                      value: entry.key,
                      child: Text(entry.value),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    setState(() {
                      controller.selectedMonth = newValue!;
                    });
                  },
                ),
              ),
            ),
          ],
        ),
        SizedBox(
          height: 310,
          child: SfCircularChart(
            tooltipBehavior: controller.tooltipBehavior,
            annotations: <CircularChartAnnotation>[
              CircularChartAnnotation(
                widget: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    MyText.bodyMedium(
                      controller.selectedXLabel,
                      fontWeight: 600,
                    ),
                    MyText.bodyMedium(
                      controller.selectedYLabel,
                      fontWeight: 600,
                    ),
                  ],
                ),
              ),
            ],
            series: <RadialBarSeries<ChartSampleData, String>>[
              RadialBarSeries<ChartSampleData, String>(
                dataSource: controller.socialSource,
                xValueMapper: (ChartSampleData data, _) => data.x,
                yValueMapper: (ChartSampleData data, _) => data.y,
                pointColorMapper: (ChartSampleData data, _) => data.pointColor,
                dataLabelMapper: (ChartSampleData data, _) => data.x,
                maximumValue: 15,
                radius: '100%',
                gap: '20%',
                cornerStyle: CornerStyle.endCurve,
                dataLabelSettings: const DataLabelSettings(
                  isVisible: true,
                  textStyle: TextStyle(fontSize: 10),
                ),
                onPointTap: (ChartPointDetails details) {
                  final tappedData =
                      controller.socialSource[details.pointIndex!];
                  setState(() {
                    controller.selectedXLabel = tappedData.x;
                    controller.selectedYLabel = tappedData.text.toString();
                  });
                },
              ),
            ],
          ),
        ),
        MyFlex(
          children: [
            MyFlexItem(
              sizes: 'lg-4 md-4 sm-4',
              child: _buildSocialSource(
                icon: RemixIcons.facebook_fill,
                title: 'Facebook',
                sales: '125 sales',
                bgColor: Colors.blue,
              ),
            ),
            MyFlexItem(
              sizes: 'lg-4 md-4 sm-4',
              child: _buildSocialSource(
                icon: RemixIcons.twitter_fill,
                title: 'Twitter',
                sales: '112 sales',
                bgColor: Colors.lightBlueAccent,
              ),
            ),
            MyFlexItem(
              sizes: 'lg-4 md-4 sm-4',
              child: _buildSocialSource(
                icon: RemixIcons.instagram_fill,
                title: 'Instagram',
                sales: '104 sales',
                bgColor: Colors.redAccent,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSocialSource({
    required IconData icon,
    required String title,
    required String sales,
    required Color bgColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MyContainer.rounded(
          color: bgColor,
          paddingAll: 12,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        MySpacing.height(4),
        MyText.bodyMedium(title),
        MySpacing.height(4),
        MyText.bodyMedium(sales, muted: true),
      ],
    );
  }

  Widget orderStats() {
    return MyCard(
      shadow: MyShadow(elevation: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.titleMedium("Order Stats", fontWeight: 600),
          MySpacing.height(16),
          _buildProgressItem(
            icon: RemixIcons.checkbox_circle_line,
            label: "Completed",
            percent: 0.70,
            progressColor: Colors.green,
          ),
          const SizedBox(height: 16),
          _buildProgressItem(
            icon: RemixIcons.calendar_2_line,
            label: "Pending",
            percent: 0.45,
            progressColor: Colors.orange,
          ),
          const SizedBox(height: 16),
          _buildProgressItem(
            icon: RemixIcons.close_circle_line,
            label: "Cancel",
            percent: 0.19,
            progressColor: Colors.red,
          ),
          const Divider(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatSummary("Completed", "70"),
              _buildStatSummary("Pending", "45"),
              _buildStatSummary("Cancel", "19"),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatSummary(String label, String value) {
    return Column(
      children: [
        MyText.bodyMedium(label),
        MySpacing.height(4),
        MyText.bodyLarge(value, fontWeight: 600),
      ],
    );
  }

  Widget _buildProgressItem({
    required IconData icon,
    required String label,
    required double percent,
    required Color progressColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyContainer.rounded(
          paddingAll: 12,
          color: contentTheme.secondary.withValues(alpha: 0.1),
          child: Icon(icon, color: contentTheme.primary, size: 20),
        ),
        MySpacing.width(12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MyText.bodyMedium(label, muted: true),
              MySpacing.height(6),
              LinearProgressIndicator(
                value: percent,
                backgroundColor: contentTheme.secondary.withValues(alpha: 0.2),
                color: progressColor,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget notifications() {
    return MyCard(
      shadow: MyShadow(elevation: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.titleMedium("notifications", fontWeight: 600),
          MySpacing.height(12),
          SizedBox(
            height: 238,
            child: ListView(
              children: [
                buildNotificationItem(
                  title: 'Scott Elliott',
                  message: 'If several languages coalesce',
                  time: '20 min ago',
                  avatarImage: 'assets/users/avatar-2.jpg',
                ),
                buildNotificationItem(
                  title: 'Team A',
                  message: 'Team A Meeting 9:15 AM',
                  time: '9:00 am',
                  icon: Icons.group_outlined,
                  iconColor: Colors.blue,
                ),
                buildNotificationItem(
                  title: 'Frank Martin',
                  message: 'Neque porro quisquam est',
                  time: '8:54 am',
                  avatarImage: 'assets/users/avatar-3.jpg',
                ),
                buildNotificationItem(
                  title: 'Updates',
                  message: 'It will be as simple as fact',
                  time: '27-03-2020',
                  icon: Icons.email_outlined,
                  iconColor: Colors.blue,
                ),
                buildNotificationItem(
                  title: 'Terry Garrick',
                  message: 'At vero eos et accusamus et',
                  time: '27-03-2020',
                  avatarImage: 'assets/users/avatar-4.jpg',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildNotificationItem({
    required String title,
    required String message,
    required String time,
    String? avatarImage,
    IconData? icon,
    Color? iconColor,
  }) {
    return InkWell(
      onTap: () {},
      child: Padding(
        padding: MySpacing.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: MySpacing.only(right: 12),
              child: avatarImage != null
                  ? CircleAvatar(
                      radius: 18,
                      backgroundImage: AssetImage(avatarImage),
                    )
                  : CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.blue.shade50,
                      child: Icon(
                        icon ?? Icons.notifications,
                        color: iconColor ?? contentTheme.primary,
                        size: 20,
                      ),
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MyText.bodyMedium(title, fontWeight: 600),
                  MyText.bodySmall(
                    message,
                    muted: true,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Padding(
              padding: MySpacing.only(left: 8),
              child: MyText.labelMedium(time, muted: true),
            ),
          ],
        ),
      ),
    );
  }

  Widget revenueByLocation() {
    return MyCard(
      shadow: MyShadow(elevation: 0.4),
      borderRadiusAll: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.titleMedium("Doanh thu theo khu vực", fontWeight: 600),
          MySpacing.height(12),
          SizedBox(
            height: 240,
            child: SfMaps(
              layers: <MapLayer>[
                MapShapeLayer(
                  loadingBuilder: (BuildContext context) {
                    return const SizedBox(
                      height: 25,
                      width: 25,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    );
                  },
                  source: controller.selectionMapSource,
                  zoomPanBehavior: MapZoomPanBehavior(
                    enablePanning: true,
                    enablePinching: true,
                    zoomLevel: 2,
                  ),
                  showDataLabels: true,
                  dataLabelSettings: const MapDataLabelSettings(
                    overflowMode: MapLabelOverflow.hide,
                    textStyle: TextStyle(color: Colors.black, fontSize: 9),
                  ),
                  selectedIndex: controller.selectedIndex,
                  strokeColor: Colors.white30,
                  tooltipSettings: MapTooltipSettings(
                    color: contentTheme.dark,
                    strokeColor: contentTheme.cardBorder,
                    strokeWidth: 1,
                  ),
                  shapeTooltipBuilder: (BuildContext context, int index) {
                    final item = controller.vietnamRevenueData[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyText.labelMedium(
                            item.provinceName,
                            color: contentTheme.onDark,
                            fontWeight: 600,
                          ),
                          MySpacing.height(2),
                          MyText.labelSmall(
                            'Doanh thu: ${item.revenueValue.toStringAsFixed(1)} tỷ ₫',
                            color: contentTheme.onDark.withValues(alpha: 0.85),
                          ),
                        ],
                      ),
                    );
                  },
                  selectionSettings: MapSelectionSettings(
                    color: contentTheme.primary,
                    strokeWidth: 2,
                  ),
                  onSelectionChanged: (int index) {
                    setState(() {
                      controller.selectedIndex =
                          (index == controller.selectedIndex) ? -1 : index;
                    });
                  },
                ),
              ],
            ),
          ),
          Divider(color: contentTheme.cardBorder),
          MySpacing.height(8),
          _buildLocationRow('TP. Hồ Chí Minh', '55.0 tỷ ₫', 0.85),
          MySpacing.height(8),
          _buildLocationRow('Bình Dương', '48.8 tỷ ₫', 0.72),
          MySpacing.height(8),
          _buildLocationRow('Hà Nội', '45.5 tỷ ₫', 0.65),
        ],
      ),
    );
  }

  Widget _buildLocationRow(String name, String value, double ratio) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            MyText.bodySmall(name, fontWeight: 500),
            MyText.bodySmall(value, fontWeight: 600),
          ],
        ),
        MySpacing.height(4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            backgroundColor: contentTheme.primary.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(contentTheme.primary),
          ),
        ),
      ],
    );
  }

  Widget latestTransaction() {
    return MyCard(
      shadow: MyShadow(elevation: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.titleMedium("Latest Transaction", fontWeight: 600),
          MySpacing.height(12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 120,
              dataRowMaxHeight: 60,

              columns: [
                DataColumn(
                  label: Theme(
                    data: ThemeData(visualDensity: VisualDensity.compact),
                    child: Checkbox(value: false, onChanged: null),
                  ),
                ),
                DataColumn(
                  label: MyText.titleMedium("ID & Name", fontWeight: 600),
                ),
                DataColumn(label: MyText.titleMedium("Date", fontWeight: 600)),
                DataColumn(label: MyText.titleMedium("Price", fontWeight: 600)),
                DataColumn(
                  label: MyText.titleMedium("Quantity", fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleMedium("Amount", fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleMedium("Status", fontWeight: 600),
                ),
                DataColumn(
                  label: MyText.titleMedium("Action", fontWeight: 600),
                ),
              ],
              rows: [
                buildTransactionRow(
                  checked: false,
                  avatar: "assets/users/avatar-2.jpg",
                  id: "#AP1234",
                  name: "David Wiley",
                  date: "02 Nov, 2019",
                  price: "\$1,234",
                  quantity: "1",
                  amount: "\$1,234",
                  status: "Confirm",
                  statusColor: Colors.green,
                ),
                buildTransactionRow(
                  checked: false,
                  avatarText: "W",
                  id: "#AP1235",
                  name: "Walter Jones",
                  date: "04 Nov, 2019",
                  price: "\$822",
                  quantity: "2",
                  amount: "\$1,644",
                  status: "Confirm",
                  statusColor: Colors.green,
                ),
                buildTransactionRow(
                  checked: false,
                  avatar: "assets/users/avatar-3.jpg",
                  id: "#AP1236",
                  name: "Eric Ryder",
                  date: "05 Nov, 2019",
                  price: "\$1,153",
                  quantity: "1",
                  amount: "\$1,153",
                  status: "Cancel",
                  statusColor: Colors.red,
                ),
                buildTransactionRow(
                  checked: false,
                  avatar: "assets/users/avatar-6.jpg",
                  id: "#AP1237",
                  name: "Kenneth Jackson",
                  date: "06 Nov, 2019",
                  price: "\$1,365",
                  quantity: "1",
                  amount: "\$1,365",
                  status: "Confirm",
                  statusColor: Colors.green,
                ),
                buildTransactionRow(
                  checked: false,
                  avatarText: "R",
                  id: "#AP1238",
                  name: "Ronnie Spiller",
                  date: "08 Nov, 2019",
                  price: "\$740",
                  quantity: "2",
                  amount: "\$1,480",
                  status: "Pending",
                  statusColor: Colors.orange,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  DataRow buildTransactionRow({
    required bool checked,
    String? avatar,
    String? avatarText,
    required String id,
    required String name,
    required String date,
    required String price,
    required String quantity,
    required String amount,
    required String status,
    required Color statusColor,
  }) {
    return DataRow(
      cells: [
        DataCell(
          Theme(
            data: ThemeData(visualDensity: VisualDensity.compact),
            child: Checkbox(value: checked, onChanged: (_) {}),
          ),
        ),
        DataCell(
          Row(
            children: [
              avatar != null
                  ? CircleAvatar(
                      radius: 16,
                      backgroundImage: AssetImage(avatar),
                    )
                  : CircleAvatar(
                      radius: 16,
                      backgroundColor: contentTheme.primary.withValues(
                        alpha: 0.2,
                      ),
                      child: MyText.bodyMedium(
                        avatarText ?? "?",
                        color: contentTheme.primary,
                        fontWeight: 600,
                      ),
                    ),
              MySpacing.width(12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  MyText.bodyMedium(id, fontSize: 12),
                  MyText.bodyMedium(name, fontSize: 15, fontWeight: 600),
                ],
              ),
            ],
          ),
        ),

        DataCell(MyText.bodyMedium(date)),
        DataCell(MyText.bodyMedium(price)),
        DataCell(MyText.bodyMedium(quantity)),
        DataCell(MyText.bodyMedium(amount)),
        DataCell(
          Row(
            children: [
              Icon(Icons.circle, size: 12, color: statusColor),
              MySpacing.width(4),
              MyText.bodyMedium(status),
            ],
          ),
        ),
        DataCell(
          Row(
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(50, 30),
                  side: BorderSide(color: contentTheme.success),
                ),
                onPressed: () {},
                child: MyText.bodyMedium("Edit"),
              ),
              MySpacing.width(6),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(60, 30),
                  overlayColor: contentTheme.danger,
                  side: BorderSide(color: contentTheme.danger),
                ),
                onPressed: () {},
                child: MyText.labelMedium("Cancel"),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
