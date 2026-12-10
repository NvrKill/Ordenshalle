ORDENSHALLE 1.9.0 BETA — PERFORMANCE & QUALITY ASSURANCE

Apply this incremental ZIP over a complete Ordenshalle 1.8.0 installation.
Back up the addon and SavedVariables first. Keep unchanged files. No files
need to be removed and no manual schema migration is required. /reload.

/oh performance (or /oh perf) prints local session diagnostics: queued
messages, outstanding chunks, receive buffers, transport counters, timer
counts, caught errors and addon memory where the client exposes it. It does
not enable CPU profiling, transmit diagnostics, or print message contents.
Counters reset on reload. Memory readings are client-dependent; no live
CPU, network or memory improvements have been measured in Forever.

Changes: cancel superseded debounce timers when NewTimer is available;
release completed debounce state; retry failed native event registration;
cache roster online counts; avoid redundant overlay sorting and hidden HUD
work; avoid global receive-buffer pruning for every incoming chunk while
preserving per-buffer expiry. Guard reentrant transport pumping. Keep the
legacy name-decoration diagnostic trace in session memory only and clear
it on guild exit. The obsolete persisted trace is removed on initialization.
This does not delete chat history that was explicitly enabled by the user.

Localization: new diagnostics and officer navigation/actions translated for
all 16 locale IDs (enGB/esMX inherit their base locales). The English key
catalog is not a complete inventory of all hardcoded UI text. Other languages
still need substantial translation work; native font rendering is untested.

The wire format, communication prefixes, SavedVariables schema, original
ledger records and administrative permission policy are unchanged. Existing
1.8 security limitations remain: administrative snapshots are read-only and
not encrypted; the native officer channel is the confidentiality boundary.

Manual client checks: large guild roster, login/logout bursts, combat and
instance restrictions, overlay toggles and scaling, multilingual UI, chunk
expiry and large administrative snapshots across two or more real clients.
Measure CPU and memory in the actual game before claiming improvements.
