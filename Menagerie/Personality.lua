---@class Dyreparken
local ns = select(2, ...)

-- A companion's personality (docs/PET_LIFE.md): what it likes doing with you,
-- and two traits. It belongs to the species, so every client agrees without
-- sending anything, and it's the same for every carer.
--
-- Likes come from the pet's families (our tags in Data/Companions.lua), a
-- few species of their own (the Panda Cub and its bamboo), and its traits.
-- A liked activity done with your adopted companion out is worth more bond
-- points (Bond.lua).
--
-- A trait's like: that activity is liked (every trait has one since 2026-11-19, the user: those with only a
-- moment or a day left a pet with two likes). And a trait may also do one of two things:
--   when = fn(ctx)      anything done while it holds (at night, in a group
--                       with a guildmate, in a dungeon...) counts as liked,
--                       with one daily cap for the trait (ctx: Bond.lua);
--   day = fn(t) -> x    the day together is worth x times as much.
--
-- Picking: every species' two traits are pinned in Data/Traits.lua and never
-- change (decided 2026-11-08). A third, pinned in Data/Unlocks.lua, opens up to
-- your bond at level 7 (THIRD_TRAIT_LEVEL, 2026-11-19, the user). For a species not in there, two from its id,
-- never a pair that contradicts itself (Flokkdyr and Einstøing); that pick
-- moves when traits are added, which is why it's pinned.
---@class Dyreparken.Personality
local Personality = {}
ns.Personality = Personality

local L = ns.L

-- Activities (Activity.KINDS) as players read them: the noun, and how it reads in a trait's effect,
-- where "X med kjæledyret ute" doesn't say enough (Locale/nb.lua: activity.*,
-- effect.activity.*; each only where it's written).
Personality.NOUN, Personality.EFFECT = {}, {}
for _, k in ipairs(ns.Activity.KINDS) do
    local id, S = k.id, ns.Strings
    Personality.NOUN[id] = L["activity." .. id]
    if S["effect.activity." .. id] then Personality.EFFECT[id] = L["effect.activity." .. id] end
end

Personality.BY_FAMILY = {
    cat = { "fish" }, bird = { "taxi" }, owl = { "taxi" }, farm = { "herb", "quest", "skill" }, rabbit = { "herb" },
    frog = { "fish", "dive" }, snake = { "herb" }, mechanical = { "mine", "skill" }, dragon = { "boss", "taxi", "rep" },
    pirate = { "fish", "pvp", "dive" }, bug = { "herb" }, rodent = { "mine" }, wolf = { "boss" }, plant = { "herb" },
    festive = { "quest", "rep" }, demon = { "boss" }, ooze = { "boss" }, spirit = { "taxi", "rep" },
    bear = { "fish", "herb" }, reptile = { "fish", "dive" }, murloc = { "fish", "dive" }, -- (2026-11-10)
}
Personality.DEFAULT = { "quest" } -- a pet with no family we know

