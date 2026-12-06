import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../../../core/ws/realtime_socket.dart';
import '../../application/payment_orchestrator.dart';
import '../../data/payment_models.dart';

/// Step 1 modal: lets the member pick a GeniusPay operator, preview dynamic
/// fees, confirm their Mobile Money number, and initiate checkout.
class GeniusPayPreCheckoutSheet extends StatefulWidget {
  const GeniusPayPreCheckoutSheet({
    super.key,
    required this.itemCode,
    required this.itemTitle,
    required this.amountXof,
    required this.paymentMethods,
    required this.initialMethodCode,
    required this.initialPhone,
    required this.onCreateSession,
  });

  final String itemCode;
  final String itemTitle;
  final int amountXof;
  final List<PaymentMethodInfo> paymentMethods;
  final String initialMethodCode;
  final String initialPhone;
  final Future<CheckoutSession> Function(String methodCode, String phone)
      onCreateSession;

  @override
  State<GeniusPayPreCheckoutSheet> createState() =>
      _GeniusPayPreCheckoutSheetState();
}

class _GeniusPayPreCheckoutSheetState extends State<GeniusPayPreCheckoutSheet> {
  late String _selectedMethodCode;
  late final TextEditingController _phoneController;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedMethodCode = widget.initialMethodCode;
    final defaultPhone = widget.initialPhone.trim().isNotEmpty
        ? widget.initialPhone.trim()
        : '+2250708112233';
    _phoneController = TextEditingController(text: defaultPhone);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  PaymentMethodInfo? get _selectedMethod {
    for (final method in widget.paymentMethods) {
      if (method.code == _selectedMethodCode) {
        return method;
      }
    }
    return widget.paymentMethods.isNotEmpty
        ? widget.paymentMethods.first
        : null;
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    if (widget.amountXof < 200) {
      setState(() {
        _errorText = 'Montant minimum GeniusPay : 200 FCFA.';
      });
      return;
    }

    final normalizedPhone =
        FrenchFormatters.normalizePhoneE164(_phoneController.text) ??
            _phoneController.text.trim();
    if (_selectedMethodCode != 'card' && normalizedPhone.length < 8) {
      setState(() {
        _errorText =
            'Entrez un numéro Mobile Money valide (ex. +2250700000000).';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final session =
          await widget.onCreateSession(_selectedMethodCode, normalizedPhone);
      if (mounted) {
        Navigator.of(context).pop(session);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = 'Impossible de démarrer le paiement GeniusPay.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final method = _selectedMethod;
    final estimatedFees = method?.estimateFees(widget.amountXof) ?? 0;
    final estimatedNet = method?.estimateNetAmount(widget.amountXof) ??
        widget.amountXof;

    return Container(
      decoration: const BoxDecoration(
        color: AkwabaColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AkwabaRadii.lg)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AkwabaColors.borderStrong,
                  borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Paiement sécurisé GeniusPay • Côte d\'Ivoire',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AkwabaColors.terracottaDeep,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.itemTitle.isNotEmpty
                  ? widget.itemTitle
                  : 'Finaliser le paiement',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.md),
                border: Border.all(color: AkwabaColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Montant à payer',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AkwabaColors.inkSoft,
                      ),
                    ),
                  ),
                  Text(
                    FrenchFormatters.formatXof(widget.amountXof),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AkwabaColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Choisissez votre opérateur',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            ...widget.paymentMethods.map((item) {
              final selected = item.code == _selectedMethodCode;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  key: Key('payment_method_${item.code}'),
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  onTap: _submitting
                      ? null
                      : () => setState(() => _selectedMethodCode = item.code),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AkwabaColors.terracottaSoft
                          : AkwabaColors.surfaceTinted,
                      borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                      border: Border.all(
                        color: selected
                            ? AkwabaColors.terracotta
                            : AkwabaColors.border,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 20,
                          color: selected
                              ? AkwabaColors.terracotta
                              : AkwabaColors.inkMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                item.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AkwabaColors.ink,
                                ),
                              ),
                              if (item.badge.isNotEmpty)
                                Text(
                                  item.badge,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AkwabaColors.inkSoft,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            if (method != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'Estimation frais GeniusPay (${method.label}) : ~${FrenchFormatters.formatXof(estimatedFees)} • Net marchand : ${FrenchFormatters.formatXof(estimatedNet)}',
                key: const Key('checkout_fee_estimate_text'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AkwabaColors.inkSoft,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              key: const Key('checkout_phone_field'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Numéro Mobile Money (format international)',
                hintText: '+2250700000000',
              ),
            ),
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AkwabaColors.dangerBg,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(color: AkwabaColors.dangerBorder),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(
                    color: AkwabaColors.dangerDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('launch_geniuspay_button'),
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Lancer le paiement GeniusPay'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Step 2 modal: active GeniusPay checkout session hosting the in-app WebView,
/// external browser launcher, automatic background status polling, WebSocket
/// `payment_completed` listener, and strictly gated local Sandbox buttons.
class GeniusPayCheckoutSheet extends StatefulWidget {
  const GeniusPayCheckoutSheet({
    super.key,
    required this.orchestrator,
    required this.session,
    required this.itemTitle,
    required this.paymentMethod,
  });

  final PaymentOrchestrator orchestrator;
  final CheckoutSession session;
  final String itemTitle;
  final String paymentMethod;

  @override
  State<GeniusPayCheckoutSheet> createState() => _GeniusPayCheckoutSheetState();
}

class _GeniusPayCheckoutSheetState extends State<GeniusPayCheckoutSheet> {
  Timer? _pollTimer;
  StreamSubscription<WsEvent>? _wsSub;
  bool _isChecking = false;
  bool _isClosed = false;
  bool _showEmbeddedWebView = true;
  String _statusMessage = '';
  bool _isErrorStatus = false;

  @override
  void initState() {
    super.initState();
    final canSandbox = widget.orchestrator.canUseSandboxUi(widget.session);
    _statusMessage = canSandbox
        ? 'Session Simulateur local prête (${widget.paymentMethod}). Validez ci-dessous pour déclencher le Webhook HMAC-SHA256.'
        : 'Session GeniusPay (${widget.session.environment}) créée. Finalisez le paiement sur la page sécurisée GeniusPay ci-dessous, puis vérifiez le statut.';

    _wsSub = widget.orchestrator.wsEvents.listen((event) {
      if (event is WsPaymentCompleted &&
          event.reference == widget.session.reference) {
        unawaited(_handleWsCompleted(event));
      }
    });

    if (!canSandbox) {
      _pollTimer = Timer.periodic(
        widget.orchestrator.pollInterval,
        (_) => unawaited(_verifyStatus(silentIfPending: true)),
      );
    }
  }

  @override
  void dispose() {
    _isClosed = true;
    _pollTimer?.cancel();
    _wsSub?.cancel();
    super.dispose();
  }

  Future<void> _handleWsCompleted(WsPaymentCompleted event) async {
    final outcome = await widget.orchestrator.settleFromWsEvent(event);
    if (!mounted || _isClosed) {
      return;
    }
    _isClosed = true;
    _pollTimer?.cancel();
    Navigator.of(context).pop(outcome);
  }

  Future<void> _verifyStatus({bool silentIfPending = false}) async {
    if (_isChecking || _isClosed || !mounted) {
      return;
    }
    setState(() => _isChecking = true);
    try {
      final outcome = await widget.orchestrator.checkStatusOnce(
        widget.session.reference,
      );
      if (!mounted || _isClosed) {
        return;
      }

      if (outcome.isCompleted) {
        _isClosed = true;
        _pollTimer?.cancel();
        Navigator.of(context).pop(outcome);
        return;
      }

      if (outcome.status == CheckoutOutcomeStatus.failed) {
        _pollTimer?.cancel();
        setState(() {
          _isChecking = false;
          _isErrorStatus = true;
          _statusMessage = outcome.errorMessage ??
              'Transaction ${widget.session.reference} échouée ou annulée.';
        });
        return;
      }

      setState(() {
        _isChecking = false;
        if (!silentIfPending) {
          _isErrorStatus = false;
          _statusMessage =
              'Statut actuel sur GeniusPay : ${outcome.order?.status ?? 'pending'}. Terminez le paiement sur la page checkout puis revérifiez.';
        }
      });
    } on ApiException catch (e) {
      if (!mounted || _isClosed) {
        return;
      }
      setState(() {
        _isChecking = false;
        if (!silentIfPending) {
          _isErrorStatus = true;
          _statusMessage = e.message;
        }
      });
    } catch (_) {
      if (!mounted || _isClosed) {
        return;
      }
      setState(() {
        _isChecking = false;
        if (!silentIfPending) {
          _isErrorStatus = true;
          _statusMessage = 'Impossible de vérifier le statut pour le moment.';
        }
      });
    }
  }

  Future<void> _openExternalBrowser() async {
    final url = widget.session.checkoutUrl;
    if (url == null || url.isEmpty) {
      return;
    }
    final opened = await widget.orchestrator.launcher.openExternal(url);
    if (!mounted || _isClosed) {
      return;
    }
    if (!opened) {
      setState(() {
        _isErrorStatus = true;
        _statusMessage =
            'Impossible d’ouvrir le navigateur externe. Utilisez la page intégrée ci-dessous.';
      });
    }
  }

  Future<void> _completeSandbox(String outcomeChoice) async {
    if (_isChecking || _isClosed || !mounted) {
      return;
    }
    setState(() => _isChecking = true);
    try {
      final outcome = await widget.orchestrator.completeSandbox(
        session: widget.session,
        paymentMethod: widget.paymentMethod,
        outcome: outcomeChoice,
      );
      if (!mounted || _isClosed) {
        return;
      }
      if (outcome.isCompleted) {
        _isClosed = true;
        _pollTimer?.cancel();
        Navigator.of(context).pop(outcome);
        return;
      }
      setState(() {
        _isChecking = false;
        _isErrorStatus = true;
        _statusMessage =
            outcome.errorMessage ?? 'Simulation d’échec enregistrée.';
      });
    } on ApiException catch (e) {
      if (!mounted || _isClosed) {
        return;
      }
      setState(() {
        _isChecking = false;
        _isErrorStatus = true;
        _statusMessage = e.message;
      });
    } catch (_) {
      if (!mounted || _isClosed) {
        return;
      }
      setState(() {
        _isChecking = false;
        _isErrorStatus = true;
        _statusMessage =
            'Impossible de finaliser la simulation Sandbox pour le moment.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSandbox = widget.orchestrator.canUseSandboxUi(widget.session);
    final checkoutUrl = widget.session.checkoutUrl;

    return Container(
      decoration: const BoxDecoration(
        color: AkwabaColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AkwabaRadii.lg)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Paiement GeniusPay',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: AkwabaColors.terracottaDeep,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        widget.itemTitle.isNotEmpty
                            ? widget.itemTitle
                            : 'Finalisation de commande',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () {
                    _isClosed = true;
                    _pollTimer?.cancel();
                    Navigator.of(context).pop(
                      CheckoutOutcome(
                        status: CheckoutOutcomeStatus.cancelled,
                        reference: widget.session.reference,
                      ),
                    );
                  },
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                border: Border.all(color: AkwabaColors.border),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Référence GeniusPay',
                          style: TextStyle(
                            fontSize: 11,
                            color: AkwabaColors.inkMuted,
                          ),
                        ),
                        Text(
                          widget.session.reference,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    FrenchFormatters.formatXof(widget.session.amountXof),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AkwabaColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isErrorStatus
                    ? AkwabaColors.dangerBg
                    : AkwabaColors.goldSoft,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                border: Border.all(
                  color: _isErrorStatus
                      ? AkwabaColors.dangerBorder
                      : AkwabaColors.border,
                ),
              ),
              child: Text(
                _statusMessage,
                style: TextStyle(
                  fontSize: 13,
                  color: _isErrorStatus
                      ? AkwabaColors.dangerDark
                      : AkwabaColors.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (!canSandbox &&
                checkoutUrl != null &&
                checkoutUrl.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              if (_showEmbeddedWebView)
                SizedBox(
                  height: 280,
                  child: widget.orchestrator.launcher.buildInAppWebView(
                    checkoutUrl: checkoutUrl,
                    reference: widget.session.reference,
                    onRedirectDetected: (redirectUrl) {
                      unawaited(_verifyStatus());
                    },
                    onWebError: (_) {},
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('checkout_open_external_button'),
                onPressed: _openExternalBrowser,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Ouvrir la page de paiement GeniusPay'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  setState(() {
                    _showEmbeddedWebView = !_showEmbeddedWebView;
                  });
                },
                child: Text(
                  _showEmbeddedWebView
                      ? 'Masquer l’aperçu intégré'
                      : 'Afficher l’aperçu intégré',
                ),
              ),
            ],
            if (!canSandbox) ...<Widget>[
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('checkout_verify_status_button'),
                onPressed: _isChecking ? null : () => _verifyStatus(),
                icon: _isChecking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.verified_outlined, size: 18),
                label: const Text("J'ai payé — Vérifier le statut"),
              ),
            ],
            if (canSandbox) ...<Widget>[
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('sandbox_complete_success_button'),
                onPressed:
                    _isChecking ? null : () => _completeSandbox('success'),
                child: const Text('Confirmer le paiement (Webhook HMAC Sandbox)'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('sandbox_complete_fail_button'),
                onPressed:
                    _isChecking ? null : () => _completeSandbox('failed'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AkwabaColors.danger,
                  side: const BorderSide(color: AkwabaColors.dangerBorder),
                ),
                child: const Text('Simuler un échec / annulation'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
