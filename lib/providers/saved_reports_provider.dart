import 'package:flutter/material.dart';
import '../services/supabase_helper.dart';
import '../models/saved_report.dart';

class SavedReportsProvider extends ChangeNotifier {
  List<SavedReport> _reports = [];
  bool _isLoading = false;
  String? _error;

  List<SavedReport> get reports => _reports;
  bool get isLoading => _isLoading;
  String? get error => _error;

  SavedReportsProvider() {
    loadReports();
  }

  Future<void> loadReports() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final data = await SupabaseHelper.instance.getSavedReports();
      _reports = data.map((json) => SavedReport.fromMap(json)).toList();
    } catch (e) {
      _error = 'Error loading reports: $e';
      debugPrint(_error);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> saveReport({
    required String name,
    required String naturalQuery,
    required String sqlQuery,
  }) async {
    try {
      await SupabaseHelper.instance.saveReport(name, naturalQuery, sqlQuery);
      await loadReports();
      return true;
    } catch (e) {
      debugPrint('Error saving report: $e');
      return false;
    }
  }

  Future<bool> deleteReport(int id) async {
    try {
      await SupabaseHelper.instance.deleteReport(id);
      await loadReports();
      return true;
    } catch (e) {
      debugPrint('Error deleting report: $e');
      return false;
    }
  }

  /// Get reports that are relevant to current tables
  List<SavedReport> getRelevantReports(List<String> tableNames) {
    if (tableNames.isEmpty) return _reports;

    return _reports.where((report) {
      final sql = report.sqlQuery.toLowerCase();
      return tableNames.any((table) => sql.contains(table.toLowerCase()));
    }).toList();
  }
}
