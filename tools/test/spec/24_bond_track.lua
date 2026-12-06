-- The bond on the pet card (Menagerie/BondTrack.lua): the medallion, the
-- track of levels, the bar, and the celebration when your pet levels up.
return function(test, H)
    local eq, ok, no, match = H.eq, H.ok, H.no, H.match
    local PANDA = "s:5159"

    local function Setup()
        return H.Setup{ ola = { 5159, 40 }, kari = { 40 }, settle = "bond", journal = true }
    end

    -- Give Ola's panda this many points (its bond, as if earned long ago).
    test("the medallion, the track of stars and the bar show the holder's bond in its tier", function()
        local w, ola = Setup()
        ola:Slash("adopter panda")
        w:Run(5)
        ola:SetBond(PANDA, 300) -- Venn, level 3
        local card = ola:SelectPet(5159)
        local b = card.bond
        ok(b:IsShown())
        eq(b.level.text, 3); eq(b.label.text, "Venn")
        eq(b.next.text, "230 poeng til God venn")
        eq(b.text.text, "300 / 530")
        ok(b.spark:IsShown(), "a spark at the tip")
        -- Silver: the ring greyed and tinted, the fill from dark to bright silver.
        ok(b.medal.ring.desaturated); eq(b.medal.ring.vertexColor[3], 1)
        eq(b.medal.ring.atlas, "communities-ring-gold")
        local grad = b:GetStatusBarTexture().gradient
        eq(grad[1], "HORIZONTAL"); ok(grad[2].b < grad[3].b, "dark to bright")
        no(b.medal.glow:IsShown())
        -- The stars: reached gold, the current one pulsing, the rest dark.
        for i, p in ipairs(b.pips) do
            if i < 3 then eq(p.star.vertexColor[3], 0.25, "reached: gold"); no(p.halo:IsShown())
            elseif i == 3 then ok(p.halo:IsShown()); ok(p.halo.pulse:IsPlaying(), "the current one pulses")
            else eq(p.star.vertexColor[1], 0.3, "ahead: dark"); no(p.halo.pulse:IsPlaying()) end
        end
        eq(#b.pips, 7)
        -- Gold from 5: the ring's own gold, glowing.
        ola:SetBond(PANDA, 1000)
        card = ola:SelectPet(5159)
        eq(b.level.text, 5)
        no(b.medal.ring.desaturated); ok(b.medal.glow:IsShown()); ok(b.medal.glow.pulse:IsPlaying())
        -- The top, your own: the loyalty points on a full gold bar (2026-12-06; alone in its place from 2026-11-19),
        -- no spark; nothing today, nothing beside it.
        ola:SetBond(PANDA, 7000)
        card = ola:SelectPet(5159)
        ok(b.count:IsShown()); eq(b.count.text, "Lojalitet 7 000")
        ok(b.bg:IsShown()); no(b.spark:IsShown()); eq(b.next.text, "")
        -- The level preview shows that level's own name and points (it said "Bekjent (level 7)").
        ola:SetBond(PANDA, 30)
        ola:Slash("probe level 7")
        eq(b.label.text, "Sjelevenn"); eq(b.level.text, 7); eq(b.next.text, "Høyeste level")
        ola:Slash("probe level 4")
        eq(b.label.text, "God venn"); eq(b.text.text, "530 / 900")
        ola:Slash("probe level off")
        eq(b.label.text, "Bekjent"); eq(b.next.text, "70 poeng til Kamerat")
        -- A pet nobody holds and we don't own: no bond at all.
        card = ola:SelectPet(46)
        no(b:IsShown())
    end)

    test("hovering a star says what that level brings, and whether it's reached", function()
        local w, ola = Setup()
        ola:Slash("adopter panda")
        w:Run(5)
        ola:SetBond(PANDA, 300)
        local card = ola:SelectPet(5159)
        local p = card.bond.pips[4]
        eq(ola:TipOf(p).text, "Level 4: God venn / Fra 530 poeng. / Kortet får en glød under dyret.")
        eq(ola:TipOf(card.bond.pips[1]).text, "Level 1: Bekjent / Der alle starter. / Nådd!")
        match(ola:TipOf(card.bond.medal).text, "^Bånd: Venn %(level 3%) / 230 poeng til God venn%.")
    end)

    test("your pet's new level is celebrated once, the next time its card shows", function()
        local w, ola, kari = Setup()
        ola:Slash("adopter panda")
        w:Run(5)
        local card = ola:SelectPet(5159)
        local cel = card.celebration
        eq(ola.ns.DB.char.bondSeen[PANDA], 1, "the first look: remembered, nothing to celebrate")
        no(cel.flash:IsShown())
        eq(#(ola.sounds or {}), 0)
        -- A level-up while the card shows (a day later: a first day can't hold 100).
        w:SkipDays(1)
        ola.ns.Bond:Add(100)
        eq(card.bond.level.text, 2)
        ok(cel.flash:IsShown()); ok(cel.flash.anim:IsPlaying(), "a flash of light")
        local shown = 0
        for _, p in ipairs(cel.parts) do if p:IsShown() and p.anim:IsPlaying() then shown = shown + 1 end end
        eq(shown, #cel.parts, "a burst")
        eq(cel.text.title.text, "Kamerat!")
        eq(cel.text.sub.text, "Panda Cub og du er nå på level 2.\nNy pynt: en kant og et hint av farge.")
        eq(ola.sounds[1], ola.env.SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_GOLD_TRAIT)
        eq(ola.ns.DB.char.bondSeen[PANDA], 2)
        -- Seen: not again.
        ola:SelectPet(40); ola:SelectPet(5159)
        eq(#ola.sounds, 1)
        -- A one-shot ends hidden; closing the journal ends it all.
        cel.parts[1].anim:Finish()
        no(cel.parts[1]:IsShown())
        ola.ns.Bond:Add(0) -- (nothing)
        ola.env.PetJournalPetCard:Hide()
        no(cel.flash:IsShown()); no(cel.text.anim:IsPlaying())
        -- Not for someone else's pet, nor in the level preview.
        ola.env.PetJournalPetCard:Show()
        ola:Slash("probe level 6")
        eq(#ola.sounds, 1, "the preview never celebrates")
        ola:Slash("probe level off")
        eq(ola.ns.DB.char.bondSeen[PANDA], 2)
        -- Without the sound names, still the rest (and no error).
        ola.env.SOUNDKIT = nil
        ola.ns.BondTrack:Celebrate(card, PANDA, 3)
        eq(#ola.sounds, 1); eq(cel.text.title.text, "Venn!")
    end)

    test("/dp probe celebrate plays it on the open card", function()
        local w, ola = Setup()
        ola:Slash("probe celebrate")
        ok(ola:Printed("Open the pet card first.", true))
        ola:Slash("adopter panda")
        w:Run(5)
        local card = ola:SelectPet(5159)
        ola:Slash("probe celebrate")
        ok(card.celebration.flash:IsShown())
        eq(card.celebration.text.title.text, "Bekjent!")
        eq(#ola.sounds, 1)
    end)

    test("a day brings at most 75 points, and the card shows today's share and when it's full", function()
        local w, ola, kari = Setup()
        ola:Slash("adopter panda")
        w:Run(5)
        ola:SetBond(PANDA, 300)
        ola:Traits{ "glupsk", "reiseglad" } -- plain: a day is 10, herbs are liked (the panda's own)
        ola:NoBonuses() -- (just the activities)
        local card = ola:SelectPet(5159)
        local b = card.bond
        eq(b.text.text, "300 / 530", "nothing yet today")
        no(b.text:IsShown(), "the points show only on hover")
        b.scripts.OnEnter(b); ok(b.text:IsShown()); b.scripts.OnLeave(b); no(b.text:IsShown())
        no(b.today:IsShown())
        ola.ns.Activity:CheckDay()
        eq(ola:Points(PANDA), 310)
        eq(b.text.text, "310 / 530  (+10)", "today's points on the bar")
        ok(b.today:IsShown(), "lit up")
        local fill = b:GetStatusBarTexture()
        eq(b.today.points[1][1] .. " " .. b.today.points[1][3], "TOPRIGHT TOPRIGHT"); eq(b.today.points[1][2], fill,
            "it ends at the fill's tip")
        ok(math.abs(b.today.size[1] - 128 * 10 / 260) < 1e-6, "today's share of the bar")
        -- 2026-11-22, the user: three colors on the bar. It stretches to the goal's text once laid out: today's
        -- part follows, so it still reaches back to where today began.
        b.scripts.OnSizeChanged(b, 200, 13)
        ok(math.abs(b.today.size[1] - 200 * 10 / 260) < 1e-6, "the bar's new width")
        eq(b.next.text, "220 poeng til God venn")
        match(ola:TipOf(b).text, "I dag: %+10 av 75 mulige poeng%.")
        -- Herbs (liked, 25 a day), boss-kills, quests: the day's 75 is the limit.
        for _ = 1, 6 do ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 2366) end -- 25
        ola:Traits{ "eventyrlysten", "reiseglad" }
        for _ = 1, 6 do ola:Fire("ENCOUNTER_END", 1, "Hogger", 1, 5, 1) end -- 25 (boss, liked now)
        ola:Traits{ "glupsk", "steinhard" }
        eq(ola:Points(PANDA), 360)
        ok(not ola:Printed("fornøyd for i dag", true))
        for _ = 1, 6 do ola:Fire("QUEST_TURNED_IN", 1) end -- quests (liked now): 15 of 25 fit
        eq(ola:Points(PANDA), 375, "75 in a day, no more")
        -- (Ola has the Bombay Cat too, never out with Ola: the line names it, Bonds:FullLine)
        ok(ola:Printed("Panda Cub er fornøyd for i dag. Bombay Cat har aldri vært ute med deg: kanskje det er dens tur?", true))
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 2575)
        eq(ola:Points(PANDA), 375)
        eq(ola:CountPrinted("fornøyd for i dag"), 1, "said once")
        card = ola:SelectPet(5159)
        match(b.next.text, "ReadyCheck%-Ready:12|t 155 poeng til God venn$", "the goal stays, with a check")
        eq(b.next.color[2], 1, "in green")
        no(b.spark:IsShown(), "the tip rests")
        match(ola:TipOf(b).text, "I dag: fullt %(75 av 75%)%. Kom tilbake i morgen!")
        -- Someone else's pet: no "today" (it's their day, not ours).
        ola.ns.Bond:Watch() -- (publish: a level-up would; here, the login sync)
        kari:Reload()
        w:Settle("day")
        kari.ns.DB.char.bondToday = { day = os.date("%Y%m%d", kari.ns.Now()), pets = { ["s:40"] = { got = {}, total = 50 } } } -- her own day
        kari:OpenJournal()
        local kb = kari:SelectPet(5159).bond
        eq(kb.text.text, "375 / 530"); no(kb.today:IsShown()); eq(kb.next.text, "Ola Nord sitt bånd")
        -- A new day: room again. The day's own points fit the limit too.
        w:SkipDays(1)
        ola.ns.DB.char.bondToday = { day = os.date("%Y%m%d", ola.ns.Now()), pets = { [PANDA] = { got = {}, total = 70 } } }
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 2366)
        eq(ola:Points(PANDA), 380, "the new day's visit came first, with the herb: only the 5 left, nothing for the herb")
        ola.ns.Activity:CheckDay()
        eq(ola:Points(PANDA), 380, "once a day")
        card = ola:SelectPet(5159)
        match(b.next.text, "ReadyCheck%-Ready:12|t 150 poeng til God venn$")
    end)

    test("naming opens at Venn: said right then, once, and Venn's star tells it", function()
        local w, ola = Setup()
        ola:Slash("adopter panda")
        w:SkipDays(5)
        local card = ola:SelectPet(5159)
        local star = card.bond.pips[3]
        match(ola:TipOf(star).text, "/ Du kan gi dyret ditt et kallenavn%.")
        no(ola.ns.Registry:CanNickname(select(2, ola.ns.Registry:MyPet())))
        ola.ns.Bond:Add(269)
        ok(not ola:Printed("et kallenavn: trykk Kallenavn på kortet, eller /dp navn.", true), "one short")
        ola.ns.Bond:Add(1)
        ok(ola:Printed("Nå kan du gi Panda Cub et kallenavn: trykk Kallenavn på kortet, eller /dp navn.", true), "the moment it's Venn")
        ola.ns.Bonds:TellNameUnlock()
        local n = 0
        for _, l in ipairs(ola.printed) do if l:find("et kallenavn: trykk Kallenavn på kortet, eller /dp navn.", 1, true) then n = n + 1 end end
        eq(n, 1, "once")
        ola:Slash("navn Pepe")
        eq(ola.ns.Registry:Nickname(PANDA), "Pepe")
    end)

    -- Another pet's card while your pet's bar still grows (2026-11-11, a review): the growth and its
    -- numbers stop, else they'd land on the next pet's bar. Both a pet with a holder and one without.
    for _, other in ipairs({ 40, 46 }) do
        test("another pet's card mid-growth shows that pet's bond, not the last one's rise (" .. other .. ")", function()
            local w, ola, kari = H.Setup{ ola = { 5159, 40 }, kari = { 46 }, journal = true }
            ola:Slash("adopter panda"); w:Run(5)
            if other == 46 then kari:Slash("adopter kitten"); w:Run(5) end
            local b = ola:SelectPet(5159).bond
            ola:CloseJournal()
            ola.ns.Bond:Add(30)
            ola:OpenJournal()
            ola:SelectPet(5159)
            w:Run(0.5) -- (growing)
            ola:SelectPet(other)
            w:Run(3)
            local p, _, _, _, nextAt = ola.ns.Bond:Shown("s:" .. other)
            eq(b.value, nextAt and p or math.max(p, 1), "the other pet's bar")
            for _, f in ipairs(b.numbers or {}) do no(f:IsShown(), "no numbers from the last pet") end
        end)
    end
end
