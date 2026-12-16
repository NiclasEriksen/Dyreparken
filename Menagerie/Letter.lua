---@class Dyreparken
local ns = select(2, ...)
local L = ns.L

-- Ukesbrevet, the weekly letter (2026-12-06, the content pass §1, the user ticked it): from Sunday evening on, the first
-- time your adopted pet's card shows, it has written you a letter about the week: the new places, the bosses it saw
-- fall, its playdates, the wishes that came true, the points, the thing it liked best, and a line in its own voice
-- by its traits. First person: it's the pet writing. Local, nothing on the wire.
-- The week is Monday to Sunday by your clock; its letter is due from Sunday at Letter.HOUR, and waits for the next
-- card open (a Monday counts last week's). Kept in the pet's story ("letter": the book's line, and the Brev tab
-- with them all), so old ones can be read again.
-- Counted as it happens, per pet (char.letter.weeks[week][key]): Bus ACTIVITY (explore, boss, playmate, and the
-- pet's likes), WISH_DONE, BOND_GAINED. Two weeks kept: this one and the last.
---@class Dyreparken.Letter
local Letter = {}
ns.Letter = Letter

Letter.HOUR = 18 -- Sunday from this hour: the week's letter is due

-- The Monday ("YYYYMMDD") of t's week, and the letter's due time for that week.
function Letter.Week(t)
    local wday = tonumber(date("%w", t)) -- 0 Sunday
    local back = (wday + 6) % 7
    local d = date("*t", t)
    local monday = time({ year = d.year, month = d.month, day = d.day - back, hour = 12 })
    local due = time({ year = d.year, month = d.month, day = d.day - back + 6, hour = Letter.HOUR })
    return date("%Y%m%d", monday), due, monday
end

-- The week whose letter is due at t: this one from Sunday evening, else the one before.
function Letter.DueWeek(t)
    local week, due, monday = Letter.Week(t)
    if t >= due then return week end
    return (Letter.Week(monday - 7 * 86400))
end

local function Store()
    local c = ns.DB.char
    c.letter = c.letter or { weeks = {}, sent = {} }
    return c.letter
end

-- What a week's tally counts (2026-12-07, docs/letter-suggestions.md, the user ticked it): the first six since the
-- start, the rest since then. Activity ids add into a field (taxi counts zeppelins too: Voyage emits both).
Letter.FIELDS = { "places", "bosses", "plays", "wishes", "points", "loyal", "dungeons", "quests", "fish", "gather",
    "trips", "jumps", "deaths", "falls", "rain", "snow", "dislikes" }
Letter.BY_ACTIVITY = { explore = "places", boss = "bosses", playmate = "plays", dungeon = "dungeons", quest = "quests",
    fish = "fish", herb = "gather", mine = "gather", skin = "gather", taxi = "trips", boat = "trips", jump = "jumps",
    revive = "deaths", fall = "falls", rain = "rain", snow = "snow" }

-- This week's tally for a pet (made as needed; weeks older than the last go).
local function Tally(key)
    local s, week = Store(), (Letter.Week(ns.Now()))
    if not s.weeks[week] then
        local prev = Letter.Week(select(3, Letter.Week(ns.Now())) - 7 * 86400)
        for w in pairs(s.weeks) do if w ~= prev then s.weeks[w] = nil end end
        s.weeks[week] = {}
    end
    local t = s.weeks[week][key]
    if not t then
        t = { liked = {}, zones = {}, since = ns.Now() }
        s.weeks[week][key] = t
    end
    for _, f in ipairs(Letter.FIELDS) do t[f] = t[f] or 0 end -- (a tally from before a field came)
    t.liked, t.zones = t.liked or {}, t.zones or {}
    return t
end
Letter.Tally = Tally

function Letter:OnActivity(id, n, key)
    if not key or not ns.Pets:IsOwned(key) then return end
    local t = Tally(key)
    n = n or 1
    local f = Letter.BY_ACTIVITY[id]
    if f then t[f] = t[f] + n end
    local P = ns.Personality
    if P:Known(key) then
        if P:Of(key)[id] then t.liked[id] = (t.liked[id] or 0) + n end
        if P:Dislikes(key)[id] then t.dislikes = t.dislikes + 1 end
    end
    -- (where it happened: the week's most visited place, by things done there)
    local zone = ns.Plain(GetZoneText())
    if type(zone) == "string" and zone ~= "" and id ~= "day" then t.zones[zone] = (t.zones[zone] or 0) + 1 end
end

-- The thing it liked best this week (the most of its likes), or nil.
local function Best(t)
    local best, most
    for id, n in pairs(t.liked or {}) do
        if not most or n > most or (n == most and id < best) then best, most = id, n end
    end
    return best
end
local function TopZone(t)
    local best, most
    for z, n in pairs(t.zones or {}) do
        if not most or n > most or (n == most and z < best) then best, most = z, n end
    end
    return best, most or 0
end

-- A tally begun this long after its Monday saw only part of the week (2026-12-06, the user's first letter said
-- "we didn't do much": it counted from the update, the last minutes of a busy Sunday). Its letter says so; with
-- nothing in it, none is written.
Letter.PART_AFTER = 86400
local function MondayOf(week)
    local y, m, d = week:match("^(%d%d%d%d)(%d%d)(%d%d)$")
    return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0 })
end
local function Partial(t, week) return t.since ~= nil and t.since > MondayOf(week) + Letter.PART_AFTER end
local function Empty(t)
    for _, f in ipairs(Letter.FIELDS) do if (t[f] or 0) > 0 then return false end end
    return next(t.liked or {}) == nil
end

-- The body's things, in the order of the old letter: field, line group. A count of one says `.one`, from MANY
-- `.many` (2026-12-07: a week with 40 bosses read like one with 2). Points or loyalty points, not both.
Letter.THINGS = { "places", "bosses", "plays", "wishes", "points", "loyal", "dungeons", "quests", "fish", "gather",
    "trips", "jumps" }
Letter.MANY = { places = 10, bosses = 10, plays = 5, wishes = 5, points = 300, loyal = 300, dungeons = 5,
    quests = 30, fish = 30, gather = 40, trips = 8, jumps = 50 }
Letter.MOST = 4           -- body lines at most: the biggest things
Letter.JOINS = 2          -- lines that may start with a joiner ("Og", "Dessuten:"), at JOIN_CHANCE each
Letter.JOIN_CHANCE = 0.4
Letter.PS_CHANCE = 1 / 3
Letter.SEASON_CHANCE = 0.5
Letter.MORE, Letter.LESS = 1.25, 0.75 -- this week's sum of sizes against last week's: busier, quieter
Letter.SEASONS = { "winter", "winter", "spring", "spring", "spring", "summer", "summer", "summer", "autumn",
    "autumn", "autumn", "winter" }

-- How big a week was: each thing's count against its "many".
local function Size(t)
    local sum = 0
    for _, f in ipairs(Letter.THINGS) do sum = sum + (t[f] or 0) / Letter.MANY[f] end
    return sum
end

-- A day this week with a holiday (Personality.Holiday: ours or the game's): its name and id, or nil.
local function HolidayOf(week)
    local monday = MondayOf(week) + 12 * 3600
    for d = 0, 6 do
        local h, id = ns.Personality.Holiday(monday + d * 86400)
        if h then return h, id end
    end
end
-- Its adoption's yearly day this week (your adopted pet, a year or more on): how many years, or nil.
local function AdoptDay(key, week)
    local r = ns.Registry:MyRecord()
    if not (r and r.k == key and r.at) then return nil end
    local monday, md = MondayOf(week), date("%m%d", r.at)
    for d = 0, 6 do
        local t = monday + d * 86400 + 12 * 3600
        if date("%m%d", t) == md and t - r.at > 300 * 86400 then
            return math.max(1, tonumber(date("%Y", t)) - tonumber(date("%Y", r.at)))
        end
    end
    return nil
end

-- The week's big moment from its story, at most one, first in the body (2026-12-15, the user): a bond level of
-- yours reached, a treasure it gave you, a feat. Its line group and vars, or nil.
local function StoryOf(key, week)
    local from, to = MondayOf(week), MondayOf(week) + 7 * 86400
    local me, found = ns.PlayerKey(), {}
    for _, e in ipairs(ns.Story:Of(key) or {}) do
        if e.t >= from and e.t < to and e.w == me then
            if e.k == "level" and ns.Bond.LEVELS[e.v] then
                found.level = { "letter.levelup", { level = ns.Bond.LEVELS[e.v][2] } }
            elseif e.k == "treasure" and ns.Treasure then
                found.treasure = { "letter.treasure", { treasure = ns.Treasure.Name(e.v) } }
            elseif e.k == "feat" and type(e.v) == "string" then
                found.feat = { "letter.feat", { what = e.v } }
            end
        end
    end
    return found.level or found.treasure or found.feat
end

-- A PS from something small in the week, else a plain one.
local function PS(t, key, week, pet)
    local small = {}
    -- (deaths: "revive"; one has its own lines, 2026-12-15: "Du døde 1 ganger")
    if (t.deaths or 0) > 0 then small[#small + 1] = { t.deaths == 1 and "letter.ps.death.one" or "letter.ps.death", { n = t.deaths } } end
    if (t.falls or 0) > 0 then small[#small + 1] = { "letter.ps.fall" } end
    if (t.rain or 0) > 0 then small[#small + 1] = { "letter.ps.rain" } end
    if (t.snow or 0) > 0 then small[#small + 1] = { "letter.ps.snow" } end
    if (t.dislikes or 0) > 0 then small[#small + 1] = { "letter.ps.dislike" } end
    local from, to = MondayOf(week), MondayOf(week) + 7 * 86400
    for _, e in ipairs(ns.Story:Of(key) or {}) do
        if e.t >= from and e.t < to then
            if e.k == "day" then small.crown = { "letter.ps.crown" } end
            if e.k == "egg" and e.w == ns.PlayerKey() then small.egg = { "letter.ps.egg" } end
        end
    end
    if small.crown then small[#small + 1] = small.crown end
    if small.egg then small[#small + 1] = small.egg end
    local pick = #small > 0 and small[ns.random(#small)] or { "letter.ps" }
    local vars = pick[2] or {}
    vars.pet = pet
    return ns.PickLine(pick[1], vars)
end

-- The letter's lines for a pet and its week's tally (week: its Monday; last: the week before's tally, if any).
-- The opening (by the bond's level), a part-week's note, the season now and then, then the body in a random order
-- (its biggest things, MOST at most, some with a joiner), last week compared, a PS now and then, its voice, the
-- sign-off (Sjelevenn: its own).
-- first: its first letter to you (a line after the opening).
function Letter.Compose(key, t, week, last, first)
    t = t or Tally(key)
    local P = ns.Personality
    local me = ns.PlayerKey():match("^(%S+)") or ns.PlayerKey()
    local pet = ns.Registry:NameOf(key)
    local _, level = ns.Bond:Own(key)
    level = level or 1
    -- (second: the text starts with a name a placeholder filled in, so a joiner leaves its capital alone:
    -- "Og stranglethorn Vale", 2026-12-15)
    local function Pick(group, vars)
        vars = vars or {}
        vars.pet, vars.owner = pet, me
        local text = ns.PickLine(group, vars)
        local named = false
        for _, v in pairs(vars) do
            v = tostring(v)
            if text and v ~= "" and text:sub(1, #v) == v then named = true end
        end
        return text, named
    end
    local open = "letter.open"
    if level <= 2 and #ns.Lines("letter.open.low") > 0 and ns.random() < 0.5 then open = "letter.open.low"
    elseif level >= 5 and #ns.Lines("letter.open.high") > 0 and ns.random() < 0.5 then open = "letter.open.high" end
    local head = { (Pick(open)) }
    if first and #ns.Lines("letter.first") > 0 then head[#head + 1] = Pick("letter.first") end
    local part = week and Partial(t, week)
    if part then head[#head + 1] = ns.T("letter.part", { day = ns.Date(t.since) }) end
    -- The body: the biggest things first, then shuffled.
    local things = {}
    for i, f in ipairs(Letter.THINGS) do
        local n = t[f] or 0
        if n > 0 and not (f == "points" and (t.loyal or 0) > 0) then
            things[#things + 1] = { f = f, n = n, size = n / Letter.MANY[f], i = i }
        end
    end
    table.sort(things, function(a, b) if a.size ~= b.size then return a.size > b.size end return a.i < b.i end)
    local body, named = {}, {}
    local function Body(text, isNamed) if text then body[#body + 1] = text; named[text] = isNamed end end
    for k = 1, math.min(#things, Letter.MOST) do
        local th = things[k]
        local group = "letter." .. th.f
        if th.n == 1 and #ns.Lines(group .. ".one") > 0 then group = group .. ".one"
        elseif th.n >= Letter.MANY[th.f] and #ns.Lines(group .. ".many") > 0 then group = group .. ".many" end
        Body(Pick(group, { n = th.n }))
    end
    local zone, at = TopZone(t)
    if zone and at >= 10 and #body < Letter.MOST + 1 then Body(Pick("letter.zone", { zone = zone })) end
    local best = Best(t)
    if best and P.NOUN[best] then Body(Pick("letter.best", { activity = P.NOUN[best] })) end
    for i = #body, 2, -1 do local j = ns.random(i); body[i], body[j] = body[j], body[i] end
    local joined = 0
    for i = 2, #body do
        if joined < Letter.JOINS and ns.random() < Letter.JOIN_CHANCE then
            local join = Pick("letter.join")
            if join then
                local line = body[i]
                if not named[line] then line = line:gsub("^(%u)(%l)", function(a, b) return a:lower() .. b end) end
                body[i] = join .. " " .. line
                joined = joined + 1
            end
        end
    end
    local story = week and StoryOf(key, week)
    if story then table.insert(body, 1, (Pick(story[1], story[2]))) end
    if #body == 0 then body[1] = Pick("letter.quiet") end
    local lines = {}
    for _, l in ipairs(head) do lines[#lines + 1] = l end
    -- The time of year, or the week's holiday, or the day it moved in, a year on.
    local years = week and AdoptDay(key, week)
    local holiday, hid
    if week then holiday, hid = HolidayOf(week) end
    if years then
        -- (the line that counts the years is one of them, as likely as any other)
        local counted = ns.random(#ns.Lines("letter.adoptday") + 1) == 1
        lines[#lines + 1] = Pick(counted and "letter.adoptday.years" or "letter.adoptday",
            { years = years == 1 and L["letter.years.one"] or ns.T("letter.years", { n = years }) })
    elseif holiday then
        -- (its own lines, a nature's share of the time, 2026-12-15)
        local own = hid and "letter.holiday." .. hid
        local group = own and #ns.Lines(own) > 0 and ns.random() < ns.Moments.NATURE_SHARE and own or "letter.holiday"
        lines[#lines + 1] = Pick(group, { holiday = holiday })
    elseif ns.random() < Letter.SEASON_CHANCE then
        lines[#lines + 1] = Pick("letter.season." .. Letter.SEASONS[tonumber(date("%m", ns.Now()))])
    end
    for _, l in ipairs(body) do lines[#lines + 1] = l end
    -- Last week compared, both whole.
    if last and week and not part and not Partial(last, (Letter.Week(MondayOf(week) - 3 * 86400))) then
        local now, before = Size(t), Size(last)
        if before > 0 and now >= before * Letter.MORE then lines[#lines + 1] = Pick("letter.more")
        elseif before > 0 and now <= before * Letter.LESS then lines[#lines + 1] = Pick("letter.less") end
    end
    -- Its own voice: a line of any of its traits' or a general one, all in one pool (2026-12-15, the user: the first
    -- trait's one or two lines every week, the others never heard). A group is drawn by its number of lines.
    local pool, total = { { "letter.voice", #ns.Lines("letter.voice") } }, #ns.Lines("letter.voice")
    if P:Known(key) then
        for _, tr in ipairs(P:Traits(key)) do
            local n = #ns.Lines("letter.voice." .. tr.id)
            if n > 0 then pool[#pool + 1] = { "letter.voice." .. tr.id, n }; total = total + n end
        end
    end
    local voice
    local r = total > 0 and ns.random(total) or 0
    for _, g in ipairs(pool) do
        if r <= g[2] then voice = Pick(g[1]); break end
        r = r - g[2]
    end
    voice = voice or Pick("letter.voice")
    lines[#lines + 1] = voice
    -- (one PS: a voice line can be one already)
    if week and ns.random() < Letter.PS_CHANCE and not (voice and voice:find("^PS")) then lines[#lines + 1] = PS(t, key, week, pet) end
    lines[#lines + 1] = Pick(level >= #ns.Bond.LEVELS and #ns.Lines("letter.sign.high") > 0 and "letter.sign.high" or "letter.sign")
    return table.concat(lines, "\n")
end

-- The card shows a pet: your adopted pet's letter, if one is due and not written yet.
function Letter:Due(key)
    if not key or key ~= ns.Registry:MyPet() then return nil end
    local s, now = Store(), ns.Now()
    local week = Letter.DueWeek(now)
    if s.sent[key] and s.sent[key] >= week then return nil end
    local tally = s.weeks[week] and s.weeks[week][key]
    if not tally then return nil end -- (a week it wasn't with you: no letter)
    if Partial(tally, week) and Empty(tally) then return nil end -- (seen only at its end, nothing in it)
    return week, tally
end

function Letter:Write(key)
    local week, tally = self:Due(key)
    if not week then return false end
    local s = Store()
    local first = s.sent[key] == nil
    s.sent[key] = week
    local prev = Letter.Week(MondayOf(week) - 3 * 86400)
    local text = Letter.Compose(key, tally, week, s.weeks[prev] and s.weeks[prev][key], first)
    ns.Story:Mine(key, "letter", text, week)
    ns.Log("Letter", "%s: the week of %s, %d lines", key, week, select(2, text:gsub("\n", "")) + 1)
    ns.PrintGold(ns.T("letter.came", { pet = ns.Registry:NameOf(key) }))
    C_Timer.After(0.5, function() if ns.Story.Show then ns.Story:Show(key, "letters") end end)
    return true
end

-- The Brev tab: every letter, newest first.
local function DrawLetters(page, key, width)
    local entries = {}
    local list = ns.Story:Of(key) or {}
    for i = #list, 1, -1 do
        local e = list[i]
        if e.k == "letter" then
            entries[#entries + 1] = { head = ns.T("letter.head", { date = ns.Date(e.t) }) }
            entries[#entries + 1] = { text = e.v, textColor = { 0.95, 0.9, 0.78 } }
        end
    end
    if #entries == 0 then entries = { { text = ns.T("letter.none", { pet = ns.Registry:NameOf(key) }) } } end
    return ns.AboutPet.Render(page, width, entries)
end
ns.Story:AddTab({ id = "letters", title = L["about.tab.letters"], draw = DrawLetters })

ns.Card.Register{ id = "letter", still = true,
    update = function(_, key) if key then Letter:Write(key) end end,
}

ns.Start("login", function()
    ns.Bus:On("ACTIVITY", function(id, n, key) Letter:OnActivity(id, n, key) end)
    ns.Bus:On("WISH_DONE", function()
        local key = ns.Registry:MyPet()
        if key then local t = Tally(key); t.wishes = t.wishes + 1 end
    end)
    ns.Bus:On("BOND_GAINED", function(key, points, kind)
        if not key or not ns.Pets:IsOwned(key) then return end
        local t = Tally(key)
        if kind == "loyal" then t.loyal = t.loyal + points else t.points = t.points + points end
    end)
end)
