--[[
A small pop-up near the top of the screen ("You've been to Goldshire 7
times"). Drag to move (position is saved). Click to dismiss. Falls back to
chat if the frame can't be built.
]]
local _, ns = ...

local Toast = {}
ns.Toast = Toast

local frame, title, body
local token = 0
local dragging = false

local DEFAULT_X = 0
local DEFAULT_Y = -150

local function applyPoint()
  if not frame then return end
  local x = ns.Settings and ns.Settings.get('toastOffsetX')
  local y = ns.Settings and ns.Settings.get('toastOffsetY')
  if type(x) ~= 'number' then x = DEFAULT_X end
  if type(y) ~= 'number' then y = DEFAULT_Y end
  frame:ClearAllPoints()
  frame:SetPoint('TOP', UIParent, 'TOP', x, y)
end

local function savePoint()
  if not frame or not ns.Settings then return end
  local left = frame.GetLeft and frame:GetLeft()
  local bottom = frame.GetBottom and frame:GetBottom()
  local width = frame.GetWidth and frame:GetWidth()
  local height = frame.GetHeight and frame:GetHeight()
  local parentWidth = UIParent and UIParent.GetWidth and UIParent:GetWidth()
  local parentHeight = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  if not left or not bottom or not width or not height or not parentWidth or not parentHeight then
    return
  end
  local offsetX = (left + width / 2) - (parentWidth / 2)
  local offsetY = (bottom + height) - parentHeight
  ns.Settings.set('toastOffsetX', offsetX)
  ns.Settings.set('toastOffsetY', offsetY)
end

local function build()
  frame = CreateFrame('Frame', 'MemoryForeverToast', UIParent, 'BackdropTemplate')
  frame:SetSize(420, 64)
  frame:SetFrameStrata('HIGH')
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag('LeftButton')
  applyPoint()
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = 'Interface\\Buttons\\WHITE8X8',
      edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
      tile = true, tileSize = 8, edgeSize = 14,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0.07, 0.07, 0.07, 0.94)
    frame:SetBackdropBorderColor(0.78, 0.64, 0.28, 0.95)
  end

  local icon = frame:CreateTexture(nil, 'ARTWORK')
  icon:SetSize(36, 36)
  icon:SetPoint('TOPLEFT', frame, 'TOPLEFT', 12, -14)
  icon:SetTexture('Interface\\Icons\\INV_Misc_Book_09')

  title = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  title:SetPoint('TOPLEFT', icon, 'TOPRIGHT', 10, 0)
  title:SetPoint('RIGHT', frame, 'RIGHT', -12, 0)
  title:SetJustifyH('LEFT')

  body = frame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
  body:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -4)
  body:SetWidth(348)
  body:SetJustifyH('LEFT')
  body:SetJustifyV('TOP')
  if body.SetWordWrap then body:SetWordWrap(true) end
  if body.SetSpacing then body:SetSpacing(2) end

  frame:SetScript('OnDragStart', function(self)
    dragging = true
    if self.StartMoving then self:StartMoving() end
  end)
  frame:SetScript('OnDragStop', function(self)
    if self.StopMovingOrSizing then self:StopMovingOrSizing() end
    savePoint()
    applyPoint()
    -- drop the flag after this click finishes so OnMouseUp does not dismiss
    if ns.Events and ns.Events.after then
      ns.Events.after(0, function() dragging = false end)
    else
      dragging = false
    end
  end)
  frame:SetScript('OnMouseUp', function(self)
    if dragging then return end
    self:Hide()
  end)
  frame:SetScript('OnEnter', function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, 'ANCHOR_BOTTOM')
    GameTooltip:AddLine(ns.NAME)
    GameTooltip:AddLine('Drag to move. Click to dismiss.', 1, 1, 1)
    GameTooltip:Show()
  end)
  frame:SetScript('OnLeave', function()
    if GameTooltip then GameTooltip:Hide() end
  end)
  frame:Hide()
end

function Toast.show(heading, text, duration)
  if not frame then
    local ok = pcall(build)
    if not ok then frame = false end
  end
  if not frame then
    ns.print(heading and (heading .. ' - ' .. text) or text)
    return
  end

  title:SetText(heading or ns.NAME)
  body:SetText(text or '')
  local bodyHeight = (body.GetStringHeight and body:GetStringHeight()) or 14
  frame:SetHeight(math.max(64, 52 + bodyHeight))
  applyPoint()
  if not duration then
    duration = math.min(14, 6 + math.floor(#(text or '') / 40))
  end
  frame:SetAlpha(1)
  frame:Show()

  token = token + 1
  local mine = token
  ns.Events.after(duration or 6, function()
    if token ~= mine or not frame:IsShown() then return end
    if type(UIFrameFadeOut) == 'function' then
      UIFrameFadeOut(frame, 1, 1, 0)
      ns.Events.after(1.05, function()
        if token == mine then frame:Hide() end
      end)
    else
      frame:Hide()
    end
  end)
end

function Toast.isShown()
  return frame and frame:IsShown() or false
end

function Toast.resetPosition()
  if ns.Settings then
    ns.Settings.set('toastOffsetX', DEFAULT_X)
    ns.Settings.set('toastOffsetY', DEFAULT_Y)
  end
  applyPoint()
end
