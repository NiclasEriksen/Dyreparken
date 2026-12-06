-- Turnus (Menagerie/Turnus.lua, 2026-11-22, 0.10.0): your pets take turns being out. The small toggle beside
-- "Med deg" on the card, a new pet each calendar day, the next with room when the one out has a full day; never in
-- place of a pet you summoned yourself.
return function(test, H)
    local eq, ok, no, match = H.eq, H.ok, H.no, H.match
    local PANDA, KITTEN, CAT = "s:5159", "s:46", "s:40"

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159, 46, 40 }, journal = true }
        ola:Slash("adopter panda"); w:Run(5)
        return w, ola, ola.ns.Turnus
    end
    local function Fill(ola, key)
        local ns = ola.ns
        ns.Bond:Today(key)
        ns.DB.char.bondToday.pets[key].total = ns.Bond:DailyMax(key)
        ns.Bus:Fire("BOND_FULL", key)
    end

    test("the card's toggle: beside Med deg, small, on and off, at most five, only for your own pets", function()
        local w, ola, T = Setup()
        local card = ola:SelectPet(5159)
        local t = card.auto.turnus
        ok(t:IsShown()); eq(t.size[1], ola.ns.OutBadge.TURNUS_SIZE)
        local at = t.points[#t.points]
        eq(at[1] .. " " .. at[3], "CENTER TOPRIGHT", "on Med deg's top-right corner (the user: not among the badges)")
        eq(at[2], card.auto)
        ok(t.ring.desaturated, "not in it: dim")
        local tip = ola:TipOf(t)
        eq(tip[1], "Ta Panda Cub med i turnusen")
        eq(tip[#tip], "Klikk for å ta Panda Cub med.")
        t:Click()
        ok(T:Has(PANDA)); no(t.ring.desaturated)
        tip = ola:TipOf(t)
        eq(tip[1], "Panda Cub er med i turnusen")
        eq(tip[3], "I turnusen: Panda Cub"); eq(tip[4], "Velg minst ett dyr til, så begynner turnusen.")
        no(T:On(), "one pet: not yet")
        t:Click()
        no(T:Has(PANDA), "off again")
        -- At most five.
        ola.ns.DB.char.turnus = { "s:1", "s:2", "s:3", "s:4", "s:5" }
        card = ola:SelectPet(46)
        no(t.enabled, "full: can't add")
        eq(ola:TipOf(t)[#ola:TipOf(t)], "Turnusen er full (5 dyr).")
        no(T:Toggle(KITTEN))
        ola.ns.DB.char.turnus = nil
        -- A pet you don't own: no toggle.
        no(ola:SelectPet(68).auto.turnus:IsShown())
    end)

    test("each day your adopted pet first, then the others in turn as each one's day fills, instead of the nudge", function()
        local w, ola, T = Setup()
        local ns = ola.ns
        T:Toggle(PANDA); T:Toggle(KITTEN); T:Toggle(CAT)
        ok(T:On())
        eq(ns.DB.char.turnusDay.key, PANDA, "started today with the pet out")
        -- The panda's day fills: the kitten takes over, the panda that we put out goes in.
        ola:Summon(5159)
        Fill(ola, PANDA)
        w:Run(2)
        eq(ns.Summon:ActiveKey(), KITTEN); eq(ns.Pets:KeyOf(ola.summoned), KITTEN)
        ok(ola:Printed("Panda Cub er fornøyd for i dag. Nå er det White Kitten sin tur!", true))
        no(ola:Printed("har aldri vært ute", true), "not the nudge too")
        -- A new day: the adopted panda again (the user, 2026-11-23: "Adopted pet first").
        w:SkipDays(1); ola:Reload(); w:Settle("hello")
        ns = ola.ns
        eq(ns.Summon:ActiveKey(), PANDA)
        ok(ola:Printed("I dag er det Panda Cub sin tur til å være med deg.", true))
        -- Its day full: the one after the last turn (the cat), not the kitten again.
        Fill(ola, PANDA)
        eq(ns.Summon:ActiveKey(), CAT)
        -- Again the same day: no change.
        ola:Reload(); w:Settle("hello")
        eq(ola.ns.Summon:ActiveKey(), CAT)
        -- The next day: the panda, and the kitten's turn after it.
        w:SkipDays(1); ola:Reload(); w:Settle("hello")
        ns = ola.ns
        eq(ns.Summon:ActiveKey(), PANDA)
        Fill(ola, PANDA)
        eq(ns.Summon:ActiveKey(), KITTEN)
        -- The kitten full too: the cat, then nobody with room.
        Fill(ola, KITTEN)
        eq(ns.Summon:ActiveKey(), CAT)
    end)

    -- 2026-12-06, the user: "doesn't seem to automatically swap Turnus pets anymore", Timon at level 7. At the top the
    -- points go on as loyalty with no day's limit, and the full day's signal never came: the bond's own share of the
    -- day filling is still the turn's end.
    test("a pet at the top level hands over when its day's share fills, with no full-day line of its own", function()
        local w, ola, T = Setup()
        local ns = ola.ns
        ns.DB.char.wish = { done = true, pet = PANDA, day = ns.Today() } -- (no wish's 10 in the count)
        ola:SetBond(PANDA, 2250 + 10)
        T:Toggle(PANDA); T:Toggle(KITTEN)
        ola:Summon(5159); w:Run(2)
        for _, id in ipairs({ "herb", "fish", "cuddle", "quest", "quest", "quest" }) do
            for _ = 1, 6 do ns.Activity:Emit(id, 1) end
            w:RunTimers()
        end
        w:Run(2)
        eq(ns.Summon:ActiveKey(), KITTEN, "the kitten's turn")
        ok(ola:Printed("Nå er det White Kitten sin tur!", true))
        eq(ola:CountPrinted("fullt for i dag"), 0)
        -- Not in the Turnus: no line either (the top level has no full day).
        local w2, kari = H.Setup{ ola = { 5159, 46 } }
        kari:Slash("adopter panda"); w2:Run(5)
        kari.ns.DB.char.wish = { done = true, pet = PANDA, day = kari.ns.Today() }
        kari:SetBond(PANDA, 2250 + 10)
        kari:Summon(5159); w2:Run(2)
        for _, id in ipairs({ "herb", "fish", "cuddle", "quest", "quest", "quest" }) do
            for _ = 1, 6 do kari.ns.Activity:Emit(id, 1) end
            w2:RunTimers()
        end
        no(kari:Printed("fornøyd for i dag", true)); no(kari:Printed("fullt for i dag", true))
    end)

    test("the day's swap waits for its moment: mounted at midnight, the next pet comes out once you're down", function()
        local w, ola, T = Setup()
        local ns = ola.ns
        T:Toggle(KITTEN); T:Toggle(CAT) -- (the adopted panda isn't in it: the turnus goes round)
        ola:Summon(5159); w:Run(2)
        -- (seen 2026-11-23: the day turned on a mount, and yesterday's pet stayed out all day)
        w:SkipDays(1); ola:Mount()
        T:Day()
        eq(ns.Summon:ActiveKey(), KITTEN)
        eq(ns.Pets:KeyOf(ola.summoned), PANDA, "not on a mount")
        ola:Dismount(); w:Run(3)
        eq(ns.Pets:KeyOf(ola.summoned), KITTEN, "the kitten once down")
        eq(ns.DB.char.swapFrom, nil, "done")
        -- Once out, the panda put out again by hand stays.
        ola:Summon(5159); ola:Mount(); ola:Dismount(); w:Run(3)
        eq(ns.Pets:KeyOf(ola.summoned), PANDA, "yours by hand")
        -- The next day the panda (yours) is out, not the kitten: nothing to swap.
        w:SkipDays(1); ola:Mount()
        T:Day()
        eq(ns.Summon:ActiveKey(), CAT)
        eq(ns.DB.char.swapFrom, nil)
        ola:Dismount(); w:Run(3)
        eq(ns.Pets:KeyOf(ola.summoned), PANDA, "the panda stays")
        -- A pet you put out while it waits: yours stays, and the swap is off.
        ola:Summon(40); w:SkipDays(1); ola:Mount()
        T:Day()
        ok(ns.DB.char.swapFrom, "the cat's to go")
        ola:Summon(5159); ola:Dismount(); w:Run(3)
        eq(ns.Pets:KeyOf(ola.summoned), PANDA, "the panda, by hand, stays")
        eq(ns.DB.char.swapFrom, nil)
    end)

    test("never in place of a pet you summoned yourself; nobody with room: it stays; off with auto-summon", function()
        local w, ola, T = Setup()
        local ns = ola.ns
        T:Toggle(PANDA); T:Toggle(KITTEN)
        ola:Summon(40) -- (yours, by hand)
        Fill(ola, PANDA)
        w:Run(2)
        eq(ns.Summon:ActiveKey(), KITTEN, "the kitten is the one kept out now")
        eq(ns.Pets:KeyOf(ola.summoned), CAT, "but your cat stays out")
        -- Everyone full: it stays, and the plain line's place is the nudge's.
        Fill(ola, KITTEN)
        eq(ns.Summon:ActiveKey(), KITTEN)
        -- Auto-summon off: Turnus rests.
        ns.Summon:SetActive(KITTEN, false)
        no(T:On())
        w:SkipDays(1); ola:Reload(); w:Settle("hello")
        eq(ola.ns.DB.char.activePet, KITTEN, "nothing picked while off")
    end)

    -- Review 2026-11-24 Q14, Q15: the tip said "a new one each day" with the adopted pet first every day; with "Med deg"
    -- off the Turnus stood still, its badge gold, nothing said.
    test("the toggle's tip: the adopted pet first when it's in it; paused with Med deg off, dim and said", function()
        local w, ola, T = Setup()
        local card = ola:SelectPet(5159)
        T:Toggle(PANDA); T:Toggle(KITTEN)
        ola.ns.OutBadge:Update(card, PANDA)
        local tip = ola:TipOf(card.auto.turnus)
        match(tip.text, "Panda Cub er adoptert og er med deg først hver dag")
        no(tip.text:find("står stille"))
        no(card.auto.turnus.ring.desaturated, "on: gold")
        ola.ns.Summon:SetEnabled(false)
        ola.ns.OutBadge:Update(card, PANDA)
        tip = ola:TipOf(card.auto.turnus)
        match(tip.text, "Turnusen står stille: slå på «Med deg» igjen")
        ok(card.auto.turnus.ring.desaturated, "paused: dim")
        T:Toggle(PANDA)
        card = ola:SelectPet(46)
        match(ola:TipOf(card.auto.turnus).text, "Hver dag er et nytt av dem med deg", "the adopted pet out of it: the plain tip")
    end)

    -- Review 2026-11-24 Q2-Q4 (repros in docs/review-2026-11-24/repro).
    test("a pet taken out of the Turnus isn't today's turn any more, nor named as the one with room", function()
        local w, ola, T = Setup()
        T:Toggle(PANDA); T:Toggle(KITTEN); T:Toggle(CAT)
        w:SkipDays(1); ola:Reload(); w:Settle("hello")
        local ns = ola.ns
        T = ns.Turnus
        local turn = ns.DB.char.turnusDay.turn
        ok(turn == KITTEN or turn == CAT, "a turn after the panda")
        T:Toggle(turn)
        eq(ns.DB.char.turnusDay.turn, nil, "cleared")
        ola:Summon(5159)
        no(ns.Bond:NextOpen(PANDA) == turn and T:Has(turn), "the hint")
        Fill(ola, PANDA)
        w:Run(3)
        local active = ns.Summon:ActiveKey()
        ok(T:Has(active), "the next comes from the Turnus: " .. tostring(active))
        no(active == turn)
    end)

    test("with no Med deg pet yet, Turnus' pick becomes it and comes out", function()
        local w, ola = H.Setup{ ola = { 5159, 46, 40 }, journal = true }
        local ns = ola.ns
        eq(ns.Summon:ActiveKey(), nil, "no adoption, no pick")
        ns.Turnus:Toggle(KITTEN); ns.Turnus:Toggle(CAT)
        ola:Summon(nil) -- (one you summoned yourself is never replaced)
        w:SkipDays(1); ola:Reload(); w:Settle("day")
        ns = ola.ns
        local active = ns.Summon:ActiveKey()
        ok(active == KITTEN or active == CAT, "a Turnus pet is Med deg: " .. tostring(active))
        eq(ns.Pets:KeyOf(ola.summoned), active, "and out")
    end)

    test("a caged adopted pet doesn't hold the Turnus: the others take their turns", function()
        local w, ola, T = Setup()
        T:Toggle(PANDA); T:Toggle(KITTEN); T:Toggle(CAT)
        for i, p in ipairs(ola.pets) do if p.sid == 5159 then table.remove(ola.pets, i) break end end
        ola:Summon(46)
        local seen = {}
        for _ = 1, 2 do
            w:SkipDays(1); ola:Reload(); w:Settle("day")
            local ns = ola.ns
            eq(ns.Turnus:Mine(), nil, "not owned: not first")
            seen[#seen + 1] = ns.DB.char.turnusDay.key
        end
        no(seen[1] == PANDA or seen[2] == PANDA)
        no(seen[1] == seen[2], "a new one each day: " .. table.concat(seen, ","))
    end)

    test("Flokk lists the Turnus pets: today's in gold, and how each one's day stands", function()
        local w, ola, T = Setup()
        T:Toggle(PANDA); T:Toggle(KITTEN)
        Fill(ola, KITTEN)
        local lines = ola:About(PANDA, "herd")
        eq(lines[1], "Turnus")
        eq(lines[2], "Panda Cub"); eq(lines[3], "Med deg nå")
        eq(lines[4], "White Kitten"); eq(lines[5], "Fornøyd for i dag")
        eq(lines[6], "Sammen med deg")
        ola:SelectPet(46).auto.turnus:Click()
        match(ola:About(PANDA, "herd").text, "^Turnus / Panda Cub / Med deg nå / Velg minst ett dyr til")
    end)

    test("a turn whose pet never came out stays its turn (the review of 2026-11-28 B1)", function()
        local w, ola, T = Setup()
        T:Toggle(PANDA); T:Toggle(KITTEN); T:Toggle(CAT)
        ola:Summon(5159)
        local got = {}
        for day = 1, 6 do
            if day > 1 then w:SkipDays(1); ola:Reload(); w:Settle("hello") end
            if day % 2 == 1 then Fill(ola, PANDA); w:Run(2); got[#got + 1] = ola.ns.Summon:ActiveKey() end
        end
        eq(table.concat(got, ","), KITTEN .. "," .. CAT .. "," .. KITTEN, "the panda full every other day: the others in turn")
    end)
end
