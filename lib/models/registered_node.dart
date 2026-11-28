/// User-registered life-vest node stored offline on the responder's phone.
///
/// Registration records vest inventory only; it does not imply radio contact,
/// GPS fix validity, battery status, or wearer safety.
class RegisteredNode {
  const RegisteredNode({
    required this.nodeId,
    this.label = '',
    required this.addedAt,
  });

  final String nodeId;
  final String label;
  final DateTime addedAt;

  Map<String, Object?> toStoredJson() => {
    'node_id': nodeId,
    'label': label,
    'added_at': addedAt.toUtc().toIso8601String(),
  };

  factory RegisteredNode.fromStoredJson(Map<String, Object?> json) =>
      RegisteredNode(
        nodeId: json['node_id'] as String,
        label: (json['label'] as String?) ?? '',
        addedAt: DateTime.parse(json['added_at'] as String),
      );
}
