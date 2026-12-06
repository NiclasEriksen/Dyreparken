-- Five hidden eggs (2026-12-06, the content pass §5, the user ticked them): a big fall in Thunder Bluff, 42 jumps in a
-- row, midnight in Deadwind Pass, a dance on a zeppelin still in the air, 14 March at 3:14. (Their ids stay out of
-- commit subjects and changelogs.)
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159 } }
        ola:Slash("adopter panda"); w:Run(5)
        ola:Traits({})
        ola:Dice(0)
        ola:QuirksNow()
        return w, ola
    end
    -- A jump, `secs` in the air, then a landing that hurt (45_fall's way).
    local function Fall(w, ola, secs, dead)
        ola.state.falling = true
        ola.env.JumpOrAscendStart()
        w:Run(secs)
        ola.state.falling = nil
        ola.state.dead = dead
        ola:Fire("UNIT_COMBAT", "player", "WOUND", "", H.SECRET, 1)
        w:Run(1)
    end

    test("a big fall in Thunder Bluff: its own line, not the big fall's; a small one there is just a small one", function()
        local w, ola = Setup()
        local A = ola.ns.Activity
        ola.state.zone = "Thunder Bluff"
        Fall(w, ola, A.FALL_HIGH + 0.3)
        ok(ola:Printed("hvor langt det er ned fra Thunder Bluff", true))
        eq(ola:Eggs("stup"), 0, "not the big fall's too")
        -- Fatal: the elevator.
        w:SkipDays(1); w:Run(A.FALL_AGAIN)
        Fall(w, ola, A.FALL_HIGH + 0.3, true)
        ok(ola:Printed("ta heisen neste gang", true))
        -- Elsewhere: the big fall's own.
        w:SkipDays(1); w:Run(A.FALL_AGAIN); ola.state.dead = nil
        ola.state.zone = "Mulgore"
        Fall(w, ola, A.FALL_HIGH + 0.3)
        eq(ola:Eggs("tordenstup"), 2); eq(ola:Eggs("stup"), 1)
    end)

    test("42 jumps in a row, then a pause: the answer; 41 or 43 aren't", function()
        local w, ola = Setup()
        local A = ola.ns.Activity
        local function Row(n)
            for _ = 1, n do ola.env.JumpOrAscendStart(); w:Run(1) end
            w:Run(A.JUMP_ROW_QUIET + 1)
        end
        Row(41); Row(43)
        eq(ola:Eggs("svaret"), 0, "41 and 43: nothing")
        ok(ola:Log("jumprow %+1")[1], "rows told")
        Row(42)
        ok(ola:Printed("svaret til alt", true))
        eq(ola:Eggs("svaret"), 1)
        -- A gap longer than JUMP_ROW_GAP starts a new row.
        w:SkipDays(1)
        for _ = 1, 20 do ola.env.JumpOrAscendStart(); w:Run(1) end
        w:Run(A.JUMP_ROW_GAP + 1)
        for _ = 1, 22 do ola.env.JumpOrAscendStart(); w:Run(1) end
        w:Run(A.JUMP_ROW_QUIET + 1)
        eq(ola:Eggs("svaret"), 1, "20 and 22 with a pause between: not 42")
    end)

    test("midnight in Deadwind Pass: the piano, once ever", function()
        local w, ola = Setup()
        ola.state.zone = "Deadwind Pass"
        local d = os.date("*t", w:ServerTime() + 86400)
        w:SetDate(d.year, d.month, d.day, 0, 10)
        ola.ns.Activity:Emit("jump", 1)
        ok(ola:Said("spille piano i tårnet"))
        w:SkipDays(1)
        ola.ns.Activity:Emit("jump", 1)
        eq(ola:Eggs("pianoet"), 1, "once ever")
        -- Not at noon, not elsewhere.
        local w2, kari = Setup()
        kari.state.zone = "Deadwind Pass"
        kari.ns.Activity:Emit("jump", 1)
        eq(kari:Eggs("pianoet"), 0)
    end)

    test("a dance on a zeppelin still in the air: after its loading screen, for a while", function()
        local w, ola = Setup()
        local Q, V = ola.ns.Quirks, ola.ns.Voyage
        ola.ns.Activity:Emit("dance", 1)
        eq(ola:Eggs("skydans"), 0, "no zeppelin: nothing")
        V.zeppelinAt = ola.env.GetTime() - Q.ZEPPELIN_ABOARD - 1
        ola.ns.Activity:Emit("dance", 1)
        eq(ola:Eggs("skydans"), 0, "landed long ago")
        V.zeppelinAt = ola.env.GetTime() - 10
        ola.ns.Activity:Emit("dance", 1)
        ok(ola:Said("høyt over skyene"))
    end)

    test("14 March at 3:14 or 15:14: pie", function()
        local w, ola = Setup()
        local y = tonumber(os.date("%Y", w:ServerTime())) + 1
        w:SetDate(y, 3, 14, 15, 13)
        ola.ns.Activity:Emit("jump", 1)
        eq(ola:Eggs("pai"), 0, "a minute early")
        w:Run(60)
        ola.ns.Activity:Emit("jump", 1)
        ok(ola:Said("vil ha pai"))
    end)
end
