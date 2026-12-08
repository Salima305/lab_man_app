import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/features/auth/providers/auth_state_provider.dart';

class ActivateStaffScreen extends ConsumerStatefulWidget {
  const ActivateStaffScreen({super.key, required this.token});
  final String token;

  @override
  ConsumerState<ActivateStaffScreen> createState() =>
      _ActivateStaffScreenState();
}

class _ActivateStaffScreenState extends ConsumerState<ActivateStaffScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _submitting = false;
  bool _passwordVisible = false;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    if (widget.token.isEmpty ||
        !_formKey.currentState!.validate() ||
        _submitting) {
      return;
    }
    setState(() => _submitting = true);
    try {
      await ApiClient.dio.post(
        '/auth/activate-staff',
        data: {'token': widget.token, 'password': _password.text},
      );
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline, color: Colors.green),
          title: const Text('Account activated'),
          content: const Text(
            'Your Staff account is ready. Sign in with your email and new password.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (mounted) {
        // An Admin may have opened the invitation in an already-authenticated
        // browser. Clear that session so the router does not redirect /login
        // straight back to the Admin dashboard. The Staff member can then sign in.
        await ref.read(authStateProvider.notifier).logout();
        if (mounted) context.go('/login');
      }
    } on DioException catch (error) {
      final body = error.response?.data;
      final validationErrors = body is Map ? body['errors'] : null;
      final validationMessage = validationErrors is Map
          ? validationErrors.values.whereType<String>().join(' ')
          : '';
      final message = validationMessage.isNotEmpty
          ? validationMessage
          : body is Map && body['message'] is String
          ? body['message'] as String
          : 'This invitation is invalid or has expired.';
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to activate the account.')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _passwordValidator(String? value) {
    final password = value ?? '';
    if (password.length < 8 || password.length > 72) {
      return 'Use 8 to 72 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9\s]').hasMatch(password) ||
        RegExp(r'\s').hasMatch(password)) {
      return 'Include uppercase, lowercase, number and symbol; no spaces';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final form = Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.verified_user_outlined, size: 48),
              const SizedBox(height: 14),
              Text(
                'Activate Staff account',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose a password to finish setting up your LabFlow account.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (widget.token.isEmpty)
                const Text(
                  'This activation link is missing its invitation token. Ask an Admin to send a new invitation.',
                )
              else ...[
                TextFormField(
                  controller: _password,
                  obscureText: !_passwordVisible,
                  decoration: InputDecoration(
                    labelText: 'New password',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _passwordVisible = !_passwordVisible),
                      icon: Icon(
                        _passwordVisible
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                    ),
                  ),
                  validator: _passwordValidator,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirmation,
                  obscureText: !_passwordVisible,
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                  ),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Confirm your password'
                      : value != _password.text
                      ? 'Passwords do not match'
                      : null,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _submitting ? null : _activate,
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Activate account'),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: SizedBox(width: 480, child: form),
          ),
        ),
      ),
    );
  }
}
