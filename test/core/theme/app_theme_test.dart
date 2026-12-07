import 'dart:math' as math;

import 'package:field_orders/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _contrast(Color a, Color b) {
  final lighter = math.max(a.computeLuminance(), b.computeLuminance());
  final darker = math.min(a.computeLuminance(), b.computeLuminance());
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  for (final brightness in Brightness.values) {
    group('${brightness.name} theme', () {
      final colors = buildTheme(brightness).colorScheme;

      final pairs = {
        'text on the surface': (colors.onSurface, colors.surface),
        'secondary text on the surface': (
          colors.onSurfaceVariant,
          colors.surface,
        ),
        'links and accents on the surface': (colors.primary, colors.surface),
        'text on a primary button': (colors.onPrimary, colors.primary),
        'sent chip': (colors.primary, colors.primaryContainer),
        'draft chip': (colors.onSecondaryContainer, colors.secondaryContainer),
        'pending badge': (colors.onTertiaryContainer, colors.tertiaryContainer),
        'conflict badge': (colors.error, colors.errorContainer),
        'selected filter chip': (colors.onSecondary, colors.secondary),
      };

      pairs.forEach((name, colorsPair) {
        test('keeps $name readable', () {
          final (foreground, background) = colorsPair;

          expect(_contrast(foreground, background), greaterThanOrEqualTo(4.5));
        });
      });

      test('uses the brightness it was built for', () {
        expect(colors.brightness, brightness);
      });
    });
  }
}
