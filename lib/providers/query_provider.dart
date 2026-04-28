import 'package:flutter/material.dart';
import '../services/supabase_helper.dart';
import '../widgets/chart_widget.dart';
import 'schema_provider.dart';
import 'llm_provider.dart';

enum QueryStatus { idle, loading, success, error }

class QueryProvider extends ChangeNotifier {
  String _naturalQuery = '';
  String _sqlQuery = '';
  String _explanation = '';
  List<Map<String, dynamic>> _results = [];
  QueryStatus _status = QueryStatus.idle;
  String _errorMessage = '';
  List<TableInfo> _relevantTables = [];
  ChartType? _userSelectedChartType; // User's manual override

  // Getters
  String get naturalQuery => _naturalQuery;
  String get sqlQuery => _sqlQuery;
  String get explanation => _explanation;
  List<Map<String, dynamic>> get results => _results;
  QueryStatus get status => _status;
  String get errorMessage => _errorMessage;
  List<TableInfo> get relevantTables => _relevantTables;
  ChartType? get userSelectedChartType => _userSelectedChartType;

  static const String _securityMessage =
      '⛔ Access restricted: only SELECT queries are allowed. '
      'Your attempt has been blocked by the security system.';

  /// Execute a natural language query with dynamic schema analysis
  Future<void> executeNaturalQuery(
    String query,
    SchemaProvider schemaProvider, {
    LLMProvider? llmProvider,
  }) async {
    if (query.trim().isEmpty) return;

    _naturalQuery = query;
    _status = QueryStatus.loading;
    _errorMessage = '';
    notifyListeners();

    try {
      // Get schema context for this query
      // final schemaContext = schemaProvider.getSchemaContext(forQuery: query);

      // Find relevant tables based on query content
      _relevantTables = schemaProvider.getRelevantTablesForQuery(query);

      if (_relevantTables.isEmpty) {
        throw Exception(
          'No relevant tables found for this query. '
          'Please select tables using checkboxes in the left panel or check that your database has tables matching "${query.split(" ").take(3).join(", ")}"'
        );
      }

      // Generate SQL using LLM
      if (llmProvider == null || !llmProvider.isLLMReady) {
        throw Exception(
          '⚠️ LLM not configured\n\n'
          'To generate SQL queries, you need to configure an LLM.\n'
          'Click the "Configure LLM" button in the bottom right corner.'
        );
      }

      debugPrint('🤖 Using LLM for SQL generation...');
      final generatedSql = await llmProvider.generateSQL(
        naturalQuery: query,
        schema: schemaProvider.schema!,
        relevantTables: _relevantTables,
      );

      if (generatedSql != null) {
        _sqlQuery = generatedSql;
        _explanation = 'SQL generated using ${llmProvider.getActiveEngineName()}';
      } else {
        throw Exception('LLM failed to generate SQL');
      }

      if (!_isQuerySafe(_sqlQuery)) {
        throw Exception(_securityMessage);
      }

      _results = await SupabaseHelper.instance.executeQuery(_sqlQuery);
      _status = QueryStatus.success;
    } catch (e) {
      _status = QueryStatus.error;
      _errorMessage = e.toString();
    }

    notifyListeners();
  }

  /// Execute a raw SQL query
  Future<void> executeRawSql(String sql, {SchemaProvider? schemaProvider}) async {
    if (sql.trim().isEmpty) return;

    _sqlQuery = sql;
    _naturalQuery = '';
    _status = QueryStatus.loading;
    _errorMessage = '';
    notifyListeners();

    try {
      if (!_isQuerySafe(sql)) {
        throw Exception(_securityMessage);
      }

      _results = await SupabaseHelper.instance.executeQuery(sql);

      // Generate explanation based on results
      _explanation = 'Query executed successfully. Found ${_results.length} rows.';

      _status = QueryStatus.success;
    } catch (e) {
      _status = QueryStatus.error;
      _errorMessage = e.toString();
    }

    notifyListeners();
  }

