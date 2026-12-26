local _, F = ...

F.VERSION = "1.0.34"
F.MIN_SIZE = 20
F.MAX_SIZE = 64
F.MIN_SPACING = 0
F.MAX_SPACING = 16
F.MIN_IDLE_OPACITY = 0.2
F.MAX_IDLE_OPACITY = 1
F.SIZE_STEPS = {24, 32, 40, 48, 56, 64}

local DEFAULTS = {
    x = 0,
    y = 180,
    size = 32,
    spacing = 4,
    layout = "horizontal",
    gridColumns = 4,
    vertical = false,
    expanded = false,
    autoClose = false,
    showBackground = true,
    enabled = true,
    buttonShape = "square",
    idleOpacity = 1,
    clampToMinimap = false,
    minimapAngle = 225,
    manualOrdering = false,
    collectQueueButton = false,
}

local blockedNames = {
    AddonCompartmentFrame = true,
    BattlefieldMinimap = true,
    ExpansionLandingPageMinimapButton = true,
    GameTimeFrame = true,
    GarrisonLandingPageMinimapButton = true,
    MiniMapInstanceDifficulty = true,
    MiniMapLFGFrame = true,
    MiniMapMailFrame = true,
    MiniMapTracking = true,
    MiniMapTrackingButton = true,
    MiniMapVoiceChatFrame = true,
    MiniMapWorldMapButton = true,
    MinimapBackdrop = true,
    MinimapCluster = true,
    MinimapNorthTag = true,
    MinimapToggleButton = true,
    MinimapZoomIn = true,
    MinimapZoomOut = true,
    MinimapZoneTextButton = true,
    QueueStatusMinimapButton = true,
    TimeManagerClockButton = true,
}

local blockedPatterns = {
    "^QuestieFrame%d+$",
    "^questieLineFrame%d+$",
    "^GatherLite%d+$",
    "^GatherMatePin",
    "^HandyNotesPin",
    "^pfMiniMapPin",
    "^ForeverUIGatherPin%d+$",
}

function F.IsMapLocationPin(button)
    if not button then return false end
    local name
    if type(button.GetName) == "function" then
        name = button:GetName()
        if type(name) ~= "string" then
            name = nil
        end
    end
    if name then
        for _, pattern in ipairs(blockedPatterns) do
            if name:match(pattern) then return true end
        end
    end

    -- Questie marks its pooled world/minimap objective frames directly.
    if button.miniMapIcon or button.isManualIcon or button.type == "line" then
        return true
    end

    -- RestedXP/HereBeDragons pins are unnamed pooled Buttons. Their renderer
    -- stores the guide pin (and its step elements) on activeObject, while the
    -- genuine LibDBIcon launcher has none of these fields.
    local activeObject = button.activeObject
    if type(button.render) == "function" and type(activeObject) == "table" and
            (type(activeObject.elements) == "table" or activeObject.step) then
        return true
    end

    -- RareNet's unnamed minimap rare pins carry the rare data plus three
    -- renderer textures. RareNetMinimapButton, its genuine launcher, does not.
    local rareData = button.data
    if type(rareData) == "table" and rareData.npc and
            type(rareData.x) == "number" and type(rareData.y) == "number" and
            button.Disc and button.Ring and button.Icon then
        return true
    end

    -- QuestForever's unnamed minimap quest pins retain their quest position
    -- and kind on `pin`; its ordinary UI buttons have no such marker payload.
    local questPin = button.pin
    if type(questPin) == "table" and
            type(questPin.x) == "number" and type(questPin.y) == "number" and
            questPin.kind and button.Texture then
        return true
    end

    -- These add-ons explicitly tag their gathered-resource minimap pins.
    -- Their genuine launchers use separate names and do not carry these flags.
    if button.minimapAlertGatheredPin or button.isForeverUIGatherPin then
        return true
    end
    return false
end

