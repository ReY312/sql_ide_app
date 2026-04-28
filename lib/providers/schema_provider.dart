import 'package:flutter/foundation.dart';
import '../services/supabase_helper.dart';

/// Provider for managing database schema information
class SchemaProvider extends ChangeNotifier {
  DatabaseSchema? _schema;
  bool _isLoading = false;
  String? _error;
  TableInfo? _selectedTable;
  List<Map<String, dynamic>> _sampleData = [];
  Set<String> _selectedTableNames = {}; // Selected tables for LLM

  // Getters
  DatabaseSchema? get schema => _schema;
  bool get isLoading => _isLoading;
  String? get error => _error;
  TableInfo? get selectedTable => _selectedTable;
  List<Map<String, dynamic>> get sampleData => _sampleData;
  bool get hasSchema => _schema != null && _schema!.tables.isNotEmpty;
  Set<String> get selectedTableNames => _selectedTableNames;

  /// Check if table is selected for LLM
  bool isTableSelectedForLLM(String tableName) => _selectedTableNames.contains(tableName);

  /// Get selected tables
  List<TableInfo> get selectedTablesForLLM {
    if (_schema == null) return [];
    return _schema!.tables.where((t) => _selectedTableNames.contains(t.name)).toList();
  }

  /// Toggle table selection for LLM
  void toggleTableSelection(String tableName) {
    if (_selectedTableNames.contains(tableName)) {
      _selectedTableNames.remove(tableName);
    } else {
      _selectedTableNames.add(tableName);
    }
    notifyListeners();
  }

  /// Select all tables
  void selectAllTables() {
    if (_schema != null) {
      _selectedTableNames = _schema!.tables.map((t) => t.name).toSet();
      notifyListeners();
    }
  }

  /// Deselect all tables
  void deselectAllTables() {
    _selectedTableNames.clear();
    notifyListeners();
  }

  /// Load the complete database schema
  Future<void> loadSchema() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _schema = await SupabaseHelper.instance.getDatabaseSchema();
      debugPrint('Loaded ${_schema!.tables.length} tables from database');
    } catch (e) {
      _error = 'Failed to load schema: $e';
      debugPrint(_error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refresh schema (reload from database)
  Future<void> refreshSchema() async {
    await loadSchema();
  }

  /// Select a table for detailed view
  Future<void> selectTable(TableInfo table) async {
    _selectedTable = table;
    _sampleData = [];
    notifyListeners();

    try {
      _sampleData = await SupabaseHelper.instance.getSampleData(
        table.name,
        schema: table.schema,
      );
    } catch (e) {
      debugPrint('Error loading sample data: $e');
    }

    notifyListeners();
  }

  /// Clear selected table
  void clearSelection() {
    _selectedTable = null;
    _sampleData = [];
    notifyListeners();
  }

  /// Get tables relevant to a natural language query
  List<TableInfo> getRelevantTablesForQuery(String query) {
    if (_schema == null) return [];

    // If there are selected tables, use only them
    if (_selectedTableNames.isNotEmpty) {
      return selectedTablesForLLM;
    }

    // Otherwise use automatic search
    return _schema!.getRelevantTables(query);
  }

  /// Get detailed information about selected tables for LLM
  String getSelectedTablesContext() {
    if (_schema == null || _selectedTableNames.isEmpty) return '';

    final buffer = StringBuffer();
    buffer.writeln('Available tables and their columns:');
    buffer.writeln();

    for (final table in selectedTablesForLLM) {
      final key = '${table.schema}.${table.name}';
      final columns = _schema!.tableColumns[key] ?? [];

      buffer.writeln('Table: ${table.name}');
      buffer.write('Columns: ');
      buffer.writeln(columns.map((c) => '${c.name}(${c.formattedType})').join(', '));
      buffer.writeln();
    }

    return buffer.toString();
  }

  /// Get schema description for LLM context
  String getSchemaContext({String? forQuery}) {
    if (_schema == null) return '';

    if (forQuery != null && forQuery.isNotEmpty) {
      // Get only relevant tables for this query
      final relevantTables = getRelevantTablesForQuery(forQuery);
      if (relevantTables.isNotEmpty) {
        final buffer = StringBuffer();
        buffer.writeln('Relevant database tables for this query:');
        buffer.writeln();

        for (final table in relevantTables.take(5)) {
          final key = '${table.schema}.${table.name}';
          final columns = _schema!.tableColumns[key] ?? [];

          buffer.writeln('Table: ${table.fullName}');
          for (final col in columns) {
            buffer.writeln('  - ${col.name}: ${col.formattedType}');
          }
          buffer.writeln();
        }

        return buffer.toString();
      }
    }

    // Return full schema if no query or no relevant tables found
    return _schema!.getSchemaDescription();
  }

  /// Get formatted table list for display
  List<String> get tableNames {
    if (_schema == null) return [];
    return _schema!.tables.map((t) => t.fullName).toList();
  }

  /// Get columns for a specific table
  List<ColumnInfo>? getColumnsForTable(String tableFullName) {
    if (_schema == null) return null;
    return _schema!.tableColumns[tableFullName];
  }

  /// Check if a column exists in a table
  bool hasColumn(String tableFullName, String columnName) {
    final columns = getColumnsForTable(tableFullName);
    if (columns == null) return false;
    return columns.any((c) => c.name.toLowerCase() == columnName.toLowerCase());
  }

  /// Get data type of a column
  String? getColumnType(String tableFullName, String columnName) {
    final columns = getColumnsForTable(tableFullName);
    if (columns == null) return null;
    final col = columns.firstWhere(
      (c) => c.name.toLowerCase() == columnName.toLowerCase(),
      orElse: () => ColumnInfo(name: '', dataType: '', isNullable: true),
    );
    return col.name.isEmpty ? null : col.formattedType;
  }
}
