import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ApiKeyScreen extends ConsumerStatefulWidget {
  const ApiKeyScreen({super.key});

  @override
  ConsumerState<ApiKeyScreen> createState() => _ApiKeyScreenState();
}

class _ApiKeyScreenState extends ConsumerState<ApiKeyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  var _hidden = true;
  var _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref.read(authProvider.notifier).saveApiKey(_controller.text);
    if (mounted) context.go(loginPath);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider).value;
    final canGoBack = auth is SignedOut;
    final rejected = auth is NeedsApiKey && auth.rejected;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.apiKey)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (rejected) ...[
                Text(
                  context.l10n.apiKeyRejected,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                context.l10n.apiKeyIntro,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _controller,
                obscureText: _hidden,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: context.l10n.apiKey,
                  suffixIcon: IconButton(
                    tooltip: _hidden
                        ? context.l10n.showKey
                        : context.l10n.hideKey,
                    icon: Icon(
                      _hidden ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? context.l10n.enterApiKey
                    : null,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(context.l10n.saveKey),
              ),
              if (canGoBack)
                TextButton(
                  onPressed: _saving ? null : () => context.go(loginPath),
                  child: Text(context.l10n.backToLogin),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
