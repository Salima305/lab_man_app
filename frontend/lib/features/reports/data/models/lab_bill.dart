class LabBill {
  const LabBill({
    required this.id,
    required this.billId,
    required this.patientName,
    required this.patientPhone,
    required this.totalAmount,
    required this.createdAt,
  });

  /// MongoDB ObjectID used by the report initialization endpoint.
  final String id;

  /// Human-readable bill number shown to staff.
  final String billId;

  final String patientName;
  final String patientPhone;
  final double totalAmount;
  final DateTime? createdAt;

  factory LabBill.fromJson(Map<String, dynamic> json) {
    return LabBill(
      id: json['id']?.toString() ?? '',
      billId: json['billId']?.toString() ?? '',
      patientName: json['patientName']?.toString() ?? '',
      patientPhone: json['patientPhone']?.toString() ?? '',
      totalAmount: _toDouble(json['totalAmount']),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
