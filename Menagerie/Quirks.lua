---@class Dyreparken
local ns = select(2, ...)

-- Quirks (2026-11-09): flavor with no effect on anything. The more little
-- surprises, the better, but quietly: at most one quirk line every 45 minutes
-- (char.quirkAt), and most only by chance.
--
-- Dislikes (Personality:Dislikes): something your pet doesn't like happened
-- with it out (a cat and the water). A line, by chance; the first one tells
-- you, and from then on the card shows it (char.dislikes). Until then it's
-- a secret.
--
-- Easter eggs (Quirks.EGGS): rare lines at certain moments: holidays, an
-- anniversary of the adoption, meeting its own kind, midnight. Each at most
-- once a day; they're counted (char.eggs) for an achievement some day.
--
-- Three tiers (2026-11-12, the user, from the log: 79% of what could speak was held back, and the
-- midnight egg's ten minutes lost to a campfire line):
--   rare       never held back by the 45 minutes, nor spending them (2026-11-15): `always` eggs (holidays, milestones, a roll, a duel,
--              a new flight path) and the clock's (midnight, 13:37, the early morning, Friday taco,
--              Saturday sweets, Monday): once a day each, and their window is the rarity, or their chance where
--              the window comes every day (midnight: on 15% of days; 2026-11-19, it had come on 9 of 9).
--   discovery  a dislike's first time (DISLIKE_CHANCE): finding it is a goal with an achievement.
--   common     the 45 minutes: a known dislike again (DISLIKE_AGAIN, once a day at most), a hundred jumps, the campfire (its stages are one
--              fire, so one line; the countdown less likely, so the warmth after it gets its turn), the
--              boss trophy (more likely for a boss new to the pet), wings, the cat and the fish, the chatter.
-- A chance is rolled once a day (Moments.Rolled), at the first moment it could speak: a share of days.
-- Lines: Locale/nb.lua, dislike.<activity>.N and egg.<id>.N (one is picked).
-- The activities they need are watched like the bond's (Activity:Want).
---@class Dyreparken.Quirks
---@field bigFallAt number? (ns.Now() at the last big fall: FALL_QUIET)
local Quirks = {}
ns.Quirks = Quirks

-- (The 45 minutes between quirk lines, the waits and the one line on its way: Moments.lua, shared with the
-- class reactions since 2026-11-14.)
Quirks.DISLIKE_CHANCE = 0.35 -- a dislike not yet found: per time it happens (the cooldown doesn't hold it back)
-- One already found: once a day at most, on this share of days (rolled once a day, Moments.Rolled, with the 45
-- minutes free; 15% per time with no day's limit until 2026-11-19: an everyday dislike, every 45 minutes)
Quirks.DISLIKE_AGAIN = 0.25
-- A minor dislike (Personality: unlocked by your bond at level 6), a third as often (the user, 2026-11-12).
Quirks.MINOR_CHANCE, Quirks.MINOR_AGAIN = 0.15, 0.1
-- Getting used to it (2026-11-22, the content review §3.2: a pet that dislikes boss kills, out with a raider,
-- complained every raid night): once a dislike has been said USED_AFTER times, at most once every USED_EVERY
-- days, and the time it gets there it says so (dislike.used). Counted in char.dislikeSaid.
Quirks.USED_AFTER, Quirks.USED_EVERY = 10, 7
-- How long a line waits: Moments.DELAY (the same table). An egg names its own (delay = ...), day eggs
-- are "day"; Quirks.DISLIKE_DELAY per activity.
Quirks.DELAY = ns.Moments.DELAY
Quirks.DISLIKE_DELAY = { taxi = "slow" }
-- Talking a lot (2026-11-11, the user): this many of your guild chat lines within CHAT_SPAN seconds.
Quirks.CHAT_BURST, Quirks.CHAT_SPAN = 5, 120

local T = ns.T

local Pick = ns.PickLine

-- The eggs decided and not yet said, by the day they're for (an egg isn't decided twice meanwhile).
local pending = { eggs = {} }

-- egg: an egg's wait, which "Mye" doesn't shorten (Moments:Every); a dislike's does.
function Quirks:Ready(egg) return ns.Moments:Ready("quirk", egg) end

-- Decided now, said after the delay (Moments:Say); a quirk line spends the 45 minutes as it's said, except
-- a rare egg's (2026-11-15, the user: as a rare reaction, it no longer holds back the day's common eggs).
-- said(): saves what it used up, and what follows the line. On the pet frame a dislike its own way, an egg
-- a plain remark.
function Quirks:Say(text, why, kind, said, delay, key, bubble, rare, ambient)
    ns.Moments:Say({ text = text, key = key, why = why, delay = delay or kind, budget = not rare and "quirk" or nil,
        said = said, bubble = bubble or (kind == "dislike" and "dislike" or "say"), ambient = ambient })
end

------------------------------------------------------------------------------
-- Dislikes
------------------------------------------------------------------------------

