-- Ukesbrevet (Menagerie/Letter.lua, 2026-12-06, the content pass §1): from Sunday evening on, your adopted pet's card
-- shows a letter about the week: places, bosses, playdates, wishes, points, what it liked best, its own voice.
return function(test, H)
    local eq, ok, no, match = H.eq, H.ok, H.no, H.match
    local PANDA = "s:5159"
    -- One of a line group's lines is in the letter (vars filled).
    local function Has(ola, letter, group, vars)
        vars = vars or {}
        vars.pet = vars.pet or "Panda Cub"
        for _, k in ipairs(ola.ns.Lines(group)) do
            if letter:find(ola.ns.T(k, vars), 1, true) then return true end
        end
        return false
    end

    -- A fresh week: Monday 28 September 2026, 10:00 (the harness starts the Monday before).
    local function Setup(traits)
        local w, ola = H.Setup{ ola = { 5159 }, journal = true }
        ola:Slash("adopter panda"); w:Run(5)
        ola:Traits(traits or { "gronnfinger", "glupsk" })
        w:SetDate(2026, 9, 28, 10, 0)
        ola:Reload(); w:Settle("day")
        -- (the week before's letter, due all this week: written already)
        local L = ola.ns.DB.char.letter or { weeks = {}, sent = {} }
        ola.ns.DB.char.letter = L
        L.sent[PANDA] = "20260921"
        return w, ola, ola.ns.Letter
    end

    test("the week's Monday and when its letter is due: Sunday from 18:00", function()
        local _, _, Letter = Setup()
        local mon = os.time({ year = 2026, month = 9, day = 28, hour = 10 })
        eq((Letter.Week(mon)), "20260928")
        eq((Letter.Week(mon + 6 * 86400)), "20260928", "its Sunday")
        eq((Letter.Week(mon + 7 * 86400)), "20261005", "the next Monday")
        local sun17 = os.time({ year = 2026, month = 10, day = 4, hour = 17 })
        local sun18 = os.time({ year = 2026, month = 10, day = 4, hour = 18 })
        eq(Letter.DueWeek(sun17), "20260921", "before Sunday evening: last week's")
        eq(Letter.DueWeek(sun18), "20260928", "from Sunday evening: this week's")
    end)

    test("counted as it happens, written at Sunday evening's first look at the card, once; the Brev tab has it", function()
        local w, ola, Letter = Setup()
        local A = ola.ns.Activity
        A:Emit("explore", 1, "Westfall"); A:Emit("explore", 1, "Duskwood")
        A:Emit("boss", 1, "Hogger")
        A:Emit("herb", 1); A:Emit("herb", 1); A:Emit("herb", 1)
        ola.ns.Bus:Fire("WISH_DONE")
        w:RunTimers()
        local t = Letter.Tally(PANDA)
        eq(t.places, 2); eq(t.bosses, 1); eq(t.wishes, 1)
        ok(t.points > 0, "points counted: " .. t.points)
        eq(t.liked.herb, 3, "its like (Grønnfinger: herbs)")
        -- Saturday: nothing yet.
        w:SetDate(2026, 10, 3, 20, 0)
        ola:OpenJournal(); ola:SelectPet(5159)
        eq(ola:CountPrinted("har skrevet et brev"), 0, "not before Sunday evening")
        -- Sunday 18:30: the letter.
        w:SetDate(2026, 10, 4, 18, 30)
        ola:SelectPet(5159); w:Run(1)
        eq(ola:CountPrinted("har skrevet et brev"), 1)
        local list = ola.ns.Story:Of(PANDA)
        local letter
        for _, e in ipairs(list) do if e.k == "letter" then letter = e.v end end
        ok(letter, "in its story")
        match(letter, "^[^\n]*Ola"); match(letter, "Panda Cub[^\n]*$")
        ok(letter:find("2", 1, true) and letter:lower():find("sted", 1, true), letter)
        ok(Has(ola, letter, "letter.bosses.one"), letter)
        ok(letter:find("herbs", 1, true), "the best: herbs")
        ok(Has(ola, letter, "letter.voice.gronnfinger") or Has(ola, letter, "letter.voice.glupsk")
            or Has(ola, letter, "letter.voice"), "its voice: its traits' or a general one")
        no(Has(ola, letter, "letter.first"), "not its first letter (last week's was written)")
        -- The Brev tab opened on it.
        local p = ola.ns.Story.panel
        ok(p and p:IsShown() and ola.ns.Story.tab == "letters")
        -- Once a week.
        ola:SelectPet(46); ola:SelectPet(5159); w:Run(1)
        eq(ola:CountPrinted("har skrevet et brev"), 1, "once")
    end)

    test("a quiet week still gets a letter; missed on Sunday, Monday's look brings last week's", function()
        local w, ola = Setup({ "latsabb", "kosete" })
        ola.ns.Activity:Emit("day", 1) -- (the week's only visit: its tally made)
        w:RunTimers()
        local t = ola.ns.Letter.Tally(PANDA)
        t.points, t.loyal = 0, 0
        w:SetDate(2026, 10, 5, 9, 0) -- Monday: last week's
        ola:OpenJournal(); ola:SelectPet(5159); w:Run(1)
        local letter
        for _, e in ipairs(ola.ns.Story:Of(PANDA)) do if e.k == "letter" then letter = e.v end end
        ok(letter and Has(ola, letter, "letter.quiet"), tostring(letter))
        ok(Has(ola, letter, "letter.voice.latsabb"), "Latsabb's voice")
    end)

    test("not your adopted pet's card, or a week it wasn't with you: no letter", function()
        local w, ola = Setup()
        w:SetDate(2026, 10, 4, 19, 0)
        ola.ns.Letter:OnActivity("explore", 1, "s:46")
        ola:OpenJournal(); ola:SelectPet(46); w:Run(1)
        eq(ola:CountPrinted("har skrevet et brev"), 0, "another pet's card")
        ok(ola.ns.Letter:Due(PANDA), "the panda's is due: it was with you (its day's visit)")
        local w2, kari = H.Setup{ ola = { 5159 }, journal = true }
        kari:Slash("adopter panda"); w2:Run(5)
        w2:SetDate(2026, 10, 4, 19, 0)
        kari.ns.DB.char.letter = nil
        eq(kari.ns.Letter:Due(PANDA), nil, "no tally this week: nothing to write")
    end)

    -- 2026-12-06, the user's first letter: "we didn't do much this week", counted from the update on a busy Sunday.
    test("a week seen only in part: said so; seen only in part with nothing in it: no letter", function()
        local w, ola = Setup()
        local t = ola.ns.Letter.Tally(PANDA)
        t.since = os.time({ year = 2026, month = 10, day = 3, hour = 22 }) -- (Saturday night)
        t.places, t.points, t.loyal = 3, 0, 0
        w:SetDate(2026, 10, 4, 19, 0)
        ola:OpenJournal(); ola:SelectPet(5159); w:Run(1)
        local letter
        for _, e in ipairs(ola.ns.Story:Of(PANDA)) do if e.k == "letter" then letter = e.v end end
        ok(letter and letter:find("bare en bit av uka", 1, true), tostring(letter))
        local w2, kari = Setup()
        local k = kari.ns.Letter.Tally(PANDA)
        k.since = os.time({ year = 2026, month = 10, day = 4, hour = 18 })
        k.places, k.bosses, k.plays, k.wishes, k.points, k.loyal, k.liked = 0, 0, 0, 0, 0, 0, {}
        w2:SetDate(2026, 10, 4, 19, 0)
        eq(kari.ns.Letter:Due(PANDA), nil, "nothing seen: no letter")
    end)

    -- The variety (2026-12-07, docs/letter-suggestions.md): sizes, the biggest four, shuffled, joined, compared,
    -- a PS from the week, the bond's tone.
    test("a big week: many-lines for big counts, the four biggest things only; Sjelevenn signs its own way", function()
        local w, ola, Letter = Setup()
        ola:SetBond(PANDA, 2300)
        local t = Letter.Tally(PANDA)
        t.places, t.bosses, t.plays, t.wishes, t.dungeons, t.quests, t.fish = 40, 30, 1, 1, 12, 2, 1
        ola:Dice(0.99) -- (no joiners, no PS, no season: the body alone)
        local text = Letter.Compose(PANDA, t, "20260928")
        ok(Has(ola, text, "letter.places.many", { n = 40 }), text)
        ok(Has(ola, text, "letter.bosses.many", { n = 30 }), text)
        ok(Has(ola, text, "letter.dungeons.many", { n = 12 }), text)
        no(Has(ola, text, "letter.fish.one"), "the small things left out")
        ok(Has(ola, text, "letter.sign.high"), "Sjelevenn's sign-off")
    end)

    test("joiners, a PS from the week, last week compared", function()
        local w, ola, Letter = Setup()
        local t = Letter.Tally(PANDA)
        t.places, t.bosses, t.falls, t.deaths = 3, 2, 1, 2
        ola:Dice(0) -- (every chance taken)
        local text = Letter.Compose(PANDA, t, "20260928", { places = 0, bosses = 1, since = 0, liked = {} })
        ok(Has(ola, text, "letter.more"), "busier than last week: " .. text)
        ok(Has(ola, text, "letter.ps.death", { n = 2 }) or Has(ola, text, "letter.ps.fall"), "a PS from the week")
        local joined = false
        for _, k in ipairs(ola.ns.Lines("letter.join")) do if text:find("\n" .. ola.ns.L[k] .. " ", 1, true) then joined = true end end
        ok(joined, "a joiner")
    end)

    test("the week's story first, one PS, the voice from every trait, a lone death, the years since adoption (2026-12-15)", function()
        local w, ola, Letter = Setup()
        local week = (Letter.Week(ola.ns.Now()))
        ola.ns.Story:Mine(PANDA, "treasure", "durotar")
        ola.ns.Story:Mine(PANDA, "level", 3)
        local t = Letter.Tally(PANDA)
        t.places, t.deaths = 2, 1
        ola:Dice(0) -- (every chance taken, the first of everything)
        local text = Letter.Compose(PANDA, t, week, nil, true)
        ok(Has(ola, text, "letter.levelup", { level = ola.ns.Bond.LEVELS[3][2] }), "a level beats a treasure: " .. text)
        no(Has(ola, text, "letter.treasure", { treasure = ola.ns.Treasure.Name("durotar") }), "one story line")
        ok(Has(ola, text, "letter.first"), "the first letter")
        ok(Has(ola, text, "letter.ps.death.one"), "one death: its own PS, not \"1 ganger\"")
        no(text:find("1 ganger", 1, true))
        -- The voice: the pool's last group is its last trait's (Glupsk, whose lines are a PS): no second PS then.
        ola:Dice(0, 99)
        text = Letter.Compose(PANDA, t, week)
        ok(Has(ola, text, "letter.voice.glupsk"), "a later trait speaks too: " .. text)
        eq(select(2, text:gsub("\nPS", "")), 1, "one PS")
        -- Two years on, the week of its adoption day.
        local r = ola.ns.Registry:MyRecord()
        local later = (Letter.Week(r.at + 2 * 365 * 86400 + 86400))
        ola:Dice(0)
        text = Letter.Compose(PANDA, { places = 1, liked = {}, since = 0 }, later)
        ok(Has(ola, text, "letter.adoptday.years", { years = "2 år" }), text)
        local _, id = ola.ns.Personality.Holiday(os.time({ year = 2026, month = 12, day = 24, hour = 12 }))
        eq(id, "1224", "a holiday's id, for its own lines")
    end)

    test("a joiner leaves a name's capitals alone", function()
        local w, ola, Letter = Setup()
        local t = Letter.Tally(PANDA)
        t.places, t.bosses, t.quests = 3, 2, 4
        t.zones = { ["Stranglethorn Vale"] = 20 }
        Letter.JOINS = 10 -- (a joiner on every line it can: the zone's among them)
        for pick = 1, 6 do
            ola:Dice(0, pick)
            local text = Letter.Compose(PANDA, t, "20260928")
            no(text:find("stranglethorn", 1, true), text)
        end
    end)

    test("a tally saved before the new counts came still makes a letter", function()
        local w, ola, Letter = Setup()
        ola:Dice(0)
        local old = { places = 2, bosses = 0, plays = 0, wishes = 0, points = 40, loyal = 0, liked = {}, since = 0 }
        local text = Letter.Compose(PANDA, old, "20260928", old)
        ok(text and #text > 0, "written")
    end)
end
