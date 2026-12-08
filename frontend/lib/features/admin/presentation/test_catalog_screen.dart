import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/billing/data/models/lab_test.dart';
import 'package:frontend/features/billing/providers/lab_test_provider.dart';
import 'package:frontend/core/utils/form_validators.dart';

class TestCatalogScreen extends ConsumerStatefulWidget {
  const TestCatalogScreen({super.key});

  @override
  ConsumerState<TestCatalogScreen> createState() => _TestCatalogScreenState();
}

class _TestCatalogScreenState extends ConsumerState<TestCatalogScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _deletingTestId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _editTest({LabTest? test}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _TestEditorDialog(test: test),
    );
    if (saved == true) ref.invalidate(labTestsProvider);
  }

  Future<void> _deleteTest(LabTest test) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.archive_outlined),
        title: const Text('Remove test from catalogue?'),
        content: Text(
          '“${test.name}” will no longer be available for new bills. '
          'Existing bills and reports will keep their saved test details.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove test'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingTestId = test.id);
    try {
      await ref.read(labTestServiceProvider).deleteTest(test.id);
      ref.invalidate(labTestsProvider);
      if (mounted) _showMessage('Test removed from the active catalogue.');
    } on DioException catch (error) {
      if (mounted) _showMessage(_errorMessage(error, 'Could not remove test.'));
    } catch (_) {
      if (mounted) _showMessage('Could not remove test.');
    } finally {
      if (mounted) setState(() => _deletingTestId = null);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(DioException error, String fallback) {
    final body = error.response?.data;
    return body is Map && body['message'] is String
        ? body['message'] as String
        : fallback;
  }

  List<LabTest> _filter(List<LabTest> tests) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return tests;

    return tests.where((test) {
      return test.name.toLowerCase().contains(query) ||
          test.code.toLowerCase().contains(query) ||
          test.category.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tests = ref.watch(labTestsProvider);
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return ListView(
          padding: EdgeInsets.all(compact ? 16 : 28),
          children: [
            if (compact)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PageHeading(textTheme: theme.textTheme),
                  const SizedBox(height: 16),
                  _addButton(),
                ],
              )
            else
              Row(
                children: [
                  Expanded(child: _PageHeading(textTheme: theme.textTheme)),
                  _addButton(),
                ],
              ),
            const SizedBox(height: 22),
            tests.when(
              loading: () => const _LoadingCard(),
              error: (error, stack) => _LoadErrorCard(
                onRetry: () => ref.invalidate(labTestsProvider),
              ),
              data: (items) {
                final filtered = _filter(items);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CatalogToolbar(
                      totalCount: items.length,
                      controller: _searchController,
                      query: _query,
                      onChanged: (value) => setState(() => _query = value),
                      onClear: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
                    const SizedBox(height: 14),
                    if (items.isEmpty)
                      const _EmptyCatalogCard()
                    else if (filtered.isEmpty)
                      const _NoSearchResultsCard()
                    else
                      ...filtered.map(
                        (test) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _TestCard(
                            test: test,
                            isDeleting: _deletingTestId == test.id,
                            onEdit: () => _editTest(test: test),
                            onDelete: () => _deleteTest(test),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _addButton() => FilledButton.icon(
    onPressed: () => _editTest(),
    icon: const Icon(Icons.add),
    label: const Text('Add test'),
  );
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.textTheme});

  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Test catalogue',
        style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      Text(
        'Manage laboratory tests, prices, and result reference ranges.',
        style: textTheme.bodyLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

class _CatalogToolbar extends StatelessWidget {
  const _CatalogToolbar({
    required this.totalCount,
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  final int totalCount;
  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final count = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.biotech_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Text(
                  '$totalCount ${totalCount == 1 ? 'test' : 'tests'}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            );
            final search = SizedBox(
              width: constraints.maxWidth < 500
                  ? double.infinity
                  : constraints.maxWidth * 0.55,
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                decoration: InputDecoration(
                  hintText: 'Search name, code, or category',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: onClear,
                          icon: const Icon(Icons.close),
                        ),
                  isDense: true,
                ),
              ),
            );

            if (constraints.maxWidth < 500) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [count, const SizedBox(height: 14), search],
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [count, search],
            );
          },
        ),
      ),
    );
  }
}

class _TestCard extends StatelessWidget {
  const _TestCard({
    required this.test,
    required this.isDeleting,
    required this.onEdit,
    required this.onDelete,
  });

  final LabTest test;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  child: const Icon(Icons.science_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        test.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${test.code}  ·  ${test.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit ${test.name}',
                  onPressed: isDeleting ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                if (isDeleting)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  IconButton(
                    tooltip: 'Remove ${test.name}',
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline, color: scheme.error),
                  ),
              ],
            ),
            const Divider(height: 22),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '₹${test.price.toStringAsFixed(2)}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                _InfoChip(
                  icon: Icons.tune_outlined,
                  label:
                      '${test.parameters.length} ${test.parameters.length == 1 ? 'parameter' : 'parameters'}',
                ),
              ],
            ),
            if (test.parameters.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: test.parameters
                    .take(4)
                    .map(
                      (parameter) => _InfoChip(
                        icon: Icons.checklist_outlined,
                        label:
                            '${parameter.name} (${parameter.minNormal}–${parameter.maxNormal} ${parameter.unit})',
                      ),
                    )
                    .toList(),
              ),
              if (test.parameters.length > 4)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '+${test.parameters.length - 4} more parameters',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(icon, size: 16),
    label: Text(label, overflow: TextOverflow.ellipsis),
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

