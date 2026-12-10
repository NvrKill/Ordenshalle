ORDENSHALLE 1.2.0 BETA - MAIN WINDOW & UI FRAMEWORK
Based on the supplied 1.1.0 Beta archive. Author metadata: NvrKill.
Interface 16001. Install by replacing the Ordenshalle folder while WoW is
closed. Keep OrdenshalleDB and OrdenshalleCharDB; back up WTF first.

NEW
- Categorized, collapsible sidebar; original pages retained.
- Dashboard: cached players, characters, online count, active group listings,
  main-character role distribution, recent chronicle events and shortcuts.
  Main and role counts depend on available assignments and profile data.
- Main window: drag by header, resize using lower-right grip, minimize to
  header, maximize/restore, ESC, screen-fit scaling and remembered last page.
- Appearance page: Modern Dark (default), Classic Warcraft, Alliance, Horde,
  automatic faction palette; scale 65-130% (effective scale may be lower
  on small displays), layout reset, position/size lock, optional combat hide.
  Settings are per character. Existing game templates remain for many controls.
- Local navigation/member search, up to 10 displayed matches; it does not
  search recipes or items. Officer pages are excluded when unauthorized.
- Shared theme surfaces/buttons/text and themed roster/list headers and
  selection states. Adaptive columns in Members and Players & Alts.
- Existing integrated/detachable dungeon browser preserved.
- New interface labels added for all 16 locales, with English fallback for
  remaining labels. Earlier localization remains partial; native fonts and
  translated text widths still require actual game testing.

COMMANDS
/oh                 main window (restores a minimized window)
/oh dashboard       dashboard
/oh appearance      appearance settings (alias /oh design)
/oh resetui         reset main window layout, retain selected theme
/oh dungeon         existing dungeon browser
/oh settings        existing options; /oh language <locale> and /reload
Existing other slash commands still work.

COMPATIBILITY AND PRIVACY
Core and gameplay module files unchanged; protocol 3 and existing saved
variable names unchanged. New character-local appearance settings are not
transmitted. Position sharing remains opt-in for new installations; old
settings are preserved. No new external dependencies. No changes to guild
permissions. No HUD, MicroBar, radar, or toast system in this release.

TESTING
All existing 617 assertions passed again. Tests/modern_ui.lua adds 122
assertions for the new shell, simulated frames, themes, layout, navigation,
permission-gated tabs, local search and locale coverage. These mocks do not
simulate WoW rendering, protected frame rules, full real legacy module
layout or live multiplayer. In-game verification is still required.
Use CurseForge Beta release type until client testing is completed.
