ORDENSHALLE v1.4.0 BETA — Guild Management

Install: close WoW, back up your Ordenshalle folder and SavedVariables,
replace Interface/AddOns/Ordenshalle with the included folder, then restart.
Keep your existing SavedVariables. No migration step is needed.

Open /oh management (or /oh verwaltung). The dashboard also has a shortcut.
Announcements: authorized users can publish up to five active announcements
at once. Select an own announcement to edit or delete it. Announcements
expire 30 days after their latest revision. All guild members with this
version can read them. Hover over the list entry to see the full message.
Marking as read is local. Send read receipt explicitly to whisper a confirmation
to the author; a queued message does not guarantee delivery. Each new revision
has its own read status. Use the synchronization button to request public
records (120-second cooldown); authors need to be online and reachable.

Absences: publish 1–90 days starting now, or end the current notice. The
character name and end time are guild-visible. No medical/personal reason
is collected; the notice does not modify existing inactivity rank rules.

Recruitment: officers with the 'ranks' permission can create and edit local
applicant records. Use the status selector and record only necessary data.
No external applicants are automatically contacted or invited.

Member records: select a current guild member, set the trial status and
number of days, write a local note if needed, or open the existing profile.
Due trials are counted in the management summary. This is separate from the
existing rank-rule queue; use that queue to review any actual rank change.
Records show existing chronicle events and latest manual trial change.

Recruitment needs: enter desired counts for tank, healer and damage mains.
The comparison uses known roles of current main characters; unknown roles
are shown separately. It is not a class/raid composition optimizer.

Private recruitment/notes/targets are stored per character and guild on the
local machine. They are NOT synchronized or encrypted. Applicant records
are purged after 90 days since last update when maintenance runs with rights;
departed member records are pruned after 90 days since their last update.
Delete an individual record manually when no longer needed. Back up or remove
SavedVariables separately if appropriate. Public notices and absence records
may have already been received by other members; deletion cannot revoke
copies outside the addon or ensure an offline peer has received the change.

TESTING: offline Lua syntax + simulated regression checks, not live client.
Commands and UI may require adjustments after testing in WoW Forever.
