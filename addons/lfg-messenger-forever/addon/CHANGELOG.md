# Changelog

## 1.0.14 — 2026-12-21

- Fixed Quick Whisper failing with `Invalid escape code in chat message` when
  Blizzard's multi-activity dropdown supplied an internal plural-format token.
- Multi-selection summaries now fall back to the listing's specific activity,
  and all outgoing whisper text is stripped of unsafe UI-formatting codes.

## 1.0.13 — 2026-12-18

- Quick Whisper now includes the activity selected in the Group Finder, for
  example: `Lvl 60 Hunter DPS here for Stratholme (Main Gate)`.
- When a group is listed for several activities, the whisper uses the activity
  currently selected at the top of the browse window rather than an ambiguous
  activity from the listing.
- Added `{activity}` to the editable whisper-template placeholders and migrated
  the previous default template automatically.

## 1.0.12 — 2026-12-15

- Direct invites now count the assigned roles already present in a five-person
  party and choose one compatible missing role from the candidate's listing.
- A Tank/DPS candidate is now invited specifically as Tank when the party
  already contains its healer and three DPS players.
- An invite is stopped when the party role census is reliable but the candidate
  has not advertised any remaining vacancy.
- If a current party member has no readable assigned role, invite wording falls
  back to the candidate's advertised roles rather than guessing.
- Fixed recycled result rows retaining another player's invite target. The
  clicked button now resolves the row's current result at click time and prefers
  current ScrollBox element data over stale frame fields.

## 1.0.11 — 2026-12-13

- The default Quick Whisper now always includes the player's level, including
  at the level cap, for example: `Lvl 60 Hunter DPS here`.

## 1.0.10 — 2026-11-21

- Quick Invite now resolves and invites the exact player represented by the
  clicked result row instead of relying on Blizzard's current row selection.
- Invite follow-up whispers now describe the invited player's advertised role;
  the Tanks/Healers/DPS-first sorting choice no longer changes that wording.

## 1.0.9 — 2026-11-17

- Added **Whisper the player after an invite** to the add-on settings.
- Turning it off suppresses automatic invite follow-up whispers without disabling
  the separate Quick Whisper button.
- The existing minimap setting and `/lfgmsg minimap show` command remain available.

## 1.0.8 — 2026-11-14

- Added an **Invite** button directly to each eligible individual-player result,
  so the player no longer has to select the listing first.
- Changed the role control from a filter to a priority order. Tanks, healers or
  DPS can be placed first while every other result remains visible underneath.

## 1.0.7 — 2026-11-11

- The default Quick Whisper now includes the player's current level below the
  level cap, for example: `Lvl 35 Hunter DPS here`.
- Max-level players keep the shorter message, for example: `Hunter DPS here`.

## 1.0.6 — 2026-11-10

- Added activity-and-role whispers for direct invites and party-member invite
  suggestions.
- Suggested players are told to wait for the party leader's invite.
- Added duplicate protection for invite whispers.

## 1.0.4 — 2026-11-07

- Renamed the public add-on to **Looking for Group: Forever**.
- Kept the existing add-on folder, saved variables and slash commands so current installations and settings continue to work.

## 1.0.3 — 2026-11-07

- Renamed the add-on to **LFG Messenger: Forever** before public release.
- Renamed the settings commands to `/lfgmsg` and `/lfgmessenger`.
- Preserved settings created by the local pre-release build during the rename.

## 1.0.2 — 2026-11-07

- Reduced and aligned the centre Quick Whisper button so it has clear spacing from Blizzard's **Send Message** and **Group Invite** buttons.

## 1.0.1 — 2026-11-07

- Fixed the right-click **Suggest invite to party leader** option not appearing because the menu extension was attached to the Group Finder mixin rather than the live Browse frame.

## 1.0.0 — 2026-11-07

- Added a one-click class-and-role whisper for the selected Group Finder listing.
- Added an editable message template and clear preview.
- Added duplicate-click protection and safe fallback when direct chat is restricted.
- Added a right-click Suggest Invite action for individual player listings,
  sending the suggestion to party chat and the party leader.
- Added a draggable minimap button and slash commands.
