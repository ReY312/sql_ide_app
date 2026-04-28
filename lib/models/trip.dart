class Trip {
  final int? id;
  final String city;
  final DateTime tripDate;
  final double fare;
  final String status;
  final String serviceType;

  Trip({
    this.id,
    required this.city,
    required this.tripDate,
    required this.fare,
    required this.status,
    required this.serviceType,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'city': city,
      'trip_date': tripDate.toIso8601String(),
      'fare': fare,
      'status': status,
      'service_type': serviceType,
    };
  }

  factory Trip.fromMap(Map<String, dynamic> map) {
    return Trip(
      id: map['id'] as int?,
      city: map['city'] as String,
      tripDate: DateTime.parse(map['trip_date'] as String),
      fare: (map['fare'] as num).toDouble(),
      status: map['status'] as String,
      serviceType: map['service_type'] as String,
    );
  }
}