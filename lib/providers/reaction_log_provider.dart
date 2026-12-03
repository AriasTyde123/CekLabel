import 'package:flutter/foundation.dart';

import '../models/failures.dart';
import '../models/reaction_log.dart';
import '../services/reaction_log_service.dart';

class ReactionLogProvider extends ChangeNotifier {
  ReactionLogProvider(this._service);

  final ReactionLogService _service;

  List<ReactionLog> _logs = const [];
  bool _loading = false;
  String? _errorMessage;

  List<ReactionLog> get logs => List.unmodifiable(_logs);
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _logs = await _service.load();
    } on AppFailure catch (failure) {
      _errorMessage = failure.message;
    }
    _loading = false;
    notifyListeners();
  }

  Future<bool> addLog(ReactionLog log) async {
    final previous = _logs;
    _logs = [log, ..._logs];
    _errorMessage = null;
    notifyListeners();
    try {
      await _service.save(_logs);
      return true;
    } on AppFailure catch (failure) {
      _logs = previous;
      _errorMessage = failure.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteLog(String id) async {
    final previous = _logs;
    _logs = _logs.where((item) => item.id != id).toList();
    _errorMessage = null;
    notifyListeners();
    try {
      await _service.save(_logs);
      return true;
    } on AppFailure catch (failure) {
      _logs = previous;
      _errorMessage = failure.message;
      notifyListeners();
      return false;
    }
  }
}

