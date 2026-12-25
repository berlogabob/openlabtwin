"""TV showcase job (edge node, every 5 minutes): sync the media folder to tv_media and write the TV playlist.

Usage: uv run python scripts/tv.py
Reads ~/tv-media (TV_MEDIA), writes ~/tv-out/tv.json and ~/tv-out/qr/*.svg (TV_OUT); nginx serves both, see
docs/edge-node.md. Runs with the service key, so it selects explicit columns and assert_public() checks the output:
the TV shows only public fields, and ideas only as the AI's anonymous title and summary.
"""
import fcntl
import json
import os
import subprocess
import time
from datetime import datetime, timedelta
from pathlib import Path
from urllib.parse import quote, unquote

from db import connect, request, select
from export import occurrences
from timetable_parse import TZ

MEDIA = Path(os.environ.get("TV_MEDIA", Path.home() / "tv-media"))
OUT = Path(os.environ.get("TV_OUT", Path.home() / "tv-out"))
# The public copy for GitHub Pages: publish.sh force-pushes it to the tv-public branch, the deploy puts it under /tv/.
PUBLIC = Path(os.environ.get("TV_PUBLIC", Path.home() / "tv-public"))
PHOTO = {".jpg", ".jpeg", ".png", ".webp"}
# Lighter copies of every video, so a slow TV computer (a Pi 3) can play them: height -> H.264 bit rate, no audio (the
# TV plays muted). Kept in a hidden folder inside the shared one, so nginx serves them as media/.tv/... with no change.
TIERS = {480: "1200k", 720: "2500k", 1080: "5000k"}
REND = MEDIA / ".tv"
VIDEO = {".mp4", ".m4v", ".webm"}
CODECS = {"h264", "vp8", "vp9", "av1"}  # what Chromium on Linux plays without licensed decoders
EVENT_DAYS = 14
SLIDE_KEYS = {"kind", "title", "body", "seconds", "src", "video", "w", "h", "when", "place", "length", "full", "renditions",
              "from", "to", "takeover", "every", "tag", "cat"}
CATS = {"Exposição", "Sessão orientada", "Game Jam", "Showcase", "Talks", "Workshops", "Sessão de Filmes", "Desafio", "Masterclass"}
WEEK = "Semana 8"  # public_note prefix that marks the week's events (scripts/semana8.py): tagged, today only, first


def exif_orientation(path):
    """The EXIF Orientation of a JPEG (1 = upright; 5 to 8 mean turned a quarter), from its header; 1 if there is none.
    (A local model drafted this; it read the value as an offset, fixed.)"""
    try:
        with open(path, "rb") as f:
            data = f.read(65536)
    except OSError:
        return 1
    t = data.find(b"Exif\0\0") + 6
    order = {b"II": "little", b"MM": "big"}.get(data[t:t + 2]) if t >= 6 else None
    if not order:
        return 1
    num = lambda at, n=2: int.from_bytes(data[t + at:t + at + n], order)  # noqa: E731
    ifd = num(4, 4)
    for e in range(ifd + 2, ifd + 2 + 12 * num(ifd), 12):
        if num(e) == 0x0112:  # Orientation: a short, stored inside the entry
            return num(e + 8) or 1
    return 1


def media_row(name, size, info):
    """A tv_media row from ffprobe's JSON (empty dict if ffprobe couldn't read the file)."""
    ext = Path(name).suffix.lower()
    kind = "photo" if ext in PHOTO or ext in {".gif", ".heic", ".bmp", ".tif", ".tiff"} else "video"
    v = next((s for s in info.get("streams", []) if s.get("codec_type") == "video"), None)
    dur = info.get("format", {}).get("duration")
    playable = bool(v) and (ext in PHOTO or (ext in VIDEO and v.get("codec_name") in CODECS))
    v = v or {}
    # phones store portrait pictures landscape plus a "turn a quarter" tag; the TV shows them turned, so swap
    turn = info.get("exif_orientation") in (5, 6, 7, 8) or \
        any(abs(round(float(d.get("rotation", 0)))) % 180 == 90 for d in v.get("side_data_list", [])) or \
        abs(int(float(v.get("tags", {}).get("rotate", 0) or 0))) % 180 == 90
    w, h = (v.get("height"), v.get("width")) if turn else (v.get("width"), v.get("height"))
    return {"name": name, "kind": kind, "width": w, "height": h,
            "seconds": round(float(dur), 1) if kind == "video" and dur else None, "bytes": size, "playable": playable}


