import 'dart:math' as math;

import 'package:dio/dio.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/core/utils/display_format.dart';
import 'package:frontend/features/billing/presentation/billing_screen.dart';

import 'package:frontend/features/dashboard/data/models/dashboard_summary.dart';
import 'package:frontend/features/dashboard/providers/dashboard_provider.dart';
import 'package:frontend/features/reports/providers/lab_report_provider.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  late DashboardDateRange _dateRange;
  bool _isDownloading = false;

  /// Last loaded dashboard. Shown (dimmed) while a new date range loads, so
  /// the page does not blank out into a full-screen spinner on every switch.
  DashboardSummary? _lastData;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _dateRange = DashboardDateRange(startDate: today, endDate: today);
  }

  void _selectRange(DateTime start, DateTime end) {
    setState(() {
      _dateRange = DashboardDateRange(startDate: start, endDate: end);
    });
  }

  Future<void> _selectCustomRange() async {
    final today = DateTime.now();

    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: DateTimeRange(
        start: _dateRange.startDate,
        end: _dateRange.endDate,
      ),
    );

    if (!mounted || selected == null) return;

    _selectRange(selected.start, selected.end);
  }

  Future<void> _downloadPdf() async {
    if (_isDownloading) return;

    setState(() => _isDownloading = true);

    try {
      final pdfBytes = await ref
          .read(dashboardServiceProvider)
          .downloadDashboardPdf(
            startDate: _dateRange.startDate,
            endDate: _dateRange.endDate,
          );

      if (!mounted) return;

      final start = _formatDate(_dateRange.startDate);
      final end = _formatDate(_dateRange.endDate);

      final saved = await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'dashboard-summary-$start-to-$end.pdf',
      );
      if (!saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF could not be saved or shared.')),
        );
      }
    } catch (error) {
      if (!mounted) return;

      final message = error is DioException && error.response?.statusCode == 403
          ? 'This browser session no longer has Admin API access. Sign in as Admin in this tab, then try again.'
          : 'Unable to generate dashboard PDF: $error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  Future<void> _createBill() async {
    final created = await showCreateBillDialog(context);

    if (created == true && mounted) {
      ref.invalidate(dashboardProvider(_dateRange));
    }
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(dashboardProvider(_dateRange));

    final freshData = dashboard.asData?.value;
    if (freshData != null) {
      _lastData = freshData;
    }

    final isLoading = dashboard.isLoading;
    final shownData = freshData ?? (isLoading ? _lastData : null);

    final Widget body;
    if (shownData != null) {
      body = _DashboardContent(
        data: shownData,
        dateRange: _dateRange,
        isRefreshing: isLoading,
        onRangeSelected: _selectRange,
        onCustomRangeSelected: _selectCustomRange,
        onDownloadPdf: _downloadPdf,
        onCreateBill: _createBill,
        onViewReports: () {
          resetReportFilters(ref);
          context.go('/reports');
        },
        isDownloading: _isDownloading,
      );
    } else if (dashboard.hasError) {
      body = _DashboardError(
        onRetry: () {
          ref.invalidate(dashboardProvider(_dateRange));
        },
      );
    } else {
      // First load: show the page shape instead of an empty screen.
      body = const _DashboardSkeleton();
    }

    return RefreshIndicator(
      onRefresh: () async {
        final provider = dashboardProvider(_dateRange);
        ref.invalidate(provider);
        await ref.read(provider.future);
      },
      child: body,
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.dateRange,
    required this.isRefreshing,
    required this.onRangeSelected,
    required this.onCustomRangeSelected,
    required this.onDownloadPdf,
    required this.onCreateBill,
    required this.onViewReports,
    required this.isDownloading,
  });

  final DashboardSummary data;
  final DashboardDateRange dateRange;

  /// True while data for a newly selected date range is loading.
  final bool isRefreshing;
  final void Function(DateTime start, DateTime end) onRangeSelected;
  final VoidCallback onCustomRangeSelected;
  final VoidCallback onDownloadPdf;
  final VoidCallback onCreateBill;
  final VoidCallback onViewReports;
  final bool isDownloading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;
        final padding = wide ? 32.0 : 18.0;

        // Width available inside the ListView padding.
        final contentWidth = constraints.maxWidth - padding * 2;
        const gap = 14.0;

        double cardWidth(int columns) =>
            ((contentWidth - gap * (columns - 1)) / columns).floorToDouble();

        final overallColumns = contentWidth >= 1000
            ? 3
            : contentWidth >= 560
            ? 2
            : 1;
        final periodColumns = contentWidth >= 560 ? 2 : 1;

        final pdfButton = FilledButton.tonalIcon(
          onPressed: isDownloading ? null : onDownloadPdf,
          icon: isDownloading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.picture_as_pdf_outlined),
          label: Text(isDownloading ? 'Preparing PDF...' : 'Save / share PDF'),
        );

        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dashboard',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Laboratory activity and collections',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(padding),
          children: [
            if (contentWidth >= 600)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Expanded(child: heading), pdfButton],
              )
            else ...[
              heading,
              const SizedBox(height: 12),
              pdfButton,
            ],
            const SizedBox(height: 18),

            // Quick actions near the top, where they are easy to find.
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: onCreateBill,
                  icon: const Icon(Icons.add_card_outlined),
                  label: const Text('Create bill'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/billing'),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('View bills'),
                ),
                OutlinedButton.icon(
                  onPressed: onViewReports,
                  icon: const Icon(Icons.biotech_outlined),
                  label: const Text('View reports'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/admin/tests'),
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Test catalogue'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/admin/staff'),
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Invite staff'),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ---- Selected period: everything here follows the date range.
            _SectionHeader(
              title: 'Selected period',
              subtitle: formatDateRange(dateRange.startDate, dateRange.endDate),
              trailing: isRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
            ),
            const SizedBox(height: 12),
            _DashboardDateFilter(
              dateRange: dateRange,
              onRangeSelected: onRangeSelected,
              onCustomRangeSelected: onCustomRangeSelected,
            ),
            const SizedBox(height: 14),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: isRefreshing ? 0.5 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      _MetricCard(
                        width: cardWidth(periodColumns),
                        label: 'Revenue in this period',
                        value: _money(data.periodRevenue),
                        icon: Icons.trending_up,
                        emphasised: true,
                      ),
                      _MetricCard(
                        width: cardWidth(periodColumns),
                        label: 'Bills in this period',
                        value: '${data.periodBills}',
                        icon: Icons.receipt_outlined,
                        emphasised: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: gap),
                  _RevenueChart(
                    dailyRevenue: data.revenueChart,
                    monthlyRevenue: data.monthlyRevenueChart,
                    totalRevenue: data.periodRevenue,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // ---- Overall: these numbers are all-time and do not change
            // with the date range (they come from all-time backend totals).
            const _SectionHeader(
              title: 'Overall',
              subtitle: 'All-time totals. Not affected by the date range.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _MetricCard(
                  width: cardWidth(overallColumns),
                  label: 'Total revenue',
                  value: _money(data.totalRevenue),
                  icon: Icons.account_balance_wallet_outlined,
                ),
                _MetricCard(
                  width: cardWidth(overallColumns),
                  label: "Today's collection",
                  value: _money(data.todayCollection),
                  icon: Icons.payments_outlined,
                ),
                _MetricCard(
                  width: cardWidth(overallColumns),
                  label: 'Total bills',
                  value: '${data.totalBills}',
                  icon: Icons.receipt_long_outlined,
                ),
                _MetricCard(
                  width: cardWidth(overallColumns),
                  label: 'Patients',
                  value: '${data.totalPatients}',
                  icon: Icons.people_outline,
                ),
                _MetricCard(
                  width: cardWidth(overallColumns),
                  label: 'Pending reports',
                  value: '${data.pendingReports}',
                  icon: Icons.pending_actions_outlined,
                ),
                _MetricCard(
                  width: cardWidth(overallColumns),
                  label: 'Completed reports',
                  value: '${data.completedReports}',
                  icon: Icons.task_alt_outlined,
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Two independent columns. Before, each pair of cards shared a
            // row, so a short card (Recent completed reports) left an empty
            // gap until the next row started.
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      // Stretch so each card fills the column width.
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _RecentBills(bills: data.recentBills),
                        const SizedBox(height: 16),
                        _TestMixChart(tests: data.popularTests),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      // Stretch so each card fills the column width.
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _RecentReports(reports: data.recentReports),
                        const SizedBox(height: 16),
                        _PopularTests(tests: data.popularTests),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              _RecentBills(bills: data.recentBills),
              const SizedBox(height: 16),
              _RecentReports(reports: data.recentReports),
              const SizedBox(height: 16),
              _TestMixChart(tests: data.popularTests),
              const SizedBox(height: 16),
              _PopularTests(tests: data.popularTests),
            ],
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _DashboardDateFilter extends StatelessWidget {
  const _DashboardDateFilter({
    required this.dateRange,
    required this.onRangeSelected,
    required this.onCustomRangeSelected,
  });

  final DashboardDateRange dateRange;
  final void Function(DateTime start, DateTime end) onRangeSelected;
  final VoidCallback onCustomRangeSelected;

  bool _isSameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);

    final isToday =
        _isSameDay(dateRange.startDate, normalizedToday) &&
        _isSameDay(dateRange.endDate, normalizedToday);

    final isLast7Days =
        _isSameDay(
          dateRange.startDate,
          normalizedToday.subtract(const Duration(days: 6)),
        ) &&
        _isSameDay(dateRange.endDate, normalizedToday);

    final isLast30Days =
        _isSameDay(
          dateRange.startDate,
          normalizedToday.subtract(const Duration(days: 29)),
        ) &&
        _isSameDay(dateRange.endDate, normalizedToday);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Today'),
              selected: isToday,
              onSelected: (_) {
                onRangeSelected(normalizedToday, normalizedToday);
              },
            ),
            ChoiceChip(
              label: const Text('Last 7 days'),
              selected: isLast7Days,
              onSelected: (_) {
                onRangeSelected(
                  normalizedToday.subtract(const Duration(days: 6)),
                  normalizedToday,
                );
              },
            ),
            ChoiceChip(
              label: const Text('Last 30 days'),
              selected: isLast30Days,
              onSelected: (_) {
                onRangeSelected(
                  normalizedToday.subtract(const Duration(days: 29)),
                  normalizedToday,
                );
              },
            ),
            OutlinedButton.icon(
              onPressed: onCustomRangeSelected,
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('Custom range'),
            ),
          ],
        ),
      ),
    );
  }
}

