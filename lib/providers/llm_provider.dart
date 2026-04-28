import 'package:flutter/foundation.dart';
import '../services/local_llm_service.dart';
import '../services/api_llm_service.dart';
import '../services/supabase_helper.dart';
import '../services/llm_engine_registry.dart';
import '../services/model_cache_service.dart';

/// Provider for managing LLM state (Local and API-based)
class LLMProvider extends ChangeNotifier {
  final LocalLLMService _llmService = LocalLLMService();
  final ApiLLMService _apiService = ApiLLMService();

  bool _isLoading = false;
  bool _isGenerating = false;
  String? _error;
  String _generatedSQL = '';
  List<String> _availableModels = [];
  String _selectedModel = 'tinyllama';
  bool _useLocalLLM = false;
  bool _showLLMConfig = false;

  // API mode state
  bool _useApiMode = false;
  ApiProvider _selectedProvider = ApiProvider.openai;
  String? _apiKey;
  String _selectedApiModel = 'gpt-4o-mini';
  String? _customEndpoint;

  // RunAnywhere specific state
  RunAnywhereStatus _runAnywhereStatus = RunAnywhereStatus.uninitialized;
  double _downloadProgress = 0.0;
  String? _downloadError;

  // Getters
  bool get isLoading => _isLoading;
  bool get isGenerating => _isGenerating;
  String? get error => _error;
  String get generatedSQL => _generatedSQL;
  List<String> get availableModels => _availableModels;
  String get selectedModel => _selectedModel;
  bool get useLocalLLM => _useLocalLLM;
  bool get showLLMConfig => _showLLMConfig;
  bool get isLLMReady => _useApiMode ? _apiService.isConfigured : (_llmService.isInitialized || _runAnywhereStatus == RunAnywhereStatus.ready);
  String get backendName => _useApiMode ? 'API (${_selectedProvider.name})' : _llmService.backend;

  // API mode getters
  bool get useApiMode => _useApiMode;
  ApiProvider get selectedProvider => _selectedProvider;
  String? get apiKey => _apiKey;
  String get selectedApiModel => _selectedApiModel;
  String? get customEndpoint => _customEndpoint;

  // RunAnywhere getters
  RunAnywhereStatus get runAnywhereStatus => _runAnywhereStatus;
  double get downloadProgress => _downloadProgress;
  bool get isRunAnywhereReady => _runAnywhereStatus == RunAnywhereStatus.ready;
  bool get isRunAnywhereDownloading => _runAnywhereStatus == RunAnywhereStatus.downloading;
  bool get isRunAnywhereLoading => _runAnywhereStatus == RunAnywhereStatus.loading;
  String? get downloadError => _downloadError;
  String get backend => _llmService.backend;

  /// Set whether to use API mode
  void setUseApiMode(bool value) {
    _useApiMode = value;
    notifyListeners();
  }

  /// Configure API service
  void configureApiService({
    required String apiKey,
    required ApiProvider provider,
    String? customEndpoint,
    String? model,
  }) {
    _apiKey = apiKey;
    _selectedProvider = provider;
    _customEndpoint = customEndpoint;
    if (model != null) _selectedApiModel = model;

    _apiService.configure(
      apiKey: apiKey,
      provider: provider,
      customEndpoint: customEndpoint,
      model: _selectedApiModel,
    );

    _useApiMode = true;
    notifyListeners();
  }

  /// Select API model
  void selectApiModel(String model) {
    _selectedApiModel = model;
    if (_apiKey != null) {
      _apiService.configure(
        apiKey: _apiKey!,
        provider: _selectedProvider,
        customEndpoint: _customEndpoint,
        model: model,
      );
    }
    notifyListeners();
  }

  /// Toggle LLM configuration panel
  void toggleLLMConfig() {
    _showLLMConfig = !_showLLMConfig;
    notifyListeners();
  }

  /// Set whether to use local LLM
  void setUseLocalLLM(bool value) {
    _useLocalLLM = value;
    notifyListeners();
  }