def rendition_names(m, mtime):
    """The copies a video gets: each tier up to its own height (480p always). The name carries the source's size and
    time, so replacing a file under the same name makes new copies."""
    tag = f"{m['bytes']:x}{int(mtime):x}"
    return {h: f"{Path(m['name']).stem}.{tag}.{h}p.mp4" for h in TIERS if h <= max(m["height"] or 0, 480)}


def in_window(s, day, clock=None):
    """Active, inside its dates, and (given the clock, HH:MM) inside its times of day."""
    d = day.isoformat()
    if not (s["active"] and (not s["starts_on"] or s["starts_on"] <= d) and (not s["ends_on"] or s["ends_on"] >= d)):
        return False
    start, end = (s.get("from_time") or "")[:5], (s.get("to_time") or "")[:5]
    return clock is None or ((not start or start <= clock) and (not end or clock < end))


def event_slides(activities, places, today):
    names = {p["id"]: p["iade_name"] or p["name"] for p in places if p["public"]}
    out = []
    for a in activities:
        place = ", ".join(names[p] for p in a["place_ids"] if p in names) or a.get("location_text") or ""
        note = a.get("public_note") or ""
        week = note.startswith(WEEK)
        for s, e in occurrences(a, today, today if week else today + timedelta(days=EVENT_DAYS)):
            cat, _, body = note.removeprefix(WEEK).lstrip(" ·").partition(" · ")
            if cat not in CATS:
                cat, body = "", note.removeprefix(WEEK).lstrip(" ·")
            slide = {"kind": "event", "title": a["title"], "when": f"{s:%a} {s.day} {s:%b} · {s:%H:%M}–{e:%H:%M}",
                     "place": place, "body": body if week else note, "seconds": 10}
            out.append((not week, s, slide | {"tag": WEEK, "cat": cat} if week else slide))
    return [slide for *_k, slide in sorted(out, key=lambda x: x[:2])]


def link_events(slides, activities, day):
    """Pages linked to a schedule activity take that activity's slot today as their dates and times; with no
    approved occurrence today (cancelled, deleted, another day) they don't play."""
    acts = {a["id"]: a for a in activities}
    out = []
    for s in slides:
        if not s.get("activity_id"):
            out.append(s)
            continue
        a = acts.get(s["activity_id"])
        slot = occurrences(a, day, day)[:1] if a and a["status"] == "approved" else []
        if not slot:
            out.append(s | {"active": False})
            continue
        start, end = slot[0]
        out.append(s | {"starts_on": day.isoformat(), "ends_on": day.isoformat(), "from_time": f"{start:%H:%M:%S}",
                        "to_time": f"{end:%H:%M:%S}" if end.date() == start.date() else "23:59:59"})
    return out


def build(slides, media, events, ideas, day, generated, clock=None, renditions=None):
    """The day's playlist in the staff's order. An 'events' row expands into the events at its place; an 'ideas' row
    stays a marker the TV fills with 3 random ideas each loop. Pages carry their times of day ('from', 'to') and
    'takeover'; 'every' marks an announcement, which interrupts the loop every that many seconds. The TV applies them on its own clock, so an event takes over at 17:00:00, not a minute or two later.
    'takeover' and 'playing' describe the node's clock, for the office."""
    files = {m["name"]: m for m in media if m["playable"]}
    ordered = [s for s in sorted(slides, key=lambda s: (s["position"], s["id"])) if in_window(s, day)
               and not (s["kind"] == "media" and not files.get(s["media_name"] or ""))]
    live = [s for s in ordered if in_window(s, day, clock)]
    takeover = any(s.get("takeover") for s in live)

    def pages(s):
        times = {k: v for k, v in (("from", (s.get("from_time") or "")[:5]), ("to", (s.get("to_time") or "")[:5]),
                                   ("takeover", bool(s.get("takeover"))), ("every", s.get("every_seconds"))) if v}
        if s["kind"] == "events":
            return [e | {"seconds": s["seconds"] or 10} | times for e in events]
        m = files.get(s["media_name"] or "")
        slide = {"kind": s["kind"], "title": s["title"] or "", "body": s["body"] or "", "seconds": s["seconds"]} | times
        if s.get("fullscreen"):
            slide["full"] = True
        if m:
            slide |= {"src": "media/" + quote(m["name"]), "video": m["kind"] == "video", "w": m["width"], "h": m["height"],
                      "length": m["seconds"]}  # seconds None on a video: play it to the end
            if (renditions or {}).get(m["name"]):  # the TV picks the copy its computer can play smoothly
                slide["renditions"] = {str(h): "media/.tv/" + quote(f) for h, f in sorted(renditions[m["name"]].items())}
        if s["kind"] == "qr":
            slide["src"] = f"qr/{s['id']}.svg"
        return [slide]

    now = sum(len(pages(s)) for s in live if s.get("takeover") or not takeover)
    return {"generated": generated, "takeover": takeover, "playing": describe_playing(live, takeover, now),
            "slides": [x for s in ordered for x in pages(s)],
            "ideas": [{"title": i["ai_title"], "summary": i["ai_summary"]} for i in ideas if i["ai_title"] and i["ai_summary"]]}


