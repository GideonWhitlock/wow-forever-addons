# Minimap Button: Forever

Bring scattered add-on minimap buttons together in one clean, movable place for **WoW: Forever**.

Minimap Button: Forever gathers eligible add-on buttons from around the minimap and places them beside one gold controller icon. Left-click the controller to reveal the collection, then click it again to tuck the buttons away.

## Features

- Collects compatible add-on minimap buttons into one collapsible group.
- Choose a horizontal or vertical layout.
- Automatically expands inward from the nearest screen edge.
- Open and close the prepared icon bar during combat.
- Hold **Alt** and drag the controller anywhere on screen outside combat.
- Optionally clamp the controller to the minimap rim; Alt-drag then moves it
  around the rim, and turning the option off restores its saved free position.
- Adjust icon size and spacing from the settings window.
- Choose the original square controller or a circular minimap-style controller.
- Set controller idle opacity from 20% to 100%; hovering restores full opacity.
- Optionally close the collected-icon bar after clicking one of its icons.
- Optionally save a custom icon order using safe Up and Down controls; automatic
  alphabetical ordering remains the default.
- Optional dark bar background.
- Rescan for newly loaded minimap buttons at any time.
- Restores collected buttons to their recorded minimap positions when organisation is disabled.
- Saves position, layout and preferences separately for each character.
- No required libraries or companion add-ons.

Only buttons created by installed add-ons are collected. Blizzard controls—including zoom, tracking and the day/night clock—stay in their original positions. Protected buttons, quest markers, resource nodes and other map-location pins remain untouched.

## Controls

- **Left-click controller:** show or hide collected minimap icons, including during combat.
- **Right-click controller:** open or close settings outside combat.
- **Alt-drag controller:** move the controller and collection location outside combat.
- **`/mbf`:** open or close settings.
- **`/mbf horizontal`:** use a horizontal layout.
- **`/mbf vertical`:** use a vertical layout.
- **`/mbf size 40`:** set icon size from 20 to 64.
- **`/mbf spacing 4`:** set spacing from 0 to 16.
- **`/mbf shape circle`:** use the circular controller; use `square` to restore the original.
- **`/mbf opacity 70`:** set controller idle opacity from 20% to 100%.
- **`/mbf autoclose on`:** close the bar after a collected icon is clicked; use `off` to keep it open.
- **`/mbf rim on`:** clamp the controller to the minimap rim; use `off` to
  restore its saved free position.
- **`/mbf scan`:** scan for newly loaded buttons.
- **`/mbf order on|off`:** enable the saved manual order or return to automatic ordering.
- **`/mbf ordering`:** open the manual ordering window.
- **`/mbf order reset`:** reset the saved order to the current alphabetical order.
- **`/mbf reset`:** restore the default layout and settings.
- **`/mbf status`:** print version and layout information.

## Combat behaviour

The prepared icon bar can be opened and closed during combat. Collection, release, resizing, reparenting and layout changes wait until combat ends. Collected buttons retain the click actions and tooltips supplied by their original add-ons.

## Installation and compatibility

Designed specifically for **WoW: Forever 1.60.1**, interface **16001**. This package is not tagged for Retail, Classic Era or other clients.

Extract the `MinimapButtonForever` folder into the Forever client's `Interface/AddOns` directory. Restart the game after the first installation and enable **Minimap Button: Forever** in the character-selection AddOns list.

Current release: **1.0.30**.

## Support and source

- [Report an issue](https://github.com/GideonWhitlock/wow-forever-addons/issues/new/choose)
- [Source](https://github.com/GideonWhitlock/wow-forever-addons/tree/main/addons/minimap-button-forever/addon)
- [Changelog](https://github.com/GideonWhitlock/wow-forever-addons/blob/main/addons/minimap-button-forever/CHANGELOG.md)

When reporting a problem, name the affected add-on button and include reproduction steps, the expected and actual result, and any redacted Lua or blocked-action error.

Code licence: **MIT**. Created by **Gideon**. The project emblem is original AI-assisted promotional artwork, not an in-game screenshot. The add-on controller uses a texture supplied by the game client.
