-- Sidestrike Bot v0.5 | Sidestrike Soccer | Delta, mobile
-- a TRAINED bot, not a scripted one: a small neural network that learned by playing against itself in a copy of the
-- game's physics. the numbers it learned are at the bottom of this file. nobody wrote "go to the ball" in here.
--   training so far: 300.3 million moves. in the copy it beats a simple scripted bot 956 - 44 over 1000 rounds.
--
-- NEW: the brain now runs inside this script. no pydroid, no python file, so no waiting for answers.
--   * 15 times a second it reads where your car, the other car and the ball are (read only)
--   * the brain picks: stick direction, jump yes / no, boost yes / no
--   * this presses them with virtual fingers on the game's own stick, JUMP and BOOST buttons
--   * it doesn't change anything in the game: no speed, no physics, nothing sent by hand
-- it doesn't learn while you play. a better brain = a new version of this file.
--
-- where it plays: free play and matches where the other cars are the game's bots. if a real player is in the
-- match it lets go of everything.
--
-- how to use:
--   1. go into FREE PLAY and run this. it starts by itself. "bot" on the panel turns it on / off
--   2. if it drives at the wrong goal, tap "goal"
--   3. after a minute or two tap "copy log" and send it - it has what the bot saw and did, to compare with the copy
--      it trained in
-- tap the title bar to fold the panel, drag it to move it.

local VERSION = "v0.5"
local BRAIN            -- the trained numbers, filled in at the bottom of the file

local G = (getgenv and getgenv()) or _G
if G.SidestrikeBot and G.SidestrikeBot.unload then pcall(G.SidestrikeBot.unload) end
if G.SidestrikeMeasure and G.SidestrikeMeasure.unload then pcall(G.SidestrikeMeasure.unload) end