class _TestEditorDialog extends ConsumerStatefulWidget {
  const _TestEditorDialog({this.test});

  final LabTest? test;

  @override
  ConsumerState<_TestEditorDialog> createState() => _TestEditorDialogState();
}

class _TestEditorDialogState extends ConsumerState<_TestEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _category;
  late final TextEditingController _price;
  late final List<List<TextEditingController>> _parameters;
  bool _saving = false;

  bool get _isEditing => widget.test != null;

  @override
  void initState() {
    super.initState();
    final test = widget.test;
    _code = TextEditingController(text: test?.code ?? '');
    _name = TextEditingController(text: test?.name ?? '');
    _category = TextEditingController(text: test?.category ?? '');
    _price = TextEditingController(
      text: test == null ? '' : test.price.toString(),
    );
    _parameters =
        test?.parameters
            .map(
              (parameter) => [
                TextEditingController(text: parameter.name),
                TextEditingController(text: parameter.unit),
                TextEditingController(text: parameter.minNormal.toString()),
                TextEditingController(text: parameter.maxNormal.toString()),
              ],
            )
            .toList() ??
        [];
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _category.dispose();
    _price.dispose();
    for (final row in _parameters) {
      for (final controller in row) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;

    // Results are entered per parameter, so a test needs at least one.
    if (_parameters.isEmpty) {
      _showMessage('Add at least one result parameter.');
      return;
    }

    setState(() => _saving = true);

    final parameters = _parameters
        .map(
          (row) => {
            'name': row[0].text.trim(),
            'unit': row[1].text.trim(),
            'minNormal': double.parse(row[2].text),
            'maxNormal': double.parse(row[3].text),
          },
        )
        .toList();

    try {
      final service = ref.read(labTestServiceProvider);
      if (_isEditing) {
        await service.updateTest(
          id: widget.test!.id,
          code: _code.text,
          name: _name.text,
          category: _category.text,
          price: double.parse(_price.text),
          parameters: parameters,
        );
      } else {
        await service.createTest(
          code: _code.text,
          name: _name.text,
          category: _category.text,
          price: double.parse(_price.text),
          parameters: parameters,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (error) {
      if (mounted) {
        _showMessage(
          error.response?.data is Map &&
                  error.response?.data['message'] is String
              ? error.response!.data['message'] as String
              : _isEditing
              ? 'Could not update this test.'
              : 'Could not add this test.',
        );
      }
    } catch (_) {
      if (mounted) {
        _showMessage(
          _isEditing
              ? 'Could not update this test.'
              : 'Could not add this test.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 520;
    return AlertDialog(
      title: Text(_isEditing ? 'Edit laboratory test' : 'Add laboratory test'),
      content: SizedBox(
        width: 560,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.65,
          ),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isCompact) ...[
                    _codeField(),
                    _categoryField(),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _codeField()),
                        const SizedBox(width: 12),
                        Expanded(child: _categoryField()),
                      ],
                    ),
                  _field(
                    _name,
                    'Test name',
                    validator: (value) => FormValidators.requiredText(
                      value,
                      field: 'test name',
                      minLength: 2,
                      maxLength: 100,
                    ),
                  ),
                  _field(
                    _price,
                    'Price (₹)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: InputRules.money,
                    validator: (value) => FormValidators.money(
                      value,
                      field: 'price',
                      allowZero: false,
                      max: 100000,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Result parameters',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _saving ? null : _addParameter,
                        icon: const Icon(Icons.add),
                        label: const Text('Add parameter'),
                      ),
                    ],
                  ),
                  if (_parameters.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Add units and reference ranges used when entering results.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  for (var i = 0; i < _parameters.length; i++)
                    _parameterFields(i, isCompact),
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(_isEditing ? Icons.save_outlined : Icons.add),
          label: Text(_isEditing ? 'Save changes' : 'Save test'),
        ),
      ],
    );
  }

  Widget _codeField() => _field(
    _code,
    'Test code',
    hint: 'e.g. CBC-01',
    textCapitalization: TextCapitalization.characters,
    inputFormatters: InputRules.testCode,
    validator: FormValidators.testCode,
  );

  Widget _categoryField() => _field(
    _category,
    'Category',
    hint: 'e.g. Biochemistry',
    validator: (value) => FormValidators.requiredText(
      value,
      field: 'category',
      minLength: 2,
      maxLength: 50,
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.sentences,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(labelText: label, hintText: hint),
      validator:
          validator ??
          (value) => value == null || value.trim().isEmpty
              ? 'This field is required'
              : null,
    ),
  );

  void _addParameter() {
    setState(
      () => _parameters.add(List.generate(4, (_) => TextEditingController())),
    );
  }

  Widget _parameterFields(int index, bool isCompact) {
    final row = _parameters[index];
    String? numberValidator(String? value) =>
        FormValidators.decimal(value, field: 'minimum');

    String? maximumValidator(String? value) {
      final error = FormValidators.decimal(value, field: 'maximum');
      if (error != null) return error;
      final max = double.parse(value!.trim());
      final min = double.tryParse(row[2].text.trim());
      if (min != null && max < min) return 'Must be ≥ minimum';
      return null;
    }

    final nameAndUnit = isCompact
        ? Column(
            children: [
              _field(
                row[0],
                'Parameter name',
                validator: (value) => FormValidators.requiredText(
                  value,
                  field: 'parameter name',
                  maxLength: 60,
                ),
              ),
              _field(
                row[1],
                'Unit',
                hint: 'e.g. mg/dL',
                validator: (value) => FormValidators.requiredText(
                  value,
                  field: 'unit',
                  maxLength: 20,
                ),
              ),
            ],
          )
        : Row(
            children: [
              Expanded(child: _field(
                row[0],
                'Parameter name',
                validator: (value) => FormValidators.requiredText(
                  value,
                  field: 'parameter name',
                  maxLength: 60,
                ),
              )),
              const SizedBox(width: 10),
              Expanded(child: _field(
                row[1],
                'Unit',
                hint: 'e.g. mg/dL',
                validator: (value) => FormValidators.requiredText(
                  value,
                  field: 'unit',
                  maxLength: 20,
                ),
              )),
            ],
          );

    final ranges = isCompact
        ? Row(
            children: [
              Expanded(
                child: _field(
                  row[2],
                  'Minimum normal',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: InputRules.signedDecimal,
                  validator: numberValidator,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  row[3],
                  'Maximum normal',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: InputRules.signedDecimal,
                  validator: maximumValidator,
                ),
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: _field(
                  row[2],
                  'Minimum normal',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: InputRules.signedDecimal,
                  validator: numberValidator,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  row[3],
                  'Maximum normal',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: InputRules.signedDecimal,
                  validator: maximumValidator,
                ),
              ),
            ],
          );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 2),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: nameAndUnit),
                IconButton(
                  tooltip: 'Remove parameter',
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          for (final controller in _parameters.removeAt(
                            index,
                          )) {
                            controller.dispose();
                          }
                        }),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            ranges,
          ],
        ),
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(40),
      child: Center(child: CircularProgressIndicator()),
    ),
  );
}

class _LoadErrorCard extends StatelessWidget {
  const _LoadErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 36),
          const SizedBox(height: 8),
          const Text('Unable to load the test catalogue'),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class _EmptyCatalogCard extends StatelessWidget {
  const _EmptyCatalogCard();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(
            Icons.biotech_outlined,
            size: 42,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'Your catalogue is empty',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          const Text('Add your first laboratory test to use it in billing.'),
        ],
      ),
    ),
  );
}

class _NoSearchResultsCard extends StatelessWidget {
  const _NoSearchResultsCard();

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Center(child: Text('No tests match your search.')),
    ),
  );
}
