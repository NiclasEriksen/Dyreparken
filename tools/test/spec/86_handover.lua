-- Turnus' hand-over (2026-12-07, the user picked both from the log): a zeppelin landed, the first visit's line and
-- "fornøyd for i dag" came in the same second, and the Wild Chicken, still out on a mount for six minutes, then
-- complained about a flight. Now the hand-over waits after a line just said or on its way, and a pet handed over
-- is quiet until it's swapped.
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no
    local PANDA, KITTEN = "s:5159", "s:46"

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159, 46 }, journal = true }
        ola:Slash("adopter panda"); w:Run(5)
        local T = ola.ns.Turnus
        T:Toggle(PANDA); T:Toggle(KITTEN)
        ola:Summon(5159); w:Run(2)
        return w, ola, T
    end
    local function Fill(ola, key)
        local ns = ola.ns
        ns.Bond:Today(key)
        ns.DB.char.bondToday.pets[key].total = ns.Bond:DailyMax(key)
        ns.Bus:Fire("BOND_FULL", key)
    end
    local NEXT = "er fornøyd for i dag. Nå er det"

    test("nothing said lately: the hand-over at once", function()
        local w, ola = Setup()
        w:Run(60)
        Fill(ola, PANDA)
        ok(ola:Printed(NEXT, true))
        eq(ola.ns.Summon:ActiveKey(), KITTEN)
    end)

    test("a line just said: the hand-over half a minute on; choosing another pet meanwhile stands", function()
        local w, ola, T = Setup()
        local ns = ola.ns
        w:Run(60)
        ns.PetSays("Panda Cub ser jungelen tette seg rundt dere.", PANDA, "say", true)
        Fill(ola, PANDA)
        no(ola:Printed(NEXT, true), "not in the same breath")
        eq(ns.Summon:ActiveKey(), PANDA)
        w:Run(T.HANDOVER_WAIT - 5)
        no(ola:Printed(NEXT, true))
        w:Run(10)
        ok(ola:Printed(NEXT, true), "after a pause")
        eq(ns.Summon:ActiveKey(), KITTEN)
        -- (another day: a line said, then the panda chosen by hand before the wait is over)
        w:SkipDays(1); T:Day(); ola:Summon(46); w:Run(60)
        ola:ClearPrinted()
        ns.PetSays("Kitten hopper av glede!", KITTEN, "say", true)
        Fill(ola, KITTEN)
        ns.Summon:SetActive(PANDA, true)
        w:Run(T.HANDOVER_WAIT + 5)
        no(ola:Printed(NEXT, true), "your choice stands")
        eq(ns.Summon:ActiveKey(), PANDA)
    end)

    test("handed over but still out (on a mount): its lines unsaid until the swap; the new pet's said", function()
        local w, ola = Setup()
        local ns = ola.ns
        w:Run(60)
        ola:Mount()
        Fill(ola, PANDA)
        eq(ns.Summon:ActiveKey(), KITTEN)
        eq(ns.Pets:KeyOf(ola.summoned), PANDA, "still out on the mount")
        ok(ns.Summon:Leaving(PANDA))
        ns.PetSays("Panda Cub sier ikke et ord om flyturen.", PANDA, "dislike", true)
        no(ola:Printed("sier ikke et ord om flyturen", true), "quiet")
        ok(ola:Log("not shown: s:5159 is leaving")[1])
        ola:Dismount(); w:Run(3)
        eq(ns.Pets:KeyOf(ola.summoned), KITTEN)
        no(ns.Summon:Leaving(PANDA), "swapped: nobody leaving")
        ns.PetSays("Kitten hopper av glede!", KITTEN, "say", true)
        ok(ola:Printed("Kitten hopper av glede!", true))
    end)
end
