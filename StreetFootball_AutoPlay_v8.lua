-- Street Football (American football, 4v4) | AutoPlay v8 | Delta, mobile
-- plays your position for you in matches where everybody else is a bot:
--   receiver  : runs downfield, gets away from defenders, works out where the pass comes down, goes there and jumps
--   with ball : runs into the gap where defenders reach you last, sprints, dodges
--   defense   : covers a receiver, goes for the interception, runs down whoever has the ball and tackles
--   QB        : waits for an open receiver, turns the camera there and holds PASS for the right distance
--
-- it only uses the game's own stick and buttons, with virtual fingers. nothing in the game is changed.
-- with another real player on the field it keeps its hands off (status line says so). empty seats are filled with
-- bots by the game, so a server with only you in it is the place to run it.
--
-- NEW since v7: jumping
--   * running jump: when there's time and nobody in the way it waits a few steps behind the spot, starts in time and is
--     on it together with the ball, already moving. before it stood still under the ball. in your log you were stopped
--     6 of 11 times when a defender came while you were slow, and 4 of 20 times when you were moving
--   * three buttons on the panel, remembered for next time:
--       jump auto / high / mid / low : how high it goes for the ball (auto finds out by itself)
--       time ok / early / late       : press jump a bit earlier or later
--       run-up on / off              : running jump or from standing
--
-- how to use: run it, join a team. touch the stick or a button yourself and you have control, let go and it takes
--   over again after a second. after a few drives tap "copy log" and send it: every throw, catch and tackle is in it.

local VERSION = "v8"

local G = (getgenv and getgenv()) or _G
if G.StreetRecon and G.StreetRecon.unload then pcall(G.StreetRecon.unload) end
if G.StreetPlay and G.StreetPlay.unload then pcall(G.StreetPlay.unload) end

local function showStartError(msg)
    pcall(function() if setclipboard then setclipboard(tostring(msg)) end end)
    pcall(function()
        local g = Instance.new("ScreenGui")
        g.Name = "StreetError"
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
        t.Text = "Street AutoPlay " .. VERSION .. " didn't start. The error is copied, send it:\n\n"
            .. tostring(msg):sub(1, 700) .. "\n\n(tap to close)"
        t.Parent = g
        Instance.new("UICorner", t).CornerRadius = UDim.new(0, 8)
        t.MouseButton1Click:Connect(function() g:Destroy() end)
    end)
end

