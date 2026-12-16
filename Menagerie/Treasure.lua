---@class Dyreparken
local ns = select(2, ...)
local L = ns.L

-- Skattekisten, the pet's treasures (2026-12-06, the content pass §1, the user ticked it): now and then, after
-- something it likes, the pet brings you a small keepsake of the place (a feather in Feralas, a red stone in
-- Durotar) or, where it has the place's already, of what you did (a shell after a boat trip, a rusty key from a
-- dungeon). Flavor only, no items. Each once per pet, so its chest becomes a little map of your time together;
-- shown on the book's Skatter tab, each with where and when. About one a week: a share of days (Treasure.CHANCE,
-- rolled at the day's first liked moment, Moments.Rolled). Achievements: treasure:10, treasure:25 (different ones,
-- all your pets together) and treasure:zones (every place's).
-- Data: char.treasures[petKey][id] = { at, z = the zone it was found in }.
---@class Dyreparken.Treasure
local Treasure = {}
ns.Treasure = Treasure

Treasure.CHANCE = 1 / 7
local I = "Interface\\Icons\\"

-- A place's keepsake, by GetZoneText's name: { id, icon }; its words are treasure.<id> (Locale/nb.lua).
Treasure.ZONES = {
    ["Durotar"] = { "durotar", I .. "INV_Stone_04" },
    ["Orgrimmar"] = { "orgrimmar", I .. "INV_Banner_01" },
    ["Mulgore"] = { "mulgore", I .. "INV_Misc_Herb_11" },
    ["Thunder Bluff"] = { "thunderbluff", I .. "INV_Misc_Idol_02" },
    ["The Barrens"] = { "barrens", I .. "INV_Misc_Herb_07" },
    ["Tirisfal Glades"] = { "tirisfal", I .. "INV_Misc_Food_19" },
    ["Undercity"] = { "undercity", I .. "INV_Misc_Gem_Emerald_02" },
    ["Silverpine Forest"] = { "silverpine", I .. "INV_Misc_Herb_14" },
    ["Elwynn Forest"] = { "elwynn", I .. "INV_Misc_Flower_02" },
    ["Stormwind City"] = { "stormwind", I .. "INV_Misc_Coin_05" },
    ["Westfall"] = { "westfall", I .. "INV_Misc_Herb_09" },
    ["Redridge Mountains"] = { "redridge", I .. "INV_Misc_Branch_01" },
    ["Duskwood"] = { "duskwood", I .. "INV_Feather_05" },
    ["Dun Morogh"] = { "dunmorogh", I .. "INV_Ammo_Snowball" },
    ["Ironforge"] = { "ironforge", I .. "INV_Misc_Gear_01" },
    ["Wetlands"] = { "wetlands", I .. "INV_Stone_07" },
    ["Teldrassil"] = { "teldrassil", I .. "INV_Misc_Herb_10" },
    ["Darnassus"] = { "darnassus", I .. "INV_Misc_Gem_Pearl_01" },
    ["Darkshore"] = { "darkshore", I .. "INV_Misc_Shell_02" },
    ["Ashenvale"] = { "ashenvale", I .. "INV_Misc_Herb_19" },
    ["Stranglethorn Vale"] = { "stranglethorn", I .. "INV_Feather_07" },
    ["Feralas"] = { "feralas", I .. "INV_Misc_Herb_19" },
    ["Thousand Needles"] = { "needles", I .. "INV_Feather_06" },
    ["Desolace"] = { "desolace", I .. "INV_Misc_Gem_Pearl_03" },
    ["Tanaris"] = { "tanaris", I .. "INV_Misc_Dust_02" },
    ["Un'Goro Crater"] = { "ungoro", I .. "INV_Misc_Gem_Crystal_01" },
    ["Felwood"] = { "felwood", I .. "INV_Mushroom_11" },
    ["Winterspring"] = { "winterspring", I .. "INV_Misc_Gem_Diamond_01" },
    ["Moonglade"] = { "moonglade", I .. "INV_Misc_Herb_17" },
    ["Azshara"] = { "azshara", I .. "INV_Stone_08" },
    ["Searing Gorge"] = { "searinggorge", I .. "INV_Stone_10" },
    ["Silithus"] = { "silithus", I .. "INV_Stone_09" },
    ["Dustwallow Marsh"] = { "dustwallow", I .. "INV_Misc_Herb_05" },
    ["Mount Hyjal"] = { "hyjal", I .. "INV_Stone_06" },
    -- (2026-12-16, the user's ticks in docs/content-2026-12-15-treasures.md; most icons unverified, the box if missing)
    ["Loch Modan"] = { "lochmodan", I .. "INV_Stone_01" },
    ["Stonetalon Mountains"] = { "stonetalon", I .. "INV_Misc_Branch_01" },
    ["Hillsbrad Foothills"] = { "hillsbrad", I .. "INV_Misc_Food_Wheat_01" },
    ["Alterac Mountains"] = { "alterac", I .. "INV_Misc_Pelt_Bear_01" },
    ["Arathi Highlands"] = { "arathi", I .. "INV_Stone_03" },
    ["Dalaran"] = { "dalaran", I .. "INV_Misc_Book_11" },
    ["Shen'dralas"] = { "shendralas", I .. "INV_Misc_Gem_Opal_01" },
    ["Zephras Isle"] = { "zephras", I .. "INV_Misc_Bell_01" },
    ["Badlands"] = { "badlands", I .. "INV_Misc_Bone_02" },
    ["Swamp of Sorrows"] = { "swamp", I .. "INV_Misc_Flower_01" },
    ["Riverglades"] = { "riverglades", I .. "INV_Misc_Herb_03" },
    ["The Hinterlands"] = { "hinterlands", I .. "INV_Feather_03" },
    ["Blasted Lands"] = { "blasted", I .. "Spell_Shadow_Teleport" },
    ["Burning Steppes"] = { "steppes", I .. "Spell_Fire_Fire" },
    ["Western Plaguelands"] = { "westernplague", I .. "INV_Misc_Herb_08" },
    ["Eastern Plaguelands"] = { "easternplague", I .. "INV_Misc_Candle_01" },
    ["Deadwind Pass"] = { "deadwind", I .. "INV_Jewelry_Ring_03" },
}
-- Inside an instance GetZoneText names it: its own keepsake, as a place's (2026-12-16; classic's names, unchecked on
-- Forever). Not counted in treasure:zones.
Treasure.INSIDE = {
    ["Ragefire Chasm"] = { "ragefire", I .. "INV_Fabric_Linen_01" },
    ["The Deadmines"] = { "deadmines", I .. "INV_Misc_Bandana_03" },
    ["Wailing Caverns"] = { "wailing", I .. "INV_Misc_Herb_06" },
    ["Shadowfang Keep"] = { "shadowfang", I .. "INV_Misc_Fork&Knife" },
    ["The Stockade"] = { "stockade", I .. "INV_Misc_Key_03" },
    ["Blackfathom Deeps"] = { "blackfathom", I .. "INV_Misc_Herb_12" },
    ["Gnomeregan"] = { "gnomeregan", I .. "INV_Misc_Gear_02" },
    ["Razorfen Kraul"] = { "kraul", I .. "INV_Misc_Bone_04" },
    ["Razorfen Downs"] = { "downs", I .. "INV_Jewelry_Necklace_27" },
    ["Scarlet Monastery"] = { "scarlet", I .. "INV_Fabric_Linen_02" },
    ["Uldaman"] = { "uldaman", I .. "INV_Stone_11" },
    ["Zul'Farrak"] = { "zulfarrak", I .. "INV_Misc_Bone_05" },
    ["Maraudon"] = { "maraudon", I .. "INV_Misc_Gem_Amethyst_01" },
    ["The Temple of Atal'Hakkar"] = { "atalhakkar", I .. "INV_Misc_MonsterScales_15" },
    ["Blackrock Depths"] = { "brd", I .. "INV_Misc_Dust_03" },
    ["Blackrock Spire"] = { "spire", I .. "INV_Egg_03" },
    ["Dire Maul"] = { "diremaul", I .. "INV_Misc_Book_07" },
    ["Scholomance"] = { "scholomance", I .. "INV_Misc_Dust_04" },
    ["Stratholme"] = { "stratholme", I .. "INV_Letter_01" },
    ["Molten Core"] = { "moltencore", I .. "INV_Stone_12" },
    ["Onyxia's Lair"] = { "onyxia", I .. "INV_Misc_Coin_04" },
    ["Blackwing Lair"] = { "blackwing", I .. "INV_Misc_Head_Dragon_Black" },
    ["Zul'Gurub"] = { "zulgurub", I .. "INV_Misc_Idol_03" },
    ["Ruins of Ahn'Qiraj"] = { "ruinsaq", I .. "INV_Misc_Dust_02" },
    ["Ahn'Qiraj"] = { "ahnqiraj", I .. "INV_Misc_AhnQirajTrinket_01" },
    ["Naxxramas"] = { "naxxramas", I .. "INV_Stone_13" },
    ["Warsong Gulch"] = { "warsong", I .. "INV_BannerPVP_01" },
    ["Arathi Basin"] = { "arathibasin", I .. "Ability_Mount_RidingHorse" },
    ["Alterac Valley"] = { "alteracvalley", I .. "INV_Misc_Bell_01" },
}
-- The goblin towns are sub-zones (GetSubZoneText): looked up before the zone. Not in treasure:zones either.
Treasure.SUBZONES = {
    ["Booty Bay"] = { "bootybay", I .. "INV_Drink_05" },
    ["Gadgetzan"] = { "gadgetzan", I .. "INV_Drink_07" },
    ["Ratchet"] = { "ratchet", I .. "INV_Misc_Gear_03" },
    ["Everlook"] = { "everlook", I .. "INV_Misc_Coin_04" },
    ["Steamwheedle Port"] = { "steamwheedle", I .. "INV_Misc_Rope_01" },
    ["Powderfuse Port"] = { "powderfuse", I .. "INV_Misc_Bomb_04" },
}
-- What you did, where the place's is found already: { id, icon }, by the activity it liked.
Treasure.ACTS = {
    boat = { "shell", I .. "INV_Misc_Shell_01" },
    fish = { "scale", I .. "INV_Misc_Fish_02" },
    herb = { "clover", I .. "INV_Misc_Herb_10" },
    mine = { "pebble", I .. "INV_Stone_02" },
    dungeon = { "key", I .. "INV_Misc_Key_04" },
    boss = { "tooth", I .. "INV_Misc_Bone_03" },
    explore = { "map", I .. "INV_Misc_Map_01" },
    camp = { "charcoal", I .. "INV_Misc_Dust_01" },
    taxi = { "feather", I .. "INV_Feather_02" },
    quest = { "note", I .. "INV_Misc_Note_01" },
    dance = { "ribbon", I .. "INV_Misc_Ribbon_01" },
    skin = { "leather", I .. "INV_Misc_LeatherScrap_02" },
    gold = { "coin", I .. "INV_Misc_Coin_02" },
    loot = { "gem", I .. "INV_Misc_Gem_Variety_01" },
    pvp = { "arrow", I .. "INV_Ammo_Arrow_01" },
    duel = { "glove", I .. "INV_Gauntlets_04" },
    skill = { "offcut", I .. "Trade_Engineering" },
    rep = { "seal", I .. "INV_Scroll_03" },
    cuddle = { "heartstone", I .. "INV_ValentinesCandy" },
    chat = { "joke", I .. "INV_Misc_Note_02" },
    dive = { "starfish", I .. "INV_Misc_Shell_02" },
    nap = { "moss", I .. "INV_Misc_Herb_02" },
    rested = { "yarn", I .. "INV_Fabric_Wool_01" },
    hearth = { "cork", I .. "INV_Drink_04" },
    jump = { "ball", I .. "INV_Misc_Toy_07" },
    fun = { "paperhat", I .. "INV_Misc_Toy_10" },
    meet = { "biscuit", I .. "INV_Misc_PetBiscuit_01" },
    zeppelin = { "ticket", I .. "INV_Misc_Ticket_Darkmoon_01" },
    errand = { "stamp", I .. "INV_Letter_15" },
    eat = { "crumb", I .. "INV_Misc_Food_03" },
    guildgroup = { "badge", I .. "Achievement_GuildPerk_EverybodysFriend" },
    level = { "medal", I .. "Achievement_General" },
    rain = { "leafbrella", I .. "INV_Misc_Herb_04" },
    snow = { "mitten", I .. "INV_Gauntlets_07" },
    sand = { "sandrose", I .. "INV_Misc_Gem_Topaz_02" },
}
-- The pet's own, by family (2026-12-16): where it has the place's and the deed's, the first of its families' it lacks.
Treasure.FAMILY = {
    dragon = { "goldbutton", I .. "INV_Misc_Coin_01" },
    demon = { "brimstone", I .. "INV_Misc_Dust_05" },
    mechanical = { "loosescrew", I .. "INV_Misc_Gear_01" },
    pirate = { "earring", I .. "INV_Jewelry_Ring_01" },
    murloc = { "fishbone", I .. "INV_Misc_Bone_01" },
    owl = { "twig", I .. "INV_Misc_Branch_01" },
    frog = { "fly", I .. "INV_Misc_Food_04" },
    snake = { "shedskin", I .. "INV_Misc_MonsterScales_15" },
    reptile = { "sunstone", I .. "INV_Stone_04" },
    spirit = { "spark", I .. "Spell_Fire_Fire" },
    ooze = { "halfdone", I .. "INV_Misc_Slime_01" },
    bear = { "honeycomb", I .. "INV_Misc_Food_08" },
    wolf = { "stick", I .. "INV_Misc_Branch_01" },
    cat = { "yarnball", I .. "INV_Fabric_Wool_01" },
    bug = { "dewdrop", I .. "INV_Misc_Gem_Pearl_01" },
    plant = { "seed", I .. "INV_Misc_Herb_10" },
    rabbit = { "carrot", I .. "INV_Misc_Food_54" },
    rodent = { "nut", I .. "INV_Misc_Food_02" },
    farm = { "egg", I .. "INV_Egg_01" },
    bird = { "ownfeather", I .. "INV_Feather_05" },
    festive = { "tinsel", I .. "INV_Holiday_Christmas_Present_01" },
}
-- The found line by nature (Moments.ByNature: treasure.found.<trait|family>.N), and at one of its families' homes
-- treasure.found.home.N instead.
Treasure.FOUND = { id = "found", traits = { "skattejeger", "sjorover", "roverdyr", "glupsk", "latsabb", "ordensdyr", "skoyer" },
    families = { "dragon", "bird", "cat", "wolf", "rodent", "murloc", "ooze", "mechanical", "spirit", "frog" } }
local homes = {} -- zone -> { family = true }
for family, zones in pairs(ns.Zones.Homes()) do
    for _, z in ipairs(zones) do homes[z] = homes[z] or {}; homes[z][family] = true end
end
local ICON = {}
for _, list in ipairs({ Treasure.ZONES, Treasure.INSIDE, Treasure.SUBZONES, Treasure.ACTS, Treasure.FAMILY }) do
    for _, t in pairs(list) do
        assert(not ICON[t[1]], "Treasure: two treasures " .. t[1])
        ICON[t[1]] = t[2]
    end
end
-- (2026-12-16, /dp probe treasure in game: Bell_02, Horseshoe_01, Spell_Holy_SpiritHeal and StarFish_01 missing; three
-- swapped for icons the probe found, the horse's still a guess)
-- (the names are from memory, 2026-12-07: one the client lacks shows a red question mark; it gets the box instead,
-- logged once. "/dp probe treasure" lists the missing ones.)
Treasure.FALLBACK = I .. "INV_Box_01"
local checked = {}
function Treasure.Exists(path)
    if type(GetFileIDFromPath) ~= "function" then return true end
    return GetFileIDFromPath(path) ~= nil
end
function Treasure.Icon(id)
    local path = ICON[id]
    if not path then return Treasure.FALLBACK end
    if checked[path] == nil then
        checked[path] = Treasure.Exists(path)
        if not checked[path] then ns.Log("Treasure", "icon missing: %s (%s)", path, id) end
    end
    return checked[path] and path or Treasure.FALLBACK
end
-- Every treasure whose icon the client lacks: { id, path }.
function Treasure.Missing()
    local out = {}
    for id, path in pairs(ICON) do if not Treasure.Exists(path) then out[#out + 1] = { id, path } end end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end
function Treasure.Name(id) return L["treasure." .. id] or id end

local function Store()
    local c = ns.DB.char
    c.treasures = c.treasures or {}
    return c.treasures
end
-- A pet's treasures, { [id] = { at, z } } (empty if none).
function Treasure:Of(key) return Store()[key] or {} end

-- Different treasures found by any pet of yours, and how many places' of all there are.
function Treasure:Count()
    local seen, n, zones = {}, 0, 0
    local isZone = {}
    for _, t in pairs(self.ZONES) do isZone[t[1]] = true end
    for _, list in pairs(Store()) do
        for id in pairs(list) do
            if not seen[id] then
                seen[id], n = true, n + 1
                if isZone[id] then zones = zones + 1 end
            end
        end
    end
    local all = 0
    for _ in pairs(self.ZONES) do all = all + 1 end
    return n, zones, all
end

-- What the pet would bring now, after `act`, and where: the sub-zone's (a goblin town), the place's (a zone or an
-- instance) if it hasn't it, else the activity's, else its families' first it lacks; nil if none.
function Treasure:Pick(key, act)
    local mine = self:Of(key)
    local zone, sub = ns.Plain(GetZoneText()), ns.Plain(GetSubZoneText())
    zone = type(zone) == "string" and zone or nil
    local s = type(sub) == "string" and self.SUBZONES[sub]
    if s and not mine[s[1]] then return s[1], sub end
    local z = zone and (self.ZONES[zone] or self.INSIDE[zone])
    if z and not mine[z[1]] then return z[1], zone end
    local a = self.ACTS[act]
    if a and not mine[a[1]] then return a[1], zone end
    for _, family in ipairs(ns.Scenes:Families(key)) do
        local f = self.FAMILY[family]
        if f and not mine[f[1]] then return f[1], zone end
    end
end

-- The found line's key: at one of the pet's families' homes, the home's lines; else by its nature, or the plain.
function Treasure.FoundKey(key, zone)
    local here = zone and homes[zone]
    if here and ns.Strings["treasure.found.home.1"] then
        for _, family in ipairs(ns.Scenes:Families(key)) do
            if here[family] then return "treasure.found.home" end
        end
    end
    return ns.Moments.ByNature("treasure", Treasure.FOUND, key)._key or "treasure.found"
end

function Treasure:OnActivity(id, key)
    if not key or not ns.Pets:IsOwned(key) or not ns.Personality:Known(key) then return end
    if not ns.Personality:Of(key)[id] then return end
    local tid, zone = self:Pick(key, id)
    if not tid then return end
    if not ns.Moments.Rolled("treasure", ns.Settings:Chance(Treasure.CHANCE, "egg")) then return end
    ns.Moments.Spend("treasure") -- (one a day)
    local list = Store()[key] or {}
    Store()[key] = list
    list[tid] = { at = ns.Now(), z = zone }
    ns.Log("Treasure", "%s found %s (after %s, in %s)", key, tid, id, tostring(zone))
    ns.Story:Mine(key, "treasure", tid)
    local text = ns.PickLine(Treasure.FoundKey(key, ns.Plain(GetZoneText())), { pet = ns.Registry:NameOf(key), treasure = Treasure.Name(tid) })
    if text then ns.Moments:Say({ text = text, key = key, why = "treasure " .. tid, id = "treasure", delay = "now" }) end
    ns.Bus:Fire("TREASURE", key, tid)
end

-- The Skatter tab: this pet's, newest first, each with where and when.
local function DrawTreasures(page, key, width)
    local list, out = {}, {}
    for id, t in pairs(Treasure:Of(key)) do list[#list + 1] = { id = id, at = t.at or 0, z = t.z } end
    table.sort(list, function(a, b) return a.at > b.at end)
    for _, t in ipairs(list) do
        out[#out + 1] = { icon = Treasure.Icon(t.id), title = Treasure.Name(t.id),
            text = t.z and ns.T("treasure.where", { zone = t.z, date = ns.Date(t.at) }) or ns.Date(t.at) }
    end
    if #out == 0 then out = { { text = ns.T("treasure.none", { pet = ns.Registry:NameOf(key) }) } } end
    table.insert(out, 1, { head = ns.T("treasure.head", { n = #list }) })
    return ns.AboutPet.Render(page, width, out)
end
ns.Story:AddTab({ id = "treasures", title = L["about.tab.treasures"], draw = DrawTreasures })

ns.Start("login", function()
    ns.Bus:On("ACTIVITY", function(id, _, key) Treasure:OnActivity(id, key) end)
end)
