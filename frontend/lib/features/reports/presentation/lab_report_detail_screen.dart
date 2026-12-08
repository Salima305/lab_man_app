import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:frontend/core/theme/app_colors.dart';

import '../data/models/lab_report.dart';
import '../providers/lab_report_provider.dart';

class LabReportDetailScreen extends ConsumerStatefulWidget {
  const LabReportDetailScreen({required this.reportId, super.key});

  final String reportId;

  @override
  ConsumerState<LabReportDetailScreen> createState() =>
      _LabReportDetailScreenState();
}

class _LabReportDetailScreenState extends ConsumerState<LabReportDetailScreen> {
  LabReport? _report;

  final Map<String, TextEditingController> _valueControllers = {};
  final TextEditingController _remarksController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    try {
      final report = await ref
          .read(labReportServiceProvider)
          .getReportById(widget.reportId);
      if (!mounted) return;

      for (final controller in _valueControllers.values) {
        controller.dispose();
      }
      _valueControllers.clear();

      for (final parameter in report.parameters) {
        _valueControllers[parameter.name] = TextEditingController(
          text: parameter.value?.toString() ?? '',
        );
      }

      _remarksController.text = report.remarks;

      setState(() {
        _report = report;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Unable to load report. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _saveReport(String status) async {
    final report = _report;

    if (report == null || report.isCompleted || _isSaving) return;

    final parameters = <Map<String, dynamic>>[];

    for (final parameter in report.parameters) {
      final text = _valueControllers[parameter.name]?.text.trim() ?? '';

      if (text.isEmpty) {
        if (status == 'completed') {
          _showMessage(
            'Enter a result for ${parameter.name} before completing.',
          );
          return;
        }

        continue;
      }

      final value = double.tryParse(text);

      if (value == null || !value.isFinite) {
        _showMessage('Enter a valid numeric result for ${parameter.name}.');
        return;
      }

      parameters.add({'name': parameter.name, 'value': value});
    }

    if (status == 'completed') {
      final confirmed = await _confirmCompletion();
      if (!confirmed || !mounted) return;
    }

    setState(() => _isSaving = true);

    try {
      final updatedReport = await ref
          .read(labReportServiceProvider)
          .updateReport(
            reportId: report.id,
            parameters: parameters,
            remarks: _remarksController.text.trim(),
            status: status,
          );

      if (!mounted) return;
      ref.invalidate(labReportsProvider);

      setState(() {
        _report = updatedReport;
        _isSaving = false;
      });

      _showMessage(
        status == 'completed'
            ? 'Report completed successfully.'
            : 'Draft saved successfully.',
      );

      if (status == 'completed') {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      _showMessage(
        'Unable to save report. Please check your connection and try again.',
      );
    }
  }

  Future<bool> _confirmCompletion() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Complete report?'),
          content: const Text(
            'After completion, this report becomes read-only. '
            'Please verify all results before continuing.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Review results'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Complete report'),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  Future<void> _createPatientDownloadLink() async {
    final report = _report;

    if (report == null || !report.isCompleted || _isSaving) return;

    setState(() => _isSaving = true);

    try {
      final link = await ref
          .read(labReportServiceProvider)
          .createReportDownloadLink(report.id);

      await Clipboard.setData(ClipboardData(text: link));

      if (!mounted) return;

      _showMessage('Patient download link copied. Valid for 24 hours.');
    } catch (_) {
      if (!mounted) return;

      _showMessage('Could not create download link. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Color _statusColor(BuildContext context, String status) {
    final scheme = Theme.of(context).colorScheme;

    switch (status.toLowerCase()) {
      case 'completed':
      case 'normal':
        return AppColors.status(context, AppColors.normal);
      case 'draft':
      case 'pending':
        return AppColors.status(context, AppColors.pending);
      case 'h':
      case 'high':
        return AppColors.status(context, AppColors.high);
      case 'l':
      case 'low':
        return AppColors.status(context, AppColors.low);
      default:
        return scheme.primary;
    }
  }

  Widget _buildStatusChip(BuildContext context, String status) {
    final color = _statusColor(context, status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildInformationCard(BuildContext context, LabReport report) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              report.testName,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _InfoRow(label: 'Patient', value: report.patientName),
            _InfoRow(label: 'Bill Number', value: report.billNumber),
            _InfoRow(label: 'Report ID', value: report.id),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'Report status',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const Spacer(),
                _buildStatusChip(context, report.status),
              ],
            ),
            if (report.isCompleted) ...[
              const SizedBox(height: 16),
              const Divider(),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isSaving ? null : _createPatientDownloadLink,
                  icon: const Icon(Icons.link),
                  label: const Text('Create patient download link'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildParameterCard(
    BuildContext context,
    ReportParameter parameter,
    bool isReadOnly,
  ) {
    final controller = _valueControllers[parameter.name];
    final flag = parameter.flag.trim().toLowerCase();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    parameter.name,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (flag.isNotEmpty) _buildStatusChip(context, flag),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Reference range: ${parameter.minNormal} - '
              '${parameter.maxNormal} ${parameter.unit}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: controller,
              enabled: !isReadOnly && !_isSaving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*')),
              ],
              decoration: InputDecoration(
                labelText: 'Result',
                hintText: 'Enter ${parameter.name} result',
                suffixText: parameter.unit.isEmpty ? null : parameter.unit,
                border: const OutlineInputBorder(),
              ),
            ),
            if (isReadOnly && parameter.value != null) ...[
              const SizedBox(height: 8),
              Text(
                'Recorded result: ${parameter.value} ${parameter.unit}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in _valueControllers.values) {
      controller.dispose();
    }

    _remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Report Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null || _report == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Report Details')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 42),
                const SizedBox(height: 12),
                Text(
                  _errorMessage ?? 'Report not found.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                      _errorMessage = null;
                    });
                    _loadReport();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final report = _report!;
    final isReadOnly = report.isCompleted;

    return Scaffold(
      appBar: AppBar(title: const Text('Laboratory Report')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildInformationCard(context, report),
                const SizedBox(height: 20),
                Text(
                  'Test Parameters',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...report.parameters.map(
                  (parameter) =>
                      _buildParameterCard(context, parameter, isReadOnly),
                ),
                const SizedBox(height: 16),
                Text(
                  'Remarks',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _remarksController,
                  enabled: !isReadOnly && !_isSaving,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Enter additional remarks...',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 20),
                if (isReadOnly)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_outline),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'This report is completed and cannot be edited.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : () => _saveReport('draft'),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save Draft'),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _saveReport('completed'),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: Text(_isSaving ? 'Saving...' : 'Complete Report'),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
