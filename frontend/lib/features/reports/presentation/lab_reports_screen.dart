import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/core/utils/display_format.dart';
import 'package:frontend/features/reports/data/models/lab_report.dart';
import 'package:frontend/features/reports/providers/lab_report_provider.dart';
import 'package:frontend/features/reports/presentation/lab_report_detail_screen.dart';

class LabReportsScreen extends ConsumerStatefulWidget {
  const LabReportsScreen({super.key});

  @override
  ConsumerState<LabReportsScreen> createState() => _LabReportsScreenState();
}

class _LabReportsScreenState extends ConsumerState<LabReportsScreen> {
  final TextEditingController _searchController = TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(reportSearchProvider);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();

    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;

      ref.read(reportSearchProvider.notifier).state = value.trim();
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    ref.read(reportSearchProvider.notifier).state = '';
    ref.read(reportBillFilterProvider.notifier).state = null;
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    resetReportFilters(ref);
  }

  void _selectStatus(String status) {
    ref.read(reportStatusProvider.notifier).state = status;
  }

  Future<void> _refreshReports() async {
    ref.invalidate(labReportsProvider);
    await ref.read(labReportsProvider.future);
  }

  Future<void> _openReport(LabReport report) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LabReportDetailScreen(reportId: report.id),
      ),
    );

    if (mounted) {
      ref.invalidate(labReportsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep the search box in sync when the search is changed from outside
    // this screen (for example, the menu clearing the filters while
    // Reports is already open).
    ref.listen<String>(reportSearchProvider, (previous, next) {
      if (_searchController.text.trim() != next) {
        _searchDebounce?.cancel();
        _searchController.text = next;
      }
    });

    final reportsAsync = ref.watch(labReportsProvider);
    final selectedStatus = ref.watch(reportStatusProvider);
    final searchQuery = ref.watch(reportSearchProvider);
    final billFilter = ref.watch(reportBillFilterProvider);

    // The banner shows only while the search still holds that bill number
    // (typing a different search hides it).
    final showBillBanner =
        billFilter != null && searchQuery == billFilter.billNumber;
    final theme = Theme.of(context);

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 550;

                final heading = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laboratory reports',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Enter, review, and complete laboratory results.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                );

                final actions = Wrap(
                  spacing: 8,
                  children: [
                    IconButton(
                      tooltip: 'Refresh reports',
                      onPressed: _refreshReports,
                      icon: const Icon(Icons.refresh),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/billing'),
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Bills'),
                    ),
                  ],
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [heading, const SizedBox(height: 12), actions],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: heading),
                    actions,
                  ],
                );
              },
            ),
          ),

          // Backend-powered search.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search patient, patient ID, bill, or test...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon:
                    searchQuery.isEmpty && _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: _clearSearch,
                        icon: const Icon(Icons.close),
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),

          if (showBillBanner)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: _BillFilterBanner(
                // Dart knows billFilter is not null here, because
                // showBillBanner is a final bool built from billFilter != null.
                filter: billFilter,
                onShowAll: _clearFilters,
              ),
            ),

          const SizedBox(height: 12),

          // Backend-powered status filters.
          SizedBox(
            height: 42,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                _StatusFilter(
                  label: 'All',
                  value: 'all',
                  selected: selectedStatus,
                  onSelected: _selectStatus,
                ),
                _StatusFilter(
                  label: 'Pending',
                  value: 'pending',
                  selected: selectedStatus,
                  onSelected: _selectStatus,
                ),
                _StatusFilter(
                  label: 'Draft',
                  value: 'draft',
                  selected: selectedStatus,
                  onSelected: _selectStatus,
                ),
                _StatusFilter(
                  label: 'Completed',
                  value: 'completed',
                  selected: selectedStatus,
                  onSelected: _selectStatus,
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          Expanded(
            child: reportsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => _ErrorView(
                message: 'Unable to load reports.',
                onRetry: _refreshReports,
              ),
              data: (reportPage) {
                final reports = reportPage.reports;

                // Empty results can mean either no reports exist
                // or the active search/filter has no matches.
                if (reports.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _refreshReports,
                    child: _EmptyReportsView(
                      hasFilters:
                          searchQuery.isNotEmpty || selectedStatus != 'all',
                      onClearFilters: _clearFilters,
                    ),
                  );
                }

                // One card per bill, listing that bill's tests. Reports for
                // the same bill used to appear as separate, near-identical
                // cards, which looked like duplicate bills.
                final groups = _groupByBill(reports);

                return RefreshIndicator(
                  onRefresh: _refreshReports,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 860;

                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        children: [
                          Text(
                            '${reportPage.total} '
                            '${reportPage.total == 1 ? 'report' : 'reports'}'
                            '  •  ${groups.length} '
                            '${groups.length == 1 ? 'bill' : 'bills'} shown',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (wide)
                            _ReportsTable(
                              groups: groups,
                              onOpenReport: _openReport,
                            )
                          else
                            for (final group in groups)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _BillReportsCard(
                                  reports: group,
                                  onOpenReport: _openReport,
                                ),
                              ),
                          if (reportPage.hasNextPage)
                            _LoadMoreButton(
                              onPressed: () {
                                ref
                                    .read(labReportsProvider.notifier)
                                    .loadNextPage();
                              },
                            ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Groups reports by bill, keeping the order the backend returned them in.
List<List<LabReport>> _groupByBill(List<LabReport> reports) {
  final groups = <String, List<LabReport>>{};

  for (final report in reports) {
    final key = report.billId.isNotEmpty ? report.billId : report.billNumber;
    groups.putIfAbsent(key, () => []).add(report);
  }

  return groups.values.toList();
}

/// "Showing reports for Das · Bill #F9242C   [Show all reports]"
class _BillFilterBanner extends StatelessWidget {
  const _BillFilterBanner({required this.filter, required this.onShowAll});

  final BillReportFilter filter;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final patient = filter.patientName.isEmpty
        ? 'this bill'
        : filter.patientName;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.filter_alt_outlined, color: scheme.onPrimaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
                children: [
                  const TextSpan(text: 'Showing reports for '),
                  TextSpan(
                    text: patient,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: '  •  Bill ${shortBillNumber(filter.billNumber)}',
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onShowAll,
            child: const Text('Show all reports'),
          ),
        ],
      ),
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({
    required this.label,
    required this.value,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final String value;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected == value,
        onSelected: (_) => onSelected(value),
      ),
    );
  }
}

class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.expand_more),
          label: const Text('Load More Reports'),
        ),
      ),
    );
  }
}

