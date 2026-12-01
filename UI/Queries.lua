--[[
Read-only views over the stored memories, used by the journal window and the
chat commands (/mem here, /mem stats). No UI code here, so it's testable.
]]
local _, ns = ...

local Queries = {}
ns.Queries = Queries

local Util = ns.Util
local Repository = ns.Repository

Queries.TABS = {
  { key = 'zones', label = 'Zones' },
  { key = 'npcs', label = 'NPCs' },
  { key = 'items', label = 'Items' },
  { key = 'players', label = 'Players' },
  { key = 'deaths', label = 'Deaths' },
  { key = 'levels', label = 'Levels' },
  { key = 'moments', label = 'Moments' },
  { key = 'here', label = 'Here' },
  { key = 'stats', label = 'Stats' },
}

Queries.SORTS = { 'count', 'recent', 'name' }
Queries.SORT_LABELS = { count = 'Most', recent = 'Recent', name = 'A-Z' }

local INTERACTION_WORDS = {
  talk = 'talked', business = 'business', fight = 'fought', quest = 'quests',
  party = 'grouped', loot = 'looted', visit = 'visited', die = 'died',
  login = 'logins', earn = 'earned', camp = 'camped', equip = 'equipped', run = 'ran',
  feature = 'sat by', campfire = 'camped with', meet = 'met', discover = 'discovered',
  emote = 'emoted', receive = 'received', flight = 'flights', spend = 'spent', skill = 'milestones',
}

-- past-tense phrases for the per-place timeline
local TIMELINE_WORDS = {
  talk = 'spoke with', business = 'did business with', fight = 'fought', quest = 'turned in a quest to',
  party = 'grouped with', loot = 'looted', die = 'died', login = 'logged in', earn = 'earned',
  camp = 'camped at', equip = 'equipped', run = 'ran through',
  feature = 'sat by', campfire = 'camped with', meet = 'grouped with a', discover = 'discovered',
  emote = 'used', receive = 'was emoted at by', flight = 'took a flight', spend = 'spent at',
  skill = 'reached a milestone in',
}

local function earlier(a, b)
  if not a then return b end
  if not b then return a end
  return Util.dateKey(a.date) <= Util.dateKey(b.date) and a or b
end

local function later(a, b)
  if not a then return b end
  if not b then return a end
  return Util.dateKey(a.date) >= Util.dateKey(b.date) and a or b
end

local function isNpcPlaceMemory(memory)
  return memory and memory.category == 'npcs' and memory.path and memory.path[2] == 'places'
end

--[[
Collects entries for a memory category, grouping interactions by subject.
Entry: { label, x, first, last, parts = { interaction = x } }
Per-zone NPC place tallies (path[2] == 'places') are skipped so the NPCs
tab does not double-count.
]]
local function collect(category, labelFor)
  local byLabel, entries = {}, {}
  Repository.walk(category, function(memory)
    if isNpcPlaceMemory(memory) then return end
    local label = labelFor(memory)
    if not label then return end
    local entry = byLabel[label]
    if not entry then
      entry = { label = label, x = 0, parts = {} }
      byLabel[label] = entry
      table.insert(entries, entry)
    end
    entry.x = entry.x + memory.x
    entry.parts[memory.interaction] = (entry.parts[memory.interaction] or 0) + memory.x
    entry.first = earlier(entry.first, memory.first)
    entry.last = later(entry.last, memory.last)
  end)
  return entries
end

local LABELERS = {
  zones = function(memory)
    local path = memory.path
    if #path == 1 then return path[1] end
    if #path == 3 and (path[2] == 'subzones' or path[2] == 'discoveries') then
      return path[3] .. ', ' .. path[1]
    end
    return nil
  end,
  deaths = function(memory)
    local zone, subZone = memory.path[1], memory.path[2]
    if not zone then return nil end
    if not subZone or subZone == zone then return zone end
    return subZone .. ', ' .. zone
  end,
  default = function(memory) return memory.path[1] end,
}

