-- Skattekisten (Menagerie/Treasure.lua, 2026-12-06, the content pass §1): now and then, after something it likes, the
-- pet brings a keepsake of the place, or of what you did where it has the place's; each once per pet.
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no
    local PANDA = "s:5159"

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159, 46 }, journal = true }
        ola:Slash("adopter panda"); w:Run(5)
        ola:Traits({ "gronnfinger", "glupsk" }, 5159) -- (likes herbs and quests)
        ola:Dice(0) -- (the day's roll won)
        ola:QuirksNow()
        return w, ola, ola.ns.Treasure
    end
    local function Herb(w, ola) ola.ns.Activity:Emit("herb", 1); w:RunTimers() end

    test("after a like: the place's keepsake, said and kept; one a day; then what you did, where it has the place's", function()
        local w, ola, T = Setup()
        ola.state.zone = "Feralas"
        Herb(w, ola)
        ok(T:Of(PANDA).feralas, "Feralas's")
        eq(T:Of(PANDA).feralas.z, "Feralas")
        ok(ola:Said("et kjempestort blad fra trærne i Feralas"), "said")
        local found
        for _, e in ipairs(ola.ns.Story:Of(PANDA)) do if e.k == "treasure" then found = e.v end end
        eq(found, "feralas", "in its story")
        -- The same day: nothing more.
        ola.state.zone = "Tanaris"
        Herb(w, ola)
        no(T:Of(PANDA).tanaris, "one a day")
        -- The next day, Feralas again: the place's it has, so the herb's.
        w:SkipDays(1); ola.state.zone = "Feralas"
        Herb(w, ola)
        ok(T:Of(PANDA).clover, "what you did: a four-leaf clover")
        -- Something it doesn't like: nothing.
        w:SkipDays(1); ola.state.zone = "Tanaris"
        ola.ns.Activity:Emit("jump", 1); w:RunTimers()
        no(T:Of(PANDA).tanaris, "jumping isn't one of its likes")
        -- The day's roll lost: nothing that day.
        w:SkipDays(1); ola:Dice(0.99)
        Herb(w, ola)
        no(T:Of(PANDA).tanaris, "not today")
        ok(ola:Log("treasure: today's roll lost")[1])
    end)

    test("nothing left to bring here: no roll spent", function()
        local w, ola, T = Setup()
        ola.state.zone = "Nowhere Special"
        ola.ns.DB.char.treasures = { [PANDA] = { clover = { at = 1 } } }
        for _, f in pairs(T.FAMILY) do ola.ns.DB.char.treasures[PANDA][f[1]] = { at = 1 } end -- (and its families')
        Herb(w, ola)
        eq(ola:Log("treasure: today's roll")[1], nil, "nothing to give: the day's roll kept")
        ola.state.zone = "Ashenvale"
        Herb(w, ola)
        ok(T:Of(PANDA).ashenvale)
    end)

    test("the Skatter tab: this pet's, newest first, with where and when", function()
        local w, ola = Setup()
        ola.state.zone = "Durotar"; Herb(w, ola)
        w:SkipDays(1); ola.state.zone = "Orgrimmar"; Herb(w, ola)
        ola:OpenJournal(); ola:SelectPet(5159)
        ola.ns.Story:Show(PANDA, "treasures"); w:Run(1)
        local page = ola.ns.Story.panel.pages.treasures
        local texts = {}
        for _, it in ipairs(page.items or {}) do if it.title:IsShown() then texts[#texts + 1] = it.title.text end end
        eq(texts[1], "Skatter (2)")
        eq(texts[2], "en bit av et gammelt banner", "the newest first")
        eq(texts[3], "en rød stein fra Durotar")
    end)

    test("achievements: different ones by all your pets together, and every place's", function()
        local w, ola, T = Setup()
        local c = ola.ns.DB.char
        c.treasures = { [PANDA] = {}, ["s:46"] = {} }
        for _, id in ipairs({ "durotar", "orgrimmar", "mulgore", "feralas" }) do c.treasures[PANDA][id] = { at = 1 } end
        for _, id in ipairs({ "durotar", "tanaris", "hyjal", "clover", "key" }) do c.treasures["s:46"][id] = { at = 1 } end
        local n, zones, all = T:Count()
        eq(n, 8, "different ones: a shared one counts once"); eq(zones, 6)
        ok(all >= 30)
        ola.ns.Bus:Fire("TREASURE", PANDA, "x")
        ok(not ola.ns.Achievements:Got("treasure:10"))
        c.treasures[PANDA].shell = { at = 99 }; c.treasures[PANDA].map = { at = 99 }
        ola.ns.Bus:Fire("TREASURE", PANDA, "x"); w:Run(2)
        ok(ola.ns.Achievements:Got("treasure:10"), "ten")
        for i = 1, 50 do c.treasures["s:46"]["x" .. i] = { at = 1 } end
        ola.ns.Bus:Fire("TREASURE", PANDA, "x"); w:Run(2)
        ok(ola.ns.Achievements:Got("treasure:50"), "fifty")
        for _, z in pairs(T.ZONES) do c.treasures[PANDA][z[1]] = { at = 1 } end
        ola.ns.Bus:Fire("TREASURE", PANDA, "x"); w:Run(2)
        ok(ola.ns.Achievements:Got("treasure:zones"), "every place's")
    end)

    -- 2026-12-16 (docs/content-2026-12-15-treasures.md): a goblin town's before its zone's, an instance's, the pet's
    -- own by family last; the found line by nature, at home the home's; 50 different ones.
    test("a goblin town's, then its zone's, an instance's, then the pet's own; the line by nature or at home", function()
        local w, ola, T = Setup()
        local function Next(zone, sub)
            w:SkipDays(1); ola.state.zone, ola.state.subzone = zone, sub
            ola:ClearPrinted()
            Herb(w, ola)
        end
        Next("Stranglethorn Vale", "Booty Bay")
        ok(T:Of(PANDA).bootybay, "the town's first"); eq(T:Of(PANDA).bootybay.z, "Booty Bay")
        Next("Stranglethorn Vale", "Booty Bay")
        ok(T:Of(PANDA).stranglethorn, "then the zone's")
        Next("Blackrock Depths", "")
        ok(T:Of(PANDA).brd, "an instance's")
        Next("Blackrock Depths", "")
        ok(T:Of(PANDA).clover, "then the deed's")
        Next("Blackrock Depths", "")
        ok(T:Of(PANDA).honeycomb, "then the pet's own: a bear's")
        Next("Blackrock Depths", "")
        eq(ola:Log("treasure: today's roll")[6], nil, "nothing left: no roll")
        local _, zones, all = T:Count()
        eq(zones, 1, "only Stranglethorn's counts for every place's"); eq(all, 51)
        -- By nature: a Glupsk's line, at the nature's share.
        ola.ns.DB.char.treasures = {}
        ola:Dice(0)
        Next("Durotar", "")
        ok(ola:Said("har smakt på en rød stein fra Durotar"), "the Glupsk line")
        -- At home: a bear's home (Data/Zones.lua) says the home's line, whatever its nature.
        local home = ola.ns.Zones.Homes().bear[1]
        local tid = T.ZONES[home] and T.ZONES[home][1] or T.INSIDE[home] and T.INSIDE[home][1]
        eq(ola.ns.Treasure.FoundKey(PANDA, home), "treasure.found.home")
        eq(ola.ns.Treasure.FoundKey(PANDA, "Durotar"), "treasure.found.glupsk")
        ok(tid == nil or ola.ns.Strings["treasure." .. tid], home)
    end)

    -- Skattejeger (2026-12-06, the content pass §4): a trait that likes loot of green or better, the third trait of four
    -- species (Data/Unlocks.lua).
    test("Skattejeger: a green or better looted is its like; grey and white aren't; once in two minutes", function()
        local w, ola = H.Setup{ ola = { 5159 } }
        ola:Slash("adopter panda"); w:Run(5)
        ola:Traits({ "skattejeger", "glupsk" }, 5159)
        ola.ns.Bond:Watch()
        local A = ola.ns.Activity
        eq(A.LootedGood("You receive loot: |cff1eff00|Hitem:2|h[Green Thing]|h|r."), 1)
        eq(A.LootedGood("You receive loot: |cff0070dd|Hitem:3|h[Blue Thing]|h|r."), 1)
        eq(A.LootedGood("You receive loot: |cffffffff|Hitem:4|h[White Thing]|h|r."), nil)
        eq(A.LootedGood("You receive loot: |cff9d9d9d|Hitem:5|h[Grey Thing]|h|r."), nil)
        eq(A.LootedGood("Kari receives loot: |cff1eff00|Hitem:2|h[Green Thing]|h|r."), nil, "not yours")
        -- (Forever's links: the quality as a number, 2026-12-08)
        eq(A.LootedGood("You receive loot: |cnIQ2:|Hitem:2::::::::1:1491:::::::::|h[Green Thing]|h|r."), 1)
        eq(A.LootedGood("You receive loot: |cnIQ1:|Hitem:4::::::::1:1491:::::::::|h[White Thing]|h|r."), nil)
        eq(A.LootedEpic("You receive loot: |cnIQ4:|Hitem:6::::::::1:1491:::::::::|h[Purple Thing]|h|r."), 1)
        eq(A.LootedEpic("You receive loot: |cnIQ3:|Hitem:3::::::::1:1491:::::::::|h[Blue Thing]|h|r."), nil)
        eq(A.LootedEpic("You receive loot: |cffa335ee|Hitem:6|h[Purple Thing]|h|r."), 1, "the old colors still")
        local p0 = ola:Points(PANDA)
        ola:Fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:2|h[Green Thing]|h|r.")
        w:RunTimers()
        ok(ola:Points(PANDA) > p0, "a like's points")
        local p1 = ola:Points(PANDA)
        ola:Fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:2|h[Green Thing]|h|r.")
        w:RunTimers()
        eq(ola:Points(PANDA), p1, "the next within two minutes: no more")
        eq(ola.ns.Personality.ById("skattejeger").like, "loot")
        for _, sid in ipairs({ 49, 127, 5135, 5154 }) do eq(ola.ns.Personality.MINOR_PINS[sid][3], "skattejeger", sid) end
    end)

    -- 2026-12-07: the icon names are from memory; one the client lacks gets the box, logged, and the probe lists it.
    test("an icon the client lacks: the box instead, logged once; /dp probe treasure lists it", function()
        local w, ola = H.Setup{ ola = { 5159 } }
        local T = ola.ns.Treasure
        ola.missingFiles = { [T.ZONES["Undercity"][2]] = true }
        eq(T.Icon("undercity"), T.FALLBACK)
        eq(T.Icon("durotar"), T.ZONES["Durotar"][2])
        eq(#ola:Log("icon missing: .*undercity"), 1)
        T.Icon("undercity")
        eq(#ola:Log("icon missing: .*undercity"), 1, "once")
        ola:Slash("probe treasure")
        ok(ola:Printed("treasure icons: 1 missing", true)); ok(ola:Printed("undercity:", true))
    end)
end
