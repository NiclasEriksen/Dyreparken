---@class Dyreparken
local ns = select(2, ...)

-- Achievements: evaluation, saved state, notices, sharing, and guild sync.
-- The plan and its decisions are in docs/ACHIEVEMENTS.md.
--
-- WHAT COUNTS: pets marked `a` in Data/Companions.lua (obtainable in game,
-- event pets included), owned by this account. Families are tags there.
--
-- STORAGE: scope "account" in DyreparkenDB.ach, "char" in DyreparkenCharDB.ach:
--   got[id]  = { at = earned, told = sentToAddonUsers, ann = sharedInGuildChat }
--              told/ann: a time, or "quiet" (never offered), "off", "none"
--   seen[id] = true once a definition has been evaluated here
--   owned    = how many pets the last account check saw (account only)
-- Once earned, an achievement stays earned.
--
-- NEVER ANNOUNCE OLD NEWS. Recorded quietly (told/ann = "quiet"):
--  * a definition met the first time it's evaluated: a fresh install, a
--    reinstall, or an achievement added by an update;
--  * anything met when the collection grew by more pets than we saw being
--    learned (NEW_PET_ADDED) since the last check: pets learned without the
--    addon, or a journal that was still loading. A pet learned while we
--    watch is the only real "moment".
-- Quiet ones get one local summary line, never a notice.
--
-- NOTICES: Forever blocks guild chat from addons unless it comes from a
-- keypress or click (docs/FOREVER_API.md). So a new achievement is sent to
-- other addon users on the addon channel (ACH_EARNED), each prints one line,
-- and posting to guild chat is the player's choice: /dp prestasjoner del, or the
-- Del button on the page (Page.lua).
--
-- GUILD ACHIEVEMENTS (scope "guild", ids "guild:...") come from the registry
-- every client already has, so every client works them out itself:
--   DB:Guild().ach[id]     = { at = earned, ann = shared, q = quiet } -- synced
--   DB:Guild().achSeen[id] = true                                      -- local only
-- Merge: earliest `at`, earliest `ann`. `q` marks one first noticed by a
-- client looking for the first time (a fresh install): nobody prints a line
-- for it, but officers can still share it. It only affects that first print,
-- so it isn't merged or part of the digest.
-- They ride on the registry sync (a row in Sync.TABLES) plus ACH { a = { [id] = rec } }
-- for news. A client that finds a new one prints one line, then waits 2-8 s
-- before broadcasting and stays quiet if someone else's ACH arrives first,
-- so a whole online guild doesn't send it at once. Only an officer or the GM
-- can share one to guild chat. Ids from newer versions are kept and relayed
-- (not shown), so digests still agree across versions.
--
-- Dormant: checks run at login, when a pet is learned (NEW_PET_ADDED), when
-- the journal opens, when your own adoption changes, and (debounced) when
-- the registry changes. No polling.
---@class Dyreparken.Achievements
local Ach = {}
ns.Achievements = Ach


-- Guild records of ids we don't know (a newer version's, or junk) we store
-- at most Wire.LIMITS.GUILD_UNKNOWN_MAX. Ours are always stored: there are only as many
-- as Defs.lua has.
-- Until 2026-11-12 one cap of 128 covered every record, first come first
-- kept, so one forged ACH of junk ids shut out every guild achievement still
-- to come, for good (B12). Past the cap the GREATEST ids go (byte order):
-- which ones are kept then depends only on which ids exist, not on the
-- order they arrived in, so clients still agree (a per-message cut-off or
-- first come depends on table order). Honest stores are far below it, so
-- older clients (one cap of 128) keep the same records.
local LIMITS = ns.Wire.LIMITS
local GUILD_DEBOUNCE = 5

local defsById = {}
for _, d in ipairs(ns.AchDefs) do defsById[d.id] = d end
Ach.defsById = defsById

local function T() return ns.AchTexts.generic end

function Ach:Name(id)
    local t = ns.AchTexts[id]
    return t and t.name or id
end

function Ach:Link(id) return "[" .. self:Name(id) .. "]" end

------------------------------------------------------------------------------
-- Icons (Defs.lua: one candidate or a list, best first)
------------------------------------------------------------------------------
local NO_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
Ach.NO_ICON = NO_ICON

