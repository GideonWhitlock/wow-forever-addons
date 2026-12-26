local F = {}
local path = "addons/minimap-button-forever/addon/"
assert(loadfile(path .. "Core.lua"))("MinimapButtonForever", F)
assert(loadfile(path .. "UI.lua"))("MinimapButtonForever", F)
function InCombatLockdown() return false end
function hooksecurefunc() end
UIParent = {}
Minimap = {}
function Minimap:GetParent() return UIParent end
F.container = {}
F.buttonHolder = {}
F.background = {SetShown = function() end}
F.buttonHolder.SetShown = function() end
F.collected, F.collectedByButton = {}, {}
F.Layout, F.SortCollectedButtons = function() end, function() end
MinimapButtonForeverDB = {}
F.LoadSettings()

local originalOnShow = function() end
local originalOnClick = function() end
local queue = {parent = UIParent, shown = true, scripts = {OnShow = originalOnShow, OnClick = originalOnClick}}
function queue:GetName() return "QueueStatusButton" end
function queue:GetObjectType() return "Button" end
function queue:GetWidth() return 45 end
function queue:GetHeight() return 45 end
function queue:GetParent() return self.parent end
function queue:SetParent(parent) self.parent = parent end
function queue:GetScale() return 1 end
function queue:GetFrameStrata() return "MEDIUM" end
function queue:GetFrameLevel() return 3 end
function queue:GetAlpha() return 1 end
function queue:IsShown() return self.shown end
function queue:Show() self.shown = true end
function queue:GetScript(name) return self.scripts[name] end
function queue:SetScript(name, script) self.scripts[name] = script end
function queue:GetNumPoints() return 1 end
function queue:GetPoint() return "CENTER", Minimap, "CENTER", 5, 8 end
function queue:SetPoint(...) self.restoredAnchor = {...} end
for _, method in ipairs({"ClearAllPoints", "SetSize", "SetScale", "SetAlpha", "SetFrameStrata", "SetFrameLevel"}) do
    queue[method] = function() end
end
QueueStatusButton = queue
function UIParent:GetChildren() return queue end

assert(F.db.collectQueueButton == false and not F.IsCollectable(queue), "existing configs must default to off")
F.ScanButtons()
assert(queue.parent == UIParent, "opting out must leave the native parent alone")
F.db.collectQueueButton = true
queue.IsProtected = function() return true end
assert(not F.IsCollectable(queue), "protected queue buttons must stay native")
queue.IsProtected = nil
queue.shown = false
F.ScanButtons()
assert(queue.parent == UIParent, "leave the queue's initial placement alone while inactive")
queue.shown = true
F.ScanButtons()
assert(queue.parent == F.buttonHolder and #F.collected == 1, "opted-in queue button must collect")
assert(queue.scripts.OnShow == originalOnShow and queue.scripts.OnClick == originalOnClick, "keep native scripts")
queue.shown = false
F.db.expanded = true
F.ApplyExpandedVisibility()
assert(not queue.shown, "opening the collector must not resurrect a hidden queue")
F.db.collectQueueButton = false
F.ScanButtons()
assert(queue.parent == UIParent and #F.collected == 0, "disabling must restore the queue button")
assert(queue.restoredAnchor[2] == Minimap and queue.restoredAnchor[4] == 5, "restore original anchor")
assert(queue.scripts.OnShow == originalOnShow and queue.scripts.OnClick == originalOnClick, "untouched after restore")
print("Native queue option checks passed")
