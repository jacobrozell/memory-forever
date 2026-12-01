--[[
Reads and writes the current character's memories. Characters are keyed by
realm name and player GUID, as in the original addon.

Since the 2026-11-20 Forever hotfix, GetRealmName() returns "". When the client
gives no realm, we keep using the realm key that already holds this GUID, or
FALLBACK_REALM for a brand-new character.
]]
local _, ns = ...

local Repository = {}
ns.Repository = Repository

Repository.CATEGORIES = { 'misc', 'npcs', 'players', 'zones', 'items', 'deaths', 'levels' }
Repository.FALLBACK_REALM = 'Forever'

local current

local function isLeaf(value)
  return type(value) == 'table' and type(value.x) == 'number'
end
Repository.isLeaf = isLeaf

--[[
Realm string from the client, or nil when blank/hidden (Forever hotfix).
]]
function Repository.clientRealm()
  return ns.Safe.str(ns.Safe.api('GetRealmName'))
end

--[[
Finds which saved realm key already holds this GUID.
]]
function Repository.findRealmForGuid(guid)
  if not ns.db or type(ns.db.realms) ~= 'table' or not guid then return nil end
  for realm, players in pairs(ns.db.realms) do
    if type(realm) == 'string' and type(players) == 'table' and type(players[guid]) == 'table' then
      return realm
    end
  end
  return nil
end

--[[
Realm key for saving. Prefers the live name, then an existing GUID match, then
FALLBACK_REALM.
]]
function Repository.resolveRealm(guid)
  local live = Repository.clientRealm()
  if live then return live end
  return Repository.findRealmForGuid(guid) or Repository.FALLBACK_REALM
end

--[[
Selects (and creates if needed) the character's memory table.
]]
function Repository.bind(realm, guid, name, class)
  if not ns.db or not guid then return nil end
  if not realm or realm == '' then
    realm = Repository.resolveRealm(guid)
  end
  local players = ns.db.realms[realm]
  if type(players) ~= 'table' then
    players = {}
    ns.db.realms[realm] = players
  end
  local char = players[guid]
  if type(char) ~= 'table' then
    char = {}
    players[guid] = char
  end
  for _, category in ipairs(Repository.CATEGORIES) do
    if type(char[category]) ~= 'table' then char[category] = {} end
  end
  char.meta = type(char.meta) == 'table' and char.meta or {}
  char.meta.name = name or char.meta.name
  char.meta.class = class or char.meta.class
  current = char
  return char
end

function Repository.char()
  return current
end

function Repository.isReady()
  return current ~= nil
end

--[[
Walks to the leaf for (category, path, interaction). With create, missing
tables are created. Returns the leaf table or nil.
]]
function Repository.node(category, path, interaction, create)
  if not current then return nil end
  local node = current[category]
  if type(node) ~= 'table' then return nil end
  for i = 1, #path do
    local key = path[i]
    if key == nil then return nil end
    local nextNode = node[key]
    if isLeaf(nextNode) then return nil end
    if nextNode == nil then
      if not create then return nil end
      nextNode = {}
      node[key] = nextNode
    elseif type(nextNode) ~= 'table' then
      return nil
    end
    node = nextNode
  end
  local leaf = node[interaction]
  if isLeaf(leaf) then return leaf end
  if type(leaf) == 'table' and (leaf.first ~= nil or leaf.last ~= nil) then
    local count = tonumber(leaf.x)
    if not count or count ~= count or count < 0 or count == math.huge then count = 0 end
    leaf.x = count
    return leaf
  end
  -- a value already stored here is kept; this memory is skipped
  if type(leaf) == 'table' then
    if next(leaf) ~= nil then return nil end
  elseif leaf ~= nil then
    return nil
  end
  if not create then return nil end
  leaf = { first = -1, last = -1, x = 0 }
  node[interaction] = leaf
  return leaf
end

--[[
Returns the stored memory (an empty one when it never happened). Unlike the
original addon this never creates data as a side effect.
]]
function Repository.get(category, path, interaction)
  return ns.Memory.new(category, path, interaction, Repository.node(category, path, interaction, false))
end

--[[
Records that something happened x times now. Returns the updated leaf.
]]
function Repository.store(category, path, interaction, x, snapshot)
  local leaf = Repository.node(category, path, interaction, true)
  if not leaf then return nil end
  local value = (snapshot or ns.MemoryString.capture()):toString()
  if not ns.MemoryString.parse(leaf.first) then leaf.first = value end
  leaf.last = value
  local count = tonumber(leaf.x)
  local added = tonumber(x)
  if not count or count ~= count or count == math.huge or count == -math.huge then count = 0 end
  if not added or added ~= added or added == math.huge or added == -math.huge then added = 1 end
  leaf.x = count + added
  return leaf
end

--[[
The place table for a zone, or for a subzone when one is given. Extra numbers
on this table (time spent, quests handed in) sit beside the visit memory.
]]
function Repository.placeNode(zone, subZone, create)
  if not current or not zone or zone == '' then return nil end
  local path = { zone }
  if subZone and subZone ~= '' and subZone ~= zone then
    path = { zone, 'subzones', subZone }
  end
  local node = current.zones
  if type(node) ~= 'table' then return nil end
  for i = 1, #path do
    local key = path[i]
    local nextNode = node[key]
    if isLeaf(nextNode) then return nil end
    if type(nextNode) ~= 'table' then
      if not create then return nil end
      nextNode = {}
      node[key] = nextNode
    end
    node = nextNode
  end
  return node
