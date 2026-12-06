-- A Client: one player's game, with its own global environment (BuildEnv, from env/*.lua),
-- its own copy of the addon and its SavedVariables (login, logout, reload), its events and
-- frames, the checks run after every test (H.Invariants, the Bus), and the helpers that pin a
-- test's world (Fixture, Companions, Traits, Dice, QuirksNow), read what it printed (Said,
-- Printed, Log) and set the player's state (Set, EnterCombat, Mount, Move...).
local H, P = ...
local ADDON, TOC, TOCAt, Load, CopyTable = P.ADDON, P.TOC, P.TOCAt, P.Load, P.CopyTable
local Hardware, World = P.Hardware, P.World

------------------------------------------------------------------------------
-- Clients
------------------------------------------------------------------------------
local Client = {}
Client.__index = Client
H.Client = Client

local function SpeciesName(sid) return H.SPECIES[sid] or ("Species " .. tostring(sid)) end

-- opts: guild (name or false), pets ({ speciesID, ... }), summoned (speciesID),
--   realm (adds "-Realm" to the sender name on the wire), version (TOC Version),
--   protocol (X-Protocol), floor (X-Protocol-Floor; a protocol given alone is its own floor), trial (can't send addon messages), addons ({ "AutoCompanion" }),
--   login (false: create offline), debug (false: debug log off),
--   patch (function(env, c): change the stub API before the addon loads),
--   rank (guild rank index: 0 guild master, 1 officer, default 3 member),
--   oldTemplates (the client lacks the modern frame templates),
--   fixture (function(ns, c): change the addon's data after its files load, before ADDON_LOADED,
--   at every login; see Client:Fixture),
--   release (true: a packaged release: the TOC without its #@do-not-package@ blocks, so no Dev/
--   files, and a release's version, so ns.DEV is false),
--   realVisit (a pet you haven't adopted waits Config.VISIT_AFTER out for its day's visit, as shipped; else at once)
--   from (a release tag, "v0.7.1": that release's own code from git, as packaged, with its version and
--   protocol: an older client, to test that newer ones still get along with it; the stubs are today's)
function World:AddClient(name, opts)
    opts = opts or {}
    local toc = opts.from and TOCAt(opts.from)
    assert(not self.byName[name], "duplicate client " .. name)
    local first, surname = name:match("^(%S+)%s*(.*)$")
    local c = setmetatable({
        world = self, name = name, first = first, surname = surname,
        wireName = opts.realm and (name .. "-" .. opts.realm) or name,
        guild = opts.guild == nil and self.guildName or (opts.guild or nil),
        version = opts.version or opts.from or (opts.release and "9.9.9") or TOC.meta.Version,
        release = opts.release or opts.from ~= nil, from = opts.from, toc = toc or TOC,
        protocol = opts.protocol or (toc or TOC).meta["X-Protocol"],
        floor = opts.floor or (not opts.protocol and (toc or TOC).meta["X-Protocol-Floor"]) or nil,
        trial = opts.trial, addons = opts.addons or {}, saved = {}, online = false, realVisit = opts.realVisit,
        pets = {}, errors = {}, printed = {},
        state = { stand = 0, auras = {}, instance = "none" },
        idx = #self.clients + 1, patch = opts.patch, rank = opts.rank or 3, oldTemplates = opts.oldTemplates,
        fixtures = { opts.fixture },
    }, Client)
    if opts.debug ~= false then c.saved.DyreparkenDebugDB = { enabled = true } end
    for _, sid in ipairs(opts.pets or { 5159 }) do c:GivePet(sid) end
    if opts.summoned ~= false then
        c.summoned = c:GuidOf(opts.summoned or (opts.pets and opts.pets[1]) or 5159)
    end
    self.clients[#self.clients + 1] = c
    self.byName[name] = c
    if c.guild then self:AddMember(name, nil, c.guild) end
    if opts.login ~= false then c:Login() end
    return c
end

function Client:GuidOf(sid)
    for _, p in ipairs(self.pets) do if p.sid == sid then return p.guid end end
end

function Client:GivePet(sid)
    if self:GuidOf(sid) then return end
    self.pets[#self.pets + 1] = { sid = sid, guid = ("BattlePet-0-%06X%06X"):format(self.idx or 0, sid) }
end

-- (Event handlers are the addon's code: insecure, even when Blizzard's code fired the event.)
function Client:Fire(event, ...)
    if (self.secure or 0) > 0 then return P.Insecure(self, self.Fire, self, event, ...) end
    for _, f in ipairs(self.frames) do
        local units = f.unitFilter and f.unitFilter[event]
        local unitOK = true
        if units then
            unitOK = false
            for _, u in ipairs(units) do if u == (...) then unitOK = true end end
        end
        if f.events[event] and unitOK and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Only the frames that ever had an OnUpdate (P.Scripts keeps them, in creation order): walking every frame of
-- every client every 0.1 s was ~9% of a coverage run (2026-11-19).
function Client:Tick(step)
    if not self.updaters[1] then return end
    if (self.secure or 0) > 0 then return P.Insecure(self, self.Tick, self, step) end
    for _, f in ipairs(self.updaters) do
        if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f, step) end
    end
end

-- A frame's scripts. OnUpdate is kept off the table itself, so every write to it (SetScript, HookScript, a
-- template's `f.scripts.OnUpdate = fn`) goes through __newindex and puts the frame on c.updaters.
function P.Scripts(f, c)
    return setmetatable({}, {
        __index = function(_, k) if k == "OnUpdate" then return f.onUpdate end end,
        __newindex = function(t, k, v)
            if k ~= "OnUpdate" then return rawset(t, k, v) end
            f.onUpdate = v
            if v and not f.updating then
                f.updating = true
                local list = c.updaters
                list[#list + 1] = f
                table.sort(list, function(a, b) return a.seq < b.seq end)
            end
        end,
    })
end

local SAVED = { "DyreparkenDB", "DyreparkenCharDB", "DyreparkenDebugDB" }

-- SavedVariables are written as Lua text: only plain data survives.
local function SaveCopy(v, path)
    local t = type(v)
    if t == "table" then
        local c = {}
        for k, x in pairs(v) do
            assert(type(k) == "string" or type(k) == "number" or type(k) == "boolean",
                "SavedVariables key of type " .. type(k) .. " at " .. path)
            c[k] = SaveCopy(x, path .. "." .. tostring(k))
        end
        return c
    end
    assert(t == "string" or t == "number" or t == "boolean", "SavedVariables can't hold a " .. t .. " at " .. path)
    return v
end

function Client:Login()
    assert(not self.online, self.name .. " is already online")
    self.online = true
    self.frames, self.tooltipCalls, self.units, self.sidePages = {}, {}, {}, {}
    self.objectCalls = {}
    self.updaters = {}
    self.prefixes, self.missingGlobals, self.newGlobals = {}, {}, {}
    self.loaded = { [ADDON] = true }
    for _, a in ipairs(self.addons) do self.loaded[a] = true end
    self.summonCalls = 0
    local env = self:BuildEnv()
    if self.patch then self.patch(env, self) end
    -- The client's own globals, before the addon runs: what's added after is the addon's.
    self.stubKeys = {}
    for k in pairs(env) do self.stubKeys[k] = true end
    for _, k in ipairs(SAVED) do
        if self.saved[k] then env[k] = SaveCopy(self.saved[k], k) end
    end
    -- From here on, reads of unknown globals and new globals are recorded.
    local c = self
    setmetatable(env, {
        __index = function(_, k)
            -- Libraries probe for their own globals; only the addon's reads count.
            local src = debug.getinfo(2, "S").source
            if not src:find("^@[^@]-Libs/") then c.missingGlobals[k] = true end -- (a release's: "@v0.7.1/Libs/")
        end,
        __newindex = function(t, k, v) c.newGlobals[k] = true; rawset(t, k, v) end,
    })
    self.env, self.ns = env, {}
    for _, path in ipairs(self.release and self.toc.release or self.toc.files) do
        if path == "Libs/LibDeflate/LibDeflate.lua" and not self.from then
            P.ShareDeflate(env)
        else
            Load(env, path, self.from, ADDON, self.ns)
            if path == "Libs/LibDeflate/LibDeflate.lua" then P.Memoize(env.LibStub("LibDeflate"), self.from) end
        end
        if path == "Core/Init.lua" then
            self:CheckBus() -- (before any module listens)
            self.ns.STRICT = true -- (our own bugs throw here; in the game they're logged: Registry:WriteOwn)
        end
    end
    -- The Config as it ships, before the test values below (52_protocol fingerprints it).
    self.shippedConfig = CopyTable(self.ns.Config)
    -- The bond epoch (no bond is older than the addon) as in the real world:
    -- before any test data. The test clock starts in September 2026.
    self.ns.Config.BOND_EPOCH = self.world.epoch or (1790000000 - 1000 * 86400)
    -- Bonds shipped as the world starts: its adoptions are new (a test moves it to have them seeded).
    self.ns.Config.BONDS_SHIPPED = self.world.bondsShipped or 1790000000
    -- A pet you haven't adopted has its day's visit at once, as before 2026-11-22: most tests are about what the
    -- day brings, not the wait for it (Activity:CheckDay). { realVisit = true } keeps the shipped wait.
    if not self.realVisit then self.ns.Config.VISIT_AFTER = 0 end
    for _, fn in ipairs(self.fixtures) do fn(self.ns, self) end
    -- (the day's own lines spread out, Moments' ambient: at once in tests unless one asks, c.ambientReal)
    if self.ns.Moments and not self.ambientReal then self.ns.Moments.AMBIENT_FIRST, self.ns.Moments.AMBIENT_GAP = 0, 0 end
    self:Fire("ADDON_LOADED", ADDON)
    self:Fire("PLAYER_LOGIN")
    self:Fire("PLAYER_ENTERING_WORLD", true, false)
    return self
end

-- The Bus's events are declared (ns.Bus.EVENTS, Core/Init.lua): firing or
-- listening to another is an error the test fails on (a typo would otherwise
-- just never arrive). Here, not in the addon, so the game doesn't pay for it.
function Client:CheckBus()
    local bus, c = self.ns.Bus, self
    local on, fire = bus.On, bus.Fire
    local function Check(how, event)
        if not bus.EVENTS[event] then
            c.errors[#c.errors + 1] = ("Bus:%s(%s): not declared in ns.Bus.EVENTS (Core/Init.lua)"):format(how, tostring(event))
        end
    end
    function bus:On(event, fn) Check("On", event); return on(self, event, fn) end
    function bus:Fire(event, ...) Check("Fire", event); return fire(self, event, ...) end
end

-- Comm handler failures and tooltip errors are only logged (pcall'd), so the
-- harness reads them from the debug log.
function Client:CollectLogErrors()
    local db = self.env and rawget(self.env, "DyreparkenDebugDB")
    local lines = db and db.lines
    if not lines then return end
    for i = 1, #lines do
        local l = lines[i]
        if l and (l:find("\thandler %S+ failed") or l:find("\tTooltip\terror")) and not self.seenLog[l] then
            self.seenLog[l] = true
            self.errors[#self.errors + 1] = "logged: " .. l
        end
    end
end

-- Errors so far (thrown and logged), cleared: for tests that provoke them.
function Client:TakeErrors()
    self.seenLog = self.seenLog or {}
    self:CollectLogErrors()
    local e = self.errors
    self.errors = {}
    return e
end

function Client:Logout()
    assert(self.online, self.name .. " is not online")
    self:Fire("PLAYER_LOGOUT")
    self.seenLog = self.seenLog or {}
    self:CollectLogErrors()
    for _, k in ipairs(SAVED) do
        local v = rawget(self.env, k)
        self.saved[k] = v ~= nil and SaveCopy(v, k) or nil
    end
    self.online = false
    self.lastSeen = self.world:ServerTime()
    for i = #self.world.timers, 1, -1 do
        if self.world.timers[i].client == self then table.remove(self.world.timers, i) end
    end
    return self
end

function Client:Reload()
    self:Logout()
    self.lastSeen = nil
    return self:Login()
end

-- Checked after every test (run.lua), for every client: what no test should ever see.
-- Globals the addon may write, and ones it may read that the stubs lack (it checks for them).
H.ALLOWED_GLOBALS = { DyreparkenDB = true, DyreparkenCharDB = true, DyreparkenDebugDB = true,
    SLASH_DYREPARKEN1 = true, SLASH_DYREPARKEN2 = true, SLASH_DYREPARKENKLAPP1 = true, LibStub = true }
H.OPTIONAL_GLOBALS = { DyreparkenDB = true, DyreparkenCharDB = true, DyreparkenDebugDB = true, -- first login
    GetAddOnMetadata = true, ScrollUtil = true, SendAddonMessage = true,
    RegisterAddonMessagePrefix = true, io = true --[[ LibDeflate's command line mode ]],
    BugGrabber = true --[[ Dev/Errors.lua: when installed ]], C_AddOnProfiler = true --[[ Dev/Perf.lua ]] }
function H.Invariants(c)
    local out = {}
    for k in pairs(c.newGlobals or {}) do
        if not H.ALLOWED_GLOBALS[k] then out[#out + 1] = "wrote a stray global: " .. tostring(k) end
    end
    -- A UNIT_ event left registered for every unit (2026-11-14: 0.6.2's class reactions heard every cast in
    -- a raid): ns.Events:On(event, owner, fn, unit) registers it for one. (A probe's register-and-drop to
    -- see if an event exists is fine.)
    for _, f in ipairs(c.frames or {}) do
        for e, on in pairs(f.events or {}) do
            if on and e:find("^UNIT_") and not (f.unitFilter and f.unitFilter[e]) then
                out[#out + 1] = "registered " .. e .. " for every unit (give ns.Events:On a unit)"
            end
        end
    end
    -- (Reads of missing globals only in 01_core's tour: many tests take a stub away on purpose.)
    if not c.allowRawText then
        for _, line in ipairs(c.printed) do
            local hole = line:match("{%a+}")
            if hole then out[#out + 1] = "printed an unfilled " .. hole .. ": " .. line end
        end
    end
    return out
end

-- A change to the addon's data that holds for this client from now on, across reloads:
-- run now (when online) and at every login, after the addon's files load and before
-- ADDON_LOADED. For data, not behavior: stub APIs with opts.patch.
function Client:Fixture(fn)
    self.fixtures[#self.fixtures + 1] = fn
    if self.online then fn(self.ns, self) end
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[Copy(k)] = Copy(v) end
    return out
end

-- The journal's species (Data/Companions.lua) replaced by these: { [sid] = { a = counts, t = tags } }
-- (a fresh copy at each login). H.COMPANIONS is the usual set.
function Client:Companions(species)
    self:Fixture(function(ns) ns.Companions = { build = 1, species = Copy(species) } end)
end
H.COMPANIONS = {
    [40] = { a = true, t = { "cat" } }, [41] = { a = true, t = { "cat" } },
    [42] = { a = true, t = { "cat" } }, [46] = { a = true, t = { "cat" } },
    [7] = { a = true, t = { "farm", "bird" } }, [84] = { a = true, t = { "farm", "bird" } },
    [68] = { a = true, t = { "owl", "bird" } }, [72] = { a = true, t = { "rabbit" } },
    [90] = { a = true, t = { "bird", "pirate" } },
    [5159] = { a = false }, -- promo: in the total, not in achievements
    [2001] = { a = true }, [2002] = { a = true }, [2003] = { a = true }, -- filler: 15 counting pets
    [2004] = { a = true }, [2005] = { a = true }, [2006] = { a = true },
}

-- Pin a species' traits (ids, at most two) instead of Data/Traits.lua's; sid nil: every
-- species. Personality's own rules still run (Known, likes from the traits...).
-- c:Traits(nil) puts the real pins back.
function Client:Traits(ids, sid)
    if not self.traitFn then
        self.traitFn = function(ns, c)
            local real, pins = ns.TraitPins or {}, c.traitPins
            if not pins then ns.Personality.PINNED = real; return end
            local out = setmetatable({}, { __index = function(_, k) return pins.all or real[k] end })
            for k, v in pairs(pins) do if k ~= "all" then out[k] = v end end
            ns.Personality.PINNED = out
        end
        self.fixtures[#self.fixtures + 1] = self.traitFn
    end
    if ids == nil then
        self.traitPins = nil
    else
        self.traitPins = self.traitPins or {}
        self.traitPins[sid or "all"] = ids
    end
    if self.online then self.traitFn(self.ns, self) end
end

-- Chat lines said by now: the pending timers run first (a quirk line waits a moment).
function Client:Said(text) self.world:RunTimers(); return self:Printed(text, true) end
-- The bond lines waiting their turn (Bonds' queue, LINE_GAP apart) all said: the clock runs until none waits.
function Client:LinesOut()
    for _ = 1, 200 do
        self.world:RunTimers()
        if self.ns.Bonds:Waiting() == 0 then return end
        self.world:Run(0.5)
    end
    error("bond lines still waiting")
end
-- How many printed lines hold this text (plain), the pending timers run first.
function Client:CountPrinted(text)
    self.world:RunTimers()
    local n = 0
    for _, l in ipairs(self.printed) do if l:find(text, 1, true) then n = n + 1 end end
    return n
end
-- How many times this character has found an easter egg (Quirks: char.eggs; 0 for never).
-- An egg counts once its line is said (a line can wait a moment: c:Said runs the timers).
function Client:Eggs(id)
    local e = self.ns.DB.char.eggs[id]
    return e and e.n or 0
end
-- A carer's bond points with a pet (default: this client's own), 0 for none.
function Client:Points(key, who)
    local e = self.ns.Registry:Life(key, who or self.name)
    return e and e.p or 0
end

-- Pin every chance the addon rolls (ns.random, Core/Init.lua): a roll without arguments
-- gives `roll` (default 0: every chance comes up), a pick from n gives the `pick`th (default 1,
-- kept within n: the first line). Call again to change them mid-test. It also forgets the variant each line said
-- last (ns.PickLine never says it twice in a row), so a pinned pick says the same line again after a Dice call.
function Client:Dice(roll, pick)
    roll, pick = roll or 0, pick or 1
    if self.ns.DB and self.ns.DB.char then self.ns.DB.char.lastLines = nil end
    self.ns.random = function(a, b)
        if not a then return roll end
        local lo, hi = b and a or 1, b or a
        return math.max(lo, math.min(hi, lo + pick - 1))
    end
end

-- Quirk lines at once: every delay tier (read from the real table, so a new one is
-- covered) at zero, and no line said yet in the last 45 minutes.
function Client:QuirksNow()
    for k in pairs(self.ns.Moments.DELAY) do self.ns.Moments.DELAY[k] = { 0, 0 } end -- (Quirks.DELAY is the same table)
    self.ns.DB.char.quirkAt = nil
end

-- Whether any of the addon's frames listens to a game event now (the performance rule: only while needed).
function Client:Listening(event)
    for _, f in ipairs(self.frames or {}) do if f.events[event] then return true end end
    return false
end

-- A carer's bond with a pet, written as synced data would be (g.life): points, first day (default: long enough
-- ago for the points to fit under the cap), last write (default now). who: default this client.
function Client:SetBond(key, points, opts)
    opts = opts or {}
    local now = self.ns.Now()
    local g = self.ns.DB:Guild()
    g.life[key] = g.life[key] or {}
    g.life[key][opts.who or self.name] = { p = points, f = opts.from or (now - 400 * 86400), t = opts.at or now }
end

-- Chat lines the addon printed for this client (color codes stripped).
function Client:Printed(pattern, plain)
    for i = #self.printed, 1, -1 do
        if self.printed[i]:find(pattern, 1, plain) then return self.printed[i] end
    end
end
-- One of a line's texts (any of ns.Lines(prefix), filled with vars) printed: lines with variants are picked
-- at random, so a test asks for the line, not one text of it.
function Client:PrintedLine(prefix, vars)
    for _, key in ipairs(self.ns.Lines(prefix)) do
        local hit = self:Printed(self.ns.T(key, vars), true)
        if hit then return hit end
    end
end
function Client:ClearPrinted() self.printed = {} end
-- Clicks the newest printed chat link whose words are text, as the client does: EventRegistry's "SetItemRef"
-- with the link, its whole text and the button (docs/FOREVER_API.md, 2026-11-22). Returns the link, nil if none.
function Client:ClickLink(text)
    for i = #self.printed, 1, -1 do
        for whole, link, words in self.printed[i]:gmatch("(|H(.-)|h%[(.-)%]|h)") do
            if words == text then
                Hardware(self, function() self.env.EventRegistry:TriggerEvent("SetItemRef", link, whole, "LeftButton") end)
                return link
            end
        end
    end
end

function Client:Slash(text) return Hardware(self, self.env.SlashCmdList.DYREPARKEN, text) end
-- A line typed in the chat box, as the client reads it: "/word rest" runs the slash command whose SLASH_<NAME>n is
-- /word (any of ours: /dp, /klapp), with the rest; a keypress. Nothing for a word nobody registered.
function Client:Chat(line)
    local word, rest = line:match("^(/%S+)%s*(.-)$")
    assert(word, "a slash command: " .. line)
    for name, fn in pairs(self.env.SlashCmdList) do
        for i = 1, 9 do
            local s = rawget(self.env, "SLASH_" .. name .. i)
            if not s then break end
            if s:lower() == word:lower() then return Hardware(self, fn, rest) end
        end
    end
end

-- Debug log lines (newest last), optionally only those matching a pattern.
function Client:Log(pattern)
    local db = rawget(self.env, "DyreparkenDebugDB")
    local lines = db and db.lines or {}
    local out = {}
    local size = self.ns.Config and self.ns.Config.DEBUG_RING_SIZE or 2000
    local head = lines.head or 0
    for n = 1, size do
        local l = lines[((head + n - 1) % size) + 1]
        -- (A line said again right after itself is one line, " (xN)": as N lines here.)
        local again = l and tonumber(l:match(" %(x(%d+)%)$"))
        if again then l = l:gsub(" %(x%d+%)$", "") end
        for _ = 1, again or 1 do
            if l and (not pattern or l:find(pattern)) then out[#out + 1] = l end
        end
    end
    return out
end

-- Player state -------------------------------------------------------------------
-- c:Set("mounted", true) etc. Keys: combat, dead, mounted, taxi, flying,
-- stealthed, casting, channeling, stand, instance, secretAuras.
function Client:Set(k, v) self.state[k] = v; return self end

-- Combat: lockdown starts, the secure state drivers ([combat] hide...) apply, then the event.
-- As the client: PLAYER_REGEN_DISABLED's handlers run before the lockdown starts (InCombatLockdown still
-- false in them: code review 2026-11-15, Wish's party listening stayed on through fights unseen here).
function Client:EnterCombat() self:Fire("PLAYER_REGEN_DISABLED"); self.state.combat = true; self:Drive() end
function Client:LeaveCombat() self.state.combat = false; self:Drive(); self:Fire("PLAYER_REGEN_ENABLED") end
-- Secure state drivers (RegisterStateDriver(frame, "visibility", "[combat] hide; show")), applied by
-- Blizzard's code: secure. Conditions known here: combat, nocombat; else the stub throws.
local CONDITIONS = { combat = function(S) return S.combat == true end, nocombat = function(S) return S.combat ~= true end }
function Client:DriverState(cond)
    for clause in cond:gmatch("[^;]+") do
        local conds, action = clause:match("^%s*%[([^%]]*)%]%s*(%S+)%s*$")
        if not conds then action = clause:match("^%s*(%S+)%s*$") end
        local all = true
        for name in (conds or ""):gmatch("[^,%s]+") do
            local test = CONDITIONS[name]
            if not test then error("state driver condition [" .. name .. "] is not stubbed (tools/test/harness/client.lua)", 2) end
            if not test(self.state) then all = false end
        end
        if all then return action end
    end
end
function Client:Drive()
    for f, d in pairs(self.drivers or {}) do
        if d.state == "visibility" then
            local v = self:DriverState(d.cond)
            P.Secure(self, function() if v == "show" then f:Show() elseif v == "hide" then f:Hide() end end)
        end
    end
end
-- The weather here: type (Enum.WeatherType: 0 clear, 1 rain, 2 snow, 3 sand) and intensity (0-1); indoors: under
-- a roof. Read at the addon's own moments (a zone change here, as a step in the rain would bring one).
function Client:Weather(type, intensity, indoors)
    self.state.weather, self.state.indoors = { type, intensity or (type == 0 and 0 or 0.9) }, indoors or nil
    self:Fire("ZONE_CHANGED")
end
function Client:Mount() self.state.mounted = true; self:Fire("PLAYER_MOUNT_DISPLAY_CHANGED") end
function Client:Dismount() self.state.mounted = false; self:Fire("PLAYER_MOUNT_DISPLAY_CHANGED") end
-- Moving: the client's start and stop events, and GetUnitSpeed.
function Client:Move() self.state.moving, self.state.seated = true, false; self:Fire("PLAYER_STARTED_MOVING") end
-- Sitting: the sit key (X; it toggles) as pressed, and a chair or bench, which nothing in the client tells of.
function Client:SitKey() Hardware(self, self.env.SitStandOrDescendStart) end
function Client:SitOnChair() self.state.seated = true end
-- A profession's window (its spell cast opens it): open, or closed, with TRADE_SKILL_CLOSE twice, as on Forever.
function Client:TradeSkill(open)
    if open then return self:Fire("TRADE_SKILL_SHOW") end
    self:Fire("TRADE_SKILL_CLOSE")
    self:Fire("TRADE_SKILL_CLOSE")
end
function Client:Halt() self.state.moving = false; self:Fire("PLAYER_STOPPED_MOVING") end
function Client:Summon(sid) self.summoned = sid and self:GuidOf(sid) or nil end
-- A summon by another player, accepted on Blizzard's popup (its OnAccept: secure); the loading screen is the
-- test's (c:Travel, or the events by hand).
function Client:AcceptSummon(by, area)
    self.state.summon = { by = by or "Kari Berg", area = area }
    self:Fire("CONFIRM_SUMMON")
    P.Secure(self, function() self.env.C_SummonInfo.ConfirmSummon() end)
end

-- A clean bond slate: no bonds, nothing earned today, no day visits yet
-- (logins give the pet out a day; tests that count from zero call this).
function Client:ForgetBonds()
    self.ns.DB:Guild().life = {}
    self.ns.DB.char.bondToday, self.ns.DB.char.activity.day = nil, nil
end

-- Only the activities' own points: no wish and no first-time bonuses mixed
-- in (26_story.lua and 28_multibond.lua test those). c.realFirst keeps Bond.First.
function Client:NoBonuses()
    self.ns.Wish.OnActivity = function() end
    self.realFirst, self.ns.Bond.First = self.ns.Bond.First, function() end
end

function Client:Zone()
    self:Fire("PLAYER_LEAVING_WORLD")
    self:Fire("PLAYER_ENTERING_WORLD", false, false)
end

-- A loading screen to another zone, in the client's order (docs/FOREVER_API.md, a ride; seen too going into a
-- dungeon, review 2026-11-21: "Dustwallow Marsh" read at the loading screen's end into Zul'Farrak): the instance
-- (IsInInstance, GetInstanceInfo) is the new one at PLAYER_ENTERING_WORLD, GetZoneText still the old zone until
-- ZONE_CHANGED_NEW_AREA; C_Map has no map inside one. opts: instance ("party", "raid", "pvp"; default "none"), name
-- (the instance's own, for GetInstanceInfo; default the zone), map (outside), login, reload.
function Client:Travel(zone, opts)
    opts = opts or {}
    local S = self.state
    self:Fire("LOADING_SCREEN_ENABLED")
    self:Fire("PLAYER_LEAVING_WORLD")
    S.instance = opts.instance or "none"
    S.instanceName = S.instance ~= "none" and (opts.name or zone) or nil
    if S.instance ~= "none" then
        S.map = false
    elseif opts.map ~= nil or S.map == false then
        S.map = opts.map -- (out again: the one given, or the default)
    end
    self:Fire("PLAYER_ENTERING_WORLD", opts.login or false, opts.reload or false)
    S.zone = zone
    self:Fire("ZONE_CHANGED_NEW_AREA")
end

P.Client, P.SpeciesName = Client, SpeciesName

-- The stub client API, one environment per client: each env/*.lua adds a part, in this order.
local ENV = {}
for i, name in ipairs({ "core", "frames", "tooltip", "player", "calendar", "units", "guild", "group", "system",
    "comm", "journal" }) do
    ENV[i] = assert(loadfile(P.dir .. "env/" .. name .. ".lua"))(H, P)
end
function Client:BuildEnv()
    local env = P.NewEnv()
    for _, part in ipairs(ENV) do part(self, env, self.state) end
    return env
end
