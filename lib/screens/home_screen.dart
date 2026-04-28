import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/query_provider.dart';
import '../providers/saved_reports_provider.dart';
import '../providers/schema_provider.dart';
import '../widgets/query_input_widget.dart';
import '../widgets/results_widget.dart';
import '../widgets/saved_reports_sidebar.dart';
import '../widgets/chart_widget.dart';
import '../widgets/explanation_card.dart';
import '../widgets/schema_explorer.dart';
import '../widgets/llm_config_panel.dart';
import '../providers/llm_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Load schema and reports on startup
      context.read<SchemaProvider>().loadSchema();
      context.read<SavedReportsProvider>().loadReports();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1D1D1D),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF27C37A),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.bolt,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'SQL IDE',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF27C37A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Dynamic Schema',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.storage_outlined),
            onPressed: () {
              _showSchemaDialog(context);
            },
            tooltip: 'View schema',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              context.read<QueryProvider>().clearResults();
              context.read<SchemaProvider>().clearSelection();
            },
            tooltip: 'Clear results',
          ),
        ],
      ),
      body: Row(
        children: [
          const SchemaExplorer(),
          const SavedReportsSidebar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Schema info banner
                  Consumer<SchemaProvider>(
                    builder: (context, provider, _) {
                      if (!provider.hasSchema) return const SizedBox.shrink();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3F2FD),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFBBDEFB)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Connected to ${provider.schema!.tables.length} tables. '
                                'Type your question naturally - the app will find relevant tables automatically.',
                                style: TextStyle(color: Colors.blue.shade900),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const QueryInputWidget(),
                  const SizedBox(height: 24),

                  // Table preview if a table is selected
                  const TableDataPreview(),

                  const SizedBox(height: 24),
                  Consumer<QueryProvider>(
                    builder: (context, provider, _) {
                      if (provider.status == QueryStatus.success &&
                          provider.explanation.isNotEmpty) {
                        return Column(
                          children: [
                            ExplanationCard(
                              explanation: provider.explanation,
                              sqlQuery: provider.sqlQuery,
                            ),
                            const SizedBox(height: 24),
                          ],
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  Consumer<QueryProvider>(
                    builder: (context, provider, _) {
                      if (provider.status == QueryStatus.success &&
                          provider.results.isNotEmpty) {
                        final chartType = provider.getChartType();
                        if (chartType != ChartType.none) {
                          return Column(
                            children: [
                              // Chart type selector
                              Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.auto_graph, color: Color(0xFF27C37A)),
                                    const SizedBox(width: 12),
                                    const Text(
                                      'Chart Type:',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    _ChartTypeButton(
                                      icon: Icons.show_chart,
                                      label: 'Line',
                                      isSelected: chartType == ChartType.line,
                                      onTap: () => provider.setChartType(ChartType.line),
                                    ),
                                    const SizedBox(width: 8),
                                    _ChartTypeButton(
                                      icon: Icons.bar_chart,
                                      label: 'Bar',
                                      isSelected: chartType == ChartType.bar,
                                      onTap: () => provider.setChartType(ChartType.bar),
                                    ),
                                    const SizedBox(width: 8),
                                    _ChartTypeButton(
                                      icon: Icons.auto_awesome,
                                      label: 'Auto',
                                      isSelected: provider.userSelectedChartType == null,
                                      onTap: () => provider.setChartType(null),
                                    ),
                                  ],
                                ),
                              ),
                              ChartWidget(
                                results: provider.results,
                                chartType: chartType,
                              ),
                              const SizedBox(height: 24),
                            ],
                          );
                        }
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  Consumer<QueryProvider>(
                    builder: (context, provider, _) {
                      if (provider.status == QueryStatus.success) {
                        return ResultsWidget(results: provider.results);
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  Consumer<QueryProvider>(
                    builder: (context, provider, _) {
                      if (provider.status == QueryStatus.loading) {
                        return Container(
                          padding: const EdgeInsets.all(32),
                          child: const Column(
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 16),
                              Text('Analyzing query and fetching data...'),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  Consumer<QueryProvider>(
                    builder: (context, provider, _) {
                      if (provider.status == QueryStatus.error) {
                        final isSecurityError = provider.errorMessage.contains('⛔');
                        final bgColor = isSecurityError
                            ? Colors.orange.shade50
                            : Colors.red.shade50;
                        final borderColor = isSecurityError
                            ? Colors.orange.shade300
                            : Colors.red.shade200;
                        final iconColor = isSecurityError
                            ? Colors.orange.shade700
                            : Colors.red.shade700;
                        final textColor = isSecurityError
                            ? Colors.orange.shade900
                            : Colors.red.shade700;

                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: bgColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isSecurityError
                                    ? Icons.shield_outlined
                                    : Icons.error_outline,
                                color: iconColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  provider.errorMessage,
                                  style: TextStyle(color: textColor),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Consumer<LLMProvider>(
        builder: (context, llmProvider, _) {
          return FloatingActionButton.extended(
            onPressed: () => _showLLMConfigDialog(context),
            icon: Icon(
              llmProvider.isLLMReady ? Icons.memory : Icons.settings,
              color: Colors.white,
            ),
            label: Text(
              llmProvider.isLLMReady ? 'LLM Ready' : 'Configure LLM',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: llmProvider.isLLMReady
                ? const Color(0xFF27C37A)
                : Colors.grey.shade700,
          );
        },
      ),
    );
  }

  void _showLLMConfigDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
          child: const SingleChildScrollView(
            child: LLMConfigPanel(),
          ),
        ),
      ),
    );
  }

  void _showSchemaDialog(BuildContext context) {
    final schema = context.read<SchemaProvider>().schema;
    if (schema == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Database Schema'),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Available Tables:',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ...schema.tables.map((table) {
                  final key = '${table.schema}.${table.name}';
                  final columns = schema.tableColumns[key] ?? [];
                  return ExpansionTile(
                    title: Text(table.fullName),
                    subtitle: Text('${columns.length} columns'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 16, bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: columns.map((col) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                '• ${col.name}: ${col.formattedType}${col.isNullable ? "" : " (NOT NULL)"}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _ChartTypeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ChartTypeButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF27C37A) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF27C37A) : Colors.grey.shade300,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.white : Colors.grey.shade700,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