function Queries.entries(category)
  return collect(category, LABELERS[category] or LABELERS.default)
end

function Queries.filter(entries, search)
  search = Util.trim(search or '')
  if search == '' then return entries end
  local needle = string.lower(search)
  local result = {}
  for _, entry in ipairs(entries) do
    if string.find(string.lower(entry.label), needle, 1, true) then table.insert(result, entry) end
  end
  return result
end

function Queries.sort(entries, mode)
  table.sort(entries, function(a, b)
    if mode == 'recent' then
      local ka, kb = Util.dateKey(a.last and a.last.date), Util.dateKey(b.last and b.last.date)
      if ka ~= kb then return ka > kb end
    elseif mode == 'count' then
      if a.x ~= b.x then return a.x > b.x end
    end
    return string.lower(a.label) < string.lower(b.label)
  end)
  return entries
end

local function stamp(snapshot)
  if not snapshot then return '?' end
  local text = Util.formatDate(snapshot.date, true)
  if snapshot.level then text = text .. ' (level ' .. snapshot.level .. ')' end
  return text
end

local function locationSuffix(snapshot, label)
  if not snapshot or not snapshot.location then return '' end
  local location = snapshot:location()
  if location == '' or location == label then return '' end
  return ' at ' .. location
end

function Queries.formatEntry(entry)
  local parts = {}
  for interaction, x in pairs(entry.parts) do
    local word = INTERACTION_WORDS[interaction] or interaction
    if interaction == 'quest' then
      table.insert(parts, Util.plural(x, 'quest'))
    else
      table.insert(parts, word .. ' ' .. Util.plural(x, 'time'))
    end
  end
  table.sort(parts)
  local line = ns.highlight(entry.label) .. '  ' .. table.concat(parts, ', ')
  local meta = 'First ' .. stamp(entry.first) .. locationSuffix(entry.first, entry.label) .. '.'
  if entry.x > 1 and entry.last then
    meta = meta .. ' Last ' .. Util.relativeDate(entry.last.date) .. locationSuffix(entry.last, entry.label) .. '.'
  end
  return line .. '\n    ' .. ns.muted(meta)
end

local function levelLines()
  local lines = {}
  for _, level in ipairs(Repository.levels()) do
    local place = level.subZone and level.zone and level.subZone ~= level.zone and (level.subZone .. ', ' .. level.zone)
      or level.zone or level.subZone or 'somewhere'
    local line = ns.highlight('Level ' .. level.level) .. '  ' .. Util.formatDate(level.date, true) .. ' at ' .. place
    local moment = level.moment and level.moment > 0 and ns.Moments.get(level.moment)
    if moment then line = line .. ns.muted(' ~' .. moment .. '~') end
    table.insert(lines, line)
  end
  return lines
end

local function momentLines()
  local lines = {}
  local moments = ns.Moments.all()
  local current = ns.Moments.currentIndex()
  for i = #moments, 1, -1 do
    local marker = i == current and ns.highlight(' (current)') or ''
    table.insert(lines, i .. '. ' .. moments[i] .. marker)
  end
  return lines
end

local PLACE_SUMMARY_ORDER = {
  { key = 'fight', label = 'Fought' },
  { key = 'talk', label = 'Talked to' },
  { key = 'quest', label = 'Quests' },
  { key = 'business', label = 'Business' },
}

local function sortNamedCounts(list)
  table.sort(list, function(a, b)
    if a.x ~= b.x then return a.x > b.x end
    return string.lower(a.name) < string.lower(b.name)
  end)
  return list
end

