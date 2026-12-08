import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/core/utils/form_validators.dart';
import 'package:frontend/features/auth/providers/auth_state_provider.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'login_google_button_stub.dart'
    if (dart.library.js_interop) 'login_google_button_web.dart'
    as google_web;

const _primary = Color(0xFF176E7B);
const _darkPrimary = Color(0xFF8BD6CB);
const _lightSecondary = Color(0xFF2F918A);
const _darkSecondary = Color(0xFFB0E2D4);
const _mint = Color(0xFFA3E0CF);
const _tealInk = Color(0xFF10383D);
const _webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
const _serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleSubscription;

  bool _passwordVisible = false;
  bool _googleReady = false;
  bool _googleLoading = false;
  bool _googleInitializationFailed = false;
  String? _loginError;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeGoogleSignIn());
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _googleSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeGoogleSignIn() async {
    if (kIsWeb && _webClientId.isEmpty) return;
    try {
      final signIn = GoogleSignIn.instance;
      await signIn.initialize(
        clientId: kIsWeb
            ? _webClientId
            : (const String.fromEnvironment('GOOGLE_NATIVE_CLIENT_ID').isEmpty
                  ? null
                  : const String.fromEnvironment('GOOGLE_NATIVE_CLIENT_ID')),
        serverClientId: kIsWeb || _serverClientId.isEmpty
            ? null
            : _serverClientId,
      );

      if (kIsWeb) {
        _googleSubscription = signIn.authenticationEvents.listen(
          (event) {
            if (event is GoogleSignInAuthenticationEventSignIn) {
              unawaited(_finishGoogleSignIn(event.user));
            }
          },
          onError: (_) =>
              _showMessage('Google sign-in could not be completed.'),
        );
      }
      if (mounted) setState(() => _googleReady = true);
    } catch (_) {
      if (mounted) setState(() => _googleInitializationFailed = true);
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loginError = null);
    try {
      await ref
          .read(authStateProvider.notifier)
          .login(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map && body['message'] is String
          ? body['message'] as String
          : error.response == null
          ? 'Cannot reach the API from this browser. Check the backend, API URL, and FRONTEND_URL/CORS settings.'
          : 'Sign-in failed (HTTP ${error.response?.statusCode}).';
      if (mounted) setState(() => _loginError = message);
    } catch (_) {
      if (mounted) {
        setState(() => _loginError = 'Sign-in failed. Please try again.');
      }
    }
  }

  Future<void> _startGoogleSignIn() async {
    if (kIsWeb) {
      if (!_googleReady) {
        _showMessage('Google sign-in is not configured for this app yet.');
      }
      return;
    }
    if (!_googleReady) {
      _showMessage(
        _googleInitializationFailed
            ? 'Google sign-in could not be initialized. Check the app client ID configuration.'
            : 'Google sign-in is not configured for this app yet.',
      );
      return;
    }
    try {
      final account = await GoogleSignIn.instance.authenticate();
      await _finishGoogleSignIn(account);
    } catch (error) {
      if (mounted) _showMessage('Google sign-in was cancelled or failed.');
    }
  }

  Future<void> _finishGoogleSignIn(GoogleSignInAccount account) async {
    if (_googleLoading) return;
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      _showMessage(
        'Google did not return an ID token. Check OAuth configuration.',
      );
      return;
    }
    setState(() => _googleLoading = true);
    try {
      await ref
          .read(authStateProvider.notifier)
          .loginWithGoogle(idToken: idToken);
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map && body['message'] is String
          ? body['message'] as String
          : 'This Google account is not enabled for LabFlow.';
      if (mounted) _showMessage(message);
    } catch (_) {
      if (mounted) _showMessage('Google sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _PasswordResetDialog(),
    );
    if (changed == true && mounted) {
      _showMessage('Password reset. You can now sign in.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authStateProvider).isLoading;
    final useWebGoogleButton = kIsWeb && _googleReady;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? _darkPrimary : _primary;
    final fieldFill = isDark
        ? const Color(0xFF1B3740)
        : const Color(0xFFF0F8F7);
    final fieldBorder = isDark
        ? const Color(0xFF41666D)
        : const Color(0xFFC9DEDC);
    final baseTheme = isDark ? AppTheme.dark : AppTheme.light;
    final pageTheme = baseTheme.copyWith(
      scaffoldBackgroundColor: isDark
          ? const Color(0xFF151421)
          : const Color(0xFFF3F2FA),
      colorScheme: baseTheme.colorScheme.copyWith(
        primary: primary,
        secondary: isDark ? _darkSecondary : _lightSecondary,
        onPrimary: isDark ? _tealInk : Colors.white,
        primaryContainer: isDark
            ? const Color(0xFF1D4A50)
            : const Color(0xFFDDEFEF),
        onPrimaryContainer: isDark
            ? const Color(0xFFDDF4EF)
            : const Color(0xFF15575E),
        outline: fieldBorder,
        outlineVariant: fieldBorder,
      ),
      inputDecorationTheme: baseTheme.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: fieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: primary, width: 1.6),
        ),
      ),
    );

    return Theme(
      data: pageTheme,
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 600;
            return Stack(
              fit: StackFit.expand,
              children: [
                _LoginBackdrop(compact: compact),
                SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 22 : 32,
                        vertical: compact ? 14 : 28,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 430),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? [
                                      const Color(0xF01A3941),
                                      const Color(0xF0102C34),
                                    ]
                                  : [
                                      const Color(0xF8FFFFFF),
                                      const Color(0xF0F1F8F7),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0x807DD1C8)
                                  : const Color(0xD6FFFFFF),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF082B32)
                                    .withValues(alpha: isDark ? 0.46 : 0.22),
                                blurRadius: 40,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const _LoginCardBrand(),
                                  _buildLoginForm(
                                    context,
                                    isLoading: isLoading || _googleLoading,
                                    useWebGoogleButton: useWebGoogleButton,
                                    compact: compact,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLoginForm(
    BuildContext context, {
    required bool isLoading,
    required bool useWebGoogleButton,
    required bool compact,
  }) {
    final colors = Theme.of(context).colorScheme;
    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Welcome back',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'Sign in to continue to your LabFlow workspace.',
            style: TextStyle(color: colors.onSurfaceVariant, height: 1.45),
          ),
          if (_loginError != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.errorContainer,
                border: Border.all(color: colors.error.withValues(alpha: 0.55)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: colors.error,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _loginError!,
                      style: TextStyle(
                        color: colors.onErrorContainer,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          SizedBox(height: compact ? 17 : 22),
          TextFormField(
            controller: _emailController,
            enabled: !isLoading,
            onChanged: (_) {
              if (_loginError != null) setState(() => _loginError = null);
            },
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.alternate_email_rounded),
            ),
            autocorrect: false,
            validator: FormValidators.email,
          ),
          const SizedBox(height: 11),
          TextFormField(
            controller: _passwordController,
            enabled: !isLoading,
            onChanged: (_) {
              if (_loginError != null) setState(() => _loginError = null);
            },
            obscureText: !_passwordVisible,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) {
              if (!isLoading) _login();
            },
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                tooltip: _passwordVisible ? 'Hide password' : 'Show password',
                onPressed: () =>
                    setState(() => _passwordVisible = !_passwordVisible),
                icon: Icon(
                  _passwordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
            validator: FormValidators.loginPassword,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: isLoading ? null : _resetPassword,
              style: TextButton.styleFrom(foregroundColor: colors.primary),
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF8BCFC0), _mint],
                ),
                borderRadius: BorderRadius.circular(13),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0D5961).withValues(alpha: 0.28),
                    blurRadius: 15,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: FilledButton(
                onPressed: isLoading ? null : _login,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: _tealInk,
                  disabledBackgroundColor: colors.primary.withValues(
                    alpha: 0.45,
                  ),
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'SIGN IN',
                            style: TextStyle(
                              color: _tealInk,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                          SizedBox(width: 9),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _OrDivider(),
          const SizedBox(height: 10),
          if (useWebGoogleButton)
            SizedBox(height: 44, child: google_web.buildGoogleWebSignInButton())
          else
            OutlinedButton.icon(
              onPressed: isLoading ? null : _startGoogleSignIn,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: colors.onSurface,
                side: BorderSide(color: colors.outlineVariant),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              icon: const Text(
                'G',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Color(0xFF4285F4),
                ),
              ),
              label: const Text('Continue with Google'),
            ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      color: Colors.transparent,
      padding: EdgeInsets.fromLTRB(
        compact ? 24 : 48,
        compact ? 16 : 28,
        compact ? 24 : 48,
        compact ? 16 : 24,
      ),
      child: form,
    );
  }
}