-- A dislike's lines by nature (2026-12-15, the user: dislike.<id>.<trait|family>.N, Moments.ByNature): a row per
-- activity, from what gives the dislike: the traits whose `dislike` it is, the families that list it.
local dislikeRows = {}
function Quirks.DislikeRow(id)
    local row = dislikeRows[id]
    if row then return row end
    row = { id = id, traits = {}, families = {} }
    for _, tr in ipairs(ns.Personality.TRAITS) do
        if tr.dislike == id then row.traits[#row.traits + 1] = tr.id end
    end
    for f, list in pairs(ns.Personality.DISLIKE_BY_FAMILY) do
        for _, act in ipairs(list) do if act == id then row.families[#row.families + 1] = f end end
    end
    table.sort(row.families) -- (pairs: a pet of two such families speaks the same way every time)
    dislikeRows[id] = row
    return row
end

function Quirks:Dislike(key, id, minor)
    local seen = ns.DB.char.dislikes
    local first = not (seen[key] and seen[key][id])
    -- (found: common, the 45 minutes; not yet: a discovery, only another line on its way holds it)
    -- (only another line on its way in the way: its turn comes after it, Moments:Later)
    local M = ns.Moments
    if M:Pending() and (first or M:Left("quirk") == 0) then
        return M:Later(("dislike %s %s"):format(key, id), function() Quirks:Dislike(key, id, minor) end)
    end
    if not first and not self:Ready() then return end
    local count = ns.DB.char.dislikeSaid[key] and ns.DB.char.dislikeSaid[key][id]
    if count and count.n >= self.USED_AFTER and ns.Now() - (count.at or 0) < self.USED_EVERY * 86400 then return end
    local chance = minor and (first and self.MINOR_CHANCE or self.MINOR_AGAIN)
        or (first and self.DISLIKE_CHANCE or self.DISLIKE_AGAIN)
    -- (a discovery counts toward an achievement, as an egg; a known one again is only a line, the day's roll)
    chance = ns.Settings:Chance(chance, first and "egg" or "flavor")
    local day = ("dislike:%s:%s"):format(key, id)
    if first then
        if ns.random() >= chance then return end
    elseif not ns.Moments.Rolled(day, chance) then
        return
    end
    local name = ns.Registry:NameOf(key)
    local text = Pick(ns.Moments.ByNature("dislike", Quirks.DislikeRow(id), key)._key or ("dislike." .. id), { pet = name })
    if not text then return end
    self:Say(text, ("dislike %s %s"):format(key, id), "dislike", function()
        seen[key] = seen[key] or {}
        seen[key][id] = true
        ns.Moments.Spend(day) -- (once a day)
        ns.Moves:Owe(key, "sulk") -- (its back turned on the card, once)
        local all = ns.DB.char.dislikeSaid
        all[key] = all[key] or {}
        local c = all[key][id] or { n = 0 }
        c.n, c.at = c.n + 1, ns.Now()
        all[key][id] = c
        if c.n == self.USED_AFTER then
            ns.PetSays(Pick("dislike.used", { pet = name, what = ns.Personality.NOUN[id] }) or "")
        end
        if not first then return end
        ns.Bus:Fire("DISLIKE_FOUND", key, id)
        ns.PetSays(T("dislike.found", { pet = name, what = ns.Personality.NOUN[id] }))
        if ns.JournalUI then ns.JournalUI:Refresh() end
    end, self.DISLIKE_DELAY[id], key)
end

------------------------------------------------------------------------------
-- Easter eggs: { id, on = activity (or "seen": a companion under the mouse),
-- chance (default 1: a number is the share of days, rolled once a day; a function this moment's chance),
-- test = fn(ctx) -> vars or nil }. ctx: key, name (the
-- pet's), id, extra, t, family (set), today (the activity's count today), egg.
-- `always`: not held back by the quirks' 45 minutes, nor spending them (rare by nature, and a day late is lost).
-- `fight`: about the fight just over: unsaid if it ended with your death.
-- `traits`, `families`: an egg that speaks by the pet's nature (Quirks.ByNature),
-- in this order, first match wins, mixed with the general lines (Moments.NATURE_SHARE); `apart`: natures whose
-- lines say the opposite of the general ones, and always replace them. `watch = false`: its activity isn't watched for it
-- (the rest are: Quirks.WATCH is built from the eggs). `on` must be an activity in
-- Activity.KINDS, a moment (MOMENTS) or "*": checked at load.
-- Egg ids are permanent: char.eggs, a pet's story and the eggs:N achievements count them.
------------------------------------------------------------------------------
local function On(md) return function(ctx) return date("%m%d", ctx.t) == md and {} end end
local function Game(word) return function(ctx) return ns.Holidays:Has(ctx.t, word) and {} end end

local MILESTONES = { [200] = true, [500] = true, [1000] = true }

local function HasTrait(key, id) return ns.Personality:Has(key, id) end
-- Cozy or adventurous (for the campfire eggs; Personality.TRAITS' `is`), or nil: cozy wins if it's both.
local function Kind(key)
    if ns.Personality:Tagged(key, "cozy") then return "cozy" end
    if ns.Personality:Tagged(key, "adventurous") then return "adventurous" end
end
local function Weekday(t) return tonumber(date("%w", t)) end -- 0 = Sunday
local function Hour(t) return tonumber(date("%H", t)) end

-- Places a family feels at home in (2026-11-10): the zone's name as the
-- client says it (enUS; GetZoneText, as "explore" carries it). Hand-made, to
-- check in game: a name that never comes up only means no line.
Quirks.HOME_ZONES = ns.Zones.Homes() -- (family -> zones: Data/Zones.lua's `home`)
local homeOf = {} -- zone -> { families }
for family, zones in pairs(Quirks.HOME_ZONES) do
    for _, z in ipairs(zones) do homeOf[z] = homeOf[z] or {}; table.insert(homeOf[z], family) end
end

-- Who hunts whom (Hakkebakkeloven, 2026-11-13, the user's: "Alle dyrene i skogen skal være venner"):
-- a family -> the families it would chase in the wild, for the playdate egg "hakkebakke". Only the
-- obvious ones; the murlocs are the bear's fish, the farm's sheep the dragon's.
Quirks.PREY = {
    cat = { "rodent", "bird", "rabbit", "frog" },
    wolf = { "rabbit", "farm", "rodent" },
    snake = { "rodent", "frog", "bird" },
    owl = { "rodent", "rabbit", "frog" },
    reptile = { "bird", "farm", "frog" },
    bear = { "murloc" },
    dragon = { "farm" },
}
-- "hunter" (a family of mine chases one of theirs), "prey" (the other way round), or nil. Hunter
-- first: two that could chase each other's kin (a cat and an owl don't: neither is in the other's list).
function Quirks.Hunt(mine, theirs)
    local function Chases(a, b)
        for _, f in ipairs(a) do
            for _, p in ipairs(Quirks.PREY[f] or {}) do
                for _, g in ipairs(b) do if g == p then return true end end
            end
        end
    end
    if Chases(mine, theirs) then return "hunter" end
    if Chases(theirs, mine) then return "prey" end
end

-- Politimester Bastian's evening round (the egg "bastian"): 22:00-22:14 on the player's clock.
function Quirks.Bastian(t) return Hour(t) == 22 and tonumber(date("%M", t)) < 15 end

-- Easter Sunday of a year (the anonymous Gregorian algorithm): "MMDD".
function Quirks.Easter(y)
    local a, b, c = y % 19, math.floor(y / 100), y % 100
    local d, e = math.floor(b / 4), b % 4
    local f = math.floor((b + 8) / 25)
    local g = math.floor((b - f + 1) / 3)
    local h = (19 * a + b - d - g + 15) % 30
    local i, k = math.floor(c / 4), c % 4
    local l = (32 + 2 * e + 2 * i - h - k) % 7
    local m = math.floor((a + 11 * h + 22 * l) / 451)
    local n = h + l - 7 * m + 114
    return ("%02d%02d"):format(math.floor(n / 31), n % 31 + 1)
end

local WEATHER_CHANCE = 0.6 -- (the weather eggs: the share of days; a rainy zone is rainy often)
-- A pet that likes or dislikes this weather (Personality.WEATHER) says its like's or dislike's line instead.
local function WeatherEgg(kind)
    return function(ctx)
        if ctx.extra ~= kind then return nil end
        local P = ns.Personality
        if P:Of(ctx.key)[kind] or P:Dislikes(ctx.key)[kind] then return nil end
        return Quirks.ByNature(ctx)
    end
end
Quirks.EGGS = {
    { id = "mai17", on = "day", always = true, test = On("0517") },
    { id = "jul", on = "day", always = true, test = On("1224") },
    { id = "nyttar", on = "day", always = true, test = On("1231") },
    { id = "april", on = "day", always = true, test = On("0401") },
    { id = "halloween", on = "day", always = true, test = On("1031") },
    -- The game's holidays (Holidays.lua, 2026-11-11), while they last.
    { id = "lunar", on = "day", always = true, test = Game("lunar") },
    { id = "love", on = "day", always = true, test = Game("love") },
    { id = "noblegarden", on = "day", always = true, test = Game("noblegarden") },
    { id = "midsummer", on = "day", always = true, test = Game("midsummer") },
    { id = "harvest", on = "day", always = true, test = Game("harvest") },
    { id = "hallowsend", on = "day", always = true, test = Game("hallowsend") },
    -- (by nature too, the review of 2026-11-28 C6: it lasts 19 days, from 15 December)
    { id = "winterveil", on = "day", always = true, traits = { "vinterpels", "solelsker", "kosete", "festglad" },
        test = function(ctx)
            if not ns.Holidays:Has(ctx.t, "winterveil") then return nil end
            return ctx.egg and Quirks.ByNature(ctx) or {}
        end },
    { id = "fredag13", on = "day", always = true,
        test = function(ctx) return date("%d%w", ctx.t) == "135" and {} end },
    -- Round days since you adopted it, on the day (calendar days, as the
    -- milestone lines count them; those have 30, 100 and the years).
    { id = "dager", on = "day", always = true, test = function(ctx)
        if ns.Registry:MyPet() ~= ctx.key then return end
        local _, _, r = ns.Registry:Status(ctx.key)
        if not (r and r.at) then return end
        local days = ns.Bonds.DayNumber(ctx.t) - ns.Bonds.DayNumber(r.at)
        return MILESTONES[days] and { n = days }
    end },
    -- (2026-11-10) Little ones. A test may name its own line (_key): a trait's variant.
    { id = "paske", on = "day", always = true,
        test = function(ctx) return date("%m%d", ctx.t) == Quirks.Easter(tonumber(date("%Y", ctx.t))) and {} end },
    { id = "klokka", on = "day", always = true, test = function(ctx) -- the clocks changed last night
        -- (noon today against noon yesterday: the change is at night, whenever the day's visit comes)
        local d = date("*t", ctx.t)
        local noon = time({ year = d.year, month = d.month, day = d.day, hour = 12 })
        local yesterday = time({ year = d.year, month = d.month, day = d.day - 1, hour = 12 })
        return date("*t", noon).isdst ~= date("*t", yesterday).isdst and {}
    end },
    -- (2026-11-19, the user: rare lines uncapped, their chances revisited: the ones that could come every week or
    -- every day are a share of days now: mandag, morgen, hjemme, fiskedag, bom)
    { id = "mandag", on = "day", always = true, chance = 0.5, test = function(ctx) return Weekday(ctx.t) == 1 and HasTrait(ctx.key, "helgedyr") and {} end },
    { id = "morgen", on = "day", always = true, chance = 0.35, test = function(ctx)
        local h = Hour(ctx.t)
        if h < 5 or h >= 7 then return nil end -- (before five it's still night: midnight's own)
        return HasTrait(ctx.key, "nattugle") and { _key = "egg.morgen.nattugle" } or {}
    end },
    -- Jumps (2026-11-19, the user: a hundred "very likely to happen every day for all players ... 1000 jumps is
    -- more notable, 100 jumps can be a (very) rare reaction where they don't mention a number"): a hundred in a
    -- day now and then, a common egg with no number; a thousand in a day always; ten thousand with your adopted
    -- pet once, with the hidden achievement jump:10000 (one "jump" is ten).
    -- (At least, not exactly: a count passed with no pet out, or while the 45 minutes ran, lost the day's egg for
    -- good, review 2026-11-19. Once a day each, as every egg.)
    { id = "hopp", on = "jump", chance = 0.08, test = function(ctx)
        if (ctx.today or 0) < 10 then return nil end
        return HasTrait(ctx.key, "hoppetass") and { _key = "egg.hopp.hoppetass" } or {}
    end },
    { id = "tusenhopp", on = "jump", always = true, test = function(ctx)
        if (ctx.today or 0) < 100 then return nil end
        return HasTrait(ctx.key, "hoppetass") and { _key = "egg.tusenhopp.hoppetass" } or {}
    end },
    { id = "titusenhopp", on = "jump", always = true, test = function(ctx)
        local _, mine = ns.Activity:Count("jump")
        -- (once ever, at the ten thousandth or the first jump after it)
        return ns.Registry:MyPet() == ctx.key and mine >= 1000 and not ns.DB.char.eggs.titusenhopp and {} or nil
    end },
    { id = "lur", on = "nap", test = function(ctx) return (ctx.today or 0) >= 5 and {} end },
    { id = "midnattsdans", on = "dance", always = true, watch = false, test = function(ctx) return Hour(ctx.t) == 0 and tonumber(date("%M", ctx.t)) < 30 and {} end },
    { id = "fredagstaco", on = "*", always = true, chance = 0.5, families = { "cat" },
        test = function(ctx)
            return Weekday(ctx.t) == 5 and Hour(ctx.t) >= 17 and (HasTrait(ctx.key, "glupsk") or ctx.family.cat)
                and Quirks.ByNature(ctx) or nil
        end },
    { id = "lordagsgodt", on = "*", always = true, chance = 0.5,
        test = function(ctx) return Weekday(ctx.t) == 6 and HasTrait(ctx.key, "helgedyr") and {} end },
    { id = "leet", on = "*", always = true, test = function(ctx) return date("%H%M", ctx.t) == "1337" and {} end },
    -- Hidden (2026-12-06, the content pass §5): 42 jumps in a row; midnight in Deadwind Pass (once ever); a dance on a
    -- zeppelin still in the air (the loading screen comes halfway: Voyage.ZEPPELIN_ABOARD s after it); 14 March at
    -- 03:14 or 15:14.
    { id = "svaret", delay = "now", on = "jumprow", always = true, watch = false,
        test = function(ctx) return ctx.extra == 42 and {} or nil end },
    { id = "pianoet", on = "*", always = true, test = function(ctx)
        return Hour(ctx.t) == 0 and tonumber(date("%M", ctx.t)) < 30 and not ns.DB.char.eggs.pianoet
            and ns.Plain(GetZoneText()) == "Deadwind Pass" and {} or nil
    end },
    { id = "skydans", delay = "now", on = "dance", always = true, watch = false, test = function()
        local at = ns.Voyage and ns.Voyage.zeppelinAt
        return at and GetTime() - at < Quirks.ZEPPELIN_ABOARD and {} or nil
    end },
    { id = "pai", on = "*", always = true, test = function(ctx)
        local hm = date("%m%d%H%M", ctx.t)
        return (hm == "03140314" or hm == "03141514") and {} or nil
    end },
    -- Named: your own first name, or a name another pet in the park has.
    { id = "navnebror", on = "name", always = true, test = function(ctx)
        return ns.Lower(ctx.extra) == ns.Lower(ns.PlayerKey():match("^(%S+)")) and {}
    end },
    { id = "tvilling", on = "name", always = true, test = function(ctx)
        for key in pairs(ns.Registry:Holders()) do
            local other = key ~= ctx.key and ns.Registry:Nickname(key)
            if other and ns.Lower(other) == ns.Lower(ctx.extra) then return { nick = ctx.extra } end
        end
    end },
    -- The first time here with this pet, and it's a place its family feels at home in.
    { id = "hjemme", on = "explore", always = true, chance = 0.5, test = function(ctx)
        for _, family in ipairs(type(ctx.extra) == "string" and homeOf[ctx.extra] or {}) do
            if ctx.family[family] then
                local own = "egg.hjemme." .. family
                return { zone = ctx.extra, _key = ns.Strings[own .. ".1"] and own or nil }
            end
        end
    end },
    -- Three or more guildmates' pets out with yours (Playdate).
    { id = "fullfest", on = "party", always = true, test = function(ctx)
        return { n = ctx.extra, _key = HasTrait(ctx.key, "flokkdyr") and "egg.fullfest.flokkdyr" or nil }
    end },
    -- A playdate (Playdate:Heard: a guildmate's pet near yours) between a hunter and its prey: the forest's
    -- law. `always` with a chance: a playdate is rare (a group, a guildmate near, both pets out), a pair like
    -- this rarer, and every PLAY heard that day rolls again. A Venneflokk beams, a Røverdyr hunter licks its
    -- lips; else by the side yours is on.
    { id = "hakkebakke", on = "playdate", always = true, chance = 0.5, traits = { "venneflokk", "roverdyr" },
        test = function(ctx)
            ---@type { key: string, owner: string }|false
            local other = type(ctx.extra) == "table" and ctx.extra
            local side = other and Quirks.Hunt(ns.Scenes:Families(ctx.key), ns.Scenes:Families(other.key))
            if not side then return nil end
            local vars = { friend = ns.Registry:NameFor(other.key, other.owner) }
            if HasTrait(ctx.key, "venneflokk") then vars._key = "egg.hakkebakke.venneflokk"
            elseif side == "hunter" and HasTrait(ctx.key, "roverdyr") then vars._key = "egg.hakkebakke.roverdyr"
            elseif side == "prey" then vars._key = "egg.hakkebakke.bytte" end
            return vars
        end },
    -- Bastians runde (Kardemomme by, 2026-11-13, the user's): "Klokken er ti, og alt er vel" in the evening's
    -- first quarter hour, like midnight's: an Ordensdyr says it, a Røverdyr knows the robbers are out now;
    -- the rest say nothing. (No dice outside it: a "*" egg is asked on every activity, and a roll there
    -- would shift every other chance after it.)
    -- (a share of days, review 2026-11-19: a function's chance was rolled at every activity in the window, so an
    -- active pet nearly always had it; the test keeps the dice to the window, as a number's roll comes after it)
    { id = "bastian", on = "*", always = true, chance = 0.5,
        test = function(ctx)
            if not Quirks.Bastian(ctx.t) then return nil end
            if HasTrait(ctx.key, "ordensdyr") then return {} end
            return HasTrait(ctx.key, "roverdyr") and { _key = "egg.bastian.roverdyr" } or nil
        end },
    -- (2026-11-19: at 50% for every activity in those ten minutes it came on 9 of 9 days; a share of days now)
    { id = "midnatt", on = "*", always = true, chance = 0.15,
        test = function(ctx) return date("%H", ctx.t) == "00" and tonumber(date("%M", ctx.t)) < 10 and {} end },
    { id = "speil", delay = "now", on = "seen", test = function(ctx)
        return ns.Pets:SpeciesOfKey(ctx.key) == ctx.seen and { owner = ctx.extra }
    end },
    -- (2026-11-10) Your adopted pet meets someone with a bond with its kind (a carer
    -- before you, or their own copy: bonds don't tell which).
    { id = "kjenner", delay = "now", on = "seen", test = function(ctx)
        if ns.Registry:MyPet() ~= ctx.key then return nil end
        local e = ns.Registry:Life(ctx.key, ctx.extra)
        return e and e.p > 0 and { owner = ctx.extra }
    end },
    -- Another species of the same family: cousins.
    { id = "fetter", delay = "now", on = "seen", chance = 0.25, test = function(ctx)
        if ns.Pets:SpeciesOfKey(ctx.key) == ctx.seen then return nil end
        local theirs = ns.Scenes:Families(ns.Pets:KeyOfSpecies(ctx.seen))[1]
        return theirs and ctx.family[theirs] and { owner = ctx.extra }
    end },
    -- The pet makes fun of you (2026-11-10, the user's): a 1 of 100, two fish lost in a row.
    -- A need roll on loot has lines of its own too (the item lost or won), mixed in like a nature's (2026-12-15).
    -- (a Skøyer's own lines since 2026-12-20, by nature, when the loot's aren't picked)
    { id = "ener", delay = "now", on = "roll", always = true, chance = 0.5, traits = { "skoyer" }, test = function(ctx)
        local loot = Quirks.Loot(ctx)
        if loot._key then return loot end
        return Quirks.ByNature(ctx)
    end },
    { id = "fiskeflaks", delay = "now", on = "fishfail", chance = 0.5, test = function() return {} end },
    -- ... and is amazed (2026-11-11, the user's): a 100 of 100, an epic looted. Rare enough to come every time.
    { id = "hundre", delay = "now", on = "hundred", always = true, test = function(ctx) return Quirks.Loot(ctx) end },
    { id = "lilla", delay = "now", on = "epic", always = true, test = function() return {} end },
    -- A duel won or lost, a new flight path, fishing in the Sunday contest (2026-11-11, from
    -- what /dp probe api found in the client).
    { id = "duellvinner", delay = "now", on = "duelwon", always = true, test = function(ctx)
        return type(ctx.extra) == "string" and { who = ctx.extra } end },
    { id = "duelltaper", delay = "now", on = "duellost", always = true, test = function(ctx)
        return type(ctx.extra) == "string" and { who = ctx.extra } end },
    -- A new flight path matters only to a pet that likes flying (it's thrilled) or dislikes it (it
    -- shivers at the thought); the others don't care (the user, 2026-11-11).
    { id = "nyrute", delay = "now", on = "newpath", always = true, test = function(ctx)
        if not ns.Personality:Known(ctx.key) then return nil end
        if ns.Personality:Of(ctx.key).taxi then return {} end
        if ns.Personality:Dislikes(ctx.key).taxi then return { _key = "egg.nyrute.redd" } end
    end },
    -- Campfires and sleeping bags (2026-11-11, the user): cozy pets love them, adventurous ones get
    -- restless; a fire passed by only now and then catches a cozy pet's eye.
    { id = "baalnaer", on = "campnear", chance = 0.1, test = function(ctx)
        return Kind(ctx.key) == "cozy" and {} end },
    -- (the countdown less likely, 2026-11-12: at 50% it came first and won, and the warmth never spoke)
    { id = "baalvarm", on = "campwarm", chance = 0.2, test = function(ctx)
        local kind = Kind(ctx.key)
        return kind and (kind == "cozy" and {} or { _key = "egg.baalvarm.eventyr" }) end },
    -- (fire and bag lower, 2026-11-15: a shaman's saves had all four camp eggs said on most days, a third of them;
    -- shares of days since 2026-11-19, when the fire still spoke on 7 of 9)
    { id = "baal", on = "camp", chance = 0.25, test = function(ctx)
        local kind = Kind(ctx.key)
        return kind and (kind == "cozy" and {} or { _key = "egg.baal.eventyr" }) end },
    -- The fire powdered violet (2026-11-21, the user: "flavor for the purple fires"): rare enough to be always
    -- said when the day's roll wins; by nature, else a plain line.
    { id = "fiolett", on = "campviolet", always = true, chance = 0.5,
        traits = { "balkos", "tivolidyr", "nattugle", "skoyer", "glupsk", "latsabb" },
        families = { "dragon", "demon", "ooze", "cat", "mechanical" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    { id = "sovepose", on = "rested", chance = 0.3, test = function(ctx)
        local kind = Kind(ctx.key)
        return kind and (kind == "cozy" and {} or { _key = "egg.sovepose.eventyr" }) end },
    -- A lot of guild chat at once, for a pet that isn't a Pratsom (it would join in) (the user, 2026-11-11).
    { id = "skravle", delay = "now", on = "chat", chance = 0.4, test = function(ctx)
        return not HasTrait(ctx.key, "pratsom") and Quirks:Chatty() and {} end },
    -- Gjensynsglede (2026-11-13, the user's: "again only a chance for it to happen"): the day's visit after
    -- REUNION_DAYS calendar days or more apart (Activity:Apart), by a chance, the pet greets you by its
    -- nature, with a cheer on its card and the pet frame; a Latsabb barely looks up, so no cheer there.
    -- `always`: a few days apart is rare by nature, and the visit comes once a day.
    { id = "gjensyn", on = "day", always = true, traits = { "hjemlengsel", "trofast", "kjaelen", "latsabb" }, apart = { "latsabb" },
        cheer = function(vars) return vars._key ~= "egg.gjensyn.latsabb" end,
        -- A long time apart (2026-11-22, 0.10.0, the content review §4.2): a pet of yours at level REUNION_LEVEL or
        -- more, back after REUNION_LONG days, always greets you, with lines of their own (a Latsabb still barely looks up).
        test = function(ctx)
            local days = ns.Activity:Apart(ctx.key)
            if not (days and days >= Quirks.REUNION_DAYS) then return nil end
            local long = days >= Quirks.REUNION_LONG and (select(2, ns.Bond:Own(ctx.key)) or 0) >= Quirks.REUNION_LEVEL
            if not long and ns.random() >= Quirks.REUNION_CHANCE then return nil end
            local vars = Quirks.ByNature(ctx)
            if long and vars._key ~= "egg.gjensyn.latsabb" then vars._key = "egg.gjensyn.lenge" end
            vars.n = days
            return vars
        end },
    -- The weather turning (2026-11-22, 0.10.0, Weather.lua: rain, snow or a sandstorm starting, not under a roof): by
    -- its nature, on WEATHER_CHANCE of days each. Those that mind it (a cat in the rain, a Solelsker in snow) say
    -- only their own lines (apart).
    { id = "regn", on = "weather", chance = WEATHER_CHANCE,
        traits = { "solelsker", "vannhund", "friluftsdyr", "latsabb" }, families = { "cat", "frog", "plant", "murloc", "ooze", "bird" },
        apart = { "cat", "solelsker" }, test = WeatherEgg("rain") },
    { id = "snofall", on = "weather", chance = WEATHER_CHANCE,
        traits = { "vinterpels", "solelsker", "hoppetass", "kosete" }, families = { "reptile", "wolf", "bird", "cat" },
        apart = { "solelsker", "reptile" }, test = WeatherEgg("snow") },
    { id = "sandstorm", on = "weather", chance = WEATHER_CHANCE,
        traits = { "vinterpels", "steinhard", "huleboer" }, families = { "reptile", "snake", "cat", "bird" },
        apart = { "vinterpels" }, test = WeatherEgg("sand") },
    -- Two pets of yours that know each other (2026-11-22, 0.10.0, the content review §2.4): you swap one for the
    -- other in a session (Activity's PET_SWAP), both at bond level SWAP_LEVEL or more with you; the new one greets
    -- the old. Half the days, once a day.
    { id = "bytte", on = "swap", chance = 0.5, test = function(ctx)
        local old = ctx.extra
        if not (old and ns.Pets:IsOwned(old)) then return nil end
        if (select(2, ns.Bond:Own(ctx.key)) or 0) < Quirks.SWAP_LEVEL or (select(2, ns.Bond:Own(old)) or 0) < Quirks.SWAP_LEVEL then
            return nil
        end
        return { old = ns.Registry:NameOf(old) }
    end },
    -- The Sunday fishing contest, for a pet that likes fishing: excited about the day (the bonus for
    -- fishing there is Bond's, Bond:Contest).
    { id = "fiskedag", on = "day", always = true, chance = 0.5, test = function(ctx)
        return ns.Personality:Known(ctx.key) and ns.Personality:Of(ctx.key).fish
            and ns.Holidays:Running("stvfishing") and {} end }, -- (not after it ends: 16:00 by the calendar)
    { id = "kattefisk", delay = "now", on = "fish", chance = 0.3, test = function(ctx) return ctx.family.cat and {} end },
    { id = "vinger", on = "taxi", chance = 0.25,
        test = function(ctx) return (ctx.family.bird or ctx.family.owl or ctx.family.dragon) and {} end },
    -- More likely for a boss this pet hasn't seen fall (Bond:First notes those; either may hear it first).
    { id = "trofe", on = "boss", fight = true, chance = function(ctx)
        local seen = ns.DB.char.firsts[ctx.key]
        local new = not (seen and seen[ctx.extra]) or (ns.Bond.justFirst == ctx.key .. "\31" .. tostring(ctx.extra)
            and ns.Now() - (ns.Bond.justFirstAt or 0) <= 1) -- (this very kill)
        return new and Quirks.TROPHY_NEW or Quirks.TROPHY
    end, test = function(ctx)
        return type(ctx.extra) == "string" and ctx.extra ~= "" and ctx.extra ~= "?" and { boss = ctx.extra }
    end },
    { id = "dodsfall", on = "revive", move = "dead", test = function(ctx) return ctx.today >= 3 and {} end },
    -- Every tenth level, likelier the higher it is (the user, 2026-11-12); 60 is a feat (Feats.lua), with its own.
    { id = "kake", on = "level", always = true, chance = function(ctx)
        return Quirks.CAKE_CHANCE[tonumber(ctx.extra) or 0] or 0
    end, test = function(ctx)
        local level = tonumber(ctx.extra)
        return Quirks.CAKE_CHANCE[level or 0] and { level = level }
    end },
    -- Feats (Feats.lua: the points and their line are Bond's): riding by a good chance, level 60 always.
    { id = "ridning", on = "feat", always = true, chance = 0.6, test = function(ctx) return ctx.extra == "riding" and {} end },
    { id = "maks", on = "feat", always = true, test = function(ctx) return ctx.extra == "level60" and {} end },
    -- Flavor only (the user, 2026-11-12): a trainer visit, a dual-spec switch, a talent reset.
    { id = "trener", on = "train", chance = 0.35, test = function() return {} end },
    { id = "talentbytte", delay = "now", on = "specswap", always = true, chance = 0.5, test = function() return {} end },
    { id = "glemsel", on = "respec", always = true, chance = 0.8, test = function() return {} end },
    -- The damage meter after a boss kill in a group (Meter.lua, 2026-11-12, the user): first in damage, or in
    -- healing in a raid; likelier in a raid and well ahead of the next. A gold bubble and a cheer: a big one.
    { id = "toppen", delay = "now", on = "dmgtop", always = true, bubble = "major", cheer = true,
        chance = function() return Quirks.MeterChance() end, test = function() return {} end },
    { id = "helter", delay = "now", on = "healtop", always = true, bubble = "major", cheer = true,
        chance = function() return Quirks.MeterChance() end, test = function() return {} end },
    { id = "sparket", delay = "now", on = "kicktop", chance = 0.3, test = function() return {} end },
    -- A big fall (2026-11-12, the user: pets react "according to traits"): the first of its traits with a line
    -- of its own (Quirks.FALL_TRAITS), else a worried one; the end of you, its own.
    -- Big: a long time in the air since a jump (Activity.FALL_HIGH). Any other fall that hurt gets a mild line now
    -- and then, an egg of its own, common (Quirks.FALL_SMALL; 2026-11-23, the user: "such a height" after 5% of
    -- health): one egg for both, a walk-off's line used up the day, and a real fall later said nothing.
    -- Each a share of days (2026-12-01, the user: "we take a little bit of fall damage all the time and it seems to
    -- mention it constantly"; the shaman's saved counts: the small one on every day since it came, rolled anew at
    -- each fall that hurt): Quirks.FALL_BIG, Quirks.FALL_SMALL, rolled at the day's first fall of the kind.
    -- (2026-12-06, the content pass §3) Someone's emote at you: by nature (a Kjælen pet wants some too, a Venneflokk
    -- one greets them back, an Einstøing hides), else the emote's own line, naming them. A big repair bill, by nature
    -- (a Sjørøver counts the coins, an Ordensdyr tuts). An auction sold (a Sjørøver haggled, a Håndverker hopes you
    -- made it). Rare by nature: each the day's first time, half the days.
    { id = "hilsen", delay = "now", on = "emoted", always = true, chance = 0.5,
        traits = { "kjaelen", "venneflokk", "einstoing" },
        test = function(ctx)
            local kind, who = tostring(ctx.extra):match("^(%a+)\31(.+)$")
            if not kind then return nil end
            local v = Quirks.ByNature(ctx)
            if v and v._key then return v end
            return { _key = ns.Strings["egg.hilsen." .. kind .. ".1"] and "egg.hilsen." .. kind or nil, who = who }
        end },
    { id = "reparasjon", delay = "now", on = "repair", always = true, traits = { "sjorover", "ordensdyr" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    { id = "auksjon", delay = "now", on = "auction", always = true, chance = 0.5, traits = { "sjorover", "handverker" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    -- (2026-12-07, the user: an auction back unsold, the same way: a Sjørøver keeps its treasure, a Håndverker is hurt)
    { id = "usolgt", delay = "now", on = "unsold", always = true, chance = 0.5, traits = { "sjorover", "handverker" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    -- Hidden (2026-12-06, the content pass §5): a big fall in Thunder Bluff, its own line, in the big fall's place.
    { id = "tordenstup", delay = "now", on = "fall", always = true, test = function(ctx)
        if not Quirks.InThunderBluff() or not (ctx.extra == "high" or ctx.extra == "dead") then return nil end
        return ctx.extra == "dead" and { _key = "egg.tordenstup.dod" } or {}
    end },
    { id = "stup", delay = "now", on = "fall", always = true, chance = function() return Quirks.FALL_BIG end, daily = true,
        traits = { "hoppetass", "skybaren", "rampete", "skoyer", "eventyrlysten", "latsabb", "hjemlengsel", "kjaelen",
            "kosete", "trofast" },
        test = function(ctx)
            if Quirks.InThunderBluff() and (ctx.extra == "dead" or ctx.extra == "high") then return nil end -- (its own)
            if ctx.extra == "dead" then return { _key = "egg.stup.dod" } end
            if ctx.extra ~= "high" then return nil end
            return Quirks.ByNature(ctx)
        end },
    -- (2026-11-24, from the log: a big fall's line, then a small one's 5 s later. A small fall soon after a big
    -- one stays quiet: Quirks.FALL_QUIET.)
    { id = "stupliten", delay = "now", on = "fall", chance = function() return Quirks.FALL_SMALL end, daily = true,
        traits = { "skoyer" }, -- (2026-12-20)
        test = function(ctx)
            if ctx.extra or (Quirks.bigFallAt and ns.Now() - Quirks.bigFallAt < Quirks.FALL_QUIET) then return nil end
            return Quirks.ByNature(ctx)
        end },
    -- A Skøyer in on the joke (2026-12-20, the user: "people seem a bit confused by it"): your laugh in chat or a
    -- silly emote (tull og tøys, its like), on a share of days; egg.fjas.laugh.N for a laugh, egg.fjas.bonk.N for a
    -- /bonk at anyone but the pet (the pet's own answer is Bonds': emote:bonkpet), else egg.fjas.N. A roll and a fall have theirs
    -- (ener, stup, stupliten). Only watched where the like is (watch = false: chat in every channel).
    { id = "fjas", delay = "now", on = "fun", watch = false, chance = function() return Quirks.FJAS end, daily = true,
        test = function(ctx)
            if not HasTrait(ctx.key, "skoyer") or type(ctx.extra) ~= "string" then return nil end
            if ctx.extra == "laugh" then return { _key = "egg.fjas.laugh" } end
            if ctx.extra == "emote:bonk" then return { _key = "egg.fjas.bonk" } end
            return ctx.extra:find("^emote:") and ctx.extra ~= "emote:bonkpet" and {} or nil
        end },
    -- Zeppelins and boats (Voyage.lua, 2026-11-12, the user): by trait, then family, else a plain one. A pet
    -- afraid of flying is afraid up there too.
    { id = "luftskip", on = "zeppelin", always = true, chance = 0.4,
        traits = { "skybaren", "reiseglad", "eventyrlysten", "hjemlengsel", "latsabb" },
        families = { "owl", "bird", "dragon", "mechanical" }, -- (owl first: every owl is a bird too)
        test = function(ctx)
            if ns.Personality:Known(ctx.key) and ns.Personality:Dislikes(ctx.key).taxi then return { _key = "egg.luftskip.redd" } end
            return Quirks.ByNature(ctx)
        end },
    -- (the reptiles before the traits, 2026-11-19, the user: both are Dykker, so the trait's line hid theirs)
    { id = "seilas", on = "boat", always = true, chance = 0.4, first = { "reptile" },
        traits = { "sjorover", "vannhund", "dykker", "hjemlengsel", "eventyrlysten" },
        families = { "pirate", "cat", "frog", "murloc", "reptile", "bird" }, apart = { "cat" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    -- Back from AFK with the pet frame on (2026-11-13, the user: "Yes, with rare chance (don't want to
    -- consume too many egg windows)"): the frame's pet slept while you were away (PetFrame.lua: every
    -- time, no line); now and then it says something by its nature as it wakes. A common egg, held
    -- back by the 45 minutes, and only at WAKE_CHANCE. Only the pet frame emits "wake" (watch = false).
    { id = "vaken", delay = "now", on = "wake", watch = false, chance = function() return Quirks.WAKE_CHANCE end,
        traits = { "trofast", "einstoing", "latsabb", "hjemlengsel" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    -- Bad luck in a fight (2026-11-14, the user): five swings missed in a row, three spells resisted in a row
    -- (Activity: solo, only yours). Rare, said after the fight; by nature.
    { id = "bom", delay = "now", on = "misses", always = true, fight = true, chance = 0.5,
        traits = { "skoyer", "rampete", "kjaelen", "eventyrlysten", "latsabb" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    { id = "motstand", delay = "now", on = "resisted", always = true, fight = true,
        traits = { "skoyer", "oppdager", "kjaelen", "ordensdyr" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    -- A wipe (2026-11-17, the user): now and then, once you're up again; the boss by name half the time when
    -- one was up (Quirks.WIPE_BOSS), else by nature.
    { id = "wipe", on = "wipe", always = true, chance = 0.5,
        traits = { "trofast", "skoyer", "latsabb", "eventyrlysten", "kjaelen", "ordensdyr" },
        test = function(ctx)
            if type(ctx.extra) == "string" and ctx.extra ~= "" and ns.random() < Quirks.WIPE_BOSS then
                return { _key = "egg.wipe.boss", boss = ctx.extra }
            end
            return Quirks.ByNature(ctx)
        end },
    -- Your battleground team routed (2026-11-17, the user): most of it dead with you; by nature.
    { id = "rumpejuling", on = "routed", always = true, chance = 0.5,
        traits = { "skoyer", "trofast", "eventyrlysten", "latsabb" },
        test = function(ctx) return Quirks.ByNature(ctx) end },
    -- Every hundredth quest with this pet out (the hour doesn't hold it back:
    -- the next chance is a hundred quests away).
    -- A new home inn (2026-11-24, the user, batch G; an idea from the log's binder interaction): your hearthstone set
    -- at another inn than before, with your pet out. Every new inn, by chance, once a day as other eggs (the user).
    { id = "nyttjem", delay = "now", on = "home", chance = 0.5,
        traits = { "hjemlengsel", "reiseglad", "eventyrlysten" }, test = function(ctx) return Quirks.ByNature(ctx) end },
    { id = "oppdrag", on = "quest", always = true, test = function(ctx)
        local n = select(4, ns.Activity:Count("quest", ctx.key))
        return n > 0 and n % 100 == 0 and { n = n }
    end },
}
-- Eggs on moments that aren't activities: "*" eggs don't ride on them.
local MOMENTS = { seen = true, name = true, party = true, playdate = true, swap = true, weather = true, home = true }

local eggsOn, eggById = {}, {} -- activity -> its eggs; id -> egg
for _, e in ipairs(Quirks.EGGS) do
    assert(ns.Activity.KIND[e.on] or MOMENTS[e.on] or e.on == "*", "Quirks.EGGS: " .. e.id .. " on " .. tostring(e.on))
    assert(not eggById[e.id], "Quirks.EGGS: two eggs " .. e.id)
    for _, t in ipairs(e.traits or {}) do assert(ns.Personality.ById(t), "Quirks.EGGS: " .. e.id .. ": no trait " .. t) end
    eggsOn[e.on] = eggsOn[e.on] or {}
    table.insert(eggsOn[e.on], e)
    eggById[e.id] = e
end
function Quirks.EggById(id) return eggById[id] end

local function Families(key)
    local set = {}
    for _, f in ipairs(ns.Scenes:Families(key)) do set[f] = true end
    return set
end

-- (a boss seen fall before 0.05 since 2026-11-19, from 0.15: a dungeon's five bosses had it on 8 of 9 days)
Quirks.TROPHY, Quirks.TROPHY_NEW = 0.05, 0.5
-- A fall's lines, a share of days each (rolled at the day's first): a big one (egg stup), and one that hurt with
-- no sign it was big (egg stupliten), a mild line now and then (0.35 per fall until 2026-12-01: every day).
Quirks.FALL_BIG, Quirks.FALL_SMALL = 0.5, 0.15
Quirks.ZEPPELIN_ABOARD = 90 -- seconds after a zeppelin's loading screen you're still aboard (egg skydans)
function Quirks.InThunderBluff() return ns.Plain(GetZoneText()) == "Thunder Bluff" end
Quirks.FALL_QUIET = 600 -- seconds after a big fall (or the end of you) when a small one says nothing
Quirks.REUNION_DAYS, Quirks.REUNION_CHANCE = 3, 0.35 -- (gjensyn: Monday's pet back on Thursday)
Quirks.REUNION_LONG, Quirks.REUNION_LEVEL = 14, 3 -- (gjensyn, certain: two weeks apart, a Venn or more)
Quirks.SWAP_LEVEL = 2 -- (bytte: both pets)
Quirks.WIPE_BOSS = 0.5 -- a wipe at a boss: the chance its line names it
Quirks.FJAS = 0.5 -- a Skøyer's line at tull og tøys: on this share of days (rolled at the day's first)
Quirks.WAKE_CHANCE = 0.15 -- the pet frame's pet woken after you were AFK: the chance of a line (egg "vaken")
-- Lines by nature, from the egg's own lists (EGGS: traits, families): the first of its
-- traits the pet has (egg.<id>.<trait>.N), then its families' (egg.<id>.<family>.N), else
-- the plain ones (egg.<id>.N). A test holds every listed one to its lines. (Moments.ByNature.)
function Quirks.ByNature(ctx) return ns.Moments.ByNature("egg", ctx.egg, ctx.key) end
-- A roll egg's lines for a need roll on loot (the roll source's extra "loot"), at a nature's share; else the plain ones.
function Quirks.Loot(ctx)
    local k = "egg." .. ctx.egg.id .. ".loot"
    if ctx.extra == "loot" and ns.Strings[k .. ".1"] and ns.random() < ns.Moments.NATURE_SHARE then return { _key = k } end
    return {}
end

-- The meter's eggs (Meter.lua): a dungeon boss, a raid boss, and more when well ahead of the next.
Quirks.METER_DUNGEON, Quirks.METER_RAID, Quirks.METER_FAR = 0.35, 0.7, 0.25
function Quirks.MeterChance()
    local last = ns.Meter and ns.Meter.last or {}
    return math.min(1, (last.raid and Quirks.METER_RAID or Quirks.METER_DUNGEON) + (last.far and Quirks.METER_FAR or 0))
end
Quirks.CAKE_CHANCE = { [10] = 0.2, [20] = 0.35, [30] = 0.5, [40] = 0.65, [50] = 0.8 }

function Quirks:Egg(on, key, extra, seen)
    local list = {}
    for _, e in ipairs(eggsOn[on] or {}) do list[#list + 1] = e end
    if not MOMENTS[on] then for _, e in ipairs(eggsOn["*"]) do list[#list + 1] = e end end
    if #list == 0 then return false end
    local ctx = { key = key, name = ns.Registry:NameOf(key), id = on, extra = extra, t = ns.Now(),
        family = Families(key), today = select(3, ns.Activity:Count(on)) or 0, seen = seen }
    local today = ns.Today(ctx.t)
    -- Every `always` egg that's due says its line (one a day each: a round
    -- day on Christmas Eve isn't lost to the Christmas egg); the others only
    -- with the 45 minutes free, so at most one of those.
    local any, held = false, false
    local M = ns.Moments
    -- (a fight's egg after a fight that ended with your death: unsaid, as the reactions; the user, 2026-11-15.
    -- Its activity comes once the fight is over, so you lie there now.)
    local dead = ns.Plain(UnitIsDeadOrGhost("player")) == true
    for _, e in ipairs(list) do
        local had = ns.DB.char.eggs[e.id]
        local done = (had and had.day == today) or pending.eggs[e.id] == today
        -- (a common one held back only by another line on its way: this moment again after it)
        if not e.always and not done and M:Pending() and M:Left("quirk", true) == 0 then held = true end
        -- A number is the share of days (rolled once a day, at the first moment its test lets through:
        -- Moments.Rolled); a function's answer is this moment's own chance (a boss never seen fall, a level).
        -- (`daily`: a function's answer rolled as a share of days too, for a share that can change: the settings' tests)
        local chance, daily = e.chance, type(e.chance) == "number" or e.daily == true
        if type(chance) == "function" then chance = chance(ctx) end -- (false or nil: no roll, the test decides)
        if chance then chance = ns.Settings:Chance(chance, "egg") end
        if dead and e.fight then
            ns.Log("Quirks", "egg %s: unsaid, the fight ended with your death", e.id)
        elseif (e.always or self:Ready(true)) and not done
            and (daily or not chance or ns.random() < chance) then
            ctx.egg = e
            local vars = e.test(ctx)
            if vars and daily and not ns.Moments.Rolled("egg:" .. e.id, chance) then vars = nil end
            local text = vars and Pick(vars._key or ("egg." .. e.id), setmetatable({ pet = ctx.name }, { __index = vars }))
            if text then
                pending.eggs[e.id] = today
                local cheer = e.cheer
                if type(cheer) == "function" then cheer = cheer(vars) end -- (by the line it says)
                self:Say(text, ("egg %s %s"):format(e.id, key), "egg", function()
                    local got = ns.Moments.Count(ns.DB.char.eggs, e.id, key, text, e.id) -- (the day it's said)
                    if e.move then ns.Moves:Owe(key, e.move) end -- (on its card, once: playing dead)
                    if got.n == 1 then ns.Bus:Fire("EGG_FOUND", e.id) end
                    if cheer and ns.Moves then ns.Moves:Cheer(key) end -- (on its card and the pet frame)
                end, e.delay or (e.on == "day" and "day" or nil), key, e.bubble, e.always, e.on == "day")
                any = true
            end
        end
    end
    if held and not any then
        M:Later(("egg %s %s"):format(on, key), function() Quirks:Egg(on, key, extra, seen) end)
    end
    return any
end

-- Your guild chat lines' times (this session), for the talking-a-lot egg.
local chatTimes = {}
function Quirks:Chatty()
    local now, n = GetTime(), 0
    for _, t in ipairs(chatTimes) do if now - t <= self.CHAT_SPAN then n = n + 1 end end
    return n >= self.CHAT_BURST
end

function Quirks:OnActivity(id, key, extra)
    if id == "chat" then
        table.insert(chatTimes, GetTime())
        if #chatTimes > self.CHAT_BURST then table.remove(chatTimes, 1) end
    end
    if id == "fall" and extra then self.bigFallAt = ns.Now() end -- (pet out or not)
    if not key then return end
    -- A dislike doesn't stop the eggs (2026-11-12, the user: "why not?"): a wolf that minds naps
    -- still has its fifth nap's egg. The dislike speaks first; the hour it takes holds back the
    -- common eggs, not the `always` ones.
    local dislike = ns.Personality:Dislikes(key)[id]
    -- (a zeppelin counts as a flight too, but the fear of it is the zeppelin's egg to say: luftskip.redd; 2026-12-07,
    -- the user: one ride, two lines a minute apart)
    if dislike and not (id == "taxi" and extra == "zeppelin") then self:Dislike(key, id, dislike == "minor") end
    self:Egg(id, key, extra)
end

-- A companion under the mouse (Tooltip.lua): your pet meets its own kind,
-- a cousin, or someone who once cared for it.
function Quirks:Seen(species, owner)
    local key = ns.Pets:OutKey()
    if not (key and owner and owner ~= ns.PlayerKey()) or type(species) ~= "number" then return end
    self:Egg("seen", key, owner, species)
end

------------------------------------------------------------------------------
-- Watching: the dislikes of the pets we'd have out (the adopted one and the
-- active one), and what the eggs read that the bond may not.
------------------------------------------------------------------------------
-- What the eggs read that the bond doesn't always watch: every egg's activity, but the
-- moments, "*", the bond's `always` ones, and an egg's `watch = false` (not dance: every
-- emote nearby would wake it; the midnight dance comes only when a Dansefot's like
-- already watches it).
Quirks.WATCH = {}
do
    local seen = {}
    for _, e in ipairs(Quirks.EGGS) do
        local k = ns.Activity.KIND[e.on]
        if k and not k.always and e.watch ~= false and not seen[e.on] then
            seen[e.on] = true
            Quirks.WATCH[#Quirks.WATCH + 1] = e.on
        end
    end
end

function Quirks:Watch()
    local want = {}
    for _, id in ipairs(self.WATCH) do want[id] = true end
    for _, key in ipairs({ ns.Registry:MyPet() or false, ns.Summon:ActiveKey() or false }) do
        if key then for id in pairs((ns.Personality:Dislikes(key))) do want[id] = true end end
    end
    ns.Activity:WantOnly(Quirks, want)
end

function Quirks:Init()
    ns.Bus:On("ACTIVITY", function(id, _, key, _, extra) Quirks:OnActivity(id, key, extra) end)
    ns.Bus:On("COMPANION_SEEN", function(species, owner) Quirks:Seen(species, owner) end)
    -- The calendar answered after the day's visit (past midnight, or just after login): the day's
    -- eggs again, for the game's holidays (each egg still once a day).
    ns.Bus:On("HOLIDAYS", function()
        local key = ns.Pets:OutKey()
        if key and select(3, ns.Activity:Count("day")) > 0 then Quirks:Egg("day", key) end
    end)
    -- Named it (Registry's MY_NAME): a name's own eggs.
    ns.Bus:On("MY_NAME", function(key, e)
        if type(e) == "table" and e.n then Quirks:Egg("name", key, e.n) end
    end)
    ns.Bus:On("PET_SWAP", function(new, old) Quirks:Egg("swap", new, old) end)
    ns.Bus:On("WEATHER", function(kind)
        local key = ns.Pets:OutKey()
        if key then Quirks:Egg("weather", key, kind) end
    end)
    -- (the inn as at login: it can't change while you're away; HEARTHSTONE_BOUND is rare, so always heard)
    local home = ns.Plain(GetBindLocation())
    ns.Events:On("HEARTHSTONE_BOUND", Quirks, function()
        local now, was = ns.Plain(GetBindLocation()), home
        home = now
        ns.Log("Quirks", "hearthstone bound: %s (was %s)", tostring(now), tostring(was))
        local key = ns.Pets:OutKey()
        if key and type(now) == "string" and now ~= was then Quirks:Egg("home", key, now) end
    end)
    ns.Bus:On("MY_RECORD", function() Quirks:Watch() end)
    ns.Bus:On("ACTIVE_PET", function() Quirks:Watch() end)
    ns.Bus:On("BOND_LEVEL", function() Quirks:Watch() end) -- (a minor dislike unlocked: Personality)
    Quirks:Watch()
    -- Again once the login SYNC is in, like Bond: the guild (so our adopted
    -- pet) may not be known at login yet, and our own record can come back
    -- from a peer without a MY_RECORD of ours (code review 2026-11-09).
    C_Timer.After(20, function() Quirks:Watch() end)
end

ns.Start("login", function() Quirks:Init() end)
