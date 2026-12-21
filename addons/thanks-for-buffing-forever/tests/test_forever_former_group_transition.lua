WOW_PROJECT_ID = 42
WOW_PROJECT_MAINLINE = 1

local registered = {}
local scheduled = {}
local whispers = {}
local eventHandler
local now = 100
local grouped = true

ThanksForTheBuffForeverDB = { enabled = true }
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
C_ChatInfo = {
    InChatMessagingLockdown = function() return false end,
    SendChatMessage = function(message, chatType, languageID, target)
        table.insert(whispers, { message = message, chatType = chatType, target = target })
    end,
}
C_Timer = {
    After = function(delay, callback)
        if delay == 2 then callback() else table.insert(scheduled, { delay = delay, callback = callback }) end
    end,
}
C_UnitAuras = { GetAuraDataByIndex = function() return nil end }

function CreateFrame()
    return {
        RegisterEvent = function(_, event) registered[event] = true end,
        SetScript = function(_, _, callback) eventHandler = callback end,
    }
end
function GetTime() return now end
function GetBuildInfo() return "1.60.1.71542", "71542", "Dec 2026", 16001 end
function InCombatLockdown() return false end
function IsInGroup() return grouped end
function issecretvalue() return false end
function UnitExists(unit)
    return unit == "player" or unit == "nameplate1" or (grouped and unit == "raid1")
end
function UnitIsPlayer(unit) return UnitExists(unit) end
function UnitGUID(unit)
    if unit == "player" then return "Player-Self" end
    if unit == "nameplate1" or unit == "raid1" then return "Player-Roland" end
end
function UnitFullName(unit)
    if unit == "player" then return "Gideon", "Whitlock" end
    return "Roland", "Renoir"
end
function wipe(tableValue)
    for key in pairs(tableValue) do tableValue[key] = nil end
end

local chunk = assert(loadfile("work/ThanksForTheBuffForever/ThanksForTheBuffForever.lua"))
chunk("ThanksForTheBuffForever")

eventHandler(nil, "ADDON_LOADED", "ThanksForTheBuffForever")
eventHandler(nil, "PLAYER_LOGIN")
eventHandler(nil, "PLAYER_ENTERING_WORLD")
assert(registered.GROUP_ROSTER_UPDATE, "Forever should track party and raid membership changes")

eventHandler(nil, "GROUP_ROSTER_UPDATE")
eventHandler(nil, "UNIT_AURA", "player", {
    isFullUpdate = false,
    addedAuras = {
        {
            auraInstanceID = 7101,
            isHelpful = true,
            isFromPlayerOrPlayerPet = true,
            sourceUnit = "nameplate1",
        },
    },
})
assert(#scheduled == 0, "a current raid member must never be thanked")

grouped = false
now = 1300
eventHandler(nil, "GROUP_ROSTER_UPDATE")
eventHandler(nil, "PLAYER_ENTERING_WORLD")
eventHandler(nil, "UNIT_AURA", "player", {
    isFullUpdate = false,
    addedAuras = {
        {
            auraInstanceID = 7102,
            isHelpful = true,
            isFromPlayerOrPlayerPet = true,
            sourceUnit = "nameplate1",
        },
    },
})
assert(#scheduled == 0, "a former raid member's buff replay must stay suppressed after a boat transition")
assert(#whispers == 0, "the former raid member must not receive a delayed whisper")

now = 1901
eventHandler(nil, "UNIT_AURA", "player", {
    isFullUpdate = false,
    addedAuras = {
        {
            auraInstanceID = 7103,
            isHelpful = true,
            isFromPlayerOrPlayerPet = true,
            sourceUnit = "nameplate1",
        },
    },
})
assert(#scheduled == 1, "the former-member safeguard should expire after its bounded 30-minute window")
scheduled[1].callback()
assert(#whispers == 1 and whispers[1].target == "Roland Renoir", "a genuinely later external buff should remain eligible")

print("Forever former-group transition tests passed")
