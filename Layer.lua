-- Which of the game's layers the window sits on. WoW has no window focus, so every mouse press is looked at: a press
-- on another window puts ours behind it, and a press on ours (or opening it) brings it back to the front. A press on
-- the game world changes nothing. Only our own window's layer is ever changed.
local ADDON, ns = ...
local Layer = {}
ns.Layer = Layer

local FRONT = "FULLSCREEN_DIALOG" -- above a fullscreen world map
local ORDER = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
local RANK = {}
for i, s in ipairs(ORDER) do RANK[s] = i end

-- Our own frames outside the window: pressing them must not move it (the minimap button then decides what to do).
local NEUTRAL = { QuestThreadLinkFrame = true, QuestThreadMinimapButton = true, QuestThreadMinimapMenu = true }

local window, behind

function Layer.Attach(f)
  window, behind = f, false
  f:SetFrameStrata(FRONT)
  f:SetToplevel(true)
end

function Layer.IsBehind() return behind and true or false end

function Layer.Front()
  if not window then return end
  if behind then
    behind = false
    window:SetFrameStrata(FRONT)
  end
  window:Raise()
end

-- Behind a window on that layer: one layer under it, never under LOW (and at the bottom of the layer it lands on).
function Layer.Behind(strata)
  if not window or not window:IsShown() then return end
  local rank = (RANK[strata] or RANK.MEDIUM) - 1
  behind = true
  window:SetFrameStrata(ORDER[math.max(RANK.LOW, math.min(rank, RANK.FULLSCREEN))])
  window:Lower()
end

-- We just opened another window (the map, the Dungeon Journal) from ours: let it be seen.
function Layer.Yield(other)
  if other and other.IsShown and other:IsShown() and other.GetFrameStrata then Layer.Behind(other:GetFrameStrata()) end
end

-- What was pressed: "ours", "window" and the lowest layer on the way up to the screen, or nil (the world, nothing,
-- or one of our own buttons).
local function Classify(focus)
  local f, low, depth = focus, nil, 0
  while f and f ~= UIParent and f ~= WorldFrame and depth < 40 do
    if f.IsForbidden and f:IsForbidden() then return nil end
    if f == window then return "ours" end
    local name = f.GetName and f:GetName()
    if name and NEUTRAL[name] then return nil end
    local s = f.GetFrameStrata and f:GetFrameStrata()
    if RANK[s] and (not low or RANK[s] < RANK[low]) then low = s end
    f = f.GetParent and f:GetParent()
    depth = depth + 1
  end
  if low then return "window", low end
end

local function Focus()
  if GetMouseFoci then
    local t = GetMouseFoci()
    return t and t[1]
  end
  return GetMouseFocus and GetMouseFocus()
end

local function OnPress()
  if not window or not window:IsShown() then return end
  local what, strata = Classify(Focus())
  if what == "ours" then Layer.Front()
  elseif what == "window" then Layer.Behind(strata) end
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_DOWN")
ev:SetScript("OnEvent", function() pcall(OnPress) end)
