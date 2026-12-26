MINIMAP BUTTON: FOREVER - 1.0.34

Enable "Collect the PvP / group queue button" in /mbf settings to include
Blizzard's queue eye when it is active. The option defaults to off.
For WoW: Forever 1.60.1 (interface 16001).

GET STARTED
Extract the ZIP into your Forever client's Interface\AddOns folder.
The resulting file must be:
Interface\AddOns\MinimapButtonForever\MinimapButtonForever.toc

Restart WoW fully if it was running when the add-on was installed, then enable
"Minimap Button: Forever" in the character-selection AddOns list.

WHAT IT DOES
Minimap Button: Forever finds add-on buttons attached to the minimap and places
them beside one gold controller icon. The bar can run horizontally, vertically or as a grid.
It opens inward from the nearest screen edge so collected icons stay visible.
It collects buttons created by installed add-ons while leaving Blizzard controls,
quest markers, resource nodes and other map-location pins on the minimap.
GatherLite's numbered resource-node pins are excluded while its genuine launcher
remains eligible for collection.
Frames with protected or secret geometry are rejected before collection so their
restricted dimensions are never compared, scaled or restored by this add-on.

CONTROLS
Left-click gold icon   Show or hide the collected minimap icons.
Right-click gold icon  Open or close the add-on settings.
Alt-drag gold icon     Move freely, or around the minimap when rim mode is on.
/mbf                   Open or close settings.
/mbf horizontal        Use a horizontal bar.
/mbf vertical          Use a vertical bar.
/mbf grid              Use a grid.
/mbf columns 4         Set the grid width from two to eight columns.
/mbf size 40           Set the icon size from 20 to 64.
/mbf spacing 4         Set the gap between icons from 0 to 16.
/mbf shape circle      Use the circular gold controller; "square" restores it.
/mbf opacity 70        Set the controller's idle opacity from 20% to 100%.
/mbf autoclose on      Close the bar after clicking a collected icon; "off"
                       keeps it open.
/mbf rim on            Clamp the controller to the minimap rim; "off" restores
                       its saved free position.
/mbf scan              Look for newly loaded minimap buttons.
/mbf exclusions        Choose buttons that must stay on the minimap.
/mbf order on          Enable the saved manual icon order; "off" returns to
                       automatic alphabetical ordering.
/mbf ordering          Open the manual ordering window.
/mbf order reset       Reset the saved order to the current alphabetical order.
/mbf reset             Restore the default layout and settings.
/mbf status            Show the current version and layout.

SETTINGS
The settings window can enable or release collected buttons, choose named add-on
buttons that must remain on the minimap, change orientation,
optionally enable a saved manual icon order and move icons up or down,
show or hide the bar background, choose a square or circular controller, adjust
the controller's idle opacity, optionally close the bar after a collected icon is
clicked, optionally clamp it to the minimap rim, change icon
size and spacing, scan again, or reset the layout. Rim mode saves its angle and
keeps the previous free position unchanged. The controller returns to full opacity while hovered. Size is changed
in settings, not by left-clicking the icon.
Auto-close and manual ordering are off by default. Newly discovered icons are
appended to a saved manual order, while temporarily unavailable icons retain
their positions. Settings, open/closed state and position save
separately for each character.

The prepared button bar can be opened and closed in combat. Minimap buttons are
only collected, released, resized, or rearranged outside combat. Their normal
click actions and tooltips remain owned by their add-ons.
No third-party library is required.

VALIDATION
The manifest, package layout, and Lua source were checked before packaging.
Button discovery, unusual minimap replacements, and protected buttons still need
a live in-game check. See TEST_NOTES.txt for a short checklist.
