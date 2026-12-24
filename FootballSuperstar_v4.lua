-- Football Superstar (Best Breads Games) | AutoPlay v4 | Delta, mobile
-- plays your career matches for you. those run on your own phone against the game's bots.
--   with the ball    : dribbles into the gap where defenders reach you last, passes when that's worth more,
--                      shoots when the keeper can't get there
--   without the ball : gets open without going offside, asks for the ball, goes to where the ball will stop,
--                      closes down whoever has it and tackles from the front or side
--   shooting         : turns to the corner, holds the game's shoot button and lets go when the game's own mark
--                      (FS_ShotMark) is high and inside the posts
--
-- it only uses the game's own stick and buttons, with virtual fingers. nothing in the game is changed.
-- NEW since v3, all from your real match log:
--   * the game sometimes hides its touch buttons and thinks you're on a pc, so the bot stood still for whole
--     matches. now it taps the screen to bring them back
--   * it reads what the game writes on the buttons (pass / call / contain, through / run / press, sprint & skill,
--     sprint & tackle) and uses all of them
--   * shoots only with the ball at your feet and lets go inside the zone on the game's power bar
--   * passes straight away instead of turning around first, plays through balls, runs on after a pass
--   * saves its sprint: you drop from 17.5 to 13.5 when you're out of breath
--
-- how to use: run it any time, start a match. touch the stick or a button yourself and you have control,
--   let go and it takes over again after a second. "mode" switches between everything / only shooting.
--   after a few minutes tap "copy log" and send it: it has your button names and what every shot and pass did.

