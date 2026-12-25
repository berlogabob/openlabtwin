// Fills "palette" in design/tokens/tokens.json from its "seeds". Run from apps/office after changing a seed:
//   dart run tool/palette.dart && python3 ../../scripts/design_tokens.py
import 'dart:convert';
import 'dart:io';

import 'package:material_color_utilities/material_color_utilities.dart';

String _hex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
int _argb(String hex) => 0xFF000000 | int.parse(hex.substring(1), radix: 16);

/// The Material 3 roles, then four roles for every other seed: the colour, the text on it, its quiet container and the
/// text on that. The brand red is one of those: Material's primary, which fills the buttons, is ink instead, because a red
/// Save button reads as an error. The surfaces take the hue of the `paper` seed with little or no colour.
Map<String, Map<String, String>> palette(Map<String, String> seeds) {
  final brand = Hct.fromInt(_argb(seeds['brand']!)), paper = Hct.fromInt(_argb(seeds['paper']!));
  DynamicScheme scheme(bool isDark) => DynamicScheme(
        sourceColorHct: brand,
        variant: Variant.tonalSpot,
        isDark: isDark,
        contrastLevel: 0,
        primaryPalette: TonalPalette.of(brand.hue, brand.chroma),
        secondaryPalette: TonalPalette.of(paper.hue, 10),
        tertiaryPalette: TonalPalette.of(brand.hue + 60, 24),
        neutralPalette: TonalPalette.of(paper.hue, 1.5),
        neutralVariantPalette: TonalPalette.of(paper.hue, 5),
      );
  final light = scheme(false), dark = scheme(true);
  final roles = {
    'primary': MaterialDynamicColors.primary,
    'onPrimary': MaterialDynamicColors.onPrimary,
    'primaryContainer': MaterialDynamicColors.primaryContainer,
    'onPrimaryContainer': MaterialDynamicColors.onPrimaryContainer,
    'secondary': MaterialDynamicColors.secondary,
    'onSecondary': MaterialDynamicColors.onSecondary,
    'secondaryContainer': MaterialDynamicColors.secondaryContainer,
    'onSecondaryContainer': MaterialDynamicColors.onSecondaryContainer,
    'tertiary': MaterialDynamicColors.tertiary,
    'onTertiary': MaterialDynamicColors.onTertiary,
    'tertiaryContainer': MaterialDynamicColors.tertiaryContainer,
    'onTertiaryContainer': MaterialDynamicColors.onTertiaryContainer,
    'error': MaterialDynamicColors.error,
    'onError': MaterialDynamicColors.onError,
    'errorContainer': MaterialDynamicColors.errorContainer,
    'onErrorContainer': MaterialDynamicColors.onErrorContainer,
    'surface': MaterialDynamicColors.surface,
    'onSurface': MaterialDynamicColors.onSurface,
    'onSurfaceVariant': MaterialDynamicColors.onSurfaceVariant,
    'surfaceContainerLowest': MaterialDynamicColors.surfaceContainerLowest,
    'surfaceContainerLow': MaterialDynamicColors.surfaceContainerLow,
    'surfaceContainer': MaterialDynamicColors.surfaceContainer,
    'surfaceContainerHigh': MaterialDynamicColors.surfaceContainerHigh,
    'surfaceContainerHighest': MaterialDynamicColors.surfaceContainerHighest,
    'outline': MaterialDynamicColors.outline,
    'outlineVariant': MaterialDynamicColors.outlineVariant,
    'inverseSurface': MaterialDynamicColors.inverseSurface,
    'onInverseSurface': MaterialDynamicColors.inverseOnSurface,
    'inversePrimary': MaterialDynamicColors.inversePrimary,
    'scrim': MaterialDynamicColors.scrim,
    'shadow': MaterialDynamicColors.shadow,
  };
  final out = {
    for (final MapEntry(:key, :value) in roles.entries) key: {'light': _hex(value.getArgb(light)), 'dark': _hex(value.getArgb(dark))},
  };
  final ink = TonalPalette.of(paper.hue, 5);
  const inkTones = {
    'primary': (15, 92), 'onPrimary': (100, 10), 'primaryContainer': (88, 30), 'onPrimaryContainer': (10, 92), 'inversePrimary': (85, 30),
  };
  for (final MapEntry(:key, :value) in inkTones.entries) {
    out[key] = {'light': _hex(ink.get(value.$1)), 'dark': _hex(ink.get(value.$2))};
  }
  for (final MapEntry(:key, :value) in seeds.entries) {
    if (key == 'paper') continue;
    final c = Hct.fromInt(_argb(value));
    // 48 is the chroma Material gives an accent; a seed that is stronger keeps its own.
    final tones = TonalPalette.of(c.hue, c.chroma < 48 ? 48 : c.chroma);
    final quiet = TonalPalette.of(c.hue, 32); // at full strength a light container is neon
    Map<String, String> role(int light, int dark, [TonalPalette? p]) =>
        {'light': _hex((p ?? tones).get(light)), 'dark': _hex((p ?? tones).get(dark))};
    final cap = key[0].toUpperCase() + key.substring(1);
    out[key] = role(40, 80);
    out['on$cap'] = role(100, 20);
    out['${key}Container'] = role(90, 30, quiet);
    out['on${cap}Container'] = role(30, 90, quiet);
  }
  return out;
}

void main() {
  final file = File('../../design/tokens/tokens.json');
  final tokens = (jsonDecode(file.readAsStringSync()) as Map).cast<String, Object?>();
  tokens['palette'] = palette((tokens['seeds'] as Map).cast<String, String>());
  file.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(tokens)}\n');
}
