import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/features/billing/data/models/lab_test.dart';
import 'package:frontend/features/billing/data/models/patient.dart';
import 'package:frontend/features/billing/data/services/patient_service.dart';
import 'package:frontend/features/billing/providers/lab_test_provider.dart';
import 'package:frontend/features/reports/providers/lab_bill_provider.dart';
import 'package:frontend/features/reports/providers/lab_report_provider.dart';

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  final _formKey = GlobalKey<FormState>();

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

    if (phone.isEmpty) {
      _showMessage('Enter a phone number to search.');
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

    if (mounted) _resetForm();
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
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 1000;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Create New Bill',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Find an existing patient or register a new patient and select laboratory tests.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/bills'),
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: const Text('View bills'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (isDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: _buildPatientAndTestForm(context),
                        ),
                        const SizedBox(width: 24),
                        Expanded(flex: 4, child: _buildInvoiceSummary(context)),
                      ],
                    )
                  else
                    Column(
                      children: [
                        _buildPatientAndTestForm(context),
                        const SizedBox(height: 24),
                        _buildInvoiceSummary(context),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPatientAndTestForm(BuildContext context) {
    return Column(
      children: [
        _buildSectionCard(
          context,
          title: 'Patient Details',
          icon: Icons.person_outline,
          child: Column(
            children: [
              TextFormField(
                controller: _phoneController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone Number',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  suffixIcon: IconButton(
                    tooltip: 'Search existing patient',
                    onPressed: _isSearching || _isSubmitting
                        ? null
                        : _searchPatient,
                    icon: _isSearching
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Enter the phone number and tap search to find an existing patient.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (_selectedPatient != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: Text(_selectedPatient!.name),
                    subtitle: Text(
                      'Patient ID: ${_selectedPatient!.patientId}',
                    ),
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Matching patients',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: 8),
                ..._searchResults.map(
                  (patient) => Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(patient.name),
                      subtitle: Text(
                        '${patient.patientId} • ${patient.age} years • ${patient.gender}',
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                      onTap: _isSubmitting
                          ? null
                          : () => _selectPatient(patient),
                    ),
                  ),
                ),
              ],
              if (_hasSearched && _searchResults.isEmpty) ...[
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('No matching patient found. Register below.'),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                enabled: !_isSubmitting && _selectedPatient == null,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Patient Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter patient name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _ageController,
                      enabled: !_isSubmitting && _selectedPatient == null,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Age',
                        suffixText: 'years',
                      ),
                      validator: (value) {
                        final age = int.tryParse(value ?? '');
                        if (age == null || age < 0 || age > 130) {
                          return 'Enter valid age';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _gender,
                      decoration: const InputDecoration(labelText: 'Gender'),
                      items: const [
                        DropdownMenuItem(value: 'male', child: Text('Male')),
                        DropdownMenuItem(
                          value: 'female',
                          child: Text('Female'),
                        ),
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
          ),
        ),
        const SizedBox(height: 24),
        _buildTestCatalog(context),
      ],
    );
  }

  Widget _buildTestCatalog(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final testsAsync = ref.watch(labTestsProvider);

        return _buildSectionCard(
          context,
          title: 'Select Laboratory Tests',
          icon: Icons.biotech_outlined,
          child: testsAsync.when(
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
                  return CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _selectedTests.containsKey(test.id),
                    title: Text(test.name),
                    subtitle: Text('${test.code} • ${test.category}'),
                    secondary: Text(
                      '₹ ${test.price.toStringAsFixed(2)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    onChanged: _isSubmitting
                        ? null
                        : (selected) {
                            setState(() {
                              if (selected == true) {
                                _selectedTests[test.id] = test;
                              } else {
                                _selectedTests.remove(test.id);
                              }
                            });
                          },
                  );
                }).toList(),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildInvoiceSummary(BuildContext context) {
    return _buildSectionCard(
      context,
      title: 'Invoice Summary',
      icon: Icons.receipt_long_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: _selectedTests.isEmpty
                ? Column(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 32,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 8),
                      const Text('No tests selected'),
                      const SizedBox(height: 4),
                      Text(
                        'Selected tests and prices will be listed here.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  )
                : Column(
                    children: _selectedTests.values.map((test) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(child: Text(test.name)),
                            Text('₹ ${test.price.toStringAsFixed(2)}'),
                            IconButton(
                              tooltip: 'Remove test',
                              onPressed: _isSubmitting
                                  ? null
                                  : () {
                                      setState(
                                        () => _selectedTests.remove(test.id),
                                      );
                                    },
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Subtotal'),
              Text('₹ ${_subtotal.toStringAsFixed(2)}'),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _discountController,
            enabled: !_isSubmitting,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Discount Amount',
              prefixText: '₹ ',
            ),
            validator: (value) {
              final discount = double.tryParse(value?.trim() ?? '');
              if (discount == null || discount < 0) {
                return 'Enter a valid discount';
              }
              if (discount > _subtotal) {
                return 'Discount exceeds subtotal';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _paymentMode,
            decoration: const InputDecoration(labelText: 'Payment Mode'),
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
          const SizedBox(height: 20),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Grand Total',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '₹ ${_total.toStringAsFixed(2)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isSubmitting ? null : _createBill,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.receipt_long),
              label: Text(_isSubmitting ? 'Creating Bill...' : 'Generate Bill'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The backend calculates and saves the final bill amount.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 10),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 20),
            child,
          ],
        ),
      ),
    );
  }
}
