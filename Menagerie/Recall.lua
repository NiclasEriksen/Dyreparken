---@class Dyreparken
local ns = select(2, ...)

-- Remembering (the review of 2026-11-28 C9, the user: "Oh yeah that'd be nice"): from week 4 on, a pet's lines
-- stopped changing with your bond. Once a week a pet of yours recalls a moment from its story with you, at its day's
-- first visit: its first boss, its first new place, its first playdate, the day it moved in with you, a bond
-- level reached ("{pet} husker {what}. Det er {n} dager siden."). Only moments at least MIN_DAYS old, never the
-- one it recalled last; none old enough, nothing said, and the week waits for the next visit. Local, as the story.
-- recall.<kind>.N: first.boss, first.place ({what}), first.play ({friend}, {owner}), adopt, level ({level});
-- each with {pet} and {n}, the days since.
---@class Dyreparken.Recall
local Recall = {}
ns.Recall = Recall

Recall.EVERY = 7 * 86400 - 6 * 3600 -- seconds between two (a week, a visit's hour early or late)
Recall.MIN_DAYS = 7
Recall.KINDS = { ["first.boss"] = true, ["first.place"] = true, ["first.play"] = true, adopt = true, level = true }
-- (what a kind's lines say, read from its entry: one we can't read, a friend's pet gone from the journal, is skipped)
Recall.NEEDS = { ["first.boss"] = { "what" }, ["first.place"] = { "what" }, ["first.play"] = { "owner", "friend" },
    level = { "level" } }

-- The moments this pet may recall now: story entries, yours, at least MIN_DAYS old, each with its vars.
function Recall:Moments(key, now)
    local me, out = ns.PlayerKey(), {}
    for _, e in ipairs(ns.Story:Of(key) or {}) do
        local days = math.floor((now - (e.t or now)) / 86400)
        if self.KINDS[e.k] and e.w == me and days >= self.MIN_DAYS and #ns.Lines("recall." .. e.k) > 0 then
            local vars = { n = days }
            if e.k == "first.boss" or e.k == "first.place" then vars.what = e.v end
            if e.k == "first.play" then
                local owner, theirs = tostring(e.v):match("^(.-)\31(.*)$")
                local name = theirs and ns.Pets:NameOfKey(theirs)
                vars.owner, vars.friend = owner, name ~= theirs and name or nil -- (its key: a pet we can't name)
            end
            if e.k == "level" then
                local l = ns.Bond.LEVELS[e.v]
                vars.level = l and l[2]
            end
            local whole = true
            for _, k in ipairs(Recall.NEEDS[e.k] or {}) do if vars[k] == nil then whole = false end end
            if whole then out[#out + 1] = { id = e.k .. "@" .. tostring(e.t), k = e.k, vars = vars } end
        end
    end
    return out
end

-- The pet's day's first visit: a week since the last, one of its moments.
function Recall:Visit(key)
    local char, now = ns.DB.char, ns.Now()
    char.recall = char.recall or {}
    local last = char.recall[key]
    if last and now - last.at < self.EVERY then return end
    local list = self:Moments(key, now)
    if last and #list > 1 then
        for i = #list, 1, -1 do if list[i].id == last.id then table.remove(list, i) end end
    end
    if #list == 0 then return end
    local m = list[ns.random(#list)] or list[1]
    m.vars.pet = ns.Registry:NameOf(key)
    local text = ns.PickLine("recall." .. m.k, m.vars)
    if not text then return end
    -- (spread out with the day's other own lines, Moments' ambient; what it spends, spent as it's said)
    local function Say()
        ns.Moments:Say({ text = text, key = key, why = "recall " .. m.k, id = "recall", delay = "day", ambient = true,
            said = function() char.recall[key] = { at = ns.Now(), id = m.id } end })
    end
    if ns.Moments:Pending() then ns.Moments:Later("recall", Say) else Say() end
end

function Recall:Init()
    ns.Bus:On("ACTIVITY", function(id, _, key)
        if id == "day" and key and ns.Bond:Own(key) then Recall:Visit(key) end
    end)
end

ns.Start("login", function() Recall:Init() end)
