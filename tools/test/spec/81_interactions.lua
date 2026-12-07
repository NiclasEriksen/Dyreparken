-- Three new things the pet reacts to (2026-12-06, the content pass §3, the user ticked them): another player's emote
-- at you, a big repair bill, an auction sold (or back unsold, 2026-12-07). Eggs, by nature.
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no

    local function Setup(traits)
        local w, ola, kari = H.Setup{ ola = { 5159 }, kari = { 46 } }
        ola:Slash("adopter panda"); w:Run(5)
        ola:Traits(traits or {})
        ola:Dice(0.99) -- (past the nature share: the general lines; each egg's day roll wins at 0 below)
        ola:QuirksNow()
        return w, ola, kari
    end
    local function Emote(ola, text, sender, guid)
        ola:Fire("CHAT_MSG_TEXT_EMOTE", text, sender, "", "", "", "", 0, 0, "", 0, 1, guid or "Player-1-OTHER")
        ola.world:RunTimers()
    end

    test("someone's emote at you: read from the enUS text; the emote's line, naming them; your own isn't", function()
        local _, ola = H.Setup{ ola = { 5159 } }
        local Act = ola.ns.Activity
        eq(select(1, Act.EmoteAtYou("Kari Berg hugs you.")), "hug")
        eq(select(2, Act.EmoteAtYou("Kari Berg waves at you.")), "Kari Berg")
        eq(Act.EmoteAtYou("Kari Berg waves."), nil, "not at you")
        eq(Act.EmoteAtYou("You hug Kari Berg."), nil)
    end)

    test("a hug at you: the pet's line naming them, once a day; a guildmate's counts as meeting them", function()
        local w, ola = Setup()
        ola:Dice(0)
        local meet = select(3, ola.ns.Activity:Count("meet")) or 0
        Emote(ola, "Kari Berg hugs you.", "Kari Berg")
        eq(ola:Eggs("hilsen"), 1)
        ok(ola:Printed("Kari Berg", true), "named")
        eq((select(3, ola.ns.Activity:Count("meet")) or 0) - meet, 1, "a guildmate: met")
        w:Run(120)
        Emote(ola, "Kari Berg waves at you.", "Kari Berg")
        eq(ola:Eggs("hilsen"), 1, "once a day")
        -- One's own emote at someone isn't one at you.
        Emote(ola, "You hug Kari Berg.", "Ola Nord", ola.env.UnitGUID("player"))
        eq(ola:Eggs("hilsen"), 1)
    end)

    test("a Kjælen pet wants some attention too; an Einstøing hides", function()
        local _, ola = Setup({ "kjaelen", "glupsk" })
        ola:Dice(0)
        Emote(ola, "Kari Berg hugs you.", "Kari Berg")
        ok(ola:Printed("vil også ha litt oppmerksomhet", true))
        local _, per = Setup({ "einstoing", "glupsk" })
        per:Dice(0)
        Emote(per, "Kari Berg bows before you.", "Kari Berg")
        ok(per:Printed("gjemmer seg bak deg", true))
    end)

    test("a big repair bill: said when you repair all; a small one isn't", function()
        local w, ola = Setup()
        ola:Dice(0)
        local A = ola.ns.Activity
        ola.state.level = 60
        ola.state.repairCost = A.RepairBig() - 1
        ola:Fire("MERCHANT_SHOW"); ola.env.RepairAllItems(); w:RunTimers()
        eq(ola:Eggs("reparasjon"), 0, "under the line: nothing")
        ola.state.repairCost = A.RepairBig()
        ola:Fire("MERCHANT_SHOW"); ola.env.RepairAllItems(); w:RunTimers()
        eq(ola:Eggs("reparasjon"), 1)
        ok(ola:Printed("reparasjonen kostet", true) or ola:Printed("smeden tok seg godt betalt", true))
        -- Lower levels: a lower line.
        ola.state.level = 30
        ok(A.RepairBig() < A.REPAIR_BIG)
    end)

    test("an auction sold: the system line, by nature", function()
        local w, ola = Setup({ "sjorover", "glupsk" })
        ola:Dice(0)
        ola:Fire("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Linen Cloth.")
        w:RunTimers()
        eq(ola:Eggs("auksjon"), 1)
        ok(ola:Printed("En god handel, kaptein!", true))
        ok(ola:Log("auction %+1 .*Linen Cloth")[1], "the item noted")
    end)

    -- 2026-12-07: a sale in the game counted nothing; the modern auction house tells it with its own notice.
    test("an auction sold, told by the auction house's notice; told both ways at once, counted once", function()
        local w, ola = Setup({ "sjorover", "glupsk" })
        ola:Dice(0)
        local A = ola.ns.Activity
        ola:Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Linen Cloth")
        w:RunTimers()
        eq((A:Count("auction")), 1)
        ok(ola:Log("auction notice AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION")[1], "logged as it came")
        ola:Fire("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Linen Cloth.")
        w:RunTimers()
        eq((A:Count("auction")), 1, "the same sale in chat too: once")
    end)

    -- (Forever's notices, the log 2026-12-07: "4 / Nexus Crystal" sold, "2 / Ironfeather Leggings (x3)" won)
    test("the notice's kind decides: a won auction is no sale; a stack's count is not part of the item", function()
        local w, ola = Setup({ "sjorover", "glupsk" })
        ola:Dice(0)
        local A = ola.ns.Activity
        ola:Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 2, "Ironfeather Leggings (x3)")
        w:RunTimers()
        eq((A:Count("auction")), 0, "won, not sold")
        ola:Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Nexus Crystal (x2)")
        w:RunTimers()
        eq((A:Count("auction")), 1)
        ok(ola:Log("auction %+1 .*Nexus Crystal")[1], "the item noted")
        no(ola:Log("auction %+1 .*%(x2%)")[1], "without its count")
    end)

    test("two stacks of the same item sold a moment apart: two sales", function()
        local w, ola = Setup({ "sjorover", "glupsk" })
        ola:Dice(0)
        local A = ola.ns.Activity
        ola:Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Runecloth")
        w:Run(3)
        ola:Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Runecloth")
        w:RunTimers()
        eq((A:Count("auction")), 2)
    end)

    -- (2026-12-07, the user picked it from the log: "5 / Nexus Crystal" after it had sold twice)
    test("an auction back unsold: its own egg, by nature; a sale's or a won one's notice isn't one", function()
        local w, ola = Setup({ "sjorover", "glupsk" })
        ola:Dice(0)
        local A = ola.ns.Activity
        ola:Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 2, "Ironfeather Leggings")
        w:RunTimers()
        eq((A:Count("unsold")), 0)
        ola:Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 5, "Nexus Crystal (x2)")
        w:RunTimers()
        eq((A:Count("unsold")), 1)
        eq((A:Count("auction")), 0, "not a sale")
        ok(ola:Log("unsold %+1 .*Nexus Crystal")[1])
        no(ola:Log("unsold %+1 .*%(x2%)")[1])
        eq(ola:Eggs("usolgt"), 1)
        ok(ola:Printed("En skatt skal man ikke selge billig, kaptein!", true))
    end)

    test("a client without ERR_AUCTION_SOLD_S still hears a sale, by the enUS words; what it listens to is logged", function()
        local w, ola = Setup({ "sjorover", "glupsk" })
        ola:Dice(0)
        ola.env.ERR_AUCTION_SOLD_S = nil
        ola:Fire("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Wool Cloth.")
        w:RunTimers()
        eq((ola.ns.Activity:Count("auction")), 1)
        ok(ola:Log("auction: listening to CHAT_MSG_SYSTEM")[1])
    end)
end
