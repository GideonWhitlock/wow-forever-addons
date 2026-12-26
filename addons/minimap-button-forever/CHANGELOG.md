# Changelog — Minimap Button: Forever

## 1.0.34

- Added an off-by-default setting to collect Blizzard's shared PvP and group queue button while preserving its native handlers.

## 1.0.33 — 2026-12-26

- Removed the duplicate layout pass on periodic minimap scans and skipped periodic collection while the organiser is disabled.

## 1.0.32 — 2026-12-18

- Ignores non-text values returned as third-party button names rather than
  applying string matching to them during collection scans.
- Prevents the repeated scan error and game stutter reported with a Damage Meter
  session-window button.

## 1.0.31 — 2026-12-16

- Skips forbidden frames while recursively discovering minimap buttons.
- Contains blocked `GetChildren()` calls so one protected frame cannot abort a scan.

## 1.0.30 — 2026-12-12

- Added optional saved manual ordering for collected icons.
- Added an arrangement window with safe Up and Down controls.
- Kept automatic alphabetical ordering as the default.
- Custom order survives scans and reloads; new icons append without disturbing
  the saved sequence, and temporarily unavailable icons keep their positions.
- Added `/mbf order on|off|reset` and `/mbf ordering`.

## 1.0.29 — 2026-12-12

- Preserves owner-controlled icon saturation while collected.
- Fixes ForeverUI Gatherer's launcher flickering between colour and grayscale.
- Avoids overriding status indicators used by other collected add-ons.

## 1.0.28 — 2026-12-07

- Added an optional saved setting that closes the collected-icon bar after a
  collected icon is clicked.
- Kept auto-close disabled by default so existing multi-icon workflows do not
  change unless the player enables it.
- Added `/mbf autoclose on|off`.

## 1.0.27 — Prepared 2026-11-30

- Excluded verified RareNet, QuestForever, Minimap Alert and ForeverUI Gather
  location markers while preserving their genuine minimap launchers.
- Kept the exclusions narrow: exact marker names, explicit marker flags and
  add-on-specific marker payloads only.

## 1.0.22 — 2026-11-09

- Rejected protected, forbidden and secret-geometry frames before collection.
- Guarded third-party button dimensions before comparison and reused the
  approved values during capture, scaling and restoration.

## 1.0.21 — 2026-11-05

- Excluded GatherLite's numbered herb, mining and other resource-node pins from
  the collected bar while retaining the genuine GatherLite launcher.

## 1.0.20

- Added an optional saved minimap-rim mode for the gold controller.
- Alt-drag now changes the controller's angle around the minimap in rim mode.
- Turning rim mode off restores the character's previous free position.
- Existing characters remain in free-position mode unless they enable the new option.
- Added a settings checkbox and `/mbf rim on|off` commands.

This changelog records released add-on versions. Changes that were later replaced
or reverted remain listed under the version in which they shipped.

## 1.0.19 — 2026-10-14

- Added a saved exclusion list for named add-on minimap buttons.
- Added a **Choose exclusions** window that restores selected buttons to their
  original minimap position and keeps them out of future collection scans.
- Preserved each excluded button's own alerts, flashing and click behaviour.

## 1.0.18 — 2026-10-11

- Added saved Square and Circle choices for the gold launcher, with Square
  retained as the default for both existing and new characters.
- Added a saved idle-opacity setting from 20% to 100%.
- Hovering the launcher now restores it to full opacity and leaving restores the
  chosen idle opacity.
- Circle mode applies round masking, background and gold border artwork without
  changing the launcher's reliable click or drag area.

## 1.0.17 — 2026-10-10

- Excluded RestedXP Guides' unnamed numbered quest-step minimap pins from the
  collected button bar without excluding its actual LibDBIcon launcher.
- Strengthened Questie objective-pin detection and release-on-rescan handling.

## 1.0.16 — Unreleased