/// Desktop worklist: one table, patient shown once per bill.
class _ReportsTable extends StatelessWidget {
  const _ReportsTable({required this.groups, required this.onOpenReport});

  final List<List<LabReport>> groups;
  final ValueChanged<LabReport> onOpenReport;

  static const _statusWidth = 130.0;
  static const _actionWidth = 170.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headerStyle = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: theme.colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(flex: 4, child: Text('PATIENT & BILL', style: headerStyle)),
                Expanded(flex: 5, child: Text('TEST', style: headerStyle)),
                SizedBox(
                  width: _statusWidth,
                  child: Text('STATUS', style: headerStyle),
                ),
                SizedBox(
                  width: _actionWidth,
                  child: Text(
                    'ACTION',
                    style: headerStyle,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
          for (var g = 0; g < groups.length; g++) ...[
            if (g > 0) const Divider(height: 1),
            for (var i = 0; i < groups[g].length; i++)
              _ReportsTableRow(
                report: groups[g][i],
                group: groups[g],
                showPatient: i == 0,
                onOpen: () => onOpenReport(groups[g][i]),
              ),
          ],
        ],
      ),
    );
  }
}

class _ReportsTableRow extends StatelessWidget {
  const _ReportsTableRow({
    required this.report,
    required this.group,
    required this.showPatient,
    required this.onOpen,
  });