def assert_public(tv):
    for s in tv["slides"]:
        assert set(s) <= SLIDE_KEYS, f"slide has forbidden keys: {sorted(set(s) - SLIDE_KEYS)}"
    for i in tv["ideas"]:
        assert set(i) == {"title", "summary"}, f"idea has forbidden keys: {sorted(set(i) - {'title', 'summary'})}"


def describe_playing(slides, takeover, pages):
    """What the TV plays now, for the office's status line."""
    if not takeover:
        return f"Normal loop: {pages} pages" if pages else "Nothing to play"
    on = [s for s in slides if s.get("takeover")]
    names = ", ".join(s["title"] or s["media_name"] or s["kind"] for s in on)
    until = min((s["to_time"][:5] for s in on if s.get("to_time")), default=None) or \
        min((s["ends_on"] for s in on if s.get("ends_on")), default=None)
    return f"Takeover: {names}" + (f" until {until}" if until else "")


def probe(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-print_format", "json", "-show_streams", "-show_format", str(path)],
                       capture_output=True, text=True, timeout=60)
    info = json.loads(r.stdout or "{}")
    if Path(path).suffix.lower() in {".jpg", ".jpeg"}:
        info["exif_orientation"] = exif_orientation(path)
    return info


# Drafted by a local model (Qwen3-Coder 30B on Unsloth Studio).
def probe_cached(path, cache):
    """ffprobe's JSON for a file, re-probed only when its size or modification time changed.
    cache: dict name -> {"size", "mtime", "info"}, updated in place (main saves it as JSON between runs)."""
    name = path.name
    stat = path.stat()
    size, mtime = stat.st_size, stat.st_mtime
    if name not in cache or cache[name]["size"] != size or cache[name]["mtime"] != mtime:
        info = probe(path)
        cache[name] = {"size": size, "mtime": mtime, "info": info}
    return cache[name]["info"]



def public_tv(tv, sizes, limit=15_000_000, small=None):
    """The playlist for GitHub Pages: no node-only fields, light files only (480p video copy, `small` photo copies).
    A video plays its 480p copy there, never the original; a photo without a small copy over the limit is skipped.
    Returns the playlist and the files it references."""
    small = small or {}
    fits = lambda p: sizes.get(p, limit + 1) <= limit  # noqa: E731
    slides, files = [], set()
    for s in tv["slides"]:
        s = dict(s)
        if s.get("video"):
            s["renditions"] = {h: p for h, p in (s.get("renditions") or {}).items() if h == "480" and fits(p)}
            if not s["renditions"]:
                continue
            s["src"] = s["renditions"][min(s["renditions"], key=int)]
            files |= set(s["renditions"].values())
        elif s.get("src"):
            s["src"] = small.get(s["src"], s["src"])
            if not fits(s["src"]):
                continue
            files.add(s["src"])
        slides.append(s)
    return {"slides": slides, "ideas": tv["ideas"]}, sorted(files)


def local(path):
    """A playlist path (URL-quoted media/... or qr/...) as a file on the node."""
    top, rest = path.split("/", 1)
    return (MEDIA if top == "media" else OUT / top) / unquote(rest)


def small_photos(tv):
    """{photo src: path of its 1280 px JPEG copy in the hidden .tv folder}; makes the missing copies, drops stale ones."""
    out = {}
    for s in tv["slides"]:
        src = s.get("src") or ""
        if s.get("video") is False and src.startswith("media/") and Path(src).suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}:
            f = local(src)
            if f.exists():
                st = f.stat()
                out[src] = "media/.tv/" + quote(f"{f.stem}.{st.st_size:x}{int(st.st_mtime):x}.web.jpg")
    for f in REND.glob("*.web.jpg"):
        if "media/.tv/" + quote(f.name) not in out.values():
            f.unlink()
    for src, rel in out.items():
        dest = local(rel)
        if not dest.exists():
            part = dest.with_name(dest.name + ".part")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(local(src)), "-vf", "scale='min(1280,iw)':-2", "-q:v", "5",
                            "-frames:v", "1", "-f", "image2", str(part)], check=True, timeout=300)
            part.replace(dest)
    return out


