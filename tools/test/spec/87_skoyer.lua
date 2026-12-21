-- Tull og tøys, Skøyer's like (2026-12-20, the user: "people seem a bit confused by it"): more silly emotes, a
-- laugh of yours in any chat, a rolled 1 and a fall count for it, and a Skøyer has lines of its own (egg fjas).
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no
    local PANDA = "s:5159"

    -- Chat events: (text, sender, ... 10 more, guid).
    local function Chat(c, event, text, guid)
        c:Fire(event, text, "Ola Nord", "", "", "", "", 0, 0, "", 0, 1, guid)
    end
    -- Panda Cub adopted, with the given traits, today's wish done (its 10 would blur the like's points).
    local function Setup(traits)
        local w, ola = H.Setup{ ola = { 5159 } }
        ola:Slash("debug off") -- (the debug log wants everything)
        ola:Slash("adopter panda"); w:Run(40)
        ola:Traits(traits, 5159)
        ola.ns.Bond:Watch()
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() }
        ola:Dice(0)
        ola:QuirksNow()
        return w, ola, ola.ns.Activity
    end

    test("laughter in chat: whole words, the Norwegian fleip too", function()
        local _, ola = H.Setup{ ola = { 5159 } }
        local A = ola.ns.Activity
        for _, t in ipairs({ "haha", "HAHAHA!", "hehe", "hihi", "det var bra lol", "lmao", "rofl", "xD", ":D",
            "(haha)", "fleip", "bare fleipe", "fleibete", "fleibe" }) do
            ok(A.Laughs(t), t)
        end
        for _, t in ipairs({ "hei", "hah", "lolipop", "flere", "dx", "", "ha ha" }) do no(A.Laughs(t), t) end
        no(A.Laughs(H.SECRET))
    end)

    test("the new silly emotes are tull og tøys; a bonk at the pet out has a name of its own", function()
        local _, ola = H.Setup{ ola = { 5159 } }
        local A = ola.ns.Activity
        for text, name in pairs({ ["You roll on the floor laughing."] = "rofl", ["You bonk Kari on the noggin. Doh!"] = "bonk",
            ["You cackle maniacally at the situation."] = "cackle", ["You fart loudly. Whew...what stinks?"] = "fart",
            ["You let out a loud belch."] = "burp", ["You boggle at the situation."] = "boggle",
            ["You tell a joke."] = "joke" }) do
            local kind, n = A.EmoteKind(text)
            eq(kind, "fun", text); eq(n, name, text)
        end
        eq(A.EmoteKind("You burst into dance."), "dance")
    end)

    test("a Skøyer earns its like from a laugh, a whisper, a rolled 1 and a fall, once a minute; not others' laughs", function()
        local w, ola, A = Setup({ "skoyer", "kosete" })
        local me = ola.env.UnitGUID("player")
        ok(ola:Listening("CHAT_MSG_SAY"), "the like listens to say")
        local start = ola:Points(PANDA)
        Chat(ola, "CHAT_MSG_SAY", "hahaha", "Player-0000-00000099")
        eq(A:Count("fun"), 0, "someone else's laugh")
        Chat(ola, "CHAT_MSG_SAY", "hahaha", me)
        eq(A:Count("fun"), 1)
        eq(ola:Points(PANDA), start + 5)
        Chat(ola, "CHAT_MSG_PARTY", "lol", me)
        eq(A:Count("fun"), 1, "once a minute")
        w:Run(A.EMOTE_EVERY)
        Chat(ola, "CHAT_MSG_WHISPER_INFORM", "fleip", "Player-0000-00000099")
        eq(A:Count("fun"), 2, "a whisper we sent carries the other's GUID")
        w:Run(A.EMOTE_EVERY)
        ola:Fire("CHAT_MSG_SYSTEM", "Ola Nord rolls 1 (1-100)")
        eq(A:Count("fun"), 3, "a rolled 1")
        eq(A:Count("roll"), 1)
        w:Run(A.EMOTE_EVERY)
        ola:Fire("UNIT_COMBAT", "player", "WOUND", "", H.SECRET, 1)
        w:Run(1)
        eq(A:Count("fun"), 4, "a fall")
        eq(#ola:Log("Activity\tfun %+1 .* fall$"), 0, "(debug off)")
    end)

    test("a pet that doesn't like tull og tøys doesn't hear chat", function()
        local _, ola = Setup({ "gronnfinger", "glupsk" })
        no(ola:Listening("CHAT_MSG_SAY"), "say is busy in a city: only for the like")
        no(ola.ns.Activity:Wanted().fun)
    end)

    test("a Skøyer laughs along: its own line at a laugh, a bonk at someone else, a silly emote; not a bonk at it", function()
        local w, ola, A = Setup({ "skoyer", "kosete" })
        local me = ola.env.UnitGUID("player")
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You bonk Panda Cub on the noggin. Doh!", me)
        w:Run(1)
        no(ola:PrintedLine("egg.fjas.bonk", { pet = "Panda Cub" }), "the pet's own answer is Bonds'")
        ok(ola:PrintedLine("emote.bonk", { pet = "Panda Cub" }))
        w:Run(A.EMOTE_EVERY)
        Chat(ola, "CHAT_MSG_GUILD", "haha", me)
        w:Run(1)
        ok(ola:PrintedLine("egg.fjas.laugh", { pet = "Panda Cub" }))
        -- Tomorrow: a bonk at someone else.
        w:SkipDays(1)
        ola:QuirksNow()
        ola.ns.DB.char.wish = { done = true, pet = PANDA, day = ola.ns.Today() }
        Chat(ola, "CHAT_MSG_TEXT_EMOTE", "You bonk Kari on the noggin. Doh!", me)
        w:Run(1)
        ok(ola:PrintedLine("egg.fjas.bonk", { pet = "Panda Cub" }))
    end)

    test("another trait's pet has no such line", function()
        local w, ola = Setup({ "tivolidyr", "kosete" })
        local me = ola.env.UnitGUID("player")
        Chat(ola, "CHAT_MSG_SAY", "haha", me)
        w:Run(1)
        eq(ola.ns.Activity:Count("fun"), 1, "Tivolidyr likes it too")
        no(ola:PrintedLine("egg.fjas.laugh", { pet = "Panda Cub" }))
    end)
end
