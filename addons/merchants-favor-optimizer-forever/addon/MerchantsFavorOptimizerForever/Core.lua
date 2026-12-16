local addonName, MFO = ...

MFO.name = addonName
MFO.label = "Merchant's Favor Optimizer: Forever"
MFO.callerID = addonName
MFO.defaults = {
  view = "crates", mode = "all", staleMinutes = 60, materialChangePercent = 10,
  maxBatch = 20, writPurchases = {}, frameManual = false,
}

function MFO:CopyDefaults()
  MerchantsFavorOptimizerForeverDB = MerchantsFavorOptimizerForeverDB or {}
  for key, value in pairs(self.defaults) do
    if MerchantsFavorOptimizerForeverDB[key] == nil then
      MerchantsFavorOptimizerForeverDB[key] = value
    end
  end
  if tonumber(MerchantsFavorOptimizerForeverDB.maxBatch) == 5 then
    MerchantsFavorOptimizerForeverDB.maxBatch = 20
  end
  self.db = MerchantsFavorOptimizerForeverDB
  if self.db.view ~= "writs" then self.db.view = "crates" end
  self.db.writPurchases = self.db.writPurchases or {}
end

function MFO:Money(copper)
  if not copper then return "no price" end
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  if g > 0 then return string.format("%dg %ds %dc", g, s, c) end
  if s > 0 then return string.format("%ds %dc", s, c) end
  return string.format("%dc", c)
end

MFO.itemNames = MFO.itemNames or {}
MFO.itemNamePending = MFO.itemNamePending or {}

function MFO:CachedItemName(itemID)
  if not itemID then return nil end
  local name = self.itemNames[itemID]
  if name and name ~= "" then return name end
  if C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(itemID) end
  if not name and C_Item and C_Item.GetItemInfo then name = C_Item.GetItemInfo(itemID) end
  if not name and GetItemInfo then name = GetItemInfo(itemID) end
  if name and name ~= "" then
    self.itemNames[itemID] = name
    self.itemNamePending[itemID] = nil
    return name
  end
  return nil
end

function MFO:RequestItemName(itemID)
  if not itemID or self:CachedItemName(itemID) or self.itemNamePending[itemID] then return end
  self.itemNamePending[itemID] = true
  if C_Item and C_Item.RequestLoadItemDataByID then
    C_Item.RequestLoadItemDataByID(itemID)
  end
  if Item and Item.CreateFromItemID then
    local item = Item:CreateFromItemID(itemID)
    if item and item.ContinueOnItemLoad then
      item:ContinueOnItemLoad(function()
        MFO.itemNamePending[itemID] = nil
        local loadedName = (item.GetItemName and item:GetItemName()) or MFO:CachedItemName(itemID)
        if loadedName and loadedName ~= "" then MFO.itemNames[itemID] = loadedName end
        if MFO.Refresh then MFO:Refresh(true) end
        if MFO.UpdateCrateFiller then MFO:UpdateCrateFiller(true) end
        if MFO.ResumePendingItemData then MFO:ResumePendingItemData(itemID, loadedName ~= nil) end
      end)
    end
  end
end

function MFO:ItemName(itemID)
  local name = self:CachedItemName(itemID)
  if name then return name end
  self:RequestItemName(itemID)
  return "Loading item name…"
end

function MFO:ItemNameReady(itemID)
  return self:CachedItemName(itemID) ~= nil
end

function MFO:OnItemInfoReceived(itemID, success)
  if not itemID then return end
  self.itemNamePending[itemID] = nil
  if success ~= false then self:CachedItemName(itemID) end
end

function MFO:RequestItemData()
  local requested = {}
  for _, crate in ipairs(self.CRATES or {}) do
    if not requested[crate.id] then
      self:RequestItemName(crate.id)
      requested[crate.id] = true
    end
    for _, bundle in ipairs(crate.bundles or {}) do
      local itemID = bundle[1]
      if not requested[itemID] then
        self:RequestItemName(itemID)
        requested[itemID] = true
      end
    end
  end
  for _, writ in ipairs(self.WRITS or {}) do
    for _, itemID in ipairs({writ.id, writ.requestedItemID}) do
      if not requested[itemID] then
        self:RequestItemName(itemID)
        requested[itemID] = true
      end
    end
  end
end

function MFO:GetWritPurchaseLog()
  local logs = self.db.writPurchases or {}
  local history = {}
  for key, value in pairs(logs) do
    if type(value) == "table" then
      -- Migrate the pre-0.1.14 daily-reset buckets into permanent history.
      for questID, purchased in pairs(value) do
        if purchased then history[tonumber(questID) or questID] = true end
      end
    elseif value then
      history[tonumber(key) or key] = true
    end
  end
  self.db.writPurchases = history
  return history
end

function MFO:IsWritQuestCompleted(questID)
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    return C_QuestLog.IsQuestFlaggedCompleted(questID) == true
  end
  if IsQuestFlaggedCompleted then return IsQuestFlaggedCompleted(questID) == true end
  return false
end

function MFO:IsWritQuestActive(questID)
  return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(questID) == true
end

function MFO:WritBlockedReason(writ)
  if self:IsWritQuestCompleted(writ.questID) then return "already completed" end
  if self:IsWritQuestActive(writ.questID) then return "quest already active" end
  local writBags, writTotal = self:GetOwned(writ.id)
  if writTotal > 0 then
    return writBags > 0 and "writ already owned" or "writ already in bank"
  end
  if self:GetWritPurchaseLog()[writ.questID] then return "already purchased" end
  return nil
end