local function showStartError(msg)
    pcall(function() if setclipboard then setclipboard(tostring(msg)) end end)
    pcall(function()
        local g = Instance.new("ScreenGui")
        g.Name = "SidestrikeError"
        g.ResetOnSpawn = false
        g.DisplayOrder = 1000
        local ok = pcall(function() g.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
        if not (ok and g.Parent) then g.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") end
        local t = Instance.new("TextButton")
        t.Size = UDim2.new(0, 420, 0, 170)
        t.Position = UDim2.new(0.5, -210, 0, 40)
        t.BackgroundColor3 = Color3.fromRGB(140, 30, 30)
        t.TextColor3 = Color3.new(1, 1, 1)
        t.Font = Enum.Font.Code
        t.TextSize = 12
        t.TextWrapped = true
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.TextYAlignment = Enum.TextYAlignment.Top
        t.Text = "Sidestrike Bot " .. VERSION .. " didn't start. The error is copied, send it:\n\n"
            .. tostring(msg):sub(1, 700) .. "\n\n(tap to close)"
        t.Parent = g
        Instance.new("UICorner", t).CornerRadius = UDim.new(0, 8)
        t.MouseButton1Click:Connect(function() g:Destroy() end)
    end)
end

local function main()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local GuiService = game:GetService("GuiService")
    local VIM = game:GetService("VirtualInputManager")
    local LP = Players.LocalPlayer
    local pg = LP:WaitForChild("PlayerGui")

    local cfg = {
        enabled = true,
        decide = 8 / 120,        -- seconds between moves (what it trained with)
        goal = "auto",           -- "auto", "right" or "left": the goal it shoots at
        stickPx = 60,            -- how far the virtual thumb pushes (grows by itself if the stick isn't full)
    }

    local alive = true
    local conns = {}
    local function connect(sig, fn)
        local c = sig:Connect(fn)
        conns[#conns + 1] = c
        return c
    end

    -- ===== log =====
    local T0 = os.clock()
    local LOG, ROWS = {}, {}
    local function log(s)
        LOG[#LOG + 1] = string.format("%7.2f %s", os.clock() - T0, s)
        if #LOG > 500 then table.remove(LOG, 1) end
    end
    log("Sidestrike Bot " .. VERSION .. " | executor " .. tostring(identifyexecutor and identifyexecutor() or "?")
        .. " | place " .. tostring(game.PlaceId))

    local S = { status = "starting", moves = 0, mine = 0, theirs = 0, brainMs = 0, gap = 0, gapMax = 0 }

    -- short text of a table, for the log
    local function brief(v, depth)
        local t = type(v)
        if t == "string" then return '"' .. v:sub(1, 30) .. '"' end
        if t == "number" then return string.format("%.5g", v) end
        if t ~= "table" then return t == "function" and "fn" or tostring(v):sub(1, 40) end
        if depth <= 0 then return "{..}" end
        local out = {}
        for k, x in next, v do
            if #out >= 30 then out[#out + 1] = "..."; break end
            if type(x) ~= "function" then out[#out + 1] = tostring(k):sub(1, 24) .. "=" .. brief(x, depth - 1) end
        end
        table.sort(out)
        return "{" .. table.concat(out, " ") .. "}"
    end

    -- ===== finding the game's own match data (read only) =====
    local F = { worlds = {}, state = nil, lastScan = -100, scanning = false, live = nil, seen = {} }
    local function scan()
        if F.scanning or not getgc then return end
        F.scanning = true
        F.lastScan = os.clock()
        local ok, gc = pcall(getgc, true)
        if ok and type(gc) == "table" then
            local worlds, state = {}, nil
            for i = 1, #gc do
                local v = gc[i]
                if type(v) == "table" then
                    pcall(function()
                        if type(rawget(v, "cars")) == "table" and type(rawget(v, "ball")) == "table"
                            and type(rawget(v, "phys")) == "table" then
                            worlds[#worlds + 1] = v
                        end
                    end)
                elseif not state and type(v) == "function" and (not islclosure or islclosure(v)) then
                    -- ClientState.wantedFlip holds the table with your slot, your team and which way the view faces
                    local okN, n = pcall(debug.info, v, "n")
                    if okN and n == "wantedFlip" then
                        pcall(function()
                            local ups = (debug.getupvalues or getupvalues)(v)
                            for _, u in next, ups do
                                if type(u) == "table" and type(rawget(u, "settings")) == "table" then state = u end
                            end
                        end)
                    end
                end
                if i % 3000 == 0 then
                    task.wait()
                    if not alive then return end
                end
            end
            F.worlds, F.state = worlds, state or F.state
            F.seen = {}
            log(string.format("scan: %d worlds, match info %s", #worlds, F.state and "found" or "NOT found"))
        else
            log("getgc failed")
        end
        F.lastScan = os.clock()
        F.scanning = false
    end
    local function st(key)
        return F.state and rawget(F.state, key)
    end
    -- free play keeps its own object: localSim = { world, slot }
    local function localSim()
        local l = st("localSim")
        return (type(l) == "table" and type(rawget(l, "world")) == "table") and l or nil
    end
    -- the world that is running right now = its clock moves
    local function pickLive()
        local now = os.clock()
        local ls = localSim()
        local best, bestScore = nil, -1
        local list = {}
        if ls then list[1] = rawget(ls, "world") end
        for _, w in ipairs(F.worlds) do list[#list + 1] = w end
        for i, w in ipairs(list) do
            local t = tonumber(rawget(w, "t"))
            if t then
                local e = F.seen[w]
                if not e then
                    e = { t = t, moved = -100 }
                    F.seen[w] = e
                end
                if t ~= e.t then e.t, e.moved = t, now end
                if now - e.moved < 0.4 then
                    local score = 1 + ((ls and i == 1) and 100 or 0) + math.min(t, 1e6) * 1e-7
                    if score > bestScore then best, bestScore = w, score end
                end
            end
        end
        if best ~= F.live then
            F.live = best
            if best then
                log("live world: clock " .. string.format("%.1f", rawget(best, "t")) .. (ls and " (free play)" or " (match)"))
            end
        end
        return best
    end
    local function carAt(w, i)
        local c = type(rawget(w, "cars")) == "table" and w.cars[i]
        if type(c) == "table" and type(rawget(c, "body")) == "table" then return c end
        return nil
    end
    local function mySlot(w)
        local ls = localSim()
        local s = (ls and rawget(ls, "slot")) or st("mySlot")
        if s ~= nil and carAt(w, s) then return s end
        -- nothing to go by: if there's only one car it's yours
        local only, n = nil, 0
        for k in next, w.cars do only, n = k, n + 1 end
        return n == 1 and only or nil
    end
    local function rosterOf(i)
        local r = st("roster")
        if type(r) ~= "table" then return nil end
        local e = r[i]
        if e == nil then e = r[tostring(i)] end
        if type(e) == "table" then return e end
        for _, x in next, r do
            if type(x) == "table" and rawget(x, "slot") == i then return x end
        end
        return nil
    end
    local function teamOf(i)
        local e = rosterOf(i)
        local t = e and tonumber(rawget(e, "team"))
        if t == 1 or t == 2 then return t end
        return (type(i) == "number" and i % 2 == 0) and 2 or 1      -- slots 1 3 5 start on the left
    end

    -- ===== is a real player in this match? =====
    local function isPerson(e)
        -- true = a real player, false = one of the game's bots, nil = can't tell
        local bot, uid, name = nil, nil, nil
        for k, v in next, e do
            local l = string.lower(tostring(k))
            if l:find("bot", 1, true) and v then bot = true end
            if l == "ai" and v then bot = true end
            if (l == "userid" or l == "uid" or l == "id") and tonumber(v) then uid = tonumber(v) end
            if (l == "name" or l == "username" or l == "display" or l == "displayname") and type(v) == "string" then name = v end
            if typeof(v) == "Instance" and v:IsA("Player") then uid = v.UserId end
        end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and (uid == p.UserId or (name and name == p.Name)) then return true end
        end
        if bot then return false end
        if uid then return uid > 0 end
        return nil
    end
    local M = { key = nil, ok = false, why = "" }
    local function allowed(w, slot)
        if localSim() then return true, "free play" end
        local names = {}
        for i in next, w.cars do
            local e = rosterOf(i)
            if e then names[#names + 1] = tostring(i) .. tostring(rawget(e, "name") or rawget(e, "userId") or "?") end
        end
        table.sort(names)
        local key = tostring(w) .. table.concat(names, ",")
        if M.key == key then return M.ok, M.why end
        M.key = key
        local people, bots, unknown = 0, 0, 0
        for i in next, w.cars do
            local e = i ~= slot and rosterOf(i) or nil
            if e then
                local p = isPerson(e)
                if p then people = people + 1 elseif p == false then bots = bots + 1 else unknown = unknown + 1 end
            end
        end
        M.ok = people == 0 and unknown == 0 and bots > 0
        M.why = M.ok and "bot match" or (people > 0 and "real players in here - hands off" or "can't tell who's in this match - hands off")
        log(string.format("match: %d people, %d bots, %d unknown -> %s", people, bots, unknown, M.why))
        log("  my slot " .. tostring(slot) .. " | roster " .. brief(st("roster"), 3):sub(1, 1800))
        log("  session " .. brief(st("session"), 2):sub(1, 900))
        return M.ok, M.why
    end

    -- ===== the thumbs =====
    local function touchRoot()
        local h = pg:FindFirstChild("CarBallHUD")
        local c = h and h:FindFirstChild("HudCanvas")
        return c and c:FindFirstChild("TouchControls")
    end
    local function shown(d)
        local x = d
        while x and x ~= pg do
            if (x:IsA("GuiObject") and not x.Visible) or (x:IsA("LayerCollector") and not x.Enabled) then return false end
            x = x.Parent
        end
        return x == pg
    end
    -- where a tap really lands. the game only gets the part of the screen inside the notch and the top bar, so a
    -- tap sent at x,y arrives a bit further left and up. every tap of its own is watched to measure exactly how much
    local TAP = { x = 0, y = GuiService:GetGuiInset().Y, known = false, sent = {}, again = 0, nx = 0, ny = 0,
        try = 0, misses = 0, yours = -1e9, yoursN = 0 }
    local GUESS = { 34, 44, 24, 59, 0 }
    local function press(id, x, y)
        TAP.sent[#TAP.sent + 1] = { x = x, y = y, t = os.clock() }
        if #TAP.sent > 6 then table.remove(TAP.sent, 1) end
        pcall(VIM.SendTouchEvent, VIM, id, 0, x, y)
    end
    connect(UIS.InputBegan, function(input)
        if input.UserInputType ~= Enum.UserInputType.Touch then return end
        local now, best, bestD, k = os.clock(), nil, 1e9, nil
        for i, s in ipairs(TAP.sent) do
            local dx, dy = s.x - input.Position.X, s.y - input.Position.Y
            -- it can only arrive left of / above where it was sent, never by more than a notch and a top bar
            if now - s.t < 0.25 and dx > -8 and dx < 110 and dy > -8 and dy < 110 then
                local d = math.abs(dx - TAP.x) + math.abs(dy - TAP.y)
                if d < bestD then best, bestD, k = s, d, i end
            end
        end
        if not best then
            TAP.yours, TAP.yoursN = now, TAP.yoursN + 1
            return
        end
        table.remove(TAP.sent, k)
        local dx, dy = best.x - input.Position.X, best.y - input.Position.Y
        if TAP.known and math.abs(dx - TAP.x) < 1.5 and math.abs(dy - TAP.y) < 1.5 then
            TAP.again = 0
            return
        end
        -- the first one counts straight away, after that a change has to show up three times in a row
        if math.abs(dx - TAP.nx) < 1.5 and math.abs(dy - TAP.ny) < 1.5 then TAP.again = TAP.again + 1 else TAP.again = 1 end
        TAP.nx, TAP.ny = dx, dy
        if not TAP.known or TAP.again >= 3 then
            TAP.x, TAP.y, TAP.known, TAP.again = dx, dy, true, 0
            log(string.format("taps land %.0f px left and %.0f px up of where they're sent - aiming for that", dx, dy))
        end
    end)
    local ID = { stick = 9401, Jump = 9402, Boost = 9403 }
    local HELD = {}
    local function hold(name, on)
        if on and not HELD[name] then
            local root = touchRoot()
            local b = root and root:FindFirstChild(name)
            if not b then return end
            local p, s = b.AbsolutePosition, b.AbsoluteSize
            local x, y = p.X + s.X / 2, p.Y + s.Y / 2
            HELD[name] = { x = x + TAP.x, y = y + TAP.y, at = os.clock() }
            if not TAP["said" .. name] then
                TAP["said" .. name] = true
                log(string.format("%s button: middle %.0f,%.0f size %.0f, tapping %.0f,%.0f", name, x, y, s.X, HELD[name].x, HELD[name].y))
            end
            press(ID[name], HELD[name].x, HELD[name].y)
        elseif not on and HELD[name] then
            local h = HELD[name]
            HELD[name] = nil
            pcall(VIM.SendTouchEvent, VIM, ID[name], 2, h.x, h.y)
        end
    end
    local STICK = { on = false, cx = 0, cy = 0, x = 0, y = 0, wx = 0, wy = 0, at = 0 }
    local function stickHome()
        -- the stick's own frame if there is one, otherwise the spot where you put your thumb in the recon
        local root = touchRoot()
        local best = nil
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("GuiObject") and d.AbsoluteSize.X > 40 and d.AbsoluteSize.X < 260 then
                    local l = string.lower(d.Name)
                    if (l:find("joy", 1, true) or l:find("stick", 1, true) or l:find("thumb", 1, true))
                        and (not best or d.AbsoluteSize.X > best.AbsoluteSize.X) then best = d end
                end
            end
        end
        if best and shown(best) then
            local p, s = best.AbsolutePosition, best.AbsoluteSize
            return p.X + s.X / 2 + TAP.x, p.Y + s.Y / 2 + TAP.y, best.Name
        end
        local v = workspace.CurrentCamera.ViewportSize
        return v.X * 0.16 + TAP.x, v.Y * 0.62 + TAP.y * 0.4, "left side of the screen"
    end
    -- left / right on screen can be the other way round in the game (it can flip the view so you always attack
    -- one side). it checks what the game made of the stick and turns it round if needed
    local VIEW = { base = nil, fix = 1, bad = 0, n = 0, reach = 1, wrong = 0, dead = 0 }
    local function viewSign()
        local v = tonumber(st("viewFlip"))
        local s = (v and v < 0) and -1 or 1
        if VIEW.base ~= s then VIEW.base, VIEW.bad = s, 0 end
        return s * VIEW.fix
    end
    local function moveStick(wx, wy)
        if not STICK.on then
            if wx == 0 and wy == 0 then return end
            local name
            STICK.cx, STICK.cy, name = stickHome()
            STICK.on = true
            if STICK.name ~= name then
                STICK.name = name
                log(string.format("stick: %s at %.0f,%.0f", name, STICK.cx, STICK.cy))
            end
            press(ID.stick, STICK.cx, STICK.cy)
        end
        local x = STICK.cx + wx * viewSign() * cfg.stickPx
        local y = STICK.cy - wy * cfg.stickPx
        if x ~= STICK.x or y ~= STICK.y then
            STICK.x, STICK.y = x, y
            pcall(VIM.SendTouchEvent, VIM, ID.stick, 1, x, y)
        end
        if wx ~= STICK.wx or wy ~= STICK.wy then STICK.wx, STICK.wy, STICK.at = wx, wy, os.clock() end
    end
    local function releaseAll()
        hold("Jump", false)
        hold("Boost", false)
        if STICK.on then
            STICK.on = false
            pcall(VIM.SendTouchEvent, VIM, ID.stick, 2, STICK.x, STICK.y)
        end
        STICK.wx, STICK.wy, STICK.x, STICK.y = 0, 0, 0, 0
    end
    -- did the presses arrive? (reads what the game stored as your input)
    local GOT = { j = 0, jn = 0, b = 0, bn = 0 }
    local function checkInputs(car)
        local now = os.clock()
        if STICK.on and now - STICK.at > 0.05 and (STICK.wx ~= 0 or STICK.wy ~= 0) then
            local gx, gy = tonumber(rawget(car, "sx")) or 0, tonumber(rawget(car, "sy")) or 0
            local len = math.sqrt(gx * gx + gy * gy)
            VIEW.n = VIEW.n + 1
            VIEW.reach = VIEW.reach + 0.05 * (len - VIEW.reach)
            if len < 0.2 then VIEW.dead = VIEW.dead + 1 end
            if VIEW.n % 40 == 0 and VIEW.reach > 0.2 and VIEW.reach < 0.9 and cfg.stickPx < 120 then
                cfg.stickPx = cfg.stickPx + 12
                log(string.format("stick only reaches %.2f - pushing further (%d px)", VIEW.reach, cfg.stickPx))
            end
            -- (your own thumb on the stick looks the same as a swapped view, so that never counts)
            if math.abs(STICK.wx) > 0.5 and math.abs(gx) > 0.3 and now - TAP.yours > 3 then
                if gx * STICK.wx < 0 then
                    VIEW.bad, VIEW.wrong = VIEW.bad + 1, VIEW.wrong + 1
                    if VIEW.bad >= 12 then
                        VIEW.fix, VIEW.bad = -VIEW.fix, 0
                        log("left and right are swapped in this view - turned round")
                    end
                else
                    VIEW.bad = 0
                end
            end
        end
        local hit, miss = false, false
        if HELD.Jump and now - HELD.Jump.at > 0.04 then
            GOT.jn = GOT.jn + 1
            if rawget(car, "jumpHeld") then GOT.j, hit = GOT.j + 1, true else miss = true end
        end
        if HELD.Boost and now - HELD.Boost.at > 0.04 then
            GOT.bn = GOT.bn + 1
            if rawget(car, "boostHeld") then GOT.b, hit = GOT.b + 1, true else miss = true end
        end
        -- buttons keep missing and the taps couldn't be measured: try the usual notch sizes one after the other
        if hit then TAP.misses = 0 elseif miss then TAP.misses = TAP.misses + 1 end
        if not TAP.known and TAP.misses >= 10 then
            TAP.misses, TAP.try = 0, TAP.try % #GUESS + 1
            TAP.x = GUESS[TAP.try]
            log(string.format("jump / boost don't register - trying taps %d px further right", TAP.x))
        end
    end
    local function pct(a, n) return n > 0 and string.format("%d%%", math.floor(a / n * 100 + 0.5)) or "-" end
    local function inputsLine()
        return string.format("presses that arrived: stick %s (reach %.2f), jump %s, boost %s%s", pct(VIEW.n - VIEW.dead, VIEW.n),
            VIEW.reach, pct(GOT.j, GOT.jn), pct(GOT.b, GOT.bn),
            TAP.yoursN > 0 and " | your own taps: " .. TAP.yoursN or "")
    end

    -- ===== what the brain gets =====
    local function r4(v) return math.floor((tonumber(v) or 0) * 10000 + 0.5) / 10000 end
    local function carNumbers(c)
        local b = c.body
        local on = c.grounded or c.partial
        local tJ, tW, tD = tonumber(c.tJump) or -1e9, tonumber(c.tWheel) or -1e9, tonumber(c.tDodge) or -1e9
        -- is there still a jump / flip left?
        local can = true
        if not on then
            local used = -1e9
            if tD > tW then used = tD end
            if tJ > tW + 0.1 then used = math.max(used, tJ) end
            if used > -1e8 and (tonumber(c.tBallReset) or -1e9) < used then can = false end
        end
        return { r4(b.x), r4(b.y), r4(b.vx), r4(b.vy), r4(b.angle), r4(b.w), (tonumber(c.fs) or 1) < 0 and -1 or 1,
            (tonumber(c.us) or 1) < 0 and -1 or 1, r4(c.boost), c.grounded and 1 or 0, c.partial and 1 or 0, can and 1 or 0,
            c.flipping and 1 or 0, math.max(tJ, -1e6), math.max(tW, -1e6), math.max(tD, -1e6) }
    end
    local function opponent(w, slot)
        if localSim() then return nil end
        local mine, bx, by = teamOf(slot), w.ball.x, w.ball.y
        local best, bestD = nil, math.huge
        for i in next, w.cars do
            local c = i ~= slot and rosterOf(i) and teamOf(i) ~= mine and carAt(w, i) or nil
            if c and c.body.active ~= false then
                local dx, dy = c.body.x - bx, c.body.y - by
                local d = dx * dx + dy * dy
                if d < bestD then best, bestD = c, d end
            end
        end
        return best
    end
    local function shootSide(slot)
        if cfg.goal == "right" then return 1 end
        if cfg.goal == "left" then return -1 end
        local t = tonumber(st("myTeam"))
        if localSim() or (t ~= 1 and t ~= 2) then t = teamOf(slot) end
        return t == 2 and -1 or 1
    end

    -- goals, counted from the ball crossing the line
    local GOAL = { inside = false }
    local function watchGoals(w, side)
        local x, y = w.ball.x, w.ball.y
        if math.abs(x) > 25.7 and y > 7.1 and y < 18.6 then
            if not GOAL.inside then
                GOAL.inside = true
                if (x > 0) == (side > 0) then S.mine = S.mine + 1 else S.theirs = S.theirs + 1 end
                log(string.format("GOAL %s | %d - %d", (x > 0) == (side > 0) and "for you" or "against you", S.mine, S.theirs))
            end
        elseif math.abs(x) < 20 then
            GOAL.inside = false
        end
    end

    -- ===== the brain =====
    -- 68 numbers in, two layers of 128, 13 scores out (9 stick directions, jump no / yes, boost no / yes)
    local NOBS, HID = 68, 128
    local NET = {}
    do
        -- the numbers are stored as base64 text, 2 bytes each (half floats)
        local map = {}
        local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        for i = 1, 64 do map[abc:byte(i)] = i - 1 end
        local bytes, acc, bits = {}, 0, 0
        for p = 1, #BRAIN do
            local v = map[BRAIN:byte(p)]
            if v then
                acc, bits = acc * 64 + v, bits + 6
                if bits >= 8 then
                    bits = bits - 8
                    local d = 2 ^ bits
                    local top = math.floor(acc / d)
                    bytes[#bytes + 1] = top
                    acc = acc - top * d
                end
            end
        end
        local pos = 0
        local function nextNumber()
            local lo, hi = bytes[pos + 1], bytes[pos + 2]
            pos = pos + 2
            local sign = 1
            if hi >= 128 then sign, hi = -1, hi - 128 end
            local e = math.floor(hi / 4)
            local f = (hi - e * 4) * 256 + lo
            if e == 0 then return sign * f * 2 ^ -24 end
            return sign * (1 + f / 1024) * 2 ^ (e - 15)
        end
        local function layer(rows, cols)
            local w = {}
            for i = 1, rows do
                local r = {}
                for k = 1, cols do r[k] = nextNumber() end
                w[i] = r
            end
            local bias = {}
            for k = 1, cols do bias[k] = nextNumber() end
            return w, bias
        end
        NET.w1, NET.b1 = layer(NOBS, HID)
        NET.w2, NET.b2 = layer(HID, HID)
        NET.w3, NET.b3 = layer(HID, 16)
        if #bytes ~= pos then error("the brain at the bottom of the file is cut off or damaged - load the whole file") end
    end
    local function through(x, w, bias, cols, last)
        local out = {}
        for k = 1, cols do out[k] = bias[k] end
        for i = 1, #x do
            local v = x[i]
            if v ~= 0 then
                local r = w[i]
                for k = 1, cols do out[k] = out[k] + v * r[k] end
            end
        end
        if not last then
            for k = 1, cols do if out[k] < 0 then out[k] = 0 end end
        end
        return out
    end
    local function think(x)
        return through(through(through(x, NET.w1, NET.b1, HID), NET.w2, NET.b2, HID), NET.w3, NET.b3, 13, true)
    end
    -- draws one of the choices, better ones more often (that's also how it played while training)
    local function draw(scores, from, to)
        local top = -math.huge
        for i = from, to do top = math.max(top, scores[i]) end
        local sum, p = 0, {}
        for i = from, to do
            p[i] = math.exp(scores[i] - top)
            sum = sum + p[i]
        end
        local r = math.random() * sum
        for i = from, to do
            r = r - p[i]
            if r < 0 then return i - from end
        end
        return to - from
    end

    local DIAG = 0.70711
    local WAYS = { [0] = { 0, 0 }, { 1, 0 }, { DIAG, DIAG }, { 0, 1 }, { -DIAG, DIAG }, { -1, 0 }, { -DIAG, -DIAG }, { 0, -1 }, { DIAG, -DIAG } }
    local MIRROR = { [0] = 0, 5, 4, 3, 2, 1, 8, 7, 6 }       -- the same choices with left and right swapped
    local PREV = { s = 0, j = 0, b = 0, at = 0 }
    local function lim(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end

    -- where the ball is heading: simple bounces off floor, roof and walls, 1.5 seconds
    local function lookAhead(x, y, vx, vy)
        local h, out = 1 / 30, {}
        for i = 1, 45 do
            vy = vy - 8.829 * h
            local v = math.sqrt(vx * vx + vy * vy)
            if v > 13.8 then
                local q = (v - 7.333 * h) / v
                vx, vy = vx * q, vy * q
            end
            x, y = x + vx * h, y + vy * h
            if y < 1.51 then
                y = 1.51
                if vy < 0 then
                    vy, vx = -0.7 * vy, vx * 0.93
                    if vy < 0.8 then vy = 0 end
                end
            end
            if y > 25.37 then
                y = 25.37
                if vy > 0 then vy = -0.7 * vy end
            end
            if math.abs(x) > 24.09 and not (y > 9 and y < 16.6) then
                local s = x > 0 and 1 or -1
                x = s * 24.09
                if vx * s > 0 then vx = -0.7 * vx end
            end
            if math.abs(x) > 28 then x, vx, vy = (x > 0 and 28 or -28), 0, 0 end
            if i == 8 or i == 16 or i == 28 or i == 45 then
                out[#out + 1] = x
                out[#out + 1] = y
            end
        end
        return out
    end
    -- what the brain sees. everything is flipped so it always attacks to the right
    local function see(side, t, me, op, ball)
        local m, o = side, {}
        local function add(v) o[#o + 1] = v end
        local bx, by, bvx, bvy = ball[1] * m, ball[2], ball[3] * m, ball[4]
        for _, c in ipairs({ me, op }) do
            local cs, sn = math.cos(c[5]), math.sin(c[5])
            local nx, ny, rx, ry = cs * c[7] * m, sn * c[7], -sn * c[8] * m, cs * c[8]
            local x, y, vx, vy = c[1] * m, c[2], c[3] * m, c[4]
            add(x / 26); add(y / 14 - 1); add(vx / 20); add(vy / 20)
            add(nx); add(ny); add(rx); add(ry); add(c[6] * m / 8)
            add(lim(c[9] / 100, 0, 1))
            add((c[10] == 1 or c[11] == 1) and 1 or 0); add(c[12]); add(c[13])
            add(lim((t - c[14]) / 0.25, 0, 1)); add(lim(t - c[15], 0, 1)); add(lim(t - c[16], 0, 1))
            local dx, dy = bx - x, by - y
            add(dx / 20); add(dy / 14); add((bvx - vx) / 25); add((bvy - vy) / 25); add(math.sqrt(dx * dx + dy * dy) / 15)
            add(lim((dx * nx + dy * ny) / 6, -1, 1)); add(lim((dx * rx + dy * ry) / 6, -1, 1))
        end
        add(bx / 26); add(by / 14 - 1); add(bvx / 20); add(bvy / 20); add(ball[5] * m / 8)
        local gy = 12.8 - by
        for _, gx in ipairs({ 26 - bx, -26 - bx }) do
            local g = math.sqrt(gx * gx + gy * gy) + 1e-3
            add(gx / g); add(gy / g)
        end
        local p = lookAhead(bx, by, bvx, bvy)
        for k = 1, 7, 2 do
            add((p[k] - me[1] * m) / 20)
            add((p[k + 1] - me[2]) / 14)
        end
        -- and what it's pressing right now
        add(WAYS[PREV.s][1] * m); add(WAYS[PREV.s][2]); add(PREV.j); add(PREV.b)
        add((me[1] * m - bx) / 20)
        return o
    end
    -- nobody on the other side (free play): pretend a car is parked in front of the other goal. it practised that too
    local function parkedCar(side, t)
        return { 20 * side, 0.496, 0, 0, 0, 0, -side, 1, 50, 1, 0, 1, 0, -1e6, t, -1e6 }
    end
    local function decide(side, t, me, op, ball)
        local out = think(see(side, t, me, op or parkedCar(side, t), ball))
        local s, j, b = draw(out, 1, 9), draw(out, 10, 11), draw(out, 12, 13)
        if side < 0 then s = MIRROR[s] end
        PREV.s, PREV.j, PREV.b = s, j, b
        return WAYS[s][1], WAYS[s][2], j, b
    end

    -- ===== playing =====
    local P = { at = 0, playing = false, last = 0 }
    local function short(l)
        local out = {}
        for i, v in ipairs(l) do out[i] = string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "") end
        return table.concat(out, ",")
    end
    local function tick()
        local now = os.clock()
        local w = pickLive()
        if not cfg.enabled then
            P.playing = false
            releaseAll()
            S.status = "off"
            return
        end
        if not w then
            P.playing = false
            releaseAll()
            S.status = F.scanning and "looking for the match..." or "no match running - go into FREE PLAY"
            if not F.scanning and now - F.lastScan > 5 then task.spawn(scan) end
            return
        end
        local slot = mySlot(w)
        local car = slot ~= nil and carAt(w, slot) or nil
        if not car then
            P.playing = false
            releaseAll()
            S.status = "can't tell which car is yours"
            if not F.state and not F.scanning and now - F.lastScan > 8 then task.spawn(scan) end
            return
        end
        local side = shootSide(slot)
        watchGoals(w, side)
        local ok, why = allowed(w, slot)
        local root = touchRoot()
        if ok and not (root and shown(root)) then ok, why = false, "the touch buttons aren't on screen" end
        if not ok then
            P.playing = false
            releaseAll()
            S.status = why
            return
        end
        P.playing = true
        S.status = string.format("%s | shooting %s | %d - %d", why, side > 0 and "right" or "left", S.mine, S.theirs)
        if now < P.at then return end
        P.at = math.max(P.at + cfg.decide, now - cfg.decide * 0.5)
        checkInputs(car)
        local gap = now - P.last
        P.last = now
        if gap > 1 then
            PREV.s, PREV.j, PREV.b = 0, 0, 0
        else
            S.gap = S.gap + 0.05 * (gap * 1000 - S.gap)
            S.gapMax = math.max(S.gapMax * 0.995, gap * 1000)
        end
        local b = w.ball
        local op = opponent(w, slot)
        local me = carNumbers(car)
        local ball = { r4(b.x), r4(b.y), r4(b.vx), r4(b.vy), r4(b.w) }
        local his = op and carNumbers(op) or nil
        local t = tonumber(rawget(w, "t")) or 0
        local x, y, j, bo = decide(side, t, me, his, ball)
        local ms = (os.clock() - now) * 1000
        S.brainMs = S.brainMs + 0.05 * (ms - S.brainMs)
        S.moves = S.moves + 1
        moveStick(x, y)
        hold("Jump", j == 1)
        hold("Boost", bo == 1)
        ROWS[#ROWS + 1] = string.format("%.3f|%s|%s|%s|%g,%g%s%s|%.2f,%.2f%s%s", t,
            short({ me[1], me[2], me[3], me[4], me[5], me[6], me[7], me[8], me[9], me[10], me[11], me[12] }),
            short(ball), his and short({ his[1], his[2], his[3], his[4] }) or "", x, y, j == 1 and " J" or "", bo == 1 and " B" or "",
            tonumber(rawget(car, "sx")) or 0, tonumber(rawget(car, "sy")) or 0, rawget(car, "jumpHeld") and " J" or "",
            rawget(car, "boostHeld") and " B" or "")
        if #ROWS > 1500 then table.remove(ROWS, 1) end
    end
    if not getgc then
        S.status = "this executor has no getgc"
        log(S.status)
    else
        task.spawn(scan)
        connect(RunService.Heartbeat, function()
            if not alive then return end
            local ok, err = pcall(tick)
            if not ok and S.bug ~= err then
                S.bug = err
                S.status = "error - copy the log"
                log("ERROR " .. tostring(err))
                releaseAll()
            end
        end)
    end

    -- ===== panel =====
    local sg = Instance.new("ScreenGui")
    sg.Name = "SidestrikeBotGUI"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 999
    do
        local okH, hui = pcall(function() return gethui and gethui() end)
        local okP = okH and hui and pcall(function() sg.Parent = hui end)
        if not (okP and sg.Parent) then sg.Parent = pg end
    end
    local W, HGT = 214, 126
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, W, 0, HGT)
    frame.Position = UDim2.new(0.5, -W / 2, 0, 30)
    frame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
    frame.BackgroundTransparency = 0.15
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.ClipsDescendants = true
    frame.Parent = sg
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 20)
    title.BackgroundColor3 = Color3.fromRGB(44, 48, 60)
    title.BorderSizePixel = 0
    title.Text = "Sidestrike Bot " .. VERSION
    title.TextColor3 = Color3.fromRGB(235, 235, 240)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 11
    title.Active = true
    title.Parent = frame
    Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)
    do
        local dragging, startIn, startPos, moved, folded = false, nil, nil, 0, false
        title.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging, startIn, startPos, moved = true, input.Position, frame.Position, 0
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End and dragging then
                        dragging = false
                        if moved < 6 then
                            folded = not folded
                            frame.Size = UDim2.new(0, W, 0, folded and 20 or HGT)
                        end
                    end
                end)
            end
        end)
        connect(UIS.InputChanged, function(input)
            -- only a finger that is near the bar drags it (the bot's own virtual thumb moves too)
            if dragging and input.UserInputType == Enum.UserInputType.Touch or dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
                local d = input.Position - startIn
                if math.abs(d.X) + math.abs(d.Y) - moved < 80 then
                    moved = math.max(moved, math.abs(d.X) + math.abs(d.Y))
                    frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
                end
            end
        end)
    end
    local function line(y, h, color)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -10, 0, h)
        l.Position = UDim2.new(0, 5, 0, y)
        l.BackgroundTransparency = 1
        l.TextColor3 = color
        l.Font = Enum.Font.Gotham
        l.TextSize = 10
        l.TextWrapped = true
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextYAlignment = Enum.TextYAlignment.Top
        l.Text = ""
        l.Parent = frame
        return l
    end
    local lStatus = line(23, 24, Color3.fromRGB(255, 255, 255))
    local lBrain = line(48, 12, Color3.fromRGB(150, 210, 255))
    local lIn = line(61, 24, Color3.fromRGB(190, 190, 200))
    local unload
    local function chip(i, text, fn)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.25, -4, 0, 26)
        b.Position = UDim2.new((i - 1) * 0.25, 2, 0, 94)
        b.BackgroundColor3 = Color3.fromRGB(52, 56, 70)
        b.BorderSizePixel = 0
        b.TextColor3 = Color3.fromRGB(235, 235, 240)
        b.Font = Enum.Font.GothamMedium
        b.TextSize = 10
        b.TextWrapped = true
        b.Text = text()
        b.Parent = frame
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function()
            local ok, err = pcall(fn, b)
            if not ok then log("button error: " .. tostring(err)) end
            b.Text = text()
        end)
    end
    chip(1, function() return cfg.enabled and "bot: ON" or "bot: off" end, function()
        cfg.enabled = not cfg.enabled
        if not cfg.enabled then releaseAll() end
        log("bot " .. (cfg.enabled and "on" or "off"))
    end)
    chip(2, function() return "goal: " .. cfg.goal end, function()
        cfg.goal = cfg.goal == "auto" and "right" or (cfg.goal == "right" and "left" or "auto")
        log("shoots at: " .. cfg.goal)
    end)
    chip(3, function() return "copy log" end, function(b)
        local head = table.concat(LOG, "\n") .. "\n" .. string.format("moves %d | brain %.1f ms, a move every %.0f ms (worst %.0f) | %d - %d",
            S.moves, S.brainMs, S.gap, S.gapMax, S.mine, S.theirs) .. "\n" .. inputsLine()
            .. "\n===== MOVES ===== clock | you x,y,vx,vy,angle,spin,facing,roofside,boost,ground,partial,canjump | ball x,y,vx,vy,spin | other car | pressed now | what the game had as input just before\n"
        local size, from = #head, #ROWS + 1
        while from > 1 and size + #ROWS[from - 1] + 1 < 190000 do
            from = from - 1
            size = size + #ROWS[from] + 1
        end
        local text = head .. table.concat(ROWS, "\n", from, #ROWS)
        local okC = pcall(function() setclipboard(text) end)
        local okW = writefile and pcall(writefile, "SidestrikeBot_log.txt", text)
        b.Text = (okC or okW) and "copied" or "can't copy"
        task.wait(0.8)
    end)
    chip(4, function() return "unload" end, function() unload() end)
    task.spawn(function()
        while alive do
            pcall(function()
                lStatus.Text = S.status
                lBrain.Text = string.format("brain: %d moves | %.1f ms each | one every %.0f ms", S.moves, S.brainMs, S.gap)
                lIn.Text = VIEW.n > 0 and inputsLine() or ""
            end)
            task.wait(0.25)
        end
    end)

    unload = function()
        if not alive then return end
        alive = false
        pcall(releaseAll)
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        pcall(function() sg:Destroy() end)
        if G.SidestrikeBot and G.SidestrikeBot.unload == unload then G.SidestrikeBot = nil end
    end
    G.SidestrikeBot = { unload = unload, cfg = cfg, log = LOG }
    log("ready")
    G.SidestrikeBot.test = { see = see, think = think, prev = PREV }
end

-- the trained network (not code, just its numbers)
BRAIN = [[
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
LkY07R6BKsYtC7MjNq+vkjKCsds3CLG8sC0tNDiCL28wwioqsgWuFzT6ubqkvzgGLqcwfDcwubUxtLUXsdMxXaNcq1Iufbv3Lz4twS1NMg+sOD
MjrZM1VDJCMhwwGLfMNiExDqXKMM4z4q9VsAwePLHfsWuxZjWDMos3Aa4ILSC2OC5RJxe046aBMRA0CC6JLjw0aTQSNmoxiDL3MnUxgjByMH8e
mzDbNk+4lzFpLY6sIbbUsoG1K6omLvUwsh11MqQ1LCxAuLCpFbbQLGAwljQ8Ll04frG+CqQwRSxrLeM1OCwKsbKwZK+cNASw5DGTt0CvfjGTsu
UzUjTpuEIj6qM+uYW2Qy8MsT81V7RYKKAsz7Hps5ssBzQCNEytETAyNegpqLPMrmSwh7ZpND413LQYNU0gBTRAtKev8a1gNgSyx68fOZU0rrD2
si8wKrRaOFk2FTcnLmek4DElsWYwiizVtHc2ZrX7NoKwtjI1rj22ljBYMIk1ArQmJBkjyTQHuGcsOTnnNDsvFSQjL1upjbVKro4tKDRvpM02QK
5iqmI0Lbe0rz23Ey9gJPMwe7U+s1i0dy2Qq2QurbdRNbcwm7Ikscg3gbjsKVGykLp6sdSuCy8DuTqrabJNtCix3LDJrFYwMC62qik0nbZRr/Gt
QbjDonC3ZC9wNbI2SqyLuLK4m7ZSMoGtFqlPNHoty6nvtRMyyLLLuUCwJrVjK9+4xLA4Nzw4/6spIAckGjYmMvAxlDVbMYQwiYrGtZ+5MbkltE
QpIa7dsRUxIrcBNJItILNzLKCxyDL8OOit8a7ptpW1SDCMuvutR7QXMQCz7qvlsyUs8zp5MEM0YLVXo8G1oDL1rNEsyKAFOBevSqwwMcQwT6oK
sX428SjktUsqtqrhNzc0YTVxrkY0tDFFL20xt6z3LwO2Civqq1wzerD1LZIt6a5AsZu1t7Y9tOqtCrX3suw1rLhdtAGsuh+BrzY3dTRaoKS64K
5TOFg5ay03ufOwyii8t1swQrjWKh0vjzS/NoY1gy2sLbG3OTJqLAqwjy9otLawozLutf+00DYiMgE1GLODMpW3ybqguAEpM7XFqwmyEa06uVQz
CbvvuAktt7hmMDc2CywYtLcw7CraL6AwmrAhsgK3ejKMuAk1yrEOsrs8ujCuNIo1Szd3sOGwgTk2uLqs2zCrJs6rVzjMNr+1WKnhMJm5WbQyuU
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
pbDKry+uHSyfp5gnf7HuIAk0ozaiJeYzErFBq8UV0qYsK4wgwymlqTwvl63GNuSxOzPqtnAqry6/L/yymKnRramyTDL6Me6xDKyAL1y4Maqlrl
Axdi8NKJw1B7DRJI+zNa/6LswxTjB3s9WunK1LNWMwujWvsJ+yCythsN6igaQaMYYw4TP4MJO0+qy1LNmyLyS+LwCx661aq8MvejBJLn+zSClu
MfwuvKQjL7AbOS2atHkxM69zs/coVzCYsc80WjJJrdWuJDL/KSWUZTJZJJgwXrbJMpiqcq8LLN8tSq64K2K0pzQaLGQlIzTWL7QliasorNU0sz
JDJsGbFaKJLtWnpbSuMK4osrKaoqCsNraAtIQ0sTDeMF+0XizhJQcwLCgFMvalgi3zqvQw2a2qM5emzaiftN+QaTNuME6w0jMWMg4v0jITsxY1
uC/XsyImXSxCnK4yiai7tOexACWMsk+pmC1lMzYfUSKjJ5OqrDI9JbS3qCvksXYtbqBWNF6mrbQ/Mm4zf7JzMiizoDCjr6muditfi84r4yotqS
i1haxzIOewdK+wtbIhvbLWqCO2mCuzLIgv/y2xLkswfbLYmTawGzI7MaEsDa1tLO21jjVKsv40zylppZUpfDRCJA+1Yi4rLR8uKzWbscexBbC8
se2rHC+nIhmoVSx9pmKunyhlsgkyULVbK2SvFC27MWSqW6znrzmrLjAOr3WlVqzjrqqoASqTtAYqGzUWsWOyRa9gMFy0w7EfMpoyvLFfohE1Li
34rugwTSuXqYUntDEdMsexyLG1NxQ0DLHbsvsyz7G1pkUojC1GrJOeoDU/s1uqbi2hM8AuPKtULh6vG6xmsB62hzB+tKkwDKupMHuzCaZNpAQp
lywulWyeeDIxqcYxAyi3qDuy/ySpsjMy2CtqsMMjCCvfsXM04q7JKWsyErCesE8yJpzoJe4yaTN1Maiy7zRloYaxQCZ/MQkrQy2JMX80yyR5qu
IieK5OFD2wVSrCr0Usc7K1tD63pjVjrLCvLrD3r1oLSiw4nq2tlaltNraxCrGBLkWtQJ7yLIWby51sMfSzmaFaswcoKrXZIfswPau7tQmlYC0P
sIoydKxWrK4y0bD0LCWpxK+Gqao0Z6SeqE+xBrGRI7MkRTAmLRQtPzEMrC+x660xMFQpN67Wpia0wjPoML2qq64NrKupcSl0LEiw4LEznRwsnC
jDLNawVy3wLk+sLjPUNBusaDDBMLYvvKkdp38vNzBqtY+uVrjPqhe2g7EPsL+l6iletnuqHLlbrvIz6zGkM2ouWjOustSxfjXktN+34C1yMHg0
27KWtW6ttLZruMqmYLSQKS0xoLN3Ndgyjry6rXmsDqMLM8QiEbZzuNswo7BRM7KymzRksiC0QC8+p/Wj5C2MHhuwSh1gNPkw5SRfNN6shi/Vss
0yYaQzt5Uzj7TWLTetxDJvrpos4TIrNJMkFjI/rIA1w7OtqO43MbHJsskt6Si5sSQxQDdFqFkwvTSjLu8wMTHbsZyvYq1/pY0qUK6oHp40tCGZ
MsYcSjBBsPMsmq9bsM+qqzQ8M9ayyTN0sR61ZLKSpGgccbYksuO3tbOpL1k197JKsJw0L6rWsUYt6rVBLKSvQqwSr34wI5y+NI81trDKNOixSS
8YMLw0brSkLBoo3Cwzrcq1ga9LssswfzS3qaAzLDaBtKK4Py4VLfUytCwnMT+wfq3wso+v26maJ/+y/6mstZWwDjBqshslAq0euBsxwzGQtX4m
V7QYtA0kJTfQKfusvLQPMS42Ril/pzwycSqLrXYxg6y8tNUwvKgrLjEnJzHVrQKxIK+LJJKuqCHUtq2p5iv3sNiqj7TWJRWxcarFuK2yojeLKI
M0R6xpMOCxxbg0MIEyDSpjtYwvADDrLAkxirB1oliuxjPqsnipy60sqY0wWjBws8W0xDFRMUGws7T0sL0xWDIStHyshiW4qQ+x6TC8sAItg7Qb
uHCtdi/8tQwtBajMrvmtO7GcsoExE7SQtt8qELKkLjQwnTSXsWEyPjBJsPMoOiu7NN8nMaEQKG6Y6LH1qZex+SoQuYwxG7FEGLGtXrDUMwGrEb
GqsD6u07BLpECkZTORt+Wu8DHJtM+3tSYQr1K0OjMZsmizhBj7NWskDCo9IKQsFC0Mq+QrcCVlttSmk6sMqXouVTVbqbQtjbAzMRsyTzDzqmuz
yCWLMdQg/LGiqN+srTE3HVimFKq6LViuS7UKsC0ZKCb/LASnvrAbK5sqtyJjtPmtdK1BMqSskjPbKX4zHi0ZsqQgA7A7q4O3I7zjNA0z9LIJqE
adU7krsWMmEjg7sBqyAao2NakvGSzfMYew0LJDNSazi61Wr5s0EzK5sO+2NbCMMEGzDqz9qYcrETfgLdixFy4EJretUKeBLvUwaDABNJGs0y8V
MBq0hq3qJ0eqSq2uMke4WzevtU6swrEOK8g067RUMCcrf7HnKm6yuLQNNuAwliRztd80Z6wjOH8oeTiXstMx2DW/MCCsvTDYLsaoz6MTNNOvcy
63NM4xR68FtH21PzA6JlewGy0oJn4n/bK1tYo0Ia7QLLW1hqwQMP6urbS5tvkwFyzHtXQy+LPItt8yH6SSE4SlKjdcMx8sQq7JHWW2zy6Psuey
qrGFqXOtubEeNqwpmzadM14zB7TNLr8Z4TFNMoI0XTGCsBocVDFcL8wwAKAVmfEuBi+eMxMpIjSnsK4zOy1gLRY0YbBdtRMxyrC6sCS0PDSwK0
MsRi+WteMzdDV0qrUnm6eILGMwQy3ALuutKTN2qj8sqDMJLUo1dbLnK38sZi4dNVSlLzWaspssFa90GMitNjKHJk4wIK72NN6zfbDBJSuwCDEc
rGqt6TQSrfQp5KzqrtwegLT5she0r7BANGI3iS6iNGGsCbRINsyoTLPbsCg1cTMmrDAwl6zkMgaymyttNRa21rWUsHkxHS3KNJGxVDblKS+uoz
NwqFczLLCZtAqvXygZrr8xArbXreEpqDVzKN4vCrPxtOkzWSUiK62pajCxOc0us68rNbgtwrMYMJszrrZgIG2xAa3DLqKwibAZLryunDQAMGOw
ybDJt66uuqjhMSovECXNs/0wu7bitlSarTSlrSg0Nii/rZqsrTFEr4WsirTnKLax4ytZK5chYzVzJaywP7NouKe2Dq7eqgWxrqqSr28w8zJNsB
E1D6znsxGz9K9Oqy0r/LRasVK0zTVssvi0XTC9rWiv97E3Nhcx3apDNl2zByzjsRKwgixuMrM0fjFCMRWx6qSoLFoxWzM8LEiyrzQpqkYtMa3j
oTAx0KnZsWsxW7Ggrj+xg7QasYspwLJuq50naLN1tC+w/zH1spkxWygTsxmjA6putXIOrzIVMZgsqy6uMmE0a7LvLsEqt7ItqtSz4TNUqwq0kr
GHsd0wXB4Ir7QvES8kMQkvJLFErzuyty8QqH0w3jS1mnIwR7QOoZeyFzgFJyQyyKOwMHYtgCmBNVCsx6k2qyUvyjPrsj4siTDzNTwpoa17pKqp
wTTPKEA05i91pT4yMS3TsHAqL6WNNJWrMLI+Nbip5q8mJ1s0VrIPNiuxOzFfNOGlZ7BgMW6ytK4IL80y8jBUrMixRrGaqVixIbApsUksUyz/rn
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
GeXiwqNEMw+TXmsN80yit5qYiyk6tSLbupDqhGLsKoxChSsp20VLBfNXuwETTvNQyv+bSjMZAwQCWNMioneCzcrPiyOa4Gn3MnTS5QsSEogDEi
L++w/KZgtK4tqLG/KOQrV6eDJCSyTDSqsGutlzHKqpMqGTh4rvmxDDRWrdai7bJWsyIupSpMrdSwH6/zMnKwCqRfr3YwdaySLiy4O7VuJWAZ1T
HYKhQvEDG7qm0xNbPQtNm0DTEjtKIqTy7tJ+Gz6K1TsDUk1rRzr96rMbR8sS23qrclrkc5obTcMAawnazNMNGqv7ApMBCqPbXtMfsuh6/hsVe1
WqhUMScw66shMqQuAy6VJ6wzzrE0OGWxyS0NtMocF6g9tL21EjFYtB6q6bLXIvyyLzEHtzStsjUFuJMlF7RbMOAuhizRqDUy6LEwMjw08jCNIr
4yxbDssHW0lLLDrLIzDSaQrcwvULPzpiGyUjV2sb4qgao3NeUntbW4MZA4aaxqqR8knaakMKixlCavMbYyTDZWrBIv8bR/LD4wS5sZsPcxSDS0
scysI7SdOK8stq4VMdqy4STiNAWy3TSoNUS1P6zJHWw2L61usnQupbCArjk1yCbbNFU28jP7s2i0VDc3tVe4OjgyNKmwQbTzOdUu2DlgNoA0+r
j7OS0zp6w4MQo0+LzSsZO1HyhUNbewK609t2m4UjAoLDE2Wq+4syu4UjlkrhC4sbOdNB42VjfztaWtJbgQupQ3X7Y6sPArOS9POVgjEzUTMUk5
xTW2uAmqjrR2uOK0W6/LL6w1MTIdNguxRbEpsLIyjppxuISuEjqfNAezErctOKOydDgespwcLq8zupy4fS19r/Yk2JsfqSq5D6Ppr84tlyoOuO
smDbQfNL6q+7NqNwevVDRBN925Ty49OlM2sbfps06to60fMe00Xq2yqgyf+rlcttuvrislt2yusy1vriw5vbZ0MdKs6a17KgG7kTcrMOOzrLM+
LgQwoawAKZO0fCwKNgA4D7uYqP00C695rMCwErhgMDw14bNiK+2zwrBgthQ4oSgeq8O0pDPTtg64Z7asLp40arOqK88uZCbDtpIuMrI4NN2mY7
jpr3w217GcM0es7bd3qWsxTDMELI6pXqxft4iu+bC/tdck4LoIs+K0q7goN3y5GLDYONArbzDXscSbZrgeMbw0a6m8ME839S/2Nj2k4SyvMvG4
EjbDsf+0pzZht5Ia7jXMuNkqATR3qHc18LALqwm07aCBu0gtEJxPJJKkYStkMtm1gKZwpUU0bbvNMK26Z7Vemd+6b6gGHQ+3sy4lM3exwrccOe
+slbZKtfM0yKRGNdgzATGOusQ5uzh1rA2wnzdkvQA1QKWpseg2TjYUtEK3yrRvNQosG6kgqPG4CLbkMzO7hbjgqgI5QDUIL3a2Lq1gr5W6Kzbb
s88zJjSBM/w5nawaNTQh3DTDMQ+0PjHAqt6wH6t6sH86gLL/O+EUWKfUuS6kBTO1MUC09Kx5NwKNlS4tupQzuLcUMlm3KbeYsk21gLi6NPC1ET
JcsPQ2ubSesjsyEarJMUi2i65SG4g06q+0tFw0Gri6r/OdZ7mSNRI7dTkroqG00qNspTysgy7ytjev1TKAuGG1zbFhMfu1Nqi5LSi4ErAVorsq
Uys8sFgwQLz5NLMyMq4ys9Ar3ag1NGmqjLVDsQ80UTClstUtjLOJtPCpMaxduEmt0S+3LXcw2iudrAq4djVLMzQyPLeeMT6547RDuHkpYTSSOE
UuNbJDMce11bKRtmQ4IaFBuJozoi8WK6Ow1rKPuCqs5LbrNLc1Xy66t1q5LzHDsSo1mjLRu0qxjLfHsqMy7bb8MHU1fKuzJ8CzIDWNuouwnDER
t2i01KzwN2E2/yQ3LwK17baoNV+10LZ8NnoqILQWNOG4PK1BtGU0lykbrycvQjDhtHW50jgataMvDzCrLVmhDLRVNDc0eTkLuQyvILlZJUWqXL
cQNP8xQLUvskY4davONHU1Ly/muKSv6CbhMqA0JTiFNEijnDgSNi2y76osN+a5CiVgsyEyNjDtsJm7ErY3s4apXivMtUO2cSvssuux5Lr9tOA3
hTjwsM4l3TSrNpIwdbS+OHG5xLCJrXoxTDanMGgoEDFlNvkyHiv7J1+2eJdGMr42vjbzLDo07rQ/JGm3G7BUqwYwHLWmtzw4rjiqN6q5KThntu
A4ZayfuCsqUbbNp68u67epMM6c5TOlsbC0cjbTtrkqtreSq08xMTRSrcsxsDDxLS8w1rTdufs52ThaLrQ1DjMRN7k16rIVsMuzrLQcoxG4rrWo
tJGmT7XMrhe3v7G1tVitHrQasv21Szn8uzSzGDIPNJS5ojMdL8UrubT9uHwjVrTINGSriCs0ufkr8rF7MYe0yrBfOJCzRiQ+N7U0sLJIMEMsJD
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
ECbwt8Iw2zAxNAKyEjg8t8OrZ7DOrnOkDTHiNveycaqHqLUmw7VStIExmLL8KEi03SkgngmuC7Qwt6WzNDH+JZ03tzH/qTu0gzZALRUpJbfssN
myrTMYtXosgCfHM/2ygLgWtJAut7E8rUwydDExrXszEjJjrZswHjJrsO0wwDGYsoYrTq9LNMSzp7JrtL+4oDVCNvYtRKCHn7koJjNariQ2A7Nf
qBsidDH1uCyuYbQfsYYtzyxgqmYrUDH6M2m1Mi0QNEw1PbZxMSIzZ7NTK5E0Ci7TNAOo8zADLFe21KZ3KGSvgzbvMmyvxTK6qZov4zTrrkKnvD
BNNogxPLPPqfqryjewswA4cq6so2kwCi+dN4y4uC5lMwcsTjQ8KTYxsjQANpcy2KMKNp8wyCUItI8wiLQQNESydyx5s3Iy0DQKsBkuTzHptW41
0LS8sdCs5SUiIR22XjLqsHss7DLFsS+q1ipZJaI0e62dNb4xSKVXM2img7azqv0sFa27ny2y3jF4r2cqZjPDr5AsczFVNFWp0DaaMo80t7D4GW
U1pLE8sis3ADFtMPcnKzWir762DK4RNUEsnremqnGylDU5K40yLrHrJwQvarIGtX40zrTmtgS03DY3NDo2gC25L00oFjN+MuGtiDXZsmIzPrBz
Md8zGDRCtA0sCDBorh4tS6yftXui1LR0p1IeLqvpMUsmragUsdSpdrGEMJMwzzE5L+6wmjVVM/C4TS+QKgwoG6wPtHWvy6DWMj61cCfqIhktla
nvLbgmJiyEMpUzjKtCKxy0NjDhmpc2fbfrpSw2LCmTtq2wGy5ELLG467GcrbmtATJSrdqkCrL8LN8w1q50LKqvkC5xqvAclqt8JvS1xjBIn3is
U7gyLmqlUjQfN2MtTzFzNUY2SDR6K0a4jSUmJqe1BCyktAE0QTUvMMuroLTvM6mxhbKwsUyWEi+0LwayWjQaNKUtoK4Er+IyQay8LAWsEbWLFL
MwxTGdK3+oi7FYt5a2fTLBMBC2YC1uKLozK7VSsyEtyLa+Mj0qUywMNY+5tS8VtHi4+yzYLG4mRzJKuOIxCLUwpvU0rTNkpEOqQLR0MHet5aUv
tAm57aV2LnotU7Q6qtOIrbgwmaIwRTjKoj+25iyDsbUogbVeLC00wqODMve3YaoOtTU47ygoMKKu7SsRtGiwL7MRLk6xtST0sKq2EzSZrKClVz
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
USP2Nh+3ia8UMDew+7HoOXsxHaRdsJct0LlisRAiULGvLGUs+bc4tuQjerQYNaQ0ETQMrTq3Uqp5ttS1xzHzsD40+7d0sgg027LgN/c1o7XyuB
w3HzgHmbir1DBJNA+iZ7EiLlYyMbWnoVe1JTHguFw1p6/Hr7suw7OBNKau7jJPuNuzrDKgL+uwjbfnpTatDzE5NcW2VK1TMXSxn62MMP+zZiIH
szAyA7hTLDayWLpJNN+wdbSsK3g1YbL7Mdm1jyl8tqm1szURMwKsOzWbnOk1uTK9uX4pFTNqNRMwWLLwsj+tjqVNsy608Cj1tPsymzbdtaQoWy
3Mq6MsGTbWMCCztzmKNVstjTSwLfiyNbPwoqmxPCVLNN4yr6sFMtew1KgCuOStfqernhYyfDDSsMetFqb3rIq0i7aqMp200jRZNcU0o6jOLCI1
MK4csEStP692KzglMyVvtjEnJq6qs6yyJDGJqGI3K7SBsAm1Pax/sySmyq9dr5W3srIctMCr6DABqyaxCaWCOMEkL681rc236TKaMNAyGzDFMQ
6sqLZiKvehw7UBt58zRDKWsmuyDTQRm8y27zLPLNyz3TIUOVEw3LJ1MbQwAaz5ra4ztC5xK2C6mriFuN+yyTQPtIarQC0Rt8Ozc7Z+IQoznzIv
tI62SLIxMJIy/DAmLTwxijJjssawrrIGsg41oDQjL4UslyxTLk6pa7O4r1KuY7o3tAa3FTAXMr2zG7L2rpIq57Uws9Qh7Kq2luG4tLPVKe8wPD
Eis+owaq6ENLSzG7IUswY4QCp0Jj81HzEKNFQ0HDJiqkMwUbLmMqctObh7NGo1dLTBsM2sW7RxNrivFCnapXa1+7ketoUwhrCmsBkwPrPctLa1
yy2CtVypViWlMga2/C2sL8s137WbqQGxEbaEqH23JLm8seuzSrm1NSgxvrc0rQMrMKeLrScwLzAZrZwqs6rDqFUtsyyNrtioiCYOGNWuqDPHMW
yrEjGVsTOxMCzZmh+W1awHsHAwyDJNsOEt2LMgsUM3qyippIAywymDs1exEbQGNmMbTThrt200hqzxM+a0JjZNru6ekTVjMKq2QKw4qCsxGizF
NNcrkLB7MqwhWTE5MJg0iS74sJG3pCrtMUAwqa+rs5i1NjKHNRgs6zJILQu2YrAgMQ8jni9Js1G1KS7IHq82DrSjMNw14SyxMoI0wbKqlzM0bb
HIskAy/Clgik0oWLCRslIwerRasVOaQqkFs/qvaDRlLCa4WTGyLKeo+7DJLp8zaSiTtNQ0fis1NSSysjbJsYk0HDY0pQ05BDMCNWaopjVGNTmo
bzQ2uF003bNsKyEzATCNLOEvES2ZNQ0wK7iJMLW49jTSNjyzyTRPswW2pTOSsa4n/aiorne3t7V3Ma21MCoVLfOyAzBBr8S2xLBfmfO3izWzIr
A0WrUkssU1o7BANCO2BbRnLhCpJrq+uJsz7jCfs925MrhCNLOxsre9M4Ez+DI+LL0waLLrrv4xSjYGtgQ1FLF5MGGxzzVtMOssLDdnMqs1ACni
pMamjajkrCE2Q7TnL5k2by/VMQqxh6uWMkoyaagjrlSvRS8HLeGwBa8btUqyPywnLkK5DbO0LMcxMKw3s7yvf7gFrb4zQqbZLEm1Ga5GLuA1Ra
2vrdeuUK/DNIkmVjbdr600JK47oN4l87BFtfMxDDNaqKakGjMxNIgwYTfHsSOy5B8DNQUsEy0ZrcG2DzKBLKmpTanZrAGi/Lqmu3Ex/LGFo2m2
dbFpLxko6bYwLnQtzDCYsMuypzRwuC81o6vSsOUn7a22NZ215C7nM8+Ro7bOtQo1oLRQLeaxyqdvsM2vozHYqu+ypTFksRovp7i2tESxKa/XLG
80e7XstaIy2zALt6uwRRh8shQ2B69tt/SthK8/tX40nyz/pysxWDaULxurDKa4MlcmwK1FMjC2EbCYMCAxBLZEK08yraignce4wqx0NTIcIa3P
rN00qrEVtsw0caTJu/Q0WCgNrMImxLllMCu1MLVLqP2orzNstVe1zaTJrqA4UzUjOPM1yiwwsS8sDK03LL4rlq4TMSS1pCxRqxC1ICrOuOStib
gVMdEtgrEuqxyy8a6rrn62PDRJtoc1frH1toA0SjSQNUiuxbIoLRot5S3quaGvMDcnqTC0ibhzH0ytgyCbNhI0Bi9RtkesMrB8IWk2J7YiuNUw
5bHRLUczPzQjtPU0YzJkOgExpawLtnmxH68iLhK4bbbtspk0grk/tC0nTK5Dsu41C5/WN/svwTaIs0wzLjazqK6xy7AyN0+4crTUsBqyA7Q6Lx
I2dDLttHCUbLOhuOqrXDGOsE8q7qzOK3Svui7CKBqwsTMpNfw07a24L4oxky73NnCpLbjwNQC5Iaz5tTYw8jRFNUGvIjKYN04wyLNCrFstC7U4
LQayAKlKMSmlCSx0sKu7nLMJqR66ErZfsZsvILUMpy4x0bCJNlszSrb9M12zEDGbtyouPDP/sxW5I7d5Nm4seDLqso+yRJyarF2qKSirrmEtPC
iKtCCtfbS1Mv2y+6m3LkAtzCwgOVUbCzClLjOr+rActcCtia4Er6kuLjeRN5oyUZQJtXegh7APKrAyVrBMs0EzzSmgsQqigjAiMsejv7IpKWUw
LyyXthK0CCPlLbSzMzEcuXA0yDHbKFWxlLdnsGYs9qnvqBWvxLB1shI0njR6N94zWLU7tQGxTC6kLSaoZzhnuTuyTLH3rnc45rRhIeen9S2Mtl
A17KxMp7SqEjUGsPiy3Cx+uEG1uagHLmW4k7jnKT6pbrm3sY+hg6jjMpm0KTGjtkM2Ciw4Msu2aaL7t0I2IjFSHserdC9YtEEpabODM2AveTZQ
ucWz5jdWOMM2TKD9MlWmijLsKb0v1bCFuGA0KzZirbMuj7QyphCnS7KIJFC1DLViFqCsGDtUJFKqzauerNq0ObZipSK217BMszw0HDAftYqzsj
R4sYu1l7fFNna4864qLK41DbDvtEWszynRsgi5363yMSu0WDadrRYxJLD9MvY1EzE/OPCsRismsS00AjHeLSmnZrQQtRSxP7jHshO25qwdsZml
SzIrJPWzaDITs5KutzA8M12xRrCusMKdKDhzoW4z46T5rvwtILFBtXwtSjGEuA6f8S4kL46wkTCBtW+jYjEjLCSogbP+Jrewp6zWsnQyujXOMO
QwbzRXJyEsWie3MzOwTSxqrbkzHyZcrv4vLC03q2cwPp3qGdCkiDHSskktwa3hL0e4aCpmJaQuNi+4rAqyQrCvrGcptbUHMGy1lDWVtEswui0Y
NyqsHjKdNeg0lzHurh6tviRYrWKzqTT6NTG4yy3Cqa+01SmuqwQ2XzXCrHulW6++qJm1FSmLNeukvqo/GyKvJjZWNbQnWqn8r9glyy5AKSOqnz
gINmUuxi/msW0zK7Q+tuiuHqmLp0SvzDiGNBM3pSufsKA3pTPaMMA4B7WqM/c3BjWtMM00dbXhMle1LTTZtV0zJLOnNP8wBTltMXg0RiHvNGal
0zHVriA1T7RrLIqsNKoyNNK3+Sg+LVkm67VuLpOwMK1LMLQ2JLhUMkQjGbVosislmLgatPI2KjTTMom06jZ7syYjjLJ5uue2fzVnswg49yc1NG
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
PjYbt6K5eDR3q5OvDSyhIC0uA6l1tHI0pLYUsi2wky5qsNC2CasVt4iwNjCQNK0sVLDer6ss67GKMuE4ia6Gsnuuey0UMiA3I6f/KUWwBKQXsf
60NziYszAt0TXjuOi0rjhQKlmc7S+uoEAyrSn5rgI2D7XGJsCc8C6Wtrc4HDiiJk0tprLbNEO1/7IlN0yxp7WFKbcjz7UztXGs37EQKU60Nqj4
mnA2vi5Mr9ksLKsHtQewPKnmuBUtkDZBL1cx4y4BtAqu8qqqK3OahzBHL541ljMBrzSq36+CMr8tADGOlk0v7DThL5GymbgXJgIxfSy3rxWsOK
jiqUqv8bVdsZewzrNlp0asF6jxMUexKra5L6MuPbYytCE0DCoep0WwCTL5NUEy7B4asE4rmDNTNf6x3iH0sc004yx5NZCzNDP8Kg00GLNaslky
qTCkMZMtZ7noMaKohChRts+x1SrBsc2qby6dsAW2mK69tDkua7J/tEGwuLR+NmWpa6p8Ju4QZikNsmk0VicmJSwlozYoMFyskrCPqPQySDGmKT
Od3SKELg6saLR8tzku7DXWt+80Wa5tIvQvFyocOJgqqDYXoHuxFriyqh2gJTWMqRm0LLSIpbovFC/UrKAlLy8XL8swhrQgsOC23LHRMyIjSbT1
tuw2xDKdsp6xtK2Dq4axsDPDt6Wy5CzJr/U0Q62uNEQxwzCgM1W2yLQsLG6zhzPYMXa0GrdOs/E1JbYlNbiv4LA7LiQpqzHBLcEmPTatMVgkjR
RvsQ4vcLNWsgG0nSp2rAew+TT6sNkwuDXnrekvla7WMWE2OjgvMZUv6rW+rOIqEbKfNJ+4xq3bLbK2UaWfuMKnC7crqaO23ygbqfO0Pi8ztJKz
kbHesSA1SJtIn6q217MCtVY0bq5EN/yzJDRFMAUx27K6r9y0RyxcNN8yQLRnNvWo2DFDL7GuNC5hMg04K6rsry+l/DXdLsC4arQVuBakObXVM1
i1CjfdM3Ax9TaVLNql2jN+rh8xNTWQJm4ySqV6MNcmoLL3NAMsTbcvMmk1nTMXqPuxELCWKxI2IbB4trgwvLfvMlItZbQ5sRs0VzagKY6xyCyI
OHm33jHsMug0ApxINRq1FTirsUmtI6wWKBA4paW6sssu+zWttBez3bqJsXS0KDQONReyxrVaM/i04K50s3c0sDeEq7c1MSIPtoowGa6UNQ6xHz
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
NLTcLFazC7Jbty4x6a15L6iy0TR0MUc0QLnRnZuxA7ImriSnNTDYtIGxZjJitXmxJriEMLUv+qmFOKOsaraos1gyx62oMtq2gK1JM2K0qTNmmb
u0fjPfolQ0ZLjmNUAwgDEtMcAqALAQN8gwZiruoA2y7KcOtMQnS69ZtrAzbbWAtKCyzzeWM5I0KjNisG2sbDjYrAYx9TAeKjkp6LS0MOq05Jp/
NJC0MzXLtzg4ujIfugQrKbEOuDw26qzUMcqrKLKTLVIxBrhwpTQ2UC7zLjG2+ycBoF8zCSkwMuathDc2G002YjA/M/IyrzVvLTUzxjHVtWi1fr
fKuFoekTEGtng0pSjKM8I0Piwtsow1vjTYsr0z4DfMMTcyvTPgMRmyrK2EMomyzy5csnItXqVtLbY3sC8cuhEzSCyLMPOxkqwbs0wrNi6wtIUl
xa79MQA1DzQDtQwye7Sps1g0rrQoNOkvbrWisGOwzLBStlgtkrLtr0q1Q7FGMxWx57FCKYGuPLEFNcKxBzTHNE0m+KMDLwo00ywaLYktKaj2Nu
CoEipTsByw37UuqDAtha7cNL43hDOdtIS4lbf5pyW06q8buLOsYC19K2cw0qrvMr402bDZMRm1o7VBMAG0Fy0jtla0kLTUMN8vpLg8MjS3F7ZK
rqW3HSlQtMG0QitvtIa57rLXrTgshyzfLAc0qzMdOB4oFSkNNDw1uTAFswUzeC+aLXCjqSu6ND+xJS4uqR+vMDlkqwUzsardKHyzDzUItGW1+7
NjKBw1a7dvuoq5zDBhpmu5mbh0sBK3L7hNsuuspKK9p9S1RbXJuMuz6zIoK5aoJ6e3M3utNq8opuE2GamrlLY0E7UKMmI2CrqhOXw2pKooMws1
2rXvtg4tlTPLNCa2pTXorSy4KLYaOCO4HLmkJgW0ta/fqU8yC7PfMxoyVajsMmUdwDSLK5YwQyyFsiYgfLbVrhQ0YCmEMNgxszMGtEW1JTYhMR
uy3TczuAelCqsJLrQ0nigjOO+58zDTqgy3ZDWisLk4ALiGLmk0QjbyL+229a2QrY243i+oN3c0JbU/tky0K7dFMliz9zf4tGg0zyaFuZy0VrEW
rts0MKjkNe+1srzpKIW1DK9+tSmsXrYfMJOz0CaEN6G0cjCCtLSvZ6WjKvW77zfPM3ctdzJmM/CvtKayrKU1Yrk/NLatOSfENPg0F7aIspMhBy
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
Q1qKgjLfQ0xScgL+64vLUwMEg20jcirVw0JbB2LFKuFDSBrIezRbmYMbczDTN8sOcz7ygstuoyGrd/Hou5bi+Csuw5M7NKNDi2WyRIqCysIbBp
sRmw8qpOrcW4TLDRtIOyQy8iLk0vZrO+JXStkquBtOctcTFOObC0OTGLpnwouSxpoBuymaYZMl4xGjFFLBA5Pq6JKmS0ZLksMXGsHbGnLwCigp
udto+uzbbqLAwtnDZ4tFUxv7YBMOS4e7Two9W1nCLCswswWTOYujwxADREtv4xlrC1tecg9yndsWaxWrMfKB8ti7FUqwiz/TbVJo613bTYsGsh
2TKPMCgugjLjtiMuei+0sMc136Z0sKG2CjDEMHSwD7WzNa2zoyr9sAA3WSwusji2bbfQMbcspLQxNQ8tmqlOsLEvirV0MZM1j7LIqHEivbVGKb
myYyTsMJW7ZrL3uPS0ULNgtbS0ty10M8W1r7Spq5CtBLkftO0mVDA7sAqwr7IAsqsxyzMuuW00VDQwtkS4GzBaNLWscrKSrOq04DSyNEKtkKja
sigutCTLHfin3iYrKGuwfS1YMCqyLjRsKYQp+ytvqYG0RjJnsmYtJDFIuT60h6xltkqpjCy7sViw7rDctCgwYC6hs6ogurajrbCkwS4tr5kx3D
VTNcM1yDVoqbIzcTXZqm20mTJrMeyu9K4+qbKoOjYGty4qobaOHZImHrQyrhKzeixGMYspQqs+stI3VTRcLmclnjF0tJgtGS+SsIi27rPDsF4y
RKiDtQEig7ZvsX4p+7WztBudpLnpssko87ZRrBwzxDS4oAmtpDB8sFQt7yjgsg4ZCDQKM38yJi4ptCay5rGiJiKuADYkLHWoEbWiLKC2DSb/sA
O6nJkfLxcvRi8NL2axKK8AJQUx4DUILdypnDSppjItDjMCNXMr6zBDKYS1fjODt/gmCrFCuK8pjinRMekzny9Ss5KxCKgQJUK0NzaWm5O0HrJ2
MMO0aa8INFe4FrNVM5swyamtsEYqybZ7sNcs1bkbNqWtYzO5qfywdzK3Mh0wuDIhsuW2ZDQeNdu0ca3wNR2xOip+qLewPjJkLkmvuqm+Jv80dZ
bIKqyyb6PAs80yISRgnIO0BK78t+MotC7rM90sNjbvmym0E6zQuLy2UKvaK+OzFaS1rouwyDVQuGUokzRbsUm1ry+XMC0vw7k9MmyrGDFVtMcd
CLXNtSY0yrjGqD4yDrM8MP4udKqwMzKwqKU+shuzMi9yso4tgbL7sjAvSCwus+KwqLVrKnswvDMMNFS0WLSGsdq3OTA7MCqtDi1OrU20wDUjqP
W1CjDYtKUo0rCLsMGmyJfLGAoruC4AM420cjS/sXg2pbUrLi01xzEjtyMusS4kLzSylDAyLFyloSR7Hd23v6qQqwQ0PzCHpxGuBzIXs7gYhS1B
tS+zqiRfMt2zJ66+sUOrNbDKrS+0Wq2+sFkpvC9hq966qyH4sGSzIjRlt2GxQzCdJbwzibJ2Ms8jFSjDLOMqBzRkNmew+DPbJxEtuTRhMamvzq
jdrBO08q0RsHox/K7gLtaj1jSCNCa6KivKKniwn7AyIZMpLxkPtg4zxi0cM3ajpjVTIjysO6rKtnUwtavRK+4wRir7KCqzGLgKs0MwwrVMrDwt
XLKxMX+wvqBoMAavMTHBqjs3IqagJ6wwgjWaMDIw+S4apauyGqBSMWkgwrg2MroqX7isL4gwey9yJKUyRiyTLdUxBTFFrgOgS7Nwsm0zlrOjs4
SsvjKmLo2oJa/XJmu0mS47K+MrrbKYotMwi7T/pKUt/bPcscM0DbCdtnC3OaVxsIeZZylOMZkxILF3MHsuYzSTMe8xdrTZrj+olqlfqdIuRzYZ
qu60YrLXMcErAzMEs2MwsDWrKiszqLHGtZ2qp7YMJaC2cSOFrVW1VzJosXA0NzGoNIiwv67wqqygqDTSsg6x9jaNtIewCDaXt0UpXbQVM9IwAL
AVNmMu3TSEtd4u27XNNx+4Ka3ctDeonzGOqQQw4TJrKzWynqmdqo0p5zFgsFw4YLVxNQQzUqr9LFo0YbNSsr20tbf6NMksFjFWNkExnKRDMqky
GjHGNmYxTbKmsky6g7Crtbqtuy0ksdk4gTYqMJW0rK36rjA0YrUYNMunOaaJsaamdbGFsBu5oC1BrWMyea+iuMqtgK8Kri+xmrCerIgreCwXtV
grebAIMnO0SjRct3M3gaLlt+ac7TN0OO6w7a36sDq58KyTMcmtgLLzsWIy4biptaa3jy2Pte2xSDO3LTq38TJvtIczPLlFMWW3k7BcsJuurrXP
MD629TWWLBuwhi31JOI43y4qtBM29TGoM0Myaa/9sMQwFh4yNaWr4Tiytko2fDGZMXmwdKrEK2W3xTYCrgc17S3AIIoz1rNYK+q3rLS1sWgoyr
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
0q6Er7E3FbN9ujyyP7iQNvk5wKxQoz44qjmsL1+y7rZDM6Azt7WOMREuerd8rKCvqLSbLZ+2MK+luB61k6h3sYyrLLFjNqEzBjcnNuI3fzJnsS
u0hTFDtrmwWjKiuzG2li4TNBUznzUAMBg6hrjguN21f6X2Nf8xObQkuDm0ibehrPCusTSDuF8tKLJDtiOtA7bxroO277fFOB67JbRJuD24IjmF
sQY4hbh0tcq78rS7uqss4TUPKMO0LS/8t/G2hLc0uAOpmq7ks0K7BzF5uHqxYLsmLNK4tiXHtEk1kCo+usymc7E/Nb6vMLQItCe6Ni/lGkwjjS
+PMVe2DzCHqCO0Ri4PpaKw+LZPsTs51zN5M4wzEzqstwGzirGCtTYzvytnsvM2lq2XL6Ebi7PRsl+tCS+ttNK11DHeKKaSZ7YQNHq0xararDi4
pLHpss8xPyqXsTY5qqYFNqWuEjCuNUg4ni2EMpq3XiptMie1Ga7SsVohy6t9sGksazTVLGwwKaR5N9I2iqX2OFuxWDA+LuiuPK3uNFw1QjRJNc
80Y6rlsBgywLGDqz+ymDCKs6Y1+qOHsuIqmbClLUUpqC/dts2uFjPorWo0Iq37tiU0s7BFKVawSjF9M7+tUji9seQ0x6ODIWqz36yrMmqtQrgu
sNOxaLT8MBg5A7TaNwq1RLGYNZa1oTfvNF2sKTTHuDwzd6+oKag4qTSlNnoprKb/MAc0yDD+M04szy8TthazmDZZt8iv2y2BtKIxeTFJtMWn0q
+Gryk0rzhROZGitbaRM8q4Uyhlraw16rBasEu5VzGpOCmtmbdnOGwwWjSNqPGtTy8dNGu46zKxtkKyg7DitzWuSbV/NygxwTBltcQz7bB4KTc3
rrE9swi0LbKTsYG1XzjcN3Gx9zhjsugnqrEgLXO3I7YhNYk2abKLNmE1AbfVtOi0MaVtspYuL7lLuROqvjYKuGKxwiznMpOxsCNztYY0iLMONr
Osk7CyMhYz6i2OMCanTLQVKWYxE6MDNF4t+zDGNdi0NLWCNqMzEC0OLfaxjzEitUO0NaxbpfAxwTcOEi0zxDH4qx6v67Q1pBQwEK9TqcmhcjDO
LaOub6wnt9izXzA8tjUwQrCyJ4YzUzGcMyOzrDEKsTu1uzJGq7KwQTIlLEswB7O0szIxIjE1npursCujtMC1x6xgLIqs5jKwL7k1oi6VKS637D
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
cyUzHmNW6sZDBetOI2fb2Wtc6v9izlJyel8rTPpc8nnjbFMOYydyLrrzEt/jRfqMuyazFCMiwwyDD4NvMoRKBTMU4xijDALCqvOzHFuMgxqDQ/
LV+z4KADL4MwqKnMrT8vDiwFsII0BLblrEmuaqsqrly3HLhJpJ44Y7AKJlW0iDN1MIko8rTQMtQryLGNLJ2ukq0XNhGrJLA7sxq0u6w3s9yz8L
gPtkiwM7Y4MiuxNbTJLcsplLfRMQIoEa1jNZmyBitnti+seLROtPUwSziSsxsrbCG5sNqwgjFKLfutDKnsLjE0PDELsQKtRLQzsKwyfqsaqH62
tziGL+QoS7DytR8zcjKzNxs04DMIMFixpbXlsdqwPTbTnCAzJTYCOJ4vg7atqQm0ii1QNDo2ATK7M4EoEyYdteC3XDPZMoC4ILMNqCu7GrOite
czfLWLMyk1ETa8Jy842KeeNsMvu7FKqB8p3DRoLBM4AzHAtP8wDTbmsOqyyLjHMMu4xy+YMBEubzTxKu2yyjjAt6iqO7rzqBGwBbJJrpU0erfe
tkSynyz5JxYs3LZsldqlITQ6NFmzwamut+80si6uJw2lbbS2roeZtLCXsnm1nLN2NRMWJS+uscOzoSIpNcYtRCKCsxwySTMmL8c1SzHgKue4Cr
Rrt74sTrTHM1y1eSd5p/K00bSotcizXzYUMcStlq/rOEg1XzS/sA44rSzypfMwUDdnN6Y0PKi1rdipLzQlNb03rjTtJ6046jKAMluy/rQ4Lg6y
wzdILzs2WjLisRK3gCyJrpyk0bVZpWAvdTDEtGyxcbZ4NNCwaJ8SsEKmDyXaMDKfpTK9M+KbOjTPtZGyzLDwoKiz6jCgsmytGiTBFQQxZ6bXNg
+4CLcXL/+qn6/RMB8opi2DqUyhfSnnMGexiqz/rserl7eQMB2uHTIlsPcqjiNcrL0zyDFeNIefpLV8JGK6FSppt7io6SkPKuUkODEMsAi1Wi6z
M++0VrRcrLSzwC6vsG23kbWSs1e4/iRCK/4wmCuKrXUza7Ter8M0T60uM8ux5DAMryixLbRANbwyuTFotXa2t7RgsViwoDIguFerzShSKOMnLD
jHr+2z3bRlMo8pfKMHqZO0GzJIKr6xgilTspM3ULMHNqKlbC+Qsr+MLK5Ns5o2xauRqq4xKjOXNY20BbEjMHAzq7QNLrUzUy10L0m2GTGGrsKu
ATepMsM0dbQUJxGnsy5JKOmsRDYSMdc0Uxa/NWQyRjmUNP63VjIPKimxh7bWsZ24zzUmM+Mzf7UmMlU2DC8msT8oIKKKMGk0mSoxtLgv5q/vpg
+xWStosUQiCTVtMQmqWTQDrRKsG6isrumow6oQOKyw8DUgrVMtBTWOM82ywjGbqOuwBi44LyE4cDE/NPep9LE7smKw2a7JtVkt1zXPrcwujimx
NeCzyLBWt7WrLK5ytvs57jH9Miw4vzCjOYE4/7JcN3I0Dzd5pLUthbbZrww4giISsEK0NbWKqRmqU7jHLCkpMrjXMzU5NzYttsM5YyZ8MpIsm7
QMIe6sDygTsk2rDjiOMT64STcBMcE0PDFYLf0zi6Yorq81RrTrOLcwBDXktlK0zS9Nr+K1rTgfs/2tJa40OnU1y6uxLjY0Ky4JqCm1EbAZLHIw
H7KdtHGvkbKjL7u5hzZ+sn62arGftNW2kiQmuHi2CrbkLI01b6KrMRKxlzfntR6x06a2tqettrK1tIytIyLgqFy2sivnNSOsZrrULZEzNbbTsN
k4R6mwumKmUizIq9wwD6bKOYo1zx3WMgyw9SiDtJSwmrB1JDWvhLeIM5Qquav9olwwy6QTLuEp0rTDOHQmGi64MfqzZSxmpUW4HC+sKZigujfn
soeyCybWMo61UzFZt9Q26rYkrS24bTQvOtG52zXVKbIvCDk9rXg29rGTK8Q0Eqlos50wli8NMy2k7DadKK6yJ605rlayibALtoE2ibAvtOabu7
UILxwvXKz0Nsa1GjifMj2u9LpxqpMyU7BDLxOxibFerna1Vzjjt3+1J7WKucm0T7VSMi0uCLIlOKGwaiSlLLkxBy/frpK0OjjzLgK13LDpLQK1
ji44LSm0NTHQL9G3aiSZtOisCK/AseyvmyxYsNW1Gi+hsLy3krQdNxEwg7Ggt/O1ZbXJsIOyiS0apvO0Xqwpup65lDY8KUMtcjZJqSaodDEKMW
U0kK0ELWenzLiAMtMttqpDriYvRayDLwu4cLAErUcvlq+nJD8w6Cs8t4UxVzQXKho0RrCLNEk0+ihjLK6pXCyjslQlJDX8MdYwuzJeq9uvQa5V
rg8tYC+suM63fyjar2cuEjJkM58dSKKGMmixS7RbNUazOzdzuU4wkLRrNMozcbSYtgCir7YusdQs+BWJpf4icDH9nii0xrFiLOKtISuEJd4uTb
KRKkMq0DUzHhA0PTAprW0zi61IMQ2tPzT/rm2zd7LdOd6zU7MUtXK0WrKsMy+2GrIYraiuQDk/uLCoKLURNs6xYjkoLD64s7MPOOi1PLDFLxy3
ZTZ6K32xxzaAM6i4tbQbtQExe7ETMkCr+DH3MUkuBC46MoK6OrR1t4cy1bhKuFa2ciwjMeYrHTTtuCinoCx4teUxIKzJNNItjytsNsKlt6RaMz
e6KSi9tKQjrLLarJay7TFKMKmu3bQJLSqqajpQOSC5TTVfOPU067QANAOpCzZgpQM0djXhsNE0DTwSNa404DS7pLs2obcauHQkZCiRNAK0pbBW
K7EzXatENKCvnS5suYO0WzbIKdi0s7EONCW6sS2ZK6KswaxHM0O3S68Zt8Q18q1OrqwsIjUosJix0zIpMpI6zjS+ubAzvLcqNrC0yjVMrC42WT
BWMyE3/CcdNOUpLCwRsSizaS5EuCK457K4pfYxaLFmrvu0v6o3Mey4fDXktVkyabW0LC8sQjZls4MweLdSJ6Gk+bfZNGAn8Ku3rCK2aTErNiIl
lptMq5gukTg+s5syhLCsMyuvQ63FtWm41zhMqXM3bLcWsDqUQDE/OUK0SqfcsFWr6jCcNvOtCzZ+qOMt+qqfNwUZizVFMb0tZzcQsES3PjCvrq
UxYTAYsQy0fzW7q+ioObMlrwCo7DaPrrKqYDDeMGMyZK3jNVKtUzNqq0o0Y6XhLRkv0LG4rPCqozRjsYEx0aykNGoxXa+KM1+w1DXlNL22x7Z8
sGw5N7VDrJs5VqiVuCEwdLesMm4nECw3NtKuU7T8JviwjzZbMuat7rSONOO3MTlDJYAy+biCMi6xny+FND+3CKYdNFE2AbGFNXI0yKQMMrmycT
hmtM00ljXFmN2mQqorKZAlVrJtNcaynZ1YMGo1tjT8OKax/7HTuBY1hLRIL2QzEbRUN6gxHjhZuOk3UrRGOXuwQzSBNmkvUzj2Mv+kADC1JAGx
fC8wtWkrraiANfc3YDcWs7ks+SA7shsxo69TML2wCi01qoqsQLZBs+Oo77QTtF40wLj+N3svUDPOrxcqPbELONAxaKa1NSG09CixMp+2sDBgte
m11KouK4qs3ja1tcaslarnsVO1DrB6LHW2qrVlMLgz+qSALrssBzSTKCu10jTcI3YwG68ULp40Wq8Jtqw4YbVaraK0e7WVvC+uzyxUMPixOS08
Le4vGTBKsRk4oRo0s4MzkbRFMxs0cbZutJqx/ikyqIKwBaooOH4yq7CessarhzACtfsxUDbfoj20OLOgLI2w3iTaLWa0RjZVkGw2lqnarGavFT
Vvsoe4Z7GltKs4NxzhMHYupSs5trWvgy/ntVox+xqDNLG1vKAFtP82ZzJutfUm6iiGsRW5lbNGNikxqzMtNMu0Srg2slujcSnLMdqsTK4sKvEd
1y6MNvSw6zEhohQwxq+9mF4ra52fNicjGrXirIM0AK6JLbGzobVCMbCnwC8aNWghjbSMMuev9arNsIqtgR0hsWm27rLFtTMpeqVYuQm14TIGMh
GhmDBaq5W1D7gdFT6yjjfApfE25bVCs6ujoi7jLiasJbhjLhY29TbyMUYshTKwpRIoiKzssogyci3nNS+sXSaSM3q2aTLysOwvrbLYpKss6y/U
seypPbdoqoswrTZYsbCo9S8lt1UwRrT3rny0WapcsMqww7QKNFYgLqK2sd6tSjJRtb2zXLVCM+ysjqxsJKOoW7XQr3i33rMJq4843ylqLeKzHo
1FNMU4ioCNKa+0cSrENmeufq0AslEzyKpNNK0xK7ORuFMz/zLVouMsPjEbNuUuKCFAM+urBrTHMu8w5i4IsLkznihqsBYtBjFKrSgxUrSCMz2q
JjTRsyMmnS7DrkI0ErHjLr8wETFoMUOxyjJOrqgvQjbIqwA4z65Dsb8xzLQHMdqxyiUzL4Keka0CME60by3jM9404zI6MIEyYrF8LrOsUzI3m7
suILU3M0gtUzOUMM+vzDIVLL8V06ojK4AzJzVBuB+1sTLmoEY18bKpuKykU6U1Lqg3ALQwM+KyTrIiNVK0F7XpsZy0+7Unti0v3K2bL4yoS7Sq
Kms1VbOxrpS3FbITt1OqAbBcLYgemLKLuJm1CrD+tUm0fKpSKvY07q2XNEM31LW8sZ6qPrEtoFcjDDZur5GxcLDVNEyz5SwLtbQyWTDcLaSi5K
5xs2ut1CRvJMc4HK6Fsu8w66DcLA81frU7r741RTjCr3CsezSOs9oyy7AfsDu0sa/WMYOrCaVBM/k2ESwjt/Ivqy8kMrIt7rWMMY6uvDJXsAu0
vy6WMJ0x+bUuM/epKiv3tZKxFC+DKaowgTPrp120vLOOJt40vSRRsukwTbATKxmyq6i4KU+2BzMDOGW0bjgurne0DyHcqlMx2a3MsJon57YEqx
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
]]

local okStart, startErr = xpcall(main, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not okStart then showStartError(startErr) end
-- end of Sidestrike Bot
