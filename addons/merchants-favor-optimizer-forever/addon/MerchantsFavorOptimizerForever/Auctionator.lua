local _, MFO = ...

function MFO:AuctionatorReady()
  return Auctionator and Auctionator.API and Auctionator.API.v1
end

function MFO:GetPrice(itemID)
  if not self:AuctionatorReady() then return nil end
  return Auctionator.API.v1.GetAuctionPriceByItemID(self.callerID, itemID)
end

function MFO:GetAge(itemID)
  if not self:AuctionatorReady() then return nil end
  return Auctionator.API.v1.GetAuctionAgeByItemID(self.callerID, itemID)
end

function MFO:IsAutoScanEnabled()
  return Auctionator and Auctionator.Config and Auctionator.Config.Get and
    Auctionator.Config.Options and
    Auctionator.Config.Get(Auctionator.Config.Options.AUTOSCAN) == true
end

function MFO:IsScanning()
  local frame = Auctionator and Auctionator.State and Auctionator.State.IncrementalScanFrameRef
  return frame and frame.doingFullScan == true
end

function MFO:PriceStatus()
  if not self:AuctionatorReady() then
    return "Auctionator required", "red"
  end
  if self:IsScanning() then return "Auctionator scan in progress", "amber" end
  local lastScan = Auctionator and Auctionator.SavedState and Auctionator.SavedState.TimeOfLastBrowseScan
  local minutes = lastScan and math.floor((time() - lastScan) / 60) or nil
  if not minutes then
    return "Full Scan recommended (no completed scan recorded)", "amber"
  end
  if minutes > self.db.staleMinutes then
    if self:IsAutoScanEnabled() then
      return "Waiting for Auctionator autoscan (oldest price " .. minutes .. "m)", "amber"
    end
    return "Full Scan recommended (oldest price " .. minutes .. "m)", "amber"
  end
  return "Auctionator prices current (oldest " .. minutes .. "m)", "green"
end

local nativeWanted
local nativeBuyHooked = false
local pendingPurchase
local lastCommoditySuccessAt = 0

local function nativeSearchFailed(wanted)
  if nativeWanted ~= wanted then return end
  nativeWanted = nil
  if wanted.availabilityCallback then
    C_Timer.After(0, function() wanted.availabilityCallback(0) end)
    return
  end
  local purchase = pendingPurchase
  if purchase and purchase.itemID == wanted.itemID and purchase.state == "searching" then
    purchase.state = "itemdata_ready"
    MFO:Print("WoW did not open the exact Auction House result. Nothing was purchased; press Open to try this item again.")
    if MFO.UpdatePurchaseButton then MFO:UpdatePurchaseButton() end
  end
end

local function scheduleNativeWantedRetry()
  local wanted = nativeWanted
  if not wanted or wanted.retryScheduled then return end
  wanted.retryCount = (wanted.retryCount or 0) + 1
  if wanted.retryCount > 30 then
    nativeSearchFailed(wanted)
    return
  end
  wanted.retryScheduled = true
  C_Timer.After(0.10, function()
    if nativeWanted ~= wanted then return end
    wanted.retryScheduled = false
    MFO:OpenNativeWanted()
  end)
end

local function resetModernFilters(ah)
  local bar = ah and ah.SearchBar
  if not bar then return end
  local filter = bar.FilterButton
  if bar.ResetFilters then
    bar:ResetFilters()
  elseif filter and filter.Reset then
    filter:Reset()
  elseif filter and filter.ClearFiltersButton and filter.ClearFiltersButton:IsShown() then
    filter.ClearFiltersButton:Click()
  end
  local categories = ah.CategoriesList
  if categories and categories.SetSelectedCategory then categories:SetSelectedCategory(nil) end
end

local function resetClassicFilters()
  if AuctionFrameBrowse_Reset and BrowseResetButton then
    AuctionFrameBrowse_Reset(BrowseResetButton)
    return
  end
  if BrowseMinLevel then BrowseMinLevel:SetText("") end
  if BrowseMaxLevel then BrowseMaxLevel:SetText("") end
  if IsUsableCheckButton then IsUsableCheckButton:SetChecked(false) end
  if BrowseDropDown and UIDropDownMenu_SetSelectedValue then
    UIDropDownMenu_SetSelectedValue(BrowseDropDown, -1)
  end
end

