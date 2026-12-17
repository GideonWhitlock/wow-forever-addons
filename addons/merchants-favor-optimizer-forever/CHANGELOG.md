# Changelog

## 0.1.17 — 2026-12-17

- Fixed the compact crate filler rejecting valid material totals when a crate requires more items than can fit in one native stack.
- The filler now lets WoW consume qualifying materials across multiple full stacks, while retaining consolidation for genuinely mergeable split stacks.

## 0.1.16 — 2026-12-16

- Keeps a crate-material purchase in the searching state until WoW actually opens the exact native Buy page.
- Prevents a delayed or duplicate crate success signal from being mistaken for the following material purchase.
- If WoW cannot open the material result, the optimiser remains on that material and exposes an **Open** retry instead of advancing the bundle.
- Once a crate batch is purchased, locks that crate's chosen material and multiplied quantity instead of re-ranking the recommendation when prices refresh between the two steps.
- Before buying any crate batch, performs an exact live Auction House supply check for its full material quantity.
- If live supply is insufficient or absent, buys no crates, excludes that material for the requested batch size, and refreshes to the next viable recommendation.

## 0.1.15 — 2026-12-16

- Waits for Blizzard's Auction House item-key information before selecting an exact writ or requested item, preventing `SelectBrowseResult` from indexing a missing `itemKeyInfo`.
- Keeps the pending Auction House step intact and retries safely if Blizzard's item data is still loading instead of abandoning or prematurely completing the selection.
- After a writ purchase is detected, immediately opens the writ's missing requested item; if the automatic handoff cannot open, the requested-item button remains available for a manual retry.

## 0.1.14 — 2026-12-11

- Updated all 150 Craftsman's Writs for Blizzard's December 10 hotfix: writ quests are now one-time completions rather than daily quests.
- Updated reputation rewards to 175 for Journeyman, 225 for Expert and 300 for Artisan writs.
- Converted the optimiser's daily purchase marker into permanent per-character purchase history so an already-bought one-time writ is never recommended again.
- Migrates existing daily purchase buckets into permanent history without discarding earlier optimiser purchases.
- Updated the Writs tab wording and eligibility messages to describe one-time quests accurately.

## 0.1.13 — 2026-12-09

- Fixed the optimiser snapping back beside the Auction House every half-second while the player tried to drag it.
- The main window can now be moved freely and remembers its position across sessions.
- Added `/mfo reset` to restore automatic positioning beside Waylaid Crates or the Auction House.
- Clamped the optimiser to the screen so it cannot be dragged completely out of reach.

## 0.1.12 — 2026-12-06

- Replaced visible `item:<number>` placeholders with a clear `Loading item name…` state while WoW loads item data.
- Added an asynchronous item-name cache that refreshes the Crates and Writs recommendations as soon as names become available.
- Prevented Auction House searches from starting until the real item name has loaded, avoiding invalid searches for raw item IDs.
- Preserved all existing crate ranking, batching, filling, writ daily safeguards and quartermaster turn-in behaviour.

## 0.1.11 — 2026-12-01

