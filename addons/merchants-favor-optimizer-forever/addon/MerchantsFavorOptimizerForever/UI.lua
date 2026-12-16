local _, MFO = ...

local colors = {
  green = {0.2, 1, 0.2}, amber = {1, 0.72, 0.1}, red = {1, 0.25, 0.25},
}

local function makeButton(parent, text, width)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width, 24)
  button:SetText(text)
  return button
end

local function addSelectedTabStyle(button)
  button:SetNormalTexture("")
  button:SetPushedTexture("")
  button:SetDisabledTexture("")

  local base = button:CreateTexture(nil, "BACKGROUND", nil, 1)
  base:SetPoint("TOPLEFT", 2, -2)
  base:SetPoint("BOTTOMRIGHT", -2, 2)
  base:SetColorTexture(0.16, 0.16, 0.16, 0.96)
  button.baseFill = base

  local fill = button:CreateTexture(nil, "BACKGROUND", nil, 2)
  fill:SetPoint("TOPLEFT", 2, -2)
  fill:SetPoint("BOTTOMRIGHT", -2, 2)
  fill:SetColorTexture(0.58, 0.34, 0.03, 0.96)
  fill:Hide()
  button.selectedFill = fill

  button.selectedEdges = {}
  local top = button:CreateTexture(nil, "ARTWORK")
  top:SetPoint("TOPLEFT", 3, -2)
  top:SetPoint("TOPRIGHT", -3, -2)
  top:SetHeight(1)
  local bottom = button:CreateTexture(nil, "ARTWORK")
  bottom:SetPoint("BOTTOMLEFT", 3, 2)
  bottom:SetPoint("BOTTOMRIGHT", -3, 2)
  bottom:SetHeight(1)
  local left = button:CreateTexture(nil, "ARTWORK")
  left:SetPoint("TOPLEFT", 3, -2)
  left:SetPoint("BOTTOMLEFT", 3, 2)
  left:SetWidth(1)
  local right = button:CreateTexture(nil, "ARTWORK")
  right:SetPoint("TOPRIGHT", -3, -2)
  right:SetPoint("BOTTOMRIGHT", -3, 2)
  right:SetWidth(1)
  for _, edge in ipairs({top, bottom, left, right}) do
    edge:SetColorTexture(1, 0.76, 0.12, 0.68)
    table.insert(button.selectedEdges, edge)
  end


  local hover = button:CreateTexture(nil, "HIGHLIGHT")
  hover:SetPoint("TOPLEFT", 3, -3)
  hover:SetPoint("BOTTOMRIGHT", -3, 3)
  hover:SetColorTexture(1, 0.78, 0.18, 0.16)
end

local function setSelectedTab(button, selected)
  button:Enable()
  if selected then
    button.selectedFill:Show()
    for _, edge in ipairs(button.selectedEdges) do
      edge:SetColorTexture(1, 0.82, 0.20, 1)
    end
    local text = button:GetFontString()
    if text then text:SetTextColor(1, 1, 1) end
  else
    button.selectedFill:Hide()
    for _, edge in ipairs(button.selectedEdges) do
      edge:SetColorTexture(1, 0.76, 0.12, 0.68)
    end
    local text = button:GetFontString()
    if text then text:SetTextColor(1, 0.82, 0.18) end
  end
end