function MFO:MarkWritPurchased(writ)
  if writ and writ.questID then self:GetWritPurchaseLog()[writ.questID] = true end
end

function MFO:EvaluateWrit(writ)
  local blocked = self:WritBlockedReason(writ)
  if blocked then return { writ = writ, blocked = true, reason = blocked } end
  local bags, total = self:GetOwned(writ.requestedItemID)
  local missing = math.max(0, writ.requestedCount - total)
  local writPrice = self:GetPrice(writ.id)
  local itemPrice = self:GetPrice(writ.requestedItemID)
  if not writPrice or (missing > 0 and not itemPrice) then return nil end
  local itemCost = (itemPrice or 0) * missing
  local totalCost = writPrice + itemCost
  return {
    writ = writ,
    writPrice = writPrice,
    itemPrice = itemPrice,
    itemBags = bags,
    itemTotal = total,
    missing = missing,
    itemCost = itemCost,
    totalCost = totalCost,
    costPerReputation = totalCost / writ.reputation,
  }
end

function MFO:RankWrits()
  local results, blocked = {}, {}
  for _, writ in ipairs(self.WRITS or {}) do
    local result = self:EvaluateWrit(writ)
    if result then
      if result.blocked then table.insert(blocked, result) else table.insert(results, result) end
    end
  end
  table.sort(results, function(a, b)
    if a.costPerReputation == b.costPerReputation then return a.totalCost < b.totalCost end
    return a.costPerReputation < b.costPerReputation
  end)
  return results, blocked
end

function MFO:Print(message)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cffd6a84bMerchant's Favor Optimizer:|r " .. tostring(message))
  end
end

function MFO:EvaluateCrate(crate, mode)
  if not crate.favor then
    return { crate = crate, excluded = true, reason = "Artisan Favor reward not yet verified" }
  end
  local cratePrice = self:GetPrice(crate.id)
  local crateBags, crateTotal = self:GetOwned(crate.id)
  local best
  for _, bundle in ipairs(crate.bundles) do
    local itemID, needed = bundle[1], bundle[2]
    local price = self:GetPrice(itemID)
    local bags, total = self:GetOwned(itemID)
    local batchSize = mode == "all" and math.max(1, self.availabilityBatchSize or 1) or 1
    local requiredFromAH = mode == "materials" and math.max(0, needed - total) or needed * batchSize
    local knownAvailable = self.liveMaterialAvailability and self.liveMaterialAvailability[itemID]
    local enoughKnownSupply = knownAvailable == nil or knownAvailable >= requiredFromAH
    if price and enoughKnownSupply then
      local candidate = {
        itemID = itemID, needed = needed, unitPrice = price,
        bags = bags, total = total, fullCost = price * needed,
        missing = math.max(0, needed - total),
      }
      candidate.missingCost = candidate.missing * price
      local choose = false
      if not best then
        choose = true
      elseif mode == "materials" then
        choose = candidate.missingCost < best.missingCost
      elseif mode == "crate" then
        local candidateComplete = candidate.total >= candidate.needed
        local bestComplete = best.total >= best.needed
        choose = (candidateComplete and not bestComplete) or
          (candidateComplete == bestComplete and candidate.fullCost < best.fullCost)
      else
        choose = candidate.fullCost < best.fullCost
      end
      if choose then best = candidate end
    end
  end
  if not best then return { crate = crate, reason = "Auctionator price missing" } end

  local eligible = true
  local grossCost
  if mode == "materials" then
    eligible = crateTotal > 0
    grossCost = best.missingCost
  elseif mode == "crate" then
    eligible = best.total >= best.needed and crateTotal == 0
    grossCost = cratePrice
  else
    grossCost = (cratePrice or 0) + best.fullCost
    eligible = cratePrice ~= nil
  end
  if not eligible or grossCost == nil then return nil end
  local totalCost = grossCost - (crate.coin or 0)
  return {
    crate = crate, bundle = best, cratePrice = cratePrice,
    crateBags = crateBags, crateTotal = crateTotal,
    grossCost = grossCost, coinReward = crate.coin or 0,
    totalCost = totalCost, costPerFavor = totalCost / crate.favor,
  }
end

function MFO:Rank(mode)
  local results, excluded = {}, {}
  for _, crate in ipairs(self.CRATES) do
    local result = self:EvaluateCrate(crate, mode or self.db.mode)
    if result then
      if result.costPerFavor then table.insert(results, result)
      elseif result.excluded then table.insert(excluded, result) end
    end
  end
  table.sort(results, function(a, b)
    if a.costPerFavor == b.costPerFavor then return a.totalCost < b.totalCost end
    return a.costPerFavor < b.costPerFavor
  end)
  return results, excluded
end

function MFO:BestBatchSize(result)
  if self.db.mode ~= "all" or not result or not self.results or self.results[1] ~= result then
    return 1
  end
  local runnerUp = self.results[2]
  if runnerUp and result.costPerFavor > runnerUp.costPerFavor then return 1 end
  return math.max(1, math.floor(tonumber(self.db.maxBatch) or 20))
end

function MFO:BuildQueue(result, mode)
  if not result then return {} end
  local queue = {}
  mode = mode or self.db.mode
  if (mode == "all" or mode == "crate") and result.crateTotal == 0 then
    table.insert(queue, { itemID = result.crate.id, count = 1, kind = "crate" })
  end
  if mode == "all" or mode == "materials" then
    local missing = result.bundle.missing
    if missing > 0 then
      table.insert(queue, { itemID = result.bundle.itemID, count = missing, kind = "materials" })
    end
  end
  return queue
end
