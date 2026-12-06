-- Ukesbrevet (Menagerie/Letter.lua, 2026-12-06, the content pass §1): from Sunday evening on, your adopted pet's card
-- shows a letter about the week: places, bosses, playdates, wishes, points, what it liked best, its own voice.
return function(test, H)
    local eq, ok, match = H.eq, H.ok, H.match
    local PANDA = "s:5159"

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
        match(letter, "^[^\n]*Ola"); match(letter, "Hilsen Panda Cub$")
        ok(letter:find("2 nye steder", 1, true) or letter:find("på 2 steder", 1, true), letter)
        ok(letter:find("boss falle", 1, true), letter)
        ok(letter:find("herbs", 1, true), "the best: herbs")
        ok(letter:find("PS: Jeg er sulten.", 1, true), "Glupsk's voice")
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
        ok(letter and (letter:find("rolig uke", 1, true) or letter:find("ikke så mye", 1, true)), tostring(letter))
        ok(letter:find("Jeg sov mest", 1, true), "Latsabb's voice")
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
end
