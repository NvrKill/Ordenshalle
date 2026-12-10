ORDENSHALLE v1.5.0 BETA — Guild Economy

INSTALLATION
Close WoW. Back up the existing Ordenshalle addon folder and SavedVariables.
Replace Interface/AddOns/Ordenshalle with the included folder. Restart WoW.
Keep your existing SavedVariables. No manual migration is required.

OPEN THE ECONOMY WORKSPACE
/oh economy (or /oh wirtschaft, /oh treasury, /oh crafting)
Use Guild Economy in the sidebar under Economy, or its dashboard shortcut.

PROJECTS
Officers with the existing 'ranks' permission can publish up to five projects
per author. Enter a title, target amount in gold, manually reported funding
and optional public note. For example, enter 350 and 100 to display 100/350g
for a guild bank expansion. Update your own record to report new progress.
Project funding is NOT calculated from the actual guild bank or local ledger.
Only the author can edit/delete their own projects. Use a unique project title
if you want to compare with local ledger entries under the same title.

MATERIAL DEMAND
Authorized officers publish item ID or item link, desired quantity and public
note. Available stock and remaining need use ONLY accessible bank snapshot
tabs; they are not an authoritative total. If no tabs are known, stock is unknown.

CRAFTING ORDERS
Any guild member can publish an order with an item ID/link, quantity, status,
optional guild member name and public note. The owner manages the order:
OPEN, ASSIGNED, COMPLETED, CANCELLED. ASSIGNED requires a current guild member.
A known recipe does not guarantee materials, skill availability or agreement.
The crafter cannot change another player's order. The requester must coordinate
with the crafter and manually update the status. No actual crafting, payment,
item delivery or agreement is automated. Optional assignment toasts (off by
default) can be enabled in Interface & Overlay. Only live new assignments
trigger them, not snapshots or duplicate messages.

WISHLISTS
Uses the existing personal wishlist storage and core synchronization protocol.
Enter item ID/link and quantity; zero removes your own wish. The economy page
aggregates the wishes of guild members. The bank's existing wishlist feature
remains unchanged. The new form limits newly added wishes to 50 distinct items.
An existing larger list is not truncated.

LOCAL LEDGER
Requires the existing 'ranks' permission. It is a MANUAL local ledger, not the
server's guild bank balance or transaction log. Record opening balance (first
entry only), donation (donor name required), income or expense. Amounts are
entered as gold with up to 4 decimal places (e.g. 100, 1.25, 0.0001); either a
period or comma is accepted as decimal separator, no grouping separators.
Amounts are stored as integer copper; each is limited to 1,000,000 gold.
Enter optional project name and private note. The totals show recorded net
balance, donation/income/expense totals, and largest recorded contributors.
Select an existing entry and reverse it to correct a mistake: the original
remains and a compensating entry is appended. Duplicate reversals are rejected.
There is a limit of 1,000 total entries including reversals. Keep backups.
Ledger entries are stored per character and guild, not synchronized, and not
encrypted. They are accessible in local SavedVariables even without UI rights.
Other officers do NOT share this ledger. Designate one bookkeeper to avoid
multiple inconsistent local ledgers. Record only necessary data.

SYNCHRONIZATION
New public records use OHEcon3; existing core sync remains Protocol 3 and the
management and dungeon transports are unchanged. Public records are owned by
the author, scoped to guild, and bounded to 5 slots per kind and author. They
expire 90 days after the latest revision. Deletes retain revision tombstones
until expiry. Only direct author messages are accepted; the server's actual
membership/permissions are not modified. Incoming sender, channel, guild key,
record limits and officer rights are checked. Periodic requests and the manual
sync button obtain records from reachable authors; the button has a 120-second
cooldown. New clients cannot retrieve records if the original author is offline
until they become reachable. Queued transport does not guarantee delivery.
No external service, real-money payment, guild bank mutation, or automatic gold
transfer is introduced. Older addon versions ignore the new economy prefix.

LANGUAGES AND TESTING
New economy texts are fully defined in English and German; key navigation and
status labels in other supported locales. Remaining strings fall back to English.
Offline contract tests and simulated UI tests are included in Tests/.
Real Forever-client rendering, guild bank APIs, chat transport, permissions and
multiplayer synchronization still require live testing. Beta release.
