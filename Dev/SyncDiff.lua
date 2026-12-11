---@class Dyreparken
local ns = select(2, ...)

-- What a SYNC that still leaves us apart differs in (2026-12-11, the user, from the log: Shiva Azeri's client sent a
-- whole SYNC at every login in the guild, 63 parts an evening, and "still differs the same way" said nothing of
-- where). Development only (Dev/: never in a release), and only while the debug log is on: Sync.tap hands us each
-- part before its merge (a merge may change what it takes: CleanLoyal drops a bad lp from the very entry), and the
-- two digests at the SYNC's end when they differ. We then list the entries by their digest lines, theirs (from the
-- parts) against ours (after the merge), and log the ones only one side has, with why we'd not take theirs when we
-- can tell. Once per sender and pair of digests a session; at most SyncDiff.MAX lines each way.
---@class Dyreparken.SyncDiff
local SD = {}
ns.SyncDiff = SD

SD.MAX = 12

local parts = {} -- sender -> the parts of their SYNC on its way, copied
local told = {}  -- sender -> "theirs/mine" logged already

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = Copy(x) end
    return out
end

-- id (store, key, author) -> its digest line, for a set of tables by wire key. Each entry through pcall: a peer's
-- may be junk the digest can't read (that's a reason itself).
local function Lines(tables, fine, why)
    local out = {}
    for _, row in ipairs(ns.Sync.TABLES) do
        local t = tables[row.wire]
        local digest = fine and row.fine or row.digest
        local function Add(id, entry, ...)
            local okLine, line = pcall(digest, ...)
            out[id] = okLine and line or "(unreadable)"
            if why then why[id] = why[id] or SD.Why(row, entry, ...) end
        end
        if type(t) == "table" then
            for k, v in pairs(t) do
                if row.nested then
                    if type(v) == "table" then
                        for author, e in pairs(v) do Add(row.wire .. " " .. tostring(k) .. " " .. tostring(author), e, k, author, e) end
                    end
                else
                    Add(row.wire .. " " .. tostring(k), v, k, v)
                end
            end
        end
    end
    return out
end

-- Why we wouldn't keep a peer's entry, when we can tell; nil: a merge would weigh it (ours newer, or held).
function SD.Why(row, entry, ...)
    local okValid, valid = pcall(row.valid, ...)
    if not okValid or not valid then return "invalid" end
    local author = select(row.nested and 2 or 1, ...)
    if ns.Guild:IsMember(author) == false then return "not a member" end
    if row.wire == "b" and type(entry) == "table" and entry.lp ~= nil then
        local e = Copy(entry)
        ns.Registry.CleanLoyal(e)
        if e.lp == nil then return "lp " .. tostring(entry.lp) .. " dropped (CleanLoyal)" end
    end
    return nil
end

local function Show(line) return (tostring(line):gsub("\31", " ")) end

local function Diff(sender, fine)
    local theirs, why = {}, {}
    for _, msg in ipairs(parts[sender] or {}) do
        for id, line in pairs(Lines(msg, fine, why)) do theirs[id] = line end
    end
    local ours = {}
    for _, row in ipairs(ns.Sync.TABLES) do ours[row.wire] = row.source() end
    ours = Lines(ours, fine)
    local onlyTheirs, onlyOurs = {}, {}
    for id, line in pairs(theirs) do
        if ours[id] == nil then
            onlyTheirs[#onlyTheirs + 1] = id .. ": " .. Show(line) .. (why[id] and " [" .. why[id] .. "]" or "")
        elseif ours[id] ~= line then
            onlyTheirs[#onlyTheirs + 1] = id .. ": theirs " .. Show(line) .. ", ours " .. Show(ours[id])
                .. (why[id] and " [" .. why[id] .. "]" or "")
        end
    end
    for id, line in pairs(ours) do
        if theirs[id] == nil then onlyOurs[#onlyOurs + 1] = id .. ": " .. Show(line) end
    end
    table.sort(onlyTheirs); table.sort(onlyOurs)
    return onlyTheirs, onlyOurs
end
SD.Diff = Diff

local function List(sender, what, list)
    for i, s in ipairs(list) do
        if i > SD.MAX then
            ns.Log("Sync", "diff %s: ... and %d more %s", sender, #list - SD.MAX, what)
            break
        end
        ns.Log("Sync", "diff %s: %s %s", sender, what, s)
    end
end

function SD.Tap(what, sender, a, b, fine)
    if not ns.Debug.enabled then parts[sender] = nil; return end
    if what == "part" then
        local i = tonumber(a.i)
        if not i or i <= 1 or not parts[sender] then parts[sender] = {} end
        local list = parts[sender]
        list[#list + 1] = Copy(a)
        return
    end
    -- "apart": a, b = their digest, ours
    local pair = tostring(a) .. "/" .. tostring(b)
    if told[sender] ~= pair then
        told[sender] = pair
        local onlyTheirs, onlyOurs = Diff(sender, fine)
        ns.Log("Sync", "diff %s (%s digest): %d of theirs we don't keep as they do, %d of ours they lack",
            sender, fine and "fine" or "coarse", #onlyTheirs, #onlyOurs)
        List(sender, "theirs", onlyTheirs)
        List(sender, "ours", onlyOurs)
    end
    parts[sender] = nil
end

ns.Sync.tap = SD.Tap