local function isIgnoredByButtonBag(name)
    if not name or type(MBB_Ignore) ~= "table" then return false end
    for key, value in pairs(MBB_Ignore) do
        if key == name or value == name then return true end
    end
    return false
end

local function isMinimapRelative(frame)
    local current = frame and frame:GetParent()
    local depth = 0
    while current and depth < 8 do
        if current == Minimap or current == MinimapCluster then return true end
        current = current.GetParent and current:GetParent() or nil
        depth = depth + 1
    end
    if not frame or not frame.GetNumPoints then return false end
    for index = 1, frame:GetNumPoints() do
        local _, relativeTo = frame:GetPoint(index)
        current, depth = relativeTo, 0
        while current and depth < 8 do
            if current == Minimap or current == MinimapCluster then return true end
            current = current.GetParent and current:GetParent() or nil
            depth = depth + 1
        end
    end
    return false
end

function F.IsQueueButton(button)
    return button ~= nil and (button == QueueStatusButton or button == QueueStatusMinimapButton)
end

function F.IsBlizzardMinimapControl(button)
    if not button then return false end
    if F.IsQueueButton(button) then return not (F.db and F.db.collectQueueButton == true) end
    if button == GameTimeFrame or button == TimeManagerClockButton or
            button == MiniMapTracking or button == MiniMapTrackingButton or
            button == MiniMapWorldMapButton or button == MinimapZoomIn or
            button == MinimapZoomOut then
        return true
    end
    if Minimap and (button == Minimap.ZoomIn or button == Minimap.ZoomOut or
            button == Minimap.Tracking or button == Minimap.WorldMapButton) then
        return true
    end
    return false
end

local function finite(value)
    return type(value) == "number" and value == value and math.abs(value) < 100000
end

function F.Clamp(value, low, high)
    value = tonumber(value) or low
    return math.max(low, math.min(high, value))
end

function F.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc66Minimap Button: Forever:|r " .. tostring(message))
end

