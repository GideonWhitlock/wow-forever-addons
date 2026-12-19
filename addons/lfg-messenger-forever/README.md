# Looking for Group: Forever

Looking for Group: Forever adds a single, deliberate contact button to World of
Warcraft: Forever's Looking For Group browser. Select a listing and click once to
whisper the leader with your class and chosen Group Finder role, for example:

> Lvl 35 Warrior DPS here for Stratholme (Main Gate)

The default message always includes your current level, including at the level
cap, and identifies the selected activity, for example:
`Lvl 60 Warrior DPS here for Stratholme (Main Gate)`.

## Features

- One-click whisper for the currently selected Group Finder listing.
- One-click **Invite** button on each eligible individual-player result; no
  selection is needed first.
- Uses the role or roles selected in the Group Finder: Tank, Healer and/or DPS.
- Includes the player's localized class name.
- Automatically includes the player's current level in every default message,
  including at the level cap.
- Uses the activity selected at the top of the Group Finder when a listing
  advertises several dungeons or entrances.
- Editable message template with `{class}`, `{role}`, `{name}`, `{level}` and
  `{activity}`.
- Three-second duplicate-click protection for the same leader.
- Right-click an individual player listing and choose **Suggest invite to party
  leader**. This uses WoW's native invite action: party members send the
  leader an approval prompt, while party leaders invite the player directly.
- Direct invites and invite suggestions automatically tell the player which
  activity and selected role the invitation is for.
- In an assigned five-person party, invites compare the candidate's advertised
  roles with the open tank, healer and DPS slots. Multi-role candidates are
  invited for one compatible vacancy, and incompatible invites are stopped.
- If any current party role is unavailable, the add-on keeps the candidate's
  advertised role wording instead of guessing the party composition.
- The invite follow-up whisper can be disabled in settings without disabling
  the separate Quick Whisper button.
- A role-order control can put Tanks, Healers or DPS first while keeping every
  other result visible. Multi-role players match each role they selected.
- If chat is restricted, prepares the message in the whisper box instead of losing it.
- Draggable minimap button: left-click opens or closes Looking For Group;
  right-click opens settings.
- No automatic searches, applications, invitations or unsolicited messages;
  both the refresh and invite actions still require your click.

## Commands

- `/lfgmsg` or `/lfgmsg options` — open settings.
- `/lfgmsg preview` — print the current message preview.
- `/lfgmsg send` — send to the selected listing, like the on-screen button.
- `/lfgmsg minimap show|hide` — show or hide the minimap button.
- `/lfgmsg reset` — restore defaults.

## Support and source

- [Report an issue](https://github.com/GideonWhitlock/wow-forever-addons/issues/new?template=lfg-messenger-forever.yml)
- [Source](https://github.com/GideonWhitlock/wow-forever-addons/tree/main/addons/lfg-messenger-forever/addon)
- [Changelog](https://github.com/GideonWhitlock/wow-forever-addons/blob/main/addons/lfg-messenger-forever/CHANGELOG.md)

Created by Gideon Whitlock for World of Warcraft: Forever.
