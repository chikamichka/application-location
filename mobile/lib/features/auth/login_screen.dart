import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_session.dart';
import '../../core/translation_extension.dart';
import '../../shared/widgets/app_snackbar.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.prefilledEmail});

  final String? prefilledEmail;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final _passwordController = TextEditingController();

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.prefilledEmail ?? '');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await context.read<AuthSession>().login(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      // Pas de navigation explicite ici : AuthGate (voir main.dart) écoute
      // AuthSession et bascule automatiquement vers l'app une fois
      // `status == AuthStatus.authenticated`.
    } on ApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.showError(context, context.tr(e.message));
    }
    catch (e) {
      // Filet de sécurité : une exception qui n'est pas une ApiException
      // (ex. erreur de parsing) restait auparavant totalement silencieuse.
      if (!mounted) return;
      AppSnackbar.showError(context, 'Erreur inattendue : $e');
      debugPrint('Erreur non-ApiException : $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('auth.login_title'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.handyman, size: 48, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 12),
                Text(
                  context.tr('common.app_name'),
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: context.tr('auth.email_label'),
                    prefixIcon: const Icon(Icons.email_outlined),
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? context.tr('common.field_required')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: context.tr('auth.password_label'),
                    prefixIcon: const Icon(Icons.lock_outline),
                  ),
                  validator: (value) => (value == null || value.isEmpty)
                      ? context.tr('common.field_required')
                      : null,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(context.tr('auth.login_button')),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute(builder: (_) => const RegisterScreen()),
                          ),
                  child: Text(context.tr('auth.create_account_link')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