- Added separate **Crates** and **Writs** tabs to the top of Merchant's Favor Optimizer.
- Added the complete verified catalogue of 150 Craftsman's Writs and their requested items.
- Ranks writs by the combined Auctionator price of the writ and any missing requested item per point of reputation.
- Uses the verified Journeyman, Expert and Artisan writ rewards of 75, 125 and 200 reputation.
- Excludes writs whose daily quest is completed or active, writs already in bags or bank, and writs already purchased through the optimiser during the current daily-reset period.
- Keeps writ purchasing deliberately single-quantity: WoW's normal Buy page opens one writ first, then the requested item only if it is missing.
- Refreshes recommendations when quest state changes and exposes `/mfo writs` and `/mfo crates` shortcuts.
- Preserves all existing crate batching, filling and quartermaster behaviour unchanged.
- Switching between Crates and Writs now cancels an unfinished search automatically instead of trapping the user behind an invisible pending step; `/mfo cancel` is also available.
- Legacy Forever searches now select the native Buy/Browse tab unconditionally, preventing writ searches from remaining on the Post Auctions/Sell screen when the selected-tab state is stale.
- Forever treats writs as individual auctions rather than commodities, so their native screen cannot show the crate-style quantity panel. The optimiser now preselects the cheapest matching writ listing, leaving only WoW's own **Buyout** confirmation click.
- Individual-auction wins are now recognised from WoW's localized auction-success system message, allowing the writ sequence to advance to its requested item just as commodity crate purchases do.
- Corrected the result-selection hook to use Forever's supported `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` event; the unavailable legacy `AUCTION_ITEM_LIST_UPDATE` registration caused a reload-time Lua error in this client.
- Expanded individual-writ completion detection to Forever's UI-information path and Auctionator's own `ERR_AUCTION_BID_PLACED` success signal, with normalized item-link and apostrophe handling.
- Added `/mfo bought` as an explicit recovery action for an already-won writ whose success event was missed; it works only while a writ purchase is pending.
- Added a pending-step money-deduction fallback for Forever clients that display the auction win but do not deliver either purchase-success event to the optimiser.
- Extended success handling and `/mfo bought` to the requested-item step as well as the writ itself.

## 0.1.10 — 2026-12-01

- Added selectable **Buy ×5**, **Buy ×10**, **Buy ×15** and **Buy ×20** actions for the current best crate-plus-material bundle.
- Batch purchases advance to the matching number of complete material bundles, such as five Apprentice Textiles crates followed by 100 Light Leather.
- The next-material label now displays the multiplied batch quantity before it is pressed.
- Pending-purchase text uses the full-width purchase row and a shorter label so it stays inside its button.
- Adds a separate, movable 48-pixel **Waylaid Crate Filler** button that remains available away from the Auction House; toggle it from the optimiser or with `/mfo fill`.
- Scans every backpack, equipped-bag and reagent-bag index plus the actual stack sizes, matching the proven Waylaid Crates approach instead of relying on WoW's aggregate item-count result.
- Each secure player click uses one crate and its exact matching material stack; protected item use is never automated from bag events.
- Binds the secure macro explicitly to the left mouse button using Forever's working `type1`/`macrotext1` button-up pattern.
- Detects materials split across several stacks; the first deliberate click combines them and subsequent repeat-clicks fill crates, avoiding WoW's false not-enough-materials result.
- Automatically shows the compact filler when a crate is fillable or needs stack consolidation, and hides it when no matching work remains.
- Uses Forever's supported `C_Item.GetItemInfo` stack-size lookup with a guarded legacy fallback during consolidation.
- Keeps batching disabled when the selected recommendation is no longer ranked first or the current mode is not Crate + materials.
- Restores the optimiser's required quantity after WoW reports that an auction is no longer available instead of leaving the native Buy panel at one.
- Automatically cycles through completed sealed-crate quests at both faction quartermasters, accepting, completing and claiming each crate turn-in in sequence.
- Limits quest automation to the eight verified `A Sealed Crate` quest IDs, so unrelated quests and quartermaster dialogue are never selected.
- Keeps sealed-crate hand-ins permanently enabled and retries the refreshed quartermaster list after each reward so the next crate opens automatically.
- Requests a quartermaster gossip refresh after each verified crate reward, including on `QUEST_TURNED_IN`; Forever still closes the server interaction after another copy of the same Expert repeatable quest, so that specific duplicate requires a fresh player interaction.
- Falls back to the exact `A Sealed Crate` title on Forever's quest-greeting screen when its modern gossip list is empty.

## 0.1.9 — 2026-12-01

- Fixed a Lua error after opening a recommended material purchase when its display name had not been stored on the pending purchase record.
- Persisted the resolved item name before the native Auction House handoff changes state.
- Added a defensive item-name fallback to both pending-purchase button labels.

