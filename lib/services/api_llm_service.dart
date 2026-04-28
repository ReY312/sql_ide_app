import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../services/supabase_helper.dart';

/// Service for cloud-based LLM providers via API
class ApiLLMService {
  static final ApiLLMService _instance = ApiLLMService._internal();
  factory ApiLLMService() => _instance;
  ApiLLMService._internal();

  String? _apiKey;
  ApiProvider _provider = ApiProvider.openai;
  String? _customEndpoint;
  String _model = 'gpt-4o-mini';

  bool get isConfigured => _apiKey != null && _apiKey!.isNotEmpty;
  ApiProvider get provider => _provider;
  String get model => _model;

  /// Configure API service
  void configure({
    required String apiKey,
    required ApiProvider provider,
    String? customEndpoint,
    String? model,
  }) {
    _apiKey = apiKey;
    _provider = provider;
    _customEndpoint = customEndpoint;
    if (model != null) _model = model;
  }

  /// Generate SQL using configured API provider
  Future<String> generateSQL({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) async {
    if (!isConfigured) {
      throw Exception('API service not configured. Please set API key.');
    }

    final prompt = _buildPrompt(
      naturalQuery: naturalQuery,
      schema: schema,
      relevantTables: relevantTables,
    );

    switch (_provider) {
      case ApiProvider.openai:
        return await _generateWithOpenAI(prompt);
      case ApiProvider.anthropic:
        return await _generateWithAnthropic(prompt);
      case ApiProvider.google:
        return await _generateWithGoogle(prompt);
      case ApiProvider.groq:
        return await _generateWithGroq(prompt);
      case ApiProvider.custom:
        return await _generateWithCustom(prompt);
    }
  }

  /// Generate with OpenAI API
  Future<String> _generateWithOpenAI(String prompt) async {
    final response = await http.post(
      Uri.parse(_customEndpoint ?? 'https://api.openai.com/v1/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_apiKey',
      },
      body: jsonEncode({
        'model': _model,
        'messages': [
          {
            'role': 'system',
            'content': 'You are an expert SQL query generator. Generate ONLY the SQL query, no explanations.'
          },
          {'role': 'user', 'content': prompt}
        ],
        'temperature': 0.1,
        'max_tokens': 1000,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('OpenAI API error: ${response.statusCode} - ${response.body}');
    }

    final result = jsonDecode(response.body);
    final content = result['choices'][0]['message']['content'] as String;
    return _extractSQL(content);
  }

  /// Generate with Anthropic Claude API
  Future<String> _generateWithAnthropic(String prompt) async {
    final response = await http.post(
      Uri.parse(_customEndpoint ?? 'https://api.anthropic.com/v1/messages'),
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': _apiKey!,
        'anthropic-version': '2023-06-01',
      },
      body: jsonEncode({
        'model': _model,
        'max_tokens': 1000,
        'messages': [
          {
            'role': 'user',
            'content': 'You are an expert SQL query generator. Generate ONLY the SQL query, no explanations.\n\n$prompt'
          }
        ],
        'temperature': 0.1,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Anthropic API error: ${response.statusCode} - ${response.body}');
    }

    final result = jsonDecode(response.body);
    final content = result['content'][0]['text'] as String;
    return _extractSQL(content);
  }

  /// Generate with Google Gemini API
  Future<String> _generateWithGoogle(String prompt) async {
    final response = await http.post(
      Uri.parse(_customEndpoint ?? 'https://generativelanguage.googleapis.com/v1/models/$_model:generateContent?key=$_apiKey'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': 'You are an expert SQL query generator. Generate ONLY the SQL query, no explanations.\n\n$prompt'}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.1,
          'maxOutputTokens': 1000,
        },
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Google API error: ${response.statusCode} - ${response.body}');
    }

    final result = jsonDecode(response.body);
    final content = result['candidates'][0]['content']['parts'][0]['text'] as String;
    return _extractSQL(content);
  }

  /// Generate with Groq API
  Future<String> _generateWithGroq(String prompt) async {
    final response = await http.post(
      Uri.parse(_customEndpoint ?? 'https://api.groq.com/openai/v1/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_apiKey',
      },
      body: jsonEncode({
        'model': _model,
        'messages': [
          {
            'role': 'system',
            'content': 'You are an expert SQL query generator. Generate ONLY the SQL query, no explanations.'
          },
          {'role': 'user', 'content': prompt}
        ],
        'temperature': 0.1,
        'max_tokens': 1000,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Groq API error: ${response.statusCode} - ${response.body}');
    }

    final result = jsonDecode(response.body);
    final content = result['choices'][0]['message']['content'] as String;
    return _extractSQL(content);
  }

  /// Generate with custom endpoint
  Future<String> _generateWithCustom(String prompt) async {
    if (_customEndpoint == null) {
      throw Exception('Custom endpoint not configured');
    }

    final response = await http.post(
      Uri.parse(_customEndpoint!),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_apiKey',
      },
      body: jsonEncode({
        'model': _model,
        'messages': [
          {
            'role': 'system',
            'content': 'You are an expert SQL query generator. Generate ONLY the SQL query, no explanations.'
          },
          {'role': 'user', 'content': prompt}
        ],
        'temperature': 0.1,
        'max_tokens': 1000,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Custom API error: ${response.statusCode} - ${response.body}');
    }

    final result = jsonDecode(response.body);
    final content = result['choices'][0]['message']['content'] as String;
    return _extractSQL(content);
  }

  /// Build prompt for SQL generation
  String _buildPrompt({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) {
    final buffer = StringBuffer();
    final now = DateTime.now();

    buffer.writeln('System time: ${now.toString()}');
    buffer.writeln('Today is: ${now.day}.${now.month}.${now.year}');
    buffer.writeln();

    buffer.writeln('Rules:');
    buffer.writeln('1. Generate ONLY SELECT queries');
    buffer.writeln('2. Use double quotes for column names with spaces');
    buffer.writeln('3. Use appropriate aggregations when needed');
    buffer.writeln('4. Use GROUP BY with aggregations');
    buffer.writeln('5. Return ONLY the SQL query, no explanations');
    buffer.writeln();

    buffer.writeln('Database Schema:');
    final tablesToUse = relevantTables ?? schema.tables.take(3).toList();

    for (final table in tablesToUse) {
      var columns = schema.tableColumns['${table.schema}.${table.name}'] ??
                    schema.tableColumns[table.name] ?? [];

      buffer.writeln('Table: ${table.name}');
      for (final col in columns) {
        final nullable = col.isNullable ? '' : ' [NOT NULL]';
        buffer.writeln('  - ${col.name}: ${col.formattedType}$nullable');
      }

      final tableKey = '${table.schema}.${table.name}';
      final columnValuesForTable = schema.columnValues[tableKey];
      if (columnValuesForTable != null && columnValuesForTable.isNotEmpty) {
        buffer.writeln('  Example values:');
        columnValuesForTable.forEach((colName, values) {
          if (values.isNotEmpty) {
            final valuesList = values.take(5).map((v) => '"$v"').join(', ');
            buffer.writeln('    $colName: [$valuesList]');
          }
        });
      }
      buffer.writeln();
    }

    buffer.writeln('Generate SQL for: "$naturalQuery"');
    return buffer.toString();
  }

  /// Extract SQL from response
  String _extractSQL(String text) {
    var sql = text.trim();

    final codeBlockRegex = RegExp(r'```(?:sql)?\s*([\s\S]*?)```', caseSensitive: false);
    final match = codeBlockRegex.firstMatch(sql);
    if (match != null) {
      sql = match.group(1)?.trim() ?? sql;
    }

    if (sql.toLowerCase().startsWith('select') && sql.toLowerCase().contains('select', 6)) {
      final firstSelect = sql.toLowerCase().indexOf('select');
      sql = sql.substring(firstSelect);
    }

    final semicolonIndex = sql.indexOf(';');
    if (semicolonIndex >= 0) {
      sql = sql.substring(0, semicolonIndex);
    }

    return sql.trim();
  }
}

/// Supported LLM providers
enum ApiProvider {
  openai,
  anthropic,
  google,
  groq,
  custom,
}

/// Provider configuration
class ProviderConfig {
  final ApiProvider provider;
  final String name;
  final String description;
  final List<String> models;
  final String? apiKeyUrl;

  const ProviderConfig({
    required this.provider,
    required this.name,
    required this.description,
    required this.models,
    this.apiKeyUrl,
  });

  static const List<ProviderConfig> providers = [
    ProviderConfig(
      provider: ApiProvider.openai,
      name: 'OpenAI',
      description: 'GPT-4, GPT-3.5 models',
      models: ['gpt-4o', 'gpt-4o-mini', 'gpt-4-turbo', 'gpt-3.5-turbo'],
      apiKeyUrl: 'https://platform.openai.com/api-keys',
    ),
    ProviderConfig(
      provider: ApiProvider.anthropic,
      name: 'Anthropic',
      description: 'Claude models',
      models: ['claude-3-5-sonnet-20241022', 'claude-3-opus-20240229', 'claude-3-haiku-20240307'],
      apiKeyUrl: 'https://console.anthropic.com/settings/keys',
    ),
    ProviderConfig(
      provider: ApiProvider.google,
      name: 'Google',
      description: 'Gemini models',
      models: ['gemini-1.5-pro', 'gemini-1.5-flash', 'gemini-pro'],
      apiKeyUrl: 'https://makersuite.google.com/app/apikey',
    ),
    ProviderConfig(
      provider: ApiProvider.groq,
      name: 'Groq',
      description: 'Fast inference (Llama, Mixtral)',
      models: ['llama-3.3-70b-versatile', 'llama-3.1-70b-versatile', 'mixtral-8x7b-32768'],
      apiKeyUrl: 'https://console.groq.com/keys',
    ),
    ProviderConfig(
      provider: ApiProvider.custom,
      name: 'Custom',
      description: 'Custom OpenAI-compatible endpoint',
      models: [],
    ),
  ];
}
