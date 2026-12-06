-- The debug log's save point (Dev/SavePoint.lua, 2026-12-06, the content pass §6): a crash loses what a /reload
-- would have saved, so once enough lines wait, somewhere calm, a popup offers the reload. And watches that start by
-- themselves at every load.
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no

    local function Setup()
        local w, ola = H.Setup{ ola = { 5159 } }
        ola:Slash("debug on")
        w:Run(5)
        return w, ola, ola.ns.SavePoint
    end
    local function Lines(ola, n) for i = 1, n do ola.ns.Log("Test", "line %d", i) end end

    test("enough unsaved lines, resting and out of a fight: the popup, once in a while", function()
        local w, ola, SP = Setup()
        local start = SP:Unsaved()
        Lines(ola, 10)
        eq(SP:Unsaved() - start, 10, "counted")
        Lines(ola, SP.LINES)
        ola.popup = nil
        ola.state.resting = false
        ola:Fire("ZONE_CHANGED_NEW_AREA")
        no(ola.popup, "not resting: not now")
        ola.state.resting, ola.state.combat = true, true
        ola:Fire("PLAYER_UPDATE_RESTING")
        no(ola.popup, "in a fight: not now")
        ola.state.combat = false
        ola:Fire("PLAYER_REGEN_ENABLED")
        ok(ola.popup and ola.popup.which == "DYREPARKEN_SAVEPOINT", "asked")
        ok(ola.popup.args[1] >= SP.LINES)
        -- Later: not again for a while.
        ola.env.StaticPopupDialogs.DYREPARKEN_SAVEPOINT.OnCancel()
        ola.popup = nil
        ola:Fire("PLAYER_UPDATE_RESTING")
        no(ola.popup, "said later: not at once")
        w:Run(SP.AGAIN + 1)
        ola:Fire("PLAYER_UPDATE_RESTING")
        ok(ola.popup, "again after a while")
        -- A reload saves: the count starts over.
        ola:Reload(); w:Run(40)
        ok(ola.ns.SavePoint:Unsaved() < SP.LINES, "saved: " .. ola.ns.SavePoint:Unsaved())
    end)

    test("the debug log off: never asked", function()
        local _, ola, SP = Setup()
        Lines(ola, SP.LINES + 5)
        ola:Slash("debug off")
        ola.state.resting = true
        ola.popup = nil
        ola:Fire("PLAYER_UPDATE_RESTING")
        no(ola.popup)
    end)

    test("watches that start by themselves: set, on at the next load, off again", function()
        local w, ola = Setup()
        ola:Slash("probe watch auto pet spot")
        eq(table.concat(ola.env.DyreparkenDebugDB.autoWatch, " "), "pet spot")
        ola:Reload(); w:Run(40)
        ok(ola.ns.Watch.on.pet and ola.ns.Watch.on.spot, "on by themselves")
        no(ola.ns.Watch.on.sit)
        ola:Slash("probe watch auto off")
        eq(ola.env.DyreparkenDebugDB.autoWatch, nil)
        ola:Slash("probe watch auto nope")
        ok(ola:Printed("no watch \"nope\"", true))
    end)
end
