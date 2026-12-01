--[[
Slash emotes (/wave, /dance, …) and custom /emote lines from the player, plus
emotes aimed at the player by other people. Own slash emotes prefer a DoEmote
token when that API can be hooked; otherwise a simple "You <verb>" parse.
]]
local _, ns = ...

local Emotes = { pending = nil }
ns.Emotes = Emotes

local function isMine(playerName, guid)
  local playerGuid = ns.Safe.unitGUID('player')
  if guid and playerGuid and guid == playerGuid then return true end
  local myName = ns.Safe.unitName('player')
  return playerName and myName and playerName == myName
end

local function labelFromText(text)
  if type(text) ~= 'string' then return nil end
  local verb = string.match(text, '^You ([%a]+)')
  if verb then return string.lower(verb) end
  return nil
end

local function aimedAtMe(text)
  if type(text) ~= 'string' then return false end
  local lower = string.lower(text)
  return string.find(lower, ' you.', 1, true)
    or string.find(lower, ' you!', 1, true)
    or string.find(lower, ' at you', 1, true)
    or string.find(lower, ' with you', 1, true)
    or string.sub(lower, -4) == ' you'
end

local function remember(token)
  if type(token) ~= 'string' or token == '' then return end
  Emotes.pending = string.lower(token)
end

local function recordOwn(token)
  ns.record({
    category = 'misc', path = { 'emotes', token }, interaction = 'emote', quiet = true,
    verbs = { past = 'used', present = 'use', subject = '/' .. token },
  })
end

function Emotes.onTextEmote(_, text, playerName, _, _, _, _, _, _, _, _, _, guid)
  if not ns.Repository.isReady() then return end
  text = ns.Safe.str(text)
  playerName = ns.Safe.str(playerName)
  guid = ns.Safe.str(guid)
  if isMine(playerName, guid) then
    local token = Emotes.pending or labelFromText(text) or 'emote'
    Emotes.pending = nil
    recordOwn(token)
    return
  end
  Emotes.pending = nil
  if not playerName or not aimedAtMe(text) then return end
  ns.record({
    category = 'misc', path = { 'received', playerName }, interaction = 'receive', quiet = true,
    verbs = { past = 'was emoted at by', present = 'get emoted at by', subject = playerName },
  })
end

function Emotes.onCustomEmote(_, text, playerName, _, _, _, _, _, _, _, _, _, guid)
  if not ns.Repository.isReady() then return end
  text = ns.Safe.str(text)
  playerName = ns.Safe.str(playerName)
  guid = ns.Safe.str(guid)
  if not isMine(playerName, guid) then return end
  recordOwn('custom')
end

ns.Trackers.register('emotes', {
  label = 'Slash and custom emotes',
  events = { 'CHAT_MSG_TEXT_EMOTE' },
  setup = function(on)
    if type(hooksecurefunc) == 'function' and type(DoEmote) == 'function' then
      pcall(hooksecurefunc, 'DoEmote', function(token)
        remember(token)
      end)
    end
    on('CHAT_MSG_TEXT_EMOTE', Emotes.onTextEmote)
    on('CHAT_MSG_EMOTE', Emotes.onCustomEmote)
  end,
})
