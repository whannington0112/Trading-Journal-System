enum PlaybookKind { rule, mistake }

class PlaybookItem {
  const PlaybookItem({
    required this.id,
    required this.kind,
    required this.label,
    required this.position,
    this.archived = false,
  });

  factory PlaybookItem.fromRow(Map<String, dynamic> r) => PlaybookItem(
        id: r['id'] as String,
        kind: PlaybookKind.values.byName(r['kind'] as String),
        label: r['label'] as String,
        position: (r['position'] as num).toInt(),
        archived: (r['archived'] as bool?) ?? false,
      );

  final String id;
  final PlaybookKind kind;
  final String label;
  final int position;
  final bool archived;

  PlaybookItem copyWith({String? label, bool? archived}) => PlaybookItem(
        id: id,
        kind: kind,
        label: label ?? this.label,
        position: position,
        archived: archived ?? this.archived,
      );

  Map<String, dynamic> toRow() => {
        'id': id,
        'kind': kind.name,
        'label': label,
        'position': position,
        'archived': archived,
      };
}