def write_public(tv):
    """~/tv-public: tv.json plus hard links to its files (no copies), for publish.sh to push."""
    small = small_photos(tv)
    paths = {p for s in tv["slides"] for p in [small.get(s.get("src")) or s.get("src"), *(s.get("renditions") or {}).values()] if p}
    PUBLIC.mkdir(parents=True, exist_ok=True)
    public, files = public_tv(tv, {p: local(p).stat().st_size for p in paths if local(p).exists()}, small=small)
    want = {unquote(f): local(f) for f in files}
    for p in PUBLIC.rglob("*"):
        rel = p.relative_to(PUBLIC).as_posix()
        if p.is_file() and ".git" not in p.parts and rel != "tv.json" and rel not in want:
            p.unlink()
    for rel, src in want.items():
        dest = PUBLIC / rel
        if dest.exists() and dest.stat().st_ino == src.stat().st_ino:
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.unlink(missing_ok=True)
        os.link(src, dest)
    (PUBLIC / "tv.json").write_text(json.dumps(public, ensure_ascii=False), encoding="utf-8")


def write_qr(qr_slides):
    import segno
    (OUT / "qr").mkdir(parents=True, exist_ok=True)
    for s in qr_slides:
        segno.make(s["url"], error="m").save(OUT / "qr" / f"{s['id']}.svg", kind="svg", scale=10, border=2)


def read_rows(db):
    """What the playlist is built from: five reads."""
    slides = select(db, "tv_slides", {"select": "id,kind,title,body,media_name,url,seconds,position,starts_on,ends_on,active,"
                                      "from_time,to_time,fullscreen,takeover,every_seconds,activity_id",
                                      "order": "position,id"})
    activities = select(db, "activities", {"select": "id,title,place_ids,location_text,starts_at,ends_at,rrule,exdates,public_note",
                                           "status": "eq.approved", "layer": "eq.event", "order": "id"})
    linked_ids = sorted({s["activity_id"] for s in slides if s.get("activity_id")})
    linked = select(db, "activities", {"select": "id,status,starts_at,ends_at,rrule,exdates", "id": f"in.({','.join(map(str, linked_ids))})",
                                       "order": "id"}) if linked_ids else []
    places = select(db, "places", {"select": "id,name,iade_name,public", "order": "id"})
    ideas = select(db, "ideas", {"select": "ai_title,ai_summary", "status": "eq.approved", "ai_title": "not.is.null",
                                 "order": "id"})
    return {"slides": slides, "activities": activities, "linked": linked, "places": places, "ideas": ideas}


def feed(db, cache_file, now, max_age=3600, read=read_rows, ask=request):
    """The rows for the playlist, read again only when something changed (decision 0051: few and small requests).
    Every table read here is audited, so the newest audit_log id is a change stamp for all of them: one tiny request.
    The same id as last time means the same rows, taken from the file; once an hour they are read anyway.
    The stamp is asked before the rows, so a change in between is read now and again on the next run."""
    try:
        newest = ask(db, "GET", "audit_log", {"select": "id", "order": "id.desc", "limit": "1"})
        stamp = newest[0]["id"] if newest else 0
    except Exception:  # noqa: BLE001 - no stamp (the request failed): read the rows as before, the playlist must not stop
        stamp = None
    cached = json.loads(cache_file.read_text()) if cache_file.exists() else {}
    if stamp is not None and cached.get("stamp") == stamp and 0 <= now - cached.get("at", 0) < max_age:
        return cached["rows"]
    rows = read(db)
    cache_file.write_text(json.dumps({"stamp": stamp, "at": now, "rows": rows}))
    return rows


