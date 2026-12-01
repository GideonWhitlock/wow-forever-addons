local _, MFO = ...

-- The eight repeatable "A Sealed Crate" quests. These IDs are shared by the
-- Alliance and Horde turn-in NPCs, so this never needs to match localized NPC
-- names and cannot select an unrelated quest from either quartermaster.
local SEALED_CRATE_QUESTS = {
  [91899] = true, [91900] = true, [91901] = true, [91902] = true,
  [91904] = true, [91905] = true, [91906] = true, [91907] = true,
}
local SEALED_CRATE_TITLE = "A Sealed Crate"

local function publicNumber(value)
  if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
  return tonumber(value)
end

local function publicString(value)
  if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
  return type(value) == "string" and value or nil
end

function MFO:IsSealedCrateQuest(questID)
  questID = publicNumber(questID)
  return questID and SEALED_CRATE_QUESTS[questID] or false
end

function MFO:CurrentCrateQuestID()
  if not GetQuestID then return nil end
  return publicNumber(GetQuestID())
end

local function modernActiveQuests()
  if not (C_GossipInfo and C_GossipInfo.GetActiveQuests) then return nil end
  local quests = C_GossipInfo.GetActiveQuests()
  if type(quests) ~= "table" then return {} end
  return quests
end

local function modernAvailableQuests()
  if not (C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return nil end
  local quests = C_GossipInfo.GetAvailableQuests()
  if type(quests) ~= "table" then return {} end
  return quests
end

local function questIsComplete(quest, questID)
  if quest.isComplete == true then return true end
  if C_QuestLog and C_QuestLog.IsComplete then
    local complete = C_QuestLog.IsComplete(questID)
    if not (issecretvalue and issecretvalue(complete)) then return complete == true end
  end
  if IsQuestComplete then
    local complete = IsQuestComplete(questID)
    if not (issecretvalue and issecretvalue(complete)) then return complete == true end
  end
  return false
end

function MFO:SelectNextCrateQuest()
  local active = modernActiveQuests()
  if active then
    for _, quest in ipairs(active) do
      local questID = publicNumber(quest.questID)
      if questID and SEALED_CRATE_QUESTS[questID] and questIsComplete(quest, questID) then
        if C_GossipInfo.SelectActiveQuest then
          C_GossipInfo.SelectActiveQuest(questID)
          return true
        end
      end
    end
  end
  if GetNumActiveQuests and GetActiveTitle and SelectActiveQuest then
    for index = 1, GetNumActiveQuests() do
      local rawTitle, complete = GetActiveTitle(index)
      local title = publicString(rawTitle)
      if issecretvalue and issecretvalue(complete) then complete = false end
      local questID = GetActiveQuestID and publicNumber(GetActiveQuestID(index)) or nil
      if complete and ((questID and SEALED_CRATE_QUESTS[questID]) or title == SEALED_CRATE_TITLE) then
        SelectActiveQuest(index)
        return true
      end
    end
  end

  local available = modernAvailableQuests()
  if available then
    for _, quest in ipairs(available) do
      local questID = publicNumber(quest.questID)
      if questID and SEALED_CRATE_QUESTS[questID] then
        if C_GossipInfo.SelectAvailableQuest then
          C_GossipInfo.SelectAvailableQuest(questID)
          return true
        end
      end
    end
  end
  if GetNumAvailableQuests and SelectAvailableQuest then
    for index = 1, GetNumAvailableQuests() do
      local questID = GetAvailableQuestInfo and publicNumber(select(5, GetAvailableQuestInfo(index))) or nil
      local title = GetAvailableTitle and publicString(GetAvailableTitle(index)) or nil
      if (questID and SEALED_CRATE_QUESTS[questID]) or title == SEALED_CRATE_TITLE then
        SelectAvailableQuest(index)
        return true
      end
    end
  end

  return false
end

function MFO:RefreshCrateGossipOptions()
  if not (C_GossipInfo and C_GossipInfo.RefreshOptions) then return false end
  return pcall(C_GossipInfo.RefreshOptions)
end

function MFO:ScheduleNextCrateQuest(afterReward)
  self.crateTurnInGeneration = (self.crateTurnInGeneration or 0) + 1
  local generation = self.crateTurnInGeneration
  local delays = afterReward and {0.10, 0.25, 0.50, 1.00} or {0, 0.15, 0.40, 0.80}
  for _, delay in ipairs(delays) do
    C_Timer.After(delay, function()
      if MFO.crateTurnInGeneration ~= generation then return end
      if afterReward then MFO:RefreshCrateGossipOptions() end
      if MFO:SelectNextCrateQuest() then
        MFO.crateTurnInGeneration = generation + 1
      end
    end)
  end
end

function MFO:HandleCrateQuestEvent(event, ...)
  if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
    self:ScheduleNextCrateQuest(false)
    return
  end

  if event == "QUEST_TURNED_IN" then
    local questID = publicNumber(...)
    if questID and SEALED_CRATE_QUESTS[questID] then
      self:RefreshCrateGossipOptions()
      self:ScheduleNextCrateQuest(true)
    end
    return
  end

  local questID = self:CurrentCrateQuestID()
  if not (questID and SEALED_CRATE_QUESTS[questID]) then return end

  if event == "QUEST_DETAIL" then
    if AcceptQuest then AcceptQuest() end
  elseif event == "QUEST_PROGRESS" then
    if IsQuestCompletable and IsQuestCompletable() and CompleteQuest then
      CompleteQuest()
    end
  elseif event == "QUEST_COMPLETE" then
    local choices = GetNumQuestChoices and GetNumQuestChoices() or 0
    if choices <= 1 and GetQuestReward then
      GetQuestReward(1)
      self:RefreshCrateGossipOptions()
      self:ScheduleNextCrateQuest(true)
    end
  end
end
