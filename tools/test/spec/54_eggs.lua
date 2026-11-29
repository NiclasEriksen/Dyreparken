-- Easter eggs of 2026-11-13 (the user's ideas, Menagerie/Quirks.lua): Hakkebakkeloven (a playdate between a
-- hunter and its prey), Bastians runde (22:00), Gjensynsglede (back with a pet after days apart).
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no
    local PANDA = "s:5159"

    -- Ola's Panda Cub, adopted and out, as the family asked; Kari's Bombay Cat (40) a cat, the
    -- 46 a rodent, 72 a plant. The dice say yes and pick the first line.
    local function Setup(family, traits)
        local w, ola = H.Setup{ ola = { 5159 } }
        w:AddMember("Kari Berg", 0); ola.ns.Guild:Refresh(true); w:Run(1)
        ola:Companions{ [5159] = { a = true, t = { family } }, [40] = { a = true, t = { "cat" } },
            [46] = { a = true, t = { "rodent" } }, [72] = { a = true, t = { "plant" } } }
        ola:Traits(traits or { "glupsk", "rampete" })
        ola:Slash("adopter panda"); w:Run(5)
        ola:Dice(0)
        ola:QuirksNow()
        return w, ola
    end

    local function Play(ola, theirs, who)
        local P = ola.ns.Playdate
        P.Near = function() return true end -- (range has its own test, 28_multibond)
        P:Heard(who or "Kari Berg", theirs)
        ola.world:RunTimers()
    end

    test("hakkebakke: a hunter and its prey at a playdate keep the forest's law, by which side yours is on", function()
        local w, ola = Setup("cat")
        Play(ola, "s:72")
        no(ola:Printed("Hakkebakke", true), "a plant: nobody's prey")
        Play(ola, "s:46", "Per Hansen")
        no(ola:Printed("Hakkebakke", true), "not a guildmate")
        w:AddMember("Per Hansen", 0); ola.ns.Guild:Refresh(true); w:Run(1)
        Play(ola, "s:46", "Per Hansen")
        ok(ola:Printed("Panda Cub ser lenge på", true), "the cat and the rodent: yours is the hunter")
        ok(ola:Printed("husker Hakkebakkeloven", true))
        Play(ola, "s:46", "Per Hansen")
        eq(ola:CountPrinted("Hakkebakkeloven"), 1, "once a day")
        -- The other side: a rabbit meets a cat.
        local w2, kari = Setup("rabbit")
        Play(kari, "s:40")
        ok(kari:Printed("alle dyrene i skogen skal jo være venner", true), "yours is the prey")
        -- A Venneflokk beams either way; a Røverdyr licks its lips, as the hunter only.
        local w3, per = Setup("rabbit", { "venneflokk", "glupsk" })
        Play(per, "s:40")
        ok(per:Printed("Alle dyrene i skogen skal være venner!", true))
        local w4, liv = Setup("cat", { "roverdyr", "glupsk" })
        Play(liv, "s:46", "Kari Berg")
        ok(liv:Printed("slikker seg rundt munnen", true))
        local w5, bo = Setup("rabbit", { "roverdyr", "glupsk" })
        Play(bo, "s:40")
        no(bo:Printed("slikker seg", true)); ok(bo:Printed("skal jo være venner", true), "a Røverdyr rabbit is still prey")
        for f, list in pairs(ola.ns.Quirks.PREY) do
            no(f == list[1], f .. " doesn't hunt its own")
        end
    end)

    test("bastian: at ten in the evening an Ordensdyr says all is well, a Røverdyr that the robbers are out; others nothing", function()
        local w, ola = Setup("cat", { "ordensdyr", "glupsk" })
        w:SetDate(2027, 3, 2, 21, 59)
        ola.ns.Activity:Emit("herb")
        no(ola:Printed("Klokken er ti", true), "not before ten")
        w:SetDate(2027, 3, 2, 22, 5)
        ola.ns.Activity:Emit("herb")
        w:RunTimers()
        ok(ola:Printed("alt er vel i Kardemomme by!", true))
        ola.ns.Activity:Emit("herb"); w:RunTimers()
        eq(ola:CountPrinted("Klokken er ti"), 1, "once a day")
        local w2, kari = Setup("cat", { "roverdyr", "glupsk" })
        w2:SetDate(2027, 3, 2, 22, 14)
        kari.ns.Activity:Emit("herb"); w2:RunTimers()
        ok(kari:Printed("Kasper, Jesper og Jonatan", true))
        local w3, per = Setup("cat", { "roverdyr", "glupsk" })
        w3:SetDate(2027, 3, 2, 22, 15)
        per.ns.Activity:Emit("herb"); w3:RunTimers()
        no(per:Printed("Klokken er ti", true), "a quarter past: too late")
        local w4, liv = Setup("cat")
        w4:SetDate(2027, 3, 2, 22, 0)
        liv.ns.Activity:Emit("herb"); w4:RunTimers()
        no(liv:Printed("Klokken er ti", true), "neither: nothing")
        -- A share of days: lost at the window's first activity, the rest of it has no new roll (review 2026-11-19).
        local w5, bo = Setup("cat", { "ordensdyr", "glupsk" })
        w5:SetDate(2027, 3, 2, 22, 1)
        bo:Dice(0.9)
        bo.ns.Activity:Emit("herb"); w5:RunTimers()
        bo:Dice(0)
        for m = 2, 12 do w5:SetDate(2027, 3, 2, 22, m); bo.ns.Activity:Emit("herb"); w5:RunTimers() end
        no(bo:Printed("Klokken er ti", true), "the day's roll was lost")
        w5:SetDate(2027, 3, 3, 22, 3)
        bo.ns.Activity:Emit("herb"); w5:RunTimers()
        ok(bo:Printed("Klokken er ti", true), "the next day's won")
    end)

    test("gjensyn: back with a pet after three days apart or more, by a chance, it greets you by its nature", function()
        local function Away(traits, days, roll)
            local w, ola = Setup("cat", traits)
            local cheers = 0
            ola.ns.Moves.Cheer = function() cheers = cheers + 1 end
            ola.ns.Activity:Emit("herb"); w:RunTimers() -- (the day's visit)
            w:SkipDays(days)
            ola:Dice(roll or 0)
            ola.ns.Activity:Emit("herb"); w:RunTimers()
            return ola, cheers
        end
        local ola, cheers = Away(nil, 2)
        no(ola:Printed("dager er lenge", true), "two days: not yet")
        eq(cheers, 0)
        ola, cheers = Away(nil, 3)
        ok(ola:Printed("Panda Cub kommer løpende! 3 dager er lenge å være borte.", true))
        eq(cheers, 1, "a cheer on its card and the pet frame")
        eq(ola.ns.Activity:Apart(PANDA), nil, "asked once: the calendar's second run doesn't roll again")
        ola = Away(nil, 5, 0.4)
        no(ola:Printed("dager er lenge", true), "the dice said no")
        ola, cheers = Away({ "trofast", "latsabb" }, 4)
        ok(ola:Printed("har ventet på deg hver eneste dag", true), "its first trait in the egg's list")
        ola, cheers = Away({ "latsabb", "glupsk" }, 4)
        ok(ola:Printed("Å, var du borte?", true))
        eq(cheers, 0, "a Latsabb doesn't jump for it")
    end)

    test("gjensyn, two weeks apart with a pet at level 3 or more: always, with lines of its own", function()
        local function Away(days, points, roll, traits)
            local w, ola = Setup("cat", traits)
            ola.ns.Recall.Visit = function() end -- (its "{n} dager" would answer for gjensyn's)
            ola:SetBond(PANDA, points)
            ola.ns.Activity:Emit("herb"); w:RunTimers()
            w:SkipDays(days)
            ola:Dice(roll)
            ola.ns.Activity:Emit("herb"); w:RunTimers()
            return ola
        end
        local LV3 = 600
        local ola = Away(14, LV3, 0.9)
        eq(select(2, ola.ns.Bond:Own(PANDA)) >= 3, true)
        ok(ola:PrintedLine("egg.gjensyn.lenge", { pet = "Panda Cub", n = 14 }), "certain: the dice said no")
        ola = Away(13, LV3, 0.9)
        no(ola:Printed("dager", true), "13 days: the usual chance, and the dice said no")
        ola = Away(20, 50, 0.9)
        no(ola:Printed("dager", true), "level 1: the usual chance")
        ola = Away(20, LV3, 0.9, { "latsabb", "glupsk" })
        ok(ola:Printed("Å, var du borte?", true), "a Latsabb barely looks up, however long")
    end)

    test("bytte: you swap one of your pets for another in a session, both at level 2+: the new one greets the old", function()
        local w, ola = H.Setup{ ola = { 5159, 46 } }
        ola:Slash("adopter panda"); w:Run(5)
        local ns = ola.ns
        ola:SetBond(PANDA, 300); ola:SetBond("s:46", 300)
        ola:QuirksNow()
        local function Out(sid) ola:Summon(sid); ns.Activity:CheckDay(); w:RunTimers() end
        Out(5159)
        ola:Dice(0)
        Out(46)
        ok(ola:PrintedLine("egg.bytte", { pet = "White Kitten", old = "Panda Cub" }), "the kitten greets the panda")
        -- Once a day.
        ola:ClearPrinted(); ola:Dice(0); ola:QuirksNow()
        Out(5159)
        no(ola:Printed("Panda Cub", true))
        -- Not across a login (yesterday's last pet for today's first), nor with a pet below level 2.
        w:SkipDays(1); ola:Reload(); w:Settle("bond"); ns = ola.ns
        ola:ClearPrinted(); ola:Dice(0); ola:QuirksNow()
        Out(46)
        no(ola:PrintedLine("egg.bytte", { pet = "White Kitten", old = "Panda Cub" }), "a login starts afresh")
        ola:Dice(0); Out(5159)
        ok(ola:PrintedLine("egg.bytte", { pet = "Panda Cub", old = "White Kitten" }), "then a swap again")
        ola:SetBond("s:46", 10)
        w:SkipDays(1); ola:ClearPrinted(); ola:Dice(0); ola:QuirksNow()
        Out(5159); Out(46)
        no(ola:PrintedLine("egg.bytte", { pet = "White Kitten", old = "Panda Cub" }), "the kitten at level 1")
    end)
end
