-- Football Superstar (Best Breads Games) | AutoPlay v2 | Delta, mobile
-- plays your career matches for you. those run on your own phone against the game's bots.
--   with the ball    : dribbles to the goal around defenders, passes when it's closed down, shoots in range
--   without the ball : gets open without going offside, chases loose balls, closes down whoever is nearest to it
--   shooting         : holds the game's shoot button and lets go when the game's own mark (FS_ShotMark) is
--                      high and inside the posts
--
-- it only uses the game's own stick and buttons, with virtual fingers. nothing in the game is changed.
-- NEW since v1: your phone has a notch margin, so v1's finger landed 34 px left of the shoot button. this one
-- measures where its taps land and aims for that.
--
-- how to use: run it any time, start a match. touch the stick or a button yourself and you have control,
--   let go and it takes over again after a second. "mode" switches between everything / only shooting.
--   after a few minutes tap "copy log" and send it: it has your button names and what every shot and pass did.

local VERSION = "v2"

local G = (getgenv and getgenv()) or _G
if G.SuperstarRecon and G.SuperstarRecon.unload then pcall(G.SuperstarRecon.unload) end
if G.SuperstarShot and G.SuperstarShot.unload then pcall(G.SuperstarShot.unload) end

local function showStartError(msg)
    pcall(function() if setclipboard then setclipboard(tostring(msg)) end end)
    pcall(function()
        local g = Instance.new("ScreenGui")
        g.Name = "SuperstarError"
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
        t.Text = "Superstar " .. VERSION .. " didn't start. The error is copied, send it:\n\n"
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
    local VIM = game:GetService("VirtualInputManager")
    local LP = Players.LocalPlayer
    local pg = LP:WaitForChild("PlayerGui")

    local cfg = {
        on       = true,
        mode     = "everything",   -- "everything" or "only shooting"
        -- shooting (studs, degrees, seconds)
        range    = 62,             -- never from further out than this (the box is about 50 deep)
        sure     = 40,             -- this close it shoots as soon as it's free to
        minOpen  = 13,             -- degrees of goal you can see. tighter than that = no shot
        clear    = 2.6,            -- a defender this close to the shot line, right in front of you, blocks it
        hold     = 0.40,           -- how long to hold when the game shows no mark
        maxHold  = 0.80,           -- never longer than this
        postGap  = 1.3,            -- inside the posts by this much
        high     = 4.6,            -- let go once the mark is this high (bar at 7.4)
        tooHigh  = 6.5,
        -- dribbling and passing
        pressed  = 9,              -- a defender this close in front of you = look for a pass
        dodge    = 0.45,           -- how much it goes around defenders instead of straight on
        passMin  = 12,
        passMax  = 75,
        tackle   = 5.2,            -- go for the ball from this close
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
        if #LOG > 7000 then table.remove(LOG, 1) end
    end
    log("Superstar AutoPlay " .. VERSION .. " | executor " .. tostring(identifyexecutor and identifyexecutor() or "?")
        .. " | place " .. tostring(game.PlaceId))
    local S = { status = "starting", shots = 0, goals = 0, passes = 0, tackles = 0, last = "-", scanning = false }

    -- ===== helpers =====
    local function pathOf(d, keep)
        local ok, full = pcall(function() return d:GetFullName() end)
        if not ok then return "?" end
        local parts = string.split(full, ".")
        local out = {}
        for i = math.max(1, #parts - (keep or 4) + 1), #parts do out[#out + 1] = parts[i] end
        return table.concat(out, ".")
    end
    local function short(v)
        local t = typeof(v)
        if t == "string" then return '"' .. v:sub(1, 28) .. '"' end
        if t == "number" then return string.format("%.4g", v) end
        if t == "Vector3" then return string.format("V3(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
        if t == "Vector2" then return string.format("V2(%.0f,%.0f)", v.X, v.Y) end
        if t == "Instance" then return "<" .. v.ClassName .. " " .. v.Name .. ">" end
        if t == "function" then
            local ok, n = pcall(debug.info, v, "n")
            return "fn " .. ((ok and n and n ~= "") and n or "?")
        end
        if t == "table" then
            local n = 0
            for _ in next, v do n = n + 1 end
            return "{" .. n .. "}"
        end
        return tostring(v):sub(1, 28)
    end
    local function attrText(inst)
        local parts = {}
        pcall(function() for k, v in pairs(inst:GetAttributes()) do parts[#parts + 1] = k .. "=" .. short(v) end end)
        table.sort(parts)
        return table.concat(parts, " ")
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

    -- ===== the match =====
    local function live() return LP:GetAttribute("FS_Match") == true and LP:GetAttribute("FS_MatchReady") == true end
    local function me() return LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") end
    local function ball()
        local b = workspace:FindFirstChild("Ball")
        return b and b:IsA("BasePart") and b or nil
    end
    local session = nil
    local function getSession()
        if session and session.Parent then return session end
        session = nil
        for _, c in ipairs(workspace:GetChildren()) do
            if c.Name:sub(1, 8) == "Session_" then session = c end
        end
        return session
    end
    local function rootOf(m) return m and m:FindFirstChild("HumanoidRootPart") end
    -- the goal you attack: the one the other team's "Goalkeeper" stands in ("HomeKeeper" is yours)
    local function target()
        local ses, pitch = getSession(), workspace:FindFirstChild("Pitch")
        local gk = ses and rootOf(ses:FindFirstChild("Goalkeeper"))
        if not (pitch and gk) then return nil end
        local len = tonumber(pitch:GetAttribute("Length")) or 318
        return {
            x = (gk.Position.X > 0 and 1 or -1) * len / 2,
            half = (tonumber(pitch:GetAttribute("GoalWidth")) or 22) / 2,
            top = tonumber(pitch:GetAttribute("GoalHeight")) or 7.4,
            gk = gk,
        }
    end

    -- ===== the game's own shot mark and power bar =====
    local function guiSpot(g)
        if not g then return nil end
        local a = g.Adornee or g.Parent
        if a and a:IsA("Attachment") then return a.WorldPosition + g.StudsOffsetWorldSpace end
        if a and a:IsA("BasePart") then return a.Position + g.StudsOffsetWorldSpace end
        return nil
    end
    local function mark()
        local g = pg:FindFirstChild("FS_ShotMark")
        if not (g and g.Enabled) then return nil end
        local txt = nil
        for _, d in ipairs(g:GetDescendants()) do
            if d:IsA("TextLabel") and d.Visible and d.Text ~= "" then txt = d.Text end
        end
        return guiSpot(g), txt
    end
    local function barText()
        local g = pg:FindFirstChild("PowerBar")
        if not (g and g.Enabled) then return "bar off" end
        local out = {}
        for _, d in ipairs(g:GetDescendants()) do
            if d:IsA("GuiObject") and #out < 7 then
                out[#out + 1] = string.format("%s %.2f/%.2f", d.Name, d.Size.X.Scale, d.Size.Y.Scale)
            end
        end
        return "bar " .. table.concat(out, ", ")
    end

    -- ===== the fingers =====
    -- a tap sent at x,y arrives further left and up than it was sent, by the notch and the top bar. this starts
    -- from what the screen says and then measures it on every tap of its own
    local TAP = { x = 0, y = 0, known = false, sent = {}, again = 0, nx = 0, ny = 0 }
    local function topBar()
        local ok, v = pcall(function() return GuiService:GetGuiInset() end)
        return ok and v.Y or 0
    end
    TAP.y = topBar()
    pcall(function()
        local probe = Instance.new("ScreenGui")
        probe.Name = "SuperstarProbe"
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

    local FID = { stick = 6401, sprint = 6402, shoot = 6403, tap = 6404 }
    local DOWN = {}                -- finger name -> { x, y } where it is right now (as sent)
    local YOU = { n = 0, at = -1e9, ids = {} }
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
    local function allUp()
        for name in pairs(FID) do fingerUp(name) end
    end

    -- ===== the game's buttons =====
    -- found by what's written on them first (that can change when you lose the ball), then by their name
    local KINDS = {
        shoot  = { "shoot", "shot" },
        pass   = { "pass" },
        lob    = { "lob", "cross" },
        call   = { "call", "request" },
        tackle = { "tackle", "steal", "slide" },
        sprint = { "sprint", "ss" },
    }
    local BTN = { list = {}, at = -10, sig = "" }
    local function buttons()
        local now = os.clock()
        if now - BTN.at < 0.15 then return BTN.list end
        BTN.at = now
        local out, sig = {}, {}
        local g = pg:FindFirstChild("FS_Touch")
        if g and g.Enabled then
            for _, d in ipairs(g:GetDescendants()) do
                if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 14 and d.AbsoluteSize.X < 200 then
                    local words = {}
                    for _, l in ipairs(d:GetDescendants()) do
                        if (l:IsA("TextLabel") or l:IsA("TextButton")) and l.Visible and l.Text ~= "" then words[#words + 1] = l.Text end
                    end
                    if d:IsA("TextButton") and d.Text ~= "" then words[#words + 1] = d.Text end
                    local text = string.lower(table.concat(words, " "))
                    local a, s = d.AbsolutePosition, d.AbsoluteSize
                    out[#out + 1] = { b = d, name = string.lower(d.Name), text = text, x = a.X + s.X / 2, y = a.Y + s.Y / 2, w = s.X, h = s.Y }
                    sig[#sig + 1] = string.format("%s '%s' at %.0f,%.0f size %.0f", d.Name, text, a.X + s.X / 2, a.Y + s.Y / 2, s.X)
                end
            end
        end
        table.sort(sig)
        sig = table.concat(sig, " | ")
        if sig ~= BTN.sig and sig ~= "" then
            BTN.sig = sig
            BTN.changes = (BTN.changes or 0) + 1
            if BTN.changes <= 60 then log("BUTTONS: " .. sig) end
        end
        BTN.list = out
        return out
    end
    local function has(text, kind)
        for _, w in ipairs(KINDS[kind]) do
            if w == "ss" then
                if text == "ss" then return true end
            elseif text:find(w, 1, true) then
                return true
            end
        end
        return false
    end
    local function button(kind)
        local byName = nil
        for _, b in ipairs(buttons()) do
            if b.text ~= "" and has(b.text, kind) then return b end
            if not byName and has(b.name, kind) then
                -- a button called "shoot" that says TACKLE right now is not the shoot button
                local other = false
                for k in pairs(KINDS) do
                    if k ~= kind and k ~= "sprint" and b.text ~= "" and has(b.text, k) then other = true end
                end
                if not other then byName = b end
            end
        end
        return byName
    end
    local function tapButton(kind, seconds)
        local b = button(kind)
        if not b or DOWN.tap then return false end
        fingerDown("tap", b.x, b.y)
        task.delay(seconds or 0.09, function() fingerUp("tap") end)
        return true
    end

    -- ===== the stick =====
    local STICK = { x = 0, y = 0, r = 45, want = nil, sent = nil, since = 0, rot = 0, ok = false }
    local function findStick()
        local g = pg:FindFirstChild("FS_Touch")
        if not (g and g.Enabled) then return false end
        local best = nil
        for _, d in ipairs(g:GetDescendants()) do
            if d.Name == "Stick" and d:IsA("GuiObject") and shown(d) then best = d; break end
        end
        if not best then return false end
        local a, s = best.AbsolutePosition, best.AbsoluteSize
        local view = workspace.CurrentCamera.ViewportSize
        if s.X < 30 then return false end
        if s.X > view.X * 0.35 or s.Y > view.Y * 0.8 then
            -- it's a whole zone, not a ring: use the spot your own thumb used
            STICK.x, STICK.y, STICK.r = clamp(view.X * 0.125, a.X + 20, a.X + s.X - 20), clamp(view.Y * 0.56, a.Y + 20, a.Y + s.Y - 20), 50
        else
            STICK.x, STICK.y, STICK.r = a.X + s.X / 2, a.Y + s.Y / 2, clamp(s.X * 0.5, 30, 70)
        end
        local where = string.format("stick %.0f,%.0f size %.0fx%.0f, pushing %.0f px", STICK.x, STICK.y, s.X, s.Y, STICK.r)
        if where ~= STICK.said then STICK.said = where; log(where) end
        return true
    end
    -- world direction -> thumb direction, as the camera sees it. STICK.rot is what's left over, measured below
    local function steer(dir)
        if not dir or dir.Magnitude < 0.05 then
            STICK.want = nil
            fingerUp("stick")
            return
        end
        local look = flat(workspace.CurrentCamera.CFrame.LookVector)
        if look.Magnitude < 0.05 then look = Vector3.new(1, 0, 0) end
        local cam = math.atan2(look.Z, look.X)
        local a = math.atan2(dir.Z, dir.X)
        if not STICK.want or math.abs(wrap(a - STICK.want)) > 0.2 then STICK.since = os.clock() end
        STICK.want = a
        local s = wrap(a - cam - STICK.rot)
        if not DOWN.stick then
            fingerDown("stick", STICK.x, STICK.y)
            STICK.sent = nil
        end
        if not STICK.sent or math.abs(wrap(s - STICK.sent)) > 0.05 then
            STICK.sent = s
            fingerMove("stick", math.sin(s) * STICK.r, -math.cos(s) * STICK.r)
        end
    end
    local function sprint(on)
        if on and not DOWN.sprint then
            local b = button("sprint")
            if b then fingerDown("sprint", b.x, b.y) end
        elseif not on then
            fingerUp("sprint")
        end
    end

    -- your own fingers and the script's come in through the same door, this tells them apart
    connect(UIS.InputBegan, function(i)
        if i.UserInputType ~= Enum.UserInputType.Touch then return end
        local now, p = os.clock(), i.Position
        local best, bestD, k = nil, 1e9, nil
        for n, s in ipairs(TAP.sent) do
            local dx, dy = s.x - p.X, s.y - p.Y
            if now - s.t < 0.25 and dx > -8 and dx < 120 and dy > -8 and dy < 120 then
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
                if off > 4 then task.defer(allUp) end       -- put them down again in the right place
            end
            return
        end
        if not live() then return end
        local names = {}
        pcall(function()
            for _, o in ipairs(pg:GetGuiObjectsAtPosition(p.X, p.Y)) do
                if #names < 5 then names[#names + 1] = o.Name end
            end
        end)
        local where = table.concat(names, " ")
        -- the stick or a button of the game = you want to play yourself. taps on this panel don't count
        local g = pg:FindFirstChild("FS_Touch")
        if g and g.Enabled and (where:find("Stick", 1, true) or where:find("Disc", 1, true)) then
            YOU.ids[i] = true
            YOU.n = YOU.n + 1
            YOU.at = now
            if YOU.n <= 40 then log(string.format("YOU touch %.0f,%.0f [%s] - you have control", p.X, p.Y, where)) end
            if where:lower():find("shoot", 1, true) and YOU.onShot then YOU.onShot(i) end       -- your own shots get written down too
        end
    end)
    connect(UIS.InputEnded, function(i)
        if YOU.ids[i] then YOU.ids[i] = nil; YOU.at = os.clock() end
        if YOU.shot == i and YOU.endShot then YOU.endShot() end
    end)
    local function yours()
        if next(YOU.ids) and os.clock() - YOU.at > 25 then YOU.ids = {} end      -- a finger that never got its "up"
        return next(YOU.ids) ~= nil or os.clock() - YOU.at < 1
    end

    -- ===== one shot, written down frame by frame (yours and ours) =====
    local rec = nil
    local function startRec(who)
        local b, r, t = ball(), me(), target()
        if not (b and r) then return end
        rec = { who = who, at = os.clock(), lines = 0, lastLine = -1 }
        S.shots = S.shots + 1
        local cam = workspace.CurrentCamera
        log(string.format("SHOT %d by %s: ball %s vel %s | you %s facing %s vel %s | camera looks %s | keeper %s | goal x %s | distance %s",
            S.shots, who, short(b.Position), short(b.AssemblyLinearVelocity), short(r.Position), short(r.CFrame.LookVector),
            short(r.AssemblyLinearVelocity), short(cam.CFrame.LookVector), t and short(t.gk.Position) or "?",
            t and short(t.x) or "?", t and string.format("%.0f", math.abs(t.x - b.Position.X)) or "?"))
    end
    local function recFrame(now)
        if not rec or rec.released then return end
        if now - rec.lastLine < 0.03 or rec.lines > 60 then return end
        rec.lastLine = now
        rec.lines = rec.lines + 1
        local p, txt = mark()
        log(string.format("  held %.2f | mark %s %s | %s", now - rec.at, p and short(p) or "none", txt or "", barText()))
    end
    local function endRec()
        if not rec or rec.released then return end
        local this = rec
        this.released = os.clock()
        local p, txt = mark()
        log(string.format("  let go after %.2fs | mark %s %s", this.released - this.at, p and short(p) or "none", txt or ""))
        task.spawn(function()
            local t = target()
            local b = ball()
            local from, last, n, result = b and b.Position, b and b.Position, 0, nil
            local lastT, best = os.clock(), 0
            while alive and b and b.Parent and os.clock() - this.released < 2.6 do
                task.wait()
                local now, pos = os.clock(), b.Position
                local v = (pos - last) / math.max(now - lastT, 1e-3)
                if t and not result and (pos.X - t.x) * (last.X - t.x) <= 0 and math.abs(pos.X - last.X) > 1e-3 then
                    local k = (t.x - last.X) / (pos.X - last.X)
                    local at = last + (pos - last) * k
                    result = (math.abs(at.Z) < t.half and at.Y < t.top) and "GOAL" or "missed"
                    log(string.format("  crossed the line at z %+.1f, %.1f up -> %s", at.Z, at.Y, result))
                end
                n = n + 1
                if n % 4 == 0 and v.Magnitude > best then best = v.Magnitude end
                if n % 5 == 0 and n < 90 then log(string.format("    ball %s speed %.0f", short(pos), v.Magnitude)) end
                if (pos - last).Magnitude > 25 then log("  the ball was put somewhere else"); break end
                last, lastT = pos, now
            end
            if result == "GOAL" then S.goals = S.goals + 1 end
            S.last = result or "didn't reach the line"
            log(string.format("  SHOT done: %s | fastest %.0f | started %s", S.last, best, from and short(from) or "?"))
            if rec == this then rec = nil end
        end)
    end

    YOU.onShot = function(i)
        if not rec then startRec("you"); YOU.shot = i end
    end
    YOU.endShot = function()
        YOU.shot = nil
        endRec()
    end

    -- ===== who is where =====
    local ACT = {}          -- model -> { p, v, t }: speeds, measured from positions
    local W = { opp = {}, mates = {} }
    local function track(key, pos, now)
        local e = ACT[key]
        if not e then e = { p = pos, v = Vector3.new(0, 0, 0), t = now }; ACT[key] = e; return e.v end
        local dt = now - e.t
        if dt > 0.04 then
            local v = flat(pos - e.p) / dt
            if v.Magnitude > 90 then v = Vector3.new(0, 0, 0) end        -- it was put somewhere else
            e.v = dt > 0.5 and v or e.v + (v - e.v) * 0.5
            e.p, e.t = pos, now
        end
        return e.v
    end
    local function look()
        local r, b, t, ses = me(), ball(), target(), getSession()
        if not (r and b and t and ses) then return false end
        local now = os.clock()
        W.s = t.x > 0 and 1 or -1          -- which way you attack
        W.goal, W.me, W.ball = t, flat(r.Position), flat(b.Position)
        W.ballY = b.Position.Y
        W.myV, W.ballV = track("me", r.Position, now), track("ball", b.Position, now)
        W.opp, W.mates = {}, {}
        local near, nearD = nil, 1e9
        local myD = (W.me - W.ball).Magnitude
        for _, m in ipairs(ses:GetChildren()) do
            local rr = rootOf(m)
            local first = m.Name:sub(1, 1)
            local side = (m.Name == "Goalkeeper" or m.Name:match("^A%d")) and "A" or (m.Name == "HomeKeeper" or m.Name:match("^H%d")) and "H" or nil
            if rr and side and first then
                local e = { name = m.Name, side = side, p = flat(rr.Position), face = flat(rr.CFrame.LookVector), keeper = m.Name:find("eeper", 1, true) ~= nil }
                e.v = track(m, rr.Position, now)
                e.d = (e.p - W.ball).Magnitude
                local list = side == "A" and W.opp or W.mates
                list[#list + 1] = e
                if e.d < nearD then near, nearD = e, e.d end
            end
        end
        W.near, W.nearD, W.myD = near, nearD, myD
        -- who has it
        if myD < 5.8 and W.ballY < 4 and myD < nearD + 0.6 then W.owner = "me"
        elseif near and nearD < 5.2 then W.owner = near.side
        else W.owner = nil end
        if W.owner ~= W.was then
            W.was, W.since = W.owner, now
            W.carryFrom, W.carryAt = W.me, now
        end
        return true
    end
    local function nearestTo(list, p, skipKeeper)
        local best, bd = nil, 1e9
        for _, e in ipairs(list) do
            if not (skipKeeper and e.keeper) then
                local d = (e.p - p).Magnitude
                if d < bd then best, bd = e, d end
            end
        end
        return best, bd
    end
    -- how much room there is around the line from a to b (0 = someone stands on it). they get a bit of time to step in
    local function lane(a, b, list, reach)
        local d = b - a
        local len = d.Magnitude
        if len < 1 then return 0 end
        local u, worst = d / len, 99
        for _, e in ipairs(list) do
            local rel = e.p - a
            local along = rel:Dot(u)
            if along > 0.5 and along < len + 2 then
                local off = (rel - u * along).Magnitude - along * (reach or 0.12)
                if off < worst then worst = off end
            end
        end
        return worst
    end
    local function onPitch(p)
        local pitch = workspace:FindFirstChild("Pitch")
        local L, Wd = 159, 103
        if pitch then
            L = (tonumber(pitch:GetAttribute("Length")) or 318) / 2
            Wd = (tonumber(pitch:GetAttribute("Width")) or 206) / 2
        end
        return L, Wd
    end

    -- ===== shooting =====
    local busy, busyAt = false, 0
    local lastShot, lastPass, lastTackle, lastCall = -10, -10, -10, -10
    -- the corner the keeper is further away from
    local function corner(t)
        local room = t.half - 3
        local kz = t.gk.Position.Z
        if math.abs(kz) < 1.2 then return (W.ball.Z > 0 and -1 or 1) * room end
        return kz > 0 and -room or room
    end
    local function chance()
        local t = W.goal
        if W.owner ~= "me" or W.ballY > 3.5 then return nil, "not on the ball" end
        -- really yours, not a scramble
        local _, theirs = nearestTo(W.opp, W.ball)
        if W.myD > theirs - 0.3 or os.clock() - W.since < 0.12 then return nil, "fighting for it" end
        local dir = Vector3.new(t.x, 0, 0) - W.ball
        local dist = dir.Magnitude
        if dist > cfg.range then return nil, string.format("%.0f studs out", dist) end
        if dist < 1 then return nil, "on the line" end
        local dx = math.max(math.abs(t.x - W.ball.X), 0.1)
        local open = math.deg(math.abs(math.atan2(t.half - W.ball.Z, dx) - math.atan2(-t.half - W.ball.Z, dx)))
        if open < cfg.minOpen then return nil, string.format("angle too tight (%.0f)", open) end
        local u = dir / dist
        -- facing away from the goal: turn first
        local r = me()
        local face = r and flat(r.CFrame.LookVector) or u
        if dist > 14 and face.Magnitude > 0.1 and face.Unit:Dot(u) < 0.3 then return nil, "turning to the goal" end
        for _, e in ipairs(W.opp) do
            if not e.keeper then
                local rel = e.p - W.ball
                local along = rel:Dot(u)
                if along > 0 and along < 11 and (rel - u * along).Magnitude < cfg.clear then return nil, "defender in the way" end
            end
        end
        return t, string.format("%.0f studs, %.0f deg open", dist, open), dist
    end
    local function shoot(t, why, power)
        local b = button("shoot")
        if not b then S.status = "no shoot button on screen"; return false end
        busy, busyAt = true, os.clock()
        lastShot = busyAt
        task.spawn(function()
            local reason = "time's up"
            local okC, err = pcall(function()
                log("AUTO shot: " .. why)
                sprint(false)
                local aimZ = corner(t)
                local fix = 0
                startRec("script")
                fingerDown("shoot", b.x, b.y)
                local start, was = os.clock(), nil
                while alive do
                    task.wait()
                    local held = os.clock() - start
                    if held >= (power or cfg.maxHold) then break end
                    if not live() then reason = "match stopped"; break end
                    if yours() then reason = "you took over"; break end
                    local bp = ball()
                    if bp and cfg.mode == "everything" then steer(flat(Vector3.new(t.x, 0, aimZ + fix) - bp.Position)) end
                    local p, txt = mark()
                    if p then S.markSeen = true end
                    if held > 0.22 and not p and S.markSeen then
                        -- the game always shows a mark once you're shooting. none = the ball is gone
                        reason = "no mark this time - lost the ball"
                        break
                    end
                    if power then
                        -- a set piece or a stuck ball: just the time
                    elseif p and math.abs(p.X - t.x) < 8 then
                        fix = clamp(fix + (aimZ - p.Z) * 0.04, -9, 9)
                        local inside = math.abs(p.Z) < t.half - cfg.postGap and p.Y < cfg.tooHigh
                        if held > 0.06 and inside and (p.Y >= cfg.high or txt == "TOP") then reason = "mark is high and inside"; break end
                        if was and not inside then reason = "mark is leaving the goal"; break end
                        was = inside and held > 0.06 or nil
                    elseif held >= cfg.hold then
                        reason = p and "mark isn't on the goal" or "no mark, used the time"
                        break
                    end
                end
            end)
            fingerUp("shoot")
            log("  AUTO lets go: " .. (okC and reason or tostring(err)))
            endRec()
            task.wait(0.25)
            busy = false
        end)
        return true
    end

    -- ===== passing =====
    local function bestPass(needForward)
        local best, bs = nil, -1e9
        for _, m in ipairs(W.mates) do
            local to = m.p + m.v * 0.5
            local d = (to - W.ball).Magnitude
            if not m.keeper and d > cfg.passMin and d < cfg.passMax then
                local gain = (to.X - W.ball.X) * W.s
                local room = lane(W.ball, to, W.opp, 0.10)
                local _, free = nearestTo(W.opp, to, true)
                if room > 2.2 and (not needForward or gain > 4) then
                    local score = gain * 0.6 + math.min(room, 9) * 2.5 + math.min(free, 18) * 1.6 - math.abs(d - 32) * 0.35
                    if score > bs then best, bs = { m = m, to = to, d = d, gain = gain, room = room, free = free }, score end
                end
            end
        end
        return best, bs
    end
    local function pass(p, why)
        if not button("pass") then return false end
        busy, busyAt = true, os.clock()
        lastPass = busyAt
        S.passes = S.passes + 1
        task.spawn(function()
            local n = S.passes
            pcall(function()
                log(string.format("PASS %d to %s: %s | %.0f studs, %+.0f forward, lane %.1f, he's %.0f free", n, p.m.name, why, p.d, p.gain, p.room, p.free))
                sprint(false)
                local t0 = os.clock()
                -- face him first, the game passes where you look
                while alive and os.clock() - t0 < 0.16 do steer(p.to - W.ball); task.wait() end
                tapButton("pass", clamp(0.07 + p.d * 0.002, 0.09, 0.22))
                t0 = os.clock()
                while alive and os.clock() - t0 < 0.25 do steer(p.to - W.ball); task.wait() end
            end)
            busy = false
            task.wait(1.6)
            if alive and look() then
                log(string.format("  pass %d after 1.9s: ball %s, with %s", n, short(W.ball), W.owner == "H" and W.near.name or tostring(W.owner or "nobody")))
            end
        end)
        return true
    end

    -- ===== running with the ball =====
    local lastHeading = nil
    local function dribble()
        local L, Wd = onPitch()
        local gx = W.goal.x
        local out = (gx - W.ball.X) * W.s                       -- studs left to the goal line
        -- wide: come inside on the way. close: straight at the goal
        local aim = out > 70 and Vector3.new(gx - W.s * 40, 0, W.ball.Z * 0.45) or Vector3.new(gx, 0, clamp(W.ball.Z * 0.2, -8, 8))
        local base = math.atan2(aim.Z - W.ball.Z, aim.X - W.ball.X)
        local best, bs, room = base, -1e9, 0
        for i = -9, 9 do
            local a = base + math.rad(i * 15)
            local u = Vector3.new(math.cos(a), 0, math.sin(a))
            -- how far do you get that way before one of them can reach you? (they react a moment late)
            local space = 26
            for _, e in ipairs(W.opp) do
                local rel = e.p + e.v * 0.12 - W.ball
                if rel.Magnitude < 45 then
                    for k = 1, 9 do
                        local t = k * 0.2
                        if 15 * t >= space then break end
                        local reach = 2.4 + 12 * math.max(0, t - 0.15)
                        if (u * (15 * t) - rel).Magnitude < reach then space = 15 * t; break end
                    end
                end
            end
            local e = W.ball + u * 14
            local score = math.cos(a - base) * 11 + space * cfg.dodge
            if math.abs(e.Z) > Wd - 4 then score = score - 14 end
            if math.abs(e.X) > L - 2 then score = score - 14 end
            if lastHeading then score = score + math.cos(a - lastHeading) * 2.5 end
            if score > bs then best, bs, room = a, score, space end
        end
        lastHeading = best
        return Vector3.new(math.cos(best), 0, math.sin(best)), room
    end

    -- ===== without the ball =====
    local spot = { p = nil, at = -10 }
    local function offsideLine()
        local a, b = -1e9, -1e9
        for _, e in ipairs(W.opp) do
            local x = e.p.X * W.s
            if x > a then a, b = x, a elseif x > b then b = x end
        end
        return math.max(b, W.ball.X * W.s, 0)
    end
    local function getOpen()
        local now = os.clock()
        if spot.p and now - spot.at < 0.7 then return spot.p end
        local L = onPitch()
        local front = math.min(offsideLine() - 3, L - 24)
        local bx = W.ball.X * W.s
        local best, bs = nil, -1e9
        local ours = W.owner ~= "A"
        for _, ahead in ipairs(ours and { 12, 24, 38 } or { 20, 34 }) do
            for _, z in ipairs({ -38, -22, -8, 8, 22, 38 }) do
                local p = Vector3.new(W.s * clamp(bx + ahead, -30, math.max(front, -30)), 0, z)
                local _, free = nearestTo(W.opp, p, true)
                local _, crowd = nearestTo(W.mates, p, true)
                local score = math.min(free, 20) * 1.2 + math.min(lane(W.ball, p, W.opp, 0.08), 8) * 1.5 + math.min(crowd, 16) * 0.7
                    - (p - W.me).Magnitude * 0.2 + (ours and ahead * 0.3 or 0) - math.abs(z) * 0.12 - math.max(0, (p - W.ball).Magnitude - 55) * 0.3
                if spot.p and (spot.p - p).Magnitude < 14 then score = score + 5 end
                if score > bs then best, bs = p, score end
            end
        end
        spot.p, spot.at = best, now
        return best
    end
    -- where to run to get a rolling ball, and whether you're the one who should
    local function chaseSpot(p, speed)
        for i = 0, 12 do
            local t = i * 0.15
            local b = W.ball + W.ballV * (t * math.exp(-t * 0.5))
            if (b - p).Magnitude <= speed * t + 2 then return b, t end
        end
        return W.ball + W.ballV * 0.5, 2 + (W.ball - p).Magnitude / speed
    end
    local function mineToChase()
        local _, mine = chaseSpot(W.me, 15)
        for _, m in ipairs(W.mates) do
            if not m.keeper then
                local _, his = chaseSpot(m.p, 15)
                if his < mine - 0.15 then return false end
            end
        end
        return true
    end

    -- ===== playing =====
    local tired, slowSince = -10, nil
    local function wantSprint(on)
        local now = os.clock()
        if DOWN.sprint and now - DOWN.sprint.at > 1.5 and STICK.want then
            -- held but not getting faster: out of breath
            if W.myV.Magnitude < 10 then slowSince = slowSince or now else slowSince = nil end
            if slowSince and now - slowSince > 1.2 then
                tired, slowSince = now, nil
                S.tired = (S.tired or 0) + 1
                if S.tired <= 10 then log("sprint isn't making you faster - resting 6s") end
            end
        end
        sprint(on and now - tired > 6)
    end
    -- the thumb pushes where the camera says. if you end up running somewhere else, turn it by what's missing
    local function learnView()
        if not STICK.want or os.clock() - STICK.since < 0.45 or W.myV.Magnitude < 5 or W.owner == "A" then return end
        local err = wrap(math.atan2(W.myV.Z, W.myV.X) - STICK.want)
        if math.abs(err) < 0.14 then STICK.off = 0; return end
        STICK.off = (STICK.off or 0) + 1
        if STICK.off < 8 then return end                    -- bumping into someone also pushes you off line
        STICK.rot = wrap(STICK.rot + err * 0.12)
        if os.clock() - (STICK.saidAt or -10) > 5 then
            STICK.saidAt = os.clock()
            log(string.format("running %.0f deg off where the stick points - turning it (now %.0f)", math.deg(err), math.deg(STICK.rot)))
        end
    end
    local function withBall(now)
        local t, why, dist = chance()
        local first, gap = nearestTo(W.opp, W.ball + Vector3.new(W.s * 4, 0, 0), true)
        if t and now - lastShot > 1.5 and (dist < cfg.sure or gap < 12 or cfg.mode ~= "everything") then
            shoot(t, why)
            return
        end
        if cfg.mode ~= "everything" then S.status = why; return end
        if now - W.carryAt > 1 and (W.me - W.carryFrom).Magnitude > 3 then W.carryFrom, W.carryAt = W.me, now end
        local dir, room = dribble()
        local out = (W.goal.x - W.ball.X) * W.s
        local p = now - lastPass > 1.2 and bestPass(false) or nil
        if p and first and gap < cfg.pressed and out > 45 and ((room < 7 and p.gain > -10) or (room < 4 and p.gain > -25 and out > 80)) then
            if pass(p, "closed down") then return end
        end
        if now - lastPass > 1.2 then
            -- someone clearly better placed
            local q = bestPass(true)
            if q and q.gain > 22 and q.free > 13 and q.room > 5 and gap < 16 and pass(q, "he's free up front") then return end
        end
        if now - W.carryAt > 2.6 then
            -- on the ball but not going anywhere: a kick-off, a free kick, a corner
            W.carryAt = now
            log("not moving with the ball - playing it")
            p = p or bestPass(false)
            if p and pass(p, "restart") then return end
            if shoot(W.goal, "restart", 0.35) then return end
        end
        -- the ball rolls ahead of you: stay behind it
        local toBall = W.ball - W.me
        if toBall.Magnitude > 4.8 then dir = (dir + toBall.Unit * 1.5).Unit end
        steer(dir)
        wantSprint(room > 16)
        S.status = string.format("dribbling | %s | room %.0f", why, room)
    end
    local function withoutBall(now)
        local toBall = (W.ball - W.me).Magnitude
        if W.owner ~= "H" and (mineToChase() or toBall < 12) then
            local p = chaseSpot(W.me, 15)
            if W.owner == "A" and W.near then
                -- meet him where he's going, on your goal's side of him, instead of running after his back
                local d = (W.near.p - W.me).Magnitude
                p = W.near.p + W.near.v * clamp(d / 14, 0.15, 1.3) + Vector3.new(-W.s * 3, 0, 0)
                if toBall < 5 then p = W.ball + W.near.v * 0.2 end
            end
            steer(p - W.me)
            wantSprint(toBall > (W.owner == "A" and 3.5 or 6))
            S.status = W.owner == "A" and "closing down " .. W.near.name or "going for the ball"
            if W.owner == "A" and toBall < cfg.tackle and now - lastTackle > 1.4 then
                -- not from behind, that's a foul
                local side = W.me - W.near.p
                local behind = W.near.face.Magnitude > 0.1 and side.Magnitude > 0.1 and side.Unit:Dot(W.near.face.Unit) < -0.35
                if not behind and tapButton("tackle", 0.1) then
                    lastTackle = now
                    S.tackles = S.tackles + 1
                    log(string.format("TACKLE %d on %s, %.1f from the ball", S.tackles, W.near.name, toBall))
                end
            end
            return
        end
        local p = getOpen()
        local d = p and (p - W.me) or Vector3.new(0, 0, 0)
        if d.Magnitude > 4 then steer(d) else steer(nil) end
        wantSprint(d.Magnitude > (W.owner == "H" and 14 or 40))
        S.status = W.owner == "H" and "getting open" or "holding position"
        if W.owner == "H" and now - lastCall > 3 and toBall < 65 then
            local _, free = nearestTo(W.opp, W.me, true)
            if free > 9 and lane(W.ball, W.me, W.opp, 0.1) > 3 and tapButton("call", 0.09) then lastCall = now end
        end
    end
    -- no other real player in it? (they'd be on the pitch under their own name)
    local function onlyBots()
        local ses = getSession()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and ses and ses:FindFirstChild(p.Name) then return false end
        end
        return true
    end

    local ROW = { at = -10 }
    local lastThink = -10
    connect(RunService.Heartbeat, function()
        if not alive then return end
        local ok, err = pcall(function()
            local now = os.clock()
            recFrame(now)
            if not live() then
                allUp()
                S.status = "waiting for a match"
                return
            end
            if now - lastThink < 0.05 then return end
            lastThink = now
            if not cfg.on then allUp(); S.status = "off"; return end
            if yours() then allUp(); S.status = "you have control"; return end
            if not look() then allUp(); S.status = "waiting for kick-off"; return end
            if not onlyBots() then allUp(); S.status = "real players in this match - hands off"; return end
            if now - ROW.at > 0.5 then
                ROW.at = now
                ROW.n = (ROW.n or 0) + 1
                if ROW.n <= 1500 then
                    log(string.format("  . me %.0f,%.0f v %.0f | ball %.0f,%.0f | %s | %s | stick %s%s", W.me.X, W.me.Z, W.myV.Magnitude,
                        W.ball.X, W.ball.Z, W.owner == "me" and "MINE" or W.owner and W.near.name or "loose", S.status,
                        STICK.want and string.format("%.0f", math.deg(STICK.want)) or "-", DOWN.sprint and " sprint" or ""))
                end
            end
            if busy then
                if now - busyAt > 3 then busy = false; allUp() end
                return
            end
            if cfg.mode == "everything" then
                if now - (STICK.at or -10) > 0.5 then STICK.at, STICK.ok = now, findStick() end
                if not STICK.ok then allUp(); S.status = "the stick isn't on screen"; return end
                learnView()
            end
            if W.owner == "me" then
                withBall(now)
            elseif cfg.mode == "everything" then
                withoutBall(now)
            else
                S.status = "not on the ball"
            end
        end)
        if not ok and S.err ~= tostring(err) then
            S.err = tostring(err)
            log("error: " .. S.err)
            allUp()
        end
    end)

    -- ===== the scan: your buttons, and how the game's shot / pass code is set up (reads only) =====
    local SCRIPTS = { ShotController = 1, Passing = 1, TouchUI = 1, TouchStick = 1, SetPieceKick = 1, ShotLine = 1, KMCoach = 1,
        Difficulty = 1, LocalBall = 1, Keeper = 2, BallController = 2, Contact = 2, Skills = 2, Training = 2, KeyMoments = 2,
        Loco = 2, DefendMoves = 2, CameraController = 2, GKMode = 2, Config = 1, Stats = 2 }
    local function inner(t, n)
        local out = {}
        pcall(function()
            for k, v in next, t do
                if #out >= n then out[#out + 1] = "..."; break end
                out[#out + 1] = tostring(k):sub(1, 20) .. "=" .. short(v)
            end
        end)
        table.sort(out)
        return "{" .. table.concat(out, " ") .. "}"
    end
    local function scanScreen()
        log("===== SCREEN (match) ===== top bar " .. topBar() .. " | " .. short(workspace.CurrentCamera.ViewportSize))
        for _, gn in ipairs({ "FS_Touch", "MatchHUD", "Crosshair", "PowerBar", "FS_ShotMark", "TrainingHUD", "FS_CamLock" }) do
            local g = pg:FindFirstChild(gn)
            if g then
                local n = 0
                log(string.format("  %s [%s] %s %s", gn, g.ClassName, g.Enabled and "on" or "off", attrText(g)))
                for _, d in ipairs(g:GetDescendants()) do
                    if n < 60 and d:IsA("GuiObject") and shown(d) and (d:IsA("GuiButton") or (d:IsA("TextLabel") and d.Text ~= "")) then
                        n = n + 1
                        log(string.format("    %s [%s] %s at %.0f,%.0f size %.0fx%.0f %s", pathOf(d, 3), d.ClassName,
                            d:IsA("TextLabel") and short(d.Text) or "", d.AbsolutePosition.X, d.AbsolutePosition.Y,
                            d.AbsoluteSize.X, d.AbsoluteSize.Y, attrText(d)))
                    end
                end
            end
        end
    end
    local function scanCode()
        if not getgc then log("no getgc - can't read how the code is set up"); return end
        local ok, gc = pcall(getgc)
        if not (ok and type(gc) == "table") then log("getgc failed"); return end
        local fns, seen, tabs = {}, {}, {}
        for i, f in ipairs(gc) do
            if type(f) == "function" and (not islclosure or islclosure(f)) then
                local okS, src = pcall(debug.info, f, "s")
                local name = okS and type(src) == "string" and src:match("([%w_]+)$") or nil
                if name and SCRIPTS[name] and not src:find("CorePackages", 1, true) then
                    local okN, nm = pcall(debug.info, f, "n")
                    local okL, l = pcall(debug.info, f, "l")
                    nm = (okN and nm ~= "" and nm) or ("line" .. tostring(okL and l or "?"))
                    local key = name .. "." .. nm
                    if not seen[key] then
                        seen[key] = true
                        fns[#fns + 1] = { key = key, f = f, rank = SCRIPTS[name] }
                    end
                end
            end
            if i % 1500 == 0 then
                S.scanText = string.format("scanning %d%%", math.floor(i / #gc * 100))
                task.wait()
                if not alive then return end
            end
        end
        table.sort(fns, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.key < b.key end)
        log("===== GAME CODE ===== " .. #fns .. " functions")
        for i, e in ipairs(fns) do
            if i > 330 then log("  ... (more)"); break end
            local _, a = pcall(debug.info, e.f, "a")
            local ups, cs = {}, {}
            local okU, list = pcall(debug.getupvalues, e.f)
            if okU and type(list) == "table" then
                for k, v in pairs(list) do
                    if #ups < 14 then ups[#ups + 1] = tostring(k) .. ":" .. short(v) end
                    if type(v) == "table" and not tabs[v] and e.rank == 1 then tabs[v] = true; tabs[#tabs + 1] = { e.key .. " up" .. tostring(k), v } end
                end
            end
            local okC, consts = pcall(debug.getconstants, e.f)
            if okC and type(consts) == "table" then
                for _, c in pairs(consts) do
                    if #cs < 60 then
                        if type(c) == "number" then cs[#cs + 1] = string.format("%.4g", c)
                        elseif type(c) == "string" and #c <= 22 then cs[#cs + 1] = c end
                    end
                end
            end
            log(string.format("  %s(%s) | ups %s | consts %s", e.key, tostring(a), table.concat(ups, " "):sub(1, 330), table.concat(cs, " "):sub(1, 480)))
            if i % 15 == 0 then task.wait() end
        end
        log("  --- its tables ---")
        for i, e in ipairs(tabs) do
            if i > 60 then break end
            log("  " .. e[1] .. " " .. inner(e[2], 40):sub(1, 800))
        end
    end
    local scanned = false
    local function scan()
        if S.scanning then return end
        S.scanning, scanned = true, true
        for _, f in ipairs({ scanScreen, scanCode }) do
            local ok, err = pcall(f)
            if not ok then log("scan error: " .. tostring(err)) end
        end
        log("===== scan done =====")
        S.scanning = false
    end
    task.spawn(function()
        while alive do
            if live() and not scanned then
                log("match: " .. tostring(LP:GetAttribute("FS_MatchSpec")):sub(1, 300))
                task.wait(3)
                if alive and live() then scan() end
            end
            task.wait(0.5)
        end
    end)
    connect(LP:GetAttributeChangedSignal("FS_MatchResult"), function()
        local r = LP:GetAttribute("FS_MatchResult")
        if r then log("MATCH RESULT: " .. tostring(r):sub(1, 700)) end
    end)

    -- ===== panel =====
    local sg = Instance.new("ScreenGui")
    sg.Name = "SuperstarPlay"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 999
    do
        local okH, hui = pcall(function() return gethui and gethui() end)
        local okP = okH and hui and pcall(function() sg.Parent = hui end)
        if not (okP and sg.Parent) then sg.Parent = pg end
    end
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 214, 0, 104)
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
    title.Text = "Superstar AutoPlay " .. VERSION .. " (drag)"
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
    chip(71, 54, 138, function() return "mode: " .. cfg.mode end, function(b)
        cfg.mode = cfg.mode == "everything" and "only shooting" or "everything"
        allUp()
        b.Text = "mode: " .. cfg.mode
    end)
    chip(5, 79, 100, function() return "copy log" end, function(b)
        if S.scanning then
            b.Text = "wait, scanning"
            task.delay(1.2, function() b.Text = "copy log" end)
            return
        end
        local text = table.concat(LOG, "\n")
        -- the clipboard has a limit: keep the start (buttons, code) and the end
        if #text > 185000 then text = text:sub(1, 95000) .. "\n... (middle cut) ...\n" .. text:sub(-90000) end
        text = text .. string.format("\nshots %d, goals %d, passes %d, tackles %d, stick turned %.0f deg", S.shots, S.goals, S.passes, S.tackles, math.deg(STICK.rot))
        local okC = pcall(function() setclipboard(text) end)
        local okW = writefile and pcall(writefile, "FootballSuperstar_log.txt", text)
        b.Text = (okC or okW) and "copied" or "can't copy"
        task.delay(1.2, function() b.Text = "copy log" end)
    end)
    chip(109, 79, 100, function() return "unload" end, function() unload() end)
    task.spawn(function()
        while alive do
            l1.Text = S.scanning and (S.scanText or "scanning") or tostring(S.status)
            l2.Text = string.format("shots %d | goals %d | passes %d | %s", S.shots, S.goals, S.passes, S.last)
            task.wait(0.1)
        end
    end)

    unload = function()
        if not alive then return end
        alive = false
        pcall(allUp)
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        pcall(function() sg:Destroy() end)
        if G.SuperstarShot and G.SuperstarShot.unload == unload then G.SuperstarShot = nil end
    end
    G.SuperstarShot = { unload = unload, log = LOG, cfg = cfg }
    log("ready")
end

local okStart, startErr = xpcall(main, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not okStart then showStartError(startErr) end
-- end of Superstar AutoPlay
