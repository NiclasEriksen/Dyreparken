---@class Dyreparken
local ns = select(2, ...)

-- Decorations on the pet card (planned 2026-11-08): more as the bond grows,
-- small touches from the pet's traits. Which art Forever ships for them was
-- unknown, so it began as a probe: `/dp probe decor` and `frames` show the
-- candidates that exist in a gallery to pick from (Dev/DecorProbe.lua, not
-- in a release; the picks are written into this file).
---@class Dyreparken.Decor
---@field override? any a dev tool's hook (Dev/; a release leaves it nil)
---@field show? any the galleries' pick (Dev/DecorProbe.lua)
---@field preview? integer a previewed bond level (Dev/DecorProbe.lua)
local Decor = {}
ns.Decor = Decor

-- Our own particles (Media/Particles, drawn by tools/draw_particles.py):
-- white with soft edges, to tint and animate.
Decor.MEDIA = ns.MEDIA -- (Core/UI.lua; the probes read it here)

------------------------------------------------------------------------------
-- On the card (2026-11-08). Two sources of decoration, both behind the pet
-- (textures on the card itself, which the model's frame draws over):
--   the BOND LEVEL of the pet's holder: every level adds something you can
--     see from across the room, so a pet that has been loved long looks it;
--   the pet's TRAITS (and the date): particles, each kind with its own
--     motion: leaves sway down, hearts throb, sparks fly, confetti spins...
--   the pet's FAMILY (2026-11-09): a soft ambience every card has, bond or
--     not (feathers, embers, gears, fireflies...), and a border of its own
--     (FAMILY_ART).
-- Moving parts are animation groups: the client plays them, no OnUpdate.
-- They run only while the card shows something; Apply(card, nil) and the
-- card hiding or one of our pages over it (Card.lua: Stop) stop them all. A pool of particles is made once.
--
-- A particle is three layers, each with at most one group playing, since
-- two groups moving one region fight frame by frame instead of adding up
-- (hearts flickered, swaying leaves jumped: seen 2026-11-08):
--   the HOLDER frame: the path and the fades, a timeline in steps (orders),
--     never delays inside a step (a waiting Alpha animation applies its
--     start value, which left particles opaque and still):
--       1 wait, invisible   2 move and fade in   3 move on and fade out
--   an INNER frame: the sway (side to side);
--   the TEXTURE: one of spin, tilt (rock) or throb (beat).
-- Back-and-forth motions are never BOUNCE loops: those blinked where they
-- turned (hearts, notes, leaves, while REPEAT spins were smooth). They're
-- REPEAT loops of steps that end where they began: out, back past the
-- middle, home (Anim.Swing, Core/Anim.lua).
------------------------------------------------------------------------------
local POOL = 32 -- a family, two traits, the date and the bond at once
local GOLD, SILVER = ns.Scenes.GOLD, ns.Scenes.SILVER
Decor.ART = { -- the picks from the gallery (2026-11-08, second round)
    border = "loottoast-itemborder-gold", -- an item frame, nine-sliced around the card
    -- Corners for every pet (decided 2026-11-09): wood from level 3, the
    -- parchment filigree once the card turns gold (5).
    corner = "Interface\\AchievementFrame\\UI-Achievement-WoodBorder-Corner",
    cornerGold = "parchmentpopup-filigree",
    ribbon = "UI-Frame-Neutral-Ribbon",
    glow = ns.Icon("dot"),
}

-- What each level adds, for the bond's tooltip ("på level 3: ...").
Decor.LEVELS = {}
for n in pairs(ns.Scenes.LEVELS) do Decor.LEVELS[n] = ns.L["decor.level." .. n] end


-- Kinds of particles: the texture, the path, the extra motions, and sizes.
--   path: rise, fall, burst (flies out from the pet), twinkle (in place),
--   steps (paw prints along the ground), drift (wanders a little, slowly),
--   wind (blows across the card, left to right)
--   motions (one of spin, tilt, throb, flap: they share the texture); sway
--   x = "pet": starts around the pet, not spread across the card; y: where
--   it starts (from the panel's top); dist: how far it rises or falls;
--   grow: its scale at the end; add: drawn as light (embers, fireflies)
Decor.KINDS = {
    heart = { tex = "heart", path = "rise", throb = true, size = { 16, 24 }, dur = { 5, 7 } },
    bubble = { tex = "bubble", path = "rise", sway = 8, size = { 10, 20 }, dur = { 5, 8 } },
    leaf = { tex = "leaf", path = "fall", sway = 26, tilt = 35, size = { 14, 22 }, dur = { 7, 10 } },
    confetti = { tex = "confetti", path = "fall", sway = 14, spin = 1.2, size = { 8, 12 }, dur = { 4, 6 } },
    snow = { tex = "snowflake", path = "fall", sway = 12, spin = 6, size = { 10, 16 }, dur = { 9, 12 } },
    note = { tex = "note", path = "rise", sway = 16, tilt = 20, size = { 16, 22 }, dur = { 5, 7 } },
    spark = { tex = "sparkle", path = "burst", spin = 1.5, size = { 12, 22 }, dur = { 1.4, 2.2 } },
    -- The bond's sparks from level 5 (2026-11-20, the user: "easily twice the size of other particles"; they
    -- should move like sparks): small, lit, flung out and mostly up, then pulled down as they die.
    -- reach: the burst's distance, times; arc: its angles (in half turns, 0 right, 0.5 up); fall: the drop,
    -- gravity on the inner frame (so never with a sway), while the path goes on at an even speed: an eased path
    -- split in two steps jerked halfway (2026-11-20, the user: "that awkward jerking halfway").
    fleck = { tex = "sparkle", path = "burst", add = true, reach = 1.1, arc = { 0.1, 0.9 }, fall = 70, grow = 0.4,
        size = { 5, 9 }, dur = { 1.5, 2.1 } },
    star = { tex = "star", path = "twinkle", spin = 8, size = { 10, 18 }, dur = { 2, 3.5 } },
    paw = { tex = "paw", path = "steps", size = { 16, 18 }, dur = { 4, 4 } },
    -- The families' ambience (2026-11-09).
    feather = { tex = "feather", path = "fall", sway = 30, tilt = 40, size = { 14, 20 }, dur = { 8, 11 } },
    ember = { tex = "ember", path = "rise", sway = 10, throb = 1.2, period = 0.6, add = true, size = { 8, 14 }, dur = { 4, 6 } },
    gear = { tex = "gear", path = "drift", spin = 9, size = { 14, 22 }, dur = { 6, 9 } },
    mote = { tex = "dot", path = "drift", add = true, size = { 6, 12 }, dur = { 6, 9 } },
    firefly = { tex = "dot", path = "drift", throb = 1.5, period = 1.6, add = true, size = { 8, 12 }, dur = { 5, 8 } },
    wisp = { tex = "wisp", path = "drift", sway = 14, add = true, size = { 18, 26 }, dur = { 6, 9 } },
    coin = { tex = "coin", path = "twinkle", y = { 20, 90 }, flap = 0.2, grow = 1, size = { 12, 16 }, dur = { 3, 5 } },
    grain = { tex = "grain", path = "fall", sway = 20, tilt = 30, size = { 16, 22 }, dur = { 8, 11 } },
    seed = { tex = "seed", path = "fall", spin = 3, size = { 8, 12 }, dur = { 6, 8 } },
    clover = { tex = "clover", path = "fall", sway = 22, tilt = 30, size = { 12, 18 }, dur = { 8, 10 } },
    sand = { tex = "dot", path = "wind", size = { 3, 6 }, dur = { 5, 7 } },
    mist = { tex = "mist", path = "wind", y = { 10, 80 }, size = { 60, 90 }, dur = { 12, 16 } },
    lights = { tex = "dot", path = "twinkle", add = true, size = { 8, 12 }, dur = { 2, 4 } },
    -- The rest of the traits (2026-11-09).
    crumb = { tex = "crumb", path = "fall", x = "pet", y = { 80, 130 }, dist = { 60, 90 }, spin = 2.5, size = { 6, 10 },
        dur = { 2.5, 3.5 } },
    sword = { tex = "sword", path = "burst", size = { 14, 20 }, dur = { 1.6, 2.2 } },
    cloud = { tex = "cloud", path = "wind", y = { 220, 320 }, size = { 40, 60 }, dur = { 14, 18 } },
    bolt = { tex = "bolt", path = "burst", tilt = 20, size = { 12, 18 }, dur = { 1.2, 1.8 } },
    pebble = { tex = "pebble", path = "fall", y = { 40, 80 }, dist = { 30, 60 }, tilt = 25, size = { 10, 16 },
        dur = { 3, 4 } },
    halo = { tex = "halo", path = "twinkle", x = "pet", spread = 0, y = { 215, 215 }, grow = 1.08, add = true,
        size = { 60, 60 }, dur = { 4, 4 } },
    hearth = { tex = "sparkle", path = "rise", sway = 10, add = true, size = { 8, 12 }, dur = { 6, 8 } },
    chevron = { tex = "chevron", path = "rise", x = "pet", y = { 60, 100 }, dist = { 120, 160 }, size = { 14, 18 },
        dur = { 3, 4 } },
    zee = { tex = "zee", path = "rise", x = "pet", y = { 150, 180 }, dist = { 80, 110 }, grow = 1.8, tilt = 15,
        size = { 12, 18 }, dur = { 4, 5 } },
    speech = { tex = "speech", path = "twinkle", x = "pet", y = { 150, 230 }, grow = 1, throb = 1.15,
        size = { 18, 24 }, dur = { 2.5, 3.5 } },
    flock = { tex = "dot", path = "drift", x = "pet", y = { 60, 200 }, add = true, size = { 8, 12 }, dur = { 5, 7 } },
    drop = { tex = "drop", path = "fall", dist = { 220, 280 }, size = { 8, 12 }, dur = { 2.5, 3.5 } },
    butterfly = { tex = "butterfly", path = "drift", flap = 0.35, sway = 20, size = { 14, 20 }, dur = { 7, 10 } },
    -- 2026-11-12: the families that had only motes or another's (cats, plants, murlocs), the new traits'
    -- own (Skøyer, Røverdyr, Solelsker, Ordensdyr), and the pet frame's dislike (rain).
    yarn = { tex = "yarn", path = "drift", spin = 12, size = { 12, 18 }, dur = { 7, 10 } },
    petal = { tex = "petal", path = "fall", sway = 24, tilt = 40, size = { 10, 16 }, dur = { 7, 10 } },
    shell = { tex = "shell", path = "twinkle", y = { 20, 90 }, grow = 1, size = { 12, 18 }, dur = { 3, 5 } },
    banana = { tex = "banana", path = "fall", sway = 12, spin = 3, size = { 14, 20 }, dur = { 5, 7 } },
    mask = { tex = "mask", path = "drift", tilt = 15, size = { 18, 24 }, dur = { 6, 9 } },
    sun = { tex = "sun", path = "twinkle", y = { 230, 300 }, spin = 20, add = true, size = { 18, 26 }, dur = { 4, 6 } },
    badge = { tex = "badge", path = "twinkle", spin = 10, size = { 12, 18 }, dur = { 2.5, 4 } },
    rain = { tex = "rain", path = "rise", sway = 6, size = { 14, 18 }, dur = { 2.5, 3.5 } },
    -- 2026-11-15: Parken's family signs got marks that read at 12 px; the cards' ambience shares them.
    snake = { tex = "snake", path = "drift", tilt = 20, size = { 14, 20 }, dur = { 7, 10 } },
    -- (wandering about, as the yarn and gears do: in place near the bottom it read as two fixed spots blinking,
    -- 2026-11-15, the user)
    cheese = { tex = "cheese", path = "drift", tilt = 15, size = { 12, 18 }, dur = { 7, 10 } },
    horseshoe = { tex = "horseshoe", path = "twinkle", y = { 20, 90 }, grow = 1, flap = 0.2, size = { 12, 16 }, dur = { 3, 5 } },
    lilypad = { tex = "lilypad", path = "twinkle", y = { 10, 60 }, grow = 1, size = { 14, 20 }, dur = { 4, 6 } },
    egg = { tex = "egg", path = "twinkle", y = { 20, 80 }, grow = 1, size = { 10, 14 }, dur = { 3, 5 } },
}

-- Particles per trait: { kind, how many, color, alpha }. icon: its badge on the card where the kind's texture
-- is only a dot or a sparkle (AboutPet.TraitIcon; else the kind's own). "when" limits it to
-- a day (Personality's own rules: holidays, weekends). A trait with a
-- moment of its own (Nattugle, Flokkdyr, Huleboer...) shows exactly then:
-- its own rule (Personality's when, on Bond.Context).
local function Holiday(t) return ns.Personality.Holiday(t) ~= nil end
local function Weekend(t) return ns.Personality.IsWeekend(t) end
Decor.TRAITS = {
    nattugle = { kind = "star", n = 5, color = { 0.85, 0.9, 1 } },
    festglad = { kind = "confetti", n = 10, color = "rainbow", when = Holiday },
    helgedyr = { kind = "note", n = 3, color = { 1, 0.9, 0.6 }, when = Weekend },
    dansefot = { kind = "note", n = 3, color = { 1, 0.8, 0.95 } },
    kosete = { kind = "heart", n = 2, color = { 1, 0.45, 0.55 } },
    kjaelen = { kind = "heart", n = 2, color = { 1, 0.55, 0.7 } },
    dykker = { kind = "bubble", n = 4, color = { 0.7, 0.9, 1 } },
    vannhund = { kind = "bubble", n = 3, color = { 0.6, 0.85, 1 } },
    gronnfinger = { kind = "leaf", n = 3, color = { 0.55, 0.85, 0.4 } },
    oppdager = { kind = "paw", n = 4, color = { 0.9, 0.8, 0.65 } },
    hoppetass = { kind = "paw", n = 4, color = { 0.9, 0.8, 0.65 } },
    glupsk = { kind = "crumb", n = 3, color = { 0.85, 0.65, 0.4 } },
    eventyrlysten = { kind = "sword", n = 3, color = { 1, 0.45, 0.35 } },
    reiseglad = { kind = "cloud", n = 2, color = { 1, 1, 1 }, alpha = 0.6 },
    rampete = { kind = "bolt", n = 3, color = { 1, 0.9, 0.3 } },
    steinhard = { kind = "pebble", n = 3, color = { 0.7, 0.68, 0.65 } },
    trofast = { kind = "halo", n = 1, color = { 1, 0.9, 0.55 }, alpha = 0.8 },
    hjemlengsel = { kind = "hearth", n = 4, color = { 0.45, 0.75, 1 }, icon = "house" },
    ambisios = { kind = "chevron", n = 3, color = { 0.5, 1, 0.5 }, alpha = 0.8 },
    latsabb = { kind = "zee", n = 3, color = { 0.8, 0.85, 1 } },
    pratsom = { kind = "speech", n = 2, color = { 1, 1, 1 }, alpha = 0.85 },
    flokkdyr = { kind = "flock", n = 5, color = { 1, 0.85, 0.4 }, icon = "paw" },
    einstoing = { kind = "wisp", n = 1, color = { 0.8, 0.75, 1 } },
    huleboer = { kind = "drop", n = 3, color = { 0.6, 0.75, 0.9 } },
    friluftsdyr = { kind = "butterfly", n = 2, color = { 1, 0.75, 0.4 } },
    -- 2026-11-12
    sjorover = { kind = "coin", n = 3, color = { 1, 0.85, 0.3 } },
    skoyer = { kind = "banana", n = 3, color = { 1, 0.9, 0.35 } },
    roverdyr = { kind = "mask", n = 2, color = { 0.3, 0.3, 0.35 } },
    ordensdyr = { kind = "badge", n = 2, color = { 1, 0.85, 0.4 } },
    venneflokk = { kind = "clover", n = 3, color = { 0.5, 0.85, 0.45 } },
    vinterpels = { kind = "snow", n = 4, color = { 0.9, 0.95, 1 } },
    solelsker = { kind = "sun", n = 1, color = { 1, 0.85, 0.4 } },
    tivolidyr = { kind = "lights", n = 6, color = "rainbow", icon = "confetti", when = function(t) return ns.Holidays:Has(t, "darkmoon") end },
    balkos = { kind = "ember", n = 4, color = { 1, 0.6, 0.25 } },
    skybaren = { kind = "feather", n = 3, color = { 0.95, 0.95, 1 } },
    jeger = { kind = "paw", n = 4, color = { 0.55, 0.4, 0.3 } },
    handverker = { kind = "gear", n = 2, color = { 0.8, 0.75, 0.6 } },
    diplomat = { kind = "lights", n = 4, color = { 1, 0.85, 0.5 }, icon = "star" },
    skattejeger = { kind = "lights", n = 5, color = { 0.55, 0.85, 1 }, icon = "star" }, -- (2026-12-06: glints)
}

-- Every pet's family (Scenes:Families, the first one; else default) has an
-- ambience of its own, always, softer than the traits' (decided 2026-11-09).
-- Each family's ambience on its card, and its mark (Parken's sign, ParkPage): one row, so they match
-- (2026-11-15, the user). The mark is the ambience's own particle in its color, or `mark` = { texture, r, g, b }
-- where the ambience isn't a shape of its own (mist, lights, motes: dots).
Decor.FAMILY = {
    bird = { kind = "feather", n = 3, color = { 0.95, 0.95, 1 } },
    owl = { kind = "feather", n = 3, color = { 0.75, 0.65, 0.55 } },
    cat = { kind = "yarn", n = 2, color = { 0.95, 0.55, 0.6 } }, -- (2026-11-12: a ball of yarn; motes before)
    farm = { kind = "horseshoe", n = 3, color = { 0.85, 0.85, 0.9 } }, -- (2026-11-15: horseshoes; grain before)
    rabbit = { kind = "clover", n = 3, color = { 0.5, 0.85, 0.45 } },
    frog = { kind = "lilypad", n = 3, color = { 0.45, 0.9, 0.35 } }, -- (2026-11-15: lily pads; fireflies before)
    snake = { kind = "snake", n = 3, color = { 0.95, 0.8, 0.5 } }, -- (2026-11-15: a snake; blowing sand before)
    mechanical = { kind = "gear", n = 3, color = { 0.75, 0.8, 0.85 } },
    dragon = { kind = "ember", n = 6, color = { 1, 0.55, 0.15 } },
    pirate = { kind = "coin", n = 3, color = { 1, 0.82, 0.3 } },
    bug = { kind = "butterfly", n = 3, color = { 1, 0.9, 0.35 } }, -- (2026-11-15: butterflies; fireflies before)
    rodent = { kind = "cheese", n = 3, color = { 1, 0.85, 0.35 } }, -- (2026-11-15: cheese; seeds before)
    wolf = { kind = "mist", n = 3, color = { 0.8, 0.85, 0.95 }, alpha = 0.35, mark = { "paw", 0.85, 0.88, 0.95 } },
    plant = { kind = "petal", n = 4, color = { 1, 0.75, 0.85 } }, -- (2026-11-12: petals; motes before)
    festive = { kind = "lights", n = 6, color = "rainbow", mark = { "star", 1, 0.85, 0.3 } },
    demon = { kind = "ember", n = 6, color = { 0.5, 1, 0.2 } },
    ooze = { kind = "bubble", n = 4, color = { 0.55, 1, 0.35 } },
    spirit = { kind = "wisp", n = 4, color = { 0.7, 0.75, 1 } },
    bear = { kind = "leaf", n = 3, color = { 0.55, 0.75, 0.35 } }, -- (2026-11-10: bamboo for the panda, the forest)
    reptile = { kind = "egg", n = 3, color = { 0.7, 0.88, 0.6 } }, -- (2026-11-15: eggs; swamp bubbles before)
    murloc = { kind = "shell", n = 3, color = { 1, 0.85, 0.75 } }, -- (2026-11-12: shells on the coast; bubbles before)
    default = { kind = "mote", n = 5, color = { 1, 0.9, 0.7 }, mark = { "paw", 1, 0.9, 0.7 } },
}

-- A family's mark: texture, r, g, b (Parken's signs).
function Decor.Mark(family)
    local spec = Decor.FAMILY[family] or Decor.FAMILY.default
    if spec.mark then return ns.Icon(spec.mark[1]), spec.mark[2], spec.mark[3], spec.mark[4] end
    local c = spec.color
    return ns.Icon(Decor.KINDS[spec.kind].tex), c[1], c[2], c[3]
end
Decor.FAMILY_ALPHA = 0.7 -- the ambience stays behind the traits
for _, spec in pairs(Decor.FAMILY) do spec.alpha = spec.alpha or Decor.FAMILY_ALPHA end
local RAINBOW = { { 1, 0.35, 0.35 }, { 1, 0.8, 0.25 }, { 0.4, 0.85, 0.4 }, { 0.35, 0.65, 1 }, { 0.85, 0.45, 1 } }
local FLAG = { { 0.85, 0.15, 0.2 }, { 1, 1, 1 }, { 0.15, 0.3, 0.75 } } -- 17. mai

-- The date's particles, every card (2026-11-10): a few days of the year, and
-- the seasons as the faintest touch (`season`: one particle, half seen,
-- drawn last so a full card drops it first; the user: "veeery sparingly",
-- the regular particles should easily overtake them). { when = fn(t), spec };
-- a palette color (a list of colors) goes round.
local function Month(...)
    local set = {}
    for _, m in ipairs({ ... }) do set[m] = true end
    return function(t) return set[tonumber(date("%m", t))] == true end
end
local function Day(md) return function(t) return date("%m%d", t) == md end end
Decor.DATES = {
    { when = Month(12), spec = { kind = "snow", n = 5, color = { 1, 1, 1 } } },
    { when = Month(10, 11), season = true, spec = { kind = "leaf", n = 1, color = { 0.95, 0.55, 0.2 }, alpha = 0.4 } },
    { when = Month(4, 5), season = true, spec = { kind = "clover", n = 1, color = { 0.5, 0.85, 0.45 }, alpha = 0.4 } },
    { when = Month(6, 7, 8), season = true, spec = { kind = "butterfly", n = 1, color = { 1, 0.8, 0.5 }, alpha = 0.4 } },
    { when = Day("0517"), spec = { kind = "confetti", n = 9, color = FLAG } },
    { when = Day("0623"), spec = { kind = "ember", n = 6, color = { 1, 0.6, 0.2 } } }, -- sankthans
    { when = function(t) -- the turn of the year: ten minutes either side of midnight
        local md, hm = date("%m%d", t), tonumber(date("%H%M", t))
        return (md == "1231" and hm >= 2350) or (md == "0101" and hm < 10)
    end, spec = { kind = "spark", n = 8, color = "rainbow" } },
}

-- A trait's particles show twice as many on a day its liked activity
-- happened with this pet of yours out (2026-11-10): chevrons pour up on the
-- day you dinged together.
Decor.LIVELY = 2
local function Lively(trait, key)
    -- (only your own pet, with it out: the user, 2026-11-10)
    return trait.like ~= nil and ns.Pets:IsOwned(key) and ns.Activity:TodayWith(trait.like, key) > 0
end

-- An atlas, mirrored if asked: SetTexCoord would replace the atlas's own
-- coordinates, so the file and its coordinates are set by hand.
local function SetAtlasFlipped(tex, atlas, flipX, flipY)
    local info = C_Texture.GetAtlasInfo(atlas)
    if not (flipX or flipY) or not (info and info.file and info.leftTexCoord) then
        tex:SetAtlas(atlas)
        return
    end
    local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    if flipX then l, r = r, l end
    if flipY then t, b = b, t end
    tex:SetTexture(info.file)
    tex:SetTexCoord(l, r, t, b)
end

-- A picture for a slot: an atlas ("atlas:<name>", or a bare name) or a
-- file path, mirrored if asked.
local function SetArt(tex, art, flipX, flipY)
    local atlas = art:match("^atlas:(.+)$") or (not art:find("\\", 1, true) and art)
    if atlas then return SetAtlasFlipped(tex, atlas, flipX, flipY) end
    tex:SetTexture(art)
    tex:SetTexCoord(flipX and 1 or 0, flipX and 0 or 1, flipY and 1 or 0, flipY and 0 or 1)
end

-- Per family, a border of its own (2026-11-09): picked in game with
-- /dp probe frames, then written here; a family without one has
-- Decor.ART's. "default" is for pets without a family. Atlases by name,
-- files by path. (Corners are the same for every pet: Decor.ART.)
Decor.FAMILY_ART = { -- picked in game 2026-11-09
    default = { border = "UI-Frame-GenericMetal-ExitButtonBorder" },
    cat = { border = "loottoast-itemborder-gold" },
    bird = { border = "loottoast-itemborder-gold" },
    owl = { border = "loottoast-itemborder-gold" },
    farm = { border = "loottoast-itemborder-gold" },
    pirate = { border = "loottoast-itemborder-gold" },
    mechanical = { border = "services-icon-goldborder" },
    dragon = { border = "UI-Frame-GenericMetal-ExitButtonBorder" },
    bug = { border = "services-icon-goldborder" },
}

-- A particle kind's gallery slot (and back).
Decor.SLOT_KIND = { sparkle = "spark", star = "star", heart = "heart", bubble = "bubble", confetti = "confetti",
    leaf = "leaf", paw = "paw", note = "note", snow = "snow" }
local KIND_SLOT = {}
for slot, kind in pairs(Decor.SLOT_KIND) do KIND_SLOT[kind] = slot end

-- The picture for a slot: the family's, the slot's, else nil (a particle's
-- own texture). While a gallery or /dp probe level is open, Decor.override
-- (Dev/DecorProbe.lua; never in a release) answers instead.
function Decor:Art(slot, family)
    local o = self.override
    if o then return o.Art(slot, family) end
    local own = family and self.FAMILY_ART[family]
    return own and own[slot] or self.ART[slot]
end

-- A particle kind's picture.
function Decor:PartArt(kind)
    local slot = KIND_SLOT[kind]
    return slot and self:Art(slot) or ns.Icon(self.KINDS[kind].tex)
end

-- A stable little random per pet, so its particles keep their places.
local function Rng(seed)
    local x = seed % 2147483647
    if x <= 0 then x = x + 2147483646 end
    return function(a, b)
        x = x * 16807 % 2147483647
        return a + (b - a) * (x / 2147483647)
    end
end

local Loop, Timeline, Swing, SetSwing = ns.Anim.Loop, ns.Anim.Timeline, ns.Anim.Swing, ns.Anim.SetSwing
Decor.SetSwing = SetSwing

local Pulse = ns.Anim.Pulse

local function NewParticle(c)
    local holder = CreateFrame("Frame", nil, c)
    holder:SetFrameLevel(c:GetFrameLevel()) -- under the model's frame: behind the pet
    holder:Hide()
    holder:SetAlpha(0) -- unseen at rest: only the timeline shows it
    holder.plain, holder.growing = Timeline(holder, false), Timeline(holder, true)
    holder.inner = CreateFrame("Frame", nil, holder)
    holder.inner:SetAllPoints()
    holder.icon = holder.inner:CreateTexture(nil, "ARTWORK")
    holder.icon:SetAllPoints()
    holder.sway = Swing(holder.inner, "Translation")
    -- A kind's fall (gravity), alongside the path: the holder's wait, then down ever faster, looped in step with it.
    holder.fall = holder.inner:CreateAnimationGroup()
    holder.fall:SetLooping("REPEAT")
    holder.fall.wait = holder.fall:CreateAnimation("Translation"); holder.fall.wait:SetOrder(1)
    holder.fall.wait:SetOffset(0, 0)
    holder.fall.drop = holder.fall:CreateAnimation("Translation"); holder.fall.drop:SetOrder(2)
    holder.fall.drop:SetSmoothing("IN")
    holder.spin = Loop(holder.icon, "Rotation", "REPEAT")
    holder.tilt = Swing(holder.icon, "Rotation")
    holder.throb = Swing(holder.icon, "Scale")
    holder.groups = { holder.plain, holder.growing, holder.sway, holder.fall, holder.spin, holder.tilt, holder.throb }
    holder.anim = holder.plain
    return holder
end

-- 4+: a glow under the pet, breathing: a wide one and a bright core ({ width, height, its center above the panel }).
Decor.GLOWS = { { 420, 260, 120 }, { 220, 110, 90 } }
local function Glows(d)
    local s = d.scale or 1
    d.glows = {}
    for i, g in ipairs(Decor.GLOWS) do
        local t = d.c:CreateTexture(nil, "BORDER", nil, i)
        t:SetBlendMode("ADD")
        t:SetSize(g[1] * s, g[2] * s)
        t:SetPoint("CENTER", d.panel, "TOP", 0, g[3] * s)
        t:Hide()
        t.breathe = Pulse(t, i == 1 and 0.55 or 0.7, 1, 4.4)
        d.glows[i] = t
    end
end

-- Build the textures once (JournalUI's BuildCard): c = the card frame, panel
-- = its bottom panel (particles live above it).
function Decor:Build(card, c, panel)
    local d = { c = c, panel = panel, parts = {} }
    card.decor = d
    -- 2+: a border (family, then silver, then gold): the picked frame,
    -- nine-sliced around the card; drawn edges where the client can't slice.
    -- And a wash of color in from the edges.
    d.border = c:CreateTexture(nil, "BORDER", nil, 2)
    d.border:SetPoint("TOPLEFT", c, "TOPLEFT", 1, -1)
    d.border:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -1, 1)
    d.sliced = d.border.SetTextureSliceMargins ~= nil and Enum and Enum.UITextureSliceMode ~= nil
    if d.sliced then
        d.border:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end
    d.border:Hide()
    d.border.shimmer = Pulse(d.border, 0.55, 1, 3.2) -- 7: it glows
    d.edges = ns.Edges(c, 3, nil, { layer = "BORDER", sub = 2, inset = 4 })
    d.wash = ns.Edges(c, 60, nil, { layer = "BACKGROUND", sub = 4, inset = 4 })
    for i = 1, 4 do d.edges[i]:Hide(); d.wash[i]:Hide() end
    -- 3+: corners (the picked piece is a top left; the rest mirror it).
    d.corners = {}
    for _, point in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local t = c:CreateTexture(nil, "BORDER", nil, 3)
        t:SetSize(48, 48)
        t:SetPoint(point, c, point, point:find("LEFT") and 2 or -2, point:find("TOP") and -2 or 2)
        t:Hide()
        d.corners[point] = t
    end
    Glows(d)
    -- 6+: light rays behind the pet, turning slowly.
    -- Over the glow, not under it: under, the glow drowned them (seen 2026-11-08).
    d.rays = c:CreateTexture(nil, "BORDER", nil, 3)
    d.rays:SetTexture(ns.Icon("rays"))
    d.rays:SetBlendMode("ADD")
    d.rays:SetSize(600, 600)
    d.rays:SetPoint("CENTER", panel, "TOP", 0, 150)
    d.rays:Hide()
    d.rays.turn = Loop(d.rays, "Rotation", "REPEAT")
    d.rays.turn.a:SetDegrees(-360); d.rays.turn.a:SetSmoothing("NONE")
    -- 6+: a ribbon with the level's name, under the title row.
    d.ribbon = c:CreateTexture(nil, "BORDER", nil, 4)
    d.ribbon:SetSize(250, 75)
    d.ribbon:SetPoint("TOP", c, "TOP", 0, -10) -- at the top: Blizzard's title row is hidden (JournalUI)
    d.ribbon:Hide()
    d.ribbonText = c:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    d.ribbonText:SetPoint("CENTER", d.ribbon, "CENTER", 0, 2)
    d.ribbonText:Hide()
    for i = 1, POOL do d.parts[i] = NewParticle(c) end
end

-- Parken's stage (2026-11-19, the user: "should also reflect a character's bond in aesthetics: glow, particles (both
-- reduced by half compared to journal page)"): the card's glow at half its strength and the card's particles at half
-- their count, laid out at the stage's size around its pet; not the border, corners, ribbon or rays.
-- scale: the stage's pet against the card's (its feet 35 px up a 152 px scene, the card's 82 up some 330: the
-- card's highest particles, 330 up, start inside the stage);
-- feet: the card's pet's feet above its panel (JournalUI: MODEL_LIFT + 48), so a stage lines its area up;
-- share: what the stage shows of the card's glow and particles.
Decor.STAGE = { scale = 0.45, share = 0.5, pool = 16, feet = 82 }

-- A stage's decor in holder (a table, as a card's: holder.decor), its textures and particles on c, laid out
-- from area's top (where the card's panel top would be: a little under the pet's feet) at Decor.STAGE.scale.
function Decor:BuildStage(holder, c, area)
    local o = self.STAGE
    local d = { c = c, panel = area, parts = {}, stage = true, scale = o.scale, share = o.share, pool = o.pool }
    holder.decor = d
    Glows(d)
    for i = 1, d.pool do d.parts[i] = NewParticle(c) end
end

function Decor:Stop(card)
    local d = card.decor
    if not d then return end
    d.playing = false
    for _, p in ipairs(d.parts) do
        for _, g in ipairs(p.groups) do g:Stop() end
        p:Hide()
    end
    for _, t in ipairs(d.glows) do t.breathe:Stop() end
    if d.stage then return end
    d.border.shimmer:Stop()
    d.rays.turn:Stop()
end

-- One particle: where it starts, its timeline and its extra motions.
-- (x, y) from the panel's top left; the area is the card above the panel.
-- s: the layout's scale (a stage's; 1 on the card): sizes, heights, distances and sways.
local function Launch(p, spec, rng, i, n, panel, s)
    local k = Decor.KINDS[spec.kind]
    s = s or 1
    local width = panel:GetWidth() or 400
    local icon = p.icon
    SetArt(icon, Decor:PartArt(spec.kind))
    icon:SetBlendMode(k.add and "ADD" or "BLEND")
    local c = spec.color
    if c == "rainbow" then c = RAINBOW end
    if type(c[1]) == "table" then c = c[(i - 1) % #c + 1] end -- a palette
    icon:SetVertexColor(c[1], c[2], c[3], spec.alpha or 1)
    icon:SetRotation(0)
    local size = rng(k.size[1], k.size[2]) * s * Decor.CALM
    p:SetSize(size, size)
    local dur = rng(k.dur[1], k.dur[2])
    local x, y, dx, dy = width * (i - 0.5) / n + rng(-20, 20) * s, 0, 0, 0
    if k.x == "pet" then x = width / 2 + rng(-1, 1) * (k.spread or 50) * s end
    local function Y(a, b) return k.y and rng(k.y[1], k.y[2]) or rng(a, b) end
    local function Dist(a, b) return k.dist and rng(k.dist[1], k.dist[2]) or rng(a, b) end
    local grow = k.grow
    if k.path == "rise" then
        y, dx, dy = Y(10, 70), rng(-20, 20), Dist(150, 230)
    elseif k.path == "fall" then
        y, dx, dy = Y(270, 330), rng(-30, 30), -Dist(200, 260)
    elseif k.path == "burst" then -- out from around the pet, in every direction
        local arc, reach = k.arc or { 0, 2 }, k.reach or 1
        local a = rng(arc[1], arc[2]) * math.pi
        x, y = width / 2 + rng(-30, 30) * s, rng(70, 130)
        dx, dy, grow = math.cos(a) * rng(90, 150) * reach, math.sin(a) * rng(60, 120) * reach, grow or 0.3
    elseif k.path == "twinkle" then
        y, grow = Y(190, 320), grow or 1.6
    elseif k.path == "drift" then -- a slow wander, anywhere above the panel
        y, dx, dy = Y(40, 280), rng(-40, 40), rng(-25, 25)
    elseif k.path == "wind" then -- in from the left, across
        x, y, dx, dy = rng(0, width * 0.3), Y(30, 300), width * rng(0.5, 0.7) / s, rng(-15, 15)
    else -- steps: paw prints, one after another, along the ground
        x, y = width * 0.22 + (i - 1) * 36 * s, 20 + (i % 2) * 12
        icon:SetRotation(-0.3)
    end
    y, dx, dy = y * s, dx * s, dy * s -- (the wind's dx is the width's share: unscaled above)
    p:ClearAllPoints()
    p:SetPoint("CENTER", panel, "TOPLEFT", x, y)
    local g = grow and grow ~= 1 and p.growing or p.plain
    p.anim = g
    local wait = (i - 1) * dur / n + 0.01 -- staggered, so they don't all go at once
    g.hold:SetDuration(wait)
    local first = k.path == "burst" and 0.35 or 0.4
    g.moveA:SetOffset(dx * first, dy * first); g.moveA:SetDuration(dur * first)
    g.moveA:SetSmoothing(k.path == "burst" and not k.fall and "OUT" or "NONE")
    g.fadeIn:SetDuration(dur * (k.path == "burst" and 0.1 or 0.25))
    g.moveB:SetOffset(dx * (1 - first), dy * (1 - first)); g.moveB:SetDuration(dur * (1 - first))
    g.fadeOut:SetDuration(dur * (1 - first))
    if g.grow then g.grow:SetScaleFrom(1, 1); g.grow:SetScaleTo(grow, grow); g.grow:SetDuration(dur * (1 - first)) end
    p:Show()
    g:Play()
    -- Its own motions, alongside, each on its own layer.
    if k.fall then
        p.fall.wait:SetDuration(wait)
        p.fall.drop:SetOffset(0, -k.fall * s); p.fall.drop:SetDuration(dur)
        p.fall:Play()
    end
    if k.sway then
        SetSwing(p.sway, rng(0.6, 1) * k.sway * s * (i % 2 == 0 and 1 or -1), rng(2.2, 3.6))
        p.sway:Play()
    end
    if k.spin then
        p.spin.a:SetDegrees((i % 2 == 0 and 360 or -360))
        p.spin.a:SetDuration(k.spin * rng(0.8, 1.3))
        p.spin.a:SetSmoothing("NONE")
        p.spin:Play()
    elseif k.tilt then
        SetSwing(p.tilt, k.tilt * (i % 2 == 0 and 1 or -1), rng(1.8, 2.8))
        p.tilt:Play()
    elseif k.throb or k.flap then -- a beat; a flap beats across only (wings, a turning coin)
        SetSwing(p.throb, k.flap or (k.throb == true and 1.25 or k.throb), k.period or (k.flap and 0.5 or 0.9),
            k.flap ~= nil)
        p.throb:Play()
    end
end

-- The particle specs for a pet right now: its traits', December's snow,
-- and the bond's sparks (5+) and hearts (7).
-- How many of the everyday particles (traits, the family's ambience, the
-- snow) show at a bond level, as a share of each kind's own count. A curve
-- that starts low and ends past the full count (2026-11-13, the user: "a tiny
-- bit too much on the 1-2 levels"; less for lower levels, more for higher;
-- it was 70% at 1 rising evenly to 100% at 7). Tune by eye: one number per
-- level. The card's pool (POOL) still caps the total; the level's own rewards
-- (sparks, hearts) keep their counts.
Decor.DENSITY = { 0.45, 0.55, 0.7, 0.85, 1, 1.15, 1.3 }

-- Every particle on the card a little smaller and fewer (2026-11-22, the user: "tone down ... by another 15% or
-- so across the board (size and amount)"): sizes times CALM, and of the particles launched, about one in seven
-- left out, evenly over the whole card (most kinds come two or three at a time, so rounding each kind's count
-- would have left them as they were), and the pool that caps them CALM's share of itself.
Decor.CALM = 0.85
function Decor.Density(level)
    local d = Decor.DENSITY
    return d[math.max(1, math.min(#d, math.floor(level or 1)))]
end

-- A kind's count at a share (at least one particle; more than its own count past 1).
local function Thinned(spec, f)
    if not spec or f == 1 then return spec end
    local copy = {}
    for k, v in pairs(spec) do copy[k] = v end
    copy.n = math.max(1, math.floor(spec.n * f + 0.5))
    return copy
end

function Decor:Specs(key, level, t)
    local list, ctx = {}, nil
    local f = self.Density(level)
    local o = self.override
    local demo = o and o.Demo() -- the gallery's particle slot
    if demo then list[1] = { kind = demo, n = 6, color = { 1, 1, 1 } } end
    -- (no trait particles for a pet whose personality is still a surprise)
    for _, trait in ipairs(ns.Personality:Known(key) and ns.Personality:Traits(key) or {}) do
        local spec = self.TRAITS[trait.id]
        local now = spec and (not spec.when or spec.when(t))
        if now and trait.when then
            if not ctx then ctx = ns.Bond.Context(); ctx.t = t end
            now = trait.when(ctx)
        end
        if now then
            local shown = Thinned(spec, f)
            if Lively(trait, key) then
                local more = {}
                for k, v in pairs(shown) do more[k] = v end -- (a copy: shown may be the trait's own)
                more.n = shown.n * self.LIVELY
                shown = more
            end
            list[#list + 1] = shown
        end
    end
    -- The park's birthday: confetti on every card.
    if ns.Bonds:ParkBirthday(t) then list[#list + 1] = { kind = "confetti", n = 8, color = "rainbow" } end
    -- Asleep on the card (Moves): a few Zzz, whatever its traits. Not with its moves off: it stands.
    if ns.Settings:On("cardMoves") and ns.Moves:Rest(key, t) == "sleep" then list[#list + 1] = { kind = "zee", n = 3, color = { 0.8, 0.85, 1 } } end
    for _, d in ipairs(self.DATES) do
        if not d.season and d.when(t) then list[#list + 1] = Thinned(d.spec, f) end
    end
    local Reward = ns.Scenes.Reward
    if Reward(level, "sparks") then list[#list + 1] = { kind = "fleck", n = Reward(level, "sparks"), color = GOLD } end
    if Reward(level, "hearts") then list[#list + 1] = { kind = "heart", n = Reward(level, "hearts"), color = { 1, 0.4, 0.5 } } end
    -- Last: the pool may run out, and the ambience is what can go.
    local family = ns.Scenes:Families(key)[1]
    list[#list + 1] = Thinned(self.FAMILY[family] or self.FAMILY.default, f)
    for _, d in ipairs(self.DATES) do -- (the season: the very last, the first to go)
        if d.season and d.when(t) then list[#list + 1] = d.spec end
    end
    return list
end

local Bright, Reward, Gold = ns.Scenes.Bright, ns.Scenes.Reward, ns.Scenes.Gold

-- Show the decorations for a pet (nil: none). level: its holder's bond
-- level (nil when nobody holds it); color: the family's tint.
function Decor:Apply(card, key, level, color)
    local d = card.decor
    if not d then return end
    -- The same pet, level, tint and particles as now: leave them playing.
    -- (Every card refresh used to restart them all: guildmates' bond updates
    -- made the hearts and leaves blink out and fade back in.)
    local o = self.override -- (a gallery's slot, /dp probe level: Dev/DecorProbe.lua)
    if o then level = o.Level(level) end
    level = level or 0
    local sig, art, specs
    if key then
        local family = o and o.Family() or ns.Scenes:Families(key)[1] or "default"
        art = d.stage and { "", "", self:Art("glow"), "" } -- (a stage has the glow only)
            or { self:Art("border", family), self:Art(ns.Scenes.Gold(level) and "cornerGold" or "corner", family), self:Art("glow"), self:Art("ribbon") }
        local parts = { key, level, color and table.concat(color, ",") or "", table.concat(art, ";"),
            tostring(ns.Settings:Get("cardParticles")) }
        -- Once per Apply: the signature and the particles launched must agree (two
        -- reads of the clock could fall on either side of midnight or a trait's moment).
        specs = self:Specs(key, level, ns.Now())
        for _, spec in ipairs(specs) do
            parts[#parts + 1] = spec.kind .. spec.n .. self:PartArt(spec.kind)
        end
        sig = table.concat(parts, ";")
        if sig == d.sig and d.playing then return end
    end
    self:Stop(card)
    d.sig, d.playing = sig, key ~= nil
    for _, t in ipairs(d.glows) do t:Hide() end
    if not d.stage then
        for i = 1, 4 do d.edges[i]:Hide(); d.wash[i]:Hide() end
        d.border:Hide()
        for _, t in pairs(d.corners) do t:Hide() end
        d.rays:Hide(); d.ribbon:Hide(); d.ribbonText:Hide()
    end
    d.used = 0
    if not key then return end
    color = color or GOLD
    local gold = Gold(level)
    if Reward(level, "glow") then
        local g = gold and GOLD or Bright(color, ns.Scenes.GLOW_BRIGHT)
        for _, t in ipairs(d.glows) do
            SetArt(t, art[3])
            t:SetVertexColor(g[1], g[2], g[3], d.share or 1)
            t:Show()
            t.breathe:Play()
        end
    end
    if not d.stage then self:Frame(d, level, color, art) end
    -- Particles, up to the pool's size (Settings: all of them, half, or none; a stage its share of them).
    local amount = ns.Settings:Get("cardParticles")
    if amount == "none" then return end
    local rng = Rng((ns.Pets:SpeciesOfKey(key) or 1) * 7919 + level)
    local pool, share = math.max(1, math.floor((d.pool or POOL) * Decor.CALM + 0.5)), d.share or 1
    local tally = 1 - 1e-9 -- (Decor.CALM: a particle goes out each time the tally reaches 1; the first always)
    for _, spec in ipairs(specs) do
        local n = math.max(1, math.ceil(spec.n * share))
        if amount == "few" then n = math.max(1, math.ceil(n / 2)) end
        for i = 1, n do
            if d.used >= pool then break end
            tally = tally + Decor.CALM
            if tally >= 1 then
                tally = tally - 1
                d.used = d.used + 1
                Launch(d.parts[d.used], spec, rng, i, n, d.panel, d.scale)
            end
        end
    end
end

-- The card's border at a bond level: from the border's level, its picture
-- (family), greyed for the family color and silver, and its tint; nil below it. color: the family's tint.
function Decor:BorderLook(level, family, color)
    if not Reward(level, "border") then return nil end
    local gold = Gold(level)
    return self:Art("border", family), not gold, gold and { 1, 1, 1 } or ns.Scenes.Tier(level, Bright(color))
end

-- The card's frame by its bond level: the family's border and wash, corners, the ribbon, the rays, the shimmer.
function Decor:Frame(d, level, color, art)
    -- The family's frame, the corners, the glow, the ribbon: set again each time, not only when they change
    -- (2026-11-16, the user's screenshot: now and then the frame showed stretched whole over the card, unsliced,
    -- and the corners missing, until another pet; the cause unknown, maybe a texture not loaded yet when its
    -- slices were set. Apply only gets this far when something changed, so it costs little.)
    if d.sliced then
        SetArt(d.border, art[1])
        d.border:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
        d.border:SetTextureSliceMargins(18, 18, 18, 18)
    end
    ns.Log("Decor", "art %s, corners %s, level %d, sliced %s", art[1], art[2], level, tostring(d.sliced))
    for point, t in pairs(d.corners) do SetArt(t, art[2], point:find("RIGHT") ~= nil, point:find("BOTTOM") ~= nil) end
    SetArt(d.ribbon, art[4])
    local gold = Gold(level)
    if Reward(level, "border") then
        local e = ns.Scenes.Tier(level, Bright(color)) -- (the border: 2 has the family's own)
        local wash = gold and GOLD or Bright(color)
        if d.sliced then
            -- The frame is gold: grey it for the family color and silver.
            local _, grey, tint = self:BorderLook(level, nil, color)
            d.border:SetDesaturated(grey)
            d.border:SetVertexColor(tint[1], tint[2], tint[3], 1)
            d.border:Show()
        end
        for i = 1, 4 do
            d.edges[i]:SetVertexColor(e[1], e[2], e[3], 0.9)
            d.edges[i]:SetShown(not d.sliced)
            local w = d.wash[i]
            local strong, clear = { wash[1], wash[2], wash[3], gold and 0.12 or 0.16 }, { wash[1], wash[2], wash[3], 0 } -- the art shows through
            local function G(o, a, b) ns.Gradient(w, o, a, b, false) end
            if w.side == "TOP" then G("VERTICAL", clear, strong)
            elseif w.side == "BOTTOM" then G("VERTICAL", strong, clear)
            elseif w.side == "LEFT" then G("HORIZONTAL", strong, clear)
            else G("HORIZONTAL", clear, strong) end
            w:Show()
        end
    end
    if Reward(level, "corners") then
        local tint = gold and ns.Scenes.GILDED or SILVER -- stone: gilded with gold
        for _, t in pairs(d.corners) do
            t:SetDesaturated(not gold)
            t:SetVertexColor(tint[1], tint[2], tint[3], 1)
            t:Show()
        end
    end
    if Reward(level, "ribbon") then
        d.ribbonText:SetText(ns.Bond.LEVELS[level][2])
        d.ribbon:Show(); d.ribbonText:Show()
    end
    local rays = Reward(level, "rays")
    if rays then
        d.rays:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        d.rays:SetAlpha(rays[1])
        d.rays.turn.a:SetDuration(rays[2])
        d.rays:Show()
        d.rays.turn:Play()
    end
    if Reward(level, "shimmer") then d.border.shimmer:Play() end
end

ns.Card.Register{ id = "decor",
    build = function(card, c) Decor:Build(card, c, card.panel) end,
    update = function(card, key, ctx) Decor:Apply(card, key, ctx.level, ctx.tint) end,
    stop = function(card) Decor:Stop(card) end,
}
