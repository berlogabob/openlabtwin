"""Export the staff-only lab catalogue to a local Anthorum vault (TyLog before the rename).

Notes call the Typst helper the vault itself names in `_system/settings/helper.json`: `anthorum`, or `tylog` in a
vault from before Anthorum 0.49.1 (no such file). A dry run without a vault shows the `anthorum` form.

Usage: uv run python scripts/export_tylog.py [--data SNAPSHOT.json] [--vault DIR]
Without --vault, report a dry run and write nothing.
"""
import argparse
from collections import defaultdict
import json
import os
from pathlib import Path
import re
import tempfile
import unicodedata


def typ_str(value):
    return '"' + str(value).replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'


def tuple_str(values):
    values = list(dict.fromkeys(v for v in values if v))
    return '(' + ''.join(typ_str(v) + ', ' for v in values).rstrip() + ')'


_UNIT_SUFFIX = re.compile(r'\s*(?:\[(\d+)\]|\((\d+)\)|#\s*(\d+)|№\s*(\d+)|no\.\s*(\d+)|nº\s*(\d+)|n\s*(\d+)|unit\s+(\d+))\s*$', re.I)


def split_unit(name):
    match = _UNIT_SUFFIX.search(name)
    if not match:
        return name, None
    return name[:match.start()].rstrip(), int(next(value for value in match.groups() if value))


def equipment_aliases(name, tag, siblings, ordinal=None, unit=None):
    """Names people use for one asset. siblings: every asset's item name; ordinal: 1-based position among same-named assets by tag."""
    aliases = []
    if unit is not None:
        aliases.append(f'{name} [{unit}]')
    if siblings.count(name) == 1:
        aliases.append(name)
    elif ordinal:
        for base in dict.fromkeys((name, name.replace(' ', '-'))):  # people also write "VR-glasses num3"
            aliases.extend(f'{base} {suffix}' for suffix in
                           (str(ordinal), f'num{ordinal}', f'no. {ordinal}', f'#{ordinal}'))
    aliases.append(tag)
    if re.search(r'(?:\s|^)(?:\d+|[A-Za-z])$', name):
        aliases.append(re.sub(r'\s+', '-', name).lower())
    title = f'{name} {tag}'
    return list(dict.fromkeys(alias for alias in aliases if alias and alias != title))


HELPERS = ('anthorum', 'tylog')


def helper_name(vault):
    """The Typst helper new text in this vault is written with (Anthorum docs/vault-format.md, `_system/` layout)."""
    try:
        name = json.loads((Path(vault) / '_system/settings/helper.json').read_text(encoding='utf-8')).get('name')
    except (OSError, ValueError, AttributeError):
        return 'tylog'  # no file: a vault from before 0.49.1
    if name not in HELPERS:
        raise ValueError(f'Unknown Typst helper in _system/settings/helper.json: {name!r}')
    return name


def note(id, title, kind, aliases, properties, helper='anthorum'):
    props = ', '.join(f'{key}: {tuple_str([value]) if key == "part_of" else typ_str(value)}'
                      for key, value in properties.items() if value)
    return (f'#import "/_system/{helper}.typ" as {helper}\n\n#show: {helper}.note.with(\n'
            f'  id: {typ_str(id)},\n  title: {typ_str(title)},\n  kind: {typ_str(kind)},\n'
            f'  date: none,\n  tags: {tuple_str([kind])},\n  aliases: {tuple_str(aliases)},\n'
            f'  project: none,\n  properties: ({props}),\n)\n\n= {title}\n\n')


def build_notes(data, helper='anthorum'):
    if helper not in HELPERS:
        raise ValueError(f'Unknown Typst helper: {helper!r}')
    notes = {}

    def add(id, title, kind, aliases, properties):
        if not id or id in ('.', '..') or '/' in id or '\\' in id:
            raise ValueError(f'Invalid note id: {id!r}')
        if id in notes:
            raise ValueError(f'Duplicate note id: {id}')
        notes[id] = note(id, title, kind, aliases, {**properties, 'source': 'openlabtwin'}, helper)

    places = {p['id']: p for p in data['places']}
    for p in data['places']:
        if p['code']:
            parent = places.get(p['parent_id']) or {}
            add(p['code'], p['name'], 'place', [p['name'], p['code']], {'part_of': parent.get('code')})

    items = {i['id']: i['name'] for i in data['items']}
    locations = {row['asset_id']: row['place_id'] for row in data['asset_place']}
    assets = sorted(data['assets'], key=lambda a: a['tag'])
    original_names = [items[a['item_id']] for a in assets]
    split_names = [split_unit(name) for name in original_names]
    siblings = [name for name, _ in split_names]
    for index, a in enumerate(assets):
        name = siblings[index]
        ordinal = siblings[:index + 1].count(name)
        explicit_unit = split_names[index][1]
        unit = explicit_unit if explicit_unit is not None else (ordinal if siblings.count(name) > 1 else None)
        aliases = equipment_aliases(name, a['tag'], siblings, ordinal, unit)
        place = places.get(locations.get(a['id'])) or {}
        title = f"{name} unit {unit} {a['tag']}" if unit is not None else f"{name} {a['tag']}"
        add(a['tag'], title, 'equipment', aliases,
            {'part_of': place.get('code'), 'serial': a['serial'], 'status': a['condition'],
             'tag': a['tag'], 'item': name})
    for p in data['people']:
        if p['kind'] == 'professor':
            folded = unicodedata.normalize('NFKD', p['name']).encode('ascii', 'ignore').decode('ascii')
            add(f"lab-person-{p['id']}", p['name'], 'person', [p['name'], folded], {})
    return notes


