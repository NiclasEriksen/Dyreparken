-- The traits' activities (Core/Activity.lua, probed 2026-11-08): emotes,
-- guild chat, diving, levels, dying, naps, the hearthstone, jumping and new
-- places; and how the bond watches them only for a pet that likes them.
return function(test, H)
    local eq, ok, no, match = H.eq, H.ok, H.no, H.match
    local PANDA = "s:5159"

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159, 40 } }
        return w, ola, ola.ns.Activity
    end

    -- Chat events: (text, sender, ... 10 more, guid).
    local function Chat(c, event, text, guid)
        c:Fire(event, text, "Ola Nord", "", "", "", "", 0, 0, "", 0, 1, guid)
    end

    test("emotes: dancing counts, petting counts only when it names the companion out; only our own", function()
        local w, ola, A = Setup()
        local me = ola.env.UnitGUID("player")
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You burst into dance.", me)
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You dance with Panda Cub.", me)
        eq(A:Count("dance"), 1, "once per EMOTE_EVERY (review 2026-11-19: five /dance filled a like)")
        w:Run(A.EMOTE_EVERY)
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You dance with Panda Cub.", me)
        eq(A:Count("dance"), 2)
        w:Run(A.EMOTE_EVERY)
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "Kari dances with you.", "Player-0000-00000099")
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You dance.", H.SECRET)
        eq(A:Count("dance"), 2, "someone else's, or one we can't read")
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You pet Panda Cub.", me)
        w:Run(A.EMOTE_EVERY)
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You hug Panda Cub.", me)
        eq(A:Count("cuddle"), 2)
        w:Run(A.EMOTE_EVERY)
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You need to be petted.", me)
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You hug Kari.", me)
        eq(A:Count("cuddle"), 2, "not the companion")
        ola.summoned = nil
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You pet Panda Cub.", me)
        eq(A:Count("cuddle"), 2, "no companion out")
        eq(A.EmoteKind(H.SECRET), nil)
        eq(A.EmoteKind("You wave."), nil)
    end)

    test("guild chat: our own lines, never the text", function()
        local w, ola, A = Setup()
        Chat(ola, "CHAT_MSG_GUILD", "hei", ola.env.UnitGUID("player"))
        Chat(ola, "CHAT_MSG_GUILD", "hei", "Player-0000-00000099")
        eq(A:Count("chat"), 1)
        eq(#ola:Log("Activity\tchat.*hei"), 0)
    end)

    test("diving, levels, the hearthstone and jumping", function()
        local w, ola, A = Setup()
        ola:Fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
        ola:Fire("MIRROR_TIMER_START", "BREATH", 52506, 60000, 10, 0, "Breath")
        ola:Fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
        eq(A:Count("dive"), 1, "refills and new breaths within a minute are the same dive")
        w:Run(61)
        ola:Fire("MIRROR_TIMER_START", "BREATH", 52506, 60000, 10, 0, "Breath")
        eq(A:Count("dive"), 1, "the breath filling back up isn't a dive")
        ola:Fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
        ola:Fire("MIRROR_TIMER_START", "EXHAUSTION", 60000, 60000, -1, 0, "Fatigue")
        eq(A:Count("dive"), 2)
        ola:Fire("PLAYER_LEVEL_UP", 28, 29, 47, 1, 0)
        eq(A:Count("level"), 1)
        eq(#ola:Log("level %+1 pet=s:5159 mine=false 28"), 1)
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 8690)
        ola.state.spellNames = { [99001] = "Hearthstone", [99002] = "Frostbolt", [99003] = "Astral Recall",
            [99004] = "Teleport: Moonglade" }
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 99001)
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 99002)
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", H.SECRET)
        eq(A:Count("hearth"), 2)
        -- A class's own way home counts too: by id, or by name.
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 556)
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 18960)
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 99003)
        ola:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast", 99004)
        eq(A:Count("hearth"), 6)
        for _ = 1, 25 do ola.env.JumpOrAscendStart() end
        eq(A:Count("jump"), 2, "one per ten jumps")
    end)

    -- The free likes (2026-11-22, the content review §3.2, the user: "more like each minute"): a keypress each, so
    -- their points come once a minute at most; the activity still counts (the eggs' jumps, the stats).
    test("a liked jump or guild line gives points once a minute at most, and still counts every time", function()
        local w, ola, A = Setup()
        ola:Slash("adopter panda"); w:Run(5)
        ola:Traits({ "hoppetass", "pratsom" })
        local me = ola.env.UnitGUID("player")
        local function Jump10() for _ = 1, 10 do ola.env.JumpOrAscendStart() end; w:Run(1) end
        local function Liked(id) return ola.ns.DB.char.bondToday.pets[PANDA].got[id] or 0 end
        Jump10(); Jump10(); Jump10()
        eq(A:Count("jump"), 3, "every tenth jump counts")
        eq(Liked("jump"), ola.ns.Config.BOND_LIKED_POINTS, "points for the first only")
        w:Run(ola.ns.Bond.SPACED.jump)
        Jump10()
        eq(Liked("jump"), 2 * ola.ns.Config.BOND_LIKED_POINTS, "a minute on: again")
        Chat(ola, "CHAT_MSG_GUILD", "hei", me); Chat(ola, "CHAT_MSG_GUILD", "hallo", me); w:Run(1)
        eq(A:Count("chat"), 2)
        eq(Liked("chat"), ola.ns.Config.BOND_LIKED_POINTS)
        eq(A.EMOTE_EVERY, 60, "the emotes: a minute too")
    end)

    test("back on your feet after dying, not after every loading screen", function()
        local w, ola, A = Setup()
        ola:Fire("PLAYER_ALIVE")
        w:Run(12)
        eq(A:Count("revive"), 0, "a loading screen")
        ola:Fire("PLAYER_DEAD")
        ola.state.dead = true
        ola:Fire("PLAYER_ALIVE") -- released: a ghost, still dead
        w:Run(12)
        eq(A:Count("revive"), 0)
        ola.state.dead = false
        ola:Fire("PLAYER_UNGHOST")
        eq(A:Count("revive"), 0, "counted once the companion is back")
        w:Run(12)
        eq(A:Count("revive"), 1)
        ola:Fire("PLAYER_ALIVE")
        w:Run(12)
        eq(A:Count("revive"), 1, "once per death")
    end)

    test("a nap: AFK in a city or an inn", function()
        local w, ola, A = Setup()
        ola.state.afk = true
        ola:Fire("PLAYER_FLAGS_CHANGED", "player")
        eq(A:Count("nap"), 0, "AFK in the wild")
        ola.state.afk = false
        ola:Fire("PLAYER_FLAGS_CHANGED", "player")
        ola.state.resting, ola.state.afk = true, true
        ola:Fire("PLAYER_FLAGS_CHANGED", "party1")
        eq(A:Count("nap"), 0, "someone else's flags never reach us")
        ola:Fire("PLAYER_FLAGS_CHANGED", "player")
        eq(A:Count("nap"), 1)
        -- (review 2026-11-21: every flag change while AFK, DND or PvP, counted again)
        ola:Fire("PLAYER_FLAGS_CHANGED", "player"); ola:Fire("PLAYER_FLAGS_CHANGED", "player")
        eq(A:Count("nap"), 1, "another flag while AFK isn't another nap")
        ola.state.afk = false
        ola:Fire("PLAYER_FLAGS_CHANGED", "player")
        eq(A:Count("nap"), 1, "coming back isn't another")
        ola.state.afk = true
        ola:Fire("PLAYER_FLAGS_CHANGED", "player")
        eq(A:Count("nap"), 2, "AFK again: another")
    end)

    test("new places: per companion, by map, or by zone name inside instances", function()
        local w, ola, A = Setup()
        local function Zone(map, zone)
            ola.state.map, ola.state.zone = map, zone
            ola:Fire("ZONE_CHANGED_NEW_AREA")
            w:Run(6)
        end
        Zone(1454, "Orgrimmar")
        eq(A:Count("explore"), 1)
        Zone(1437, "Wetlands")
        Zone(1454, "Orgrimmar")
        eq(A:Count("explore"), 2, "been there")
        ok(ola.ns.DB.char.places[PANDA].m1454)
        -- Inside an instance C_Map has no map: the zone's name it is.
        ola.env.C_Map.GetBestMapForUnit = function() return nil end
        Zone(nil, "Excavation Site: Wetlands")
        ok(ola.ns.DB.char.places[PANDA]["zExcavation Site: Wetlands"])
        eq(A:Count("explore"), 3)
        -- Another companion hasn't been anywhere yet.
        ola:Summon(40)
        Zone(nil, "Excavation Site: Wetlands")
        eq(A:Count("explore"), 4)
        -- No companion out, or nowhere we can name: nothing.
        ola.summoned = nil
        Zone(nil, "Durotar")
        ola:Summon(40)
        Zone(nil, H.SECRET)
        eq(A:Count("explore"), 4)
        -- Kept across a reload.
        ola:Reload()
        w:Settle("day")
        ok(ola.ns.DB.char.places[PANDA].m1454)
    end)

    test("the bond watches a trait's activity only for a pet that likes it, and says so", function()
        local w, ola, A = Setup()
        ola:Slash("debug off") -- the debug log wants everything
        ola:Slash("adopter panda")
        w:Run(40)
        -- (today's wish done already: these count likes, and a wish for one would add its 10)
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() }
        local P = ola.ns.Personality
        eq(P:Names(PANDA), "Klengete og Grønnfinger")
        ok(A:IsListening("QUEST_TURNED_IN"))
        ok(A:IsListening("CHAT_MSG_TEXT_EMOTE"), "Klengete likes cuddles (an emote, 2026-11-19)")
        ola:Traits({ "gronnfinger", "glupsk" }, 5159)
        ola.ns.Bond:Watch()
        local wanted = A:Wanted()
        no(wanted.dance or wanted.cuddle, "nobody here likes dancing or cuddles")
        ok(A:IsListening("CHAT_MSG_TEXT_EMOTE"), "the emote still heard: an egg's emotes at you (2026-12-06)")
        no(A:IsListening("MIRROR_TIMER_START"))
        ola:Traits({ "dansefot", "kjaelen" }, 5159)
        ola.ns.Bond:Watch()
        ok(A:IsListening("CHAT_MSG_TEXT_EMOTE"))
        local start = ola:Points(PANDA)
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You dance with Panda Cub.", ola.env.UnitGUID("player"))
        eq(ola:Points(PANDA), start + 5)
        ok(ola:PrintedLine("activity.dance.flavor", { pet = "Panda Cub" }))
        eq(P:Line(PANDA), "Dansefot og Kosete · liker herbs, fisking, dansing, kos og snøvær")
        eq(P:Effect(P.ById("kjaelen")), "/pet, /hug eller /cuddle på dyret gir 5 båndpoeng (opptil 25 om dagen), mot 1 ellers.")
        -- Let go, it's still the pet kept out (Hold ute): still watched. Unticked: dropped; the
        -- common activities stay (any pet of yours bonds).
        ola:Slash("gislipp")
        w:Run(5)
        ok(A:Wanted().dance, "still the active pet")
        ola.ns.Summon:SetActive(PANDA, false)
        no(A:Wanted().dance); ok(A:IsListening("QUEST_TURNED_IN"))
    end)

    test("every trait's activity has a source, a word, and an effect text", function()
        local w, ola, A = Setup()
        local P = ola.ns.Personality
        ola.state.spellNames = { [1229741] = "Campfire's Warmth", [429959] = "Well Rested" } -- (the buffs, by their names)
        for _, t in ipairs(P.TRAITS) do
            if t.like then
                ok(A:Available(t.like), t.id .. ": " .. t.like)
                ok(P.NOUN[t.like], t.id)
            end
            match(P:Effect(t), "båndpoeng")
        end
    end)

    test("frogs and pirate pets like diving: watched for them, liked points, and a chip on the card", function()
        local w = H.World()
        local ola = w:AddClient("Ola Nord", { pets = { 5159, 40 } })
        ola:Companions{ [5159] = { a = true, t = { "frog" } }, [40] = { a = true, t = { "pirate" } } }
        ola:Traits({ "glupsk", "reiseglad" }, 5159); ola:Traits({ "glupsk", "reiseglad" }, 40)
        ola.ns.Personality.FAMILY_PICK = { [5159] = "dive", [40] = "dive" } -- (one like from the families)
        w:Run(40)
        ola:Slash("debug off")
        local P, A = ola.ns.Personality, ola.ns.Activity
        ok(P:Of("s:5159").dive, "frogs"); ok(P:Of("s:40").dive, "pirate pets")
        ola:Slash("adopter panda") -- (the frog here)
        w:Run(40)
        ola.ns.Wish.OnActivity = function() end -- (no wish bonus mixed in)
        ok(A:IsListening("MIRROR_TIMER_START"), "watched: the pet likes it")
        local before = ola.ns.Registry:Life(PANDA, "Ola Nord")
        before = before and before.p or 0
        ola:Fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
        eq(ola.ns.Registry:Life(PANDA, "Ola Nord").p - before, 5, "a liked dive")
        ola:OpenJournal()
        local card = ola:SelectPet(5159)
        local found
        for _, chip in ipairs(card.stats.chips) do if chip:IsShown() and chip.id == "dive" then found = chip end end
        ok(found, "a dive chip"); eq(found.icon.tex, "Interface\\Icons\\Spell_Shadow_DemonBreath")
    end)
    test("a liked rep gain: points for any, a line in chat only from REP_LINE_MIN", function()
        local w, ola = H.Setup{ ola = { 5159 } }
        ola:Traits{ "diplomat", "kosete" }
        ola:Slash("adopter panda")
        w:Run(40)
        ola:ClearPrinted()
        local start = ola:Points(PANDA)
        ola:Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Stormwind increased by 25.")
        w:Run(ola.ns.Activity.REP_TOGETHER + 0.1)
        ok(ola:Points(PANDA) > start, "a liked gain, small: its points")
        no(ola:PrintedLine("activity.rep.flavor", { pet = "Panda Cub" }), "but nothing said")
        w:Run(math.max(ola.ns.Activity.REP_TOGETHER + 0.1, ola.ns.Bond.LINE_GAP)) -- (past the wish's line, if rep was it)
        ola:Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Stormwind increased by 20.")
        ola:Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Ironforge increased by " .. ola.ns.Config.REP_LINE_MIN .. ".")
        w:Run(ola.ns.Activity.REP_TOGETHER + 0.1)
        ok(ola:PrintedLine("activity.rep.flavor", { pet = "Panda Cub" }), "a big one (the biggest of one gain's lines)")
    end)

    test("skill-ups and reputation, read from the client's own chat lines", function()
        local w, ola = H.Setup{ ola = { 5159 } }
        local A = ola.ns.Activity
        local seen = {}
        ola.ns.Bus:On("ACTIVITY", function(id, n, key, mine, extra) seen[#seen + 1] = id .. ":" .. tostring(extra) end)
        A:Want("skill", "test"); A:Want("rep", "test")
        ola:Fire("CHAT_MSG_SKILL", "Your skill in Swords has increased to 45.")
        ola:Fire("CHAT_MSG_SKILL", "Your skill in Swords is now Journeyman.") -- not a skill-up
        ola:Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Stormwind increased by 25.")
        ola:Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Your Stormwind reputation has decreased by 25.")
        eq(A:Count("rep"), 0, "a gain waits for the rest of its lines")
        w:Run(A.REP_TOGETHER + 0.1)
        eq(table.concat(seen, ","), "skill:Swords,rep:Stormwind")
        eq(A:Count("skill"), 1); eq(A:Count("rep"), 1)
        -- One quest, several factions at once (Steamwheedle, 2026-11-12): one gain; a later one counts.
        for _, f in ipairs({ "Booty Bay", "Everlook", "Gadgetzan", "Ratchet" }) do
            ola:Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with " .. f .. " increased by 75.")
        end
        w:Run(A.REP_TOGETHER + 0.1)
        eq(A:Count("rep"), 2, "one quest's: one more")
        eq(A.FormatPattern("Din %1$s økte til %2$d."), "^Din (.+) økte til (%d+)%.$", "positional formats too")
        -- Without the format string the client can't say: unavailable, quietly.
        ola.env.SKILL_RANK_UP = nil
        no(A:Available("skill")); ok(A:Available("rep"))
    end)
end
