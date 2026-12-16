# Changelog

This file records public release versions and verified changes only.

## 1.1.24 — 2026-12-16

- Adds an optional setting that hides Misspelled's fallback caret overlay for
  players who prefer to use only WoW's native chat cursor.
- Keeps the overlay visible by default and applies changes immediately without
  altering chat text, focus, selection, scrolling or cursor position.

## 1.1.23 — 2026-12-02

- Prevents a duplicate cursor when Forever restores its native caret while the
  player moves left through an existing draft.
- Shows the visual fallback only at the live typing position at the end of the
  text, where the Forever client was confirmed not to draw its native caret.

## 1.1.22 — 2026-12-02

- Adds a persistent visual-only insertion caret for Forever builds that do not
  reliably draw Blizzard's native chat cursor.
- Drives the fallback from a separate read-only observer and renders it in a
  mouse-disabled sibling frame without changing text, focus, selection,
  scrolling or the edit box's real cursor position.
- Keeps the hook-free edit-box design, 125-percent correction menu and configured
  underline colour.

## 1.1.21 — 2026-12-02

- Removes every Misspelled script hook from Blizzard chat edit boxes so native
  drag-selection remains entirely under client control.
- Observes text and right-click releases from a separate non-interactive frame.
- Enlarges the correction context menu by 25 percent for readability.

## 1.1.20 — 2026-12-01

- Replaces overpainted misspelling glyphs with non-interactive coloured
  underlines, leaving Blizzard and Prat as the only renderers of chat text.
- Prevents overlay glyphs from obscuring native drag-selection and caret feedback.

## 1.1.19 — 2026-11-30

- Restores Blizzard's native mouse-drag selection and horizontal scrolling by
  removing the previous synthetic-caret polling hooks and duplicate line overlay.
- Retains per-word spell checking and right-click corrections.

## 1.1.18 — 2026-11-19

- Prevents Prat's channel-coloured font shadow from appearing as a cyan glow
  around misspellings that use a custom highlight colour.
- Replaces the overlay's channel-coloured shadow with a neutral black mask so
  custom-coloured misspellings stay crisp while preserving the edit box font,
  plain text and right-click corrections.
- Draws one complete line overlay instead of separate word overlays, preventing
  spacing drift and coloured edges on repeated misspellings.

## 1.1.17 — 2026-11-19

- Restores right-click correction, ignore and Add to Dictionary actions when
  WoW leaves the text cursor elsewhere in the draft.
- Identifies the highlighted word beneath the mouse directly, while retaining
  cursor-position lookup as a compatibility fallback.

## 1.1.16 — 2026-11-19

- Keeps the fallback chat caret independent from misspelling word overlays, so
  it remains visible in empty, one-character and temporarily unchecked drafts.
- Restores the caret whenever the chat edit box regains keyboard focus.
- Adds a lightweight focused-box check that repairs the caret when WoW or a
  chat add-on redraws the edit box without sending a cursor-change event.

## 1.1.15 — 2026-11-18

- Prevents pasted smart punctuation and other multi-byte characters from being
  split into invalid UTF-8 word fragments by Lua's byte-based pattern matcher.
- Invalid fragments are ignored instead of being sent into the dictionary's
  affix engine, preventing the repeated `Invalid UTF-8 character` Lua error.
- Normal surrounding words continue to be checked without changing pasted text.
- Keeps the fallback insertion caret visible when pasted text is wider than the
  chat box and the user moves through it with Left or Right.

## 1.1.14 — 2026-11-18

- Keeps a visible chat insertion caret at every position when Leatrix Plus enables left/right arrow-key movement.
- Temporarily hides only the misspelling overlay for the word containing the caret; spelling checks and right-click corrections remain active.
- Draws a persistent visual-only fallback caret when the Forever chat edit box moves its insertion point without rendering the native caret.
- Does not change Leatrix Plus's arrow-key preference or the chat edit box's keyboard mode.

## 1.1.13 — 2026-11-18

