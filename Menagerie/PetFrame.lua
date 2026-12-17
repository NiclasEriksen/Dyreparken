---@class Dyreparken
local ns = select(2, ...)

-- The pet frame (2026-11-11, the user): the pet that's out, on screen, with its name and your bond
-- with it. Optional, off by default (Settings: petFrame), on a transparent background. Only to look
-- at: it moves 1:1 as on the journal card (its own stage of Moves.lua: asleep at night, sitting,
-- playing dead, walking and running with you, a cheer at a new level; the once-a-day moments, a sulk
-- included, are the card's;
-- asleep while you're AFK: PF:Afk),
-- and a click opens the pet journal on its card (through a secure button: PF:Secure). Placed in Blizzard's Edit Mode (dragged while
-- it's open, and sized with the mouse wheel there: the spot and size saved per character,
-- char.petFrame; 2026-11-11, the user: "It would be optimal if we could resize it in edit mode").
--
-- How the model shows (docs/FOREVER_API.md, /dp probe api petframe, 2026-11-11): a ModelScene
-- of our own (ModelSceneMixinTemplate), set to the species' model scene and its "unwrapped" actor,
-- as Blizzard's card does; and the card's view insets for our height (the card: 0, 0, 300, -50 on
-- 386 px, the model's view 50 px below its bottom to 86 above), else the pet stands half out of the
-- top. The scene takes no mouse (it would rotate the pet): a button over it takes the clicks.
--
-- Which pet (PF:Pet): the one that's out, else the one you keep out ("Med deg", auto-summon on), so it
-- stays on screen while you're mounted or on a flight path, where the game puts it away and its lines
-- still come (2026-11-14, the user: "we want it to show on flight paths and mounted, as they have
-- reactions then also"). While you're mounted or on a flight path it's the last pet that was out, if one
-- was (2026-11-15, the user: a pet summoned by hand no longer turns into the Med deg one as you mount).
-- None while you're dead or a ghost: hidden for now (the user: "we'll think of
-- a creative way to use the frame during corpse runs later"), nor in a pet battle.
--
-- Dormant while off: no frame, no events. On: COMPANION_UPDATE (debounced: it fires for every
-- companion nearby), pet battles and death, to follow the pet; Bus BOND for the bar, ACTIVE_PET.
---@class Dyreparken.PetFrame
local PF = {}
ns.PetFrame = PF

PF.W, PF.H = 200, 170   -- the model's area; the name and the bar go under it ...
PF.FOOT = 50            -- ... in this much (2026-11-11: the level badge was snug against the bottom)
PF.MIN_SCALE, PF.MAX_SCALE, PF.SCALE_STEP = 0.5, 2, 0.05
PF.VIEW_TOP = 86        -- the card's view: 86 px above the scene's bottom ...
PF.VIEW_BOTTOM = -50    -- ... to 50 below it
-- The pet draws past the frame (2026-11-11, the user: "make the frame a bit bigger, put clickthrough
-- except for a rectangle in the middle around the pet ... In Edit Mode we only show the clickable
-- rectangle"): the frame is that rectangle (the click, Edit Mode's highlight, the saved spot), and
-- the scene reaches this far past its sides and top, taking no mouse, with the view kept where it
-- was so the pet stays the same size. Not with the frame art: the pet stays within the border.
PF.DRAW_X, PF.DRAW_TOP = 60, 80
-- What takes the mouse without the art (the click, the secure button, Edit Mode's highlight and drag): the frame
-- less these (left, right, top, bottom; 2026-11-16, the user: the pets stand by their feet and are smaller on
-- average now, "shrink the clickable box"). The frame, its saved spot and the pet's view stay as they were, so
-- nobody's pet moves. With the art, the whole box it draws.
PF.HIT = { 40, 40, 50, 0 }
-- The art's box (2026-11-21, the user: it reached "all the way to the animation area, now it's way too big"):
-- around the pet and the footer, the frame less these; the pet draws past it as without the art.
-- 2026-11-21 (the user: "a bit bulky and clumsy (but pretty!)"): narrower and lower, a thinner border, and the
-- panel under the pet only as tall as the name while the bar is hidden (PF.FOOT_SHORT), the name in its middle.
PF.ART = { 30, 30, 62, 0 }
PF.FOOT_SHORT = 24
-- With the art, the pet stands this much lower (2026-11-21, the user: over the short footer it was "framed too
-- high", over the whole one low enough; "a middle ground between the two modes"): half the footer's change.
PF.ART_DROP = (PF.FOOT - PF.FOOT_SHORT) / 2
PF.MEDAL = 0.5            -- the level's medallion against the card's
-- The shadow behind the name without the art: width, height, darkness (2026-11-21, the user: at 190 x 64 around the
-- footer's middle it was "too big and off vertically (below the text)"; the bar has its own dark ground).
PF.SHADE = { 120, 30, 0.5 }
PF.DEFAULT_POINT = { "CENTER", "CENTER", -380, -160 }
PF.ZZZ_EVERY = 2.5      -- seconds between the Zzz over a sleeping pet
PF.ZZZ_AT = { 22, 66 }  -- where they rise from: right of the middle, about head height in the card's view
PF.SULK_AT = { 0, 84 }  -- the sulk's cloud over the pet's head (Moves.MOOD), in the card's view; tune by eye
PF.SULK_SCALE = 0.55    -- ... and its size and drift against the card's (the frame's pet is smaller)
-- The bond bar and level show only under the mouse (2026-11-11, the user: "only visible on mouseover regardless
-- of settings for now"), and while points rise (the numbers are drawn on the bar; a new level comes with points).
PF.PEEK_HOLD = 1          -- seconds the bar stays after its last number has faded
-- Faded (Settings: petFrameFade, to petFrameAlpha; 2026-11-11, the user: "inactive is always except for
-- mouseover and pet events (level, bond, cheer etc.)"): full while the mouse is over it, and for a while
-- after something happens to the pet: points rising, a new level, another pet out.
PF.ACTIVE_FOR = 4         -- seconds at full after a pet event (rising points: as long as they rise)

local L = ns.L
-- One group each: a new one cancels the last (the last timer decides).
local cameraT, activeT, peekT, changeT = ns.Timers(), ns.Timers(), ns.Timers(), ns.Timers()

local Call = ns.Call

-- The day in the name (2026-11-22, 0.10.0, the content review §4.2: "so you know when to swap without opening the
-- journal"): once full, a small gold check after it, or the card's swap arrows in green when another pet of yours
-- still has room today; nothing while it has room. An inline texture, so it sits on the text's line and the two stay
-- centered together (a ring of its own beside the name, the same day, was the wrong size and place, and showed
-- always: the user).
PF.SWAP_COLOR = { 0.45, 0.95, 0.55 } -- (OutBadge's)
PF.FULL_COLOR = { 1, 0.82, 0.3 }

-- The day's mark: nil (no bond: hidden), "open", "full", or "swap" and the pet with room.
function PF:DayState()
    if not (self.key and self.points) then return nil end
    if ns.Bond:Open(self.key) then return "open" end
    local other = ns.Bond:NextOpen(self.key)
    if other then return "swap", other end
    return "full"
end

function PF:NameText()
    local name = ns.Registry:NameOf(self.key)
    local state = self:DayState()
    if state ~= "swap" and state ~= "full" then return name end
    local c = state == "swap" and self.SWAP_COLOR or self.FULL_COLOR
    return ("%s |T%s:0:0:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(name, ns.Icon(state == "swap" and "swap" or "check"),
        c[1] * 255, c[2] * 255, c[3] * 255)
end

function PF:Day()
    if self.frame and self.key then self.frame.name:SetText(self:NameText()) end
end

function PF:Enabled() return ns.Settings:Get("petFrame") == true end

-- The pet the frame shows now, on screen, or nil: Fight's. With petFrameCombat on, nil: the frame hides in
-- every fight Fight would act in (and at a fight's start before it has hidden).
function PF:ShownPet()
    if not (self.on and self.frame and self.frame:IsShown() and self.key) or self.combatOn then return nil end
    return self.key
end
-- The frame's pet does a move (Moves' stage: "attack", "cower"...); whether it did.
function PF:Act(key, what) return self.stage ~= nil and self.stage:Act(key, what) end

------------------------------------------------------------------------------
-- The frame
------------------------------------------------------------------------------
function PF:Build()
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "DyreparkenPetFrame", UIParent)
    f:SetSize(self.W, self.H + self.FOOT)
    f:SetFrameStrata("LOW")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    Call(f, "SetUserPlaced", false) -- (drops a spot the client cached from an earlier drag: OnDragStop)
    f:Hide()
    self.frame = f

    local scene = CreateFrame("ModelScene", nil, f, "ModelSceneMixinTemplate")
    Call(scene, "EnableMouse", false)
    Call(scene, "EnableMouseWheel", false)
    self.scene = scene

    -- The footer (2026-11-11, the user: "improve the layout + visual language"): the name, and under it the bond as
    -- on the card (2026-11-21, the user: it "doesn't match the journal panel"): BondBar's bar and medallion, at
    -- PF.MEDAL of the card's size, laid out within the art's box (PF.ART); a soft shadow behind the name without the art.
    f.shade = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    f.shade:SetTexture(ns.Icon("dot"))
    f.shade:SetVertexColor(0, 0, 0, self.SHADE[3])
    f.shade:SetSize(self.SHADE[1], self.SHADE[2])
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.name:SetPoint("TOP", scene, "BOTTOM", 0, -2)
    f.shade:SetPoint("CENTER", f.name, "CENTER", 0, 0)
    f.name:SetShadowColor(0, 0, 0, 1)
    f.name:SetShadowOffset(1, -1)

    -- (the fill, its growth and the rising numbers: BondBar.lua, as on the card)
    local bar = ns.BondBar.New(f)
    local box = self.W - self.ART[1] - self.ART[2]
    local medal = 56 * self.MEDAL
    bar:SetSize(box - medal - 22, 10)
    bar:SetPoint("TOP", f.name, "BOTTOM", (self.ART[1] - self.ART[2] + medal + 6) / 2, -9)
    ns.BondBar.Dress(bar, self.MEDAL * 1.4)
    bar.medal = ns.BondBar.Medal(bar, self.MEDAL, "GameFontNormal")
    bar.medal:SetPoint("CENTER", bar, "LEFT", -(medal / 2 + 6), 0)
    bar.level, bar.star = bar.medal.num, bar.medal.star
    bar.count = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.count:SetPoint("CENTER", bar, "CENTER", 0, 0)
    bar.count:Hide()
    f.bar = bar

    -- Edit Mode's highlight, like Blizzard's own frames there: a blue wash, a bright edge, a label.
    -- (2026-11-11, the user: a faint wash alone wasn't seen.)
    local edit = CreateFrame("Frame", nil, f)
    edit:SetAllPoints()
    edit:SetFrameLevel(scene:GetFrameLevel() + 4)
    edit.wash = edit:CreateTexture(nil, "BACKGROUND")
    edit.wash:SetAllPoints()
    edit.wash:SetColorTexture(0.2, 0.5, 1, 0.35)
    ns.Edges(edit, 2, { 0.45, 0.75, 1, 1 })
    edit.label = edit:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    edit.label:SetPoint("TOP", edit, "TOP", 0, -8)
    edit.label:SetWidth(self.W - 16) -- (PF:Hit narrows it with the box)
    edit:Hide()
    f.edit = edit

    -- Over it all: a click opens the pet's card; in Edit Mode, a drag moves it.
    local click = CreateFrame("Button", nil, f)
    click:SetAllPoints()
    click:SetFrameLevel(scene:GetFrameLevel() + 5)
    click:RegisterForClicks("LeftButtonUp")
    click:SetScript("OnClick", function()
        ns.Log("PetFrame", "click: key %s, editing %s, combat %s", tostring(PF.key), tostring(PF.editing), tostring(ns.InCombat()))
        if not PF.editing then PF:OpenCard() end
    end)
    click:SetScript("OnDragStart", function() if PF.editing then f:StartMoving() end end)
    -- Not user-placed (2026-11-12, seen in the client's logs): StartMoving makes a named frame so, and the
    -- client then keeps its spot in its own layout cache too. Ours is char.petFrame, placed at login.
    click:SetScript("OnDragStop", function() f:StopMovingOrSizing(); Call(f, "SetUserPlaced", false); PF:SavePoint() end)
    click:SetScript("OnMouseWheel", function(_, delta) if PF.editing then PF:Resize(delta) end end)
    click:EnableMouseWheel(false) -- (a wheel script turns it on: the camera would never zoom over it)
    click:SetScript("OnEnter", function(b) PF:Enter(b) end)
    click:SetScript("OnLeave", function(b) PF:Leave(b) end)
    f.click = click
    -- The secure button over it follows it: shown, hidden, moved, sized (PF:Sync).
    f:SetScript("OnShow", function() PF:Sync() end)
    f:SetScript("OnHide", function() PF:Sync() end)

    self:Art() -- (and the scene's size: PF:Draw)
    self.stage = ns.Moves.NewStage("frame", {
        moments = false, -- (the sulk, playing dead, the wish's hop: the card's, once; code review 2026-11-11)
        -- ... but a sulk shows here too, held: its back turned until the card's sulk has played (Plan.Away,
        -- 2026-11-19, the user), with the cloud over it, sized for the frame's pet.
        sulks = true,
        fx = function()
            local f, scene = PF.frame, PF.scene
            if not (f and scene) then return nil end
            return { parent = f, level = scene:GetFrameLevel() + 3, scale = PF.SULK_SCALE,
                anchor = { scene, "BOTTOM", PF.SULK_AT[1], PF.SULK_AT[2] } }
        end,
        private = true, -- (its own scene: nothing else stands it up, so a refresh leaves the pose alone)
        actor = function() return PF.actor end,
        scene = function() return PF.scene end,
        anchor = function() return PF.frame end,
        rest = function(key) return PF.afk and ns.Moves:For(key, "sleep") and "sleep" or nil end,
    })
    self:Place()
    if self.editing then self:EditLook() end -- (unlocked before it was built)
    return f
end

function PF:Enter(b)
    self.hover = true; self:ShowBar(); self:Fade()
    if self.editing or not self.key then return end
    ns.ShowTip(b, "ANCHOR_TOP", self:Lines())
end
function PF:Leave(b) self.hover = nil; self:ShowBar(); self:Fade(); ns.HideTip(b) end

-- Frame art (2026-11-11, the user: "toggle background+border"; Settings: petFrameArt, off by default). Since
-- 2026-11-21 (the user: "should also fit better and match bond level") the card's look, small: its family's picture
-- and tint behind the pet, the dark panel with a gold hairline under it, and an edge in your bond level's colors
-- (Scenes.Tier: the family's, silver from 3, gold from 5; thin below the card border's level), in the box PF.ART.
-- (Blizzard's rock and nine-slice until then; the card's own border, nine-sliced, was too thick this small even
-- with smaller corners, 2026-11-21: so drawn lines, a dark one inside.)
PF.ART_EDGE = { 2, 1 } -- the edge's width from the border's level, and below it
function PF:Art()
    local f = self.frame
    local on = ns.Settings:Get("petFrameArt") == true
    if on and not f.art then
        local A, art = self.ART, {}
        local function Box(t, foot)
            t:SetPoint("TOPLEFT", f, "TOPLEFT", A[1], -A[3])
            t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -A[2], foot and A[4] + self.FOOT or A[4])
        end
        art.base = f:CreateTexture(nil, "BACKGROUND", nil, -7) -- (on the frame itself: under the scene)
        Box(art.base)
        art.base:SetColorTexture(0.03, 0.025, 0.02, 0.92)
        art.panel = f:CreateTexture(nil, "BACKGROUND", nil, -4)
        art.panel:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", A[1], A[4])
        art.panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -A[2], A[4])
        art.panel:SetHeight(self.FOOT)
        art.foot = self.FOOT
        art.panel:SetColorTexture(0, 0, 0, 0.6)
        -- The picture and tint down to the panel, whatever its height (PF:Footer).
        art.pic = f:CreateTexture(nil, "BACKGROUND", nil, -6)
        art.tint = f:CreateTexture(nil, "BACKGROUND", nil, -5)
        for _, t in ipairs({ art.pic, art.tint }) do
            t:SetPoint("TOPLEFT", f, "TOPLEFT", A[1], -A[3])
            t:SetPoint("BOTTOMRIGHT", art.panel, "TOPRIGHT")
        end
        art.pic:SetAlpha(0.6)
        art.line = f:CreateTexture(nil, "BACKGROUND", nil, -3)
        art.line:SetPoint("BOTTOMLEFT", art.panel, "TOPLEFT"); art.line:SetPoint("BOTTOMRIGHT", art.panel, "TOPRIGHT")
        art.line:SetHeight(1)
        local e = ns.BondBar.EDGE
        art.line:SetColorTexture(e[1], e[2], e[3], e[4])
        -- Over the scene's edges, under the click layer.
        local top = CreateFrame("Frame", nil, f)
        top:SetFrameLevel(self.scene:GetFrameLevel() + 2)
        Box(top)
        art.top = top
        -- The edge (its width set by level: PF:ArtLook) and a dark line just inside it.
        art.edges, art.inner = {}, {}
        for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local across = side == "TOP" or side == "BOTTOM"
            local a1 = across and side .. "LEFT" or "TOP" .. side
            local a2 = across and side .. "RIGHT" or "BOTTOM" .. side
            local t = top:CreateTexture(nil, "BORDER", nil, 1)
            t:SetPoint(a1, top, a1); t:SetPoint(a2, top, a2)
            t:SetColorTexture(1, 1, 1, 1)
            t.across = across
            art.edges[i] = t
            local d = top:CreateTexture(nil, "BORDER", nil, 0)
            d:SetPoint(a1, t, across and (side == "TOP" and "BOTTOMLEFT" or "TOPLEFT") or (side == "LEFT" and "TOPRIGHT" or "TOPLEFT"))
            d:SetPoint(a2, t, across and (side == "TOP" and "BOTTOMRIGHT" or "TOPRIGHT") or (side == "LEFT" and "BOTTOMRIGHT" or "BOTTOMLEFT"))
            if across then d:SetHeight(1) else d:SetWidth(1) end
            d:SetColorTexture(0, 0, 0, 0.7)
            art.inner[i] = d
        end
        f.art = art
    end
    if f.art then
        local art = f.art
        for _, k in ipairs({ "base", "pic", "tint", "panel", "line" }) do art[k]:SetShown(on) end
        art.top:SetShown(on)
    end
    f.shade:SetShown(not on)
    if on then self:ArtLook() end
    self:ShowBar() -- (the footer: PF:Footer)
    self:Draw(true) -- (the pet the same with the art or without: 2026-11-21)
end

-- How much lower the pet stands now (PF.ART_DROP with the art).
function PF:Drop()
    local art = self.frame and self.frame.art
    return art and art.top:IsShown() and self.ART_DROP or 0
end

-- The art's look for the pet out and your bond with it: the family's picture and tint, the border by level.
function PF:ArtLook()
    local art, key = self.frame and self.frame.art, self.key
    if not (art and art.top:IsShown() and key) then return end
    local Scenes = ns.Scenes
    local family = Scenes:Families(key)[1] or "default"
    local color = Scenes.TINT[family] or Scenes.TINT.default
    local file, l, r, t, b, w, h = Scenes:Art(Scenes:For(key))
    if file then
        art.pic:SetTexture(file)
        art.crop = { l, r, t, b, w, h }
        self:ArtCrop()
    end
    art.pic:SetShown(file ~= nil)
    local c = color
    ns.Gradient(art.tint, "VERTICAL", { c[1] * 0.3, c[2] * 0.3, c[3] * 0.3, 0.55 }, { c[1], c[2], c[3], 0.6 })
    local _, level = ns.Bond:Own(key)
    level = level or 0
    local bordered = ns.Scenes.Reward(level, "border") and true or false
    local width = self.ART_EDGE[bordered and 1 or 2]
    local e = Scenes.Tier(level, Scenes.Bright(color))
    for _, t in ipairs(art.edges) do
        if t.across then t:SetHeight(width) else t:SetWidth(width) end
        t:SetVertexColor(e[1], e[2], e[3], bordered and 1 or 0.6)
    end
    art.edgeWidth = width
    ns.Log("PetFrame", "art: %s, level %d, edge %d", family, level, width)
end

-- The scene: past the frame's sides and top (wide), or just the frame's model area (with the art).
-- Its bottom stays put either way, so the name, the bar and the Zzz stay where they were.
function PF:Draw(wide)
    local scene = self.scene
    local x, top = wide and self.DRAW_X or 0, wide and self.DRAW_TOP or 0
    self.drawX, self.drawTop = x, top
    scene:ClearAllPoints()
    scene:SetPoint("TOPLEFT", self.frame, "TOPLEFT", -x, top)
    scene:SetSize(self.W + 2 * x, self.H + top)
    self:Insets()
    self:Hit()
end

-- The part of the frame that takes the mouse: { left, right, top, bottom } in from its edges.
function PF:HitInsets()
    if self.frame and self.frame.art and self.frame.art.top:IsShown() then return self.ART end -- (the box it draws)
    return self.HIT
end

-- Where a box set in by these insets has its `point`, from where the frame has it (the secure button is
-- anchored by the frame's own point, on UIParent: PF:Sync).
function PF.HitOffset(point, insets)
    local l, r, t, b = insets[1], insets[2], insets[3], insets[4]
    local dx = point:find("LEFT") and l or point:find("RIGHT") and -r or (l - r) / 2
    local dy = point:find("TOP") and -t or point:find("BOTTOM") and b or (b - t) / 2
    return dx, dy
end

-- The click layer and Edit Mode's highlight on the part that takes the mouse; the secure button follows (Sync).
function PF:Hit()
    local f = self.frame
    if not (f and f.click) then return end
    local h = self:HitInsets()
    for _, layer in ipairs({ f.click, f.edit }) do
        layer:ClearAllPoints()
        layer:SetPoint("TOPLEFT", f, "TOPLEFT", h[1], -h[3])
        layer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -h[2], h[4])
    end
    f.edit.label:SetWidth(self.W - h[1] - h[2] - 16)
    self:Sync()
end

-- The card's view, wherever the scene reaches: the same box as on a frame of W x H.
function PF:Insets()
    local x, top, d = self.drawX or 0, self.drawTop or 0, self:Drop()
    Call(self.scene, "SetViewInsets", x, x, top + self.H - self.VIEW_TOP + d, self.VIEW_BOTTOM - d)
    self:Camera()
end

-- The scene's camera runs only while it may move (review 2026-11-12). ModelSceneMixinTemplate's
-- OnUpdate drives its camera in Lua on every frame drawn, and ours never moves (no mouse, no zoom):
-- the frame, shown all day, was most of our idle CPU. So the template's OnUpdate runs for
-- CAMERA_FOR seconds after the scene changes (a new pet's scene, the insets), then is taken off;
-- the camera stays where it was put, and the pet's animations are the engine's. (To confirm in game:
-- the pet still moves and stands where it did.)
PF.CAMERA_FOR = 2
function PF:Camera()
    local scene = self.scene
    if not scene then return end
    if self.sceneUpdate == nil then
        local ok, fn = pcall(scene.GetScript, scene, "OnUpdate")
        self.sceneUpdate = ok and type(fn) == "function" and fn or false
    end
    if not self.sceneUpdate then return end
    scene:SetScript("OnUpdate", self.sceneUpdate)
    cameraT:Cancel()
    cameraT:After(self.CAMERA_FOR, function() PF.scene:SetScript("OnUpdate", nil) end)
end

function PF:Place()
    local f = self.frame
    local p = ns.DB.char.petFrame or self.DEFAULT_POINT
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    f:SetScale(p[5] or 1)
    self:Sync()
end

function PF:SavePoint()
    local point, _, rel, x, y = self.frame:GetPoint()
    if point then ns.DB.char.petFrame = { point, rel, x, y, self.frame:GetScale() } end
    self:Sync()
end

-- The mouse wheel in Edit Mode: a size step up or down.
function PF:Resize(delta)
    local f = self.frame
    local scale = f:GetScale() + (delta > 0 and self.SCALE_STEP or -self.SCALE_STEP)
    scale = math.floor(math.max(self.MIN_SCALE, math.min(self.MAX_SCALE, scale)) * 100 + 0.5) / 100
    -- SetScale keeps the anchor's offsets, and the client counts them in the frame's own (scaled)
    -- units: the frame would slide away from its spot with every step. Its centre stays put on
    -- screen instead, anchored anew (GetCenter: own units; times the effective scale: the screen's).
    local x, y = f:GetCenter()
    local was = f:GetEffectiveScale()
    f:SetScale(scale)
    if x and y then
        local now = f:GetEffectiveScale()
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * was / now, y * was / now)
    end
    self:SavePoint()
    self:Label()
end

function PF:Label()
    self.frame.edit.label:SetText(ns.T("petframe.edit", { pct = math.floor(self.frame:GetScale() * 100 + 0.5) }))
end

-- The pet's model, as Blizzard's card shows it: its scene, then the unwrapped actor.
function PF:Load(key)
    local actor, sceneID, display = ns.Pets:LoadModel(self.scene, key, function() PF:Insets() end)
    self.actor = actor
    self.stage:Loading() -- (its load watched: the pose waits for it)
    ns.Log("PetFrame", "%s: scene %s, actor %s, display %s", key, tostring(sceneID), tostring(actor ~= nil), tostring(display))
end

-- Your bond with it: the bar, the level, and the points that came since (rising, as on the card).
function PF:Bond(animate)
    local bar, key = self.frame.bar, self.key
    self:ArtLook() -- (its border by your level)
    local points, level, _, from, nextAt = ns.Bond:Own(key)
    if not points then self.points = nil; bar:Hide(); return self:Day() end
    local tier = ns.Scenes.Tier(level)
    -- At the top level: the loyalty points on a full gold bar, counting on (BondBar.Loyal; its numbers rise as before).
    local lp = ns.Bond:Loyalty(key)
    ns.BondBar.Loyal(bar, lp, true) -- (the number alone: the card has the words)
    if lp then
        points = lp
    else
        bar.spark:SetShown(nextAt ~= nil and points > from)
        bar:Set(points, from, nextAt or math.max(points, 1), tier) -- (a rise to these points goes on)
    end
    ns.BondBar.Tint(bar.medal, level, tier)
    local last = self.points
    self.points = points
    if animate and last and points > last then
        self:Peek(ns.BondBar.GainsFor() + self.PEEK_HOLD)
        bar:Gains(last, { points - last })
    end
    self:ShowBar()
    self:Day()
end

-- The bar shows while the mouse is over the frame or during a peek, and only with a bond to show.
function PF:ShowBar()
    local bar = self.frame and self.frame.bar
    if not bar then return end
    local shown = self.points ~= nil and (self.hover or self.peek) and true or false
    bar:SetShown(shown)
    self:Footer(shown)
end

-- With the art, the panel under the pet is as tall as what it holds: the name alone in its middle, or the name
-- over the bar (PF.FOOT); without it, the name stays under the pet.
function PF:Footer(barShown)
    local f = self.frame
    local short = not barShown and f.art and f.art.top:IsShown()
    f.name:ClearAllPoints()
    if short then
        -- (+1: a line's glyphs sit low in its box, descenders' room; seen centered low, 2026-11-21)
        f.name:SetPoint("CENTER", f, "BOTTOM", (self.ART[1] - self.ART[2]) / 2, self.ART[4] + self.FOOT_SHORT / 2 + 1)
    else
        f.name:SetPoint("TOP", self.scene, "BOTTOM", 0, -2)
    end
    if f.art then
        f.art.foot = short and self.FOOT_SHORT or self.FOOT
        f.art.panel:SetHeight(f.art.foot)
    end
    self:ArtCrop()
end

-- The picture's part that fills the box above the panel at its own shape, as on the card (Scenes.Cover): the
-- whole file had a loading screen's black bars in it and stretched the rest (2026-11-22, the user). The box's
-- shape from the layout (PF.ART, the panel's height), so it's right before the client has laid it out.
function PF:ArtCrop()
    local art = self.frame and self.frame.art
    local c = art and art.crop
    if not c then return end
    local A = self.ART
    local W = self.W - A[1] - A[2]
    local H = self.H + self.FOOT - A[3] - A[4] - art.foot
    art.pic:SetTexCoord(ns.Scenes.Cover(c[1], c[2], c[3], c[4], c[5], c[6], W, H))
end

-- Faded or not, now (Settings: petFrameFade).
function PF:Fade()
    local f = self.frame
    if not f then return end
    local faded = ns.Settings:Get("petFrameFade") == true and not (self.hover or self.active or self.editing)
    f:SetAlpha(faded and (ns.Settings:Get("petFrameAlpha") or 0.25) or 1)
end

-- Something happened to the pet: at full for `secs` (the last timer decides).
function PF:Active(secs)
    self.active = true
    self:Fade()
    activeT:Cancel()
    activeT:After(secs or self.ACTIVE_FOR, function()
        PF.active = nil
        PF:Fade()
    end)
end

-- Shown for `secs`; a later peek extends it (the last timer decides).
function PF:Peek(secs)
    self:Active(secs)
    self.peek = true
    self:ShowBar()
    peekT:Cancel()
    peekT:After(secs, function()
        PF.peek = nil
        PF:ShowBar()
    end)
end

-- The pet the frame shows: see the header.
function PF:Pet()
    if self.battle or ns.Plain(UnitIsDeadOrGhost("player")) then return nil end
    local out = ns.Pets:OutKey()
    if out then self.lastOut = out; return out end
    -- (put away by the game as you mounted or took off: still that one; else nothing was out then)
    if ns.Plain(IsMounted()) or ns.Plain(UnitOnTaxi("player")) then
        if self.lastOut then return self.lastOut end
    else
        self.lastOut = nil
    end
    return ns.Summon:ActiveKey()
end

-- Show what should show now: the pet that's out (or Edit Mode's empty frame), or nothing.
function PF:Refresh()
    if not self:Enabled() then return self:Off() end
    local f = self:Build()
    local key = self:Pet()
    if not key then
        self.stage:Update(f, nil)
        if self.key and self.actor then Call(self.actor, "ClearModel") end -- (Edit Mode's empty frame: no pet in it)
        self.key, self.points = nil, nil
        if self.editMode then -- (Edit Mode's place for it; unlocked, a frame with no pet stays hidden)
            f.name:SetText(L["petframe.name"]); f.bar:Hide(); f:Show()
        else
            f:Hide()
        end
        return
    end
    if key ~= self.key then
        if self.key then self:Active() end -- (another pet out: seen at full a moment)
        -- The last pet's rise, and the peek it kept up, end here: else its growth's timers set
        -- its points on this pet's bar, and the check below would leave that bar to them.
        f.bar:Stop()
        peekT:Cancel(); self.peek = nil
        self:Hush() -- (else its bubble showed over this pet, and held back its lesser lines)
        self.key, self.points = key, nil
        self.stage:Update(f, nil) -- (the last pet's pose ends)
        self:Load(key)
    end
    f.name:SetText(ns.Registry:NameOf(key)) -- (its day's mark: PF:Day, once its bond is read)
    if self.combat and not self.editMode then -- (Settings: petFrameCombat)
        self.stage:Update(f, nil) -- (else it walked and jumped with you on the hidden actor; posed anew after)
        return f:Hide()
    end
    f:Show()
    self:Fade()
    self:Bond(false) -- (a rise still on goes on: BondBar's Set)
    self.stage:Update(f, key)
    self:Sleepy()
    self:NextChange()
end

-- Asleep: a Zzz now and then, as over the card's pet (2026-11-11, "reactions only": no ambience).
-- A timer chain that ends itself once the pet wakes or the frame hides; none at "no particles".
function PF:Sleepy()
    if self.zzz then return end
    local function Tick()
        local f = self.frame
        if not (f and f:IsShown() and self.stage.shown.mode == "sleep" and ns.Settings:Get("cardParticles") ~= "none") then
            self.zzz = nil
            return
        end
        local s = f:GetScale() -- (the particles live on UIParent: the frame's size is theirs to follow)
        ns.Fx:Burst({ self.scene, "BOTTOM", self.ZZZ_AT[1] * s, self.ZZZ_AT[2] * s - self:Drop() }, "zee",
            { n = 1, color = { 0.8, 0.85, 1 }, alpha = 0.9, size = 0.7 * s, spread = 6 * s, rise = 40 * s })
        C_Timer.After(self.ZZZ_EVERY, Tick)
    end
    self.zzz = true
    Tick()
end

-- Asleep while you're AFK (2026-11-13, the user): anywhere, not only resting (the "nap" activity's
-- AFK is resting's). It lies down every time, with its Zzz; back again, it wakes, and only rarely
-- says a line by its nature (Quirks' egg "vaken" on the "wake" activity, WAKE_CHANCE): an egg window
-- now and then, not every time. PLAYER_FLAGS_CHANGED only while the frame is on (On, Off).
function PF:Afk()
    local afk = ns.Plain(UnitIsAFK("player")) and true or nil
    if afk == self.afk then return end
    self.afk = afk
    local key = self.afkKey
    self:Refresh()
    if afk then
        local f = self.frame
        self.afkKey = f and f:IsShown() and self.stage.shown.mode == "sleep" and self.key or nil
    else
        self.afkKey = nil
        -- (still asleep, at night: no waking line)
        if key and key == self.key and self.frame and self.frame:IsShown() and self.stage.shown.mode ~= "sleep" then
            self:Active()
            ns.Activity:Emit("wake", 1)
        end
    end
end

-- The card's pet is posed anew each time the card opens; this one is always there, so it's
-- posed again when night falls or ends (Personality.IsNight: 22 to 4), by one timer to then.
function PF:NextChange()
    local now = ns.Now()
    local d = date("*t", now)
    local hour = (d.hour >= 22 or d.hour < 4) and 4 or 22
    local at = time({ year = d.year, month = d.month, day = d.day, hour = hour, min = 0, sec = 1 })
    -- (tomorrow's by its date: + 86400 is an hour off on the two DST nights)
    if at <= now then at = time({ year = d.year, month = d.month, day = d.day + 1, hour = hour, min = 0, sec = 1 }) end
    -- One timer at a time (code review 2026-11-11: a new one on every refresh piled up thousands).
    if self.changeAt == at then return end
    self.changeAt = at
    changeT:Cancel()
    changeT:After(at - now, function()
        PF.changeAt = nil
        if PF.frame and PF.frame:IsShown() then PF:Refresh() end
    end)
end

------------------------------------------------------------------------------
-- The pet speaks (2026-11-12, the user: "react when the pet is outputting something to chat ... an
-- animated speech bubble for a few seconds"): every line a pet says in chat comes with PET_SAID (key,
-- kind, text): Bonds' lines (liked moments, rewards, levels, unlocks, a pat), Quirks' (eggs, dislikes).
-- Over the pet that's out: a bubble, its look by kind, popping up and fading after SAY_FOR seconds; the
-- frame at full meanwhile (Active). Noticeable, not noisy: one bubble at a time, a lesser line never cuts
-- a greater one short, a small burst only for the kinds that have one (none at "no particles"), and
-- the line itself under the mouse.
-- Each kind its own bubble (drawn 2026-11-12, tools/draw_particles.py), so it reads at a glance:
--   say      a remark (an egg)        a white speech bubble with its dots
--   like     something it loved       a pink speech bubble, a heart in it; two hearts rise
--   dislike  something it didn't      a grey-blue thought bubble, a rain cloud in it; a rain cloud drifts up
--   major    a level, a feat, a wish  a gold shout, a star in it; sparks burst
------------------------------------------------------------------------------
PF.SAY_FOR = 4
PF.SAY_AT = { 38, 104 } -- right of the middle, over the head, in the card's view (the Zzz: 22, 66)
PF.SAY_KINDS = {
    say = { rank = 1, bubble = "speech", color = { 1, 1, 1 } },
    like = { rank = 2, bubble = "speechblank", color = { 1, 0.62, 0.75 }, icon = "heart", burst = "heart", n = 2 },
    dislike = { rank = 2, bubble = "thought", color = { 0.62, 0.68, 0.82 }, icon = "rain", burst = "rain", n = 1 },
    major = { rank = 3, bubble = "shout", color = { 1, 0.84, 0.35 }, icon = "star", burst = "spark", n = 5, size = 1.2 },
}
PF.SAY_TIP_FOR = 300 -- seconds the last line shows in the frame's tooltip

-- The frame's tooltip: the pet's name, what it said last a while (easy to miss in chat), today's points and,
-- for the adopted one, its wish (review 2026-11-19: the one place the pet is seen without the journal), the hint.
function PF:Lines()
    local lines = { { ns.Registry:NameOf(self.key), 1, 0.82, 0 } }
    if self.said and GetTime() - self.saidAt < self.SAY_TIP_FOR then lines[2] = { self.said, 0.85, 0.7, 1, true } end
    if self.key then
        -- (at the top level today's loyalty points: no day's limit there, and "75 av 75" said it was done for the
        -- day, 2026-12-06, the user)
        local got, max = ns.Bond:Today(self.key)
        local text = ns.Bond:Loyalty(self.key) and ns.T("petframe.today.loyal", { n = ns.Bond:LoyalToday(self.key) })
            or ns.T("petframe.today", { n = got, max = max })
        lines[#lines + 1] = { text, 0.8, 0.8, 0.8 }
        local state, other = self:DayState()
        if state == "swap" then
            local c = self.SWAP_COLOR
            lines[#lines + 1] = { ns.T("petframe.swap", { pet = ns.Registry:NameOf(other) }), c[1], c[2], c[3], true }
        end
    end
    local w = self.key and self.key == ns.Registry:MyPet() and ns.Wish:Today()
    if w and w.id then
        lines[#lines + 1] = w.done and { L["wish.done"], 0.4, 1, 0.4 } or { ns.Wish.Line(w), 1, 0.82, 0, true }
    end
    lines[#lines + 1] = { L["petframe.tip"], 1, 1, 1, true }
    return lines
end

function PF:Bubble()
    local f = self.frame
    if f.bubble then return f.bubble end
    local b = CreateFrame("Frame", nil, f)
    b:SetSize(40, 34)
    b:SetFrameLevel(self.scene:GetFrameLevel() + 3)
    b:Hide()
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(14, 14)
    b.icon:SetPoint("CENTER", b, "CENTER", 1, 4)
    b.icon:SetVertexColor(0.3, 0.22, 0.25, 0.9) -- (dark on the bubble's light color)
    -- Pops up, rises a little, holds, fades: one group, steps in order (Anim.lua's rules).
    local g = ns.Anim.OneShot(b)
    g.pop = ns.Anim.Scale(g, 0.3, 1, 0.25, 1, "OUT")
    g.show = ns.Anim.Fade(g, 0, 1, 0.2, 1)
    g.rise = g:CreateAnimation("Translation"); g.rise:SetOffset(0, 6); g.rise:SetOrder(2); g.rise:SetSmoothing("OUT")
    g.fade = ns.Anim.Fade(g, 1, 0, 0.5, 3)
    b.anim = g
    f.bubble = b
    return b
end

function PF:Said(key, kind, text)
    local f = self.frame
    if not (key and key == self.key) then return end
    -- (kept for its tooltip even while it's hidden for a fight: code review 2026-11-15)
    self.said, self.saidAt = text, GetTime()
    if not (f and f:IsShown()) then return end
    local k = self.SAY_KINDS[kind] or self.SAY_KINDS.say
    local now = GetTime()
    if self.bubbleUntil and now < self.bubbleUntil and k.rank < self.bubbleRank then return end -- (a lesser one waits its turn: not at all)
    self.bubbleUntil, self.bubbleRank = now + self.SAY_FOR, k.rank
    self:Active(self.SAY_FOR)
    local b = self:Bubble()
    b:ClearAllPoints()
    b:SetPoint("BOTTOM", self.scene, "BOTTOM", self.SAY_AT[1], self.SAY_AT[2])
    b.tex:SetTexture(ns.Icon(k.bubble))
    b.tex:SetVertexColor(k.color[1], k.color[2], k.color[3], 0.95)
    local size = k.size or 1
    b:SetSize(40 * size, 34 * size)
    b.icon:SetShown(k.icon ~= nil)
    if k.icon then b.icon:SetTexture(ns.Icon(k.icon)) end
    b.anim:Stop()
    b.anim.rise:SetDuration(self.SAY_FOR - 0.95) -- (the pop and the fade take the rest)
    b:Show()
    b.anim:Play()
    if k.burst and ns.Settings:Get("cardParticles") ~= "none" then
        local s = f:GetScale() -- (the burst lives on UIParent: sized with the frame, as the Zzz)
        ns.Fx:Burst({ self.scene, "BOTTOM", self.SAY_AT[1] * s, (self.SAY_AT[2] + 16) * s }, k.burst,
            { n = k.n, color = k.color, size = 0.6 * s, spread = 16 * s, rise = 30 * s })
    end
end

-- What the last pet said goes with it: its bubble, and its line in the tooltip.
function PF:Hush()
    local b = self.frame and self.frame.bubble
    if b then b.anim:Stop(); b:Hide() end
    self.bubbleUntil, self.bubbleRank, self.said, self.saidAt = nil, nil, nil, nil
end

-- A new level with this pet: its cheer, and stars.
function PF:LevelUp(key)
    if not (self.frame and self.frame:IsShown() and key == self.key) then return end
    self.stage:Cheer(key)
    self:Active()
    if ns.Settings:Get("cardParticles") ~= "none" then
        local s = self.frame:GetScale() -- (as the Zzz: sized with the frame)
        ns.Fx:Burst({ self.scene, "BOTTOM", 0, self.ZZZ_AT[2] * s }, "star",
            { n = 8, color = { 1, 0.85, 0.35 }, size = 0.8 * s, spread = 50 * s, rise = 50 * s })
    end
end

------------------------------------------------------------------------------
-- A click: the pet journal, on this pet's card
------------------------------------------------------------------------------
-- Never opening or switching the Collections window from our code (2026-11-13, the user): an insecure
-- ToggleCollectionsJournal or tab switch writes its selected tab tainted, and the next time the player
-- opens it with the key binding in combat, Blizzard's own tab update is blocked (ADDON_ACTION_BLOCKED,
-- MountJournal:SetShown() via CollectionsJournal_UpdateSelectedTab; docs/FOREVER_API.md).
--
-- So the click is Blizzard's (2026-11-13, the user's choice): a SecureActionButtonTemplate button of
-- ours, type "click" on CollectionsMicroButton, so the micro button's own click opens the window,
-- untainted, on the page it last had. The pet's card waits for the Pets page (JournalUI:ShowWhenOpen):
-- at once if that's the page it opens on, else a hint. PreClick and PostClick are ours, run apart from
-- the secure OnClick between them (each handler starts secure). Out of combat, PreClick turns the action
-- off (type nil: our own frame's attribute) when the window is already open, where a micro button click
-- would close it: then the card on an open Pets page, as before, or a hint; PostClick turns it on again.
-- In combat attributes can't change, so a click does what the micro button does (opens or closes the
-- window: allowed, it's Blizzard's code), and the card shows after the fight (JournalUI:AfterCombat).
--
-- The button is a frame of its own on UIParent, laid over the pet frame: anchored to UIParent where the
-- frame is, never to the frame, and not its child. A parent of a protected frame, or a frame one is
-- anchored to, is protected too, and the pet frame must stay free to hide in combat, move in Edit Mode
-- and fade. It's matched to the frame out of combat (PF:Sync: every show, hide and move, and after a
-- fight). It can't be hidden by us in combat: with petFrameCombat a secure state driver hides it
-- ([combat] hide), else it would stay over the empty spot and take its clicks. Hidden in Edit Mode, so
-- drags and the wheel reach the frame's own click layer.
--
-- Without the template or the micro button (and until it's made, out of combat), the frame's own click
-- layer only remembers the pet and gives a hint (PF:OpenCard).
function PF:PetsPage() return rawget(_G, "PetJournal") ~= nil and PetJournal:IsVisible() == true end
local function Window()
    local cj = rawget(_G, "CollectionsJournal")
    return cj ~= nil and cj:IsShown() == true
end

-- The secure button: made once, out of combat. nil: not yet; false: this client can't.
function PF:Secure()
    if self.button ~= nil then return self.button end
    local micro = rawget(_G, "CollectionsMicroButton")
    if not micro then
        ns.Log("PetFrame", "secure click: no CollectionsMicroButton")
        self.button = false
        return false
    end
    if ns.InCombat() then return nil end
    -- (a missing template throws: then the frame's own click layer)
    local ok, b = pcall(CreateFrame, "Button", "DyreparkenPetFrameButton", UIParent, "SecureActionButtonTemplate")
    if not ok or not b then
        ns.Log("PetFrame", "secure click: %s", tostring(b))
        self.button = false
        return false
    end
    b:Hide()
    b:SetFrameStrata("LOW")
    b:SetFrameLevel(self.frame.click:GetFrameLevel() + 1)
    b:SetAttribute("type", "click")
    b:SetAttribute("clickbutton", micro)
    b:SetScript("PreClick", function(btn) PF:PreClick(btn) end)
    b:SetScript("PostClick", function(btn) PF:PostClick(btn) end)
    b:SetScript("OnEnter", function(btn) PF:Enter(btn) end)
    b:SetScript("OnLeave", function(btn) PF:Leave(btn) end)
    self.button = b
    return b
end

-- The secure template acts on the down or the up of a click, as the ActionButtonUseKeyDown cvar says
-- (retail 10.x; Forever's to check in game). The button takes only that one, so our Pre- and PostClick
-- run once a click, and an older template that acts on any would still act once.
local function Clicks()
    local okV, v = pcall(C_CVar.GetCVar, "ActionButtonUseKeyDown")
    return okV and v == "0" and "LeftButtonUp" or "LeftButtonDown"
end

-- The button over the frame, now or after the fight: shown with it (not in Edit Mode), where it is.
function PF:Sync()
    local f = self.frame
    if not f then return end
    if ns.InCombat() then
        if not self.syncLater then
            self.syncLater = true
            ns.Events:OutOfCombat(function() PF.syncLater = nil; PF:Sync() end)
        end
        return
    end
    local b = self:Secure()
    if not b then return end
    local undrive = rawget(_G, "UnregisterStateDriver")
    if not (self.on and f:IsShown() and not self.editing and self.key) then
        if self.driven then undrive(b, "visibility"); self.driven = nil end
        b:Hide()
        return
    end
    local point, _, rel, x, y = f:GetPoint(1)
    local h = self:HitInsets()
    local w, ht = f:GetSize()
    b:ClearAllPoints()
    b:SetScale(f:GetScale())
    b:SetSize(w - h[1] - h[2], ht - h[3] - h[4])
    if point then
        local dx, dy = PF.HitOffset(point, h)
        b:SetPoint(point, UIParent, rel, x + dx, y + dy)
    end
    b:RegisterForClicks(Clicks())
    local drive = rawget(_G, "RegisterStateDriver")
    if ns.Settings:Get("petFrameCombat") == true and drive and undrive then
        drive(b, "visibility", "[combat] hide; show") -- (shows it now: out of combat)
        self.driven = true
    else
        if self.driven then undrive(b, "visibility"); self.driven = nil end
        b:Show()
    end
end

PF.HINT_EVERY = 10 -- seconds: one hint per burst of clicks
-- The click hints are muted for now (2026-11-13, the user: "Silence the hint for now"); the card still
-- waits for the Pets page. ns.Config.CLICK_HINTS turns them back on.
function PF:Hint(text)
    ns.Log("PetFrame", "hint %s%s", text, ns.Config.CLICK_HINTS and "" or " (muted)")
    if not ns.Config.CLICK_HINTS then return end
    local now = GetTime()
    if self.hintAt and now - self.hintAt < self.HINT_EVERY then return end
    self.hintAt = now
    ns.Print(ns.T(text, { pet = ns.Registry:NameOf(self.key) }))
end

-- Before the secure click (ours, insecure).
function PF:PreClick(b)
    self.opening = nil
    local sid = self.key and ns.Pets:SpeciesOfKey(self.key)
    ns.Log("PetFrame", "secure click: key %s, combat %s, window %s, pets page %s", tostring(self.key),
        tostring(ns.InCombat()), tostring(Window()), tostring(self:PetsPage()))
    if ns.InCombat() then
        -- (the click opens or closes the window, as the micro button would; the card after the fight)
        if sid then ns.JournalUI:ShowWhenOpen(sid); self:Hint("petframe.combat_hint") end
        return
    end
    if not sid or Window() then
        b:SetAttribute("type", nil) -- (the window is open: a micro button click would close it)
        if sid then self:OpenCard() end
        return
    end
    ns.JournalUI:ShowWhenOpen(sid) -- (the window opens on its last page: the card, if that's Pets)
    self.opening = true
end

function PF:PostClick(b)
    if not ns.InCombat() then b:SetAttribute("type", "click") end
    if not self.opening then return end
    self.opening = nil
    if not Window() then
        self:Hint("petframe.open_hint") -- (it didn't open: the micro button disabled, say)
    elseif not self:PetsPage() then
        self:Hint("petframe.tab_hint") -- (opened on another page: the card waits for Pets)
    end
end

-- Our own way (the window already open, or no secure button): only onto a Pets page that's showing;
-- else the pet is remembered for when the player opens it (JournalUI:ShowWhenOpen), with a hint.
function PF:OpenCard()
    local sid = self.key and ns.Pets:SpeciesOfKey(self.key)
    if not sid then return end
    ns.Log("PetFrame", "open card %s: pets page %s", tostring(sid), tostring(self:PetsPage()))
    if ns.InCombat() then
        ns.JournalUI:ShowWhenOpen(sid) -- (shown after the fight, if the Pets page is up then)
        return self:Hint("petframe.combat_hint")
    end
    if not self:PetsPage() then
        ns.JournalUI:ShowWhenOpen(sid)
        return self:Hint(Window() and "petframe.tab_hint" or "petframe.open_hint")
    end
    ns.SidePage:CloseAll() -- (our pages would cover the card)
    C_Timer.After(0, function() ns.JournalUI:ShowSpecies(sid) end)
end

------------------------------------------------------------------------------
-- On and off; Edit Mode
------------------------------------------------------------------------------
local refreshSoon, companionSoon
function PF:On()
    if self.on then return self:Refresh() end
    self.on = true
    if ns.Fight then ns.Fight:Watch(true) end
    local okB, inBattle = pcall(function() return C_PetBattles and C_PetBattles.IsInBattle() end)
    self.battle = okB and ns.Plain(inBattle) and true or nil -- (a /reload in a pet battle)
    refreshSoon = refreshSoon or ns.Debounce(0.3, function() PF:Refresh() end)
    -- COMPANION_UPDATE comes for every companion nearby (in a city, all the time): only another
    -- pet out (or none) needs the frame redone; the rest has its own events (BOND, REGISTRY, the
    -- night's timer, Moves' motion). (Review 2026-11-12: it redid all of it, about 3 times a second.)
    companionSoon = companionSoon or ns.Debounce(0.3, function()
        if PF:Pet() ~= PF.key then PF:Refresh() end
    end)
    ns.Events:On("COMPANION_UPDATE", PF, companionSoon)
    ns.Events:On("PLAYER_ENTERING_WORLD", PF, refreshSoon)
    ns.Events:On("PET_BATTLE_OPENING_START", PF, function() PF.battle = true; PF:Refresh() end)
    ns.Events:On("PET_BATTLE_CLOSE", PF, function() PF.battle = nil; PF:Refresh() end)
    ns.Events:On("PLAYER_FLAGS_CHANGED", PF, function() PF:Afk() end, "player")
    -- (PLAYER_ALIVE comes on releasing to a ghost too: Pet reads the state, so it stays hidden then)
    ns.Events:On("PLAYER_DEAD", PF, refreshSoon)
    ns.Events:On("PLAYER_ALIVE", PF, refreshSoon)
    ns.Events:On("PLAYER_UNGHOST", PF, refreshSoon)
    self.afk = ns.Plain(UnitIsAFK("player")) and true or nil -- (a /reload while away)
    self:Refresh()
end

-- Hidden in combat (Settings: petFrameCombat): the combat events only while that's on. (Our own frame,
-- nothing protected: hiding and showing it in combat is allowed.)
function PF:Combat()
    local want = self.on and ns.Settings:Get("petFrameCombat") == true
    if want and not self.combatOn then
        self.combatOn = true
        ns.Events:On("PLAYER_REGEN_DISABLED", PF, function() PF.combat = true; PF:Refresh() end)
        ns.Events:On("PLAYER_REGEN_ENABLED", PF, function() PF.combat = nil; PF:Refresh() end)
    elseif not want and self.combatOn then
        self.combatOn = nil
        ns.Events:Off("PLAYER_REGEN_DISABLED", PF)
        ns.Events:Off("PLAYER_REGEN_ENABLED", PF)
    end
    self.combat = want and ns.InCombat() or nil
end

function PF:Off()
    if not self.on and not self.frame then return end
    self.on = nil
    if ns.Fight then ns.Fight:Watch(false) end
    ns.Events:OffAll(PF)
    self:Combat() -- (its flags: the combat events went with the rest)
    if self.frame then
        self.stage:Update(self.frame, nil)
        self.frame.bar:Stop()
        self:Hush()
        self.frame:Hide()
        self:Sync() -- (the secure button too: now, or after the fight)
    end
    -- Nothing of it runs on (the night's timer is set anew when it's on again: changeAt).
    cameraT:Cancel(); activeT:Cancel(); peekT:Cancel(); changeT:Cancel()
    self.active, self.peek, self.changeAt = nil, nil, nil
    if self.scene then self.scene:SetScript("OnUpdate", nil) end
    self.key, self.points, self.afk, self.afkKey = nil, nil, nil, nil
end

-- Settings: turned on or off, or another size.
function PF:Apply()
    self:Movable()
    if self:Enabled() then
        self:On()
        self:Combat()
        self:Refresh()
        if self.frame then self:Place(); self:Art(); self:Fade() end
    else
        self:Off()
    end
end

-- Moved and sized where it is: in Blizzard's Edit Mode, or with its place unlocked (Settings: petFrameLocked, 2026-12-17).
function PF:EditMode(on)
    self.editMode = on or nil
    ns.Log("PetFrame", "edit mode %s", on and "on" or "off")
    self:Movable()
end
function PF:Movable()
    local on = self:Enabled() and (self.editMode or ns.Settings:Get("petFrameLocked") == false) or nil
    if on == self.editing then return end
    self.editing = on
    if not self.frame then return end
    self:EditLook()
    self:Refresh()
    self:Fade()
    self:Sync() -- (hidden while editing: drags and the wheel go to the frame)
end
-- The frame as it is while movable or not: the highlight, the drag and the wheel.
function PF:EditLook()
    local f, on = self.frame, self.editing
    f.edit:SetShown(on and true or false)
    f.click:EnableMouseWheel(on and true or false)
    if on then f.click:RegisterForDrag("LeftButton"); self:Label() else f.click:RegisterForDrag() end
end

-- Blizzard's Edit Mode tells addons when it opens and closes (verified on Forever, 2026-11-11).
function PF:HookEditMode()
    local ER = rawget(_G, "EventRegistry")
    if not (ER and ER.RegisterCallback) then return end
    ER:RegisterCallback("EditMode.Enter", function() PF:EditMode(true) end, PF)
    ER:RegisterCallback("EditMode.Exit", function() PF:EditMode(false) end, PF)
end

ns.Start("settled", function()
    -- The bar follows the bond; a new name, the name.
    ns.Bus:On("BOND", function(key) if PF.frame and key == PF.key then PF:Bond(true) end end)
    ns.Bus:On("BOND_LEVEL", function(key) PF:LevelUp(key) end)
    ns.Bus:On("PET_SAID", function(key, kind, text) PF:Said(key, kind, text) end)
    -- Its day full: it sits (Moves:Rest), as on the card.
    ns.Bus:On("BOND_FULL", function(key) if PF.frame and PF.frame:IsShown() and key == PF.key then PF:Refresh() end end)
    ns.Bus:On("ACTIVE_PET", function() if PF.on then PF:Refresh() end end) -- ("Med deg" on or off, or another pet)
    ns.Bus:On("REGISTRY", function() if PF.frame and PF.key then PF:Day() end end)
    PF:HookEditMode()
    PF:Apply()
end)
