import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ResultsWidget extends StatelessWidget {
  final List<Map<String, dynamic>> results;

  const ResultsWidget({super.key, required this.results});

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text(
            'No results found',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey,
            ),
          ),
        ),
      );
    }

    final columns = results.first.keys.toList();
    final numberFormat = NumberFormat('#,##0.00', 'ru_RU');
    final dateFormat = DateFormat('dd.MM.yyyy');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Color(0xFF27C37A),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.table_chart, color: Colors.white),
                const SizedBox(width: 12),
                Text(
                  'Results (${results.length} rows)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(
                const Color(0xFFF5F5F5),
              ),
              columns: columns.map((col) {
                return DataColumn(
                  label: Text(
                    _formatColumnName(col),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                );
              }).toList(),
              rows: results.map((row) {
                return DataRow(
                  cells: columns.map((col) {
                    final value = row[col];
                    return DataCell(
                      Text(
                        _formatValue(value, dateFormat, numberFormat),
                        style: const TextStyle(fontSize: 14),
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
  }

  String _formatColumnName(String name) {
    return name
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isNotEmpty
            ? '${word[0].toUpperCase()}${word.substring(1)}'
            : '')
        .join(' ');
  }

  String _formatValue(dynamic value, DateFormat dateFormat, NumberFormat numberFormat) {
    if (value == null) return '—';
    if (value is num) return numberFormat.format(value);
    if (value is DateTime) return dateFormat.format(value);
    return value.toString();
  }
}