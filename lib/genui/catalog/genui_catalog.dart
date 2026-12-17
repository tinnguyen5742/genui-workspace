import 'package:flutter/material.dart';
import 'package:flutter_core/genui/models/genui_models.dart';
import 'package:flutter_core/helper/theme/admin_theme.dart';
import 'package:flutter_core/helper/widgets/my_button.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:get/get.dart';
import 'package:remixicon/remixicon.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

typedef GenUiActionCallback = void Function(GenUiUserAction action);
typedef GenUiPromptCallback = void Function(String prompt);

/// Surface render toàn bộ danh sách component động từ AI payload.
class GenUiSurface extends StatelessWidget {
  final GenUiSurfacePayload payload;
  final GenUiActionCallback onAction;
  final GenUiPromptCallback onPrompt;

  const GenUiSurface({
    super.key,
    required this.payload,
    required this.onAction,
    required this.onPrompt,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < payload.components.length; i++) ...[
          if (i > 0) MySpacing.height(10),
          GenUiCatalog.buildComponent(
            context: context,
            node: payload.components[i],
            onAction: onAction,
            onPrompt: onPrompt,
          ),
        ],
      ],
    );
  }
}

/// Catalog các Widget được phép AI lắp ghép và hiển thị trong ứng dụng.
class GenUiCatalog {
  static Widget buildComponent({
    required BuildContext context,
    required GenUiComponentNode node,
    required GenUiActionCallback onAction,
    required GenUiPromptCallback onPrompt,
  }) {
    switch (node.type) {
      case 'kpi_grid':
        return _KpiGridWidget(props: node.props);
      case 'bar_chart':
        return _BarChartWidget(props: node.props);
      case 'data_table':
        return _DataTableWidget(props: node.props);
      case 'action_form':
        return _ActionFormWidget(props: node.props, onAction: onAction);
      case 'quick_actions':
        return _QuickActionsWidget(props: node.props, onPrompt: onPrompt);
      case 'info_banner':
      default:
        return _InfoBannerWidget(props: node.props);
    }
  }
}

