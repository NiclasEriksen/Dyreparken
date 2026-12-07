---@class Dyreparken
local ns = select(2, ...)

-- Auto-summon the reserved companion when none is out.
--
-- As unintrusive as possible: only when you're idle (decided 2026-11-06).
-- Not in combat, mounted, on a taxi, flying, dead, stealthed, sitting,
-- eating/drinking, casting or channeling, crafting, or in a battleground/arena.
--
-- Only when NO companion is out: one you summoned yourself is left alone.
--
-- Dormant by design: no OnUpdate. A few events trigger a check (entering the
-- world, combat end, dismount, claiming). A pet you dismiss yourself is NOT
-- noticed until the next of those (decided 2026-11-06): COMPANION_UPDATE
-- would catch it, but it fires for every nearby player's companion too.
--
-- If the check finds you busy, it retries every RETRY_EVERY seconds for up to
-- RETRY_FOR seconds, then waits for the next trigger. One timer at most. Not
-- when the end of being busy is a trigger itself (combat, a mount, death):
-- logged in on a mount, it checked every 3 s for a minute (the log, 2026-11-12).
--
-- Defers to AutoCompanion: if it's loaded, auto-summon is off and we say so
-- once per session.
--
-- Forever quirks (from AutoCompanion):
--  * C_PetJournal.SummonPetByGUID toggles: called on the pet that's out, it
--    dismisses it. We only call it when no pet of ours is out.
--  * There's a short companion-only cooldown (~1.1 s after a pet appears;
--    "Ability is not ready yet"). A retry covers it.
--  * Food/drink buffs are found by spell name (the client's language), via
--    C_UnitAuras.GetAuraDataBySpellName; auras can be secret, so a secret or
--    unreadable answer counts as "busy".
---@class Dyreparken.Summon
local Summon = {}
ns.Summon = Summon

local RETRY_EVERY, RETRY_FOR = 3, 60
-- Busy states whose end is a trigger (PLAYER_REGEN_ENABLED, dismounting, PLAYER_ALIVE/UNGHOST, standing up, the
-- trade skill window closing, PLAYER_ENTERING_WORLD): no retries.
Summon.WAITS_FOR = { combat = true, mounted = true, dead = true, familiar = true, sitting = true, crafting = true,
    loading = true }
local MAX_ATTEMPTS = 3 -- actual summon calls per trigger; each failure shows an error

function Summon:Deferring()
    return C_AddOns.IsAddOnLoaded("AutoCompanion")
end

-- The pet auto-summon keeps out (2026-11-09: independent of adoption): the
-- one picked on its card ("Med deg", OutBadge.lua), else your adopted pet; nil while
-- auto-summon is off (unticked on the card).
function Summon:ActiveKey()
    local char = ns.DB.char
    if not char or not char.autoSummon or self:Deferring() then return nil end
    return char.activePet or ns.Registry:MyPet()
end

-- Make a pet the active one (on), or turn auto-summon off (its box unticked).
local swapTo -- a pet just chosen on its card: it replaces the one out

function Summon:SetActive(key, on)
    local char = ns.DB.char
    if on then
        char.activePet, char.autoSummon = key, true
    elseif self:ActiveKey() == key then
        char.autoSummon = false
    end
    ns.Log("Summon", "active: %s", tostring(self:ActiveKey()))
    self:Watch()
    ns.Bus:Fire("ACTIVE_PET", self:ActiveKey())
    -- Choosing a pet on its card is asking for it now: it replaces whatever
    -- is out (seen 2026-11-09: switching back left the other pet out). Only
    -- this choice swaps; the usual checks never replace a pet that's out.
    swapTo = on and key or nil
    if on then self:Check("active") end
end

-- Turnus' pick (Turnus.lua): the pet kept out from now on. Unlike a choice on its card it replaces only the pet
-- auto-summon put out (the one kept out until now), never one you summoned yourself. That swap waits for its moment
-- (2026-11-23, seen: the day turned while mounted, the dismount's check forgot it, and yesterday's pet stayed out
-- all day): char.swapFrom remembers the pet to replace, for today, until the new one is out or you put out another.
Summon.ROTATE_AFTER = 1
local rotateT = ns.Timers()
function Summon:Rotate(key)
    local old = self:ActiveKey()
    -- (no "Med deg" pet yet, auto-summon on: Turnus' pick becomes it, review 2026-11-24 Q3)
    if old == key or not self:Enabled() then return end
    ns.DB.char.activePet = key
    ns.Log("Summon", "rotate: %s -> %s", tostring(old), key)
    self:Watch()
    ns.Bus:Fire("ACTIVE_PET", key)
    local out = ns.Plain(ns.Pets:Summoned())
    ns.DB.char.swapFrom = out and ns.Pets:KeyOf(out) == old and { day = ns.Today(), key = old } or nil
    swapTo = nil
    -- (a moment later: a hearth that fills the day rotates as it lands, and the loading screen starts just after;
    -- by then Busy knows, review 2026-11-24 Q16: four failed calls into a teleport)
    rotateT:Cancel()
    rotateT:After(Summon.ROTATE_AFTER, function() Summon:Check("active") end)
end

-- This pet was handed over by Turnus today and is still out, waiting for its swap (PetSays keeps it quiet).
function Summon:Leaving(key)
    local from = ns.DB.char.swapFrom
    return from ~= nil and from.key == key and from.day == ns.Today() and self:ActiveKey() ~= key
end

-- The pet out may be replaced: a choice on its card just now, or Turnus' swap still waiting (above).
local function MayReplace(outKey, key)
    if swapTo == key then return true end
    local char = ns.DB.char
    local from = char.swapFrom
    if not from then return false end
    if from.day ~= ns.Today() or outKey ~= from.key then char.swapFrom = nil; return false end
    return true
end

function Summon:Enabled()
    return ns.DB.char.autoSummon and not self:Deferring()
end

-- The Auto-summon checkbox (per character). Turning it on checks right away.
function Summon:SetEnabled(on)
    ns.DB.char.autoSummon = on
    ns.Log("Summon", "auto-summon %s", on and "on" or "off")
    self:Watch()
    -- (the pet kept out changes with it: Moves, Quirks, Bond and the pet frame follow ACTIVE_PET)
    ns.Bus:Fire("ACTIVE_PET", self:ActiveKey())
    if on then self:Check("enabled") end
end


-- Out of combat these are plain values; a secret value counts as busy.
local function Truthy(v)
    if ns.IsSecret(v) then return true end
    return v and true or false
end

-- Food, Drink, Refreshment, Food & Drink: names in the client's language,
-- with the English names as a fallback.
local EATING_SPELLS = { 433, 430, 43180, 45548 }
local eatingNames
local function EatingNames()
    if eatingNames then return eatingNames end
    eatingNames = { ["Food"] = true, ["Drink"] = true, ["Refreshment"] = true, ["Food & Drink"] = true }
    for _, id in ipairs(EATING_SPELLS) do
        local name = ns.SpellName(id)
        if type(name) == "string" and name ~= "" then eatingNames[name] = true end
    end
    return eatingNames
end

local function Eating()
    local byName = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not byName then return false end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return true end
    for name in pairs(EatingNames()) do
        local ok, data = pcall(byName, "player", name, "HELPFUL")
        if not ok then return true end
        if data then return true end
    end
    return false
end

-- A mage's familiar (2026-11-15, the user: "when they use a scroll to summon a familiar (for a buff), our
-- autosummon replaces it and they lose the buff"): it isn't a journal pet, so it reads as none out, and ours
-- replaced it. While one is out (ns.Familiar: its buff, remembered through what can't be read), nothing is
-- summoned; its going (Bus FAMILIAR nil) is a trigger. Never summoned back: the scroll is the mage's to read.

-- Sitting (2026-11-24, /dp probe watch; AC1 of docs/review-2026-11-24): Forever has no UnitStandState, and a
-- summon of another pet while seated takes the pet that was out away, then fails ("You must be standing to do
-- that"). So we follow what you do: the sit key (it toggles: a guess, as AutoCompanion's), the sit emotes and
-- /stand, a jump, and moving (heard only while seated). A chair, a bench or idling into AFK can't be seen: the
-- refusal itself says so (UI_ERROR_MESSAGE, heard only for a moment after our call), and we wait for you to move.
-- Standing up again is a trigger.
Summon.SIT_EMOTES = { SIT = true, SLEEP = true, KNEEL = true, LAYDOWN = true, DEAD = true }
Summon.SITTING_ERRORS = { "SPELL_FAILED_NOT_STANDING", "ERR_CANT_DO_THAT_WHILE_SITTING", "ERR_NOT_WHILE_SITTING" }
Summon.REFUSAL_FOR, Summon.STOOD_AFTER = 1.5, 1
local seated = false
local watching = false -- (Summon:Watch: auto-summon has something to do)
local Stand, Refusal = {}, {} -- (event owners: moving while seated, the refusal's moment)
local standT, refusalT = ns.Timers(), ns.Timers()

local function Sitting() return seated end

-- (no trigger: turned off, or a loading screen, whose own check follows)
local function Unseat()
    seated = false
    ns.Events:OffAll(Stand)
end

function Summon:SitDown(why)
    if seated then return end
    seated = true
    ns.Log("Summon", "seated (%s)", why)
    ns.Events:On("PLAYER_STARTED_MOVING", Stand, function() Summon:StoodUp("moved") end)
    -- A cast stands you up (the review of 2026-11-28 B7: fishing on the spot kept us waiting). One with a cast
    -- time or channelled only: food and drink are instant, and sit you down.
    for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }) do
        ns.Events:On(e, Stand, function() Summon:StoodUp("cast") end, "player")
    end
end

function Summon:StoodUp(why)
    if not seated then return end
    Unseat()
    ns.Log("Summon", "standing (%s)", why)
    standT:Cancel()
    standT:After(Summon.STOOD_AFTER, function() Summon:Check("stood") end)
end

-- The sit key also swims or flies down, and does nothing on a mount.
local function SitKey()
    if Truthy(IsMounted()) or (IsSwimming and Truthy(IsSwimming())) or (IsFlying and Truthy(IsFlying()))
        or (IsFalling and Truthy(IsFalling())) then return end
    if seated then Summon:StoodUp("key") else Summon:SitDown("key") end
end

local function Emote(token)
    token = type(token) == "string" and token:upper() or ""
    if Summon.SIT_EMOTES[token] then Summon:SitDown("emote " .. token)
    elseif token == "STAND" then Summon:StoodUp("emote") end
end

local function SittingError(text)
    text = ns.Plain(text)
    if type(text) ~= "string" then return false end
    for _, name in ipairs(Summon.SITTING_ERRORS) do
        if rawget(_G, name) == text then return true end
    end
    return false
end

-- Our call's answer: a sitting refusal is a seat we couldn't see (and the pet out is already gone).
local function HearRefusal()
    refusalT:Cancel()
    ns.Events:On("UI_ERROR_MESSAGE", Refusal, function(_, _, _, text)
        if SittingError(text) then Summon:SitDown("refused") end
    end)
    refusalT:After(Summon.REFUSAL_FOR, function() ns.Events:OffAll(Refusal) end)
end

local function HookSitting()
    -- (hooks can't be undone: each does nothing while auto-summon has nothing to do)
    local function Hook(name, fn)
        if type(rawget(_G, name)) ~= "function" then return end
        hooksecurefunc(name, function(...) if watching then fn(...) end end)
    end
    Hook("SitStandOrDescendStart", SitKey)
    Hook("DoEmote", Emote)
    Hook("JumpOrAscendStart", function() Summon:StoodUp("jump") end)
end

-- Crafting (2026-11-24, /dp probe watch; AC2 of docs/review-2026-11-24): a summon during a queue lets the item being
-- made finish and drops the rest (seen: Create pressed again by hand). Between two items there's no cast for 0.1-0.2 s,
-- and instant crafts have none at all, so "casting" doesn't cover a queue: while a trade skill window is open we wait,
-- and its closing is a trigger. On Forever TRADE_SKILL_CLOSE comes twice, and also at loading screens with no window
-- (AutoCompanion): one check a moment after the last.
Summon.CRAFTED_AFTER = 1
local crafting = false
local loading = false -- (PLAYER_LEAVING_WORLD until PLAYER_ENTERING_WORLD: a summon into a loading screen fails)
local craftT = ns.Timers()

local function CraftOpen() crafting = true end
local function CraftClosed()
    local was = crafting
    crafting = false
    if not was then return end
    craftT:Cancel()
    craftT:After(Summon.CRAFTED_AFTER, function() Summon:Check("crafted") end)
end

-- Why we can't summon right now, or nil when idle.
local function Busy()
    -- (first: a battleground hides auras, which reads as eating, and that was retried every 3 s all match, 2026-11-29)
    local _, kind = IsInInstance()
    if kind == "pvp" or kind == "arena" then return "pvp" end
    if ns.InCombat() then return "combat" end
    if Truthy(UnitIsDeadOrGhost("player")) then return "dead" end
    if Truthy(IsMounted()) then return "mounted" end
    if Truthy(UnitOnTaxi("player")) then return "taxi" end
    if IsFlying and Truthy(IsFlying()) then return "flying" end
    if IsStealthed and Truthy(IsStealthed()) then return "stealthed" end
    if Truthy(UnitCastingInfo("player")) or Truthy(UnitChannelInfo("player")) then return "casting" end
    if Sitting() then return "sitting" end
    if crafting then return "crafting" end
    if loading then return "loading" end
    if Eating() then return "eating" end
    if ns.Familiar:Out() then return "familiar" end
    return nil
end
Summon.Busy = Busy

local retryUntil, retrying
local attempts = 0
local lastCall -- GetTime() of our last SummonPetByGUID
Summon.CALL_GAP = 1.5 -- (the companion's own cooldown is ~1.1 s; a second call within 0.7 s is dropped silently: /dp probe watch)

function Summon:Check(reason)
    -- (a swap lasts only for its own attempts, never into a later trigger)
    if reason ~= "active" and reason ~= "retry" and reason ~= "verify" then swapTo = nil end
    if not self:Enabled() then return end
    local key = self:ActiveKey()
    if not key then return end
    -- Any companion out counts: never replace one you summoned yourself.
    local out = ns.Plain(ns.Pets:Summoned()) -- (a secret would throw in tostring below)
    -- Every check is logged (not only summons): checks while a pet is out
    -- are how a stray trigger shows up in the log.
    ns.Log("Summon", "check (%s): out=%s", tostring(reason), tostring(out))
    -- (ours came back on its own, after a loading screen or landing: its day's
    -- visit may be due, with no summon call to say so)
    local outKey = out and ns.Pets:KeyOf(out)
    if outKey == key then swapTo, ns.DB.char.swapFrom = nil, nil; ns.Bus:Fire("PET_OUT", key) end
    if out and not MayReplace(outKey, key) then return end
    local guid = ns.Pets:Owned()[key]
    if not guid then return end

    local busy = Busy()
    if busy then
        ns.Log("Summon", "busy: %s", busy)
        -- PvP is a place, not a moment: don't keep polling there. Nor for what ends in a trigger.
        if busy ~= "pvp" and not Summon.WAITS_FOR[busy] then self:Retry(reason) end
        return
    end
    if reason ~= "retry" and reason ~= "verify" then attempts = 0 end
    if attempts >= MAX_ATTEMPTS then
        ns.Log("Summon", "giving up on %s after %d attempts", key, attempts)
        retryUntil, swapTo = nil, nil
        return
    end
    -- One call per CALL_GAP (review 2026-11-24 Q16: Turnus' rotate and leaving combat checked in the same frame, and
    -- called twice; the call toggles, so a second that lands sends the pet home). The next check sees it out.
    if lastCall and GetTime() - lastCall < Summon.CALL_GAP then
        ns.Log("Summon", "a call just now: waiting (%s)", tostring(reason))
        return self:Retry("verify")
    end
    lastCall = GetTime()
    attempts = attempts + 1
    ns.Log("Summon", "summoning %s (%s, attempt %d)", key, tostring(reason), attempts)
    HearRefusal()
    C_PetJournal.SummonPetByGUID(guid)
    -- Verify, and retry if the cooldown or something else refused it.
    self:Retry("verify")
end

function Summon:Retry(reason)
    local now = GetTime()
    if reason ~= "retry" then retryUntil = now + RETRY_FOR end
    if retrying or not retryUntil or now > retryUntil then return end
    retrying = true
    C_Timer.After(RETRY_EVERY, function()
        retrying = false
        if GetTime() <= retryUntil then Summon:Check("retry") end
    end)
end

------------------------------------------------------------------------------
-- Quiet summons
------------------------------------------------------------------------------
-- Summoning a companion on Forever plays a metal clank and an armour sound
-- (file IDs found by AutoCompanion, see docs/FOREVER_API.md). The game uses
-- both elsewhere too (item pickup, gear), so they're muted only for a moment
-- after a summon call, ours or the journal's. The mute is per character
-- (default on). WoW forgets sound mutes on reload, so nothing can stick.
local SUMMON_SOUNDS = { 567569, 568424 }
local QUIET_FOR = 2.5 -- the sound comes with the server's answer, plus the ~1 s cooldown retry
Summon.GAME_RESTORE, Summon.LOGIN_RESTORE = 5, 11 -- the game's own return: within 4 s, 10 after a login (AutoCompanion's)
local quietT, quiet = ns.Timers(), false

local function SetMuted(on)
    local fn = on and MuteSoundFile or UnmuteSoundFile
    if not fn then return end
    for _, id in ipairs(SUMMON_SOUNDS) do fn(id) end
end

-- seconds: how long (QUIET_FOR by default; longer while the game brings the
-- pet back on its own, which comes with no call of ours to hook).
function Summon:QuietSummon(seconds)
    if not ns.DB.char.muteSummonSound then return end
    if not quiet then SetMuted(true); quiet = true end
    quietT:Cancel() -- (a later call keeps it quiet for longer)
    quietT:After(seconds or QUIET_FOR, function()
        quiet = false
        SetMuted(false)
    end)
end

function Summon:SetMuteSound(on)
    ns.DB.char.muteSummonSound = on
    ns.Log("Summon", "summon sound %s", on and "muted" or "on")
    if not on and quiet then
        quiet = false
        quietT:Cancel()
        SetMuted(false)
    end
end

function Summon:Init()
    if self:Deferring() then
        -- AutoCompanion has its own mute option; two mutes would unmute each other early.
        ns.Log("Summon", "AutoCompanion loaded, auto-summon off")
        return
    end
    -- A post-hook: the sound comes later, with the server's answer. Also
    -- catches the journal's Summon button and other addons.
    hooksecurefunc(C_PetJournal, "SummonPetByGUID", function() Summon:QuietSummon() end)
    HookSitting()
    self:Watch()
    -- Just adopted one: it becomes the active pet, auto-summon on, and out it
    -- comes in place of the one out (decided 2026-11-09). Only the adoption:
    -- other edits of our record (a nickname) leave the active pet alone.
    ns.Bus:On("ADOPTED", function(key) Summon:SetActive(key, true) end)
    ns.Bus:On("MY_RECORD", function() Summon:Watch() end)
    -- (gone in a fight: the fight's end is a trigger of its own, which summons. A frame later: the read that
    -- found it gone may be a check's own (Busy), which would summon too, and a second call toggles ours away.)
    ns.Bus:On("FAMILIAR", function(key)
        if key or not watching then return end
        C_Timer.After(0, function() if not ns.InCombat() then Summon:Check("familiar") end end)
    end)
end

-- The triggers, registered only while auto-summon can do anything: it's on,
-- and there's an adopted pet (every mount change started a timer before).
function Summon:Watch()
    local want = self:Enabled() and self:ActiveKey() ~= nil
    if want == watching then return end
    watching = want
    if not want then
        ns.Events:OffAll(Summon)
        Unseat()
        crafting, loading = false, false
        return
    end
    ns.Events:On("PLAYER_LEAVING_WORLD", Summon, function() loading = true end)
    ns.Events:On("TRADE_SKILL_SHOW", Summon, CraftOpen)
    ns.Events:On("TRADE_SKILL_CLOSE", Summon, CraftClosed)
    -- After a loading screen the summon can fail: give the world a moment. The game
    -- brings the last pet back by itself there, clank and all (2026-11-10, as
    -- AutoCompanion does: longer after a login or /reload).
    ns.Events:On("PLAYER_ENTERING_WORLD", Summon, function(_, _, login, reload)
        Unseat() -- (a loading screen stands you up, and closes a trade skill window)
        crafting, loading = false, false
        Summon:QuietSummon((login or reload) and Summon.LOGIN_RESTORE or Summon.GAME_RESTORE)
        C_Timer.After(3, function() Summon:Check("PLAYER_ENTERING_WORLD") end)
    end)
    ns.Events:On("PLAYER_REGEN_ENABLED", Summon, function(_, event) Summon:Check(event) end)
    -- Landing / dismounting is when the pet usually goes missing.
    ns.Events:On("PLAYER_MOUNT_DISPLAY_CHANGED", Summon, function()
        if not Truthy(IsMounted()) then Summon:QuietSummon(Summon.GAME_RESTORE) end -- (and the game's own return)
        C_Timer.After(1.5, function() Summon:Check("dismount") end)
    end)
    -- Back on your feet: the retries while dead give up after a minute, and a
    -- corpse run takes longer (code review 2026-11-10). PLAYER_ALIVE also fires
    -- on releasing to a ghost and at loading screens: only once really alive.
    -- Only after a real death (code review 2026-11-10: at a loading screen a check
    -- 1 s in could toggle away the pet the game was putting back).
    local function Alive(_, event)
        if not Summon.died or Truthy(UnitIsDeadOrGhost("player")) then return end
        Summon.died = false
        Summon:QuietSummon(Summon.GAME_RESTORE)
        C_Timer.After(1, function() Summon:Check(event) end)
    end
    ns.Events:On("PLAYER_DEAD", Summon, function() Summon.died = true end)
    ns.Events:On("PLAYER_ALIVE", Summon, Alive)
    ns.Events:On("PLAYER_UNGHOST", Summon, Alive)
end

-- Once a character (review 2026-11-19: it came at every login while both addons were in).
function Summon:AnnounceDeferral()
    if self:Deferring() and ns.DB.char.autoSummon and not ns.DB.char.toldDeferral then
        ns.DB.char.toldDeferral = true
        ns.Print(ns.L["summon.deferred"])
    end
end

ns.Start("login", function() Summon:Init() end)
ns.Start("settled", function() Summon:AnnounceDeferral() end)
