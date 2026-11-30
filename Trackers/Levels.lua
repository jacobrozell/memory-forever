--[[
Level-ups: stores date, zone, subzone and moment per level, and takes a
screenshot with a caption (memory.screenshotOnLevelUp).
]]
local _, ns = ...

ns.Trackers.register('levels', {
  label = 'Level-ups',
  events = { 'PLAYER_LEVEL_UP' },
  setup = function(on)
    on('PLAYER_LEVEL_UP', function(_, newLevel)
      if not ns.Repository.isReady() then return end
      -- UnitLevel can still return the old level during this event
      local level = tonumber(ns.Safe.value(newLevel)) or tonumber(ns.Safe.api('UnitLevel', 'player'))
      if not level then return end
      local char = ns.Repository.char()
      local bag = char and type(char.levels) == 'table' and char.levels
      if bag then
        local existing = bag[level] or bag[tostring(level)]
        if type(existing) == 'table' and type(existing.date) == 'string' and existing.date ~= '' then
          bag[level] = existing
          bag[tostring(level)] = nil
          return
        end
      end
      local snapshot = ns.MemoryString.capture({ level = level })
      ns.Repository.storeLevel(level, snapshot)
      if ns.Settings.get('screenshotOnLevelUp') then
        ns.Reminders.screenshot(string.format('Reached level %d on %s', level, ns.Util.formatDate(snapshot.date)))
      end
      if ns.Forever and ns.Forever.levels[level] then ns.Forever.say(ns.Forever.levels[level]) end
    end)
  end,
})