  /// Load and execute a saved report
  Future<void> loadSavedReport({
    required String naturalQuery,
    required String sqlQuery,
  }) async {
    if (sqlQuery.trim().isEmpty) return;

    _naturalQuery = naturalQuery;
    _sqlQuery = sqlQuery;
    _status = QueryStatus.loading;
    _errorMessage = '';
    notifyListeners();

    try {
      if (!_isQuerySafe(sqlQuery)) {
        throw Exception(_securityMessage);
      }

      _results = await SupabaseHelper.instance.executeQuery(sqlQuery);

      // Generate explanation for saved report
      _explanation = 'Saved report loaded successfully. Found ${_results.length} rows.';

      _status = QueryStatus.success;
    } catch (e) {
      _status = QueryStatus.error;
      _errorMessage = e.toString();
    }

    notifyListeners();
  }

  /// Validate SQL syntax against available tables
  Future<ValidationResult> validateQuery(String sql, SchemaProvider schemaProvider) async {
    final errors = <String>[];
    final warnings = <String>[];

    // Check if tables referenced exist
    final tableReferences = _extractTableReferences(sql);
    for (final tableRef in tableReferences) {
      final exists = schemaProvider.schema?.tables.any(
        (t) => t.name.toLowerCase() == tableRef.toLowerCase(),
      ) ?? false;

      if (!exists) {
        errors.add('Table "$tableRef" not found in database');
      }
    }

    // Check for columns that don't exist
    final columnReferences = _extractColumnReferences(sql);
    for (final colRef in columnReferences) {
      // Skip if it's a function or alias
      if (_isSqlFunction(colRef)) continue;

      bool found = false;
      for (final table in schemaProvider.schema?.tables ?? []) {
        final key = '${table.schema}.${table.name}';
        final columns = schemaProvider.schema?.tableColumns[key] ?? [];
        if (columns.any((c) => c.name.toLowerCase() == colRef.toLowerCase())) {
          found = true;
          break;
        }
      }

      if (!found && !errors.any((e) => e.contains(colRef))) {
        warnings.add('Column "$colRef" may not exist in the referenced tables');
      }
    }

    return ValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
      warnings: warnings,
    );
  }

  List<String> _extractTableReferences(String sql) {
    final tables = <String>[];
    final fromMatch = RegExp(r'from\s+(\w+)', caseSensitive: false).allMatches(sql);
    final joinMatch = RegExp(r'join\s+(\w+)', caseSensitive: false).allMatches(sql);

    for (final match in fromMatch) {
      if (match.group(1) != null) tables.add(match.group(1)!);
    }
    for (final match in joinMatch) {
      if (match.group(1) != null) tables.add(match.group(1)!);
    }

    return tables.toSet().toList();
  }

  List<String> _extractColumnReferences(String sql) {
    // Simple extraction of column names
    final words = sql.split(RegExp(r'[^\w]'));
    return words.where((w) => w.isNotEmpty && !isSqlKeyword(w)).toSet().toList();
  }

  bool isSqlKeyword(String word) {
    const keywords = [
      'select', 'from', 'where', 'and', 'or', 'not', 'insert', 'update', 'delete',
      'create', 'alter', 'drop', 'table', 'database', 'index', 'view', 'join',
      'inner', 'left', 'right', 'full', 'outer', 'on', 'as', 'group', 'order',
      'by', 'having', 'limit', 'offset', 'union', 'all', 'distinct', 'count',
      'sum', 'avg', 'min', 'max', 'case', 'when', 'then', 'else', 'end',
      'is', 'null', 'true', 'false', 'like', 'in', 'between', 'exists'
    ];
    return keywords.contains(word.toLowerCase());
  }

  bool _isSqlFunction(String word) {
    const functions = [
      'count', 'sum', 'avg', 'min', 'max', 'coalesce', 'nullif', 'cast',
      'date', 'time', 'datetime', 'extract', 'trim', 'upper', 'lower',
      'substring', 'concat', 'length', 'round', 'floor', 'ceil'
    ];
    return functions.contains(word.toLowerCase());
  }

  bool _isQuerySafe(String sql) {
    final normalized = sql.trim().toLowerCase();

    // Check: query must start with SELECT
    if (!_startsWithSelect(normalized)) {
      return false;
    }

    // Check: forbidden words (with word boundaries)
    if (_containsForbiddenKeywords(normalized)) {
      return false;
    }

    return true;
  }

  bool _startsWithSelect(String sql) {
    return RegExp(r'^\s*select').hasMatch(sql);
  }

  bool _containsForbiddenKeywords(String sql) {
    const forbidden = [
      r'\bdrop\b',
      r'\bdelete\b',
      r'\bupdate\b',
      r'\binsert\b',
      r'\btruncate\b',
      r'\balter\b',
      r'\bcreate\b',
      r'\bgrant\b',
      r'\brevoke\b',
      r'\bexec\b',
      r'\bexecute\b',
    ];

    for (final pattern in forbidden) {
      if (RegExp(pattern).hasMatch(sql)) {
        return true;
      }
    }

    return false;
  }

  void clearResults() {
    _naturalQuery = '';
    _sqlQuery = '';
    _explanation = '';
    _results = [];
    _status = QueryStatus.idle;
    _errorMessage = '';
    _relevantTables = [];
    _userSelectedChartType = null;
    notifyListeners();
  }

  /// Set user's preferred chart type (overrides automatic detection)
  void setChartType(ChartType? chartType) {
    _userSelectedChartType = chartType;
    notifyListeners();
  }

  /// Get the chart type to display (user selection or automatic)
  ChartType getChartType() {
    // If user manually selected a type, use it
    if (_userSelectedChartType != null) return _userSelectedChartType!;

    // Otherwise, use automatic detection
    return getRecommendedChartType();
  }

  ChartType getRecommendedChartType() {
    if (_results.isEmpty || _results.first.isEmpty) return ChartType.none;

    final columns = _results.first.keys.toList();
    if (columns.length < 2) return ChartType.none;

    final firstCol = columns[0];
    final secondCol = columns[1];

    // Check if first column is date/time related
    final firstIsDate = firstCol.toLowerCase().contains('date') ||
        firstCol.toLowerCase().contains('time') ||
        firstCol.toLowerCase().contains('day') ||
        firstCol.toLowerCase().contains('month') ||
        firstCol.toLowerCase().contains('year') ||
        firstCol.toLowerCase().contains('period') ||
        firstCol.toLowerCase().contains('quarter');

    // Check if second column is numeric
    final secondIsNumber = _results.every((row) =>
        row[secondCol] != null &&
        (row[secondCol] is num || double.tryParse(row[secondCol].toString()) != null));

    if (!secondIsNumber) return ChartType.none;

    // Check if first column contains categorical data (cities, products, names, etc.)
    final firstIsCategorical = firstCol.toLowerCase().contains('city') ||
        firstCol.toLowerCase().contains('product') ||
        firstCol.toLowerCase().contains('category') ||
        firstCol.toLowerCase().contains('name') ||
        firstCol.toLowerCase().contains('status') ||
        firstCol.toLowerCase().contains('type');

    // Check if we have few distinct values (good for bar chart)
    final distinctValues = _results.map((row) => row[firstCol]).toSet().length;
    final hasFewCategories = distinctValues <= 15;

    // Decision logic:
    // 1. Time series data → Line chart
    if (firstIsDate) return ChartType.line;

    // 2. Categorical data with few categories → Bar chart
    if (firstIsCategorical && hasFewCategories) return ChartType.bar;

    // 3. Few distinct values (even if not explicitly categorical) → Bar chart
    if (hasFewCategories) return ChartType.bar;

    // 4. Many categories → Line chart (easier to read)
    if (distinctValues > 15) return ChartType.line;

    // 5. Default to bar chart for comparisons
    return ChartType.bar;
  }

  List<String> getColumnLabels() {
    if (_results.isEmpty || _results.first.isEmpty) return [];
    return _results.first.keys.toList();
  }
}

/// Validation result for SQL queries
class ValidationResult {
  final bool isValid;
  final List<String> errors;
  final List<String> warnings;

  ValidationResult({
    required this.isValid,
    required this.errors,
    required this.warnings,
  });

  bool get hasWarnings => warnings.isNotEmpty;
}
