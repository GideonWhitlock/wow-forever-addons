local Q = {}
assert(loadfile("addons/lfg-messenger-forever/addon/Core.lua"))("LFGMessengerForever", Q)
assert(loadfile("addons/lfg-messenger-forever/addon/UI.lua"))("LFGMessengerForever", Q)

local row = {
    resultID = 101,
    searchResultID = 102,
    elementData = { resultID = 201 },
    data = { resultID = 202 },
}
function row:GetElementData()
    return { data = { resultID = 301 } }
end

assert(Q.GetRowResultID(row) == 301,
    "the current ScrollBox element must win over stale recycled-row fields")

row.GetElementData = function() return nil end
assert(Q.GetRowResultID(row) == 201,
    "current elementData must win over direct stale result IDs")

row.elementData = nil
assert(Q.GetRowResultID(row) == 202,
    "row data must be used before legacy direct result-ID fields")

row.data = nil
assert(Q.GetRowResultID(row) == 101,
    "legacy rows should still fall back to their direct result ID")

print("Looking for Group recycled-row tests passed")