def atomic_write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    name = None
    try:
        with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', newline='\n', dir=path.parent, delete=False) as f:
            name = f.name
            f.write(content)
        os.replace(name, path)
    finally:
        if name and os.path.exists(name):
            os.unlink(name)


_STR = r'"((?:\\.|[^"\\])*)"'


def _unescape(raw):
    return re.sub(r'\\(.)', lambda m: '\n' if m.group(1) == 'n' else m.group(1), raw)


def keep_user_edits(content, old):
    """Generated note text plus what the user added in TyLog to the existing note:
    aliases the generator did not produce (appended, in their order) and a `color`
    property when the source data provides none."""
    gen = re.search(r'^  aliases: \((.*)\),$', content, re.M)
    mine = re.search(r'^  aliases: \((.*)\),$', old, re.M)
    if gen and mine:
        known = [_unescape(m) for m in re.findall(_STR, gen.group(1))]
        extra = [a for a in (_unescape(m) for m in re.findall(_STR, mine.group(1))) if a not in known]
        if extra:
            content = content[:gen.start()] + f'  aliases: {tuple_str(known + extra)},' + content[gen.end():]
    color = re.search(r'^  properties: \(.*?\bcolor: ' + _STR, old, re.M)
    if color and not re.search(r'^  properties: \(.*?\bcolor: ', content, re.M):
        content = content.replace(', source: "openlabtwin"',
                                  f', color: {typ_str(_unescape(color.group(1)))}, source: "openlabtwin"', 1)
    return content


def write_notes(directory, notes, dry_run=False):
    directory = Path(directory)
    new = changed = unchanged = 0
    for id, content in notes.items():
        path = directory / f'{id}.typ'
        old = path.read_text(encoding='utf-8') if path.exists() else None
        if old is not None:
            content = keep_user_edits(content, old)
        if old is None:
            new += 1
        elif old != content:
            changed += 1
        else:
            unchanged += 1
        if not dry_run and old != content:
            atomic_write(path, content)
    orphans = sorted(p.name for p in directory.glob('*.typ') if p.stem not in notes
                     and 'source: "openlabtwin"' in p.read_text(encoding='utf-8'))
    return new, changed, unchanged, orphans


def merge_kinds(path):
    path = Path(path)
    kinds = json.loads(path.read_text(encoding='utf-8')) if path.exists() else {}
    if 'equipment' not in kinds:
        kinds['equipment'] = {'icon': 'build', 'label': 'Equipment'}
        atomic_write(path, json.dumps(kinds, ensure_ascii=False, indent=2) + '\n')
    return kinds


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data', type=Path)
    parser.add_argument('--vault', type=Path)
    args = parser.parse_args()
    if args.vault and not (args.vault / '_system').is_dir():
        parser.error('vault must contain a _system directory')
    if args.vault and args.vault.resolve().is_relative_to(Path(__file__).resolve().parent.parent):
        parser.error('staff-only catalogue must not be written inside the repository')
    if args.data:
        data = json.loads(args.data.read_text(encoding='utf-8'))
    else:
        import db
        conn = db.connect()
        columns = {'places': 'id,code,name,parent_id', 'assets': 'id,tag,serial,condition,item_id',
                   'items': 'id,name', 'asset_place': 'asset_id,place_id', 'people': 'id,name,kind'}
        data = {table: db.select(conn, table, {'select': cols, 'order': 'asset_id' if table == 'asset_place' else 'id'})
                for table, cols in columns.items()}
    try:
        notes = build_notes(data, helper_name(args.vault) if args.vault else 'anthorum')
    except ValueError as exc:
        parser.error(str(exc))
    if args.vault:
        result = write_notes(args.vault / 'notes/labs/inventory', notes)
        merge_kinds(args.vault / '_system/settings/kinds.json')
    else:
        result = (len(notes), 0, 0, [])
    new, changed, unchanged, orphans = result
    for orphan in orphans:
        print(f'Orphan: {orphan}')
    print(f'{new} new / {changed} changed / {unchanged} unchanged / {len(orphans)} orphans' +
          ('' if args.vault else ' (dry run)'))


if __name__ == '__main__':
    main()
