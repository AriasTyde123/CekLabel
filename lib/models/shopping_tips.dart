import 'risk_level.dart';
import 'scan_result.dart';

class SafeAlternative {
  const SafeAlternative({
    required this.name,
    required this.reason,
    required this.labelHint,
  });

  factory SafeAlternative.fromJson(Map<String, dynamic> json) => SafeAlternative(
        name: json['name'] as String? ?? '',
        reason: json['reason'] as String? ?? '',
        labelHint: json['labelHint'] as String? ?? '',
      );

  final String name;
  final String reason;
  final String labelHint;

  Map<String, dynamic> toJson() => {
        'name': name,
        'reason': reason,
        'labelHint': labelHint,
      };
}

class ShoppingTips {
  const ShoppingTips({
    required this.tips,
    required this.isOffline,
    this.alternatives = const [],
  });

  factory ShoppingTips.fromJson(Map<String, dynamic> json) => ShoppingTips(
        tips: List.unmodifiable(List<String>.from(json['tips'] as List? ?? const [])),
        alternatives: List.unmodifiable([
          for (final raw in json['alternatives'] as List? ?? const [])
            SafeAlternative.fromJson(Map<String, dynamic>.from(raw as Map)),
        ]),
        isOffline: json['isOffline'] as bool? ?? true,
      );

  final List<String> tips;
  final List<SafeAlternative> alternatives;

  /// True when tips & alternatives come from the local fallback instead of Gemini AI.
  final bool isOffline;

  Map<String, dynamic> toJson() => {
        'tips': tips,
        'alternatives': [for (final item in alternatives) item.toJson()],
        'isOffline': isOffline,
      };
}

class TipRequest {
  const TipRequest({
    required this.resultId,
    required this.productName,
    required this.overallLevel,
    required this.allergenGroups,
    required this.crossContaminationGroups,
    required this.hasHiddenSugar,
    required this.hasAdditives,
    required this.riskyIngredients,
    this.allIngredients = const [],
    this.hasSyubhat = false,
  });

  factory TipRequest.fromSummary(ScanResult result, ScanSummary summary) => TipRequest(
        resultId: result.id,
        productName: result.productName,
        overallLevel: summary.overallLevel,
        allergenGroups: summary.allergenGroups,
        crossContaminationGroups: summary.crossContamination?.allergenGroups ?? const [],
        hasHiddenSugar: summary.hasHiddenSugar,
        hasAdditives: summary.hasAdditives,
        hasSyubhat: summary.hasSyubhat || summary.hasNonHalal,
        riskyIngredients: [
          for (final item in summary.ingredients)
            if (item.riskLevel != RiskLevel.safe) item.ingredientName,
        ],
        allIngredients: [for (final item in summary.ingredients) item.ingredientName],
      );

  final String resultId;
  final String productName;
  final RiskLevel overallLevel;
  final List<String> allergenGroups;
  final List<String> crossContaminationGroups;
  final bool hasHiddenSugar;
  final bool hasAdditives;
  final bool hasSyubhat;
  final List<String> riskyIngredients;
  final List<String> allIngredients;

  /// Changes whenever the evaluation input changes (e.g. profiles toggled).
  String get cacheKey => [
        resultId,
        overallLevel.name,
        allergenGroups.join(','),
        crossContaminationGroups.join(','),
        hasHiddenSugar,
        hasAdditives,
        hasSyubhat,
        riskyIngredients.join(','),
      ].join('|');
}
