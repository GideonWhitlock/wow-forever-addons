--[[--------------------------------------------------------------------------
  Developed by Nathan Pieper - nrpieper (@) gmail (dot) com
  Misspelled is an interactive chat text spell checker for World of Warcraft

  This code freely distributed for your use in any GPL compliant project.
  Portions of this code are covered by the Gnu Public License (GPL)
  Dictionaries use the OpenOffice/HunSpell/ASpell dictionary format
  (http://wiki.services.openoffice.org/wiki/Dictionaries)
  Phonetic cache information created via the NetSpell dictionary util.
  References & Credits:
  Paul Welter & NetSpell: http://www.loresoft.com/projects/netspell
  Metaphone Algorithm http://aspell.net/metaphone/
  Edit Distance Algorithm http://en.wikipedia.org/wiki/Levenshtein_distance

--------------------------------------------------------------------------]]--


--[[
Challenges:


Issue #1
(http://www.wowwiki.com/ItemLink)
Color tags can be destroyed or mangled as you perform edit near the start
and end of the color tag.

If you press delete with the cursor positioned, just before, a color tag,
the start of the tag (|cffffffff) and the next character are removed.  The
closing color tag (|r) is left at the end.

If you press backspace with the cursor positioned just past the (|r) end
of a color tag, the (|r) is removed along with the character just before it.

If you press delete with the cursor positioned, just before the last char,
in a color tagged string, the character and the closing (|r) are both removed.

If you press backspace with the cursor positioned, just after the first char,
in a color tagged string, the first char and the beginning color tag are both removed.

In the case of colored item links, Wow just deletes the entire item, if you
hit a delete or backspace.

Solution:
First parse the line to flag any valid item links or textures so they don't get
destroyed by the next step.
Then if there are any remaining start or end color tag, remove them.

Issue #2
The Chat Edit box's edit cursor position is relative to characters that don't display in the
chat edit text, i.e. item link tags, color tags, and texture tags.
When we add, or remove, a color tag, to highlight a misspelled word,  we should adjust the
cursor position so it acts natural.
Misspelled's current visual overlay never inserts colour tags into the edit text.
It also leaves cursor, selection and horizontal scrolling entirely to Blizzard's
chat edit box.

Solution:
Methods that insert or delete text from the ChatEditBox need to properly adjust the cursor
position as needed when, visible or hidden, characters are inserted or deleted to the left of the cursor.

Two techniques could be used.
#1: Track the number of, printable and non-printable characters inserted or deleted
    to the left of the cursor, and adjust the cursor position to compensate.

#2: Insert a tracking char byte (example: \1), at the cursor position.  After making
	inserts and deletes, find the tracking char byte, remove it and reposition the cursor
    at its location.

I have implemented technique #1.

Issue #3 WIM Integration
Wim allows multiple chat windows at once.  So we need to track WordLocations per editbox.
Wim breaks long chat messages into multiple messages.
Wim has a EditBox right click handler to insert emoticons and previous chat messages.
WIM sends chat messages using ChatThrottleLib:SendChatMessage.  This can hot SendChatMessage before Misspelled and bypasses the step that cleans the highlighting.
(10/10/2009) Updated hooks, from WIM, will be provided via WIM.RegisterPreSendFilterText(func()), to remove the need to manually hook ChatThrottleLib

User Dictionary Editor Added
(12/6/2009) - Used AceGUI to add the ability to remove words from the user dictionary.

(1/12/2010) - Added enGB UK English dictionary.

(5/12/2010) - Added support for PTR Patch 3.5.  Multiple ChatEditBoxes get created.  Hook into the activate routine.

(5/23/2010) - Fixed enGB dictionary load issue.

(6/24/2010) - Added itIT Italian dictionary

(7/22/2010) - The Addon Gryphonheart Items (GHI) begins it's item color tags with a (|C) capitol C character.  I added that possibility to the chat text parsing.

(9/14/2010) - Client 4 has some issues with trying to set the owner of the popmenu items.  Looks like it's not needed.

(9/7/2019) - Wow Classic: When starting you can't have friends and the global function: GetNumFriends() is nil.  Detect and skip to eliminate the error.

(4/30/2025) - Changes added to RemoveHighlighting to parse new Item Quality # colors and Global Colors UI escape sequences.
(12/18/2025) - Wow Retail 12.2.7 changes added to hook chat frames.
--]]--

local _G = _G

Misspelled = LibStub("AceAddon-3.0"):NewAddon("Misspelled", "AceEvent-3.0", "AceHook-3.0")

local Misspelled = _G.Misspelled

local ADDON_FOLDER = "MisspelledForever"
local DISPLAY_NAME = "Misspelled: Forever"

Misspelled.Version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_FOLDER, "Version"))
	or (GetAddOnMetadata and GetAddOnMetadata(ADDON_FOLDER, "Version"))
	or "1.0.0"

