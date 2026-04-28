import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/llm_provider.dart';
import '../providers/schema_provider.dart';
import '../services/local_llm_service.dart';
import '../services/api_llm_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Configuration panel for LLM settings (Local and API)
class LLMConfigPanel extends StatelessWidget {
  const LLMConfigPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<LLMProvider, SchemaProvider>(
      builder: (context, llmProvider, schemaProvider, _) {
        return Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Icon(
                      Icons.memory,
                      color: llmProvider.isLLMReady
                          ? const Color(0xFF27C37A)
                          : Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'LLM Configuration',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const Spacer(),
                    if (llmProvider.isLLMReady)
                      Chip(
                        label: Text(llmProvider.backendName),
                        backgroundColor: const Color(0xFFE8F5E9),
                        side: BorderSide.none,
                      ),
                  ],
                ),

                const SizedBox(height: 16),

                // Mode selection
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Local LLM'),
                      icon: Icon(Icons.computer),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('API Provider'),
                      icon: Icon(Icons.cloud),
                    ),
                  ],
                  selected: {llmProvider.useApiMode},
                  onSelectionChanged: (Set<bool> selection) {
                    llmProvider.setUseApiMode(selection.first);
                  },
                ),

                const SizedBox(height: 16),

                // Show appropriate configuration based on mode
                if (llmProvider.useApiMode)
                  _ApiConfigSection(llmProvider: llmProvider)
                else
                  _LocalConfigSection(llmProvider: llmProvider),

                // Test generation (when ready)
                if (llmProvider.isLLMReady && schemaProvider.hasSchema) ...[
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    'Test Generation',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  _TestGenerationWidget(
                    llmProvider: llmProvider,
                    schemaProvider: schemaProvider,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// API Configuration Section
class _ApiConfigSection extends StatefulWidget {
  final LLMProvider llmProvider;

  const _ApiConfigSection({required this.llmProvider});

  @override
  State<_ApiConfigSection> createState() => _ApiConfigSectionState();
}

class _ApiConfigSectionState extends State<_ApiConfigSection> {
  final _apiKeyController = TextEditingController();
  final _customEndpointController = TextEditingController();
  ApiProvider _selectedProvider = ApiProvider.openai;
  String _selectedModel = 'gpt-4o-mini';
  bool _showApiKey = false;

  @override
  void initState() {
    super.initState();
    _apiKeyController.text = widget.llmProvider.apiKey ?? '';
    _customEndpointController.text = widget.llmProvider.customEndpoint ?? '';
    _selectedProvider = widget.llmProvider.selectedProvider;
    _selectedModel = widget.llmProvider.selectedApiModel;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _customEndpointController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final providerConfig = ProviderConfig.providers.firstWhere(
      (p) => p.provider == _selectedProvider,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Provider selection
        Text(
          'Select Provider',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),

        DropdownButtonFormField<ApiProvider>(
          value: _selectedProvider,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          isExpanded: true,
          items: ProviderConfig.providers.map((config) {
            return DropdownMenuItem(
              value: config.provider,
              child: Row(
                children: [
                  Icon(_getProviderIcon(config.provider), size: 20),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      '${config.name} - ${config.description}',
                      style: const TextStyle(fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _selectedProvider = value;
                final config = ProviderConfig.providers.firstWhere((p) => p.provider == value);
                if (config.models.isNotEmpty) {
                  _selectedModel = config.models.first;
                }
              });
            }
          },
        ),

        const SizedBox(height: 16),

        // API Key input
        Text(
          'API Key',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _apiKeyController,
          obscureText: !_showApiKey,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: 'Enter your API key',
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(_showApiKey ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _showApiKey = !_showApiKey),
                ),
                if (providerConfig.apiKeyUrl != null)
                  IconButton(
                    icon: const Icon(Icons.open_in_new),
                    onPressed: () => _launchUrl(providerConfig.apiKeyUrl!),
                    tooltip: 'Get API Key',
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Custom endpoint (for custom provider)
        if (_selectedProvider == ApiProvider.custom) ...[
          Text(
            'Custom Endpoint',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _customEndpointController,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'https://api.example.com/v1/chat/completions',
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Save button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _apiKeyController.text.isEmpty
                ? null
                : () {
                    widget.llmProvider.configureApiService(
                      apiKey: _apiKeyController.text,
                      provider: _selectedProvider,
                      customEndpoint: _customEndpointController.text.isEmpty
                          ? null
                          : _customEndpointController.text,
                      model: _selectedModel,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('API configuration saved')),
                    );
                  },
            icon: const Icon(Icons.save),
            label: const Text('Save Configuration'),
          ),
        ),

        // Info box
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your API key is stored locally and never shared.',
                  style: TextStyle(color: Colors.blue.shade900, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  IconData _getProviderIcon(ApiProvider provider) {
    switch (provider) {
      case ApiProvider.openai:
        return Icons.auto_awesome;
      case ApiProvider.anthropic:
        return Icons.psychology;
      case ApiProvider.google:
        return Icons.search;
      case ApiProvider.groq:
        return Icons.speed;
      case ApiProvider.custom:
        return Icons.settings_ethernet;
    }
  }

  void _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}

/// Local LLM Configuration Section
class _LocalConfigSection extends StatelessWidget {
  final LLMProvider llmProvider;

  const _LocalConfigSection({required this.llmProvider});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Enable/Disable toggle
        SwitchListTile(
          title: const Text('Use Local LLM for SQL Generation'),
          subtitle: const Text(
            'Generate SQL using AI model running locally (privacy-first, no external APIs)',
          ),
          value: llmProvider.useLocalLLM,
          onChanged: (value) => llmProvider.setUseLocalLLM(value),
        ),

        // Configuration section (when enabled)
        if (llmProvider.useLocalLLM) ...[
          const Divider(),
          const SizedBox(height: 8),

          // Status indicator
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: llmProvider.isLLMReady
                  ? const Color(0xFFE8F5E9)
                  : Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  llmProvider.isLLMReady
                      ? Icons.check_circle
                      : Icons.pending,
                  color: llmProvider.isLLMReady
                      ? Colors.green.shade700
                      : Colors.orange.shade700,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    llmProvider.isLLMReady
                        ? 'Local LLM is ready (${llmProvider.backend})'
                        : 'Local LLM not initialized. Configure below.',
                    style: TextStyle(
                      color: llmProvider.isLLMReady
                          ? Colors.green.shade900
                          : Colors.orange.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Model selection
          Text(
            'Select Model',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),

          const SizedBox(height: 8),

          // Recommended models
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: LocalLLMConfig.recommendedModels.map((model) {
              final modelName = model['name'] as String;
              final isSelected = llmProvider.selectedModel == modelName;

              return ChoiceChip(
                label: Text(modelName),
                selected: isSelected,
                onSelected: (_) => llmProvider.selectModel(modelName),
                selectedColor: const Color(0xFF27C37A),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : null,
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          // Model info
          if (llmProvider.selectedModel.isNotEmpty)
            Builder(builder: (context) {
              final model = LocalLLMConfig.recommendedModels.firstWhere(
                (m) => m['name'] == llmProvider.selectedModel,
                orElse: () => {
                  'name': llmProvider.selectedModel,
                  'description': 'Custom model',
                  'bestFor': 'General use',
                },
              );

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      model['description'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Best for: ${model['bestFor']}',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 16),

          // Initialize button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: llmProvider.isLoading
                  ? null
                  : () => llmProvider.initializeLLM(),
              icon: llmProvider.isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow),
              label: Text(
                llmProvider.isLLMReady
                    ? 'Reinitialize LLM'
                    : 'Initialize Local LLM',
              ),
            ),
          ),

          // Error display
          if (llmProvider.error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      llmProvider.error!,
                      style: TextStyle(color: Colors.red.shade700),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Setup instructions
          const SizedBox(height: 16),
          ExpansionTile(
            title: const Text('Setup Instructions'),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.grey.shade50,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Option 1: Using Ollama (Recommended)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '1. Install Ollama from ollama.com\n'
                      '2. Run: ollama pull tinyllama\n'
                      '3. Make sure Ollama is running\n'
                      '4. Click "Initialize Local LLM" above',
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Option 2: Using ONNX (Advanced)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Download a quantized ONNX model and place it in assets/models/',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Widget for testing SQL generation
class _TestGenerationWidget extends StatefulWidget {
  final LLMProvider llmProvider;
  final SchemaProvider schemaProvider;

  const _TestGenerationWidget({
    required this.llmProvider,
    required this.schemaProvider,
  });

  @override
  State<_TestGenerationWidget> createState() => _TestGenerationWidgetState();
}

class _TestGenerationWidgetState extends State<_TestGenerationWidget> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _controller,
          decoration: InputDecoration(
            hintText: 'Enter a test question...',
            suffixIcon: IconButton(
              icon: const Icon(Icons.send),
              onPressed: widget.llmProvider.isGenerating
                  ? null
                  : () async {
                      if (_controller.text.isEmpty) return;

                      final llmService = LocalLLMService();
                      if (!llmService.isInitialized) {
                        await llmService.initialize();
                      }

                      await widget.llmProvider.generateSQL(
                        naturalQuery: _controller.text,
                        schema: widget.schemaProvider.schema!,
                        relevantTables: widget.schemaProvider.schema!.tables.take(2).toList(),
                      );
                    },
            ),
          ),
        ),

        if (widget.llmProvider.isGenerating)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 8),
                  Text('Generating SQL...'),
                ],
              ),
            ),
          ),

        if (widget.llmProvider.generatedSQL.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade900,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Generated SQL:',
                      style: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 12,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 16),
                      color: Colors.grey.shade400,
                      onPressed: () {
                        // Copy to clipboard
                      },
                    ),
                  ],
                ),
                Text(
                  widget.llmProvider.generatedSQL,
                  style: const TextStyle(
                    color: Colors.green,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Floating action button to toggle LLM panel
class LLMConfigFAB extends StatelessWidget {
  const LLMConfigFAB({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LLMProvider>(
      builder: (context, llmProvider, _) {
        return FloatingActionButton.extended(
          onPressed: () => llmProvider.toggleLLMConfig(),
          icon: Icon(
            llmProvider.isLLMReady ? Icons.memory : Icons.cloud_off,
            color: llmProvider.isLLMReady ? Colors.white : Colors.orange,
          ),
          label: Text(
            llmProvider.isLLMReady ? 'Local LLM Ready' : 'Configure LLM',
          ),
          backgroundColor: llmProvider.isLLMReady
              ? const Color(0xFF27C37A)
              : Colors.grey.shade800,
        );
      },
    );
  }
}
