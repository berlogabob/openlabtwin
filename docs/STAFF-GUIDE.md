# Staff guide

For lab technicians. Everything here happens in the back office: https://berlogabob.github.io/openlabtwin/office/

## Signing in

Type your staff email and press **Send sign-in link**. Open the link from the email in the same browser. If your email isn't a staff account, ask an admin ([Operations → Staff accounts](OPERATIONS.md#staff-accounts)).

## The lab on your phone (Android)

**Lab phone** is a small app next to the office: what needs attention now on top, then four numbers (requests waiting, bookings today, items on loan, late returns). Tap a line or a number to open that part of the office in the browser.

- Sign in with your staff email, then open the link from the email on the same phone.
- Allow notifications when it asks. The phone checks every 15 minutes, also when the app is closed; a phone that lies unused can be later. **Last checked** says when it last looked.
- If notifications come hours late, set the app's battery use to unrestricted in the phone's settings.

## A request arrives by email

1. **New booking.**
2. **Title:** what the public sees, for example "Physical Computing workshop".
3. **Booking** or **Event.** Bookings are the lab's own use (classes, consultations, clubs). Events are wider: IADE-wide, off-site, workshops. They show in different colours on the site.
4. **Kind:** class, consultation, club, workshop, equipment, maintenance or external.
5. **Rooms:** tick one or more. For an off-site event, type the location instead.
6. **Date, from, to.** For a club that meets every week, switch on **Repeats weekly**, pick the end date, and list any dates to skip (holidays).
7. **Requested by:** pick the person, or add them with the person button. Their email stays private. **Shown on the site as** fills itself (for example "Prof. Cláudia"); change it if needed.
8. Optional: club or course, number of people, **Purpose and notes** (private), **Public note** (shown on the site).
9. The buttons stay at the bottom of the form. **Save** keeps it as *requested*; nothing is public yet. **Approve** publishes it: it's on the schedule, the TV and `lab.ics` within about 15 minutes, listed under the requester and the staff member in charge (you, for bookings you create), so the **Professor / staff** filter finds it.

After every save the form lists **clashes**:
- lessons in the same rooms;
- other approved bookings in those rooms;
- the same machine (laser cutter, printer…) booked twice;
- portable equipment asked for by overlapping approved bookings beyond what the lab owns ("ESP32 needed 14 (this 10, Club 4), the lab has 12").

They are warnings. You decide.

Later: **Reject**, **Cancel booking** (removes it from the site), or **Mark done**. The first two ask before they act; after Mark done the message at the bottom has **Undo** while the booking is open.

## Equipment for a booking

Save the booking first. Then:
- **Add equipment:** pick an item, or type a new one, and set the quantity. Tick each line as you prepare it.
- **Issue kit:** hands the whole list out, from a place (default: Room 15) to a person (default: the requester). Tagged units on that shelf go first, and the office shows which tags before recording anything. If the place doesn't hold enough, you're told what's short and can still go ahead.
- **Return kit:** takes the whole list back into a place, starting with the tags that person holds.
- **Hand-over record:** once something was issued, the booking shows this line under the kit buttons. Open it to read each hand-over and return: the day and time, the person, the staff member who recorded it, and the items with their tags. It is written by Issue kit and Return kit; nothing to fill in.

## Storage

Things are in the **Storage** tab. Everyday work is on an item's, unit's or place's page; **Tools** holds rare work such as corrections and arrivals.

### Find

1. In **Storage**, type in **Find an item, tag, place or person**. Choose an item, tagged unit or place from the results. When the field is empty, **Out now** lists loans; **Needs attention** opens the issues list.
2. Or tap **Scan** and scan a place or tagged item's label. A shelf opens its contents; a tagged unit opens its current place or holder and recent movements.

### Hand out

1. Open an item from search, or scan its tagged unit. Tap **Hand out**. On an item page, choose **From**, **Person** (or **Add person**), and **Quantity**; on a tagged unit page, the office records that unit.
2. Tap **Confirm**. A tagged unit already out cannot be handed out again. The office refuses the second loan and says who has it; the database rule enforces this too.

