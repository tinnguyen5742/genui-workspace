/// Mô hình dữ liệu cho hệ thống GenUI (tương thích kiến trúc A2UI).

class GenUiComponentNode {
  final String type;
  final Map<String, dynamic> props;

  const GenUiComponentNode({
    required this.type,
    this.props = const {},
  });

  factory GenUiComponentNode.fromJson(Map<String, dynamic> json) {
    return GenUiComponentNode(
      type: json['type']?.toString() ?? 'info_banner',
      props: (json['props'] is Map)
          ? Map<String, dynamic>.from(json['props'] as Map)
          : const {},
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'props': props,
      };
}

class GenUiSurfacePayload {
  final String surfaceId;
  final String? title;
  final List<GenUiComponentNode> components;

  const GenUiSurfacePayload({
    required this.surfaceId,
    this.title,
    this.components = const [],
  });

  factory GenUiSurfacePayload.fromJson(Map<String, dynamic> json) {
    final rawComponents = json['components'] as List? ?? const [];
    return GenUiSurfacePayload(
      surfaceId: json['surfaceId']?.toString() ?? 'surface_default',
      title: json['title']?.toString(),
      components: rawComponents
          .whereType<Map>()
          .map((e) => GenUiComponentNode.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'surfaceId': surfaceId,
        if (title != null) 'title': title,
        'components': components.map((c) => c.toJson()).toList(),
      };
}

class GenUiUserAction {
  final String actionId;
  final String label;
  final Map<String, dynamic> payload;

  const GenUiUserAction({
    required this.actionId,
    required this.label,
    this.payload = const {},
  });

  Map<String, dynamic> toJson() => {
        'actionId': actionId,
        'label': label,
        'payload': payload,
      };
}

class GenUiMessage {
  final String id;
  final bool isUser;
  final String text;
  final GenUiSurfacePayload? surface;
  final DateTime timestamp;
  final bool isError;

  const GenUiMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.surface,
    required this.timestamp,
    this.isError = false,
  });
}
