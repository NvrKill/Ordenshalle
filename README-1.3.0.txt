Ordenshalle 1.3.0 Beta – Interface & Immersion
Author: NvrKill | WoW Forever 16001 | Protocol 3

Install: close WoW, back up Ordenshalle and SavedVariables, replace addon folder.
No database migration required. New options are stored per character.

/oh overlay or /oh interface: open Interface & Overlay settings.
/oh hud, /oh micro, /oh roster, /oh radar: toggle the corresponding overlay.
/oh resetoverlay: reset positions, scale, opacity and mouse interaction (keeps enable switches).
/oh dungeon: existing integrated dungeon finder.
Key bindings: toggle HUD and open dungeon finder, under Ordenshalle.

HUD, MicroBar, online roster and radar are OFF by default. Unlock overlays in settings to drag their headers; lock again afterwards. Click-through disables overlay interaction (use /oh overlay to restore). Overlay visibility, scale, opacity and toast duration can be configured. Overlays hide in combat by default. The online roster is paginated; click a row to open the existing member profile.

Radar is north-up, displays up to 40 recent guild location markers in the same world instance and chosen radius, outside instanced content. It uses existing voluntarily shared positions only; enabling radar never enables sharing. It does not record a history. Distances are approximate and depend on UnitPosition availability. Nameplate emblems are experimental, opt-in and only on accessible, unprotected friendly guild nameplates outside combat and instances. No protected actions, no CVar changes, no automatic invites.

Toasts extend the existing Herald (not a second toast system). New matching dungeon listings use level and known role; unknown roles do not match. Applications and accept/decline notifications are deduplicated. Existing login/level/sound options remain under Options. Existing chat application alerts remain independent. Suppressed toasts are not queued for replay. The duration setting applies to new toasts.

Enhanced tooltips show known spec, role, readiness, seen addon version and wishlist counts. The existing unit/item tooltip toggles still apply. The minimap tooltip adds groups, applications, pending transfers and sharing status.

English/German new labels and localized main settings for the other supported locale identifiers; fallback English for remaining labels. Older translation gaps still exist. No new network packet types; Core/Sync.lua and Core/Comm.lua unchanged. Location cache cleared on leaving guild. Existing settings are preserved.

Offline tests cannot establish actual client rendering, combat restrictions, fonts or real multiplayer behavior. Check those in-game before releasing as stable. Radar and nameplates are particularly API dependent. Existing overlay wish-list notifications, toast history, LibDataBroker and direct whisper/invite shortcuts are not included. No external dependencies.
