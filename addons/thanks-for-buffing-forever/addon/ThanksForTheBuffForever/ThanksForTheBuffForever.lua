local ADDON_NAME = ...

local MIN_DELAY_SECONDS = 3
local MAX_DELAY_SECONDS = 10
local CASTER_COOLDOWN_SECONDS = 10 * 60
local CAST_MATCH_WINDOW_SECONDS = 2.5
local CAST_CORRELATION_DELAY_SECONDS = 0.5
local WORLD_ENTRY_BASELINE_DELAY_SECONDS = 2
local POST_COMBAT_AURA_RETRY_SECONDS = 0.25
local POST_COMBAT_AURA_RETRY_LIMIT = 20
local RECENT_SPEAKER_SECONDS = 120
local RECENT_GROUP_MEMBER_SECONDS = 30 * 60
local DEFERRED_DELIVERY_TIMEOUT_SECONDS = 15 * 60
local CHAT_LOCKDOWN_RETRY_SECONDS = 1
local AURA_FALLBACK_LIFETIME_SECONDS = 30 * 60
local MAX_AUDIT_ENTRIES = 25

local DEFAULT_THANK_YOU_MESSAGES = {
    "thanks!",
    "ty!",
    "cheers!",
    "thank you!",
    "thx!",
    "tyvm!",
    "thanks :)",
    "ty :)",
    "nice one!",
    "ta!",
    "legend!",
    "appreciate it!",
    "thanks mate!",
    "cheers mate!",
    "much appreciated!",
}

local MAX_THANK_YOU_MESSAGE_LENGTH = 120

-- Confirmed player-owned or system-owned auras that can appear without a
-- usable source. They must never enter external-caster correlation.
local IGNORED_AURA_SPELL_IDS = {
    [1784] = true,    -- Stealth
    [2383] = true,    -- Find Herbs
    [2479] = true,    -- Honorless Target (zone/hearth system state)
    [8072] = true,    -- Stoneskin Totem
    [1229741] = true, -- observed internal/secondary player aura
}

local frame = CreateFrame("Frame")
local pendingByCaster = {}
local lastThankedByCaster = {}
local lastMessageIndexByCaster = {}
local recentCastsBySpellID = {}
local recentTargetedCasts = {}
local sentCastTargetsByGUID = {}
local pendingAnonymousAuraBySpellID = {}
local recentSpeakerNamesByGUID = {}
local recentGroupMembersByGUID = {}
local recentGroupMembersByName = {}
local seenAuraApplications = {}
local knownHelpfulAuras = {}
local auraSnapshotInitialized = false
local auraDetectionArmed = false
local worldEntryBaselineToken
local postCombatAuraRefreshToken
local playerGUID
local debugEnabled = false
local TrySendThanks
local optionsPanel
local optionsCategoryID
local minimapButton
local DEFAULT_MINIMAP_ANGLE = 215

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff7dd3fcThanks for Buffing: Forever|r " .. message)
end

local function IsSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function IsEnabled()
    return ThanksForTheBuffForeverDB and ThanksForTheBuffForeverDB.enabled ~= false
end

local function Trim(value)
    return (value or ""):match("^%s*(.-)%s*$")
end

local function CopyDefaultMessages()
    local messages = {}
    for index, message in ipairs(DEFAULT_THANK_YOU_MESSAGES) do
        messages[index] = message
    end
    return messages
end

local function CopyMessages(messages)
    local copy = {}
    for index, message in ipairs(messages or {}) do
        copy[index] = message
    end
    return copy
end

local function CurrentCharacterKey()
    local name, realm
    if type(UnitFullName) == "function" then
        name, realm = UnitFullName("player")
    elseif type(UnitName) == "function" then
        name = UnitName("player")
    end
    if type(name) ~= "string" or name == "" or IsSecret(name) then
        name = "UnknownCharacter"
    end
    if type(realm) ~= "string" or realm == "" or IsSecret(realm) then
        realm = type(GetRealmName) == "function" and GetRealmName() or "UnknownRealm"
    end
    if type(realm) ~= "string" or realm == "" or IsSecret(realm) then
        realm = "UnknownRealm"
    end
    return name .. "-" .. realm
end

local function SetThankYouMessages(messages)
    ThanksForTheBuffForeverDB.characterMessages = ThanksForTheBuffForeverDB.characterMessages or {}
    ThanksForTheBuffForeverDB.characterMessages[CurrentCharacterKey()] = messages
end

local function GetThankYouMessages()
    if not ThanksForTheBuffForeverDB then
        return DEFAULT_THANK_YOU_MESSAGES
    end

    ThanksForTheBuffForeverDB.characterMessages = ThanksForTheBuffForeverDB.characterMessages or {}
    local messages = ThanksForTheBuffForeverDB.characterMessages[CurrentCharacterKey()]
    if type(messages) ~= "table" or #messages == 0 then
        messages = CopyDefaultMessages()
        SetThankYouMessages(messages)
    end

    return messages
end