local AceGUI = LibStub("AceGUI-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("Misspelled", true)

local table_insert = table.insert
local table_concat = table.concat
local string_byte = string.byte
local string_find = string.find
local string_format = string.format
local string_gsub = string.gsub
local string_len = string.len
local string_lower = string.lower
local string_match = string.match
local string_rep = string.rep
local string_sub = string.sub
local string_upper = string.upper
local tostring = tostring
local pairs = pairs
local ipairs = ipairs
local math_floor = math.floor

local DEFAULT_HIGHLIGHT_R = 0.49
local DEFAULT_HIGHLIGHT_G = 0.78
local DEFAULT_HIGHLIGHT_B = 0.98

--local SPELLED_WRONG_HIGHLIGHT =   "|cffff91c8" --The color misspelled words will get changed into.
--local SPELLED_WRONG_HIGHLIGHT =   "|cffdea1d3" --The color misspelled words will get changed into.
--local SPELLED_WRONG_HIGHLIGHT =   "|cfffefe80" --The color misspelled words will get changed into.
local SPELLED_WRONG_HIGHLIGHT_HEX_COLOR_CODE =   "ff7dc6fb" --The color misspelled words will get changed into. (Medium-Cyan-ish)
local SPELLED_WRONG_HIGHLIGHT =   "|c"..SPELLED_WRONG_HIGHLIGHT_HEX_COLOR_CODE --The color misspelled words will get changed into. (Medium-Cyan-ish)

local function ClampColor(value, fallback)
	value = tonumber(value)
	if not value then
		return fallback
	end
	if value < 0 then
		return 0
	elseif value > 1 then
		return 1
	end
	return value
end

local function GetHighlightColor()
	local settings = MisspelledForeverDB or {}
	return ClampColor(settings.HighlightColorR, DEFAULT_HIGHLIGHT_R),
		ClampColor(settings.HighlightColorG, DEFAULT_HIGHLIGHT_G),
		ClampColor(settings.HighlightColorB, DEFAULT_HIGHLIGHT_B)
end

local function GetHighlightHex()
	local r, g, b = GetHighlightColor()
	return string_format("#%02X%02X%02X", math_floor(r * 255 + 0.5), math_floor(g * 255 + 0.5), math_floor(b * 255 + 0.5))
end

local function ParseHighlightHex(value)
	value = string_upper(string_gsub(tostring(value or ""), "[%s#]", ""))
	if string_len(value) == 8 then
		value = string_sub(value, 3, 8)
	end
	if not string_match(value, "^%x%x%x%x%x%x$") then
		return nil
	end
	return tonumber(string_sub(value, 1, 2), 16) / 255,
		tonumber(string_sub(value, 3, 4), 16) / 255,
		tonumber(string_sub(value, 5, 6), 16) / 255
end

local WordCache = {}           --Stores a cache of every word checked, along with the suggestions for words misspelled
local WordCacheCount = 0       --Counter used to track when we should clean the WordCache table to save memory
local WordCacheCountMax = 7000 --Number of entries tha can live in the WordCache before we clean the cache
local WordLocations = {}       --Lookup table used by multiple functions to determine where each work starts and ends
							   --There will be a sub-table for each EditBox:GetName() so we can store multiple sets of info at once.
local RightClickedWord = nil   --The current word under the CursorPosition that was right-clicked
local RightClickedWordStartPos --Where that word starts
local RightClickedWordEndPos   --and where that word ends
local RightClickedEditBox      --and what EditBox was right clicked
local GuildRosterCalled = false
local MaxColorCodes = 12       --The max amount of color codes we will add to the editbox text.

local Misspelled_Saved_CTL_SendChatMessage
local Misspelled_CTL_hookedversion=0
local UseCChatInfoSend = false

--Output debug messages to the DevTool addon (https://github.com/brittyazel/DevTool)
function Misspelled:AddToInspector(data, strName)
	if DevTool and self.DEBUG then
		local valType = type(data)

		if valType == "string" then
			-- from: https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_SharedXML/Dump.lua
			-- %q  "quotes" the string and escapes any special characters within it (like double quotes, newlines, etc.)
			-- replacing | with || outputs UI escaped sequence strings displaying all color and link details
			data = string_gsub(string_format("%q", data), "[|]", "||")
			DevTool:AddData(data, "Misspelled: " .. strName)
		else
			DevTool:AddData(data, "Misspelled: " .. strName)
		end
	end
end

function Misspelled:OnInitialize()
    --Enable to output debug messages created with calls to: AddToInspector(data, strName), to the addon: DevTool
	--self.DEBUG = true

	if MisspelledForeverDB == nil then
		MisspelledForeverDB = {}
	end

	--Check if the user has chosen to override the auto dictionary selection
	if MisspelledForeverDB.LoadDictionary == nil then
		MisspelledForeverDB.LoadDictionary = "enGB"
	end

	if MisspelledForeverDB.AutoSelectDictionary == nil then
		MisspelledForeverDB.AutoSelectDictionary = true
	end

	if MisspelledForeverDB.ShowMinimapButton == nil then
		MisspelledForeverDB.ShowMinimapButton = true
	end

	if MisspelledForeverDB.HideCaretOverlay == nil then
		MisspelledForeverDB.HideCaretOverlay = false
	end

	if MisspelledForeverDB.MinimapAngle == nil then
		MisspelledForeverDB.MinimapAngle = 220
	end

	MisspelledForeverDB.HighlightColorR = ClampColor(MisspelledForeverDB.HighlightColorR, DEFAULT_HIGHLIGHT_R)
	MisspelledForeverDB.HighlightColorG = ClampColor(MisspelledForeverDB.HighlightColorG, DEFAULT_HIGHLIGHT_G)
	MisspelledForeverDB.HighlightColorB = ClampColor(MisspelledForeverDB.HighlightColorB, DEFAULT_HIGHLIGHT_B)

	local dict = "Auto"
	if  MisspelledForeverDB.AutoSelectDictionary == true then
		dict = "Auto"
	else
		dict = MisspelledForeverDB.LoadDictionary or "Auto"
	end

	--Load the Dictionary
	local dictLoaded
	if dict == "Auto" then
		dictLoaded = WordDict:Init()
	else
		dictLoaded = WordDict:Init(dict)
	end

	Misspelled:print(DISPLAY_NAME .. ": " .. L["Dictionary Loaded"] .." - " .. dictLoaded)

	--Load user dict
	Misspelled:LoadUserDict()
	Misspelled:print(DISPLAY_NAME .. ": " .. L["User Dictionary Loaded"])

	-- Build Interface Options window
	self:CreateInterfaceOptions()
	self:RegisterSlashCommands()
	self:CreateMinimapButton()

	--Watch for other chat addons: Wim, to load and then integrate.
	Misspelled:RegisterEvent("ADDON_LOADED")

	--Guild members and Friends are valid words.
	--Wait for the GUILD_ROSTER_UPDATE event to load
	--the guild members & friends into the dictionary as valid words.

	--Register the GUILD_ROSTER_UPDATE event, so we know when we can load the
	--Guild member names into the database
	Misspelled:RegisterEvent("GUILD_ROSTER_UPDATE")


	--GuildRoster can only be called every so often.
	--If another addon triggered it first, we might miss notification.
	--Moved to OnTextChanged
	--GuildRoster()

	--Patch 3.5 has multiple ChatEditBoxes.  We need to hook in differently.
	--Updated for WoW 11.2.7: ChatEdit_ActivateChat exists but is never called.
	--Force the new timer-based approach.

	-- Use timer-based approach for 11.2.7+
	local self = Misspelled
	self:StartEditBoxObserver()
	C_Timer.After(0.1, function()
		local n = _G.NUM_CHAT_WINDOWS or 10
		for i = 1, n do
			local editbox = _G["ChatFrame" .. i .. "EditBox"]
			if editbox then
				self:TrackEditBox(editbox)
			end
		end
	end)

	if ChatEdit_ActivateChat ~= nil then
		Misspelled:SecureHook("ChatEdit_ActivateChat")
	elseif ChatFrameEditBox ~= nil then
		Misspelled:TrackEditBox(ChatFrameEditBox)
	end
	if ChatFrameUtil and type(ChatFrameUtil.ActivateChat) == "function" then
		Misspelled:SecureHook(ChatFrameUtil, "ActivateChat", "ChatFrameUtil_ActivateChat")
	end

	-- EditBox_OnEnterPressed already removes Misspelled's display markup before a
	-- player sends typed chat. Do not replace SendChatMessage here: on Forever the
	-- chat API is security-sensitive, and a raw hook taints unrelated add-ons that
	-- legitimately send an announcement (for example Sleeping Bag Helper).
end

function Misspelled:OpenSettings()
	if self.SettingsCategory and Settings and Settings.OpenToCategory then
		Settings.OpenToCategory(self.SettingsCategory:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory and self.SettingsPanel then
		InterfaceOptionsFrame_OpenToCategory(self.SettingsPanel)
		InterfaceOptionsFrame_OpenToCategory(self.SettingsPanel)
	else
		self:print(DISPLAY_NAME .. ": settings are not available in this client build.")
	end
end

function Misspelled:RegisterSlashCommands()
	SLASH_MISSPELLEDFOREVER1 = "/misspelledforever"
	SLASH_MISSPELLEDFOREVER2 = "/mf"
	SLASH_MISSPELLEDFOREVER3 = "/misspelled"
	SlashCmdList.MISSPELLEDFOREVER = function(message)
		message = string_lower((message or ""):match("^%s*(.-)%s*$"))
		if message == "dict" or message == "dictionary" then
			Misspelled:EditUserDict()
		elseif message == "minimap" or message == "button" then
			Misspelled:ToggleMinimapButton()
		elseif message == "reset" then
			Misspelled:ResetMinimapButton()
		elseif message == "help" then
			Misspelled:print(DISPLAY_NAME .. ": /mf opens settings; /mf dictionary edits personal words; /mf minimap toggles the button; /mf reset resets its position.")
		else
			Misspelled:OpenSettings()
		end
	end
end


function Misspelled:TrackEditBox(editbox)
	if not editbox or not editbox.GetText then
		return
	end
	self.ObservedEditBoxes = self.ObservedEditBoxes or setmetatable({}, {__mode = "k"})
	self.ObservedEditBoxes[editbox] = true
end

-- Observe chat from a separate frame. Hooking even a read-only callback directly
-- into Forever's edit-box scripts can suppress its native caret and selection.
-- This observer never writes cursor, selection, scroll or text state.
function Misspelled:StartEditBoxObserver()
	if self.EditBoxObserver then
		return
	end

	self.ObservedEditBoxes = setmetatable({}, {__mode = "k"})
	self.ObservedEditBoxText = setmetatable({}, {__mode = "k"})
	self.ObservedEditBoxVisualState = setmetatable({}, {__mode = "k"})
	local observer = CreateFrame("Frame")
	observer:SetScript("OnUpdate", function(_, elapsed)
		Misspelled:ObserveEditBoxes(elapsed)
	end)
	self.EditBoxObserver = observer
end

function Misspelled:ObserveEditBoxes(elapsed)
	local n = _G.NUM_CHAT_WINDOWS or 10
	for i = 1, n do
		self:TrackEditBox(_G["ChatFrame" .. i .. "EditBox"])
	end
	self:TrackEditBox(_G.ChatFrameEditBox)

	local observer = self.EditBoxObserver
	local rightDown = _G.IsMouseButtonDown and _G.IsMouseButtonDown("RightButton") or false
	if rightDown and not observer.RightButtonDown then
		observer.RightClickEditBox = nil
		for editbox in pairs(self.ObservedEditBoxes) do
			if editbox.IsShown and editbox:IsShown() and editbox.IsMouseOver and editbox:IsMouseOver() then
				observer.RightClickEditBox = editbox
				break
			end
		end
	elseif not rightDown and observer.RightButtonDown then
		local editbox = observer.RightClickEditBox
		observer.RightClickEditBox = nil
		if editbox and editbox.IsShown and editbox:IsShown() then
			self:OnMouseUp(editbox, "RightButton")
		end
	end
	observer.RightButtonDown = rightDown

	observer.TextCheckElapsed = (observer.TextCheckElapsed or 0) + (elapsed or 0)
	if observer.TextCheckElapsed < 0.05 then
		return
	end
	observer.TextCheckElapsed = 0

	for editbox in pairs(self.ObservedEditBoxes) do
		if editbox.IsShown and editbox:IsShown() then
			local text = editbox:GetText() or ""
			if self.ObservedEditBoxText[editbox] ~= text then
				self.ObservedEditBoxText[editbox] = text
				Misspelled.EditBox_OnTextChanged(editbox)
			end

			-- Forever does not consistently draw its native insertion caret. Keep a
			-- visual-only fallback in sync from this separate observer. Reading the
			-- cursor/focus state here does not replace or hook any edit-box script and
			-- never writes text, selection, scrolling, focus or cursor position.
			if MisspelledForeverDB and MisspelledForeverDB.HideCaretOverlay then
				if editbox.MisspelledCaretFrame then
					editbox.MisspelledCaretFrame:Hide()
				end
			else
				local cursorPosition = editbox.GetCursorPosition and editbox:GetCursorPosition() or nil
				local hasFocus = not editbox.HasFocus or editbox:HasFocus()
				local visualState = tostring(cursorPosition) .. ":" .. tostring(#text) .. ":"
					.. tostring(editbox:GetWidth()) .. ":" .. tostring(hasFocus)
				local caret = editbox.MisspelledVisibleCaret
				if self.ObservedEditBoxVisualState[editbox] ~= visualState
					or (hasFocus and (not caret or not caret:IsShown())) then
					self.ObservedEditBoxVisualState[editbox] = visualState
					self:UpdateVisualCaret(editbox)
				end
			end
		elseif editbox.MisspelledCaretFrame then
			editbox.MisspelledCaretFrame:Hide()
		end
	end
end

local function IsSlashCommand(text)
	return type(text) == "string" and string_sub(text, 1, 1) == "/"
end

local function HideWordHighlights(editbox)
	if editbox.MisspelledHighlightPool then
		for _, highlight in ipairs(editbox.MisspelledHighlightPool) do
			highlight:Hide()
		end
	end
end

local function HideVisualHighlights(editbox)
	HideWordHighlights(editbox)
	if editbox.MisspelledCaretFrame then
		editbox.MisspelledCaretFrame:Hide()
	end
end

local function GetVisibleCaret(editbox, fontSize)
	local frame = editbox.MisspelledCaretFrame
	local caret = editbox.MisspelledVisibleCaret
	if not frame or not caret then
		-- Put the fallback in a separate, mouse-disabled sibling frame. It is not a
		-- region of the EditBox itself, so it cannot replace native caret drawing or
		-- capture drag selection. The only visible region is this two-pixel bar.
		local parent = editbox:GetParent() or UIParent
		frame = CreateFrame("Frame", nil, parent)
		frame:SetAllPoints(editbox)
		if frame.SetFrameStrata and editbox.GetFrameStrata then
			frame:SetFrameStrata(editbox:GetFrameStrata())
		end
		if frame.SetFrameLevel and editbox.GetFrameLevel then
			frame:SetFrameLevel(editbox:GetFrameLevel() + 10)
		end
		frame:EnableMouse(false)
		caret = frame:CreateTexture(nil, "OVERLAY", nil, 7)
		caret:SetColorTexture(1, 1, 1, 1)
		editbox.MisspelledCaretFrame = frame
		editbox.MisspelledVisibleCaret = caret
	end

	caret:SetSize(2, (fontSize or 14) + 2)
	return frame, caret
end

function Misspelled:UpdateVisualCaret(editbox)
	if MisspelledForeverDB and MisspelledForeverDB.HideCaretOverlay then
		if editbox.MisspelledCaretFrame then
			editbox.MisspelledCaretFrame:Hide()
		end
		return
	end

	local hasFocus = not editbox.HasFocus or editbox:HasFocus()
	if not editbox.IsShown or not editbox:IsShown() or not hasFocus then
		if editbox.MisspelledCaretFrame then
			editbox.MisspelledCaretFrame:Hide()
		end
		return
	end

	if not editbox.MisspelledMeasure then
		local measure = editbox:CreateFontString(nil, "OVERLAY")
		measure:Hide()
		editbox.MisspelledMeasure = measure
	end

	local measure = editbox.MisspelledMeasure
	local font, size, flags = editbox:GetFont()
	if font and size then
		measure:SetFont(font, size, flags)
	end
	local text = editbox:GetText() or ""
	local cursorPosition = editbox.GetCursorPosition and editbox:GetCursorPosition() or #text
	-- Forever restores its native caret when the player moves back through the
	-- draft. Showing our fallback there would produce two adjacent carets. The
	-- fallback is needed only at the live typing position at the end, where this
	-- client was observed not to draw the native caret.
	if cursorPosition < #text then
		if editbox.MisspelledCaretFrame then
			editbox.MisspelledCaretFrame:Hide()
		end
		return
	end
	local leftInset, rightInset = editbox:GetTextInsets()
	leftInset = leftInset or 0
	rightInset = rightInset or 0
	measure:SetText(text)
	local textWidth = measure:GetStringWidth()
	local visibleWidth = math.max(0, editbox:GetWidth() - leftInset - rightInset)
	local scrollOffset = math.max(0, textWidth - visibleWidth)
	measure:SetText(string_sub(text, 1, cursorPosition or 0))
	local caretX = leftInset + measure:GetStringWidth() - scrollOffset
	caretX = math.max(leftInset, math.min(editbox:GetWidth() - rightInset, caretX))

	local frame, caret = GetVisibleCaret(editbox, size)
	caret:ClearAllPoints()
	caret:SetPoint("LEFT", editbox, "LEFT", caretX, 0)
	frame:Show()
	caret:Show()
end

function Misspelled:RefreshVisualCarets()
	if not self.ObservedEditBoxes then
		return
	end
	for editbox in pairs(self.ObservedEditBoxes) do
		self.ObservedEditBoxVisualState[editbox] = nil
		self:UpdateVisualCaret(editbox)
	end
end

local function GetMatchingUnderline(editbox, index)
	editbox.MisspelledHighlightPool = editbox.MisspelledHighlightPool or {}
	local highlight = editbox.MisspelledHighlightPool[index]
	if not highlight then
		-- Never repaint the glyphs. A FontString above the edit box can obscure
		-- Blizzard's selection/caret feedback, and Prat's differently positioned
		-- channel-coloured glyphs can bleed around it. A Texture region has no
		-- mouse scripts, so this underline cannot capture drag selection.
		highlight = editbox:CreateTexture(nil, "OVERLAY", nil, 6)
		editbox.MisspelledHighlightPool[index] = highlight
	end
	if highlight.SetDrawLayer then
		highlight:SetDrawLayer("OVERLAY", 6)
	end
	return highlight
end

-- Paint misspelled words over the edit box without ever changing its text.
-- This keeps the familiar blue highlighting while avoiding colour codes and
-- Enter-key hooks that can taint protected slash commands on Forever.
function Misspelled:UpdateVisualHighlights(editbox)
	HideWordHighlights(editbox)

	local text = editbox:GetText() or ""
	if text == "" or IsSlashCommand(text) then
		return
	end

	local locations = WordLocations[editbox:GetName()]
	if not locations then
		return
	end

	if not editbox.MisspelledMeasure then
		local measure = editbox:CreateFontString(nil, "OVERLAY")
		measure:Hide()
		editbox.MisspelledMeasure = measure
	end

	local measure = editbox.MisspelledMeasure
	local font, size, flags = editbox:GetFont()
	if font and size then
		measure:SetFont(font, size, flags)
	end

	local leftInset, rightInset = editbox:GetTextInsets()
	leftInset = leftInset or 0
	rightInset = rightInset or 0
	measure:SetText(text)
	local textWidth = measure:GetStringWidth()
	local visibleWidth = math.max(0, editbox:GetWidth() - leftInset - rightInset)
	-- Forever does not expose the edit box's live horizontal scroll offset. Once
	-- a draft is wider than the visible box, guessing that offset can paint a
	-- highlight over the wrong word. Keep spelling and right-click corrections
	-- active, but leave the entire visual line to Blizzard until the draft fits.
	if textWidth > visibleWidth then
		return
	end
	local shown = 0

	for _, location in ipairs(locations) do
		local cached = WordCache[location.Word]
		if cached and cached.Correct == false then
			local prefix = string_sub(text, 1, location.StartPos - 1)
			local word = string_sub(text, location.StartPos, location.EndPos)
			measure:SetText(prefix)
			local prefixWidth = measure:GetStringWidth()
			measure:SetText(word)
			local wordWidth = measure:GetStringWidth()
			local x = leftInset + prefixWidth

			if x + wordWidth > leftInset and x < editbox:GetWidth() - rightInset then
				shown = shown + 1
				local highlight = GetMatchingUnderline(editbox, shown)
				local r, g, b = GetHighlightColor()
				highlight:ClearAllPoints()
				highlight:SetPoint("LEFT", editbox, "LEFT", x, -math.max(2, (size or 12) / 2))
				highlight:SetSize(math.max(1, wordWidth), 2)
				highlight:SetColorTexture(r, g, b, 1)
				highlight:Show()
			end
		end
	end
end

function Misspelled:RefreshVisualHighlights()
	for editboxName in pairs(WordLocations) do
		local editbox = _G[editboxName]
		if editbox and editbox.GetText then
			self:UpdateVisualHighlights(editbox)
		end
	end
end

function Misspelled:SetHighlightColor(r, g, b)
	MisspelledForeverDB.HighlightColorR = ClampColor(r, DEFAULT_HIGHLIGHT_R)
	MisspelledForeverDB.HighlightColorG = ClampColor(g, DEFAULT_HIGHLIGHT_G)
	MisspelledForeverDB.HighlightColorB = ClampColor(b, DEFAULT_HIGHLIGHT_B)
	self:RefreshVisualHighlights()
end

function Misspelled:GUILD_ROSTER_UPDATE()
	Misspelled:LoadGuildAndFriendRoster()
end

function Misspelled:ADDON_LOADED(event, addonName)
	if event == "ADDON_LOADED" and addonName == "WIM" then
		WIM.RegisterWidgetTrigger("msg_box", "whisper,chat,w2w", "OnEscapePressed", Misspelled.EditBox_OnEscapePressed)
		WIM.RegisterWidgetTrigger("msg_box", "whisper,chat,w2w", "OnEnterPressed", Misspelled.EditBox_OnEnterPressed)
		WIM.RegisterWidgetTrigger("msg_box", "whisper,chat,w2w", "OnTextChanged", Misspelled.EditBox_OnTextChanged)
		--WIM.RegisterWidgetTrigger("msg_box", "whisper,chat,w2w", "OnMouseUp", Misspelled.EditBox_OnMouseUp)


		--Before a chat message is sent, remove any highlighting that Misspelled might have added.
		--The Wow client will disconnect if you attempt to send a colored chat message.

		--If available use the WIM API: Wim.RegisterPreSendFilterText

		--WIM sends its chat messages via the API ChatThrottleLib,
		--ChatThrottleLib hooks the default SendChatMessage api, many times, before Misspelled can.
		--ChatThrottleLib is used in many addons, that potentially load before Misspelled.
		--So we have to hook ChatThrottleLib just to be safe.


		if(WIM.RegisterPreSendFilterText) then -- avoid error if WIM not up to date.
			WIM.RegisterPreSendFilterText(function(text)
											return Misspelled:RemoveHighlighting(text)
										  end)
		else
			if(ChatThrottleLib and Misspelled_CTL_hookedversion < ChatThrottleLib.version) then
				Misspelled_Saved_CTL_SendChatMessage=ChatThrottleLib.SendChatMessage

				function ChatThrottleLib:SendChatMessage(prio, prefix, text, ...)
					text = Misspelled:RemoveHighlighting(text)
					--print("Misspelled Hooked ChatThrottleLib_SendChatMessaged called")
					return Misspelled_Saved_CTL_SendChatMessage(ChatThrottleLib, prio, prefix, text, ...)
				end
				Misspelled_CTL_hookedversion=ChatThrottleLib.version
			end
		end
	end
end

--Patch 3.5 Hook ChatFrame.lua ChatEdit_ActivateChat(editBox)
function Misspelled:ChatEdit_ActivateChat(editBox)
	-- SecureHook handlers run after Blizzard's protected function and must never
	-- call the original again. Installing new script hooks during combat can also
	-- taint protected chat activation, so defer any late edit-box discovery until
	-- the next out-of-combat activation. The startup scan wires normal chat boxes.
	if InCombatLockdown and InCombatLockdown() then
		return
	end

	Misspelled:TrackEditBox(editBox)
end

function Misspelled:ChatFrameUtil_ActivateChat(first, second)
	if InCombatLockdown and InCombatLockdown() then
		return
	end

	local editBox = first
	if editBox == ChatFrameUtil then
		editBox = second
	end
	if editBox and editBox.GetText then
		self:TrackEditBox(editBox)
	end
end

--Before a chat message is sent, remove any highlighting that Misspelled might have added.
--The Wow client will disconnect if you attempt to send Hex code colored text in a chat message.
function Misspelled.SendChatMessage(message, chatType, languageID, target, ...)
	local cleanedMessage = Misspelled:RemoveHighlighting(message)

	--On DEBUG only
	--Misspelled:AddToInspector(cleanedMessage, "Misspelled:SendChatMessage - gotMessage")
	
	--self.hooks[C_ChatInfo]["SendChatMessage"](cleanedMessage, chatType, languageID, target, ...)
	if UseCChatInfoSend then
		Misspelled.hooks[C_ChatInfo]["SendChatMessage"](cleanedMessage, chatType, languageID, target, ...)
	else
		Misspelled.hooks["SendChatMessage"](cleanedMessage, chatType, languageID, target, ...)
	end
end

-- Rebuild the overlay and its word positions from the current draft on every edit.
function Misspelled.EditBox_OnTextChanged(editbox)
	local text = editbox:GetText()
	if text == "" or IsSlashCommand(text) then
		WordLocations[editbox:GetName()] = {}
		Misspelled:UpdateVisualHighlights(editbox)
		if text == "" and WordCacheCount > WordCacheCountMax then
			WordCache = {}
			WordCacheCount = 0
		end
		return
	end

	if not GuildRosterCalled then
		if IsInGuild() then
			C_GuildInfo.GuildRoster()
		else
			Misspelled:LoadGuildAndFriendRoster()
		end
		GuildRosterCalled = true
	end

	-- Wait for a delimiter before marking the word being typed at the end.
	Misspelled:SpellCheckChat(editbox, editbox:GetCursorPosition() == #text)
end

function Misspelled.EditBox_OnEscapePressed(editbox)
	RightClickedWord = nil
	WordLocations[editbox:GetName()] = {}
	HideVisualHighlights(editbox)
end

function Misspelled.EditBox_OnEnterPressed(editbox)
	RightClickedWord = nil
	WordLocations[editbox:GetName()] = {}
	local text = editbox:GetText()

	-- Do not touch slash commands. Rewriting a /target command here taints the
	-- protected targeting action that Blizzard runs immediately afterwards.
	if IsSlashCommand(text) then
		return
	end

	--before message is sent, remove and misspelled highlighting
	local cleanedChatMessage = Misspelled:RemoveHighlighting(text)
	WordLocations[editbox:GetName()] = {}
	if cleanedChatMessage ~= text then
		editbox:SetText(cleanedChatMessage)
	end
end


--Return a string where misspelled words are highlighted
--If this string is a slash command "/", don't perform any highlighting
--We should keep track of the current edit cursor position,
--so we can report it's new position after highlighting.
function Misspelled:SpellCheckChat(editbox, skipTrailingWord)
	local editboxText = editbox:GetText()

	if #editboxText < 2 or IsSlashCommand(editboxText) then
		WordLocations[editbox:GetName()] = {}
		Misspelled:UpdateVisualHighlights(editbox)
		return
	end

	-- Inspect the plain text only. Never inject colour codes into Blizzard's
	-- command edit box; doing so requires an unsafe Enter pre-hook to remove them.
	WordLocations[editbox:GetName()] = {}
	Misspelled:CheckLine(editboxText, editbox, skipTrailingWord)

	Misspelled:UpdateVisualHighlights(editbox)
end



--Finds all words in the input text string, ignoring any Wow hyperlinks or textures.
--These links or textures will be replaced with a sequence of # characters, the same length of the color+link,
--so the contents of these are not spellchecked.
--
--Next populate the table, WordLocations, storing the following info. on each word:
--	WordLocations[x] = {["word"] = word, ["StartPos"] = matchPosStart, ["EndPos"] = matchPosEnd}
--		x == Ordinal position of the word in the text string
--
--Next check each word to see we need to cache spell check info for the word.
--Words with numbers or words in all upper case are ignored.
--Store in the WordCache table whether the word is spell correctly, along with the
--any misspelled replacement suggestions.
--
--Trim the WordCache table if it's grown very large
function Misspelled:CheckLine(text, editbox, skipTrailingWord)
	--Reset the info on where each word is located
	WordLocations[editbox:GetName()] = {}

	if text == nil then return end
	if #text == 0 then return end

	--Find if there are any WoW UI escape sequences on this line, and replace them with # chars, 
	--so they don't match as words in the next stage of parsing and get ignored for spellchecking.
	--ref: https://warcraft.wiki.gg/wiki/UI_escape_sequences
	-- |cn[^:]+:.*|r          -- Global Colors text (new in 11.1.5 - |cncolorname:text|r)
	-- |cnIQ%d:.*|r           -- Item Quality Colors (new in 11.1.5 - |cnIQn:text|r
	-- |[Cc]%x-|H.+|h.+|h|r   -- Hex color coded text with links (format: |cffxxxxxx|Htype:payload|h[text]|h|r ) https://warcraft.wiki.gg/wiki/Hyperlinks
	-- |cn[^:]+:|H.+|h.+h|r   -- Global Colors / Custom item color links (new in 11.1.5 - |cncolorname:text|r) https://warcraft.wiki.gg/wiki/UI_escape_sequences#:~:text=back%20to%20white-,Global%20Colors,-%7Ccncolorname%3A
	-- |H.*|h                 -- Links
	-- |T.*|t                 -- Textures
	-- |A.*|a                 -- Texture Atlas
	-- {.-}                   -- Raid target icons
	-- |n                     -- newline character
	local newText = text
	-- newText = string_gsub(newText, "(|[Cc]%x-|H.-|h.-|h|r)", function(x) return string_rep("#", #x) end)
	-- newText = string_gsub(newText, "(|H.*|h)", function(x) return string_rep("#", #x) end)
	-- newText = string_gsub(newText, "(|T.*|t)", function(x) return string_rep("#", #x) end)
	-- newText = string_gsub(newText, "({.-})", function(x) return string_rep("#", #x) end)
	-- newText = string_gsub(newText, "(|n)", function(x) return string_rep("#", #x) end)

	local WowTextMarkupEscapes = {
		["(|cn[^:]+:.-|r)"] = "#",        -- Global Colors text
		["(|cnIQ%d:.-|r)"] = "#",         -- Item Quality Colors text
		["(|[Cc]%x-|H.-|h.-|h|r)"] = "#", -- Hex color coded text with optional colored links
		["(|H.-|h)"] = "#",               -- Links
		["(|T.-|t)"] = "#",               -- Textures
		["(|A.-|a)"] = "#",               -- Texture Atlas
		["({.-})"] = "#",                 -- Raid target icons
		["(|n)"] = "#"                    -- Newline character
	}

	for k, v in pairs(WowTextMarkupEscapes) do
        newText = string_gsub(newText, k, function(x) return string_rep(v, #x) end)
    end

	--March through the text, finding the words, record there start & end positions, and spell check status
	local patt = "[A-Za-z0-9_'À-ÿœæŒÆ]+"
	local matchPosStart
	local matchPosEnd

	matchPosStart, matchPosEnd = string_find(newText, patt)

	local x = 0
	local word
	local correct
	while matchPosStart ~= nil do
		if skipTrailingWord and matchPosEnd == #text then
			break
		end
		word = string_sub(newText, matchPosStart, matchPosEnd)
		-- Lua patterns operate on bytes. A pasted multi-byte punctuation mark
		-- (for example a curly apostrophe) can therefore make the legacy Latin
		-- character class return a slice beginning on a UTF-8 continuation byte.
		-- Never pass such a broken slice into the dictionary's UTF-8 affix code.
		local validUtf8Word = string.utf8len == nil or pcall(string.utf8len, word)

		--ignore all uppercase words
		if validUtf8Word and word ~= string_upper(word) then
			--ignore words with numbers in them
			if string_match(word, "[%d]") == nil then
				x = x + 1
				WordLocations[editbox:GetName()][x] = {["Word"] = word, ["StartPos"] = matchPosStart, ["EndPos"] = matchPosEnd}

				if WordCache[word] == nil then
					correct = false

					--Ignore words in all upper case
					if word == string_upper(word) then
						correct = true
					end

					--See if the dictionary contains the word
					if correct == false then
						correct = WordDict:Contains(word)
					end

					--Try the lower case version of the word
					if correct == false then
						correct = WordDict:Contains(string_lower(word))
					end

					--Cache the results
					WordCache[word] = {["Correct"] = correct} --, ["Suggestions"] = {}}
					WordCacheCount = WordCacheCount + 1
					--Changed to delay searching for suggestions until someone right-clicks on a misspelled word.
					--Adding UTF8 support slows the suggestion generation.
--~ 					if correct == false then
--~ 						local suggestions = {}
--~ 						suggestions = WordDict:Suggest(word)
--~ 						if #suggestions > 0 then
--~ 							WordCache[word].Suggestions = suggestions
--~ 						end
--~ 					end
				end
			end
		end

		matchPosStart, matchPosEnd = string_find(newText, patt, matchPosEnd+1)
	end
end



--Return a string where the highlighting has been removed from any misspelled words,
--with the goal to not change or destroy any other UI escaped sequences present in the chat message,
--such as colored text, Wow itemLinks or textures. 
--(https://warcraft.wiki.gg/wiki/UI_escape_sequences & http://www.wowwiki.com/ItemLink)
--
--Misspelled word highlighting is added with a Hex color coded UI escape sequence: |cff7dc6fbMisspelledtext|r
--The chat message text may contain other UI escaped sequences such at item links.
--The chat message text could also contain one or more pipe characters ||, complicating parsing.
--
-- Note: Lua's standard regular expression library has limitations compared to some other regex engines.
-- It does not support features like negative lookahead assertions ((?!...)),
-- which are typically used to assert that a sequence is not present.
-- Therefore, a single Lua regular expression cannot directly say "match everything until |r, but fail if |h is encountered before that".
--
--Potential refactor: 
-- 1) Use a regular expression to match any block starting with |cff7dc6fb and ending with |r, capturing everything in between.
--    regex capture: |c%x-(.-)|r
-- 2) Check the captures text to ensure it does not contain the sequence |h.
--
--It's possible that a recent edit has started to destroy the color tags, either at the
--beginning or end of a highlighted misspelled word.
--Attempt to detect this and remove any dangling colored text tags.
function Misspelled:RemoveHighlighting(text, ...)
	-- \124 is the ASCII code for the pipe '|' character.
	--Misspelled:AddToInspector(string_gsub(text, "\124", "\124\124"), "RemoveHighlighting-input")
	--Blizzard uses string.gsub(textString, "[|]", "||"), in the /dump source code 
	
	local cleanedChatMessage
	local newText = text

	--Track the number of characters removed from the left side of the current cursor position.
	local cPos
	if ... ~= nil then
		cPos = ...
	else
		cPos = 0
	end

	local itemLinks = {}
	local itemLink
	local itemLinkNum = 1

	local patt, matchPosStart, matchPosEnd
	local tokenSize
	local tempToken
	local tempText
	local charsRemoved  --Tracks the chars removed from the left of the cursor

	--Try and match Global Colors text. (|cncolorname:text|r)
	--Use a non-greedy match character (-) in the match pattern rather than a greed match character (*)
	patt = "(|cn[^:]+:.-|r)"
	matchPosStart, matchPosEnd = string_find(newText, patt)

	while matchPosStart ~= nil do
		--Store the itemlink and it's relative position so it can be replaced latter
		itemLink = string_sub(newText, matchPosStart, matchPosEnd)
		itemLinks[itemLinkNum] = itemLink

		tokenSize = #itemLink
		tempToken = "{<<" .. tostring(itemLinkNum)
		tempToken = tempToken .. string_rep(">", tokenSize - #tempToken - 1) .. "}"

		--Replace this itemlink with a temporary placeholder code
		newText = string_gsub(newText, patt, tempToken, 1)

		itemLinkNum = itemLinkNum + 1
		matchPosStart, matchPosEnd = string_find(newText, patt)
	end

	--Try and match (IQn) Item Quality Colors text. (|cnIQn:text|r)
	--Use a non-greedy match character (-) in the match pattern rather than a greed match character (*)
	patt = "(|cnIQ%d:.-|r)"
	matchPosStart, matchPosEnd = string_find(newText, patt)

	while matchPosStart ~= nil do
		--Store the itemlink and it's relative position so it can be replaced latter
		itemLink = string_sub(newText, matchPosStart, matchPosEnd)
		itemLinks[itemLinkNum] = itemLink

		tokenSize = #itemLink
		tempToken = "{<<" .. tostring(itemLinkNum)
		tempToken = tempToken .. string_rep(">", tokenSize - #tempToken - 1) .. "}"

		--Replace this itemlink with a temporary placeholder code
		newText = string_gsub(newText, patt, tempToken, 1)

		itemLinkNum = itemLinkNum + 1
		matchPosStart, matchPosEnd = string_find(newText, patt)
	end

	--Try and match Hex code colored Item links.  The Addon GHI (Gryphonheart Items) colors links with a capitol C, non-standard.
	patt = "|[Cc]%x+|H.-|h.-|h|r"
	matchPosStart, matchPosEnd = string_find(newText, patt)

	while matchPosStart ~= nil do
		--Store the itemlink and it's relative position so it can be replaced latter
		itemLink = string_sub(newText, matchPosStart, matchPosEnd)
		itemLinks[itemLinkNum] = itemLink

		tokenSize = #itemLink
		tempToken = "{<<" .. tostring(itemLinkNum)
		tempToken = tempToken .. string_rep(">", tokenSize - #tempToken - 1) .. "}"

		--Replace this itemlink with a temporary placeholder code
		newText = string_gsub(newText, patt, tempToken, 1)

		itemLinkNum = itemLinkNum + 1
		matchPosStart, matchPosEnd = string_find(newText, patt)
	end

	--Try to match, non-colored Item Links
	patt = "|H.-|h"
	matchPosStart, matchPosEnd = string_find(newText, patt)

	while matchPosStart ~= nil do
		--Store the itemlink and it's relative position so it can be replaced latter
		itemLink = string_sub(newText, matchPosStart, matchPosEnd)
		itemLinks[itemLinkNum] = itemLink

		tokenSize = #itemLink
		tempToken = "{<<" .. tostring(itemLinkNum)
		tempToken = tempToken .. string_rep(">", tokenSize - #tempToken - 1) .. "}"

		--Replace this itemlink with a temporary placeholder code
		newText = string_gsub(newText, patt, tempToken, 1)

		itemLinkNum = itemLinkNum + 1
		matchPosStart, matchPosEnd = string_find(newText, patt)
	end

	--Try to match and textures links.  (i.e. Raid targets and there used when chatting with a GM)
	patt = "|T.-|t"
	matchPosStart, matchPosEnd = string_find(newText, patt)

	while matchPosStart ~= nil do
		--Store the itemlink and it's relative position so it can be replaced latter
		itemLink = string_sub(newText, matchPosStart, matchPosEnd)
		itemLinks[itemLinkNum] = itemLink

		tokenSize = #itemLink
		tempToken = "{<<" .. tostring(itemLinkNum)
		tempToken = tempToken .. string_rep(">", tokenSize - #tempToken - 1) .. "}"

		--Replace this itemlink with a temporary placeholder code
		newText = string_gsub(newText, patt, tempToken, 1)

		itemLinkNum = itemLinkNum + 1
		matchPosStart, matchPosEnd = string_find(newText, patt)
	end


	--Remove the highlighting from any misspelled words.
	--i.e. When the beginning SPELLED_WRONG_HIGHLIGHT Hex coded color tag and ending |r tag wrap text.
	--Adjust the cursor position as needed.
	patt = SPELLED_WRONG_HIGHLIGHT .. "(.-)|r"

	matchPosStart, matchPosEnd = string_find(newText, patt)

	Misspelled:AddToInspector({_patt=string_gsub(patt,"[|]","||"),_newText=string_gsub(newText,"[|]","||"),_matchPosStart=matchPosStart,_matchPosEnd=matchPosEnd},"RemoveHighlighting string.find misspelled highlighting")

	while matchPosStart ~= nil do
		--strings.gsub(input, pattern, replaceText, n=limit the number of substations to be made)
		tempText = string_gsub(newText, patt, "%1", 1)
		--tempText = string_gsub(newText, patt, function(x) return x end, 1)

		if #newText - #tempText ~= 0 then
			charsRemoved = 0
			--If the cursor was to the right of the start, subtract the num of deleted chars from the cursor position
			if cPos >= matchPosStart then
				charsRemoved = (#newText - #tempText)
			end
			--If the cursor was to the left of the end color tag and to the right of the start, add 2
			if cPos >= matchPosStart and cPos < matchPosEnd then
				charsRemoved = charsRemoved - 2
			end
			cPos = cPos - charsRemoved
		end
		newText = tempText

		matchPosStart, matchPosEnd = string_find(newText, patt)
	end

	--Remove any remaining orphaned beginning color tags.
	patt = "|[Cc]%x%x%x%x%x%x%x%x"
	matchPosStart, matchPosEnd = string_find(newText, patt)
	while matchPosStart ~= nil do
		tempText = string_gsub(newText, patt, "", 1)

		if #newText - #tempText ~= 0 then
			--If the cursor was to the right of the start, subtract the num of deleted chars from the cursor position
			if cPos >= matchPosStart then
				cPos = cPos - (#newText - #tempText)
			end
		end
		newText = tempText

		matchPosStart, matchPosEnd = string_find(newText, patt)
	end

	--Remove any remaining orphaned ending color tags.
	patt = "|r"
	matchPosStart, matchPosEnd = string_find(newText, patt)
	while matchPosStart ~= nil do
		tempText = string_gsub(newText, patt, "", 1)

		if #newText - #tempText ~= 0 then
			--If the cursor was to the right of the start, subtract the num of deleted chars from the cursor position
			if cPos >= matchPosStart then
				cPos = cPos - (#newText - #tempText)
			end
		end
		newText = tempText

		matchPosStart, matchPosEnd = string_find(newText, patt)
	end

	--Replace back the escape sequences extracted
	if #itemLinks > 0 then
		for i,val in ipairs(itemLinks) do
			newText = string_gsub(newText, "{<<" .. tostring(i) .. ">-}", val)
		end
	end


	--If by chance the tracked cursor position went negative, set it to 0
	if cPos < 0 then
		cPos = 0
	end

	
	cleanedChatMessage = newText
	--cPos should never be > #newText, unless there's some unfound error above
	return cleanedChatMessage, cPos
end

function Misspelled:TestRemoveHighlighting()
	local testMessage
	local checkMessage
	local cleanedMessage
	local newCPos
	local testResult

	--Test 1
	testID = "1"
	testMessage = "Apple"
	checkMessage= "Apple"
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
    Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)
	
	--Test2 - Misspelled highlighted word: Applez
	testID = "2"
	testMessage = "|cff7dc6fbApplez|r"
	checkMessage= "Applez"
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
    Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)
	
	--Test3 - Misspelled highlighted word: Applez good.
	testID = "3"
	testMessage = "|cff7dc6fbApplez|r good."
	checkMessage= "Applez good."
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
    Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)

	--Test4 - Correctly spelled word [Link] correctly spelled word
	testID = "4"
	testMessage = "Test |cff71d5ff|Hspell:2061:0|h[Flash Heal]|h|r good."
	checkMessage= "Test |cff71d5ff|Hspell:2061:0|h[Flash Heal]|h|r good."
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
	Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)

	--Test5 - Correctly spelled word [Spell Link] incorrectly spelled word
	testID = "5"
	testMessage = "Test |cff71d5ff|Hspell:2061:0|h[Flash Heal]|h|r |cff7dc6fbbadd|r."
	checkMessage= "Test |cff71d5ff|Hspell:2061:0|h[Flash Heal]|h|r badd."
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
	Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)

	--Test6 - Correctly spelled word [Item link]
	testID = "6"
	testMessage = "Off-hand: |cffa335ee|Hitem:222566::::::::80:258::13:1:3524:6:40:2249:38:8:45:211296:46:226024:47:222584:48:224072:::::|h[Vagabond's Torch |A:Professions-ChatIcon-Quality-Tier5:17:17::1|a]|h|r"
	checkMessage= "Off-hand: |cffa335ee|Hitem:222566::::::::80:258::13:1:3524:6:40:2249:38:8:45:211296:46:226024:47:222584:48:224072:::::|h[Vagabond's Torch |A:Professions-ChatIcon-Quality-Tier5:17:17::1|a]|h|r"
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
	Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)
	
	--Test7 - Correctly spelled word [Hex colored Item link] incorrectly spelled word.
	testID = "7"
	testMessage = "Off-hand: |cffa335ee|Hitem:222566::::::::80:258::13:1:3524:6:40:2249:38:8:45:211296:46:226024:47:222584:48:224072:::::|h[Vagabond's Torch |A:Professions-ChatIcon-Quality-Tier5:17:17::1|a]|h|r |cff7dc6fbbadd|r."
	checkMessage= "Off-hand: |cffa335ee|Hitem:222566::::::::80:258::13:1:3524:6:40:2249:38:8:45:211296:46:226024:47:222584:48:224072:::::|h[Vagabond's Torch |A:Professions-ChatIcon-Quality-Tier5:17:17::1|a]|h|r badd."
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
	Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)

	--Test8 - Correctly spelled word [cnIQ#: colored Item link]
	testID = "8"
	testMessage  = "test: |cnIQ2:|Hitem:225566::::::::80:258:::::::::|h[Warped Wing]|h|r"
	checkMessage = "test: |cnIQ2:|Hitem:225566::::::::80:258:::::::::|h[Warped Wing]|h|r"
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
	Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)

	--Test9 - Correctly spelled word [cnIQ#: colored Item link] incorrectly spelled word.
	testID = "9"
	testMessage  = "test: |cnIQ2:|Hitem:225566::::::::80:258:::::::::|h[Warped Wing]|h|r |cff7dc6fbbadd|r."
	checkMessage = "test: |cnIQ2:|Hitem:225566::::::::80:258:::::::::|h[Warped Wing]|h|r badd."
	cleanedMessage, newCPos = Misspelled:RemoveHighlighting(testMessage, string_len(testMessage))

	local testResults_table = {
		_testMessage = string_gsub(testMessage,"[|]","||"),
		_checkMessage = string_gsub(checkMessage,"[|]","||"),
		_cleanedMessage = string_gsub(cleanedMessage,"[|]","||"),
		_CPos = string_len(testMessage),
		_newCPos = newCPos
	}

	if cleanedMessage == checkMessage then testResult = "passed" else testResult = "failed" end
	Misspelled:AddToInspector(testResults_table,"Test ".. testResult .. ": RemoveHighlighting "..testID)
end

-------------------------------------------------------------------------
--
-- Routines for the right click misspelled suggestions popup.
--
-------------------------------------------------------------------------
local function GetWordLocationUnderMouse(editbox, locations, text)
	if not _G.GetCursorPosition or not editbox.GetLeft or not editbox.GetEffectiveScale then
		return nil
	end

	local mouseX = _G.GetCursorPosition()
	local left = editbox:GetLeft()
	local scale = editbox:GetEffectiveScale()
	if not mouseX or not left or not scale or scale <= 0 then
		return nil
	end

	local measure = editbox.MisspelledMeasure
	if not measure then
		measure = editbox:CreateFontString(nil, "OVERLAY")
		measure:Hide()
		editbox.MisspelledMeasure = measure
	end
	local font, size, flags = editbox:GetFont()
	if font and size then
		measure:SetFont(font, size, flags)
	end

	local leftInset, rightInset = editbox:GetTextInsets()
	leftInset = leftInset or 0
	rightInset = rightInset or 0
	measure:SetText(text)
	local textWidth = measure:GetStringWidth()
	local visibleWidth = math.max(0, editbox:GetWidth() - leftInset - rightInset)
	local scrollOffset = math.max(0, textWidth - visibleWidth)
	local textX = (mouseX / scale) - left - leftInset + scrollOffset
	if textX < 0 then
		return nil
	end

	for _, location in ipairs(locations) do
		measure:SetText(string_sub(text, 1, location.StartPos - 1))
		local wordStartX = measure:GetStringWidth()
		measure:SetText(string_sub(text, location.StartPos, location.EndPos))
		local wordEndX = wordStartX + measure:GetStringWidth()
		if textX >= wordStartX and textX <= wordEndX then
			return location
		end
	end
	return nil
end

function Misspelled:OnMouseUp(editbox, button)
	if button == "RightButton" then
		-- Normal typing deliberately leaves the unfinished trailing word unchecked
		-- until a delimiter is entered. A right-click is an explicit request to
		-- inspect that word, so rebuild the word map without skipping it first.
		-- This keeps the non-mutating overlay behaviour while allowing corrections
		-- immediately, even when the draft does not end in a space or punctuation.
		Misspelled:SpellCheckChat(editbox, false)
		CloseDropDownMenus()

		-- Prefer the actual mouse position. Forever does not consistently move an
		-- edit box's text cursor when it is right-clicked, so cursor-only lookup can
		-- inspect the end of the draft instead of the word the player clicked.
		local pos = editbox:GetCursorPosition()
		local text = editbox:GetText() or ""
		-- A right-click does not always move Forever's chat cursor. If the draft
		-- ends in spaces, the cursor therefore sits just beyond the word the player
		-- is trying to correct. Walk back across those delimiters to that word.
		while pos > 0 and string_match(string_sub(text, pos, pos), "%s") do
			pos = pos - 1
		end
		local locations = WordLocations[editbox:GetName()]
		if locations ~= nil then
			local clickedLocation = GetWordLocationUnderMouse(editbox, locations, text)
			if not clickedLocation then
				for _, location in ipairs(locations) do
					if pos >= location.StartPos - 1 and pos <= location.EndPos then
						clickedLocation = location
						break
					end
				end
			end

			if clickedLocation then
				local w = clickedLocation
				local cached = WordCache[w.Word]
				if cached and cached.Correct == false then
						--If not cached, lookup Suggestions for the misspelled word
						if cached.Suggestions == nil then
							cached.Suggestions = WordDict:Suggest(w.Word)
						end

						RightClickedWord = w.Word
						RightClickedWordStartPos = w.StartPos
						RightClickedWordEndPos = w.EndPos

						RightClickedEditBox = editbox

						if MisspelledSuggestions_DropDown.SetScale then
							MisspelledSuggestions_DropDown:SetScale(1.25)
						end
						ToggleDropDownMenu(1, nil, MisspelledSuggestions_DropDown, "cursor")
				else
					RightClickedWord = nil
				end
			end
		end

		--Show where the user right clicked.
		--print("cursor position:" , ChatFrameEditBox:GetCursorPosition())

	end
end

function MisspelledSuggestions_InitializeDropDown(level)
	if RightClickedWord == nil then return end
	if #RightClickedWord == 0 then return end

	do
	  local info = UIDropDownMenu_CreateInfo()
	info.text = L["Suggestions for:"] .. " " .. RightClickedWord
	info.isTitle = 1
	info.notClickable = 1
	info.notCheckable = true
	UIDropDownMenu_AddButton(info)
	end

	--Add suggestions to the DropDown
	for i, s in ipairs(WordCache[RightClickedWord].Suggestions) do
		do
			local info = UIDropDownMenu_CreateInfo()
                --Line below causes a this == nil error in 4.0.  Looks like it's not needed.
		--info.owner = this:GetParent()

		--If the misspelled word's first
		info.text = s.Word

		--If this suggestion is either a guild member or friend append a note.
		if Misspelled:IsGuildMember(s.Word) == true then
			info.text = info.text .. " " .. L["(Guild)"]
		else
			if Misspelled:IsFriend(s.Word) == true then
				info.text = info.text .. " " .. L["(Friend)"]
			end
		end

		info.isTitle = nil
		info.notCheckable = true
		info.value = s.Word
		info.func = function() SuggestionsFrame_Click(s.Word, RightClickedEditBox) end
		--Add the above info to the options menu as clickable item
		UIDropDownMenu_AddButton(info)
		end
	end

	do
		--Add a non-clickable separator
		local info = UIDropDownMenu_CreateInfo()
	--info.owner = this:GetParent()
	info.text = ""
	info.isTitle = nil
	info.value = ""
	info.notClickable = 1
	info.notCheckable = true
	UIDropDownMenu_AddButton(info)
	end

	do
		local info = UIDropDownMenu_CreateInfo()
	--info.owner = this:GetParent()
	info.text = L["Ignore All"]
	info.isTitle = nil
	info.value = RightClickedWord
	info.func = function() SuggestionsFrame_Click("###IgnoreAll", RightClickedEditBox) end
	info.notClickable = nil
	info.notCheckable = true
	UIDropDownMenu_AddButton(info)
	end

	do
		local info = UIDropDownMenu_CreateInfo()
	--info.owner = this:GetParent()
	info.text = L["Add to Dictionary"]
	info.isTitle = nil
	info.value = RightClickedWord
	info.func = function() SuggestionsFrame_Click("###AddToDictionary", RightClickedEditBox) end
	info.notClickable = nil
	info.notCheckable = true
	UIDropDownMenu_AddButton(info)
	end

	do
		local info = UIDropDownMenu_CreateInfo()
	--info.owner = this:GetParent()
	info.text = L["Cancel"]
	info.isTitle = nil
	info.value = nil
	info.notClickable = nil
	info.notCheckable = true
	UIDropDownMenu_AddButton(info)
	end
end

function MisspelledSuggestions_DropDownOnLoad(self)
	UIDropDownMenu_Initialize(self, MisspelledSuggestions_InitializeDropDown, "MENU")
end

function SuggestionsFrame_Click(value, editbox)
	--value will equal the suggestion word clicked,
	--or a "special" tag, for the 'Ignore' and 'Add to Dictionary' functions

	--print("Suggestion Clicked: ", value)

	local newText = editbox:GetText()
	local newCursorPos = nil

	local isCapitalizedRightClickedWord = false

	--Check if the local (global) var RightClickedWord is populated with a non nil value
	-- A suggestion menu can outlive the draft it was opened for.
	if not RightClickedWord or editbox ~= RightClickedEditBox or IsSlashCommand(newText)
		or string_sub(newText, RightClickedWordStartPos, RightClickedWordEndPos) ~= RightClickedWord then
		return
	end

	if string_sub(RightClickedWord, 1, 1) == string_upper(string_sub(RightClickedWord, 1, 1)) then
		isCapitalizedRightClickedWord = true
	end

	if value == "###IgnoreAll" then
		--Add this word to the WordCache so it will be ignored as misspelled until you reload
		--print("Ignore:", RightClickedWord)
		WordCache[RightClickedWord].Correct = true
		WordCache[RightClickedWord].Suggestions = {}

		newCursorPos = RightClickedWordEndPos

	elseif value == "###AddToDictionary" then
		-- Add this word to the user dictionary
		--print("Add to UserDict", RightClickedWord)
		Misspelled:AddToUserDict(RightClickedWord)
		WordCache[RightClickedWord].Correct = true
		WordCache[RightClickedWord].Suggestions = {}

		newCursorPos = RightClickedWordEndPos

	else
		--replace this word with the selected suggestion.
		--Remove the misspelled highlighting in the process.
		--
		--If the misspelled word was capitalized, capitalize the replacement.
		if isCapitalizedRightClickedWord == true then
			value = string_upper(string_sub(value, 1, 1)) .. string_sub(value, 2)
		end
		newText = string_sub(newText, 1, RightClickedWordStartPos - 1) .. value .. string_sub(newText, RightClickedWordEndPos + 1)

		--save the cursor position just after the corrected word, so we can set it later
		newCursorPos = RightClickedWordStartPos + #value - 1

		--Note: if the replacement word is a different length, then the WordLocations will be messed up.
	end

	editbox:SetText(newText)

	--printable = gsub(newText, "\124", "\124\124")  --\124 == "|"
    --print("New ChatText:", printable)

	--If we replaced a word, with a suggestion, move the cursor to the end of the new word.
	if newCursorPos ~= nil then
		--Check if the character to the right of the cursor is a space.  If so adjust the cursor to the right by 1 char.
		if #newText > newCursorPos then
			if string_sub(newText, newCursorPos + 1, newCursorPos + 1) == " " then
				newCursorPos = newCursorPos + 1
			end
		end

		editbox:SetCursorPosition(newCursorPos)
	end
	Misspelled:SpellCheckChat(editbox)

	RightClickedWord = nil
end
-----------------------------------------------------
-- End: Right click Suggestions popup
-----------------------------------------------------



-------------------------------------------------------------------------
--
-- Routines for dealing with the user dictionary
--
-------------------------------------------------------------------------

--Load the words saved in the Users dictionary into the baseWords table.
--In r18 we changed the in memory format used to store the baseWords, affixCode and PhoneticCode,
--Saved a ton of memory not using a sub-table per baseWord.
--If necessary convert the user dictionary storage to match the newer format.
function Misspelled:LoadUserDict()
	if MisspelledForeverDB == nil then
		MisspelledForeverDB = {UserDict = {}}
	end

	local affixKeys, pCode
	if MisspelledForeverDB.UserDict ~= nil then
		for k, v in pairs(MisspelledForeverDB.UserDict) do
			--If needed convert the user dictionary format to the, post r18 format.
			if type(v) == "table" then
				affixKeys = v[1]
				pCode = v[2]
				if affixKeys == nil then affixKeys = "" end
				if pCode == nil then pCode = "" end
				v = affixKeys .. "/" .. pCode
				MisspelledForeverDB.UserDict[k] = v
			end

			if WordDict.baseWords[k] == nil then
				WordDict.baseWords[k] = v
			end
		end
	end
end


--Add a new word to the users dictionary, and the currently loaded baseWords table.
--Store both the word and it's phonetic code.
function Misspelled:AddToUserDict(word)
	if word == nil then return end
	if #word == 0 then return end

	if MisspelledForeverDB.UserDict == nil then
		MisspelledForeverDB.UserDict = {}
	end
	--Add the new word to the UserDict saved variable
	local pcode = WordDict:PhoneticCode(word)
	MisspelledForeverDB.UserDict[word] = "/" .. pcode

	--And add it to the currently loaded dictionary
	WordDict.baseWords[word] = "/" .. pcode

	--Fixup the WordCache
	WordCache[word].Correct = true
	WordCache[word].Suggestions = {}
end


local Misspelled_Words_To_Delete = {}

function Misspelled:EditUserDict()
	local gui = AceGUI

	local f = AceGUI:Create("Window")
	f:SetCallback("OnClose",function(widget, event) AceGUI:Release(widget) end )
	f:SetLayout("Flow")
	f:SetWidth(300)
	f:SetHeight(490)
	f:SetTitle(DISPLAY_NAME .. " - " .. L["User Dictionary"])
	f:ReleaseChildren()
	f:PauseLayout()


	Misspelled_Words_To_Delete = {}

	local i = gui:Create("InlineGroup")
	i:SetLayout("List")
	i:SetFullWidth(true)
	i:SetHeight(370)
	i:SetTitle(L["Select words to remove:"])
	f:AddChild(i)

	local scroll = AceGUI:Create("ScrollFrame")
	scroll:SetLayout("Flow")
	scroll:SetFullWidth(true)
	scroll:SetHeight(370)
	i:AddChild(scroll)

	local delButton = AceGUI:Create("Button")
	delButton:SetText("Delete")
	delButton:SetCallback("OnClick", function()
		PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
		--Delete selected words from the user dictionary
		Misspelled:print(DISPLAY_NAME .. ": " .. L["Removing the following words from the user dictionary"])
		for k,v in pairs(Misspelled_Words_To_Delete) do
			Misspelled:print(" - " .. k)
			MisspelledForeverDB.UserDict[k] = nil

			--Remove the word from the, in memory dictionary
			WordDict.baseWords[k] = nil
		end

		--Clear the word cache
		WordCache = {}
		WordCacheCount = 0

		delButton:SetDisabled(true)
		f:Hide()
	end )
	delButton:SetDisabled(true)

	f:AddChild(delButton)

	--Check if the UserDict exist.  If not initialize it, creating a blank user dictionary.
	if MisspelledForeverDB == nil then
		MisspelledForeverDB = {UserDict = {}}
	end
	if MisspelledForeverDB.UserDict == nil then
		MisspelledForeverDB.UserDict = {}
	end

	for k, v in pairs(MisspelledForeverDB.UserDict) do
		local x = AceGUI:Create("InteractiveLabel")
		x:SetHighlight(.3,.3,.3,.5  )
		x:SetFullWidth(true)
		x:SetText(k)

		x:SetCallback("OnClick", function (widget, event, text)
			--print("Clicked: " .. widget.label:GetText())

			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			--Check if item is selected or not
			local r,g,b,a = widget.label:GetTextColor()

			if b == 0 then
				--Selected, process an unselect
				widget:SetColor(1,1,1,1)
				Misspelled_Words_To_Delete[widget.label:GetText()] = nil
				local x = 0
				for k,v in pairs(Misspelled_Words_To_Delete) do
					x = x + 1
				end

				if x == 0 then
					delButton:SetDisabled(true)
				else
					delButton:SetDisabled(false)
				end
			else	--Unselected, process a select
				widget:SetColor(1,.2,0,1)
				Misspelled_Words_To_Delete[widget.label:GetText()] = 1
				delButton:SetDisabled(false)
			end
		end )

		scroll:AddChild(x)
	end


	f:ResumeLayout()
	f:DoLayout()
	f:Show()
end

-------------------------------------------------------------------------
-- End: Routines for dealing with the user dictionary
-------------------------------------------------------------------------



-------------------------------------------------------------------------
--
-- Load Guild and Friend Roster Routine
--
-------------------------------------------------------------------------

--Load the player's guild members and friends, as valid words into the
--loaded dictionary.
function Misspelled:LoadGuildAndFriendRoster()

	local numFriends, f --FriendInfo (https://warcraft.wiki.gg/wiki/API_C_FriendList.GetFriendInfo)
	local pcode

	--print("Misspelled: Friends names and guild members loading...")

	--First check your friends list
	if C_FriendList.GetNumFriends ~= nil then
		numFriends = C_FriendList.GetNumFriends()
		if numFriends > 0 then
			for i = 1, numFriends do
				f = C_FriendList.GetFriendInfoByIndex(i)
				if f ~= nil then
					if #f.name > 0 then
						if WordDict:Contains(f.name) == false then
							--Look up the phonetic code for this friend name
							if WordDict.soundslike == WordDict.Const.SoundslikeAlgorithms.PHONETIC then
								pcode = WordDict:PhoneticCode(f.name)
							elseif WordDict.soundslike == WordDict.Const.SoundslikeAlgorithms.GENERIC then
								pcode = WordDict:GenericSoundsLike(f.name)
							else
								pcode = ""
							end
							--Add the friend name to the loaded dictionary
							WordDict.baseWords[f.name] = "/" .. pcode
						end
					end
				end
			end
		end
	end

	-- Guild members are valid words.
	local numTotalInGuild, guildMemberName
	if GetNumGuildMembers() ~= 0 then
		numTotalInGuild = GetNumGuildMembers()
		if ( numTotalInGuild > 0 ) then
			for i=1, numTotalInGuild do
				guildMemberName = GetGuildRosterInfo(i);
				if guildMemberName ~= nil then
					if #guildMemberName ~= 0 then
						if WordDict:Contains(guildMemberName) == false then
							--Look up the phonetic code for this guild member name
							if WordDict.soundslike == WordDict.Const.SoundslikeAlgorithms.PHONETIC then
								pcode = WordDict:PhoneticCode(guildMemberName)
							elseif WordDict.soundslike == WordDict.Const.SoundslikeAlgorithms.GENERIC then
								pcode = WordDict:GenericSoundsLike(guildMemberName)
							else
								pcode = ""
							end
							--Add the guild member to the loaded dictionary
							WordDict.baseWords[guildMemberName] = "/" .. pcode
						end
					end
				end
			end
		end
		--print("Misspelled: Guild Members Loaded")
		Misspelled:UnregisterEvent("GUILD_ROSTER_UPDATE")
	end
end

-------------------------------------------------------------------------
-- End: Load Guild and Friend Roster Routine
-------------------------------------------------------------------------

--[[ Interface Options Window ]]--
function Misspelled:CreateInterfaceOptions()
	local cfgFrame = CreateFrame("FRAME", nil, UIParent)
	cfgFrame.name = DISPLAY_NAME
	self.SettingsPanel = cfgFrame

	local cfgFrameHeader = cfgFrame:CreateFontString("OVERLAY", nil, "GameFontNormalLarge")
	cfgFrameHeader:SetPoint("TOPLEFT", 15, -15)
	cfgFrameHeader:SetText(DISPLAY_NAME .. " " .. self.Version)

	local cfgHighlightLabel = cfgFrame:CreateFontString("OVERLAY", nil, "GameFontNormal")
	cfgHighlightLabel:SetPoint("TOPLEFT", 280, -40)
	cfgHighlightLabel:SetText("Misspelling highlight colour")

	local cfgHighlightSwatch = CreateFrame("Button", nil, cfgFrame)
	cfgHighlightSwatch:SetPoint("TOPLEFT", 280, -65)
	cfgHighlightSwatch:SetSize(22, 22)
	cfgHighlightSwatch.colour = cfgHighlightSwatch:CreateTexture(nil, "ARTWORK")
	cfgHighlightSwatch.colour:SetPoint("TOPLEFT", 2, -2)
	cfgHighlightSwatch.colour:SetPoint("BOTTOMRIGHT", -2, 2)
	cfgHighlightSwatch.border = cfgHighlightSwatch:CreateTexture(nil, "OVERLAY")
	cfgHighlightSwatch.border:SetAllPoints()
	cfgHighlightSwatch.border:SetColorTexture(0.8, 0.8, 0.8, 1)
	cfgHighlightSwatch.colour:SetDrawLayer("OVERLAY", 1)

	local cfgChooseHighlight = CreateFrame("Button", nil, cfgFrame, "UIPanelButtonTemplate")
	cfgChooseHighlight:SetPoint("LEFT", cfgHighlightSwatch, "RIGHT", 10, 0)
	cfgChooseHighlight:SetSize(120, 22)
	cfgChooseHighlight:SetText("Choose colour...")

	local cfgHighlightHex = CreateFrame("EditBox", nil, cfgFrame, "InputBoxTemplate")
	cfgHighlightHex:SetPoint("TOPLEFT", 295, -98)
	cfgHighlightHex:SetSize(90, 24)
	cfgHighlightHex:SetAutoFocus(false)
	cfgHighlightHex:SetMaxLetters(9)

	local cfgHighlightHexLabel = cfgFrame:CreateFontString("OVERLAY", nil, "GameFontNormalSmall")
	cfgHighlightHexLabel:SetPoint("RIGHT", cfgHighlightHex, "LEFT", -6, 0)
	cfgHighlightHexLabel:SetText("Hex (optional)")

	local function RefreshHighlightControls()
		local r, g, b = GetHighlightColor()
		cfgHighlightSwatch.colour:SetColorTexture(r, g, b, 1)
		cfgHighlightHex:SetText(GetHighlightHex())
	end

	local function OpenHighlightColourPicker()
		local oldR, oldG, oldB = GetHighlightColor()
		local function ApplyPickerColour()
			local r, g, b = ColorPickerFrame:GetColorRGB()
			Misspelled:SetHighlightColor(r, g, b)
			RefreshHighlightControls()
		end
		local function CancelPickerColour()
			Misspelled:SetHighlightColor(oldR, oldG, oldB)
			RefreshHighlightControls()
		end

		ColorPickerFrame:Hide()
		ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
		ColorPickerFrame:SetFrameLevel(cfgFrame:GetFrameLevel() + 10)
		ColorPickerFrame:SetClampedToScreen(true)
		if ColorPickerFrame.SetupColorPickerAndShow then
			ColorPickerFrame:SetupColorPickerAndShow({
				r = oldR,
				g = oldG,
				b = oldB,
				hasOpacity = false,
				swatchFunc = ApplyPickerColour,
				cancelFunc = CancelPickerColour,
			})
		else
			ColorPickerFrame.func = ApplyPickerColour
			ColorPickerFrame.hasOpacity = false
			ColorPickerFrame.opacityFunc = nil
			ColorPickerFrame.cancelFunc = CancelPickerColour
			ColorPickerFrame:SetColorRGB(oldR, oldG, oldB)
			ColorPickerFrame:Show()
		end
	end

	cfgHighlightSwatch:SetScript("OnClick", OpenHighlightColourPicker)
	cfgChooseHighlight:SetScript("OnClick", OpenHighlightColourPicker)
	cfgHighlightSwatch:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Choose highlight colour")
		GameTooltip:AddLine("Opens WoW's colour palette.", 1, 1, 1)
		GameTooltip:Show()
	end)
	cfgHighlightSwatch:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	local function ApplyHighlightHex()
		local r, g, b = ParseHighlightHex(cfgHighlightHex:GetText())
		if r then
			Misspelled:SetHighlightColor(r, g, b)
		else
			UIErrorsFrame:AddMessage("Enter a six-digit colour, for example #7DC6FB.", 1, 0.2, 0.2)
		end
		RefreshHighlightControls()
		cfgHighlightHex:ClearFocus()
	end

	cfgHighlightHex:SetScript("OnEnterPressed", ApplyHighlightHex)
	cfgHighlightHex:SetScript("OnEscapePressed", function(self)
		RefreshHighlightControls()
		self:ClearFocus()
	end)

	local cfgApplyHighlight = CreateFrame("Button", nil, cfgFrame, "UIPanelButtonTemplate")
	cfgApplyHighlight:SetPoint("LEFT", cfgHighlightHex, "RIGHT", 8, 0)
	cfgApplyHighlight:SetSize(58, 22)
	cfgApplyHighlight:SetText("Apply")
	cfgApplyHighlight:SetScript("OnClick", ApplyHighlightHex)

	local cfgResetHighlight = CreateFrame("Button", nil, cfgFrame, "UIPanelButtonTemplate")
	cfgResetHighlight:SetPoint("TOPLEFT", 280, -130)
	cfgResetHighlight:SetSize(160, 22)
	cfgResetHighlight:SetText("Reset highlight colour")
	cfgResetHighlight:SetScript("OnClick", function()
		Misspelled:SetHighlightColor(DEFAULT_HIGHLIGHT_R, DEFAULT_HIGHLIGHT_G, DEFAULT_HIGHLIGHT_B)
		RefreshHighlightControls()
	end)

	RefreshHighlightControls()

	local cfgHideCaret = CreateFrame("CHECKBUTTON", "MisspelledForever_cfgHideCaret", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	cfgHideCaret:SetPoint("TOPLEFT", 280, -170)
	MisspelledForever_cfgHideCaretText:SetText("Hide Misspelled caret overlay")
	cfgHideCaret:SetChecked(MisspelledForeverDB.HideCaretOverlay)
	cfgHideCaret:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end
		MisspelledForeverDB.HideCaretOverlay = self:GetChecked() and true or false
		Misspelled:RefreshVisualCarets()
	end)

	local cfgHideCaretHelp = cfgFrame:CreateFontString("OVERLAY", nil, "GameFontNormalSmall")
	cfgHideCaretHelp:SetPoint("TOPLEFT", 305, -194)
	cfgHideCaretHelp:SetWidth(260)
	cfgHideCaretHelp:SetJustifyH("LEFT")
	cfgHideCaretHelp:SetText("Use WoW's own chat cursor without Misspelled's fallback vertical bar.")

	local cfgFrameReloadTip = cfgFrame:CreateFontString("OVERLAY", nil, "GameFontNormal")
	cfgFrameReloadTip:SetPoint("TOPLEFT", 20, -310)
	cfgFrameReloadTip:SetText(L["Note: reload the game UI to load a different selected dictionary"])

	local cfgAutoSelectDict = CreateFrame("CHECKBUTTON", "Misspelled_cfgAutoSelectDict", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgAutoSelectDict:SetPoint("TOPLEFT", 20, -40)
	Misspelled_cfgAutoSelectDictText:SetText(L["Auto Select Dictionary to Load"])
	Misspelled_cfgAutoSelectDict:SetChecked(MisspelledForeverDB.AutoSelectDictionary )
	Misspelled_cfgAutoSelectDict:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end
		MisspelledForeverDB.AutoSelectDictionary  = not MisspelledForeverDB.AutoSelectDictionary
		--Toggle the sub options
		if MisspelledForeverDB.AutoSelectDictionary == true then
			Misspelled_cfgDictdeDE:Disable()
			Misspelled_cfgDictenGB:Disable()
			Misspelled_cfgDictenUS:Disable()
			Misspelled_cfgDictesES:Disable()
			Misspelled_cfgDictfrFR:Disable()
			Misspelled_cfgDictruRU:Disable()
			Misspelled_cfgDictitIT:Disable()
		else
			Misspelled_cfgDictdeDE:Enable()
			Misspelled_cfgDictenGB:Enable()
			Misspelled_cfgDictenUS:Enable()
			Misspelled_cfgDictesES:Enable()
			Misspelled_cfgDictfrFR:Enable()
			Misspelled_cfgDictruRU:Enable()
			Misspelled_cfgDictitIT:Enable()
			if MisspelledForeverDB.LoadDictionary == nil or #MisspelledForeverDB.LoadDictionary == 0 then
				MisspelledForeverDB.LoadDictionary = "enGB"
				Misspelled_cfgDictenGB:SetChecked(true)
			end
		end
	end)

	local cfgDictdeDE = CreateFrame("CHECKBUTTON", "Misspelled_cfgDictdeDE", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgDictdeDE:SetPoint("TOPLEFT", 40, -64)
	Misspelled_cfgDictdeDEText:SetText("deDE")
	Misspelled_cfgDictdeDE:SetChecked(MisspelledForeverDB.LoadDictionary == "deDE")
	Misspelled_cfgDictdeDE:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			MisspelledForeverDB.LoadDictionary = "deDE"
			Misspelled_cfgDictenGB:SetChecked(false)
			Misspelled_cfgDictenUS:SetChecked(false)
			Misspelled_cfgDictesES:SetChecked(false)
			Misspelled_cfgDictfrFR:SetChecked(false)
			Misspelled_cfgDictruRU:SetChecked(false)
			Misspelled_cfgDictitIT:SetChecked(false)
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end
	end)

	local cfgDictenGB = CreateFrame("CHECKBUTTON", "Misspelled_cfgDictenGB", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgDictenGB:SetPoint("TOPLEFT", 40, -88)
	Misspelled_cfgDictenGBText:SetText("enGB")
	Misspelled_cfgDictenGB:SetChecked(MisspelledForeverDB.LoadDictionary == "enGB")
	Misspelled_cfgDictenGB:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			MisspelledForeverDB.LoadDictionary = "enGB"
			Misspelled_cfgDictdeDE:SetChecked(false)
			Misspelled_cfgDictenUS:SetChecked(false)
			Misspelled_cfgDictesES:SetChecked(false)
			Misspelled_cfgDictfrFR:SetChecked(false)
			Misspelled_cfgDictruRU:SetChecked(false)
			Misspelled_cfgDictitIT:SetChecked(false)
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end
	end)

	local cfgDictenUS = CreateFrame("CHECKBUTTON", "Misspelled_cfgDictenUS", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgDictenUS:SetPoint("TOPLEFT", 40, -112)
	Misspelled_cfgDictenUSText:SetText("enUS")
	Misspelled_cfgDictenUS:SetChecked(MisspelledForeverDB.LoadDictionary == "enUS")
	Misspelled_cfgDictenUS:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			MisspelledForeverDB.LoadDictionary = "enUS"
			Misspelled_cfgDictdeDE:SetChecked(false)
			Misspelled_cfgDictenGB:SetChecked(false)
			Misspelled_cfgDictesES:SetChecked(false)
			Misspelled_cfgDictfrFR:SetChecked(false)
			Misspelled_cfgDictruRU:SetChecked(false)
			Misspelled_cfgDictitIT:SetChecked(false)
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end
	end)

	local cfgDictesES = CreateFrame("CHECKBUTTON", "Misspelled_cfgDictesES", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgDictesES:SetPoint("TOPLEFT", 40, -136)
	Misspelled_cfgDictesESText:SetText("esES")
	Misspelled_cfgDictesES:SetChecked(MisspelledForeverDB.LoadDictionary == "esES")
	Misspelled_cfgDictesES:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			MisspelledForeverDB.LoadDictionary = "esES"
			Misspelled_cfgDictdeDE:SetChecked(false)
			Misspelled_cfgDictenGB:SetChecked(false)
			Misspelled_cfgDictenUS:SetChecked(false)
			Misspelled_cfgDictfrFR:SetChecked(false)
			Misspelled_cfgDictruRU:SetChecked(false)
			Misspelled_cfgDictitIT:SetChecked(false)
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end

	end)

	local cfgDictfrFR = CreateFrame("CHECKBUTTON", "Misspelled_cfgDictfrFR", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgDictfrFR:SetPoint("TOPLEFT", 40, -160)
	Misspelled_cfgDictfrFRText:SetText("frFR")
	Misspelled_cfgDictfrFR:SetChecked(MisspelledForeverDB.LoadDictionary == "frFR")
	Misspelled_cfgDictfrFR:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			MisspelledForeverDB.LoadDictionary = "frFR"
			Misspelled_cfgDictdeDE:SetChecked(false)
			Misspelled_cfgDictenGB:SetChecked(false)
			Misspelled_cfgDictenUS:SetChecked(false)
			Misspelled_cfgDictesES:SetChecked(false)
			Misspelled_cfgDictruRU:SetChecked(false)
			Misspelled_cfgDictitIT:SetChecked(false)
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end

	end)

	local cfgDictruRU = CreateFrame("CHECKBUTTON", "Misspelled_cfgDictruRU", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgDictruRU:SetPoint("TOPLEFT", 40, -184)
	Misspelled_cfgDictruRUText:SetText("ruRU")
	Misspelled_cfgDictruRU:SetChecked(MisspelledForeverDB.LoadDictionary == "ruRU")
	Misspelled_cfgDictruRU:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			MisspelledForeverDB.LoadDictionary = "ruRU"
			Misspelled_cfgDictdeDE:SetChecked(false)
			Misspelled_cfgDictenGB:SetChecked(false)
			Misspelled_cfgDictenUS:SetChecked(false)
			Misspelled_cfgDictfrFR:SetChecked(false)
			Misspelled_cfgDictesES:SetChecked(false)
			Misspelled_cfgDictitIT:SetChecked(false)
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end

	end)

	local cfgDictitIT = CreateFrame("CHECKBUTTON", "Misspelled_cfgDictitIT", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	Misspelled_cfgDictitIT:SetPoint("TOPLEFT", 40, -208)
	Misspelled_cfgDictitITText:SetText("itIT")
	Misspelled_cfgDictitIT:SetChecked(MisspelledForeverDB.LoadDictionary == "itIT")
	Misspelled_cfgDictitIT:SetScript("OnClick", function(self)
		if self:GetChecked() then
			PlaySound(856) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			MisspelledForeverDB.LoadDictionary = "itIT"
			Misspelled_cfgDictdeDE:SetChecked(false)
			Misspelled_cfgDictenGB:SetChecked(false)
			Misspelled_cfgDictenUS:SetChecked(false)
			Misspelled_cfgDictfrFR:SetChecked(false)
			Misspelled_cfgDictesES:SetChecked(false)
			Misspelled_cfgDictruRU:SetChecked(false)
		else
			PlaySound(857) -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
		end

	end)

	--Edit User Dictionary Button
	local cfgEditUserDict = CreateFrame("Button", "EdutUserDictButton", cfgFrame, "UIPanelButtonTemplate")
	cfgEditUserDict:SetPoint("TOPLEFT", 20, -345)
        cfgEditUserDict:SetText(L["Edit User Dictionary..."])
	cfgEditUserDict:SetWidth(200)
	cfgEditUserDict:SetHeight(24)
	cfgEditUserDict:SetScript("OnClick", function(self)
		--PlaySound("igMainMenuOptionCheckBoxOn")
		Misspelled:EditUserDict()
	end)

	local cfgShowMinimap = CreateFrame("CHECKBUTTON", "MisspelledForever_cfgShowMinimap", cfgFrame, "InterfaceOptionsCheckButtonTemplate")
	cfgShowMinimap:SetPoint("TOPLEFT", 20, -246)
	MisspelledForever_cfgShowMinimapText:SetText("Show minimap button")
	cfgShowMinimap:SetChecked(MisspelledForeverDB.ShowMinimapButton)
	cfgShowMinimap:SetScript("OnClick", function(self)
		MisspelledForeverDB.ShowMinimapButton = self:GetChecked() and true or false
		Misspelled:UpdateMinimapButtonVisibility()
	end)

	local cfgResetMinimap = CreateFrame("Button", nil, cfgFrame, "UIPanelButtonTemplate")
	cfgResetMinimap:SetPoint("TOPLEFT", 40, -275)
	cfgResetMinimap:SetSize(160, 22)
	cfgResetMinimap:SetText("Reset minimap position")
	cfgResetMinimap:SetScript("OnClick", function()
		Misspelled:ResetMinimapButton()
	end)

	--set options on startup
	Misspelled_cfgDictdeDE:SetChecked(false)
	Misspelled_cfgDictenUS:SetChecked(false)
	Misspelled_cfgDictenGB:SetChecked(false)
	Misspelled_cfgDictesES:SetChecked(false)
	Misspelled_cfgDictfrFR:SetChecked(false)
	Misspelled_cfgDictruRU:SetChecked(false)
	Misspelled_cfgDictitIT:SetChecked(false)

	if MisspelledForeverDB.LoadDictionary == "deDE" then
		Misspelled_cfgDictdeDE:SetChecked(true)
	elseif MisspelledForeverDB.LoadDictionary == "enGB" then
		Misspelled_cfgDictenGB:SetChecked(true)
	elseif MisspelledForeverDB.LoadDictionary == "enUS" then
		Misspelled_cfgDictenUS:SetChecked(true)
	elseif MisspelledForeverDB.LoadDictionary == "esES" then
		Misspelled_cfgDictesES:SetChecked(true)
	elseif MisspelledForeverDB.LoadDictionary == "frFR" then
		Misspelled_cfgDictfrFR:SetChecked(true)
	elseif MisspelledForeverDB.LoadDictionary == "ruRU" then
		Misspelled_cfgDictruRU:SetChecked(true)
	elseif MisspelledForeverDB.LoadDictionary == "itIT" then
		Misspelled_cfgDictitIT:SetChecked(true)
	end

	if MisspelledForeverDB.AutoSelectDictionary == true then
			Misspelled_cfgDictdeDE:Disable()
			Misspelled_cfgDictenGB:Disable()
			Misspelled_cfgDictenUS:Disable()
			Misspelled_cfgDictesES:Disable()
			Misspelled_cfgDictfrFR:Disable()
			Misspelled_cfgDictruRU:Disable()
			Misspelled_cfgDictitIT:Disable()
	else
			Misspelled_cfgDictdeDE:Enable()
			Misspelled_cfgDictenGB:Enable()
			Misspelled_cfgDictenUS:Enable()
			Misspelled_cfgDictesES:Enable()
			Misspelled_cfgDictfrFR:Enable()
			Misspelled_cfgDictruRU:Enable()
			Misspelled_cfgDictitIT:Enable()
	end

	--Add options frame to the list of in-game addon options
	--Adding addon options changed in Wow 11.0
	if InterfaceOptions_AddCategory then -- Check for compatiability for older Wow clients.
		InterfaceOptions_AddCategory(cfgFrame)  -- For Wow clients < v11
	elseif Settings then -- For Wow clients > v11
		local category, layout = Settings.RegisterCanvasLayoutCategory(cfgFrame, cfgFrame.name)
		Settings.RegisterAddOnCategory(category)
		self.SettingsCategory = category
	end
end


-------------------------------------------------------------------------
--
-- Utility Routines
--
-------------------------------------------------------------------------

--Split a string, at patt delimiter, into a table
function Misspelled:split(str, patt)
	local vals = {}
	local valindex = 0
	local word = ""
	-- need to add a trailing separator to catch the last value.
	str = str .. patt
	for i = 1, string_len(str) do
		local cha = string_sub(str, i, i)
		if cha ~= patt then
			word = word .. cha
		else
			if word ~= nil then
				vals[valindex] = word
				valindex = valindex + 1
				word = ""
			else
				-- in case we get a line with no data.
				break
			end
		end

	end
	return vals
end

function Misspelled:tprint (t, indent, done)
  -- in case we run it standalone outside of the Wow client Lua env
  local Note = Note or print
  --local Tell = Tell or io.write

  -- show strings differently to distinguish them from numbers
  local function show (val)
    if type (val) == "string" then
      return '"' .. val .. '"'
    else
      return tostring(val)
    end -- if
  end -- show
  
  -- entry point here
  done = done or {}
  indent = indent or 0
  for key, value in pairs (t) do
    print(string_rep(" ", indent)) -- indent it
    if type (value) == "table" and not done [value] then
      done [value] = true
      Note (show (key), ":");
      Misspelled:tprint(value, indent + 2, done)
    else
      print(show (key), "=")
      print (show (value))
    end
  end
end

function Misspelled:print(...)
	SELECTED_DOCK_FRAME:AddMessage(...)
end

--Check your friends list to see if the string: name is on the friends list.
function Misspelled:IsFriend(name)
	local numFriends

	if C_FriendList.GetNumFriends ~= nil then
		numFriends = C_FriendList.GetNumFriends()
		if numFriends > 0 then
			for i = 1, numFriends do
				if name == C_FriendList.GetFriendInfoByIndex(i) then
					return true
				end
			end
		end
	end
	return false
end

--check the guild roster to see if the string: name, is a guild member.
function Misspelled:IsGuildMember(name)
	local numGuildMembers

	if IsInGuild() then
		numGuildMembers = GetNumGuildMembers(true);	-- true to include offline members
		if ( numGuildMembers > 0 ) then
			for i=1, numGuildMembers do
				if name == GetGuildRosterInfo(i) then
					return true
				end
			end
		end
	end

	return false
end
-------------------------------------------------------------------------
-- End: Utility Routines
-------------------------------------------------------------------------


--[[
--testing
require("bit")
require("WordDict")
--~ require("Dict\\Dic_en_US")
--~ Misspelled_DB = {}
--~ WordDict:Init()
--~ ChatFrameEditBox = {}
--~ function ChatFrameEditBox:GetText()
--~ 	return "Leatherworking"
--~ end
s = "Test |cffff91c8A|cffxxxxxxBSecondWord|r|r"
s2 = string.gsub(s, SPELLED_WRONG_HIGHLIGHT .. "(.-)|r", function(x) return x end)
print(s2)
---]]
