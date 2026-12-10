Ordenshalle 2.0.0 - Guild Headquarters (Release Candidate)
Author: NvrKill | Interface 16001

INCREMENTAL UPDATE
Apply only to a complete, unmodified Ordenshalle 1.9.0 installation. Extract the archive over the existing Ordenshalle folder, preserving the folder structure. No files need deleting. Back up the addon and SavedVariables first. Do not publish this partial ZIP as a standalone CurseForge release; build a complete package from the updated repository for CurseForge.

New commands:
 /oh calendar   Monthly calendar
 /oh raid       Event agenda and registrations
 /oh perfui     Graphical performance diagnostics
 /oh perf       Chat performance diagnostics
 /oh wizard     Setup wizard

Calendar: Click a date and then an event to open its registrations. Select Local time/UTC to change the date editor and calendar presentation. UTC remains default. For ambiguous/nonexistent DST times use UTC. In the agenda, select an event you own and click +3 weeks (UTC) to create the next three occurrences; existing matching occurrences are skipped, and partial completion is reported in chat.

Security: Administrative data synchronization is still the read-only, explicitly published snapshot model from 1.8. No extra private data is transmitted by this update.

Tests: Offline Lua checks use simulated WoW APIs. Run from the addon root, e.g. texlua Tests/headquarters.lua, texlua Tests/headquarters_ui.lua, texlua Tests/series.lua. Set TZ=Europe/Berlin for explicit DST checks. In-game verification is required before labeling the release Stable.
