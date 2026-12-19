local playerLevel = 60

function UnitName() return "Gideon" end
function UnitLevel() return playerLevel end
function UnitClass() return "Hunter", "HUNTER" end
LFGBrowseFrame = {
    ActivityDropdown = {
        GetText = function() return "Stratholme (Main Gate)" end,
    },
}

local Q = {}
assert(loadfile("addons/lfg-messenger-forever/addon/Core.lua"))("LFGMessengerForever", Q)

LFGMessengerForeverDB = {}
Q.InitializeDB()

assert(Q.BuildMessage() == "Lvl 60 Hunter DPS here for Stratholme (Main Gate)",
    "the default max-level message should include level 60 and the selected activity")

playerLevel = 35
assert(Q.BuildMessage() == "Lvl 35 Hunter DPS here for Stratholme (Main Gate)",
    "the default levelling message should include the level and selected activity")

assert(Q.BuildMessage("{class} {role} ready") == "Hunter DPS ready",
    "a custom template without {level} should remain unchanged")
assert(Q.BuildMessage("Lvl {level} {class} {role} here") == "Lvl 35 Hunter DPS here",
    "a custom template should still be able to position the level explicitly")
assert(Q.BuildMessage("{class} {role} for {activity}") == "Hunter DPS for Stratholme (Main Gate)",
    "a custom template should be able to position the selected activity explicitly")

playerLevel = 0
assert(Q.BuildMessage() == "Hunter DPS here for Stratholme (Main Gate)",
    "an unavailable level should not add an invalid prefix")

print("Looking for Group level-prefix tests passed")
