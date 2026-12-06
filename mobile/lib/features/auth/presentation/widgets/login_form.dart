import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../application/auth_controller.dart';
import '../../data/phone_validator.dart';

class LoginForm extends ConsumerStatefulWidget {
  const LoginForm({
    super.key,
    required this.demoEnabled,
  });

  final bool demoEnabled;

  @override
  ConsumerState<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<LoginForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _userEdited = false;

  @override
  void initState() {
    super.initState();
    _prefillDemoIfNeeded();
  }

  @override
  void didUpdateWidget(covariant LoginForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.demoEnabled && widget.demoEnabled) {
      _prefillDemoIfNeeded();
    }
  }

  void _prefillDemoIfNeeded() {
    if (widget.demoEnabled &&
        !_userEdited &&
        _emailController.text.isEmpty &&
        _passwordController.text.isEmpty) {
      _emailController.text = 'kouame@akwaba.ci';
      _passwordController.text = 'Akwaba225!';
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    try {
      final user = await ref.read(authControllerProvider.notifier).login(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Akwaba ${user.name} !')),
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
    final isBusy = ref.watch(
      authControllerProvider.select((state) => state.isBusy),
    );

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextFormField(
            key: const Key('login_email_field'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Adresse email',
              hintText: 'vous@exemple.ci',
            ),
            onChanged: (_) => _userEdited = true,
            validator: (value) {
              if (value == null || !isValidEmail(value)) {
                return 'Adresse email invalide.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('login_password_field'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            autofillHints: const <String>[AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Mot de passe',
              hintText: 'Votre mot de passe',
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                tooltip: _obscurePassword
                    ? 'Afficher le mot de passe'
                    : 'Masquer le mot de passe',
              ),
            ),
            onChanged: (_) => _userEdited = true,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Veuillez saisir votre mot de passe.';
              }
              return null;
            },
          ),
          if (widget.demoEnabled) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AkwabaColors.goldSoft,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
              ),
              child: const Text(
                'Compte démo pré-rempli : kouame@akwaba.ci / Akwaba225!',
                style: TextStyle(
                  fontSize: 12,
                  color: AkwabaColors.inkSoft,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('forgot_password_link'),
              onPressed: isBusy
                  ? null
                  : () {
                      context.push(
                        '/auth/forgot-password',
                        extra: _emailController.text.trim(),
                      );
                    },
              child: const Text('Mot de passe oublié ?'),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('login_submit_button'),
            onPressed: isBusy ? null : _submit,
            child: isBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Se connecter'),
          ),
        ],
      ),
    );
  }
}
