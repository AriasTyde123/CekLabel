import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/failures.dart';
import '../models/reaction_log.dart';

class ReactionLogService {
  static const String storageKey = 'allergy_reaction_logs_v1';
  static const int maxLogs = 100;

  Future<List<ReactionLog>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null) return const [];
      final decoded = jsonDecode(raw) as List;
      return [for (final item in decoded) ReactionLog.fromJson(Map<String, dynamic>.from(item as Map))];
    } catch (_) {
      throw const ReactionLogFailure('Gagal memuat catatan reaksi alergi.');
    }
  }

  Future<void> save(List<ReactionLog> logs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = logs.take(maxLogs).toList();
      final ok = await prefs.setString(storageKey, jsonEncode([for (final log in trimmed) log.toJson()]));
      if (!ok) throw const ReactionLogFailure();
    } on ReactionLogFailure {
      rethrow;
    } catch (_) {
      throw const ReactionLogFailure();
    }
  }
}

