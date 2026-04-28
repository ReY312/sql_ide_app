import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;

/// Service for downloading and caching GGUF models
/// Handles platform-specific storage (IndexedDB for web, app documents for mobile/desktop)
class ModelCacheService {
  static final ModelCacheService _instance = ModelCacheService._internal();
  factory ModelCacheService() => _instance;
  ModelCacheService._internal();

  // Default model URLs (HuggingFace GGUF)
  static const Map<String, ModelInfo> defaultModels = {
    'tinyllama': ModelInfo(
      name: 'TinyLlama-1.1B-Chat-v1.0',
      fileName: 'tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf',
      url: 'https://huggingface.co/TinyLlama/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf',
      sizeMB: 637,
      description: '1.1B parameters, fastest inference',
    ),
    'phi-2': ModelInfo(
      name: 'Phi-2',
      fileName: 'phi-2.Q4_K_M.gguf',
      url: 'https://huggingface.co/TheBloke/phi-2-GGUF/resolve/main/phi-2.Q4_K_M.gguf',
      sizeMB: 1740,
      description: '2.7B parameters, better SQL generation',
    ),
    'gemma-2b': ModelInfo(
      name: 'Gemma 2B',
      fileName: 'gemma-2b-qat.Q4_K_M.gguf',
      url: 'https://huggingface.co/HuggingFaceH4/gemma-2b-it-qat/resolve/main/gemma-2b-qat.Q4_K_M.gguf',
      sizeMB: 1005,
      description: '2B parameters, balanced performance',
    ),
  };

  // Active downloads
  final Map<String, _DownloadTask> _activeDownloads = {};

  /// Check if a model is cached
  Future<bool> isModelCached(String modelName) async {
    final modelPath = await getModelPath(modelName);
    if (modelPath == null) return false;

    if (kIsWeb) {
      // For web, check via JS interop (simplified check)
      return false; // TODO: Implement IndexedDB check
    } else {
      return File(modelPath).existsSync();
    }
  }

  /// Get cached model path
  Future<String?> getModelPath(String modelName) async {
    if (!defaultModels.containsKey(modelName)) return null;

    final info = defaultModels[modelName]!;

    if (kIsWeb) {
      // Web: Use baseURL from llamadart
      return info.url;
    }

    final cacheDir = await _getCacheDirectory();
    final modelPath = path.join(cacheDir, info.fileName);

    if (File(modelPath).existsSync()) {
      return modelPath;
    }

    return null;
  }

  /// Download a model with progress reporting
  Future<void> downloadModel({
    required String modelName,
    void Function(double progress)? onProgress,
    void Function(String error)? onError,
  }) async {
    if (!defaultModels.containsKey(modelName)) {
      onError?.call('Unknown model: $modelName');
      return;
    }

    // Check if already cached
    if (await isModelCached(modelName)) {
      onProgress?.call(1.0);
      return;
    }

    // Check if already downloading
    if (_activeDownloads.containsKey(modelName)) {
      return;
    }

    final info = defaultModels[modelName]!;
    final task = _DownloadTask(modelName: modelName);
    _activeDownloads[modelName] = task;

    try {
      if (kIsWeb) {
        // Web: llamadart handles download internally via URL
        onProgress?.call(1.0);
      } else {
        // Mobile/Desktop: Download and save to cache
        final cacheDir = await _getCacheDirectory();
        final filePath = path.join(cacheDir, info.fileName);

        await _downloadFile(
          url: info.url,
          filePath: filePath,
          onProgress: (received, total) {
            final progress = received / total;
            onProgress?.call(progress);
            task.progress = progress;
          },
        );
      }

      _activeDownloads.remove(modelName);
      onProgress?.call(1.0);
    } catch (e) {
      _activeDownloads.remove(modelName);
      onError?.call(e.toString());
    }
  }

  /// Download file with progress
  Future<void> _downloadFile({
    required String url,
    required String filePath,
    void Function(int received, int total)? onProgress,
  }) async {
    final request = http.Request('GET', Uri.parse(url));
    final response = await http.Client().send(request);

    if (response.statusCode != 200) {
      throw Exception('Failed to download: ${response.statusCode}');
    }

    final total = response.contentLength ?? 0;
    final file = File(filePath);
    final sink = file.openWrite();

    int received = 0;

    await for (final chunk in response.stream) {
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, total);
    }

    await sink.close();
  }

  /// Get cache directory for platform
  Future<String> _getCacheDirectory() async {
    // Use app documents directory for models
    // In production, consider using path_provider package
    if (Platform.isIOS || Platform.isAndroid) {
      final dir = await _getAppDocumentsDirectory();
      final modelDir = path.join(dir, 'llm_models');
      await Directory(modelDir).create(recursive: true);
      return modelDir;
    } else {
      // Desktop
      final dir = await _getAppDocumentsDirectory();
      final modelDir = path.join(dir, 'llm_models');
      await Directory(modelDir).create(recursive: true);
      return modelDir;
    }
  }

  Future<String> _getAppDocumentsDirectory() async {
    // Simplified - in production use path_provider
    if (Platform.isIOS) {
      return '/Users/library/application support';
    } else if (Platform.isAndroid) {
      return '/data/data/com.example/app_flutter';
    } else {
      return '.';
    }
  }

  /// Get total cache size in bytes
  Future<int> getCacheSize() async {
    if (kIsWeb) return 0;

    final cacheDir = await _getCacheDirectory();
    final dir = Directory(cacheDir);

    if (!dir.existsSync()) return 0;

    int totalSize = 0;
    await for (final entity in dir.list(recursive: true)) {
      if (entity is File) {
        totalSize += entity.lengthSync();
      }
    }

    return totalSize;
  }

  /// List cached models
  Future<List<String>> getCachedModels() async {
    final cached = <String>[];

    for (final modelName in defaultModels.keys) {
      if (await isModelCached(modelName)) {
        cached.add(modelName);
      }
    }

    return cached;
  }

  /// Delete a cached model
  Future<void> deleteModel(String modelName) async {
    final modelPath = await getModelPath(modelName);
    if (modelPath == null) return;

    if (!kIsWeb && File(modelPath).existsSync()) {
      await File(modelPath).delete();
    }
  }

  /// Cancel an active download
  void cancelDownload(String modelName) {
    final task = _activeDownloads.remove(modelName);
    task?.cancellationToken.cancel();
  }

  /// Get model info
  ModelInfo? getModelInfo(String modelName) => defaultModels[modelName];

  /// Get all available model names
  List<String> get availableModels => defaultModels.keys.toList();
}

/// Model information
class ModelInfo {
  final String name;
  final String fileName;
  final String url;
  final int sizeMB;
  final String description;

  const ModelInfo({
    required this.name,
    required this.fileName,
    required this.url,
    required this.sizeMB,
    required this.description,
  });
}

class _DownloadTask {
  final String modelName;
  double progress = 0.0;
  final cancellationToken = _CancellationToken();

  _DownloadTask({required this.modelName});
}

class _CancellationToken {
  bool isCancelled = false;

  void cancel() {
    isCancelled = true;
  }
}