class _KpiGridWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  const _KpiGridWidget({required this.props});

  @override
  Widget build(BuildContext context) {
    final contentTheme = AdminTheme.theme.contentTheme;
    final items = (props['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.map((item) {
            final isPositive = item['positive'] != false;
            final deltaColor =
                isPositive ? contentTheme.success : contentTheme.danger;
            return MyContainer.bordered(
              width: itemWidth > 110 ? itemWidth : constraints.maxWidth,
              paddingAll: 10,
              borderRadiusAll: 8,
              color: contentTheme.cardBackground,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MyText.bodySmall(
                    item['label']?.toString() ?? '',
                    muted: true,
                    fontSize: 11,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  MySpacing.height(4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: MyText.titleMedium(
                          item['value']?.toString() ?? '-',
                          fontWeight: 700,
                        ),
                      ),
                      if (item['delta'] != null)
                        MyContainer(
                          padding: MySpacing.xy(6, 2),
                          borderRadiusAll: 4,
                          color: deltaColor.withAlpha(30),
                          child: MyText.labelSmall(
                            item['delta'].toString(),
                            color: deltaColor,
                            fontWeight: 600,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _BarChartWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  const _BarChartWidget({required this.props});

  @override
  Widget build(BuildContext context) {
    final contentTheme = AdminTheme.theme.contentTheme;
    final title = props['title']?.toString() ?? 'Biểu đồ';
    final points = (props['points'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return MyContainer.bordered(
      paddingAll: 10,
      borderRadiusAll: 8,
      color: contentTheme.cardBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.bodySmall(title, fontWeight: 700),
          MySpacing.height(8),
          SizedBox(
            height: 170,
            child: SfCartesianChart(
              margin: EdgeInsets.zero,
              plotAreaBorderWidth: 0,
              primaryXAxis: const CategoryAxis(
                majorGridLines: MajorGridLines(width: 0),
              ),
              primaryYAxis: const NumericAxis(
                axisLine: AxisLine(width: 0),
                majorTickLines: MajorTickLines(size: 0),
              ),
              tooltipBehavior: TooltipBehavior(enable: true),
              series: <CartesianSeries<Map<String, dynamic>, String>>[
                ColumnSeries<Map<String, dynamic>, String>(
                  dataSource: points,
                  xValueMapper: (d, _) => d['x']?.toString() ?? '',
                  yValueMapper: (d, _) => (d['y'] as num?)?.toDouble() ?? 0,
                  color: contentTheme.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DataTableWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  const _DataTableWidget({required this.props});

  @override
  Widget build(BuildContext context) {
    final contentTheme = AdminTheme.theme.contentTheme;
    final title = props['title']?.toString() ?? 'Dữ liệu';
    final columns = (props['columns'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final rows = (props['rows'] as List? ?? const [])
        .whereType<List>()
        .map((r) => r.map((c) => c.toString()).toList())
        .toList();

    return MyContainer.bordered(
      paddingAll: 10,
      borderRadiusAll: 8,
      color: contentTheme.cardBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.bodySmall(title, fontWeight: 700),
          MySpacing.height(8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 34,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 40,
              columnSpacing: 16,
              horizontalMargin: 8,
              columns: columns
                  .map(
                    (c) => DataColumn(
                      label: MyText.labelSmall(c, fontWeight: 700),
                    ),
                  )
                  .toList(),
              rows: rows
                  .map(
                    (r) => DataRow(
                      cells: List.generate(
                        columns.length,
                        (i) => DataCell(
                          MyText.bodySmall(
                            i < r.length ? r[i] : '',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionFormWidget extends StatefulWidget {
  final Map<String, dynamic> props;
  final GenUiActionCallback onAction;

  const _ActionFormWidget({
    required this.props,
    required this.onAction,
  });

  @override
  State<_ActionFormWidget> createState() => _ActionFormWidgetState();
}

class _ActionFormWidgetState extends State<_ActionFormWidget> {
  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, String> _selectValues = {};
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    final fields = (widget.props['fields'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e));

    for (final f in fields) {
      final key = f['key']?.toString() ?? '';
      final type = f['type']?.toString() ?? 'text';
      if (key.isEmpty) continue;
      if (type == 'select') {
        final options = (f['options'] as List? ?? const [])
            .map((e) => e.toString())
            .toList();
        _selectValues[key] = f['defaultValue']?.toString() ??
            (options.isNotEmpty ? options.first : '');
      } else {
        _textControllers[key] = TextEditingController(
          text: f['defaultValue']?.toString() ?? '',
        );
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _handleSubmit() {
    final payload = <String, dynamic>{};
    _textControllers.forEach((k, c) => payload[k] = c.text);
    _selectValues.forEach((k, v) => payload[k] = v);

    setState(() => _submitted = true);
    widget.onAction(
      GenUiUserAction(
        actionId: widget.props['actionId']?.toString() ?? 'submit_form',
        label: widget.props['submitLabel']?.toString() ?? 'Gửi',
        payload: payload,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contentTheme = AdminTheme.theme.contentTheme;
    final title = widget.props['title']?.toString() ?? 'Biểu mẫu';
    final submitLabel = widget.props['submitLabel']?.toString() ?? 'Xác nhận';
    final fields = (widget.props['fields'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return MyContainer.bordered(
      paddingAll: 12,
      borderRadiusAll: 8,
      color: contentTheme.cardBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.bodySmall(title, fontWeight: 700),
          MySpacing.height(10),
          for (final f in fields) ...[
            _buildField(f),
            MySpacing.height(10),
          ],
          SizedBox(
            width: double.infinity,
            child: MyButton(
              onPressed: _submitted ? null : _handleSubmit,
              elevation: 0,
              borderRadiusAll: 6,
              backgroundColor: contentTheme.primary,
              padding: MySpacing.xy(14, 12),
              child: MyText.labelMedium(
                _submitted ? 'Đã gửi' : submitLabel,
                color: contentTheme.onPrimary,
                fontWeight: 600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField(Map<String, dynamic> field) {
    final key = field['key']?.toString() ?? '';
    final label = field['label']?.toString() ?? key;
    final hint = field['hint']?.toString() ?? '';
    final type = field['type']?.toString() ?? 'text';

    if (type == 'select') {
      final options = (field['options'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyText.labelSmall(label, fontWeight: 600),
          MySpacing.height(4),
          DropdownButtonFormField<String>(
            value: _selectValues[key],
            isDense: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            items: options
                .map(
                  (opt) => DropdownMenuItem<String>(
                    value: opt,
                    child: MyText.bodySmall(opt),
                  ),
                )
                .toList(),
            onChanged: _submitted
                ? null
                : (val) {
                    if (val != null) {
                      setState(() => _selectValues[key] = val);
                    }
                  },
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyText.labelSmall(label, fontWeight: 600),
        MySpacing.height(4),
        TextField(
          controller: _textControllers[key],
          enabled: !_submitted,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            border: const OutlineInputBorder(),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
        ),
      ],
    );
  }
}

class _QuickActionsWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final GenUiPromptCallback onPrompt;

  const _QuickActionsWidget({
    required this.props,
    required this.onPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final contentTheme = AdminTheme.theme.contentTheme;
    final title = props['title']?.toString();
    final actions = (props['actions'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null && title.isNotEmpty) ...[
          MyText.labelSmall(title, muted: true, fontWeight: 600),
          MySpacing.height(6),
        ],
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: actions.map((act) {
            final label = act['label']?.toString() ?? 'Action';
            final route = act['route']?.toString();
            final prompt = act['prompt']?.toString();
            return InkWell(
              onTap: () {
                if (route != null && route.isNotEmpty) {
                  Navigator.of(context).maybePop();
                  Get.toNamed(route);
                } else if (prompt != null && prompt.isNotEmpty) {
                  onPrompt(prompt);
                }
              },
              borderRadius: BorderRadius.circular(20),
              child: MyContainer.bordered(
                padding: MySpacing.xy(10, 6),
                borderRadiusAll: 20,
                borderColor: contentTheme.primary.withAlpha(120),
                color: contentTheme.primary.withAlpha(20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      route != null
                          ? RemixIcons.external_link_line
                          : RemixIcons.sparkling_line,
                      size: 13,
                      color: contentTheme.primary,
                    ),
                    MySpacing.width(5),
                    MyText.labelSmall(
                      label,
                      color: contentTheme.primary,
                      fontWeight: 600,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _InfoBannerWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  const _InfoBannerWidget({required this.props});

  @override
  Widget build(BuildContext context) {
    final contentTheme = AdminTheme.theme.contentTheme;
    final variant = props['variant']?.toString() ?? 'info';
    final title = props['title']?.toString() ?? '';
    final message = props['message']?.toString() ?? '';

    final Color accent = switch (variant) {
      'success' => contentTheme.success,
      'warning' => contentTheme.warning,
      'danger' => contentTheme.danger,
      _ => contentTheme.info,
    };

    return MyContainer.bordered(
      paddingAll: 10,
      borderRadiusAll: 8,
      borderColor: accent.withAlpha(120),
      color: accent.withAlpha(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            variant == 'success'
                ? RemixIcons.checkbox_circle_line
                : RemixIcons.information_line,
            size: 18,
            color: accent,
          ),
          MySpacing.width(8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.isNotEmpty)
                  MyText.bodySmall(title, fontWeight: 700, color: accent),
                if (message.isNotEmpty) ...[
                  if (title.isNotEmpty) MySpacing.height(2),
                  MyText.bodySmall(message, fontSize: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