local function Candidates(d)
    local list = type(d.icon) == "table" and d.icon or { d.icon }
    local out = {}
    for _, c in ipairs(list) do
        if type(c) == "string" and not c:find("\\") then c = "Interface\\Icons\\" .. c end
        out[#out + 1] = c
    end
    return out
end

-- Does the client have this icon? File ids are taken on trust; paths are
-- looked up (GetFileIDFromPath). Without that API, every path is assumed to
-- exist.
local function Exists(c)
    if type(c) == "number" then return true end
    if type(c) ~= "string" then return false end
    if not GetFileIDFromPath then return true end
    return GetFileIDFromPath(c) ~= nil
end

local iconCache = {}
function Ach:Icon(d)
    local hit = iconCache[d.id]
    if hit then return hit end
    local icon = NO_ICON
    for _, c in ipairs(Candidates(d)) do
        if Exists(c) then icon = c; break end
    end
    iconCache[d.id] = icon
    return icon
end

local function Scope(d) return d.scope or "account" end

-- Where a scope keeps what it has seen and earned ({ seen, got }), or nil
-- (the guild's, outside a guild). Account and character: { seen, got, owned }
-- as stored; the guild's: its records g.ach and g.achSeen (synced).
local function Store(scope)
    if scope == "char" then return ns.DB.char.ach end
    if scope == "account" then return ns.DB.global.ach end
    local g = ns.DB:Guild()
    return g and { seen = g.achSeen, got = g.ach }
end

local function IsOfficer() return ns.Guild:IsOfficer() end

------------------------------------------------------------------------------
-- Evaluation
------------------------------------------------------------------------------
-- species id -> entry, for every pet that counts toward achievements.
local function Counting()
    local list, n = {}, 0
    local data = ns.Companions and ns.Companions.species
    if type(data) == "table" then
        for sid, e in pairs(data) do
            if type(e) == "table" and e.a then list[sid] = e; n = n + 1 end
        end
    end
    return list, n
end

-- Through the families' aliases, as everywhere else (2026-11-19, the user: the Mechanical Chicken counts as a farm
-- pet too, "but obviously still in the mechanical pen": its pen is its first family, unchanged).
local function HasTag(e, tag)
    local alias = ns.Scenes.ALIAS
    for _, t in ipairs(e.t or {}) do if t == tag or alias[t] == tag then return true end end
    return false
end

-- Each returns done, have, need; or nil when the achievement doesn't exist
-- (yet): a count above what exists, a family with no counting pets.
local Eval = {}
-- The collection kinds, for your own pets (count, all, family) and the
-- guild's (guildcount...: pets someone in the guild cares for). ctx[set]:
-- species id -> truthy; ctx[n]: how many of those count.
local COLLECTIONS = { [""] = { set = "owned", n = "have" }, guild = { set = "cared", n = "caredCount" } }
for prefix, c in pairs(COLLECTIONS) do
    Eval[prefix .. "count"] = function(d, ctx)
        if ctx.total < d.n then return nil end
        local have = ctx[c.n]
        return have >= d.n, math.min(have, d.n), d.n
    end
    Eval[prefix .. "all"] = function(_, ctx)
        if ctx.total == 0 then return nil end
        return ctx[c.n] >= ctx.total, ctx[c.n], ctx.total
    end
    Eval[prefix .. "family"] = function(d, ctx)
        local need, have, set = 0, 0, ctx[c.set]
        for sid, e in pairs(ctx.counting) do
            if HasTag(e, d.tag) then
                need = need + 1
                if set[sid] then have = have + 1 end
            end
        end
        if need == 0 then return nil end
        return have == need, have, need
    end
end
-- Bond points with the pet you care for, against the level's threshold.
function Eval.bond(d)
    local need = ns.Bond.LEVELS[d.level][1]
    local key = ns.Registry:MyPet()
    local e = key and ns.Registry:Life(key, ns.PlayerKey())
    local have = e and e.p or 0
    return have >= need, math.min(have, need), need
end
function Eval.nick(d, ctx)
    -- The holder named it themselves; an inherited name doesn't count.
    local key = ns.Registry:MyPet()
    local _, namer = ns.Registry:Nickname(key)
    local has = (key and namer == ns.PlayerKey()) and 1 or 0
    return has == 1, has, 1
end
-- Everything your adopted pet likes and dislikes found out (2026-11-10; the minor ones too since
-- 2026-11-12, char migration 2): every dislike seen happen (char.dislikes), the minor one counted
-- whether your bond has unlocked it or not, and the minor like unlocked (bond level 4). A pet with
-- none of these: nothing to judge.
function Eval.dislikes()
    local key = ns.Registry:MyPet()
    if not key then return false, 0, 1 end
    local P = ns.Personality
    local _, list = P:Dislikes(key, true)
    local like = P:Minor(key)
    local total = #list + (like and 1 or 0)
    if total == 0 then return nil end
    local found, have = ns.DB.char.dislikes[key] or {}, 0
    for _, id in ipairs(list) do if found[id] then have = have + 1 end end
    if like and P:MinorLike(key) then have = have + 1 end
    return have == total, have, total
end
-- Different easter eggs found (2026-11-10, creative review 2026-11-09).
function Eval.eggs(d)
    local have = 0
    for _, e in pairs(ns.DB.char.eggs) do if type(e) == "table" and (e.n or 0) > 0 then have = have + 1 end end
    return have >= d.n, math.min(have, d.n), d.n
end
-- Wishes come true (Wish.lua, 2026-11-11): the best run of days, and all of them.
function Eval.wishstreak(d)
    local have = ns.DB.char.wishes.best or 0
    return have >= d.n, math.min(have, d.n), d.n
end
function Eval.wishes(d)
    local have = ns.DB.char.wishes.n or 0
    return have >= d.n, math.min(have, d.n), d.n
end
-- Many pets (2026-11-22, 0.10.0): your own bond levels with every pet of yours, adopted or not.
local function OwnLevels()
    local g, me, out = ns.DB:Guild(), ns.PlayerKey(), {}
    for key, carers in pairs(g and g.life or {}) do
        local e = type(carers) == "table" and carers[me]
        if type(e) == "table" and type(e.p) == "number" then out[key] = ns.Bond:Level(e.p) end
    end
    return out
end
function Eval.herd(d)
    local have = 0
    for _, level in pairs(OwnLevels()) do if level >= d.level then have = have + 1 end end
    return have >= d.n, math.min(have, d.n), d.n
end
-- One family whole: the closest of the families with ns.AchFamily.MIN or more counting pets.
function Eval.wholefamily(d, ctx)
    local levels, fams = OwnLevels(), {}
    for sid in pairs(ctx and ctx.counting or Counting()) do -- (a character check's ctx has no collection)
        local key = ns.Pets:KeyOfSpecies(sid)
        local high = (levels[key] or 0) >= d.level
        for _, f in ipairs(ns.Scenes:Families(key)) do
            local a = fams[f] or { n = 0, total = 0 }
            fams[f] = a
            a.total = a.total + 1
            if high then a.n = a.n + 1 end
        end
    end
    local best
    for _, a in pairs(fams) do
        if a.total >= ns.AchFamily.MIN and (not best or a.n / a.total > best.n / best.total
            or (a.n / a.total == best.n / best.total and a.total < best.total)) then best = a end
    end
    if not best then return nil end
    return best.n >= best.total, best.n, best.total
end
local function Sum(t, fn)
    local n = 0
    for k, v in pairs(t or {}) do n = n + fn(k, v) end
    return n
end
function Eval.firsts(d)
    local have = Sum(ns.DB.char.firsts, function(_, bosses) return Sum(bosses, function() return 1 end) end)
    return have >= d.n, math.min(have, d.n), d.n
end
function Eval.playfriends(d)
    local friends = {}
    for _, list in pairs(ns.DB.char.playmates or {}) do
        for id in pairs(list) do friends[tostring(id):match("^(.-)\31") or id] = true end
    end
    local have = Sum(friends, function() return 1 end)
    return have >= d.n, math.min(have, d.n), d.n
end
function Eval.patsgiven(d)
    local have = Sum(ns.DB.char.patsGiven, function() return 1 end)
    return have >= d.n, math.min(have, d.n), d.n
end
function Eval.wishkinds(d)
    local have = Sum(ns.DB.char.wishes.kinds, function() return 1 end)
    return have >= d.n, math.min(have, d.n), d.n
end
function Eval.cuddledays(d)
    local have = ns.DB.char.cuddleDays or 0
    return have >= d.n, math.min(have, d.n), d.n
end
function Eval.turnusvakt(d)
    local t = ns.DB.char.turnusvakt
    local have = t and t.best or 0
    return have >= d.n, math.min(have, d.n), d.n
end
function Eval.treasures(d)
    local n, zones, all = ns.Treasure:Count()
    if d.zones then return zones >= all, zones, all end
    return n >= d.n, math.min(n, d.n), d.n
end
function Eval.activity(d)
    if not ns.Activity:Available(d.act) then return nil end
    local total, mine = ns.Activity:Count(d.act)
    local have = d.pet and mine or total
    return have >= d.n, math.min(have, d.n), d.n
end
local function Context()
    local ctx = { now = ns.Now(), owned = {}, have = 0, ownedCount = 0 }
    ctx.counting, ctx.total = Counting()
    for key in pairs(ns.Pets:Owned()) do
        local sid = ns.Pets:SpeciesOfKey(key)
        if sid and not ctx.owned[sid] then
            ctx.owned[sid] = true
            ctx.ownedCount = ctx.ownedCount + 1
            if ctx.counting[sid] then ctx.have = ctx.have + 1 end
        end
    end
    -- Counting pets someone in the guild cares for (one pet per member):
    -- species id -> who.
    ctx.cared, ctx.caredCount = {}, 0
    for key, owner in pairs(ns.Registry:Holders()) do
        local sid = ns.Pets:SpeciesOfKey(key)
        if sid and ctx.counting[sid] and not ctx.cared[sid] then
            ctx.cared[sid] = owner
            ctx.caredCount = ctx.caredCount + 1
        end
    end
    return ctx
end

-- done, have, need for one definition (nil: doesn't exist yet).
function Ach:Evaluate(d, ctx)
    local fn = Eval[d.kind]
    if not fn then return nil end
    return fn(d, ctx or Context())
end

-- The pets behind an achievement, for the page's tooltips. Returns a title,
-- a list of { text, done } sorted by name, and how many didn't fit; or nil
-- for kinds that aren't about particular pets.
--   family, all         the pets you're missing
--   guildfamily         every pet in the family, and who cares for it
--   guildall            the pets nobody cares for yet
local DETAILS_MAX = 12
function Ach:Details(d, ctx)
    ctx = ctx or Context()
    local items = {}
    local function Name(sid) return ns.Pets:NameOfKey(ns.Pets:KeyOfSpecies(sid)) end
    local title
    if d.kind == "family" or d.kind == "all" then
        title = T().tip_missing
        for sid, e in pairs(ctx.counting) do
            if (d.kind == "all" or HasTag(e, d.tag)) and not ctx.owned[sid] then
                items[#items + 1] = { text = Name(sid), done = false }
            end
        end
    elseif d.kind == "guildfamily" then
        for sid, e in pairs(ctx.counting) do
            if HasTag(e, d.tag) then
                local who = ctx.cared[sid]
                items[#items + 1] = { text = Name(sid) .. ": " .. (who or T().tip_no_home), done = who ~= nil }
            end
        end
    elseif d.kind == "guildall" then
        title = T().tip_no_home_title
        for sid in pairs(ctx.counting) do
            if not ctx.cared[sid] then items[#items + 1] = { text = Name(sid), done = false } end
        end
    else
        return nil
    end
    if #items == 0 then return nil end
    table.sort(items, function(x, y) return x.text < y.text end)
    local more = math.max(0, #items - DETAILS_MAX)
    for i = #items, DETAILS_MAX + 1, -1 do items[i] = nil end
    return title, items, more
end

function Ach:Progress(d, have, need)
    if d.kind == "bond" then return ns.Fill(T().points, { have = have, need = need }) end
    return ("%d/%d"):format(have, need)
end

------------------------------------------------------------------------------
-- Checking
------------------------------------------------------------------------------
------------------------------------------------------------------------------
-- Guild scope
------------------------------------------------------------------------------
local outgoing = {} -- ids we found and will broadcast

local function GuildName() return (GetGuildInfo("player")) end

local function GuildLine(ids)
    local names = {}
    for _, id in ipairs(ids) do names[#names + 1] = Ach:Link(id) end
    return ns.Fill(T().guild_earned, { guild = GuildName() or "?", list = ns.Join(names) })
end

local function Appeared(ids)
    if #ids == 0 then return end
    ns.Print(GuildLine(ids))
    if IsOfficer() then ns.Print(T().guild_hint) end
end

local function Broadcast()
    local g = ns.DB:Guild()
    if not g then outgoing = {}; return end
    local a, n = {}, 0
    for id in pairs(outgoing) do
        if g.ach[id] then a[id] = g.ach[id]; n = n + 1 end
    end
    outgoing = {}
    if n > 0 then ns.Comm:Send("ACH", { a = a }, "GUILD") end
end

-- (one burst of finds, one ACH; a peer that found them too likely says it first)
local queued = false
local function QueueBroadcast(id)
    outgoing[id] = true
    if queued then return end
    queued = true
    C_Timer.After(ns.Within(ns.Config.SYNC_DELAY), function()
        queued = false
        Broadcast()
    end)
end

-- A new achievement's record, per scope: quiet ones (first looks, a jump in
-- the collection) are marked so they're never announced. The guild's go out
-- to everyone (ACH).
local EARNED = {
    account = function(id, at, quiet) return { at = at, told = quiet and "quiet" or nil, ann = quiet and "quiet" or nil } end,
    guild = function(id, at, quiet)
        QueueBroadcast(id)
        return { at = at, q = quiet or nil }
    end,
}
EARNED.char = EARNED.account

-- Judge a scope's achievements. New ones go in `new`, unless quiet: a
-- definition seen for the first time (it may have been true for ages), or
-- quietAll. Returns how many were quiet.
-- Bond levels and nicknames come back from the guild after a reinstall or a
-- crash (the SYNC brings our bond and name a while after login): only one
-- reached here, this session, is news (code review 2026-11-10).
local HERE = { bond = true, nick = true }
local grew = {}

local function Run(scope, ctx, quietAll, new)
    local store, quiet = Store(scope), 0
    if not store then return 0 end
    for _, d in ipairs(ns.AchDefs) do
        if Scope(d) == scope then
            local done = Ach:Evaluate(d, ctx)
            if done ~= nil then
                local firstLook = not store.seen[d.id]
                store.seen[d.id] = true
                if done and not store.got[d.id] then
                    local q = firstLook or quietAll or (HERE[d.kind] and not grew[d.kind])
                    store.got[d.id] = EARNED[scope](d.id, ctx.now, q)
                    if q then quiet = quiet + 1 else new[#new + 1] = d.id end
                end
            end
        end
    end
    return quiet
end

-- Dates merge by the earliest, so a forged early one won for good: none
-- before the addon (BOND_EPOCH), and no share before the earning (code review
-- 2026-11-11, migration 11; no protocol bump: only forgeries fail these).
local function ValidGuildRecord(id, rec)
    return ns.Wire.AchId(id)
        and type(rec) == "table" and ns.Wire.Since(rec.at)
        and (rec.ann == nil or (ns.Wire.Time(rec.ann) and rec.ann >= rec.at))
        and (rec.q == nil or rec.q == true)
end
Ach.ValidGuildRecord = ValidGuildRecord

-- How many stored records have ids we don't know, and the greatest of them.
local function Unknown(ach)
    local n, top = 0, nil
    for id in pairs(ach) do
        if not defsById[id] then
            n = n + 1
            if not top or id > top then top = id end
        end
    end
    return n, top
end

-- Room for a record with this id we don't have yet: ours always; another
-- if there's room, or by pushing out the greatest unknown id if it's below
-- it (GUILD_UNKNOWN_MAX). Returns false when it stays out.
local function MakeRoom(ach, id)
    if defsById[id] then return true end
    local n, top = Unknown(ach)
    if n < LIMITS.GUILD_UNKNOWN_MAX then return true end
    if id > top then return false end
    ach[top] = nil
    return true
end

-- The same over a stored list (migration 12): the GUILD_UNKNOWN_MAX lowest unknown ids stay.
function Ach.TrimGuild(ach)
    local n, top = Unknown(ach)
    while n > LIMITS.GUILD_UNKNOWN_MAX do
        ach[top] = nil
        n, top = Unknown(ach)
    end
end

-- Merge guild records from a peer (ACH or SYNC). Returns true if anything
-- changed. Records new to us that aren't quiet get one line.
function Ach:MergeGuild(list)
    local g = ns.DB:Guild()
    if not g or type(list) ~= "table" then return false end
    local changed, behind, appeared = false, false, {}
    for id, rec in pairs(list) do
        if ValidGuildRecord(id, rec) and (g.ach[id] or MakeRoom(g.ach, id)) then
            outgoing[id] = nil -- someone said it for us
            local cur = g.ach[id]
            if not cur then
                g.ach[id] = { at = rec.at, ann = rec.ann, q = rec.q }
                changed = true
                if defsById[id] and not rec.q then appeared[#appeared + 1] = id end
            else
                if rec.at < cur.at then cur.at = rec.at; changed = true end
                if rec.ann and (cur.ann == nil or rec.ann < cur.ann) then cur.ann = rec.ann; changed = true end
                -- The sender has a later date, or no share we know of: they're behind.
                if cur.at < rec.at or (cur.ann and (rec.ann == nil or cur.ann < rec.ann)) then behind = true end
            end
        end
    end
    table.sort(appeared)
    Appeared(appeared)
    if changed then ns.Bus:Fire("ACH") end
    return changed, behind
end

-- For the sync (its row in Sync.TABLES): every guild record (including ids from newer versions).
function Ach:GuildRecords()
    local g = ns.DB:Guild()
    return g and g.ach or {}
end

local summarized -- the "you already have N" line, once per session
local learned = 0 -- NEW_PET_ADDED events since the last account check
local learnedWaited = false -- some of them had no pet to show at the last check

-- which: "account", "char", "guild", or nil for all.
function Ach:Check(reason, which)
    -- Character achievements (bond, nickname, activities) read their own
    -- data: the full context (the collection, every holder) isn't needed.
    local ctx = which == "char" and { now = ns.Now() } or Context()
    local new, quiet = {}, 0
    if which == nil or which == "account" then
        -- No pets at all: the journal isn't ready (or truly empty). Either
        -- way there's nothing to judge, and marking definitions as seen now
        -- would turn the real collection into a flood of "new" ones later.
        if ctx.ownedCount > 0 then
            local acc = Store("account")
            local jump = acc.owned ~= nil and ctx.ownedCount > acc.owned + learned
            quiet = quiet + Run("account", ctx, jump, new)
            -- Only the pets the collection shows count off: one learned before the journal
            -- lists it still explains the growth at the next check (code review 2026-11-10).
            local growth = math.max(0, ctx.ownedCount - (acc.owned or ctx.ownedCount))
            -- What's left over waits one more check, no longer: a second copy of a species
            -- adds to learned but never to the count, and must not explain a later jump.
            local left = math.max(0, learned - growth)
            if left > 0 and learnedWaited then left = 0 end
            learnedWaited = left > 0
            acc.owned, learned = ctx.ownedCount, left
        end
    end
    if which == nil or which == "char" then
        quiet = quiet + Run("char", ctx, false, new)
    end
    local newGuild = {}
    if which == nil or which == "guild" then
        Run("guild", ctx, false, newGuild)
        Appeared(newGuild)
    end
    ns.Log("Ach", "check (%s): %d new, %d quiet, %d guild", tostring(reason), #new, quiet, #newGuild)
    if quiet > 0 and not summarized then
        summarized = true
        ns.Print(ns.Fill(T().already, { n = self:Count() }))
    end
    if #new > 0 then self:Notify(new) end
    if #new > 0 or quiet > 0 or #newGuild > 0 then ns.Bus:Fire("ACH") end
end

-- How many achievements this character has (account + char).
function Ach:Count()
    local n = 0
    for _, d in ipairs(ns.AchDefs) do
        if Scope(d) ~= "guild" and Store(Scope(d)).got[d.id] then n = n + 1 end
    end
    return n
end

function Ach:Got(id)
    local d = defsById[id]
    if not d then return nil end
    local store = Store(Scope(d))
    return store and store.got[id]
end

------------------------------------------------------------------------------
-- Notices (addon channel) and sharing (guild chat, on request)
------------------------------------------------------------------------------
local function Links(ids)
    local names = {}
    for _, id in ipairs(ids) do names[#names + 1] = Ach:Link(id) end
    return names
end

local function EarnedLine(who, ids)
    local names = Links(ids)
    if #names == 1 then return ns.Fill(T().earned_one, { player = who, name = names[1] }) end
    local last = table.remove(names)
    return ns.Fill(T().earned_many, { player = who, list = table.concat(names, ns.L["list.sep"]), last = last })
end

-- The hint after one's own achievement, only its first few times (review 2026-11-19: on the tenth it was noise).
Ach.SHARE_HINTS = 3
function Ach:Notify(ids)
    ns.Print(EarnedLine(ns.PlayerKey(), ids))
    local char = ns.DB.char
    if (char.shareHints or 0) < Ach.SHARE_HINTS then
        char.shareHints = (char.shareHints or 0) + 1
        ns.Print(T().share_hint)
    end
    local told
    if not ns.DB.char.achNotify then
        told = "off"
    elseif not IsInGuild() then
        told = "none"
    else
        ns.Comm:Send("ACH_EARNED", { a = ids }, "GUILD")
        told = ns.Now()
    end
    ns.Story:Achievements(ids) -- (in the story of the pet out now)
    for _, id in ipairs(ids) do
        local g = self:Got(id)
        if g then g.told = told end
    end
end

-- Others' achievements we've told about, so one isn't told twice: a crash
-- loses the earner's record of it, and they earn it again (code review
-- 2026-11-10). Each is earned once, so the oldest go past Config.ACH_HEARD_MAX.
local function Heard(sender, id)
    local heard = ns.DB.global.achHeard
    local k = sender .. "\31" .. id
    if heard[k] then return true end
    heard[k] = ns.Now()
    local n, oldest, at = 0, nil, nil
    for key, t in pairs(heard) do
        n = n + 1
        if not at or t < at then oldest, at = key, t end
    end
    if n > ns.Config.ACH_HEARD_MAX then heard[oldest] = nil end
    return false
end

local function OnEarned(msg, sender, channel)
    local ids = {}
    for i = 1, math.min(#msg.a, ns.Config.ACH_NOTICE_MAX) do
        local id = msg.a[i]
        -- Unknown ids come from newer versions: skip them, show the rest.
        if type(id) == "string" and defsById[id] and not Heard(sender, id) then ids[#ids + 1] = id end
    end
    -- (still marked heard: turned on again, an old one isn't told then)
    if #ids == 0 or not ns.Settings:On("achOthers") then return end
    ns.Print(EarnedLine(sender, ids))
end

-- The guild chat line for an achievement: its flavor, with placeholders.
function Ach:ShareLine(id, ctx)
    local t = ns.AchTexts[id] or {}
    local d = defsById[id]
    local progress = ""
    if d then
        local done, have, need = self:Evaluate(d, ctx)
        if done ~= nil then progress = self:Progress(d, have, need) end
    end
    local values = { player = ns.PlayerKey(), name = self:Link(id), progress = progress, guild = GuildName() or "" }
    local key = ns.Registry:MyPet()
    if key then
        values.species = ns.Pets:NameOfKey(key)
        values.nick = ns.Registry:Nickname(key)
        values.pet = values.nick or values.species
    end
    -- The first line whose placeholders all have a value.
    for _, line in ipairs({ t.flavor or false, t.plain or false, T().share }) do
        if line then
            local missing = false
            local text = line:gsub("{(%a+)}", function(k)
                if values[k] ~= nil then return values[k] end
                -- Unknown placeholders stay, so typos show.
                if k == "pet" or k == "species" or k == "nick" then missing = true end
            end)
            if not missing then return text end
        end
    end
end

-- Can this player share this achievement now?
function Ach:Shareable(id)
    local d, g = defsById[id], self:Got(id)
    if not (d and g) or g.ann ~= nil then return false end
    return Scope(d) ~= "guild" or IsOfficer()
end

-- Post every earned, unshared achievement (or just `only`) to guild chat, at most SHARE_MAX a click (review
-- 2026-11-19: a first share could be 20 lines at once, past the server's chat flood limit; the rest wait for the
-- next click). Only from a keypress or click (/dp prestasjoner del, the page's Del button):
-- Forever blocks guild chat from anything else.
Ach.SHARE_MAX = 5
function Ach:Share(only)
    if not IsInGuild() then return ns.Print(T().not_in_guild) end
    local ctx, n, guild, more = Context(), 0, {}, 0
    for _, d in ipairs(ns.AchDefs) do
        if (only == nil or only == d.id) and self:Shareable(d.id) and n >= Ach.SHARE_MAX then
            more = more + 1
        elseif (only == nil or only == d.id) and self:Shareable(d.id) then
            local g = self:Got(d.id)
            SendChatMessage(self:ShareLine(d.id, ctx), "GUILD")
            g.ann = ctx.now
            n = n + 1
            if Scope(d) == "guild" then guild[d.id] = g end
        end
    end
    -- Other officers' clients stop offering it.
    if next(guild) then ns.Comm:Send("ACH", { a = guild }, "GUILD") end
    if n == 0 then ns.Print(T().none_to_share) else ns.Bus:Fire("ACH") end
    if more > 0 then ns.Print(ns.Fill(T().share_more, { n = more })) end
end

-- quiet: from the settings page, whose checkbox already shows it.
function Ach:SetNotify(on, quiet)
    ns.DB.char.achNotify = on
    if quiet then return end
    ns.Print(on and T().notify_on or T().notify_off)
end

-- Every achievement that exists or was earned, in Defs.lua order:
-- { id, def, got, have, need } (have/need nil when it no longer exists).
-- Guild ones only while in a guild. Also returns the context, for Details.
function Ach:Rows(ctx)
    ctx = ctx or Context()
    local rows, inGuild = {}, ns.DB:Guild() ~= nil
    for _, d in ipairs(ns.AchDefs) do
        if Scope(d) ~= "guild" or inGuild then
            local done, have, need = self:Evaluate(d, ctx)
            local g = self:Got(d.id)
            if (done ~= nil or g) and (g or not d.secret) then -- (a secret one only once earned)
                rows[#rows + 1] = { id = d.id, def = d, got = g, have = have, need = need }
            end
        end
    end
    return rows, ctx
end

-- What a row shows on the right: the date earned, or the progress.
function Ach:RowInfo(row)
    if row.got then return ns.Date(row.got.at) end
    return self:Progress(row.def, row.have, row.need)
end

-- /dp prestasjoner: the same list as the panel, in chat.
function Ach:List(all)
    -- The count and the ones not shared yet; every one with `all` (review 2026-11-19: 49 lines in chat, the
    -- page shows them better).
    local rows, got = self:Rows(), 0
    local lines = {}
    for _, row in ipairs(rows) do
        if row.got then
            got = got + 1
            if all or self:Shareable(row.id) then
                lines[#lines + 1] = ("  |cff40ff40%s|r %s%s"):format(self:Link(row.id), self:RowInfo(row),
                    self:Shareable(row.id) and " *" or "")
            end
        elseif all then
            lines[#lines + 1] = ("  |cff909090%s|r %s"):format(self:Link(row.id), self:RowInfo(row))
        end
    end
    ns.Print(ns.Fill(T().list_header, { n = got, total = #rows }))
    for _, line in ipairs(lines) do ns.Print(line) end
    if not all then ns.Print(#lines > 0 and T().list_unshared or T().list_page) end
end

-- Ask the activity engine to watch what our activity achievements count;
-- they're checked again when one happens.
local counted = {} -- activities some achievement counts
function Ach:WatchActivities()
    local any = false
    for _, d in ipairs(ns.AchDefs) do
        if d.kind == "activity" then
            any = true
            counted[d.act] = true
            ns.Activity:Want(d.act, Ach)
        end
    end
    if any and not self.watching then
        self.watching = true
        ns.Bus:On("ACTIVITY", function(id)
            if counted[id] then Ach:CheckCharSoon("activity") end
        end)
    end
end

-- One character check for a burst: an activity and the bond points it gave
-- arrive together (ACTIVITY, then BOND), and one check covers both.
Ach.CheckCharSoon = ns.Debounce(0, function(_, reason) Ach:Check(reason, "char") end)

function Ach:Init()
    ns.Comm:Register("ACH_EARNED", OnEarned, "GUILD", { a = "table" })
    self:WatchActivities()
    -- A batch of pets can arrive at once; one check covers them all.
    local checkLearned = ns.Debounce(1, function() Ach:Check("NEW_PET_ADDED", "account") end)
    ns.Events:On("NEW_PET_ADDED", Ach, function()
        learned = learned + 1
        checkLearned()
    end)
    -- (soon: an adoption fires ADOPTED right after its MY_RECORD, and that's a real moment)
    ns.Bus:On("MY_RECORD", function() Ach:CheckCharSoon("MY_RECORD") end)
    -- Adopting a pet you already have a bond with, reaching a loyalty level that way: news
    -- (the user, 2026-11-10).
    ns.Bus:On("ADOPTED", function() grew.bond = true end)
    ns.Bus:On("BOND_LEVEL", function(key) if key == ns.Registry:MyPet() then grew.bond = true end end)
    ns.Bus:On("BOND", function() Ach:CheckCharSoon("BOND") end)
    ns.Bus:On("DISLIKE_FOUND", function() Ach:Check("DISLIKE_FOUND", "char") end)
    ns.Bus:On("EGG_FOUND", function() Ach:Check("EGG_FOUND", "char") end)
    ns.Bus:On("TREASURE", function() Ach:Check("TREASURE", "char") end)
    ns.Bus:On("WISH_DONE", function() Ach:Check("WISH_DONE", "char") end)
    -- (2026-11-22: a pat given, Bonds:Pat; a day's visit, Turnusvakt's run: Turnus.lua)
    ns.Bus:On("PAT_GIVEN", function() Ach:CheckCharSoon("PAT_GIVEN") end)
    ns.Bus:On("CUDDLED", function() Ach:CheckCharSoon("CUDDLED") end)
    ns.Bus:On("ACTIVITY", function(id) if id == "day" then Ach:CheckCharSoon("day") end end)
    ns.Bus:On("MY_NAME", function()
        grew.nick = true
        Ach:Check("MY_NAME", "char")
    end)

    ns.Comm:Register("ACH", function(msg)
        local _, behind = Ach:MergeGuild(msg.a)
        -- Nobody else would correct them: their ACH "said it for us".
        if behind then ns.Sync:Nudge() end
    end, "GUILD", { a = "table" })
    -- The registry changes in bursts (a SYNC merges many records): check
    -- the guild ones once it settles. Not for bonds only (REGISTRY with keys): the guild ones count who
    -- holds what, and a guildmate's bond line came about once a minute in a busy guild, each a walk of the
    -- whole collection (the performance review, 2026-11-14).
    local guildSoon = ns.Debounce(GUILD_DEBOUNCE, function() Ach:Check("REGISTRY", "guild") end)
    ns.Bus:On("REGISTRY", function(keys) if keys == nil then guildSoon() end end)
end

ns.Start("loaded", function() Ach:Init() end)
ns.Start("settled", function() Ach:Check("login") end)
