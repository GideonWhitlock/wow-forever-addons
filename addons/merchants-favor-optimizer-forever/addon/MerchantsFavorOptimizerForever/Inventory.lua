local _, MFO = ...

function MFO:GetOwned(itemID)
  local bags = 0
  local total = 0
  if GetItemCount then
    bags = GetItemCount(itemID, false) or 0
    total = GetItemCount(itemID, true) or bags
  end
  return bags, total
end

function MFO:OwnershipText(itemID, needed)
  local bags, total = self:GetOwned(itemID)
  if total >= needed and bags < needed then
    return string.format("%d/%d (in bank — withdraw first)", total, needed)
  end
  return string.format("%d/%d", total, needed)
end

function MFO:GetBagItemSnapshot()
  local counts = {}
  local slotsByItem = {}
  local lastBag = math.max(
    NUM_BAG_SLOTS or 4,
    NUM_TOTAL_EQUIPPED_BAG_SLOTS or 0,
    Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag or 0
  )
  for bag = 0, lastBag do
    local slots = C_Container and C_Container.GetContainerNumSlots
      and C_Container.GetContainerNumSlots(bag)
      or GetContainerNumSlots and GetContainerNumSlots(bag)
      or 0
    for slot = 1, slots or 0 do
      local link, stack, locked
      if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then link, stack, locked = info.hyperlink, info.stackCount, info.isLocked end
      elseif GetContainerItemInfo then
        local _, count, isLocked, _, _, _, itemLink = GetContainerItemInfo(bag, slot)
        link, stack, locked = itemLink, count, isLocked
      end
      local itemID = link and tonumber(link:match("item:(%d+)"))
      if itemID then
        counts[itemID] = (counts[itemID] or 0) + (stack or 1)
        slotsByItem[itemID] = slotsByItem[itemID] or {}
        table.insert(slotsByItem[itemID], {bag = bag, slot = slot, count = stack or 1, locked = locked and true or false})
      end
    end
  end
  return counts, slotsByItem
end

function MFO:GetBagItemCounts()
  return self:GetBagItemSnapshot()
end

function MFO:GetItemMaxStack(itemID)
  local maxStack
  if C_Item and C_Item.GetItemInfo then
    maxStack = select(8, C_Item.GetItemInfo(itemID))
  elseif GetItemInfo then
    maxStack = select(8, GetItemInfo(itemID))
  end
  maxStack = tonumber(maxStack)
  return maxStack and maxStack > 0 and maxStack or nil
end

function MFO:FindReadyCrate(preferredID)
  local counts, slotsByItem = self:GetBagItemSnapshot()
  local function readyFor(crate)
    local crateBags = counts[crate.id] or 0
    if crateBags < 1 then return nil end
    local fillable, selectedBundle, selectedSlot = 0
    for _, bundle in ipairs(crate.bundles or {}) do
      local materialBags = counts[bundle[1]] or 0
      local bundleReady = math.floor(materialBags / bundle[2])
      fillable = fillable + bundleReady
      if bundleReady > 0 and not selectedBundle then
        selectedBundle = bundle
        local firstUnlockedSlot
        for _, materialSlot in ipairs(slotsByItem[bundle[1]] or {}) do
          if not materialSlot.locked then
            firstUnlockedSlot = firstUnlockedSlot or materialSlot
            if materialSlot.count >= bundle[2] then selectedSlot = materialSlot break end
          end
        end
        -- Waylaid Crates consume the required total across the player's bags.
        -- The material click only needs a valid unlocked stack to start that use.
        selectedSlot = selectedSlot or firstUnlockedSlot
      end
    end
    fillable = math.min(crateBags, fillable)
    if fillable > 0 then return crate, fillable, selectedBundle, selectedSlot end
  end

  if preferredID then
    for _, crate in ipairs(self.CRATES or {}) do
      if crate.id == preferredID then
        local ready, count, bundle, materialSlot = readyFor(crate)
        if ready then return ready, count, bundle, materialSlot end
        break
      end
    end
  end
  for _, crate in ipairs(self.CRATES or {}) do
    if crate.id ~= preferredID then
      local ready, count, bundle, materialSlot = readyFor(crate)
      if ready then return ready, count, bundle, materialSlot end
    end
  end
end

function MFO:ConsolidateMaterial(itemID, needed)
  if InCombatLockdown and InCombatLockdown() then return false, "Leave combat first." end
  if CursorHasItem and CursorHasItem() then return false, "Clear the item on your cursor first." end
  local counts, slotsByItem = self:GetBagItemSnapshot()
  local slots = slotsByItem[itemID] or {}
  table.sort(slots, function(a, b) return a.count > b.count end)
  local target
  for _, candidate in ipairs(slots) do if not candidate.locked then target = candidate break end end
  if not target then return false, "That material is not in your bags." end
  if target.count >= needed then return true end
  local pickup = C_Container and C_Container.PickupContainerItem or PickupContainerItem
  if not pickup then return false, "WoW's bag-move function is unavailable." end
  local maxStack = self:GetItemMaxStack(itemID) or needed
  if (counts[itemID] or 0) >= needed then return true end
  for _, source in ipairs(slots) do
    if source ~= target and not source.locked and target.count < needed then
      pickup(source.bag, source.slot)
      pickup(target.bag, target.slot)
      target.count = math.min(maxStack, target.count + source.count)
      if CursorHasItem and CursorHasItem() then pickup(source.bag, source.slot) end
    end
  end
  return target.count >= needed, target.count >= needed and nil or "The stacks could not be combined far enough."
end