function F.LoadSettings()
    if type(MinimapButtonForeverDB) ~= "table" then MinimapButtonForeverDB = {} end
    F.db = MinimapButtonForeverDB
    local storedLayout = F.db.layout
    for key, value in pairs(DEFAULTS) do
        if F.db[key] == nil then F.db[key] = value end
    end
    F.db.x = finite(F.db.x) and F.db.x or DEFAULTS.x
    F.db.y = finite(F.db.y) and F.db.y or DEFAULTS.y
    F.db.size = math.floor(F.Clamp(F.db.size, F.MIN_SIZE, F.MAX_SIZE) + 0.5)
    F.db.spacing = math.floor(F.Clamp(F.db.spacing, F.MIN_SPACING, F.MAX_SPACING) + 0.5)
    F.db.idleOpacity = F.Clamp(F.db.idleOpacity, F.MIN_IDLE_OPACITY, F.MAX_IDLE_OPACITY)
    -- Migrate the original vertical boolean without changing existing users'
    -- chosen orientation. Keep it synchronized for older helper code and
    -- SavedVariables readers while layout becomes the authoritative setting.
    if storedLayout == nil then
        F.db.layout = F.db.vertical == true and "vertical" or "horizontal"
    end
    if F.db.layout ~= "horizontal" and F.db.layout ~= "vertical" and
            F.db.layout ~= "grid" then
        F.db.layout = DEFAULTS.layout
    end
    F.db.vertical = F.db.layout == "vertical"
    F.db.gridColumns = math.floor(F.Clamp(F.db.gridColumns, 2, 8) + 0.5)
    if type(F.db.expanded) ~= "boolean" then F.db.expanded = DEFAULTS.expanded end
    if type(F.db.autoClose) ~= "boolean" then F.db.autoClose = DEFAULTS.autoClose end
    if type(F.db.showBackground) ~= "boolean" then F.db.showBackground = DEFAULTS.showBackground end
    if type(F.db.enabled) ~= "boolean" then F.db.enabled = DEFAULTS.enabled end
    if type(F.db.collectQueueButton) ~= "boolean" then
        F.db.collectQueueButton = DEFAULTS.collectQueueButton
    end
    if type(F.db.clampToMinimap) ~= "boolean" then
        F.db.clampToMinimap = DEFAULTS.clampToMinimap
    end
    F.db.minimapAngle = finite(F.db.minimapAngle) and
        (F.db.minimapAngle % 360) or DEFAULTS.minimapAngle
    if F.db.buttonShape ~= "square" and F.db.buttonShape ~= "circle" then
        F.db.buttonShape = DEFAULTS.buttonShape
    end
    if type(F.db.excludedButtons) ~= "table" then F.db.excludedButtons = {} end
    if type(F.db.manualOrdering) ~= "boolean" then
        F.db.manualOrdering = DEFAULTS.manualOrdering
    end
    if type(F.db.buttonOrder) ~= "table" then F.db.buttonOrder = {} end
    local cleanOrder, seenOrder = {}, {}
    for _, name in ipairs(F.db.buttonOrder) do
        if type(name) == "string" and name ~= "" and not seenOrder[name] then
            cleanOrder[#cleanOrder + 1] = name
            seenOrder[name] = true
        end
    end
    F.db.buttonOrder = cleanOrder
end

function F.GetLayoutMode()
    if F.db and (F.db.layout == "horizontal" or F.db.layout == "vertical" or
            F.db.layout == "grid") then
        return F.db.layout
    end
    return F.db and F.db.vertical and "vertical" or "horizontal"
end

function F.SetLayoutMode(layout)
    if layout ~= "horizontal" and layout ~= "vertical" and layout ~= "grid" then
        return
    end
    F.db.layout = layout
    F.db.vertical = layout == "vertical"
    F.Layout()
    F.SyncOptions()
end

function F.SetGridColumns(value)
    F.db.gridColumns = math.floor(F.Clamp(value, 2, 8) + 0.5)
    F.Layout()
    F.SyncOptions()
end

function F.GetButtonIdentifier(button)
    if not button or not button.GetName then return nil end
    local name = button:GetName()
    if type(name) ~= "string" or name == "" then return nil end
    return name
end

function F.GetButtonDisplayName(name)
    name = tostring(name or "")
    local libName = name:match("^LibDBIcon10_(.+)$")
    return libName or name
end

local function automaticOrder(left, right)
    local leftName = F.GetButtonDisplayName(left.order):lower()
    local rightName = F.GetButtonDisplayName(right.order):lower()
    if leftName == rightName then return tostring(left.order) < tostring(right.order) end
    return leftName < rightName
end

function F.EnsureManualButtonOrder()
    if not F.db then return end
    if type(F.db.buttonOrder) ~= "table" then F.db.buttonOrder = {} end
    local present = {}
    for _, name in ipairs(F.db.buttonOrder) do present[name] = true end
    local additions = {}
    for _, info in ipairs(F.collected or {}) do
        local name = F.GetButtonIdentifier(info.button)
        if name and not present[name] then
            additions[#additions + 1] = name
            present[name] = true
        end
    end
    table.sort(additions, function(left, right)
        local leftName = F.GetButtonDisplayName(left):lower()
        local rightName = F.GetButtonDisplayName(right):lower()
        if leftName == rightName then return left < right end
        return leftName < rightName
    end)
    for _, name in ipairs(additions) do
        F.db.buttonOrder[#F.db.buttonOrder + 1] = name
    end
end

function F.SortCollectedButtons()
    if not F.collected then return end
    if not F.db or not F.db.manualOrdering then
        table.sort(F.collected, automaticOrder)
        return
    end
    F.EnsureManualButtonOrder()
    local positions = {}
    for index, name in ipairs(F.db.buttonOrder) do positions[name] = index end
    table.sort(F.collected, function(left, right)
        local leftPosition = positions[F.GetButtonIdentifier(left.button)]
        local rightPosition = positions[F.GetButtonIdentifier(right.button)]
        if leftPosition and rightPosition and leftPosition ~= rightPosition then
            return leftPosition < rightPosition
        end
        if leftPosition then return true end
        if rightPosition then return false end
        return automaticOrder(left, right)
    end)
end

function F.SetManualOrdering(enabled)
    if InCombatLockdown() then
        F.Print("Icon ordering can be changed after combat.")
        return false
    end
    F.db.manualOrdering = enabled and true or false
    F.SortCollectedButtons()
    F.Layout()
    F.SyncOptions()
    if F.RefreshOrderWindow then F.RefreshOrderWindow() end
    F.Print(F.db.manualOrdering and
        "Manual icon order enabled. Use Arrange icon order in settings." or
        "Automatic alphabetical icon order enabled.")
    return true
end

function F.ResetManualButtonOrder()
    if InCombatLockdown() then
        F.Print("Icon ordering can be changed after combat.")
        return false
    end
    F.db.buttonOrder = {}
    table.sort(F.collected, automaticOrder)
    F.EnsureManualButtonOrder()
    F.SortCollectedButtons()
    F.Layout()
    if F.RefreshOrderWindow then F.RefreshOrderWindow() end
    F.Print("Saved manual icon order reset to the current alphabetical order.")
    return true
end

function F.MoveManualButton(name, direction)
    if InCombatLockdown() then
        F.Print("Icon ordering can be changed after combat.")
        return false
    end
    if not F.db.manualOrdering then
        F.Print("Enable manual icon order first.")
        return false
    end
    F.EnsureManualButtonOrder()
    F.SortCollectedButtons()
    local visible, currentIndex = {}, nil
    for _, info in ipairs(F.collected or {}) do
        local identifier = F.GetButtonIdentifier(info.button)
        if identifier then
            visible[#visible + 1] = identifier
            if identifier == name then currentIndex = #visible end
        end
    end
    local otherName = currentIndex and visible[currentIndex + direction] or nil
    if not otherName then return false end
    local first, second
    for index, identifier in ipairs(F.db.buttonOrder) do
        if identifier == name then first = index end
        if identifier == otherName then second = index end
    end
    if not first or not second then return false end
    F.db.buttonOrder[first], F.db.buttonOrder[second] =
        F.db.buttonOrder[second], F.db.buttonOrder[first]
    F.SortCollectedButtons()
    F.Layout()
    if F.RefreshOrderWindow then F.RefreshOrderWindow() end
    return true
end

function F.IsButtonExcluded(buttonOrName)
    local name = type(buttonOrName) == "string" and buttonOrName or F.GetButtonIdentifier(buttonOrName)
    return name and F.db and F.db.excludedButtons and F.db.excludedButtons[name] == true or false
end

function F.CanAccessValue(value)
    if type(canaccessvalue) == "function" then
        local ok, accessible = pcall(canaccessvalue, value)
        return ok and accessible == true
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        return ok and secret ~= true
    end
    return true
end

local function hasUnsafeFrameState(button, methodName)
    local method = button and button[methodName]
    if type(method) ~= "function" then return false end
    local ok, state = pcall(method, button)
    if not ok or not F.CanAccessValue(state) then return true end
    return state == true
end

function F.GetAccessibleButtonSize(button)
    if not button or type(button.GetWidth) ~= "function" or
            type(button.GetHeight) ~= "function" then
        return nil
    end
    local widthOK, width = pcall(button.GetWidth, button)
    local heightOK, height = pcall(button.GetHeight, button)
    if not widthOK or not heightOK or type(width) ~= "number" or
            type(height) ~= "number" then
        return nil
    end
    if not F.CanAccessValue(width) or not F.CanAccessValue(height) then return nil end
    return width, height
end

function F.IsCollectable(button, includeExcluded)
    if not button or button == F.launcher or button == F.container or button == F.options then return false end
    if hasUnsafeFrameState(button, "IsForbidden") or
            hasUnsafeFrameState(button, "IsProtected") or
            hasUnsafeFrameState(button, "HasSecretValues") or
            hasUnsafeFrameState(button, "IsAnchoringSecret") then
        return false
    end
    if F.IsBlizzardMinimapControl(button) then return false end
    if not button.GetObjectType or button:GetObjectType() ~= "Button" then return false end
    local name
    if type(button.GetName) == "function" then
        name = button:GetName()
        if type(name) ~= "string" then
            name = nil
        end
    end
    local queueButton = F.IsQueueButton(button)
    if name and ((blockedNames[name] and not queueButton) or name:match("^MinimapButtonForever")) then return false end
    if isIgnoredByButtonBag(name) then return false end
    if F.IsMapLocationPin(button) then return false end
    local width, height = F.GetAccessibleButtonSize(button)
    if not width then return false end
    if width < 8 or height < 8 or width > 80 or height > 80 then return false end
    if not queueButton and not isMinimapRelative(button) then return false end
    if not includeExcluded and F.IsButtonExcluded(name) then return false end
    return true, width, height
end

function F.SetButtonExcluded(name, excluded)
    if InCombatLockdown() then
        F.Print("Button exclusions can be changed after combat.")
        return false
    end
    name = type(name) == "string" and name or nil
    if not name or name == "" then return false end
    F.db.excludedButtons[name] = excluded and true or nil

    if excluded then
        for index = #(F.collected or {}), 1, -1 do
            local info = F.collected[index]
            if F.GetButtonIdentifier(info.button) == name then
                F.collectedByButton[info.button] = nil
                table.remove(F.collected, index)
                F.RestoreButton(info)
            end
        end
        F.Layout()
    else
        F.ScanButtons()
    end
    if F.RefreshExclusions then F.RefreshExclusions() end
    return true
end

function F.CaptureButton(button, width, height)
    if type(width) ~= "number" or type(height) ~= "number" or
            not F.CanAccessValue(width) or not F.CanAccessValue(height) then
        width, height = F.GetAccessibleButtonSize(button)
    end
    if not width then return nil end
    local name = button:GetName()
    local icon = button.icon
    local nativeQueue = F.IsQueueButton(button)
    local iconR, iconG, iconB, iconA
    if icon and icon.GetVertexColor then iconR, iconG, iconB, iconA = icon:GetVertexColor() end
    local info = {
        button = button,
        nativeQueue = nativeQueue,
        parent = button:GetParent(),
        width = width,
        height = height,
        scale = button:GetScale(),
        strata = button:GetFrameStrata(),
        level = button:GetFrameLevel(),
        points = {},
        alpha = button:GetAlpha(),
        onShow = button:GetScript("OnShow"),
        showOnMouseover = button.showOnMouseover,
        icon = icon,
        iconR = iconR,
        iconG = iconG,
        iconB = iconB,
        iconA = iconA,
        iconAlpha = icon and icon.GetAlpha and icon:GetAlpha() or nil,
        iconDesaturated = icon and icon.IsDesaturated and icon:IsDesaturated() or nil,
        isLibDBIcon = name and name:match("^LibDBIcon10_") and true or false,
        forceVisible = not nativeQueue and (button:IsShown() or
            (button.db and button.db.hide == false)) or false,
        order = name or tostring(button),
    }
    for index = 1, button:GetNumPoints() do
        local point, relativeTo, relativePoint, x, y = button:GetPoint(index)
        info.points[#info.points + 1] = {point, relativeTo, relativePoint, x, y}
    end
    return info
end

function F.RestoreButton(info)
    local button = info and info.button
    if not button then return end
    if info.slot then info.slot:Hide() end
    if info.isLibDBIcon then
        if button.SetFixedFrameLevel then button:SetFixedFrameLevel(false) end
        if button.SetFixedFrameStrata then button:SetFixedFrameStrata(false) end
    end
    button:SetParent(info.parent)
    button:ClearAllPoints()
    button:SetSize(info.width, info.height)
    button:SetScale(info.scale)
    button:SetAlpha(info.alpha or 1)
    button:SetFrameStrata(info.strata)
    button:SetFrameLevel(info.level)
    if info.isLibDBIcon then
        if button.SetFixedFrameLevel then button:SetFixedFrameLevel(true) end
        if button.SetFixedFrameStrata then button:SetFixedFrameStrata(true) end
    end
    if not info.nativeQueue then
        button.showOnMouseover = info.showOnMouseover
        button:SetScript("OnShow", info.onShow)
    end
    if info.isLibDBIcon and button.fadeOut and button.fadeOut.SetToFinalAlpha then
        button.fadeOut:SetToFinalAlpha(true)
    end
    if info.icon and info.icon.SetVertexColor and info.iconR then
        info.icon:SetVertexColor(info.iconR, info.iconG, info.iconB, info.iconA or 1)
        if info.icon.SetAlpha and info.iconAlpha then info.icon:SetAlpha(info.iconAlpha) end
        if info.icon.SetDesaturated and info.iconDesaturated ~= nil then
            info.icon:SetDesaturated(info.iconDesaturated)
        end
    end
    for _, point in ipairs(info.points) do
        button:SetPoint(point[1], point[2], point[3], point[4], point[5])
    end
end

function F.BrightenButton(info)
    local button = info and info.button
    if not button or info.nativeQueue then return end
    if button.fadeOut and button.fadeOut.Stop then button.fadeOut:Stop() end
    if info.isLibDBIcon and button.fadeOut and button.fadeOut.SetToFinalAlpha then
        button.fadeOut:SetToFinalAlpha(false)
    end
    button.showOnMouseover = false
    button:SetAlpha(1)
    if info.icon then
        if info.icon.SetAlpha then info.icon:SetAlpha(1) end
        if info.icon.SetVertexColor then info.icon:SetVertexColor(1, 1, 1, 1) end
    end
end

function F.SetSize(value)
    if InCombatLockdown() then
        F.Print("Icon sizes can be changed after combat.")
        return
    end
    F.db.size = math.floor(F.Clamp(value, F.MIN_SIZE, F.MAX_SIZE) + 0.5)
    F.Layout()
    F.SyncOptions()
end

function F.SetSpacing(value)
    if InCombatLockdown() then return end
    F.db.spacing = math.floor(F.Clamp(value, F.MIN_SPACING, F.MAX_SPACING) + 0.5)
    F.Layout()
    F.SyncOptions()
end

function F.SetButtonShape(value)
    if InCombatLockdown() then
        F.Print("Button shape can be changed after combat.")
        return
    end
    value = tostring(value or ""):lower()
    if value ~= "square" and value ~= "circle" then return end
    F.db.buttonShape = value
    F.ApplyLauncherStyle()
    F.SyncOptions()
end

function F.SetIdleOpacity(value)
    F.db.idleOpacity = F.Clamp(value, F.MIN_IDLE_OPACITY, F.MAX_IDLE_OPACITY)
    F.ApplyLauncherOpacity()
    F.SyncOptions()
end

function F.SetAutoClose(enabled)
    F.db.autoClose = enabled and true or false
    F.SyncOptions()
    F.Print(F.db.autoClose and
        "Collected icons will close after one is clicked." or
        "Collected icons will remain open after one is clicked.")
end

function F.SetMinimapClamp(enabled)
    if InCombatLockdown() then
        F.Print("Minimap-rim positioning can be changed after combat.")
        return
    end
    enabled = enabled and true or false
    if enabled == F.db.clampToMinimap then return end
    if enabled and F.SaveMinimapAngle then F.SaveMinimapAngle() end
    F.db.clampToMinimap = enabled
    F.Layout()
    F.SyncOptions()
    F.Print(enabled and "Controller clamped to the minimap rim." or
        "Controller returned to its saved free position.")
end

function F.ResetLayout()
    if InCombatLockdown() then return end
    F.db.x, F.db.y = DEFAULTS.x, DEFAULTS.y
    F.db.size, F.db.spacing = DEFAULTS.size, DEFAULTS.spacing
    F.db.layout, F.db.gridColumns = DEFAULTS.layout, DEFAULTS.gridColumns
    F.db.vertical, F.db.expanded, F.db.showBackground, F.db.enabled = false, false, true, true
    F.db.autoClose = DEFAULTS.autoClose
    F.db.buttonShape, F.db.idleOpacity = DEFAULTS.buttonShape, DEFAULTS.idleOpacity
    F.db.clampToMinimap, F.db.minimapAngle = DEFAULTS.clampToMinimap, DEFAULTS.minimapAngle
    F.db.manualOrdering, F.db.buttonOrder = DEFAULTS.manualOrdering, {}
    F.db.collectQueueButton = DEFAULTS.collectQueueButton
    -- Reset is also the recovery command. Explicitly undo any accidental
    -- visibility or alpha change so the gold controller cannot remain lost
    -- after its collected buttons have been hidden.
    if F.EnsureControllerVisible then F.EnsureControllerVisible() end
    F.ApplyPosition()
    F.ScanButtons()
    F.Layout()
    F.SyncOptions()
    F.Print("Layout reset.")
end

function F.Command(message)
    local command, value = tostring(message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "" or command == "settings" then
        F.ToggleOptions()
    elseif command == "horizontal" then
        F.SetLayoutMode("horizontal")
    elseif command == "vertical" then
        F.SetLayoutMode("vertical")
    elseif command == "grid" then
        F.SetLayoutMode("grid")
    elseif command == "columns" and tonumber(value) then
        F.SetGridColumns(value)
    elseif command == "size" and tonumber(value) then
        F.SetSize(value)
    elseif command == "spacing" and tonumber(value) then
        F.SetSpacing(value)
    elseif command == "shape" then
        F.SetButtonShape(value)
    elseif command == "opacity" and tonumber(value) then
        F.SetIdleOpacity(tonumber(value) / 100)
    elseif command == "autoclose" then
        if value == "on" then
            F.SetAutoClose(true)
        elseif value == "off" then
            F.SetAutoClose(false)
        else
            F.SetAutoClose(not F.db.autoClose)
        end
    elseif command == "rim" or command == "clamp" then
        if value == "on" then
            F.SetMinimapClamp(true)
        elseif value == "off" then
            F.SetMinimapClamp(false)
        else
            F.SetMinimapClamp(not F.db.clampToMinimap)
        end
    elseif command == "scan" then
        F.ScanButtons(true)
    elseif command == "exclusions" or command == "exclude" then
        F.ToggleExclusions()
    elseif command == "ordering" or command == "order" then
        if value == "on" then
            F.SetManualOrdering(true)
        elseif value == "off" then
            F.SetManualOrdering(false)
        elseif value == "reset" then
            F.ResetManualButtonOrder()
        else
            F.ToggleOrderWindow()
        end
    elseif command == "reset" then
        F.ResetLayout()
    elseif command == "status" then
        local count = F.collected and #F.collected or 0
        F.Print("Version " .. F.VERSION .. "; " .. count .. " button(s); " ..
            F.GetLayoutMode() .. "; size " .. F.db.size ..
            "; " .. F.db.buttonShape .. "; idle opacity " ..
            math.floor(F.db.idleOpacity * 100 + 0.5) .. "%; " ..
            (F.db.autoClose and "auto-close on; " or "auto-close off; ") ..
            (F.db.manualOrdering and "manual order; " or "automatic order; ") ..
            (F.db.clampToMinimap and "minimap rim" or "free position") .. ".")
    else
        F.Print("Commands: /mbf, /mbf exclusions, /mbf order on|off|reset, /mbf ordering, /mbf horizontal, /mbf vertical, /mbf grid, /mbf columns 4, /mbf size 40, /mbf spacing 4, /mbf shape circle, /mbf opacity 70, /mbf autoclose on|off, /mbf rim on|off, /mbf scan, /mbf reset, /mbf status")
    end
end
