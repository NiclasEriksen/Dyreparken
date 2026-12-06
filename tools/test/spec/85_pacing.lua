-- Pacing (2026-12-07, the user: past midnight the day's line, an egg, a memory, the wish and two flight lines came in
-- four minutes, "annoying and artificial"): the day's own lines spread out (Moments' ambient), and one zeppelin ride
-- is one line.
return function(test, H)
    local eq, ok, no = H.eq, H.ok, H.no

    test("the day's own lines: the first a few minutes on, each after a gap; waiting, they hold nothing back", function()
        local w, ola = H.Setup{ ola = { 5159 } }
        ola.ambientReal = true
        ola:Reload(); w:Settle("hello")
        local M = ola.ns.Moments
        eq(M.AMBIENT_FIRST, 180); eq(M.AMBIENT_GAP, 900)
        local said = {}
        local function Say(id)
            M:Say({ text = "line " .. id, key = "s:5159", why = id, delay = "now", ambient = true,
                said = function() said[#said + 1] = { id, ola.env.GetTime() } end })
        end
        local t0 = ola.env.GetTime()
        Say("egg"); Say("recall")
        no(M:Pending(), "waiting for their time: nothing on the way")
        w:Run(M.AMBIENT_FIRST - 5)
        eq(#said, 0, "not in the first minutes")
        w:Run(10)
        eq(#said, 1, "the first")
        w:Run(M.AMBIENT_GAP - 20)
        eq(#said, 1, "the second waits its gap")
        w:Run(30)
        eq(#said, 2)
        ok(said[2][2] - said[1][2] >= M.AMBIENT_GAP - 5, "a gap apart")
        ok(said[1][2] - t0 >= M.AMBIENT_FIRST)
    end)

    test("a zeppelin ride: the fear's own egg, not the flight's dislike as well", function()
        local w, ola = H.Setup{ ola = { 64 } } -- (a Wood Frog: frogs mind flying)
        ola:Summon(64); w:Run(5)
        ola:QuirksNow(); ola:Dice(0)
        ok(ola.ns.Personality:Dislikes("s:64").taxi, "a frog minds flying")
        local Q = ola.ns.Quirks
        local asked = 0
        local dislike = Q.Dislike
        Q.Dislike = function(...) asked = asked + 1; return dislike(...) end
        ola.ns.Activity:Emit("taxi", 1, "zeppelin"); w:RunTimers()
        eq(asked, 0, "a zeppelin's flight: no dislike line")
        ola.ns.Activity:Emit("taxi", 1); w:RunTimers()
        eq(asked, 1, "a flight path's: its dislike, as before")
    end)
end
