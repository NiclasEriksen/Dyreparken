---@class Dyreparken
local ns = select(2, ...)

-- Which lockdown holds our addon messages back (2026-12-12, the user: "Yes, add them"). In Blackrock Spire the
-- server answered SendAddonMessage with 11 (AddOnMessageLockdown) for 25-40 s and more while we were out of
-- combat; when it applies is undocumented (docs/FOREVER_API.md, Addon messages). Development only: Comm.tap
-- (a release leaves it nil) calls here when a chunk first meets a lockdown, when it goes after one, and when it's
-- given up; each logs the client's own answers then: the chat lockdown, every AddOnRestrictionType's state, a
-- boss encounter, the instance, and who in the group is in combat. Nothing is read unless debug is on.
---@class Dyreparken.Lockdown
local LD = {}
ns.Lockdown = LD

local function Call(t, name, ...)
    local fn = t and t[name]
    if type(fn) ~= "function" then return "n/a" end
    local ok, a, b = pcall(fn, ...)
    if not ok then return "error" end
    if b ~= nil then return tostring(ns.Plain(a)) .. "/" .. tostring(ns.Plain(b)) end
    return tostring(ns.Plain(a))
end

-- Every restriction type the client names, with its state (Enum.AddOnRestrictionState: 0 inactive, 1 activating,
-- 2 active), by name in order of value.
function LD.Restrictions()
    local types = rawget(Enum, "AddOnRestrictionType")
    local RA = rawget(_G, "C_RestrictedActions")
    if not types or not RA then return "n/a" end
    local list = {}
    for name, v in pairs(types) do list[#list + 1] = { name, v } end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    local out = {}
    for _, e in ipairs(list) do
        out[#out + 1] = e[1] .. "=" .. Call(RA, "GetAddOnRestrictionState", e[2])
    end
    return table.concat(out, " ")
end

-- Group members in combat, by unit (secret answers count as unknown, "?").
function LD.GroupCombat()
    local n = GetNumGroupMembers() or 0
    if n == 0 then return "no group" end
    local raid, out = IsInRaid(), {}
    for i = 1, raid and n or n - 1 do
        local unit = (raid and "raid" or "party") .. i
        local v = ns.Plain(UnitAffectingCombat(unit))
        if v == nil then out[#out + 1] = unit .. "?" elseif v then out[#out + 1] = unit end
    end
    return #out > 0 and table.concat(out, ",") or "none"
end

function LD.State()
    local inst, kind = IsInInstance()
    return ("chat lockdown %s, outgoing restricted %s; restrictions %s; encounter %s; instance %s %s; us in combat %s; group in combat %s")
        :format(Call(C_ChatInfo, "InChatMessagingLockdown"), Call(C_ChatInfo, "AreOutgoingAddonChatMessagesRestricted"),
            LD.Restrictions(), Call(rawget(_G, "C_InstanceEncounter"), "IsEncounterInProgress"),
            tostring(ns.Plain(inst)), tostring(ns.Plain(kind)), tostring(ns.Plain(UnitAffectingCombat("player"))),
            LD.GroupCombat())
end

function LD.Tap(what, kind, channel, seconds)
    if not ns.Debug.enabled then return end
    ns.Log("Comm", "%s: %s on %s after %d s; %s", what, tostring(kind), tostring(channel), seconds or 0, LD.State())
end

ns.Comm.tap = LD.Tap
