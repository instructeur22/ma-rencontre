import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../application/auth_controller.dart';
import '../../data/auth_models.dart';
import '../../data/auth_repository.dart';
import '../../data/phone_validator.dart';

class WhatsAppOtpScreen extends ConsumerStatefulWidget {
  const WhatsAppOtpScreen({
    super.key,
    this.initialPhone,
  });

  final String? initialPhone;

  @override
  ConsumerState<WhatsAppOtpScreen> createState() => _WhatsAppOtpScreenState();
}

class _WhatsAppOtpScreenState extends ConsumerState<WhatsAppOtpScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  OtpRequestResponse? _otpResponse;
  bool _isSending = false;
  bool _isVerifying = false;
  String? _errorMessage;
  int _cooldownSec = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    final userPhone = ref.read(authControllerProvider).user?.phone ?? '';
    _phoneController.text =
        (widget.initialPhone != null && widget.initialPhone!.isNotEmpty)
            ? widget.initialPhone!
            : userPhone;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _phoneController.dispose();
    _codeController.dispose();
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

  Future<void> _requestOtp() async {
    final normalized = normalizePhoneE164(_phoneController.text);
    if (normalized == null) {
      setState(() {
        _errorMessage =
            'Numéro WhatsApp invalide (format attendu : +2250700000000 ou 0700000000).';
      });
      return;
    }

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    try {
      final response =
          await ref.read(authRepositoryProvider).requestPhoneOtp(normalized);
      if (!mounted) {
        return;
      }
      setState(() {
        _otpResponse = response;
        _phoneController.text = response.phone;
        _isSending = false;
      });
      _startCooldown(45);
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSending = false;
        _errorMessage = e.message;
      });
      if (e.statusCode == 429 || e.code == 'OTP_COOLDOWN') {
        _startCooldown(e.retryAfterSec ?? 45);
      }
    }
  }

  Future<void> _verifyOtp() async {
    final phone = _otpResponse?.phone ??
        normalizePhoneE164(_phoneController.text) ??
        _phoneController.text.trim();
    final code = _codeController.text.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _errorMessage = 'Veuillez saisir un code à 6 chiffres.';
      });
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .verifyPhoneOtp(phone: phone, code: code);
      if (!mounted) {
        return;
      }
      setState(() => _isVerifying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Numéro WhatsApp vérifié ! Score de confiance : ${result.trustScore}/100',
          ),
        ),
      );
      if (context.canPop()) {
        context.pop();
      }
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isVerifying = false;
        _errorMessage = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vérification WhatsApp OTP'),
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
                        'Bouclier Babi • +15 points de confiance',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AkwabaColors.lagoon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Vérification WhatsApp OTP (+225 / Diaspora)',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Recevez un code à 6 chiffres sur WhatsApp pour sécuriser votre compte et renforcer votre score de confiance.',
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        key: const Key('otp_phone_field'),
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Numéro WhatsApp (+225 / Intl)',
                          hintText: '+225 07 08 00 00 00',
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('otp_send_button'),
                        onPressed:
                            (_isSending || _cooldownSec > 0) ? null : _requestOtp,
                        child: _isSending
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
                                    : 'Envoyer code',
                              ),
                      ),
                      if (_otpResponse != null) ...<Widget>[
                        const SizedBox(height: 18),
                        const Divider(),
                        const SizedBox(height: 14),
                        if (_otpResponse!.simulated &&
                            _otpResponse!.devOtpCode != null)
                          Container(
                            key: const Key('otp_dev_banner'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AkwabaColors.goldSoft,
                              borderRadius:
                                  BorderRadius.circular(AkwabaRadii.sm),
                              border: Border.all(color: AkwabaColors.border),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    'Mode simulateur local — Code OTP WhatsApp : ${_otpResponse!.devOtpCode}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AkwabaColors.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  key: const Key('otp_autofill_button'),
                                  onPressed: () {
                                    _codeController.text =
                                        _otpResponse!.devOtpCode!;
                                  },
                                  child: const Text('Remplir'),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AkwabaColors.lagoonSoft,
                              borderRadius:
                                  BorderRadius.circular(AkwabaRadii.sm),
                            ),
                            child: Text(
                              'Code envoyé sur WhatsApp au ${_otpResponse!.phone} (valable 5 min).',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AkwabaColors.lagoon,
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('otp_code_field'),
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
                        FilledButton(
                          key: const Key('otp_verify_button'),
                          onPressed: _isVerifying ? null : _verifyOtp,
                          child: _isVerifying
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Valider OTP'),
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
