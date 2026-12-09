local _, MFO = ...

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
events:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
events:RegisterEvent("COMMODITY_PURCHASE_SUCCEEDED")
events:RegisterEvent("COMMODITY_PURCHASE_FAILED")
events:RegisterEvent("CHAT_MSG_SYSTEM")
events:RegisterEvent("UI_INFO_MESSAGE")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("GOSSIP_SHOW")
events:RegisterEvent("QUEST_GREETING")
events:RegisterEvent("QUEST_DETAIL")
events:RegisterEvent("QUEST_PROGRESS")
events:RegisterEvent("QUEST_COMPLETE")
events:RegisterEvent("QUEST_TURNED_IN")
events:SetScript("OnEvent", function(_, event, ...)
  local name = ...
  if event == "ADDON_LOADED" and name == MFO.name then
    MFO:CopyDefaults()
    MFO:RequestItemData()
    MFO:CreateUI()
    MFO:RegisterAuctionatorUpdates()
    SLASH_MERCHANTSFAVOROPTIMIZER1 = "/mfo"
    SLASH_MERCHANTSFAVOROPTIMIZER2 = "/merchantsfavor"
    SlashCmdList.MERCHANTSFAVOROPTIMIZER = function(message)
      message = (message or ""):lower():match("^%s*(.-)%s*$")
      if message == "fill" or message == "filler" then
        MFO:ToggleCrateFiller()
      elseif message == "cancel" then
        if MFO:IsPurchasePending() then
          MFO:CancelPendingPurchase()
          MFO:Print("Unfinished Auction House step cancelled.")
        else
          MFO:Print("There is no unfinished Auction House step.")
        end
      elseif message == "reset" or message == "resetposition" then
        MFO:ResetFramePosition()
        MFO:Print("Window position reset beside the active Auction House panel.")
      elseif message == "bought" then
        if MFO.ConfirmPendingWritPurchase and MFO:ConfirmPendingWritPurchase() then
          MFO:Print("Pending writ step marked as purchased; advancing the sequence.")
        else
          MFO:Print("There is no pending writ or requested-item purchase to advance.")
        end
      elseif message == "writ" or message == "writs" then
        MFO.db.view = "writs"
        MFO.frame:Show()
        MFO:Refresh()
      elseif message == "crate" or message == "crates" then
        MFO.db.view = "crates"
        MFO.frame:Show()
        MFO:Refresh()
      elseif MFO.frame:IsShown() then MFO.frame:Hide() else MFO.frame:Show() end
    end
    MFO:Print("Loaded. Type /mfo at the Auction House; use the Crates and Writs tabs to choose an optimiser.")
    C_Timer.After(1, function()
      if MFO.UpdateCrateFiller then MFO:UpdateCrateFiller(true) end
    end)
  elseif event == "AUCTION_HOUSE_SHOW" then
    if MFO.frame then MFO.frame:Show() end
  elseif event == "AUCTION_HOUSE_CLOSED" then
    if MFO.CancelPendingPurchase then MFO:CancelPendingPurchase() end
    if MFO.frame then MFO.frame:Hide() end
  elseif event == "BAG_UPDATE_DELAYED" then
    if MFO.Refresh then MFO:Refresh(true) end
    if MFO.UpdateCrateFiller then MFO:UpdateCrateFiller(true) end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if MFO.OnItemInfoReceived then MFO:OnItemInfoReceived(...) end
    if MFO.ResumePendingItemData then MFO:ResumePendingItemData(...) end
    if MFO.Refresh then MFO:Refresh(true) end
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
    if MFO.OpenNativeWanted then MFO:OpenNativeWanted() end
    if MFO.SelectCheapestLegacyWrit then
      MFO:SelectCheapestLegacyWrit()
      for _, delay in ipairs({0.05, 0.20}) do
        C_Timer.After(delay, function() MFO:SelectCheapestLegacyWrit() end)
      end
    end
  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    if MFO.HandleCommodityResultsUpdated then MFO:HandleCommodityResultsUpdated(...) end
  elseif event == "COMMODITY_PURCHASE_SUCCEEDED" or event == "COMMODITY_PURCHASE_FAILED" then
    if MFO.HandlePurchaseEvent then MFO:HandlePurchaseEvent(event, ...) end
  elseif event == "CHAT_MSG_SYSTEM" or event == "UI_INFO_MESSAGE" then
    if MFO.HandleAuctionSystemMessage then MFO:HandleAuctionSystemMessage(...) end
  elseif event == "PLAYER_MONEY" then
    if MFO.HandlePendingAuctionMoney then MFO:HandlePendingAuctionMoney() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if MFO.UpdateCrateFiller then MFO:UpdateCrateFiller(true) end
  elseif event == "PLAYER_ENTERING_WORLD" or event == "QUEST_LOG_UPDATE" then
    if MFO.Refresh then MFO:Refresh(true) end
  elseif event == "GOSSIP_SHOW" or event == "QUEST_GREETING" or event == "QUEST_DETAIL"
      or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" or event == "QUEST_TURNED_IN" then
    if MFO.HandleCrateQuestEvent then MFO:HandleCrateQuestEvent(event, ...) end
    if MFO.Refresh then MFO:Refresh(true) end
  end
end)

local anchorTicker = 0
events:SetScript("OnUpdate", function(_, elapsed)
  anchorTicker = anchorTicker + elapsed
  if anchorTicker > 0.5 then
    anchorTicker = 0
    if MFO.frame and MFO.frame:IsShown() and not MFO.draggingFrame
        and not (MFO.db and MFO.db.frameManual) then
      MFO:AnchorFrame()
    end
  end
end)
