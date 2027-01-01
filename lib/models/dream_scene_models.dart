class DreamSceneStatusItem {
  const DreamSceneStatusItem({required this.label, required this.value});
  final String label;
  final String value;

  factory DreamSceneStatusItem.fromJson(Map<String, dynamic> json) =>
      DreamSceneStatusItem(
        label: json['label']?.toString() ?? '',
        value: json['value']?.toString() ?? '',
      );
}

class DreamSceneChoice {
  const DreamSceneChoice({
    required this.id,
    required this.action,
    required this.label,
    this.text = '',
  });

  final String id;
  final String action;
  final String label;
  final String text;

  factory DreamSceneChoice.fromJson(Map<String, dynamic> json) =>
      DreamSceneChoice(
        id: json['id']?.toString() ?? '',
        action: json['action']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
      );
}

class DreamSceneCard {
  const DreamSceneCard({
    this.turn = 0,
    this.chapter = '',
    this.location = '',
    this.time = '',
    this.timeline = '',
    this.dreamId,
    this.token,
    this.canSave = false,
    this.status = const [],
    this.choices = const [],
  });

  final int turn;
  final String chapter;
  final String location;
  final String time;
  final String timeline;
  final String? dreamId;
  final String? token;
  final bool canSave;
  final List<DreamSceneStatusItem> status;
  final List<DreamSceneChoice> choices;

  bool get hasVisibleInfo =>
      chapter.isNotEmpty ||
      location.isNotEmpty ||
      time.isNotEmpty ||
      status.isNotEmpty ||
      choices.isNotEmpty ||
      canSave;

  bool get canSubmit =>
      dreamId != null &&
      dreamId!.isNotEmpty &&
      token != null &&
      token!.isNotEmpty;

  static DreamSceneCard? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    if (json.isEmpty) return null;
    final rawStatus = json['status'];
    final rawChoices = json['choices'];
    final rawDreamId = json['dream_id']?.toString().trim();
    final rawToken = json['token']?.toString().trim();
    final card = DreamSceneCard(
      turn: json['turn'] is int
          ? json['turn'] as int
          : int.tryParse(json['turn']?.toString() ?? '') ?? 0,
      chapter: json['chapter']?.toString().trim() ?? '',
      location: json['location']?.toString().trim() ?? '',
      time: json['time']?.toString().trim() ?? '',
      timeline: json['timeline']?.toString().trim() ?? '',
      dreamId: (rawDreamId == null || rawDreamId.isEmpty) ? null : rawDreamId,
      token: (rawToken == null || rawToken.isEmpty) ? null : rawToken,
      canSave: json['can_save'] == true,
      status: rawStatus is List
          ? rawStatus
                .whereType<Map>()
                .map(
                  (e) => DreamSceneStatusItem.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .where((e) => e.label.isNotEmpty)
                .toList(growable: false)
          : const [],
      choices: rawChoices is List
          ? rawChoices
                .whereType<Map>()
                .map(
                  (e) =>
                      DreamSceneChoice.fromJson(Map<String, dynamic>.from(e)),
                )
                .where((e) => e.id.isNotEmpty && e.label.isNotEmpty)
                .toList(growable: false)
          : const [],
    );
    return card.hasVisibleInfo ? card : null;
  }
}