local function main()
    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local GuiService = game:GetService("GuiService")
    local RunService = game:GetService("RunService")
    local RS = game:GetService("ReplicatedStorage")
    local VIM = game:GetService("VirtualInputManager")
    local LP = Players.LocalPlayer
    local pg = LP:WaitForChild("PlayerGui")

    local cfg = {
        on        = true,
        -- speeds in studs a second, from your log
        run       = 21.2,
        sprint    = 30.7,
        stickRun  = 40,       -- thumb this far out = run
        stickFast = 64,       -- thumb this far out = sprint
        camera    = 0.55,     -- degrees the camera turns per pixel of drag
        -- catching
        reach     = 7.0,      -- a ball this high is caught standing
        jumpReach = 12.6,     -- and this high with a jump to begin with. it finds out how high really works
        highest   = 14,
        jumpEarly = 0.27,     -- jump this many seconds before the ball is there (plus part of your ping)
        easy      = 5.0,      -- up to this high is an easy standing catch
        ability   = true,     -- use the ability button
        -- defending
        tackle    = 7.5,        -- press tackle from this close
        dive      = 9,        -- or dive from this close
        cushion   = 4,        -- stay this far behind the receiver you cover
        -- quarterback
        wait      = 0.9,      -- seconds before the first throw
        open      = 5,        -- a receiver with this much room is worth a throw
        scramble  = 6,        -- nobody open after this long = run
        deep      = 95,       -- this many studs to the back of the end zone = go deep
        autoCam   = true,     -- turn the camera
        -- jumping (the three buttons on the panel change these, they're remembered)
        jumpMode  = "auto",   -- how high: auto = finds out by itself, high = 14, mid = 11.5, low = 9.5
        jumpShift = 0,        -- press jump this many seconds earlier (+) or later (-)
        runup     = 4,        -- running jump: start this many studs behind the spot. 0 = jump from standing
        lane      = 3,        -- no running jump when a defender is this close to your line
        turn      = 1.4,      -- keep the line you're coming from if it's less than this away from straight up the field
        side      = 97,       -- stay inside this (half the width of the field)
    }

    local alive = true
    local conns = {}
    local function connect(sig, fn)
        local ok, c = pcall(function() return sig:Connect(fn) end)
        if ok and c then conns[#conns + 1] = c end
        return c
    end
    local T0 = os.clock()
    local LOG = {}
    local function log(s)
        LOG[#LOG + 1] = string.format("%7.2f %s", os.clock() - T0, s)
        if #LOG > 6000 then table.remove(LOG, 1) end
    end
    log("Street AutoPlay " .. VERSION .. " | executor " .. tostring(identifyexecutor and identifyexecutor() or "?")
        .. " | place " .. tostring(game.PlaceId))
    local S = { status = "starting", catches = 0, passes = 0, boosts = 0, throws = 0, tackles = 0, tds = 0, plays = 0 }

    -- ===== helpers =====
    local function short(v, depth)
        local t = typeof(v)
        if t == "string" then return '"' .. v:sub(1, 30) .. '"' end
        if t == "number" then return string.format("%.5g", v) end
        if t == "Vector3" then return string.format("V3(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
        if t == "Vector2" then return string.format("V2(%.0f,%.0f)", v.X, v.Y) end
        if t == "Instance" then return "<" .. v.Name .. ">" end
        if t == "table" then
            depth = depth or 0
            if depth > 4 then return "{..}" end
            local out = {}
            for k, x in pairs(v) do
                if #out >= 24 then out[#out + 1] = "..."; break end
                out[#out + 1] = tostring(k) .. "=" .. short(x, depth + 1)
            end
            table.sort(out)
            return "{" .. table.concat(out, " ") .. "}"
        end
        return tostring(v):sub(1, 30)
    end
    local function shown(d)
        local x = d
        while x and x ~= pg do
            if x:IsA("GuiObject") and not x.Visible then return false end
            if x:IsA("LayerCollector") and not x.Enabled then return false end
            x = x.Parent
        end
        return x == pg
    end
    local function flat(v) return Vector3.new(v.X, 0, v.Z) end
    local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
    local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
    local function gap(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end
    local function yaw(v) return math.atan2(v.Z, v.X) end
    local function towards(a) return Vector3.new(math.cos(a), 0, math.sin(a)) end
    -- the game sends players as objects, not as names
    local function who(x)
        if typeof(x) == "Instance" then return x.Name end
        return x ~= nil and tostring(x) or nil
    end
    local function serverNow()
        local ok, t = pcall(function() return workspace:GetServerTimeNow() end)
        return ok and t or 0
    end

    -- your ping in seconds: the game writes it on the screen ("Warsaw, Poland · 253ms")
    local PING = { v = 0.15, at = -10 }
    local function ping()
        if os.clock() - PING.at > 2 then
            PING.at = os.clock()
            local ms = nil
            pcall(function()
                local l = pg:FindFirstChild("NetInfo"):FindFirstChild("Net", true)
                ms = l and tonumber(l.Text:match("(%d+)%s*ms"))
            end)
            if not ms then pcall(function() ms = LP:GetNetworkPing() * 1000 end) end
            if ms then PING.v = clamp(ms / 1000, 0.03, 0.4) end
        end
        return PING.v
    end

    -- ===== what it found out, kept for next time =====
    local FILE = "StreetFootball_learned.json"
    local KNOW = { dodge = {}, catch = {} }
    pcall(function()
        if isfile and isfile(FILE) then
            local t = game:GetService("HttpService"):JSONDecode(readfile(FILE))
            if type(t.dodge) == "table" then KNOW.dodge = t.dodge end
            if type(t.catch) == "table" then KNOW.catch = t.catch end
            KNOW.top = tonumber(t.top)
            if type(t.jump) == "table" then
                KNOW.jump = t.jump
                if ({ auto = 1, high = 1, mid = 1, low = 1 })[t.jump.mode] then cfg.jumpMode = t.jump.mode end
                cfg.jumpShift = math.max(-0.08, math.min(0.08, tonumber(t.jump.shift) or 0))
                if t.jump.run == false then cfg.runup = 0 end
            end
            log("remembered: " .. readfile(FILE):sub(1, 300))
        end
    end)
    local function remember()
        pcall(function() writefile(FILE, game:GetService("HttpService"):JSONEncode(KNOW)) end)
    end
    local LEADS = { "0.15", "0.30", "0.45" }          -- press dodge this many seconds before he's there
    local function dodgeLead()
        local best, bs, all = LEADS[2], -1, 1
        for _, k in ipairs(LEADS) do all = all + (KNOW.dodge[k] and KNOW.dodge[k].n or 0) end
        for _, k in ipairs(LEADS) do
            local d = KNOW.dodge[k] or { n = 0, won = 0 }
            local score = (d.won + 0.5) / (d.n + 1) + 0.45 * math.sqrt(math.log(all + 1) / (d.n + 1))
            if score > bs then best, bs = k, score end
        end
        return best
    end
    local function dodged(k, won)
        local d = KNOW.dodge[k] or { n = 0, won = 0 }
        d.n, d.won = d.n + 1, d.won + (won and 1 or 0)
        KNOW.dodge[k] = d
        remember()
    end

    -- ===== the fingers =====
    -- a tap arrives further left and up than it was sent, by the notch and the top bar
    local TAP = { x = 0, y = 0, known = false, sent = {}, again = 0, nx = 0, ny = 0 }
    pcall(function() TAP.y = GuiService:GetGuiInset().Y end)
    pcall(function()
        local probe = Instance.new("ScreenGui")
        probe.Name = "StreetProbe"
        probe.ScreenInsets = Enum.ScreenInsets.None
        probe.Parent = pg
        task.wait()
        local p = probe.AbsolutePosition
        probe:Destroy()
        if p.X <= 0 and p.X > -120 and p.Y <= 0 and p.Y > -120 then
            TAP.x = -p.X
            if p.Y < 0 then TAP.y = -p.Y end
        end
    end)
    log(string.format("screen %s | taps are sent %.0f px right and %.0f px down to begin with",
        short(workspace.CurrentCamera.ViewportSize), TAP.x, TAP.y))

    local FID = { stick = 6501, camera = 6502, a = 6503, b = 6504, big = 6505, lob = 6506, other = 6507 }
    local DOWN = {}                -- finger name -> where it was put down (as sent) and where it is now
    local YOU = { ids = {}, at = -1e9, said = -99 }
    local function fingerDown(name, x, y)
        if DOWN[name] then return end
        local sx, sy = x + TAP.x, y + TAP.y
        DOWN[name] = { x = sx, y = sy, at = os.clock() }
        TAP.sent[#TAP.sent + 1] = { x = sx, y = sy, t = os.clock() }
        if #TAP.sent > 8 then table.remove(TAP.sent, 1) end
        pcall(VIM.SendTouchEvent, VIM, FID[name], 0, sx, sy)
    end
    local function fingerMove(name, dx, dy)
        local d = DOWN[name]
        if not d then return end
        local x, y = d.x + dx, d.y + dy
        if x == d.mx and y == d.my then return end
        d.mx, d.my = x, y
        pcall(VIM.SendTouchEvent, VIM, FID[name], 1, x, y)
    end
    local function fingerUp(name)
        local d = DOWN[name]
        if not d then return end
        DOWN[name] = nil
        pcall(VIM.SendTouchEvent, VIM, FID[name], 2, d.mx or d.x, d.my or d.y)
    end
    local QB = { state = "look" }
    local function allUp()
        for name in pairs(FID) do fingerUp(name) end
        QB.state = "look"
    end

    -- ===== the game's buttons: a, b, big and lob. what they do is written on them and changes =====
    local BTN = { list = {}, at = -10, sig = "" }
    local function buttons()
        local now = os.clock()
        if now - BTN.at < 0.1 then return BTN.list end
        BTN.at = now
        local list, sig = {}, {}
        local gui = pg:FindFirstChild("TouchControls")
        if gui and gui.Enabled then
            for _, d in ipairs(gui:GetDescendants()) do
                if d.Name == "Word" and d:IsA("TextLabel") and d.Text ~= "" and shown(d) then
                    local home = d.Parent
                    local spot = home
                    -- the button itself, or its word if the button has no size of its own
                    if not (home:IsA("GuiObject") and home.AbsoluteSize.X > 24 and home.AbsoluteSize.X < 200) then spot = d end
                    local p, z = spot.AbsolutePosition, spot.AbsoluteSize
                    local word = d.Text:upper()
                    list[word] = { name = home.Name, word = word, x = p.X + z.X / 2, y = p.Y + z.Y / 2, w = z.X }
                    sig[#sig + 1] = string.format("%s %s %.0f,%.0f/%.0f", home.Name, word, p.X + z.X / 2, p.Y + z.Y / 2, z.X)
                end
            end
        end
        BTN.list = list
        table.sort(sig)
        sig = table.concat(sig, " | ")
        if sig ~= BTN.sig then
            BTN.sig = sig
            BTN.n = (BTN.n or 0) + 1
            if BTN.n <= 80 then log("BUTTONS " .. sig) end
        end
        return list
    end
    local COOL = {}
    local function press(word, every, seconds)
        local now = os.clock()
        if now - (COOL[word] or -99) < every then return false end
        local b = buttons()[word]
        if not b then return false end
        local finger = FID[b.name] and b.name or "other"
        if DOWN[finger] then return false end
        COOL[word] = now
        fingerDown(finger, b.x, b.y)
        task.delay(seconds or 0.09, function() fingerUp(finger) end)
        log("press " .. word)
        return true
    end

    local W = { opp = {}, mates = {}, scale = 1, stamina = 100 }

    -- the ability button: the one with a cooldown on it that isn't a, b, big or lob
    local KIT = { at = -10, look = -10 }
    local function kitButton()
        if os.clock() - KIT.look < 0.5 then return KIT.b end
        KIT.look, KIT.b = os.clock(), nil
        local gui = pg:FindFirstChild("TouchControls")
        if not (gui and gui.Enabled) then return nil end
        for _, d in ipairs(gui:GetDescendants()) do
            if d.Name == "Cooling" and d:IsA("GuiObject") then
                local home = d.Parent
                local top = d
                while top.Parent and top.Parent ~= gui do top = top.Parent end
                local z = home:IsA("GuiObject") and home.AbsoluteSize or d.AbsoluteSize
                if not FID[top.Name] and not FID[home.Name] and shown(home) and z.X > 26 and z.X < 150 then
                    local p = home:IsA("GuiObject") and home.AbsolutePosition or d.AbsolutePosition
                    KIT.b = { x = p.X + z.X / 2, y = p.Y + z.Y / 2, name = top.Name .. "." .. home.Name }
                end
            end
        end
        local sig = KIT.b and string.format("%s %.0f,%.0f", KIT.b.name, KIT.b.x, KIT.b.y) or "none"
        if sig ~= KIT.sig then
            KIT.sig = sig
            KIT.n = (KIT.n or 0) + 1
            if KIT.n <= 40 then log("ABILITY button: " .. sig .. " | ability " .. tostring(W.model and W.model:GetAttribute("KitBasic"))) end
        end
        return KIT.b
    end
    -- what they're for, going by their names. ones it doesn't know are used like speed
    local KINDS = { ExtraEffort = "speed", BottleRocket = "speed", Jetpack = "speed", Truck = "contact", AnkleBreaker = "contact",
        Sledgehammer = "contact", Houdini = "contact", Mossd = "jump", Lockdown = "defense", LaserEyes = "throw", Moonball = "throw", GhostBall = "throw" }
    local function ability(kind, why)
        local now, m = os.clock(), W.model
        if m and (KINDS[m:GetAttribute("KitBasic") or ""] or "speed") ~= kind then return end
        if not cfg.ability or now - KIT.at < 1.5 or DOWN.other or not m then return end
        local st = serverNow()
        if (m:GetAttribute("KitBasic") or "") == "" or (tonumber(m:GetAttribute("KitSpinTo")) or 0) > st or (tonumber(m:GetAttribute("KitBasicCd")) or 0) > st then return end
        local b = kitButton()
        if not b then return end
        KIT.at = now
        S.boosts = S.boosts + 1
        fingerDown("other", b.x, b.y)
        task.delay(0.09, function() fingerUp("other") end)
        log("ability " .. tostring(m:GetAttribute("KitBasic")) .. " - " .. why)
    end

    -- ===== the stick: starts wherever the thumb goes down, 50 px out = sprint =====
    local STICK = { rot = 0, at = -10, moved = nil, bad = 0 }
    local function stickHome()
        -- where your own thumb goes. closer to the edge the game shifts the middle of the stick and all angles are off
        local vs = workspace.CurrentCamera.ViewportSize
        return math.floor(vs.X * 0.19), math.floor(vs.Y * 0.55)
    end
    local function steer(dir, fast)
        if not dir then
            fingerUp("stick")
            STICK.want = nil
            return
        end
        local now = os.clock()
        if not DOWN.stick then
            if now - STICK.at < 0.06 then return end
            local x, y = stickHome()
            -- if the middle didn't work: next to it, and with another finger
            local o = ({ { 0, 0 }, { 22, 10 }, { 8, 24 }, { 26, -16 } })[(STICK.try or 0) % 4 + 1]
            FID.stick = 6501 + 10 * ((STICK.try or 0) % 4)
            fingerDown("stick", x + o[1], y + o[2])
            STICK.at, STICK.since = now, now
        end
        STICK.want, STICK.fast = dir, fast
        local a = wrap(dir - yaw(workspace.CurrentCamera.CFrame.LookVector) + STICK.rot)
        local r = fast and cfg.stickFast or cfg.stickRun
        fingerMove("stick", math.floor(r * math.sin(a) + 0.5), math.floor(-r * math.cos(a) + 0.5))
    end
    -- the game says when you're really sprinting. if the thumb is out and you aren't, it has to go further out
    local function checkSprint(m, now)
        if not (DOWN.stick and STICK.fast and STICK.want) or W.frozen or W.down or W.stamina < 12 or m:GetAttribute("Sprinting") then
            STICK.slowSince = nil
            return
        end
        STICK.slowSince = STICK.slowSince or now
        if now - STICK.slowSince > 0.8 + ping() then
            STICK.slowSince = nil
            if cfg.stickFast < 104 then
                cfg.stickFast = cfg.stickFast + 13
                log(string.format("sprint didn't kick in - thumb goes %d px out now", cfg.stickFast))
            end
        end
    end
    -- compare where the game says you're going with where the thumb points, and correct what's left over
    local function checkStick(hum, v, frozen, now)
        if not (DOWN.stick and STICK.want) or frozen then STICK.moved = nil; return end
        local md = hum.MoveDirection
        if md.Magnitude > 0.3 then
            STICK.moved = nil
            local cam = yaw(workspace.CurrentCamera.CFrame.LookVector)
            local turning = STICK.cam and math.abs(wrap(cam - STICK.cam)) > 0.01
            STICK.cam = cam
            if not turning and STICK.last and math.abs(wrap(STICK.want - STICK.last)) < 0.06 then STICK.steady = (STICK.steady or 0) + 1 else STICK.steady = 0 end
            if STICK.steady > 9 then
                STICK.rot = clamp(STICK.rot + 0.12 * wrap(STICK.want - yaw(md)), -0.6, 0.6)
            end
            STICK.last = STICK.want
            return
        end
        STICK.moved = STICK.moved or now
        if now - STICK.moved > 0.8 then
            STICK.moved = nil
            STICK.bad = STICK.bad + 1
            STICK.try = (STICK.try or 0) % 4 + 1
            STICK.rot = 0
            if STICK.bad <= 14 then
                local out = {}
                for _, k in ipairs({ "Action", "Frozen", "KnockedUntil", "LockUntil", "Exhausted", "ShoveAt", "EmoteId", "Charging", "WhistleClip" }) do
                    out[#out + 1] = k .. "=" .. short(W.model:GetAttribute(k))
                end
                local hx, hy = stickHome()
                log(string.format("the stick does nothing - trying another spot | ring %.0f,%.0f | speed %.1f state %s | %s", hx, hy, hum.WalkSpeed,
                    tostring(hum:GetState().Name), table.concat(out, " ")))
            end
            fingerUp("stick")
            STICK.at = now
        end
    end

    -- your own fingers and the script's come in through the same door, this tells them apart
    connect(UIS.InputBegan, function(i)
        if i.UserInputType ~= Enum.UserInputType.Touch then return end
        local now, p = os.clock(), i.Position
        local best, bestD, k = nil, 1e9, nil
        for n, s in ipairs(TAP.sent) do
            local dx, dy = s.x - p.X, s.y - p.Y
            local exact = TAP.known and math.abs(dx - TAP.x) < 3 and math.abs(dy - TAP.y) < 3
            if (exact and now - s.t < 1.5) or (now - s.t < 0.25 and dx > -8 and dx < 120 and dy > -8 and dy < 120) then
                local d = math.abs(dx - TAP.x) + math.abs(dy - TAP.y)
                if d < bestD then best, bestD, k = s, d, n end
            end
        end
        if best then
            table.remove(TAP.sent, k)
            local dx, dy = best.x - p.X, best.y - p.Y
            if TAP.known and math.abs(dx - TAP.x) < 1.5 and math.abs(dy - TAP.y) < 1.5 then TAP.again = 0; return end
            if math.abs(dx - TAP.nx) < 1.5 and math.abs(dy - TAP.ny) < 1.5 then TAP.again = TAP.again + 1 else TAP.again = 1 end
            TAP.nx, TAP.ny = dx, dy
            if not TAP.known or TAP.again >= 3 then
                local off = math.abs(dx - TAP.x) + math.abs(dy - TAP.y)
                TAP.x, TAP.y, TAP.known, TAP.again = dx, dy, true, 0
                log(string.format("taps land %.0f px left and %.0f px up of where they're sent - aiming for that", dx, dy))
                if off > 4 then task.defer(allUp) end
            end
            return
        end
        local gui = pg:FindFirstChild("TouchControls")
        local onControl, names = false, {}
        pcall(function()
            for _, o in ipairs(pg:GetGuiObjectsAtPosition(p.X, p.Y)) do
                if #names < 5 then names[#names + 1] = o.Name end
                if o.Name == "StickRing" or o.Name == "StickKnob" then onControl = true end
                local x = o
                while x and x ~= gui and x ~= pg do
                    if FID[x.Name] and x.Parent == gui then onControl = true end
                    x = x.Parent
                end
            end
        end)
        -- the stick follows the first thumb that lands on the left side, on the ring or next to it
        local vs = workspace.CurrentCamera.ViewportSize
        if not onControl and gui and gui.Enabled and p.X < vs.X * 0.42 and p.Y > 60 and not (YOU.panel and YOU.panel(p)) then onControl = true end
        YOU.n = (YOU.n or 0) + 1
        if not onControl and p.X > vs.X * 0.42 and not (YOU.panel and YOU.panel(p)) then
            YOU.dragId, YOU.drag = i, now
        end
        if YOU.n <= 120 and not onControl then log(string.format("you touched %.0f,%.0f [%s]", p.X, p.Y, table.concat(names, " "))) end
        if onControl then
            YOU.ids[i] = true
            YOU.at = now
            if now - YOU.said > 5 then YOU.said = now; log(string.format("YOU touch %.0f,%.0f [%s] - you have control", p.X, p.Y, table.concat(names, " "))) end
        end
    end)
    connect(UIS.InputEnded, function(i)
        if YOU.ids[i] then YOU.ids[i] = nil; YOU.at = os.clock() end
        if YOU.dragId == i then YOU.dragId, YOU.drag, YOU.dragEnd = nil, nil, os.clock() end
    end)
    local function yours()
        if next(YOU.ids) and os.clock() - YOU.at > 25 then YOU.ids = {} end
        return next(YOU.ids) ~= nil or os.clock() - YOU.at < 1
    end

    -- ===== who is where =====
    local function field() return workspace:FindFirstChild("Athletes") end
    local function myModel()
        local f = field()
        local m = f and f:FindFirstChild(LP.Name) or LP.Character
        return m and f and m.Parent == f and m or nil
    end
    local function onlyBots()
        local f = field()
        if not f then return false end
        local mine = myModel()
        for _, m in ipairs(f:GetChildren()) do
            if m ~= mine and (m:GetAttribute("IsBot") == false or Players:GetPlayerFromCharacter(m) or Players:FindFirstChild(m.Name)) then
                return false, m.Name
            end
        end
        return true
    end
    local function ballPart()
        local v = workspace:FindFirstChild("BallView")
        local b = v and v:FindFirstChild("Football")
        return b and b:IsA("BasePart") and b or nil
    end

    local OLD = {}                 -- model -> last position, for its speed
    local RUN = {}
    local PLAY = { offense = nil, live = false, dir = {}, passer = nil, los = nil, snapAt = -10, held = nil, fly = nil, route = nil }

    -- the game slows everything down while somebody throws. your walk speed shows by how much
    local function timeScale(m, hum)
        local full = m:GetAttribute("Sprinting") and cfg.sprint or cfg.run
        if hum.WalkSpeed > 3 then W.scale = clamp(hum.WalkSpeed / full, 0.2, 1) end
        return W.scale
    end

    local function look(now)
        local mine, f, b = myModel(), field(), ballPart()
        local root = mine and mine:FindFirstChild("HumanoidRootPart")
        local hum = mine and mine:FindFirstChildOfClass("Humanoid")
        if not (root and hum and b) then return false end
        W.model, W.root, W.hum = mine, root, hum
        W.me, W.ball = root.Position, b.Position
        W.team = mine:GetAttribute("Team")
        W.stamina = mine:GetAttribute("Stamina") or 100
        W.frozen = mine:GetAttribute("Frozen") == true
        local st = serverNow()
        W.down = (mine:GetAttribute("KnockedUntil") or 0) > st
        timeScale(mine, hum)
        W.opp, W.mates, W.carrier = {}, {}, nil
        for _, m in ipairs(f:GetChildren()) do
            local r = m:FindFirstChild("HumanoidRootPart")
            if r then
                local p = r.Position
                local o = OLD[m]
                if not o then o = { p = p, t = now, v = Vector3.new(0, 0, 0) }; OLD[m] = o end
                local dt = now - o.t
                if dt >= 0.09 then
                    local v = flat(p - o.p) / dt / W.scale
                    if v.Magnitude > 45 then v = Vector3.new(0, 0, 0) end         -- moved to its place for the next play
                    o.v = o.v * 0.4 + v * 0.6
                    o.p, o.t = p, now
                end
                local e = { m = m, name = m.Name, p = p, v = o.v, team = m:GetAttribute("Team"), pos = m:GetAttribute("Position"),
                    down = (m:GetAttribute("KnockedUntil") or 0) > st, d = gap(p, W.me) }
                if m:GetAttribute("HasBall") == true or (PLAY.held == m.Name and not PLAY.fly) then
                    if not W.carrier or m:GetAttribute("HasBall") then W.carrier = e end
                end
                if m == mine then
                    e.me = true
                    W.self = e
                elseif e.team == W.team then
                    W.mates[#W.mates + 1] = e
                else
                    W.opp[#W.opp + 1] = e
                end
            end
        end
        return true
    end

    local function marker(name)
        local f = workspace:FindFirstChild("Field")
        local ms = f and f:FindFirstChild("Markers")
        local p = ms and ms:FindFirstChild(name)
        return p and p:IsA("BasePart") and p.Position.Z or nil
    end
    -- which way the offense goes: its quarterback stands behind the ball
    local function learnDirection()
        local los = marker("LineOfScrimmage")
        PLAY.los = los or W.ball.Z
        if not PLAY.offense then return end
        local far, best = nil, 6
        local all = { W.self }
        for _, l in ipairs({ W.mates, W.opp }) do for _, e in ipairs(l) do all[#all + 1] = e end end
        for _, e in ipairs(all) do
            local back = math.abs(e.p.Z - PLAY.los)
            if e.team == PLAY.offense and (e.pos == "QB" or math.abs(e.p.X - W.ball.X) < 14) and back > best then far, best = e, back end
        end
        local dir = nil
        if far then
            dir = far.p.Z > PLAY.los and -1 or 1
        else
            local fd = marker("FirstDown")
            if fd and los and math.abs(fd - los) > 2 then dir = fd > los and 1 or -1 end
        end
        if dir then
            PLAY.dir[PLAY.offense] = dir
            for _, e in ipairs(all) do if e.team and e.team ~= PLAY.offense then PLAY.dir[e.team] = -dir end end
        end
    end

    -- ===== what the server tells everybody: the ball, the play that's called =====
    local function heard(name, fn)
        local net = RS:FindFirstChild("Net")
        local r = net and net:FindFirstChild(name)
        if not r then log("no " .. name .. " in this game any more"); return end
        connect(r.OnClientEvent, function(...)
            local ok, err = pcall(fn, ...)
            if not ok then log(name .. " error: " .. tostring(err)) end
        end)
    end
    heard("Ball", function(t)
        if type(t) ~= "table" then return end
        local now = os.clock()
        PLAY.said = (PLAY.said or 0) + 1
        PLAY.over = false
        if PLAY.said <= 500 then log("BALL " .. short(t)) end
        if t.mode == "held" then
            local by, wasFlying = who(t.carrier), PLAY.fly
            PLAY.held, PLAY.fly = by, nil
            if wasFlying and PLAY.result then PLAY.result(wasFlying, by == LP.Name) end
            if PLAY.snapped then
                PLAY.passer, PLAY.snapped, PLAY.passerAt = by, false, now
                QB.state, QB.at = "look", now
            elseif wasFlying and by == LP.Name then
                S.catches = S.catches + 1
                log("CAUGHT IT")
            elseif wasFlying then
                log("caught by " .. tostring(by) .. (wasFlying.counted and " - not by you" or ""))
            end
            PLAY.live = true
        elseif t.mode == "dead" then
            if PLAY.live then log("play over" .. (t.holder and " - " .. tostring(who(t.holder)) .. " had it" or "")) end
            PLAY.over = true
            if PLAY.fly and PLAY.result then PLAY.result(PLAY.fly, false) end
            if RUN.try then
                -- touchdown = it worked, anything else that soon after = it didn't
                local won = PLAY.held == LP.Name and W.me and (PLAY.dir[W.team or ""] or 0) * W.me.Z > 150
                log(string.format("dodge %s s early: %s", RUN.try.k, won and "got past" or "stopped anyway"))
                dodged(RUN.try.k, won)
                RUN.try = nil
            end
            if PLAY.live and t.holder and who(t.holder) == LP.Name then
                local o = {}
                for _, e in ipairs(W.opp) do if e.d < 25 then o[#o + 1] = string.format("%s %.0f", e.name, e.d) end end
                log("stopped with it, near you: " .. table.concat(o, ", "))
            end
            PLAY.held, PLAY.fly, PLAY.live, PLAY.passer, PLAY.snapped, PLAY.man = nil, nil, false, nil, false, nil
            if typeof(t.pos) == "Vector3" then PLAY.spot = t.pos end
        elseif t.mode == "flight" and typeof(t.p0) == "Vector3" and typeof(t.v0) == "Vector3" then
            local dur, grav = tonumber(t.duration) or 1, tonumber(t.g) or 32
            local by = who(t.thrower)
            PLAY.held, PLAY.live = nil, true
            local vh = flat(t.v0).Magnitude
            if t.kind == "snap" then
                PLAY.snapped, PLAY.snapAt, PLAY.fly = true, now, nil
                S.plays = S.plays + 1
            elseif vh < 10 then
                PLAY.fly = nil                       -- tossed up to himself (that's how a spike starts)
                PLAY.held = by
                PLAY.toss = now
            else
                local before = PLAY.fly
                if t.tag == "batted" and before then before.batted = true; log("batted away") ; if PLAY.result then PLAY.result(before, false) end end
                -- everything about the throw: where it starts, how fast, how it falls and where it comes down
                local fly = { at = now, last = now, t = 0, by = by, kind = t.kind, dur = dur, g = grav, p0 = t.p0, v0 = t.v0, vh = vh,
                    u = flat(t.v0).Unit, bend = 0, sr = 0, st = 0.02 }
                if typeof(t.target) == "Vector3" then
                    -- a pass with spin ends up to the side of the straight line: spread that over the flight
                    local miss = flat(t.target - t.p0) - flat(t.v0) * dur
                    local side = miss.X * -fly.u.Z + miss.Z * fly.u.X
                    if math.abs(side) < 40 then fly.bend = side / dur ^ 2 end
                end
                fly.bend0 = fly.bend
                PLAY.fly = fly
                if by == LP.Name and QB.sent then
                    local went = vh * dur
                    log(string.format("MY THROW: wanted %.0f deg, camera %.0f, went %.0f | wanted %.0f studs with %.2f power, goes %.0f",
                        math.deg(QB.sent.yaw), math.deg(QB.sent.cam), math.deg(yaw(t.v0)), QB.sent.dist, QB.sent.power, went))
                    if QB.sent.power > 0.15 and went > 10 then QB.range = clamp(QB.range * 0.5 + 0.5 * went / QB.sent.power, 60, 190) end
                    -- how far the throw goes from where the camera looks, for the next one
                    local off = wrap(yaw(t.v0) - QB.sent.cam)
                    QB.off = QB.off + 0.5 * wrap(off - QB.off)
                    QB.sent = nil
                end
            end
        else
            PLAY.held, PLAY.fly = nil, nil           -- loose on the ground
            if type(t.bounce) == "table" and typeof(t.bounce.rest) == "Vector3" then PLAY.loose = { p = t.bounce.rest, at = now } end
        end
    end)
    heard("PlayCall", function(t)
        if type(t) ~= "table" then return end
        log("PLAY " .. short(t))
        if t.offense then PLAY.offense = t.offense end
        PLAY.live, PLAY.fly, PLAY.held, PLAY.passer, PLAY.route, PLAY.man, PLAY.loose = false, nil, nil, nil, nil, nil, nil
        PLAY.snapped, PLAY.toss, PLAY.wind, PLAY.line, PLAY.cut = false, nil, nil, nil, nil
        RUN.a, RUN.b, RUN.at = nil, nil, nil
        PLAY.call = t
        PLAY.fresh = os.clock()
        -- the center stands in front of the quarterback: that's the way they go
        local st = t.starts
        if type(st) == "table" and typeof(st.C) == "Vector3" and typeof(st.QB) == "Vector3" and math.abs(st.C.Z - st.QB.Z) > 4 then
            local dir = st.C.Z > st.QB.Z and 1 or -1
            PLAY.dir = { Home = t.offense == "Home" and dir or -dir, Away = t.offense == "Away" and dir or -dir }
            PLAY.los = PLAY.spot and math.abs(PLAY.spot.Z - st.C.Z) < 12 and PLAY.spot.Z or st.C.Z + dir * 2.4
            PLAY.sure = true
        else
            PLAY.sure = false
        end
    end)
    heard("Call", function(t)
        log("CALL " .. short(t))
        if type(t) == "table" and tostring(t.kind):lower():find("touchdown", 1, true) and t.team == W.team then S.tds = S.tds + 1 end
    end)
    heard("Fx", function(t)
        if type(t) ~= "table" then return end
        if (t.kind == "tackle" or t.kind == "grab" or t.kind == "grabdown") and who(t.by) == LP.Name then
            if t.kind ~= "grabdown" then S.tackles = S.tackles + 1 end
            log("MY " .. tostring(t.kind) .. " on " .. tostring(who(t.target)))
        end
    end)
    heard("Rejected", function(...) log("the game said no to: " .. short({ ... })) end)

    -- the route the game drew for you, if it's written as spots on the field
    local function routeOf(m)
        local all = PLAY.call and PLAY.call.routes
        local r = type(all) == "table" and m and all[m:GetAttribute("Position") or ""]
        if type(r) ~= "table" then return nil end
        local pts = {}
        for _, p in ipairs(r) do if typeof(p) == "Vector3" then pts[#pts + 1] = p end end
        return #pts > 0 and pts or nil
    end
    local function myRoute()
        local pts = routeOf(W.model)
        return pts and { pts = pts, i = 1 } or nil
    end

    -- where somebody will be in a few seconds: along his drawn route if he's still on it, otherwise straight on
    local WAY = {}
    local function ahead(e, seconds)
        if e.team ~= PLAY.offense or not PLAY.call then return e.p + e.v * seconds end
        local w = WAY[e.m]
        if not w or w.call ~= PLAY.call then
            w = { call = PLAY.call, pts = routeOf(e.m) or {}, i = 1 }
            WAY[e.m] = w
        end
        while w.pts[w.i] and gap(w.pts[w.i], e.p) < 5 do w.i = w.i + 1 end
        local p, i = e.p, w.i
        local left = math.max(e.v.Magnitude, 14) * seconds
        if not w.pts[i] then return e.p + e.v * seconds end
        while w.pts[i] and left > 0 do
            local to = flat(w.pts[i] - p)
            local d = to.Magnitude
            if d > left then return p + to.Unit * left end
            p, left, i = Vector3.new(w.pts[i].X, e.p.Y, w.pts[i].Z), left - d, i + 1
        end
        return p
    end

    -- ===== where a pass comes down =====
    -- t = seconds since the throw, at normal speed. the slow motion is counted in follow()
    local function onPath(t)
        local f = PLAY.fly
        local side = f.bend * t * t
        return Vector3.new(f.p0.X + f.v0.X * t - f.u.Z * side, f.p0.Y + f.v0.Y * t - f.g / 2 * t * t, f.p0.Z + f.v0.Z * t + f.u.X * side)
    end
    local function follow(now)
        local f = PLAY.fly
        if not f then return end
        f.t = f.t + (now - f.last) * W.scale
        f.last = now
        -- the ball you see says how far along it really is
        local rel = flat(W.ball - f.p0)
        local along = rel.X * f.u.X + rel.Z * f.u.Z
        if along > 6 then
            local seen = along / f.vh
            f.t = f.t + clamp(seen - f.t, -0.3, 0.3) * 0.5
            -- and if it drifts to a side more than the message said, believe the ball
            if not f.seen or seen - f.seen > 0.02 then
                f.seen = seen
                local side = rel.X * -f.u.Z + rel.Z * f.u.X - f.bend0 * seen * seen
                f.sr, f.st = f.sr + side * seen * seen, f.st + seen ^ 4
                f.bend = f.bend0 + f.sr / (f.st + 0.15)
            end
        end
    end
    -- high catches that keep failing = don't go up that high any more
    local HEIGHT = { high = 14, mid = 11.5, low = 9.5 }
    local function reachNow()
        if HEIGHT[cfg.jumpMode] then return HEIGHT[cfg.jumpMode] end
        return clamp(tonumber(KNOW.top) or cfg.jumpReach, 9.5, cfg.highest)
    end
    local function caught(fly, won)
        if not (fly and fly.counted and fly.how) then return end
        local c = KNOW.catch[fly.how] or { n = 0, won = 0 }
        c.n, c.won = c.n + 1, c.won + (won and 1 or 0)
        if c.n > 30 then c.n, c.won = c.n / 2, c.won / 2 end
        KNOW.catch[fly.how] = c
        -- went up near the limit: worked = try a bit higher next time. missed although it stood right = a bit lower
        if cfg.jumpMode == "auto" and fly.jumped and fly.jumped > reachNow() - 0.9 then
            local top = reachNow()
            local beaten = fly.batted or fly.t < fly.jumpT + 0.06          -- somebody got it before it was down to you
            if won or beaten then KNOW.top = top + 0.4 elseif (fly.off or 9) < 1.2 then KNOW.top = top - 0.7 end
            KNOW.top = clamp(KNOW.top or top, 9.5, cfg.highest)
            if KNOW.top ~= top then log(string.format("going up to %.1f from now on (was %.1f)", KNOW.top, top)) end
        end
        remember()
        log(string.format("%s catch %s (%.0f of %.0f so far)", fly.how, won and "worked" or "FAILED", c.won, c.n))
    end
    -- how long before the ball you have to press jump, by how high it is. from your log: 6 high after 0.13 s, 10.5
    -- after 0.32, 12 after 0.44. a bit early is fine (one was caught 3.4 below you), late isn't
    local function rise(high)
        if high <= 4.9 then return 0 end
        local up = clamp(high - 3 - 0.8, 0.3, 9.1)
        return (36 - math.sqrt(36 * 36 - 140 * up)) / 70 + 0.04
    end
    -- can somebody at "from" be at the ball at second t. early = be there this much before it
    local function timeAt(from, speed, t, early, v)
        local p = onPath(t)
        local to = flat(p - from)
        local dist = to.Magnitude
        local need = math.max(math.max(0, dist - 1.2) / speed, rise(p.Y))
        -- turning around costs a moment
        if v and dist > 3 then need = need + 0.09 * (1 - clamp(v:Dot(to.Unit) / speed, -1, 1)) end
        local left = t - PLAY.fly.t
        return { p = p, t = left, late = need + (early or 0) - left, at = t, need = need }
    end
    local function meet(from, speed, top, early, v)
        local f = PLAY.fly
        if not f then return nil end
        local best, t = nil, math.max(f.t, 0.05)
        while t < f.dur + 1 do
            local h = onPath(t).Y
            if h < 1 and t > f.dur * 0.5 then break end
            if h <= top and (h > 0) then
                local o = timeAt(from, speed, t, early, v)
                if o.late <= 0 then return o end
                if not best or o.late < best.late then best = o end
            end
            t = t + 0.02
        end
        return best
    end

    local function turnCamera(want, most)
        -- like your own thumb on the right side of the screen
        local err = wrap(want - yaw(workspace.CurrentCamera.CFrame.LookVector))
        if math.abs(err) < 0.02 then return err end
        if not DOWN.camera then
            if os.clock() - (QB.camUp or -9) < 0.05 then return err end
            local vs = workspace.CurrentCamera.ViewportSize
            fingerDown("camera", vs.X * 0.66, vs.Y * 0.38)
            QB.cx = 0
            return err
        end
        QB.cx = QB.cx + clamp(math.deg(err) / cfg.camera * 0.45, -(most or 45), most or 45)
        if math.abs(QB.cx) > 150 then
            fingerUp("camera")
            QB.camUp = os.clock()
            return err
        end
        fingerMove("camera", math.floor(QB.cx + 0.5), 0)
        return err
    end
    -- the camera follows along by itself, slowly, and never while you drag it
    local function look2(want, now)
        if not cfg.autoCam or QB.state ~= "look" then return end
        if YOU.drag and now - YOU.drag < 25 or now - (YOU.dragEnd or -9) < 1.5 then
            fingerUp("camera")
            return
        end
        local err = math.abs(wrap(want - yaw(workspace.CurrentCamera.CFrame.LookVector)))
        if DOWN.camera then
            if err < 0.12 then fingerUp("camera"); QB.camUp = now else turnCamera(want, 9) end
        elseif err > 0.5 and now - (QB.camUp or -9) > 0.25 then
            turnCamera(want, 9)
        end
    end

    -- ===== running somewhere =====
    local function fastOk(need)
        if W.stamina < 4 then W.tired = true elseif W.stamina > 16 then W.tired = false end
        return not W.tired and (need or W.stamina > 28)
    end
    -- how far you still slide after letting go of the stick
    local function slide()
        local v = Vector3.new(0, 0, 0)
        pcall(function() v = flat(W.root.AssemblyLinearVelocity) end)
        if v.Magnitude < 0.5 or v.Magnitude > 60 then return Vector3.new(0, 0, 0) end
        return v * 0.1
    end
    -- somebody holds you up on the way (half speed or less with him in front of you): push him. still stuck after
    -- that = step around him for a moment
    local STUCK = { since = nil }
    local function past(a)
        local v, now = W.self.v.Magnitude, os.clock()
        if STUCK.log and now - STUCK.log > 0.5 then
            log(string.format("after the push: speed %.0f", v))
            if v < 17 then STUCK.around = now end
            STUCK.log = nil
        end
        local front = nil
        for _, o in ipairs(W.opp) do
            if not o.down and o.d < 5.5 then
                local side = wrap(yaw(flat(o.p - W.me)) - a)
                if math.abs(side) < 1.1 then front = { o = o, side = side } end
            end
        end
        if not front then STUCK.since = nil; return a end
        if STUCK.around and now - STUCK.around < 0.45 then return a + (front.side > 0 and -1.1 or 1.1) end
        if v < 17 and STICK.fast and STICK.want then
            STUCK.since = STUCK.since or now
            if now - STUCK.since > 0.3 and press("PUSH", 1) then
                S.pushes = (S.pushes or 0) + 1
                log(string.format("%s holds me up (speed %.0f) - pushing", front.o.name, v))
                STUCK.log, STUCK.since = now, nil
            end
        else
            STUCK.since = nil
        end
        return a
    end
    -- go to a spot and be standing on it, not running past it
    local function standOn(p)
        local will = W.me + slide()
        local off = gap(p, will)
        if off < 0.55 then steer(nil); return off end
        local d = gap(p, W.me)
        local a = yaw(flat(p - will))
        steer(d > 8 and past(a) or a, fastOk(true) and d > 5)
        return off
    end
    -- running jump: wait a few steps behind the spot, start early enough and be on it together with the ball, at full
    -- speed and already heading the right way. a jump from standing costs half a second after the catch
    local function travel(left, now0)
        -- how far you get in this time, with this much speed to start with
        local t = math.max(0, left)
        return now0 * 0.12 * (1 - math.exp(-t / 0.12)) + cfg.sprint * (t - 0.12 * (1 - math.exp(-t / 0.12)))
    end
    local function laneShut(spot)
        local to = flat(spot - W.me)
        local len = to.Magnitude
        if len < 0.5 then return false end
        for _, o in ipairs(W.opp) do
            if not o.down then
                local rel = flat(o.p + o.v * 0.1 - W.me)
                local ahead = rel:Dot(to.Unit)
                if ahead > 0.3 and ahead < len + 1 and (rel - to.Unit * ahead).Magnitude < cfg.lane then return true end
            end
        end
        return false
    end
    local function runUp(fly, spot, left, lag, way)
        local dir = towards(way)
        -- the server sees you a little behind where you are, so be that much further
        local rel = flat(spot + dir * (28 * lag) - W.me)
        local ahead = rel:Dot(dir)                       -- this much is left to the spot, along the way
        local side = (rel - dir * ahead).Magnitude
        local v = W.self.v
        if not fly.go then
            local far = travel(left - lag, 0)
            if far <= math.max(ahead, 0.5) and side < 3.5 and ahead > 0.5 then
                fly.go = os.clock()
            else
                local wait = spot - dir * cfg.runup
                if gap(wait, W.me + slide()) < 0.7 then steer(nil) else
                    local d = gap(wait, W.me)
                    steer(yaw(flat(wait - (W.me + slide()))), fastOk(true) and d > 5)
                end
                return math.max(0, gap(spot, W.me) - far)
            end
        end
        -- on the way: straight over the spot. too fast = jog
        local will = travel(left, math.max(0, v:Dot(dir)))
        local aim = spot + dir * 5
        steer(ahead > 0 and yaw(flat(aim - W.me)) or way, fastOk(true) and will < ahead + 1.6)
        return math.max(math.abs(ahead - will) - 0.5, side * 0.5)
    end
    local function goTo(p, need, stop)
        local d = gap(p, W.me)
        if d < (stop or 1.5) then steer(nil); return d end
        steer(yaw(flat(p - W.me)), fastOk(need) and d > 3)
        return d
    end

    local function nearest(list, p)
        local best, bd = nil, 1e9
        for _, e in ipairs(list) do
            local d = gap(e.p, p)
            if not e.down and d < bd then best, bd = e, d end
        end
        return best, bd
    end
    -- ===== with the ball: try directions in two steps, take the one that gets furthest before somebody is there =====
    local function openField(dirZ, myspeed)
        -- two steps: a first direction for half a second, then a second one. everybody has to turn first (you too), and
        -- they run to where you're going to be. nearer than 3.8 = he has you
        local STEP = 0.1
        local bestA, bestS, bestT = nil, -1e9, 9
        local n = #W.opp
        local up = dirZ > 0 and math.pi / 2 or -math.pi / 2
        local mx, mz = W.self.v.X, W.self.v.Z
        for i = -9, 9 do
            local a = up + i * math.pi / 14
            for j = -1, 1 do
                local b = j == 0 and a or up + j * 0.35
                local x, z, vx, vz = W.me.X, W.me.Z, mx, mz
                local ox, oz, ovx, ovz = {}, {}, {}, {}
                for k, o in ipairs(W.opp) do ox[k], oz[k], ovx[k], ovz[k] = o.p.X, o.p.Z, o.v.X, o.v.Z end
                local t, hit, danger = 0, false, 0
                while t < 2.0 and not hit do
                    t = t + STEP
                    local c = t < 0.55 and a or b
                    vx = vx + (math.cos(c) * myspeed - vx) * 0.5
                    vz = vz + (math.sin(c) * myspeed - vz) * 0.5
                    x, z = x + vx * STEP, z + vz * STEP
                    if math.abs(x) > cfg.side + 2 then hit = true; break end
                    if z * dirZ > 152 then break end
                    for k = 1, n do
                        local o = W.opp[k]
                        if not o.down or t > 0.9 then
                            local dx, dz = x - ox[k], z - oz[k]
                            local d = math.sqrt(dx * dx + dz * dz)
                            if d < 3.8 and t > 0.15 then hit = true; break end
                            if d < 8 then danger = danger + (8 - d) * STEP end
                            local lead = math.min(d / 31, 0.8)
                            local tx, tz = dx + vx * lead, dz + vz * lead
                            local m = math.sqrt(tx * tx + tz * tz) + 0.01
                            ovx[k] = ovx[k] + (tx / m * 30.5 - ovx[k]) * 0.45
                            ovz[k] = ovz[k] + (tz / m * 30.5 - ovz[k]) * 0.45
                            ox[k], oz[k] = ox[k] + ovx[k] * STEP, oz[k] + ovz[k] * STEP
                        end
                    end
                end
                local home = z * dirZ > 152
                local s = (z - W.me.Z) * dirZ - danger * 5 + (home and 40 or hit and 0 or 16)
                if RUN.a and RUN.b then
                    s = s - math.abs(wrap(a - RUN.a)) * 6
                end
                if s > bestS then bestA, bestS, bestT, RUN.nb = a, s, hit and t or 9, b end
            end
        end
        RUN.b = RUN.nb
        return bestA, bestT
    end
    local function runDir(dirZ)
        if not RUN.at or os.clock() - RUN.at > 0.1 then
            RUN.at = os.clock()
            RUN.a, RUN.t = openField(dirZ, fastOk(true) and cfg.sprint or cfg.run)
        end
        return RUN.a
    end
    local function runBall(dirZ)
        steer(runDir(dirZ), fastOk(true))
        S.status = "running with it"
        local _, close = nearest(W.opp, W.me)
        if close < 40 then ability("speed", "running with it") end
        if close < 9 then ability("contact", "somebody's on you") end
        -- did the last one work? still on your feet with nobody hanging on a second later
        if RUN.try and os.clock() - RUN.try.at > 1.1 then
            log(string.format("dodge %s s early: got past", RUN.try.k))
            dodged(RUN.try.k, true)
            RUN.try = nil
        end
        if not RUN.lead then RUN.lead = dodgeLead() end
        for _, o in ipairs(W.opp) do
            if not o.down and o.d < 14 then
                local to = flat(W.me - o.p)
                local closing = to.Magnitude > 0.1 and (o.v - W.self.v):Dot(to.Unit) or 0
                if o.d < 3.4 or (closing > 1 and (o.d - 3) / closing < tonumber(RUN.lead)) then       -- on you in a moment
                    if press("DODGE", 0.9) then
                        S.status = "dodging"
                        log(string.format("dodging %s, %.1f away, closing %.0f, %s s early", o.name, o.d, closing, RUN.lead))
                        if not RUN.try then RUN.try = { k = RUN.lead, at = os.clock() } end
                        RUN.lead = nil
                    end
                    break
                end
            end
        end
    end

    -- ===== quarterback =====
    QB.off = 0                     -- how far a throw goes from where the camera looks
    QB.range = 108                 -- studs a full-power bullet goes, from the throws in your log
    local function rate(e, dirZ, full)
        -- where he'll be when it gets there: the hold is in slow motion, the flight isn't
        local p, dist = e.p, gap(e.p, W.me)
        for _ = 1, 3 do
            local hold = clamp(dist / QB.range, 0.1, 1) * full
            p = ahead(e, hold * 0.35 + dist / 78)
            p = Vector3.new(clamp(p.X, -cfg.side, cfg.side), p.Y, clamp(p.Z, -192, 192))
            dist = gap(p, W.me)
        end
        local t = dist / 78
        local room = 20
        local u = flat(p - W.me).Unit
        for _, o in ipairs(W.opp) do
            local q = o.p + o.v * (t * 0.5)
            room = math.min(room, gap(q, p))
            local rel = q - W.me
            local along = rel.X * u.X + rel.Z * u.Z
            if along > 4 and along < dist * 0.45 then
                room = math.min(room, math.abs(rel.X * -u.Z + rel.Z * u.X) * 2)        -- standing in the way
            end
        end
        -- one of your own right in front of you would get it instead
        for _, o in ipairs(W.mates) do
            local rel = o.p - W.me
            local along = rel.X * u.X + rel.Z * u.Z
            if o.m ~= e.m and along > 1 and along < 30 and math.abs(rel.X * -u.Z + rel.Z * u.X) < 4 then room = math.min(room, 3) end
        end
        local gain = (p.Z - PLAY.los) * dirZ
        local s = room + clamp(gain, -10, 45) * 0.12
        if dist > QB.range * 0.97 or dist < 8 then s = s - 30 end
        return s, p, dist, room
    end
    local function quarterback(now, dirZ)
        local since = now - (PLAY.passerAt or now)
        local rusher, rd = nearest(W.opp, W.me)
        local full = W.model:GetAttribute("ChargeFull") or 0.95
        if type(full) ~= "number" or full < 0.3 or full > 3 then full = 0.95 end
        if QB.state == "look" then
            local best, bs, bp, bd, br = nil, -1e9, nil, nil, nil
            for _, e in ipairs(W.mates) do
                if not e.down and (e.p.Z - PLAY.los) * dirZ > -4 then
                    local s, p, dist, room = rate(e, dirZ, full)
                    if s > bs then best, bs, bp, bd, br = e, s, p, dist, room end
                end
            end
            local hurry = rd < 11
            local bar = hurry and cfg.open * 0.55 or cfg.open - math.max(0, since - 2.5) * 1.2
            if best and bs > bar and (since > cfg.wait or hurry) and buttons().PASS then
                QB.state, QB.to, QB.at, QB.t0 = "turn", best.m, now, nil
                log(string.format("throwing to %s: %.0f studs, %.0f room, rusher %.0f away", best.name, bd, br, rd))
            elseif since > cfg.scramble or (rd < 6 and since > cfg.wait) then
                runBall(dirZ)
                S.status = "nobody open - running"
                return
            else
                -- keep away from whoever is coming, but stay behind the line
                if rusher and rd < 16 then
                    local away = flat(W.me - rusher.p).Unit
                    -- sideways when you're deep enough already, every step back makes the throw longer
                    local deep = (PLAY.los - W.me.Z) * dirZ
                    local z = clamp(away.Z, -0.4, 0.4)
                    if deep > 30 and z * dirZ < 0 then z = 0.15 * dirZ end
                    local x = math.abs(away.X) > 0.25 and away.X or (W.me.X > 0 and -0.6 or 0.6)
                    steer(yaw(Vector3.new(x, 0, z)), false)
                else
                    steer(nil)
                end
                if best then turnCamera(yaw(flat(bp - W.me))) end
                S.status = "looking for somebody open"
                return
            end
        end
        local to = nil
        for _, e in ipairs(W.mates) do if e.m == QB.to then to = e end end
        if not to then allUp(); return end
        local _, p, dist = rate(to, dirZ, full)
        local want = yaw(flat(p - W.me))
        local err = turnCamera(wrap(want - QB.off))
        local power = clamp(dist / QB.range, 0.08, 1)
        if QB.state == "turn" then
            steer(nil)
            S.status = "turning to " .. to.name
            if math.abs(err) < 0.2 or now - QB.at > 0.7 then
                local b = buttons().PASS
                if not b then allUp(); return end
                fingerUp(b.name)
                fingerDown(b.name, b.x, b.y)
                QB.state, QB.t0, QB.finger = "hold", now, b.name
            end
            return
        end
        S.status = string.format("throwing to %s", to.name)
        local held = now - QB.t0
        if held >= power * full - 0.02 and (math.abs(err) < 0.05 or held > power * full + 0.12) then
            QB.sent = { yaw = want, cam = yaw(workspace.CurrentCamera.CFrame.LookVector), dist = dist, power = clamp(held / full, 0, 1) }
            fingerUp(QB.finger)
            fingerUp("camera")
            QB.state, QB.at = "sent", now
            S.throws = S.throws + 1
            log(string.format("let go after %.2f s (%.2f power), %.0f deg off", held, held / full, math.deg(err)))
        end
    end

    -- a teammate has it and is running: get between him and whoever is closest
    local function blockFor(c)
        local o, d = nearest(W.opp, c.p)
        if not o then steer(nil); return end
        S.status = "blocking " .. o.name
        goTo(o.p + (c.p - o.p) * 0.3, d < 20, 2)
        if o.d < 5 then press("PUSH", 0.8) end
    end

    -- ===== receiver, before the throw =====
    local OPEN = {}
    local function receiver(now, dirZ)
        -- the center, and whoever the play says blocks, stays with the quarterback until the ball is gone
        local pos = W.self.pos
        if W.carrier and W.carrier.name == PLAY.passer and ((pos == "C" and now - (PLAY.passerAt or 0) < 1.6) or (type(PLAY.call and PLAY.call.blocks) == "table" and PLAY.call.blocks[pos or ""])) then
            blockFor(W.carrier)
            return
        end
        -- is he about to throw? he throws to where you'll be if you keep going like this, so keep going like this
        local c = W.carrier
        if c and not PLAY.wind then
            local ch = c.m:GetAttribute("Charging")
            local why = type(ch) == "string" and ch ~= "" and "charging " .. ch or PLAY.toss and "tossed it up" or nil
            if why then PLAY.wind = now; log(string.format("%s is winding up (%s) %.1f s after the snap", c.name, why, now - PLAY.snapAt)) end
        end
        if PLAY.route == nil then
            local r = myRoute()
            local room = 188 - PLAY.los * dirZ
            if room >= cfg.deep and pos ~= "C" then
                r = nil
            elseif r then
                -- no coming back at the end of it
                for i = 2, #r.pts do
                    if (r.pts[i].Z - r.pts[i - 1].Z) * dirZ < -2 then
                        for k = #r.pts, i, -1 do r.pts[k] = nil end
                        break
                    end
                end
            end
            PLAY.route = r or false
            log(r and "running the drawn route" or string.format("going deep, %.0f studs of room", room))
        end
        local r = PLAY.route
        while r and r.pts[r.i] and gap(r.pts[r.i], W.me) < 3.5 do r.i = r.i + 1 end
        if r and r.pts[r.i] and not PLAY.wind then
            S.status = "running the route"
            goTo(r.pts[r.i], false, 1)
            return
        end
        -- straight and fast. which way: where the spot the ball would come down on is free and inside the field
        if not OPEN.at or now - OPEN.at > 0.2 or PLAY.line == nil then
            OPEN.at = now
            local straight = dirZ > 0 and math.pi / 2 or -math.pi / 2
            local run = 27
            local held = PLAY.line
            if PLAY.wind and not held and W.self.v.Magnitude > 12 then held = yaw(W.self.v) end
            local best, bs = straight, -1e9
            for k = -13, 13 do
                local a = straight + math.rad(k * 7)
                local s = -math.abs(k) * 0.55
                for _, t in ipairs({ 1, 1.75 }) do
                    local p = W.me + towards(a) * (run * t)
                    local room = 24
                    for _, o in ipairs(W.opp) do room = math.min(room, gap(o.p + o.v * (t * 0.5), p)) end
                    s = s + room * 0.4
                    if math.abs(p.X) > cfg.side - 5 then s = s - 25 - (math.abs(p.X) - cfg.side) * 0.5 end
                    if p.Z * dirZ > 189 then s = s - 25 - (p.Z * dirZ - 189) * 0.5 end
                    for _, m in ipairs(W.mates) do
                        if not c or m.m ~= c.m then s = s - math.max(0, 16 - gap(m.p + m.v * t, p)) * 0.4 end
                    end
                end
                -- somebody in the way: running into him costs half your speed
                for _, o in ipairs(W.opp) do
                    if not o.down and o.d < 26 then
                        local rel = o.p - W.me
                        local rv = o.v - towards(a) * 30
                        local vv = rv.X * rv.X + rv.Z * rv.Z
                        local tt = clamp(-(rel.X * rv.X + rel.Z * rv.Z) / math.max(vv, 1), 0, 0.9)
                        local miss = math.sqrt((rel.X + rv.X * tt) ^ 2 + (rel.Z + rv.Z * tt) ^ 2)
                        if tt > 0.02 and miss < 6 then s = s - (6 - miss) * 6 end
                    end
                end
                -- changing your mind while he throws is worse than a slightly worse line
                if held then s = s - math.abs(wrap(a - held)) * (PLAY.wind and 45 or 9) end
                if s > bs then best, bs = a, s end
            end
            PLAY.line = best
        end
        -- somebody good stays between you and the end zone. then deep is dead: cut away from him and be open short
        if not PLAY.wind and now - PLAY.snapAt > 1.2 then
            local over = nil
            for _, o in ipairs(W.opp) do
                local ahead = (o.p.Z - W.me.Z) * dirZ
                if not o.down and ahead > -4 and ahead < 34 and math.abs(o.p.X - W.me.X) < 8 + ahead * 0.4 and o.v.Z * dirZ > -14 then over = o end
            end
            if over and not PLAY.cut then
                PLAY.cut = now
                log(string.format("%s stays on top of me (%.0f ahead) - cutting", over.name, (over.p.Z - W.me.Z) * dirZ))
            end
        end
        if PLAY.cut and not PLAY.wind then
            if not OPEN.cutAt or now - OPEN.cutAt > 0.35 or not OPEN.p or OPEN.play ~= PLAY.call then
                OPEN.cutAt, OPEN.play = now, PLAY.call
                local best, bs = nil, -1e9
                for ring = 1, 2 do
                    for i = 0, 15 do
                        local p = W.me + towards(i * math.pi / 8) * (ring * 13)
                        local room = 24
                        for _, o in ipairs(W.opp) do room = math.min(room, gap(o.p + o.v * 0.3, p)) end
                        local dp = (p.Z - PLAY.los) * dirZ
                        local s = room - math.max(0, 10 - dp) * 0.6 + clamp(dp, 0, 60) * 0.12
                        if math.abs(p.X) > cfg.side - 6 or p.Z * dirZ > 190 then s = s - 40 end
                        local _, mate = nearest(W.mates, p)
                        if mate < 14 then s = s - (14 - mate) end
                        if OPEN.p and gap(OPEN.p, p) < 9 then s = s + 3 end
                        if s > bs then best, bs = p, s end
                    end
                end
                OPEN.p = best
            end
            S.status = "getting open"
            PLAY.line = yaw(flat(OPEN.p - W.me))
            steer(PLAY.line, fastOk(false))
            return
        end
        S.status = PLAY.wind and "holding the line" or "going deep"
        steer(PLAY.wind and PLAY.line or past(PLAY.line), fastOk(PLAY.wind ~= nil))
    end

    -- ===== the ball is in the air =====
    PLAY.result = caught
    local function goCatch(now, dirZ)
        local fly = PLAY.fly
        local offense = W.team == PLAY.offense
        local speed = fastOk(true) and cfg.sprint * 0.97 or cfg.run
        local lag = ping() * W.scale                 -- in slow motion your ping costs less
        local v = W.self.v

        -- it went by within reach: that's a catch, the server just hasn't said so yet. start running
        if fly.had and now - fly.had < 0.5 / W.scale and offense then
            S.status = "got it, running"
            steer(runDir(dirZ), fastOk(true))
            return true
        end
        -- easy catch first, but only when none of them can get to the ball anywhere before that
        local easy = offense and meet(W.me, speed, cfg.easy, lag * 0.5, v) or nil
        if easy and easy.late > 0 then easy = nil end
        for _, o in ipairs(W.opp) do
            if easy and not o.down then
                local first = meet(o.p, 31, 9, 0, o.v)
                if first and first.late < 0.1 and first.at <= easy.at + 0.03 then easy = nil end
            end
        end
        -- otherwise the first spot on its way where you can get up to it: whoever is there first gets it. once picked it
        -- stays picked. moving along with the ball means jumping at nothing
        local mine = easy
        local up = fly.jumpAt and now - fly.jumpAt < 0.75 / W.scale and fly.pick and fly.t < fly.pick + 0.05
        if up then
            -- on the way up: nothing else matters now
            mine = timeAt(W.me, speed, fly.pick, 0, v)
            mine.late = math.min(mine.late, 0)
            easy = nil
        elseif easy then
            fly.pick = nil
        else
            local first = meet(W.me, speed, reachNow(), lag * 0.5, v)
            local kept = fly.pick and fly.pick > fly.t and timeAt(W.me, speed, fly.pick, 0, v) or nil
            if kept and (kept.t < 0.45 or not first or first.at > fly.pick - 0.06) and (kept.late < 0.1 or W.me.Y > 3.6) then
                mine = kept
            else
                mine = first
                fly.pick = first and first.late <= 0 and first.at or nil
            end
        end
        if not mine then return false end
        if mine.t > 0.1 and not up then fly.how = mine.p.Y > 9.5 and "high" or mine.p.Y > 6.2 and "middle" or "low" end
        if not fly.spot or gap(fly.spot, mine.p) > 6 then
            fly.said = (fly.said or 0) + 1
            if fly.said <= 6 then
                log(string.format("%s from %s: spot %.0f,%.0f ball %.1f high in %.2f s, I need %.2f s | %s | ping %.0f ms", tostring(fly.kind), tostring(fly.by),
                    mine.p.X, mine.p.Z, mine.p.Y, mine.t, mine.need, easy and "standing" or "early", ping() * 1000))
            end
            fly.spot = mine.p
        end
        -- somebody on your team who is clearly closer takes it
        local mate = 1e9
        for _, e in ipairs(W.mates) do
            if not e.down and e.name ~= fly.by then
                local o = meet(e.p, cfg.sprint * 0.95, cfg.jumpReach, 0, e.v)
                if o then mate = math.min(mate, o.need) end
            end
        end
        if not up and (offense and mate + 0.5 < mine.need and mine.late > 0.1) or (mine.late > 0.9 and not offense and not up) then return false end
        S.status = string.format("going to the ball (%s)", mine.late <= 0 and "in time" or string.format("%.1fs late", mine.late))
        if offense and not fly.counted then fly.counted = true; S.passes = S.passes + 1 end
        local d = gap(mine.p, W.me)
        -- early? then hang back a few steps and run through the spot, that's a running start with the ball
        local through = offense and easy and mine.t < 1.6 and mine.t - mine.need > 0.12 and math.abs(mine.p.X) < cfg.side - 4
        if through then
            local up = Vector3.new(0, 0, dirZ)
            local back = clamp((mine.t - lag * 0.5) * 20, 0, 4)
            local wait = mine.p - up * back
            local dw = gap(wait, W.me)
            if dw < 1 then steer(yaw(up), false) else steer(yaw(flat(wait - W.me)), fastOk(true) and dw > 6) end
        else
            -- time for a run-up? only on offense, there's nothing to run to otherwise
            local ride = nil
            if offense and cfg.runup > 0 and not easy and fly.pick then
                if not fly.way or not (fly.go or up or fly.waits and gap(fly.for_ or mine.p, mine.p) < 3) then
                    -- already coming from the right side: keep that line. otherwise back up and turn first
                    local a = d > cfg.runup and yaw(flat(mine.p - W.me)) or nil
                    if not a or math.abs(wrap(a - yaw(Vector3.new(0, 0, dirZ)))) > cfg.turn then a = runDir(dirZ) end
                    fly.way, fly.for_ = a, mine.p
                end
                local wait = mine.p - towards(fly.way) * cfg.runup
                local need = math.max(0, gap(wait, W.me) - 0.8) / speed + lag * 0.5
                if fly.go or fly.waits or mine.t - need > cfg.runup / 30 + 0.08 then ride = true end
                -- not with a defender in the lane, he'd hold you up on the way. then just get there first
                if ride and not fly.go and laneShut(mine.p) then ride = false; fly.waits, fly.way = nil, nil end
            end
            if ride then
                fly.waits = true
                fly.there = runUp(fly, mine.p, mine.t, lag * 0.5, fly.way)
            else
                fly.there = nil
                standOn(mine.p)
            end
        end
        if mine.late > 0.05 and mine.late < 1 and d > 10 then ability("speed", "late for the pass") end

        -- when is it closest to you, if you keep going like this
        local best, bt = 1e9, nil
        for k = 0, 30 do
            local t = k * 0.02
            local q = onPath(fly.t + t)
            local move = v * math.min(t, d / math.max(v.Magnitude, 8))
            local off = gap(q, W.me + move)
            if off < best and q.Y > 0 then best, bt = off, t end
        end
        local p = onPath(fly.t + (bt or 0))
        local _, rival = nearest(W.opp, W.me)
        local early = cfg.jumpEarly + lag * 0.5
        if fly.pick then
            -- up at the right moment for how high it'll be
            local left = mine.t
            -- what's left to the spot when the ball gets there
            local closing = d > 0.3 and v:Dot(flat(mine.p - W.me).Unit) or 0
            local there = fly.there or math.max(0, d - math.max(0, closing) * left)
            local o = nearest(W.opp, W.me)
            if W.me.Y < 3.6 and rise(mine.p.Y) > 0 and left <= rise(mine.p.Y) + lag * 0.5 + cfg.jumpShift and there < 3 then
                if press("JUMP", 0.5) then
                    fly.jumpAt, fly.jumped, fly.off, fly.jumpT = now, mine.p.Y, there, fly.pick
                    log(string.format("jumping for it (%s): ball %.1f high in %.2f s, %.1f to the side | nearest defender %s", fly.go and "running" or fly.waits and "run-up" or "standing", mine.p.Y, left, there,
                        o and string.format("%.0f away, %.0f high", o.d, o.p.Y) or "none"))
                end
                if tostring(W.model:GetAttribute("KitBasic")) == "Mossd" then ability("jump", "going up for it") end
            end
            bt = nil
        end
        if bt and bt > 0.05 and bt < early and best < 3 and p.Y <= reachNow() + 0.7 and (p.Y > 6.2 or (rival < 6 and p.Y > 5.4)) then
            if press("JUMP", 0.7) then log(string.format("jumping: ball %.1f high in %.2f s, %.1f to the side", p.Y, bt, best)) end
            if tostring(W.model:GetAttribute("KitBasic")) == "Mossd" then ability("jump", "going up for it") end
        end
        -- too far to run: a dive covers about 6 studs more than running. aim it at the ball's last stretch
        if W.me.Y < 4.5 and mine.late > 0.06 and now - (COOL.JUMP or -9) > 0.8 then
            local dive, dt = nil, nil
            local t = 0.12
            while t < 0.42 do
                local q = onPath(fly.t + t)
                if q.Y < 0.8 then break end
                if q.Y < 6 then
                    local far = gap(q, W.me) - 2.2
                    local runs = math.max(0, v:Dot(flat(q - W.me).Unit)) * t + 0.5
                    if far > runs and far < 1.5 + math.min(45 * t, 13) then dive, dt = q, t end
                end
                t = t + 0.02
            end
            if dive then
                steer(yaw(flat(dive - W.me)), true)
                if press("DIVE", 1) then log(string.format("diving: ball %.1f high, %.1f studs away in %.2f s", dive.Y, gap(dive, W.me), dt)) end
            end
        end
        if best < 9 and (bt == 0 or fly.pick and mine.t < 0.02) and not fly.past then
            fly.past = true
            local up = p.Y - W.me.Y
            log(string.format("ball came past: %.1f high, %.1f to the side, you at height %.1f, speed %.0f", p.Y, best, W.me.Y, v.Magnitude))
            if best < 2.5 and up > -3.5 and up < 2.2 then fly.had = now end
        end
        return true
    end

    -- ===== defense =====
    local function chase(e)
        -- run to where he'll be, not to where he is
        local speed = fastOk(true) and cfg.sprint or cfg.run
        local p = e.p
        -- he's going to turn up the field, so count on that more than on where he runs right now
        local way = PLAY.dir[PLAY.offense or "?"] or 0
        local v = e.v.Magnitude > 8 and (e.v * 0.65 + Vector3.new(0, 0, way * e.v.Magnitude * 0.35)) or e.v
        for _ = 1, 5 do p = e.p + v * math.min(gap(p, W.me) / speed, 3) end
        local d = e.d
        S.status = string.format("after %s (%.0f)", e.name, d)
        steer(yaw(flat(p - W.me)), fastOk(true))
        if d < cfg.tackle then
            if not press("TACKLE", 0.45) then press("DIVE", 1.2) end
        elseif d < cfg.dive then
            local to = flat(W.me - e.p).Unit
            if (e.v - W.self.v):Dot(to) < 14 then press("DIVE", 1.4) end
        end
    end
    local function cover(now, dirZ)
        -- dirZ = the way they go. everybody takes the receiver he's closest to
        local man = nil
        for _, o in ipairs(W.opp) do if o.m == PLAY.man and o.name ~= PLAY.passer then man = o end end
        if not man then
            local bs = 1e9
            for _, o in ipairs(W.opp) do
                local back = (o.p.Z - PLAY.los) * dirZ < -9          -- that one is the quarterback
                if o.name ~= PLAY.passer and not back then
                    local _, other = nearest(W.mates, o.p)
                    local s = o.d - math.min(other, 25) * 0.6
                    if s < bs then man, bs = o, s end
                end
            end
            if PLAY.live and man then PLAY.man = man.m end
        end
        if not man then steer(nil); S.status = "nobody to cover"; return end
        S.status = "covering " .. man.name
        -- half a second ahead on his route, a step on their goal's side
        local spot = ahead(man, 0.45) + Vector3.new(0, 0, dirZ * cfg.cushion)
        local c = W.carrier
        if c and now - PLAY.snapAt > 5.5 and c.d < 30 then chase(c); return end
        goTo(spot, man.v.Magnitude > 18 or gap(spot, W.me) > 9, 2)
    end
    -- ===== playing =====
    local ROW = { at = -10 }
    local lastThink = -10
    connect(RunService.Heartbeat, function()
        if not alive then return end
        local ok, err = pcall(function()
            local now = os.clock()
            if now - lastThink < 0.03 then return end
            lastThink = now
            if not cfg.on then allUp(); S.status = "off"; return end
            if not myModel() then allUp(); S.status = "join a team"; return end
            local bots, who = onlyBots()
            if not bots then
                if S.real ~= who then S.real = who; log("real player on the field (" .. tostring(who) .. ") - hands off") end
                allUp()
                S.status = "real players here - hands off"
                return
            end
            if S.real then S.real = nil; log("only bots now - playing") end
            if not look(now) then allUp(); S.status = "waiting for the match"; return end
            if yours() then allUp(); S.status = "you have control"; return end
            if next(buttons()) == nil and not W.frozen then
                allUp()
                S.status = "buttons are hidden - close the menu"
                return
            end

            if not PLAY.sure and (W.frozen or not PLAY.dir[W.team or "?"]) then learnDirection() end
            follow(now)
            local c = W.carrier
            -- started in the middle of a play, or they picked it off: whoever has it is the offense
            if c and c.team and (not PLAY.offense or (c.team ~= PLAY.offense and PLAY.live)) then
                PLAY.offense = c.team
                PLAY.passer, PLAY.call, PLAY.route = nil, nil, false        -- the drawn routes are over now
                log("ball is with " .. c.team .. " now")
                if not PLAY.dir[c.team] then learnDirection() end
            end
            local dirZ = PLAY.dir[PLAY.offense or "?"]
            checkStick(W.hum, W.self.v, W.frozen or W.down, now)
            checkSprint(W.model, now)
            kitButton()

            if now - ROW.at > 0.4 then
                ROW.at = now
                ROW.n = (ROW.n or 0) + 1
                if ROW.n <= 2200 and (PLAY.live or ROW.n % 8 == 0) then
                    log(string.format("  . me %.0f,%.0f,%.0f v %.0f %s %s | ball %.0f,%.0f,%.0f %s | off %s dir %s los %.0f | %s | stick %s game %s cam %.0f fix %.0f | stamina %.0f slow %.2f",
                        W.me.X, W.me.Y, W.me.Z, W.self.v.Magnitude, tostring(W.team), tostring(W.self.pos), W.ball.X, W.ball.Y, W.ball.Z,
                        PLAY.fly and "FLYING" or c and (c.me and "MINE" or c.name) or "loose", tostring(PLAY.offense), tostring(dirZ), PLAY.los or 0, S.status,
                        STICK.want and string.format("%.0f%s", math.deg(STICK.want), STICK.fast and "!" or "") or "-",
                        W.hum.MoveDirection.Magnitude > 0.1 and string.format("%.0f", math.deg(yaw(W.hum.MoveDirection))) or "-",
                        math.deg(yaw(workspace.CurrentCamera.CFrame.LookVector)), math.deg(STICK.rot), W.stamina, W.scale))
                end
            end
            -- where to look: the way you run, or at the ball
            if dirZ and not (c and c.me and PLAY.passer == LP.Name) and not (PLAY.fly and PLAY.fly.by == LP.Name) then
                local at = nil
                local mineOff = W.team == PLAY.offense
                if W.frozen or (mineOff and not PLAY.fly) then
                    at = mineOff and math.pi / 2 * dirZ or -math.pi / 2 * dirZ
                elseif PLAY.fly then
                    -- in the air: along the way to the spot if it's far, otherwise at the ball
                    local spot = PLAY.fly.spot
                    if spot and gap(spot, W.me) > 12 then at = yaw(flat(spot - W.me)) end
                elseif c and c.d > 10 then
                    at = yaw(flat(c.p - W.me))
                end
                if at then look2(at, now) elseif QB.state == "look" then fingerUp("camera") end
            end
            if W.frozen then
                for name in pairs(FID) do if name ~= "camera" then fingerUp(name) end end
                S.status = "lined up"
                -- once per play: who is who
                if PLAY.fresh and now - PLAY.fresh > 0.6 then
                    PLAY.fresh = nil
                    local out = {}
                    for _, l in ipairs({ { W.self }, W.mates, W.opp }) do
                        for _, e in ipairs(l) do
                            out[#out + 1] = string.format("%s %s/%s %.0f,%.0f%s", e.name, tostring(e.team), tostring(e.m:GetAttribute("Slot") or e.pos), e.p.X, e.p.Z,
                                e.m:GetAttribute("IsBot") and " bot" or "")
                        end
                    end
                    log("LINE-UP " .. table.concat(out, " | "))
                end
                if buttons().HIKE then press("HIKE", 1) elseif buttons().SNAP then press("SNAP", 1) end
                return
            end
            if W.down then for name in pairs(FID) do if name ~= "camera" then fingerUp(name) end end; S.status = "on the ground"; return end
            if not dirZ then steer(nil); S.status = "waiting for the next play"; return end
            PLAY.los = PLAY.los or marker("LineOfScrimmage") or W.ball.Z

            if QB.state ~= "look" and QB.state ~= "sent" and not (c and c.me) then allUp() end
            if PLAY.fly then
                if PLAY.fly.by == LP.Name then steer(nil); S.status = "thrown"; return end
                if goCatch(now, dirZ) then return end
                -- can't get there: be next to whoever catches it
                local e = onPath(PLAY.fly.dur)
                if e then
                    local near = nearest(W.team == PLAY.offense and W.mates or W.opp, e)
                    goTo(near and near.p + near.v * 0.3 or e, true, 3)
                    S.status = "going where it lands"
                elseif W.team == PLAY.offense then
                    receiver(now, dirZ)
                else
                    cover(now, dirZ)
                end
                return
            end
            if PLAY.over then steer(nil); S.status = "play is over"; return end
            if c and c.me then
                local behind = (W.me.Z - PLAY.los) * dirZ < -1
                if PLAY.snapped and behind then           -- you have it before the message about it is here
                    PLAY.passer, PLAY.snapped, PLAY.passerAt = LP.Name, false, now
                    QB.state, QB.at = "look", now
                end
                if PLAY.passer == LP.Name and behind and QB.state ~= "sent" then quarterback(now, dirZ) else
                    if QB.state == "sent" and now - QB.at < 0.6 then steer(nil); return end
                    if QB.state == "sent" and behind and PLAY.passer == LP.Name then QB.state = "look"; return end
                    runBall(dirZ)
                end
                return
            end
            if not c and PLAY.loose and now - PLAY.loose.at < 4 and PLAY.live then
                S.status = "loose ball"
                goTo(gap(PLAY.loose.p, W.ball) < 25 and W.ball or PLAY.loose.p, true, 1)
                return
            end
            if W.team == PLAY.offense then
                if PLAY.passer == LP.Name or (PLAY.snapped and (W.me.Z - PLAY.los) * dirZ < -9 and math.abs(W.me.X) < 14) then
                    steer(nil)
                    S.status = "waiting for the snap"
                elseif c and (c.p.Z - PLAY.los) * dirZ > 0 then
                    blockFor(c)
                elseif PLAY.live then
                    receiver(now, dirZ)
                else
                    steer(nil)
                    S.status = "play is over"
                end
            else
                if not PLAY.live and not c then steer(nil); S.status = "play is over"; return end
                if c and ((c.p.Z - PLAY.los) * dirZ > -1 or (PLAY.passer == nil and not PLAY.snapped) or (PLAY.passer and c.name ~= PLAY.passer)) then chase(c) else cover(now, dirZ) end
            end
        end)
        if not ok and S.err ~= tostring(err) then
            S.err = tostring(err)
            log("error: " .. S.err)
            pcall(allUp)
        end
    end)

    -- ===== panel =====
    local sg = Instance.new("ScreenGui")
    sg.Name = "StreetPlayGui"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 999
    do
        local okH, hui = pcall(function() return gethui and gethui() end)
        local okP = okH and hui and pcall(function() sg.Parent = hui end)
        if not (okP and sg.Parent) then sg.Parent = pg end
    end
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 214, 0, 129)
    frame.Position = UDim2.new(0, 270, 0, 8)
    frame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
    frame.BackgroundTransparency = 0.1
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Parent = sg
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 20)
    title.BackgroundColor3 = Color3.fromRGB(44, 48, 60)
    title.BorderSizePixel = 0
    title.Text = "Street AutoPlay " .. VERSION .. " (drag)"
    title.TextColor3 = Color3.fromRGB(235, 235, 240)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 11
    title.Active = true
    title.Parent = frame
    Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)
    do
        local dragging, startIn, startPos = false, nil, nil
        title.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging, startIn, startPos = true, input.Position, frame.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        connect(UIS.InputChanged, function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
                local d = input.Position - startIn
                frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end)
    end
    YOU.panel = function(p)
        local a, z = frame.AbsolutePosition, frame.AbsoluteSize
        return p.X > a.X - 6 and p.X < a.X + z.X + 6 and p.Y > a.Y - 6 and p.Y < a.Y + z.Y + 6
    end
    local function line(y)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -10, 0, 14)
        l.Position = UDim2.new(0, 5, 0, y)
        l.BackgroundTransparency = 1
        l.TextColor3 = Color3.fromRGB(215, 215, 222)
        l.Font = Enum.Font.Gotham
        l.TextSize = 11
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextTruncate = Enum.TextTruncate.AtEnd
        l.Text = ""
        l.Parent = frame
        return l
    end
    local l1, l2 = line(22), line(37)
    local function chip(x, y, w, textFn, fn)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, w, 0, 21)
        b.Position = UDim2.new(0, x, 0, y)
        b.BackgroundColor3 = Color3.fromRGB(52, 56, 70)
        b.BorderSizePixel = 0
        b.TextColor3 = Color3.fromRGB(235, 235, 240)
        b.Font = Enum.Font.GothamMedium
        b.TextSize = 11
        b.Text = textFn()
        b.Parent = frame
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function()
            local ok, err = pcall(fn, b)
            if not ok then log("button error: " .. tostring(err)) end
        end)
        return b
    end
    local unload
    chip(5, 54, 62, function() return "bot ON" end, function(b)
        cfg.on = not cfg.on
        b.Text = cfg.on and "bot ON" or "bot off"
    end)
    chip(71, 54, 138, function() return "unload" end, function() unload() end)
    -- jumping: how high, when, and with a run-up or not
    local function keepJump()
        KNOW.jump = { mode = cfg.jumpMode, shift = cfg.jumpShift, run = cfg.runup > 0 }
        remember()
        log(string.format("jump settings: height %s, %.2f s earlier, run-up %s", cfg.jumpMode, cfg.jumpShift, cfg.runup > 0 and "on" or "off"))
    end
    local function shiftText()
        if math.abs(cfg.jumpShift) < 0.005 then return "time ok" end
        return string.format("%s %.2f", cfg.jumpShift > 0 and "early" or "late", math.abs(cfg.jumpShift))
    end
    chip(5, 79, 66, function() return "jump " .. cfg.jumpMode end, function(b)
        cfg.jumpMode = ({ auto = "high", high = "mid", mid = "low", low = "auto" })[cfg.jumpMode] or "auto"
        b.Text = "jump " .. cfg.jumpMode
        keepJump()
    end)
    chip(75, 79, 64, shiftText, function(b)
        local n = math.floor(cfg.jumpShift / 0.02 + 0.5) + 1
        if n > 4 then n = -4 end
        cfg.jumpShift = n * 0.02
        b.Text = shiftText()
        keepJump()
    end)
    chip(143, 79, 66, function() return cfg.runup > 0 and "run-up on" or "run-up off" end, function(b)
        cfg.runup = cfg.runup > 0 and 0 or 4
        b.Text = cfg.runup > 0 and "run-up on" or "run-up off"
        keepJump()
    end)
    chip(5, 104, 204, function() return "copy log" end, function(b)
        local text = table.concat(LOG, "\n")
        -- the clipboard has a limit: keep the start (buttons, code) and the end
        if #text > 185000 then text = text:sub(1, 95000) .. "\n... (middle cut) ...\n" .. text:sub(-90000) end
        text = text .. string.format("\nplays %d, catches %d of %d, boosts %d, throws %d, tackles %d, touchdowns %d, full-power throw %.0f studs, stick fix %.0f deg",
            S.plays, S.catches, S.passes, S.boosts, S.throws, S.tackles, S.tds, QB.range, math.deg(STICK.rot))
        local okC = pcall(function() setclipboard(text) end)
        local okW = writefile and pcall(writefile, "StreetFootball_log.txt", text)
        b.Text = (okC or okW) and "copied" or "can't copy"
        task.delay(1.2, function() b.Text = "copy log" end)
    end)
    task.spawn(function()
        while alive do
            l1.Text = tostring(S.status)
            l2.Text = string.format("caught %d/%d | tackles %d | TD %d | boosts %d", S.catches, S.passes, S.tackles, S.tds, S.boosts)
            task.wait(0.1)
        end
    end)

    unload = function()
        if not alive then return end
        alive = false
        pcall(allUp)
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        pcall(function() sg:Destroy() end)
        if G.StreetPlay and G.StreetPlay.unload == unload then G.StreetPlay = nil end
    end
    G.StreetPlay = { unload = unload, log = LOG, cfg = cfg }
    log("ready")
end

local okStart, startErr = xpcall(main, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not okStart then showStartError(startErr) end
-- end of Street AutoPlay
