--[[
Flight paths. Counts a completed taxi ride when UnitOnTaxi goes from true to
false. Very short hops under 3 seconds are ignored (mount glitches / cancels).
]]
local _, ns = ...

local Flights = { active = nil }
ns.Flights = Flights

function Flights.check()
  if not ns.Repository.isReady() then return end
  local taxi = ns.Safe.api('UnitOnTaxi', 'player') == true
  if taxi then
    if not Flights.active then
      Flights.active = { at = ns.Events.now() }
    end
    return
  end
  if not Flights.active then return end
  local started = Flights.active.at or ns.Events.now()
  Flights.active = nil
  if ns.Events.now() - started < 3 then return end
  ns.record({
    category = 'misc', path = {}, interaction = 'flight', quiet = true,
    verbs = { past = 'took a flight', present = 'take a flight', subject = 'the skies' },
  })
end

ns.Trackers.register('flights', {
  label = 'Flight paths',
  apis = { 'UnitOnTaxi' },
  events = { 'PLAYER_CONTROL_GAINED', 'PLAYER_ENTERING_WORLD' },
  setup = function(on)
    local function check() Flights.check() end
    on('PLAYER_CONTROL_GAINED', check)
    on('PLAYER_ENTERING_WORLD', check)
    on('PLAYER_STOPPED_MOVING', check)
    on('ZONE_CHANGED_NEW_AREA', check)
    Flights.check()
  end,
})
