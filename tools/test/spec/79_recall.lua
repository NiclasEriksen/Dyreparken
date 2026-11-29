-- Remembering (Menagerie/Recall.lua, the review of 2026-11-28 C9): once a week a pet of yours recalls a moment from
-- its story with you, at its day's first visit.
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no
    local PANDA = "s:5159"

    -- (the lines in Locale/nb.lua out of the way: only the test's own; before the first look, ns.Variants caches)
    local function Clear(ns)
        local gone = {}
        for k in pairs(ns.Strings) do if k:find("^recall%.") then gone[#gone + 1] = k end end
        for _, k in ipairs(gone) do ns.Strings[k] = nil end
    end
    local function Lines(ola)
        local L = ola.ns.L
        Clear(ola.ns)
        L["recall.first.place.1"] = "{pet} husker {what}. Det er {n} dager siden."
        L["recall.first.boss.1"] = "{pet} husker {what} ({n})."
    end
    local function Setup()
        local w, ola = H.Setup{ ola = { 5159 } }
        ola:Slash("adopter panda"); w:Run(5)
        Lines(ola)
        return w, ola
    end
    local function Day(w, ola, days)
        w:SkipDays(days or 1); ola:Reload(); Lines(ola); w:Settle("day"); w:Run(30)
    end
    local function Recalls(ola) return ola:CountPrinted("husker") end

    test("a week on, a moment at least a week old; not again for a week, and not the same one twice running", function()
        local w, ola = Setup()
        ola:Summon(5159)
        ola.ns.Story:Mine(PANDA, "first.place", "Westfall")
        Day(w, ola, 3)
        eq(Recalls(ola), 0, "too fresh")
        Day(w, ola, 5)
        eq(Recalls(ola), 1, "eight days old")
        ok(ola:Printed("Panda Cub husker Westfall. Det er 8 dager siden.", true))
        ola.ns.Story:Mine(PANDA, "first.boss", "Hogger")
        Day(w, ola, 1)
        eq(Recalls(ola), 1, "once a week")
        Day(w, ola, 7)
        eq(Recalls(ola), 2)
        ok(ola:Printed("Panda Cub husker Hogger (", true), "the other one, the last one not twice running")
    end)

    test("someone else's moments aren't yours to recall; nothing to recall, the week waits", function()
        local w, ola = Setup()
        ola:Summon(5159)
        local g = ola.ns.DB:Guild()
        table.insert(g.story[PANDA].e, 1, { t = ola.ns.Now() - 20 * 86400, k = "first.place", w = "Kari Berg", v = "Durotar" })
        Day(w, ola, 8)
        eq(Recalls(ola), 0)
        ola.ns.Story:Mine(PANDA, "first.place", "Westfall")
        Day(w, ola, 8)
        eq(Recalls(ola), 1, "the first visit with one")
    end)

    test("a playdate's friend and a bond level by name; behind a line on its way, it waits its turn", function()
        local w, ola = H.Setup{ ola = { 5159, 40 } }
        ola:Slash("adopter panda"); w:Run(5)
        local function Lines2()
            local L = ola.ns.L
            Clear(ola.ns)
            L["recall.first.play.1"] = "{pet} husker {friend} hos {owner}."
            L["recall.level.1"] = "{pet} husker da dere ble {level}."
        end
        ola:Summon(5159)
        local g = ola.ns.DB:Guild()
        local t = ola.ns.Now() - 10 * 86400
        g.story[PANDA].e = {
            { t = t, k = "first.play", w = "Ola Nord", v = "Kari Berg\31s:40" },
            { t = t, k = "first.play", w = "Ola Nord", v = "Kari Berg\31s:999999" }, -- (a pet we can't name: skipped)
            { t = t, k = "level", w = "Ola Nord", v = 5 },
        }
        local said = {}
        for _ = 1, 2 do
            w:SkipDays(7); ola:Reload(); Lines2()
            w:Settle("day"); w:Run(60)
            for _, l in ipairs(ola.printed) do
                if l:find("husker", 1, true) then said[l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")] = true end
            end
        end
        local n = 0
        for _ in pairs(said) do n = n + 1 end
        eq(n, 2, "both, a week apart")
        ok(ola:Printed("husker da dere ble " .. ola.ns.Bond.LEVELS[5][2], true))
        ok(ola:Printed("husker " .. ola.ns.Pets:NameOfKey("s:40") .. " hos Kari Berg", true))
        ola.ns.DB.char.recall = nil
        ola.ns.Moments:Say({ text = "busy", key = PANDA, why = "test", delay = "egg" })
        ola.ns.Recall:Visit(PANDA)
        ok(ola:Log("recall waits its turn")[1], "behind a line on its way")
    end)
end
