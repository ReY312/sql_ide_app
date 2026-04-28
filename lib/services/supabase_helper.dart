import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Helper class for Supabase operations with dynamic schema support
class SupabaseHelper {
  static final SupabaseHelper instance = SupabaseHelper._init();
  final SupabaseClient _client = Supabase.instance.client;

  SupabaseHelper._init();

  /// Get the Supabase client
  SupabaseClient get client => _client;

  /// Execute a raw SQL query (SELECT only for security)
  Future<List<Map<String, dynamic>>> executeQuery(String sql) async {
    var cleanSql = sql.trim();

    // Remove trailing semicolon if present
    if (cleanSql.endsWith(';')) {
      cleanSql = cleanSql.substring(0, cleanSql.length - 1).trim();
    }

    // Security check - only allow SELECT queries
    final upperSql = cleanSql.toUpperCase();
    if (!upperSql.startsWith('SELECT') &&
        !upperSql.startsWith('WITH') &&
        !upperSql.startsWith('EXPLAIN')) {
      throw Exception('Security Alert: Only SELECT, WITH, and EXPLAIN queries are allowed!');
    }

    // Block dangerous operations (protection against misuse)
    final forbidden = ['INSERT', 'UPDATE', 'DELETE', 'DROP', 'CREATE', 'ALTER', 'TRUNCATE'];

    for (final keyword in forbidden) {
      // \b means word boundary. This won't trigger on "created_at"
      final regex = RegExp('\\b$keyword\\b', caseSensitive: false);

      if (regex.hasMatch(upperSql)) {
        throw Exception('Security Alert: $keyword operations are not allowed!');
      }
    }

    try {
      debugPrint('🔍 Executing SQL: $cleanSql');
      // Use RPC for executing SQL queries
      final response = await _client.rpc('execute_sql', params: {'query': cleanSql});

      if (response == null) {
        return [];
      }

      // Parse response
      if (response is List) {
        return List<Map<String, dynamic>>.from(response);
      } else if (response is Map) {
        return [Map<String, dynamic>.from(response)];
      }

      return [];
    } catch (e) {
      debugPrint('❌ Query execution error: $e');
      rethrow;
    }
  }

  /// Get all tables in the database schema
  Future<List<TableInfo>> getTables() async {
    try {
      final response = await _client.rpc('get_tables');

      if (response == null) return [];

      final List<TableInfo> tables = [];
      for (final row in response as List) {
        tables.add(TableInfo(
          name: row['table_name'] as String,
          schema: row['table_schema'] as String? ?? 'public',
        ));
      }

      return tables;
    } catch (e) {
      debugPrint('Error fetching tables: $e');
      return [];
    }
  }

  /// Get column information for a specific table
  Future<List<ColumnInfo>> getTableColumns(String tableName, {String schema = 'public'}) async {
    try {
      final response = await _client.rpc('get_table_columns', params: {
        'table_name': tableName,
        'schema_name': schema,
      });

      if (response == null) return [];

      final List<ColumnInfo> columns = [];
      for (final row in response as List) {
        columns.add(ColumnInfo(
          name: row['column_name'] as String,
          dataType: row['data_type'] as String,
          isNullable: row['is_nullable'] == 'YES',
          defaultValue: row['column_default'] as String?,
        ));
      }

      return columns;
    } catch (e) {
      debugPrint('Error fetching columns for $tableName: $e');
      return [];
    }
  }

  /// Get complete database schema information
  Future<DatabaseSchema> getDatabaseSchema() async {
    final tables = await getTables();
    final Map<String, List<ColumnInfo>> tableColumns = {};
    final Map<String, Map<String, List<String>>> columnValues = {};

    for (final table in tables) {
      final columns = await getTableColumns(table.name, schema: table.schema);
      final tableKey = '${table.schema}.${table.name}';
      tableColumns[tableKey] = columns;

      // Get distinct values for text/varchar columns (likely categorical data)
      final textColumns = columns.where((col) =>
        col.dataType.contains('character') ||
        col.dataType.contains('text') ||
        col.dataType.contains('varchar')
      ).toList();

      if (textColumns.isNotEmpty) {
        columnValues[tableKey] = {};
        for (final col in textColumns) {
          try {
            final values = await getColumnDistinctValues(table.name, col.name, maxValues: 15);
            if (values.isNotEmpty) {
              columnValues[tableKey]![col.name] = values;
            }
          } catch (e) {
            debugPrint('Could not fetch values for ${table.name}.${col.name}: $e');
          }
        }
      }
    }

    return DatabaseSchema(
      tables: tables,
      tableColumns: tableColumns,
      columnValues: columnValues,
    );
  }

  /// Get sample data from a table (limited to 5 rows)
  Future<List<Map<String, dynamic>>> getSampleData(String tableName, {String schema = 'public'}) async {
    try {
      final fullTableName = schema == 'public' ? tableName : '$schema.$tableName';
      final response = await _client.rpc('get_sample_data', params: {
        'table_name': fullTableName,
        'limit_rows': 10,
      });

      if (response == null) return [];
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching sample data for $tableName: $e');
      return [];
    }
  }

