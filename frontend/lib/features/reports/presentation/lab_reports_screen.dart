import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();

    ref.read(reportSearchProvider.notifier).state = '';
    ref.read(reportStatusProvider.notifier).state = 'all';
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
    final reportsAsync = ref.watch(labReportsProvider);
    final selectedStatus = ref.watch(reportStatusProvider);
    final searchQuery = ref.watch(reportSearchProvider);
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
                      onPressed: () => context.go('/bills'),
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

                return RefreshIndicator(
                  onRefresh: _refreshReports,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 1000;

                      if (!isWide) {
                        return ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount:
                              reports.length + (reportPage.hasNextPage ? 1 : 0),
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (index == reports.length) {
                              return _LoadMoreButton(
                                onPressed: () {
                                  ref
                                      .read(labReportsProvider.notifier)
                                      .loadNextPage();
                                },
                              );
                            }

                            final report = reports[index];

                            return _ReportCard(
                              report: report,
                              onTap: () => _openReport(report),
                            );
                          },
                        );
                      }

                      return GridView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 480,
                              mainAxisExtent: 190,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                            ),
                        itemCount:
                            reports.length + (reportPage.hasNextPage ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == reports.length) {
                            return _LoadMoreButton(
                              onPressed: () {
                                ref
                                    .read(labReportsProvider.notifier)
                                    .loadNextPage();
                              },
                            );
                          }

                          final report = reports[index];

                          return _ReportCard(
                            report: report,
                            onTap: () => _openReport(report),
                          );
                        },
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

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.onTap});

  final LabReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      report.testName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ReportStatusChip(status: report.status),
                ],
              ),
              const SizedBox(height: 12),
              _InfoRow(label: 'Patient', value: report.patientName),
              const SizedBox(height: 6),
              _InfoRow(label: 'Bill number', value: report.billNumber),
              const SizedBox(height: 6),
              _InfoRow(label: 'Patient ID', value: report.patientId),
              const Spacer(),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  report.isCompleted ? 'View report' : 'Enter results',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportStatusChip extends StatelessWidget {
  const _ReportStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final label = switch (status) {
      'completed' => 'Completed',
      'draft' => 'Draft',
      _ => 'Pending',
    };

    return Chip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      labelStyle: theme.textTheme.labelSmall,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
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
