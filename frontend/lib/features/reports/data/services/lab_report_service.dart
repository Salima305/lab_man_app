import 'package:dio/dio.dart';
import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/features/reports/data/models/lab_report.dart';

class ReportPage {
  const ReportPage({
    required this.reports,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  final List<LabReport> reports;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  bool get hasNextPage => page < totalPages;

  factory ReportPage.fromJson(Map<String, dynamic> json) {
    final reportsData = json['data'] as List<dynamic>? ?? [];
    final pagination = json['pagination'] as Map<String, dynamic>? ?? {};

    return ReportPage(
      reports: reportsData
          .whereType<Map<String, dynamic>>()
          .map(LabReport.fromJson)
          .toList(),
      page: (pagination['page'] as num?)?.toInt() ?? 1,
      limit: (pagination['limit'] as num?)?.toInt() ?? 10,
      total: (pagination['total'] as num?)?.toInt() ?? 0,
      totalPages: (pagination['totalPages'] as num?)?.toInt() ?? 0,
    );
  }
}

class LabReportService {
  final Dio _dio = ApiClient.dio;

  /// Fetches one page of laboratory reports.

  Future<ReportPage> getReports({
    int page = 1,
    int limit = 10,
    String search = '',
    String status = '',
  }) async {
    final response = await _dio.get(
      '/reports',
      queryParameters: {
        'page': page,
        'limit': limit,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (status.isNotEmpty && status != 'all') 'status': status,
      },
    );

    final responseData = response.data as Map<String, dynamic>;

    return ReportPage.fromJson(responseData);
  }

  /// Fetches one report by its ID.
  Future<LabReport> getReportById(String reportId) async {
    final response = await _dio.get('/reports/$reportId');

    final responseData = response.data as Map<String, dynamic>;
    final reportData = responseData['data'] as Map<String, dynamic>;

    return LabReport.fromJson(reportData);
  }

  /// Creates any missing reports for a bill.
  Future<List<LabReport>> initializeReports(String billId) async {
    final response = await _dio.post('/bills/$billId/reports/initialize');

    final responseData = response.data as Map<String, dynamic>;
    final reportsData = responseData['data'] as List<dynamic>? ?? [];

    return reportsData
        .whereType<Map<String, dynamic>>()
        .map(LabReport.fromJson)
        .toList();
  }

  /// Saves a draft or completes a report.
  Future<LabReport> updateReport({
    required String reportId,
    required List<Map<String, dynamic>> parameters,
    required String remarks,
    required String status,
  }) async {
    final response = await _dio.patch(
      '/reports/$reportId',
      data: {'parameters': parameters, 'remarks': remarks, 'status': status},
    );

    final responseData = response.data as Map<String, dynamic>;
    final reportData = responseData['data'] as Map<String, dynamic>;

    return LabReport.fromJson(reportData);
  }

  /// Generates a secure, time-limited patient download link.
  Future<String> createReportDownloadLink(String reportId) async {
    final response = await _dio.post('/reports/$reportId/download-link');

    final responseData = response.data as Map<String, dynamic>;
    final data = responseData['data'] as Map<String, dynamic>;
    final downloadPath = data['downloadPath'] as String;

    final apiUri = Uri.parse(ApiClient.baseUrl);
    final serverUri = apiUri.replace(path: '/', query: null, fragment: null);

    return serverUri.resolve(downloadPath).toString();
  }
}