function MFO:CreateUI()
  if self.frame then return end
  local frame = CreateFrame("Frame", "MerchantsFavorOptimizerForeverFrame", UIParent, "PortraitFrameTemplate")
  frame:SetSize(470, 454)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetFrameLevel(100)
  frame:SetPoint("CENTER")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    MFO.draggingFrame = true
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    MFO.draggingFrame = false
    MFO:SaveFramePosition()
  end)
  frame:Hide()
  self.frame = frame

  if frame.TitleText then frame.TitleText:SetText("Merchant's Favor Optimizer: Forever") end
  if frame.TitleContainer and frame.TitleContainer.TitleText then
    frame.TitleContainer.TitleText:SetText("Merchant's Favor Optimizer: Forever")
  end
  if frame.portrait then frame.portrait:SetTexture("Interface\\Icons\\INV_Misc_Coin_01") end
  if frame.PortraitContainer and frame.PortraitContainer.portrait then
    frame.PortraitContainer.portrait:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
  end

  self.sectionButtons = {}
  for index, info in ipairs({{"crates", "Crates"}, {"writs", "Writs"}}) do
    local button = makeButton(frame, info[2], 212)
    if index == 1 then button:SetPoint("TOPLEFT", 18, -58)
    else button:SetPoint("LEFT", self.sectionButtons[index - 1], "RIGHT", 10, 0) end
    button.section = info[1]
    addSelectedTabStyle(button)
    button:SetScript("OnClick", function()
      if MFO:IsPurchasePending() then
        MFO:CancelPendingPurchase()
        MFO:Print("Unfinished Auction House step cancelled.")
      end
      MFO.db.view = info[1]
      MFO.purchaseCycle = 1
      MFO.activeBatchSize = 1
      MFO.purchaseSignature = nil
      MFO.selected = nil
      MFO:Refresh()
    end)
    self.sectionButtons[index] = button
  end

  local status = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  status:SetPoint("TOPLEFT", 18, -92)
  status:SetPoint("TOPRIGHT", -18, -92)
  status:SetJustifyH("LEFT")
  self.statusText = status

  local modes = {
    {"all", "Crate + materials"}, {"materials", "Missing materials"}, {"crate", "Crate only"},
  }
  self.modeButtons = {}
  for index, info in ipairs(modes) do
    local button = makeButton(frame, info[2], index == 1 and 142 or 138)
    if index == 1 then button:SetPoint("TOPLEFT", 16, -118)
    else button:SetPoint("LEFT", self.modeButtons[index - 1], "RIGHT", 4, 0) end
    button:SetScript("OnClick", function()
      MFO.db.mode = info[1]
      MFO.purchaseCycle = 1
      MFO.activeBatchSize = 1
      MFO.purchaseSignature = nil
      MFO:Refresh()
    end)
    button.mode = info[1]
    addSelectedTabStyle(button)
    self.modeButtons[index] = button
  end

  local card = CreateFrame("Frame", nil, frame)
  card:SetPoint("TOPLEFT", 18, -148)
  card:SetSize(434, 128)
  local cardFill = card:CreateTexture(nil, "BACKGROUND")
  cardFill:SetAllPoints()
  cardFill:SetColorTexture(0.08, 0.07, 0.05, 0.84)
  local cardBorder = card:CreateTexture(nil, "ARTWORK")
  cardBorder:SetPoint("TOPLEFT")
  cardBorder:SetPoint("TOPRIGHT")
  cardBorder:SetHeight(1)
  cardBorder:SetColorTexture(0.78, 0.58, 0.15, 0.85)

  local heading = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  heading:SetPoint("TOPLEFT", 10, -9)
  heading:SetText("Best crate + bundle")
  self.detailHeading = heading

  local crateText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  crateText:SetPoint("TOPLEFT", 10, -35)
  crateText:SetPoint("RIGHT", -10, 0)
  crateText:SetJustifyH("LEFT")
  self.crateText = crateText

  local materialText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  materialText:SetPoint("TOPLEFT", 10, -57)
  materialText:SetPoint("RIGHT", -10, 0)
  materialText:SetJustifyH("LEFT")
  self.materialText = materialText

  local totalText = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  totalText:SetPoint("TOPLEFT", 10, -84)
  totalText:SetWidth(200)
  totalText:SetJustifyH("LEFT")
  self.totalText = totalText

  local perText = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  perText:SetPoint("TOPLEFT", 220, -84)
  perText:SetPoint("RIGHT", -10, 0)
  perText:SetJustifyH("LEFT")
  self.perText = perText

  local ownershipText = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  ownershipText:SetPoint("TOPLEFT", 10, -106)
  ownershipText:SetPoint("RIGHT", -10, 0)
  ownershipText:SetJustifyH("LEFT")
  self.ownershipText = ownershipText

  local purchaseButton = makeButton(frame, "Buy next item", 434)
  purchaseButton:SetPoint("TOPLEFT", 18, -284)
  purchaseButton:SetScript("OnClick", function() MFO:BuyNextPurchase() end)
  self.purchaseButton = purchaseButton

  self.batchButtons = {}
  for index, batchSize in ipairs({5, 10, 15, 20}) do
    local batchButton = makeButton(frame, "Buy ×" .. batchSize, 104)
    if index == 1 then
      batchButton:SetPoint("TOPLEFT", 18, -314)
    else
      batchButton:SetPoint("LEFT", self.batchButtons[index - 1], "RIGHT", 6, 0)
    end
    batchButton:SetScript("OnClick", function() MFO:BuyBatchPurchase(batchSize) end)
    batchButton.batchSize = batchSize
    self.batchButtons[index] = batchButton
  end

  local openFiller = makeButton(frame, "Toggle compact crate filler", 434)
  openFiller:SetPoint("TOPLEFT", 18, -344)
  openFiller:SetScript("OnClick", function() MFO:ToggleCrateFiller() end)
  self.openFillerButton = openFiller

  local refresh = makeButton(frame, "Recalculate", 212)
  refresh:SetPoint("BOTTOMLEFT", 18, 42)
  refresh:SetScript("OnClick", function() MFO:ManualRecalculate() end)

  local scan = makeButton(frame, "Scan help", 212)
  scan:SetPoint("LEFT", refresh, "RIGHT", 10, 0)
  scan:SetScript("OnClick", function()
    if MFO:IsAutoScanEnabled() then
      MFO:Print("Auctionator autoscan is enabled. Open the Auction House and let its scan finish.")
    else
      MFO:Print("Open the Auction House and click Auctionator's Full Scan tab. This add-on will recalculate when its database updates.")
    end
  end)

  local note = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  note:SetPoint("BOTTOMLEFT", 20, 18)
  note:SetPoint("BOTTOMRIGHT", -20, 18)
  note:SetText("Open the exact item here, then press WoW's own Buy button. Success advances the bundle.")
  self.instructionText = note

  frame:SetScript("OnShow", function() MFO:AnchorFrame(); MFO:Refresh() end)
  self:CreateCrateFillerUI()
