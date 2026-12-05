class DashboardSummary {
  const DashboardSummary({
    required this.totalRevenue,
    required this.todayCollection,
    required this.periodRevenue,
    required this.periodBills,
    required this.revenueChart,
    required this.monthlyRevenueChart,
    required this.totalBills,
    required this.totalPatients,
    required this.pendingReports,
    required this.completedReports,
    required this.recentBills,
    required this.recentReports,
    required this.popularTests,
  });

  final double totalRevenue;
  final double todayCollection;
  final double periodRevenue;
  final int periodBills;
  final List<RevenueData> revenueChart;
  final List<RevenueData> monthlyRevenueChart;
  final int totalBills;
  final int totalPatients;
  final int pendingReports;
  final int completedReports;
  final List<DashboardBill> recentBills;
  final List<DashboardReport> recentReports;
  final List<PopularTest> popularTests;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      totalRevenue: _number(json['totalRevenue']),
      todayCollection: _number(json['todayCollection']),
      periodRevenue: _number(json['periodRevenue']),
      periodBills: _integer(json['periodBills']),
      revenueChart: _objects(json['revenueChart'])
          .map(RevenueData.fromJson)
          .toList(),
      monthlyRevenueChart: _objects(json['monthlyRevenueChart'])
          .map(RevenueData.fromJson)
          .toList(),
      totalBills: _integer(json['totalBills']),
      totalPatients: _integer(json['totalPatients']),
      pendingReports: _integer(json['pendingReports']),
      completedReports: _integer(json['completedReports']),
      recentBills: _objects(json['recentBills'])
          .map(DashboardBill.fromJson)
          .toList(),
      recentReports: _objects(json['recentReports'])
          .map(DashboardReport.fromJson)
          .toList(),
      popularTests: _objects(json['popularTests'])
          .map(PopularTest.fromJson)
          .toList(),
    );
  }

  static double _number(dynamic value) => value is num ? value.toDouble() : 0;

  static int _integer(dynamic value) => value is num ? value.toInt() : 0;

  static List<Map<String, dynamic>> _objects(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<Map<String, dynamic>>().toList();
  }
}

class RevenueData {
  const RevenueData({required this.date, required this.amount});

  final String date;
  final double amount;

  factory RevenueData.fromJson(Map<String, dynamic> json) {
    return RevenueData(
      date: json['date']?.toString() ?? '',
      amount: json['amount'] is num ? (json['amount'] as num).toDouble() : 0,
    );
  }
}

class DashboardBill {
  const DashboardBill({
    required this.billId,
    required this.patientName,
    required this.totalAmount,
    required this.createdAt,
  });

  final String billId;
  final String patientName;
  final double totalAmount;
  final DateTime? createdAt;

  factory DashboardBill.fromJson(Map<String, dynamic> json) {
    return DashboardBill(
      billId: json['billId']?.toString() ?? '',
      patientName: json['patientName']?.toString() ?? '',
      totalAmount: json['totalAmount'] is num
          ? (json['totalAmount'] as num).toDouble()
          : 0,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }
}

class DashboardReport {
  const DashboardReport({
    required this.testName,
    required this.patientName,
    required this.status,
  });

  final String testName;
  final String patientName;
  final String status;

  factory DashboardReport.fromJson(Map<String, dynamic> json) {
    return DashboardReport(
      testName: json['testName']?.toString() ?? '',
      patientName: json['patientName']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
    );
  }
}

class PopularTest {
  const PopularTest({
    required this.code,
    required this.name,
    required this.count,
  });

  final String code;
  final String name;
  final int count;

  factory PopularTest.fromJson(Map<String, dynamic> json) {
    return PopularTest(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      count: json['count'] is num ? (json['count'] as num).toInt() : 0,
    );
  }
}