function MFO:SetNativeBuyQuantity(itemID)
  if not nativeWanted or not itemID or not AuctionHouseFrame then return end
  local name = self:ItemName(itemID)
  if name ~= nativeWanted.name then return end
  local quantity = nativeWanted.quantity
  if quantity and quantity > 0 and AuctionHouseFrame.TriggerEvent and
      AuctionHouseFrameMixin and AuctionHouseFrameMixin.Event then
    AuctionHouseFrame:TriggerEvent(
      AuctionHouseFrameMixin.Event.CommoditiesQuantitySelectionChanged, quantity)
  end
end

function MFO:RestorePendingQuantity(itemID)
  local purchase = pendingPurchase
  if not purchase or purchase.itemID ~= itemID then return end
  nativeWanted = nativeWanted or {}
  nativeWanted.itemID = itemID
  nativeWanted.name = purchase.searchName or self:ItemName(itemID)
  nativeWanted.quantity = purchase.quantity
  nativeWanted.open = false
  for _, delay in ipairs({0.05, 0.25, 1, 2.5, 5}) do
    C_Timer.After(delay, function()
      local current = pendingPurchase
      if current and current.itemID == itemID then
        MFO:SetNativeBuyQuantity(itemID)
      end
    end)
  end
end

function MFO:HandleCommodityResultsUpdated(itemID)
  self:RestorePendingQuantity(itemID)
end

function MFO:SelectCheapestLegacyWrit()
  local purchase = pendingPurchase
  if not purchase or purchase.kind ~= "writ" or not GetNumAuctionItems
      or not GetAuctionItemInfo or not SetSelectedAuctionItem then return false end
  local resultCount = GetNumAuctionItems("list") or 0
  local bestIndex, bestBuyout
  for index = 1, resultCount do
    local _, _, _, _, _, _, _, _, _, buyoutPrice, _, _, _, _, _, _, itemID =
      GetAuctionItemInfo("list", index)
    if itemID == purchase.itemID and buyoutPrice and buyoutPrice > 0
        and (not bestBuyout or buyoutPrice < bestBuyout) then
      bestIndex, bestBuyout = index, buyoutPrice
    end
  end
  if not bestIndex then return false end
  SetSelectedAuctionItem("list", bestIndex)
  return true
end

function MFO:HookNativeBuyFrame()
  local buyFrame = not nativeBuyHooked and AuctionHouseFrame and AuctionHouseFrame.CommoditiesBuyFrame
  if not buyFrame or not buyFrame.SetItemIDAndPrice then return end
  nativeBuyHooked = true
  hooksecurefunc(buyFrame, "SetItemIDAndPrice", function(_, itemID)
    C_Timer.After(0.05, function() MFO:SetNativeBuyQuantity(itemID) end)
  end)
end

function MFO:OpenNativeWanted()
  if not (nativeWanted and nativeWanted.open and AuctionHouseFrame and
      AuctionHouseFrame.SelectBrowseResult and C_AuctionHouse) then return end
  for _, result in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
    local itemKey = result and result.itemKey
    if itemKey and (not nativeWanted.itemID or itemKey.itemID == nativeWanted.itemID) then
      local info = C_AuctionHouse.GetItemKeyInfo(itemKey)
      if not info or not info.itemName then
        scheduleNativeWantedRetry()
        return
      end
      local name = info.itemName
      if name and string.lower(name) == string.lower(nativeWanted.name) then
        if nativeWanted.availabilityCallback then
          local callback = nativeWanted.availabilityCallback
          local available = tonumber(result.totalQuantity) or 0
          nativeWanted = nil
          C_Timer.After(0, function() callback(available) end)
          return
        end
        local opened = pcall(AuctionHouseFrame.SelectBrowseResult, AuctionHouseFrame, result)
        if not opened then
          scheduleNativeWantedRetry()
          return
        end
        nativeWanted.open = false
        local itemID = itemKey.itemID
        local purchase = pendingPurchase
        if purchase and purchase.itemID == itemID and purchase.state == "searching" then
          purchase.state = "awaiting_native_buy"
          purchase.openedAt = GetTime and GetTime() or 0
          if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
        end
        C_Timer.After(0.08, function()
          MFO:SetNativeBuyQuantity(itemID)
        end)
        return
      end
    end
  end
  scheduleNativeWantedRetry()
end