- Positioned every scaled collected button through a separate unscaled slot.
- Prevented a button's scale from multiplying its bar-position offset, which made
  some buttons detach from the bar and produce uneven gaps at larger sizes.
- Kept every button centred at zero offset inside its slot across the full slider.

## 1.0.15 — Superseded before release

- Fixed mixed icon sizes when adjusting the icon-size slider by scaling each
  collected button, including its border, textures and overlays, as one unit.
- Preserved original aspect ratios and centred each button in an equal-size slot.
- Reclaimed buttons when their owning add-on changes their scale or dimensions.

## 1.0.14 — 2026-10-03

- Restored eligible collected buttons when the bar is opened during combat, fixing
  empty slots left by add-ons that hide their own minimap button on combat entry.
- Kept non-protected collected buttons visible when their owning add-on hides them
  again while the combat bar is expanded.

## 1.0.13 — 2026-10-03

- Allowed left-clicking the controller to show or hide the prepared bar in combat.
- Prepositioned collected buttons outside combat so the combat action only changes
  existing-frame visibility.
- Excluded protected buttons from collection.

## 1.0.12 — 2026-10-02

- Removed the artificial brightness overlays introduced in versions 1.0.9–1.0.11.
- Moved the bar backdrop onto a dedicated lower frame so original button artwork
  renders in front of it.
- Temporarily unlocked LibDBIcon fixed frame levels while collected and restored
  them when released.

## 1.0.11 — 2026-10-02

- Added a circular full-spectrum light layer to Questie and Leatrix Plus icons.
  This approach was removed in 1.0.12.

## 1.0.10 — 2026-10-02

- Strengthened the temporary Questie and Leatrix Plus artwork boost and matched
  Leatrix-created wrapper names. This approach was removed in 1.0.12.

## 1.0.9 — 2026-10-02

- Added a targeted additive artwork boost for Questie and Leatrix Plus icons.
  This approach was removed in 1.0.12.

## 1.0.8 — 2026-10-02

- Stopped retained LibDBIcon mouseover fading while buttons are collected.
- Kept collected button frames and icon textures at full opacity and colour.
- Restored the original fade and texture state when a button is released.

## 1.0.7 — 2026-10-02

- Recognised newer `Minimap.ZoomIn` and `Minimap.ZoomOut` Blizzard frame objects
  and returned them to the minimap if previously collected.
- Forced collected add-on icon textures to full colour and opacity.

## 1.0.6 — 2026-10-02

- Limited collection to buttons created by installed add-ons, leaving Blizzard
  minimap controls in their original positions.
- Prevented mouseover-only LibDBIcon fading from dimming collected buttons.
- Reclaimed collected buttons when another organiser tried to move them outside
  the bar.

## 1.0.5 — 2026-10-02

- Excluded Questie objective markers and respected the standard `MBB_Ignore` list.
- Added recursive minimap-wrapper discovery and direct UI-root candidates for
  genuine add-on launcher buttons.
- Added handling for day/night clock, tracking, world-map and zoom controls; the
  collection policy was subsequently tightened in versions 1.0.6 and 1.0.7 so
  Blizzard controls remain on the minimap.

## 1.0.4 — 2026-10-02

- Kept the gold controller fixed when the bar opens or changes orientation.
- Made horizontal and vertical bars expand inward based on screen position.

## 1.0.3 — 2026-10-02

- Replaced whole-bar frame movement with UI-scale-aware cursor tracking.
- Removed whole-bar screen clamping so a wide bar does not offset the controller
  from the cursor near a screen edge.

## 1.0.2 — 2026-10-02

- Prevented automatic scans and layout refreshes from resetting the bar during an
  Alt-drag.

## 1.0.1 — 2026-10-02

- Corrected the display name to **Minimap Button: Forever**.

## 1.0.0 — 2026-10-02

- Initial full release for WoW: Forever 1.60.1.
- Added horizontal and vertical collection layouts, show/hide controller actions,
  settings, Alt-drag movement, rescan/reset commands and restoration of recorded
  button placement when collection is disabled.