- Places visual misspelling highlights on the highest overlay sublevel so chat
  replacements such as Prat cannot leave fragments of their channel colour
  visible through a newly selected highlight colour.
- Preserves the non-mutating chat text, long-draft safety and right-click corrections.

## 1.1.12 — 2026-11-17

- Prevents visual highlights from moving onto the wrong words when a draft is
  wider than the chat box; spelling checks and right-click corrections remain active.
- Hooks the Forever client's active chat-box path so edit boxes created after
  login receive spelling and right-click support.

## 1.1.11 — 2026-11-16

- Restored the missing chat edit-box mouse adapter so right-click correction menus open again.
- Preserved the 1.1.10 final-word and trailing-space correction behaviour.

## 1.1.10 — 2026-11-16

- Fixed right-click corrections for the final word in a draft before punctuation is typed.
- Fixed the same correction menu after a trailing space by walking back to the preceding word.
- Preserved the non-mutating overlay and slash-command safeguards.
- Opens WoW's familiar colour palette from a clearly labelled button or the colour swatch.
- Keeps an optional six-digit hex field, immediate preview and reset button for advanced use.

## 1.1.9 — 2026-11-15

- Added an accessible misspelling-highlight colour setting.
- Accepts a six-digit hex colour in the add-on settings, with an immediate preview and reset button.
- Updated the safe visual overlay immediately when the saved colour changes.

## 1.1.8 — 2026-11-13

- Clears stale spelling highlights when you backspace, replace text, or edit a draft.
- Waits for a word boundary before highlighting the word you are typing.

## 1.1.7 — 2026-11-13

- Removed a duplicate call to Blizzard’s protected chat activation function that could interfere with chat in combat.
- Deferred attaching hooks to new chat edit boxes during combat.
- Verified typing and right-click spelling corrections in open-world combat. Battleground chat remains unverified.
- [CurseForge release](https://www.curseforge.com/wow/addons/misspelled-forever/files/9601132).

## 1.1.6 — 2026-11-11

- Restored per-word light-blue misspelling highlighting through a non-mutating visual overlay.
- Kept Blizzard's chat text untouched, preserving the verified `/target` protected-command fix.
- Removed the ambiguous `ABC?`-only warning.

## 1.1.5 — 2026-11-11

- Removed Misspelled's pre-hook from Blizzard's protected Enter handler, fixing the remaining `/target` blocked-action fault.
- Replaced injected inline colour codes in the default chat edit box with a non-mutating `ABC?` spelling indicator.
- Preserved plain-text checking and right-click corrections without altering slash-command text.

## 1.1.3 — 2026-11-11

- Fixed messages containing highlighted misspellings sometimes disappearing when Enter was pressed.
- Moved highlight cleanup to run before WoW's chat-send handler without replacing the protected chat API.

## 1.1.2 — 2026-11-11

- Stopped replacing WoW's protected chat-send function.
- Preserved spelling-highlight cleanup in the chat edit box before manually typed messages are sent.
- Prevented Misspelled from blocking automatic announcements made by unrelated add-ons.

## 1.1.1 — 2026-10-11

- Fixed the minimap button sitting inside the minimap instead of on its border.
- Replaced the fixed placement radius with size- and scale-aware minimap-ring geometry.
- Preserved saved button angles, dragging, visibility controls and position reset behavior.

## 1.1.0 — 2026-10-03

- First CurseForge release submission for WoW: Forever 1.60.1.
- Added live spelling checks for completed words in Blizzard chat edit boxes.
- Added light-blue misspelling highlighting with configurable colour.
- Added right-click correction suggestions, Ignore All and Add to Dictionary actions.
- Added a personal dictionary editor with persistent saved words.
- Added automatic locale selection and seven bundled language dictionaries.
- Added WIM integration support and automatic acceptance of available friend and guild names.
- Added safe removal of highlight colour markers before chat messages are sent.
- Added a draggable minimap button with saved visibility and position.
- Added settings, personal-dictionary, minimap visibility and minimap reset commands.
- Bundled the required Ace3 libraries for standalone installation.
