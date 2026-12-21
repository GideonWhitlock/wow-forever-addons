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
assert(Q.BuildMessage("{class} |4role:roles; here") == "Hunter roles here",
    "unsafe Blizzard plural-format codes should never reach an outgoing whisper")

playerLevel = 0
assert(Q.BuildMessage() == "Hunter DPS here for Stratholme (Main Gate)",
    "an unavailable level should not add an invalid prefix")

playerLevel = 60
LFGBrowseFrame.ActivityDropdown.GetText = function()
    return "2 |4activity:activities; selected"
end
LFGBrowseFrame.selectionBehavior = {
    HasSelection = function() return true end,
    GetSelectedElementData = function()
        return { { data = { resultID = 42 } } }
    end,
}
C_LFGList = {
    GetSearchResultInfo = function()
        return { leaderName = "Bober Express", activityID = 77 }
    end,
    GetActivityInfoTable = function()
        return { fullName = "Upper Blackrock Spire" }
    end,
}
local sent
C_ChatInfo = {
    SendChatMessage = function(message, chatType, language, target)
        sent = { message = message, chatType = chatType, target = target }
        return true
    end,
}
GetTime = function() return 100 end

assert(Q.SendSelected(), "a multi-activity selection should still send successfully")
assert(sent and sent.message == "Lvl 60 Hunter DPS here for Upper Blackrock Spire",
    "the listing's specific activity should replace Blizzard's multi-selection summary")
assert(not sent.message:find("|", 1, true),
    "outgoing messages must not contain unsafe escape prefixes")

print("Looking for Group level-prefix tests passed")
