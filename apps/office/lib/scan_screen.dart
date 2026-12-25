import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'item_page.dart';
import 'logic.dart';
import 'places.dart';
import 'scan_logic.dart';
import 'scan_widget.dart';
import 'ui.dart';

class ScanButton extends StatelessWidget {
  const ScanButton({super.key, this.refs});
  final Refs? refs;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Scan',
    icon: const Icon(Icons.qr_code_scanner),
    onPressed: () async {
      try {
        final loaded = refs ?? await loadRefs();
        if (context.mounted) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => ScanPage(refs: loaded)),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Could not load: $e')));
        }
      }
    },
  );
}

class ScanPage extends StatefulWidget {
  const ScanPage({super.key, required this.refs, this.camera = true});
  final Refs refs;
  final bool camera;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  String? unknown;
  final search = TextEditingController();
  bool opening = false;

  Future<void> _code(String code) async {
    if (opening) return;
    final result = resolveCode(code, widget.refs.places, widget.refs.assets);
    if (result.kind == ScanKind.unknown) {
      setState(() {
        unknown = result.code;
        search.text = result.code;
      });
      return;
    }
    setState(() => unknown = null);
    opening = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => result.kind == ScanKind.place
            ? PlacePage(refs: widget.refs, place: result.row!)
            : AssetPage(refs: widget.refs, asset: result.row!),
      ),
    );
    opening = false;
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
    bool matches(Object? value) =>
        value != null && value.toString().toLowerCase().contains(query);
    return Scaffold(
      appBar: AppBar(title: const Text('Scan')),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.all(kSpace16),
          children: [
            CodeCapture(onCode: _code, camera: widget.camera),
            if (unknown != null) ...[
              const SizedBox(height: kSpace16),
              StatusLine('Not in the catalogue: $unknown', tone: Tone.warn),
              const Text('To add it: open the place it is in and use More options, Tag an item, typing this code.'),
              const SizedBox(height: kSpace16),
              TextField(
                controller: search,
                decoration: const InputDecoration(labelText: 'Search items and places'),
                onChanged: (_) => setState(() {}),
              ),
              if (query.isNotEmpty) ...[
                for (final item in widget.refs.items.where((i) => matches(i['name'])))
                  ListTile(
                    title: Text(item['name'] as String),
                    subtitle: const Text('Item'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => ItemPage(refs: widget.refs, item: item)),
                    ),
                  ),
                for (final place in widget.refs.places.where((p) => matches(p['name']) || matches(p['code'])))
                  ListTile(
                    title: Text(widget.refs.placeName(place['id'] as int)),
                    subtitle: const Text('Place'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => PlacePage(refs: widget.refs, place: place)),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class AssetPage extends StatefulWidget {
  const AssetPage({
    super.key,
    required this.refs,
    required this.asset,
    this.loadPlaces,
    this.loadHistory,
    this.loadPhotos,
    this.save,
  });
  final Refs refs;
  final Rec asset;
  final Future<List<Rec>> Function()? loadPlaces, loadHistory, loadPhotos;
  final Future<void> Function(List<Rec>)? save;

  @override
  State<AssetPage> createState() => _AssetPageState();
}

class _AssetPageState extends State<AssetPage> {
  late Future<(List<Rec>, List<Rec>)> data = _load();
  Future<(List<Rec>, List<Rec>)> _load() async => (
    await (widget.loadPlaces ?? assetPlaces)(),
    await (widget.loadHistory ??
        () => assetHistory(widget.asset['id'] as int))(),
  );

  late Future<List<Rec>> photos = widget.loadPhotos != null ? widget.loadPhotos!() : widget.loadHistory != null ? Future.value([]) : itemPhotos(widget.asset['item_id'] as int);

  String person(int? id) =>
      widget.refs.people.where((p) => p['id'] == id).firstOrNull?['name']
          as String? ??
      '?';

  @override
  Widget build(BuildContext context) {
    final refs = widget.refs;
    final asset = widget.asset;
    return Scaffold(
      appBar: AppBar(title: Text(asset['tag'] as String? ?? 'Asset')),
      body: FutureBuilder(
        future: data,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Could not load: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (places, history) = snap.data!;
          final location = places
              .where((p) => p['asset_id'] == asset['id'])
              .firstOrNull;
          final place = refs.places
              .where((p) => p['id'] == location?['place_id'])
              .firstOrNull;
          final personId = location?['person_id'] as int?;
          return PageBody(child: ListView(
            padding: const EdgeInsets.all(kSpace16),
            children: [
              Text('Tag: ${asset['tag'] ?? '—'}'),
              Text('Item: ${refs.itemNames[asset['item_id']] ?? '?'}'),
              Text('Serial: ${asset['serial'] ?? '—'}'),
              Text('Condition: ${capital('${asset['condition'] ?? '—'}')}'),
              const SectionTitle('Where it is now', indent: 0),
              if (place != null)
                ListTile(
                  title: Text(refs.placeName(place['id'] as int)),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlacePage(refs: refs, place: place),
                    ),
                  ),
                )
              else
                Text(
                  personId == null
                      ? 'Nowhere recorded'
                      : 'Held by ${person(personId)}',
                ),
              const SizedBox(height: kSpace8),
              Wrap(
                spacing: kSpace8,
                children: [
                  for (final action
                      in personId != null
                          ? ['Take back']
                          : (place != null ? ['Hand out', 'Move'] : <String>[]))
                    () {
                      Future<void> go() async {
                        final item = refs.items
                            .where((i) => i['id'] == asset['item_id'])
                            .firstOrNull;
                        if (item != null &&
                            await everydayMovement(
                              context,
                              refs,
                              item,
                              action,
                              asset: asset,
                              location: location,
                              history: history,
                              save: widget.save,
                            )) {
                          setState(() {
                            data = _load();
                          });
                        }
                      }

                      // one filled button; the other choice is quieter
                      return action == 'Move'
                          ? OutlinedButton(onPressed: go, child: Text(action))
                          : FilledButton(onPressed: go, child: Text(action));
                    }(),
                ],
              ),
              const SectionTitle('History', indent: 0),
              FutureBuilder<List<Rec>>(
                future: photos,
                builder: (context, snap) {
                  if (snap.hasError) return Text('Could not load photos: ${snap.error}');
                  return Column(children: [for (final photo in snap.data ?? <Rec>[])
                    if (photo['asset_id'] == asset['id']) PhotoView(photo: photo)]);
                },
              ),
              if (history.isEmpty) const Text('No movements recorded.'),
              for (final row in history)
                ListTile(
                  title: Text(movementWords(row, refs)),
                  subtitle: Text(whenWords(row['at'] as String?)),
                ),
            ],
          ));
        },
      ),
    );
  }
}

class AssetLinkPage extends StatelessWidget {
  const AssetLinkPage({super.key, required this.tag});
  final String tag;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: loadRefs(),
    builder: (context, snap) {
      if (snap.hasError) {
        return Scaffold(
          body: Center(child: Text('Could not load: ${snap.error}')),
        );
      }
      final refs = snap.data;
      if (refs == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final result = resolveCode(
        Uri(queryParameters: {'asset': tag}).toString(),
        refs.places,
        refs.assets,
      );
      return result.kind == ScanKind.asset
          ? AssetPage(refs: refs, asset: result.row!)
          : UnknownCodePage(what: 'tagged unit', code: tag);
    },
  );
}
