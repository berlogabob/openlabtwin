import 'package:material_ui/material_ui.dart';

import 'download.dart';
import 'pairing_logic.dart';
import 'scan_widget.dart';
import 'ui.dart';

class PairingPage extends StatefulWidget {
  const PairingPage({super.key, this.camera = true});
  final bool camera;

  @override
  State<PairingPage> createState() => _PairingPageState();
}

class _PairingPageState extends State<PairingPage> {
  final boxes = <String>[];
  final consoles = <String>[];
  int step = 0;

  @override
  Widget build(BuildContext context) {
    final scans = step == 0 ? boxes : consoles;
    final unique = scans
        .map((s) => normaliseSerial(s))
        .where((s) => s.isNotEmpty)
        .toSet();
    final result = matchPairs(boxes, consoles);
    return Scaffold(
      appBar: AppBar(title: const Text('Pair boxes and consoles')),
      body: PageBody(child: ListView(
        padding: const EdgeInsets.all(kSpace16),
        children: [
          if (step < 2) ...[
            Text(
              step == 0 ? 'Scan all boxes' : 'Scan all consoles',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            CodeCapture(
              key: ValueKey(step),
              camera: widget.camera,
              onCode: (code) => setState(() => scans.add(code)),
            ),
            const SizedBox(height: kSpace8),
            Text('${unique.length} scanned'),
            for (final serial in unique)
              ListTile(
                title: Text(serial),
                trailing: IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => scans.removeWhere((s) => normaliseSerial(s) == serial)),
                ),
              ),
            FilledButton(
              onPressed: () => setState(() => step++),
              child: Text(step == 0 ? 'Done with boxes' : 'Done with consoles'),
            ),
          ] else ...[
            Text(
              'Matched: ${result.matched.length} · Move: ${result.assignments.length} · Empty boxes: ${result.leftoverBoxes.length} · Consoles without a box: ${result.leftoverConsoles.length}',
            ),
            for (final (title, rows) in [
              ('Move console into box', [for (final (box, console) in result.assignments) 'Put console $console into box $box']),
              ('Matched', result.matched),
              ('Empty boxes left', result.leftoverBoxes),
              ('Consoles without a box', result.leftoverConsoles),
              ('Scanned twice', [for (final s in result.duplicateBoxes) 'Box $s', for (final s in result.duplicateConsoles) 'Console $s']),
            ])
              if (rows.isNotEmpty) ...[
                SectionTitle(title, indent: 0),
                for (final row in rows) ListTile(title: Text(row)),
              ],
            const SizedBox(height: kSpace16),
            Wrap(
              spacing: kSpace8,
              runSpacing: kSpace8,
              children: [
                FilledButton(
                  onPressed: () => downloadText(
                    'pairing.csv',
                    pairingCsv(result),
                    'text/csv;charset=utf-8',
                  ),
                  child: const Text('Download CSV'),
                ),
                OutlinedButton(
                  onPressed: () {
                    downloadText(
                      'sticker.html',
                      stickerHtml(result),
                      'text/html;charset=utf-8',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Open sticker.html and print it.'),
                      ),
                    );
                  },
                  child: const Text('Print stickers'),
                ),
                TextButton(
                  onPressed: () => setState(() => step = 1),
                  child: const Text('Back to consoles'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    boxes.clear();
                    consoles.clear();
                    step = 0;
                  }),
                  child: const Text('Start over'),
                ),
              ],
            ),
          ],
        ],
      )),
    );
  }
}