local function ListThankYouMessages()
    local messages = GetThankYouMessages()
    Print("thank-you phrases (" .. #messages .. "):")
    for index, message in ipairs(messages) do
        Print(index .. ". " .. message)
    end
end

local function AddThankYouMessage(message)
    message = Trim(message)
    if message == "" then
        Print("Give me a phrase after /tftbf phrases add.")
        return
    end
    if #message > MAX_THANK_YOU_MESSAGE_LENGTH then
        Print("That phrase is too long. Keep it to " .. MAX_THANK_YOU_MESSAGE_LENGTH .. " characters or fewer.")
        return
    end

    local messages = GetThankYouMessages()
    local lowered = string.lower(message)
    for _, existing in ipairs(messages) do
        if string.lower(existing) == lowered then
            Print("That phrase is already in the list.")
            return
        end
    end

    table.insert(messages, message)
    Print("added phrase " .. #messages .. ": " .. message)
end

local function RemoveThankYouMessage(value)
    local index = tonumber(Trim(value))
    local messages = GetThankYouMessages()
    if not index or index % 1 ~= 0 or index < 1 or index > #messages then
        Print("Choose a phrase number from 1 to " .. #messages .. ".")
        return
    end
    if #messages == 1 then
        Print("Keep at least one phrase. Use /tftbf phrases reset to restore the defaults.")
        return
    end

    local removed = table.remove(messages, index)
    wipe(lastMessageIndexByCaster)
    Print("removed phrase " .. index .. ": " .. removed)
end

local function ResetThankYouMessages()
    SetThankYouMessages(CopyDefaultMessages())
    wipe(lastMessageIndexByCaster)
    Print("restored the 15 default thank-you phrases.")
end

local function SaveThankYouMessagesFromText(text)
    text = string.gsub(text or "", "\r\n", "\n")
    text = string.gsub(text, "\r", "\n")

    local messages = {}
    local seen = {}
    for line in string.gmatch(text .. "\n", "(.-)\n") do
        local message = Trim(line)
        if message ~= "" then
            if #message > MAX_THANK_YOU_MESSAGE_LENGTH then
                return false, "Each phrase must be " .. MAX_THANK_YOU_MESSAGE_LENGTH .. " characters or fewer."
            end

            local lowered = string.lower(message)
            if seen[lowered] then
                return false, "Remove the duplicate phrase: " .. message
            end

            seen[lowered] = true
            table.insert(messages, message)
        end
    end

    if #messages == 0 then
        return false, "Keep at least one thank-you phrase."
    end

    SetThankYouMessages(messages)
    wipe(lastMessageIndexByCaster)
    return true, "Saved " .. #messages .. " thank-you phrase" .. (#messages == 1 and "." or "s.")
end

local function MessagesToText()
    return table.concat(GetThankYouMessages(), "\n")
end

local function OtherCharacterKeys()
    local keys = {}
    local currentKey = CurrentCharacterKey()
    local characterMessages = ThanksForTheBuffForeverDB and
        ThanksForTheBuffForeverDB.characterMessages or {}
    for key, messages in pairs(characterMessages) do
        if key ~= currentKey and type(key) == "string" and type(messages) == "table" and
                #messages > 0 then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys, function(left, right)
        return string.lower(left) < string.lower(right)
    end)
    return keys
end

local function RegisterOptionsPanel()
    if optionsPanel then
        return
    end
    if not ((Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory)
        or InterfaceOptions_AddCategory)
    then
        return
    end

    local panel = CreateFrame("Frame", "ThanksForTheBuffForeverOptionsPanel")
    panel.name = "Thanks for Buffing: Forever"
    optionsPanel = panel

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Thanks for Buffing: Forever")

    local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    description:SetPoint("RIGHT", panel, "RIGHT", -24, 0)
    description:SetJustifyH("LEFT")
    description:SetText("Choose the thank-you phrases for this character. Put one phrase on each line, then press Save phrases.")

    local enabled = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    enabled:SetPoint("TOPLEFT", description, "BOTTOMLEFT", -4, -12)
    enabled.Text:SetText("Enable automatic thank-you whispers")
    enabled:SetScript("OnClick", function(self)
        ThanksForTheBuffForeverDB.enabled = self:GetChecked() and true or false
        if not ThanksForTheBuffForeverDB.enabled then
            wipe(pendingByCaster)
            wipe(pendingAnonymousAuraBySpellID)
        end
    end)

    local editorLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    editorLabel:SetPoint("TOPLEFT", enabled, "BOTTOMLEFT", 4, -14)
    editorLabel:SetText("Thank-you phrases")

    local editorBackground = panel:CreateTexture(nil, "BACKGROUND")
    editorBackground:SetColorTexture(0.04, 0.04, 0.04, 0.85)
    editorBackground:SetPoint("TOPLEFT", editorLabel, "BOTTOMLEFT", 0, -6)
    editorBackground:SetSize(570, 270)

    -- Use Blizzard's complete multiline input control. On Forever, a plain
    -- EditBox inside UIPanelScrollFrameTemplate accepts keys but can lose the
    -- visible caret and mouse-to-text positioning. InputScrollFrameTemplate
    -- wires those behaviours up in the same way as Blizzard's own editors.
    local scrollFrame = CreateFrame("ScrollFrame", nil, panel, "InputScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", editorBackground, "TOPLEFT", 8, -8)
    scrollFrame:SetPoint("BOTTOMRIGHT", editorBackground, "BOTTOMRIGHT", -28, 8)
    scrollFrame.hideCharCount = true
    if type(InputScrollFrame_OnLoad) == "function" then
        InputScrollFrame_OnLoad(scrollFrame)
    end

    local editor = scrollFrame.EditBox
    if not editor then
        -- Compatibility fallback for clients that do not expose the template
        -- child by name.
        editor = CreateFrame("EditBox", nil, scrollFrame)
        scrollFrame:SetScrollChild(editor)
    end
    editor:SetMultiLine(true)
    editor:SetAutoFocus(false)
    editor:EnableMouse(true)
    editor:EnableKeyboard(true)
    editor:SetFontObject("ChatFontNormal")
    editor:SetTextColor(1, 1, 1, 1)
    editor:SetWidth(525)
    editor:SetTextInsets(4, 4, 4, 4)

    -- Forever sometimes positions the EditBox cursor correctly but does not
    -- draw Blizzard's native insertion marker. Draw a small caret from the
    -- real OnCursorChanged coordinates so the player can always see exactly
    -- where the next character will be inserted.
    local visibleCaret = CreateFrame("Frame", nil, editor)
    visibleCaret:SetSize(1, 11)
    local visibleCaretTexture = visibleCaret:CreateTexture(nil, "OVERLAY")
    visibleCaretTexture:SetAllPoints()
    visibleCaretTexture:SetColorTexture(0.25, 1, 1, 1)
    visibleCaretTexture:Hide()
    visibleCaret.active = false
    visibleCaret.lineHeight = 14
    visibleCaret:SetScript("OnUpdate", function(self)
        if not self.active then
            visibleCaretTexture:Hide()
            return
        end
        -- Use absolute time so repeated OnCursorChanged events cannot keep
        -- restarting the blink before it becomes visible to the player.
        local now = type(GetTime) == "function" and GetTime() or 0
        if math.floor(now * 2) % 2 == 0 then
            visibleCaretTexture:Show()
        else
            visibleCaretTexture:Hide()
        end
    end)

    local PlaceCaretFromCursor
    editor:HookScript("OnCursorChanged", function(self, _, _, _, cursorHeight)
        visibleCaret.lineHeight = math.min(18, math.max(12, tonumber(cursorHeight) or 14))
        visibleCaret.active = not self.HasFocus or self:HasFocus()
        if PlaceCaretFromCursor then PlaceCaretFromCursor(self) end
    end)
    editor:HookScript("OnEditFocusGained", function(self)
        visibleCaret.active = true
        visibleCaretTexture:Show()
        if PlaceCaretFromCursor then PlaceCaretFromCursor(self) end
    end)
    editor:HookScript("OnEditFocusLost", function()
        visibleCaret.active = false
        visibleCaretTexture:Hide()
    end)

    -- Forever's native multiline control does not translate a mouse click to
    -- a text position. Calculate the nearest character boundary ourselves,
    -- using the actual rendered width of each prefix for proportional fonts.
    local textMeasure = editor:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
    local function TextWidth(text)
        textMeasure:SetText(text or "")
        local width = textMeasure:GetStringWidth()
        return tonumber(width) or #(text or "") * 7
    end
    local function CharacterBoundaries(text)
        local boundaries = { 0 }
        local index = 1
        while index <= #text do
            local byte = string.byte(text, index) or 0
            local length = byte >= 240 and 4 or byte >= 224 and 3 or byte >= 192 and 2 or 1
            index = math.min(#text + 1, index + length)
            boundaries[#boundaries + 1] = index - 1
        end
        return boundaries
    end
    PlaceCaretFromCursor = function(self)
        local text = self:GetText() or ""
        local cursorPosition = math.max(0, math.min(#text, self:GetCursorPosition() or 0))
        local lineNumber = 1
        local lineStart = 1
        local searchAt = 1
        while true do
            local newlineAt = string.find(text, "\n", searchAt, true)
            if not newlineAt or newlineAt > cursorPosition then break end
            lineNumber = lineNumber + 1
            lineStart = newlineAt + 1
            searchAt = newlineAt + 1
        end
        local prefix = string.sub(text, lineStart, cursorPosition)
        local x = 4 + TextWidth(prefix)
        local y = -4 - ((lineNumber - 1) * (visibleCaret.lineHeight or 14))
        visibleCaret:ClearAllPoints()
        visibleCaret:SetPoint("TOPLEFT", self, "TOPLEFT", x, y)
        visibleCaret:SetSize(1, 11)
    end
    local function CursorPositionForClick(self)
        local cursorX, cursorY = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        if not cursorX or not cursorY or not scale or scale == 0 then
            return self:GetCursorPosition()
        end
        local localX = cursorX / scale - (self:GetLeft() or 0) - 4
        local localY = (self:GetTop() or 0) - cursorY / scale - 4
        if type(scrollFrame.GetVerticalScroll) == "function" then
            localY = localY + (scrollFrame:GetVerticalScroll() or 0)
        end

        local lineHeight = visibleCaret.lineHeight or 14
        local wantedLine = math.max(1, math.floor(math.max(0, localY) / lineHeight) + 1)
        local text = self:GetText() or ""
        local lines = {}
        local startAt = 1
        while true do
            local newlineAt = string.find(text, "\n", startAt, true)
            local finishAt = newlineAt and newlineAt - 1 or #text
            lines[#lines + 1] = { text = string.sub(text, startAt, finishAt), base = startAt - 1 }
            if not newlineAt then break end
            startAt = newlineAt + 1
        end
        local line = lines[math.min(wantedLine, #lines)]
        local targetX = math.max(0, localX)
        local boundaries = CharacterBoundaries(line.text)
        local bestBoundary = 0
        local bestDistance
        for _, boundary in ipairs(boundaries) do
            local distance = math.abs(TextWidth(string.sub(line.text, 1, boundary)) - targetX)
            if not bestDistance or distance < bestDistance then
                bestDistance = distance
                bestBoundary = boundary
            end
        end
        return line.base + bestBoundary
    end
    editor:HookScript("OnMouseDown", function(self, button)
        if button and button ~= "LeftButton" then return end
        self:SetFocus()
        self:SetCursorPosition(CursorPositionForClick(self))
        PlaceCaretFromCursor(self)
    end)
    editor:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    editor:SetScript("OnTextChanged", function(self)
        -- Forever's EditBox does not expose GetStringHeight. Keep the editor
        -- usable there while retaining precise sizing on clients that do.
        local stringHeight
        if type(self.GetStringHeight) == "function" then
            stringHeight = self:GetStringHeight()
        end
        if type(stringHeight) ~= "number" then
            local text = self:GetText() or ""
            local _, lineBreaks = text:gsub("\n", "\n")
            local _, fontSize = self:GetFont()
            stringHeight = (lineBreaks + 1) * (tonumber(fontSize) or 14)
        end
        self:SetHeight(math.max(252, stringHeight + 16))
    end)
    if scrollFrame:GetScrollChild() ~= editor then
        scrollFrame:SetScrollChild(editor)
    end

    local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", editorBackground, "BOTTOMLEFT", 0, -10)
    status:SetPoint("RIGHT", panel, "RIGHT", -24, 0)
    status:SetJustifyH("LEFT")

    local saveButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    saveButton:SetSize(140, 24)
    saveButton:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -10)
    saveButton:SetText("Save phrases")
    saveButton:SetScript("OnClick", function()
        local ok, message = SaveThankYouMessagesFromText(editor:GetText())
        if ok then
            status:SetTextColor(0.3, 1, 0.3)
            editor:SetText(MessagesToText())
        else
            status:SetTextColor(1, 0.3, 0.3)
        end
        status:SetText(message)
    end)

    local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetButton:SetSize(140, 24)
    resetButton:SetPoint("LEFT", saveButton, "RIGHT", 10, 0)
    resetButton:SetText("Restore defaults")
    resetButton:SetScript("OnClick", function()
        ResetThankYouMessages()
        editor:SetText(MessagesToText())
        status:SetTextColor(0.3, 1, 0.3)
        status:SetText("Restored the 15 default phrases.")
    end)

    local copyLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    copyLabel:SetPoint("TOPLEFT", saveButton, "BOTTOMLEFT", 0, -20)
    copyLabel:SetText("Copy phrases from another character")

    local copyDropdown = CreateFrame("Frame", "ThanksForTheBuffForeverCopyDropdown", panel,
        "UIDropDownMenuTemplate")
    copyDropdown:SetPoint("TOPLEFT", copyLabel, "BOTTOMLEFT", -16, -4)
    UIDropDownMenu_SetWidth(copyDropdown, 250)
    local selectedCopyCharacter
    local copyCharacters = {}

    UIDropDownMenu_Initialize(copyDropdown, function()
        for _, key in ipairs(copyCharacters) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = key
            info.checked = key == selectedCopyCharacter
            info.func = function()
                selectedCopyCharacter = key
                UIDropDownMenu_SetText(copyDropdown, key)
            end
            UIDropDownMenu_AddButton(info)
        end
    end)

    local copyButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    copyButton:SetSize(150, 24)
    copyButton:SetPoint("LEFT", copyDropdown, "RIGHT", -8, 2)
    copyButton:SetText("Copy into editor")
    copyButton:SetScript("OnClick", function()
        local source = selectedCopyCharacter and ThanksForTheBuffForeverDB.characterMessages[
            selectedCopyCharacter]
        if type(source) ~= "table" or #source == 0 then
            status:SetTextColor(1, 0.3, 0.3)
            status:SetText("Choose another character with saved phrases first.")
            return
        end
        editor:SetText(table.concat(CopyMessages(source), "\n"))
        editor:SetCursorPosition(0)
        status:SetTextColor(0.3, 1, 0.3)
        status:SetText("Loaded phrases from " .. selectedCopyCharacter ..
            ". Press Save phrases to keep them on this character.")
    end)

    local function RefreshCopyCharacters()
        copyCharacters = OtherCharacterKeys()
        local selectedStillExists = false
        for _, key in ipairs(copyCharacters) do
            if key == selectedCopyCharacter then selectedStillExists = true; break end
        end
        if not selectedStillExists then selectedCopyCharacter = copyCharacters[1] end
        if selectedCopyCharacter then
            UIDropDownMenu_SetText(copyDropdown, selectedCopyCharacter)
            copyButton:Enable()
        else
            UIDropDownMenu_SetText(copyDropdown, "No other saved characters")
            copyButton:Disable()
        end
    end

    panel:SetScript("OnShow", function()
        enabled:SetChecked(IsEnabled())
        editor:SetText(MessagesToText())
        editor:SetCursorPosition(0)
        status:SetTextColor(0.8, 0.8, 0.8)
        status:SetText("Blank lines are ignored. Duplicate phrases are not saved.")
        RefreshCopyCharacters()
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        optionsCategoryID = category:GetID()
    else
        InterfaceOptions_AddCategory(panel)
        optionsCategoryID = panel.name
    end
end

local function OpenOptionsPanel()
    RegisterOptionsPanel()
    if Settings and Settings.OpenToCategory and optionsCategoryID then
        Settings.OpenToCategory(optionsCategoryID)
    elseif InterfaceOptionsFrame_OpenToCategory and optionsPanel then
        InterfaceOptionsFrame_OpenToCategory(optionsPanel)
        InterfaceOptionsFrame_OpenToCategory(optionsPanel)
    else
        Print("Open Options > AddOns > Thanks for Buffing: Forever to edit phrases.")
    end
end

local function UpdateMinimapButton()
    if not minimapButton or not Minimap or not ThanksForTheBuffForeverDB then
        return
    end

    local angle = math.rad(ThanksForTheBuffForeverDB.minimapAngle or DEFAULT_MINIMAP_ANGLE)
    local scale = Minimap:GetEffectiveScale() / minimapButton:GetEffectiveScale()
    local width, height = Minimap:GetWidth() or 140, Minimap:GetHeight() or 140
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(angle) * (width * scale / 2 + 4),
        math.sin(angle) * (height * scale / 2 + 4))
    minimapButton:SetShown(ThanksForTheBuffForeverDB.minimapHidden ~= true)
end

local function BuildMinimapButton()
    if minimapButton or not Minimap then
        return
    end

    local button = CreateFrame("Button", "ThanksForTheBuffForeverMinimapButton", Minimap:GetParent() or UIParent)
    minimapButton = button
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    icon:SetTexture("Interface\\Icons\\Spell_Holy_WordFortitude")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local function StopDrag()
        button:SetScript("OnUpdate", nil)
        button.ignoreClickUntil = GetTime() + 0.2
    end

    button:SetScript("OnClick", function(_, mouseButton)
        if GetTime() < (button.ignoreClickUntil or 0) then
            return
        end
        if mouseButton == "RightButton" then
            ThanksForTheBuffForeverDB.enabled = not IsEnabled()
            if not ThanksForTheBuffForeverDB.enabled then
                wipe(pendingByCaster)
                wipe(pendingAnonymousAuraBySpellID)
            end
            Print(IsEnabled() and "is now enabled." or "is now disabled.")
        else
            OpenOptionsPanel()
        end
    end)
    button:SetScript("OnDragStart", function()
        -- Keep a normal left-click reserved for opening the phrase editor.
        -- Without an explicit modifier, a small pointer movement can begin a
        -- drag, set ignoreClickUntil on release and swallow the click.
        if not IsAltKeyDown() then
            return
        end
        GameTooltip:Hide()
        button:SetScript("OnUpdate", function()
            local cursorX, cursorY = GetCursorPosition()
            local centerX, centerY = Minimap:GetCenter()
            if not centerX or not centerY then
                return
            end
            local scale = Minimap:GetEffectiveScale()
            ThanksForTheBuffForeverDB.minimapAngle = math.deg(math.atan2(
                cursorY / scale - centerY,
                cursorX / scale - centerX)) % 360
            UpdateMinimapButton()
        end)
    end)
    button:SetScript("OnDragStop", StopDrag)
    button:SetScript("OnHide", StopDrag)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Thanks for Buffing: Forever", 0.49, 0.83, 0.99)
        GameTooltip:AddLine("Left-click: open phrase settings", 1, 1, 1)
        GameTooltip:AddLine("Right-click: enable or disable", 1, 1, 1)
        GameTooltip:AddLine("Alt-drag: move around the minimap", 0.75, 0.75, 0.75)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UpdateMinimapButton()
end

local function Debug(message)
    if debugEnabled then
        Print("Debug: " .. message)
    end
end

local function IsGrouped()
    return IsInGroup and IsInGroup()
end

local function IsChatMessagingLockedDown()
    if not C_ChatInfo or not C_ChatInfo.InChatMessagingLockdown then
        return false
    end

    local locked = C_ChatInfo.InChatMessagingLockdown()
    return IsSecret(locked) or locked == true
end

local function IsForeverClient()
    if WOW_PROJECT_FOREVER and WOW_PROJECT_ID == WOW_PROJECT_FOREVER then
        return true
    end

    -- WoW Forever currently reports interface 1.60.x but does not expose the
    -- WOW_PROJECT_FOREVER constant on every beta build.
    local interfaceVersion = GetBuildInfo and select(4, GetBuildInfo())
    return interfaceVersion and interfaceVersion >= 16000 and interfaceVersion < 17000
end

local function IsModernRestrictedClient()
    return WOW_PROJECT_ID == WOW_PROJECT_MAINLINE or IsForeverClient()
end

local function GetWhisperTargetName(name, secondName)
    if not name or IsSecret(name) or IsSecret(secondName) or type(name) ~= "string" or name == "" then
        return nil
    end

    -- On Forever, UnitFullName and GetPlayerInfoByGUID return the character's
    -- first name followed by surname. Every valid whisper target needs both.
    if IsForeverClient() then
        if type(secondName) == "string" and secondName ~= "" and not string.find(name, "%s") then
            return name .. " " .. secondName
        end
        return name
    end

    -- Other modern branches use the second return value as the realm.
    local _, playerRealm = UnitFullName("player")
    if IsSecret(playerRealm) then
        return nil
    end

    if not secondName or secondName == "" or not playerRealm or playerRealm == "" or secondName == playerRealm then
        return name
    end

    return name .. "-" .. secondName
end

local function SendWhisper(message, target)
    if C_ChatInfo and C_ChatInfo.SendChatMessage then
        C_ChatInfo.SendChatMessage(message, "WHISPER", nil, target)
    else
        SendChatMessage(message, "WHISPER", nil, target)
    end
end

local function RememberRecentGroupMember(unit)
    if not UnitExists then
        return
    end

    local unitExists = UnitExists(unit)
    if IsSecret(unitExists) or not unitExists then
        return
    end

    local now = GetTime()
    local unitGUID = UnitGUID and UnitGUID(unit)
    if unitGUID and not IsSecret(unitGUID) then
        recentGroupMembersByGUID[unitGUID] = now
    end

    if UnitFullName then
        local name, realm = UnitFullName(unit)
        if name and not IsSecret(name) and not IsSecret(realm) then
            local targetName = GetWhisperTargetName(name, realm)
            if targetName and targetName ~= "" then
                recentGroupMembersByName[targetName] = now
            end
        end
    end
end

local function RememberCurrentGroupMembers()
    if not IsGrouped() then
        return
    end

    for index = 1, 4 do
        RememberRecentGroupMember("party" .. index)
    end

    for index = 1, 40 do
        RememberRecentGroupMember("raid" .. index)
    end
end

local function WasCasterRecentlyInPlayersGroup(casterKey, targetName)
    local now = GetTime()
    local guidSeenAt = casterKey and recentGroupMembersByGUID[casterKey]
    if guidSeenAt then
        if now - guidSeenAt <= RECENT_GROUP_MEMBER_SECONDS then
            return true
        end
        recentGroupMembersByGUID[casterKey] = nil
    end

    local nameSeenAt = targetName and recentGroupMembersByName[targetName]
    if nameSeenAt then
        if now - nameSeenAt <= RECENT_GROUP_MEMBER_SECONDS then
            return true
        end
        recentGroupMembersByName[targetName] = nil
    end

    return false
end

local function GroupUnitMatchesCaster(unit, casterKey, targetName)
    if not UnitExists then
        return false
    end

    local unitExists = UnitExists(unit)
    if IsSecret(unitExists) or not unitExists then
        return false
    end

    local unitGUID = UnitGUID and UnitGUID(unit)
    if unitGUID and not IsSecret(unitGUID) and casterKey and unitGUID == casterKey then
        RememberRecentGroupMember(unit)
        return true
    end

    if not UnitFullName or not targetName or IsSecret(targetName) then
        return false
    end

    local name, realm = UnitFullName(unit)
    if not name or IsSecret(name) or IsSecret(realm) then
        return false
    end

    if targetName == GetWhisperTargetName(name, realm) then
        RememberRecentGroupMember(unit)
        return true
    end

    return false
end

local function IsCasterInPlayersGroup(casterKey, targetName)
    if not IsGrouped() then
        return false
    end

    for index = 1, 4 do
        if GroupUnitMatchesCaster("party" .. index, casterKey, targetName) then
            return true
        end
    end

    for index = 1, 40 do
        if GroupUnitMatchesCaster("raid" .. index, casterKey, targetName) then
            return true
        end
    end

    return false
end

local function PickMessage(casterKey)
    local messages = GetThankYouMessages()
    local previousIndex = lastMessageIndexByCaster[casterKey]
    local index = math.random(1, #messages)

    if #messages > 1 and index == previousIndex then
        index = (index % #messages) + 1
    end

    lastMessageIndexByCaster[casterKey] = index
    return messages[index]
end

local function GetReadableAuraNumber(aura, field)
    if not aura or IsSecret(aura) then
        return nil
    end

    local value = aura[field]
    if IsSecret(value) or type(value) ~= "number" then
        return nil
    end

    return value
end

local function DescribeAuraForDebug(spellID, aura, attribution)
    local auraName
    local auraInstanceID
    local sourceUnit
    if aura and not IsSecret(aura) then
        if type(aura.name) == "string" and aura.name ~= "" and not IsSecret(aura.name) then
            auraName = aura.name
        end
        if not IsSecret(aura.auraInstanceID) then
            auraInstanceID = aura.auraInstanceID
        end
        if type(aura.sourceUnit) == "string" and aura.sourceUnit ~= "" and not IsSecret(aura.sourceUnit) then
            sourceUnit = aura.sourceUnit
        end
    end

    if not auraName and type(spellID) == "number" then
        if C_Spell and C_Spell.GetSpellName then
            local candidate = C_Spell.GetSpellName(spellID)
            if type(candidate) == "string" and candidate ~= "" and not IsSecret(candidate) then
                auraName = candidate
            end
        elseif GetSpellInfo then
            local candidate = GetSpellInfo(spellID)
            if type(candidate) == "string" and candidate ~= "" and not IsSecret(candidate) then
                auraName = candidate
            end
        end
    end

    local details = {
        "aura=" .. (auraName or "unknown"),
        "spell=" .. (type(spellID) == "number" and tostring(spellID) or "unknown"),
        "instance=" .. ((type(auraInstanceID) == "number" or type(auraInstanceID) == "string")
            and tostring(auraInstanceID) or "unknown"),
        "sourceUnit=" .. (sourceUnit or "none"),
        "attribution=" .. (attribution or "unspecified"),
    }
    return table.concat(details, ", ")
end

local function RecordThankAudit(targetName, description)
    if not ThanksForTheBuffForeverDB then
        return
    end

    if type(ThanksForTheBuffForeverDB.auditLog) ~= "table" then
        ThanksForTheBuffForeverDB.auditLog = {}
    end

    local timestamp
    if type(GetServerTime) == "function" then
        timestamp = GetServerTime()
    elseif type(time) == "function" then
        timestamp = time()
    else
        timestamp = GetTime()
    end

    local auditLog = ThanksForTheBuffForeverDB.auditLog
    auditLog[#auditLog + 1] = {
        character = CurrentCharacterKey(),
        target = targetName,
        details = description,
        timestamp = timestamp,
    }
    while #auditLog > MAX_AUDIT_ENTRIES do
        table.remove(auditLog, 1)
    end
end

local function PrintThankAudit()
    local auditLog = ThanksForTheBuffForeverDB and ThanksForTheBuffForeverDB.auditLog
    if type(auditLog) ~= "table" or #auditLog == 0 then
        Print("has no recorded thank-you decisions yet.")
        return
    end

    Print("last " .. #auditLog .. " recorded thank-you decisions:")
    for index, entry in ipairs(auditLog) do
        local target = type(entry) == "table" and entry.target or "unknown"
        local details = type(entry) == "table" and entry.details or "details unavailable"
        Print(index .. ". " .. tostring(target) .. " — " .. tostring(details))
    end
end

local function ClaimAuraApplication(casterKey, spellID, aura)
    if not casterKey or IsSecret(casterKey) or IsSecret(spellID) or type(spellID) ~= "number" then
        return true
    end

    local now = GetTime()
    local key = tostring(casterKey) .. ":" .. spellID
    local expirationTime = GetReadableAuraNumber(aura, "expirationTime")
    local duration = GetReadableAuraNumber(aura, "duration")
    local auraInstanceID = aura and not IsSecret(aura) and aura.auraInstanceID or nil
    if IsSecret(auraInstanceID) then
        auraInstanceID = nil
    end

    local previous = seenAuraApplications[key]
    if previous and previous.validUntil > now then
        if expirationTime and previous.expirationTime then
            -- A real reapplication moves the expiry forward. Ordinary aura
            -- updates, zone transitions and duration ticks do not.
            if expirationTime <= previous.expirationTime + 1 then
                return false
            end
        elseif auraInstanceID and previous.auraInstanceID == auraInstanceID then
            return false
        else
            -- If Forever protects the duration fields, prefer missing a thank
            -- over guessing that a second instance is a fresh application.
            return false
        end
    end

    local validUntil = now + AURA_FALLBACK_LIFETIME_SECONDS
    if expirationTime and expirationTime > now then
        validUntil = expirationTime + 1
    elseif duration and duration > 0 then
        validUntil = now + duration + 1
    end

    seenAuraApplications[key] = {
        auraInstanceID = auraInstanceID,
        expirationTime = expirationTime,
        validUntil = validUntil,
    }
    return true
end

local function ScheduleThanks(casterKey, targetName, buffDetectedAt, spellID, aura, attribution)
    if not IsEnabled() or not casterKey or not targetName or targetName == "" then
        return false
    end

    if casterKey == playerGUID then
        return false
    end

    -- Claim the exact caster/spell application before applying group and
    -- cooldown suppression. This prevents a buff first seen in a dungeon from
    -- being replayed as new after leaving the group, and prevents ordinary
    -- updates to one continuous aura from sending another whisper later.
    if not ClaimAuraApplication(casterKey, spellID, aura) then
        Debug("Ignored an update to an already-seen buff from " .. targetName .. ".")
        return false
    end

    -- Being grouped does not make every nearby player a group member. Suppress
    -- only the caster who is actually represented by a party or raid unit.
    if IsCasterInPlayersGroup(casterKey, targetName)
        or WasCasterRecentlyInPlayersGroup(casterKey, targetName)
    then
        return false
    end

    -- Forever can expose a different transient GUID route for separate auras
    -- from the same visible player. The normalized whisper recipient is the
    -- stable per-realm identity used for coalescing and cooldowns.
    local responseKey = targetName
    if pendingByCaster[responseKey] then
        return false
    end

    local now = GetTime()
    local lastThanked = lastThankedByCaster[responseKey]
    if lastThanked and now - lastThanked < CASTER_COOLDOWN_SECONDS then
        return false
    end

    local token = {
        casterKey = casterKey,
        targetName = targetName,
        createdAt = now,
        ready = false,
        retryScheduled = false,
    }
    pendingByCaster[responseKey] = token

    local auraDescription = DescribeAuraForDebug(spellID, aura, attribution)
    RecordThankAudit(targetName, auraDescription)
    Debug("Queued a thank-you for " .. targetName .. ": " .. auraDescription .. ".")

    local totalDelay = math.random(MIN_DELAY_SECONDS * 10, MAX_DELAY_SECONDS * 10) / 10
    local elapsed = buffDetectedAt and math.max(0, now - buffDetectedAt) or 0
    local delay = math.max(0, totalDelay - elapsed)
    C_Timer.After(delay, function()
        token.ready = true
        TrySendThanks(responseKey, token)
    end)

    return true
end

TrySendThanks = function(responseKey, token)
    if pendingByCaster[responseKey] ~= token or not token.ready then
        return
    end

    if not IsEnabled() or GetTime() - token.createdAt > DEFERRED_DELIVERY_TIMEOUT_SECONDS then
        pendingByCaster[responseKey] = nil
        return
    end

    -- Forever can protect addon chat while combat is active. Preserve the
    -- already identified recipient and retry after lockdown instead of losing
    -- the thank-you. No caster is guessed while information is protected.
    if (IsModernRestrictedClient() and InCombatLockdown()) or IsChatMessagingLockedDown() then
        if not InCombatLockdown() and not token.retryScheduled then
            token.retryScheduled = true
            C_Timer.After(CHAT_LOCKDOWN_RETRY_SECONDS, function()
                token.retryScheduled = false
                TrySendThanks(responseKey, token)
            end)
        end
        return
    end

    pendingByCaster[responseKey] = nil
    if IsCasterInPlayersGroup(token.casterKey, token.targetName)
        or WasCasterRecentlyInPlayersGroup(token.casterKey, token.targetName)
    then
        return
    end

    SendWhisper(PickMessage(responseKey), token.targetName)
    Debug("Submitted a thank-you whisper to " .. token.targetName .. ".")
    lastThankedByCaster[responseKey] = GetTime()
end

local function FlushDeferredThanks()
    for responseKey, token in pairs(pendingByCaster) do
        if token.ready then
            TrySendThanks(responseKey, token)
        end
    end
end

local function GetFullUnitName(unit)
    local name, realm = UnitFullName(unit)
    return GetWhisperTargetName(name, realm)
end

local function GetCasterFromUnit(unit)
    if not unit or IsSecret(unit) then
        return nil, nil, false
    end

    local unitExists = UnitExists(unit)
    if IsSecret(unitExists) or not unitExists then
        return nil, nil, false
    end

    local casterGUID = UnitGUID(unit)
    if casterGUID and not IsSecret(casterGUID) and casterGUID == playerGUID then
        return nil, nil, true
    end

    local isPlayer = UnitIsPlayer(unit)
    if IsSecret(isPlayer) then
        return nil, nil, false
    end

    if not isPlayer then
        return nil, nil, true
    end

    if not casterGUID or IsSecret(casterGUID) then
        return nil, nil, false
    end

    local targetName = GetFullUnitName(unit)
    if not targetName then
        return nil, nil, true
    end

    return casterGUID, targetName, true
end

local function GetVisiblePlayerNameByGUID(casterGUID)
    if not casterGUID or IsSecret(casterGUID) or not UnitExists or not UnitGUID then
        return nil
    end

    local function MatchUnit(unit)
        local unitExists = UnitExists(unit)
        if IsSecret(unitExists) or not unitExists then
            return nil
        end

        local unitGUID = UnitGUID(unit)
        if not unitGUID or IsSecret(unitGUID) or unitGUID ~= casterGUID then
            return nil
        end

        return GetFullUnitName(unit)
    end

    for _, unit in ipairs({ "target", "focus", "mouseover", "softfriend", "softinteract" }) do
        local targetName = MatchUnit(unit)
        if targetName then
            return targetName
        end
    end

    for index = 1, 4 do
        local targetName = MatchUnit("party" .. index)
        if targetName then
            return targetName
        end
    end

    for index = 1, 40 do
        local targetName = MatchUnit("raid" .. index)
        if targetName then
            return targetName
        end
    end

    for index = 1, 40 do
        local targetName = MatchUnit("nameplate" .. index)
        if targetName then
            return targetName
        end
    end

    return nil
end

local function GetFullPlayerNameFromGUID(casterGUID)
    if not casterGUID or IsSecret(casterGUID) or casterGUID == playerGUID then
        return nil
    end

    -- Forever's GUID-only lookup can shorten multi-word character names even
    -- though a visible unit token exposes the complete whisper recipient.
    local visibleName = GetVisiblePlayerNameByGUID(casterGUID)
    if visibleName then
        return visibleName
    end

    -- Forever's GUID-only lookup can truncate multi-word character names. A
    -- nearby chat event supplies the same player's GUID and exact display name,
    -- so prefer that recent identity when the caster has just spoken.
    local recentSpeaker = recentSpeakerNamesByGUID[casterGUID]
    if recentSpeaker then
        if GetTime() - recentSpeaker.time <= RECENT_SPEAKER_SECONDS then
            return recentSpeaker.name
        end
        recentSpeakerNamesByGUID[casterGUID] = nil
    end

    if not GetPlayerInfoByGUID then
        return nil
    end

    local _, _, _, _, _, name, realm = GetPlayerInfoByGUID(casterGUID)
    return GetWhisperTargetName(name, realm)
end

local function RememberNearbySpeaker(senderName, senderGUID)
    if not senderName or IsSecret(senderName) or type(senderName) ~= "string" or senderName == ""
        or not senderGUID or IsSecret(senderGUID) or senderGUID == playerGUID
    then
        return
    end

    if C_PlayerInfo and C_PlayerInfo.GUIDIsPlayer then
        local isPlayer = C_PlayerInfo.GUIDIsPlayer(senderGUID)
        if IsSecret(isPlayer) or not isPlayer then
            return
        end
    elseif type(senderGUID) ~= "string" or not string.find(senderGUID, "^Player%-") then
        return
    end

    local targetName = senderName
    if IsForeverClient() then
        targetName = string.match(senderName, "^([^%-]+)") or senderName
    end

    recentSpeakerNamesByGUID[senderGUID] = {
        name = targetName,
        time = GetTime(),
    }
end

local function GetCasterFromAuraInstance(auraInstanceID)
    if IsSecret(auraInstanceID) or type(auraInstanceID) ~= "number"
        or not C_UnitAuras or not C_UnitAuras.GetAuraCasterGUID
    then
        return nil, nil, false
    end

    local casterGUID = C_UnitAuras.GetAuraCasterGUID("player", auraInstanceID)
    if not casterGUID or IsSecret(casterGUID) then
        return nil, nil, false
    end

    if casterGUID == playerGUID then
        return nil, nil, true
    end

    if C_PlayerInfo and C_PlayerInfo.GUIDIsPlayer then
        local isPlayer = C_PlayerInfo.GUIDIsPlayer(casterGUID)
        if IsSecret(isPlayer) then
            return nil, nil, false
        end
        if not isPlayer then
            return nil, nil, true
        end
    elseif type(casterGUID) == "string" and not string.find(casterGUID, "^Player%-") then
        return nil, nil, true
    end

    local targetName = GetFullPlayerNameFromGUID(casterGUID)
    if not targetName then
        return nil, nil, false
    end

    return casterGUID, targetName, true
end

local function TargetNameIsPlayer(targetName)
    if not targetName or IsSecret(targetName) or type(targetName) ~= "string" then
        return false
    end

    local playerName, playerSecondName = UnitFullName("player")
    if not playerName or IsSecret(playerName) or IsSecret(playerSecondName) then
        return false
    end

    return targetName == GetWhisperTargetName(playerName, playerSecondName)
end

local function UnitTargetsPlayer(unit)
    if not UnitIsUnit or not unit or IsSecret(unit) or type(unit) ~= "string" then
        return false
    end

    local targetsPlayer = UnitIsUnit(unit .. "target", "player")
    return not IsSecret(targetsPlayer) and targetsPlayer == true
end

local function RememberSentCast(unit, targetName, castGUID)
    if not auraDetectionArmed or InCombatLockdown() or not castGUID or IsSecret(castGUID) then
        return
    end

    local casterGUID = GetCasterFromUnit(unit)
    if not casterGUID then
        return
    end

    if TargetNameIsPlayer(targetName) or UnitTargetsPlayer(unit) then
        sentCastTargetsByGUID[castGUID] = {
            casterKey = casterGUID,
            time = GetTime(),
        }
    end
end

local function RememberSuccessfulCast(unit, castGUID, spellID)
    if not auraDetectionArmed or InCombatLockdown() or IsSecret(spellID) or type(spellID) ~= "number" then
        return
    end

    local casterGUID, targetName = GetCasterFromUnit(unit)
    if not casterGUID or not targetName then
        return
    end

    local casts = recentCastsBySpellID[spellID] or {}
    local now = GetTime()

    for index = #casts, 1, -1 do
        if now - casts[index].time > CAST_MATCH_WINDOW_SECONDS then
            table.remove(casts, index)
        elseif casts[index].casterKey == casterGUID then
            table.remove(casts, index)
        end
    end

    casts[#casts + 1] = {
        casterKey = casterGUID,
        targetName = targetName,
        time = now,
    }
    recentCastsBySpellID[spellID] = casts

    local sentTarget = castGUID and not IsSecret(castGUID) and sentCastTargetsByGUID[castGUID]
    if castGUID and not IsSecret(castGUID) then
        sentCastTargetsByGUID[castGUID] = nil
    end

    local targetedPlayer = UnitTargetsPlayer(unit)
        or (sentTarget and sentTarget.casterKey == casterGUID and now - sentTarget.time <= CAST_MATCH_WINDOW_SECONDS)

    if targetedPlayer then
        for index = #recentTargetedCasts, 1, -1 do
            local cast = recentTargetedCasts[index]
            if now - cast.time > CAST_MATCH_WINDOW_SECONDS or cast.casterKey == casterGUID then
                table.remove(recentTargetedCasts, index)
            end
        end

        recentTargetedCasts[#recentTargetedCasts + 1] = {
            casterKey = casterGUID,
            targetName = targetName,
            time = now,
        }

        Debug("Saw " .. targetName .. " finish a spell while targeting you.")
    end
end

local function FindRecentCaster(spellID)
    if IsSecret(spellID) or type(spellID) ~= "number" then
        return nil, nil
    end

    local casts = recentCastsBySpellID[spellID]
    if not casts then
        return nil, nil
    end

    local now = GetTime()
    local match
    for index = #casts, 1, -1 do
        local cast = casts[index]
        if now - cast.time > CAST_MATCH_WINDOW_SECONDS then
            table.remove(casts, index)
        elseif not match then
            match = cast
        elseif match.casterKey ~= cast.casterKey then
            return nil, nil
        end
    end

    recentCastsBySpellID[spellID] = nil
    if match then
        return match.casterKey, match.targetName
    end

    return nil, nil
end

local function FindRecentTargetedCaster()
    local now = GetTime()
    local match

    for index = #recentTargetedCasts, 1, -1 do
        local cast = recentTargetedCasts[index]
        if now - cast.time > CAST_MATCH_WINDOW_SECONDS then
            table.remove(recentTargetedCasts, index)
        elseif not match then
            match = cast
        elseif match.casterKey ~= cast.casterKey then
            return nil, nil
        end
    end

    wipe(recentTargetedCasts)
    if match then
        return match.casterKey, match.targetName
    end

    return nil, nil
end

local function GetRefreshedAuraCaster(auraInstanceID)
    if IsSecret(auraInstanceID) or type(auraInstanceID) ~= "number"
        or not C_UnitAuras or not C_UnitAuras.GetAuraDataByAuraInstanceID
    then
        return nil, nil, false
    end

    local casterGUID, targetName, casterKnown = GetCasterFromAuraInstance(auraInstanceID)
    if casterKnown then
        return casterGUID, targetName, true, "aura caster GUID"
    end

    local refreshedAura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", auraInstanceID)
    if not refreshedAura or IsSecret(refreshedAura) then
        return nil, nil, false
    end

    local refreshedSourceUnit = refreshedAura.sourceUnit
    if IsSecret(refreshedSourceUnit) then
        return nil, nil, false
    end

    local sourceGUID, sourceName, sourceKnown = GetCasterFromUnit(refreshedSourceUnit)
    return sourceGUID, sourceName, sourceKnown, "refreshed aura source unit"
end

local function QueueAnonymousAuraMatch(spellID, auraInstanceID)
    if IsSecret(spellID) or type(spellID) ~= "number" then
        Debug("A new helpful aura arrived, but WoW did not expose its caster or spell.")
        return
    end

    local token = {}
    local detectedAt = GetTime()
    pendingAnonymousAuraBySpellID[spellID] = token

    Debug("Waiting briefly to identify the caster of buff spell " .. spellID .. ".")

    C_Timer.After(CAST_CORRELATION_DELAY_SECONDS, function()
        if pendingAnonymousAuraBySpellID[spellID] ~= token then
            return
        end

        pendingAnonymousAuraBySpellID[spellID] = nil

        if not IsEnabled() or InCombatLockdown() then
            return
        end

        local casterGUID, targetName, casterKnown, attribution = GetRefreshedAuraCaster(auraInstanceID)
        if casterKnown and not casterGUID then
            Debug("Ignored buff spell " .. spellID .. " because its caster is you or a non-player unit.")
            return
        end
        if not casterGUID or not targetName then
            Debug("Ignored anonymous buff spell " .. spellID
                .. " because strict mode requires an exact aura caster.")
            return
        end

        local refreshedAura = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
            and C_UnitAuras.GetAuraDataByAuraInstanceID("player", auraInstanceID)
        if ScheduleThanks(casterGUID, targetName, detectedAt, spellID, refreshedAura or {
            spellId = spellID,
            auraInstanceID = auraInstanceID,
        }, attribution) then
            Debug("Matched buff spell " .. spellID .. " to " .. targetName .. ".")
        end
    end)
end

local function HandleAura(aura)
    if not aura or IsSecret(aura) then
        return false
    end

    local isHelpful = aura.isHelpful
    local isFromPlayerOrPlayerPet = aura.isFromPlayerOrPlayerPet
    local sourceUnit = aura.sourceUnit
    local spellID = aura.spellId
    local auraInstanceID = aura.auraInstanceID

    if IsSecret(isHelpful) then
        return false
    end

    -- Forever can protect individual ownership or spell fields even when the
    -- aura's source unit remains readable. Those fields are useful hints, but
    -- they are not required when the exact player caster can still be resolved.
    if IsSecret(isFromPlayerOrPlayerPet) then
        isFromPlayerOrPlayerPet = nil
    end

    if IsSecret(spellID) then
        spellID = nil
    end

    if IsSecret(sourceUnit) then
        sourceUnit = nil
    end

    if IsSecret(auraInstanceID) then
        auraInstanceID = nil
    end

    if not isHelpful then
        return false
    end

    if type(spellID) == "number" and IGNORED_AURA_SPELL_IDS[spellID] then
        return false
    end

    local casterGUID, targetName, casterKnown = GetCasterFromUnit(sourceUnit)
    local attribution = "aura source unit"
    if not casterKnown then
        casterGUID, targetName, casterKnown = GetCasterFromAuraInstance(auraInstanceID)
        attribution = "aura caster GUID"
    end
    if casterKnown and not casterGUID then
        Debug("Ignored buff spell " .. (spellID or "unknown") .. " because its caster is you or a non-player unit.")
        return false
    end
    if not casterGUID and isFromPlayerOrPlayerPet == false then
        Debug("Ignored buff spell " .. (spellID or "unknown") .. " because WoW marked it as non-player-owned.")
        return false
    end
    if not casterGUID then
        -- isFromPlayerOrPlayerPet means any player, not specifically the local
        -- player. Re-query the same aura instance briefly in case Forever has
        -- not exposed its exact caster yet; never infer ownership from a cast.
        QueueAnonymousAuraMatch(spellID, auraInstanceID)
        return true
    end

    if not casterGUID or not targetName then
        Debug("A new helpful aura arrived, but WoW did not expose its caster.")
        return false
    end

    if ScheduleThanks(casterGUID, targetName, nil, spellID, aura, attribution) then
        Debug("Detected a buff from " .. targetName .. ".")
        return true
    end

    return false
end

-- World entry can replay an aura that was already visible in the settling
-- snapshot as an incremental "added" aura several seconds later. Remember
-- the exact caster/spell application while taking that baseline so the replay
-- is rejected by ClaimAuraApplication without ever scheduling a whisper.
local function ClaimExistingAuraApplication(aura)
    if not aura or IsSecret(aura) then
        return
    end

    local isHelpful = aura.isHelpful
    local spellID = aura.spellId
    if IsSecret(isHelpful) or not isHelpful or IsSecret(spellID) or type(spellID) ~= "number"
        or IGNORED_AURA_SPELL_IDS[spellID]
    then
        return
    end

    local sourceUnit = aura.sourceUnit
    if IsSecret(sourceUnit) then
        sourceUnit = nil
    end

    local casterGUID, _, casterKnown = GetCasterFromUnit(sourceUnit)
    if not casterKnown then
        local auraInstanceID = aura.auraInstanceID
        if not IsSecret(auraInstanceID) then
            casterGUID = select(1, GetCasterFromAuraInstance(auraInstanceID))
        end
    end

    if casterGUID then
        ClaimAuraApplication(casterGUID, spellID, aura)
    end
end

local function GetAuraSnapshotKey(aura)
    if not aura or IsSecret(aura) then
        return nil
    end

    local auraInstanceID = aura.auraInstanceID
    if not IsSecret(auraInstanceID) and (type(auraInstanceID) == "number" or type(auraInstanceID) == "string") then
        return "instance:" .. auraInstanceID
    end

    local spellID = aura.spellId
    if not IsSecret(spellID) and type(spellID) == "number" then
        return "spell:" .. spellID
    end

    return nil
end

local function ForEachHelpfulAura(callback)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for index = 1, 255 do
            -- WoW can keep aura data secret briefly after combat formally
            -- ends. Catch that protected read without inspecting or
            -- stringifying its error value, which may itself be secret.
            local readable, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
            if not readable then
                return false
            end

            if not aura then
                return true
            end

            -- Forever can expose an individual protected aura among otherwise
            -- readable helpful auras. Skipping that one entry keeps detection
            -- armed for later public buffs such as Mark of the Wild.
            if not IsSecret(aura) then
                callback(aura)
            end
        end

        return true
    end

    if AuraUtil and AuraUtil.ForEachAura then
        AuraUtil.ForEachAura("player", "HELPFUL", nil, function(aura)
            if aura and not IsSecret(aura) then
                callback(aura)
            end
            return false
        end, true)
        return true
    end

    return false
end

local function IsAuraAccessRestricted()
    return InCombatLockdown()
        or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function RefreshHelpfulAuraSnapshot(processNewAuras, claimExistingApplications)
    if IsAuraAccessRestricted() then
        return false
    end

    local currentAuras = {}
    local newlyAdded = {}
    local scanned = ForEachHelpfulAura(function(aura)
        local key = GetAuraSnapshotKey(aura)
        if key then
            currentAuras[key] = true
            if claimExistingApplications then
                ClaimExistingAuraApplication(aura)
            end
            if processNewAuras and auraSnapshotInitialized and not knownHelpfulAuras[key] then
                newlyAdded[#newlyAdded + 1] = aura
            end
        end
    end)

    if not scanned then
        Debug("WoW did not expose a readable helpful-aura scan.")
        return false
    end

    knownHelpfulAuras = currentAuras
    local hadSnapshot = auraSnapshotInitialized
    auraSnapshotInitialized = true

    local processedNewAuras = 0
    if processNewAuras and hadSnapshot then
        for _, aura in ipairs(newlyAdded) do
            if HandleAura(aura) then
                processedNewAuras = processedNewAuras + 1
            end
        end
    end

    return true, #newlyAdded, processedNewAuras
end

local function SchedulePostCombatAuraRefresh()
    local token = {}
    postCombatAuraRefreshToken = token
    local attempts = 0

    local function TryRefresh()
        if postCombatAuraRefreshToken ~= token then
            return
        end

        attempts = attempts + 1
        if RefreshHelpfulAuraSnapshot(true) then
            postCombatAuraRefreshToken = nil
            return
        end

        if attempts >= POST_COMBAT_AURA_RETRY_LIMIT then
            postCombatAuraRefreshToken = nil
            Debug("Post-combat helpful-aura scan remained protected; waiting for the next aura update.")
            return
        end

        C_Timer.After(POST_COMBAT_AURA_RETRY_SECONDS, TryRefresh)
    end

    C_Timer.After(POST_COMBAT_AURA_RETRY_SECONDS, TryRefresh)
end

local function HandleUnitAura(updateInfo)
    -- Forever may omit the modern incremental payload entirely. Prefer it
    -- when usable, otherwise diff a complete helpful-aura snapshot.
    if not auraDetectionArmed then
        -- Aura events replay the character's existing buffs while login and
        -- world entry are still settling. Keep the baseline current, but do
        -- not treat any of those auras as a genuinely new application.
        if not IsAuraAccessRestricted() then
            RefreshHelpfulAuraSnapshot(false, true)
        end
        return
    end

    local usedIncrementalUpdate = false
    if updateInfo and not IsSecret(updateInfo) then
        local isFullUpdate = updateInfo.isFullUpdate
        if not IsSecret(isFullUpdate) and not isFullUpdate then
            local addedAuras = updateInfo.addedAuras
            if not IsSecret(addedAuras) and type(addedAuras) == "table" then
                usedIncrementalUpdate = true
                for _, aura in ipairs(addedAuras) do
                    HandleAura(aura)
                end
            end

            -- Forever can report a freshly reapplied long-duration buff as an
            -- updated aura instance rather than a new aura. Resolve those
            -- instances immediately so refreshes such as Power Word: Fortitude
            -- and Mark of the Wild are not silently missed.
            local updatedAuraInstanceIDs = updateInfo.updatedAuraInstanceIDs
            if not IsSecret(updatedAuraInstanceIDs) and type(updatedAuraInstanceIDs) == "table"
                and not IsAuraAccessRestricted()
                and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
            then
                usedIncrementalUpdate = true
                for _, auraInstanceID in ipairs(updatedAuraInstanceIDs) do
                    if not IsSecret(auraInstanceID) then
                        local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", auraInstanceID)
                        HandleAura(aura)
                    end
                end
            end
        end
    end

    if IsAuraAccessRestricted() then
        -- Only readable incremental aura records are used in combat. The full
        -- snapshot is deliberately left at its pre-combat state so a safe
        -- post-combat scan can recover any lasting buff the client hid.
        return
    elseif usedIncrementalUpdate then
        RefreshHelpfulAuraSnapshot(false)
    else
        local scanned, _, processedNewAuras = RefreshHelpfulAuraSnapshot(true)
        if scanned and processedNewAuras and processedNewAuras > 0 then
            Debug("UNIT_AURA supplied no incremental data; scanning current helpful auras.")
        end
    end
end

local function HandleCombatLogEvent()
    if not CombatLogGetCurrentEventInfo then
        return
    end

    local _, subevent, _, sourceGUID, sourceName, sourceFlags, _, destinationGUID, _, _, _, _, _, _, auraType =
        CombatLogGetCurrentEventInfo()

    -- Forever may protect any individual combat-log value. Ignore that event
    -- rather than performing comparisons or bit operations on secret values.
    if IsSecret(subevent) or IsSecret(sourceGUID) or IsSecret(sourceName)
        or IsSecret(sourceFlags) or IsSecret(destinationGUID) or IsSecret(auraType)
    then
        return
    end

    if (subevent ~= "SPELL_AURA_APPLIED" and subevent ~= "SPELL_AURA_REFRESH")
        or auraType ~= "BUFF"
        or destinationGUID ~= playerGUID
        or sourceGUID == playerGUID
        or not sourceName
    then
        return
    end

    if not bit or not bit.band or not COMBATLOG_OBJECT_TYPE_PLAYER
        or bit.band(sourceFlags or 0, COMBATLOG_OBJECT_TYPE_PLAYER) == 0
    then
        return
    end

    local targetName = GetWhisperTargetName(sourceName)
    if ScheduleThanks(sourceGUID, targetName) then
        Debug("Detected a buff from " .. targetName .. " through the combat log.")
    end
end

local function ConfigureDetection()
    if IsModernRestrictedClient() then
        frame:RegisterEvent("UNIT_AURA")
        frame:RegisterEvent("UNIT_SPELLCAST_SENT")
        frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
        frame:RegisterEvent("CHAT_MSG_SAY")
        frame:RegisterEvent("CHAT_MSG_YELL")
        frame:RegisterEvent("CHAT_MSG_EMOTE")
        frame:RegisterEvent("CHAT_MSG_TEXT_EMOTE")
        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:RegisterEvent("GROUP_ROSTER_UPDATE")
    else
        frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    end
end

local function ResetTransientDetectionState()
    worldEntryBaselineToken = nil
    postCombatAuraRefreshToken = nil
    auraDetectionArmed = false
    auraSnapshotInitialized = false
    knownHelpfulAuras = {}
    wipe(pendingByCaster)
    wipe(recentCastsBySpellID)
    wipe(recentTargetedCasts)
    wipe(sentCastTargetsByGUID)
    wipe(pendingAnonymousAuraBySpellID)
    wipe(recentSpeakerNamesByGUID)
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function(_, event, ...)
    local arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12 = ...
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        ThanksForTheBuffForeverDB = ThanksForTheBuffForeverDB or {}
        if ThanksForTheBuffForeverDB.enabled == nil then
            ThanksForTheBuffForeverDB.enabled = true
        end
        if type(ThanksForTheBuffForeverDB.minimapAngle) ~= "number" then
            ThanksForTheBuffForeverDB.minimapAngle = DEFAULT_MINIMAP_ANGLE
        end
        if type(ThanksForTheBuffForeverDB.minimapHidden) ~= "boolean" then
            ThanksForTheBuffForeverDB.minimapHidden = false
        end
        if type(ThanksForTheBuffForeverDB.characterMessages) ~= "table" then
            ThanksForTheBuffForeverDB.characterMessages = {}
        end
        if type(ThanksForTheBuffForeverDB.auditLog) ~= "table" then
            ThanksForTheBuffForeverDB.auditLog = {}
        end
        if not ThanksForTheBuffForeverDB.characterPhraseMigrationDone then
            local legacy = ThanksForTheBuffForeverDB.messages
            if type(legacy) == "table" and #legacy > 0 then
                ThanksForTheBuffForeverDB.characterMessages[CurrentCharacterKey()] = legacy
            end
            ThanksForTheBuffForeverDB.messages = nil
            ThanksForTheBuffForeverDB.characterPhraseMigrationDone = true
        end
        GetThankYouMessages()

        -- Diagnostics are deliberately session-only. Clear the legacy saved
        -- flag so upgrades from a test build cannot spam ordinary gameplay.
        ThanksForTheBuffForeverDB.debug = nil
        debugEnabled = false
        RegisterOptionsPanel()
        return
    end

    if event == "PLAYER_LOGIN" then
        playerGUID = UnitGUID("player")
        ResetTransientDetectionState()
        ConfigureDetection()
        BuildMinimapButton()
        return
    end

    if event == "PLAYER_ENTERING_WORLD" then
        RememberCurrentGroupMembers()
        ResetTransientDetectionState()
        RefreshHelpfulAuraSnapshot(false, true)

        -- Forever can restore long-lived auras after PLAYER_ENTERING_WORLD.
        -- Absorb those late login/reload updates into a second baseline before
        -- arming detection, so an old buff can never schedule a whisper.
        local token = {}
        worldEntryBaselineToken = token
        C_Timer.After(WORLD_ENTRY_BASELINE_DELAY_SECONDS, function()
            if worldEntryBaselineToken ~= token then
                return
            end

            auraDetectionArmed = RefreshHelpfulAuraSnapshot(false, true)
            if auraDetectionArmed then
                worldEntryBaselineToken = nil
            end
        end)
        return
    end

    if event == "GROUP_ROSTER_UPDATE" then
        RememberCurrentGroupMembers()
        for responseKey, token in pairs(pendingByCaster) do
            if IsCasterInPlayersGroup(token.casterKey, token.targetName)
                or WasCasterRecentlyInPlayersGroup(token.casterKey, token.targetName)
            then
                pendingByCaster[responseKey] = nil
            end
        end
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        FlushDeferredThanks()
        if auraDetectionArmed then
            SchedulePostCombatAuraRefresh()
        end
        return
    end

    if event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL"
        or event == "CHAT_MSG_EMOTE" or event == "CHAT_MSG_TEXT_EMOTE"
    then
        RememberNearbySpeaker(arg2, arg12)
        return
    end

    if event == "UNIT_AURA" then
        if arg1 == "player" then
            HandleUnitAura(arg2)
        end
        return
    end

    if event == "UNIT_SPELLCAST_SENT" then
        RememberSentCast(arg1, arg2, arg3)
        return
    end

    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        RememberSuccessfulCast(arg1, arg2, arg3)
        return
    end

    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        HandleCombatLogEvent()
    end
end)

SLASH_THANKSFORTHEBUFFFOREVER1 = "/tftbf"
SLASH_THANKSFORTHEBUFFFOREVER2 = "/thanksbuff"
SlashCmdList.THANKSFORTHEBUFFFOREVER = function(input)
    local trimmedInput = Trim(input)
    local command, remainder = trimmedInput:match("^(%S+)%s*(.-)$")
    command = string.lower(command or "")

    if command == "on" or command == "enable" then
        ThanksForTheBuffForeverDB.enabled = true
        Print("is now enabled.")
    elseif command == "off" or command == "disable" then
        ThanksForTheBuffForeverDB.enabled = false
        wipe(pendingByCaster)
        wipe(pendingAnonymousAuraBySpellID)
        Print("is now disabled.")
    elseif command == "status" or command == "" then
        Print(IsEnabled() and "is enabled." or "is disabled.")
        Print("Use /tftbf phrases to view and edit the thank-you list.")
    elseif command == "phrases" or command == "messages" then
        local action, value = remainder:match("^(%S+)%s*(.-)$")
        action = string.lower(action or "list")
        if action == "list" or action == "show" then
            ListThankYouMessages()
        elseif action == "add" then
            AddThankYouMessage(value)
        elseif action == "remove" or action == "delete" then
            RemoveThankYouMessage(value)
        elseif action == "reset" or action == "defaults" then
            ResetThankYouMessages()
        else
            Print("Phrase commands: /tftbf phrases, add <text>, remove <number>, reset")
        end
    elseif command == "options" or command == "settings" then
        OpenOptionsPanel()
    elseif command == "minimap" then
        local action = string.lower(Trim(remainder))
        if action == "show" then
            ThanksForTheBuffForeverDB.minimapHidden = false
            UpdateMinimapButton()
            Print("minimap button shown.")
        elseif action == "hide" then
            ThanksForTheBuffForeverDB.minimapHidden = true
            UpdateMinimapButton()
            Print("minimap button hidden. Use /tftbf minimap show to restore it.")
        elseif action == "reset" then
            ThanksForTheBuffForeverDB.minimapAngle = DEFAULT_MINIMAP_ANGLE
            ThanksForTheBuffForeverDB.minimapHidden = false
            UpdateMinimapButton()
            Print("minimap button position reset.")
        else
            Print("Minimap commands: /tftbf minimap show, hide, reset")
        end
    elseif command == "debug" then
        debugEnabled = not debugEnabled
        Print(debugEnabled and "debug messages are now on for this session." or "debug messages are now off.")
    elseif command == "audit" then
        local action = string.lower(Trim(remainder))
        if action == "clear" then
            ThanksForTheBuffForeverDB.auditLog = {}
            Print("cleared the local thank-you audit log.")
        else
            PrintThankAudit()
        end
    else
        Print("Commands: /tftbf on, off, status, debug, audit, phrases, options")
    end
end