  /// Select model
  void selectModel(String model) {
    _selectedModel = model;
    notifyListeners();
  }

  /// Initialize LLM service
  Future<void> initializeLLM({
    bool useOllama = true,
    String? ollamaUrl,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _llmService.initialize(
        useOllama: useOllama,
        ollamaUrl: ollamaUrl,
        ollamaModel: _selectedModel,
      );

      // Load available models
      if (useOllama) {
        _availableModels = await _llmService.getAvailableModels();
      }

      _useLocalLLM = true;
    } catch (e) {
      _error = e.toString();
      _useLocalLLM = false;
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Initialize RunAnywhere (WASM-based local LLM)
  Future<void> initializeRunAnywhere({
    String? modelName,
    void Function(double progress)? onProgress,
  }) async {
    if (modelName != null) {
      _selectedModel = modelName;
    }

    _isLoading = true;
    _downloadProgress = 0.0;
    _downloadError = null;
    _error = null;
    _runAnywhereStatus = RunAnywhereStatus.downloading;
    notifyListeners();

    try {
      await _llmService.initializeRunAnywhere(
        modelName: _selectedModel,
        onProgress: (progress) {
          _downloadProgress = progress;
          if (_runAnywhereStatus == RunAnywhereStatus.downloading && progress > 0.5) {
            _runAnywhereStatus = RunAnywhereStatus.loading;
          }
          notifyListeners();
          onProgress?.call(progress);
        },
      );

      _runAnywhereStatus = RunAnywhereStatus.ready;
      _useLocalLLM = true;
      _error = null;
    } catch (e) {
      _runAnywhereStatus = RunAnywhereStatus.error;
      _downloadError = e.toString();
      _error = 'RunAnywhere init failed: $e';
      _useLocalLLM = false;
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Generate SQL using local LLM or API (automatic selection)
  Future<String?> generateSQL({
    required String naturalQuery,
    required DatabaseSchema schema,
    List<TableInfo>? relevantTables,
  }) async {
    if (_useApiMode) {
      if (!_apiService.isConfigured) {
        _error = 'API service not configured';
        notifyListeners();
        return null;
      }
    } else {
      if (!_llmService.isInitialized && !isRunAnywhereReady) {
        _error = 'LLM not initialized';
        notifyListeners();
        return null;
      }
    }

    _isGenerating = true;
    _generatedSQL = '';
    _error = null;
    notifyListeners();

    try {
      final sql = _useApiMode
          ? await _apiService.generateSQL(
              naturalQuery: naturalQuery,
              schema: schema,
              relevantTables: relevantTables,
            )
          : await _llmService.generateSQL(
              naturalQuery: naturalQuery,
              schema: schema,
              relevantTables: relevantTables,
            );

      _generatedSQL = sql;
      _isGenerating = false;
      notifyListeners();

      return sql;
    } catch (e) {
      _error = 'Generation error: $e';
      _isGenerating = false;
      notifyListeners();
      return null;
    }
  }

  /// Pull a new model from Ollama
  Future<void> pullModel(String modelName) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _llmService.pullModel(modelName);
      _selectedModel = modelName;
      _availableModels = await _llmService.getAvailableModels();
    } catch (e) {
      _error = 'Failed to pull model: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Refresh available models
  Future<void> refreshModels() async {
    _isLoading = true;
    notifyListeners();

    try {
      _availableModels = await _llmService.getAvailableModels();
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Get available RunAnywhere models
  List<ModelInfo> getRunAnywhereModels() {
    return ModelCacheService.defaultModels.values.toList();
  }

  /// Get engine status
  Map<String, dynamic> getEngineStatus() {
    return _llmService.getEngineStatus();
  }

  /// Get active engine name
  String getActiveEngineName() {
    if (isRunAnywhereReady) return 'RunAnywhere ($_selectedModel)';
    if (_llmService.isUsingOllama) return 'Ollama';
    return 'Not configured';
  }

  /// Clear generated SQL
  void clear() {
    _generatedSQL = '';
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _llmService.dispose();
    super.dispose();
  }
}