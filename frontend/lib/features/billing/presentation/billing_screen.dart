import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/core/utils/form_validators.dart';
import 'package:frontend/features/billing/data/models/lab_test.dart';
import 'package:frontend/features/billing/data/models/patient.dart';
import 'package:frontend/features/billing/data/services/patient_service.dart';
import 'package:frontend/features/billing/providers/lab_test_provider.dart';
import 'package:frontend/features/reports/providers/lab_bill_provider.dart';
import 'package:frontend/features/reports/providers/lab_report_provider.dart';

/// Opens the Create Bill form as a modal.
///
/// Returns `true` when a bill was created, so the caller can refresh its data.
/// Uses a full-screen dialog on phones and a centred dialog on wider screens.
Future<bool?> showCreateBillDialog(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final isCompact = size.width < 700;

  return showDialog<bool>(
    context: context,
    // Avoid losing a half-filled form by tapping outside the dialog.
    barrierDismissible: false,
    builder: (dialogContext) {
      if (isCompact) {
        return const Dialog.fullscreen(child: BillingScreen(inDialog: true));
      }

      // Same compact size and shape as the other dialogs (e.g. Add test).
      return Dialog(
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: size.height * 0.9,
          ),
          child: const BillingScreen(inDialog: true),
        ),
      );
    },
  );
}

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key, this.inDialog = false});

  /// When true, the form is shown inside [showCreateBillDialog]: it gets a
  /// close button and closes itself after a bill is created.
  final bool inDialog;

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  final _formKey = GlobalKey<FormState>();

  /// Current step: 0 = patient, 1 = tests, 2 = payment.
  int _step = 0;

  /// Message shown inside the modal (snack bars would appear behind it).
  String? _inlineMessage;

  static const _stepTitles = ['Patient', 'Tests', 'Payment'];

  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _phoneController = TextEditingController();
  final _discountController = TextEditingController(text: '0');

  final _patientService = PatientService();

  String _gender = 'male';
  String _paymentMode = 'cash';

  bool _isSubmitting = false;
  bool _isSearching = false;
  bool _hasSearched = false;

  Patient? _selectedPatient;
  List<Patient> _searchResults = [];

  final Map<String, LabTest> _selectedTests = {};

  double get _subtotal =>
      _selectedTests.values.fold(0.0, (sum, test) => sum + test.price);

  double get _discount =>
      double.tryParse(_discountController.text.trim()) ?? 0.0;

  double get _total => _subtotal - _discount;

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_onPhoneChanged);
  }

  void _onPhoneChanged() {
    if (_selectedPatient != null &&
        _phoneController.text.trim() != _selectedPatient!.phone) {
      setState(() {
        _selectedPatient = null;
        _searchResults = [];
        _hasSearched = false;
      });
    }
  }

  @override
  void dispose() {
    _phoneController.removeListener(_onPhoneChanged);
    _nameController.dispose();
    _ageController.dispose();
    _phoneController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  Future<void> _searchPatient() async {
    final phone = _phoneController.text.trim();

    final phoneError = FormValidators.phone(phone);
    if (phoneError != null) {
      _showMessage(phoneError);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSearching = true;
      _hasSearched = false;
      _searchResults = [];
    });

    try {
      final results = await _patientService.searchByPhone(phone);

      if (!mounted) return;

      setState(() {
        _searchResults = results;
        _hasSearched = true;
      });

      if (results.isEmpty) {
        _showMessage('No existing patient found. Enter new patient details.');
      }
    } on DioException catch (error) {
      if (!mounted) return;

      final responseData = error.response?.data;
      final message =
          responseData is Map<String, dynamic> &&
              responseData['message'] is String
          ? responseData['message'] as String
          : 'Unable to search patients. Please try again.';

      _showMessage(message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Unable to search patients.');
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  void _selectPatient(Patient patient) {
    setState(() {
      _selectedPatient = patient;
      _nameController.text = patient.name;
      _ageController.text = patient.age.toString();
      _phoneController.text = patient.phone;
      _gender = patient.gender;
      _searchResults = [];
      _hasSearched = false;
    });

    _showMessage('Existing patient selected.');
  }

  void _clearPatientSelection() {
    setState(() {
      _selectedPatient = null;
      _nameController.clear();
      _ageController.clear();
      _phoneController.clear();
      _gender = 'male';
      _searchResults = [];
      _hasSearched = false;
    });
  }

  Future<String> _getPatientId() async {
    // Reuse the selected patient's MongoDB ObjectID.
    if (_selectedPatient != null) {
      return _selectedPatient!.id;
    }

    // Otherwise register a new patient.
    final patientResponse = await ApiClient.dio.post(
      '/patients',
      data: {
        'name': _nameController.text.trim(),
        'age': int.parse(_ageController.text.trim()),
        'gender': _gender,
        'phone': _phoneController.text.trim(),
      },
    );

    final responseData = patientResponse.data as Map<String, dynamic>;
    final patientData = responseData['data'] as Map<String, dynamic>;

    return patientData['id'] as String;
  }

  Future<void> _createBill() async {
    if (_isSubmitting) return;

    if (!_formKey.currentState!.validate()) return;

    if (_selectedTests.isEmpty) {
      _showMessage('Please select at least one laboratory test.');
      return;
    }

    final discount = _discount;

    if (discount < 0 || discount > _subtotal) {
      _showMessage('Discount cannot exceed the subtotal.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Reuse an existing patient or create a new one.
      final patientMongoId = await _getPatientId();

      // Create the bill.
      final billResponse = await ApiClient.dio.post(
        '/bills',
        data: {
          'patientId': patientMongoId,
          'testIds': _selectedTests.keys.toList(),
          'discount': discount,
          'paymentMode': _paymentMode,
        },
      );

      final billResponseData = billResponse.data as Map<String, dynamic>;
      final billData = billResponseData['data'] as Map<String, dynamic>;

      ref.invalidate(labBillsProvider);

      var reportsInitialized = billResponseData['reportsInitialized'] == true;

      // Retry report initialization once without creating another bill.
      if (!reportsInitialized) {
        try {
          await ref
              .read(labReportServiceProvider)
              .initializeReports(billData['id'].toString());

          reportsInitialized = true;
        } catch (_) {
          reportsInitialized = false;
        }
      }

      ref.invalidate(labReportsProvider);

      if (!mounted) return;

      await _showBillSuccessDialog(
        billId: billData['billId']?.toString() ?? 'Created',
        totalAmount: (billData['totalAmount'] as num?)?.toDouble() ?? _total,
        reportsInitialized: reportsInitialized,
      );
    } on DioException catch (error) {
      if (!mounted) return;

      final responseData = error.response?.data;
      String message = 'Unable to create bill. Please try again.';

      if (responseData is Map<String, dynamic> &&
          responseData['message'] is String) {
        message = responseData['message'] as String;
      }

      _showMessage(message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Something went wrong while creating the bill.');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showBillSuccessDialog({
    required String billId,
    required double totalAmount,
    required bool reportsInitialized,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          reportsInitialized
              ? Icons.check_circle_outline
              : Icons.warning_amber_rounded,
          color: reportsInitialized ? Colors.green : Colors.orange,
          size: 48,
        ),
        title: Text(
          reportsInitialized
              ? 'Bill Created Successfully'
              : 'Bill Created — Reports Pending',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Bill ID: $billId'),
            const SizedBox(height: 12),
            Text(
              'Total Amount: ₹ ${totalAmount.toStringAsFixed(2)}',
              style: Theme.of(dialogContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Text(
              reportsInitialized
                  ? 'Laboratory reports are ready for result entry.'
                  : 'The bill is saved, but report initialization failed. '
                        'Do not create the bill again.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (widget.inDialog) {
      // Close the Create Bill modal and tell the caller a bill was created.
      Navigator.of(context).pop(true);
    } else {
      _resetForm();
    }
  }

  void _resetForm() {
    setState(() {
      _nameController.clear();
      _ageController.clear();
      _phoneController.clear();
      _discountController.text = '0';

      _gender = 'male';
      _paymentMode = 'cash';

      _selectedPatient = null;
      _searchResults = [];
      _hasSearched = false;

      _selectedTests.clear();
      _step = 0;
      _inlineMessage = null;
    });
  }

  void _showMessage(String message) {
    if (widget.inDialog) {
      setState(() => _inlineMessage = message);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------------
  // Step navigation
  // ---------------------------------------------------------------------

  /// Validates the current step, then moves to the next one.
  ///
  /// Only the current step's fields are on screen, so `validate()` checks
  /// just those fields.
  void _continue() {
    setState(() => _inlineMessage = null);

    if (!_formKey.currentState!.validate()) return;

    if (_step == 1 && _selectedTests.isEmpty) {
      _showMessage('Please select at least one laboratory test.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _step += 1);
  }

  void _back() {
    if (_step == 0) return;

    setState(() {
      _inlineMessage = null;
      _step -= 1;
    });
  }

  /// Jump back to an earlier step (used by the step indicator and "Edit").
  void _goToStep(int step) {
    if (_isSubmitting || step >= _step) return;

    setState(() {
      _inlineMessage = null;
      _step = step;
    });
  }

  // ---------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;

    // Centred dialog: shrink to fit the content. Full-screen dialog or page:
    // fill the height and keep the buttons at the bottom.
    final fillHeight = !widget.inDialog || width < 700;
    final horizontal = width < 600 ? 20.0 : 28.0;

    final scrollArea = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 16),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: switch (_step) {
          0 => _buildPatientStep(context),
          1 => _buildTestsStep(context),
          _ => _buildPaymentStep(context),
        },
      ),
    );

    final content = Column(
      mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(horizontal, 24, 12, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'Create new bill',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              if (widget.inDialog)
                IconButton(
                  tooltip: 'Close',
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 12),
          child: _buildStepIndicator(context),
        ),
        if (fillHeight)
          Expanded(child: scrollArea)
        else
          Flexible(child: scrollArea),
        if (_inlineMessage != null)
          Padding(
            padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 8),
            child: _buildInlineMessage(context, _inlineMessage!),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 20),
          child: _buildFooter(context),
        ),
      ],
    );

    if (widget.inDialog) {
      // The full-screen dialog on phones needs room for the status bar.
      return fillHeight ? SafeArea(child: content) : content;
    }

    return Scaffold(body: SafeArea(child: content));
  }

  Widget _buildStepIndicator(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // On very narrow phones, only the current step shows its label.
    final showAllLabels = MediaQuery.sizeOf(context).width >= 420;

    Widget dot(int index) {
      final done = index < _step;
      final active = index == _step;
      final color = done || active ? scheme.primary : scheme.outline;

      return InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: done ? () => _goToStep(index) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: active || done
                    ? scheme.primary
                    : Colors.transparent,
                foregroundColor: scheme.onPrimary,
                child: done
                    ? const Icon(Icons.check, size: 16)
                    : Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: active ? scheme.onPrimary : scheme.outline,
                        ),
                      ),
              ),
              if (showAllLabels || active) ...[
                const SizedBox(width: 8),
                Text(
                  _stepTitles[index],
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: active ? scheme.onSurface : color,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        for (var index = 0; index < _stepTitles.length; index++) ...[
          if (index > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: index <= _step
                    ? scheme.primary
                    : scheme.outline.withValues(alpha: 0.4),
              ),
            ),
          dot(index),
        ],
      ],
    );
  }

  Widget _buildInlineMessage(BuildContext context, String message) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 20, color: scheme.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onSecondaryContainer),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _inlineMessage = null),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final theme = Theme.of(context);
    final isLastStep = _step == _stepTitles.length - 1;

    final testCount = _selectedTests.length;
    final selectionSummary = testCount == 0
        ? 'No tests selected'
        : '$testCount ${testCount == 1 ? 'test' : 'tests'}  •  '
              '₹ ${_subtotal.toStringAsFixed(2)}';

    return Row(
      children: [
        if (_step > 0)
          TextButton.icon(
            onPressed: _isSubmitting ? null : _back,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back'),
          )
        else if (widget.inDialog)
          TextButton(
            onPressed: _isSubmitting
                ? null
                : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: _step == 1
              ? Text(
                  selectionSummary,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 12),
        if (isLastStep)
          FilledButton.icon(
            onPressed: _isSubmitting ? null : _createBill,
            icon: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.receipt_long),
            label: Text(_isSubmitting ? 'Creating bill...' : 'Generate bill'),
          )
        else
          FilledButton(
            onPressed: _isSearching ? null : _continue,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Continue'),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStepHeading(BuildContext context, String title, String text) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Step 1: patient
  // ---------------------------------------------------------------------

  Widget _buildPatientStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeading(
          context,
          'Patient details',
          'Search by phone number to find an existing patient, '
              'or fill in the details for a new patient.',
        ),
        TextFormField(
          controller: _phoneController,
          enabled: !_isSubmitting,
          keyboardType: TextInputType.phone,
          inputFormatters: InputRules.phone,
          textInputAction: TextInputAction.search,
          onFieldSubmitted: (_) {
            if (!_isSearching) _searchPatient();
          },
          decoration: InputDecoration(
            labelText: 'Phone number',
            hintText: '10-digit mobile number',
            prefixIcon: const Icon(Icons.phone_outlined),
            suffixIcon: IconButton(
              tooltip: 'Search existing patient',
              onPressed: _isSearching || _isSubmitting ? null : _searchPatient,
              icon: _isSearching
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
            ),
          ),
          validator: (value) =>
              _selectedPatient != null ? null : FormValidators.phone(value),
        ),
        if (_selectedPatient != null) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            color: Theme.of(context).colorScheme.primaryContainer,
            child: ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: Text(_selectedPatient!.name),
              subtitle: Text('Existing patient • ${_selectedPatient!.patientId}'),
              trailing: IconButton(
                tooltip: 'Clear selected patient',
                onPressed: _isSubmitting ? null : _clearPatientSelection,
                icon: const Icon(Icons.close),
              ),
            ),
          ),
        ],
        if (_searchResults.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Matching patients',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          ..._searchResults.map(
            (patient) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(patient.name),
                subtitle: Text(
                  '${patient.patientId} • ${patient.age} years • ${patient.gender}',
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: _isSubmitting ? null : () => _selectPatient(patient),
              ),
            ),
          ),
        ],
        if (_hasSearched && _searchResults.isEmpty) ...[
          const SizedBox(height: 8),
          const Text('No matching patient found. Enter the new patient below.'),
        ],
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          enabled: !_isSubmitting && _selectedPatient == null,
          textCapitalization: TextCapitalization.words,
          inputFormatters: InputRules.personName,
          decoration: const InputDecoration(
            labelText: 'Patient name',
            prefixIcon: Icon(Icons.person_outline),
          ),
          // An existing patient's saved name is not re-checked.
          validator: (value) => _selectedPatient != null
              ? null
              : FormValidators.personName(value, field: 'patient name'),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _ageController,
                enabled: !_isSubmitting && _selectedPatient == null,
                keyboardType: TextInputType.number,
                inputFormatters: InputRules.age,
                decoration: const InputDecoration(
                  labelText: 'Age',
                  suffixText: 'years',
                ),
                validator: (value) =>
                    _selectedPatient != null ? null : FormValidators.age(value),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonFormField<String>(
                // New key when the gender changes (e.g. an existing patient
                // was selected) so the field shows the new value.
                key: ValueKey('gender-$_gender'),
                initialValue: _gender,
                decoration: const InputDecoration(labelText: 'Gender'),
                items: const [
                  DropdownMenuItem(value: 'male', child: Text('Male')),
                  DropdownMenuItem(value: 'female', child: Text('Female')),
                  DropdownMenuItem(value: 'other', child: Text('Other')),
                ],
                onChanged: _isSubmitting || _selectedPatient != null
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _gender = value);
                        }
                      },
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // Step 2: tests
  // ---------------------------------------------------------------------

  Widget _buildTestsStep(BuildContext context) {
    final testsAsync = ref.watch(labTestsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeading(
          context,
          'Select tests',
          'Choose the laboratory tests for '
              '${_nameController.text.trim().isEmpty ? 'this patient' : _nameController.text.trim()}.',
        ),
        testsAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (error, stackTrace) => Column(
            children: [
              const Icon(Icons.error_outline, size: 36, color: Colors.red),
              const SizedBox(height: 12),
              const Text('Unable to load laboratory tests'),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => ref.invalidate(labTestsProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
          data: (tests) {
            if (tests.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No laboratory tests available'),
                ),
              );
            }

            return Column(
              children: tests.map((test) {
                final selected = _selectedTests.containsKey(test.id);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: selected
                        ? Theme.of(context).colorScheme.primary.withValues(
                            alpha: 0.08,
                          )
                        : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: selected
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      value: selected,
                      title: Text(test.name),
                      subtitle: Text('${test.code} • ${test.category}'),
                      secondary: Text(
                        '₹ ${test.price.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      onChanged: _isSubmitting
                          ? null
                          : (value) {
                              setState(() {
                                _inlineMessage = null;
                                if (value == true) {
                                  _selectedTests[test.id] = test;
                                } else {
                                  _selectedTests.remove(test.id);
                                }
                              });
                            },
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // Step 3: payment and review
  // ---------------------------------------------------------------------

  Widget _buildPaymentStep(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final patientLine = [
      _nameController.text.trim(),
      _phoneController.text.trim(),
      if (_ageController.text.trim().isNotEmpty)
        '${_ageController.text.trim()} years',
    ].where((part) => part.isNotEmpty).join('  •  ');

    Widget reviewHeader(String title, int step) => Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        TextButton(
          onPressed: _isSubmitting ? null : () => _goToStep(step),
          child: const Text('Edit'),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeading(
          context,
          'Payment',
          'Review the bill, add a discount if needed and choose the payment mode.',
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              reviewHeader('Patient', 0),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(patientLine, style: theme.textTheme.bodyLarge),
              ),
              const SizedBox(height: 8),
              const Divider(),
              reviewHeader('Tests', 1),
              ..._selectedTests.values.map(
                (test) => Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text(test.name)),
                      Text('₹ ${test.price.toStringAsFixed(2)}'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _discountController,
                enabled: !_isSubmitting,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: InputRules.money,
                decoration: const InputDecoration(
                  labelText: 'Discount',
                  prefixText: '₹ ',
                  helperText: 'Enter 0 for no discount',
                ),
                validator: (value) => FormValidators.money(
                  value,
                  field: 'discount',
                  max: _subtotal,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _paymentMode,
                decoration: const InputDecoration(labelText: 'Payment mode'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'upi', child: Text('UPI')),
                  DropdownMenuItem(value: 'card', child: Text('Card')),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _paymentMode = value);
                        }
                      },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _totalRow(context, 'Subtotal', _subtotal),
        const SizedBox(height: 6),
        _totalRow(context, 'Discount', -_discount),
        const Divider(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'Grand total',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '₹ ${_total.toStringAsFixed(2)}',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: scheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'The backend calculates and saves the final bill amount.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _totalRow(BuildContext context, String label, double amount) {
    final theme = Theme.of(context);
    final sign = amount < 0 ? '− ' : '';

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text('$sign₹ ${amount.abs().toStringAsFixed(2)}'),
      ],
    );
  }
}
