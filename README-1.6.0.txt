ORDENSHALLE v1.6.0 BETA — Raid & Events

INSTALLATION
Close WoW. Back up the addon folder and SavedVariables. Replace the entire
Interface/AddOns/Ordenshalle folder. Restart WoW. Existing SavedVariables
remain in use. No manual migration is required.

CALENDAR / AGENDA
Open Raid & Events from Activities, the dashboard shortcut or /oh events
(aliases: /oh raid, /oh calendar, /oh kalender, /oh dkp).
The chronological agenda is searchable and can include past events. It is not
a native Blizzard calendar or month grid. An officer with the existing 'ranks'
permission can publish up to 12 event slots per author. Enter event name, type
(RAID, DUNGEON, SOCIAL), start as YYYY-MM-DD HH:MM UTC, duration in minutes,
Tank/Healer/Damage quotas (total 1–40), and optional public note. Dates must be
within 60 days in the future; duration 15–720 minutes. UTC is used explicitly;
convert your local time before entering it (e.g. 20:00 CET = 19:00 UTC).
All displayed event times are UTC. No timezone/DST auto-conversion is attempted.
Only the author can edit or cancel their events. Repeat +7 days publishes a
separate event with the same details, if within the horizon and slots available.
This is manual weekly duplication, not an automatic recurring series.

REGISTRATIONS
Select an event and click Registrations. Choose role and Going/Tentative/
Declined. The RSVP belongs to the sending character, not the event owner.
Confirmed slots are calculated locally by ascending signup revision and full
character name, per role quota. Additional Going responses are waitlisted.
Tentative/Declined do not reserve slots. Changing an RSVP resets its priority.
Waitlisted characters automatically move up when space becomes available.
Results are provisional until clients receive all responses; they are not an
organizer's manual confirmation or automatic group invites. RSVP closes at start.
Up to 48 retained RSVP records per member; purge removes expired/cancelled events.
Raid readiness is displayed from existing shared profile self-report if available.
The optional raid reminders toggle is per character/guild, off by default. It
shows one toast per event within 15 minutes before start for Going responses
(including waitlisted), while online and global toast settings allow it.

LOCAL RAID JOURNAL
Requires 'ranks' permission. Open an event, then Registrations, then Raid
journal; select a member or type their exact full roster name. For attendance,
select a started event and enter ATTENDED or ABSENT. One active attendance
record per character/event is allowed. LOOT records an item ID and recipient;
AWARD and SPEND record positive integer DKP amounts, 1–1,000,000 per entry.
Negative calculated DKP balances are allowed. Select a journal entry to view
its details or void it; voided entries remain in history and do not count in
stats. A manually entered attendance record can be corrected by voiding it
and recording a new one. Use the Stats button with a character name to refresh
individual attendance, absence and DKP totals. The journal stores up to 2,000
entries (including voided entries) per character and guild. No automatic raid
attendance, loot roll, item distribution, bid, or DKP transfer is performed.
The journal is local, unencrypted, not synchronized, and is accessible through
SavedVariables. Designate a single raid bookkeeper; back up the data.

SYNC AND PERMISSIONS
Public events and responses use the new OHRaid3 prefix. Original core Protocol 3
and prior modules are unchanged. Sender, guild, channel, schema, bounds,
revision and permission checks are applied; obsolete revisions are ignored.
Event identity is separate from slot; reusing a cancelled slot does not inherit
old signups. Event records (including tombstones) have a 90-day creation/revision
window. Events are only visible while their owner remains authorized. Requests
are rate limited; snapshots contain only the sender's own events and RSVPs.
If a response arrives before its event, it is discarded; periodic requests
can recover it when the original senders are reachable. Offline authors and
members cannot supply historical data until they reconnect. No central server.
Existing ranks permission is reused; no distinct raid leader/assistant right.
No journal, private notes, actual guild bank or loot is transmitted by this module.
Older addon versions ignore the new prefix. No external dependencies.

LANGUAGES AND TESTING
New module fully defines its English and German strings; the navigation title
is translated into the other base languages. Remaining new labels fall back to
English. Existing 16 locale identifiers remain supported, with prior partial
translation coverage unchanged. Automated contract and mocked UI tests are in
Tests/. Real Forever client rendering, chat transport, permission propagation,
multiplayer convergence and localized fonts still require live testing. Beta.