class _LoginCardBrand extends StatelessWidget {
  const _LoginCardBrand();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 6),
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colors.primary, colors.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.22),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              Icons.biotech_rounded,
              color: colors.onPrimary,
              size: 29,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'LabFlow',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const DecoratedBox(decoration: BoxDecoration(color: Color(0xFF1D2B22))),
      Image.asset(
        compact
            ? 'assets/images/lab_login_background_mobile.png'
            : 'assets/images/lab_login_background_desktop.png',
        fit: BoxFit.cover,
        alignment: Alignment.center,
        errorBuilder: (context, error, stackTrace) => const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF26392C), Color(0xFF60765C), Color(0xFF1B2B22)],
            ),
          ),
        ),
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x40202E23), Color(0x18202E23), Color(0x60202E23)],
          ),
        ),
      ),
    ],
  );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(child: Divider(color: colors.outlineVariant)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: TextStyle(
              fontSize: 10,
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Expanded(child: Divider(color: colors.outlineVariant)),
      ],
    );
  }
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog();
  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _otpSent = false;
  bool _saving = false;

  @override
  void dispose() {
    _email.dispose();
    _otp.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      if (!_otpSent) {
        await ApiClient.dio.post(
          '/auth/forgot-password',
          data: {'email': _email.text.trim()},
        );
        if (mounted) setState(() => _otpSent = true);
      } else {
        await ApiClient.dio.post(
          '/auth/reset-password',
          data: {
            'email': _email.text.trim(),
            'otp': _otp.text.trim(),
            'newPassword': _password.text,
          },
        );
        if (mounted) Navigator.of(context).pop(true);
      }
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map && body['message'] is String
          ? body['message'] as String
          : 'Unable to process the password request.';
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to process the password request.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _passwordValidator(String? value) {
    final password = value ?? '';
    if (utf8.encode(password).length < 8 || utf8.encode(password).length > 72) {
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
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_otpSent ? 'Enter reset code' : 'Reset password'),
    content: SizedBox(
      width: 400,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_otpSent) ...[
                const Text(
                  'If an account exists for this email, we will send a one-time code.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Email address'),
                  validator: FormValidators.email,
                ),
              ] else ...[
                const Text(
                  'Enter the six-digit code and choose a new password.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _otp,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: const InputDecoration(labelText: 'One-time code'),
                  validator: (value) =>
                      value == null ||
                          !RegExp(r'^\d{6}$').hasMatch(value.trim())
                      ? 'Enter the six-digit code'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New password'),
                  validator: _passwordValidator,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmPassword,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm new password',
                  ),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Confirm your new password'
                      : value != _password.text
                      ? 'Passwords do not match'
                      : null,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _saving
                        ? null
                        : () {
                            setState(() => _otpSent = false);
                            _otp.clear();
                            _password.clear();
                            _confirmPassword.clear();
                          },
                    child: const Text('Send a new code'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _continue,
        child: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(_otpSent ? 'Reset password' : 'Send code'),
      ),
    ],
  );
}
