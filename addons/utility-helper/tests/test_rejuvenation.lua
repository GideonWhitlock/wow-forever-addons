local U = {}
assert(loadfile("addons/utility-helper/addon/Catalog.lua"))("UtilityHelper", U)
assert(loadfile("addons/utility-helper/addon/Core.lua"))("UtilityHelper", U)
U.db = U.defaults
local secret = {}
issecretvalue = function(value) return value == secret end
UnitExists = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitCanAssist = function() return true end
UnitHealth = function() return 30 end
UnitHealthMax = function() return 100 end
InCombatLockdown = function() return true end
Enum = {SecrecyLevel = {NeverSecret = 0}}
C_Secrets = {GetSpellAuraSecrecy = function() return 0 end}
local active = {player = 9840}
C_UnitAuras = {
    GetUnitAuraBySpellID = function(unit, id)
        if active[unit] == secret then return secret end
        if active[unit] == id then return {spellId = id} end
    end,
}
local rejuvenation
for _, entry in ipairs(U.catalog) do
    if entry.key == "DRUID:774" then rejuvenation = entry; break end
end
assert(rejuvenation)
assert(U.Condition(rejuvenation, "player") == false, "an active higher rank must hide the prompt")
assert(U.Condition(rejuvenation, U.UnitFor(rejuvenation)) == true, "the player's aura must not hide an ally's prompt")
active.target = 417057
assert(U.Condition(rejuvenation, U.UnitFor(rejuvenation)) == false, "the alternate aura must hide the ally's prompt")
active.player = secret
assert(U.Condition(rejuvenation, "player") == false, "an unreadable aura must not show the prompt")
active.player = nil
assert(U.Condition(rejuvenation, "player") == true, "the prompt must return when low health and no aura are confirmed")
UnitHealth = function() return 100 end
assert(U.Condition(rejuvenation, "player") == false, "full health must still hide the prompt")
print("Utility Helper Rejuvenation checks passed")