**Back by** is the day it should come back, for a loan without a booking. Leave it empty when there is none; a loan past its day shows under Late returns.

### Take back

1. Open the item or scan the tagged unit, then tap **Take back**. For untagged stock choose **Holder** and **To**; for a tagged unit, **To** starts at the shelf it came from.
2. Set **Quantity** for untagged stock, then tap **Confirm**. The tagged unit is recorded as one.

### Move

1. Open an item from search, or scan a tagged unit that is on a shelf. Tap **Move**.
2. Choose **From** and **To**; set **Quantity** for untagged stock. Tap **Confirm**. A tagged unit moves as one.

### Late returns

- **Storage** → **Tools** → **Late returns** lists who still holds a kit a day after its booking ended: the person, the kit, how many are out and the date it was due. Ask them; when the kit is back, record the return on the booking as usual and the line goes away.
- When that person asks for equipment again, the booking form shows **Late: …** under their name. It is a warning for you: the public form does not refuse them and does not show it.

### Loan history

An item's page and a place's page end with **Loan history**: every loan, newest first, with who had it, from when to when and for which course. Loans from the paper forms are in it too, marked "paper form". A place also counts what was lent from the places inside it.

### Count due

**Storage** → **Tools** → **Count due** lists the places to count: those with things on them whose count date has come (the last count plus **Count every**), with how many days late, and those with a count plan that were never counted. Tap one to open it and count. A room or a zone is never listed. Until the database has the update, it says *Not switched on yet*.

### Count a shelf

1. Open a place from search or scan its label, then tap **Count this shelf**. Type the actual quantity for each untagged item.
2. Tick each tagged item you can see. Unticked ones are marked **missing**.
3. For a tagged unit here but not listed, enter its tag or serial in **Found a tagged item that is not listed? Its tag or serial** and tap **Found here**. Or use the scan button beside it to scan several items in a row. The unit is ticked. If it is recorded in another place, or with a person, it appears under **Moves here when saved** and moves when you save the count (a return, if a person had it); untick it there, or cancel the count, and nothing moves. A unit recorded nowhere is added here at once.
4. Tap **Save count**. Differences are recorded as adjust movements marked “stocktake”, and the place shows today's date. A tagged item you did not find stays in stock, marked missing, until a later count finds it. The whole count, with the units that move here, is saved in one step: either all of it is recorded or none (until the database has the update, units that move are recorded just before the count). A tagged item you found keeps its condition (a broken one stays broken; one that was missing is ok again). When the place has a count plan, the message gives the date of the next count.

If an untagged item is here but not on the list, cancel the count. Open **Tools** → **Record movement**, choose **Add stock** into the place, then count again.

### Consumables and photos

On an item page, turn **Consumable** on for stock that gets used up. **Use** records the place, quantity and optional person; **Move** relocates stock. Turning the switch off makes it portable; use Edit to restore stationary status.

Add a reference photo from the item page. Tap a photo to enlarge it. On a place page, changing a tagged unit to **broken** or **disassembled** offers a photo; choose **Take photo** or **Skip**. The unit page shows its photos with their state and date. Photos are private to staff.

### Corrections and arrivals (Tools → Record movement)

Use **Record movement** for other corrections and arrivals:

| What happened | Meaning |
|---|---|
| Add stock | new stock arrives into a place |
| Move | from one place to another (for example long-term → fast storage before a class) |
| Hand out | from a place to a person |
| Take back | from a person back into a place |
| Use up | used up (resistors, filament) |
| Correct the count | correct a count (+ or −) after a stock check |

Movements are never edited or deleted. Fix a mistake with an **adjust**, so the history stays true. It's also what the thesis measures.

For a tagged item (a console, a headset, a lab PC), pick it in **Tagged one** after the item: it moves on its own, quantity 1, and the office then knows exactly where that one is or who has it.

