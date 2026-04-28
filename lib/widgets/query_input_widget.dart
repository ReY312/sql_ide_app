import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/query_provider.dart';
import '../providers/schema_provider.dart';
import '../providers/llm_provider.dart';

class QueryInputWidget extends StatefulWidget {
  const QueryInputWidget({super.key});

  @override
  State<QueryInputWidget> createState() => _QueryInputWidgetState();
}

class _QueryInputWidgetState extends State<QueryInputWidget> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _showRawSql = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _executeQuery() {
    final query = _controller.text.trim();
    if (query.isNotEmpty) {
      final schemaProvider = context.read<SchemaProvider>();
      final llmProvider = context.read<LLMProvider>();
      final queryProvider = context.read<QueryProvider>();

      if (_showRawSql) {
        queryProvider.executeRawSql(query, schemaProvider: schemaProvider);
      } else {
        queryProvider.executeNaturalQuery(
          query,
          schemaProvider,
          llmProvider: llmProvider,
        );
      }
      _focusNode.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<QueryProvider, SchemaProvider>(
      builder: (context, queryProvider, schemaProvider, _) {
        final isLoading = queryProvider.status == QueryStatus.loading;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mode toggle
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Natural Language'),
                  selected: !_showRawSql,
                  onSelected: (selected) {
                    if (selected) setState(() => _showRawSql = false);
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('SQL'),
                  selected: _showRawSql,
                  onSelected: (selected) {
                    if (selected) setState(() => _showRawSql = true);
                  },
                ),
                const Spacer(),
                if (schemaProvider.hasSchema)
                  Chip(
                    label: Text('${schemaProvider.schema!.tables.length} tables'),
                    backgroundColor: const Color(0xFFE8F5E9),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Input field
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      enabled: !isLoading,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: _showRawSql
                            ? 'Enter SQL query (SELECT only)...'
                            : 'Ask a question about your data...',
                        hintStyle: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 20,
                        ),
                      ),
                      onSubmitted: (_) => _executeQuery(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    margin: const EdgeInsets.only(right: 12),
                    child: ElevatedButton(
                      onPressed: isLoading ? null : _executeQuery,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF27C37A),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 20,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(Icons.play_arrow, size: 24),
                                SizedBox(width: 8),
                                Text(
                                  'Run',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),

            // SQL validation indicator - show only errors, not success messages
            if (_showRawSql && _controller.text.isNotEmpty)
              Consumer<QueryProvider>(
                builder: (context, provider, _) {
                  return FutureBuilder<ValidationResult>(
                    future: provider.validateQuery(
                      _controller.text,
                      context.read<SchemaProvider>(),
                    ),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return const SizedBox.shrink();

                      final result = snapshot.data!;

                      // Only show if there are actual errors or warnings
                      if (result.isValid && !result.hasWarnings) {
                        return const SizedBox.shrink();
                      }

                      return Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: result.isValid
                              ? Colors.orange.shade50
                              : Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ...result.errors.map((e) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.error_outline,
                                      color: Colors.red.shade700, size: 16),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(e,
                                        style: TextStyle(color: Colors.red.shade700)),
                                  ),
                                ],
                              ),
                            )),
                            ...result.warnings.map((w) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.warning_amber,
                                      color: Colors.orange.shade700, size: 16),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(w,
                                        style: TextStyle(color: Colors.orange.shade700)),
                                  ),
                                ],
                              ),
                            )),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
