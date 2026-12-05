import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:frontend/features/reports/data/services/lab_report_service.dart';
import 'package:flutter_riverpod/legacy.dart';

final labReportServiceProvider = Provider<LabReportService>((ref) {
  return LabReportService();
});

final reportSearchProvider = StateProvider<String>((ref) => '');

final reportStatusProvider = StateProvider<String>((ref) => 'all');

final labReportsProvider =
    AsyncNotifierProvider<LabReportsNotifier, ReportPage>(
      LabReportsNotifier.new,
    );

class LabReportsNotifier extends AsyncNotifier<ReportPage> {
  static const int _pageSize = 10;

  bool _isLoadingMore = false;

  @override
  Future<ReportPage> build() {
    final search = ref.watch(reportSearchProvider);
    final status = ref.watch(reportStatusProvider);

    return ref
        .read(labReportServiceProvider)
        .getReports(page: 1, limit: _pageSize, search: search, status: status);
  }

  Future<void> loadNextPage() async {
    final currentPage = state.asData?.value;

    if (_isLoadingMore || currentPage == null || !currentPage.hasNextPage) {
      return;
    }

    _isLoadingMore = true;

    try {
      final search = ref.read(reportSearchProvider);
      final status = ref.read(reportStatusProvider);

      final nextPage = await ref
          .read(labReportServiceProvider)
          .getReports(
            page: currentPage.page + 1,
            limit: _pageSize,
            search: search,
            status: status,
          );

      final existingIds = currentPage.reports
          .map((report) => report.id)
          .toSet();

      final newReports = nextPage.reports
          .where((report) => !existingIds.contains(report.id))
          .toList();

      state = AsyncValue.data(
        ReportPage(
          reports: [...currentPage.reports, ...newReports],
          page: nextPage.page,
          limit: nextPage.limit,
          total: nextPage.total,
          totalPages: nextPage.totalPages,
        ),
      );
    } finally {
      _isLoadingMore = false;
    }
  }
}
