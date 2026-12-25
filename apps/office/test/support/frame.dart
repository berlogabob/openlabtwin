// Compares a screen with its FigCraft frame (design/figcraft/specs/<frame>_<light|dark>.json): every text of the frame
// is on the screen, in the same order, and has the size and colour the frame names, and the same segment is chosen. The idea and the spec format come
// from anthorum/anthorum (design/figcraft/SPEC.md).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef FrameText = ({String text, String? style, String? color});

const _keys = {
  'text': ['v'], 'appbar': ['v', 'sub'], 'button': ['v'], 'chip': ['v'], 'pill': ['v'], 'fab': ['v'],
  'input': ['label', 'hint', 'v'], 'tile': ['title', 'sub'], 'segmented': ['items'], 'section': ['v'],
  'dialog': ['title'], 'tabs': ['items'],
};

List<FrameText> frameTexts(Map spec) {
  final out = <FrameText>[];
  void walk(Object? node) {
    if (node is List) node.forEach(walk);
    if (node is! Map) return;
    if (node['live'] == true) return; // a text with the time of day in it
    final type = node['t'];
    if (type != null && !_keys.containsKey(type) && !const {'row', 'col', 'icon', 'divider', 'spacer', 'bottomnav', 'box', 'switch', 'iconbtn', 'card'}.contains(type)) {
      throw ArgumentError('test/support/frame.dart does not read "$type" yet');
    }
    for (final key in _keys[type] ?? const <String>[]) {
      final v = node[key];
      for (final text in v is List ? v : [?v]) {
        out.add((
          text: text as String,
          style: node['style'] as String? ?? (type == 'appbar' ? 'titleLarge' : type == 'dialog' ? 'headlineSmall' : type == 'pill' ? 'labelMedium' : null),
          color: node['color'] as String?,
        ));
      }
    }
    walk(node['c']);
    walk(node['trail']);
    if (type == 'dialog') {
      for (final label in [node['cancel'] ?? 'Cancel', node['action']]) {
        out.add((text: label as String, style: null, color: null));
      }
    }
  }

  for (final part in ['top', 'body', 'bottom']) {
    walk(spec[part]);
  }
  for (final o in spec['overlay'] as List? ?? const []) {
    walk((o as Map)['node']);
  }
  return out;
}

Map readFrame(String frame, Brightness mode) =>
    jsonDecode(File('../../design/figcraft/specs/${frame}_${mode.name}.json').readAsStringSync()) as Map;

/// What differs, one line each; empty when the screen matches its frame.
List<String> compareWithFrame(WidgetTester tester, String frame, Brightness mode) {
  final tokens = jsonDecode(File('../../design/tokens/tokens.json').readAsStringSync()) as Map;
  final screen = [
    for (final e in tester.elementList(find.byType(RichText)))
      (span: (e.widget as RichText).text, at: (e.renderObject! as RenderBox).localToGlobal(Offset.zero)),
    // what is typed in a field
    for (final e in tester.elementList(find.byType(EditableText)))
      (
        span: TextSpan(text: (e.widget as EditableText).controller.text, style: (e.widget as EditableText).style) as InlineSpan,
        at: (e.findRenderObject()! as RenderBox).localToGlobal(Offset.zero),
      ),
  ]..sort((a, b) => (a.at.dy - b.at.dy).abs() > 4 ? a.at.dy.compareTo(b.at.dy) : a.at.dx.compareTo(b.at.dx));
  final problems = <String>[];
  final spec = readFrame(frame, mode);
  var next = 0;
  for (final t in frameTexts(spec)) {
    var i = screen.indexWhere((s) => s.span.toPlainText() == t.text, next);
    if (i < 0) {
      // a chip, or a number and a button, sits beside a two-line row, so its order by height is loose
      i = screen.indexWhere((s) => s.span.toPlainText() == t.text);
      if (i < 0 || next - i > 3) {
        problems.add('not on the screen${i < 0 ? '' : ' in this order'}: ${t.text}');
        continue;
      }
    } else {
      next = i + 1;
    }
    final style = screen[i].span.style;
    final size = t.style == null ? null : ((tokens['type'] as Map)[t.style] as Map)['size'];
    if (size != null && style?.fontSize != (size as num).toDouble()) problems.add('${t.text}: size ${style?.fontSize}, the frame says ${t.style} ($size)');
    final color = t.color == null ? null : ((tokens['palette'] as Map)[t.color] as Map)[mode.name] as String;
    if (color != null && style?.color?.toARGB32() != int.parse('FF${color.substring(1)}', radix: 16)) {
      problems.add('${t.text}: colour ${style?.color}, the frame says ${t.color} ($color)');
    }
  }
  final chosen = [
    for (final e in find.byWidgetPredicate((w) => w is SegmentedButton).evaluate())
      [for (final (i, s) in (e.widget as SegmentedButton).segments.indexed) if ((e.widget as SegmentedButton).selected.contains(s.value)) i].firstOrNull,
  ];
  final framed = _selected(spec);
  if ('$framed' != '$chosen') problems.add('chosen segments $chosen, the frame says $framed');
  return problems;
}

/// The chosen position of each segmented control, as the builder reads it (0 when not named).
List<Object?> _selected(Object? node) => switch (node) {
      {'t': 'segmented'} => [node['sel'] ?? 0],
      Map() => [for (final v in node.values) ..._selected(v)],
      List() => [for (final v in node) ..._selected(v)],
      _ => const [],
    };
