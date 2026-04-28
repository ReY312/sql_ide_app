class SavedReport {
  final int? id;
  final String name;
  final String naturalQuery;
  final String sqlQuery;
  final DateTime createdAt;

  SavedReport({
    this.id,
    required this.name,
    required this.naturalQuery,
    required this.sqlQuery,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'natural_query': naturalQuery,
      'sql_query': sqlQuery,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory SavedReport.fromMap(Map<String, dynamic> map) {
    return SavedReport(
      id: map['id'] as int?,
      name: map['name'] as String,
      naturalQuery: map['natural_query'] as String,
      sqlQuery: map['sql_query'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}