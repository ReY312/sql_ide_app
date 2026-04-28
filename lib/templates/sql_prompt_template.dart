import '../services/supabase_helper.dart';

/// SQL prompt template optimized for small models (TinyLlama 1.1B, Phi-2, Gemma 2B)
/// Compact format for 2K-4K token context windows
class SQLPromptTemplate {
  /// Build prompt for SQL generation
  /// [naturalQuery] - User's question in natural language
  /// [schema] - Database schema context
  /// [relevantTables] - Tables relevant to this query
  static String build({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) {
    final buffer = StringBuffer();

    // System prompt - concise for small models
    buffer.writeln('You are a PostgreSQL expert. Your task is to:');
    buffer.writeln('1. Analyze the user request');
    buffer.writeln('2. Match it with available table columns');
    buffer.writeln('3. Generate ONLY a valid SELECT SQL query');
    buffer.writeln('4. Return ONLY the SQL query, nothing else');
    buffer.writeln();

    buffer.writeln('Rules:');
    buffer.writeln('- Use double quotes for names with spaces');
    buffer.writeln('- Return ONLY SQL, no explanations');
    buffer.writeln('- Do NOT add semicolon at the end');
    buffer.writeln('- Use exact table and column names from schema');
    buffer.writeln('- IMPORTANT: Use exact values from "Example values" when filtering text columns');
    buffer.writeln('- Match case and language of example values exactly as shown');
    buffer.writeln();

    // Schema - compact format: table_name: col1(type), col2(type)
    buffer.writeln('Available tables and columns:');
    buffer.writeln(_formatSchemaCompact(schema, relevantTables));
    buffer.writeln();

    // Few-shot examples (2 max for small models)
    buffer.writeln('Examples:');
    buffer.writeln('User: "revenue by city"');
    buffer.writeln('SQL: SELECT city, SUM(amount) as revenue FROM trips GROUP BY city');
    buffer.writeln();
    buffer.writeln('User: "orders last week"');
    buffer.writeln("SQL: SELECT COUNT(*) FROM orders WHERE created_at >= CURRENT_DATE - INTERVAL '7 days'");
    buffer.writeln();

    // User query
    buffer.writeln('User: "$naturalQuery"');
    buffer.writeln('SQL:');

    return buffer.toString();
  }

  /// Compact schema formatting for small models
  /// Format: table_name: col1(type), col2(type)
  static String _formatSchemaCompact(
    DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  ) {
    final buffer = StringBuffer();

    final tablesToUse = relevantTables ?? schema.tables.take(5).toList();

    for (final table in tablesToUse) {
      final key = '${table.schema}.${table.name}';
      final columns = schema.tableColumns[key] ?? [];

      final colStrings = columns.map((c) => '${c.name}(${c.formattedType})').toList();
      buffer.writeln('${table.name}: ${colStrings.join(', ')}');

      // Add example values for text columns (helps LLM understand actual data)
      final columnValuesForTable = schema.columnValues[key];
      if (columnValuesForTable != null && columnValuesForTable.isNotEmpty) {
        buffer.write('  Example values: ');
        final examples = <String>[];
        columnValuesForTable.forEach((colName, values) {
          if (values.isNotEmpty) {
            final valuesList = values.take(5).map((v) => '"$v"').join(', ');
            examples.add('$colName=[$valuesList]');
          }
        });
        buffer.writeln(examples.join('; '));
      }
    }

    return buffer.toString();
  }

  /// Format schema for display in UI
  static String formatSchemaForDisplay(DatabaseSchema schema, List<TableInfo> tables) {
    final buffer = StringBuffer();

    for (final table in tables) {
      final key = '${table.schema}.${table.name}';
      final columns = schema.tableColumns[key] ?? [];

      buffer.writeln('Table: ${table.fullName}');
      for (final col in columns) {
        final nullable = col.isNullable ? '' : ' [NOT NULL]';
        buffer.writeln('  - ${col.name}: ${col.formattedType}$nullable');
      }
      buffer.writeln();
    }

    return buffer.toString();
  }

  /// System prompt for LLM
  static const String systemPrompt = '''You are a PostgreSQL expert. Convert questions to SELECT queries.
Rules:
- Output ONLY SQL, no explanations
- Use double quotes for names with spaces
- Use aggregations (SUM, COUNT, AVG, MIN, MAX) with GROUP BY when needed
- For dates: use CURRENT_DATE, date_trunc(), INTERVAL
- Start with SELECT only (no INSERT, UPDATE, DELETE)''';

  /// Example queries for few-shot learning
  static const List<Map<String, String>> examples = [
    {
      'question': 'revenue by city',
      'sql': 'SELECT city, SUM(amount) as revenue FROM trips GROUP BY city;',
    },
    {
      'question': 'count orders by status',
      'sql': "SELECT status, COUNT(*) as count FROM orders GROUP BY status;",
    },
    {
      'question': 'average price by category',
      'sql': 'SELECT category, AVG(price) as average FROM products GROUP BY category;',
    },
    {
      'question': 'sales today',
      'sql': "SELECT SUM(amount) FROM sales WHERE DATE(created_at) = CURRENT_DATE;",
    },
  ];
}