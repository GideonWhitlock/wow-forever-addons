# Minimap Button: Forever

**Repository identifier:** `minimap-button-forever`  
**Issue label:** `addon:minimap-button-forever`  
**Current public release:** 1.0.32

Version 1.0.34 adds an optional **Collect the PvP / group queue button** checkbox in `/mbf` settings. It defaults to off and restores the original placement when switched off.
**Game flavour:** WoW: Forever 1.60.1, interface 16001

Minimap Button: Forever gathers eligible add-on minimap buttons into one movable,
collapsible bar. The gold controller stays visible while the collected buttons can
be shown or hidden. The bar can run horizontally or vertically and expands inward
from the nearest screen edge.

It is deliberately limited to buttons created by installed add-ons. Blizzard
controls, protected buttons, quest markers, resource nodes and other map-location
pins remain untouched.

Version 1.0.32 ignores non-text values returned by unusual third-party button
name accessors, preventing repeated scan errors and stutter. Version 1.0.31
prevents protected or forbidden frames from aborting recursive
minimap-button discovery. Version 1.0.30 adds optional saved manual ordering with safe Up and Down controls.
Automatic alphabetical ordering remains the default; newly discovered icons append
to a custom order and temporarily unavailable icons retain their saved positions.
Version 1.0.29 preserves the saturation state controlled by each collected
button's owning add-on, preventing status icons such as ForeverUI Gatherer's
launcher from flickering between colour and grayscale. Version 1.0.28 added an
optional saved auto-close setting. When it is
enabled, clicking a collected icon performs its normal action and then closes the
bar. It is off by default so existing multi-icon workflows remain unchanged.

## Installation

1. Download the current release ZIP.
2. Extract the `MinimapButtonForever` folder into the WoW: Forever
   `Interface/AddOns` directory.
3. Confirm that the resulting file is
   `Interface/AddOns/MinimapButtonForever/MinimapButtonForever.toc`.
4. Restart the game if it was running, then enable **Minimap Button: Forever** in
   the character-selection AddOns list.

The add-on is packaged specifically for **WoW: Forever 1.60.1** and interface
**16001**. It is not tagged for Retail, Classic Era or other clients.

## Controls and settings

| Action | Result |
| --- | --- |
| Left-click the gold controller | Show or hide collected buttons, including during combat |
| Right-click the gold controller | Open or close settings outside combat |
| Alt-drag the gold controller | Move freely, or change its angle around the minimap when rim mode is enabled |
| `/mbf` | Open or close settings |
| `/mbf horizontal` | Use a horizontal bar |
| `/mbf vertical` | Use a vertical bar |
| `/mbf size 40` | Set icon size from 20 to 64 |
| `/mbf spacing 4` | Set spacing from 0 to 16 |
| `/mbf shape circle` | Use the circular controller; `square` restores the original |
| `/mbf opacity 70` | Set controller idle opacity from 20% to 100% |
| `/mbf autoclose on` | Close the bar after clicking a collected icon; `off` keeps it open |
| `/mbf rim on` | Clamp the controller to the minimap rim; `off` restores its saved free position |
| `/mbf scan` | Scan for newly loaded buttons |
| `/mbf exclusions` | Choose named add-on buttons that must stay on the minimap |
| `/mbf order on\|off` | Enable the saved manual icon order or return to automatic ordering |
| `/mbf ordering` | Open the icon-order arrangement window |
| `/mbf order reset` | Reset the saved order to the current alphabetical order |
| `/mbf reset` | Restore the default layout and settings |
| `/mbf status` | Print the current version and layout |

The settings window can enable or release collected buttons, keep selected named
add-on buttons on the minimap, select horizontal or vertical layout, show or hide
the bar background, choose a square or circular
controller, change controller idle opacity, change icon size and spacing, rescan,
optionally close the bar after a collected icon is clicked, optionally clamp the
controller to the minimap rim, optionally arrange icons in a saved custom order,
and reset the layout. Hovering
always restores the controller to full opacity. Rim mode saves its own angle, so
turning it off restores the previous free position.
Position and preferences are saved per character.

The exclusion list restores a chosen button to its original minimap position and
keeps it out of future scans, preserving that button's own alerts, flashing and
click behaviour.

## Known limitations

- Collection, release, resizing, reparenting and layout changes are deferred until
  combat ends. Only the visibility of the prepared bar can change during combat.
- Settings and Alt-drag movement are unavailable during combat.
- Protected buttons and Blizzard minimap controls are intentionally excluded.
- Discovery targets button frames attached to the minimap, its wrapper hierarchy,
  or the UI root. Unusual minimap replacements or non-button launchers may require
  a manual `/mbf scan` or may not be compatible.
- Collected buttons keep the click actions and tooltips supplied by their owning
  add-ons. Compatibility can therefore vary when another add-on repeatedly changes
  its own button's parent, visibility or artwork.

No third-party library is required.

## Support

Use the shared repository to [report an issue](https://github.com/GideonWhitlock/wow-forever-addons/issues/new/choose),
review the [public source](https://github.com/GideonWhitlock/wow-forever-addons/tree/main/addons/minimap-button-forever/addon),
or read the [public changelog](https://github.com/GideonWhitlock/wow-forever-addons/blob/main/addons/minimap-button-forever/CHANGELOG.md).

When reporting a problem, use the `addon:minimap-button-forever` label and include
the requested environment and reproduction details. Remove character names,
account identifiers, server addresses and other private information from errors or
screenshots before posting.

## Licence

The add-on source is available under the MIT License. Copyright © 2026 Gideon.
