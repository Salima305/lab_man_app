import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/features/auth/data/auth_user.dart';
import 'package:frontend/features/auth/providers/auth_state_provider.dart';
import 'package:frontend/features/profile/providers/profile_provider.dart';
import 'package:frontend/core/utils/form_validators.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final currentUser = ref.watch(authStateProvider).asData?.value;
    return profile.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_off_outlined, size: 44),
            const SizedBox(height: 12),
            const Text('Unable to load your profile'),
            TextButton(
              onPressed: () => ref.invalidate(profileProvider),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
      data: (user) => _ProfileContent(user: currentUser ?? user),
    );
  }
}

class _ProfileContent extends ConsumerWidget {
  const _ProfileContent({required this.user});
  final AuthUser user;

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final profileService = ref.read(profileServiceProvider);
    final authController = ref.read(authStateProvider.notifier);
    final controller = TextEditingController(text: user.name);
    final formKey = GlobalKey<FormState>();
    final dialogRoute = DialogRoute<String>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierColor:
          DialogTheme.of(context).barrierColor ??
          Theme.of(context).dialogTheme.barrierColor ??
          Colors.black54,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit display name'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Name'),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: FormValidators.displayName,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(dialogContext).pop(controller.text.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    final name = await navigator.push(dialogRoute);
    // The push result completes as soon as pop starts. Wait for the reverse
    // transition and dialog subtree disposal before changing app-level state.
    await dialogRoute.completed;
    controller.dispose();

    if (name == null || name.trim() == user.name) return;

    try {
      final updated = await profileService.updateName(name);
      await authController.updateProfile(updated);
      if (messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Profile updated.')),
        );
      }
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map && body['message'] is String
          ? body['message'] as String
          : 'Unable to update your profile.';
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Unable to update your profile.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isAdmin = user.role == 'admin';
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return ListView(
      padding: EdgeInsets.all(isPhone ? 16 : 24),
      children: [
        Text(
          'My profile',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Your account information and access',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(isPhone ? 18 : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // On phones the "Edit name" button sat beside the
                        // name and squeezed it onto two lines. Below 460px
                        // it moves under the name instead.
                        final compact = constraints.maxWidth < 460;

                        final identity = Row(
                          children: [
                            CircleAvatar(
                              radius: compact ? 28 : 34,
                              backgroundColor:
                                  theme.colorScheme.primaryContainer,
                              child: Text(
                                user.name.isEmpty
                                    ? '?'
                                    : user.name[0].toUpperCase(),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleLarge
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isAdmin
                                        ? 'Administrator'
                                        : 'Laboratory staff',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );

                        final editButton = OutlinedButton.icon(
                          onPressed: () => _editName(context, ref),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit name'),
                        );

                        if (compact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              identity,
                              const SizedBox(height: 16),
                              editButton,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(child: identity),
                            const SizedBox(width: 12),
                            editButton,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 12),
                    _ProfileField(
                      icon: Icons.email_outlined,
                      label: 'Email address',
                      value: user.email,
                    ),
                    const SizedBox(height: 18),
                    _ProfileField(
                      icon: Icons.badge_outlined,
                      label: 'Role',
                      value: isAdmin ? 'Admin' : 'Staff',
                    ),
                    if (user.createdAt != null) ...[
                      const SizedBox(height: 18),
                      _ProfileField(
                        icon: Icons.calendar_today_outlined,
                        label: 'Member since',
                        value: MaterialLocalizations.of(context)
                            .formatMediumDate(user.createdAt!.toLocal()),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isAdmin
                                ? Icons.admin_panel_settings_outlined
                                : Icons.science_outlined,
                            color: isAdmin
                                ? theme.colorScheme.primary
                                : AppColors.status(context, AppColors.normal),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAdmin
                                      ? 'Administrator access'
                                      : 'Staff access',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isAdmin
                                      ? 'You can access the dashboard and all laboratory modules.'
                                      : 'You can access billing and laboratory reports.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 3),
            Text(value, style: Theme.of(context).textTheme.bodyLarge),
          ],
        ),
      ),
    ],
  );
}