String _money(double value) => '₹${value.toStringAsFixed(2)}';

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    this.emphasised = false,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;

  /// Period cards get a tinted background so they read as "filtered" values.
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SizedBox(
      width: width,
      child: Card(
        color: emphasised ? scheme.primary.withValues(alpha: 0.08) : null,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentBills extends StatelessWidget {
  const _RecentBills({required this.bills});

  final List<DashboardBill> bills;

  @override
  Widget build(BuildContext context) => _DataCard(
    title: 'Recent bills',
    empty: 'No bills yet',
    action: TextButton(
      onPressed: () => context.go('/billing'),
      child: const Text('View all'),
    ),
    children: bills.map((bill) {
      final scheme = Theme.of(context).colorScheme;
      final details = [
        'Bill ${shortBillNumber(bill.billId)}',
        if (bill.createdAt != null) formatShortDate(bill.createdAt!),
      ].join('  •  ');

      return Tooltip(
        // Full bill number is still available on hover / long-press.
        message: bill.billId,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: scheme.primary.withValues(alpha: 0.12),
            foregroundColor: scheme.primary,
            child: Text(initialOf(bill.patientName)),
          ),
          title: Text(
            bill.patientName.isEmpty
                ? 'Patient not available'
                : bill.patientName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(details),
          trailing: Text(
            _money(bill.totalAmount),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }).toList(),
  );
}

class _RecentReports extends StatelessWidget {
  const _RecentReports({required this.reports});

  final List<DashboardReport> reports;

  @override
  Widget build(BuildContext context) => _DataCard(
    title: 'Recent completed reports',
    empty: 'No completed reports yet',
    children: reports
        .map(
          (report) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              report.testName.isEmpty ? 'Laboratory test' : report.testName,
            ),
            subtitle: Text(report.patientName),
            // Not const: the colour depends on the current theme.
            trailing: Icon(
              Icons.check_circle_outline,
              color: AppColors.status(context, AppColors.normal),
            ),
          ),
        )
        .toList(),
  );
}

class _PopularTests extends StatelessWidget {
  const _PopularTests({required this.tests});

  final List<PopularTest> tests;

  @override
  Widget build(BuildContext context) {
    final maxCount = tests.fold<int>(
      0,
      (current, test) => test.count > current ? test.count : current,
    );

    return _DataCard(
      title: 'Popular tests',
      empty: 'No test activity yet',
      children: tests
          .map(
            (test) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          test.name,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        '${test.count} orders',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: maxCount == 0 ? 0 : test.count / maxCount,
                      minHeight: 8,
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

enum _RevenueView { daily, monthly }

class _RevenueChart extends StatefulWidget {
  const _RevenueChart({
    required this.dailyRevenue,
    required this.monthlyRevenue,
    required this.totalRevenue,
  });

  final List<RevenueData> dailyRevenue;
  final List<RevenueData> monthlyRevenue;
  final double totalRevenue;

  @override
  State<_RevenueChart> createState() => _RevenueChartState();
}

class _RevenueChartState extends State<_RevenueChart> {
  _RevenueView _selectedView = _RevenueView.daily;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final revenue = _selectedView == _RevenueView.daily
        ? widget.dailyRevenue
        : widget.monthlyRevenue;

    final maximum = revenue.fold<double>(
      0,
      (current, item) => item.amount > current ? item.amount : current,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Revenue overview',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SegmentedButton<_RevenueView>(
                  segments: const [
                    ButtonSegment(
                      value: _RevenueView.daily,
                      label: Text('Daily'),
                    ),
                    ButtonSegment(
                      value: _RevenueView.monthly,
                      label: Text('Monthly'),
                    ),
                  ],
                  selected: {_selectedView},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _selectedView = selection.first;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Total billed revenue: ${_money(widget.totalRevenue)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            if (revenue.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No revenue data for this period'),
              )
            else
              SizedBox(
                height: 175,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: revenue.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = revenue[index];

                    final barHeight = maximum <= 0
                        ? 4.0
                        : (90 * item.amount / maximum).clamp(4.0, 90.0);

                    return SizedBox(
                      width: 62,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            _compactMoney(item.amount),
                            style: theme.textTheme.labelSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: barHeight,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _formatChartDate(item.date),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _compactMoney(double value) {
    if (value >= 100000) {
      return '₹${(value / 100000).toStringAsFixed(1)}L';
    }
    if (value >= 1000) {
      return '₹${(value / 1000).toStringAsFixed(1)}k';
    }
    return '₹${value.toStringAsFixed(0)}';
  }

  String _formatChartDate(String value) {
    if (_selectedView == _RevenueView.monthly) {
      final parts = value.split('-');

      if (parts.length == 2) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);

        if (year != null && month != null && month >= 1 && month <= 12) {
          const months = [
            'Jan',
            'Feb',
            'Mar',
            'Apr',
            'May',
            'Jun',
            'Jul',
            'Aug',
            'Sep',
            'Oct',
            'Nov',
            'Dec',
          ];

          return '${months[month - 1]} $year';
        }
      }

      return value;
    }

    final date = DateTime.tryParse(value);
    if (date == null) return value;

    return '${date.day}/${date.month}';
  }
}

class _TestMixChart extends StatelessWidget {
  const _TestMixChart({required this.tests});

  final List<PopularTest> tests;

  static const _colors = [
    AppColors.primary,
    Color(0xFF6366F1),
    Color(0xFFF59E0B),
    Color(0xFF3B82F6),
    Color(0xFFEC4899),
  ];

  @override
  Widget build(BuildContext context) {
    final topTests = tests.where((test) => test.count > 0).take(5).toList();
    final total = topTests.fold<int>(0, (sum, test) => sum + test.count);
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Test mix',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Share among the most requested tests',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            if (topTests.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  'No test activity yet',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final legend = Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var index = 0; index < topTests.length; index++)
                        _TestMixLegendItem(
                          test: topTests[index],
                          total: total,
                          color: _colors[index % _colors.length],
                        ),
                    ],
                  );

                  final chart = SizedBox(
                    width: 136,
                    height: 136,
                    child: CustomPaint(
                      painter: _TestMixPainter(
                        values: topTests.map((test) => test.count).toList(),
                        colors: List.generate(
                          topTests.length,
                          (index) => _colors[index % _colors.length],
                        ),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$total',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'orders',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );

                  if (constraints.maxWidth < 350) {
                    return Column(
                      children: [chart, const SizedBox(height: 16), legend],
                    );
                  }

                  return Row(
                    children: [
                      chart,
                      const SizedBox(width: 16),
                      Expanded(child: legend),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _TestMixLegendItem extends StatelessWidget {
  const _TestMixLegendItem({
    required this.test,
    required this.total,
    required this.color,
  });

  final PopularTest test;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final percentage = (test.count / total * 100).round();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              test.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$percentage%',
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _TestMixPainter extends CustomPainter {
  const _TestMixPainter({required this.values, required this.colors});

  final List<int> values;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total <= 0) return;

    const strokeWidth = 18.0;
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    var startAngle = -math.pi / 2;

    for (var index = 0; index < values.length; index++) {
      final sweepAngle = values[index] / total * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweepAngle,
        false,
        Paint()
          ..color = colors[index]
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _TestMixPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.colors != colors;
}

class _DataCard extends StatelessWidget {
  const _DataCard({
    required this.title,
    required this.empty,
    required this.children,
    this.action,
  });

  final String title;
  final String empty;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 8),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                empty,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ...children,
        ],
      ),
    ),
  );
}

/// Placeholder layout shown on the very first load.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final block = theme.colorScheme.onSurface.withValues(alpha: 0.07);

    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: block,
        borderRadius: BorderRadius.circular(8),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth >= 850 ? 32.0 : 18.0;
        final contentWidth = constraints.maxWidth - padding * 2;
        final columns = contentWidth >= 1000
            ? 3
            : contentWidth >= 560
            ? 2
            : 1;
        final cardWidth =
            ((contentWidth - 14.0 * (columns - 1)) / columns).floorToDouble();

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(padding),
          children: [
            Text(
              'Dashboard',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Loading laboratory activity...',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const SizedBox(height: 24),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: List.generate(
                6,
                (_) => SizedBox(
                  width: cardWidth,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          bar(44, 44),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              bar(110, 12),
                              const SizedBox(height: 10),
                              bar(80, 20),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 48),
          const SizedBox(height: 12),
          const Text('Unable to load dashboard data'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
