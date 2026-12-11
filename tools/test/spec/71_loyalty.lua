-- Loyalty points (Bond.lua, 2026-11-19, the user): from the top level on, everything a pet earns with you counts
-- on without the day's limit (the per-activity caps stay), continuing from the bond's points; at the pet's rate;
-- kept on this client only for now. On the card and the pet frame a counter replaces the bar, and the level's
-- number becomes a gold star.
return function(test, H)
    local eq, ok, no, match = H.eq, H.ok, H.no, H.match
    local PANDA, KITTEN = "s:5159", "s:46"
    local TOP = 2250

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159, 46 }, journal = true }
        ola:Slash("adopter panda"); w:Run(5)
        -- (today's wish done already: these count likes, and a wish for one would add its 10)
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() }
        return w, ola, ola.ns.Bond
    end
    -- n of a liked activity (the panda likes herbs and fishing: Personality), each counted.
    local function Liked(w, ola, id, n)
        for _ = 1, n do ola.ns.Activity:Emit(id, 1) end
        w:RunTimers()
    end

    test("below the top: no loyalty points, and the day's limit holds", function()
        local w, ola, B = Setup()
        ola:SetBond(PANDA, 2000)
        eq(B:Loyalty(PANDA), nil)
        Liked(w, ola, "herb", 6); Liked(w, ola, "fish", 6); Liked(w, ola, "cuddle", 6)
        local today, max = B:Today(PANDA)
        eq(today, max, "the day full at 75")
        ok(ola:Printed("fullt for i dag", true) or ola:Printed("fornøyd for i dag", true), "and said so")
    end)

    test("at the top: counting from zero, past the day's 75, each like still at most 25 a day", function()
        local w, ola, B = Setup()
        ola:SetBond(PANDA, TOP + 50)
        -- (2026-12-06, the user: only what's earned above 7 counts; they went on from the bond's points until then)
        eq(B:Loyalty(PANDA), 50, "from zero at the top level")
        local start, p0 = B:Loyalty(PANDA), ola:Points(PANDA)
        Liked(w, ola, "herb", 6); Liked(w, ola, "fish", 6); Liked(w, ola, "cuddle", 6)
        eq(B:Loyalty(PANDA) - start, 75, "25 for each like: the per-activity caps stay")
        Liked(w, ola, "quest", 3) -- (not liked: 1 each, the everyday pot)
        local lp = B:Loyalty(PANDA)
        ok(lp > start + 75, "past the day's 75: " .. lp - start)
        eq(B:LoyalToday(PANDA), lp - start, "today's loyalty points")
        local today, max = B:Today(PANDA)
        ok(today <= max, "the bond's own points keep their day")
        ok(ola:Points(PANDA) - p0 <= max, "and the wire's cap: only the day's share in the bond")
        eq(ola:CountPrinted("fullt for i dag"), 0, "no full day at the top")
        -- The wish's 10 (past the day anyway): all of it.
        local before = B:Loyalty(PANDA)
        B:Reward("wish", PANDA, false)
        eq(B:Loyalty(PANDA) - before, 10)
        -- On the bond's entry too since 2026-12-06 (`lp`, from the bond's points as kept here), and so in its BOND:
        -- the guild keeps a copy (until then on this client only). Lazily, as the bond's points (Bond's PUBLISH_AFTER).
        w:Run(1801)
        local e = ola.ns.Registry:Life(PANDA, "Ola Nord")
        eq(e.lp, B:Loyalty(PANDA) + TOP); eq(ola.ns.DB:Guild().loyal["Ola Nord"][PANDA], B:Loyalty(PANDA) + TOP, "kept from the bond's points")
        local last
        for _, m in ipairs(w.wire) do if m.kind == "BOND" then last = m.msg.e end end
        ok(last, "its bond went out, as before"); eq(last.lp, B:Loyalty(PANDA) + TOP, "with them")
        eq(B:LoyaltyTotal(), B:Loyalty(PANDA), "the character's total: one pet at the top")
        -- Kept across a reload.
        local kept = B:Loyalty(PANDA)
        ola:Reload()
        eq(ola.ns.Bond:Loyalty(PANDA), kept)
    end)

    test("a pet you haven't adopted counts at its half rate", function()
        local w, ola, B = Setup()
        ola:SetBond(KITTEN, TOP)
        ola:Summon(46); w:Run(2)
        local start = B:Loyalty(KITTEN)
        Liked(w, ola, "fish", 8)
        eq(B:Loyalty(KITTEN) - start, math.ceil(ola.ns.Config.BOND_LIKED_CAP * ola.ns.Config.BOND_OTHER_RATE))
    end)

    -- 2026-12-06, the user: the counter alone in the bar's place "looks clumsy, and I have no idea what it represents".
    test("the card: the points on a full gold bar, today's beside it, a gold star for the 7; the tooltip says 7/7", function()
        local w, ola, B = Setup()
        ola:SetBond(PANDA, TOP + 1234)
        local card = ola:SelectPet(5159)
        local b = card.bond
        ok(b.count:IsShown()); eq(b.count.text, "Lojalitet 1 234")
        ok(b.bg:IsShown()); ok(b.edge:IsShown()); eq(b:GetStatusBarTexture().alpha, 1, "the bar stays")
        local _, top = b:GetMinMaxValues()
        eq(b:GetValue(), top, "full: nothing left to reach")
        eq(b.edge.color[1], ola.ns.Scenes.GOLD[1], "a gold edge"); eq(b.next.text, "", "nothing yet today")
        ok(b.medal.star:IsShown(), "a gold star"); no(b.level:IsShown(), "for the number")
        local tip = ola:TipOf(b.medal).text
        match(tip, "^Bånd: Sjelevenn %(level 7/7%)")
        match(tip, "Lojalitetspoeng: 1 234 / I dag: %+0 / På høyeste level teller")
        -- A gain: the counter goes on, its number rises.
        Liked(w, ola, "herb", 1)
        card = ola:SelectPet(5159)
        eq(b.count.text, "Lojalitet 1 239")
        eq(b.next.text, "+5 i dag", "today's beside it")
        w:Run(1)
        local rising
        for _, f in ipairs(b.numbers or {}) do if f:IsShown() and f.text.text == "+5" then rising = true end end
        ok(rising, "+5 rises")
        -- Below the top: the bar and the number back.
        ola:SetBond(PANDA, 1000)
        card = ola:SelectPet(5159)
        no(b.count:IsShown()); ok(b.bg:IsShown()); eq(b:GetStatusBarTexture().alpha, 1)
        eq(b.edge.color[4], ola.ns.BondBar.EDGE[4], "its plain edge back")
        no(b.medal.star:IsShown()); ok(b.level:IsShown())
        match(ola:TipOf(b.medal).text, "^Bånd: Bestevenn %(level 5%)")
    end)

    test("a guildmate's adopted pet at the top: its star, but its bar (their loyalty points aren't sent yet)", function()
        local w, ola, kari = H.Setup{ ola = { 5159 }, kari = { 5159 }, journal = true }
        kari:Slash("adopter panda"); w:Run(5)
        ola:SetBond(PANDA, TOP + 100, { who = "Kari Berg" })
        local card = ola:SelectPet(5159)
        local b = card.bond
        ok(b.medal.star:IsShown())
        no(b.count:IsShown(), "no counter: not ours")
        ok(b.bg:IsShown())
    end)

    test("the pet frame: the star and the counter at the top", function()
        local w, ola, B = Setup()
        ola.ns.DB.global.settings.petFrame = true
        local PF = ola.ns.PetFrame
        PF:Apply(); w:Run(2)
        ola:SetBond(PANDA, TOP + 10)
        PF:Bond()
        local bar = PF.frame.bar
        ok(bar.count:IsShown()); eq(bar.count.text, "10", "the number alone (2026-12-06: the word was noisy there)")
        ok(bar.bg:IsShown()); eq(bar:GetValue(), select(2, bar:GetMinMaxValues()), "a full bar")
        -- Its tooltip: today's loyalty points, not the day's "75 av 75" (2026-12-06, the user)
        local tip = table.concat((function() local t = {} for _, l in ipairs(PF:Lines()) do t[#t + 1] = l[1] end return t end)(), " / ")
        match(tip, "I dag: %+0 lojalitetspoeng"); no(tip:find("av 75", 1, true), tip)
        ok(bar.star:IsShown()); no(bar.level:IsShown())
        ola:SetBond(PANDA, 500)
        PF:Bond()
        no(bar.count:IsShown()); no(bar.star:IsShown()); ok(bar.level:IsShown())
    end)

    -- 2026-12-06 (the content pass §6): a crash before a reload loses what this client kept since the last save; a
    -- guildmate's copy of the bond entry brings the loyalty points back.
    test("the guild keeps a copy: lost here in a crash, back from a guildmate's", function()
        local w = H.World()
        local ola = w:AddClient("Ola Nord", { pets = { 5159 } })
        local kari = w:AddClient("Kari Berg", { pets = { 46 } })
        w:Settle("hello")
        ola:Slash("adopter panda"); w:Run(5)
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() }
        ola:SetBond(PANDA, TOP + 100)
        Liked(w, ola, "herb", 6); Liked(w, ola, "fish", 6)
        w:Run(1801)
        local had = ola.ns.Bond:Loyalty(PANDA)
        ok(had >= 140, "earned: " .. had)
        eq(kari.ns.Registry:Life(PANDA, "Ola Nord").lp, had + TOP, "the guildmate's copy")
        -- The crash: this client's loyalty and its entry back to before (as the last save had them).
        local g = ola.ns.DB:Guild()
        g.loyal["Ola Nord"][PANDA] = TOP + 100
        g.life[PANDA]["Ola Nord"] = { p = TOP + 100, f = g.life[PANDA]["Ola Nord"].f, t = g.life[PANDA]["Ola Nord"].t - 3600 }
        eq(ola.ns.Bond:Loyalty(PANDA), 100, "lost here")
        ola:Reload(); kari:Reload()
        w:Run(120)
        eq(ola.ns.Bond:Loyalty(PANDA), had, "back from the guild")
    end)

    test("a bond entry's loyalty points: dropped from a copy when past what time allows, the entry kept", function()
        local w, ola = Setup()
        local R = ola.ns.Registry
        local f = ola.ns.Now() - 86400
        local e = { p = TOP + 10, f = f, t = f + 86400, lp = TOP + 10 + 4 * ola.ns.Config.LOYAL_DAY_MAX + 1 }
        R.CleanLoyal(e); eq(e.lp, nil, "past four days' worth")
        e.lp = TOP + 5; R.CleanLoyal(e); eq(e.lp, nil, "below the bond's own points")
        e.lp = TOP + 500; R.CleanLoyal(e); eq(e.lp, TOP + 500)
        ok(R:MergeLife("s:46", "Kari Berg", { p = 50, f = f, t = f + 60, lp = "x" }, "Kari Berg") ~= nil)
        local kept = R:Life("s:46", "Kari Berg")
        ok(kept and kept.p == 50 and kept.lp == nil, "the entry taken, its bad lp not")
    end)

    test("a copy without loyalty points gives way to the same bond with them: the guild's digests agree", function()
        -- (2026-12-11, the log: copies without lp, relayed by older clients, kept lp out at the same points and stamp,
        -- while the fine digest counts it: every login started a SYNC round that never settled)
        local w, ola, kari = H.Setup{ ola = { 46 }, kari = { 5159 }, journal = true }
        kari:Slash("adopter panda"); w:Run(5)
        kari:SetBond(PANDA, TOP + 300)
        local mine = kari.ns.DB:Guild().life[PANDA]["Kari Berg"]
        mine.lp = mine.p + 50
        kari.ns.Bus:Fire("MY_BOND", PANDA, mine)
        w:Run(60)
        local copy = ola.ns.Registry:Life(PANDA, "Kari Berg")
        eq(copy and copy.lp, mine.lp, "the copy has them")
        copy.lp = nil -- (as an older client relayed it: the same points and stamp)
        eq(ola.ns.Registry:MergeLife(PANDA, "Kari Berg", { p = copy.p, f = copy.f, t = copy.t }, "Nina Ny"), false,
            "and one without them doesn't take them away")
        ola:Reload(); w:Run(120)
        eq(ola.ns.Registry:Life(PANDA, "Kari Berg").lp, mine.lp, "back from Kari's SYNC")
        eq(ola.ns.Sync:Digest(true), kari.ns.Sync:Digest(true))
        eq(#ola:Log("diff Kari Berg"), 0)
    end)

    test("numbers in groups of three", function()
        local w, ola = Setup()
        local G = ola.ns.Grouped
        eq(G(7), "7"); eq(G(999), "999"); eq(G(1000), "1 000"); eq(G(12345), "12 345"); eq(G(1234567), "1 234 567")
        eq(G(-1234), "-1 234")
    end)
end