--[[
Resolves a place query to zone, subZone. Empty query uses the current location.
Accepts "Westfall", "Goldshire, Elwynn Forest", or a unique partial match.
]]
function Queries.resolvePlace(query)
  query = Util.trim(query or '')
  if query == '' then
    if not ns.Zones or not ns.Zones.location then return nil, nil end
    return ns.Zones.location()
  end

  local needle = string.lower(query)
  local subHint, zoneHint = string.match(query, '^(.+),%s*(.+)$')
  if subHint and zoneHint then
    return Util.trim(zoneHint), Util.trim(subHint)
  end

  local zones, subs = {}, {}
  Repository.walkPlaces(function(zone, subZone)
    if zone then zones[zone] = true end
    if subZone and zone then
      table.insert(subs, { zone = zone, subZone = subZone })
    end
  end)
  Repository.walk('zones', function(memory)
    if memory.path[1] then zones[memory.path[1]] = true end
  end)
  Repository.walk('deaths', function(memory)
    if memory.path[1] then zones[memory.path[1]] = true end
  end)

  for zone in pairs(zones) do
    if string.lower(zone) == needle then return zone, nil end
  end
  for _, entry in ipairs(subs) do
    if string.lower(entry.subZone) == needle then return entry.zone, entry.subZone end
  end

  local zoneHits, subHits = {}, {}
  for zone in pairs(zones) do
    if string.find(string.lower(zone), needle, 1, true) then table.insert(zoneHits, zone) end
  end
  for _, entry in ipairs(subs) do
    local label = string.lower(entry.subZone .. ', ' .. entry.zone)
    if string.find(label, needle, 1, true) or string.find(string.lower(entry.subZone), needle, 1, true) then
      table.insert(subHits, entry)
    end
  end
  if #zoneHits == 1 and #subHits == 0 then return zoneHits[1], nil end
  if #subHits == 1 then return subHits[1].zone, subHits[1].subZone end
  if #zoneHits == 1 then return zoneHits[1], nil end
  return nil, nil
end

local function appendPlaceNpcSummary(lines, zone)
  local groups = {}
  for _, row in ipairs(PLACE_SUMMARY_ORDER) do groups[row.key] = {} end
  local covered = {}

  Repository.walk('npcs', function(memory)
    if not isNpcPlaceMemory(memory) then return end
    if memory.path[3] ~= zone then return end
    local interaction = memory.interaction
    if not groups[interaction] then return end
    local name = memory.path[1]
    table.insert(groups[interaction], { name = name, x = memory.x })
    covered[name .. '\0' .. interaction] = true
  end)

  for _, row in ipairs(PLACE_SUMMARY_ORDER) do
    local list = sortNamedCounts(groups[row.key])
    if #list > 0 then
      local parts = {}
      for _, entry in ipairs(list) do
        table.insert(parts, entry.name .. ' (' .. entry.x .. ')')
      end
      table.insert(lines, ns.highlight(row.label) .. ': ' .. table.concat(parts, ', '))
    end
  end

  local fallback = {}
  Repository.walk('npcs', function(memory)
    if isNpcPlaceMemory(memory) then return end
    local key = (memory.path[1] or '') .. '\0' .. memory.interaction
    if covered[key] then return end
    local hit = (memory.first and memory.first.zone == zone) or (memory.last and memory.last.zone == zone)
    if not hit then return end
    local word = INTERACTION_WORDS[memory.interaction] or memory.interaction
    table.insert(fallback, (memory.path[1] or '?') .. ' (' .. word .. ')')
  end)
  table.sort(fallback, function(a, b) return string.lower(a) < string.lower(b) end)
  if #fallback > 0 then
    table.insert(lines, ns.muted('Seen here (first/last only): ' .. table.concat(fallback, ', ')))
  end
end

