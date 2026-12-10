ORDENSHALLE v1.8.0 BETA — OFFICER SYNC

Installation: This update ZIP contains only files new or changed relative to
1.7.0. Back up the addon and SavedVariables. Extract over the full 1.7.0
Ordenshalle directory; do not delete unchanged files. /reload or restart.
There are no file deletions and no manual SavedVariables migration.
For a fresh CurseForge install, package the entire reconstructed addon.

Workflow
1. All officers should update to 1.8.0 before enabling the new scopes.
2. As guild master, open /oh adminsync (also in Administration and Sync).
3. Select a rank with the arrow controls. Cycle a dataset's scope:
   - Inherit: existing ranks edit rights apply; no shared snapshot viewing.
   - Allow: native officers can view shared snapshots, existing ranks edit
     rights remain unchanged. No new editing rights are granted.
   - Deny: that scope is disabled in 1.8+ for viewing and administration.
   Guild master remains authorized. Previous versions ignore the new policy.
4. Open Recruitment, Treasury or Raid journal. Publish the selected dataset
   explicitly after reviewing the officer-channel warning. The source is the
   guild master's local record set, not data held by other officers.
5. Authorized officers can request a previously published dataset while the
   current GM is online. Incoming pages may take time depending on Blizzard
   rate limits. The old version remains visible until all pages are valid.
6. Use Publish empty snapshot to replace the shared copy with zero records.
   This never deletes local source records. Recipients can clear local copies.

Privacy and trust
Snapshots contain names and administrative record details. No private note,
applicant role, project label, event title or history text is exported by the
new snapshot code. Native OFFICER transport is not end-to-end encrypted;
any native officer-channel recipient can inspect its traffic. UI scopes
are not a cryptographic confidentiality boundary. Previously received or
copied data cannot reliably be erased remotely. Do not publish sensitive
content in name/identifier fields. SavedVariables are plaintext.
Only the current roster GM is accepted as snapshot or policy author. Scope
updates are sent via GUILD (rank flags only); snapshots and requests use
OFFICER only. No unsigned forwarding or automatic merge is supported.
Checksums and revision checks detect corruption and stale/duplicate data,
not maliciously generated valid records from the trusted GM. Transport
queue acceptance is not delivery confirmation. Cached snapshots expire after
30 days; old local source ledgers, records and journals are not overwritten.

Manual client checks before stable release
- Two or more clients: current GM, authorized officer, denied officer, member.
- Publish each dataset and confirm scope handling, local record isolation,
  permissions on real native officer channel, demotion and guild switching.
- Try large multi-page data, disconnect, request again, empty snapshot,
  client reload, and confirm old copies are not partially replaced.
- Verify native rendering, translations, and protected API behavior.

The offline automated tests exercise real Lua code with simulated WoW APIs.
The actual Forever client and its server-side officer-channel permissions
have not been tested in this environment.
