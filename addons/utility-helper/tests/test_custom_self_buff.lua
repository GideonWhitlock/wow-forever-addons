local U = {}
assert(loadfile("addons/utility-helper/addon/Core.lua"))("UtilityHelper", U)

InCombatLockdown = function() return false end
U.class = "PRIEST"
U.catalog, U.itemGroups = {}, {}
U.ruleLabels = {buff = "Missing buff"}
U.db = {
    incidental = true,
    showManual = true,
    party = false,
    hidden = {},
    custom = {{
        key = "CUSTOM:19264:buff:player",
        id = 19264,
        class = "ALL",
        rule = "buff",
        target = "player",
        label = "Touch of Weakness (custom)",
        missingAura = true,
    }},
}
U.BuildSpellIndex = function() end
U.ResolveSpell = function(id)
    if id == 19264 then
        return {id = id, name = "Touch of Weakness", icon = 19264, slot = 1, bank = 0}
    end
end

local entries = U.BuildEntries()
assert(#entries == 1, "the saved custom player buff should be prepared")
assert(entries[1].missingAura, "the reminder should check for a missing aura")
assert(entries[1].selfBuff, "the reminder should be classified as a self-buff")
assert(entries[1].maintenance, "the reminder should use the maintenance owner outside combat")
assert(not entries[1].restOnly, "the reminder must not be limited to the rest-only owner")

assert(loadfile("addons/utility-helper/addon/Options.lua"))("UtilityHelper", U)
U.db.custom = {}
local added, message = U.AddCustom(19264, "buff", "player")
assert(added, message)
assert(U.db.custom[1].selfBuff, "new custom player buffs should persist the self-buff classification")
assert(U.db.custom[1].maintenance, "new custom player buffs should persist the maintenance classification")

print("Utility Helper custom self-buff maintenance tests passed")