end

function Repository.addPlaceTime(zone, subZone, seconds)
  seconds = math.floor(tonumber(seconds) or 0)
  if seconds < 1 then return end
  local node = Repository.placeNode(zone, subZone, true)
  if not node then return end
  node.seconds = (tonumber(node.seconds) or 0) + seconds
end

function Repository.placeSeconds(zone, subZone)
  local node = Repository.placeNode(zone, subZone, false)
  return node and tonumber(node.seconds) or 0
end

function Repository.addPlaceQuests(zone, subZone, count)
  local node = Repository.placeNode(zone, subZone, true)
  if not node then return end
  node.quests = (tonumber(node.quests) or 0) + (count or 1)
end

function Repository.placeQuests(zone, subZone)
  local node = Repository.placeNode(zone, subZone, false)
  return node and tonumber(node.quests) or 0
end

--[[
Calls fn(zone, subZone, node) for the zone node and each subzone node.
subZone is nil on the zone itself.
]]
function Repository.walkPlaces(fn)
  if not current or type(current.zones) ~= 'table' then return end
  for zone, zoneNode in pairs(current.zones) do
    if type(zone) == 'string' and type(zoneNode) == 'table' and not isLeaf(zoneNode) then
      fn(zone, nil, zoneNode)
      local subs = zoneNode.subzones
      if type(subs) == 'table' and not isLeaf(subs) then
        for subZone, subNode in pairs(subs) do
          if type(subZone) == 'string' and type(subNode) == 'table' and not isLeaf(subNode) then
            fn(zone, subZone, subNode)
          end
        end
      end
    end
  end
end

--[[
How many named areas this character has discovered in a zone.
]]
function Repository.areasDiscovered(zone)
  if not current or type(current.zones) ~= 'table' or not zone then return 0 end
  local zoneNode = current.zones[zone]
  local bag = type(zoneNode) == 'table' and not isLeaf(zoneNode) and zoneNode.discoveries
  if type(bag) ~= 'table' or isLeaf(bag) then return 0 end
  local count = 0
  for _, node in pairs(bag) do
    if type(node) == 'table' and isLeaf(node.discover) and node.discover.x > 0 then
      count = count + 1
    end
  end
  return count
end

--[[
All memories stored directly under a path (one per interaction type).
]]
function Repository.list(category, path)
  local memories = {}
  if not current or type(current[category]) ~= 'table' then return memories end
  local node = current[category]
  for i = 1, #path do
    node = node[path[i]]
    if type(node) ~= 'table' or isLeaf(node) then return memories end
  end
  for interaction, leaf in pairs(node) do
    if isLeaf(leaf) and leaf.x > 0 then
      table.insert(memories, ns.Memory.new(category, path, interaction, leaf))
    end
  end
  table.sort(memories, function(a, b) return tostring(a.interaction) < tostring(b.interaction) end)
  return memories
end

--[[
Calls fn(memory) for every stored memory in a category (recursively).
]]
function Repository.walk(category, fn)
  if not current or type(current[category]) ~= 'table' then return end
  local function visit(node, path)
    for key, value in pairs(node) do
      if isLeaf(value) then
        if value.x > 0 then
          local copy = {}
          for i = 1, #path do copy[i] = path[i] end
          fn(ns.Memory.new(category, copy, key, value))
        end
      elseif type(value) == 'table' then
        table.insert(path, key)
        visit(value, path)
        table.remove(path)
      end
    end
  end
  visit(current[category], {})
end

-- levels ---------------------------------------------------------------------

--[[
Memory 1.x stored level keys as strings ("2"). Prefer the numeric key and
fold a string twin into it so the journal does not list the level twice.
]]
local function levelRow(levels, level)
  local existing = levels[level]
  local asString = levels[tostring(level)]
  if type(existing) ~= 'table' and type(asString) == 'table' then
    levels[level] = asString
    levels[tostring(level)] = nil
    existing = asString
  elseif type(existing) == 'table' and type(asString) == 'table' and existing ~= asString then
    levels[tostring(level)] = nil
  elseif type(asString) == 'table' and existing == asString then
    levels[tostring(level)] = nil
  end
  return existing
end

function Repository.storeLevel(level, snapshot)
  if not current then return end
  level = tonumber(level)
  if not level then return end
  if type(current.levels) ~= 'table' then current.levels = {} end
  local existing = levelRow(current.levels, level)
  if type(existing) == 'table' and type(existing.date) == 'string' and existing.date ~= '' then
    return existing
  end
  current.levels[level] = {
    date = snapshot.date,
    zone = snapshot.zone or '-',
    subZone = snapshot.subZone or '-',
    moment = snapshot.moment or 0,
  }
  current.levels[tostring(level)] = nil
end

function Repository.levels()
  local levels = {}
  local seen = {}
  if not current or type(current.levels) ~= 'table' then return levels end
  for level, data in pairs(current.levels) do
    local n = tonumber(level)
    if n and type(data) == 'table' and not seen[n] then
      seen[n] = true
      levelRow(current.levels, n)
      local row = current.levels[n] or data
      table.insert(levels, {
        level = n,
        date = row.date,
        zone = row.zone ~= '-' and row.zone or nil,
        subZone = row.subZone ~= '-' and row.subZone or nil,
        moment = tonumber(row.moment),
      })
    end
  end
  table.sort(levels, function(a, b) return a.level < b.level end)
  return levels
end
