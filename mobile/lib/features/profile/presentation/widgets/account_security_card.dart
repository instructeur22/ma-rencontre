import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/legal_modal.dart';
import '../../../auth/application/auth_controller.dart';
import '../../application/profile_controller.dart';

class AccountSecurityCard extends ConsumerStatefulWidget {
  const AccountSecurityCard({super.key});

  @override
  ConsumerState<AccountSecurityCard> createState() =>
      _AccountSecurityCardState();
}

class _AccountSecurityCardState extends ConsumerState<AccountSecurityCard> {
  final _passwordFormKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  String? _passwordFeedback;
  bool _passwordError = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitChangePassword() async {
    if (!_passwordFormKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _passwordFeedback = null;
      _passwordError = false;
    });
    try {
      await ref.read(profileControllerProvider.notifier).changePassword(
            currentPassword: _currentPasswordController.text,
            newPassword: _newPasswordController.text,
          );
      if (!mounted) {
        return;
      }
      _currentPasswordController.clear();
      _newPasswordController.clear();
      setState(() {
        _passwordFeedback = 'Mot de passe mis à jour avec succès !';
        _passwordError = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe mis à jour avec succès !')),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _passwordFeedback = e.message;
        _passwordError = true;
      });
    }
  }

  Future<void> _showDeleteAccountDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DeleteAccountDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isChangingPwd = ref.watch(
      profileControllerProvider.select((s) => s.isChangingPassword),
    );
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.lock_outline_rounded, color: AkwabaColors.ink),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sécurité & Vie privée',
                    style: textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Form(
              key: _passwordFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextFormField(
                    key: const Key('change_password_current_field'),
                    controller: _currentPasswordController,
                    obscureText: true,
                    enabled: !isChangingPwd,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe actuel',
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Mot de passe actuel requis'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const Key('change_password_new_field'),
                    controller: _newPasswordController,
                    obscureText: true,
                    enabled: !isChangingPwd,
                    decoration: const InputDecoration(
                      labelText: 'Nouveau mot de passe (min. 8 car.)',
                    ),
                    validator: (v) => (v == null || v.length < 8)
                        ? 'Minimum 8 caractères requis'
                        : null,
                  ),
                  if (_passwordFeedback != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      _passwordFeedback!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _passwordError
                            ? AkwabaColors.danger
                            : AkwabaColors.lagoon,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton(
                    key: const Key('change_password_submit_button'),
                    onPressed: isChangingPwd ? null : _submitChangePassword,
                    child: Text(
                      isChangingPwd
                          ? 'Mise à jour...'
                          : 'Mettre à jour mon mot de passe',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            ListTile(
              key: const Key('profile_legal_tile'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.policy_outlined),
              title: const Text('CGU & Confidentialité (ARTCI / RGPD)'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showLegalModal(context),
            ),
            const Divider(height: 1),
            ListTile(
              key: const Key('profile_delete_account_tile'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.delete_forever_outlined,
                color: AkwabaColors.danger,
              ),
              title: const Text(
                'Supprimer mon compte',
                style: TextStyle(
                  color: AkwabaColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: AkwabaColors.danger,
              ),
              onTap: _showDeleteAccountDialog,
            ),
            const Divider(height: 1),
            ListTile(
              key: const Key('profile_logout_tile'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.logout_rounded,
                color: AkwabaColors.danger,
              ),
              title: const Text(
                'Déconnexion',
                style: TextStyle(
                  color: AkwabaColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: () => ref.read(authControllerProvider.notifier).logout(),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final TextEditingController _passwordController = TextEditingController();
  String? _dialogError;
  bool _deleting = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final pwd = _passwordController.text;
    if (pwd.isEmpty) {
      setState(() {
        _dialogError =
            'Confirmez votre mot de passe pour supprimer votre compte.';
      });
      return;
    }
    setState(() {
      _deleting = true;
      _dialogError = null;
    });
    try {
      await ref
          .read(profileControllerProvider.notifier)
          .deleteAccount(password: pwd);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _dialogError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _dialogError = 'Erreur lors de la suppression du compte.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Supprimer définitivement mon compte'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Action irréversible',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AkwabaColors.danger,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Toutes vos conversations, matchs, Cauris, photos, notes vocales et selfies privés seront immédiatement effacés de nos serveurs (ARTCI / RGPD).',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('delete_account_password_field'),
              controller: _passwordController,
              obscureText: true,
              enabled: !_deleting,
              decoration: const InputDecoration(
                labelText: 'Confirmez votre mot de passe',
              ),
            ),
            if (_dialogError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _dialogError!,
                style: const TextStyle(
                  color: AkwabaColors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _deleting ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('delete_account_confirm_button'),
          style: FilledButton.styleFrom(
            backgroundColor: AkwabaColors.danger,
          ),
          onPressed: _deleting ? null : _confirmDelete,
          child: Text(
            _deleting ? 'Suppression...' : 'Supprimer définitivement',
          ),
        ),
      ],
    );
  }
}
