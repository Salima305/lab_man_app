import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/features/dashboard/data/models/dashboard_summary.dart';

class DashboardService {
  /// Retrieves dashboard statistics for the selected date range.
  Future<DashboardSummary> getDashboard({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final response = await ApiClient.dio.get(
      '/admin/dashboard',
      queryParameters: {
        'startDate': _formatDate(startDate),
        'endDate': _formatDate(endDate),
      },
    );

    final responseData = response.data as Map<String, dynamic>;
    final data = responseData['data'] as Map<String, dynamic>;

    return DashboardSummary.fromJson(data);
  }

  /// Downloads the generated dashboard PDF as bytes.
  Future<Uint8List> downloadDashboardPdf({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final response = await ApiClient.dio.get<List<int>>(
      '/admin/dashboard/pdf',
      queryParameters: {
        'startDate': _formatDate(startDate),
        'endDate': _formatDate(endDate),
      },
      options: Options(responseType: ResponseType.bytes),
    );

    final pdfBytes = response.data;

    if (pdfBytes == null || pdfBytes.isEmpty) {
      throw Exception('The dashboard PDF is empty.');
    }

    return Uint8List.fromList(pdfBytes);
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }
}
