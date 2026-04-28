import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'dart:math';

class ChartWidget extends StatelessWidget {
  final List<Map<String, dynamic>> results;
  final ChartType chartType;

  const ChartWidget({
    super.key,
    required this.results,
    required this.chartType,
  });

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) return const SizedBox.shrink();

    final allColumns = results.first.keys.toList();
    final xKey = allColumns[0]; // X axis

    // Find all numeric columns, skipping the first one (X)
    final yKeys = allColumns.sublist(1).where((key) {
      return results.first[key] is num ||
          double.tryParse(results.first[key].toString()) != null;
    }).toList();

    if (yKeys.isEmpty) return const SizedBox.shrink();

    final numberFormat = NumberFormat('#,##0', 'en_US');

    List<BarChartGroupData> barGroups = [];
    double maxY = 0;

    // Find maximum value for all columns
    for (var row in results) {
      for (var key in yKeys) {
        final val = _parseNumber(row[key]);
        if (val > maxY) maxY = val;
      }
    }

    // For bar chart, take only the first numeric column
    if (chartType == ChartType.bar) {
      final yKey = yKeys.first;
      for (int i = 0; i < results.length; i++) {
        final row = results[i];
        final yValue = _parseNumber(row[yKey]);

        barGroups.add(
          BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: yValue,
                color: const Color(0xFF27C37A),
                width: 40,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  topRight: Radius.circular(8),
                ),
              ),
            ],
          ),
        );
      }
    }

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
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF27C37A).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  chartType == ChartType.bar
                      ? Icons.bar_chart
                      : Icons.show_chart,
                  color: const Color(0xFF27C37A),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                chartType == ChartType.bar
                    ? 'Bar Chart'
                    : 'Line Chart',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          SizedBox(
            height: 300,
            child: chartType == ChartType.bar
                ? _buildBarChart(barGroups, xKey, maxY, numberFormat)
                : _buildLineChart(yKeys, xKey, maxY, numberFormat),
          ),
          const SizedBox(height: 16),
          _buildLegend(yKeys),
        ],
      ),
    );
  }

  Widget _buildBarChart(
    List<BarChartGroupData> barGroups,
    String xKey,
    double maxY,
    NumberFormat numberFormat,
  ) {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY * 1.2,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final xLabel = _getXLabel(results[groupIndex][xKey]);
              return BarTooltipItem(
                '$xLabel\n',
                const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
                children: [
                  TextSpan(
                    text: numberFormat.format(rod.toY),
                    style: const TextStyle(
                      color: Color(0xFF27C37A),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= 0 && index < results.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _getXLabel(results[index][xKey]),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
              reservedSize: 40,
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 60,
              interval: _calculateNiceInterval(maxY * 1.2),
              getTitlesWidget: (value, meta) {
                return Text(
                  numberFormat.format(value),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                );
              },
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: _calculateNiceInterval(maxY * 1.2),
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.shade200,
              strokeWidth: 1,
            );
          },
        ),
        barGroups: barGroups,
      ),
    );
  }

  Widget _buildLineChart(
    List<String> yKeys,
    String xKey,
    double maxY,
    NumberFormat numberFormat,
  ) {
    // Colors for different lines
    final List<Color> colors = [
      const Color(0xFF27C37A),
      Colors.blue,
      Colors.orange,
      Colors.red,
      Colors.purple,
      Colors.teal,
    ];

    return LineChart(
      LineChartData(
        maxY: maxY * 1.2,
        lineTouchData: LineTouchData(
          enabled: true,
          touchTooltipData: LineTouchTooltipData(
            tooltipPadding: const EdgeInsets.all(8),
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final index = spot.x.toInt();
                final xLabel = index < results.length
                    ? _getXLabel(results[index][xKey])
                    : '';
                return LineTooltipItem(
                  '$xLabel\n',
                  const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                  children: [
                    TextSpan(
                      text: numberFormat.format(spot.y),
                      style: TextStyle(
                        color: spot.bar.color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                );
              }).toList();
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: results.length > 10 ? 5 : 1,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= 0 && index < results.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _getXLabel(results[index][xKey]),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 60,
              interval: _calculateNiceInterval(maxY * 1.2),
              getTitlesWidget: (value, meta) {
                return Text(
                  numberFormat.format(value),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                );
              },
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: _calculateNiceInterval(maxY * 1.2),
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.shade200,
              strokeWidth: 1,
            );
          },
        ),
        lineBarsData: yKeys.asMap().entries.map((entry) {
          final index = entry.key;
          final key = entry.value;
          final color = colors[index % colors.length];

          return LineChartBarData(
            spots: results.asMap().entries.map((e) {
              return FlSpot(e.key.toDouble(), _parseNumber(e.value[key]));
            }).toList(),
            isCurved: true,
            color: color,
            barWidth: 4,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) =>
                  FlDotCirclePainter(
                radius: 4,
                color: Colors.white,
                strokeWidth: 2,
                strokeColor: color,
              ),
            ),
            belowBarData:
                BarAreaData(show: true, color: color.withOpacity(0.1)),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLegend(List<String> yKeys) {
    final List<Color> colors = [
      const Color(0xFF27C37A),
      Colors.blue,
      Colors.orange,
      Colors.red
    ];

    return Wrap(
      // Wrap is better than Row if there are many labels
      spacing: 16,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: yKeys.asMap().entries.map((entry) {
        return _LegendItem(
          color: colors[entry.key % colors.length],
          label: entry.value.replaceAll('_', ' '),
        );
      }).toList(),
    );
  }

  double _parseNumber(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  String _getXLabel(dynamic value) {
    if (value is DateTime) {
      return DateFormat('dd.MM', 'en_US').format(value);
    }

    // Keep string values as is (no translation needed)
    if (value is String) {
      return value;
    }

    return value.toString();
  }

  /// Calculate a "nice" interval for Y axis to avoid duplicate labels
  double _calculateNiceInterval(double maxValue) {
    if (maxValue == 0) return 1;

    // Target: 4-6 labels on Y axis
    final rawInterval = maxValue / 5;

    // Find the magnitude (power of 10)
    final magnitude = pow(10, (log(rawInterval) / ln10).floor()).toDouble();

    // Normalize to 1-10 range
    final normalized = rawInterval / magnitude;

    // Round to nice numbers: 1, 2, 5, 10
    double niceNormalized;
    if (normalized <= 1) {
      niceNormalized = 1;
    } else if (normalized <= 2) {
      niceNormalized = 2;
    } else if (normalized <= 5) {
      niceNormalized = 5;
    } else {
      niceNormalized = 10;
    }

    return niceNormalized * magnitude;
  }
}

enum ChartType { bar, line, none }

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}