local VERSION = "v4"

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
        minOpen  = 11,             -- degrees of goal you can see. tighter than that = no shot
        good     = 0.55,           -- chance of a goal that's always worth a shot
        poor     = 0.14,           -- less than this is never worth it
        wait     = 0.88,           -- how sure it is that running closer still leaves it a shot
        keeper   = 11,             -- how fast their keeper is (studs a second)
        spread   = 0.03,           -- how much shots miss by, per stud of distance
        hold     = 0.40,           -- how long to hold when the game shows no mark
        maxHold  = 0.80,           -- never longer than this
        postGap  = 1.3,            -- inside the posts by this much
        high     = 4.4,            -- let go once the mark is this high (bar at 7.4)
        tooHigh  = 6.5,
        -- dribbling and passing
        forward  = 10,             -- how much it wants to go towards the goal
        dodge    = 12,             -- how much it wants to stay away from defenders
        brave    = 0.3,            -- chance of keeping it when a defender is right on you
        calm     = 1.0,            -- seconds until a defender gets there. less = look for a pass
        passGain = 1.5,            -- with time on the ball a pass must be this much better than keeping it
        passMin  = 9,
        passMax  = 70,
        slow     = 0.75,           -- turning with a defender closer than this (seconds): no sprint
        feet     = 3.1,            -- the ball has to be this close to shoot, pass or do a skill
        skillAt  = 0.8,            -- a defender this many seconds away = try a skill move
        -- without the ball
        rest     = 1,              -- how much it saves its sprint (0 = never)
        runs     = 60,             -- how much it wants to be near their goal
        link     = 45,             -- but not further from the ball than this
        stayUp   = -5,             -- never drops back further than this (0 = half-way line)
        -- defending
        tackle   = 3.6,            -- go for the ball from this close
        press    = 0,              -- close down whoever has it within this distance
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
    local rec = nil                -- the shot being written down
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
    -- the power bar: how full it is (0..1) and where the zone between its two marks is
    local function power()
        local g = pg:FindFirstChild("PowerBar")
        if not (g and g.Enabled) then return nil end
        local fill, z = nil, {}
        for _, d in ipairs(g:GetDescendants()) do
            if d:IsA("GuiObject") then
                if d.Name == "ZoneMark" then
                    z[#z + 1] = d.Position.X.Scale
                elseif d.Name == "Frame" and d.Size.X.Scale < 0.999 and d.Size.Y.Scale > 0.5 then
                    fill = math.max(fill or 0, d.Size.X.Scale)
                end
            end
        end
        table.sort(z)
        local a, b = z[1], z[#z]
        if #z < 2 or b <= a or a < 0.02 or b > 1.02 then a, b = nil, nil end
        return fill or 1, a, b
    end
    local function barText()
        local g = pg:FindFirstChild("PowerBar")
        if not (g and g.Enabled) then return "bar off" end
        local fill, a, b = power()
        local out = {}
        for _, d in ipairs(g:GetDescendants()) do
            if d:IsA("GuiObject") and #out < 7 and not S.barSeen then
                out[#out + 1] = string.format("%s pos %.2f+%.0f size %.2f+%.0f", d.Name, d.Position.X.Scale, d.Position.X.Offset,
                    d.Size.X.Scale, d.Size.X.Offset)
            end
        end
        if (rec and rec.lines or 9) > 3 then S.barSeen = true end
        return string.format("bar %.2f, zone %s %s", fill or -1, a and string.format("%.2f-%.2f", a, b) or "?", table.concat(out, ", "))
    end

    -- ===== what it found out, kept for next time =====
    local FILE = "FootballSuperstar_learned.json"
    local KNOW = { stick = 1, tackle = {}, shotSpeed = 85, passSpeed = 45, up = 0, skill = {}, pass = {}, wake = {} }
    pcall(function()
        if isfile and isfile(FILE) then
            local t = game:GetService("HttpService"):JSONDecode(readfile(FILE))
            for k, v in pairs(t) do if type(v) == type(KNOW[k]) then KNOW[k] = v end end
            KNOW.stick = math.floor(clamp(KNOW.stick, 1, 5))
            KNOW.shotSpeed = clamp(KNOW.shotSpeed, 40, 160)
            KNOW.up = clamp(KNOW.up, -1.5, 1.5)
            log("remembered from last time: " .. readfile(FILE):sub(1, 300))
        end
    end)
    -- small score cards: how often something was tried and how often it worked
    local function card(group, name)
        local g = KNOW[group]
        if type(g[name]) ~= "table" then g[name] = { n = 0, won = 0 } end
        return g[name]
    end
    local function count(group, name, won)
        local k = card(group, name)
        k.n, k.won = k.n + 1, k.won + (won and 1 or 0)
        if k.n > 40 then k.n, k.won = k.n * 0.5, k.won * 0.5 end
    end
    local function chanceOf(group, name)
        local k = card(group, name)
        return (k.won + 1) / (k.n + 2), k.n
    end
    local function remember()
        pcall(function() writefile(FILE, game:GetService("HttpService"):JSONEncode(KNOW)) end)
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
    -- the game has five, and writes on them what they do right now (names and words from your log):
    --             with the ball     your team has it     they have it
    --   pass      pass / lob        call                 contain
    --   shoot     shoot / curl      loft it              slide
    --   through   through           run                  press
    --   ss        sprint & skill    sprint               sprint & tackle
    local KINDS = {
        shoot   = { "shoot", "shoot" },
        pass    = { "pass", "pass" },
        through = { "through", "through" },
        call    = { "pass", "call" },
        run     = { "through", "run" },
        loft    = { "shoot", "loft" },
        contain = { "pass", "contain" },
        press   = { "through", "press" },
        slide   = { "shoot", "slide" },
        tackle  = { "ss", "tackle" },
        skill   = { "ss", "skill" },
        sprint  = { "ss", nil },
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
                    local text = string.lower(table.concat(words, " ")):gsub("%s+", " ")
                    local a, s = d.AbsolutePosition, d.AbsoluteSize
                    out[#out + 1] = { b = d, name = string.lower(d.Name), text = text, x = a.X + s.X / 2, y = a.Y + s.Y / 2, w = s.X, h = s.Y }
                    sig[#sig + 1] = string.format("%s '%s' at %.0f,%.0f", d.Name, text, a.X + s.X / 2, a.Y + s.Y / 2)
                end
            end
        end
        table.sort(sig)
        sig = table.concat(sig, " | ")
        if sig ~= "" and not BTN[sig] then
            BTN[sig] = true                 -- every combination once
            BTN.changes = (BTN.changes or 0) + 1
            if BTN.changes <= 25 then log("BUTTONS: " .. sig) end
        end
        BTN.list = out
        return out
    end
    local function button(kind)
        local name, word = KINDS[kind][1], KINDS[kind][2]
        for _, b in ipairs(buttons()) do
            if b.name == name and (not word or b.text:find(word, 1, true)) then return b end
        end
        return nil
    end
    local function tapButton(kind, seconds)
        local b = button(kind)
        if not b or DOWN.tap then return false end
        fingerDown("tap", b.x, b.y)
        task.delay(seconds or 0.09, function() fingerUp("tap") end)
        return true
    end

    -- a swipe on a button: up, down, left or right as you see it on the screen
    local function swipeButton(kind, dx, dy)
        local b = button(kind)
        if not b or DOWN.tap then return false end
        fingerDown("tap", b.x, b.y)
        task.spawn(function()
            for i = 1, 4 do
                task.wait()
                fingerMove("tap", dx * i * 14, dy * i * 14)
            end
            task.wait(0.03)
            fingerUp("tap")
        end)
        return true
    end

    -- ===== waking the touch buttons up =====
    -- in your log the buttons stayed hidden for two whole matches while the pc crosshair was on. the game goes by the
    -- last thing that was pressed, so a touch in the middle of the screen should bring them back
    local WAKE = { since = nil, at = -10, n = 0, places = { { 0.5, 0.42 }, { 0.62, 0.5 }, { 0.2, 0.6 }, { 0.4, 0.3 } } }
    local function touchShown()
        local g = pg:FindFirstChild("FS_Touch")
        return g ~= nil and g.Enabled
    end
    local function lastInput()
        local ok, t = pcall(function() return UIS:GetLastInputType() end)
        return ok and tostring(t):gsub("Enum.UserInputType.", "") or "?"
    end
    local function onButton(x, y)
        local hit = true                                -- if it can't tell, it doesn't tap
        pcall(function()
            local found = false
            for _, o in ipairs(pg:GetGuiObjectsAtPosition(x, y)) do
                if o:IsA("GuiButton") and o.Visible then found = true end
            end
            hit = found
        end)
        return hit
    end
    local function wake(now)
        if touchShown() then
            if WAKE.since then
                log(string.format("touch buttons are there (hidden for %.1fs, %d taps, last input %s)", now - WAKE.since, WAKE.n, lastInput()))
                WAKE.since, WAKE.n = nil, 0
            end
            return false
        end
        if not WAKE.since then
            WAKE.since, WAKE.n, WAKE.at = now, 0, now
            local cross = pg:FindFirstChild("Crosshair")
            log(string.format("touch buttons are hidden | crosshair %s | last input %s", cross and cross.Enabled and "on" or "off", lastInput()))
        end
        -- a short wait first: after a goal or a foul they're hidden for a moment anyway
        if now - WAKE.at > (WAKE.n < 6 and 1.6 or 8) and not DOWN.tap then
            WAKE.at, WAKE.n = now, WAKE.n + 1
            local v = workspace.CurrentCamera.ViewportSize
            local p = WAKE.places[(WAKE.n - 1) % #WAKE.places + 1]
            if onButton(v.X * p[1], v.Y * p[2]) then
                S.status = "a menu is open"             -- never press something in a menu
                return true
            end
            if WAKE.n <= 8 then log(string.format("tapping the screen to bring them back (%d)", WAKE.n)) end
            fingerDown("tap", v.X * p[1], v.Y * p[2])
            task.delay(0.08, function() fingerUp("tap") end)
        end
        S.status = WAKE.n >= 4 and "no buttons - tap the screen once yourself" or "bringing the touch buttons back"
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
        -- if the thumb does nothing there, try the spots your own thumb used in the first log
        STICK.places = {
            { STICK.x, STICK.y },
            { view.X * 0.143, view.Y * 0.536 },
            { view.X * 0.107, view.Y * 0.69 },
            { view.X * 0.112, view.Y * 0.516 },
            { a.X + s.X / 2, a.Y + s.Y * 0.3 },
        }
        STICK.x, STICK.y = STICK.places[KNOW.stick][1], STICK.places[KNOW.stick][2]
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
            STICK.downAt = os.clock()
        end
        if not STICK.sent or math.abs(wrap(s - STICK.sent)) > 0.05 then
            STICK.sent = s
            fingerMove("stick", math.sin(s) * STICK.r, -math.cos(s) * STICK.r)
        end
    end
    -- the thumb is down and pushing but you stand still: that spot doesn't work, take the next one
    local function stickWorks(speed)
        if not DOWN.stick or not STICK.downAt then return end
        if speed > 3 then
            STICK.stuck = nil
            if not STICK.proven then
                STICK.proven = true
                log(string.format("the stick works (spot %d)", KNOW.stick))
                remember()
            end
            return
        end
        STICK.stuck = STICK.stuck or os.clock()
        if os.clock() - math.max(STICK.stuck, STICK.downAt) > (STICK.proven and 4 or 1.6) then
            STICK.stuck = nil
            if not STICK.proven then
                KNOW.stick = KNOW.stick % 5 + 1
                S.tries = (S.tries or 0) + 1
                if S.tries <= 12 then log("the stick isn't moving you - trying spot " .. KNOW.stick) end
            end
            fingerUp("stick")
            STICK.at = nil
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
        this.markY = p and p.Y or (this.who == "script" and S.markLast) or nil
        S.markLast = nil
        log(string.format("  let go after %.2fs | mark %s %s", this.released - this.at, p and short(p) or "none", txt or ""))
        task.spawn(function()
            local t = target()
            local b = ball()
            local from, last, n, result = b and b.Position, b and b.Position, 0, nil
            local lastT, best = os.clock(), 0
            local crossY = nil
            while alive and b and b.Parent and os.clock() - this.released < 2.6 do
                task.wait()
                local now, pos = os.clock(), b.Position
                local v = (pos - last) / math.max(now - lastT, 1e-3)
                if t and not result and (pos.X - t.x) * (last.X - t.x) <= 0 and math.abs(pos.X - last.X) > 1e-3 then
                    local k = (t.x - last.X) / (pos.X - last.X)
                    local at = last + (pos - last) * k
                    crossY = at.Y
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
            -- learn from it: how fast shots fly, and whether they land higher or lower than the mark said
            if best > 40 then KNOW.shotSpeed = clamp(KNOW.shotSpeed + (best - KNOW.shotSpeed) * 0.3, 40, 160) end
            if this.markY and crossY then
                KNOW.up = clamp(KNOW.up + (crossY - this.markY - KNOW.up) * 0.25, -1.5, 1.5)
                log(string.format("  mark said %.1f up, it was %.1f (off by %+.1f on average)", this.markY, crossY, KNOW.up))
            end
            remember()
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
    local W = { opp = {}, mates = {}, oppMax = 13.5 }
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
        for _, e in ipairs(W.opp) do
            local sp = e.v.Magnitude
            if not e.keeper and sp > W.oppMax and sp < 19 then W.oppMax = W.oppMax + (sp - W.oppMax) * 0.05 end
        end
        -- who has it
        if myD < 5.6 and W.ballY < 4 and myD < nearD + 0.6 then W.owner = "me"
        elseif near and nearD < 4.6 then W.owner = near.side
        else W.owner = nil end
        if W.owner ~= W.was then
            W.was, W.since = W.owner, now
            W.carryFrom, W.carryAt = W.me, now
        end
        return true
    end
    -- a loose ball: who's going to have it? "me", "H" or "A"
    local function whoGets(chase)
        local _, best = chase(W.me, W.fast or 14)
        local who, mine = "me", best
        for _, list in ipairs({ W.mates, W.opp }) do
            for _, e in ipairs(list) do
                local _, t = chase(e.p, e.keeper and 11 or 15)
                if t < best then best, who = t, e.side end
            end
        end
        return who, best, mine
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
    local function onPitch()
        local pitch = workspace:FindFirstChild("Pitch")
        local L, Wd = 159, 103
        if pitch then
            L = (tonumber(pitch:GetAttribute("Length")) or 318) / 2
            Wd = (tonumber(pitch:GetAttribute("Width")) or 206) / 2
        end
        return L, Wd
    end

    -- ===== what a spot on the pitch is worth =====
    -- 0 = your own half, 1 = right in front of their goal
    local function worth(p)
        local dx = math.max((W.goal.x - p.X) * W.s, 0)
        local dist = math.sqrt(dx * dx + p.Z * p.Z * 1.6)
        return 1 / (1 + math.exp((dist - 66) / 34))
    end
    -- seconds until one of them can be at the ball if you run that way
    local function timeThere(u, speed)
        local best = 2.4
        for _, e in ipairs(W.opp) do
            local rel = e.p + e.v * 0.1 - W.ball
            if rel.Magnitude < 60 then
                local fast = e.keeper and 11 or W.oppMax
                for k = 1, 16 do
                    local t = k * 0.15
                    if t >= best then break end
                    local dx, dz = u.X * speed * t - rel.X, u.Z * speed * t - rel.Z
                    local reach = 1.8 + fast * math.max(0, t - 0.12)
                    if dx * dx + dz * dz < reach * reach then best = t; break end
                end
            end
        end
        return best
    end

    -- ===== shooting =====
    local busy, busyAt = false, 0
    local lastShot, lastPass, lastTackle, lastCall = -10, -10, -10, -10
    -- best corner from a spot, and the chance it goes in: can the keeper get there, is someone in the way
    local function bestShot(from, pressed)
        local t = W.goal
        local dx = math.abs(t.x - from.X)
        local dist = math.sqrt(dx * dx + from.Z * from.Z)
        if dist > cfg.range or dx < 0.5 then return 0, 0, dist end
        local open = math.deg(math.abs(math.atan2(t.half - from.Z, dx) - math.atan2(-t.half - from.Z, dx)))
        if open < cfg.minOpen then return 0, 0, dist, open end
        local gk = flat(t.gk.Position)
        local best, aim = 0, 0
        for _, z in ipairs({ -8.6, -7, -4, 0, 4, 7, 8.6 }) do
            local to = Vector3.new(t.x, 0, z)
            local way = to - from
            local len = way.Magnitude
            local u = way / len
            -- the keeper: how far he is off the line, and how far he gets until the ball passes him
            local along = clamp((gk - from):Dot(u), 0, len)
            local off = (gk - from - u * along).Magnitude
            local reach = 2.4 + cfg.keeper * math.max(0, along / KNOW.shotSpeed - 0.22)
            local p = clamp(0.45 + (off - reach) * 0.2, 0.05, 0.95)
            -- the posts: shots spread with distance
            local spread = 0.7 + len * cfg.spread + (pressed and 0.8 or 0)
            p = p * clamp((t.half - math.abs(z)) / spread * 0.55 + 0.25, 0.1, 1)
            for _, e in ipairs(W.opp) do
                if not e.keeper then
                    local rel = e.p - from
                    local a = rel:Dot(u)
                    if a > 0.5 and a < len and (rel - u * a).Magnitude < 1.7 + a * 0.02 then p = p * (a < 12 and 0.35 or 0.7) end
                end
            end
            if p > best then best, aim = p, z end
        end
        return best, aim, dist, open
    end
    local function facing()
        local r = me()
        local f = r and flat(r.CFrame.LookVector) or Vector3.new(W.s, 0, 0)
        return f.Magnitude > 0.1 and f.Unit or Vector3.new(W.s, 0, 0)
    end
    local function shoot(t, why, aimZ, fixed)
        local b = button("shoot")
        if not b then S.status = "no shoot button on screen"; return false end
        busy, busyAt = true, os.clock()
        lastShot = busyAt
        task.spawn(function()
            local reason = "time's up"
            local okC, err = pcall(function()
                log("AUTO shot: " .. why)
                sprint(false)
                local fix = 0
                local pressed = select(2, nearestTo(W.opp, W.ball, true)) < 5
                startRec("script")
                fingerDown("shoot", b.x, b.y)
                local start, was = os.clock(), nil
                while alive do
                    task.wait()
                    local held = os.clock() - start
                    if held >= (fixed or cfg.maxHold) then break end
                    if not live() then reason = "match stopped"; break end
                    if yours() then reason = "you took over"; break end
                    local bp = ball()
                    local mp = me()
                    local gap = bp and mp and flat(bp.Position - mp.Position) or Vector3.new(0, 0, 0)
                    if bp and cfg.mode == "everything" then
                        local way = flat(Vector3.new(t.x, 0, aimZ + fix) - bp.Position)
                        -- stay on the ball: a shot only happens when it's at your feet
                        steer(gap.Magnitude > 2.4 and gap + way.Unit or way)
                    end
                    local p, txt = mark()
                    if p then S.markSeen = true; S.markLast = p.Y end
                    local full, za, zb = power()
                    if fixed then
                        -- a set piece or a stuck ball: just the time
                    elseif p and math.abs(p.X - t.x) < 8 then
                        fix = clamp(fix + (aimZ - p.Z) * 0.04, -9, 9)
                        local up = p.Y + KNOW.up
                        local inside = math.abs(p.Z) < t.half - cfg.postGap and up < cfg.tooHigh
                        -- wait a moment longer while the mark is still sliding to the corner
                        local there = math.abs(p.Z - aimZ) < 2.5 or up > cfg.high + 0.9
                        if held > 0.06 and inside and (up >= cfg.high or txt == "TOP") and there then reason = "mark is high and inside"; break end
                        if was and not inside then reason = "mark is leaving the goal"; break end
                        was = inside and held > 0.06 or nil
                    elseif full then
                        -- the bar fills about 1.8 a second. let go in the first half of the zone, earlier when they're on you
                        local want = za and (za + (zb - za) * (pressed and 0.2 or 0.45)) or (pressed and 0.45 or 0.6)
                        if full + 0.03 >= want then reason = string.format("power %.2f%s", full, za and " in the zone" or ""); break end
                        if held > 0.12 and gap.Magnitude > 4.2 then reason = "the ball is getting away"; break end
                    elseif held >= cfg.hold then
                        reason = "no mark and no bar, used the time"
                        break
                    end
                end
            end)
            fingerUp("shoot")
            log("  AUTO lets go: " .. (okC and reason or tostring(err)))
            endRec()
            task.wait(0.15)
            busy = false
        end)
        return true
    end

    -- ===== passing =====
    local function offsideLine()
        local a, b = -1e9, -1e9
        for _, e in ipairs(W.opp) do
            local x = e.p.X * W.s
            if x > a then a, b = x, a elseif x > b then b = x end
        end
        return math.max(b, W.ball.X * W.s, 0)
    end
    -- the pass that's worth the most: chance it arrives x what the spot is worth
    local function bestPass()
        local best, bv = nil, 0
        local line = offsideLine()
        for _, m in ipairs(W.mates) do
            local d0 = (m.p - W.ball).Magnitude
            local to = m.p + m.v * clamp(d0 / KNOW.passSpeed, 0.2, 1.2)
            local way = to - W.ball
            local d = way.Magnitude
            local onside = m.p.X * W.s < line + 0.3
            if not m.keeper and onside and d > cfg.passMin and d < cfg.passMax then
                local room = lane(W.ball, to, W.opp, 0.12)
                local _, free = nearestTo(W.opp, to, true)
                local p = clamp((room - 0.3) / 4, 0, 1) * clamp(free / 7, 0.2, 1) * clamp(1.15 - d / 140, 0.5, 1)
                -- behind your back it takes a turn first, and that's when you lose it
                p = p * clamp(0.75 + 0.3 * facing():Dot(way.Unit), 0.45, 1)
                -- the game picks who it goes to by where you look: someone closer on the same line would get it
                for _, o in ipairs(W.mates) do
                    if o ~= m and not o.keeper then
                        local rel = o.p - W.ball
                        if rel.Magnitude < d and rel.Magnitude > 2 and rel.Unit:Dot(way.Unit) > 0.97 then p = p * 0.6 end
                    end
                end
                local v = p * worth(to)
                if v > bv then
                    best, bv = { m = m, to = to, d = d, gain = way.X * W.s, room = room, free = free, p = p, v = v }, v
                end
            end
        end
        -- a through ball: into the space in front of someone who's running at their goal
        if button("through") then
            for _, m in ipairs(W.mates) do
                local on = m.p.X * W.s
                if not m.keeper and on < line + 0.3 and on > W.ball.X * W.s - 4 then
                    local to = m.p + m.v * 0.6 + Vector3.new(W.s * 14, 0, 0)
                    local way = to - W.ball
                    local d = way.Magnitude
                    if d > 14 and d < cfg.passMax and math.abs(to.X) < 146 then
                        local room = lane(W.ball, to, W.opp, 0.12)
                        local _, theirs = nearestTo(W.opp, to, false)
                        local lead = theirs - (to - m.p).Magnitude * 0.8
                        local p = clamp((room - 0.3) / 4, 0, 1) * clamp((lead + 4) / 10, 0, 0.9) * clamp(0.75 + 0.3 * facing():Dot(way.Unit), 0.45, 1)
                        p = p * (0.5 + chanceOf("pass", "through"))
                        local v = p * worth(to)
                        if v > bv then
                            best, bv = { m = m, to = to, d = d, gain = way.X * W.s, room = room, free = theirs, p = p, v = v, kind = "through" }, v
                        end
                    end
                end
            end
        end
        return best
    end
    local function pass(p, why)
        local kind = p.kind or "pass"
        if not button("pass") then
            if not S.noPass then S.noPass = true; log("no pass button found - it only dribbles and shoots") end
            return false
        end
        busy, busyAt = true, os.clock()
        lastPass = busyAt
        S.passes = S.passes + 1
        task.spawn(function()
            local n = S.passes
            pcall(function()
                log(string.format("%s %d to %s: %s | %.0f studs, %+.0f forward, lane %.1f, he's %.0f free", kind == "through" and "THROUGH" or "PASS", n, p.m.name, why, p.d, p.gain, p.room, p.free))
                sprint(false)
                local t0 = os.clock()
                -- point the stick at him and pass. a full turn first took so long that the ball was gone
                while alive and os.clock() - t0 < 0.16 do
                    steer(p.to - W.ball)
                    task.wait()
                    if os.clock() - t0 > 0.05 and facing():Dot((p.to - W.ball).Unit) > 0.6 then break end
                end
                tapButton(kind, clamp(0.06 + p.d * 0.002, 0.08, 0.2))
                t0 = os.clock()
                while alive and os.clock() - t0 < 0.2 do steer(p.to - W.ball); task.wait() end
                W.runUntil = os.clock() + 3.5
            end)
            busy = false
            local fast = 0
            local t1 = os.clock()
            while alive and os.clock() - t1 < 1.5 do
                task.wait(0.05)
                fast = math.max(fast, W.ballV.Magnitude)
            end
            if fast > 22 and fast < 85 then KNOW.passSpeed = KNOW.passSpeed + (fast * 0.8 - KNOW.passSpeed) * 0.2 end
            if alive and look() then
                local got = W.owner == "H" or (W.owner == nil and whoGets(W.chase) == "H")
                count("pass", kind, got)
                log(string.format("  pass %d after 1.9s: ball %s, with %s, went %.0f", n, short(W.ball), W.owner == "H" and W.near.name or tostring(W.owner or "nobody"), fast))
            end
        end)
        return true
    end

    -- ===== running with the ball =====
    -- a skill move past the defender: left or right of where you're going. it keeps score of what works,
    -- also of doing nothing, and drops it if it doesn't help
    local lastSkill = -10
    local function skill(now, dir)
        lastSkill = now
        local pick, bs = "none", -1
        for _, k in ipairs({ "left", "right", "none" }) do
            local p, n = chanceOf("skill", k)
            local score = p + 0.5 / math.sqrt(n + 1)
            if score > bs then pick, bs = k, score end
        end
        if pick ~= "none" then
            sprint(false)
            if not swipeButton("skill", pick == "left" and -1 or 1, 0) then return false end
        end
        S.skills = (S.skills or 0) + 1
        local n = S.skills
        task.delay(1, function()
            if not alive then return end
            local kept = W.owner == "me"
            count("skill", pick, kept)
            if n <= 60 then log(string.format("SKILL %d %s: %s", n, pick, kept and "still have the ball" or "lost it")) end
        end)
        return pick ~= "none"
    end

    local lastHeading = nil
    local function dribble()
        local L, Wd = onPitch()
        local gx = W.goal.x
        local out = (gx - W.ball.X) * W.s                       -- studs left to the goal line
        -- far out: come inside on the way. close: straight at the goal
        local aim = out > 60 and Vector3.new(gx - W.s * 30, 0, W.ball.Z * 0.4) or Vector3.new(gx, 0, clamp(W.ball.Z * 0.2, -8, 8))
        local base = math.atan2(aim.Z - W.ball.Z, aim.X - W.ball.X)
        local now = facing()
        local speed = W.fresh and 15 or 12
        local best, bs, time = base, -1e9, 0
        for i = -11, 12 do
            local a = base + math.rad(i * 15)
            local u = Vector3.new(math.cos(a), 0, math.sin(a))
            -- turning costs time
            local turn = math.acos(clamp(now:Dot(u), -1, 1))
            local t = timeThere(u, speed * (1 - turn * 0.18))
            local e = W.ball + u * 13
            local score = math.cos(a - base) * cfg.forward + math.min(t, 1.8) * cfg.dodge - math.max(0, math.abs(e.Z) - 45) * 0.12
            if math.abs(e.Z) > Wd - 5 then score = score - 14 end
            if math.abs(e.X) > L - 3 then score = score - 14 end
            if lastHeading then score = score + math.cos(a - lastHeading) * 2.5 end
            if score > bs then best, bs, time = a, score, t end
        end
        lastHeading = best
        return Vector3.new(math.cos(best), 0, math.sin(best)), time
    end

    -- ===== without the ball =====
    local spot = { p = nil, at = -10 }
    local function getOpen()
        local now = os.clock()
        local ours = W.side ~= "A"
        if spot.p and spot.ours == ours and now - spot.at < 0.6 then return spot.p end
        local L = onPitch()
        local front = math.max(math.min(offsideLine() - 2.5, L - 14), cfg.stayUp)
        local bx = W.ball.X * W.s
        local best, bs = nil, -1e9
        local go = now < (W.runUntil or 0)             -- just passed it: run on
        for _, ahead in ipairs(ours and (go and { 22, 36, 50 } or { 4, 14, 26, 40 }) or { 18, 32 }) do
            for _, z in ipairs({ -40, -26, -13, 0, 13, 26, 40 }) do
                local p = Vector3.new(W.s * clamp(bx + ahead, cfg.stayUp, front), 0, z)
                local _, free = nearestTo(W.opp, p, true)
                local _, crowd = nearestTo(W.mates, p, true)
                local score = math.min(free, 16) * 1.0 + math.min(lane(W.ball, p, W.opp, 0.1), 7) * 1.6 + math.min(crowd, 16) * 0.6
                    - (p - W.me).Magnitude * 0.22 + worth(p) * cfg.runs - math.max(0, (p - W.ball).Magnitude - cfg.link) * 0.35
                if spot.p and (spot.p - p).Magnitude < 10 then score = score + 4 end
                if score > bs then best, bs = p, score end
            end
        end
        spot.p, spot.at, spot.ours = best, now, ours
        return best
    end
    -- where to run to get a rolling ball, and how long it takes. it slows down by about 10.5 studs/s every second
    -- (measured in your first log)
    local function chaseSpot(p, speed)
        local v = W.ballV.Magnitude
        local u = v > 0.5 and W.ballV / v or Vector3.new(0, 0, 0)
        local stop = v / 10.5
        for i = 0, 20 do
            local t = i * 0.12
            local k = math.min(t, stop)
            local b = W.ball + u * (v * k - 5.25 * k * k)
            if (b - p).Magnitude <= speed * math.max(0, t - 0.1) + 1.5 then return b, t end
        end
        local b = W.ball + u * (v * stop - 5.25 * stop * stop)
        return b, 0.1 + (b - p).Magnitude / speed
    end
    W.chase = chaseSpot
    local function mineToChase()
        local _, mine = chaseSpot(W.me, 14)
        local first = true
        for _, m in ipairs(W.mates) do
            if not m.keeper then
                local _, his = chaseSpot(m.p, 14)
                if his < mine - (W.chasing and 0.45 or 0.12) then first = false end
            end
        end
        return first, mine
    end

    local function tackle(now, d)
        if not button("tackle") then return end
        -- it's the sprint button: let go of it first, then tap it
        sprint(false)
        lastTackle = now
        S.tackles = S.tackles + 1
        local n, who = S.tackles, W.near.name
        task.delay(0.04, function()
            if alive and button("tackle") then tapButton("tackle", 0.08) end
        end)
        task.delay(0.8, function()
            if not alive then return end
            local won = W.owner == "me" or (W.owner ~= "A" and (W.ball - W.me).Magnitude < 7)
            count("tackle", "ss", won)
            if won then S.won = (S.won or 0) + 1 end
            if n <= 80 then log(string.format("TACKLE %d on %s, %.1f from the ball: %s", n, who, d, won and "won it" or "no")) end
            if n % 5 == 0 then remember() end
        end)
    end

    -- ===== playing =====
    -- your breath: fresh you sprint 17.5, out of breath only 13.5. it lasts about 10 seconds of sprinting
    local BREATH = { left = 1, at = os.clock() }
    local function breathe(now)
        local dt = math.min(now - BREATH.at, 0.5)
        BREATH.at = now
        local v = W.myV.Magnitude
        if DOWN.sprint and v > 6 then BREATH.left = BREATH.left - 0.09 * dt
        else BREATH.left = BREATH.left + (v > 4 and 0.05 or 0.08) * dt end
        -- what you really run says more than the guess
        if DOWN.sprint and W.owner ~= "me" and now - DOWN.sprint.at > 1.3 and now - STICK.since > 1 and v > 9 then
            if v < 14.5 then BREATH.left = math.min(BREATH.left, 0.1) elseif v > 16.5 then BREATH.left = math.max(BREATH.left, 0.35) end
        end
        BREATH.left = clamp(BREATH.left, 0, 1)
        W.fresh = BREATH.left > 0.15
        W.fast = W.fresh and 16.5 or 13
    end
    -- how much breath has to be left for this: 0 = always sprint, 0.5 = only when well rested
    local function wantSprint(on, need)
        local now = os.clock()
        need = (need or 0) * cfg.rest - (DOWN.sprint and 0.12 or 0)           -- don't flicker on and off
        sprint(on and BREATH.left >= need and now - lastTackle > 0.2 and not DOWN.tap)
    end
    -- the thumb pushes where the camera says, and your log shows that's right (1 degree off on average). only if it's
    -- clearly and steadily wrong it gets turned
    local OFFS = {}
    local function learnView()
        local now = os.clock()
        if not STICK.want or now - STICK.since < 1 or W.myV.Magnitude < 7 or now - (OFFS.at or -10) < 0.5 then return end
        local _, bump1 = nearestTo(W.opp, W.me)
        local _, bump2 = nearestTo(W.mates, W.me)
        if math.min(bump1, bump2) < 5 then return end
        OFFS.at = now
        OFFS[#OFFS + 1] = wrap(math.atan2(W.myV.Z, W.myV.X) - STICK.want)
        if #OFFS < 8 then return end
        local x, y = 0, 0
        for i = 1, #OFFS do x, y = x + math.cos(OFFS[i]), y + math.sin(OFFS[i]) end
        local mean, same = math.atan2(y, x), math.sqrt(x * x + y * y) / #OFFS
        if same > 0.95 and math.abs(mean) > 0.45 then
            STICK.rot = wrap(STICK.rot + mean)
            log(string.format("always running %.0f deg off where the stick points - turned it (now %.0f)", math.deg(mean), math.deg(STICK.rot)))
        end
        for i = #OFFS, 1, -1 do OFFS[i] = nil end
    end
    local function withBall(now)
        local mineFor = now - W.since
        local _, gap = nearestTo(W.opp, W.ball, true)
        local fighting = W.myD > gap - 0.3 or W.ballY > 3.5
        local feet = W.myD < cfg.feet
        local dir, time = dribble()
        local p, aimZ, dist = bestShot(W.ball, gap < 5)
        S.status = string.format("on the ball | %.0f out | %.1fs until they're here", dist, time)

        -- a shot: good enough, or it won't get better from here
        if p > cfg.poor and not fighting and mineFor > 0.1 and now - lastShot > 0.9 then

            local aim = Vector3.new(W.goal.x, 0, aimZ) - W.ball
            local later = 0
            if time > 0.9 and dist > 16 then later = bestShot(W.ball + dir * 9, gap < 5) * cfg.wait end
            if p >= cfg.good or p >= later then
                if not feet and cfg.mode == "everything" then
                    -- catch up with the ball first, without kicking it further ahead
                    S.status = "getting the ball under control to shoot"
                    steer(W.ball + aim.Unit * 0.5 - W.me)
                    sprint(W.myD > 4.5)
                    return
                elseif facing():Dot(aim.Unit) > 0.6 or dist < 12 then
                    if shoot(W.goal, string.format("%.0f studs, %.0f%% chance, corner %+.0f", dist, p * 100, aimZ), aimZ) then return end
                elseif cfg.mode == "everything" and time > 0.35 then
                    S.status = "turning to shoot"
                    steer(aim)
                    sprint(false)
                    return
                end
            end
        end
        if cfg.mode ~= "everything" then return end

        if now - W.carryAt > 1 and (W.me - W.carryFrom).Magnitude > 3 then W.carryFrom, W.carryAt = W.me, now end
        -- a pass: worth more than keeping it, counting how soon they're on you
        if now - lastPass > 0.9 and mineFor > 0.15 and W.myD < cfg.feet + 0.6 then
            local q = bestPass()
            if q then
                -- being caught isn't losing it: they still have to win it
                local keep = cfg.brave + (1 - cfg.brave) * clamp(time / 1.5, 0, 1)
                local mine = worth(W.ball + dir * 8) * keep
                if time < cfg.calm and q.p > 0.3 and q.v > mine then
                    if pass(q, string.format("they're %.1fs away", time)) then return end
                elseif q.p > 0.55 and q.v > mine * cfg.passGain + 0.04 then
                    if pass(q, "he's better placed") then return end
                end
            end
        end
        -- they're on you and there's no pass: try to go past him
        if time < cfg.skillAt and feet and now - lastSkill > 1.8 and button("skill") then
            if skill(now, dir) then return end
        end
        if now - W.carryAt > 2.4 then
            -- on the ball but not going anywhere: a kick-off, a free kick, a corner
            W.carryAt = now
            log("not moving with the ball - playing it")
            local q = bestPass()
            if q and pass(q, "restart") then return end
            if shoot(W.goal, "restart", 0, 0.35) then return end
        end
        -- run to just behind where the ball should go next, so the next touch goes that way
        steer(W.ball + dir * 4 - W.me)
        -- with room in front: go. with someone close: keep the ball closer
        wantSprint((time > cfg.slow or gap > 9) and dir:Dot(facing()) > 0.5, 0.05)
    end
    local lastPress, lastRun = -10, -10
    local function withoutBall(now)
        local toBall = (W.ball - W.me).Magnitude
        local mine, secs = mineToChase()
        -- a pass that's still rolling belongs to whoever gets there first
        local who, first, mySecs = W.owner, 0, 0
        if not who then who, first, mySecs = whoGets(chaseSpot) end
        W.side = who == "me" and "H" or who
        local theirs = who == "A"
        -- close enough to step in front of their pass
        local steal = W.owner == nil and theirs and mySecs < first + 0.35
        W.chasing = W.owner ~= "H" and (who == "me" or steal or (theirs and W.owner == "A" and (mine or toBall < 9))
            or (theirs and mine and mySecs < first + 1.5) or (W.owner == nil and mine and mySecs < first + 0.2))
        if W.chasing then
            if W.owner == "A" and W.near then
                -- meet him where he's going, on your goal's side of him, instead of running after his back
                local him = W.near
                local d = (him.p - W.me).Magnitude
                local p = him.p + him.v * clamp(d / 15, 0.1, 1.2) + Vector3.new(-W.s * clamp(d * 0.4, 0, 4), 0, 0)
                if toBall < 6 then p = W.ball + him.v * 0.25 end
                steer(p - W.me)
                wantSprint(toBall > 3.8, toBall < 25 and 0 or 0.3)
                S.status = "closing down " .. him.name
                -- only while it's clearly his
                if toBall < cfg.tackle and now - lastTackle > 1.1 and not him.keeper and now - W.since > 0.12 and him.d < toBall + 0.8 then
                    -- not from behind, that's a foul
                    local side = W.me - him.p
                    local behind = him.face.Magnitude > 0.1 and side.Magnitude > 0.1 and side.Unit:Dot(him.face.Unit) < -0.3
                    if not behind then tackle(now, toBall) end
                end
                -- and let the others help
                if now - lastPress > 6 and toBall < 30 and tapButton("press", 0.08) then lastPress = now end
            else
                steer(chaseSpot(W.me, W.fast) - W.me)
                wantSprint(toBall > 4, 0)
                S.status = "going for the ball"
            end
            return
        end
        local p = getOpen()
        local d = p and (p - W.me) or Vector3.new(0, 0, 0)
        if d.Magnitude > 3 then steer(d) else steer(nil) end
        if theirs then
            wantSprint(d.Magnitude > 45, 0.7)
            S.status = "holding position"
            return
        end
        wantSprint(d.Magnitude > 10, now < (W.runUntil or 0) and 0.1 or 0.4)
        S.status = now < (W.runUntil or 0) and "running on after the pass" or "getting open"
        if who == "H" and toBall < 65 then
            local _, free = nearestTo(W.opp, W.me, true)
            local onside = W.me.X * W.s < offsideLine() - 0.5
            local clearLane = lane(W.ball, W.me, W.opp, 0.1) > 2.5
            if onside and free > 6 and clearLane and now - lastCall > 2.5 and tapButton("call", 0.09) then
                lastCall = now
                S.calls = (S.calls or 0) + 1
            elseif onside and W.me.X * W.s > offsideLine() - 18 and W.me.X * W.s > W.ball.X * W.s and now - lastRun > 4 and now - lastCall > 0.8
                and tapButton("run", 0.09) then
                -- ask for it behind their defence and go
                lastRun = now
                W.runUntil = now + 2.5
                S.runs = (S.runs or 0) + 1
            end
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
            breathe(now)
            if wake(now) then steer(nil); sprint(false); return end
            if not onlyBots() then allUp(); S.status = "real players in this match - hands off"; return end
            if now - ROW.at > 0.5 then
                ROW.at = now
                ROW.n = (ROW.n or 0) + 1
                if ROW.n <= 1500 then
                    log(string.format("  . me %.0f,%.0f v %.0f | ball %.0f,%.0f | %s | %s | stick %s%s", W.me.X, W.me.Z, W.myV.Magnitude,
                        W.ball.X, W.ball.Z, W.owner == "me" and "MINE" or W.owner and W.near.name or "loose", S.status,
                        STICK.want and string.format("%.0f", math.deg(STICK.want)) or "-", DOWN.sprint and " sprint" or "") .. string.format(" | breath %.1f", BREATH.left))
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
                stickWorks(W.myV.Magnitude)
            end
            if W.owner == "me" then
                W.side = "H"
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
        local text = table.concat(LOG, "\n")
        -- the clipboard has a limit: keep the start (buttons, code) and the end
        if #text > 185000 then text = text:sub(1, 95000) .. "\n... (middle cut) ...\n" .. text:sub(-90000) end
        text = text .. string.format("\nshots %d, goals %d, passes %d, tackles %d, balls won %d, skills %d, calls %d, runs %d, stick turned %.0f deg",
            S.shots, S.goals, S.passes, S.tackles, S.won or 0, S.skills or 0, S.calls or 0, S.runs or 0, math.deg(STICK.rot))
        pcall(function() text = text .. "\nlearned: " .. game:GetService("HttpService"):JSONEncode(KNOW) end)
        local okC = pcall(function() setclipboard(text) end)
        local okW = writefile and pcall(writefile, "FootballSuperstar_log.txt", text)
        b.Text = (okC or okW) and "copied" or "can't copy"
        task.delay(1.2, function() b.Text = "copy log" end)
    end)
    chip(109, 79, 100, function() return "unload" end, function() unload() end)
    task.spawn(function()
        while alive do
            l1.Text = tostring(S.status)
            l2.Text = string.format("shots %d | goals %d | passes %d | won %d", S.shots, S.goals, S.passes, S.won or 0)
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
