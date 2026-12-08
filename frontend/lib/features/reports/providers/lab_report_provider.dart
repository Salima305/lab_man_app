import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:frontend/features/reports/data/services/lab_report_service.dart';
import 'package:flutter_riverpod/legacy.dart';

final labReportServiceProvider = Provider<LabReportService>((ref) {
  return LabReportService();
});

final reportSearchProvider = StateProvider<String>((ref) => '');

final reportStatusProvider = StateProvider<String>((ref) => 'all');

/// The bill Reports was opened for from Billing ("View reports").
///
/// Used only to show the "Showing reports for ..." banner. It is `null` when
/// Reports was opened normally.
class BillReportFilter {
  const BillReportFilter({required this.billNumber, required this.patientName});

  final String billNumber;
  final String patientName;
}

final reportBillFilterProvider = StateProvider<BillReportFilter?>(
  (ref) => null,
);

/// Clears the Reports search box and status tab back to their defaults.
///
/// The filters are global providers, so they keep their values after you
/// leave the Reports screen. Menu links call this so Reports always opens
/// on "All" with an empty search. ("Open reports" on a bill sets its own
/// search instead.)
void resetReportFilters(WidgetRef ref) {
  ref.read(reportSearchProvider.notifier).state = '';
  ref.read(reportStatusProvider.notifier).state = 'all';
  ref.read(reportBillFilterProvider.notifier).state = null;
}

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
