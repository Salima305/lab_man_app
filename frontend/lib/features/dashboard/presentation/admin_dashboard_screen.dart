import 'dart:math' as math;

import 'package:dio/dio.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import 'package:frontend/core/theme/app_colors.dart';

import 'package:frontend/features/dashboard/data/models/dashboard_summary.dart';
import 'package:frontend/features/dashboard/providers/dashboard_provider.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  late DashboardDateRange _dateRange;
  bool _isDownloading = false;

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

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(dashboardProvider(_dateRange));

    return RefreshIndicator(
      onRefresh: () async {
        final provider = dashboardProvider(_dateRange);
        ref.invalidate(provider);
        await ref.read(provider.future);
      },
      child: dashboard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _DashboardError(
          onRetry: () {
            ref.invalidate(dashboardProvider(_dateRange));
          },
        ),
        data: (data) => _DashboardContent(
          data: data,
          dateRange: _dateRange,
          onRangeSelected: _selectRange,
          onCustomRangeSelected: _selectCustomRange,
          onDownloadPdf: _downloadPdf,
          isDownloading: _isDownloading,
        ),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.dateRange,
    required this.onRangeSelected,
    required this.onCustomRangeSelected,
    required this.onDownloadPdf,
    required this.isDownloading,
  });

  final DashboardSummary data;
  final DashboardDateRange dateRange;
  final void Function(DateTime start, DateTime end) onRangeSelected;
  final VoidCallback onCustomRangeSelected;
  final VoidCallback onDownloadPdf;
  final bool isDownloading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;

        final columns = constraints.maxWidth >= 1100
            ? 3
            : constraints.maxWidth >= 600
            ? 2
            : 1;

        const gap = 14.0;

        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(wide ? 32 : 18),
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
            const SizedBox(height: 22),
            _DashboardDateFilter(
              dateRange: dateRange,
              onRangeSelected: onRangeSelected,
              onCustomRangeSelected: onCustomRangeSelected,
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: isDownloading ? null : onDownloadPdf,
                icon: isDownloading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined),
                label: Text(
                  isDownloading ? 'Preparing PDF...' : 'Save / share PDF',
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _MetricCard(
                  width: cardWidth,
                  label: 'Total revenue',
                  value: _money(data.totalRevenue),
                  icon: Icons.account_balance_wallet_outlined,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: "Today's collection",
                  value: _money(data.todayCollection),
                  icon: Icons.payments_outlined,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Total bills',
                  value: '${data.totalBills}',
                  icon: Icons.receipt_long_outlined,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Patients',
                  value: '${data.totalPatients}',
                  icon: Icons.people_outline,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Pending reports',
                  value: '${data.pendingReports}',
                  icon: Icons.pending_actions_outlined,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Completed reports',
                  value: '${data.completedReports}',
                  icon: Icons.task_alt_outlined,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Revenue in selected period',
                  value: _money(data.periodRevenue),
                  icon: Icons.trending_up,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Bills in selected period',
                  value: '${data.periodBills}',
                  icon: Icons.receipt_outlined,
                ),
              ],
            ),
            const SizedBox(height: 18),
            _RevenueChart(
              dailyRevenue: data.revenueChart,
              monthlyRevenue: data.monthlyRevenueChart,
              totalRevenue: data.periodRevenue,
            ),
            const SizedBox(height: 16),
            _TestMixChart(tests: data.popularTests),
            const SizedBox(height: 28),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () => context.go('/billing'),
                  icon: const Icon(Icons.add_card_outlined),
                  label: const Text('Create bill'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/reports'),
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
            const SizedBox(height: 26),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _RecentBills(bills: data.recentBills)),
                  const SizedBox(width: 16),
                  Expanded(child: _RecentReports(reports: data.recentReports)),
                ],
              )
            else ...[
              _RecentBills(bills: data.recentBills),
              const SizedBox(height: 16),
              _RecentReports(reports: data.recentReports),
            ],
            const SizedBox(height: 16),
            _PopularTests(tests: data.popularTests),
          ],
        );
      },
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
            const Text(
              'Date range:',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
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
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(height: 14),
              Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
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
    children: bills
        .map(
          (bill) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(bill.billId.isEmpty ? 'Bill' : bill.billId),
            subtitle: Text(
              bill.patientName.isEmpty
                  ? 'Patient not available'
                  : bill.patientName,
            ),
            trailing: Text(
              _money(bill.totalAmount),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        )
        .toList(),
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
            trailing: const Icon(Icons.check_circle_outline),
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
  });

  final String title;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w600),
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
