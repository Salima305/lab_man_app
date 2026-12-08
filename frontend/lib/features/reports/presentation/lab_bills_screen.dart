import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:frontend/core/utils/display_format.dart';
import 'package:frontend/features/billing/presentation/billing_screen.dart';

import '../data/models/lab_bill.dart';
import '../providers/lab_bill_provider.dart';
import '../providers/lab_report_provider.dart';

/// Billing home page: a list of bills with a "New bill" button.
///
/// Admin and Staff both land here from the Billing menu item.
class LabBillsScreen extends ConsumerStatefulWidget {
  const LabBillsScreen({super.key});

  @override
  ConsumerState<LabBillsScreen> createState() => _LabBillsScreenState();
}

class _LabBillsScreenState extends ConsumerState<LabBillsScreen> {
  /// Bill whose reports are being opened (shows a spinner on its button).
  String? _openingBillId;

  Future<void> _createBill() async {
    // The form refreshes labBillsProvider itself after a bill is created.
    await showCreateBillDialog(context);
  }

  /// Makes sure the bill has its reports, then opens Reports filtered
  /// to this bill.
  ///
  /// The backend initialize endpoint only creates reports that are missing,
  /// so calling it again for a bill that already has reports is safe.
  Future<void> _openReports(LabBill bill) async {
    setState(() => _openingBillId = bill.id);

    try {
      await ref.read(labReportServiceProvider).initializeReports(bill.id);

      if (!mounted) return;

      ref.read(reportStatusProvider.notifier).state = 'all';
      ref.read(reportSearchProvider.notifier).state = bill.billId;
      ref.read(reportBillFilterProvider.notifier).state = BillReportFilter(
        billNumber: bill.billId,
        patientName: bill.patientName,
      );
      ref.invalidate(labReportsProvider);

      context.go('/reports');
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open reports for this bill. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _openingBillId = null);
      }
    }
  }

  Future<void> _refreshBills() async {
    ref.invalidate(labBillsProvider);
    await ref.read(labBillsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final billsAsync = ref.watch(labBillsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 550;

                final heading = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Billing',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Recent bills and their laboratory reports.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                );

                final actions = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Refresh bills',
                      onPressed: () => ref.invalidate(labBillsProvider),
                      icon: const Icon(Icons.refresh),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _createBill,
                      icon: const Icon(Icons.add),
                      label: const Text('New bill'),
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
          Expanded(
            child: billsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 40),
                      const SizedBox(height: 12),
                      const Text('Unable to load bills'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          ref.invalidate(labBillsProvider);
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (bills) {
                if (bills.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _refreshBills,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 140),
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 56,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 16),
                        const Center(child: Text('No bills yet')),
                        const SizedBox(height: 12),
                        Center(
                          child: FilledButton.icon(
                            onPressed: _createBill,
                            icon: const Icon(Icons.add),
                            label: const Text('Create the first bill'),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _refreshBills,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: bills.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final bill = bills[index];

                      return _BillTile(
                        bill: bill,
                        isOpening: _openingBillId == bill.id,
                        // Block other taps while one bill is being opened.
                        onOpenReports: _openingBillId != null
                            ? null
                            : () => _openReports(bill),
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

/// One bill: patient, short bill number, date, amount and a reports action.
class _BillTile extends StatelessWidget {
  const _BillTile({
    required this.bill,
    required this.isOpening,
    required this.onOpenReports,
  });

  final LabBill bill;
  final bool isOpening;
  final VoidCallback? onOpenReports;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final details = [
      'Bill ${shortBillNumber(bill.billId)}',
      if (bill.createdAt != null) formatShortDate(bill.createdAt!),
    ].join('  •  ');

    final avatar = CircleAvatar(
      radius: 20,
      backgroundColor: scheme.primary.withValues(alpha: 0.12),
      foregroundColor: scheme.primary,
      child: Text(initialOf(bill.patientName)),
    );

    final patient = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          bill.patientName.isEmpty ? 'Patient not available' : bill.patientName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          bill.patientPhone,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    // Full bill number stays available on hover / long-press.
    final billInfo = Tooltip(
      message: bill.billId,
      child: Text(
        details,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );

    final amount = Text(
      '₹${bill.totalAmount.toStringAsFixed(2)}',
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    );

    // A quiet shortcut: opens Reports filtered to this bill's tests.
    // (The sidebar "Reports" item shows the full, unfiltered worklist.)
    final action = Tooltip(
      message: "Show this bill's reports",
      child: TextButton.icon(
        onPressed: onOpenReports,
        icon: isOpening
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.description_outlined, size: 18),
        label: Text(isOpening ? 'Opening...' : 'View reports'),
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 700) {
              return Row(
                children: [
                  avatar,
                  const SizedBox(width: 14),
                  Expanded(flex: 3, child: patient),
                  Expanded(flex: 3, child: billInfo),
                  amount,
                  const SizedBox(width: 20),
                  action,
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    avatar,
                    const SizedBox(width: 12),
                    Expanded(child: patient),
                    const SizedBox(width: 8),
                    amount,
                  ],
                ),
                const SizedBox(height: 10),
                billInfo,
                const SizedBox(height: 4),
                Align(alignment: Alignment.centerRight, child: action),
              ],
            );
          },
        ),
      ),
    );
  }
}
