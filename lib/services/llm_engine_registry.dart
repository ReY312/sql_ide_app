import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../services/supabase_helper.dart';
import '../services/runanywhere_engine.dart';

/// RunAnywhere Engine initialization status
enum RunAnywhereStatus {
  uninitialized,
  downloading,
  loading,
  ready,
  error,
}

/// Engine priority for fallback chain
enum LLMEngineType {
  runanywhere, // WASM-based llamadart (primary for cross-platform)
  ollama,      // External Ollama service (fallback)
}

/// Result from SQL generation
class SQLGenerationResult {
  final String sql;
  final String? explanation;
  final bool usedFallback;
  final String engineUsed;

  const SQLGenerationResult({
    required this.sql,
    this.explanation,
    this.usedFallback = false,
    this.engineUsed = 'unknown',
  });

  @override
  String toString() => 'SQLGenerationResult(engine: $engineUsed, fallback: $usedFallback)';
}

/// Registry for managing LLM engines with automatic fallback
class LLMEngineRegistry {
  static final LLMEngineRegistry _instance = LLMEngineRegistry._internal();
  factory LLMEngineRegistry() => _instance;
  LLMEngineRegistry._internal();

  final RunAnywhereEngine _runAnywhere = RunAnywhereEngine();

  // Ollama configuration
  String _ollamaUrl = 'http://localhost:11434';
  String _ollamaModel = 'tinyllama:latest';
  bool _ollamaAvailable = false;

  // Getters
  bool get isRunAnywhereAvailable => _runAnywhere.isReady;
  bool get isOllamaAvailable => _ollamaAvailable;
  RunAnywhereStatus get runAnywhereStatus => _runAnywhere.status;

  /// Initialize the registry
  Future<void> initialize({
    String? ollamaUrl,
    String? ollamaModel,
  }) async {
    if (ollamaUrl != null) _ollamaUrl = ollamaUrl;
    if (ollamaModel != null) _ollamaModel = ollamaModel;

    // Try to connect to Ollama
    await _checkOllamaConnection();
  }

  Future<void> _checkOllamaConnection() async {
    try {
      final response = await http.get(
        Uri.parse('$_ollamaUrl/api/tags'),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        debugPrint('Ollama connection successful');
        _ollamaAvailable = true;
      }
    } catch (e) {
      debugPrint('Ollama not available: $e');
      _ollamaAvailable = false;
    }
  }

  /// Initialize RunAnywhere with model download
  Future<void> initializeRunAnywhere({
    String modelName = 'tinyllama',
    void Function(double progress)? onProgress,
  }) async {
    await _runAnywhere.initialize(
      modelName: modelName,
      onProgress: onProgress,
    );
  }

  /// Generate SQL with automatic engine fallback
  Future<SQLGenerationResult> generateSQL({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) async {
    final errors = <String>[];

    // Priority 1: RunAnywhere (WASM-based local LLM)
    if (_runAnywhere.isReady) {
      try {
        return await _runAnywhere.generateSQL(
          naturalQuery: naturalQuery,
          schema: schema,
          relevantTables: relevantTables,
        );
      } catch (e) {
        errors.add('RunAnywhere: $e');
        debugPrint('RunAnywhere failed, falling back: $e');
      }
    }

    // Priority 2: Ollama (external service)
    if (_ollamaAvailable) {
      try {
        final sql = await _generateWithOllama(naturalQuery, schema, relevantTables);
        return SQLGenerationResult(
          sql: sql,
          engineUsed: 'Ollama',
          usedFallback: true,
        );
      } catch (e) {
        errors.add('Ollama: $e');
        debugPrint('Ollama failed: $e');
      }
    }

    // No engines available
    throw Exception('No LLM engines available. Errors: ${errors.join(", ")}');
  }

  Future<String> _generateWithOllama(
    String naturalQuery,
    DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  ) async {
    final prompt = _buildPrompt(naturalQuery, schema, relevantTables);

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
          'num_predict': 200,
        },
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Ollama API error: ${response.statusCode}');
    }

    final result = jsonDecode(response.body);
    final generatedText = result['response'] as String;

    return _extractSQL(generatedText);
  }

  String _buildPrompt(
    String naturalQuery,
    DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  ) {
    final buffer = StringBuffer();

    buffer.writeln('You are a PostgreSQL expert. Convert questions to SELECT queries.');
    buffer.writeln('Rules: Use double quotes for names with spaces. Return ONLY SQL.');
    buffer.writeln();

    buffer.writeln('Schema:');
    final tablesToUse = relevantTables ?? schema.tables.take(3).toList();
    for (final table in tablesToUse) {
      final key = '${table.schema}.${table.name}';
      final columns = schema.tableColumns[key] ?? [];
      buffer.writeln('${table.name}: ${columns.map((c) => '${c.name}(${c.formattedType})').join(', ')}');
    }
    buffer.writeln();

    buffer.writeln('Examples:');
    buffer.writeln('Q: "revenue by city"');
    buffer.writeln('A: SELECT city, SUM(amount) as revenue FROM trips GROUP BY city;');
    buffer.writeln();

    buffer.writeln('Q: "$naturalQuery"');
    buffer.writeln('A:');

    return buffer.toString();
  }

  String _extractSQL(String text) {
    var sql = text.trim();
    final codeBlockRegex = RegExp(r'```(?:sql)?\s*([\s\S]*?)```', caseSensitive: false);
    final match = codeBlockRegex.firstMatch(sql);
    if (match != null) {
      sql = match.group(1)?.trim() ?? sql;
    }
    final selectIndex = sql.toLowerCase().indexOf('select');
    if (selectIndex >= 0) {
      sql = sql.substring(selectIndex);
    }

    // Remove semicolon and everything after it
    final semicolonIndex = sql.indexOf(';');
    if (semicolonIndex >= 0) {
      sql = sql.substring(0, semicolonIndex);
    }

    sql = sql.trim();
    return sql;
  }

  /// Get status of all engines
  Map<String, dynamic> getEngineStatus() {
    return {
      'runanywhere': {
        'available': _runAnywhere.isReady,
        'status': _runAnywhere.status.name,
        'model': _runAnywhere.currentModel,
        'error': _runAnywhere.error,
      },
      'ollama': {
        'available': _ollamaAvailable,
        'url': _ollamaUrl,
        'model': _ollamaModel,
      },
    };
  }

  /// Get the best available engine name
  String getActiveEngineName() {
    if (_runAnywhere.isReady) return 'RunAnywhere (${_runAnywhere.currentModel})';
    if (_ollamaAvailable) return 'Ollama';
    return 'Not configured';
  }

  /// Check if any LLM engine is available
  bool get hasLLMEngine {
    return _runAnywhere.isReady || _ollamaAvailable;
  }

  /// Dispose all engines
  void dispose() {
    _runAnywhere.dispose();
  }
}