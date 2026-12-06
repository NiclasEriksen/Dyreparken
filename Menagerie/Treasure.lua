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
    ["Redridge Mountains"] = { "redridge", I .. "INV_Stone_05" },
    ["Duskwood"] = { "duskwood", I .. "INV_Feather_05" },
    ["Dun Morogh"] = { "dunmorogh", I .. "INV_Ammo_Snowball" },
    ["Ironforge"] = { "ironforge", I .. "INV_Misc_Gear_01" },
    ["Wetlands"] = { "wetlands", I .. "INV_Stone_07" },
    ["Teldrassil"] = { "teldrassil", I .. "INV_Misc_Herb_10" },
    ["Darnassus"] = { "darnassus", I .. "INV_Misc_Gem_Pearl_01" },
    ["Darkshore"] = { "darkshore", I .. "INV_Misc_Shell_02" },
    ["Ashenvale"] = { "ashenvale", I .. "INV_Misc_Herb_19" },
    ["Stranglethorn Vale"] = { "stranglethorn", I .. "INV_Feather_07" },
    ["Feralas"] = { "feralas", I .. "INV_Feather_04" },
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
}
local ICON = {}
for _, t in pairs(Treasure.ZONES) do ICON[t[1]] = t[2] end
for _, t in pairs(Treasure.ACTS) do ICON[t[1]] = t[2] end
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

-- What the pet would bring now, after `act`: the place's if it hasn't it, else the activity's; nil if neither.
function Treasure:Pick(key, act)
    local mine = self:Of(key)
    local zone = ns.Plain(GetZoneText())
    local z = type(zone) == "string" and self.ZONES[zone]
    if z and not mine[z[1]] then return z[1], zone end
    local a = self.ACTS[act]
    if a and not mine[a[1]] then return a[1], zone end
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
    list[tid] = { at = ns.Now(), z = type(zone) == "string" and zone or nil }
    ns.Log("Treasure", "%s found %s (after %s, in %s)", key, tid, id, tostring(zone))
    ns.Story:Mine(key, "treasure", tid)
    local text = ns.PickLine("treasure.found", { pet = ns.Registry:NameOf(key), treasure = Treasure.Name(tid) })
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
