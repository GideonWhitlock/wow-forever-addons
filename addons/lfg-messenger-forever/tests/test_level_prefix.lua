local playerLevel = 60

function UnitName() return "Gideon" end
function UnitLevel() return playerLevel end
function UnitClass() return "Hunter", "HUNTER" end

local Q = {}
assert(loadfile("addons/lfg-messenger-forever/addon/Core.lua"))("LFGMessengerForever", Q)

LFGMessengerForeverDB = {}
Q.InitializeDB()

assert(Q.BuildMessage() == "Lvl 60 Hunter DPS here",
    "the default max-level message should include level 60")

playerLevel = 35
assert(Q.BuildMessage() == "Lvl 35 Hunter DPS here",
    "the default levelling message should continue to include the level")

assert(Q.BuildMessage("{class} {role} ready") == "Hunter DPS ready",
    "a custom template without {level} should remain unchanged")
assert(Q.BuildMessage("Lvl {level} {class} {role} here") == "Lvl 35 Hunter DPS here",
    "a custom template should still be able to position the level explicitly")

playerLevel = 0
assert(Q.BuildMessage() == "Hunter DPS here",
    "an unavailable level should not add an invalid prefix")

print("Looking for Group level-prefix tests passed")
