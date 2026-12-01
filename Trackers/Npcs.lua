--[[
NPC interactions: talking (gossip, quest and merchant windows), doing business
(money changes while a merchant is open: buy, sell, repair) and turning in
quests.

The NPC comes from the 'npc' unit, which is the creature whose window is
open, instead of comparing the target's name with the gossip frame title as
the original did. That comparison broke when the frame globals changed, and it
was the reason quest NPCs were never recorded.

Talk and business with the same NPC count once per 10 minutes; each quest
turn-in counts.
]]
local _, ns = ...

local Safe = ns.Safe
local DEDUPE = 600

local Npcs = { recent = {} }
ns.Npcs = Npcs

local VERBS = {
  talk = { past = 'spoke', pastConnector = 'with', present = 'speak', presentConnector = 'with' },
  business = { past = 'had done business', pastConnector = 'with', present = 'do business', presentConnector = 'with' },
  quest = { past = 'turned in a quest', pastConnector = 'to', present = 'turn in a quest', presentConnector = 'to' },
}

--[[
Name of the NPC the player is interacting with, or nil (no NPC, a game object
such as a wanted poster, or a secret value).
]]
function Npcs.current()
  for _, unit in ipairs({ 'npc', 'questnpc' }) do
    local guid = Safe.unitGUID(unit)
    if guid then
      if not Safe.isNpcGuid(guid) then return nil end
      return (Safe.unitName(unit))
    end
  end
  local guid = Safe.unitGUID('target')
  if guid and Safe.isNpcGuid(guid) then return (Safe.unitName('target')) end
  return nil
end

local function recordInteraction(name, interaction, dedupe)
  if not name or not ns.Repository.isReady() then return end
  if dedupe then
    local key = interaction .. ':' .. name
    local now = ns.Events.now()
    if Npcs.recent[key] and now - Npcs.recent[key] < DEDUPE then return end
    Npcs.recent[key] = now
  end
  local verbs = ns.Util.copy(VERBS[interaction])
  verbs.subject = name
  ns.record({ category = 'npcs', path = { name }, interaction = interaction, verbs = verbs })
  if interaction == 'quest' then
    local zone, subZone = ns.Zones.location()
    if zone then ns.Repository.addPlaceQuests(zone, subZone, 1) end
  end
end

ns.Trackers.register('npcs', {
  label = 'NPC interactions (talk, business, quests)',
  apis = { 'UnitGUID', 'UnitName' },
  events = {
    'GOSSIP_SHOW', 'QUEST_GREETING', 'QUEST_DETAIL', 'QUEST_PROGRESS', 'QUEST_COMPLETE',
    'QUEST_TURNED_IN', 'MERCHANT_SHOW', 'MERCHANT_CLOSED', 'PLAYER_MONEY',
  },
  setup = function(on)
    local function talk() recordInteraction(Npcs.current(), 'talk', true) end
    for _, event in ipairs({ 'GOSSIP_SHOW', 'QUEST_GREETING', 'QUEST_DETAIL', 'QUEST_PROGRESS', 'QUEST_COMPLETE' }) do
      on(event, talk)
    end

    on('QUEST_COMPLETE', function()
      -- keep this NPC until QUEST_TURNED_IN; reward windows often take longer than 15s
      Npcs.questNpc = Npcs.current()
    end)
    on('QUEST_TURNED_IN', function()
      if Npcs.questNpc then
        recordInteraction(Npcs.questNpc, 'quest', false)
      end
      Npcs.questNpc = nil
    end)

    on('MERCHANT_SHOW', function()
      Npcs.merchant = Npcs.current()
      Npcs.merchantMoney = tonumber(ns.Safe.api('GetMoney'))
      recordInteraction(Npcs.merchant, 'talk', true)
    end)
    on('MERCHANT_CLOSED', function()
      Npcs.merchant = nil
      Npcs.merchantMoney = nil
    end)
    on('PLAYER_MONEY', function()
      if not Npcs.merchant then return end
      recordInteraction(Npcs.merchant, 'business', true)
      local money = tonumber(ns.Safe.api('GetMoney'))
      if money and Npcs.merchantMoney and money < Npcs.merchantMoney then
        local spent = Npcs.merchantMoney - money
        if spent > 0 then
          ns.record({
            category = 'misc', path = { 'vendors' }, interaction = 'spend', x = spent, quiet = true,
            verbs = { past = 'spent', present = 'spend', subject = 'copper at vendors' },
          })
        end
      end
      if money then Npcs.merchantMoney = money end
    end)
  end,
})
