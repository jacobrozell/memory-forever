local H, WoW = ...
local describe, it = H.describe, H.it

local function session()
  local ctl = WoW.start()
  ctl.units.npc = { guid = 'Creature-0-1-2-3-240-0001', name = 'Marshal Dughan' }
  ctl.event('GOSSIP_SHOW')
  ctl.event('PLAYER_DEAD')
  ctl.event('PLAYER_LEVEL_UP', 11)
  ctl.event('CHAT_MSG_LOOT', 'You receive loot: |cffffffff|Hitem:2589::|h[Linen Cloth]|h|r.', 'Tester')
  ctl.advance(400)
  ctl.moveTo('Westfall', 'Sentinel Hill')
  ctl.advance(400)
  ctl.moveTo('Elwynn Forest', 'Goldshire')
  return ctl
end

describe('Queries', function()
  it('computes stats', function()
    local ctl = session()
    local s = ctl.ns.Queries.stats()
    H.eq(s.deaths, 1)
    H.eq(s.zones, 2)
    H.eq(s.subzones, 2)
    H.eq(s.mostVisited.label, 'Goldshire, Elwynn Forest')
    H.eq(s.mostVisited.x, 2)
    H.eq(s.deadliest.label, 'Goldshire, Elwynn Forest')
    H.eq(s.npcs, 1)
    H.eq(s.itemsLooted, 1)
    H.eq(s.mostLooted.label, 'Linen Cloth')
    H.eq(s.mostTalked.label, 'Marshal Dughan')
    H.eq(s.levels, 1)
    H.eq(s.logins, 1)
    H.eq(s.since, '26-11-12')
  end)

  it('names favorites, runs, camps, flights, spending and moments in stats', function()
    local ctl = WoW.start()
    ctl.units.npc = { guid = 'Creature-0-1-2-3-240-0001', name = 'Marshal Dughan' }
    ctl.event('GOSSIP_SHOW')
    ctl.advance(601)
    ctl.event('GOSSIP_SHOW')
    ctl.units.target = { guid = 'Creature-0-1-2-3-6-0001', name = 'Kobold Vermin', canAttack = true }
    ctl.event('PLAYER_REGEN_DISABLED')
    ctl.event('PLAYER_REGEN_ENABLED')
    ctl.units.target = { guid = 'Creature-0-1-2-3-6-0002', name = 'Kobold Vermin', canAttack = true }
    ctl.event('PLAYER_REGEN_DISABLED')
    ctl.event('PLAYER_REGEN_ENABLED')
    ctl.event('CHAT_MSG_LOOT', 'You receive loot: |cffffffff|Hitem:2589::|h[Linen Cloth]|h|r.', 'Tester')
    ctl.event('CHAT_MSG_LOOT', 'You receive loot: |cffffffff|Hitem:2589::|h[Linen Cloth]|h|r.', 'Tester')
    ctl.slash('moment "Leveling with Sam"')
    ctl.inInstance = true
    ctl.moveTo('The Stockade', '')
    ctl.advance(20)
    ctl.inInstance = false
    ctl.moveTo('Stormwind City', '')
    ctl.inInstance = true
    ctl.advance(20)
    ctl.moveTo('The Stockade', '')
    ctl.advance(20)
    ctl.inInstance = false
    ctl.moveTo('Elwynn Forest', 'Goldshire')
    ctl.groupSize = 2
    ctl.units.party1 = { guid = 'Player-1-00000002', name = 'Sam', realm = 'Forever Realm' }
    ctl.buffs = { { name = 'Camping' }, { name = 'Sharpening Wheel' } }
    ctl.event('UNIT_AURA', 'player')
    ctl.onTaxi = true
    ctl.event('ZONE_CHANGED_NEW_AREA')
    ctl.advance(5)
    ctl.onTaxi = false
    ctl.event('PLAYER_CONTROL_GAINED')
    ctl.money = 50000
    ctl.units.npc = { guid = 'Creature-0-1-2-3-45-0001', name = 'Quartermaster Lewis' }
    ctl.event('MERCHANT_SHOW')
    ctl.money = 40000
    ctl.event('PLAYER_MONEY')
    ctl.units.npc = { guid = 'Creature-0-1-2-3-240-0001', name = 'Marshal Dughan' }
    ctl.event('QUEST_COMPLETE')
    ctl.event('QUEST_TURNED_IN', 123, 100, 0)
    ctl.ns.Repository.addPlaceTime('Elwynn Forest', 'Goldshire', 120)
    ctl.ns.Repository.addPlaceTime('Westfall', nil, 30)
    ctl.advanceDays(3)
    local s = ctl.ns.Queries.stats()
    H.eq(s.mostTalked.label, 'Marshal Dughan')
    H.eq(s.mostTalked.x >= 2, true)
    H.eq(s.mostFought.label, 'Kobold Vermin')
    H.eq(s.mostLooted.label, 'Linen Cloth')
    H.eq(s.mostLooted.x, 2)
    H.eq(s.runs, 2)
    H.eq(s.runKinds, 1)
    H.eq(s.mostRun.label, 'The Stockade')
    H.eq(s.camps, 1)
    H.eq(s.campFeatures, 1)
    H.eq(s.mostFeature.label, 'Sharpening Wheel')
    H.eq(s.mostCampedWith.label, 'Sam')
    H.eq(s.flights, 1)
    H.eq(s.spent, 10000)
    H.eq(s.moments, 1)
    H.eq(s.busiestMoment.label, 'Leveling with Sam')
    H.eq(s.seconds >= 150, true)
    H.eq(s.longestStay.label, 'Goldshire, Elwynn Forest')
    H.eq(s.mostQuested.label, 'Goldshire, Elwynn Forest')
    H.eq(s.questNpcs, 1)
    H.eq(s.vendorNpcs, 1)
    H.eq(s.days, 3)
    H.eq(s.logins >= 1, true)
    local lines = ctl.ns.Queries.statsLines()
    H.contains(lines, 'Most talked to')
    H.contains(lines, 'Most fought')
    H.contains(lines, 'Most looted item')
    H.contains(lines, 'Dungeon and raid runs')
    H.contains(lines, 'Most run instance')
    H.contains(lines, 'Campfires')
    H.contains(lines, 'Camp features used')
    H.contains(lines, 'Most camped with')
    H.contains(lines, 'Flights taken')
    H.contains(lines, 'Gold spent at vendors')
    H.contains(lines, 'Vendors visited')
    H.contains(lines, 'Quest NPCs')
    H.contains(lines, 'Time in remembered places')
    H.contains(lines, 'Longest stay')
    H.contains(lines, 'Most quested place')
    H.contains(lines, 'Busiest moment')
    H.contains(lines, '3 days')
    H.contains(lines, 'Moments')
    H.contains(lines, 'Logins')
  end)

  it('names the player you grouped with most', function()
    local ctl = WoW.start()
    ctl.groupSize = 3
    ctl.units.party1 = { guid = 'Player-1-00000002', name = 'Sam' }
    ctl.units.party2 = { guid = 'Player-2-00000003', name = 'Alex', realm = 'Other Realm' }
    ctl.event('GROUP_ROSTER_UPDATE')
    ctl.advanceDays(1)
    ctl.groupSize = 2
    ctl.units.party2 = nil
    ctl.event('GROUP_ROSTER_UPDATE')
    local stats = ctl.ns.Queries.stats()
    H.eq(stats.players, 2)
    H.eq(stats.mostGrouped.label, 'Sam-ForeverRealm')
    H.eq(stats.mostGrouped.x, 2)
    ctl.slash('stats')
    H.contains(ctl.chatText(), 'Most grouped with')
    H.contains(ctl.chatText(), 'Sam-ForeverRealm (2)')
  end)

  it('sends a reminder to chat, a toast, both, or neither', function()
    local function remind(style)
      local ctl = WoW.start()
      ctl.randomValue = 0
      ctl.ns.Settings.set('printChance', 1)
      ctl.ns.Settings.set('reminderStyle', style)
      local shown = {}
      ctl.ns.Toast.show = function(_, text) table.insert(shown, text) end
      local before = #ctl.chat
      ctl.units.npc = { guid = 'Creature-0-1-2-3-240-0001', name = 'Marshal Dughan' }
      ctl.event('GOSSIP_SHOW')
      local added = {}
      for i = before + 1, #ctl.chat do table.insert(added, ctl.chat[i]) end
      return table.concat(added, '\n'), shown
    end

    local chat, toasts = remind('chat')
    H.contains(chat, 'Marshal Dughan')
    H.eq(#toasts, 0)
    chat, toasts = remind('toast')
    H.notContains(chat, 'Marshal Dughan')
    H.eq(#toasts, 1)
    chat, toasts = remind('both')
    H.contains(chat, 'Marshal Dughan')
    H.eq(#toasts, 1)
    chat, toasts = remind('off')
    H.notContains(chat, 'Marshal Dughan')
    H.eq(#toasts, 0)
  end)

  it('lists, filters and sorts journal entries', function()
    local ctl = session()
    local Q = ctl.ns.Queries
    local lines, total = Q.lines('zones', '', 'count')
    H.eq(total, 4)
    -- ties on count fall back to A-Z
    H.contains(lines[1], 'Elwynn Forest|r  visited 2')
    H.contains(lines[2], 'Goldshire, Elwynn Forest')
    H.contains(lines[4], 'Westfall')
    local filtered, count = Q.lines('zones', 'sentinel', 'name')
    H.eq(count, 1)
    H.contains(filtered[1], 'Sentinel Hill, Westfall')
    H.contains(Q.lines('npcs'), 'talked 1')
    H.contains(Q.lines('levels'), 'Level 11')
    H.contains(Q.lines('moments'), 'No moments yet')
    H.contains(Q.lines('deaths'), 'Goldshire, Elwynn Forest')
  end)

  it('builds the per-place timeline', function()
    local ctl = session()
    local lines, place = ctl.ns.Queries.here()
    H.eq(place, 'Goldshire, Elwynn Forest')
    H.contains(lines, 'Visited 2 times')
    H.contains(lines, 'Died here 1 time')
    H.contains(lines, 'First time I spoke with')
    H.contains(lines, 'reached level 11')
    H.contains(lines, 'First time I looted')
    H.contains(lines, 'First time I died')
  end)

  it('counts a zone that only has subzone visits, and includes business', function()
    local ctl = WoW.start()
    ctl.moveTo('Westfall', 'Sentinel Hill')
    ctl.units.npc = { guid = 'Creature-0-1-2-3-45-0001', name = 'Quartermaster Lewis' }
    ctl.event('MERCHANT_SHOW')
    ctl.event('PLAYER_MONEY')
    ctl.event('MERCHANT_CLOSED')
    local stats = ctl.ns.Queries.stats()
    H.eq(stats.zones >= 1, true)
    H.eq(stats.business >= 1, true)
    H.contains(ctl.ns.Queries.statsLines(), 'Business')
  end)
end)

describe('Commands', function()
  it('handles moments, settings, here, stats and status', function()
    local ctl = session()
    ctl.slash('moment "Leveling with Sam"')
    H.eq(ctl.ns.Moments.current(), 'Leveling with Sam')
    ctl.slash('addm "Second moment"')
    ctl.slash('getm')
    H.contains(ctl.chatText(), 'Current moment: ')
    H.contains(ctl.ns.Queries.lines('moments'), 'Second moment')
    H.contains(ctl.ns.Queries.lines('moments'), '(current)')
    ctl.slash('moment off')
    H.eq(ctl.ns.Moments.current(), nil)
    H.eq(ctl.char().currentMoment, nil)
    local again = WoW.start({ saved = ctl.saved() })
    H.eq(again.env.MemoryForeverDB.schemaVersion, 3)
    H.eq(again.env.MemoryForeverDB.moments[1], 'Leveling with Sam')
    H.eq(again.ns.Moments.current(), nil)
    H.eq(again.char().currentMoment, nil)
    ctl.slash('set printChance 50%')
    H.eq(ctl.ns.Settings.get('printChance'), 0.5)
    ctl.slash('set memory.showInTooltips 0')
    H.eq(ctl.ns.Settings.get('showInTooltips'), false)
    ctl.slash('get printChance')
    H.contains(ctl.chatText(), 'printChance = 0.5')
    ctl.slash('set nope 1')
    H.contains(ctl.chatText(), 'unknown setting')
    ctl.slash('settings')
    ctl.slash('here')
    ctl.slash('stats')
    ctl.slash('toast')
    ctl.slash('debug on')
    ctl.slash('bogus')
    H.contains(ctl.chatText(), 'Unknown command')
    H.noErrors(ctl)
  end)

  it('tokenizes quoted arguments', function()
    local ctl = WoW.start({ login = false })
    local tokens = ctl.ns.Commands.tokenize('addm "Hello there" x')
    H.eq(tokens[2], 'Hello there')
    H.eq(tokens[3], 'x')
  end)
end)

describe('UI', function()
  it('opens and drives the journal on every tab', function()
    local ctl = session()
    ctl.slash('')
    H.truthy(ctl.ns.Journal.isShown())
    for _, tab in ipairs(ctl.ns.Queries.TABS) do
      ctl.ns.Journal.open(tab.key)
      ctl.ns.Journal.refresh()
    end
    ctl.slash('journal')
    H.truthy(ctl.ns.Journal.isShown())
    ctl.slash('help')
    H.contains(ctl.chatText(), '/mem journal')
    H.noErrors(ctl)
  end)

  it('registers the options panel and opens it', function()
    local ctl = session()
    H.truthy(ctl.optionsCategory)
    ctl.slash('options')
    H.truthy(ctl.ns.Options.isShown())
    local panel = ctl.env.MemoryForeverOptions
    H.truthy(panel)
    panel._scripts.OnShow(panel)
    for _, frame in ipairs(ctl.frames) do
      if frame._parent == panel and frame._scripts.OnClick then
        frame._checked = not frame._checked
        frame:Click()
      end
    end
    H.noErrors(ctl)
  end)

  it('creates the minimap button and toggles it with the setting', function()
    local ctl = session()
    H.truthy(ctl.ns.MinimapButton.isShown())
    ctl.slash('set minimapButton off')
    H.falsy(ctl.ns.MinimapButton.isShown())
    ctl.env.MemoryForever_OnAddonCompartmentClick('MemoryForever', 'LeftButton')
    H.truthy(ctl.ns.Journal.isShown())
    H.noErrors(ctl)
  end)

  it('shows a toast and hides it after the timer', function()
    local ctl = WoW.start()
    ctl.ns.Toast.show('Goldshire', 'Hello')
    H.truthy(ctl.ns.Toast.isShown())
    ctl.runTimers()
    H.falsy(ctl.ns.Toast.isShown())
    H.noErrors(ctl)
  end)

  it('saves the toast position when dragged, and resets it', function()
    local ctl = WoW.start()
    ctl.ns.Toast.show('Goldshire', 'Hello')
    local toast = ctl.env.MemoryForeverToast
    H.truthy(toast)
    toast._scripts.OnDragStart(toast)
    toast._left = 100
    toast._bottom = 400
    toast._width = 420
    toast._height = 64
    toast._scripts.OnDragStop(toast)
    ctl.runTimers()
    H.eq(ctl.ns.Settings.get('toastOffsetX'), 100 + 210 - 500)
    H.eq(ctl.ns.Settings.get('toastOffsetY'), 400 + 64 - 700)
    ctl.slash('toast reset')
    H.eq(ctl.ns.Settings.get('toastOffsetX'), 0)
    H.eq(ctl.ns.Settings.get('toastOffsetY'), -150)
    H.noErrors(ctl)
  end)
end)
