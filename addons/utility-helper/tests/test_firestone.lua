local secret = {}
issecretvalue = function(value) return value == secret end

local U = {}
assert(loadfile("addons/utility-helper/addon/Core.lua"))("UtilityHelper", U)

Enum = {WeaponSlot = {MainHand = 0}}
local enchants = {}
C_Item = {
    GetWeaponEnchantInfo = function(slot)
        assert(slot == Enum.WeaponSlot.MainHand, "the main-hand weapon slot should be inspected")
        return enchants
    end,
}
UnitExists = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitOnTaxi = function() return false end
IsMounted = function() return false end
InCombatLockdown = function() return false end
GetInventoryItemID = function(_, slot) return slot == 16 and 19019 or nil end

local entry = {rule = "weaponenchant", target = "player", outOfCombat = true, weaponSlot = 16}

enchants = {{hasEnchant = true, enchantType = 2, enchantID = 1825}}
assert(U.FirestoneActive() == true, "Major Firestone should be recognised")
assert(U.Condition(entry, "player") == false, "an applied Firestone should suppress the reminder")

enchants = {{hasEnchant = true, enchantType = 1, enchantID = 2624}}
assert(U.FirestoneActive() == false, "wizard oil must not count as Firestone")
assert(U.Condition(entry, "player") == true, "wizard oil should not suppress the Firestone reminder")

for _, enchantID in ipairs({1803, 1823, 1824, 1825}) do
    enchants = {{hasEnchant = true, enchantID = enchantID}}
    assert(U.FirestoneActive() == true, "every Firestone rank should be recognised")
end

enchants = {{hasEnchant = true, enchantID = secret}}
assert(U.FirestoneActive() == nil, "secret enchant identity must remain unknown")
assert(U.Condition(entry, "player") == nil, "secret coating data must not enable the reminder")

enchants = {}
GetInventoryItemID = function() return nil end
assert(U.Condition(entry, "player") == false, "the reminder should stay hidden without a main-hand weapon")

print("Utility Helper Firestone maintenance tests passed")
