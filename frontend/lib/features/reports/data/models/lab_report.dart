class LabReport {
  const LabReport({
    required this.id,
    required this.billId,
    required this.patientId,
    required this.testId,
    required this.billNumber,
    required this.patientName,
    required this.testName,
    required this.parameters,
    required this.remarks,
    required this.status,
  });

  final String id;
  final String billId;
  final String patientId;
  final String testId;
  final String billNumber;
  final String patientName;
  final String testName;
  final List<ReportParameter> parameters;
  final String remarks;
  final String status;

  bool get isCompleted => status == 'completed';

  bool get isPending => status == 'pending';

  factory LabReport.fromJson(Map<String, dynamic> json) {
    final rawParameters = json['parameters'] as List<dynamic>? ?? [];

    return LabReport(
      id: json['id']?.toString() ?? '',
      billId: json['billId']?.toString() ?? '',
      patientId: json['patientId']?.toString() ?? '',
      testId: json['testId']?.toString() ?? '',
      billNumber: json['billNumber']?.toString() ?? '',
      patientName: json['patientName']?.toString() ?? '',
      testName: json['testName']?.toString() ?? '',
      parameters: rawParameters
          .whereType<Map<String, dynamic>>()
          .map(ReportParameter.fromJson)
          .toList(),
      remarks: json['remarks']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
    );
  }
}

class ReportParameter {
  const ReportParameter({
    required this.name,
    required this.value,
    required this.unit,
    required this.minNormal,
    required this.maxNormal,
    required this.flag,
  });

  final String name;

  // Null means the result has not been entered.
  // 0.0 is a valid laboratory result.
  final double? value;

  final String unit;
  final double minNormal;
  final double maxNormal;
  final String flag;

  factory ReportParameter.fromJson(Map<String, dynamic> json) {
    return ReportParameter(
      name: json['name']?.toString() ?? '',
      value: _toNullableDouble(json['value']),
      unit: json['unit']?.toString() ?? '',
      minNormal: _toDouble(json['minNormal']),
      maxNormal: _toDouble(json['maxNormal']),
      flag: json['flag']?.toString() ?? '',
    );
  }

  static double? _toNullableDouble(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
