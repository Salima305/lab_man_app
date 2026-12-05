import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/dashboard/data/models/dashboard_summary.dart';
import 'package:frontend/features/dashboard/data/services/dashboard_service.dart';

final dashboardServiceProvider = Provider<DashboardService>((ref) {
  return DashboardService();
});

class DashboardDateRange {
  DashboardDateRange({required DateTime startDate, required DateTime endDate})
    : startDate = DateTime(startDate.year, startDate.month, startDate.day),
      endDate = DateTime(endDate.year, endDate.month, endDate.day);

  final DateTime startDate;
  final DateTime endDate;

  @override
  bool operator ==(Object other) {
    return other is DashboardDateRange &&
        other.startDate == startDate &&
        other.endDate == endDate;
  }

  @override
  int get hashCode => Object.hash(startDate, endDate);
}

final dashboardProvider =
    FutureProvider.family<DashboardSummary, DashboardDateRange>((
      ref,
      dateRange,
    ) {
      return ref
          .watch(dashboardServiceProvider)
          .getDashboard(
            startDate: dateRange.startDate,
            endDate: dateRange.endDate,
          );
    });
