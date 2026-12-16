-- Small touches from the creative review of 2026-11-10 (docs/IDEAS.md):
-- details on the card, in the world and in chat. Flavor only.
return function(test, H)
    local eq, ok, no, match = H.eq, H.ok, H.no, H.match
    local PANDA = "s:5159"

    -- Ola with the panda (Glupsk) on the card, at a date and hour (the player's clock).
    local function Card(month, day, hour, traits)
        local w, ola = H.Setup{ ola = { 5159, 40 }, journal = true }
        ola:Traits(traits or { "glupsk" })
        ola.ns.PetMoves.species[5159] = { sleepHold = false, sleepUp = false, canSit = true }
        local t = os.date("*t", ola.ns.Now())
        t.month, t.day, t.hour, t.min, t.isdst = month, day, hour, 0, nil
        -- (forward: a clock going back would date our own bond before it began, which peers refuse)
        if os.time(t) < ola.ns.Now() then t.year = t.year + 1 end
        w:Skip(os.time(t) - ola.ns.Now())
        return w, ola
    end

    local function Count(c, card, tex)
        local n = 0
        for _, p in ipairs(card.decor.parts) do
            if p:IsShown() and p.icon.tex == c.ns.Decor.MEDIA .. tex then n = n + 1 end
        end
        return n
    end

    test("asleep on the card: a few Zzz rise; woken by a click, they go", function()
        local w, ola = Card(3, 2, 23)
        local card = ola:SelectPet(5159)
        eq(Count(ola, card, "zee"), 3)
        ola:Dice(0.9) -- (the click's hop, not its other move: Moves.HAPPY_TOO_CHANCE)
        ola.ns.Cuddle:Pet(card)
        eq(Count(ola, card, "zee"), 0, "awake")
        eq(ola.petActor.anim, 756, "and the hop plays on")
    end)

    -- The user, 2026-11-16: "click-reactions to trigger a random sound suitable for that companion".
    test("a click on the pet plays its own sound, one of its set; a soft click between, for a pet without one, or with the setting off", function()
        local w, ola = Card(3, 2, 14)
        local P = ola.ns.PetSounds
        local card = ola:SelectPet(5159)
        local set, mine = P.SETS.panda, {}
        for _, id in ipairs(set) do mine[id] = true end
        eq(P.SPECIES[5159], "panda")
        local function Files() return #(ola.soundFiles or {}) end
        local function Clicks() return #(ola.sounds or {}) end
        ola.ns.Cuddle:Pet(card)
        eq(Files(), 1); ok(mine[ola.soundFiles[1]], "the panda's")
        eq(ola.soundChannels[1], "SFX")
        eq(Clicks(), 0, "not the soft click as well")
        -- Clicked again at once: the soft click, not another of its sounds on top.
        ola.ns.Cuddle:Pet(card)
        eq(Files(), 1); eq(Clicks(), 1)
        -- Later, another: by chance, so over many clicks more than one of the set.
        local heard = {}
        for _ = 1, 30 do
            w:Run(ola.ns.Cuddle.SOUND_GAP + 0.1)
            ola.ns.Cuddle:Pet(card)
            heard[ola.soundFiles[Files()]] = true
        end
        eq(Files(), 31)
        local n = 0
        for id in pairs(heard) do ok(mine[id]); n = n + 1 end
        ok(n > 1, "a random one of its set")
        -- None of its files on this client: the soft click.
        ola.missingSounds = mine
        w:Run(2); ola.ns.Cuddle:Pet(card)
        eq(Files(), 31); eq(Clicks(), 2)
        ola.missingSounds = nil
        -- The setting off: only the soft click.
        ola.ns.DB.global.settings.petSounds = false
        w:Run(2); ola.ns.Cuddle:Pet(card)
        eq(Files(), 31); eq(Clicks(), 3)
        ola.ns.DB.global.settings.petSounds = true
        -- A pet without a set: the soft click.
        P.SPECIES[5159] = nil
        w:Run(2); ola.ns.Cuddle:Pet(card)
        eq(Files(), 31); eq(Clicks(), 4)
    end)

    -- The user, 2026-11-16: the pets stand by their feet and are smaller on average, "shrink that one as well".
    test("a click pets the pet only around where it stands on the card: the middle, above its shadow", function()
        local w, ola = H.Setup{ ola = { 40 } }
        local C = ola.ns.Cuddle
        local m = ola.env.CreateFrame("Frame")
        m.geo = { l = 100, r = 500, t = 500, b = 100 } -- (400 x 400 on the screen, scale 1)
        ok(C:OnPet(m, 300, 250), "on the pet")
        for _, at in ipairs({ { 300 - 0.25 * 400, 250, "left of it" }, { 300 + 0.25 * 400, 250, "right of it" },
            { 300, 100 + 0.08 * 400, "under its shadow" }, { 300, 100 + 0.7 * 400, "high over it" } }) do
            no(C:OnPet(m, at[1], at[2]), at[3])
        end
        ok(C.AREA[2] - C.AREA[1] <= 0.4 and C.AREA[4] <= 0.6, "smaller than it was (0.22-0.78 across, up to 0.75)")
    end)

    test("the pets' sounds: every species in the journal's data has a row, a set of file ids or quiet", function()
        local w, ola = H.Setup{ ola = { 40 } }
        local P, species = ola.ns.PetSounds, ola.ns.Companions.species
        local used = {}
        for sid in pairs(species) do
            ok(P.SPECIES[sid] ~= nil, "species " .. sid .. " has no row in Data/PetSounds.lua (a set's name, or false)")
        end
        for sid, name in pairs(P.SPECIES) do
            ok(species[sid], "species " .. sid)
            if name then ok(P.SETS[name], sid .. ": no set " .. tostring(name)); used[name] = true end
        end
        for name, set in pairs(P.SETS) do
            ok(#set > 0, name)
            for _, id in ipairs(set) do ok(type(id) == "number" and id > 0, name) end
            ok(used[name], name .. ": no pet uses it")
        end
    end)

    test("a cuddle's hearts come with the pet's own particle", function()
        local w, ola = Card(3, 2, 14, { "dykker" })
        local card = ola:SelectPet(5159)
        ola.ns.Cuddle:Pet(card)
        local h = card.cuddle.hearts
        eq(h[1].icon.tex, ola.ns.Decor.MEDIA .. "heart")
        eq(h[2].icon.tex, ola.ns.Decor.MEDIA .. "bubble", "a Dykker: bubbles")
        -- Its personality still a surprise: the family's.
        ola.ns.Personality.Known = function() return false end
        ola.ns.Cuddle:Pet(card)
        no(card.cuddle.hearts[2].icon.tex == ola.ns.Decor.MEDIA .. "bubble")
    end)

    test("a trait's particles double on a day its liked activity happened", function()
        local w, ola = Card(3, 2, 14, { "glupsk" })
        local card = ola:SelectPet(5159)
        local before = Count(ola, card, "crumb")
        ok(before > 0)
        ola:Summon(40)
        ola:Fire("QUEST_TURNED_IN", 1)
        card = ola:SelectPet(40); card = ola:SelectPet(5159)
        eq(Count(ola, card, "crumb"), before, "a quest with another pet out: not this one's")
        ola:Summon(5159)
        ola:Fire("QUEST_TURNED_IN", 1)
        card = ola:SelectPet(40); card = ola:SelectPet(5159)
        eq(Count(ola, card, "crumb"), before * 2, "with it out: lively")
    end)

    test("the seasons and a few days of the year on every card", function()
        local function Kinds(month, day, hour, min)
            local w, ola = Card(month, day, hour, {})
            if min then w:Skip(min * 60) end
            local seen = {}
            for _, s in ipairs(ola.ns.Decor:Specs("s:40", 1, ola.ns.Now())) do seen[s.kind] = s end -- (a cat: no leaves of its own)
            return seen
        end
        ok(Kinds(10, 12, 14).leaf, "autumn leaves"); ok(Kinds(4, 20, 14).clover, "spring"); ok(Kinds(7, 1, 14).butterfly)
        ok(Kinds(12, 3, 14).snow)
        local may = Kinds(5, 17, 14).confetti
        ok(may and type(may.color[1]) == "table", "17. mai: red, white and blue")
        ok(Kinds(6, 23, 20).ember, "sankthans")
        ok(Kinds(12, 31, 23, 55).spark, "the turn of the year"); no(Kinds(12, 31, 22).spark)
        no(Kinds(3, 2, 14).leaf)
        -- The seasons are the faintest touch: one particle, half seen, last (the first to go).
        local w, ola = Card(10, 12, 14, { "glupsk" })
        local list = ola.ns.Decor:Specs(PANDA, 1, ola.ns.Now())
        eq(list[#list].kind, "leaf"); eq(list[#list].n, 1); ok(list[#list].alpha < 0.5)
    end)

    test("a full day's bond: your pet sits on the card, content", function()
        local w, ola = Card(3, 2, 14)
        ola:Slash("adopter panda")
        w:Run(5)
        local today, max = ola.ns.Bond:Today(PANDA)
        ola.ns.DB.char.bondToday.pets[PANDA].total = max
        ola:SelectPet(5159)
        w:Run(ola.ns.Moves.SIT_AFTER + 2)
        eq(ola.petActor.anim, 97, "sitting")
    end)

    test("a wish come true: a happy hop the first time the card shows it", function()
        local w, ola = Card(3, 2, 14)
        ola:Slash("adopter panda")
        w:Run(5)
        ola.ns.DB.char.wish = { day = ola.ns.Today(), pet = PANDA, id = "herb", done = true }
        ola.ns.Moves:Owe(PANDA, "joy") -- (as Wish:Grant does)
        ola:SelectPet(40)
        ola:SelectPet(5159)
        w:Run(ola.ns.Moves.SETTLE + 0.1)
        eq(ola.petActor.anim, 756, "hop")
        w:Run(3)
        eq(ola.petActor.anim, 0)
        ola:SelectPet(40); ola:SelectPet(5159)
        w:Run(1)
        eq(ola.petActor.anim, 0, "once")
    end)

    -- Ola with her Bombay Cat out (a cat), Kari in the guild; the dice say yes.
    local function Cat()
        local w, ola, kari = H.Setup{ ola = { 40, 5159 }, kari = { 46, 5159 }, journal = true }
        ola:Summon(40)
        ola:Dice(0)
        ola:QuirksNow()
        return w, ola, kari
    end

    test("/dp klapp: the pet answers in its family's voice, for you only", function()
        local w, ola = Cat()
        ola:Slash("klapp")
        ok(ola:Printed("Bombay Cat maler: «mrrr ... mjau».", true))
        ola:Target({ species = 5159, owner = "Kari Berg" })
        ola.ns.Scenes.Families = function() return {} end
        ola:ClearPrinted()
        ola:Slash("klapp")
        eq(#ola.printed, 0, "a family without a voice says nothing")
    end)

    test("hovering a companion: hearts in its holder's bond tier", function()
        local w, ola, kari = Cat()
        local Fx = ola.ns.Fx
        eq(Fx:HeartColor(46, "Kari Berg"), Fx.PINK, "nobody's: pink")
        kari:Slash("adopter kitten")
        w:Run(5)
        local now = ola.ns.Now()
        ola.ns.DB:Guild().life["s:46"] = { ["Kari Berg"] = { p = 600, f = now - 100 * 86400, t = now } }
        eq(Fx:HeartColor(46, "Kari Berg"), Fx.ROSE, "level 4: a deeper rose (its own: the card's silver read as white, 2026-11-12)")
        ola.ns.DB:Guild().life["s:46"]["Kari Berg"].p = 1500
        eq(Fx:HeartColor(46, "Kari Berg"), Fx.GOLD)
        eq(Fx:HeartColor(46, "Per Hansen"), Fx.PINK, "someone else's kitten")
    end)

    test("meeting a cousin, or someone who once cared for your pet", function()
        local w, ola, kari = Cat()
        ola:Hover({ species = 46, owner = "Kari Berg" })
        w:RunTimers()
        ok(ola:Printed("Bombay Cat og Kari Berg sitt dyr snuser forsiktig", true), "two cats: cousins")
        -- Kari cared for the Bombay Cat once (your adopted one: the egg is for that pet).
        ola:Slash("adopter bombay")
        w:Run(5)
        local now = ola.ns.Now()
        ola.ns.DB:Guild().life["s:40"] = { ["Kari Berg"] = { p = 120, f = now - 30 * 86400, t = now - 86400 } }
        ola.ns.DB.char.quirkAt = nil
        ola:Hover({ species = 5159, owner = "Kari Berg" })
        w:RunTimers()
        ok(ola:Printed("Bombay Cat kjenner igjen Kari Berg!", true))
    end)

    test("your pet is the guild's pet of the day: a line after login, a gold crown on its card", function()
        local w, ola = H.Setup{ ola = { 5159 }, journal = true }
        ola:Slash("adopter panda")
        w:Run(5)
        ola:Reload()
        w:Settle("day")
        ok(ola:Printed("Panda Cub er dagens dyr", true) or ola:Printed("Panda Cub har fått krone", true),
            "one of its lines (variants from 2026-12-06)")
        ola:OpenJournal()
        local card = ola:SelectPet(5159)
        ok(card.crown:IsShown())
        match(card.crown.icon.tex, "crown$")
        eq(card.crown.points[1][1], "TOPLEFT", "its own corner without a cake")
        match(ola:TipOf(card.crown).text, "Panda Cub er dagens dyr i guilden%.")
        for _, s in ipairs(ola.ns.Decor:Specs(PANDA, 1, ola.ns.Now())) do no(s.kind == "halo", "no halo") end
        -- With a cake that day: beside it.
        card.cake:Show()
        ola.ns.Crown:Update(card, PANDA)
        eq(card.crown.points[1][2], card.cake)
        ola.ns.Bonds.PetOfTheDay = function() return nil end
        ola:SelectPet(5159)
        no(card.crown:IsShown(), "another day")
    end)

    test("petting reacts only to clicks where the pet stands, not anywhere on the card", function()
        local w, ola = H.Setup{ ola = { 5159 }, journal = true }
        local card = ola:SelectPet(5159)
        local m, d = card.model, card.cuddle
        m.geo = { l = 300, r = 700, t = 700, b = 300 } -- (400 by 400 on the screen)
        local function Click(x, y)
            ola.cursor = { x, y }
            ola.ns.Cuddle:Stop(card)
            m.scripts.OnMouseDown(m); m.scripts.OnMouseUp(m)
            return d.ripple:IsShown()
        end
        ok(Click(500, 420), "on the pet")
        no(Click(320, 680), "the top left corner")
        no(Click(690, 420), "the right edge")
        no(Click(500, 690), "high above it")
    end)

    test("the explore chip names the last place you discovered together", function()
        local w, ola = H.Setup{ ola = { 5159 }, journal = true }
        ola:Slash("adopter panda")
        w:Run(5)
        ola:Set("zone", "Westfall"):Set("map", 1436)
        ola.ns.Activity:CheckPlace()
        eq(ola.ns.DB.char.lastPlace[PANDA], "Westfall")
        local card, found = ola:SelectPet(5159), false
        for _, chip in ipairs(card.stats.chips) do
            if chip:IsShown() and chip.id == "explore" then
                found = true
                match(ola:TipOf(chip).text, "Sist oppdaget sammen: Westfall")
            end
        end
        ok(found, "the chip is there")
    end)

    -- Ola with her Bombay Cat adopted and out, its traits given; the dice say yes, at once.
    local function Eggs(traits)
        local w = H.World()
        local ola = w:AddClient("Ola Nord", { pets = { 40 } })
        ola:Companions{ [40] = { a = true, t = { "cat" } } }
        ola:Traits(traits or { "glupsk", "rampete" }, 40)
        w:Settle("hello")
        ola:Slash("debug off")
        ola:Slash("adopter bombay")
        w:Run(40)
        local Q = ola.ns.Quirks
        ola:Dice(0)
        ola:QuirksNow()
        local function At(y, m, d, h, min)
            w:SetDate(y, m, d, h, min or 0)
            ola.ns.DB.char.quirkAt = nil
        end
        return w, ola, At, Said
    end

    test("Easter Sunday, the clocks changing", function()
        local Q = H.Setup{ ola = { 40 } }
        local w, ola, At, Said = Eggs()
        eq(ola.ns.Quirks.Easter(2026), "0405"); eq(ola.ns.Quirks.Easter(2027), "0328"); eq(ola.ns.Quirks.Easter(2028), "0416")
        At(2027, 3, 28, 12)
        ola.ns.Activity:Emit("day")
        ok(ola:Said("påske"), "Easter")
        -- The clocks: a day whose DST differs from the day before (none in a time zone without it).
        local t = os.time({ year = 2027, month = 1, day = 1, hour = 12 })
        for _ = 1, 365 do
            if os.date("*t", t).isdst ~= os.date("*t", t - 86400).isdst then break end
            t = t + 86400
        end
        if os.date("*t", t).isdst ~= os.date("*t", t - 86400).isdst then
            w:Skip(t - w:ServerTime())
            ola.ns.Activity:Emit("day")
            ok(ola:Said("Klokka ble stilt i natt"))
        end
    end)

    test("Fredagstaco for a Glupsk or a cat, Lørdagsgodt and Monday blues for a Helgetroll, 13:37", function()
        local w, ola, At, Said = Eggs({ "glupsk", "rampete" })
        At(2027, 3, 5, 18) -- a Friday evening
        ola.ns.Activity:Emit("herb")
        ok(ola:Said("vil bare ha osten"), "a cat (Bombay): its own line, the dice low")
        At(2027, 3, 9, 13, 37)
        ola.ns.Activity:Emit("herb")
        ok(ola:Said("13:37"))
        w, ola, At, Said = Eggs({ "helgedyr", "rampete" })
        At(2027, 3, 6, 15) -- Saturday
        ola.ns.Activity:Emit("herb")
        ok(ola:Said("lørdagsgodt"))
        At(2027, 3, 8, 12) -- Monday
        ola.ns.Activity:Emit("day")
        ok(ola:Said("Det er mandag"))
    end)

    test("a hundred jumps, a long nap, an early morning (a Nattugle's own line)", function()
        local w, ola, At, Said = Eggs({ "hoppetass", "nattugle" })
        At(2027, 3, 9, 6)
        ola.ns.Activity:Emit("day")
        ok(ola:Said("har ikke lagt seg ennå"), "a Nattugle at six")
        -- (a share of mornings, 2026-11-19: an early riser heard it every day; the day's roll lost, no line)
        ola:Dice(0.9); ola:ClearPrinted()
        At(2027, 3, 10, 6)
        ola.ns.Activity:Emit("day")
        no(ola:Said("har ikke lagt seg ennå"), "the roll lost")
        ola:Dice(0)
        ola.ns.DB.char.activity.jump = { total = 9, mine = 9, today = 9, day = ola.ns.Today(), pets = {} }
        ola.ns.Activity:Emit("jump")
        ok(ola:Said(ola.ns.L["egg.hopp.hoppetass.1"]:gsub("{pet} ", "")), "a Hoppetass: a hundred jumps, its own line")
        ola.ns.DB.char.quirkAt = nil
        ola.ns.DB.char.activity.nap = { total = 4, mine = 4, today = 4, day = ola.ns.Today(), pets = {} }
        ola.ns.Activity:Emit("nap")
        ok(ola:Said("tenkt å bli her for godt"))
    end)

    test("jumps: a hundred in a day now and then, a thousand always, ten thousand with your pet once (a secret achievement)", function()
        local w, ola, At = Eggs({ "glupsk", "rampete" })
        At(2027, 3, 9, 12)
        local A = ola.ns.Activity
        local function Jumps(today, mine)
            ola.ns.DB.char.activity.jump = { total = mine - 1, mine = mine - 1, today = today - 1, day = ola.ns.Today(), pets = {} }
            A:Emit("jump")
            w:RunTimers()
        end
        local function Egg(id) return ola:Eggs(id) end
        ola:Dice(0.5)
        Jumps(10, 10)
        eq(Egg("hopp"), 0, "a hundred: the day's roll lost (8% of days)")
        At(2027, 3, 10, 12)
        ola:Dice(0)
        Jumps(10, 20)
        eq(Egg("hopp"), 1, "the next day's won")
        no(ola:Said("hundre"), "and no number in it")
        ola:Dice(0.99)
        Jumps(100, 110)
        eq(Egg("tusenhopp"), 1, "a thousand in a day: always")
        local function Listed()
            for _, row in ipairs(ola.ns.Achievements:Rows()) do if row.id == "jump:10000" then return row end end
        end
        Jumps(101, 999)
        no(Listed(), "ten thousand: not on the page before it's earned")
        eq(Egg("titusenhopp"), 0)
        Jumps(102, 1000)
        eq(Egg("titusenhopp"), 1, "the ten thousandth jump with the adopted pet")
        w:RunTimers()
        ok(Listed() and Listed().got, "and the achievement, listed once earned")
        Jumps(103, 1001)
        eq(Egg("titusenhopp"), 1, "once")
        -- At least, not exactly (review 2026-11-19): the hundredth of a day passed with no pet out still counts
        -- at the next with one, and a character already past ten thousand gets the egg at its next jump.
        At(2027, 3, 11, 12)
        Jumps(150, 1500)
        eq(Egg("tusenhopp"), 2, "a thousand passed: still the day's")
        Jumps(151, 1501)
        eq(Egg("tusenhopp"), 2, "once a day")
        local w2, kari, At2 = Eggs({ "glupsk", "rampete" })
        At2(2027, 3, 9, 12)
        kari.ns.DB.char.activity.jump = { total = 1499, mine = 1499, today = 3, day = kari.ns.Today(), pets = {} }
        kari.ns.Activity:Emit("jump"); w2:RunTimers()
        eq(kari:Eggs("titusenhopp"), 1, "past it already: at the next jump")
    end)

    test("named after you, or after another pet in the park", function()
        local w, ola, kari = H.Setup{ ola = { 5159 }, kari = { 40 } }
        ola:QuirksNow()
        ola:Slash("adopter panda"); kari:Slash("adopter bombay")
        w:Run(5)
        local now = ola.ns.Now()
        ola.ns.DB:Guild().life["s:5159"] = { ["Ola Nord"] = { p = 300, f = now - 30 * 86400, t = now } }
        ola:Slash("navn Ola")
        w:RunTimers()
        ok(ola:Printed("heter det samme som deg", true))
        ola.ns.DB:Guild().names["s:40"] = { ["Kari Berg"] = { n = "Pus", at = now } }
        ola.ns.Registry:Changed()
        ola:Slash("navn Pus")
        w:RunTimers()
        ok(ola:Printed("to «Pus» i parken", true))
    end)

    test("a chip reaching a round number today wears a gold ring, with a line in its tooltip", function()
        local w, ola = H.Setup{ ola = { 5159 }, journal = true }
        ola:Slash("adopter panda")
        w:Run(5)
        ola.ns.DB.char.activity.quest = { total = 48, mine = 48, today = 0, day = ola.ns.Today(), pets = { [PANDA] = 48 } }
        local function Chip()
            local card = ola:SelectPet(5159)
            for _, c in ipairs(card.stats.chips) do if c:IsShown() and c.id == "quest" then return c end end
        end
        no(Chip().ring:IsShown(), "48: nothing round, and old counts never light up")
        ola:Fire("QUEST_TURNED_IN", 1)
        no(Chip().ring:IsShown())
        ola:Fire("QUEST_TURNED_IN", 1)
        local chip = Chip()
        ok(chip.ring:IsShown(), "50")
        match(ola:TipOf(chip).text, "Rundt tall i dag: 50!")
        w:SkipDays(1)
        no(Chip().ring:IsShown(), "for the day")
    end)

    test("Kjenner deg ut og inn: every dislike of your adopted pet found out, and its minor like and dislike", function()
        local w, ola, At, Said = Eggs({ "glupsk", "kosete" }) -- a cat: dislikes the water
        local A, P = ola.ns.Achievements, ola.ns.Personality
        local _, list = P:Dislikes("s:40")
        eq(#list, 1)
        eq(table.concat({ P:Minor("s:40") }, " "), "hearth pvp", "the Bombay's minor ones (Data/Unlocks.lua)")
        no(A:Got("dislikes"))
        local m = w:Mark()
        ola:Fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
        w:RunTimers()
        ok(ola.ns.Moves:Owed("s:40", "sulk"), "it sulks on its card (Moves)")
        no(A:Got("dislikes"), "the major one only: not yet (2026-11-12)")
        -- Your bond at level 6: the minor like is known, and the minor dislike can be found.
        -- (straight into the entry: Bond:Add keeps within the days so far, Registry.LifeCap)
        ola.ns.Registry:Life("s:40", "Ola Nord").p = ola.ns.Bond.LEVELS[6][1]
        no(A:Got("dislikes"), "the minor dislike not seen yet")
        ola.ns.Activity:Emit("pvp", 1)
        w:RunTimers()
        ok(A:Got("dislikes"), "found it all")
        local told = false
        for i = m + 1, #w.wire do
            local e = w.wire[i]
            if e.kind == "ACH_EARNED" and table.concat(e.msg.a or {}, " "):find("dislikes", 1, true) then told = true end
        end
        ok(told, "news")
    end)

    test("Kjenner deg ut og inn earned under the old rule is taken back (char migration 2), as news when earned again", function()
        local w = H.World()
        local c = w:AddClient("Ola Nord", { login = false })
        c.saved.DyreparkenCharDB = { schema = 1, ach = { got = { dislikes = { at = 1794000000 }, other = { at = 1 } },
            seen = { dislikes = true } } }
        c:Login()
        local db = c.env.DyreparkenCharDB
        eq(db.schema, c.ns.DB.CHAR_SCHEMA)
        eq(db.ach.got.dislikes, nil)
        ok(db.ach.got.other, "the others stay")
        ok(db.ach.seen.dislikes, "seen: earning it again is news")
    end)

    test("the park's birthday: a year after the guild's first adoption, a line and confetti on every card", function()
        local w, ola, kari = H.Setup{ ola = { 5159 }, kari = { 40 } }
        kari:Slash("adopter bombay")
        w:Run(5)
        local born = select(3, kari.ns.Registry:Status("s:40")).at
        no(ola.ns.Bonds:ParkBirthday(), "not before its first birthday")
        w:SkipDays(365)
        ola:Reload()
        w:Settle("day")
        eq(ola.ns.DB:Guild().born, born)
        ok(ola:Printed("Dyreparken fyller 1 år i dag!", true))
        local confetti
        for _, s in ipairs(ola.ns.Decor:Specs(PANDA, 1, ola.ns.Now())) do if s.kind == "confetti" then confetti = s end end
        ok(confetti, "confetti")
        w:SkipDays(1)
        no(ola.ns.Bonds:ParkBirthday())
    end)

    test("playdates: a best friend in the bond's tooltip, inseparable at five; three friends at once is a party", function()
        local w, ola, kari = H.Setup{ ola = { 5159 }, kari = { 40 }, journal = true }
        w:AddMember("Per Hansen", 0); w:AddMember("Liv Lund", 0)
        ola.ns.Guild:Refresh(true)
        w:Run(1)
        ola:Slash("adopter panda")
        w:Run(5)
        ola:QuirksNow()
        local P = ola.ns.Playdate
        P.Near = function() return true end -- (no group here; range has its own test, 28_multibond)
        for day = 1, 5 do
            P:Heard("Kari Berg", "s:40")
            if day < 5 then w:SkipDays(1) end
        end
        ok(ola:Printed("Panda Cub og Bombay Cat leker alltid sammen i parken nå.", true))
        P:Heard("Per Hansen", "s:46")
        local owner, theirs, n = P:BestFriend(PANDA)
        eq(owner, "Kari Berg"); eq(theirs, "s:40"); eq(n, 5)
        local card = ola:SelectPet(5159)
        match(ola:TipOf(card.bond).text, "Beste lekevenn: Bombay Cat %(Kari Berg%), 5 lekedater")
        -- Kari, Per and Liv within ten minutes: a party, once a day.
        P:Heard("Liv Lund", "s:72")
        w:RunTimers()
        ok(ola:Printed("Full fest: 4 dyr fra parken samlet!", true), "three of theirs and ours")
    end)

    test("home by name: the hearth line names where you're bound; pets feel at home in their family's places", function()
        local w, ola, At, Said = Eggs({ "hjemlengsel", "rampete" }) -- likes going home
        ola:Set("home", "Goldshire")
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 8690)
        ok(ola:PrintedLine("activity.hearth.flavor_home", { pet = "Bombay Cat", home = "Goldshire" }))
        -- Not every time (the review of 2026-11-28 C1): the general lines too.
        ola.ns.Bond.HOME_LINE = 0
        w:SkipDays(1); ola:Dice()
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 8690)
        ola:LinesOut()
        ok(ola:Printed("Bombay Cat er glad for å være hjemme!", true), "a general one")
        ola.ns.Bond.HOME_LINE = 0.4
        ola:Set("home", nil)
        w:SkipDays(1)
        ola:Dice()
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 8690)
        ola:LinesOut() -- (bond lines one at a time: Bonds.LINE_GAP)
        ok(ola:Printed("Bombay Cat er glad for å være hjemme!", true), "no bind location: the plain line")
        -- A cat, the first time in Winterspring.
        ola.ns.Activity:Emit("explore", 1, "Winterspring")
        ok(ola:Said("Bombay Cat føler seg hjemme i Winterspring!"))
        ola.ns.Activity:Emit("explore", 1, "Westfall")
        no(ola:Said("hjemme i Westfall"), "not a cat's place")
    end)

    -- 2026-11-19, the user: "Pets should receive bond points when petted by other guild members (+1) ... 5 min CD and
    -- not beyond the daily cap"; any pet of yours out, the cooldown per guildmate.
    test("a guildmate's /klapp on your pet: hearts, a line and +1, once every five minutes from each, within the day", function()
        local w, ola, kari = H.Setup{ ola = { 5159, 46 }, kari = { 40 }, world = { members = H.FOLK } }
        local PANDA, KITTEN = "s:5159", "s:46"
        ok(ola:Listening("CHAT_MSG_EMOTE"), "heard always: no event says a pet of ours came out")
        ola:Slash("adopter panda")
        w:Run(5)
        ola:Summon(5159)
        local function Pat(c, species)
            c:Target({ species = species, owner = "Ola Nord" })
            c:Chat("/klapp")
            local said
            for _, m in ipairs(w.chat) do if m.from == c.name and m.chan == "EMOTE" then said = m.text end end
            ola:Fire("CHAT_MSG_EMOTE", said, c.name)
        end
        local before = ola:Points(PANDA)
        Pat(kari, 5159)
        ok(ola:PrintedLine("pat.thanks", { pet = "Panda Cub", who = "Kari Berg" }))
        eq(ola:Points(PANDA) - before, 1, "+1")
        ola:ClearPrinted()
        Pat(kari, 5159)
        eq(#ola.printed, 0, "not again so soon")
        eq(ola:Points(PANDA) - before, 1, "nor its point")
        -- Another guildmate: theirs counts at once (the cooldown is each guildmate's).
        local per = w:AddClient("Per Hansen", { pets = { 42 } })
        w:Run(15)
        Pat(per, 5159)
        eq(ola:Points(PANDA) - before, 2, "Per's pat, at once")
        ola:Fire("CHAT_MSG_EMOTE", "klapper Kari Berg sin Bombay Cat.", "Per Hansen")
        eq(ola:Points(PANDA) - before, 2, "someone else's pet")
        ola:Fire("CHAT_MSG_EMOTE", "klapper Ola Nord sin Panda Cub.", "Fremmed Person")
        eq(ola:Points(PANDA) - before, 2, "not a guildmate")
        w:Run(ola.ns.Bonds.PAT_AGAIN + 1)
        Pat(kari, 5159)
        eq(ola:Points(PANDA) - before, 3, "five minutes on: Kari's again")
        -- A pet of yours you haven't adopted: the same (its rate rounded up: 1).
        ola:Summon(46)
        local kitten = ola:Points(KITTEN)
        w:Run(ola.ns.Bonds.PAT_AGAIN + 1)
        Pat(kari, 46)
        ok(ola:PrintedLine("pat.thanks", { pet = "White Kitten", who = "Kari Berg" }))
        eq(ola:Points(KITTEN) - kitten, 1, "a pet not adopted too")
        -- Not past the day's limit.
        ola:Summon(5159)
        ola.ns.DB.char.bondToday = { day = ola.ns.Today(), pets = { [PANDA] = { got = { herb = 25 }, total = 75 } } }
        before = ola:Points(PANDA)
        w:Run(ola.ns.Bonds.PAT_AGAIN + 1)
        Pat(kari, 5159)
        ok(ola:PrintedLine("pat.thanks", { pet = "Panda Cub", who = "Kari Berg" }), "still glad")
        eq(ola:Points(PANDA) - before, 0, "a full day: no more")
        -- No pet out: nothing.
        ola:Summon(nil)
        ola:ClearPrinted()
        w:Run(ola.ns.Bonds.PAT_AGAIN + 1)
        ola:Fire("CHAT_MSG_EMOTE", "klapper Ola Nord sin Panda Cub.", "Kari Berg")
        eq(#ola.printed, 0, "no pet out")
    end)

    test("a rare wish: a guildmate's /klapp, only with guildmates about lately; done by one", function()
        local w, ola, kari = H.Setup{ ola = { 5159 }, kari = { 40 } }
        local PANDA, W = "s:5159", ola.ns.Wish
        ola:Slash("adopter panda")
        w:Run(5)
        ola:Summon(5159)
        -- Over many days, about one in PAT_EVERY; never without company.
        local days, with, without = 200, 0, 0
        local t = os.time({ year = 2027, month = 1, day = 1, hour = 12 })
        ola.ns.DB.char.company = nil
        for i = 1, days do
            if W:For(PANDA, os.date("%Y%m%d", t + i * 86400)) == "patted" then without = without + 1 end
        end
        eq(without, 0, "nobody about: never")
        ola.ns.DB.char.company = ola.ns.Now()
        for i = 1, days do
            if W:For(PANDA, os.date("%Y%m%d", t + i * 86400)) == "patted" then with = with + 1 end
        end
        ok(with >= days / W.PAT_EVERY / 2 and with <= days / W.PAT_EVERY * 2, "about one day in ten: " .. with)
        -- Today's wish it is: a guildmate's pat makes it come true.
        ola.ns.DB.char.wish = { day = ola.ns.Today(), pet = PANDA, id = "patted", done = false }
        W:Arm()
        ola:OpenJournal()
        ola:SelectPet(5159)
        ok(ola:Visible(ola.ns.Wish.Line(W:Today())), "its line on the card")
        kari:Target({ species = 5159, owner = "Ola Nord" })
        kari:Chat("/klapp")
        ola:Fire("CHAT_MSG_EMOTE", "klapper Panda Cub (Ola Nord sin Panda Cub).", "Kari Berg")
        ok(W:Today().done, "done")
        ok(ola:PrintedLine("wish.granted", { pet = "Panda Cub", activity = "en klapp fra guilden", n = 10 }))
    end)

    test("the card hints at dislikes not found out yet; easter eggs found add up to achievements", function()
        local w, ola, At, Said = Eggs({ "glupsk", "rampete" }) -- a cat: dislikes the water
        ola:OpenJournal()
        local card = ola:SelectPet(40)
        match(ola:About("s:40", "personality").text, "Det er noe Bombay Cat ikke liker%. Hva kan det være%?")
        ola:Fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
        w:RunTimers()
        no(ola:About("s:40", "personality").text:find("Hva kan det være"), "all found: no hint")
        -- Ten different eggs: Påskeegghøne.
        local A = ola.ns.Achievements
        for i = 1, 9 do ola.ns.DB.char.eggs["x" .. i] = { n = 1 } end
        no(A:Got("eggs:10"))
        At(2027, 3, 9, 13, 37)
        ola.ns.Activity:Emit("herb")
        w:RunTimers()
        ok(A:Got("eggs:10"), "the tenth")
        no(A:Got("eggs:25"))
    end)

    test("every family is in the background gallery and has a scene, a tint and an ambience", function()
        local w, ola = H.Setup{ ola = {} }
        local slots = {}
        for _, s in ipairs(ola.ns.SceneGallery.MODES.bg.slots) do slots[s] = true end
        local frames = {}
        for _, s in ipairs(ola.ns.SceneGallery.MODES.frames.slots) do frames[s] = true end
        for _, family in ipairs(ola.ns.Scenes.ORDER) do
            ok(slots[family], family .. " in /dp probe bg")
            ok(frames["border." .. family], family .. " in /dp probe frames")
            ok(ola.ns.Scenes.BY_FAMILY[family], family .. ": a scene")
            ok(ola.ns.Scenes.TINT[family], family .. ": a tint")
            ok(ola.ns.Decor.FAMILY[family], family .. ": an ambience")
            ok(ola.ns.AchTexts.generic.families[family], family .. ": its name in the plural (Parken)")
        end
    end)

    test("together: bosses, honorable kills and quests with your adopted pet out, in high numbers", function()
        local w, ola = H.Setup{ ola = { 5159, 46 } }
        ola:Slash("adopter panda")
        w:Run(5)
        local A = ola.ns.Achievements
        ola.ns.DB.char.activity.boss = { total = 49, mine = 49, today = 0, day = ola.ns.Today(), pets = {} }
        ola:Summon(46)
        ola:Fire("ENCOUNTER_END", 1, "Hogger", 1, 5, 1)
        w:Run(1)
        no(A:Got("boss:50"), "another pet out: not with your adopted one")
        ola:Summon(5159)
        ola:Fire("ENCOUNTER_END", 2, "Van Cleef", 1, 5, 1)
        w:Run(1)
        ok(A:Got("boss:50"), "the fiftieth with the panda")
        no(A:Got("boss:250"))
    end)

    test("your pet's card shows the gains since you last looked: the bar grows, the numbers rise", function()
        local w, ola = H.Setup{ ola = { 5159 }, journal = true }
        ola:Slash("adopter panda")
        w:Run(5)
        local card = ola:SelectPet(5159)
        local b = card.bond
        local before = ola.ns.Registry:Life(PANDA, "Ola Nord").p
        eq(ola.ns.DB.char.bondLook[PANDA], before, "what the card showed")
        ola:CloseJournal()
        ola.ns.Bond:Add(5); ola.ns.Bond:Add(10)
        eq(#ola.ns.DB.char.bondGains[PANDA], 2, "kept for the next look")
        ola:OpenJournal()
        card = ola:SelectPet(5159)
        eq(b.value, before, "the bar starts where it was")
        w:Run(ola.ns.BondBar.GROW.delay + 0.01)
        local shown = {}
        for _, f in ipairs(b.numbers) do if f:IsShown() then shown[#shown + 1] = f.text.text end end
        eq(shown[1], "+5")
        w:Run(ola.ns.BondBar.NUMBER_EVERY)
        shown = {}
        for _, f in ipairs(b.numbers) do if f:IsShown() then shown[#shown + 1] = f.text.text end end
        eq(table.concat(shown, " "), "+5 +10", "one after another")
        w:Run(2)
        eq(b.value, before + 15, "grown to now")
        eq(ola.ns.DB.char.bondGains[PANDA], nil, "seen")
        -- Seen once: the next look is quiet.
        ola:SelectPet(5159)
        eq(b.value, before + 15)
        -- Closing mid-way leaves it at its real value.
        ola.ns.Bond:Add(5)
        ola:CloseJournal(); ola:OpenJournal()
        ola:SelectPet(5159)
        ola:CloseJournal()
        eq(b.value, before + 20)
    end)
end
