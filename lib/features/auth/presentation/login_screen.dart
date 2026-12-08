import 'package:field_orders/core/config/app_info.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/features/auth/domain/pending_changes_exception.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _submitting = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .login(_email.text.trim(), _password.text);
    } on ApiException catch (error) {
      if (mounted) _showError(_describe(error));
    } on PendingChangesException catch (error) {
      if (mounted) _showError(context.l10n.loginPendingChanges(error.email));
    }
  }

  void _showError(String message) {
    setState(() {
      _submitting = false;
      _error = message;
    });
  }

  String _describe(ApiException error) => switch (error) {
    WrongCredentialsException() => context.l10n.loginWrongCredentials,
    NetworkException() => context.l10n.loginOffline,
    RateLimitedException(:final retryAfter) =>
      retryAfter == null
          ? context.l10n.tooManyAttempts
          : context.l10n.tooManyAttemptsWait(retryAfter.inSeconds),
    ValidationException(:final fieldErrors) =>
      fieldErrors.values.expand((messages) => messages).join('\n'),
    _ => error.message,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: SizedBox.square(
                    dimension: 64,
                    child: Icon(
                      Icons.inventory_2_outlined,
                      size: 32,
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(appName, style: theme.textTheme.headlineLarge),
              const SizedBox(height: 12),
              Text(
                context.l10n.loginSubtitle,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),
              TextFormField(
                controller: _email,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: context.l10n.email),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? context.l10n.enterEmail
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(labelText: context.l10n.password),
                validator: (value) => (value == null || value.isEmpty)
                    ? context.l10n.enterPassword
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.colorScheme.onPrimary,
                        ),
                      )
                    : Text(context.l10n.signIn),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _submitting ? null : () => context.go(apiKeyPath),
                child: Text(context.l10n.changeApiKey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
