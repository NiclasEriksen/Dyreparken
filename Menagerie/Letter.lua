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
        t = { places = 0, bosses = 0, plays = 0, wishes = 0, points = 0, loyal = 0, liked = {}, since = ns.Now() }
        s.weeks[week][key] = t
    end
    return t
end
Letter.Tally = Tally

function Letter:OnActivity(id, n, key)
    if not key or not ns.Pets:IsOwned(key) then return end
    local t = Tally(key)
    n = n or 1
    if id == "explore" then t.places = t.places + n
    elseif id == "boss" then t.bosses = t.bosses + n
    elseif id == "playmate" then t.plays = t.plays + n end
    if ns.Personality:Known(key) and ns.Personality:Of(key)[id] then t.liked[id] = (t.liked[id] or 0) + n end
end

-- The thing it liked best this week (the most of its likes), or nil.
local function Best(t)
    local best, most
    for id, n in pairs(t.liked or {}) do
        if not most or n > most or (n == most and id < best) then best, most = id, n end
    end
    return best
end

-- A tally begun this long after its Monday saw only part of the week (2026-12-06, the user's first letter said
-- "we didn't do much": it counted from the update, the last minutes of a busy Sunday). Its letter says so; with
-- nothing in it, none is written.
Letter.PART_AFTER = 86400
local function Partial(t, week)
    local y, m, d = week:match("^(%d%d%d%d)(%d%d)(%d%d)$")
    local monday = time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0 })
    return t.since ~= nil and t.since > monday + Letter.PART_AFTER
end
local function Empty(t)
    return t.places + t.bosses + t.plays + t.wishes + t.points + t.loyal == 0 and next(t.liked or {}) == nil
end

-- The letter's lines for a pet and its week's tally (week: its Monday, to tell a part of one).
function Letter.Compose(key, t, week)
    local P = ns.Personality
    local me = ns.PlayerKey():match("^(%S+)") or ns.PlayerKey()
    local pet = ns.Registry:NameOf(key)
    local lines = { ns.PickLine("letter.open", { owner = me, pet = pet }) }
    local part = week and Partial(t, week)
    if part then lines[#lines + 1] = ns.T("letter.part", { day = ns.Date(t.since) }) end
    local function Add(k, n) if n and n > 0 then lines[#lines + 1] = ns.PickLine(n == 1 and k .. ".one" or k, { n = n, pet = pet }) end end
    Add("letter.places", t.places)
    Add("letter.bosses", t.bosses)
    Add("letter.plays", t.plays)
    Add("letter.wishes", t.wishes)
    if t.loyal > 0 then Add("letter.loyal", t.loyal) else Add("letter.points", t.points) end
    local best = Best(t)
    if best and P.NOUN[best] then lines[#lines + 1] = ns.PickLine("letter.best", { activity = P.NOUN[best], pet = pet }) end
    if #lines == (part and 2 or 1) then lines[#lines + 1] = ns.PickLine("letter.quiet", { pet = pet }) end
    -- Its own voice: the first of its traits with a line, else a general one.
    local voice
    if P:Known(key) then
        for _, tr in ipairs(P:Traits(key)) do
            if #ns.Lines("letter.voice." .. tr.id) > 0 then voice = ns.PickLine("letter.voice." .. tr.id, { pet = pet }); break end
        end
    end
    lines[#lines + 1] = voice or ns.PickLine("letter.voice", { pet = pet })
    lines[#lines + 1] = ns.T("letter.sign", { pet = pet })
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
    s.sent[key] = week
    local text = Letter.Compose(key, tally, week)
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
