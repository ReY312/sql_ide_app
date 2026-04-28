import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/schema_provider.dart';
import '../services/supabase_helper.dart';

/// Widget for exploring database schema and available tables
class SchemaExplorer extends StatelessWidget {
  const SchemaExplorer({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          right: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.storage_outlined, color: Colors.grey.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Database Schema',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 18),
                      onPressed: () {
                        context.read<SchemaProvider>().refreshSchema();
                      },
                      tooltip: 'Refresh schema',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Consumer<SchemaProvider>(
                  builder: (context, provider, _) {
                    if (!provider.hasSchema) return const SizedBox.shrink();

                    final selectedCount = provider.selectedTableNames.length;
                    final totalCount = provider.schema!.tables.length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select tables for LLM analysis:',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '$selectedCount of $totalCount selected',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => provider.selectAllTables(),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('All', style: TextStyle(fontSize: 11)),
                            ),
                            TextButton(
                              onPressed: () => provider.deselectAllTables(),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('None', style: TextStyle(fontSize: 11)),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: Consumer<SchemaProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Loading schema...'),
                      ],
                    ),
                  );
                }

                if (provider.error != null) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 48,
                            color: Colors.red.shade300,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Failed to load schema',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red.shade700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            provider.error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => provider.refreshSchema(),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (!provider.hasSchema) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.storage_outlined,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No tables found',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => provider.loadSchema(),
                          child: const Text('Load Schema'),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: provider.schema!.tables.length,
                  itemBuilder: (context, index) {
                    final table = provider.schema!.tables[index];
                    final isSelected = provider.selectedTable?.name == table.name;
                    final isSelectedForLLM = provider.isTableSelectedForLLM(table.name);
                    final key = '${table.schema}.${table.name}';
                    final columns = provider.schema!.tableColumns[key] ?? [];

                    return _TableCard(
                      table: table,
                      columns: columns,
                      isSelected: isSelected,
                      isSelectedForLLM: isSelectedForLLM,
                      onTap: () => provider.selectTable(table),
                      onCheckboxChanged: (value) => provider.toggleTableSelection(table.name),
                    );
                  },
                );
              },
            ),
          ),

          // Connection info
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border(
                top: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF27C37A),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Connected to Supabase',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TableCard extends StatelessWidget {
  final TableInfo table;
  final List<ColumnInfo> columns;
  final bool isSelected;
  final bool isSelectedForLLM;
  final VoidCallback onTap;
  final ValueChanged<bool?> onCheckboxChanged;

  const _TableCard({
    required this.table,
    required this.columns,
    required this.isSelected,
    required this.isSelectedForLLM,
    required this.onTap,
    required this.onCheckboxChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: isSelected ? 2 : 0,
      color: isSelected ? const Color(0xFFE8F5E9) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isSelected
              ? const Color(0xFF27C37A)
              : Colors.grey.shade200,
        ),
      ),
      child: ExpansionTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: isSelectedForLLM,
              onChanged: onCheckboxChanged,
              activeColor: const Color(0xFF27C37A),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            Icon(
              Icons.table_chart_outlined,
              size: 20,
              color: isSelected ? const Color(0xFF27C37A) : Colors.grey.shade600,
            ),
          ],
        ),
        title: Text(
          table.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: isSelected ? const Color(0xFF1D1D1D) : Colors.grey.shade800,
          ),
        ),
        subtitle: Text(
          '${columns.length} columns',
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade500,
          ),
        ),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                ...columns.take(6).map((col) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Icon(
                        _getIconForType(col.dataType),
                        size: 14,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          col.name,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      Text(
                        col.formattedType,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                  ),
                )),
                if (columns.length > 6)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '+ ${columns.length - 6} more columns',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade400,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: onTap,
                    icon: const Icon(Icons.preview_outlined, size: 16),
                    label: const Text('Preview Data'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF27C37A),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _getIconForType(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('int')) return Icons.pin_outlined;
    if (lower.contains('float') || lower.contains('decimal') || lower.contains('numeric')) {
      return Icons.numbers_outlined;
    }
    if (lower.contains('date') || lower.contains('time')) return Icons.calendar_today_outlined;
    if (lower.contains('bool')) return Icons.toggle_on_outlined;
    if (lower.contains('text') || lower.contains('char')) return Icons.text_fields_outlined;
    return Icons.data_object_outlined;
  }
}

/// Preview panel for selected table data
class TableDataPreview extends StatelessWidget {
  const TableDataPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SchemaProvider>(
      builder: (context, provider, _) {
        if (provider.selectedTable == null) {
          return Container();
        }

        if (provider.sampleData.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: Column(
                  children: [
                    Text(
                      'No data in ${provider.selectedTable!.name}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text('This table appears to be empty.'),
                  ],
                ),
              ),
            ),
          );
        }

        return Card(
          margin: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.table_chart,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Preview: ${provider.selectedTable!.name}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${provider.sampleData.length} rows',
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: provider.sampleData.first.keys.map((key) {
                    return DataColumn(
                      label: Text(
                        key,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    );
                  }).toList(),
                  rows: provider.sampleData.take(5).map((row) {
                    return DataRow(
                      cells: row.values.map((value) {
                        return DataCell(
                          Text(
                            value?.toString() ?? 'null',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
