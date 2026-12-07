import 'package:field_orders/core/l10n/locale_controller.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _menuWidth = 280.0;
const _buttonSize = 44.0;

class UserMenuButton extends ConsumerWidget {
  const UserMenuButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = switch (ref.watch(authProvider).value) {
      SignedIn(:final user) => user,
      _ => null,
    };
    final colors = Theme.of(context).colorScheme;

    return MenuAnchor(
      // Right edges line up with the button instead of the menu hugging the
      // screen edge.
      alignmentOffset: const Offset(_buttonSize - _menuWidth, 8),
      menuChildren: [
        if (user != null) ...[_Header(user: user), const Divider(height: 1)],
        const _LanguageRow(),
        const Divider(height: 1),
        MenuItemButton(
          leadingIcon: const Icon(Icons.logout),
          onPressed: () => ref.read(authProvider.notifier).logout(),
          child: Text(context.l10n.signOut),
        ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: context.l10n.account,
        icon: const Icon(Icons.person_outline),
        style: IconButton.styleFrom(
          backgroundColor: colors.surface,
          side: BorderSide(color: colors.outlineVariant),
          minimumSize: const Size.square(_buttonSize),
        ),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

class _LanguageRow extends ConsumerWidget {
  const _LanguageRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final current = Localizations.localeOf(context).languageCode;
    return SizedBox(
      width: _menuWidth,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          spacing: 10,
          children: [
            Icon(Icons.language, color: colors.onSurfaceVariant),
            Expanded(
              child: Text(
                context.l10n.language,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            SegmentedButton<String>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                selectedBackgroundColor: colors.secondary,
                selectedForegroundColor: colors.onSecondary,
              ),
              segments: const [
                ButtonSegment(value: 'pt', label: Text('PT')),
                ButtonSegment(value: 'en', label: Text('EN')),
              ],
              selected: {current},
              onSelectionChanged: (selection) => ref
                  .read(localeControllerProvider.notifier)
                  .select(Locale(selection.first)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: _menuWidth,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          spacing: 12,
          children: [
            CircleAvatar(
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.primary,
              child: Text(
                _initials(user.displayName),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: Text(
                user.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) => name
    .split(' ')
    .where((part) => part.isNotEmpty)
    .take(2)
    .map((part) => part[0].toUpperCase())
    .join();