### Pair PlayStation boxes with consoles

In **Storage**, open **Tools** → **Pair boxes and consoles**. Scan or type all box serials, then all console serials; you can paste a list separated by commas or whitespace. Tap a scanned entry to remove it. Serial matching ignores punctuation and letter case. Review matches, moves, leftovers and repeated scans. **Download CSV** saves the results. **Print stickers** downloads an HTML page: open it and print it on A4; stickers are only for consoles that need moving. The pairing stays in the browser and does not change inventory records.

### Places and QR labels

**Storage** → **Tools** → **Places** lists every room, cabinet, shelf and box, indented, with its code, how many items it holds and when it was last counted. Every place has a QR label. Scanning it with your phone opens that place in the office. If you're signed out, sign in: the email link opens that same place.

On a place's screen:
- **what should be here:** each item's quantity (and how many of those are untagged), then the tagged items with their condition. Tap a tagged item to open its unit page, or use **Condition** to mark it ok, broken or missing;
- **Move** on an item row starts from this place;
- **More options** → **Edit place** changes the name, code, tier or where it sits. Don't change a code once its label is printed: the label and the Godot twin both use it;
- **More options** → **Add a place inside**, for example the racks and shelves on the -2 floor: `B2-R1`, then `B2-R1-S1`;
- **More options** → **Edit place** also sets the **Type** (zone, room, cabinet, door, rack, shelf, cell, box; a zone or a room has no count) and **Count every (days)**: after a count the message gives the date of the next one;
- **More options** → **Move to another place** on a box (or any place that is not a room): scan the label of the place it goes into, or type its code. Everything in the box moves with it, in one step. The box keeps its code and its label. It can't go into itself or into a place inside it;
- **More options** → **Add cells** on a shelf or cabinet that has a code: type the columns and rows, and the cells are added as places (`B2-R1-S1-A1`, `B2-R1-S1-B1`: letter = column from the left, number = row from the top). Asking again adds only the missing ones. Print their labels as for any place;
- a place with places inside lists them under **Inside**, each with the number of items it holds, and **In the places inside** sums what they hold, so a rack shows what is on its shelves. A room has no **Count** button: count its shelves;
- **More options** → **Tag an item**: give one of the items here a tag. Leave the tag empty for the next `TL-` number, or type its old tag (`GS-031`). Then print its label.

A room or a zone only organises other places, so it has no count button. What the first import recorded there (the Tech Lab) stays until you move it to a shelf, box or cell.

### Needs attention

**Storage** → **Needs attention** lists what to sort out: places never counted (or not for 6 months), stock below zero, broken or missing tagged items, and items that look like the same thing under two names ("Cabo HDMI" / "Cabos HDMI"). Tap a place issue to open the place. For a pair of names, **Merge** keeps the name you pick and moves everything to it; **Not the same** hides the pair. **Dismiss** hides any other issue. After **Dismiss** or **Not the same** a line at the bottom offers **Undo** for a few seconds.

A label link with a code the office does not know (an old label, a mistyped link) opens a page that says so, with a button into the office; nothing is changed.

### Printing labels

From the Mac, in the repo: `uv run python scripts/labels.py --root R15` (one room and everything in it) or `--assets` for tagged items. It writes `~/Downloads/labels.html`; open it and print at 100 % on A4 (3 × 8 labels).

## Alerts

**More** → **Alerts** lists what needs a look: the lab computer or a backup that stopped, wall screens that are off or too hot, TV pages without their file, late kits, open requests. Red is urgent. Tap a line to go to its page; it goes away by itself when the fault is solved. The number on **More** counts everything but open requests and ideas.

## Scan a label

Use **Scan** in bookings or inventory to use the camera, USB scanner or typed code. Without a camera only the field shows; **Try again** asks for the camera once more. Place labels open their place; tagged items show their current place or holder and recent movements. Unknown codes offer a search and instructions for tagging an item at its place. An asset label link also returns to its item after email sign-in.