--[[
Summary and timeline for a place. zone/subZone default to the current location.
NPC per-zone tallies are listed before the first/last timeline.
]]
function Queries.here(zone, subZone)
  if not zone then zone, subZone = Queries.resolvePlace('') end
  local lines = {}
  if not zone then return lines, nil end
  local place = subZone and (subZone .. ', ' .. zone) or zone

  local visitPath = subZone and { zone, 'subzones', subZone } or { zone }
  local visits = Repository.get('zones', visitPath, 'visit')
  local deaths = Repository.get('deaths', { zone, subZone or zone }, 'die')
  local summary = 'Visited ' .. Util.plural(visits.x, 'time') .. '.'
  if visits.first then summary = summary .. ' The first visit was on ' .. stamp(visits.first) .. '.' end
  if deaths.x > 0 then summary = summary .. ' Died here ' .. Util.plural(deaths.x, 'time') .. '.' end
  local camps = 0
  Repository.walk('zones', function(memory)
    if memory.interaction ~= 'camp' then return end
    if memory.path[1] ~= zone then return end
    if subZone and not (memory.path[2] == 'subzones' and memory.path[3] == subZone) then return end
    if not subZone and memory.path[2] == 'subzones' then return end
    camps = camps + memory.x
  end)
  if camps > 0 then summary = summary .. ' Camped ' .. Util.plural(camps, 'time') .. '.' end
  table.insert(lines, summary)

  appendPlaceNpcSummary(lines, zone)

  local events = {}
  local function consider(memory, snapshot, which)
    if isNpcPlaceMemory(memory) then return end
    if snapshot and snapshot:isAt(zone, subZone) then
      table.insert(events, { snapshot = snapshot, memory = memory, which = which })
    end
  end
  for _, category in ipairs({ 'npcs', 'items', 'players', 'misc', 'deaths' }) do
    Repository.walk(category, function(memory)
      consider(memory, memory.first, 'first')
      if memory.x > 1 then consider(memory, memory.last, 'last') end
    end)
  end
  Repository.walk('zones', function(memory)
    if memory.interaction == 'camp' or memory.interaction == 'run' or memory.interaction == 'discover' then
      consider(memory, memory.first, 'first')
      if memory.x > 1 then consider(memory, memory.last, 'last') end
    end
  end)
  for _, level in ipairs(Repository.levels()) do
    if level.zone == zone and (subZone == nil or level.subZone == subZone) then
      table.insert(events, { snapshot = ns.MemoryString.new(level), level = level.level })
    end
  end
  table.sort(events, function(a, b) return Util.dateKey(a.snapshot.date) < Util.dateKey(b.snapshot.date) end)

  for _, event in ipairs(events) do
    local text
    if event.level then
      text = 'reached level ' .. event.level
    else
      local word = TIMELINE_WORDS[event.memory.interaction] or event.memory.interaction
      local subject = event.memory:subject() or ''
      if event.memory.category == 'misc' and event.memory.interaction == 'die' then subject = '' end
      text = (event.which == 'first' and 'First time I ' or 'Last time I ') .. word
        .. (subject ~= '' and (' ' .. ns.highlight(subject)) or '')
    end
    table.insert(lines, ns.muted(Util.formatDate(event.snapshot.date, true)) .. '  ' .. text .. '.')
  end
  return lines, place
end

--[[
Totals for the stats view.
]]
local function favor(current, candidate)
  if not candidate then return current end
  if not current or candidate.x > current.x then return candidate end
  return current
end

local function moneyText(copper)
  copper = math.floor(tonumber(copper) or 0)
  if copper < 0 then copper = 0 end
  local gold = math.floor(copper / 10000)
  local silver = math.floor((copper % 10000) / 100)
  local c = copper % 100
  if gold > 0 then return gold .. 'g ' .. silver .. 's ' .. c .. 'c' end
  if silver > 0 then return silver .. 's ' .. c .. 'c' end
  return c .. 'c'
end

local function placeLabel(zone, subZone)
  if subZone and subZone ~= '' and subZone ~= zone then return subZone .. ', ' .. zone end
  return zone
end

local function noteMoment(counts, snapshot)
  if not snapshot or not snapshot.hasMoment or not snapshot:hasMoment() then return end
  local index = tonumber(snapshot.moment)
  if not index or index < 1 then return end
  counts[index] = (counts[index] or 0) + 1
end

local function noteLevel(stats, snapshot)
  local level = snapshot and tonumber(snapshot.level)
  if not level then return end
  if not stats.lowestMemoryLevel or level < stats.lowestMemoryLevel then
    stats.lowestMemoryLevel = level
  end
  if not stats.highestMemoryLevel or level > stats.highestMemoryLevel then
    stats.highestMemoryLevel = level
  end