  final LabReport report;
  final List<LabReport> group;
  final bool showPatient;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: showPatient
                  ? _PatientCell(reports: group)
                  : const SizedBox.shrink(),
            ),
            Expanded(
              flex: 5,
              child: Text(
                report.testName.isEmpty ? 'Laboratory test' : report.testName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            SizedBox(
              width: _ReportsTable._statusWidth,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _ReportStatusChip(status: report.status),
              ),
            ),
            SizedBox(
              width: _ReportsTable._actionWidth,
              child: Align(
                alignment: Alignment.centerRight,
                child: _ReportActionButton(report: report, onPressed: onOpen),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar, patient name and "Bill #XXXX • 2 tests".
class _PatientCell extends StatelessWidget {
  const _PatientCell({required this.reports});

  final List<LabReport> reports;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = reports.first;
    final testLabel = reports.length == 1 ? 'test' : 'tests';

    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          child: Text(
            initialOf(first.patientName),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                first.patientName.isEmpty
                    ? 'Patient not available'
                    : first.patientName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Tooltip(
                // Full bill number on hover / long-press.
                message: first.billNumber,
                child: Text(
                  'Bill ${shortBillNumber(first.billNumber)}  •  '
                  '${reports.length} $testLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}

/// Phone layout: one card per bill with its tests listed inside.
class _BillReportsCard extends StatelessWidget {
  const _BillReportsCard({required this.reports, required this.onOpenReport});

  final List<LabReport> reports;
  final ValueChanged<LabReport> onOpenReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final completed = reports.where((report) => report.isCompleted).length;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Expanded(child: _PatientCell(reports: reports)),
                Text(
                  '$completed/${reports.length} done',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: completed == reports.length
                        ? AppColors.status(context, AppColors.normal)
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          for (var index = 0; index < reports.length; index++) ...[
            if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            InkWell(
              onTap: () => onOpenReport(reports[index]),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reports[index].testName.isEmpty
                                ? 'Laboratory test'
                                : reports[index].testName,
                            style: theme.textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 6),
                          _ReportStatusChip(status: reports[index].status),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ReportActionButton(
                      report: reports[index],
                      onPressed: () => onOpenReport(reports[index]),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Enter results" (filled) for open reports, "View report" for completed.
class _ReportActionButton extends StatelessWidget {
  const _ReportActionButton({required this.report, required this.onPressed});

  final LabReport report;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    const density = VisualDensity(horizontal: -1, vertical: -2);

    if (report.isCompleted) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          visualDensity: density,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.visibility_outlined, size: 18),
        label: const Text('View report'),
      );
    }

    return FilledButton.tonalIcon(
      style: FilledButton.styleFrom(
        visualDensity: density,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.edit_note, size: 18),
      label: Text(report.status == 'draft' ? 'Continue' : 'Enter results'),
    );
  }
}

/// Colour-coded status pill (pending = amber, draft = blue, completed = green).
class _ReportStatusChip extends StatelessWidget {
  const _ReportStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, baseColor, icon) = switch (status) {
      'completed' => ('Completed', AppColors.normal, Icons.check_circle),
      'draft' => ('Draft', AppColors.low, Icons.edit_outlined),
      _ => ('Pending', AppColors.pending, Icons.schedule),
    };
    final color = AppColors.status(context, baseColor);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyReportsView extends StatelessWidget {
  const _EmptyReportsView({
    required this.hasFilters,
    required this.onClearFilters,
  });

  final bool hasFilters;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 140),
        Icon(
          hasFilters ? Icons.search_off : Icons.description_outlined,
          size: 56,
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            hasFilters
                ? 'No matching reports found.'
                : 'No laboratory reports found.',
          ),
        ),
        if (hasFilters) ...[
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: onClearFilters,
              child: const Text('Clear filters'),
            ),
          ),
        ],
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
