import 'package:flutter/foundation.dart';
import 'package:llamadart/llamadart.dart';
import '../templates/sql_prompt_template.dart';
import 'llm_engine_registry.dart';
import 'model_cache_service.dart';
import 'supabase_helper.dart';

/// RunAnywhere Engine - WASM-based local LLM using llamadart
/// Works on iOS, Android, Web, and Desktop
class RunAnywhereEngine {
  static final RunAnywhereEngine _instance = RunAnywhereEngine._internal();
  factory RunAnywhereEngine() => _instance;
  RunAnywhereEngine._internal();

  final ModelCacheService _cacheService = ModelCacheService();

  // Llamadart engine
  LlamaEngine? _engine;
  ChatSession? _session;

  // State
  RunAnywhereStatus _status = RunAnywhereStatus.uninitialized;
  String? _error;
  String _currentModel = 'tinyllama';

  // Getters
  RunAnywhereStatus get status => _status;
  String? get error => _error;
  String get currentModel => _currentModel;
  bool get isReady => _status == RunAnywhereStatus.ready;

  /// Initialize the engine
  Future<void> initialize({
    String modelName = 'tinyllama',
    void Function(double progress)? onProgress,
  }) async {
    _status = RunAnywhereStatus.downloading;
    _error = null;

    try {
      // Download model if not cached
      final isCached = await _cacheService.isModelCached(modelName);
      if (!isCached) {
        await _cacheService.downloadModel(
          modelName: modelName,
          onProgress: onProgress,
        );
      }

      _status = RunAnywhereStatus.loading;
      onProgress?.call(0.5);

      // Get model path
      final modelPath = await _cacheService.getModelPath(modelName);

      if (kIsWeb) {
        // Web: Load model via URL
        await _initWeb(modelPath ?? modelName);
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        // iOS: Use Metal GPU
        await _initIOS();
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        // Android: WebGPU or CPU
        await _initAndroid();
      } else {
        // Desktop: Native WASM
        await _initDesktop(modelPath ?? modelName);
      }

      _status = RunAnywhereStatus.ready;
      _currentModel = modelName;
      onProgress?.call(1.0);
    } catch (e) {
      _status = RunAnywhereStatus.error;
      _error = 'Failed to initialize RunAnywhere: $e';
      debugPrint(_error);
    }
  }

  /// Web initialization (WASM)
  Future<void> _initWeb(String? modelUrl) async {
    try {
      final modelInfo = ModelCacheService.defaultModels[_currentModel];
      if (modelInfo == null) {
        throw Exception('Unknown model: $_currentModel');
      }

      final backend = LlamaBackend();
      _engine = LlamaEngine(backend);

      // Load model from URL or fallback to hosted
      await _engine!.loadModel(modelUrl ?? modelInfo.url);

      _session = ChatSession(_engine!);
    } catch (e) {
      throw Exception('Web initialization failed: $e');
    }
  }

  /// iOS initialization (Metal GPU)
  Future<void> _initIOS() async {
    try {
      final modelPath = await _cacheService.getModelPath(_currentModel);
      if (modelPath == null) {
        throw Exception('Model not found: $_currentModel');
      }

      final backend = LlamaBackend();
      _engine = LlamaEngine(backend);

      await _engine!.loadModel(modelPath);

      _session = ChatSession(_engine!);
    } catch (e) {
      throw Exception('iOS initialization failed: $e');
    }
  }

  /// Android initialization (WebGPU)
  Future<void> _initAndroid() async {
    try {
      final modelPath = await _cacheService.getModelPath(_currentModel);
      if (modelPath == null) {
        throw Exception('Model not found: $_currentModel');
      }

      final backend = LlamaBackend();
      _engine = LlamaEngine(backend);

      await _engine!.loadModel(modelPath);

      _session = ChatSession(_engine!);
    } catch (e) {
      throw Exception('Android initialization failed: $e');
    }
  }

  /// Desktop initialization (Native WASM)
  Future<void> _initDesktop(String modelPath) async {
    try {
      final backend = LlamaBackend();
      _engine = LlamaEngine(backend);

      await _engine!.loadModel(modelPath);

      _session = ChatSession(_engine!);
    } catch (e) {
      throw Exception('Desktop initialization failed: $e');
    }
  }

  /// Generate SQL from natural language query
  Future<SQLGenerationResult> generateSQL({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) async {
    if (!isReady || _engine == null) {
      throw Exception('RunAnywhere not initialized');
    }

    try {
      // Build prompt
      final prompt = SQLPromptTemplate.build(
        naturalQuery: naturalQuery,
        schema: schema,
        relevantTables: relevantTables,
      );

      // Run inference - collect all tokens
      final buffer = StringBuffer();

      if (_session != null) {
        // Use chat session with LlamaTextContent
        final contentParts = [LlamaTextContent(prompt)];
        await for (final chunk in _session!.create(contentParts)) {
          // Extract text from the first choice's delta content
          if (chunk.choices.isNotEmpty && chunk.choices.first.delta.content != null) {
            buffer.write(chunk.choices.first.delta.content);
          }
        }
      } else {
        // Use stateless inference
        await for (final token in _engine!.generate(prompt)) {
          buffer.write(token);
        }
      }

      final response = buffer.toString();

      // Extract SQL from response
      final sql = _extractSQL(response);

      return SQLGenerationResult(
        sql: sql,
        engineUsed: 'RunAnywhere ($_currentModel)',
        usedFallback: false,
      );
    } catch (e) {
      _error = 'Generation failed: $e';
      rethrow;
    }
  }

  /// Extract SQL from model output
  String _extractSQL(String text) {
    var sql = text.trim();

    // Remove markdown code blocks
    final codeBlockRegex = RegExp(r'```(?:sql)?\s*([\s\S]*?)```', caseSensitive: false);
    final match = codeBlockRegex.firstMatch(sql);
    if (match != null) {
      sql = match.group(1)?.trim() ?? sql;
    }

    // Find SELECT statement
    final selectIndex = sql.toLowerCase().indexOf('select');
    if (selectIndex >= 0) {
      sql = sql.substring(selectIndex);
    }

    // Remove everything after first semicolon (if exists)
    final semicolonIndex = sql.indexOf(';');
    if (semicolonIndex >= 0) {
      sql = sql.substring(0, semicolonIndex);
    }

    // Clean up trailing whitespace and newlines
    sql = sql.trim();

    return sql;
  }

  /// Check if engine is available (WASM supported)
  static Future<bool> isAvailable() async {
    return kIsWeb;
  }

  /// Dispose resources
  void dispose() {
    _engine?.dispose();
    _engine = null;
    _session = null;
    _status = RunAnywhereStatus.uninitialized;
  }

  /// Get model info
  ModelInfo? getModelInfo(String modelName) => _cacheService.getModelInfo(modelName);

  /// Get available models
  List<String> get availableModels => _cacheService.availableModels;
}