  /// Get table statistics (row count, etc.)
  Future<TableStats?> getTableStats(String tableName, {String schema = 'public'}) async {
    try {
      final response = await _client.rpc('get_table_stats', params: {
        'table_name': tableName,
        'schema_name': schema,
      });

      if (response == null || (response as List).isEmpty) return null;

      final row = response[0];
      return TableStats(
        rowCount: row['row_count'] ?? 0,
        size: row['table_size'] ?? 'unknown',
      );
    } catch (e) {
      debugPrint('Error fetching stats for $tableName: $e');
      return null;
    }
  }

  /// Get distinct values from a column (useful for categorical data like months, statuses, etc.)
  Future<List<String>> getColumnDistinctValues(
    String tableName,
    String columnName, {
    int maxValues = 20,
  }) async {
    try {
      final response = await _client.rpc('get_column_distinct_values', params: {
        'table_name': tableName,
        'column_name': columnName,
        'max_values': maxValues,
      });

      if (response == null) return [];

      final List<String> values = [];
      for (final value in response as List) {
        if (value != null) {
          values.add(value.toString());
        }
      }

      return values;
    } catch (e) {
      debugPrint('Error fetching distinct values for $tableName.$columnName: $e');
      return [];
    }
  }

  /// Save a report configuration
  Future<void> saveReport(String name, String naturalQuery, String sqlQuery) async {
    try {
      await _client.from('saved_reports').insert({
        'name': name,
        'natural_query': naturalQuery,
        'sql_query': sqlQuery,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Error saving report: $e');
      rethrow;
    }
  }

  /// Get all saved reports
  Future<List<Map<String, dynamic>>> getSavedReports() async {
    try {
      final response = await _client
          .from('saved_reports')
          .select()
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Error fetching saved reports: $e');
      return [];
    }
  }

  /// Delete a saved report
  Future<void> deleteReport(int id) async {
    try {
      await _client.from('saved_reports').delete().eq('id', id);
    } catch (e) {
      debugPrint('Error deleting report: $e');
      rethrow;
    }
  }
}

/// Information about a database table
class TableInfo {
  final String name;
  final String schema;

  TableInfo({
    required this.name,
    required this.schema,
  });

  String get fullName => schema == 'public' ? name : '$schema.$name';

  @override
  String toString() => fullName;
}

/// Information about a table column
class ColumnInfo {
  final String name;
  final String dataType;
  final bool isNullable;
  final String? defaultValue;

  ColumnInfo({
    required this.name,
    required this.dataType,
    required this.isNullable,
    this.defaultValue,
  });

  String get formattedType {
    String type = dataType;
    if (type.contains('character varying')) {
      type = 'varchar';
    } else if (type.contains('timestamp')) {
      type = 'timestamp';
    } else if (type.contains('numeric') || type.contains('decimal')) {
      type = 'decimal';
    }
    return type;
  }

  @override
  String toString() => '$name ($formattedType)';
}

/// Complete database schema
class DatabaseSchema {
  final List<TableInfo> tables;
  final Map<String, List<ColumnInfo>> tableColumns;
  final Map<String, Map<String, List<String>>> columnValues; // table.column -> distinct values

  DatabaseSchema({
    required this.tables,
    required this.tableColumns,
    this.columnValues = const {},
  });

  /// Get schema as a formatted string for LLM context
  String getSchemaDescription() {
    final buffer = StringBuffer();
    buffer.writeln('Database Schema:');
    buffer.writeln();

    for (final table in tables) {
      final key = '${table.schema}.${table.name}';
      final columns = tableColumns[key] ?? [];

      buffer.writeln('Table: ${table.fullName}');
      for (final col in columns) {
        buffer.writeln('  - ${col.name}: ${col.formattedType}${col.isNullable ? '' : ' (NOT NULL)'}');
      }
      buffer.writeln();
    }

    return buffer.toString();
  }

  /// Get relevant tables based on query keywords
  List<TableInfo> getRelevantTables(String query) {
    final lowerQuery = query.toLowerCase();
    final keywords = lowerQuery.split(RegExp(r'\s+'));

    return tables.where((table) {
      final tableName = table.name.toLowerCase();
      // Check if table name or any of its columns match query keywords
      if (keywords.any((kw) => tableName.contains(kw) || kw.contains(tableName))) {
        return true;
      }

      // Check columns
      final columns = tableColumns['${table.schema}.${table.name}'] ?? [];
      return columns.any((col) {
        final colName = col.name.toLowerCase();
        return keywords.any((kw) => colName.contains(kw) || kw.contains(colName));
      });
    }).toList();
  }

  /// Get column suggestions for a table
  List<String> getColumnSuggestions(String tableName) {
    final columns = tableColumns[tableName] ?? [];
    return columns.map((c) => c.name).toList();
  }
}

/// Table statistics
class TableStats {
  final int rowCount;
  final String size;

  TableStats({
    required this.rowCount,
    required this.size,
  });
}
