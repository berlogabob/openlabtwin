// The office's look: the theme from the design tokens, and the few parts every screen shares. Colours, sizes and radii
// come from tokens.g.dart (design/tokens/tokens.json); test/design_test.dart fails on a literal anywhere else.
import 'package:material_ui/material_ui.dart';

import 'logic.dart';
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
Future<bool> confirm(BuildContext context, String question, {required String action, String cancel = 'Cancel', String detail = ''}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(question),
        content: detail.isEmpty ? null : Text(detail),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// How a page works, behind an info button, so the page itself starts with its content.
class HelpButton extends StatelessWidget {
  const HelpButton({super.key, required this.title, required this.paragraphs});
  final String title;
  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: title,
        icon: const Icon(Icons.info_outline),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: SelectionArea(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, spacing: kSpace12, children: [
                  for (final p in paragraphs) Text(p),
                ]),
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
          ),
        ),
      );
}

/// A table wider than the screen: the scroll bar stays in sight, so staff see that there is more to the right.
class WideTable extends StatefulWidget {
  const WideTable({super.key, required this.child});
  final Widget child;

  @override
  State<WideTable> createState() => _WideTableState();
}

class _WideTableState extends State<WideTable> {
  final sideways = ScrollController();

  @override
  void dispose() {
    sideways.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
        controller: sideways,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: sideways,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: kSpace16),
          child: widget.child,
        ),
      );
}

/// A long form as a page of its own: a close button and the title above, Delete and Save below.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.title, required this.children, required this.onSave, this.onDelete});
  final String title;
  final List<Widget> children;
  final VoidCallback onSave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(leading: const CloseButton(), title: Text(title)),
        body: PageBody(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpace16),
            child: Column(spacing: kSpace12, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
        bottomNavigationBar: ActionBar(children: [
          if (onDelete != null) TextButton(onPressed: onDelete, child: const Text('Delete')),
          FilledButton(onPressed: onSave, child: const Text('Save')),
        ]),
      );
}

/// The buttons that end a form, always in reach at the bottom of the page.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: SafeArea(
          top: false,
          child: Align(
            heightFactor: 1,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 840),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: kSpace16, vertical: kSpace12),
              child: Wrap(alignment: WrapAlignment.end, spacing: kSpace8, runSpacing: kSpace8, children: children),
            ),
          ),
        ),
      );
}

typedef PlayWindow = ({DateTime? from, DateTime? to, String? fromTime, String? toTime});

/// When a TV page or a wall entry plays: the days and the times of the day; an empty field sets no limit.
class PlayWindowFields extends StatelessWidget {
  const PlayWindowFields({super.key, required this.value, required this.onChanged});
  final PlayWindow value;
  final ValueChanged<PlayWindow> onChanged;

  Widget _day(BuildContext context, String label, DateTime? day, ValueChanged<DateTime?> set) => Expanded(
        child: PickField(
          label: label,
          value: day == null ? '' : dayLabel(day),
          icon: Icons.event,
          onClear: () => set(null),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: day ?? DateTime.now(), firstDate: DateTime(2026), lastDate: DateTime(2035));
            if (d != null) set(d);
          },
        ),
      );

  Widget _time(BuildContext context, String label, String? time, ValueChanged<String?> set) => Expanded(
        child: PickField(
          label: label,
          value: time ?? '',
          icon: Icons.schedule,
          onClear: () => set(null),
          onTap: () async {
            final t = await showTimePicker(
              context: context,
              initialTime: time == null
                  ? const TimeOfDay(hour: 17, minute: 0)
                  : TimeOfDay(hour: int.parse(time.substring(0, 2)), minute: int.parse(time.substring(3, 5))),
            );
            if (t != null) set('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Column(spacing: kSpace12, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(spacing: kSpace12, children: [
        _day(context, 'From day', v.from, (d) => onChanged((from: d, to: v.to, fromTime: v.fromTime, toTime: v.toTime))),
        _day(context, 'Until day', v.to, (d) => onChanged((from: v.from, to: d, fromTime: v.fromTime, toTime: v.toTime))),
      ]),
      Row(spacing: kSpace12, children: [
        _time(context, 'From time', v.fromTime, (t) => onChanged((from: v.from, to: v.to, fromTime: t, toTime: v.toTime))),
        _time(context, 'Until time', v.toTime, (t) => onChanged((from: v.from, to: v.to, fromTime: v.fromTime, toTime: t))),
      ]),
      const Text('Empty fields set no limit.'),
    ]);
  }
}

/// The two days a report covers.
class PeriodFields extends StatelessWidget {
  const PeriodFields({super.key, required this.from, required this.to, required this.onChanged});
  final DateTime from, to;
  final void Function(DateTime from, DateTime to) onChanged;

  @override
  Widget build(BuildContext context) {
    Widget day(String label, DateTime d, ValueChanged<DateTime> set) => Expanded(
          child: PickField(
            label: label,
            value: dayLabel(d),
            icon: Icons.event,
            onTap: () async {
              final picked = await showDatePicker(context: context, initialDate: d, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (picked != null) set(picked);
            },
          ),
        );
    return Row(spacing: kSpace12, children: [
      day('From', from, (d) => onChanged(d, to)),
      day('To', to, (d) => onChanged(from, d)),
    ]);
  }
}
