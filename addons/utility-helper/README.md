# Utility Helper: Forever

Utility Helper presents fixed, configurable buttons for learned class utility, emergency recovery, dispels, interrupts, pet care and selected shared utilities in WoW: Forever.

The current release is version **0.1.41** for WoW: Forever **1.60.1** (interface **16001**). Install the `UtilityHelper` folder in `_forever_/Interface/AddOns/`, enable the add-on, and use `/uh` to open settings.

Version 0.1.41 suppresses the Rejuvenation reminder while the intended recipient already has any Rejuvenation rank or the aura check is restricted.

Version 0.1.40 adds the missing learned Warlock reminder to create a Spellstone when no Spellstone rank is carried. It automatically uses the highest learned Create Spellstone rank and follows the same outside-combat conjured-item rules as the existing stone reminders.

The add-on preserves fixed secure actions during combat. Private combat values and protected-action rules limit what it can prove or change dynamically. A `?` indicator means the client withheld enough information to prevent a confirmed-ready result. Use `/uh why` for the most recent decision details.

See the source in [addon](addon/) and released changes in [CHANGELOG.md](CHANGELOG.md).