function MFO:SearchItem(itemID, quantity, searchName, availabilityCallback)
  if not ((AuctionHouseFrame and AuctionHouseFrame:IsShown()) or
      (AuctionFrame and AuctionFrame:IsShown())) then
    self:Print("Open the Auction House first.")
    return false
  end
  local itemName = searchName or self:ItemName(itemID)
  if not self:ItemNameReady(itemID) then
    self:RequestItemName(itemID)
    self:Print("Waiting for item data; try again in a moment.")
    return false
  end
  nativeWanted = {
    itemID = itemID, name = itemName, quantity = quantity or 1, open = true,
    availabilityCallback = availabilityCallback,
  }
  if AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame.SearchBar then
    self:HookNativeBuyFrame()
    if AuctionHouseFrame.SetDisplayMode and AuctionHouseFrameDisplayMode then
      AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
    end
    resetModernFilters(AuctionHouseFrame)
    local bar = AuctionHouseFrame.SearchBar
    bar.SearchBox:SetText(itemName)
    bar:StartSearch()
    return true
  end
  if AuctionFrame and AuctionFrame:IsShown() and BrowseName then
    -- Forever's legacy Auction House can report a stale selected-tab index
    -- after an Auctionator tab was open. Always click the native Buy tab so a
    -- writ search cannot remain on Post Auctions/Sell.
    if AuctionFrameTab1 then
      AuctionFrameTab1:Click()
    end
    resetClassicFilters()
    BrowseName:SetText(itemName)
    AuctionFrameBrowse_Search()
    return true
  end
  self:Print("The normal Auction House Buy page is not available.")
  return false
end

function MFO:IsPurchasePending()
  return pendingPurchase ~= nil or self.materialPreflight ~= nil
end

function MFO:GetPendingPurchase()
  return pendingPurchase
end

function MFO:ClearPendingPurchase()
  pendingPurchase = nil
  nativeWanted = nil
  if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
end

function MFO:BeginNativePurchase(itemID, quantity, expectedTotal, kind, searchName)
  if pendingPurchase then return false end
  if not itemID or not quantity or quantity < 1 or not expectedTotal or expectedTotal < 1 then
    self:Print("The recommendation does not have a valid item, quantity, or price.")
    return false
  end
  pendingPurchase = {
    itemID = itemID,
    quantity = quantity,
    expectedTotal = expectedTotal,
    kind = kind,
    searchName = searchName,
    state = "opening",
    moneyBefore = GetMoney and GetMoney() or nil,
  }
  if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
  local resolvedName = searchName
  if not resolvedName or resolvedName == "Loading item name…" then
    resolvedName = self:CachedItemName(itemID)
  end
  pendingPurchase.searchName = resolvedName
  if not resolvedName then
    pendingPurchase.state = "itemdata"
    self:RequestItemName(itemID)
    return true
  end
  local modernSearch = AuctionHouseFrame and AuctionHouseFrame:IsShown()
    and AuctionHouseFrame.SearchBar
  pendingPurchase.state = modernSearch and "searching" or "opening"
  if not self:SearchItem(itemID, quantity, resolvedName) then
    self:ClearPendingPurchase()
    return false
  end
  if not modernSearch then pendingPurchase.state = "awaiting_native_buy" end
  if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
  return true
end

function MFO:ResumePendingItemData(itemID, success)
  local purchase = pendingPurchase
  if not purchase or purchase.state ~= "itemdata" or purchase.itemID ~= itemID then return end
  if success == false then
    self:Print("WoW could not load that item's name. Nothing was purchased.")
    self:ClearPendingPurchase()
    return
  end
  local name = purchase.searchName or self:CachedItemName(itemID)
  if not name then
    self:RequestItemName(itemID)
    return
  end
  purchase.state = "itemdata_ready"
  purchase.searchName = name
  if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
end

function MFO:CancelPendingPurchase()
  nativeWanted = nil
  self.materialPreflight = nil
  self.materialAvailabilityApproval = nil
  self:ClearPendingPurchase()
  self.purchaseCycle = 1
  self.activeBatchSize = 1
  self.purchaseSignature = nil
end

function MFO:ConfirmPendingPurchase()
  local purchase = pendingPurchase
  if not purchase then return false end
  if purchase.state ~= "itemdata_ready" and purchase.state ~= "awaiting_native_buy" then
    return false
  end
  purchase.state = "opening"
  if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
  local modernSearch = AuctionHouseFrame and AuctionHouseFrame:IsShown()
    and AuctionHouseFrame.SearchBar
  purchase.state = modernSearch and "searching" or "opening"
  if not self:SearchItem(purchase.itemID, purchase.quantity, purchase.searchName) then
    self:ClearPendingPurchase()
    return false
  end
  if not modernSearch then purchase.state = "awaiting_native_buy" end
  if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
  return true