def main():
    db = connect()
    now = datetime.now(TZ)
    REND.mkdir(parents=True, exist_ok=True)
    for junk in [*MEDIA.glob("._*"), *MEDIA.glob(".DS_Store")]:  # what a Mac leaves on a network share
        junk.unlink(missing_ok=True)
    files = [p for p in sorted(MEDIA.iterdir()) if p.is_file() and not p.name.startswith(".")]
    cache_file = OUT / "probe-v2.json"  # v2: photos carry their EXIF orientation
    cache = json.loads(cache_file.read_text()) if cache_file.exists() else {}
    media = [media_row(p.name, p.stat().st_size, probe_cached(p, cache)) for p in files]
    OUT.mkdir(parents=True, exist_ok=True)
    cache_file.write_text(json.dumps({p.name: cache[p.name] for p in files}))  # forget deleted files
    mtimes = {p.name: p.stat().st_mtime for p in files}
    wanted = {m["name"]: rendition_names(m, mtimes[m["name"]]) for m in media if m["kind"] == "video" and m["height"]}
    ready = {name: {h: f for h, f in r.items() if (REND / f).exists()} for name, r in wanted.items()}
    for m in media:
        m["playable"] = m["playable"] or bool(ready.get(m["name"]))  # an iPhone .mov plays once its copies exist
    sent_file = OUT / "media-sent.json"  # what tv_media holds, as this node last wrote it (only this script writes it)
    if not sent_file.exists() or json.loads(sent_file.read_text()) != media:  # unchanged folder: no requests (decision 0051)
        known = {r["name"] for r in select(db, "tv_media", {"select": "name", "order": "name"})}
        if media:
            request(db, "POST", "tv_media", {"on_conflict": "name"}, media,
                    {"Prefer": "resolution=merge-duplicates,return=minimal"})
        for name in known - {m["name"] for m in media}:
            request(db, "DELETE", "tv_media", {"name": f"eq.{name}"}, headers={"Prefer": "return=minimal"})
        sent_file.write_text(json.dumps(media))
    rows = feed(db, OUT / "db-rows.json", time.time())
    slides, activities, places, ideas = rows["slides"], rows["activities"], rows["places"], rows["ideas"]
    slides = link_events(slides, rows["linked"], now.date())
    tv = build(slides, media, event_slides(activities, places, now.date()), ideas, now.date(), now.isoformat(timespec="seconds"),
               now.strftime("%H:%M"), ready)
    assert_public(tv)
    write_qr([s for s in slides if s["kind"] == "qr" and s["url"]])
    tmp = OUT / "tv.json.tmp"
    tmp.write_text(json.dumps(tv, ensure_ascii=False), encoding="utf-8")
    tmp.replace(OUT / "tv.json")  # atomic: the TV never reads half a file
    write_public(tv)
    heartbeat(db, {"built_at": now.isoformat(), "pages": len(tv["slides"]), "media": len(media), "takeover": tv["takeover"],
                   "playing": tv["playing"], "error": None, "error_at": None})
    print(f"media {len(media)}, slides {len(tv['slides'])}, ideas {len(tv['ideas'])}")
    transcode(wanted)  # slow: after the playlist and heartbeat are out; later runs use what it made


def transcode(wanted):
    """Make the missing copies (one run at a time: a lock) and remove copies whose source is gone or changed."""
    keep = {f for r in wanted.values() for f in r.values()}
    for f in REND.glob("*.mp4"):
        if f.name not in keep:
            f.unlink()
    with open(REND / ".lock", "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return  # another run is transcoding
        for f in REND.glob("*.part"):
            f.unlink()
        for name, r in wanted.items():
            for h, f in sorted(r.items()):
                if (REND / f).exists():
                    continue
                part = REND / f"{f}.part"
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(MEDIA / name), "-vf", f"scale=-2:{h}", "-c:v", "libx264",
                                "-preset", "veryfast", "-profile:v", "main", "-pix_fmt", "yuv420p", "-b:v", TIERS[h],
                                "-maxrate", TIERS[h], "-bufsize", TIERS[h], "-an", "-movflags", "+faststart", "-f", "mp4", str(part)],
                               check=True, timeout=3 * 3600)
                part.replace(REND / f)


def heartbeat(db, fields):
    """The office's view of the TV (tv_status, one row): last good build, or the last error."""
    request(db, "POST", "tv_status", {"on_conflict": "id"}, [{"id": 1, **fields}],
            {"Prefer": "resolution=merge-duplicates,return=minimal"})


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # noqa: BLE001 - report it to the office, then fail as before (cron logs it)
        try:
            heartbeat(connect(), {"error": f"{type(e).__name__}: {e}"[:500], "error_at": datetime.now(TZ).isoformat()})
        finally:
            raise
