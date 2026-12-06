import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/legal_modal.dart';
import '../../application/auth_controller.dart';
import '../../data/auth_models.dart';
import '../../data/phone_validator.dart';

class RegisterForm extends ConsumerStatefulWidget {
  const RegisterForm({super.key});

  @override
  ConsumerState<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends ConsumerState<RegisterForm> {
  static const List<String> _intentions = <String>[
    'Relation sérieuse',
    'Mariage & Valeurs',
    'Sorties & Découverte',
    'Connexion Diaspora-Pays',
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController(text: '27');
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _referralController = TextEditingController();

  String _gender = 'man';
  String _lookingFor = 'women';
  String _commune = 'Cocody • Riviera';
  String _intention = 'Relation sérieuse';
  bool _acceptedTerms = false;
  bool _obscurePassword = true;
  String? _termsError;
  late final TapGestureRecognizer _legalRecognizer;

  @override
  void initState() {
    super.initState();
    _legalRecognizer = TapGestureRecognizer()
      ..onTap = () => showLegalModal(context);
  }

  @override
  void dispose() {
    _legalRecognizer.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  List<DropdownMenuItem<String>> _buildCommuneItems(AppMeta meta) {
    final items = <String>[
      ...meta.communes,
      ...meta.cities.where((c) => c != 'Abidjan'),
      ...meta.diasporaHubs,
    ];
    final seen = <String>{};
    final unique = items.where(seen.add).toList(growable: false);
    return unique
        .map(
          (location) => DropdownMenuItem<String>(
            value: location,
            child: Text(location),
          ),
        )
        .toList(growable: false);
  }

  Future<void> _submit(AppMeta meta) async {
    final validForm = _formKey.currentState?.validate() ?? false;
    if (!_acceptedTerms) {
      setState(() {
        _termsError =
            'Vous devez accepter les CGU, la politique de confidentialité et certifier avoir 18 ans ou plus.';
      });
    } else if (_termsError != null) {
      setState(() => _termsError = null);
    }

    if (!validForm || !_acceptedTerms) {
      return;
    }

    final normalizedPhone = normalizePhoneE164(_phoneController.text) ??
        _phoneController.text.trim();
    final age = int.tryParse(_ageController.text.trim()) ?? 27;
    final city = resolveCityFromCommune(_commune, meta);

    try {
      await ref.read(authControllerProvider.notifier).register(
            RegisterRequest(
              email: _emailController.text.trim(),
              password: _passwordController.text,
              name: _nameController.text.trim(),
              age: age,
              gender: _gender,
              lookingFor: _lookingFor,
              commune: _commune,
              city: city,
              intention: _intention,
              phone: normalizedPhone,
              referralCodeUsed: _referralController.text.trim(),
              acceptedTerms: true,
            ),
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bienvenue sur AKWABA ! +50 Cauris offerts.'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AkwabaColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final meta = authState.meta;
    final isBusy = authState.isBusy;
    final communeItems = _buildCommuneItems(meta);
    final selectedCommune =
        communeItems.any((item) => item.value == _commune)
            ? _commune
            : meta.communes.first;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                flex: 3,
                child: TextFormField(
                  key: const Key('register_name_field'),
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Prénom',
                    hintText: 'Ex: Saliou',
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Prénom requis.';
                    }
                    if (trimmed.length > 80) {
                      return 'Maximum 80 caractères.';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextFormField(
                  key: const Key('register_age_field'),
                  controller: _ageController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Âge (18+)',
                    hintText: '27',
                  ),
                  validator: (value) {
                    final age = int.tryParse(value?.trim() ?? '');
                    if (age == null || age < 18 || age > 100) {
                      return '18+ requis';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: const Key('register_gender_field'),
                  initialValue: _gender,
                  decoration: const InputDecoration(labelText: 'Je suis'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'man', child: Text('Homme')),
                    DropdownMenuItem<String>(
                      value: 'woman',
                      child: Text('Femme'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'nonbinary',
                      child: Text('Autre'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _gender = value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: const Key('register_looking_for_field'),
                  initialValue: _lookingFor,
                  decoration: const InputDecoration(
                    labelText: 'Je souhaite rencontrer',
                  ),
                  isExpanded: true,
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                      value: 'women',
                      child: Text('Des femmes'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'men',
                      child: Text('Des hommes'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'everyone',
                      child: Text('Tout le monde'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _lookingFor = value);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('register_commune_field'),
            initialValue: selectedCommune,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Commune / Hub'),
            items: communeItems,
            onChanged: (value) {
              if (value != null) {
                setState(() => _commune = value);
              }
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('register_intention_field'),
            initialValue: _intention,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Intention'),
            items: _intentions
                .map(
                  (item) => DropdownMenuItem<String>(
                    value: item,
                    child: Text(item),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value != null) {
                setState(() => _intention = value);
              }
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('register_email_field'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'vous@exemple.ci',
            ),
            validator: (value) {
              if (value == null || !isValidEmail(value)) {
                return 'Adresse email invalide.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('register_phone_field'),
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Numéro WhatsApp (+225 / Intl)',
              hintText: '+225 07 08 00 00 00',
            ),
            validator: (value) {
              if (normalizePhoneE164(value) == null) {
                return 'Numéro WhatsApp invalide (format attendu : +2250700000000 ou 0700000000).';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('register_password_field'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Mot de passe',
              hintText: 'Min. 8 caractères',
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.length < 8) {
                return 'Le mot de passe doit contenir au moins 8 caractères.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('register_referral_field'),
            controller: _referralController,
            decoration: const InputDecoration(
              labelText: 'Code parrain (optionnel)',
              hintText: 'Ex: AKW-AYA225',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Checkbox(
                key: const Key('register_terms_checkbox'),
                value: _acceptedTerms,
                onChanged: (checked) {
                  setState(() {
                    _acceptedTerms = checked ?? false;
                    if (_acceptedTerms) {
                      _termsError = null;
                    }
                  });
                },
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AkwabaColors.inkSoft,
                            height: 1.4,
                          ),
                      children: <InlineSpan>[
                        const TextSpan(
                          text: "J'ai 18 ans ou plus et j'accepte les ",
                        ),
                        TextSpan(
                          text:
                              'CGU & Politique de confidentialité (ARTCI / RGPD).',
                          style: const TextStyle(
                            color: AkwabaColors.terracotta,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                          ),
                          recognizer: _legalRecognizer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_termsError != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              _termsError!,
              style: const TextStyle(
                color: AkwabaColors.danger,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('register_submit_button'),
            onPressed: isBusy ? null : () => _submit(meta),
            child: isBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Créer mon compte (+50 Cauris offerts)'),
          ),
        ],
      ),
    );
  }
}
