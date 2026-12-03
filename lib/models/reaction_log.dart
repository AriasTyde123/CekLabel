enum ReactionSeverity { mild, moderate, severe }

extension ReactionSeverityLabel on ReactionSeverity {
  String get label => switch (this) {
        ReactionSeverity.mild => 'Ringan',
        ReactionSeverity.moderate => 'Sedang',
        ReactionSeverity.severe => 'Berat',
      };

  String get englishLabel => switch (this) {
        ReactionSeverity.mild => 'Mild',
        ReactionSeverity.moderate => 'Moderate',
        ReactionSeverity.severe => 'Severe',
      };
}

const List<String> commonSymptoms = [
  'Gatal',
  'Ruam / Bentol',
  'Sakit Perut',
  'Mual / Muntah',
  'Bengkak Bibir / Mata',
  'Sesak Napas',
  'Pusing',
];

class ReactionLog {
  const ReactionLog({
    required this.id,
    required this.profileName,
    required this.foodConsumed,
    required this.symptoms,
    required this.severity,
    required this.occurredAt,
    this.notes = '',
  });

  factory ReactionLog.create({
    required String profileName,
    required String foodConsumed,
    required List<String> symptoms,
    required ReactionSeverity severity,
    String notes = '',
    DateTime? occurredAt,
  }) {
    final now = occurredAt ?? DateTime.now();
    return ReactionLog(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      profileName: profileName.trim(),
      foodConsumed: foodConsumed.trim(),
      symptoms: List.unmodifiable(symptoms),
      severity: severity,
      occurredAt: now,
      notes: notes.trim(),
    );
  }

  factory ReactionLog.fromJson(Map<String, dynamic> json) => ReactionLog(
        id: json['id'] as String,
        profileName: json['profileName'] as String? ?? 'Saya',
        foodConsumed: json['foodConsumed'] as String? ?? '',
        symptoms: List.unmodifiable(List<String>.from(json['symptoms'] as List? ?? const [])),
        severity: ReactionSeverity.values.asNameMap()[json['severity']] ?? ReactionSeverity.mild,
        occurredAt: DateTime.parse(json['occurredAt'] as String),
        notes: json['notes'] as String? ?? '',
      );

  final String id;
  final String profileName;
  final String foodConsumed;
  final List<String> symptoms;
  final ReactionSeverity severity;
  final DateTime occurredAt;
  final String notes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileName': profileName,
        'foodConsumed': foodConsumed,
        'symptoms': symptoms,
        'severity': severity.name,
        'occurredAt': occurredAt.toIso8601String(),
        'notes': notes,
      };
}

