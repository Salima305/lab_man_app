import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models/lab_bill.dart';
import '../providers/lab_bill_provider.dart';
import '../providers/lab_report_provider.dart';

class LabBillsScreen extends ConsumerStatefulWidget {
  const LabBillsScreen({super.key});

  @override
  ConsumerState<LabBillsScreen> createState() => _LabBillsScreenState();
}

class _LabBillsScreenState extends ConsumerState<LabBillsScreen> {
  String? _initializingBillId;

  Future<void> _initializeReports(LabBill bill) async {
    setState(() {
      _initializingBillId = bill.id;
    });

    try {
      await ref.read(labReportServiceProvider).initializeReports(bill.id);

      ref.invalidate(labReportsProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reports initialized for ${bill.billId}')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to initialize reports. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _initializingBillId = null;
        });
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

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bills',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Open a bill to prepare its laboratory reports.',
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh bills',
                  onPressed: () => ref.invalidate(labBillsProvider),
                  icon: const Icon(Icons.refresh),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/billing'),
                  icon: const Icon(Icons.add_card_outlined),
                  label: const Text('New bill'),
                ),
              ],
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
                      children: const [
                        SizedBox(height: 180),
                        Center(child: Text('No bills found')),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _refreshBills,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: bills.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final bill = bills[index];
                      final isInitializing = _initializingBillId == bill.id;

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bill.billId,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                bill.patientName,
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              const SizedBox(height: 4),
                              Text(bill.patientPhone),
                              const SizedBox(height: 8),
                              Text(
                                'Total: ₹${bill.totalAmount.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (bill.createdAt != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Date: ${bill.createdAt!.toLocal().toString().split(' ').first}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _initializingBillId != null
                                      ? null
                                      : () => _initializeReports(bill),
                                  icon: isInitializing
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.assignment),
                                  label: Text(
                                    isInitializing
                                        ? 'Initializing...'
                                        : 'Initialize reports',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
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
