---@class Dyreparken
local ns = select(2, ...)

-- Today's wish (2026-11-08): each day your adopted pet wishes for one thing
-- it likes. Done with it out, the wish brings Config.BOND_WISH_POINTS (past
-- the day's limit since 2026-11-13: Bond.REWARDS.wish `beyond`), a line in chat, and a tick on its card. A reason to do
-- something with your pet today, not just have it out.
--
-- The wish is one of the pet's likes (Personality), picked from the date and
-- the pet, so it holds all day and through reloads; never something you
-- can't do when you like (dying, a level). Kept per character in
-- char.wish = { day, pet, id, done }.
--
-- Streaks (2026-11-11, the user): every day a wish comes true counts, whichever adopted pet
-- wished it (char.wishes); a day without one ends the run. Shown on the line from two days in a
-- row; achievements at 7 and 30 in a row and 100 in all.
---@class Dyreparken.Wish
local Wish = {}
ns.Wish = Wish

-- Likes that can't be a wish: you can't do them on demand (Activity.KINDS: wish = false).
Wish.NEVER = {}
for _, k in ipairs(ns.Activity.KINDS) do
    if k.wish == false then Wish.NEVER[k.id] = true end
end

-- Wishes beyond its likes (2026-11-11, the user): now and then any pet wishes for time by a
-- campfire, and a cozy one for a night in a sleeping bag. One day in CAMP_EVERY each, by the date.
Wish.CAMP_EVERY = 6
-- ... and, rarer, any pet wishes for a guildmate's /klapp (2026-11-19, the user: "a rare daily wish"), one day in
-- PAT_EVERY, only with guildmates about lately (Wish.Company): else nobody would be there to give it.
Wish.PAT_EVERY = 10
local function Sleeper(key) return ns.Personality:Tagged(key, "sleeper") end -- (Personality.TRAITS' `is`)

------------------------------------------------------------------------------
-- Wishes by nature (2026-11-14, the user: "wishing to meet guildies etc, using the events we already
-- track, and which suits the traits/family ... visit specific zones (also related to family)"). One day in
-- EXTRA_EVERY, a pet with one that fits wishes for it instead of a like:
--   company from the guild, for a social pet (Personality tag "social", or a family in SOCIAL's list),
--     never a loner (Einstøing): in a group with a guildmate, a playdate, a guildmate's pet met;
--   a trip to a zone of its nature: its families' homes (Quirks.HOME_ZONES) and its traits' zones
--     (Vinterpels the cold, Solelsker the warm, Skybåren the high, Ordensdyr the cities), only zones in
--     ZONES that your character can reach (its lowest level at most yours, not the other faction's).
-- Each choice is as likely (a pet with many zones doesn't wish for trips more often).
------------------------------------------------------------------------------
Wish.EXTRA_EVERY = 4
Wish.SOCIAL = {
    guildgroup = { "wolf" },          -- (a pack)
    playmate = { "rabbit", "festive" },
    guildpet = { "farm", "rodent" },
}
Wish.SOCIAL_ORDER = { "guildgroup", "playmate", "guildpet" }
-- Zones a trip can be to (Data/Zones.lua): the lowest level that goes there, and the faction whose own land
-- it is (the other faction's never comes up). Not instances, nor battlegrounds (no level).
Wish.ZONES = {}
for name, r in pairs(ns.Zones.rows) do
    if r.level then Wish.ZONES[name] = { r.level, r.faction } end
end
-- Its traits' zones (by the trait's moment: Personality's lists).
Wish.TRAIT_ZONES = { vinterpels = "COLD", solelsker = "WARM", skybaren = "HIGH", ordensdyr = "CITIES" }

-- The zones this pet would like a trip to, that you can reach now: sorted names.
function Wish.Zones(key)
    local set = {}
    for _, f in ipairs(ns.Scenes:Families(key)) do
        for _, z in ipairs(ns.Quirks.HOME_ZONES[f] or {}) do set[z] = true end
    end
    for trait, list in pairs(Wish.TRAIT_ZONES) do
        if ns.Personality:Has(key, trait) then
            for z in pairs(ns.Personality[list]) do set[z] = true end
        end
    end
    local level = tonumber(ns.Plain(UnitLevel("player"))) or 1
    local faction = ns.Plain((UnitFactionGroup("player")))
    -- (not where you are: logged out in your capital, an Ordensdyr's trip there came true as it was made;
    -- the bug hunt, 2026-11-14)
    set[ns.Plain(GetZoneText()) or false] = nil
    local list = {}
    for z in pairs(set) do
        local row = Wish.ZONES[z]
        if row and row[1] <= level and (not row[2] or row[2] == faction) then list[#list + 1] = z end
    end
    table.sort(list)
    return list
end

-- The company wishes that fit this pet (SOCIAL_ORDER's order).
-- Only with guild company lately (the user, 2026-11-14: a solo player's streak broke on them): a guildmate
-- in your group, their pet met or a playdate within COMPANY_DAYS (char.company), or in your group now.
Wish.COMPANY_DAYS = 3
Wish.COMPANY = { guildgroup = true, guildpet = true, playmate = true, patted = true }
function Wish.Company()
    local at = ns.DB.char.company
    if at and ns.Now() - at <= Wish.COMPANY_DAYS * 86400 then return true end
    return ns.Activity.Guildmate() ~= nil
end
function Wish.Social(key)
    local list = {}
    if ns.Personality:Tagged(key, "loner") or not Wish.Company() then return list end
    local social = ns.Personality:Tagged(key, "social")
    local families = {}
    for _, f in ipairs(ns.Scenes:Families(key)) do families[f] = true end
    for _, id in ipairs(Wish.SOCIAL_ORDER) do
        local fits = social
        for _, f in ipairs(Wish.SOCIAL[id]) do fits = fits or families[f] end
        if fits and ns.Activity:Available(id) then list[#list + 1] = id end
    end
    return list
end

-- A day's rolls, the same for a pet all day. Not Adler32 (until 2026-11-22): mod a small number it is the text's
-- byte sum, so two rolls of one day ("extra ...", "extra pick ...") moved together. A pet with four likes never
-- wished for its fourth, and with four extra choices always got the last. A polynomial hash, then squarings
-- (nonlinear, so a shared suffix doesn't tie the rolls), mod a prime under 2^26: h * h stays exact in a double.
Wish.HASH_M = 67108859
function Wish.Hash(text)
    local M, h = Wish.HASH_M, 0
    for i = 1, #text do h = (h * 31 + text:byte(i)) % M end
    for _ = 1, 3 do h = (h * h + 12345) % M end
    return h
end
local Hash = Wish.Hash

-- A wish by nature on this day, or nil: its id, and the zone for a trip.
function Wish:Extra(key, day)
    if Hash("extra " .. day .. " " .. key) % self.EXTRA_EVERY ~= 0 then return nil end
    local choices = self.Social(key)
    local zones = self.Zones(key)
    if #zones > 0 then choices[#choices + 1] = "zone" end
    if #choices == 0 then return nil end
    local id = choices[Hash("extra pick " .. day .. " " .. key) % #choices + 1]
    if id == "zone" then return id, zones[Hash("zone " .. day .. " " .. key) % #zones + 1] end
    return id
end

-- What the pet wishes for on a day ("YYYYMMDD"): the wish's id, and its zone for a trip. Never yesterday's again
-- (2026-11-27, the user, from the log: a guildmate's /klapp two days running, given neither day): the same draw
-- as yesterday's wish takes another of its choices. Yesterday's is the one saved when it was ours (char.wish), else
-- drawn the same way, REPEAT_DEPTH days back at most (a run of repeats that long is too rare to matter).
Wish.REPEAT_DEPTH = 3
function Wish:For(key, day, depth)
    local id, zone = self:Drawn(key, day)
    depth = depth or self.REPEAT_DEPTH
    if depth <= 0 then return id, zone end
    local before, w = ns.DayBefore(day), ns.DB.char.wish
    local was, wasZone
    if w and w.day == before and w.pet == key then
        was, wasZone = w.id, w.zone
    else
        was, wasZone = self:For(key, before, depth - 1)
    end
    if id ~= was or zone ~= wasZone then return id, zone end
    local rest = {}
    for _, c in ipairs(self:Choices(key)) do if c ~= was then rest[#rest + 1] = c end end
    if #rest == 0 then return id, zone end
    return rest[Hash("again " .. day .. " " .. key) % #rest + 1]
end

-- A pat's day by the day's rolls alone, the same on every client (MayWishPat): not a camp's or a sleeping bag's,
-- and not the day after one (the no-repeat rule, by the rolls, so a guildmate's client knows it too).
local function PatRoll(self, key, day)
    local roll = Hash("camp " .. day .. " " .. key) % self.CAMP_EVERY
    if roll == 0 and ns.Activity:Available("camp") then return false end
    if roll == 1 and Sleeper(key) and ns.Activity:Available("rested") then return false end
    return Hash("pat " .. day .. " " .. key) % self.PAT_EVERY == 0 and ns.Activity:Available("patted") == true
end
local function PatDay(self, key, day) return PatRoll(self, key, day) and not PatRoll(self, key, ns.DayBefore(day)) end

-- The day's draw, before the no-repeat rule (For).
function Wish:Drawn(key, day)
    local roll = Hash("camp " .. day .. " " .. key) % self.CAMP_EVERY
    if roll == 0 and ns.Activity:Available("camp") then return "camp" end
    if roll == 1 and Sleeper(key) and ns.Activity:Available("rested") then return "rested" end
    if PatDay(self, key, day) and self.Company() then return "patted" end
    local extra, zone = self:Extra(key, day)
    if extra then return extra, zone end
    local choices = self:Choices(key)
    return choices[Hash("wish " .. day .. " " .. key) % #choices + 1]
end

-- Whether a guildmate's adopted pet may wish for a pat today (review 2026-11-24 Q25, the user: "Kan ønske seg en
-- klapp"). The day's rolls are For's, the same on every client; only the owner's company (Company: char.company) is
-- theirs alone, so this can rule a pat wish out, never be sure of one. PatDay is Drawn's own rolls.
function Wish:MayWishPat(key, day)
    return PatDay(self, key, day or ns.Today())
end
-- (a guildmate's pet, adopted by them: the line for their tooltips; nil when it can't be today)
function Wish:PatHint(key)
    local holder = key and ns.Registry:Holder(key)
    if not holder or holder == ns.PlayerKey() or not self:MayWishPat(key) then return nil end
    return ns.L["wish.pat.maybe"]
end

-- What a pet may wish for on a plain day: its likes, and for a pet with fewer than MIN_CHOICES of them that can be
-- wished for, more to the wish's pool only (review 2026-11-24 Q29, the user: "we need more types of wishes for
-- those": with one, it wished for the same thing on half its days): its minor like once your bond has unlocked it
-- (never a secret told by a wish), its families' likes, then GENERAL. No points come from these but the wish's.
Wish.MIN_CHOICES = 3
Wish.GENERAL = { "quest", "explore", "taxi" }
function Wish:Choices(key)
    local choices, seen = {}, {}
    local function Add(act)
        -- (and only what this client can see happen: a wish nobody can fulfil wastes the day)
        -- (company, only with guildmates about lately: Flokkdyr's like since 2026-11-19, as the extra wishes)
        if act and not seen[act] and not self.NEVER[act] and ns.Activity:Available(act)
            and not (self.COMPANY[act] and not self.Company()) then
            seen[act] = true
            choices[#choices + 1] = act
        end
    end
    local _, list = ns.Personality:Of(key)
    for _, act in ipairs(list) do Add(act) end
    if #choices < self.MIN_CHOICES then
        Add(ns.Personality:MinorLike(key))
        for _, f in ipairs(ns.Scenes:Families(key)) do
            for _, act in ipairs(ns.Personality.BY_FAMILY[f] or {}) do
                if #choices < self.MIN_CHOICES then Add(act) end
            end
        end
        for _, act in ipairs(self.GENERAL) do
            if #choices < self.MIN_CHOICES then Add(act) end
        end
    end
    if #choices == 0 then choices = { "quest" } end
    return choices
end

-- Today's wish for your adopted pet: { pet, id, done }, or nil without one.
function Wish:Today()
    local key = ns.Registry:MyPet()
    if not key then return nil end
    local day = ns.Today()
    local w = ns.DB.char.wish
    if not w or w.day ~= day or w.pet ~= key then
        local id, zone = self:For(key, day)
        w = { day = day, pet = key, id = id, zone = zone, done = false }
        ns.DB.char.wish = w
        self:Arm()
        self:Auto(w)
    end
    return w
end

-- Today's wish as it's stored, without making one (it's made on demand: Wish:Today).
local function Stored()
    local w = ns.DB.char and ns.DB.char.wish
    if w and w.day == ns.Today() and w.pet == ns.Registry:MyPet() then return w end
end

-- What a wish is for, as a noun ("fisking", "en tur til Tanaris").
function Wish.Noun(w)
    if w.id == "zone" then return ns.T("wish.zone.noun", { zone = w.zone }) end
    return ns.Personality.NOUN[w.id]
end

-- The card's line for a wish: one of its own lines (wish.say.<id>.N, and the player's class's and race's:
-- ns.Lines), the same all day; else the usual.
function Wish.Line(w)
    local vars = { pet = ns.Registry:NameOf(w.pet), activity = Wish.Noun(w), zone = w.zone }
    local list = ns.Lines("wish.say." .. w.id)
    if #list == 0 then return ns.T("wish.line", vars) end
    return ns.T(list[Hash("line " .. w.day .. " " .. w.pet) % #list + 1], vars)
end

-- The wish line's tooltip: what today's wish gives, and the streak.
function Wish.Lines()
    local w = Wish:Today()
    if not w then return nil end
    local lines = {
        { ns.L["wish.title"], 1, 0.82, 0 },
        { ns.T(w.done and "wish.tip.done" or "wish.tip", { pet = ns.Registry:NameOf(w.pet),
            n = ns.Config.BOND_WISH_POINTS }), 1, 1, 1, true },
    }
    local run, counted = Wish:Streak()
    if counted and run >= 2 then
        lines[3] = { ns.T("wish.streak.tip", { n = run }), 0.4, 1, 0.4, true }
    elseif not counted and run >= 1 then
        lines[3] = { ns.T("wish.streak.keep", { n = run + 1 }), 1, 0.82, 0, true }
    end
    return lines
end


function Wish:OnActivity(id, key)
    local w = self:Today()
    if not w or w.done or w.pet ~= key then return end
    if w.id == id then return self:Grant(w) end
    self:Auto(w) -- (anything done with it out: the day's first time out, most of the time)
end

-- The wish comes true: its points (Bond.REWARDS.wish), its line (textKey, and fullKey for a full day;
-- the usual one by default) and the day in the streak.
-- vars: more for the line ({ who } for a friend's).
function Wish:Grant(w, textKey, fullKey, vars)
    textKey, fullKey = textKey or "wish.granted", fullKey or "wish.granted.full"
    w.done = true
    if ns.Moves then ns.Moves:Owe(w.pet, "joy") end -- (a happy hop on its card, once)
    self:Arm()
    local all = { pet = ns.Registry:NameOf(w.pet), activity = Wish.Noun(w) }
    for k, v in pairs(vars or {}) do all[k] = v end
    ns.Bond:Reward("wish", w.pet, ns.Bond.Line(textKey, fullKey, all))
    local s = ns.DB.char.wishes
    if w.id then s.kinds = s.kinds or {}; s.kinds[w.id] = true end
    self:Count(w.day)
end

------------------------------------------------------------------------------
-- Wishes a character has outgrown (2026-11-13, the user, D2 option B). A new place for this pet was
-- the only way to an explore wish, so a pet that has seen your usual zones could hardly have one,
-- and a skill-up can't happen with every profession at its cap. So on an explore wish's day, finding
-- a new area yourself ("Discovered: %s") or entering a zone not fully explored (the Explore Eastern
-- Kingdoms / Kalimdor achievements' criteria) does it too; with all explored (Explore Azeroth) and
-- every zone on those lists seen by this pet, and with every profession at its current cap, the
-- wish comes true by itself, with its own line. Always with the pet out, like any wish. The explore
-- activity itself (the bond's firsts) is unchanged: this is only what fulfils the wish.
-- Cheap: the events are registered only while today's wish is an unfulfilled explore (Wish:Arm),
-- and the auto checks run when a wish is made, when its card shows, and when the pet does something.
------------------------------------------------------------------------------
Wish.EXPLORE = { all = 62053, lists = { 62353, 62355 }, category = 15607 } -- (/dp probe api legacy, 2026-11-13)

local Call = ns.Read

-- Whether an achievement is done: by its id, else (if the id form gives nothing) found once in the
-- Explorer category by position.
local byIndex -- id -> index in Wish.EXPLORE.category
function Wish.AchievementDone(id)
    local got, _, _, done = Call(GetAchievementInfo, id)
    if ns.Plain(got) == id then return ns.Plain(done) == true end
    local cat = Wish.EXPLORE.category
    if not byIndex then
        byIndex = {}
        for i = 1, tonumber(ns.Plain((Call(GetCategoryNumAchievements, cat)))) or 0 do
            local aid = ns.Plain((Call(GetAchievementInfo, cat, i)))
            if type(aid) == "number" then byIndex[aid] = i end
        end
    end
    if not byIndex[id] then return false end
    _, _, _, done = Call(GetAchievementInfo, cat, byIndex[id])
    return ns.Plain(done) == true
end

-- Each zone criterion of Explore Eastern Kingdoms and Kalimdor: fn(name, done); true from fn stops.
local function EachZone(fn)
    for _, id in ipairs(Wish.EXPLORE.lists) do
        for j = 1, tonumber(ns.Plain((Call(GetAchievementNumCriteria, id)))) or 0 do
            local name, _, done = Call(GetAchievementCriteriaInfo, id, j)
            name, done = ns.Plain(name), ns.Plain(done)
            if type(name) == "string" and fn(name, done == true) then return true end
        end
    end
end

-- A zone on those lists not fully explored yet.
function Wish.ZoneOpen(zone)
    return type(zone) == "string" and EachZone(function(name, done) return name == zone and not done end) == true
end

-- Everything explored, and this pet has been to every zone on the lists (char.places: map ids, or
-- zone names in instances).
function Wish.SeenAll(key)
    if not Wish.AchievementDone(Wish.EXPLORE.all) then return false end
    local seen = {}
    for place in pairs(ns.DB.char.places[key] or {}) do
        local map = tonumber(place:match("^m(%d+)$"))
        ---@type { name: string }?
        local info = map and C_Map and C_Map.GetMapInfo and Call(C_Map.GetMapInfo, map)
        local name = info and ns.Plain(info.name) or place:match("^z(.+)$")
        if name then seen[name] = true end
    end
    local any = false
    local missing = EachZone(function(name) any = true; return not seen[name] end)
    return any and not missing
end

-- Every profession at its current cap (what a trainer can teach now). Weapon skills can't be read
-- (no GetSkillLineInfo on Forever), so they don't count. No professions at all: not capped, since
-- learning one is a skill-up you can still have.
function Wish.Capped()
    local slots = { Call(GetProfessions) }
    local any = false
    for slot = 1, 6 do
        local i = ns.Plain(slots[slot])
        if type(i) == "number" then
            local _, _, rank, max = Call(GetProfessionInfo, i)
            rank, max = ns.Plain(rank), ns.Plain(max)
            if type(rank) ~= "number" or type(max) ~= "number" or rank < max then return false end
            any = true
        end
    end
    return any
end

-- The wishes with no chip of their own borrow one's icon.
Wish.ICON = { zone = "explore", guildgroup = "chat", guildpet = "meet", playmate = "meet", patted = "cuddle" }

-- A wish that comes true by itself, checked with the pet out (and out of combat: the pet can't be read in it).
function Wish:Auto(w)
    if not w or w.done or not Wish.AUTO[w.id] then return end
    if ns.InCombat() or ns.Pets:OutKey() ~= w.pet then return end
    -- (already there, or already together, as the wish is made or the pet comes out)
    if w.id == "zone" and ns.Plain(GetZoneText()) == w.zone then
        self:Grant(w)
    elseif w.id == "guildgroup" and ns.Activity.Guildmate() then
        self:Grant(w)
    elseif w.id == "skill" and self.Capped() then
        self:Grant(w, "wish.auto.skill", "wish.auto.skill.full")
    elseif w.id == "explore" and self.SeenAll(w.pet) then
        self:Grant(w, "wish.auto.explore", "wish.auto.explore.full")
    end
end

Wish.AUTO = { skill = true, explore = true, zone = true, guildgroup = true }

-- An explore wish's other ways, with the pet out.
local function Explored(how)
    ns.Events:OutOfCombat(function()
        local w = Wish:Today()
        if not w or w.done or w.id ~= "explore" or ns.Pets:OutKey() ~= w.pet then return end
        ns.Log("Wish", "explore wish by %s", how)
        Wish:Grant(w)
    end)
end
local WATCH = { name = "Wish" } -- (our owner key for ns.Events and Activity:Want)
local armed = false -- the wish watched for: its id, or false

local function Pending(id)
    local w = Wish:Today() -- (past midnight: the new day's wish, which arms or drops these)
    return w and not w.done and w.id == id and w
end
local function OnDiscovered(_, event, a, b)
    if not Pending("explore") then return end
    local text = ns.Plain(event == "UI_INFO_MESSAGE" and b or a)
    if type(text) ~= "string" then return end
    for _, global in ipairs({ "ERR_ZONE_EXPLORED", "ERR_ZONE_EXPLORED_XP" }) do
        local pattern = ns.Activity.FormatPattern(_G[global])
        if pattern and text:match(pattern) then return Explored("discovery") end
    end
end
local function OnZone()
    if not (Pending("explore") or Pending("zone")) then return end
    -- (a few seconds on, like Activity:CheckPlace: the companion is back out after the loading screen)
    C_Timer.After(5, function()
        if Pending("explore") and Wish.ZoneOpen(ns.Plain(GetZoneText())) then return Explored("zone") end
        local w = Pending("zone")
        if w then ns.Events:OutOfCombat(function() Wish:Auto(w) end) end
    end)
end
Wish.WATCH = WATCH

------------------------------------------------------------------------------
-- A friend's gathering (2026-11-15, the user: "my pet wishes for mining, which I don't have, but maybe if
-- someone in party mined an ore nearby?"): a gathering wish comes true when a party member mines, picks
-- herbs, skins or fishes within about 40 yards (ns.UnitNear) while your adopted pet is out; its own line
-- names them. The wish only: not your activity (no like points, counters or achievements). Party only,
-- out of combat.
-- By message, not by their casts: a party member's casts are secret on Forever unless the spell is flagged
-- never secret (Blizzard's API docs for 70938: SecretWhenUnitSpellCastRestricted), so listening to them
-- would hear nothing. So each Dyreparken in a party tells it "I gathered" (GATHER on PARTY, the user the
-- same day: "only in party"), which only friends with the addon do. A new kind and no X-Protocol bump
-- (the user: "it shouldn't hinder syncing"): older clients drop kinds they don't know (spec 52).
------------------------------------------------------------------------------
Wish.GATHER = { mine = true, herb = true, skin = true, fish = true }
Wish.GATHER_EVERY = 20 -- seconds between two GATHERs of one kind (a fishing cast is ~20 s; a node's few)
local told = {} -- kind -> GetTime() it was last told
local users = {} -- sender -> true: a message of ours came from them this session (anyone with Dyreparken)

-- Someone in our party with Dyreparken: heard this session, or in the guild's owners store (each member with it
-- has an entry there, Owners) (the review of 2026-11-28 Y7: GATHER went every 20 s while gathering, to parties
-- with nobody to hear it).
function Wish.Listener()
    local me, g = ns.PlayerKey(), ns.DB:Guild()
    local owns = g and g.owns or {}
    for _, name in ipairs(ns.GroupKeys()) do
        if name ~= me and (users[name] or owns[name]) then return true end
    end
    return false
end

-- Ours: told the party, a party and not a raid (where nobody listens), at most one a kind per GATHER_EVERY.
function Wish:Gathered(kind)
    if not Wish.GATHER[kind] or not ns.Plain(IsInGroup()) or ns.Plain(IsInRaid()) then return end
    local ok, heard = pcall(Wish.Listener) -- (a group's names can read secret: nobody, then)
    if not (ok and heard) then return end
    local now = GetTime()
    if told[kind] and now - told[kind] < self.GATHER_EVERY then return end
    told[kind] = now
    ns.Comm:Send("GATHER", { g = kind }, "PARTY")
end

-- Theirs: a party member near us gathered (untrusted: any kind, anyone; only a party's member counts).
function Wish:Heard(sender, kind)
    local w = Pending(armed)
    if not (w and Wish.GATHER[w.id] and kind == w.id) then return end
    if ns.Plain(IsInRaid()) or ns.InCombat() then return end
    local unit = ns.GroupUnit(sender)
    if not unit then return end
    if ns.Pets:OutKey() ~= w.pet then ns.Log("Wish", "%s gathered %s, the pet isn't out", sender, kind); return end
    if not ns.UnitNear(unit, "wish") then return end
    ns.Log("Wish", "%s gathered %s near us: the wish", sender, kind)
    self:Grant(w, "wish.granted.friend", "wish.granted.friend.full", { who = sender })
end

------------------------------------------------------------------------------
-- A node seen (2026-11-19, the user, review 04 1.1: "Let them succeed on a node seen, preferably if you hover
-- one"): a gathering wish was out of reach for a character without the profession. Your pet out and the mouse
-- over a herb, a vein or a skinnable corpse that says so in its tooltip: the wish comes true. Out of combat, only
-- while such a wish is pending (the post-calls cost one check otherwise). The tooltip's words are the client's
-- (enUS): unverified on Forever, so while a gathering wish waits, a world object's lines go to the debug log.
------------------------------------------------------------------------------
-- (seen 2026-11-19: "Wild Steelbloom / Herbalism", "Iron Deposit / Requires Mining")
Wish.NODE_WORDS = { herb = { "herbalism" }, mine = { "mining" }, skin = { "skinnable" } }

-- Which gathering a tooltip's lines speak of (a list of strings), or nil. A unit (a creature, not a node) only
-- by "Skinnable", and never one that's a trainer (review 2026-11-19: "Herbalism Trainer" would have done it).
function Wish.NodeKind(lines, unit)
    for _, text in ipairs(lines) do
        if type(text) == "string" and text:lower():find("trainer", 1, true) then return nil end
    end
    for _, text in ipairs(lines) do
        local lower = type(text) == "string" and text:lower()
        if lower then
            for kind, words in pairs(Wish.NODE_WORDS) do
                if not unit or kind == "skin" then
                    for _, word in ipairs(words) do if lower:find(word, 1, true) then return kind end end
                end
            end
        end
    end
end

-- The pet the wish waits for, out with you, on foot (the user, 2026-11-19: not from a flight path or a mount,
-- where the game puts it away; that it didn't count there was right).
local function AtHand(key)
    return ns.Pets:OutKey() == key and not ns.Plain(IsMounted()) and not ns.Plain(UnitOnTaxi("player"))
end

function Wish:Hovered(tooltip, data, unit)
    if not (armed and Wish.NODE_WORDS[armed]) or tooltip ~= GameTooltip then return end
    local w = Pending(armed)
    if not w or ns.InCombat() or not AtHand(w.pet) then return end
    local lines = {}
    for _, l in ipairs(type(data) == "table" and type(data.lines) == "table" and data.lines or {}) do
        local text = type(l) == "table" and ns.Plain(l.leftText)
        if type(text) == "string" then lines[#lines + 1] = text end
    end
    local kind = Wish.NodeKind(lines, unit)
    if ns.Debug.enabled and #lines > 0 and lines[1] ~= "" then ns.Log("Wish", "hovered: %s (%s)", table.concat(lines, " / "), tostring(kind)) end -- (every tooltip with text: 445 empty ones a session, 2026-11-24)
    if kind ~= w.id then return end
    self:Grant(w, "wish.granted.node", "wish.granted.node.full")
end

-- What today's wish needs watched, while it isn't done: its activity (a like is watched by the bond
-- already, but a campfire or company from the guild isn't), an explore's other ways, a trip's zone.
-- Nothing otherwise.
function Wish:Arm()
    local w = Stored()
    local want = (w and not w.done and w.id) or false
    if want == armed then return end
    armed = want
    ns.Events:OffAll(WATCH)
    ns.Activity:WantOnly(WATCH, (want and ns.Activity.KIND[want]) and { [want] = true } or {})
    if want == "explore" then
        ns.Events:On("UI_INFO_MESSAGE", WATCH, OnDiscovered)
        ns.Events:On("CHAT_MSG_SYSTEM", WATCH, OnDiscovered)
    end
    if want == "explore" or want == "zone" then ns.Events:On("ZONE_CHANGED_NEW_AREA", WATCH, OnZone) end
    ns.Log("Wish", "watch %s", tostring(want))
end
-- Whether today's wish has events of its own watched (an explore's, a trip's).
function Wish:Watching() return armed == "explore" or armed == "zone" end
function Wish:Armed() return armed end -- (/dp state)

local DayBefore = ns.DayBefore

-- A wish came true on `day`: counted once a day (another pet's wish the same day, after a swap, isn't
-- a second day).
function Wish:Count(day)
    local s = ns.DB.char.wishes
    if s.last == day then return end
    s.streak = (s.last and s.last == DayBefore(day)) and (s.streak or 0) + 1 or 1
    s.n = (s.n or 0) + 1
    s.best = math.max(s.best or 0, s.streak)
    s.last = day
    ns.Bus:Fire("WISH_DONE")
end

-- Days in a row so far: the run still holds today if its last day was today or yesterday.
-- Returns the run, and whether today already counts.
function Wish:Streak()
    local s, today = ns.DB.char.wishes, ns.Today()
    if s.last == today then return s.streak or 0, true end
    if s.last and s.last == DayBefore(today) then return s.streak or 0, false end
    return 0, false
end

-- Said once a day, at your adopted pet's day's visit (review 2026-11-24 Q12: only the card and the pet frame, off by
-- default, showed it; wishes came true by accident, and a casual player couldn't chase a streak). Not once it's done,
-- and through Moments, one line at a time, a minute after the visit: the day's own lines (a holiday, an egg) go first.
-- Chatter "Ingenting" hides it as every other.
Wish.TELL_AFTER = 60
-- Untold this long after it was asked (the moments queue drops what waits past a minute, or past four: the review
-- of 2026-11-28 B5, a busy login), the pet's next activity asks again.
Wish.RETELL_AFTER = 300
local tellT, askedAt = ns.Timers(), nil
function Wish:Tell()
    local w = self:Today()
    if not w or w.done or w.told then return end
    tellT:Cancel()
    tellT:After(Wish.TELL_AFTER, function() Wish:TellNow() end)
end
function Wish:TellNow()
    local w = Stored()
    if not w or w.done or w.told then return end
    askedAt = GetTime()
    local function Say()
        if w.done or w.told or w ~= Stored() then return end
        ns.Moments:Say({ text = ns.T("wish.today", { line = Wish.Line(w), n = ns.Config.BOND_WISH_POINTS }), key = w.pet,
            why = "the wish", id = "wish", delay = "day", said = function() w.told = true end })
    end
    if ns.Moments:Pending() then ns.Moments:Later("wish", Say) else Say() end
end

function Wish:Retell()
    local w = Stored()
    if not askedAt or not w or w.done or w.told or ns.Moments:Queued("wish") then return end
    if GetTime() - askedAt < Wish.RETELL_AFTER then return end
    ns.Log("Wish", "untold: asked again")
    Wish:TellNow()
end

function Wish:Init()
    -- (OnActivity checks the pet out is today's wisher: your adopted pet.)
    ns.Bus:On("ACTIVITY", function(id, _, key)
        if key and key == ns.Registry:MyPet() then
            if id == "day" then Wish:Tell() else Wish:Retell() end
        end
        if Wish.COMPANY[id] then ns.DB.char.company = ns.Now() end
        if Wish.GATHER[id] then Wish:Gathered(id) end
        Wish:OnActivity(id, key)
    end)
    ns.Comm:Register("GATHER", function(msg, sender) Wish:Heard(sender, msg.g) end, "GROUP")
    ns.Bus:On("COMM_INCOMING", function(sender) if type(sender) == "string" then users[sender] = true end end)
    -- (world objects, and units for a skinnable corpse; pcall'd: a surprise in a tooltip's data is no Lua error)
    local TDP, types = rawget(_G, "TooltipDataProcessor"), Enum.TooltipDataType
    if TDP and TDP.AddTooltipPostCall and types then
        for _, kind in ipairs({ types.Object, types.Unit }) do
            TDP.AddTooltipPostCall(kind, function(tooltip, data)
                local ok, err = pcall(Wish.Hovered, Wish, tooltip, data, kind == types.Unit)
                if not ok then ns.Log("Wish", "hover error: %s", tostring(err)) end
            end)
        end
    end
    -- (the company's activities heard always: what the social wishes are offered by)
    for id in pairs(Wish.COMPANY) do ns.Activity:Want(id, Wish.COMPANY) end
    self:Arm() -- (a wish made before a /reload)
    -- Adopted or let go: today's wish is another pet's, or none (and what it watched goes).
    ns.Bus:On("MY_RECORD", function() Wish:Arm() end)
    -- A login's guild comes late (GetGuildInfo is nil for its first moments; a /reload knows it at once): no adopted
    -- pet yet at the Arm above, so nothing watched all session (2026-11-29, the user: a copper vein hovered for a mining
    -- wish, after logging in from another character). Again once the roster is read, the guild known.
    ns.Bus:On("ROSTER", function() Wish:Arm() end)
end

------------------------------------------------------------------------------
-- On the card: a line under the chips, for your own pet.
------------------------------------------------------------------------------
function Wish:Build(card, c)
    local f = CreateFrame("Frame", nil, c)
    f:SetSize(260, 18)
    f:SetFrameLevel(c:GetFrameLevel() + 5)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(16, 16)
    f.icon:SetPoint("LEFT")
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.text:SetPoint("LEFT", f.icon, "RIGHT", 4, 0)
    f:EnableMouse(true)
    ns.SetTip(f, "ANCHOR_BOTTOM", function() return Wish.Lines() end)
    f:Hide()
    card.wish = f
end

function Wish:Update(card, key)
    local f = card.wish
    if not f then return end
    local w = key and self:Today()
    if not w or w.pet ~= key then f:Hide(); return end
    self:Auto(w)
    f.icon:SetTexture(ns.Stats.Icon(Wish.ICON[w.id] or w.id) or ns.Icon("heart")) -- (the first that exists)
    if w.done then
        local run = self:Streak()
        f.text:SetText(run >= 2 and ns.T("wish.done.streak", { n = run }) or ns.L["wish.done"])
        f.text:SetTextColor(0.4, 1, 0.4)
        f.icon:SetDesaturated(false)
    else
        f.text:SetText(Wish.Line(w))
        f.text:SetTextColor(1, 0.82, 0)
    end
    f:SetWidth(20 + f.text:GetStringWidth())
    f:ClearAllPoints()
    local stats = card.stats
    if stats and stats:IsShown() then
        f:SetPoint("TOP", stats, "BOTTOM", 0, -4)
    elseif card.decor and card.decor.ribbon:IsShown() then
        f:SetPoint("TOP", card.decor.ribbon, "BOTTOM", 0, -2)
    else
        f:SetPoint("TOP", card.panel:GetParent(), "TOP", 0, -14)
    end
    f:Show()
end

ns.Card.Register{ id = "wish", still = true, -- (a line of text)
    build = function(card, c) Wish:Build(card, c) end,
    update = function(card, key) Wish:Update(card, key) end,
}

ns.Start("login", function() Wish:Init() end)