end

function MFO:HandlePurchaseEvent(event, ...)
  local purchase = pendingPurchase
  if not purchase then return end
  if purchase.state ~= "awaiting_native_buy" then return end
  if event == "COMMODITY_PURCHASE_SUCCEEDED" then
    local now = GetTime and GetTime() or 0
    if purchase.openedAt and now > 0 and now - purchase.openedAt < 0.35 then return end
    if lastCommoditySuccessAt > 0 and now > 0 and now - lastCommoditySuccessAt < 0.75 then return end
    lastCommoditySuccessAt = now
    local kind = purchase.kind
    self:ClearPendingPurchase()
    if self.OnOptimizerPurchaseSucceeded then self:OnOptimizerPurchaseSucceeded(kind) end
  elseif event == "COMMODITY_PURCHASE_FAILED" then
    purchase.state = "awaiting_native_buy"
    self:Print("The auction changed before the purchase completed. The required quantity will be restored; press Buy again.")
    if self.UpdatePurchaseButton then self:UpdatePurchaseButton() end
    self:RestorePendingQuantity(purchase.itemID)
  end
end

local function normalizeAuctionMessage(value)
  if type(value) ~= "string" then return nil end
  value = string.gsub(value, "|c%x%x%x%x%x%x%x%x", "")
  value = string.gsub(value, "|r", "")
  value = string.gsub(value, "|H.-|h(.-)|h", "%1")
  value = string.gsub(value, "’", "'")
  return string.lower(value)
end

function MFO:ConfirmPendingWritPurchase()
  local purchase = pendingPurchase
  if not purchase or (purchase.kind ~= "writ" and purchase.kind ~= "writ_item") then return false end
  local kind = purchase.kind
  self:ClearPendingPurchase()
  if self.OnOptimizerPurchaseSucceeded then self:OnOptimizerPurchaseSucceeded(kind) end
  return true
end

function MFO:HandleAuctionSystemMessage(...)
  local purchase = pendingPurchase
  if not purchase or (purchase.kind ~= "writ" and purchase.kind ~= "writ_item") then return false end
  local wantedName = normalizeAuctionMessage(purchase.searchName or self:ItemName(purchase.itemID))
  local message
  for index = 1, select("#", ...) do
    local candidate = select(index, ...)
    if type(candidate) == "string" and candidate == _G.ERR_AUCTION_BID_PLACED then
      return self:ConfirmPendingWritPurchase()
    end
    local normalized = normalizeAuctionMessage(candidate)
    if normalized and wantedName and string.find(normalized, wantedName, 1, true) then
      message = candidate
      break
    end
  end

  if not message then return false end

  local won = false
  local normalizedMessage = normalizeAuctionMessage(message)
  local wonFormat = _G.ERR_AUCTION_WON_S
  if type(wonFormat) == "string" then
    local prefix, suffix = string.match(wonFormat, "^(.-)%%s(.-)$")
    if prefix then
      local startsCorrectly = prefix == "" or string.sub(message, 1, string.len(prefix)) == prefix
      local endsCorrectly = suffix == "" or string.sub(message, -string.len(suffix)) == suffix
      won = startsCorrectly and endsCorrectly
    end
  end
  if not won and normalizedMessage then
    won = string.find(normalizedMessage, "you won an auction for", 1, true) ~= nil
  end
  if not won then return false end
  return self:ConfirmPendingWritPurchase()
end

function MFO:HandlePendingAuctionMoney()
  local purchase = pendingPurchase
  if not purchase or (purchase.kind ~= "writ" and purchase.kind ~= "writ_item")
      or not purchase.moneyBefore or not GetMoney then return false end
  local currentMoney = GetMoney()
  if currentMoney >= purchase.moneyBefore then return false end
  return self:ConfirmPendingWritPurchase()
end

function MFO:RegisterAuctionatorUpdates()
  if self:AuctionatorReady() and Auctionator.API.v1.RegisterForDBUpdate then
    Auctionator.API.v1.RegisterForDBUpdate(self.callerID, function()
      if MFO.Refresh then MFO:Refresh(true) end
    end)
  end
end
