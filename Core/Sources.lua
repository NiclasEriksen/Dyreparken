---@class Dyreparken
local ns = select(2, ...)

-- The activity engine's sources (Core/Activity.lua), by area: what in the game counts as each activity in
-- Activity.KINDS. Split from the engine 2026-11-14 (round 2: docs/ROUND2.md 3.4). A source:
-- Activity:Source({ id, events, unit, when, filter, hook, start, available }), read the engine's header.
---@class Dyreparken.Activity
local Activity = ns.Activity
local Today, Plain = ns.Today, ns.Plain
local PetNow = Activity.PetNow -- (the companion out: key, and whether it's the adopted one)

-- A developer's line worth one look a session per value (true the first time): a window type, a buff's spell.
-- (Only while the log is on: one turned on later still sees each once.)
local logged = {}
function Activity.OnceLogged(what, value)
    if not ns.Debug.enabled then return false end
    local k = tostring(what) .. "\31" .. tostring(value)
    if logged[k] then return false end
    logged[k] = true
    return true
end

------------------------------------------------------------------------------
-- The sources. What each relies on, and whether a probe has seen it on Forever, is in docs/FOREVER_API.md
-- (or said by the source); a missing event or string only hides its activity.
------------------------------------------------------------------------------
-- A boss died (any difficulty). ENCOUNTER_END: id, name, difficulty, size, success.
Activity:Source({ id = "boss", events = { "ENCOUNTER_END" }, filter = function(_, id, name, _, _, success)
    if Plain(success) ~= 1 then return nil end
    return 1, tostring(Plain(name) or Plain(id) or "?")
end })

-- A quest handed in.
Activity:Source({ id = "quest", events = { "QUEST_TURNED_IN" }, filter = function(_, questID)
    return 1, tostring(Plain(questID) or "?")
end })

-- Honorable kills: the session counter went up (by how much).
local lastHK
local function SessionHK()
    if type(GetPVPSessionStats) ~= "function" then return nil end
    return Plain((GetPVPSessionStats()))
end
Activity:Source({
    id = "pvp",
    events = { "PLAYER_PVP_KILLS_CHANGED" },
    available = function() return type(GetPVPSessionStats) == "function" end,
    start = function() lastHK = SessionHK() end,
    filter = function()
        local hk = SessionHK()
        if type(hk) ~= "number" then return nil end
        local before = lastHK
        lastHK = hk
        if not before or hk <= before then return nil end
        return hk - before
    end,
})

-- Gathering: your own successful casts of Herb Gathering, Mining, Fishing
-- or Skinning, out of combat. Known spell ids first (the classic ranks),
-- else the spell's name. Herbs seen on Forever (2026-11-08); the other three by the same path.
local GATHER_IDS = {
    [2366] = "herb", [2368] = "herb", [3570] = "herb", [11993] = "herb",
    [2575] = "mine", [2576] = "mine", [3564] = "mine", [10248] = "mine",
    [7620] = "fish", [7731] = "fish", [7732] = "fish", [18248] = "fish",
    [8613] = "skin", [8617] = "skin", [8618] = "skin", [10768] = "skin",
}
local GATHER_NAMES = { ["herb gathering"] = "herb", mining = "mine", fishing = "fish", skinning = "skin" }
function Activity.GatherKind(spellID)
    local id = Plain(spellID)
    if type(id) ~= "number" then return nil end
    if GATHER_IDS[id] then return GATHER_IDS[id] end
    local name = ns.SpellName(id)
    return type(name) == "string" and GATHER_NAMES[name:lower()] or nil
end
for _, kind in ipairs({ "herb", "mine", "fish", "skin" }) do
    Activity:Source({ id = kind, events = { "UNIT_SPELLCAST_SUCCEEDED" }, unit = "player",
        filter = function(_, unit, _, spellID)
            if unit ~= "player" or ns.InCombat() then return nil end
            if Activity.GatherKind(spellID) == kind then return 1 end
        end })
end

-- A flight path taken (a function hook: it can't be unregistered, so it
-- does nothing while nobody wants "taxi"). Counted as you land, not as you take off (2026-11-18, the user: the
-- pet "kissed the ground after landing" a few seconds into the flight; its lines speak of the whole flight):
-- the take-off arms it, and the landing is the first dismount or control gained off the taxi (seen 2026-11-18:
-- PLAYER_MOUNT_DISPLAY_CHANGED at take-off and again at the landing), watched only during the flight.
-- A landing counts only after the taxi was seen (review 2026-11-19): mounted at the flight master, picking a node
-- dismounts you before the taxi starts, and a TakeTaxiNode that fails (no money) starts nothing. So the taxi is
-- read at each event and a few seconds after the take-off, and the watch ends unused if none saw it by
-- TAKEOFF_WITHIN.
Activity.LANDED_AFTER = 2 -- seconds after landing: on your feet first
Activity.TAKEOFF_WITHIN = 10
local FLIGHT = { name = "TaxiFlight" }
local flightT = ns.Timers()
local flying = false
local function Landed()
    local on = Plain(UnitOnTaxi("player"))
    if on == true then flying = true; return end
    if on ~= false or not flying then return end
    flying = false
    flightT:Cancel()
    ns.Events:OffAll(FLIGHT)
    C_Timer.After(Activity.LANDED_AFTER, function() Activity:Emit("taxi", 1) end)
end
Activity:Source({
    id = "taxi",
    available = function() return type(TakeTaxiNode) == "function" end,
    hook = function(fire)
        if type(TakeTaxiNode) == "function" then hooksecurefunc("TakeTaxiNode", fire) end
    end,
    filter = function()
        if not ns.Events:Has("PLAYER_MOUNT_DISPLAY_CHANGED", FLIGHT) then
            ns.Events:On("PLAYER_MOUNT_DISPLAY_CHANGED", FLIGHT, Landed)
            ns.Events:On("PLAYER_CONTROL_GAINED", FLIGHT, Landed)
        end
        flying = false
        flightT:Cancel()
        flightT:Every(2, Activity.TAKEOFF_WITHIN / 2, function(n)
            if Plain(UnitOnTaxi("player")) == true then flying = true; return flightT:Cancel() end
            if n * 2 >= Activity.TAKEOFF_WITHIN then ns.Events:OffAll(FLIGHT) end -- (no take-off: it failed)
        end)
        return nil
    end,
})

------------------------------------------------------------------------------
-- The traits' activities (probed 2026-11-08, build 70862, docs/FOREVER_API.md).
------------------------------------------------------------------------------
local function Own(guid)
    return type(Plain(guid)) == "string" and guid == UnitGUID("player")
end

-- What "once a day" (and the emotes' few minutes) remembers, in the character's data for today only (review
-- 2026-11-21: in memory, a /reload or a relog counted them again): { day, met = { ["owner\31species"] = true },
-- guildpet = { ... }, guildgroup = true, emote = { [kind] = server time } }. A new day starts it empty.
local function DayState()
    local t, today = ns.DB.char.sourcesDay, Today()
    if not t or t.day ~= today then
        t = { day = today }
        ns.DB.char.sourcesDay = t
    end
    return t
end
-- A set in today's state, made on its first use.
local function DaySet(name)
    local t = DayState()
    t[name] = t[name] or {}
    return t[name]
end

-- Emotes: CHAT_MSG_TEXT_EMOTE carries our own emote as text ("You dance
-- with Panda Cub."); the DoEmote hook never fires for typed emotes. English
-- text: the client is enUS. "cuddle" needs the companion out to be named in
-- it: "/pet" alone ("You need to be petted.") isn't petting it.
local DANCE = { "danc" }
-- Silly ones (Skøyer, 2026-11-12): /laugh, /giggle, /joke and /silly, /cheer, /tickle, /flex, /chicken, /train.
-- More (2026-12-20, the user: players were confused by Skøyer): /bonk at anyone, /rofl, /chuckle, /cackle,
-- /raspberry, /mock, /boggle, /burp, /fart. Their enUS texts are from the classic client, unverified on Forever
-- (Verify: fun<name>). { name, pattern }: the name goes in the activity's extra ("emote:rofl").
Activity.FUN_EMOTES = { { "laugh", "^you laugh" }, { "giggle", "^you giggle" }, { "joke", "^you tell a joke" },
    { "cheer", "^you cheer" }, { "tickle", "^you tickle" }, { "flex", "^you flex" }, { "chicken", "cluck, chicken" },
    { "train", "choo choo" }, { "bonk", "^you bonk " }, { "rofl", "^you roll on the floor laughing" },
    { "chuckle", "chuckle" }, { "cackle", "^you cackle" }, { "raspberry", "^you stick your tongue out" },
    { "raspberry", "raspberr" }, { "mock", "^you mock" }, { "boggle", "^you boggle" }, { "burp", "belch" },
    { "fart", "^you fart" } }
local CUDDLE = { "^you pet ", "^you hug ", "^you cuddle ", "^you love ", "^you snuggle " }
local function Matches(text, list)
    for _, pat in ipairs(list) do if text:find(pat) then return true end end
    return false
end
-- The kind of an emote of yours ("dance", "fun", "cuddle") and, for a silly one, which.
function Activity.EmoteKind(text)
    text = Plain(text)
    if type(text) ~= "string" then return nil end
    local lower = text:lower()
    if Matches(lower, DANCE) then return "dance" end
    for _, e in ipairs(Activity.FUN_EMOTES) do
        if lower:find(e[2]) then return "fun", e[1] end
    end
    if Matches(lower, CUDDLE) then
        local _, guid = ns.Pets:OutKey()
        local name = guid and ns.Pets:WorldName(guid)
        if name and text:find(name, 1, true) then return "cuddle" end
    end
    return nil
end
-- Each kind counts once per EMOTE_EVERY, like a dive (review 2026-11-19, the user: five /dance filled a 25-point
-- like in seconds; a like you live with, not a macro). A minute since 2026-11-22 (the user: five was "a bit
-- harsh"; jumps and chat are spaced as much in Bond.SPACED).
-- (Server time, kept with the day's state: through a /reload too. A new day forgets it, a minute at most.)
Activity.EMOTE_EVERY = 60
local function Spaced(kind)
    local last, now = DaySet("emote"), ns.Now()
    if last[kind] and now - last[kind] < Activity.EMOTE_EVERY then return false end
    last[kind] = now
    return true
end
for _, kind in ipairs({ "dance", "cuddle" }) do
    Activity:Source({ id = kind, events = { "CHAT_MSG_TEXT_EMOTE" }, filter = function(_, text, ...)
        if not Own((select(11, ...))) then return nil end
        if Activity.EmoteKind(text) ~= kind or not Spaced(kind) then return nil end
        return 1
    end })
end

-- Tull og tøys (Skøyer's and Tivolidyr's like; 2026-12-20, the user: "people seem a bit confused by it"): a silly
-- emote, a laugh of yours in chat, a rolled 1 or a fall (those two from their own sources: `from`). All of it once a
-- minute, as the emotes. extra: "emote:<name>", "laugh", "roll", "fall" (Quirks' egg fjas reads it).
-- Your own chat lines in every channel (the user), only while the like or an egg wants it: say is busy in a city.
-- A whisper you send has the other's name and GUID on it, so it's ours by its event.
Activity.LAUGH_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER_INFORM" }
-- A word of laughter, whole words only (lower case, the ends' punctuation off): haha, hehe, hihi and longer, lol,
-- lmao, rofl, xd, :d, and the Norwegian fleip (fleipe, fleibe, fleibete: the user's).
Activity.LAUGH_WORDS = { "^h[aei]h[aei][haei]*$", "^lo+l+$", "^lmf?a+o+$", "^rofl$", "^x+d+$", "^[:;=]%-?d+$", "^flei[pb]" }
function Activity.Laughs(text)
    text = Plain(text)
    if type(text) ~= "string" then return false end
    for word in text:lower():gmatch("%S+") do
        word = word:gsub("^[%(\"'*]+", ""):gsub("[%.,!%?%)\"'*]+$", "")
        if word ~= "" and Matches(word, Activity.LAUGH_WORDS) then return true end
    end
    return false
end
local funEvents = { "CHAT_MSG_TEXT_EMOTE" }
for _, e in ipairs(Activity.LAUGH_EVENTS) do funEvents[#funEvents + 1] = e end
Activity:Source({ id = "fun", events = funEvents, from = { "roll", "fall" },
    filter = function(event, text, ...)
        if event == "CHAT_MSG_TEXT_EMOTE" then
            if not Own((select(11, ...))) then return nil end
            local kind, name = Activity.EmoteKind(text)
            if kind ~= "fun" or not Spaced("fun") then return nil end
            if name == "bonk" then -- (at the pet out: Bonds:EmotedAt answers it, so its own name)
                local _, guid = ns.Pets:OutKey()
                local pet = guid and ns.Pets:WorldName(guid)
                if pet and Plain(text):find(pet, 1, true) then name = "bonkpet" end
            end
            return 1, "emote:" .. name
        end
        if event ~= "CHAT_MSG_WHISPER_INFORM" and not Own((select(11, ...))) then return nil end
        if not Activity.Laughs(text) or not Spaced("fun") then return nil end
        return 1, "laugh"
    end,
    relay = function(id)
        if Spaced("fun") then return 1, id end
    end })

-- Someone's emote at you (2026-12-06, the content pass §3): another player's /hug, /kiss, /wave, /bow or /cheer with
-- you as its target, as the enUS client says it ("Kari hugs you."). extra: "kind\31who". Once a minute per kind, as
-- your own emotes; a guildmate's counts as meeting them too (meet: Venneflokk's like).
Activity.AT_YOU = { { "hug", " hugs you%.$" }, { "kiss", " kisses you%.$" }, { "wave", " waves at you%.$" },
    { "bow", " bows before you%.$" }, { "cheer", " cheers at you%.$" } }
function Activity.EmoteAtYou(text)
    text = Plain(text)
    if type(text) ~= "string" then return nil end
    for _, row in ipairs(Activity.AT_YOU) do
        local who = text:match("^(.-)" .. row[2])
        if who and who ~= "" then return row[1], who end
    end
end
Activity:Source({ id = "emoted", events = { "CHAT_MSG_TEXT_EMOTE" }, filter = function(_, text, sender, ...)
    if Own((select(10, ...))) then return nil end
    local kind, who = Activity.EmoteAtYou(text)
    if not kind then return nil end
    local last, now = DaySet("emoted"), ns.Now()
    if last[kind] and now - last[kind] < Activity.EMOTE_EVERY then return nil end
    last[kind] = now
    local name = ns.NormalizeName(Plain(sender) or who)
    if name and ns.Guild:IsMember(name) then Activity:Emit("meet", 1, name) end
    return 1, kind .. "\31" .. who
end })

-- A big repair bill (2026-12-06, the content pass §3): what "Repair all" cost, read as the vendor's window opens and
-- after each change of your gear's durability, told when you press it (RepairAllItems, hooked) and it was over
-- Activity.RepairBig() (5 gold at 60, less below: a squared share of your level). extra: copper.
Activity.REPAIR_BIG, Activity.REPAIR_MIN = 50000, 2000
function Activity.RepairBig()
    local level = Plain(UnitLevel("player")) or 60
    return math.max(Activity.REPAIR_MIN, math.floor(Activity.REPAIR_BIG * (level / 60) ^ 2))
end
local repairCost = 0
Activity:Source({ id = "repair", events = { "MERCHANT_SHOW", "UPDATE_INVENTORY_DURABILITY" },
    available = function() return type(GetRepairAllCost) == "function" and type(RepairAllItems) == "function" end,
    hook = function(fire)
        if type(RepairAllItems) == "function" then hooksecurefunc("RepairAllItems", function() fire() end) end
    end,
    filter = function(event)
        if event ~= "hook" then
            repairCost = Plain((GetRepairAllCost())) or 0
            return nil
        end
        local cost = repairCost
        repairCost = 0
        if type(cost) == "number" and cost >= Activity.RepairBig() then return 1, cost end
    end })

-- One of your auctions sold (2026-12-06, the content pass §3): ERR_AUCTION_SOLD_S, "A buyer has been found for your
-- auction of %s.". extra: the item. The modern client's auction house tells it with its own notice
-- (AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION: notification, text; 2026-12-07, the user sold one and nothing was
-- counted: no system chat line came), the classic one in system chat: both heard, the events the client has; every
-- notice logged as it comes. The notice carries its kind and the item alone, not the sentence (the log, 2026-12-07).
Activity.AUCTION_EVENTS = { "CHAT_MSG_SYSTEM", "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", "AUCTION_HOUSE_SHOW_NOTIFICATION" }
local auctionEvents = {}
for _, e in ipairs(Activity.AUCTION_EVENTS) do
    local valid = C_EventUtils and C_EventUtils.IsEventValid
    if e == "CHAT_MSG_SYSTEM" or not valid or valid(e) then auctionEvents[#auctionEvents + 1] = e end
end
local lastSold
-- (the client's own words, else the enUS ones: a client without the global was deaf to sales, 2026-12-07)
Activity.AUCTION_SOLD_EN = "A buyer has been found for your auction of %s."
local function SoldPattern() return Activity.FormatPattern(_G.ERR_AUCTION_SOLD_S or Activity.AUCTION_SOLD_EN) end
-- The notice's kind for a sale: Enum.AuctionHouseNotification.AuctionSold, 4 where the client lacks the enum.
function Activity.AuctionSoldKind()
    local e = Enum and Enum.AuctionHouseNotification
    return e and e.AuctionSold or 4
end
local toldGlobal
Activity:Source({ id = "auction", events = auctionEvents,
    start = function()
        if toldGlobal then return end
        toldGlobal = true
        ns.Log("Activity", "auction: listening to %s; ERR_AUCTION_SOLD_S %s", table.concat(auctionEvents, ", "),
            _G.ERR_AUCTION_SOLD_S and ("%q"):format(_G.ERR_AUCTION_SOLD_S) or "missing (the enUS words instead)")
    end,
    filter = function(event, a, b)
        local pattern = SoldPattern()
        local text
        if event == "CHAT_MSG_SYSTEM" then
            text = Plain(a)
            -- (any system line about an auction, logged: in case Forever words a sale otherwise)
            if type(text) == "string" and text:lower():find("auction", 1, true) then ns.Log("Activity", "auction line: %s", text) end
        else
            ns.Log("Activity", "auction notice %s: %s / %s", event, tostring(Plain(a)), tostring(Plain(b)))
            text = Plain(b)
            -- (the notice's text is the item alone, its kind says what happened: Forever, 2026-12-07, a sale was
            -- "4 / Nexus Crystal", a won auction "2 / Ironfeather Leggings (x3)")
            if Plain(a) == Activity.AuctionSoldKind() then
                text = type(text) == "string" and text ~= "" and text or "?"
                pattern = nil
            end
        end
        if type(text) ~= "string" then return nil end
        local item = not pattern and text or text:match(pattern)
        if not item then return nil end
        item = item:gsub("%s*%(x%d+%)$", "")
        -- (the same sale told both ways, chat and notice: once. Only across the two: four stacks of Runecloth sold
        -- within 21 s are four notices, one was lost to this, the log 2026-12-07)
        local now = GetTime()
        if lastSold and lastSold.item == item and lastSold.event ~= event and now - lastSold.at < 5 then return nil end
        lastSold = { item = item, at = now, event = event }
        return 1, item
    end })

-- One of your auctions ran out unsold (2026-12-07, the user picked it from the log's ideas): the auction house's
-- notice of kind Enum.AuctionHouseNotification.AuctionExpired (5 where the enum is missing; Forever's log of
-- 2026-12-07: a Nexus Crystal sold twice, then "5 / Nexus Crystal"). extra: the item. Only the notice: the classic
-- chat line isn't heard on Forever (the auction source logs every notice already).
function Activity.AuctionExpiredKind()
    local e = Enum and Enum.AuctionHouseNotification
    return e and e.AuctionExpired or 5
end
local noticeEvents = {}
for _, e in ipairs(auctionEvents) do if e ~= "CHAT_MSG_SYSTEM" then noticeEvents[#noticeEvents + 1] = e end end
Activity:Source({ id = "unsold", events = noticeEvents,
    filter = function(_, kind, text)
        if Plain(kind) ~= Activity.AuctionExpiredKind() then return nil end
        text = Plain(text)
        local item = type(text) == "string" and text ~= "" and text:gsub("%s*%(x%d+%)$", "") or "?"
        return 1, item
    end })

-- A fall (2026-11-12, the user: "taking a lot of fall damage should be an event"). Read from health until
-- 2026-11-19, when the log showed UnitHealth("player") is secret out of combat too: it never fired. What a fall
-- looks like (/dp probe api fall, the user's jumps, build 70959): out of combat, at the landing, UNIT_COMBAT on you,
-- "WOUND", physical (school 1), its amount secret; nothing for a hop that doesn't hurt. So a fall is that: damage
-- out of a fight, still out of one FALL_CHECK later (a mob's first hit starts a fight). How big is unknown (the
-- amount is secret): any fall that hurts. A fight begun in that moment, even one over already (a mob that hit
-- first, killed at once: the user asked, 2026-11-19), makes it not a fall. extra: "dead" when it was the end of you.
-- Not a fall either (review 2026-11-21, the log: 12 of 26 came 0.5-1.1 s after a fight's end, the fatal ones all a
-- wipe at a boss, two hits two falls): a hit within FALL_AFTER_FIGHT of a fight's end (a mob's last swing lands as
-- it ends; dying ends one too), a hit on you dead since before it (a fatal fall's PLAYER_DEAD comes with its hit),
-- and a second hit within FALL_AGAIN of one (the landing and a bounce).
-- How big (2026-11-23, the user: a line about "such a height" after 5% of health): the amount is secret, so the
-- air time since your last jump (JumpOrAscendStart, hooked once the fall is watched) is the one measure. From
-- FALL_HIGH s in the air and no longer than FALL_AIR_MAX (a jump long before isn't this fall) it was a big one,
-- extra "high"; a fall with no jump to time it, or a short one, has none. The physics' guess: damage starts near
-- 1.7 s of air after a jump (about 16 yards), a third of your health near 2.2 s; logged to tune.
Activity.FALL_CHECK = 0.5
Activity.FALL_AFTER_FIGHT, Activity.FALL_AGAIN = 2.5, 5
Activity.FALL_HIGH, Activity.FALL_AIR_MAX = 2.2, 8
-- A jump that has landed isn't a later fall's (review 2026-11-24 Q22: hop about, step off a ledge 3 s later, and
-- "such a height"). /dp probe watch, 2026-11-24: 138 jumps, IsFalling 1 at 0.3 s in nearly all, a plain jump back on
-- its feet by 1 s. So one read a second after the jump key: down already, it's forgotten.
Activity.JUMP_LANDED = 1
local lastFall
Activity:Source({ id = "fall", events = { "UNIT_COMBAT" }, unit = "player", when = "peace",
    hook = function()
        if type(JumpOrAscendStart) == "function" then
            hooksecurefunc("JumpOrAscendStart", function()
                local at = GetTime()
                Activity.jumpAt = at
                if type(IsFalling) ~= "function" then return end
                C_Timer.After(Activity.JUMP_LANDED, function()
                    if Activity.jumpAt == at and Plain(IsFalling()) == false then Activity.jumpAt = nil end
                end)
            end)
        end
    end,
    filter = function(_, unit, action, _, _, school)
        if Plain(unit) ~= "player" or Plain(action) ~= "WOUND" or Plain(school) ~= 1 then return nil end
        local at = GetTime()
        if Activity.peaceAt and at - Activity.peaceAt < Activity.FALL_AFTER_FIGHT then return nil end
        if Activity.deadAt and Activity.deadAt < at - 0.05 and Plain(UnitIsDeadOrGhost("player")) == true then return nil end
        if lastFall and at - lastFall < Activity.FALL_AGAIN then return nil end
        lastFall = at
        local air = Activity.jumpAt and at - Activity.jumpAt
        if air and air > Activity.FALL_AIR_MAX then air = nil end
        C_Timer.After(Activity.FALL_CHECK, function()
            if ns.InCombat() or (Activity.fightAt and Activity.fightAt >= at - 0.05) then return end
            local dead = Plain(UnitIsDeadOrGhost("player")) == true
            ns.Log("Activity", "fall: air %s%s", air and ("%.2f s"):format(air) or "unknown (no jump)", dead and ", dead" or "")
            Activity:Emit("fall", 1, dead and "dead" or (air and air >= Activity.FALL_HIGH and "high") or nil)
        end)
        return nil
    end })

-- Money looted (Sjørøver, 2026-11-12): CHAT_MSG_MONEY is only ever about you ("You loot 5 Silver", "Your
-- share of the loot is ..."); the event is in the client (/dp probe api).
Activity:Source({ id = "gold", events = { "CHAT_MSG_MONEY" }, filter = function() return 1 end })

-- Into stealth (Røverdyr, 2026-11-12): Stealth, Prowl, Shadowmeld. IsStealthed is in the client; no stealth
-- event was probed, so the player's aura changes (UNIT_AURA, which works) are when to look.
local stealthed
Activity:Source({ id = "sneak", events = { "UNIT_AURA" }, unit = "player",
    available = function() return type(IsStealthed) == "function" end,
    start = function() -- (as it is now: the next stealth counts)
        if type(IsStealthed) == "function" then stealthed = Plain(IsStealthed()) and true or false end
    end,
    filter = function()
        local now = Plain(IsStealthed()) and true or false
        local was = stealthed
        stealthed = now
        if now and was == false then return 1 end
    end })

-- Another player's companion met (Venneflokk, 2026-11-12): under the mouse (Tooltip's COMPANION_SEEN, out
-- of combat), each owner's pet once a day.
Activity:Source({ id = "meet", hook = function(fire)
    ns.Bus:On("COMPANION_SEEN", function(species, owner) fire(species, owner) end)
end, filter = function(_, species, owner)
    if type(owner) ~= "string" or owner == ns.PlayerKey() then return nil end
    local met, id = DaySet("met"), owner .. "\31" .. tostring(species)
    if met[id] then return nil end
    met[id] = true
    return 1, owner
end })

-- A guildmate's companion met (2026-11-14, a wish for social pets): as "meet", the owner in the guild.
Activity:Source({ id = "guildpet", hook = function(fire)
    ns.Bus:On("COMPANION_SEEN", function(species, owner) fire(species, owner) end)
end, filter = function(_, species, owner)
    if type(owner) ~= "string" or owner == ns.PlayerKey() or ns.Guild:IsMember(owner) ~= true then return nil end
    local met, id = DaySet("guildpet"), owner .. "\31" .. tostring(species)
    if met[id] then return nil end
    met[id] = true
    return 1, owner
end })

-- In a group with a guildmate (2026-11-14, a wish for social pets): once a day, when the first one is there (a
-- raid's every roster change would count again otherwise; a regroup or a /reload too, review 2026-11-21). Already
-- together with the wish made: Wish:Auto.
function Activity.Guildmate()
    if not IsInGroup() then return nil end
    local me = ns.PlayerKey()
    for _, key in ipairs(ns.GroupKeys()) do
        if key ~= me and ns.Guild:IsMember(key) == true then return key end
    end
end
Activity:Source({ id = "guildgroup", events = { "GROUP_ROSTER_UPDATE" }, filter = function()
    local t = DayState()
    if t.guildgroup then return nil end
    local who = Activity.Guildmate()
    if not who then return nil end
    t.guildgroup = true
    return 1, who
end })

-- Bad luck in a fight (2026-11-14, the user: "missing 5 weapon swings in a row, or 3 spells resisted by enemy in a
-- row"). No combat log on Forever: UNIT_COMBAT on the target says each hit's action (WOUND, MISS, DODGE, PARRY,
-- RESIST...) and school, not who hit (docs/FOREVER_API.md). So only when it can be no one else's: solo, no
-- combat pet of yours out (a hunter's or a warlock's would miss and be resisted too), and for swings with
-- your auto-attack on. A hit of the same kind between them breaks the run. RESIST on Forever is unverified.
Activity.MISS_STREAK, Activity.RESIST_STREAK = 5, 3
local AVOIDED = { MISS = true, DODGE = true, PARRY = true }
local streak = { misses = 0, resisted = 0 }
-- (a pet we can't tell is there, its read secret, counts as there: its misses would be ours otherwise)
local function Alone()
    local pet = UnitExists("pet")
    return not (Plain(IsInGroup()) == true or ns.IsSecret(pet) or Plain(pet) == true)
end
-- One more in the run: 1 (the activity) when it reaches n, and the run starts over.
local function Streak(id, n)
    streak[id] = streak[id] + 1
    if streak[id] < n then return nil end
    streak[id] = 0
    return 1
end
Activity:Source({ id = "misses", events = { "UNIT_COMBAT" }, unit = "target", when = "fight",
    start = function() streak.misses = 0 end, filter = function(_, unit, action, _, _, school)
    action, school = Plain(action), Plain(school)
    if unit ~= "target" or type(action) ~= "string" or not Alone() then return nil end
    if AVOIDED[action] then
        if not ns.AutoAttacking() then return nil end
        return Streak("misses", Activity.MISS_STREAK)
    end
    if action == "WOUND" and school == 1 then streak.misses = 0 end
end })
Activity:Source({ id = "resisted", events = { "UNIT_COMBAT" }, unit = "target", when = "fight",
    start = function() streak.resisted = 0 end, filter = function(_, unit, action, _, _, school)
    action, school = Plain(action), Plain(school)
    if unit ~= "target" or type(action) ~= "string" or not Alone() then return nil end
    if action == "RESIST" then return Streak("resisted", Activity.RESIST_STREAK) end
    if action == "WOUND" and type(school) == "number" and school ~= 1 then streak.resisted = 0 end
end })

-- A playdate (2026-11-14, a wish for social pets): Playdate.lua emits it, as it happens.
Activity:Source({ id = "playmate", events = {} })
-- A guildmate's /klapp on a pet of yours (2026-11-19, the user: a rare wish): Bonds:Patted emits it.
Activity:Source({ id = "patted", events = {} })

-- A line of our own in guild chat (only the sender is read, never the text).
Activity:Source({ id = "chat", events = { "CHAT_MSG_GUILD" }, filter = function(_, _, ...)
    if Own((select(11, ...))) then return 1 end
end })

-- Under water: the breath timer starts draining (scale -1). It also fires
-- when it refreshes, so one dive a minute at most.
local lastDive = 0
Activity:Source({ id = "dive", events = { "MIRROR_TIMER_START" }, filter = function(_, timer, _, _, scale)
    if Plain(timer) ~= "BREATH" or Plain(scale) ~= -1 or GetTime() - lastDive < 60 then return nil end
    lastDive = GetTime()
    return 1
end })

-- A level gained (the payload's first value; UnitLevel lags behind it).
Activity:Source({ id = "level", events = { "PLAYER_LEVEL_UP" }, filter = function(_, level)
    return 1, tostring(Plain(level) or "?")
end })

-- Back on your feet after dying. PLAYER_ALIVE also fires at every loading
-- screen, so only after a PLAYER_DEAD; the companion is counted a little
-- later, once it's back out.
local died = false
Activity:Source({ id = "revive", events = { "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" },
    filter = function(event)
        if event == "PLAYER_DEAD" then died = true; return nil end
        -- (Plain: a secret would throw here, and the source would be off for the session, review 2026-11-19)
        if not died or Plain(UnitIsDeadOrGhost("player")) ~= false then return nil end
        died = false
        C_Timer.After(10, function() Activity:Emit("revive", 1) end)
    end })

-- A wipe (2026-11-17, the user: "only count full group wipes"): you died in a group of WIPE_GROUP or more,
-- party or raid, and so did everyone else. Looked at as you fall (you were the last), as you release (they
-- fell after you; a ghost is dead too) and when a boss fight fails while you're dead (the game's own word
-- for it, whatever we can read of the others). Told, like revive, once you're back on your feet and your pet
-- is out again (dead, you have none), with the boss you fell to if one was up (ENCOUNTER_START's name).
-- In a battleground it's "routed": you died with more than ROUTED_SHARE of your team dead, looked at as you
-- fall. Teammates' UnitIsDeadOrGhost is unprobed (party, raid, battleground): only plain answers count, at
-- least WIPE_GROUP of them, and each count is logged.
Activity.WIPE_GROUP, Activity.ROUTED_SHARE = 5, 0.75
local down, encounter = nil, nil -- down: { boss, wiped, routed } since you fell in a big group; encounter: the boss up now
-- How many of the group are dead, of how many we can read (you included).
local function Fallen(why)
    local n, read, dead = Plain(GetNumGroupMembers()) or 0, 0, 0
    local raid = Plain(IsInRaid()) == true
    for i = 1, raid and n or math.min(n, 5) do
        local unit = raid and ("raid" .. i) or (i == 1 and "player" or ("party" .. (i - 1)))
        local d = Plain(UnitIsDeadOrGhost(unit))
        if d ~= nil then
            read = read + 1
            if d then dead = dead + 1 end
        end
    end
    ns.Log("Activity", "%s? %d of %d read dead, of %d", why, dead, read, n)
    return dead, read
end
local function Wiped()
    local dead, read = Fallen("wipe")
    return read >= Activity.WIPE_GROUP and dead == read
end
Activity:Source({ id = "wipe", events = { "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" },
    filter = function(event, ...)
        if event == "ENCOUNTER_START" then
            local name = Plain((select(2, ...)))
            encounter = type(name) == "string" and name or nil
            return nil
        elseif event == "ENCOUNTER_END" then
            if down and not down.routed and Plain((select(5, ...))) == 0 then down.wiped = true end
            encounter = nil
            return nil
        elseif event == "PLAYER_DEAD" then
            down = nil
            if not (Plain(IsInGroup()) and (Plain(GetNumGroupMembers()) or 0) >= Activity.WIPE_GROUP) then return nil end
            local kind = select(2, IsInInstance())
            if kind == "pvp" then
                local dead, read = Fallen("routed")
                if read >= Activity.WIPE_GROUP and dead > read * Activity.ROUTED_SHARE then down = { routed = true } end
            elseif kind ~= "arena" then
                down = { boss = encounter, wiped = Wiped() }
            end
            return nil
        end
        if not down then return nil end
        if Plain(UnitIsDeadOrGhost("player")) then -- (released: a ghost now)
            if not (down.wiped or down.routed) and Wiped() then down.wiped = true end
            return nil
        end
        local d = down
        down = nil
        if not (d.wiped or d.routed) then return nil end
        local id, boss = d.routed and "routed" or "wipe", not d.routed and d.boss or nil
        C_Timer.After(10, function() Activity:Emit(id, 1, boss) end)
    end })

-- AFK in a city or an inn: a nap. As you go AFK only (review 2026-11-21: PLAYER_FLAGS_CHANGED comes for every
-- flag, DND or PvP, and each one while AFK counted again).
local afk
Activity:Source({ id = "nap", events = { "PLAYER_FLAGS_CHANGED" }, unit = "player",
    start = function() afk = Plain(UnitIsAFK("player")) == true end,
    filter = function(_, unit)
        if unit ~= "player" then return nil end
        local now = Plain(UnitIsAFK("player"))
        if type(now) ~= "boolean" then return nil end -- (unreadable: no change we can tell)
        local was = afk
        afk = now
        if now and not was and Plain(IsResting()) then return 1 end
    end })

-- Going home: your own Hearthstone (8690, seen on Forever 2026-11-08), or a
-- class's own way home: the shaman's Astral Recall (556) and the druid's
-- Teleport: Moonglade (18960), by id or by name (those two unverified).
local HOME_IDS = { [8690] = true, [556] = true, [18960] = true }
local HOME_NAMES = { ["Hearthstone"] = true, ["Astral Recall"] = true, ["Teleport: Moonglade"] = true }
Activity:Source({ id = "hearth", events = { "UNIT_SPELLCAST_SUCCEEDED" }, unit = "player",
    filter = function(_, unit, _, spellID)
        if unit ~= "player" then return nil end
        local id = Plain(spellID)
        if HOME_IDS[id] then return 1, tostring(id) end
        local name = ns.SpellName(id)
        if HOME_NAMES[name] then return 1, name end
    end })

-- Jumping: one "jump" per 10 jumps (a function hook: idle when unwanted).
-- And a row of them (2026-12-06, an egg): jumps no more than JUMP_ROW_GAP s apart, told as "jumprow" (extra: how
-- many) once JUMP_ROW_QUIET s pass without one.
Activity.JUMP_ROW_GAP, Activity.JUMP_ROW_QUIET = 3, 6
local jumps = 0
local row, rowAt = 0, nil
Activity:Source({
    id = "jump",
    available = function() return type(JumpOrAscendStart) == "function" end,
    hook = function(fire)
        if type(JumpOrAscendStart) == "function" then hooksecurefunc("JumpOrAscendStart", fire) end
    end,
    filter = function()
        jumps = jumps + 1
        local now = GetTime()
        row = (rowAt and now - rowAt <= Activity.JUMP_ROW_GAP) and row + 1 or 1
        rowAt = now
        C_Timer.After(Activity.JUMP_ROW_QUIET, function()
            if rowAt == now and row > 1 then
                local n = row
                row, rowAt = 0, nil
                Activity:Emit("jumprow", 1, n)
            end
        end)
        if jumps % 10 == 0 then return 1 end
    end,
})

-- A place this companion has never been: the map id, or the zone's name
-- inside instances (C_Map has no map there). Read a few seconds after the
-- loading screen, when the companion is back out.
function Activity.Place()
    local map = C_Map and C_Map.GetBestMapForUnit and Plain(C_Map.GetBestMapForUnit("player"))
    if type(map) == "number" then return "m" .. map end
    local zone = Plain(GetZoneText())
    if type(zone) == "string" and zone ~= "" then return "z" .. zone end
end
function Activity:CheckPlace()
    local key = PetNow()
    local place = Activity.Place()
    if not key or not place then return end
    local all = ns.DB.char.places
    all[key] = all[key] or {}
    if all[key][place] then return end
    all[key][place] = true
    -- The place's name for the line it may get (Bond: a first together).
    local name = Plain(GetZoneText())
    name = type(name) == "string" and name ~= "" and name or place
    ns.DB.char.lastPlace[key] = name -- (the explore chip's tooltip names it)
    self:Emit("explore", 1, name)
end
Activity:Source({ id = "explore", events = { "ZONE_CHANGED_NEW_AREA" }, filter = function()
    C_Timer.After(5, function() Activity:CheckPlace() end)
end })

-- Skill-ups and reputation (2026-11-09): the client's own chat lines, read
-- with its format strings (so any locale works): SKILL_RANK_UP ("Your skill
-- in %s has increased to %d."), FACTION_STANDING_INCREASED ("Your %s
-- reputation has increased by %d."; Forever's: "Reputation with %s increased by %d."). extra: the skill or
-- the faction. Both verified on Forever (2026-11-09, 2026-11-11); without the format string the
-- activity is unavailable. Weapon skills count too: the day's caps keep them
-- small.
-- Built once per format string (review 2026-11-12: every CHAT_MSG_LOOT and CHAT_MSG_SYSTEM line,
-- always watched, built up to eight of them anew, three gsubs each; in a raid, every member's loot).
local patterns = {}
function Activity.FormatPattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local pat = patterns[fmt]
    if pat then return pat end
    -- Escape everything, then turn the (now escaped) %s / %d / %1$s back into captures.
    pat = fmt:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    pat = pat:gsub("%%%%%d?%%?%$?s", "(.+)"):gsub("%%%%%d?%%?%$?d", "(%%d+)")
    pat = "^" .. pat .. "$"
    patterns[fmt] = pat
    return pat
end
-- together: lines within this many seconds of the last one counted are the same gain.
Activity.gained = {} -- id -> the biggest number in its last gain's chat lines (rep: how much)
local function ChatSource(id, event, global, together)
    local pattern, last
    Activity:Source({ id = id, events = { event },
        available = function() return Activity.FormatPattern(_G[global]) ~= nil end,
        filter = function(_, text)
            text = Plain(text)
            pattern = pattern or Activity.FormatPattern(_G[global])
            if type(text) ~= "string" or not pattern then return nil end
            local name, amount = text:match(pattern)
            if not name then return nil end
            if not together then return 1, name end
            -- One gain's lines (a quest's several factions) are one activity, said once they're all in, with
            -- the biggest of them (Activity.gained: Bond says nothing of a small rep gain, 2026-11-17).
            amount = tonumber(amount) or 0
            local now = GetTime()
            if last and now - last < together then
                Activity.gained[id] = math.max(Activity.gained[id] or 0, amount)
                return nil
            end
            last, Activity.gained[id] = now, amount
            C_Timer.After(together, function() Activity:Emit(id, 1, name) end)
            return nil
        end })
end
-- Your own roll of 1-100 (2026-11-10, the user: "Hjelp Plask rolls 1 (1-100)"), by
-- /roll (CHAT_MSG_SYSTEM, RANDOM_ROLL_RESULT) or on an item (CHAT_MSG_LOOT: always
-- 1-100). Forever's loot roll lines start with a loot history link (/dp probe api,
-- 2026-11-11: "|HlootHistory:%d|h[Loot]|h: Need Roll - %d for %s by %s"), so the
-- roll is the third capture from the end (roll, item, name), with or without it.
-- A 1 (roll) or a 100 (hundred): the pet laughs at you, or is amazed.
-- Need rolls only (2026-12-15, the user): greed and disenchant come with every green in a group,
-- so a 1 or a 100 there happened all the time; losing or winning a need is what matters.
local LOOT_ROLLS = { "LOOT_ROLL_ROLLED_NEED" }
local function Me(name)
    name = type(name) == "string" and ns.NormalizeName(name)
    return name and (name == ns.PlayerKey() or name == Plain(UnitName("player")))
end
-- The roll in a loot roll line's captures (the third from the end), if the roller is you.
-- (Captures as arguments: no table for every loot line.)
local function RollOf(...)
    local n = select("#", ...)
    if n < 3 or not Me((select(n, ...))) then return nil end
    return tonumber((select(n - 2, ...)))
end
-- (The roll and the hundred both ask of the same line: read once, 2026-11-14.)
local lastRoll = {}
function Activity.Rolled(event, text)
    text = Plain(text)
    if type(text) ~= "string" then return nil end
    if lastRoll.event == event and lastRoll.text == text then return lastRoll.roll end
    local roll = Activity.ReadRoll(event, text)
    lastRoll.event, lastRoll.text, lastRoll.roll = event, text, roll
    return roll
end
function Activity.ReadRoll(event, text)
    if event == "CHAT_MSG_SYSTEM" then
        local pattern = Activity.FormatPattern(_G.RANDOM_ROLL_RESULT)
        if not pattern then return nil end
        local name, roll, low, high = text:match(pattern)
        if name and Me(name) and low == "1" and high == "100" then return tonumber(roll) end
        return nil
    end
    for _, global in ipairs(LOOT_ROLLS) do
        local pattern = Activity.FormatPattern(_G[global])
        local roll = pattern and RollOf(text:match(pattern))
        if roll then return roll end
    end
end
local function RollSource(id, value)
    Activity:Source({ id = id, events = { "CHAT_MSG_SYSTEM", "CHAT_MSG_LOOT" },
        available = function() return Activity.FormatPattern(_G.RANDOM_ROLL_RESULT) ~= nil end,
        -- (extra "loot": a need roll, not a /roll; the eggs have lines of their own for it, 2026-12-15)
        filter = function(event, text)
            if Activity.Rolled(event, text) ~= value then return nil end
            return 1, event == "CHAT_MSG_LOOT" and "loot" or nil
        end })
end
RollSource("roll", 1)
RollSource("hundred", 100)

-- An epic (or better) you looted (2026-11-11, the user): "You receive loot: [item]"
-- (LOOT_ITEM_SELF, or ..._MULTIPLE for a stack), the item link's color its quality
-- (a335ee epic, ff8000 legendary, e6cc80 artifact). Not items pushed to you (quest
-- rewards, crafting: LOOT_ITEM_PUSHED_SELF), and not someone else's loot.
-- (2026-12-08, the log: neither ever fired. Forever's links carry the quality as a number, "|cnIQ4:|Hitem:..."
-- (Syndicator's saved links), not the old "|cffa335ee" color: both read now, as Enum.ItemQuality's number.)
Activity.QUALITY_COLORS = { ["9d9d9d"] = 0, ffffff = 1, ["1eff00"] = 2, ["0070dd"] = 3, a335ee = 4, ff8000 = 5,
    e6cc80 = 6, ["00ccff"] = 7 }
local unreadLoot
-- The quality of an item you looted, from its chat line (nil: not your loot, or its quality unreadable).
function Activity.LootQuality(text)
    text = Plain(text)
    if type(text) ~= "string" then return nil end
    for _, global in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE" }) do
        local pattern = Activity.FormatPattern(_G[global])
        local item = pattern and text:match(pattern)
        if item then
            local q = item:match("^|cnIQ(%d+):")
            if q then return tonumber(q) end
            local color = item:match("^|c%x%x(%x%x%x%x%x%x)")
            q = color and Activity.QUALITY_COLORS[color:lower()]
            if q then return q end
            if not unreadLoot then
                unreadLoot = true
                ns.Log("Activity", "loot: quality unreadable (once a session): %s", (item:gsub("|", "||")))
            end
            return nil
        end
    end
end
-- An epic (or better) you looted (2026-11-11, the user): "You receive loot: [item]" (LOOT_ITEM_SELF, or
-- ..._MULTIPLE for a stack). Not items pushed to you (quest rewards, crafting: LOOT_ITEM_PUSHED_SELF), and not
-- someone else's loot.
function Activity.LootedEpic(text)
    local q = Activity.LootQuality(text)
    if q and q >= 4 then return 1 end
end
-- Treasure (Skattejeger, 2026-12-06, the content pass §4): an item of green or better looted, the same lines.
function Activity.LootedGood(text)
    local q = Activity.LootQuality(text)
    if q and q >= 2 then return 1 end
end
-- Not what you made of your own items (2026-12-09, the user: disenchanting epics in a row, each Nexus Crystal an
-- "epic" loot, "practically guaranteed to trigger"): loot within FROM_ITEM_FOR seconds of your Disenchant cast
-- isn't loot to a pet. (Prospecting and milling aren't in this game.)
Activity.FROM_ITEM_SPELLS = { [13262] = true } -- Disenchant
Activity.FROM_ITEM_FOR = 10
local fromItemAt
local fromItemOwner = {}
function Activity.FromOwnItem() return fromItemAt ~= nil and GetTime() - fromItemAt < Activity.FROM_ITEM_FOR end
ns.Start("login", function()
    ns.Events:On("UNIT_SPELLCAST_SUCCEEDED", fromItemOwner, function(_, _, unit, _, spellID)
        if unit == "player" and Activity.FROM_ITEM_SPELLS[Plain(spellID)] then fromItemAt = GetTime() end
    end, "player")
end)
local function Looted(test)
    return function(_, text)
        if not test(text) then return nil end
        if Activity.FromOwnItem() then
            ns.Log("Activity", "loot: from a disenchant, not counted")
            return nil
        end
        return 1
    end
end
Activity:Source({ id = "loot", events = { "CHAT_MSG_LOOT" },
    available = function() return Activity.FormatPattern(_G.LOOT_ITEM_SELF) ~= nil end,
    filter = Looted(Activity.LootedGood) })
Activity:Source({ id = "epic", events = { "CHAT_MSG_LOOT" },
    available = function() return Activity.FormatPattern(_G.LOOT_ITEM_SELF) ~= nil end,
    filter = Looted(Activity.LootedEpic) })

-- Two fish in a row that got away (2026-11-10, the user): "Your fish got away!"
-- or "No fish are hooked." (UI_ERROR_MESSAGE: type, text), with no loot window
-- between them. Once at the second; again only after a catch.
local escaped = 0
Activity:Source({ id = "fishfail", events = { "UI_ERROR_MESSAGE", "LOOT_OPENED" },
    start = function() escaped = 0 end, -- (a catch unseen while nobody listened)
    filter = function(event, _, text)
        if event == "LOOT_OPENED" then escaped = 0; return nil end
        text = Plain(text)
        if type(text) ~= "string" or not (text == _G.ERR_FISH_ESCAPED or text == _G.ERR_FISH_NOT_HOOKED) then return nil end
        escaped = escaped + 1
        if escaped == 2 then return 1 end
    end })

-- A duel's end (2026-11-11: the strings are in the client, /dp probe api), in system chat:
-- DUEL_WINNER_KNOCKOUT "%1$s has defeated %2$s in a duel" (winner first) and
-- DUEL_WINNER_RETREAT "%2$s has fled from %1$s in a duel" (the one who fled first).
-- Your own duels only; extra: the other one.
function Activity.Duel(text)
    text = Plain(text)
    if type(text) ~= "string" then return nil end
    local function Read(global, winnerFirst)
        local pattern = Activity.FormatPattern(_G[global])
        if not pattern then return nil end
        local a, b = text:match(pattern)
        if not (a and b) then return nil end
        local winner, loser = a, b
        if not winnerFirst then winner, loser = b, a end
        if Me(winner) then return "duelwon", ns.NormalizeName(loser) end
        if Me(loser) then return "duellost", ns.NormalizeName(winner) end
    end
    local kind, who = Read("DUEL_WINNER_KNOCKOUT", true)
    if not kind then kind, who = Read("DUEL_WINNER_RETREAT", false) end
    return kind, who
end
for _, id in ipairs({ "duelwon", "duellost", "duel" }) do
    Activity:Source({ id = id, events = { "CHAT_MSG_SYSTEM" },
        available = function() return Activity.FormatPattern(_G.DUEL_WINNER_KNOCKOUT) ~= nil end,
        filter = function(_, text)
            local kind, who = Activity.Duel(text)
            if kind and (kind == id or id == "duel") then return 1, who end -- (a duel, won or lost: a like)
        end })
end

-- Errands (2026-11-19, the user: Ordensdyr's like): the bank, a mailbox or the auction house opened. The same
-- event as the trainer's window (Feats.lua, seen on Forever with Trainer 7); these three types read by name from
-- Enum.PlayerInteractionType (MailInfo 17 and Auctioneer 21 seen on Forever, 2026-11-20). The bank: a visit with
-- items deposited came as no Banker (8): it's CharacterBanker (67), retail's bank since the warband bank (seen
-- 2026-11-20); Banker stays in case another bank window uses it. One a minute at most: a mailbox closed and opened again isn't
-- another errand.
Activity.ERRAND_TYPES = { "Banker", "CharacterBanker", "MailInfo", "Auctioneer" }
Activity.ERRAND_AGAIN = 60
local lastErrand
Activity:Source({ id = "errand", events = { "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" },
    available = function()
        local E = rawget(_G, "Enum")
        return E ~= nil and E.PlayerInteractionType ~= nil and E.PlayerInteractionType.MailInfo ~= nil
    end,
    filter = function(_, kind)
        kind = Plain(kind)
        local types = Enum.PlayerInteractionType
        for _, name in ipairs(Activity.ERRAND_TYPES) do
            if types[name] ~= nil and kind == types[name] then
                local now = GetTime()
                if lastErrand and now - lastErrand < Activity.ERRAND_AGAIN then return nil end
                lastErrand = now
                return 1, name
            end
        end
        -- (2026-11-20: the bank's never came; the window types that aren't errands, to find its number. Each once a
        -- session: a vendor's or gossip's every window was 92 lines of the log, review 2026-11-21)
        if Activity.OnceLogged("errand", kind) then
            ns.Log("Activity", "errand: not one, interaction type %s", tostring(kind))
        end
    end })

-- Into a dungeon or a raid (2026-11-19, the user: Huleboer's like): its loading screen's end inside one, once
-- per visit (a /reload or a login inside isn't a new one). extra: its name.
-- From the log (2026-11-20, Maraudon): the pet is gone through the loading screen and back a few seconds later
-- (Summon), so the visit waits for it (else it went to no pet: no points); and out and back in 15 s later counted
-- twice, so the same dungeon within DUNGEON_AGAIN is the same visit (a run back after a wipe too).
Activity.DUNGEON_AGAIN = 30 * 60
Activity.DUNGEON_WAIT = { 2, 10 } -- seconds: look for the pet every 2, count it anyway at 10
local inside, lastDungeon, lastDungeonAt
local dungeonT = ns.Timers()
-- The dungeon's name: GetInstanceInfo's (review 2026-11-21: GetZoneText at the loading screen's end is still the
-- zone outside, "Tanaris" for Zul'Farrak in the log, so two dungeons from one zone were one visit). Whether it's
-- plain on Forever inside one is unverified (docs/FOREVER_API.md): else the zone's, as before.
function Activity.DungeonName()
    local name = type(GetInstanceInfo) == "function" and Plain((GetInstanceInfo())) or nil
    if type(name) == "string" and name ~= "" then return name end
    name = Plain(GetZoneText())
    return type(name) == "string" and name or nil
end
local function Visit(name, waited)
    if waited < Activity.DUNGEON_WAIT[2] and not ns.Pets:OutKey() then
        local step = Activity.DUNGEON_WAIT[1]
        return dungeonT:After(step, function() Visit(name, waited + step) end)
    end
    if not inside then return end -- (out again before it counted)
    Activity:Emit("dungeon", 1, name)
end
local function InDungeon()
    local yes, kind = IsInInstance()
    yes, kind = Plain(yes), Plain(kind)
    return yes == true and (kind == "party" or kind == "raid")
end
Activity:Source({ id = "dungeon", events = { "PLAYER_ENTERING_WORLD" },
    start = function() inside = InDungeon() end, -- (in or out unheard: as it is now)
    filter = function(_, login, reload)
        local now = InDungeon()
        local was = inside
        inside = now
        if not now or was or login or reload then return nil end
        local name = Activity.DungeonName()
        local t = GetTime()
        if name and name == lastDungeon and t - lastDungeonAt < Activity.DUNGEON_AGAIN then return nil end
        lastDungeon, lastDungeonAt = name, t
        dungeonT:Cancel()
        Visit(name, 0)
        return nil
    end })

-- A new flight path (ERR_NEWTAXIPATH "New flight path discovered!"): a message on screen
-- (UI_INFO_MESSAGE: type, text) or in system chat; which one, unverified on Forever.
Activity:Source({ id = "newpath", events = { "UI_INFO_MESSAGE", "CHAT_MSG_SYSTEM" },
    available = function() return type(_G.ERR_NEWTAXIPATH) == "string" end,
    filter = function(event, a, b)
        local text = Plain(event == "UI_INFO_MESSAGE" and b or a)
        if text == _G.ERR_NEWTAXIPATH then return 1 end
    end })

-- A buff of yours appearing (it wasn't there at the last look): campfires and sleeping bags
-- (2026-11-11, the user's ids). Looked up by name (the client's language), like Summon's food,
-- from the spell id (or a given name, for one whose id isn't known); read on UNIT_AURA, out of
-- combat only (camps are), and not while auras are secret. The first look only notes what's
-- there (a /reload by the fire isn't a new fire).
Activity.AURAS = {
    -- A meal (2026-11-19, the user: Vinterpels' and Solelsker's like): eating or drinking, by the buffs' names
    -- (Forever's English client; unverified there: the first one seen logs its spell id).
    eat = { names = { "Food", "Drink", "Food & Drink", "Refreshment" } },
    campnear = { id = 1283391 },                       -- a campfire nearby
    -- How a fire works (2026-11-20, the user): sitting down gives the minute's countdown (Welcoming Campfire); as it
    -- ends, Camp Benefits (an hour or two, its bonuses from what's around the camp), and a new countdown that
    -- renews it, again and again while you sit. Sitting down to renew a buff that's running out, or for a better
    -- one, is a new fire; one with Activity.CAMP_NEW or more left is the same sitting going on. So the countdown
    -- counts only without such a buff (`unless`), and the buff counts as it comes or is renewed from under that
    -- (`renew`).
    -- (`again`: a countdown that brought no buff, as outside Thunder Bluff on 2026-11-20, loops on a minute apart, the
    -- same sitting: once in ten minutes.)
    campwarm = { id = 1229739, unless = "camp", again = 10 * 60 },
    camp = { id = 1229741, renew = true },
    -- Violet Flames (2026-11-21, the user): a powder a player puts on the fire, for a two-hour Camp Benefits; the
    -- aura (no end) comes to those sitting there. Eggs only.
    campviolet = { id = 1328375 },
    rested = { id = 429959 },                          -- Well-Rested (a sleeping bag; two hours long)
}
-- Counted once a minute at most (2026-11-20, from the log: as a Welcoming Campfire's minute ends, its countdown
-- buff goes and comes back several times within a second, counted "campwarm +1 (x5)"; food and a drink together
-- are one meal).
Activity.AURA_AGAIN = 60
Activity.CAMP_NEW = 45 * 60
local auraHad, auraNames, auraAt, auraEnd = {}, {}, {}, {}
-- Seconds left on a buff looked at, or nil (no end, or not a number).
local function Left(data, now)
    local at, d = data and Plain(data.expirationTime), data and Plain(data.duration)
    if type(at) ~= "number" or at <= 0 or (type(d) == "number" and d <= 0) then return nil end
    return at - now
end
function Activity.AuraName(id)
    if auraNames[id] then return auraNames[id] end -- (UNIT_AURA comes often: looked up once)
    local a = Activity.AURAS[id]
    local name = a and (a.id and ns.SpellName(a.id) or a.name or (a.names and a.names[1]))
    auraNames[id] = name
    return name
end
-- Any of an aura's names (a meal's Food or Drink): whether one is on, and its data.
local function HasAny(id)
    local names = Activity.AURAS[id].names
    if not names then return Activity.HasAura(Activity.AuraName(id)) end
    local seen
    for _, name in ipairs(names) do
        local has, data = Activity.HasAura(name)
        if has then return true, data end
        if has ~= nil then seen = false end
    end
    return seen
end
function Activity.HasAura(name)
    local byName = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not (byName and name) then return nil end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return nil end
    local ok, data = pcall(byName, "player", name, "HELPFUL")
    if not ok then return nil end
    return data ~= nil, data
end
-- UNIT_AURA comes often (code review 2026-11-11): a change that only refreshes durations can't
-- add or remove a buff, so it's skipped; otherwise the buffs are looked up once per event, not
-- once per source.
Activity.AURA_NEW = 60 -- seconds: a buff there at the first look that came this recently is new
local auraLook = { at = nil, has = {}, data = {} } -- (at: the event's updateInfo looked at)
local function LookAt(updateInfo)
    -- Secret on Forever now and then (2026-11-12, in a dungeon: "attempt to perform boolean test on field
    -- 'isFullUpdate' (a secret boolean)", and every aura source switched off for the session): a change we
    -- can't read is skipped, not tested.
    if ns.IsSecret(updateInfo) then return false end
    if type(updateInfo) == "table" then
        local full, added, removed = updateInfo.isFullUpdate, updateInfo.addedAuras, updateInfo.removedAuraInstanceIDs
        if ns.IsSecret(full) or ns.IsSecret(added) or ns.IsSecret(removed) then return false end
        if not full and not added and not removed then return false end
    end
    -- (Once per event: the client passes each UNIT_AURA its own updateInfo table.)
    if updateInfo == nil or auraLook.at ~= updateInfo then
        auraLook.at = updateInfo
        for id in pairs(Activity.AURAS) do
            auraLook.has[id], auraLook.data[id] = HasAny(id)
        end
    end
    return true
end
-- Just applied (a sleeping bag's Well-Rested at login: code review 2026-11-11), by its timer.
local function Fresh(data)
    local d, at = data and Plain(data.duration), data and Plain(data.expirationTime)
    if type(d) ~= "number" or type(at) ~= "number" or d <= 0 then return false end
    return d - (at - GetTime()) <= Activity.AURA_NEW
end
for id in pairs(Activity.AURAS) do
    Activity:Source({ id = id, events = { "UNIT_AURA" }, unit = "player",
        available = function() return Activity.AuraName(id) ~= nil end,
        -- (wanted again: its first look only notes what's there, as at login; a buff come unheard isn't new)
        start = function() auraHad[id], auraEnd[id] = nil, nil end,
        filter = function(_, _, updateInfo)
            if InCombatLockdown() or not LookAt(updateInfo) then return nil end
            local name = Activity.AuraName(id)
            local has, data = auraLook.has[id], auraLook.data[id]
            if has == nil then return nil end
            local before = auraHad[id]
            auraHad[id] = has
            local row, now = Activity.AURAS[id], GetTime()
            local left, endBefore = Left(data, now), auraEnd[id]
            auraEnd[id] = has and left and (now + left) or nil
            -- Renewed with little left: a new sitting (a renewal moves its end on by more than a minute).
            local renewed = row.renew and has and before == true and left and endBefore
                and now + left > endBefore + 60 and endBefore - now < Activity.CAMP_NEW
            if renewed then
                ns.Log("Aura", "%s renewed: %s %s, %d s were left, now %d", id, tostring(Plain(data.name)),
                    tostring(Plain(data.spellId)), endBefore - now, left)
            end
            if has ~= before then -- (the developer's: when each buff comes and goes, and for how long)
                local at, d = data and Plain(data.expirationTime), data and Plain(data.duration)
                ns.Log("Aura", "%s %s%s%s", id, has and "on" or "off",
                    has and (": %s %s"):format(tostring(data and Plain(data.name)), tostring(data and Plain(data.spellId))) or "",
                    not has and "" or type(d) ~= "number" and "" or d <= 0 and ", no end"
                        or (", %d of %d s left"):format(at - GetTime(), d))
            end
            if has and (before == false or (before == nil and Fresh(data)) or renewed) then
                local unless = row.unless
                if unless and auraLook.has[unless] then
                    local l = Left(auraLook.data[unless], now)
                    if not l or l >= Activity.CAMP_NEW then return nil end -- (the same sitting going on)
                end
                if auraAt[id] and now - auraAt[id] < (row.again or Activity.AURA_AGAIN) then return nil end
                auraAt[id] = now
                if not Activity.AURAS[id].id then -- (the buff found: one of the names, not always the first; once a session each)
                    local found, spell = data and Plain(data.name), data and Plain(data.spellId)
                    found = type(found) == "string" and found or name
                    if Activity.OnceLogged(id, tostring(found) .. "\31" .. tostring(spell)) then
                        ns.Log("Activity", "%s: %s is spell %s", id, tostring(found), tostring(spell))
                    end
                end
                return 1
            end
        end })
end

ChatSource("skill", "CHAT_MSG_SKILL", "SKILL_RANK_UP")
-- One quest can raise several factions at once (2026-11-12: one Steamwheedle turn-in, six lines, Booty Bay to
-- Ratchet): one gain (the user).
Activity.REP_TOGETHER = 2
ChatSource("rep", "CHAT_MSG_COMBAT_FACTION_CHANGE", "FACTION_STANDING_INCREASED", Activity.REP_TOGETHER)
