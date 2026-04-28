import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../services/supabase_helper.dart';
import 'llm_engine_registry.dart';

/// Service for running local LLM models for NL to SQL conversion
/// Now uses LLMEngineRegistry for priority-based fallback:
/// RunAnywhere (WASM) → Ollama
class LocalLLMService {
  static final LocalLLMService _instance = LocalLLMService._internal();
  factory LocalLLMService() => _instance;
  LocalLLMService._internal();

  // Engine registry for fallback
  final LLMEngineRegistry _registry = LLMEngineRegistry();

  // Ollama configuration
  String _ollamaUrl = 'http://localhost:11434';
  String _ollamaModel = 'qwen2.5-coder:7b';

  // Status
  bool _isInitialized = false;
  bool _useOllama = false;
  String? _error;

  // Getters
  bool get isInitialized => _isInitialized;
  bool get isUsingOllama => _useOllama;
  String? get error => _error;
  String get backend => _registry.getActiveEngineName();

  // Registry accessors
  bool get isRunAnywhereReady => _registry.isRunAnywhereAvailable;
  RunAnywhereStatus get runAnywhereStatus => _registry.runAnywhereStatus;
  double get downloadProgress => 0.0;

  /// Initialize the service
  Future<void> initialize({
    bool useOllama = false,
    String? ollamaUrl,
    String? ollamaModel,
  }) async {
    _useOllama = useOllama;

    if (ollamaUrl != null) _ollamaUrl = ollamaUrl;
    if (ollamaModel != null) _ollamaModel = ollamaModel;

    try {
      if (useOllama) {
        await _initOllama();
      }
      _isInitialized = true;
      _error = null;
    } catch (e) {
      _error = 'Failed to initialize LLM: $e';
      debugPrint(_error);
      _isInitialized = false;
    }
  }