end

function MFO:CreateCrateFillerUI()
  if self.fillerFrame then return end
  local frame = CreateFrame("Button", "MerchantsFavorCrateFillerFrame", UIParent, "SecureActionButtonTemplate")
  frame:SetSize(48, 48)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetFrameLevel(100)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForClicks("AnyUp")
  frame:RegisterForDrag("RightButton")
  frame:SetAttribute("useOnKeyDown", false)
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  self.fillerFrame = frame
  local border = frame:CreateTexture(nil, "BACKGROUND")
  border:SetAllPoints()
  border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 4, -4)
  icon:SetPoint("BOTTOMRIGHT", -4, 4)
  icon:SetTexture("Interface\\Icons\\INV_Box_01")
  frame.icon = icon
  local highlight = frame:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetPoint("TOPLEFT", 4, -4)
  highlight:SetPoint("BOTTOMRIGHT", -4, 4)
  highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
  highlight:SetBlendMode("ADD")
  local count = frame:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
  count:SetPoint("BOTTOMRIGHT", -3, 3)
  count:SetText("0")
  frame.countText = count
  frame:SetScript("OnEnter", function(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText("Waylaid Crate Filler")
    GameTooltip:AddLine(button.helpText or "Checking bags…", 1, 1, 1, true)
    GameTooltip:AddLine("Left-click repeatedly to fill. Right-drag to move.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame:HookScript("PostClick", function()
    local target = MFO.fillerTarget
    if MFO.fillerNeedsCombine and target and target.bundle then
      local okay, reason = MFO:ConsolidateMaterial(target.bundle[1], target.bundle[2])
      if not okay and reason then MFO:Print(reason) end
    end
    C_Timer.After(0.15, function()
      if MFO.UpdateCrateFiller then MFO:UpdateCrateFiller(true) end
      if MFO.Refresh then MFO:Refresh(true) end
    end)
  end)
  self.fillButton = frame
  frame:SetScript("OnShow", function() MFO:UpdateCrateFiller() end)
end

function MFO:ShowCrateFiller()
  self:CreateCrateFillerUI()
  self.fillerFrame:Show()
  self:UpdateCrateFiller()
end

function MFO:ToggleCrateFiller()
  self:CreateCrateFillerUI()
  if self.fillerFrame:IsShown() then self.fillerFrame:Hide() else self:ShowCrateFiller() end
end

function MFO:AnchorFrame()
  if not self.frame then return end
  self.frame:ClearAllPoints()
  if self.db and self.db.frameManual
      and type(self.db.frameX) == "number" and type(self.db.frameY) == "number" then
    self.frame:SetPoint("CENTER", UIParent, "CENTER", self.db.frameX, self.db.frameY)
    return
  end
  local waylaid = _G.WaylaidCratesPanel
  if waylaid and waylaid:IsShown() then
    self.frame:SetPoint("TOPLEFT", waylaid, "TOPRIGHT", 12, 0)
  elseif AuctionHouseFrame and AuctionHouseFrame:IsShown() then
    self.frame:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 12, 0)
  elseif AuctionFrame and AuctionFrame:IsShown() then
    self.frame:SetPoint("TOPLEFT", AuctionFrame, "TOPRIGHT", 12, 0)
  else
    self.frame:SetPoint("CENTER")
  end
end

function MFO:SaveFramePosition()
  if not self.frame or not self.db then return end
  local frameX, frameY = self.frame:GetCenter()
  local parentX, parentY = UIParent:GetCenter()
  if not frameX or not frameY or not parentX or not parentY then return end
  self.db.frameX = frameX - parentX
  self.db.frameY = frameY - parentY
  self.db.frameManual = true
end

function MFO:ResetFramePosition()
  if not self.db then return end
  self.db.frameManual = false
  self.db.frameX = nil
  self.db.frameY = nil
  self:AnchorFrame()
end

function MFO:Refresh(silent)
  if not self.frame or not self.frame:IsShown() then return end
  self.statusGeneration = (self.statusGeneration or 0) + 1
  self:AnchorFrame()
  local status, color = self:PriceStatus()
  self.statusText:SetText(status)
  self.statusText:SetTextColor(unpack(colors[color] or colors.amber))
  for _, button in ipairs(self.sectionButtons or {}) do
    setSelectedTab(button, button.section == self.db.view)
  end
  local writView = self.db.view == "writs"
  for _, button in ipairs(self.modeButtons) do
    button:SetShown(not writView)
    setSelectedTab(button, button.mode == self.db.mode)
  end
  if self.openFillerButton then self.openFillerButton:SetShown(not writView) end
  if self.instructionText then
    self.instructionText:SetText(writView
      and "Each writ is a one-time quest. Switching tabs cancels an unfinished search; /mfo cancel does the same."
      or "Open the exact item here, then press WoW's own Buy button. Success advances the bundle.")
  end
  local keepSelection = self:IsPurchasePending() or (self.purchaseCycle or 1) > 1
  local lockedSelection = keepSelection and self.selected or nil
  local results, blocked
  if writView then results, blocked = self:RankWrits() else results, blocked = self:Rank(self.db.mode) end
  self.results = results
  self.blockedWrits = blocked
  self.selected = lockedSelection or results[1]
  self:RefreshDetail()
  if not silent and #results == 0 then
    self:Print(writView
      and "No eligible writ recommendation. Every priced writ may be completed, active, owned, already purchased, or missing Auctionator prices."
      or "No eligible recommendations. Run an Auctionator Full Scan or change mode.")
  end
end

function MFO:UpdateCrateFiller(manageVisibility)
  if not self.fillButton then return end
  local crate, ready, bundle, materialSlot = self:FindReadyCrate(self.fillTargetCrateID)
  self.fillerTarget = crate and {crate = crate, ready = ready, bundle = bundle, materialSlot = materialSlot} or nil
  self.fillerNeedsCombine = false
  local inCombat = InCombatLockdown and InCombatLockdown()
  if manageVisibility and not inCombat then
    self.fillerFrame:SetShown(crate and true or false)
  end
  if not crate then
    self.fillButton.countText:SetText("0")
    self.fillButton.icon:SetDesaturated(true)
    self.fillButton.helpText = "No fillable crate and matching materials found in your bags."
    self.fillButton:Disable()
    if not inCombat then
      self.fillButton:SetAttribute("type1", nil)
      self.fillButton:SetAttribute("item", nil)
      self.fillButton:SetAttribute("macrotext1", nil)
    end
    return
  end
  local materialName = bundle and self:ItemName(bundle[1]) or "material"
  local crateIcon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(crate.id)
    or GetItemIcon and GetItemIcon(crate.id)
  if crateIcon then self.fillButton.icon:SetTexture(crateIcon) end
  self.fillButton.icon:SetDesaturated(false)
  self.fillButton.countText:SetText(ready)
  if inCombat then
    self.fillButton.helpText = "Leave combat to fill Waylaid Crates."
    self.fillButton:Disable()
    return
  end
  if not materialSlot then
    self.fillerNeedsCombine = true
    self.fillButton.helpText = "Click once to combine split " .. materialName .. " stacks; then click again to fill."
    self.fillButton:SetAttribute("type1", nil)
    self.fillButton:SetAttribute("macrotext1", nil)
    self.fillButton:Enable()
    return
  end
  self.fillButton.helpText = crate.name .. ": click to fill with " .. materialName .. " x" .. bundle[2] .. "."
  self.fillButton:SetAttribute("type1", "macro")
  self.fillButton:SetAttribute("macrotext1", "/use item:" .. crate.id .. "\n/use " .. materialSlot.bag .. " " .. materialSlot.slot)
  self.fillButton:Enable()
end

function MFO:RecommendationSignature(result)
  if not result then return "none" end
  if self.db.view == "writs" then
    return table.concat({"writs", result.writ and result.writ.id or 0, result.totalCost or 0}, ":")
  end
  return table.concat({
    self.db.mode or "all",
    result.crate and result.crate.id or 0,
    result.bundle and result.bundle.itemID or 0,
    result.totalCost or 0,
  }, ":")
end

function MFO:ManualRecalculate()
  if not self:IsPurchasePending() then
    self.purchaseCycle = 1
    self.activeBatchSize = 1
    self.availabilityBatchSize = 1
    self.liveMaterialAvailability = {}
    self.materialAvailabilityApproval = nil
    self.purchaseSignature = nil
  end
  local before = self:RecommendationSignature(self.selected)
  self:Refresh(true)
  local changed = before ~= self:RecommendationSignature(self.selected)
  local generation = self.statusGeneration or 0
  local timeText = date and date("%H:%M") or "now"
  self.statusText:SetText(changed
    and ("Recalculated at " .. timeText .. " — recommendation updated")
    or ("Recalculated at " .. timeText .. " — still the best option"))
  self.statusText:SetTextColor(unpack(colors.green))
  if C_Timer and C_Timer.After then
    C_Timer.After(4, function()
      if MFO.frame and MFO.frame:IsShown() and MFO.statusGeneration == generation then
        MFO:Refresh(true)
      end
    end)
  end
end

function MFO:RefreshDetail()
  if self.db.view == "writs" then return self:RefreshWritDetail() end
  local result = self.selected
  if self.detailHeading then self.detailHeading:SetText("Best crate + bundle") end
  if not result then
    self.crateText:SetText("No priced recommendation available")
    self.materialText:SetText("Run an Auctionator Full Scan or change mode.")
    self.totalText:SetText("")
    self.perText:SetText("")
    self.ownershipText:SetText("Artisan crates remain excluded until their Favor rewards are verified.")
    self.purchaseButton:Disable()
    for _, button in ipairs(self.batchButtons or {}) do button:Disable() end
    return
  end
  local itemName = self:ItemName(result.bundle.itemID)
  local itemNameReady = self:ItemNameReady(result.bundle.itemID)
  local materialCount = self.db.mode == "materials" and result.bundle.missing or result.bundle.needed
  local signature = self.db.mode .. ":" .. result.crate.id .. ":" .. result.bundle.itemID
  if self.purchaseSignature ~= signature then
    self.purchaseSignature = signature
    self.purchaseCycle = 1
  end
  self.crateText:SetText("|cffffd100Crate:|r Waylaid Crate: " .. result.crate.name)
  self.materialText:SetText("|cffffd100Materials:|r " .. itemName .. " x" .. materialCount)
  self.totalText:SetText("Total: |cffffffff" .. self:Money(result.totalCost) .. "|r")
  self.perText:SetText("Per Favor: |cffffffff" .. self:Money(math.floor(result.costPerFavor + 0.5)) .. "|r")
  self.ownershipText:SetText(string.format("%d Favor • materials owned %s • coin return %s",
    result.crate.favor, self:OwnershipText(result.bundle.itemID, result.bundle.needed), self:Money(result.coinReward)))
  if itemNameReady then self.purchaseButton:Enable() else self.purchaseButton:Disable() end
  self:UpdatePurchaseButton()
end

function MFO:RefreshWritDetail()
  local result = self.selected
  if self.detailHeading then self.detailHeading:SetText("Best writ + requested item") end
  for _, button in ipairs(self.batchButtons or {}) do button:Hide() end
  if not result then
    self.crateText:SetText("No eligible priced writ available")
    self.materialText:SetText("Completed, active, owned and already-purchased writs are excluded.")
    self.totalText:SetText("")
    self.perText:SetText("")
    self.ownershipText:SetText("Run an Auctionator Full Scan if eligible writs are missing prices.")
    self.purchaseButton:SetText("No writ purchase available")
    self.purchaseButton:Disable()
    return
  end
  local writName = self:ItemName(result.writ.id)
  local itemName = self:ItemName(result.writ.requestedItemID)
  local namesReady = self:ItemNameReady(result.writ.id) and self:ItemNameReady(result.writ.requestedItemID)
  local signature = "writs:" .. result.writ.id
  if self.purchaseSignature ~= signature then
    self.purchaseSignature = signature
    self.purchaseCycle = 1
  end
  self.crateText:SetText("|cffffd100Writ:|r " .. writName)
  self.materialText:SetText("|cffffd100Requested item:|r " .. itemName .. " x" .. result.writ.requestedCount)
  self.totalText:SetText("Total: |cffffffff" .. self:Money(result.totalCost) .. "|r")
  self.perText:SetText("Per reputation: |cffffffff" .. self:Money(math.floor(result.costPerReputation + 0.5)) .. "|r")
  self.ownershipText:SetText(string.format("%s • %d reputation • item owned %s • one-time quest",
    result.writ.tier, result.writ.reputation,
    self:OwnershipText(result.writ.requestedItemID, result.writ.requestedCount)))
  if namesReady then self.purchaseButton:Enable() else self.purchaseButton:Disable() end
  self:UpdatePurchaseButton()
end

function MFO:CurrentPurchaseSteps()
  if self.db.view == "writs" then return {"writ", "writ_item"} end
  if self.db.mode == "materials" then return {"materials"} end
  if self.db.mode == "crate" then return {"crate"} end
  return {"crate", "materials"}
end

function MFO:UpdatePurchaseButton()
  if not self.purchaseButton then return end
  if self.materialPreflight then
    for _, button in ipairs(self.batchButtons or {}) do button:Hide() end
    self.purchaseButton:SetText("Checking live supply: " .. self:ItemName(self.materialPreflight.itemID)
      .. " x" .. self.materialPreflight.required)
    self.purchaseButton:Disable()
    return
  end
  if self:IsPurchasePending() then
    for _, button in ipairs(self.batchButtons or {}) do button:Hide() end
    local purchase = self.GetPendingPurchase and self:GetPendingPurchase() or nil
    local purchaseName = purchase and (purchase.searchName or self:ItemName(purchase.itemID)) or nil
    if purchase and purchase.state == "itemdata_ready" then
      self.purchaseButton:SetText("Open: " .. purchaseName .. " x" .. purchase.quantity)
      self.purchaseButton:Enable()
    elseif purchase and purchase.state == "awaiting_native_buy" then
      self.purchaseButton:SetText("Reopen: " .. purchaseName .. " x" .. purchase.quantity)
      self.purchaseButton:Enable()
    else
      self.purchaseButton:SetText("Opening exact auction...")
      self.purchaseButton:Disable()
    end
    return
  end
  if not self.selected then
    self.purchaseButton:SetText("No purchase available")
    self.purchaseButton:Disable()
    for _, button in ipairs(self.batchButtons or {}) do button:Show(); button:Disable() end
    return
  end
  local steps = self:CurrentPurchaseSteps()
  local index = self.purchaseCycle or 1
  local kind = steps[index] or steps[1]
  local batchSize = math.max(1, self.activeBatchSize or 1)
  if kind == "writ" then
    self.purchaseButton:SetText("Buy writ: " .. self:ItemName(self.selected.writ.id) .. " x1")
  elseif kind == "writ_item" then
    local missing = math.max(0, self.selected.writ.requestedCount - self.selected.itemTotal)
    if missing > 0 then
      self.purchaseButton:SetText("Buy requested item: " .. self:ItemName(self.selected.writ.requestedItemID) .. " x" .. missing)
    elseif self.selected.itemBags < self.selected.writ.requestedCount then
      self.purchaseButton:SetText("Requested item is in the bank — withdraw first")
    else
      self.purchaseButton:SetText("Requested item already owned — finish")
    end
  elseif kind == "crate" then
    self.purchaseButton:SetText("Buy next: Waylaid Crate x" .. batchSize)
  else
    local name = self:ItemName(self.selected.bundle.itemID)
    local count = self.db.mode == "all" and (self.selected.bundle.needed * batchSize) or self.selected.bundle.missing
    self.purchaseButton:SetText("Buy next: " .. name .. " x" .. count)
  end
  local purchaseItemID
  if kind == "writ" then purchaseItemID = self.selected.writ.id
  elseif kind == "writ_item" then purchaseItemID = self.selected.writ.requestedItemID
  elseif kind == "crate" then purchaseItemID = self.selected.crate.id
  else purchaseItemID = self.selected.bundle.itemID end
  if self:ItemNameReady(purchaseItemID) or kind == "crate" then
    self.purchaseButton:Enable()
  else
    self.purchaseButton:Disable()
  end
  if self.db.view == "writs" then
    for _, button in ipairs(self.batchButtons or {}) do button:Hide() end
    return
  end
  local maxBatch = self:BestBatchSize(self.selected)
  local canStartBatch = kind == "crate" and batchSize == 1 and index == 1
  for _, button in ipairs(self.batchButtons or {}) do
    button:Show()
    if canStartBatch and button.batchSize <= maxBatch then button:Enable() else button:Disable() end
  end
end

function MFO:BuyBatchPurchase(batchSize)
  if self.db.view == "writs" then return false end
  if self:IsPurchasePending() or not self.selected then return false end
  batchSize = math.floor(tonumber(batchSize) or 0)
  if batchSize < 5 or batchSize > self:BestBatchSize(self.selected) or batchSize % 5 ~= 0 then return false end
  self.availabilityBatchSize = batchSize
  self.activeBatchSize = batchSize
  self.purchaseCycle = 1
  self:Refresh(true)
  return self:BuyNextPurchase()
end

function MFO:MaterialAvailabilitySignature(result, batchSize)
  if not result or not result.crate or not result.bundle then return nil end
  return table.concat({result.crate.id, result.bundle.itemID, batchSize}, ":")
end

function MFO:EnsureMaterialAvailability(result, batchSize)
  if self.db.mode ~= "all" or not result or not result.bundle then return true end
  local signature = self:MaterialAvailabilitySignature(result, batchSize)
  if self.materialAvailabilityApproval == signature then return true end
  local itemID = result.bundle.itemID
  local required = result.bundle.needed * batchSize
  self.materialPreflight = {
    signature = signature,
    itemID = itemID,
    required = required,
    batchSize = batchSize,
  }
  self:UpdatePurchaseButton()
  local started = self:SearchItem(itemID, required, self:ItemName(itemID), function(available)
    MFO:HandleMaterialAvailability(signature, available)
  end)
  if not started then
    self.materialPreflight = nil
    self:UpdatePurchaseButton()
  end
  return false
end

function MFO:HandleMaterialAvailability(signature, available)
  local check = self.materialPreflight
  if not check or check.signature ~= signature then return end
  self.materialPreflight = nil
  self.liveMaterialAvailability = self.liveMaterialAvailability or {}
  self.liveMaterialAvailability[check.itemID] = math.max(0, tonumber(available) or 0)
  if available < check.required then
    self.materialAvailabilityApproval = nil
    self.availabilityBatchSize = check.batchSize
    self.purchaseCycle = 1
    self.purchaseSignature = nil
    self:Refresh(true)
    self:Print(self:ItemName(check.itemID) .. " has only " .. available .. " available; "
      .. check.required .. " are required. No crate was purchased. Recommendation refreshed.")
    self:UpdatePurchaseButton()
    return
  end
  self.materialAvailabilityApproval = signature
  self.activeBatchSize = check.batchSize
  self.purchaseCycle = 1
  self:BuyNextPurchase()
end

function MFO:BuyNextPurchase()
  if self.db.view == "writs" then return self:BuyNextWritPurchase() end
  local result = self.selected
  if self:IsPurchasePending() then return self:ConfirmPendingPurchase() end
  if self:IsScanning() then
    self:Print("Auctionator is still scanning. Wait for it to finish, then press the purchase button again.")
    return false
  end
  if not result then return false end
  local steps = self:CurrentPurchaseSteps()
  local index = self.purchaseCycle or 1
  local kind = steps[index] or steps[1]
  local lockedMaterialStep = self.db.mode == "all" and kind == "materials" and index > 1
  local current = result
  if not lockedMaterialStep then
    current = self:EvaluateCrate(result.crate, self.db.mode)
    if not current then self:Refresh(); return false end
    local changed = math.abs(current.totalCost - result.totalCost) / math.max(1, result.totalCost) * 100
    if changed >= self.db.materialChangePercent then
      self.purchaseCycle = 1
      self.activeBatchSize = 1
      self.purchaseSignature = nil
      self.selected = current
      self:Refresh()
      self:Print(string.format("Price changed by %.1f%%. Recommendation refreshed; click again to continue.", changed))
      return false
    end
  end
  local batchSize = math.max(1, self.activeBatchSize or 1)
  local itemID, count, expectedTotal, searchName
  if kind == "crate" then
    if not self:EnsureMaterialAvailability(current, batchSize) then return false end
    itemID, count = current.crate.id, batchSize
    expectedTotal = current.cratePrice * count
    searchName = "Waylaid Crate: " .. current.crate.name
  else
    itemID = current.bundle.itemID
    count = self.db.mode == "all" and (current.bundle.needed * batchSize) or current.bundle.missing
    local liveUnitPrice = self:GetPrice(itemID) or current.bundle.unitPrice
    expectedTotal = liveUnitPrice * count
    if count <= 0 then
      self:Print("You already own the required materials.")
      return false
    end
  end
  local started = self:BeginNativePurchase(itemID, count, expectedTotal, kind, searchName)
  if started and kind == "crate" then self.materialAvailabilityApproval = nil end
  return started
end

function MFO:BuyNextWritPurchase()
  local result = self.selected
  if self:IsPurchasePending() then return self:ConfirmPendingPurchase() end
  if self:IsScanning() then
    self:Print("Auctionator is still scanning. Wait for it to finish, then press the purchase button again.")
    return false
  end
  if not result or not result.writ then return false end
  local current = self:EvaluateWrit(result.writ)
  local index = self.purchaseCycle or 1
  if not current and index == 1 then self:Refresh(); return false end
  if index == 1 and current and current.blocked then
    self:Print("That writ is no longer eligible: " .. tostring(current.reason) .. ".")
    self:Refresh()
    return false
  end
  current = current and not current.blocked and current or result
  local changed = math.abs(current.totalCost - result.totalCost) / math.max(1, result.totalCost) * 100
  if changed >= self.db.materialChangePercent then
    self.purchaseCycle = 1
    self.purchaseSignature = nil
    self.selected = current
    self:Refresh()
    self:Print(string.format("Price changed by %.1f%%. Writ recommendation refreshed; click again to continue.", changed))
    return false
  end
  if index == 1 then
    return self:BeginNativePurchase(current.writ.id, 1, current.writPrice, "writ", self:ItemName(current.writ.id))
  end
  local missing = math.max(0, current.writ.requestedCount - current.itemTotal)
  if missing <= 0 then
    self.purchaseCycle = 1
    self.purchaseSignature = nil
    self:Refresh(true)
    self:Print(current.itemBags < current.writ.requestedCount
      and "The requested item is in your bank. Withdraw it before activating and delivering the writ."
      or "You already own the requested item. The writ is ready to activate and deliver.")
    return true
  end
  return self:BeginNativePurchase(current.writ.requestedItemID, missing,
    current.itemPrice * missing, "writ_item", self:ItemName(current.writ.requestedItemID))
end

function MFO:OnOptimizerPurchaseSucceeded(kind)
  if kind == "writ" and self.selected and self.selected.writ then
    self:MarkWritPurchased(self.selected.writ)
    self.purchaseCycle = 2
    self:UpdatePurchaseButton()
    C_Timer.After(0.20, function()
      if MFO.db.view == "writs" and MFO.purchaseCycle == 2 and
          not MFO:IsPurchasePending() then
        MFO:BuyNextWritPurchase()
      end
    end)
    return
  elseif kind == "writ_item" then
    self.purchaseCycle = 1
    self.purchaseSignature = nil
    self.selected = nil
    self:Refresh(true)
    self:UpdatePurchaseButton()
    return
  end
  local steps = self:CurrentPurchaseSteps()
  local index = self.purchaseCycle or 1
  if kind == "crate" and #steps > 1 then
    self.purchaseCycle = math.min(index + 1, #steps)
  else
    if kind == "materials" and self.selected and self.selected.crate then
      self.fillTargetCrateID = self.selected.crate.id
    end
    self.purchaseCycle = 1
    self.activeBatchSize = 1
    self.availabilityBatchSize = 1
    self.materialAvailabilityApproval = nil
    self.purchaseSignature = nil
    self:Refresh(true)
  end
  self:UpdatePurchaseButton()
end