## 0.1.8 — 2026-11-13

- Added visible Recalculate feedback with the recalculation time.
- Recalculate now states whether the current recommendation remains best or has changed.
- Reverified Favor rewards used by cost-per-Favor ranking: raw Apprentice/Journeyman/Expert crates award 5/10/15, while crafted crates award 10/20/30.
- Added regression checks that prevent those reward mappings from changing silently and keep unverified Artisan crates excluded.
- Added new crop-safe Waylaid Crate project artwork for public listings.

## 0.1.7 — 2026-11-12

- Removed every protected programmatic purchase call that WoW Forever blocked with `Interface action failed because of an AddOn`.
- The optimiser now opens the exact item and quantity in WoW's native Buy page; the player completes the purchase with WoW's own Buy button.
- Advances from the crate to its matching materials only after WoW reports a genuine successful purchase.
- Locks the selected crate and material bundle for the whole sequence so price/database refreshes cannot switch to another recommendation midway.
- Keeps routine purchase preparation silent while preserving useful error messages.

## 0.1.6 — 2026-11-12

- Fixed WoW's `Interface action failed because of an AddOn` error during commodity purchases.
- Kept the single purchase button, but split each protected purchase into two deliberate presses: prepare/check the live price, then confirm the displayed total.
- Moved both protected Auction House calls directly onto player button clicks instead of delayed callbacks.
- Added reliable crate search names and a safe retry state when WoW has not loaded an item's name yet.
- Prevented purchase preparation while Auctionator is still scanning.

## 0.1.5 — 2026-11-12

- Replaced the separate crate, material and next-item controls with one alternating Buy next button.
- One press now searches the native Auction House, checks the live total against the recommendation and confirms one commodity purchase.
- The button advances from crate to the complete material quantity only after the preceding purchase succeeds.
- Purchases with a live-price increase beyond the configured tolerance are cancelled and require a fresh press.

## 0.1.4 — 2026-11-12

- Kept Auctionator as the price source while moving purchasing searches to WoW's normal Buy/Browse Auctions interface.
- Opens the exact native result and supplies the requested quantity, such as one crate or twenty Silverleaf.
- Removed routine successful-search messages from chat; only errors and material price-change warnings remain.

## 0.1.3 — 2026-11-12

- Replaced the multi-row ranking table with one clear best-bundle recommendation card.
- Added separate exact Auctionator searches for the recommended crate and its required material quantity.
- Added a stateful next-item button that cycles crate, materials, crate without relying on auction winnings already being collected from the mailbox.
- Kept every auction purchase subject to the player's confirmation inside Auctionator.

## 0.1.2 — 2026-11-12

- Matched the mode controls more closely to Auctionator: grey and gold when inactive, gold-highlighted with white text when selected.
- Added a dark header band, gold column dividers and a header rule so Total and Per Favor read as separate fields.
- Widened and realigned the results table while preserving the crate/bundle column.
- Raised the optimiser above guide arrows and other world-overlay widgets so they cannot show through its panel.

## 0.1.1 — 2026-11-12

- Restyled the active purchase mode as a gold-highlighted Auctionator-style tab instead of disabling and greying it out.
- Split the results heading into aligned name, total-cost and cost-per-Favor columns.
- Preloaded crate and material item data so item names replace numeric fallbacks as soon as the client supplies them.

## 0.1.0 — 2026-11-12

- Added verified Apprentice, Journeyman and Expert Waylaid Crate rankings.
- Added full replacement-cost and cost-per-Favor calculations.
- Added verified coin-return deductions so rankings use net cost.
- Added crate-plus-materials, missing-materials and crate-only modes.
- Added bags and bank ownership checks.
- Added Auctionator price freshness, autoscan awareness and exact-search handoff.
- Added per-purchase re-pricing and material-change pause.
- Added dynamic placement beside Waylaid Crates or the Auction House.
- Excluded Artisan crates until exact Favor rewards can be verified.