end

function Queries.stats()
  local stats = {
    deaths = Repository.get('misc', { 'others' }, 'die').x,
    zones = 0, subzones = 0, areas = 0, npcs = 0, fights = 0, talks = 0, quests = 0,
    business = 0, achievements = 0, itemKinds = 0, itemsLooted = 0, itemsEquipped = 0,
    players = 0, emotes = 0, emoteKinds = 0, emotesReceived = 0, runs = 0, runKinds = 0,
    camps = 0, campFeatures = 0, flights = 0, spent = 0, professionMarks = 0,
    professionKinds = 0, faces = 0, questNpcs = 0, vendorNpcs = 0, seconds = 0,
    levels = #Repository.levels(),
    moments = #(ns.Moments and ns.Moments.all() or {}),
  }
  local mostVisited, deadliest, mostGrouped, mostEmote, mostTalked, mostFought, mostLooted
  local mostReceived, mostRun, mostCampedWith, mostFeature, longestStay, mostQuested
  local zoneNames, runNames, emoteNames, professionNames = {}, {}, {}, {}
  local questNpcNames, vendorNpcNames, featureNames = {}, {}, {}
  local momentCounts = {}

  Repository.walkPlaces(function(zone, subZone, node)
    local seconds = tonumber(node.seconds) or 0
    if seconds > 0 then
      stats.seconds = stats.seconds + seconds
      if not longestStay or seconds > longestStay.x then
        longestStay = { label = placeLabel(zone, subZone), x = seconds }
      end
    end
    local quests = tonumber(node.quests) or 0
    if quests > 0 and (not mostQuested or quests > mostQuested.x) then
      mostQuested = { label = placeLabel(zone, subZone), x = quests }
    end
  end)

  Repository.walk('zones', function(memory)
    noteMoment(momentCounts, memory.first)
    noteMoment(momentCounts, memory.last)
    noteLevel(stats, memory.first)
    if memory.interaction == 'discover' then stats.areas = stats.areas + 1 end
    if memory.interaction == 'run' then
      stats.runs = stats.runs + memory.x
      if memory.path[1] then runNames[memory.path[1]] = true end
      mostRun = favor(mostRun, memory)
      return
    end
    if memory.interaction == 'camp' then
      stats.camps = stats.camps + memory.x
      return
    end
    if memory.interaction ~= 'visit' then return end
    if memory.path[1] then zoneNames[memory.path[1]] = true end
    if #memory.path > 1 then stats.subzones = stats.subzones + 1 end
    -- on a tie, prefer the more specific place (subzone over zone)
    if not mostVisited
      or memory.x > mostVisited.x
      or (memory.x == mostVisited.x and #memory.path > #mostVisited.path) then
      mostVisited = memory
    end
  end)
  for _ in pairs(zoneNames) do stats.zones = stats.zones + 1 end
  for _ in pairs(runNames) do stats.runKinds = stats.runKinds + 1 end

  Repository.walk('deaths', function(memory)
    noteMoment(momentCounts, memory.first)
    noteMoment(momentCounts, memory.last)
    noteLevel(stats, memory.first)
    if not deadliest or memory.x > deadliest.x then deadliest = memory end
  end)

  local npcs = {}
  Repository.walk('npcs', function(memory)
    if isNpcPlaceMemory(memory) then return end
    noteMoment(momentCounts, memory.first)
    noteMoment(momentCounts, memory.last)
    noteLevel(stats, memory.first)
    npcs[memory.path[1]] = true
    if memory.interaction == 'fight' then
      stats.fights = stats.fights + memory.x
      mostFought = favor(mostFought, memory)
    end
    if memory.interaction == 'talk' then
      stats.talks = stats.talks + memory.x
      mostTalked = favor(mostTalked, memory)
    end
    if memory.interaction == 'quest' then
      stats.quests = stats.quests + memory.x
      if memory.path[1] then questNpcNames[memory.path[1]] = true end
    end
    if memory.interaction == 'business' then
      stats.business = stats.business + memory.x
      if memory.path[1] then vendorNpcNames[memory.path[1]] = true end
    end
  end)
  for _ in pairs(npcs) do stats.npcs = stats.npcs + 1 end
  for _ in pairs(questNpcNames) do stats.questNpcs = stats.questNpcs + 1 end
  for _ in pairs(vendorNpcNames) do stats.vendorNpcs = stats.vendorNpcs + 1 end

  local kinds = {}
  Repository.walk('items', function(memory)
    noteMoment(momentCounts, memory.first)
    noteMoment(momentCounts, memory.last)
    noteLevel(stats, memory.first)
    if memory.interaction == 'loot' or memory.interaction == 'equip' then
      kinds[memory.path[1]] = true
    end
    if memory.interaction == 'loot' then
      stats.itemsLooted = stats.itemsLooted + memory.x
      mostLooted = favor(mostLooted, memory)
    end
    if memory.interaction == 'equip' then
      stats.itemsEquipped = stats.itemsEquipped + memory.x
    end
    if memory.interaction == 'feature' then
      if memory.path[1] then featureNames[memory.path[1]] = true end
      mostFeature = favor(mostFeature, memory)
    end
  end)
  for _ in pairs(kinds) do stats.itemKinds = stats.itemKinds + 1 end
  for _ in pairs(featureNames) do stats.campFeatures = stats.campFeatures + 1 end

  local people = {}
  Repository.walk('players', function(memory)
    noteMoment(momentCounts, memory.first)
    noteMoment(momentCounts, memory.last)
    noteLevel(stats, memory.first)
    people[memory.path[1]] = true
    if memory.interaction == 'party' then
      mostGrouped = favor(mostGrouped, memory)
    end
    if memory.interaction == 'campfire' then
      mostCampedWith = favor(mostCampedWith, memory)
    end
  end)
  for _ in pairs(people) do stats.players = stats.players + 1 end

  Repository.walk('misc', function(memory)
    noteMoment(momentCounts, memory.first)
    noteMoment(momentCounts, memory.last)
    noteLevel(stats, memory.first)
    if memory.interaction == 'earn' and memory.path[1] == 'achievements' then
      stats.achievements = stats.achievements + 1
    end
    if memory.interaction == 'emote' and memory.path[1] == 'emotes' then
      stats.emotes = stats.emotes + memory.x
      if memory.path[2] then emoteNames[memory.path[2]] = true end
      if memory.path[2] and memory.path[2] ~= 'emote'
        and (not mostEmote or memory.x > mostEmote.x) then
        mostEmote = memory
      end
    end
    if memory.interaction == 'receive' and memory.path[1] == 'received' then
      stats.emotesReceived = stats.emotesReceived + memory.x
      if memory.path[2] then mostReceived = favor(mostReceived, memory) end
    end
    if memory.interaction == 'flight' then stats.flights = stats.flights + memory.x end
    if memory.interaction == 'spend' then stats.spent = stats.spent + memory.x end
    if memory.interaction == 'skill' and memory.path[1] == 'professions' then
      stats.professionMarks = stats.professionMarks + memory.x
      if memory.path[2] then professionNames[memory.path[2]] = true end
    end
    if memory.interaction == 'meet' and memory.path[1] == 'people' then
      stats.faces = stats.faces + 1
    end
  end)
  for _ in pairs(emoteNames) do stats.emoteKinds = stats.emoteKinds + 1 end
  for _ in pairs(professionNames) do stats.professionKinds = stats.professionKinds + 1 end

  if mostVisited then
    local label
    if #mostVisited.path == 1 then
      label = mostVisited.path[1]
    else
      label = (mostVisited.path[3] or mostVisited.path[1]) .. ', ' .. mostVisited.path[1]
    end
    stats.mostVisited = { label = label, x = mostVisited.x }
  end
  if deadliest then
    stats.deadliest = { label = LABELERS.deaths(deadliest), x = deadliest.x }
  end
  if mostGrouped then
    stats.mostGrouped = { label = mostGrouped.path[1], x = mostGrouped.x }
  end
  if mostTalked then
    stats.mostTalked = { label = mostTalked.path[1], x = mostTalked.x }
  end
  if mostFought then
    stats.mostFought = { label = mostFought.path[1], x = mostFought.x }
  end
  if mostLooted then
    stats.mostLooted = { label = mostLooted.path[1], x = mostLooted.x }
  end
  if mostEmote then
    stats.mostEmote = { label = '/' .. mostEmote.path[2], x = mostEmote.x }
  end
  if mostReceived then
    stats.mostReceived = { label = mostReceived.path[2], x = mostReceived.x }
  end
  if mostRun then
    stats.mostRun = { label = mostRun.path[1], x = mostRun.x }
  end
  if mostCampedWith then
    stats.mostCampedWith = { label = mostCampedWith.path[1], x = mostCampedWith.x }
  end
  if mostFeature then
    stats.mostFeature = { label = mostFeature.path[1], x = mostFeature.x }
  end
  if longestStay then stats.longestStay = longestStay end
  if mostQuested then stats.mostQuested = mostQuested end

  local busiestIndex, busiestCount
  for index, count in pairs(momentCounts) do
    if not busiestCount or count > busiestCount then
      busiestIndex, busiestCount = index, count
    end
  end
  if busiestIndex and ns.Moments then
    local label = ns.Moments.get(busiestIndex)
    if label then
      stats.busiestMoment = { label = label, x = busiestCount }
    end
  end

  local login = Repository.get('misc', {}, 'login')
  stats.logins = login.x or 0
  stats.since = login.first and login.first.date
  if stats.since then
    stats.days = Util.daysAgo(stats.since)
  end
  return stats
end

function Queries.statsLines()
  local s = Queries.stats()
  local lines = {}
  local function add(label, value) table.insert(lines, ns.highlight(label) .. ': ' .. tostring(value)) end
  if s.since then
    local since = Util.formatDate(s.since)
    if s.days and s.days > 0 then
      add('Remembering since', since .. ' (' .. Util.plural(s.days, 'day') .. ')')
    else
      add('Remembering since', since)
    end
  end
  add('Logins', s.logins or 0)
  add('Deaths', s.deaths)
  if s.deadliest then add('Most deaths', s.deadliest.label .. ' (' .. s.deadliest.x .. ')') end
  add('Zones discovered', s.zones)
  add('Places discovered', s.subzones)
  add('Areas discovered', s.areas)
  if s.mostVisited then add('Most visited place', s.mostVisited.label .. ' (' .. s.mostVisited.x .. ' visits)') end
  if s.seconds and s.seconds > 0 then
    add('Time in remembered places', Util.formatDuration(s.seconds))
    if s.longestStay then
      add('Longest stay', s.longestStay.label .. ' (' .. Util.formatDuration(s.longestStay.x) .. ')')
    end
  end
  if s.mostQuested then add('Most quested place', s.mostQuested.label .. ' (' .. s.mostQuested.x .. ')') end
  if s.runs and s.runs > 0 then
    add('Dungeon and raid runs', s.runs .. ' (' .. s.runKinds .. ' different)')
    if s.mostRun then add('Most run instance', s.mostRun.label .. ' (' .. s.mostRun.x .. ')') end
  end
  if s.camps and s.camps > 0 then add('Campfires', s.camps) end
  if s.campFeatures and s.campFeatures > 0 then
    add('Camp features used', s.campFeatures)
    if s.mostFeature then add('Favorite camp feature', s.mostFeature.label .. ' (' .. s.mostFeature.x .. ')') end
  end
  if s.mostCampedWith then add('Most camped with', s.mostCampedWith.label .. ' (' .. s.mostCampedWith.x .. ')') end
  if s.flights and s.flights > 0 then add('Flights taken', s.flights) end
  add('NPCs met', s.npcs)
  add('Conversations', s.talks)
  if s.mostTalked then add('Most talked to', s.mostTalked.label .. ' (' .. s.mostTalked.x .. ')') end
  add('Business', s.business or 0)
  if s.vendorNpcs and s.vendorNpcs > 0 then add('Vendors visited', s.vendorNpcs) end
  if s.spent and s.spent > 0 then add('Gold spent at vendors', moneyText(s.spent)) end
  add('Quests turned in', s.quests)
  if s.questNpcs and s.questNpcs > 0 then add('Quest NPCs', s.questNpcs) end
  add('Fights', s.fights)
  if s.mostFought then add('Most fought', s.mostFought.label .. ' (' .. s.mostFought.x .. ')') end
  add('Items looted', s.itemsLooted .. ' (' .. s.itemKinds .. ' different)')
  if s.mostLooted then add('Most looted item', s.mostLooted.label .. ' (' .. s.mostLooted.x .. ')') end
  if s.itemsEquipped and s.itemsEquipped > 0 then add('First-time equips', s.itemsEquipped) end
  add('Players grouped with', s.players)
  if s.mostGrouped then add('Most grouped with', s.mostGrouped.label .. ' (' .. s.mostGrouped.x .. ')') end
  if s.faces and s.faces > 0 then add('Unusual faces met', s.faces) end
  add('Levels remembered', s.levels)
  if s.lowestMemoryLevel and s.highestMemoryLevel and s.highestMemoryLevel > s.lowestMemoryLevel then
    add('Level span on memories', s.lowestMemoryLevel .. '–' .. s.highestMemoryLevel)
  end
  if s.moments and s.moments > 0 then add('Moments', s.moments) end
  if s.busiestMoment then add('Busiest moment', s.busiestMoment.label .. ' (' .. s.busiestMoment.x .. ')') end
  if s.achievements and s.achievements > 0 then add('Achievements', s.achievements) end
  if s.professionMarks and s.professionMarks > 0 then
    add('Profession milestones', s.professionMarks .. ' (' .. s.professionKinds .. ' professions)')
  end
  if s.emotes and s.emotes > 0 then
    add('Emotes used', s.emotes .. ' (' .. s.emoteKinds .. ' different)')
    if s.mostEmote then add('Favorite emote', s.mostEmote.label .. ' (' .. s.mostEmote.x .. ')') end
  end
  if s.emotesReceived and s.emotesReceived > 0 then
    add('Emotes received', s.emotesReceived)
    if s.mostReceived then add('Most emoted by', s.mostReceived.label .. ' (' .. s.mostReceived.x .. ')') end
  end
  return lines
end

Queries.MAX_ROWS = 400

--[[
Lines for a journal tab. Returns lines, totalCount.
]]
function Queries.lines(tab, search, sort)
  if tab == 'stats' then
    local lines = Queries.statsLines()
    return lines, #lines
  end
  if tab == 'levels' then
    local lines = levelLines()
    return lines, #lines
  end
  if tab == 'moments' then
    local lines = momentLines()
    if #lines == 0 then lines = { 'No moments yet. Add one with /mem moment "Your moment".' } end
    return lines, #lines
  end
  if tab == 'here' then
    local zone, subZone = Queries.resolvePlace(search)
    local lines, place = Queries.here(zone, subZone)
    if not place then
      if Util.trim(search or '') ~= '' then
        return { ns.muted('No remembered place matches "' .. search .. '".') }, 0
      end
      return { ns.muted('I do not know where we are yet.') }, 0
    end
    table.insert(lines, 1, ns.highlight(place))
    return lines, #lines
  end

  local entries = Queries.sort(Queries.filter(Queries.entries(tab), search), sort or 'count')
  local lines = {}
  for i, entry in ipairs(entries) do
    if i > Queries.MAX_ROWS then
      table.insert(lines, ns.muted('...and ' .. (#entries - Queries.MAX_ROWS) .. ' more. Narrow it down with search.'))
      break
    end
    table.insert(lines, Queries.formatEntry(entry))
  end
  if #entries == 0 then table.insert(lines, ns.muted('Nothing remembered here yet.')) end
  return lines, #entries
end
