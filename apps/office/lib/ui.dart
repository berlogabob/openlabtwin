// The office's look: the theme from the design tokens, and the few parts every screen shares. Colours, sizes and radii
// come from tokens.g.dart (design/tokens/tokens.json); test/design_test.dart fails on a literal anywhere else.
import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';

export 'tokens.g.dart';

ThemeData officeTheme(Brightness brightness) {
  final scheme = brightness == Brightness.dark ? darkScheme : lightScheme;
  return ThemeData(
    colorScheme: scheme,
    textTheme: labTextTheme,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: const InputDecorationThemeData(border: OutlineInputBorder()),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadiusSmall), side: BorderSide(color: scheme.outlineVariant)),
    ),
  );
}

/// How something is doing. Each tone is a pair: a container and the text on it.
enum Tone { good, warn, bad, info, neutral }

(Color, Color) toneColors(BuildContext context, Tone tone) {
  final lab = LabColors.of(context), scheme = Theme.of(context).colorScheme;
  return switch (tone) {
    Tone.good => (lab.successContainer, lab.onSuccessContainer),
    Tone.warn => (lab.warningContainer, lab.onWarningContainer),
    Tone.bad => (scheme.errorContainer, scheme.onErrorContainer),
    Tone.info => (lab.bookingContainer, lab.onBookingContainer),
    Tone.neutral => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
  };
}

/// The same tone as one colour, for text or an icon on the page itself.
Color toneColor(BuildContext context, Tone tone) {
  final lab = LabColors.of(context), scheme = Theme.of(context).colorScheme;
  return switch (tone) {
    Tone.good => lab.success,
    Tone.warn => lab.warning,
    Tone.bad => scheme.error,
    Tone.info => lab.booking,
    Tone.neutral => scheme.onSurfaceVariant,
  };
}

/// A database word as a label: "approved" is "Approved".
String capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A small label for a state: "Approved", "Requested".
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.tone = Tone.neutral});
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: kSpace8, vertical: kSpace4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(kRadiusSmall)),
      child: Text(capital(label), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground)),
    );
  }
}

/// The heading of a group of rows.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.indent = kSpace16});
  final String text;
  final double indent; // 0 in a form, whose list already has a margin

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(indent, kSpace16, indent, kSpace8),
          child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
        ),
      );
}

/// One line on how a device or server is doing: icon and words, so that colour is never the only sign.
class StatusLine extends StatelessWidget {
  const StatusLine(this.text, {super.key, required this.tone, this.trailing});
  final String text;
  final Tone tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
        titleTextStyle: Theme.of(context).textTheme.bodyMedium,
        leading: Icon(
          switch (tone) {
            Tone.good => Icons.check_circle,
            Tone.warn => Icons.warning_amber,
            Tone.bad => Icons.error,
            Tone.info => Icons.info,
            Tone.neutral => Icons.cloud_off,
          },
          color: toneColor(context, tone),
        ),
        title: Text(text, style: TextStyle(color: tone == Tone.good ? Theme.of(context).colorScheme.onSurface : toneColor(context, tone))),
        trailing: trailing,
      );
}

/// Keeps a page's rows and fields at a readable width on a wide screen.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 840), child: child),
      );
}

/// A field whose value is picked, not typed: a date or a time.
class PickField extends StatelessWidget {
  const PickField({super.key, required this.label, required this.value, required this.icon, required this.onTap, this.onClear});
  final String label, value;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(kRadiusExtraSmall),
          child: InputDecorator(
            isEmpty: value.isEmpty,
            decoration: InputDecoration(
              labelText: label,
              suffixIcon: value.isNotEmpty && onClear != null ? IconButton(tooltip: 'Clear', icon: const Icon(Icons.close), onPressed: onClear) : Icon(icon),
            ),
            child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
      );
}

/// Asks before something is removed for good.
Future<bool> confirm(BuildContext context, String question, {required String action, String detail = ''}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(question),
        content: detail.isEmpty ? null : Text(detail),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
        ],
      ),
    ) ??
    false;