## Find an item, hand it out, take it back (one page for teachers)

Use [Find](#find), [Hand out](#hand-out), and [Take back](#take-back) under [Storage](#storage). For a whole class kit, use [Issue kit](#equipment-for-a-booking) on the booking.

## Equipment requests (by QR or link)

Anyone with an email can ask for equipment at https://berlogabob.github.io/openlabtwin/kit/ (QR: `apps/site/web/qr/kit.svg`), **for a class** (with "every week until" for a course), **for lab work** in the Tech Lab, or **to take home** for a project. They pick courses from the timetable and items from the lab's list the same way as the schedule filters (type to search, pick from the list, × to remove), set a quantity on each item, and can describe anything else. Every public form (equipment, Book me, ideas) asks for the **student number**: the lab's local ID for a person; staff give their staff number. It's optional: nothing else in the lab needs it. Dates run from today up to 6 months ahead; a take-home kit picked up today counts from the moment it is sent (from 10:00 on a later day), so a student at the lab desk can ask for it on the spot.

- The request arrives in the bookings list as **Equipment**, *requested*, titled Class kit, Lab work or Take-home kit, with the kit already listed and what it's for in **Purpose and notes**. Approve, prepare the lines, then **Issue kit** / **Return kit** as usual.
- The list only shows items marked **can be requested**: portable items start ticked. Change it on the Storage tab: tap an item.
- Only lab work appears on the public schedule (it uses the lab). Class kits and take-home kits stay private.
- A kit still out a day after its booking ended shows in **Needs attention** as *kit not returned*.
- The requester's private link shows the status, the dates and the items.

### Equipment requests report

In Usage, tap the assignment icon to open **Equipment requests report**. Choose an inclusive date range (defaults to this month through today), then reload to see requests, their items and issue/return totals. **Download CSV** saves the displayed report; outstanding is the total quantity still out.

## The paper loan archive

The old A4 sheets of what students took home become data for statistics, in three steps:

1. **Photograph** each sheet flat, in good light, and drop the photos into the shared folder `smb://192.168.1.131/archive` (on the lab network; Finder → Go → Connect to Server on a Mac, or the Files app on a phone). The same photo twice is read once.
2. **Wait** up to 15 minutes: the lab computer reads each sheet with the AI on the big PC (about 1–2 minutes a sheet) and fills in its fields.
3. **Check**: Storage → **Tools** → **Archive** → **Sheets to check** lists them. Open one: the photo on one side (pinch or scroll to zoom), the fields on the other. Fix what the AI got wrong:
   - **Student:** picked by student number or name when they're already known; otherwise **New student**.
   - **Course**, **Out on**, **Back on** (tap to pick the day).
   - **Lines:** the item as written, the quantity, and the lab item it is (suggested when the name is close). Leave "No item (keep the text)" when it matches nothing: the text is kept, and you can match it later.
   - **Approve** saves the loans; **Reject** (asks first) keeps the sheet out of the statistics.

The AI's version is never used without your check. Historic loans don't change today's stock.

**Collections.** Storage → **Tools** → **Archive** lists the digitised collections under the sheets to check: each with its sheets, how many are checked, its loan lines and the years they cover. Open one to read its checked lines (what, how many, the day it went out, the course, the person) and search them by item, course, year or person. Only signed-in staff see this; the page pictures stay on the machine that holds the archive.

**Usage** (chart icon on the Storage tab) shows what was used most (how many were lent, on paper forms and in the office), what ran out (the most out at once reached what the lab owns: a candidate to buy more of), and use by course.

## "Book me": students request consultations by QR

Students scan the QR code (`apps/site/web/qr/book.svg`, served at `…/openlabtwin/qr/book.svg`, ready to print) or open https://berlogabob.github.io/openlabtwin/book/. Students and professors ask for any date and time (a time wheel (hours and minutes, every 15 minutes, 08:00–21:00), and a length of 15–90 minutes), and give their **student number (the only required field)**. Name, email and a line about what they need are optional: with no email the request is filed under `<number>@iade.pt`, with no name under the number. There's no slot list: you decide. That line lands in **Purpose and notes (private)**; add your own notes there, and a link or student number if it matters.

- **Your hours.** The clock icon in the top bar opens **Consultation hours**. The first entry decides who owns a request and which room it uses (otherwise the Tech Lab); the hours themselves are no longer shown to students.
- **Requests** arrive in the bookings list as **Consultation**, status *requested*. Open one to see who asked, and **their history**: every earlier request with its date, status and project. Under the time, the office lists that day's **lessons in the lab room and in your own master** (Computação Criativa e IA, any year; the timetable has one room name for Tech Lab and Game Lab), so you can see the load. Approve, reject or cancel as usual, or press **Propose another time**: pick a date and time (same length), the status becomes *proposed* (blue), and the student accepts or declines on their private link (accepting approves it at the new time; declining rejects it). Send them the link yourself.
- **The student's private link** shows the status (requested, proposed, approved, declined, cancelled or done) and the time, with Accept and Decline when a new time is proposed. There's no email: write to them from your mail if needed.
- **Public view:** an approved consultation shows on the schedule and TV only as "Consultation" in the room, under the staff member's name, never the student's.
- **Limits:** at most 2 open requests per student and 20 in total. A student's requests are all linked to one person by their email: that's the lab history you report on.

## Idea hub

Students drop project ideas at https://berlogabob.github.io/openlabtwin/ideas/. The printable QR code is `…/openlabtwin/qr/ideas.svg`. The form asks for name, email, an optional student number, the idea, an optional link, "I can bring" and "I'm looking for". They get a private link.

- **People on file.** A public form (Book me, ideas, equipment) never changes a person the lab already has: it only fills in a missing name or student number. Correct a name or number in the office. The idea box takes 60 ideas a day in all.
- **The AI.** Every hour the lab PC reads new ideas with the local model (ornith). It writes an English title, a summary and keywords, and turns "I can bring" and "I'm looking for" into skill names. The student sees this on their link straight away. Nothing leaves the lab.
- **The office.** The **Ideas** tab (bulb icon) opens the idea bank (New / Approved / Archived, with a keyword filter; the filter buttons show how many ideas each list has). The bar at the bottom (at the side on a computer) has Bookings, Storage, Ideas, Screens, More (Video wall and Consultation hours are under More). An idea shows what the student wrote, the AI version (edit it and press **Save**), their other ideas, and its matches.
  - **Approve** makes an idea matchable. Matches appear only between approved ideas, on the next AI run.
  - **Add to workshops** puts it in the workshop bank (the list shows a cap icon).
  - Under **⋮**: **Archive** retires an idea, **Let the AI read it again** does that on the next run.
- **Matches.** *Similar* means a close topic. *Complementary* means one student is looking for what the other can bring. A student sees each match as the other idea's AI title and the other student's first name. When **both** tap "I'd like to connect", each sees the other's email and link. The lab never gives out contacts otherwise.
- **A consultation about an idea.** The student's link has **Book a consultation about this idea**. It opens the booking form with the idea's title filled in as what they need.

## The video wall

Office → **Screens** → **Video wall** (the TV is the tab beside it). The current picture appears above the screen grid. The top line says what the wall plays and how many screens are on, with **Reload** beside it; **Blackout**, **Stop** and **Emergency message** are right under it. **Today** lists the next 12 hours of playback with start and end times. If the server has stopped reporting for over a minute, it shows a grey “Wall off or server down since …” line with the last screen count; grey squares show each screen's last seen time. The coloured squares are green when on, orange when on with a power or sync warning, and grey when off or the server is stale.

On the lab network, open the wall server's page and use **Upload** there to add a photo or video to the TV and wall folder. It should appear in the list within a minute.

- **Identify all** shows each screen's code in big letters (10 s); **Test pattern** shows the alignment grid across the wall (60 s). Tap a screen square to do either on that screen only.
- **Announcements** lists files named `announcement…`. They are not in the file picker and never play in a loop; press **Put on screen** to show one on the whole wall, **Back to schedule** to end it.
- **Bezel gap** (open **Frame gap and test pattern**) adjusts how many pixels are hidden behind the monitor frames, separately for X and Y. Show the Test pattern and use the ±2 or ±10 buttons until the diagonals and circle run straight across the frames. The displayed defaults come from the wall server. Estimate the starting gap as frame width in mm ÷ 0.264 (720N pixel pitch).
- Tap a screen square and choose **Restart client** to restart its player, or **Reboot Pi** to restart that computer. **Reboot all (30 s apart)** asks for confirmation, then reboots screens one at a time.
- **Blackout** turns every screen black; press again to turn it off. **Stop** shows the logo (or black) until **Play**.
- **Night sleep** sets the overnight window when the wall sends black plans and asks screens to turn their displays off. Edit its start and end times here; the display turns back on outside the window.
- **Show now…** plays one thing immediately, above the playlist: Videowall (one file over all screens) or Mosaic (one file per screen, ticked files or all), with Fit (whole picture), Fill (cover, edges cut) or Center. **Back to schedule** returns to the playlist.
- **Emergency message…** displays typed text on every screen over a black background. It stays up until **Back to schedule**.
- **Preset buttons** under the controls show playlist entries marked “Show as a preset button”. Tap one to show that entry immediately; each playlist row also has a play button, and **Show now** begins 3 seconds ahead so the screens start together.
- **The playlist** works like the TV slides: order, dates, times of day, takeover, announcements ("show every … seconds") and "play during a schedule event". The same event linked on the TV and the wall starts on both in the same second. A videowall entry can draw a title, credits, the logo and a black frame (matte) across the screens. Mark an entry as a preset in its editor to add its one-tap button.
- Files come from the TV folder (`smb://192.168.1.131/tv`). A new video needs rendering first (about 3 × its length); the entry shows "rendering n%" and the wall shows its first frame meanwhile.

## The TV and the public site

- **Public schedule:** https://berlogabob.github.io/openlabtwin/. Every filter takes several values (two professors, two rooms); only values from the list can be picked, typing narrows the list. The page opens with the Tech Lab room preselected; picking a professor or another filter removes it, so room and professor combine (pick a room again to narrow). Room and professor are always merged: lessons in the chosen rooms **or** with the chosen professors, so you see their busy times together and can find a free slot. Other filters (degree, course…) always narrow. Bookings are blue and events green. A red line marks the current time in the list, day and week views.
- **Lab TV (showcase):** `http://192.168.1.131/tv/?room=<room>&room=<room>`, on the lab network, or from anywhere over Tailscale as `http://techlab-01/tv/…` (served by the edge node). A top line shows the day (left) and the room names (right); the left third shows the rooms stacked for today, as compact cards (finished items dimmed, the current one outlined, a red line at the current time); the right two thirds play the slides. Room names are the full IADE names from the schedule's Room filter, with spaces as `%20`.
- **Public TV:** `https://berlogabob.github.io/openlabtwin/tv/` (rooms as above) works on any network and shows the same as the lab TV, about 15 minutes behind. Everything you put on the TV is therefore public on the internet. Very long videos (every copy over 95 MB) play only in the lab.

## The TV slides

- **Files:** copy videos and photos into the shared folder `smb://192.168.1.131/tv` (Finder: Go → Connect to Server; Windows: `\\192.168.1.131\tv`), user `TechLAB` with its Samba password, from the lab network. Within a minute they appear in the office. The TV plays MP4 or WebM (H.264, VP8, VP9 or AV1) and JPG, PNG or WebP. The node also makes lighter copies of every video (480p, 720p, 1080p), which takes a few minutes after you add one; iPhone `.mov` and HEVC videos become playable once their copies exist. The TV picks the copy its computer plays smoothly: it starts from the device's memory and processor, steps down when it drops frames and back up after 5 smooth plays. Its footer shows the level in use ("video 720p").
- **The office:** **Screens**, tab **TV**, opens the list of every page the TV plays, in order; the TV loops through it. **Add page** makes:
  - **Video or photo:** a file from the folder, with an optional caption. The frame takes the file's shape (portrait phone photos and videos included). Videos play muted and, by default, to the end (**Play the whole video**); switch that off to cut one after a number of seconds.
  - **Bio:** a name, role and short bio, with an optional photo.
  - **QR code:** a link and a caption; the node draws the code.
  - **Text:** a title and text.
  - **Upcoming events (automatic):** each approved event of the next 14 days, one page each, at this place in the loop.
  - **3 random student ideas (automatic):** a new random pick each loop, in the AI's version, with no names.
  - **Event mode**, on any page: **times** (for example 17:00–20:00, on top of the dates), **Full screen** (the page fills the TV and the schedule hides while it plays) and **Takeover** (during its dates and times the TV plays only takeover pages, in a loop, and switches back by itself afterwards; it switches at the exact minute, by the TV's own clock). The list marks in red a takeover whose dates and times overlap another takeover, and two pages that use the same file. A takeover must have an end ("Until" date or time, or a linked event), otherwise it would hold the TV for good.
  - **Announcement**, on any page: fill in **Show every … seconds** (for example 30, with the page's seconds at 10). The page leaves the loop and interrupts the TV every 30 seconds for 10 seconds, only within its dates and times; with **Full screen** it covers the schedule too, without it only the pages area. Empty the field to put it back in the loop. For a picture, drop it in the TV folder and add a Media page for it.

  **Play during a schedule event:** link a page to an approved event (or booking) and it plays exactly in that event's time slot, taking the dates and times from the schedule. If the event is moved, the page follows; if it is cancelled or deleted, the page stops. Typical use: put the event in the schedule (so it shows in the day's column and on the site), then link its video page, with Full screen and Takeover on.

  Each slide has its seconds on screen (default 10), optional start and end dates, and an on/off switch. Drag to reorder. If a page's file is missing from the folder (renamed or deleted), the page keeps its file name, the list says FILE MISSING, and the TV skips it until the file is back.
- **Starting pages:** the Book me QR code, the Idea hub QR code, Upcoming events and 3 random student ideas. Reorder, edit, hide or delete them like any other page.
- **How it works, and where the files go:** the info button beside the status line, on the TV and on the Video wall tab.
- **Is the TV alive?** The top of the office TV screen shows the node's heartbeat: what plays now ("Takeover: PROTO26 until 20:00" or "Normal loop: 4 pages"), when the playlist was last built, and how many files. It turns red when the build is more than 5 minutes old or the last run failed (with the error). The TV's own footer also says so in red when its playlist is more than 5 minutes old.
- **Several screens:** every TV works out the current page from the clock, so all screens show the same page (and the same second of a video, the same three ideas) at the same moment. They need correct clocks.
- **Busy days:** the schedule column shrinks its text until every card fits.
- The TV reloads every minute. If the internet drops it keeps playing what it has; if the edge node is off, the showcase TV is dark and the public TV keeps playing its last version.
- **The TV computer:** see [edge-node.md → The TV computer](edge-node.md#the-tv-computer-raspberry-pi); its setup is the next [roadmap](ROADMAP.md) item.
- **Calendar:** `…/calendar/lab.ics` subscribes in Google Calendar, Apple Calendar or Outlook.

## Semana 8 highlight

Events whose public note starts with `Semana 8` get an orange tag on the TV (carousel, on their day) and an orange card in the day column. The day column lists every Semana 8 event of the day, in any room (its room on the second line); finished ones drop out. The one-off October 2026 programme loader has been retired; maintain events through the schedule.
