--[[
Settings window. Matches the journal's flat dark panel. Grouped into Display,
Reminders, Screenshots and Interface. Also registers a thin Blizzard Settings
entry (Options > AddOns) that opens the same window. Every option is still
reachable through '/mem set'.
]]
local _, ns = ...

local Options = {}
ns.Options = Options

local WIDTH, HEIGHT = 460, 540
local frame
local refreshers = {}
local cursorY

local STYLE_LABELS = { chat = 'Chat', toast = 'Pop-up', both = 'Chat + pop-up', off = 'Off' }

local function goldBorder(panel)
  if not panel.SetBackdrop then return end
  panel:SetBackdrop({
    bgFile = 'Interface\\Buttons\\WHITE8X8',
    edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
    tile = true, tileSize = 8, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  panel:SetBackdropColor(0.07, 0.07, 0.07, 0.94)
  panel:SetBackdropBorderColor(0.78, 0.64, 0.28, 0.95)
end

local function refreshAll()
  for _, refresh in ipairs(refreshers) do refresh() end
end

local function addSection(title)
  cursorY = cursorY - 14
  local header = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  header:SetPoint('TOPLEFT', frame, 'TOPLEFT', 24, cursorY)
  header:SetText(title)

  local rule = frame:CreateTexture(nil, 'ARTWORK')
  if rule.SetColorTexture then
    rule:SetColorTexture(0.78, 0.64, 0.28, 0.35)
  elseif rule.SetTexture then
    rule:SetTexture('Interface\\Buttons\\WHITE8X8')
    if rule.SetVertexColor then rule:SetVertexColor(0.78, 0.64, 0.28, 0.35) end
  end
  rule:SetHeight(1)
  rule:SetPoint('LEFT', header, 'RIGHT', 10, 0)
  rule:SetPoint('RIGHT', frame, 'RIGHT', -28, 0)

  cursorY = cursorY - 20
  return header
end

local function addCheckbox(key, label, onChange)
  local check = CreateFrame('CheckButton', nil, frame, 'UICheckButtonTemplate')
  check:SetPoint('TOPLEFT', frame, 'TOPLEFT', 22, cursorY)
  local text = frame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  text:SetPoint('LEFT', check, 'RIGHT', 4, 0)
  text:SetText(label)
  check:SetScript('OnClick', function(self)
    ns.Settings.set(key, self:GetChecked() and true or false)
    if onChange then onChange() end
  end)
  table.insert(refreshers, function() check:SetChecked(ns.Settings.get(key) and true or false) end)
  cursorY = cursorY - 26
  return check
end

local function addStepper(key, label, step, asPercent)
  local text = frame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  text:SetPoint('TOPLEFT', frame, 'TOPLEFT', 30, cursorY)

  local minus = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
  minus:SetSize(24, 20)
  minus:SetPoint('LEFT', text, 'RIGHT', 10, 0)
  minus:SetText('-')

  local plus = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
  plus:SetSize(24, 20)
  plus:SetPoint('LEFT', minus, 'RIGHT', 4, 0)
  plus:SetText('+')

  local function show()
    local value = ns.Settings.get(key) or 0
    local shown = asPercent and (math.floor(value * 100 + 0.5) .. '%') or tostring(math.floor(value + 0.5))
    text:SetText(label .. ': ' .. ns.highlight(shown))
  end
  local function change(delta)
    ns.Settings.set(key, (ns.Settings.get(key) or 0) + delta)
    show()
  end
  minus:SetScript('OnClick', function() change(-step) end)
  plus:SetScript('OnClick', function() change(step) end)
  table.insert(refreshers, show)
  cursorY = cursorY - 24
  return text
end

local function addStyleRow()
  local styleLabel = frame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  styleLabel:SetPoint('TOPLEFT', frame, 'TOPLEFT', 30, cursorY)
  styleLabel:SetText('Where reminders appear')

  local style = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
  style:SetSize(130, 22)
  style:SetPoint('LEFT', styleLabel, 'RIGHT', 10, 0)
  style:SetScript('OnClick', function(self)
    local values = ns.Settings.DEFINITIONS.reminderStyle.values
    local currentValue = ns.Settings.get('reminderStyle')
    for i, value in ipairs(values) do
      if value == currentValue then
        ns.Settings.set('reminderStyle', values[(i % #values) + 1])
        break
      end
    end
    self:SetText(STYLE_LABELS[ns.Settings.get('reminderStyle')])
  end)
  table.insert(refreshers, function() style:SetText(STYLE_LABELS[ns.Settings.get('reminderStyle')]) end)
  cursorY = cursorY - 26
  return style
end

local function buildWindow()
  frame = CreateFrame('Frame', 'MemoryForeverOptions', UIParent, 'BackdropTemplate')
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetPoint('CENTER')
  frame:SetFrameStrata('DIALOG')
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag('LeftButton')
  frame:SetScript('OnDragStart', frame.StartMoving)
  frame:SetScript('OnDragStop', frame.StopMovingOrSizing)
  goldBorder(frame)
  frame:Hide()
  if type(UISpecialFrames) == 'table' then table.insert(UISpecialFrames, 'MemoryForeverOptions') end

  local title = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
  title:SetPoint('TOP', frame, 'TOP', 0, -16)
  title:SetText(ns.NAME)

  local subtitle = frame:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  subtitle:SetPoint('TOP', title, 'BOTTOM', 0, -2)
  subtitle:SetText('Settings  ·  ' .. ns.VERSION)

  local close = CreateFrame('Button', nil, frame, 'UIPanelCloseButton')
  close:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -6, -6)

  cursorY = -48

  addSection('Display')
  addCheckbox('showInTooltips', 'Show memories in tooltips')

  addSection('Reminders')
  addStyleRow()
  addStepper('printChance', 'Reminder chance', 0.05, true)
  addCheckbox('placeToasts', 'Story pop-ups for places, deaths, runs, gear, and campfires')
  addStepper('placeToastCooldown', 'Same place pop-up cooldown (minutes)', 5, false)

  addSection('Screenshots')
  addCheckbox('screenshotOnLevelUp', 'Screenshot on level up')
  local achievementShot = addCheckbox('screenshotOnAchievement', 'Screenshot on achievement')
  table.insert(refreshers, function()
    local on = ns.Trackers and ns.Trackers.status and ns.Trackers.status.achievements == 'on'
    if achievementShot.SetEnabled then
      achievementShot:SetEnabled(on and true or false)
    elseif achievementShot.Enable and achievementShot.Disable then
      if on then achievementShot:Enable() else achievementShot:Disable() end
    end
    if not on then achievementShot:SetChecked(false) end
  end)
  addStepper('screenshotChance', 'Random screenshot chance', 0.01, true)

  addSection('Interface')
  addCheckbox('minimapButton', 'Show minimap button', function() ns.MinimapButton.update() end)

  local journal = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
  journal:SetSize(140, 24)
  journal:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 24, 36)
  journal:SetText('Open journal')
  journal:SetScript('OnClick', function()
    frame:Hide()
    ns.Journal.open()
  end)

  local resetToast = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
  resetToast:SetSize(160, 24)
  resetToast:SetPoint('LEFT', journal, 'RIGHT', 8, 0)
  resetToast:SetText('Reset pop-up position')
  resetToast:SetScript('OnClick', function()
    ns.Toast.resetPosition()
    ns.print('Pop-up position reset. Drag a pop-up to move it again.')
  end)

  local credit = frame:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  credit:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 24, 14)
  credit:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -24, 14)
  credit:SetJustifyH('LEFT')
  credit:SetText('By Jacob Rozell. Based on Memory by Adriano Castro. Slash: /mem')

  frame:SetScript('OnShow', refreshAll)
end

local function buildBlizzardBridge()
  local panel = CreateFrame('Frame')
  panel.name = ns.NAME

  local title = panel:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
  title:SetPoint('TOPLEFT', panel, 'TOPLEFT', 16, -16)
  title:SetText(ns.NAME)

  local body = panel:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
  body:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -12)
  body:SetWidth(420)
  body:SetJustifyH('LEFT')
  body:SetText('Settings live in a dedicated window, grouped by Display, Reminders, Screenshots and Interface. You can also right-click the minimap button or type /mem options.')

  local open = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
  open:SetSize(160, 24)
  open:SetPoint('TOPLEFT', body, 'BOTTOMLEFT', 0, -16)
  open:SetText('Open settings')
  open:SetScript('OnClick', function() Options.open() end)

  if Settings and type(Settings.RegisterCanvasLayoutCategory) == 'function' then
    local registered = Settings.RegisterCanvasLayoutCategory(panel, ns.NAME)
    Settings.RegisterAddOnCategory(registered)
  elseif type(InterfaceOptions_AddCategory) == 'function' then
    InterfaceOptions_AddCategory(panel)
  end
end

local function build()
  buildWindow()
  local ok, err = pcall(buildBlizzardBridge)
  if not ok then ns.Events.report(err) end
end

function Options.setup()
  if frame ~= nil then return frame ~= false end
  local ok, err = pcall(build)
  if not ok then
    frame = false
    ns.Events.report(err)
    return false
  end
  return true
end

function Options.open()
  if not Options.setup() then
    ns.print('Options panel unavailable. Use /mem set <key> <value> (see /mem settings).')
    return false
  end
  if frame then
    refreshAll()
    frame:Show()
    return true
  end
  return false
end

function Options.toggle()
  if frame and frame:IsShown() then
    frame:Hide()
    return
  end
  Options.open()
end

function Options.isShown()
  return frame and frame:IsShown() or false
end
