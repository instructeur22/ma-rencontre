import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../data/auth_models.dart';
import '../../data/auth_repository.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.initialIdentifier,
  });

  final String? initialIdentifier;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();

  PasswordResetRequestResponse? _resetRequest;
  bool _isRequesting = false;
  bool _isConfirming = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  int _cooldownSec = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    if (widget.initialIdentifier != null &&
        widget.initialIdentifier!.isNotEmpty) {
      _identifierController.text = widget.initialIdentifier!;
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _identifierController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSec = seconds > 0 ? seconds : 45);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSec <= 1) {
        timer.cancel();
        setState(() => _cooldownSec = 0);
      } else {
        setState(() => _cooldownSec--);
      }
    });
  }

  Future<void> _requestReset() async {
    final identifier = _identifierController.text.trim();
    if (identifier.isEmpty) {
      setState(() {
        _errorMessage = 'Veuillez saisir votre email ou numéro WhatsApp.';
      });
      return;
    }

    setState(() {
      _isRequesting = true;
      _errorMessage = null;
    });

    try {
      final response = await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(identifier);
      if (!mounted) {
        return;
      }
      setState(() {
        _resetRequest = response;
        _isRequesting = false;
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isRequesting = false;
        _errorMessage = e.message;
      });
      if (e.statusCode == 429 || e.code == 'RESET_COOLDOWN') {
        _startCooldown(e.retryAfterSec ?? 45);
      }
    }
  }

  Future<void> _confirmReset() async {
    final identifier = _identifierController.text.trim();
    final code = _codeController.text.trim();
    final newPassword = _newPasswordController.text;

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _errorMessage = 'Le code doit contenir 6 chiffres.');
      return;
    }
    if (newPassword.length < 8) {
      setState(() {
        _errorMessage =
            'Le nouveau mot de passe doit contenir au moins 8 caractères.';
      });
      return;
    }

    setState(() {
      _isConfirming = true;
      _errorMessage = null;
    });

    try {
      await ref.read(authRepositoryProvider).confirmPasswordReset(
            identifier: identifier,
            code: code,
            newPassword: newPassword,
          );
      if (!mounted) {
        return;
      }
      setState(() => _isConfirming = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mot de passe réinitialisé ! Vous pouvez vous connecter.',
          ),
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/auth');
      }
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isConfirming = false;
        _errorMessage = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mot de passe oublié'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'Récupération de compte',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AkwabaColors.terracotta,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Mot de passe oublié',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        key: const Key('forgot_identifier_field'),
                        controller: _identifierController,
                        decoration: const InputDecoration(
                          labelText: 'Email ou numéro WhatsApp',
                          hintText: 'vous@exemple.ci ou +2250708000000',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          OutlinedButton(
                            onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/auth');
                              }
                            },
                            child: const Text('Annuler'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              key: const Key('forgot_request_button'),
                              onPressed: (_isRequesting || _cooldownSec > 0)
                                  ? null
                                  : _requestReset,
                              child: _isRequesting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _cooldownSec > 0
                                          ? 'Réessayer dans ${_cooldownSec}s'
                                          : 'Recevoir le code (6 chiffres)',
                                    ),
                            ),
                          ),
                        ],
                      ),
                      if (_resetRequest != null) ...<Widget>[
                        const SizedBox(height: 18),
                        const Divider(),
                        const SizedBox(height: 14),
                        Container(
                          key: const Key('forgot_status_banner'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _resetRequest!.simulated &&
                                    _resetRequest!.devResetCode != null
                                ? AkwabaColors.goldSoft
                                : AkwabaColors.lagoonSoft,
                            borderRadius:
                                BorderRadius.circular(AkwabaRadii.sm),
                          ),
                          child: Text(
                            _resetRequest!.simulated &&
                                    _resetRequest!.devResetCode != null
                                ? 'Simulateur local — Code de réinitialisation : ${_resetRequest!.devResetCode}'
                                : _resetRequest!.message,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AkwabaColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('forgot_code_field'),
                          controller: _codeController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: 'Code à 6 chiffres',
                            hintText: '123456',
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('forgot_new_password_field'),
                          controller: _newPasswordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Nouveau mot de passe (min. 8 caractères)',
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          key: const Key('forgot_confirm_button'),
                          onPressed: _isConfirming ? null : _confirmReset,
                          child: _isConfirming
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Valider le nouveau mot de passe'),
                        ),
                      ],
                      if (_errorMessage != null) ...<Widget>[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AkwabaColors.dangerBg,
                            borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                            border: Border.all(
                              color: AkwabaColors.dangerBorder,
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AkwabaColors.dangerDark,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
