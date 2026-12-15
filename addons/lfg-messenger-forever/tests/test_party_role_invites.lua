local Q = {}
assert(loadfile("addons/lfg-messenger-forever/addon/Core.lua"))("LFGMessengerForever", Q)

LFGMessengerForeverDB = {}
Q.InitializeDB()
Q.Print = function(message) Q.lastPrint = message end

local assignments = {
    player = "DAMAGER",
    party1 = "DAMAGER",
    party2 = "DAMAGER",
    party3 = "HEALER",
}
GetNumSubgroupMembers = function() return 3 end
IsInRaid = function() return false end
UnitGroupRolesAssigned = function(unit) return assignments[unit] or "NONE" end
IsInGroup = function() return true end
UnitIsGroupLeader = function() return true end

local tankDPS = {
    name = "Ludi Druid",
    role = "Tank/DPS",
    roleFlags = { TANK = true, DAMAGER = true },
    info = {},
}
assert(Q.GetInviteRole(tankDPS) == "Tank",
    "a Tank/DPS candidate should be narrowed to the party's open tank slot")

local healerDPS = {
    name = "Helpful Priest",
    role = "Healer/DPS",
    roleFlags = { HEALER = true, DAMAGER = true },
    info = {},
}
local role, reason = Q.GetInviteRole(healerDPS)
assert(role == nil and reason,
    "a candidate without an advertised open role should be rejected")

local invited, whisperedRole = 0
Q.GetResultPlayer = function() return tankDPS end
Q.GetResultActivity = function() return "Stratholme (Service Gate)" end
Q.SendInviteWhisper = function(_, _, inviteRole)
    whisperedRole = inviteRole
    return true
end
local function invite()
    invited = invited + 1
    return true
end
assert(Q.InviteResult(1, invite), "the compatible Tank/DPS candidate should be invited")
assert(invited == 1 and whisperedRole == "Tank",
    "the invite and whisper should use only the open Tank role")

Q.GetResultPlayer = function() return healerDPS end
assert(not Q.InviteResult(1, invite), "an incompatible candidate should not be invited")
assert(invited == 1, "the native invite must not run for an incompatible role")

assignments.party2 = "NONE"
assert(Q.GetInviteRole(tankDPS) == "Tank/DPS",
    "unknown party roles should preserve the candidate's advertised wording")

print("Looking for Group party-role invite tests passed")