-- One like from the families, not all of them (2026-11-12, the user: "a bit crazy that it has 6 while the
-- prairie dog only has 2"; a parrot is a bird and a pirate, four likes before its traits). The pick per
-- species, by hand, the one that fits it best, preferring one its traits and story don't already give;
-- pinned like the traits. A species with one candidate needs no line (a test asks for a line wherever there
-- are more). The pets adopted that day keep all their family likes (a list: Senegal, Mechanical Squirrel,
-- Panda Cub), so no adopter's pet changed.
Personality.FAMILY_PICK = {
    [39] = { "mine", "skill" },                   -- Mechanical Squirrel (adopted: kept)
    [51] = { "taxi", "fish", "pvp", "dive" },     -- Senegal (adopted: kept)
    [5159] = { "fish", "herb" },                  -- Panda Cub (adopted: kept)
    [47] = "taxi",    -- Cockatiel
    [49] = "taxi",    -- Hyacinth Macaw
    [50] = "fish",    -- Green Wing Macaw (Reiseglad flies already)
    [52] = "herb",    -- Ancona Chicken: pecking in the garden
    [5004] = "herb",  -- Prairie Chicken
    [5069] = "herb",  -- Wild Chicken
    [83] = "mine",    -- Mechanical Chicken (Håndverker crafts already)
    [85] = "mine",    -- Tiny Walking Bomb: blasting
    [95] = "fish",    -- Lifelike Toad (Håndverker and Dykker give the rest)
    [116] = "skill",  -- Tranquil Mechanical Yeti: an engineer's toy
    [56] = "taxi",    -- Dark Whelpling: whelps fly (Eventyrlysten likes bosses already)
    [57] = "taxi",    -- Azure Whelpling
    [58] = "taxi",    -- Crimson Whelpling
    [59] = "taxi",    -- Emerald Whelpling
    [87] = "taxi",    -- Sprite Darter Hatchling
    [1563] = "taxi",  -- Bronze Whelpling
    [64] = "fish",    -- Wood Frog (Dykker dives already)
    [65] = "dive",    -- Tree Frog
    [106] = "dive",   -- Jubling
    [5005] = "dive",  -- Musical Gustjumper
    [125] = false,    -- Speedy: none (Dykker dives already; the 4-6 pass, 2026-11-12)
    [5162] = "fish",  -- Baby Crocolisk (likewise)
    [5179] = "fish",  -- Azurky
    [5122] = "fish",  -- Spectral Bear Cub
    [118] = "quest",  -- Winter Reindeer: Greatfather Winter's errands (it flies by its story)
    [126] = "herb",   -- Mr. Wiggles: rooting for truffles
    [5176] = "quest", -- Minimule: a pack mule
    [128] = "rep",    -- Spirit of Summer: the Midsummer fires of every city
    [5163] = "taxi",  -- Shen'dorei Wisp: it floats
    [127] = "mine",   -- Whiskers the Rat: a rat burrows (Røverdyr and Glupsk give the rest)
    -- (the holidays' pets: their own families' first, else the holiday's quests)
    [162] = "herb",   -- Sinister Squashling: a squash
    [119] = "quest",  -- Father Winter's Helper
    [120] = "quest",  -- Winter's Little Helper
    [117] = "quest",  -- Tiny Snowman
    [122] = "quest",  -- Peddlefeet
    [341] = "quest",  -- Lunar Lantern: the Elders
    [342] = "quest",  -- Festival Lantern
}

-- The family likes a species may get: every one its families give, in order.
function Personality:FamilyLikes(families)
    local list, seen = {}, {}
    for _, f in ipairs(families) do
        for _, act in ipairs(self.BY_FAMILY[f] or {}) do
            if not seen[act] then seen[act] = true; list[#list + 1] = act end
        end
    end
    return list
end

-- Species with likes of their own (species id -> activities), from their
-- story (the data pass, 2026-11-10). Added to the family's.
Personality.BY_SPECIES = {
    [5159] = { "herb" },  -- Panda Cub: bamboo
    [90] = { "boss" },    -- Smolderweb Hatchling: from Mother Smolderweb's nest in Blackrock Spire
    [85] = { "pvp" },     -- Tiny Walking Bomb: boom
    [116] = { "nap" },    -- Tranquil Mechanical Yeti: tranquil
    [118] = { "taxi" },   -- Winter Reindeer: it flies with Greatfather Winter
    [119] = { "skill" },  -- Father Winter's Helper: makes the toys
    [120] = { "skill" },  -- Winter's Little Helper: likewise
    [122] = { "cuddle" }, -- Peddlefeet: Love is in the Air
    [125] = { "nap" },    -- Speedy: a turtle, whatever its name says
    [126] = { "nap" },    -- Mr. Wiggles: a pig in the sun
    [128] = { "dance" },  -- Spirit of Summer: the Midsummer bonfires
    [106] = { "jump" },   -- Jubling: the Darkmoon Faire
    [5005] = { "dance" }, -- Musical Gustjumper: musical
    [5075] = { "jump" },  -- Excitable Slime: excitable
    [5094] = { "fish" },  -- Bitter Baitling: bait
    [5160] = { "pvp" },   -- Zergling: the rush
    [5183] = { "mine" },  -- Spawn of Grubthor: a burrowing worm
    -- 2026-11-19 (the user): boats for the pirates' birds and the murloc, duels for the troublemakers.
    [47] = { "boat" }, [49] = { "boat" }, [50] = { "boat" }, -- the pirates' parrots (the Senegal has six likes already)
    [5179] = { "boat" },  -- Azurky: a murloc at sea
    [5006] = { "duel" },  -- Corrupted Kitten (Rampete)
    [78] = { "duel" },    -- Crimson Snake (Rampete)
    [162] = { "duel" },   -- Sinister Squashling (Rampete)
    [5174] = { "duel" },  -- Minfernal (Rampete)
    [56] = { "duel" }, [58] = { "duel" }, -- Dark and Crimson Whelpling (Eventyrlysten)
    [5161] = { "duel" },  -- Mini Diablo (Eventyrlysten)
    [5008] = { "duel" },  -- Mini Uber Diablo (Eventyrlysten)
}

-- Dislikes (2026-11-09): no effect on the bond, only a line now and then
-- (Menagerie/Quirks.lua), and secret until one happens: the card shows those
-- you've seen (char.dislikes). From the families and a few traits (the
-- trait's `dislike`); never anything the pet likes, so a Dykker cat doesn't
-- mind the water.
Personality.DISLIKE_BY_FAMILY = {
    cat = { "dive", "boat" }, bird = { "pvp" }, owl = { "chat" }, farm = { "taxi" }, rabbit = { "boss" }, frog = { "taxi" },
    snake = { "jump" }, mechanical = { "dive" }, dragon = { "dive" }, pirate = { "hearth" }, bug = { "jump" },
    rodent = { "taxi" }, wolf = { "hearth" }, plant = { "hearth" }, festive = { "pvp" }, demon = { "cuddle" }, -- (wolf: naps until 2026-12-06: a wolf would rather roam)
    ooze = { "jump" }, spirit = { "dive" }, bear = { "boss" }, reptile = { "taxi" }, murloc = { "taxi" },
}

-- The weather (2026-11-22, 0.10.0, the user's pick: Weather.lua's rain, snow and sand), on top of the pinned likes
-- and dislikes: a trait gives one like and a family one pick, so these are a table of their own, by trait and by
-- family. Only into room a species has (Personality:WeatherRoom): 6 likes and 3 dislikes at level 7 (43_new_traits);
-- all of them on top went past it for 24 species (every cat's dislikes among them), and the pinned ones are never
-- reshuffled. A pet without the room still has its say: Quirks' weather eggs (regn, snofall, sandstorm) by its
-- nature, which keep quiet for a pet that likes or dislikes that weather (its own like or dislike line speaks).
Personality.WEATHER = {
    -- (2026-12-06, the content pass §4: bears like snow; machines mind the rain, rust; snakes the snow, as reptiles)
    likes = { traits = { vannhund = { "rain" }, vinterpels = { "snow" } },
        families = { frog = { "rain" }, murloc = { "rain" }, reptile = { "sand" }, snake = { "sand" }, bear = { "snow" } } },
    dislikes = { traits = { solelsker = { "rain", "snow" }, vinterpels = { "sand" } },
        families = { cat = { "rain" }, reptile = { "snow" }, mechanical = { "rain" }, snake = { "snow" } } },
}
Personality.MAX_LIKES, Personality.MAX_DISLIKES = 6, 3
-- { act, trait id or nil (a family's) }, in order: the traits' first, then the families'.
local function WeatherCandidates(which, traits, families)
    local out = {}
    for _, t in ipairs(traits) do
        for _, act in ipairs(Personality.WEATHER[which].traits[t.id] or {}) do out[#out + 1] = { act, t.id } end
    end
    for _, f in ipairs(families) do
        for _, act in ipairs(Personality.WEATHER[which].families[f] or {}) do out[#out + 1] = { act } end
    end
    return out
end

-- A family dislike a species doesn't have (2026-11-12, the user: likes and dislikes together, the minor
-- ones counted, 4 to 6 per species; these were over). The parrots and the Ancona Chicken liked PvP or
-- flying until FAMILY_PICK, which hid the bird's dislike; the holiday pets with a family of their own
-- don't take the festive one too.
Personality.NO_DISLIKE = {
    [47] = { "pvp" },    -- Cockatiel: a pirate's bird
    [49] = { "pvp" },    -- Hyacinth Macaw
    [50] = { "pvp" },    -- Green Wing Macaw
    [52] = { "pvp" },    -- Ancona Chicken
    [125] = { "pvp" },   -- Speedy
    [126] = { "pvp" },   -- Mr. Wiggles
    [127] = { "pvp" },   -- Whiskers the Rat (a Røverdyr)
    [128] = { "pvp" },   -- Spirit of Summer
    [5157] = { "boss" }, -- Brown Rabbit (Venneflokk minds PvP already)
    [5179] = { "taxi" }, -- Azurky
    [59] = { "dive" },   -- Emerald Whelpling (Latsabb minds jumping already)
    [83] = { "taxi" },   -- Mechanical Chicken: the machine minds water, not heights
    -- 2026-11-19 (the user: two or three dislikes each): cats mind boats, but these have three already.
    [40] = { "boat" },   -- Bombay
    [41] = { "boat" },   -- Cornish Rex
    [44] = { "boat", "rain" }, -- Siamese: a ship's cat (Cookie's, in the Deadmines' pirate ship); DISLIKE_BY_SPECIES instead
}

-- Dislikes of a species' own (2026-11-19, the user: at least two each): where its family's is something it likes.
Personality.DISLIKE_BY_SPECIES = {
    [5160] = { "dive" }, -- Zergling: a demon minds cuddles, but this one loves them; water, then
    [5075] = { "camp" }, -- Excitable Slime: an ooze minds jumping, but this one bounces; a fire dries it out
    [44] = { "taxi" },   -- Siamese: a ship's cat minds no boat, but would rather sail than fly (2026-11-19, the user)
}

-- The holidays the Festglad pets celebrate ("MMDD" -> name, Locale/nb.lua: holiday.*).
Personality.HOLIDAYS = {}
for _, day in ipairs({ "0101", "0517", "0623", "1224", "1225", "1231" }) do
    Personality.HOLIDAYS[day] = L["holiday." .. day]
end

local function Hour(t) return tonumber(date("%H", t)) end

-- The moments some traits care about, by the player's clock. Decor shows
-- the matching particles by the same rules.
function Personality.IsNight(t) local h = Hour(t); return h >= 22 or h < 4 end
-- Its name, or nil: ours by date, else the game's (Holidays.lua: from the calendar, today only).
-- And its id, second: our own's date ("1224"), else the game's word ("winterveil"), for lines of its own.
function Personality.Holiday(t)
    local game = ns.Holidays:On(t) -- (asked even on our own: its egg comes that day too)
    local day = date("%m%d", t)
    if Personality.HOLIDAYS[day] then return Personality.HOLIDAYS[day], day end
    if game and L["holiday.game." .. game] then return L["holiday.game." .. game], game end
    return nil
end
function Personality.IsWeekend(t) local w = tonumber(date("%w", t)); return w == 0 or w == 6 end

-- ids are permanent (they key the pinned list). What players read about a
-- trait is in Locale/nb.lua (trait.<id>.name, .desc, and for some .when,
-- .day, .flavor, .dayflavor), filled in below.
-- What other modules ask of a trait is said here, on its row, never in a list of
-- trait ids elsewhere (Personality:Tagged, 2026-11-12 refactor):
--   is = { tags }   fighter / timid / watcher (Fight: joins your fights, cowers, watches; a
--                   fighter wins), sleeper (Wish: may wish for a sleeping bag), cozy /
--                   adventurous (Quirks: the campfire eggs; cozy wins), social / loner (Wish: may wish
--                   for company from the guild; a loner never does)
--   place = x       a new place is a moment x times as often (Bond:PlaceChance)
-- An egg that speaks by trait lists its traits on the egg (Quirks.EGGS: traits).
-- Personality.TAGS: every tag there is; a test holds the rows to it.
Personality.TRAITS = {
    { id = "glupsk", like = "quest" },
    { id = "eventyrlysten", is = { "fighter", "adventurous" }, place = 1.3, like = "boss" },
    { id = "reiseglad", is = { "adventurous" }, like = "taxi", dislike = "hearth" },
    { id = "rampete", is = { "fighter" }, like = "pvp" },
    { id = "gronnfinger", like = "herb" },
    { id = "vannhund", like = "fish" },
    { id = "steinhard", is = { "fighter" }, like = "mine" },
    { id = "dansefot", like = "dance" },
    { id = "kjaelen", is = { "timid" }, like = "cuddle" },
    { id = "oppdager", is = { "adventurous" }, place = 2, like = "explore" },
    { id = "trofast", is = { "fighter" }, like = "revive" },
    { id = "hoppetass", is = { "adventurous" }, like = "jump" },
    { id = "dykker", like = "dive" },
    { id = "hjemlengsel", is = { "timid", "sleeper", "cozy" }, place = 0.5, like = "hearth", dislike = "taxi" },
    { id = "ambisios", is = { "fighter" }, like = "level" },
    { id = "latsabb", is = { "watcher", "sleeper", "cozy" }, place = 0.6, like = "nap", dislike = "jump" },
    { id = "pratsom", is = { "social" }, like = "chat" },
    { id = "kosete", like = "cuddle", is = { "timid", "sleeper", "cozy" }, day = function() return 2 end, dayX = 2 },
    { id = "nattugle", like = "explore", when = function(ctx) return Personality.IsNight(ctx.t) end },
    { id = "festglad", like = "dance", day = function(t) return Personality.Holiday(t) and 3 or 1 end, dayX = 3,
        dayFlavor = function(name, t)
            return ns.PickLine("trait.festglad.dayflavor", { pet = name, holiday = Personality.Holiday(t) })
        end },
    { id = "helgedyr", like = "rested", day = function(t) return Personality.IsWeekend(t) and 2 or 1 end,
        dayX = 2, dayFlavor = function(name) return ns.PickLine("trait.helgedyr.dayflavor", { pet = name }) end },
    { id = "flokkdyr", like = "guildgroup", is = { "social" }, against = "einstoing", when = function(ctx) return ctx.guildmates > 0 end },
    { id = "einstoing", like = "fish", is = { "loner" }, against = "flokkdyr", dislike = "chat", when = function(ctx) return not ctx.group and not ctx.city end, line = 0.35 },
    { id = "huleboer", like = "dungeon", against = "friluftsdyr", when = function(ctx) return ctx.instance end },
    { id = "friluftsdyr", like = "camp", is = { "sleeper" }, place = 1.3, against = "huleboer", when = function(ctx) return not (ctx.instance or ctx.city or ctx.indoors) end, line = 0.35 },
    -- (line: its flavor on this share of days only. The review of 2026-11-28 C3: "not in a group" and "not in a
    -- dungeon" are nearly always true, so Einstøing and Friluftsdyr spoke on 98% and 92% of days, taking the day's
    -- liked line's slot, and "gress mellom tærne" at the Orgrimmar auction house. Not in a city, and outdoors.)
    -- 2026-11-12 (the user, for 0.5): from Dyreparken in Kristiansand (Kaptein Sabeltann, Julius, Kardemomme
    -- by, Hakkebakkeskogen, the Nordic wilds and the savanna, the rides), Forever, and the likes no trait had.
    { id = "sjorover", is = { "fighter" }, like = "gold" },                       -- Kaptein Sabeltann: gold!
    { id = "skoyer", is = { "social" }, like = "fun" },                          -- Julius: silly emotes
    { id = "roverdyr", is = { "fighter" }, against = "ordensdyr", like = "sneak" }, -- Kasper, Jesper og Jonatan
    { id = "ordensdyr", like = "errand", against = "roverdyr", dislike = "pvp", when = function(ctx) return ctx.city end }, -- Politimester Bastian
    { id = "venneflokk", is = { "timid", "social" }, like = "meet", dislike = "pvp" },    -- Hakkebakkeskogen: all animals are friends
    { id = "vinterpels", like = "eat", against = "solelsker", when = function(ctx) return Personality.COLD[ctx.zone] end },
    { id = "solelsker", like = "eat", against = "vinterpels", when = function(ctx) return Personality.WARM[ctx.zone] end },
    { id = "tivolidyr", like = "fun", is = { "social" }, day = function(t) return ns.Holidays:Has(t, "darkmoon") and 2 or 1 end, dayX = 2,
        dayFlavor = function(name) return ns.PickLine("trait.tivolidyr.dayflavor", { pet = name }) end },
    { id = "balkos", is = { "cozy" }, like = "camp" },
    { id = "skybaren", like = "zeppelin", is = { "adventurous" }, place = 1.3, when = function(ctx) return Personality.HIGH[ctx.zone] end }, -- the Skyborne, Zephras Isle
    { id = "jeger", is = { "fighter" }, like = "skin" },
    { id = "handverker", like = "skill" },
    { id = "diplomat", is = { "social" }, like = "rep" },
    -- 2026-12-06 (the content pass §4, the user): a like that comes by itself at max level, loot in every dungeon.
    -- The third trait of four species (Data/Unlocks.lua: the rat, a pirate's macaw, two squirrels that hoard).
    { id = "skattejeger", is = { "adventurous" }, like = "loot" },
}

-- Where the zone traits feel at home (Data/Zones.lua: climate, high, capital), as sets of GetZoneText's names.
Personality.COLD = ns.Zones.Where("climate", "cold")
Personality.WARM = ns.Zones.Where("climate", "warm")
Personality.HIGH = ns.Zones.Where("high", true)
Personality.CITIES = ns.Zones.Where("capital", true)
Personality.TAGS = { fighter = true, timid = true, watcher = true, sleeper = true, cozy = true, adventurous = true,
    social = true, loner = true }
local byId = {}
for _, t in ipairs(Personality.TRAITS) do
    byId[t.id] = t
    local k = "trait." .. t.id
    t.name, t.desc = L[k .. ".name"], L[k .. ".desc"]
    if t.when then t.whenText, t.flavor = L[k .. ".when"], L[k .. ".flavor"] end
    if t.day then t.dayText = L[k .. ".day"] end
end

function Personality.ById(id) return byId[id] end

-- Does a pet have this trait (an id from TRAITS: a typo throws)? Only for a pet whose
-- personality is known (Known: collected, or adopted in the guild), as every reaction asks.
function Personality:Has(key, id)
    assert(byId[id], "Personality:Has: no trait " .. tostring(id))
    if not self:Known(key) then return false end
    for _, t in ipairs(self:Traits(key)) do if t.id == id then return true end end
    return false
end

-- Does one of its traits carry this tag (TRAITS' `is`)? Known pets only, like Has.
function Personality:Tagged(key, tag)
    assert(self.TAGS[tag], "Personality:Tagged: no tag " .. tostring(tag))
    if not self:Known(key) then return false end
    for _, t in ipairs(self:Traits(key)) do
        for _, x in ipairs(t.is or {}) do if x == tag then return true end end
    end
    return false
end

-- Every species' traits, pinned for good (Data/Traits.lua). A species that
-- isn't in there yet (new in the journal) gets the pick below until
-- tools/pin_traits.lua adds it.
Personality.PINNED = ns.TraitPins or {}

-- The species' traits: the same on every client. Two, and the third once your bond with it has reached
-- THIRD_TRAIT_LEVEL (all: whether it has or not).
function Personality:Traits(key, all)
    local sid = ns.Pets:SpeciesOfKey(key) or 0
    local pin = self.PINNED[sid]
    if pin then
        local list = { self.ById(pin[1]), self.ById(pin[2]) }
        list[3] = self:Third(key, all)
        return list
    end
    local list, n = self.TRAITS, #self.TRAITS
    local first = list[math.fmod(sid * 2654435761, 4294967296) % n + 1]
    local i = math.fmod(sid * 40503 + 12345, 4294967296) % n + 1
    for _ = 1, n do
        local t = list[i]
        if t ~= first and t.id ~= first.against then return { first, t } end
        i = i % n + 1
    end
    return { first }
end

-- The likes before the weather's: { activity = true }, the list, the traits (all: the third whether unlocked or not).
function Personality:BaseOf(key, all)
    local likes, list = {}, {}
    local function Add(act)
        if act and not likes[act] then likes[act] = true; list[#list + 1] = act end
    end
    local sid = ns.Pets:SpeciesOfKey(key)
    local traits = self:Traits(key, all)
    for _, act in ipairs(sid and self.BY_SPECIES[sid] or {}) do Add(act) end
    -- One of the families' (FAMILY_PICK, if its families still give it; a species not pinned yet: the
    -- first one not liked already).
    local candidates = self:FamilyLikes(ns.Scenes:Families(key))
    local pick = sid and self.FAMILY_PICK[sid]
    local can = {}
    for _, act in ipairs(candidates) do can[act] = true end
    if pick == false then -- luacheck: ignore 542 (none: the species has enough)
    elseif type(pick) == "table" then
        for _, act in ipairs(pick) do if can[act] then Add(act) end end
    elseif pick and can[pick] then
        Add(pick)
    elseif #candidates > 0 then
        local byTrait = {}
        for _, t in ipairs(traits) do if t.like then byTrait[t.like] = true end end
        local fresh = candidates[1]
        for _, act in ipairs(candidates) do if not (likes[act] or byTrait[act]) then fresh = act; break end end
        Add(fresh)
    end
    if #list == 0 then for _, act in ipairs(self.DEFAULT) do Add(act) end end
    for _, t in ipairs(traits) do Add(t.like) end
    return likes, list, traits
end

-- The dislikes before the weather's (the minor one left out), never a like in `likes`.
local function BaseDislikes(self, key, likes, traits)
    local set, list = {}, {}
    local function Add(act)
        if act and not likes[act] and not set[act] then set[act] = true; list[#list + 1] = act end
    end
    for _, t in ipairs(traits) do Add(t.dislike) end
    local sid = ns.Pets:SpeciesOfKey(key) or 0
    for _, act in ipairs(self.DISLIKE_BY_SPECIES[sid] or {}) do Add(act) end
    local no = {}
    for _, act in ipairs(self.NO_DISLIKE[sid] or {}) do no[act] = true end
    for _, f in ipairs(ns.Scenes:Families(key)) do
        for _, act in ipairs(self.DISLIKE_BY_FAMILY[f] or {}) do if not no[act] then Add(act) end end
    end
    return set, list, no
end

-- The weather's likes and dislikes this species has room for at level 7 (everything unlocked), the same at every
-- level: { { act, trait } } each (a trait's only once that trait is the pet's: the third one at level 7).
function Personality:WeatherRoom(key)
    local likes, list, traits = self:BaseOf(key, true)
    local pin = self.MINOR_PINS[ns.Pets:SpeciesOfKey(key) or 0] or {}
    local all = {}
    for act in pairs(likes) do all[act] = true end
    local nLikes = #list + ((pin[1] and not likes[pin[1]]) and 1 or 0)
    if pin[1] then all[pin[1]] = true end
    local families = ns.Scenes:Families(key)
    local outLikes, outDislikes = {}, {}
    for _, c in ipairs(WeatherCandidates("likes", traits, families)) do
        if not all[c[1]] and nLikes < self.MAX_LIKES then
            all[c[1]] = true; nLikes = nLikes + 1
            outLikes[#outLikes + 1] = c
        end
    end
    local set, dlist, no = BaseDislikes(self, key, all, traits)
    local nDislikes = #dlist + ((pin[2] and not all[pin[2]] and not set[pin[2]]) and 1 or 0)
    if pin[2] then set[pin[2]] = true end
    for _, c in ipairs(WeatherCandidates("dislikes", traits, families)) do
        if not all[c[1]] and not set[c[1]] and not no[c[1]] and nDislikes < self.MAX_DISLIKES then
            set[c[1]] = true; nDislikes = nDislikes + 1
            outDislikes[#outDislikes + 1] = c
        end
    end
    return outLikes, outDislikes
end

-- The weather's picks for a pet: pinned per species (Data/WeatherPins.lua, tools/pin_weather.lua: once picked, kept,
-- so a like seen on its card never goes when something else is added later); a species not pinned yet (a new one
-- before the tool has run, a test's own) from WeatherRoom. Returns its likes and dislikes, { { act, trait } } each.
Personality.WEATHER_PINS = ns.WeatherPins or {}
function Personality:WeatherPicks(key)
    local pin = self.WEATHER_PINS[ns.Pets:SpeciesOfKey(key) or 0]
    if not pin then return self:WeatherRoom(key) end
    local likes, dislikes = {}, {}
    for _, v in ipairs(pin) do
        local sign, act, trait = v:match("^([+-])(%a+):?(%a*)$")
        if sign then table.insert(sign == "+" and likes or dislikes, { act, trait ~= "" and trait or nil }) end
    end
    return likes, dislikes
end

-- Whether a weather pick's trait is one the pet has now (a family's always).
local function Holds(traits, c)
    if not c[2] then return true end
    for _, t in ipairs(traits) do if t.id == c[2] then return true end end
    return false
end

-- likes: { activity = true }, the ordered list, and the traits.
function Personality:Of(key)
    local likes, list, traits = self:BaseOf(key)
    for _, c in ipairs((self:WeatherPicks(key))) do
        if Holds(traits, c) and not likes[c[1]] then likes[c[1]] = true; list[#list + 1] = c[1] end
    end
    return likes, list, traits
end

-- How many times a day together counts at time t (the traits multiply), and
-- the trait that made it count more, if any.
function Personality:DayFactor(key, t)
    local x, why = 1, nil
    for _, trait in ipairs(self:Traits(key)) do
        local f = trait.day and trait.day(t) or 1
        if f > 1 then x, why = x * f, why or trait end
    end
    return x, why
end

-- The traits that make anything done right now liked (ctx: Bond.lua), in
-- order. The caller takes the first with room left today.
function Personality:Fitting(key, ctx)
    local fit = {}
    for _, t in ipairs(self:Traits(key)) do
        if t.when and t.when(ctx) then fit[#fit + 1] = t end
    end
    return fit
end

-- Does any of the pet's traits read the context (so it's worth building)?
function Personality:WantsContext(key)
    for _, t in ipairs(self:Traits(key)) do if t.when then return true end end
    return false
end


-- What a trait does, in numbers (from ns.Config, so it can't go stale).
function Personality:Effect(trait)
    local C = ns.Config
    if trait.day then
        return ns.T("effect.day", { when = trait.dayText, times = L["effect.times." .. trait.dayX],
            n = C.BOND_DAY_POINTS * trait.dayX, base = C.BOND_DAY_POINTS })
    end
    local what
    if trait.when then
        what = ns.T("effect.when", { when = trait.whenText })
    else
        what = self:Doing(trait.like)
    end
    return ns.T("effect.liked", { what = what, n = C.BOND_LIKED_POINTS,
        cap = trait.when and C.BOND_TRAIT_CAP or C.BOND_LIKED_CAP, other = C.BOND_OTHER_POINTS })
end

-- What counts as doing an activity, as a sentence's start: "Hvert nytt sted dyret ser...", "Herbs med dyret ute".
function Personality:Doing(act)
    local what = self.EFFECT[act]
    if what then return what end
    local noun = self.NOUN[act] or act
    return ns.T("effect.activity", { activity = ns.Capital(noun) })
end

-- What a like gives (minor: one your bond unlocked, worth less).
function Personality:LikeEffect(act, minor)
    local C = ns.Config
    return ns.T("effect.liked", { what = self:Doing(act), n = minor and C.BOND_MINOR_POINTS or C.BOND_LIKED_POINTS,
        cap = minor and C.BOND_MINOR_CAP or C.BOND_LIKED_CAP, other = C.BOND_OTHER_POINTS })
end

local Join = ns.Join

-- "Kosete og Nattugle"
function Personality:Names(key)
    local names = {}
    for _, t in ipairs(self:Traits(key)) do names[#names + 1] = t.name end
    return Join(names)
end

-- The liked activities, as words.
function Personality:LikedWords(key)
    local _, list = self:Of(key)
    local words = {}
    for _, act in ipairs(list) do words[#words + 1] = self.NOUN[act] end
    return words
end

-- What it dislikes: { activity = true, or "minor" }, and the ordered list. Never a like. The minor one
-- once your bond has unlocked it (all: unlocked or not, for the achievement that counts them all).
function Personality:Dislikes(key, all)
    local likes, _, traits = self:Of(key)
    local set, list = {}, {}
    local function Add(act, how)
        if act and not likes[act] and not set[act] then set[act] = how or true; list[#list + 1] = act end
    end
    for _, t in ipairs(traits) do Add(t.dislike) end
    for _, act in ipairs(self.DISLIKE_BY_SPECIES[ns.Pets:SpeciesOfKey(key) or 0] or {}) do Add(act) end
    local no = {}
    for _, act in ipairs(self.NO_DISLIKE[ns.Pets:SpeciesOfKey(key) or 0] or {}) do no[act] = true end
    for _, f in ipairs(ns.Scenes:Families(key)) do
        for _, act in ipairs(self.DISLIKE_BY_FAMILY[f] or {}) do
            if not no[act] then Add(act) end
        end
    end
    for _, c in ipairs(select(2, self:WeatherPicks(key))) do
        if Holds(traits, c) then Add(c[1]) end
    end
    local _, minor = self:Minor(key)
    if minor and (all or self.YourLevel(key) >= ns.Config.MINOR_DISLIKE_LEVEL) then Add(minor, "minor") end
    return set, list
end

-- The dislikes you've seen happen, as players read them (the rest stay secret): the major ones, and
-- the minor one (once unlocked and seen) apart, to be shown dimmed.
function Personality:DislikedWords(key)
    local seen = ns.DB.char.dislikes[key] or {}
    local set, list = self:Dislikes(key)
    local words, minor = {}, {}
    for _, act in ipairs(list) do
        if seen[act] then table.insert(set[act] == "minor" and minor or words, self.NOUN[act]) end
    end
    return words, minor
end

------------------------------------------------------------------------------
-- Minor likes and dislikes (2026-11-12, the user): one more like your bond with the pet unlocks at
-- MINOR_LIKE_LEVEL (4), one more dislike at MINOR_DISLIKE_LEVEL (6). Lesser than the major ones (the
-- family's, the species', the traits'): fewer points (BOND_MINOR_POINTS, BOND_MINOR_CAP), flavor a third
-- as often, dimmed on the card. Your own bond decides (the pet opens up to you); per species, pinned in
-- Data/Unlocks.lua (tools/pin_unlocks.lua). The dislike stays a secret until it happens, as all do.
------------------------------------------------------------------------------
Personality.MINOR_PINS = ns.UnlockPins or {}

-- The species' minor like and dislike, unlocked or not (nil: none, or one that a change since has
-- made a major like or dislike).
function Personality:Minor(key)
    local pin = self.MINOR_PINS[ns.Pets:SpeciesOfKey(key) or 0]
    if not pin then return nil, nil end
    local likes = self:Of(key)
    local like, dislike = pin[1] or nil, pin[2] or nil
    if like and likes[like] then like = nil end
    if dislike and (likes[dislike] or dislike == like) then dislike = nil end
    return like, dislike
end

-- The third trait (2026-11-19, the user): pinned per species with the minor ones (Data/Unlocks.lua, its third
-- value; tools/pin_unlocks.lua picks one whose like is new and keeps the pet within 4-6 likes and 2-3 dislikes),
-- opened up by your own bond at THIRD_TRAIT_LEVEL, as the minor ones are. nil before (all: whether or not).
function Personality:Third(key, all)
    local pin = self.MINOR_PINS[ns.Pets:SpeciesOfKey(key) or 0]
    local id = pin and pin[3]
    if not id then return nil end
    if all or self.YourLevel(key) >= ns.Config.THIRD_TRAIT_LEVEL then return self.ById(id) end
end

-- Your own bond level with it (0: none).
function Personality.YourLevel(key)
    local e = key and ns.Registry:Life(key, ns.PlayerKey())
    return e and ns.Bond:Level(e.p) or 0
end

-- The minor like, if your bond has unlocked it.
function Personality:MinorLike(key)
    local like = self:Minor(key)
    if like and self.YourLevel(key) >= ns.Config.MINOR_LIKE_LEVEL then return like end
end

-- The next minor one your bond will unlock: "like" or "dislike" and its level, or nil.
function Personality:NextUnlock(key)
    local like, dislike = self:Minor(key)
    local level, C = self.YourLevel(key), ns.Config
    if like and level < C.MINOR_LIKE_LEVEL then return "like", C.MINOR_LIKE_LEVEL end
    if dislike and level < C.MINOR_DISLIKE_LEVEL then return "dislike", C.MINOR_DISLIKE_LEVEL end
    if self:Third(key, true) and level < C.THIRD_TRAIT_LEVEL then return "trait", C.THIRD_TRAIT_LEVEL end
end

-- A pet's personality is a surprise (decided 2026-11-09): shown only once
-- you've collected it, or someone in the guild has it (adopted it, until 2026-11-15).
function Personality:Known(key)
    if not key then return false end
    -- (someone in the guild owns it, 2026-11-15, the user: Owners, which counts holders too)
    return ns.Pets:IsOwned(key) or ns.Registry:Holder(key) ~= nil or ns.Owners:Any(key)
end

-- A minor like or dislike in a likes line (unlocked by your bond), dimmer than the line's own color
-- (the card's 0.8, 0.76, 0.66): lesser (the user, 2026-11-12).
Personality.MINOR_COLOR = "|cff8c8475"

-- What it likes and the dislikes seen so far, the minor ones once unlocked and dimmed: "liker mining og
-- quests · liker ikke flyturer" (capital: "Liker ..."), or "" when it has none to show. The card, the
-- park's stage and the tooltips (2026-11-15, the user: the stage and the tooltips left the minor ones out).
function Personality:LikesText(key, capital)
    local M = self.MINOR_COLOR
    local likes = self:LikedWords(key)
    local dislikes, minorBad = self:DislikedWords(key)
    local minorLike = self:MinorLike(key)
    if minorLike then likes[#likes + 1] = M .. self.NOUN[minorLike] .. "|r" end
    for _, w in ipairs(minorBad) do dislikes[#dislikes + 1] = M .. w .. "|r" end
    local parts = {}
    if #likes > 0 then parts[1] = ns.T("card.likes", { list = Join(likes) }) end
    if #dislikes > 0 then parts[#parts + 1] = ns.T("card.dislikes", { list = Join(dislikes) }) end
    local line = table.concat(parts, " · ")
    if capital then return ns.Capital(line) end
    return ns.LowerFirst(line)
end

-- "Kosete og Nattugle · liker herbs og quests · liker ikke flyturer" (or that it's unknown yet)
function Personality:Line(key)
    if not self:Known(key) then return ns.L["personality.unknown"] end
    local likes = self:LikesText(key)
    if likes == "" then return self:Names(key) end
    return ns.T("personality.line", { traits = self:Names(key), likes = likes })
end

-- Both traits explained, for a tooltip: name, what it means, what it does.
function Personality:TraitLines(key, lines)
    lines = lines or {}
    for _, t in ipairs(self:Traits(key)) do
        lines[#lines + 1] = { t.name, 1, 0.82, 0 }
        lines[#lines + 1] = { t.desc, 1, 1, 1, true }
        lines[#lines + 1] = { self:Effect(t), 0.9, 0.75, 0.3, true }
    end
    return lines
end
