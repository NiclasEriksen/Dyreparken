-- Personality (likes and two traits per species), the gathering activities,
-- and the bond points they bring (Personality.lua, Activity.lua, Bond.lua).
return function(test, H)
    local eq, ok, no, match = H.eq, H.ok, H.no, H.match
    local PANDA = "s:5159"

    local function Fixture()
        return { build = 1, species = {
            [40] = { a = true, t = { "cat" } }, [84] = { a = true, t = { "bird", "dragon" } },
            [5159] = { a = false }, [72] = { a = true },
        } }
    end

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159, 40 }, each = function(c) c:Companions(Fixture().species) end }
        -- The half day the panda earned out at login, before any adoption: forgotten,
        -- these tests count from the adoption (any pet of yours bonds, 2026-11-09).
        ola:ForgetBonds()
        return w, ola, ola.ns.Personality
    end

    local function Herb(c) c:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2366) end

    -- How many printed lines are one of these lines' texts (the panda's; ns.Lines: a line may have variants).
    local function Liked(c, ...)
        local texts, n = {}, 0
        for _, prefix in ipairs({ ... }) do
            for _, key in ipairs(c.ns.Lines(prefix)) do texts[#texts + 1] = c.ns.T(key, { pet = "Panda Cub" }) end
        end
        for _, l in ipairs(c.printed) do
            for _, t in ipairs(texts) do if l:find(t, 1, true) then n = n + 1; break end end
        end
        return n
    end

    -- Give a client's pets these traits (by id), whatever the species.
    local function Give(c, ...) c:Traits{ ... } end

    test("likes come from the species, the families and the traits", function()
        local w, ola, P = Setup()
        Give(ola, "kosete", "nattugle")
        local likes, list, traits = P:Of(PANDA)
        eq(list[1], "herb", "the panda's own: bamboo")
        eq(table.concat(list, " "), "herb cuddle explore snow", "and each trait's like (every trait has one since 2026-11-19); a bear's snow")
        eq(traits[1].name, "Klengete"); eq(traits[2].name, "Nattugle")
        eq(P:Line(PANDA), "Klengete og Nattugle · liker herbs, kos, nye steder og snøvær")
        local cat = { P:Of("s:40") }
        ok(cat[1].fish, "cats like fishing")
        -- One like from the families, not all (2026-11-12): a bird and a dragon, not pinned, gets the first.
        local dragon = { P:Of("s:84") }
        eq(table.concat(dragon[2], " "), "boss cuddle explore", "one of the dragon's and the bird's: the first (then the traits')")
        P.FAMILY_PICK[84] = "rep"
        eq(table.concat((select(2, P:Of("s:84"))), " "), "rep cuddle explore", "the pick")
        P.FAMILY_PICK[84] = "nap"
        eq(table.concat((select(2, P:Of("s:84"))), " "), "boss cuddle explore", "a pick its families don't give: as if none")
        P.FAMILY_PICK[84] = nil
        ok(P:Of("s:72").quest, "no family: quests")
        Give(ola, "glupsk", "reiseglad")
        ola:GivePet(84) -- (known: a personality is a surprise until collected)
        eq(P:Line("s:84"), "Glupsk og Reiseglad · liker boss-kills, quests og flyturer")
        Give(ola, "eventyrlysten", "reiseglad")
        eq(P:Line("s:84"), "Eventyrlysten og Reiseglad · liker rep, boss-kills og flyturer",
            "not pinned: the families' first that the traits don't like already")
        P.BY_FAMILY, P.DEFAULT = {}, {}
        Give(ola, "kosete", "helgedyr")
        P.Known = function() return true end
        eq(P:Line("s:999"), "Klengete og Helgetroll · liker kos og å sove i sovepose",
            "no family: the traits' own (a day's trait has a like too since 2026-11-19)")
        -- What each kind of trait does, in numbers.
        local E = function(id) return P:Effect(P.ById(id)) end
        eq(E("glupsk"), "Quests med dyret ute gir 5 båndpoeng (opptil 25 om dagen), mot 1 ellers.")
        eq(E("kosete"), "Hver dag sammen gir dobbelt så mange båndpoeng (20 i stedet for 10).")
        eq(E("helgedyr"), "En lørdag eller søndag sammen gir dobbelt så mange båndpoeng (20 i stedet for 10).")
        match(E("festglad"), "^En høytidsdag sammen %(17%. mai, .*%) gir tre ganger så mange båndpoeng %(30 i stedet for 10%)%.$")
        eq(E("flokkdyr"), "Alt dere gjør sammen med en fra guilden i gruppen gir 5 båndpoeng (opptil 10 om dagen), mot 1 ellers.")
    end)

    test("two traits per species: the same everywhere, never a contradiction, all of them in use", function()
        local w, ola, P = Setup()
        local kari = w:AddClient("Kari Berg")
        w:Settle("hello")
        local seen = {}
        for sid = 1, 600 do
            local key = "s:" .. sid
            local a, b = P:Traits(key), kari.ns.Personality:Traits(key)
            eq(#a, 2, key)
            eq(a[1].id, b[1].id); eq(a[2].id, b[2].id)
            ok(a[1] ~= a[2], "two different ones")
            ok(a[1].against ~= a[2].id and a[2].against ~= a[1].id, "never Flokkdyr and Einstøing together")
            seen[a[1].id], seen[a[2].id] = true, true
        end
        for _, q in ipairs(P.TRAITS) do ok(seen[q.id], q.id) end
        -- Pinned species keep theirs (Data/Traits.lua).
        eq(P:Names(PANDA), "Klengete og Grønnfinger")
    end)

    test("every journal species is pinned to two real traits that go together", function()
        local w = H.World()
        local kari = w:AddClient("Kari Berg") -- the real Data/Companions.lua
        w:Settle("hello")
        local P, pins = kari.ns.Personality, kari.ns.TraitPins
        ok(pins, "Data/Traits.lua is loaded")
        eq(P.PINNED, pins)
        local n = 0
        for sid in pairs(kari.ns.Companions.species) do
            ok(pins[sid], "species " .. sid .. " pinned (run tools/pin_traits.lua)")
            n = n + 1
        end
        ok(n > 50)
        for sid, pin in pairs(pins) do
            local a, b = P.ById(pin[1]), P.ById(pin[2])
            ok(a and b and a ~= b, "pin " .. sid)
            ok(a.against ~= b.id, "pin " .. sid .. " contradicts itself")
            local t = P:Traits("s:" .. sid)
            eq(t[1], a); eq(t[2], b)
        end
        -- Every pair that contradicts itself names the other way too.
        for _, q in ipairs(P.TRAITS) do
            if q.against then eq(P.ById(q.against).against, q.id) end
        end
    end)

    test("day traits: Klengete, the weekend and the holidays multiply the day", function()
        local w, ola, P = Setup()
        local function At(y, m, d) return os.time({ year = y, month = m, day = d, hour = 12 }) end
        Give(ola, "kosete", "helgedyr")
        eq(P:DayFactor(PANDA, At(2026, 11, 9)), 2, "a Monday: Klengete only")
        eq(P:DayFactor(PANDA, At(2026, 11, 7)), 4, "a Saturday: both")
        local x, why = P:DayFactor(PANDA, At(2026, 11, 8))
        eq(x, 4); eq(why.id, "kosete", "the first one that counted")
        Give(ola, "festglad", "glupsk")
        eq(P:DayFactor(PANDA, At(2027, 5, 17)), 3, "17. mai")
        eq(P:DayFactor(PANDA, At(2027, 5, 18)), 1)
        eq(P:DayFactor(PANDA, At(2026, 12, 24)), 3, "julaften")
        -- In the bond: today is a holiday (whatever today is), with a line.
        P.HOLIDAYS[os.date("%m%d", ola.ns.Now())] = "testdagen"
        ola:Slash("adopter panda")
        w:Run(40)
        ola.ns.Activity:CheckDay()
        eq(ola.ns.Registry:Life(PANDA, "Ola Nord").p, 30)
        ok(ola:PrintedLine("trait.festglad.dayflavor", { pet = "Panda Cub", holiday = "testdagen" }))
    end)

    test("when traits: anything done at the right moment is liked, with one cap per trait", function()
        local w, ola, P = Setup()
        local kari = w:AddClient("Kari Berg")
        ola.ns.Guild:Refresh(true) -- Ola's roster snapshot, with Kari in it
        w:Run(2)
        Give(ola, "flokkdyr", "huleboer")
        ola:Slash("adopter panda")
        w:Run(40)
        local function Quest() ola:Fire("QUEST_TURNED_IN", 1) end
        ola.ns.Bond.First = function() end -- (no first-kill bonus mixed in: 28_multibond.lua tests firsts)
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() } -- (nor a wish for quests)
        local start = ola:Points(PANDA)
        Quest()
        eq(ola:Points(PANDA), start + 1, "solo, outdoors: just a quest")
        w:SetGroup({ "Ola Nord", "Per Ukjent" })
        Quest()
        eq(ola:Points(PANDA), start + 2, "a group, but nobody from the guild (we don't count)")
        -- In a group with a guildmate: Flokkdyr.
        w:SetGroup({ "Ola Nord", "Kari Berg" })
        Quest()
        eq(ola:Points(PANDA), start + 7)
        ok(ola:PrintedLine("trait.flokkdyr.flavor", { pet = "Panda Cub" }))
        for _ = 1, 3 do Quest() end
        ola:Fire("ENCOUNTER_END", 1, "Hogger", 1, 5, 1)
        eq(ola:Points(PANDA), start + 14, "one cap for the trait (10), whatever the activity; then the everyday 1s")
        -- Then in a dungeon: Huleboer has its own cap.
        ola.state.instance = "party"
        Quest()
        eq(ola:Points(PANDA), start + 19)
        eq(Liked(ola, "trait.flokkdyr.flavor", "trait.huleboer.flavor"), 1, "still one line a day")
        -- A battleground isn't a dungeon.
        ola.state.instance = "pvp"
        w:SetGroup({ "Ola Nord", "Per Ukjent" })
        Quest()
        eq(ola:Points(PANDA), start + 19, "no guildmate, no dungeon: an everyday quest, and those are spent for today")
        -- A group we can't read gives no bonus, and no error.
        ola.env.UnitName = function(u) if u ~= "player" then error("secret") end return "Ola", "Nord" end
        w:SetGroup({ "Ola Nord", "Kari Berg" })
        ola.state.instance = "none"
        ola.ns.DB.char.bondToday.pets[PANDA].got["trait:flokkdyr"] = 0 -- (room for its bonus again)
        ola.ns.Activity:Emit("mine")
        eq(ola:Points(PANDA), start + 20, "an everyday 1, not Flokkdyr's 5")
    end)

    test("Einstøing's line on a day's roll only; its points every day (the review of 2026-11-28 C3)", function()
        local w, ola = Setup()
        Give(ola, "einstoing", "huleboer")
        ola:Slash("adopter panda")
        w:Run(40)
        ola.ns.Bond.First = function() end
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() }
        ola:Dice(0.9)
        local start = ola:Points(PANDA)
        ola:Fire("QUEST_TURNED_IN", 1); ola:LinesOut()
        eq(ola:Points(PANDA), start + 5, "the trait's points")
        eq(Liked(ola, "trait.einstoing.flavor"), 0, "the day's roll lost: no line")
        w:SkipDays(1); ola:Dice(0)
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() }
        ola:Fire("QUEST_TURNED_IN", 1); ola:LinesOut()
        eq(Liked(ola, "trait.einstoing.flavor"), 1, "won: its line")
    end)

    test("Nattugle, Einstøing and Friluftsdyr read the clock, the group and the world", function()
        local w, ola, P = Setup()
        local function Fit(id, ctx)
            ctx.guildmates = ctx.guildmates or 0
            return P.ById(id).when(ctx) == true
        end
        local function H(h) return os.time({ year = 2026, month = 11, day = 8, hour = h }) end
        ok(Fit("nattugle", { t = H(23) })); ok(Fit("nattugle", { t = H(3) }))
        no(Fit("nattugle", { t = H(4) })); no(Fit("nattugle", { t = H(21) }))
        ok(Fit("einstoing", { group = false })); no(Fit("einstoing", { group = true }))
        ok(Fit("friluftsdyr", { instance = false })); no(Fit("friluftsdyr", { instance = true }))
        -- Not in a city, and Friluftsdyr outdoors only (the review of 2026-11-28 C3: the Orgrimmar auction house).
        no(Fit("einstoing", { group = false, city = "Horde" })); no(Fit("friluftsdyr", { city = "Horde" }))
        no(Fit("friluftsdyr", { indoors = true }))
        -- The context, as Bond builds it.
        local ctx = ola.ns.Bond.Context()
        eq(ctx.group, false); eq(ctx.instance, false); eq(ctx.guildmates, 0)
        ola.state.instance = "raid"
        ok(ola.ns.Bond.Context().instance)
        eq(ctx.indoors, false); ola.state.indoors = true
        ok(ola.ns.Bond.Context().indoors)
        -- Only built for a pet with such a trait.
        Give(ola, "kosete", "glupsk")
        no(P:WantsContext(PANDA))
        Give(ola, "kosete", "nattugle")
        ok(P:WantsContext(PANDA))
    end)

    test("gathering: your own casts, by spell id or name, out of combat", function()
        local w, ola = Setup()
        local A = ola.ns.Activity
        Herb(ola)
        eq(A:Count("herb"), 1)
        ola.state.spellNames = { [99001] = "Mining", [99002] = "Fishing", [99003] = "Skinning", [99004] = "Frostbolt" }
        for id = 99001, 99004 do ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", id) end
        eq(A:Count("mine"), 1); eq(A:Count("fish"), 1); eq(A:Count("skin"), 1)
        -- Registered for the player only, so a raid's casts never even reach us.
        local filters = 0
        for _, f in ipairs(ola.frames) do
            local u = f.unitFilter and f.unitFilter.UNIT_SPELLCAST_SUCCEEDED
            if u and f.events.UNIT_SPELLCAST_SUCCEEDED then
                filters = filters + 1
                eq(u[1], "player"); eq(#u, 1)
            end
        end
        eq(filters, 1, "one unit-filtered registration")
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast", 2366)
        eq(A:Count("herb"), 1, "someone else's cast never reaches us")
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", H.SECRET)
        ola:EnterCombat()
        Herb(ola)
        ola:LeaveCombat()
        eq(A:Count("herb"), 1, "secret ids and casts in combat don't count")
        eq(ola.ns.Activity.GatherKind(nil), nil)
    end)

    test("liked activities bring more bond points, capped per day; the first one gets a line", function()
        local w, ola, P = Setup()
        Give(ola, "kosete", "steinhard")
        ola:Slash("adopter panda")
        w:Run(40)
        ola.ns.Wish.OnActivity = function() end -- (no wish today: just the likes, 26_story.lua tests wishes)
        ola.ns.Activity:CheckDay()
        eq(ola:Points(PANDA), 20, "Klengete: a day counts double")
        Herb(ola)
        eq(ola:Points(PANDA), 25, "a liked activity: 5")
        ok(ola:PrintedLine("activity.herb.flavor", { pet = "Panda Cub" }))
        for _ = 1, 10 do Herb(ola) end
        eq(ola:Points(PANDA), 45, "at most 25 a day from herbs")
        ola:Fire("QUEST_TURNED_IN", 1)
        eq(ola:Points(PANDA), 46, "anything else: 1")
        for _ = 1, 10 do ola:Fire("QUEST_TURNED_IN", 1) end
        eq(ola:Points(PANDA), 48, "at most 3 a day")
        eq(Liked(ola, "activity.herb.flavor"), 1, "one line a day")
        -- A new day.
        w:SkipDays(1)
        Herb(ola)
        eq(ola:Points(PANDA), 73, "the new day's visit with the first thing done (20), and the herb (5)")
        -- Not with another companion out.
        ola:Summon(40)
        Herb(ola)
        eq(ola:Points(PANDA), 73)
    end)

    test("the card and tooltips tell its personality", function()
        local w, ola, P = Setup()
        Give(ola, "kosete", "reiseglad")
        ola:OpenJournal()
        local card = ola:SelectPet(5159)
        -- On the card: a badge each, the traits first (2026-11-19: two lines of words before), each telling itself.
        eq(card.personality.text, "", "no words for a known personality")
        local tips = {}
        for _, b in ipairs(card.badges.badges) do if b:IsShown() then tips[#tips + 1] = ola:TipOf(b)[1] end end
        eq(table.concat(tips, ", "), "Klengete, Reiseglad, Liker herbs, Liker kos, Liker flyturer, Liker snøvær, "
            .. "Det er noe Panda Cub ikke liker. Hva kan det være?")
        local tip = ola.env.GameTooltip
        tip:ClearLines()
        ola.ns.JournalList:AddTooltipLines(tip, PANDA)
        match(table.concat(tip.lines, " / "), "trenger et hjem / Klengete og Reiseglad · liker herbs, kos, flyturer og snøvær$")
        ola:Slash("adopter panda")
        tip:ClearLines()
        ola.ns.JournalList:AddTooltipLines(tip, PANDA)
        match(table.concat(tip.lines, " / "), "Flyttet inn hos deg i dag / Bånd: .* / Klengete og Reiseglad · liker herbs, kos, flyturer og snøvær$")
        local c = ola.env.PetJournalPetCard
        c.speciesID, c.petID = nil, nil
        ola.env.PetJournal_UpdatePetCard(c)
        eq(card.personality.text, ""); no(card.badges:IsShown(), "no pet: no badges")
    end)
    -- Family affinity (2026-11-22, 0.10.0): a badge at the row's end at 3, 5 and all of a family's species at level 3.
    test("family affinity: a badge for the pet's family at 3, 5 and all of its species at level 3 with you", function()
        local cats = { [40] = { a = true, t = { "cat" } }, [41] = { a = true, t = { "cat" } }, [42] = { a = true, t = { "cat" } },
            [43] = { a = true, t = { "cat" } }, [44] = { a = true, t = { "cat" } }, [45] = { a = true, t = { "cat" } },
            [46] = { a = false, t = { "cat" } }, [5159] = { a = false, t = { "bear" } } }
        local w, ola = H.Setup{ ola = { 5159, 40 }, each = function(c) c:Companions(cats) end }
        local A = ola.ns.AboutPet
        local LV3 = 600
        ola:OpenJournal()
        local function Family()
            local card = ola:SelectPet(40)
            for _, b in ipairs(card.badges.badges) do
                if b:IsShown() and b.data.kind == "family" then return b, ola:TipOf(b) end
            end
        end
        ola:SetBond("s:40", LV3); ola:SetBond("s:41", LV3); ola:SetBond("s:42", 200) -- (level 2)
        eq(Family(), nil, "two at level 3: not yet")
        ola:SetBond("s:46", LV3)
        eq(Family(), nil, "one that doesn't count toward achievements doesn't count here")
        ola:SetBond("s:42", LV3)
        local b, tip = Family()
        eq(b.data.tier, 1); eq(b.data.n, 3); eq(b.data.total, 6, "all: the ones that count toward achievements")
        eq(tip.text, "Katter / Familien kjenner deg. / Du har bånd på level 3 eller mer med 3 av 6 katter. / "
            .. "2 til for neste merke. / Klikk for mer om Bombay Cat")
        ola:SetBond("s:43", LV3); ola:SetBond("s:44", LV3)
        b, tip = Family()
        eq(b.data.tier, 2); match(tip.text, "Familien stoler på deg%. / .* 5 av 6 katter%. / 1 til for neste merke%.")
        ola:SetBond("s:45", LV3)
        b, tip = Family()
        eq(b.data.tier, 3); match(tip.text, "Hele familien er venner med deg! / .* 6 av 6 katter%. / Klikk")
        no(tip.text:find("neste merke", 1, true), "nothing past all")
        -- Not on another family's card; a small family's gold comes at all of it.
        local card = ola:SelectPet(5159)
        for _, x in ipairs(card.badges.badges) do if x:IsShown() then ok(x.data.kind ~= "family", "the bear's card") end end
        eq(A.Affinity({ n = 3, total = 3 }), 3, "three of three: gold")
        eq(A.Affinity({ n = 4, total = 4 }), 3)
        eq(A.Affinity({ n = 2, total = 2 }), 0, "under three: never, even all of it")
    end)

    -- (since X-Protocol 11, a guildmate who owns it is enough: Owners)
    test("a personality is a surprise until you or a guildmate have the pet", function()
        local w, ola, kari = H.Setup{ ola = { 5159 }, kari = { 40 } }
        local P = ola.ns.Personality
        no(P:Known("s:84")); ok(P:Known(PANDA))
        eq(P:Line("s:84"), "Ukjent personlighet")
        -- The card: no traits, no likes, no trait particles; the hover says why.
        ola:OpenJournal()
        local card = ola:SelectPet(84)
        eq(card.personality.text, "Ukjent personlighet"); no(card.badges:IsShown(), "no badges")
        ola:Traits{ "gronnfinger", "nattugle" }
        local specs = ola.ns.Decor:Specs("s:84", 0, w.t)
        for _, sp in ipairs(specs) do no(sp.kind == "leaf", "no trait particles") end
        match(ola:TipOf(card.personalityHit).text, "overraskelse")
        -- Kari finds one: now the whole guild knows it, the card at once.
        kari:GivePet(84)
        kari:Fire("NEW_PET_ADDED", kari:GuidOf(84))
        w:Run(ola.ns.Config.OWN_LEARN_DELAY + 1)
        ok(P:Known("s:84"))
        eq(card.personality.text, "")
        ok(card.badges:IsShown(), "its badges")
        eq(ola:TipOf(card.badges.badges[1])[1], "Grønnfinger")
    end)
end
