---@class Dyreparken
local ns = select(2, ...)

-- A save point for the debug log (2026-12-06, the content pass §6, the user: "keep forgetting to probe, and there's
-- sometimes crashes that causes them not to be saved"). SavedVariables reach the disk only at a logout or a /reload,
-- so a crash loses the session's log and probes. Development only (Dev/: never in a release): once SavePoint.LINES
-- lines have been written since this load and you're somewhere calm (resting, out of combat), a popup offers the
-- /reload (ReloadUI from its button: a click may). "Later" asks again SavePoint.AGAIN seconds on at the earliest.
-- Checked when you start resting, leave a fight or change zones: no timers.
-- And watches that start by themselves (DyreparkenDebugDB.autoWatch, "/dp probe watch auto <ids|off>"): the ones
-- you'd forget to start, on at every load.
---@class Dyreparken.SavePoint
local SP = {}
ns.SavePoint = SP

SP.LINES, SP.AGAIN = 400, 1800

local base, askedAt = 0, nil
function SP:Unsaved() return (ns.Debug.written or 0) - base end

StaticPopupDialogs["DYREPARKEN_SAVEPOINT"] = {
    text = "Dyreparken (dev): %d debug log lines aren't saved yet. Reload now, so a crash can't lose them?",
    button1 = "Reload", button2 = "Later",
    OnAccept = function() ReloadUI() end,
    OnCancel = function() askedAt = GetTime() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function SP:Check(why)
    if not ns.Debug.enabled or self:Unsaved() < self.LINES then return false end
    if InCombatLockdown() or ns.Plain(IsResting()) ~= true then return false end
    if askedAt and GetTime() - askedAt < self.AGAIN then return false end
    askedAt = GetTime()
    ns.Log("Debug", "save point (%s): %d lines unsaved, asked", tostring(why), self:Unsaved())
    StaticPopup_Show("DYREPARKEN_SAVEPOINT", self:Unsaved())
    return true
end

ns.Start("settled", function()
    base = ns.Debug.written or 0
    for _, e in ipairs({ "PLAYER_UPDATE_RESTING", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA" }) do
        ns.Events:On(e, SP, function() SP:Check(e) end)
    end
    local auto = DyreparkenDebugDB and DyreparkenDebugDB.autoWatch
    if ns.Debug.enabled and type(auto) == "table" and #auto > 0 and ns.Watch then
        ns.Watch:Command(table.concat(auto, " "))
    end
end)