  /// Initialize Ollama connection
  Future<void> _initOllama() async {
    // Check if Ollama is available
    try {
      final response = await http.get(
        Uri.parse('$_ollamaUrl/api/tags'),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        debugPrint('Ollama connection successful');

        // Check if model exists
        final models = jsonDecode(response.body)['models'] as List?;
        if (models != null) {
          final hasModel = models.any((m) => m['name'] == _ollamaModel);
          if (!hasModel) {
            debugPrint('Model $_ollamaModel not found, will try to pull');
          }
        }
      } else {
        throw Exception('Ollama returned status ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Cannot connect to Ollama at $_ollamaUrl: $e');
    }
  }

  /// Initialize RunAnywhere (WASM-based LLM)
  Future<void> initializeRunAnywhere({
    String modelName = 'qwen2.5-coder:7b',
    void Function(double progress)? onProgress,
  }) async {
    await _registry.initializeRunAnywhere(
      modelName: modelName,
      onProgress: onProgress,
    );
  }

  /// Generate SQL from natural language query
  /// Uses registry for automatic fallback: RunAnywhere → Ollama
  Future<String> generateSQL({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) async {
    // 1. Check if model is configured
    if (_ollamaModel.isEmpty) {
       throw Exception("⛔ LLM not configured. Open settings and select a model.");
    }

    print("LOG: Forced Direct Call to Ollama. Model: $_ollamaModel");

    try {
      final prompt = _buildPrompt(
        naturalQuery: naturalQuery,
        schema: schema,
        relevantTables: relevantTables,
      );

      final sql = await _generateWithOllama(prompt);

      print("LOG: Ollama successfully generated SQL: $sql");
      return sql;
    } catch (e) {
      print("LOG: Ollama failed. Error: $e");

      // Throw a clear error message
      throw Exception(
        "Failed to connect to Ollama. Make sure the server is running and model $_ollamaModel is loaded. \nError: $e"
      );
    }
  }

  /// Generate SQL using a specific engine type
  Future<SQLGenerationResult> generateSQLWithEngine({
    required LLMEngineType engine,
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) async {
    if (engine == LLMEngineType.runanywhere) {
      if (!_registry.isRunAnywhereAvailable) {
        throw Exception('RunAnywhere not initialized');
      }
      return await _registry.generateSQL(
        naturalQuery: naturalQuery,
        schema: schema,
        relevantTables: relevantTables,
      );
    } else if (engine == LLMEngineType.ollama) {
      if (!_isInitialized || !_useOllama) {
        throw Exception('Ollama not initialized');
      }
      final sql = await _generateWithOllama(_buildPrompt(
        naturalQuery: naturalQuery,
        schema: schema,
        relevantTables: relevantTables,
      ));
      return SQLGenerationResult(
        sql: sql,
        engineUsed: 'Ollama',
        usedFallback: false,
      );
    } else {
      throw Exception('Unknown engine type');
    }
  }

  /// Build structured prompt for SQL generation
  String _buildPrompt({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) {
    final buffer = StringBuffer();
    final now = DateTime.now();

    buffer.writeln('System time: ${now.toString()}');
    buffer.writeln('Today is: ${now.day}.${now.month}.${now.year}');

    // System instruction
    buffer.writeln('### INSTRUCTION: GENERATE ONLY THE SQL QUERY. NO TEXT, NO EXPLANATIONS. START WITH "SELECT".');
    buffer.writeln('You are an expert SQL query generator. Your task is to convert natural language questions into valid PostgreSQL SELECT queries.');
    buffer.writeln();

    // Rules
    buffer.writeln('Rules:');
    buffer.writeln('1. Generate ONLY SELECT queries (no INSERT, UPDATE, DELETE, DROP, etc.)');
    buffer.writeln('2. Use double quotes for column names if they contain spaces or special characters');
    buffer.writeln('3. Use appropriate aggregations (SUM, COUNT, AVG, MIN, MAX) when needed');
    buffer.writeln('4. Use GROUP BY when using aggregations with other columns');
    buffer.writeln('5. Use WHERE clause for filtering');
    buffer.writeln('6. Use ORDER BY for sorting when appropriate');
    buffer.writeln('7. Return ONLY the SQL query, no explanations, no markdown code blocks');
    buffer.writeln('8. Use table names exactly as provided');
    buffer.writeln('9. Use column names exactly as provided');
    buffer.writeln('10. For date comparisons, use ISO format or appropriate date functions');
    buffer.writeln('11. CRITICAL: When filtering text columns, use EXACT values from "Example values" section');
    buffer.writeln('12. CRITICAL: Match case and language of example values');
    buffer.writeln();

    // Schema context
    buffer.writeln('Database Schema:');
    buffer.writeln();

    // Take only needed tables
    final tablesToUse = relevantTables ?? schema.tables.take(3).toList();

    for (final table in tablesToUse) {
      // Try to find columns in different ways to ensure we don't miss them
      var columns = schema.tableColumns['${table.schema}.${table.name}'] ??
                    schema.tableColumns[table.name] ??
                    schema.tableColumns[table.fullName] ??
                    [];

      buffer.writeln('Table: ${table.name}');

      if (columns.isEmpty) {
        // If completely empty, this signals that mapping is broken
        buffer.writeln('  -- (No columns found in schema map) --');
      }

      for (final col in columns) {
        final nullable = col.isNullable ? '' : ' [NOT NULL]';
        buffer.writeln('  - ${col.name}: ${col.formattedType}$nullable');
      }

      // Add example values for text columns (CRITICAL for matching actual data)
      final tableKey = '${table.schema}.${table.name}';
      final columnValuesForTable = schema.columnValues[tableKey];
      if (columnValuesForTable != null && columnValuesForTable.isNotEmpty) {
        buffer.writeln('  Example values in this table:');
        columnValuesForTable.forEach((colName, values) {
          if (values.isNotEmpty) {
            final valuesList = values.take(10).map((v) => '"$v"').join(', ');
            buffer.writeln('    $colName: [$valuesList]');
          }
        });
      }

      buffer.writeln();
    }

    // Examples
    buffer.writeln('Examples:');
    buffer.writeln('Q: "Show total revenue by city"');
    buffer.writeln('A: SELECT city, SUM(fare) as total_revenue FROM trips GROUP BY city');
    buffer.writeln();
    buffer.writeln('Q: "Count completed orders from last week"');
    buffer.writeln("A: SELECT COUNT(*) as order_count FROM orders WHERE status = 'completed' AND created_at >= CURRENT_DATE - INTERVAL '7 days'");
    buffer.writeln();
    buffer.writeln('Q: "Average price by product category"');
    buffer.writeln('A: SELECT category, AVG(price) as average_price FROM products GROUP BY category');
    buffer.writeln();

    // User query
    buffer.writeln('Now generate SQL for this question:');
    buffer.writeln('Q: "$naturalQuery"');
    buffer.writeln('A:');
    print(buffer);
    return buffer.toString();
  }

  /// Generate SQL using Ollama API
  Future<String> _generateWithOllama(String prompt) async {
    final response = await http.post(
      Uri.parse('$_ollamaUrl/api/generate'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'model': _ollamaModel,
        'prompt': prompt,
        'stream': false,
        'options': {
          'temperature': 0.1,
          'top_p': 0.9,
          'num_predict': 1000,
          'stop': ['Q:', 'Table:', '\n\n'],
        },
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Ollama API error: ${response.statusCode} - ${response.body}');
    }

    final result = jsonDecode(response.body);
    final generatedText = result['response'] as String;

    // Extract SQL from response (remove markdown if present)
    if (generatedText.split("'").length % 2 == 0) {
      // Number of quotes should be even
      debugPrint("⚠️ SQL seems truncated, cleaning up...");
    }
      return _extractSQL(generatedText);
  }

  /// Extract SQL query from model output
  String _extractSQL(String text) {
    // Remove markdown code blocks
    var sql = text.trim();

    // Extract content between ```sql and ```
    final codeBlockRegex = RegExp(r'```(?:sql)?\s*([\s\S]*?)```', caseSensitive: false);
    final match = codeBlockRegex.firstMatch(sql);
    if (match != null) {
      sql = match.group(1)?.trim() ?? sql;
    }

    // Find first SELECT
    if (sql.toLowerCase().startsWith('select') && sql.toLowerCase().contains('select', 6)) {
      final firstSelect = sql.toLowerCase().indexOf('select');
      sql = sql.substring(firstSelect);
    }

    // Remove semicolon and everything after it
    final semicolonIndex = sql.indexOf(';');
    if (semicolonIndex >= 0) {
      sql = sql.substring(0, semicolonIndex);
    }

    // Clean up
    sql = sql.trim();

    return sql;
  }

  /// Pull a model from Ollama
  Future<void> pullModel(String modelName) async {
    if (!_useOllama) return;

    debugPrint('Pulling model: $modelName...');

    final response = await http.post(
      Uri.parse('$_ollamaUrl/api/pull'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': modelName,
        'stream': false,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to pull model: ${response.body}');
    }

    _ollamaModel = modelName;
    debugPrint('Model $modelName pulled successfully');
  }

  /// Get available Ollama models
  Future<List<String>> getAvailableModels() async {
    if (!_useOllama) return [];

    try {
      final response = await http.get(
        Uri.parse('$_ollamaUrl/api/tags'),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final models = (data['models'] as List?)?.map((m) => m['name'] as String).toList() ?? [];
        return models;
      }
    } catch (e) {
      debugPrint('Error getting models: $e');
    }

    return [];
  }

  /// Get status of all engines
  Map<String, dynamic> getEngineStatus() => _registry.getEngineStatus();

  /// Dispose resources
  void dispose() {
    _registry.dispose();
    _isInitialized = false;
  }
}

/// Configuration for Local LLM
class LocalLLMConfig {
  final bool useOllama;
  final String ollamaUrl;
  final String ollamaModel;
  final String? onnxModelPath;

  const LocalLLMConfig({
    this.useOllama = true,
    this.ollamaUrl = 'http://localhost:11434',
    this.ollamaModel = 'qwen2.5-coder:7b',
    this.onnxModelPath,
  });

  /// Recommended models for SQL generation
  static const List<Map<String, dynamic>> recommendedModels = [
    {
      'name': 'qwen2.5-coder:7b',
      'description': 'Fastest, smallest (1.1B parameters)',
      'bestFor': 'Simple queries',
    },
    {
      'name': 'phi3',
      'description': 'Microsoft Phi-3 Mini (3.8B parameters)',
      'bestFor': 'Complex queries',
    },
    {
      'name': 'llama3.2:3b',
      'description': 'Llama 3.2:3B',
      'bestFor': 'Balanced performance',
    },
    {
      'name': 'codellama',
      'description': 'Code-specialized Llama',
      'bestFor': 'SQL-specific tasks',
    },
  ];
}