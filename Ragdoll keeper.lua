-- Ragdoll Soccer | Auto Goalkeeper v23  (Delta, mobile)
-- Full source. Run it with the loader (RagdollKeeper_loader.lua) so its size never matters:
--   put this file in Delta's workspace folder (where RagdollGK_log.txt gets saved) and run the loader.
-- Walks / sprints / dives your keeper through normal inputs only. No teleports, nothing written to the ball.
-- "set goal" once per map if auto goal misses (stand mid goal line, camera at the pitch).
-- v16: meets shots where you stand instead of running back to the line, back-pedals only for lobs,
--   measures ball speed/curve over 0.2s, knows who has the ball (you / an attacker dribbling),
--   closes down 1v1s, sweeps only when you're closest, no twitching, logs every shot's result.
-- v16.1: if anything breaks while starting, a red box shows the error (and copies it) instead of
--   silently loading nothing. Panel now sits in the executor's hidden GUI layer so the game can't remove it.
-- v17 (from your log - 4 shots: 1 saved, 3 goals):
--   * you got knocked flat at 1562 and stayed on the floor for ~55s. It kept steering you but a
--     body lying down doesn't walk, so on shot #4 you were stuck in the middle while the right
--     spot (near post, exactly where the ball went) was 14 studs away. Now it notices you're down
--     and gets you up: game jump button / Space / a W tap, and logs which one worked
--   * shots here are 115-145 studs/s from ~35 studs out: about 0.25s to react, and a dive covers
--     ~30 studs/s. Reacting alone can't cover a 41-wide goal, so it now READS THE SHOOTER: the
--     attacker next to the ball, where he's facing, and leans toward that side before the kick.
--     Every shot logs where he was facing vs where the ball went, so the next log shows if it works
--   * comes further off the line (up to 12) when the ball is 20-50 studs out: the same body
--     covers more of the shooter's angle
-- v23 (from your log - no more freezes, 0 STUCK lines; 4 saves, 2 goals - both from point-blank,
--   143 and 80 studs/s, 0.1-0.2s to react. On #18 the read said +17.5 and the ball went +18.8,
--   but walking at 19 you were still 10 studs short):
--   * sprint is back, without the freeze: on a phone it now TAPS the game's sprint button instead
--     of holding a finger on it. The first tap is a test: if your speed jumps (31 instead of 19)
--     the button is a toggle and it gets used, tapped off again when the run is over. If the tap
--     does nothing it logs that and leaves sprint off for the rest of the session. It only ever
--     taps sprint OFF if it turned it on itself, so your own sprint is left alone
-- v22 (from your log - no goals, all 3 dives went the right way, but your keeper was FROZEN
--   for most of the match): it kept telling you to move (sprint on) and you moved ~0.1 stud/s,
--   once for a full minute, and on shot #5 you were still stuck 15 studs wide. Every time it let
--   go of sprint you moved straight away. On a phone "sprint" means it holds a virtual finger on
--   the game's sprint button, and this game's controls freeze while that finger is down.
--   * sprint is OFF by default on phones now (chip still there to try it)
--   * a stuck detector: told to move but moved under 1 stud in 0.8s -> lets go of sprint (and
--     bans it for 15s; turns it off for good after 2 freezes), lifts every virtual finger it
--     might have left down, and logs a STUCK line with what the controller says, so if it's
--     something else the next log shows what
-- v21 (from your log - the goal was a WRONG-WAY dive, 8.9 studs away from the ball):
--   * it picked Q/E from the way your body faced. Your body faced the ball, which was off to the
--     side, so left/right came out backwards. Every dive in your logs fits Q/E being left/right
--     of the CAMERA instead (this one went exactly opposite, which only the camera explains), so
--     the side is now worked out from the camera. If the camera looks along the goal line (Q/E
--     would go in/out of the goal, not across), it runs instead of diving into nowhere
--   * on a shot it squares your body up to the pitch, so body and camera agree either way
--   * each dive logs what camera and body said, so the next log confirms which one the game uses
-- v20 (from your log - 5 shots: 1 saved, 1 goal, 3 wide):
--   * the goal (#2) was a slow roller that an attacker ran onto and smashed first time. The log
--     still filed it under the slow shot, so the real one never got its own line. Now a shot that
--     gets re-touched before it reaches you is closed as "re-touched" and the new one is logged
--   * dives go a little earlier on a laggy connection (+ half your ping): the server sees your
--     keeper where he was that long ago, and you had 280-300ms spikes this match
--   * between rounds it saw you as keeper while you were still in the lobby, 295 studs away, and
--     tried to walk you to the goal with sprint on. Now it waits while you're 120+ studs from it
-- v19 (from your log - 17 shots: 9 saved, 1 goal, the rest wide / not on you):
--   * twice it froze in "you're steering" for 6s right after a jump / dive: the virtual tap that
--     keeps the game in touch mode got counted as your thumb and its "lifted" never came. Now only
--     a finger that actually DRAGS on the left side counts as steering (a virtual tap never drags)
--   * the one goal (#17) curved ~11 studs after the kick. The curve reading needed the kick to be
--     0.2s old before it worked, so the dive went off a straight-line guess. Now the ball history
--     restarts at the kick and the curve shows up after ~0.06s, and the dive waits for the latest
--     moment it can still reach (keeps running meanwhile), so it dives on the curved path
--   * the read matched the shot's first direction on 6 of 7 shots it had: leans harder (0.7) and
--     reads shooters up to 10 studs from the ball (was 7, missed most long-range shots)
-- v18 (from your log - shot #4 was a real save off the read, but then it sat in "you're steering"
--   for the last 100s and never took over again): the dive's virtual tap that keeps the game in
--   touch mode landed outside the (minimized) panel, counted as your thumb on the stick, and its
--   "finger lifted" never arrived. Now its own taps are never counted as you, a touch that's been
--   still for 6s or already ended is dropped, and the diag shows how many touches it thinks you hold.
--   Shot results now say SAVED only if the ball actually came near you (wide rollers were "saves")
--   * dives now go off the SIDEWAYS distance only (it dived "left 1.0 studs" because it was 4
--     studs off in depth), no dive under 0.08s (useless, you were still lying from it when the
--     next shot came), and 2s between dives

local VERSION = "v23"   -- shown on the panel title, in the log and in the error box

local function showStartError(msg)
    msg = tostring(msg)
    pcall(warn, "[Auto Keeper] " .. msg)
    pcall(function() (setclipboard or toclipboard)(msg) end)
    pcall(function()
        local sg = Instance.new("ScreenGui")
        sg.Name = "RagdollGKError"
        sg.ResetOnSpawn = false
        sg.DisplayOrder = 1000
        local t = Instance.new("TextButton")
        t.Size = UDim2.new(0, 330, 0, 170)
        t.Position = UDim2.new(0, 12, 0, 8)
        t.BackgroundColor3 = Color3.fromRGB(70, 20, 20)
        t.BorderSizePixel = 0
        t.TextColor3 = Color3.new(1, 1, 1)
        t.TextWrapped = true
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.TextYAlignment = Enum.TextYAlignment.Top
        t.Font = Enum.Font.Code
        t.TextSize = 11
        t.Text = "Auto Keeper " .. VERSION .. " didn't start. The error is copied, send it:\n\n" .. msg:sub(1, 700) .. "\n\n(tap to close)"
        t.Parent = sg
        t.MouseButton1Click:Connect(function() sg:Destroy() end)
        local okH, hui = pcall(function() return gethui and gethui() end)
        sg.Parent = (okH and hui) or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
    end)
end

local startOk, startErr = xpcall(function()
local G = (getgenv and getgenv()) or _G
if type(G.RagdollGK) == "table" and type(G.RagdollGK.unload) == "function" then
    pcall(G.RagdollGK.unload)
end
local GK = {}
G.RagdollGK = GK

local cfg = {
    enabled     = false,
    width       = 24,      -- goal width (studs)
    height      = 10,      -- goal height: shots above this go over, ignored
    advance     = 12,      -- the furthest off the line it comes when cutting the angle
    read        = true,    -- lean toward where the attacker on the ball is facing
    readWeight  = 0.7,     -- how far to lean (0 = pure angle play, 1 = fully on his facing line)
    readRange   = 10,      -- the attacker must be this close to the ball to count as the shooter
    maxGoalDist = 120,     -- further than this from your goal (lobby, respawn): hands off
    getUp       = true,    -- knocked flat for 1.5s+: press jump / Space / W to get up
    diveCooldown = 2.0,    -- seconds between dives
    diveMinT    = 0.08,    -- under this it's too late, a dive only puts you on the floor
    shotHorizon = 1.5,     -- only balls arriving within this many seconds count as shots
    lookAhead   = 0.25,    -- positioning uses where the ball will be this far ahead
    lineOffset  = 1.5,     -- how far in front of the line to stand for a save
    range       = 250,     -- ball farther than this from goal: stay in the middle
    minShot     = 10,      -- studs/s toward the goal to count as a shot
    jump        = true,
    jumpPad     = 0.5,     -- jump when the ball's bottom passes this far above your head
    jumpWindow  = 0.45,    -- only jump this close to the crossing (seconds)
    diveKey     = "keys",  -- "keys" = Q/E dives (+Space high, Z/C low); "btn" = on-screen Dive button; "none" = off
    smother     = true,    -- X when the ball is on top of you
    smotherDist = 7,
    reachSpeed  = 14,      -- studs/s it really covers from a standstill (planning, not top speed)
    diveLead    = 0.45,    -- a dive needs about this long to get there: dive inside this window
    diveMin     = 3,       -- gaps smaller than this get a sidestep, not a dive
    diveSpeed   = 28,      -- studs/s a dive covers (your logs: ~12 studs in 0.4s): dive no earlier than needed
    manualHold  = 0.6,     -- seconds the keeper waits after you let go of the stick
    diveWindow  = 0.9,     -- dive as soon as a shot is out of walking range, up to this far out
    -- sprint while it has ground to make up. On a phone the sprint button is TAPPED (toggle),
    -- never held: a held virtual finger froze your keeper in v21
    sprint      = true,
    sprintKey   = "LeftShift",
    walk        = "move",  -- "move" / "moveto" / "keys"
    autoGoal    = true,    -- find your goal by itself when you become keeper
    onlyGK      = true,    -- pause while you're not the keeper
    sweep       = true,    -- clear slow loose balls near your goal
    sweepRadius = 16,      -- how close to goal a loose ball has to be
    sweepSpeed  = 12,      -- slower than this = loose
}

local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local UIS         = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local okVIM, VIM  = pcall(function() return game:GetService("VirtualInputManager") end)
if not okVIM then VIM = nil end
local LP = Players.LocalPlayer
local pg = LP:WaitForChild("PlayerGui")

local alive = true
local conns = {}
local function connect(sig, fn)
    local c = sig:Connect(fn)
    conns[#conns + 1] = c
    return c
end

-- ===== log =====
local LOG = {}
local function log(s)
    LOG[#LOG + 1] = string.format("%.2f %s", os.clock(), s)
    if #LOG > 1000 then table.remove(LOG, 1) end
end
local clip = setclipboard or toclipboard

local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- ===== goal (saved per place) =====
local SAVE_FILE = "RagdollGK.json"
local goal = nil   -- { pos = Vector3 (ground, centre of line), n = Vector3 (into the field), r = Vector3 (along the line) }

local function saveGoal()
    if not writefile then return end
    local all = {}
    if readfile and isfile then
        local okE, ex = pcall(isfile, SAVE_FILE)
        if okE and ex then
            local okR, raw = pcall(readfile, SAVE_FILE)
            local okD, t = pcall(HttpService.JSONDecode, HttpService, okR and raw or "")
            if okD and type(t) == "table" then all = t end
        end
    end
    all[tostring(game.PlaceId)] = goal and {
        p = { goal.pos.X, goal.pos.Y, goal.pos.Z }, n = { goal.n.X, goal.n.Z }, w = cfg.width,
    } or nil
    local ok, json = pcall(HttpService.JSONEncode, HttpService, all)
    if ok then pcall(writefile, SAVE_FILE, json) end
end

local function setGoalFrom(pos, look, fieldRef)
    local n = flat(look)
    if n.Magnitude < 1e-3 then return false end
    n = n.Unit
    if fieldRef then
        -- pitches are axis-aligned: snap when the camera was within 25 degrees of an axis
        local ax = math.abs(n.X) >= math.abs(n.Z) and Vector3.new(math.sign(n.X), 0, 0)
            or Vector3.new(0, 0, math.sign(n.Z))
        if n:Dot(ax) > math.cos(math.rad(25)) then n = ax end
        -- and the pitch has to be in front of the goal, not behind it
        if flat(fieldRef - pos):Dot(n) < 0 then n = -n end
    end
    goal = { pos = pos, n = n, r = n:Cross(Vector3.new(0, 1, 0)).Unit }
    return true
end

local function loadGoal()
    if not (readfile and isfile) then return end
    local okE, ex = pcall(isfile, SAVE_FILE)
    if not (okE and ex) then return end
    local okR, raw = pcall(readfile, SAVE_FILE)
    local okD, t = pcall(HttpService.JSONDecode, HttpService, okR and raw or "")
    if not (okD and type(t) == "table") then return end
    local g = t[tostring(game.PlaceId)]
    if type(g) == "table" and type(g.p) == "table" and type(g.n) == "table" then
        -- re-check the saved direction too (an older save may face the wrong way)
        local gp = Vector3.new(g.p[1], g.p[2], g.p[3])
        if setGoalFrom(gp, Vector3.new(g.n[1], 0, g.n[2]), Vector3.new(0, gp.Y, 0)) then
            if type(g.w) == "number" then cfg.width = g.w end
            log("loaded goal for this place")
        end
    end
end
loadGoal()

-- ===== character =====
local function charParts()
    local ch = LP.Character
    if not ch then return nil end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    local cm = ch:FindFirstChildOfClass("ControllerManager")
    local root = ch:FindFirstChild("HumanoidRootPart") or (cm and cm.RootPart) or ch:FindFirstChild("Root")
        or ch.PrimaryPart
    return ch, hum, root, cm
end

-- what we drive: a Humanoid, or a ControllerManager on a Root part
local function body()
    local ch, hum, root, cm = charParts()
    if not (root and (hum or cm)) then return nil end
    local speed = (hum and hum.WalkSpeed) or (cm and tonumber(cm.BaseMoveSpeed)) or 16
    if speed <= 0 then speed = 16 end
    return { ch = ch, hum = hum, root = root, cm = cm, speed = speed }
end

local function groundY(hum, root)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LP.Character, workspace.CurrentCamera }
    local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
    if hit then return hit.Position.Y end
    local hip = hum and hum.HipHeight or 2
    return root.Position.Y - hip - root.Size.Y / 2
end

-- ===== ball =====
local ball = nil
local lastBallScan = 0

local function charModelOf(part)
    local m = part:FindFirstAncestorOfClass("Model")
    while m do
        if Players:GetPlayerFromCharacter(m) or m:FindFirstChildOfClass("Humanoid") then return m end
        m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
    end
    return nil
end
local function inCharacter(part) return charModelOf(part) ~= nil end

local function rootOf(ch)
    return ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Root") or ch.PrimaryPart) or nil
end

-- the ball has to still be IN the map (between rounds it can get parked in storage)
local function validBall()
    return ball ~= nil and ball.Parent ~= nil and ball:IsDescendantOf(workspace)
end

-- ball velocity + acceleration over the last 0.2s. The ball's position reaches you in steps
-- (every 2-3 frames), so frame-to-frame changes are mostly noise
local BT = { part = nil, hist = {}, acc = nil }
local function trackBall(now)
    local g = workspace.Gravity
    if BT.part ~= ball then BT.part, BT.hist, BT.acc = ball, {}, nil end
    local pos, vPhys = ball.Position, ball.AssemblyLinearVelocity
    local h = BT.hist
    if #h > 0 and ((pos - h[#h].p).Magnitude > 40 or now - h[#h].t > 0.3) then
        table.clear(h)
        BT.acc = nil
    end
    -- kicked / deflected / bounced: forget everything before it, so the curve of the NEW flight
    -- can be read from its first few samples (~0.06s) instead of after 0.2s
    if #h > 0 and (vPhys - h[#h].v).Magnitude > 25 then
        table.clear(h)
        BT.acc = nil
    end
    if #h == 0 or (pos - h[#h].p).Magnitude > 1e-3 or now - h[#h].t > 0.1 then
        h[#h + 1] = { t = now, p = pos, v = vPhys }
    end
    while #h > 2 and now - h[1].t > 0.2 do table.remove(h, 1) end
    local v = vPhys
    if vPhys.Magnitude < 1 and #h >= 2 and h[#h].t - h[1].t > 0.03 then
        v = (h[#h].p - h[1].p) / (h[#h].t - h[1].t)   -- game moves the ball without physics speed
    end
    local acc = Vector3.new(0, -g, 0)
    local kicked = false
    if #h >= 3 then
        local a, z = h[1], h[#h]
        local dt = z.t - a.t
        if dt > 0.06 then
            local dv = z.v - a.v
            if dv.Magnitude < 40 then
                local raw = dv / dt
                local ah = Vector3.new(raw.X, 0, raw.Z)
                if ah.Magnitude > 140 then ah = ah.Unit * 140 end   -- curve shots here bend ~90 studs/s^2
                acc = Vector3.new(ah.X, math.clamp(raw.Y, -3 * g, 0.5 * g), ah.Z)
            else
                kicked = true          -- kicked / bounced inside the window: start over
            end
        end
    end
    if kicked or not BT.acc then BT.acc = acc else BT.acc = BT.acc:Lerp(acc, 0.3) end
    return v, BT.acc
end

-- who has the ball: welded to someone, or glued to someone (same speed, right next to them)
local function ballOwner(bv)
    local okA, ar = pcall(function() return ball.AssemblyRootPart end)
    if okA and ar and ar ~= ball then
        local m = charModelOf(ar)
        if m then return m end
    end
    local best, bestD = nil, 4.5
    for _, pl in ipairs(Players:GetPlayers()) do
        local ch = pl.Character
        local r = rootOf(ch)
        if r then
            local d = (r.Position - ball.Position).Magnitude
            if d < bestD and (r.AssemblyLinearVelocity - bv).Magnitude < 5 then best, bestD = ch, d end
        end
    end
    return best
end

local function findBall()
    lastBallScan = os.clock()
    local _, _, root = charParts()
    local best, bestScore, bestDist = nil, -1, math.huge
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local s = d.Size
            local mx, mn = math.max(s.X, s.Y, s.Z), math.min(s.X, s.Y, s.Z)
            if mx >= 1 and mx <= 10 and mn >= mx * 0.7 then
                local score = 0
                local nm = string.lower(d.Name)
                if nm:find("ball", 1, true) then score = score + 3 end
                if d:IsA("Part") and d.Shape == Enum.PartType.Ball then score = score + 2 end
                if not d.Anchored then score = score + 1 end
                if score >= 3 and not inCharacter(d) then
                    local dist = root and (d.Position - root.Position).Magnitude or 0
                    if score > bestScore or (score == bestScore and dist < bestDist) then
                        best, bestScore, bestDist = d, score, dist
                    end
                end
            end
        end
    end
    if best ~= ball then
        ball = best
        log("ball: " .. (best and best:GetFullName() or "not found"))
    end
end

connect(workspace.DescendantAdded, function(d)
    if not d:IsA("BasePart") then return end
    task.defer(function()
        if not (alive and d.Parent) or validBall() then return end
        if string.lower(d.Name):find("ball", 1, true) and d:IsDescendantOf(workspace) and not inCharacter(d) then
            local sz = d.Size
            local mx = math.max(sz.X, sz.Y, sz.Z)
            if mx >= 1 and mx <= 10 then
                ball = d
                log("ball (new): " .. d:GetFullName())
            end
        end
    end)
end)

-- ===== inputs =====
local controls, controlsTried = nil, false
-- looked up once, in the background, with a timeout: the keeper loop must never wait on this
local function loadControls()
    if controlsTried then return end
    controlsTried = true
    task.spawn(function()
        local ps = LP:FindFirstChild("PlayerScripts") or LP:WaitForChild("PlayerScripts", 5)
        local pm = ps and (ps:FindFirstChild("PlayerModule") or ps:WaitForChild("PlayerModule", 5))
        if pm then
            local ok, mod = pcall(require, pm)
            if ok and type(mod) == "table" and mod.GetControls then
                local ok2, c = pcall(function() return mod:GetControls() end)
                if ok2 then controls = c end
            end
        end
        log("controls module: " .. (controls and "found" or "not found (this game has its own controls)"))
        if controls then pcall(function() controls:Enable() end) end
    end)
end

local function setControls(on)
    -- the stick always stays yours; the keeper only steers while you're not touching it
    loadControls()
    if controls then pcall(function() controls:Enable() end) end
end

local function userMoveVector()
    loadControls()
    if not (controls and controls.GetMoveVector) then return nil end
    local ok, v = pcall(function() return controls:GetMoveVector() end)
    return ok and v or nil
end

-- the keeper's on-screen Dive button (only there while you're GK)
local diveBtn, lastDiveScan = nil, 0
local function findDiveButton()
    lastDiveScan = os.clock()
    diveBtn = nil
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") and d.Visible then
            local top = d:FindFirstAncestorWhichIsA("LayerCollector")
            if not (top and top.Name == "RagdollGKGUI") then
                local label = d.Name
                if d:IsA("TextButton") then label = label .. " " .. d.Text end
                for _, c in ipairs(d:GetChildren()) do
                    if c:IsA("TextLabel") then label = label .. " " .. c.Text end
                end
                if string.lower(label):find("dive", 1, true) then
                    -- must actually be on screen
                    local x = d
                    local ok = true
                    while x and x ~= pg do
                        if (x:IsA("GuiObject") and not x.Visible) or (x:IsA("LayerCollector") and not x.Enabled) then ok = false break end
                        x = x.Parent
                    end
                    if ok then diveBtn = d; return d end
                end
            end
        end
    end
    return nil
end

-- keeper hints ("Dive", "High dive", "Low dive", "Smother") only show for the GK
local KEEPER_WORDS = { "dive", "smother" }
local function keeperHintsShown()
    for _, d in ipairs(pg:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible then
            local t = string.lower(d.Text)
            for _, w in ipairs(KEEPER_WORDS) do
                if #t <= 14 and t:find(w, 1, true) then
                    local x, ok = d, true
                    while x and x ~= pg do
                        if (x:IsA("GuiObject") and not x.Visible) or (x:IsA("LayerCollector") and not x.Enabled) then ok = false break end
                        x = x.Parent
                    end
                    local top = d:FindFirstAncestorWhichIsA("LayerCollector")
                    if ok and not (top and top.Name == "RagdollGKGUI") then return true end
                end
            end
        end
    end
    return false
end

-- every virtual finger the script puts down, so it's never mistaken for your thumb
local lastVirtual = { t = -10, x = 0, y = 0 }
local function markVirtual(x, y)
    lastVirtual.t, lastVirtual.x, lastVirtual.y = os.clock(), x, y
end
-- where each of its virtual fingers last went down, so they can all be lifted if one got stuck
local vFingers = {}
local function vTouch(id, state, x, y)
    if state == 0 then vFingers[id] = { x, y } elseif state == 2 then vFingers[id] = nil end
    pcall(VIM.SendTouchEvent, VIM, id, state, x, y)
end
local function releaseVirtualTouches()
    if not VIM then return 0 end
    local n = 0
    for id, pos in pairs(vFingers) do
        pcall(VIM.SendTouchEvent, VIM, id, 2, pos[1], pos[2])
        vFingers[id] = nil
        n = n + 1
    end
    return n
end

local function tapButton(btn)
    if not (VIM and btn and btn.Parent) then return false end
    local p, sz = btn.AbsolutePosition, btn.AbsoluteSize
    local inset = game:GetService("GuiService"):GetGuiInset()
    local x, y = p.X + sz.X / 2, p.Y + sz.Y / 2 + inset.Y
    markVirtual(x, y)
    vTouch(4100, 0, x, y)
    task.delay(0.08, function() vTouch(4100, 2, x, y) end)
    return true
end

-- ===== stay in touch mode =====
local touchDevice = UIS.TouchEnabled
local panelRef = nil
local lastKeyAt = -math.huge
local function restoreTouch()
    if not (VIM and touchDevice and panelRef and panelRef.Parent) then return end
    local p = panelRef.AbsolutePosition
    local inset = game:GetService("GuiService"):GetGuiInset()
    local x, y = p.X + 10, p.Y + 11 + inset.Y
    markVirtual(x, y)
    vTouch(4300, 0, x, y)
    task.delay(0.03, function() vTouch(4300, 2, x, y) end)
end

local function pressKey(name)
    if not VIM or name == "none" then return false end
    local kc = Enum.KeyCode[name]
    if not kc then return false end
    lastKeyAt = os.clock()
    pcall(VIM.SendKeyEvent, VIM, true, kc, false, game)
    task.delay(0.08, function()
        pcall(VIM.SendKeyEvent, VIM, false, kc, false, game)
        task.delay(0.02, restoreTouch)
    end)
    return true
end

-- ===== walking =====
local held = {}   -- [KeyCode] = true while pressed by us
local function setKey(kc, down)
    if not VIM then return end
    if (held[kc] or false) == down then return end
    held[kc] = down or nil
    pcall(VIM.SendKeyEvent, VIM, down, kc, false, game)
end
local function releaseKeys()
    for kc in pairs(held) do pcall(VIM.SendKeyEvent, VIM, false, kc, false, game) end
    held = {}
end

local faceDir = nil   -- set by the brain: keep facing the ball while shuffling
local function setMove(b, dir)
    if b.hum then
        b.hum:Move(dir, false)
    elseif b.cm then
        pcall(function() b.cm.MovingDirection = dir end)
        local f = faceDir or (dir.Magnitude > 0 and dir) or nil
        if f then pcall(function() b.cm.FacingDirection = f end) end
    end
end

local lastMoveTo = 0
local function walkToward(b, target)
    local root = b.root
    local to = flat(target - root.Position)
    local arrived = to.Magnitude <= 0.6
    local mode = cfg.walk
    if mode == "moveto" and not b.hum then mode = "move" end   -- MoveTo needs a Humanoid
    if mode == "move" then
        -- ease in over the last 2.5 studs so it doesn't overshoot and twitch around the spot
        setMove(b, arrived and Vector3.zero or to.Unit * math.clamp(to.Magnitude / 2.5, 0.35, 1))
    elseif mode == "moveto" then
        if arrived then
            b.hum:Move(Vector3.zero, false)
        elseif os.clock() - lastMoveTo > 0.1 then
            lastMoveTo = os.clock()
            b.hum:MoveTo(Vector3.new(target.X, root.Position.Y, target.Z))
        end
    elseif mode == "keys" then
        local cam = workspace.CurrentCamera.CFrame
        local f, r = flat(cam.LookVector), flat(cam.RightVector)
        if f.Magnitude > 0 then f = f.Unit end
        if r.Magnitude > 0 then r = r.Unit end
        local fw, rt = arrived and 0 or to:Dot(f), arrived and 0 or to:Dot(r)
        local dz = 0.5
        setKey(Enum.KeyCode.W, fw > dz)
        setKey(Enum.KeyCode.S, fw < -dz)
        setKey(Enum.KeyCode.D, rt > dz)
        setKey(Enum.KeyCode.A, rt < -dz)
    end
end

local setSprint
local function stopWalking(b)
    releaseKeys()
    if setSprint then setSprint(false) end
    if b then pcall(setMove, b, Vector3.zero) end
end

local function doJump(b)
    if b.hum then
        b.hum.Jump = true
        return true
    end
    if VIM then
        lastKeyAt = os.clock()
        pcall(VIM.SendKeyEvent, VIM, true, Enum.KeyCode.Space, false, game)
        task.delay(0.08, function()
            pcall(VIM.SendKeyEvent, VIM, false, Enum.KeyCode.Space, false, game)
            task.delay(0.02, restoreTouch)
        end)
        return true
    end
    return false
end

-- ===== markers (only you see them) =====
local markers = Instance.new("Folder")
markers.Name = "GK_Markers"
markers.Parent = workspace.CurrentCamera
local function marker(color, size)
    local p = Instance.new("Part")
    p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
    p.Shape = Enum.PartType.Ball
    p.Material = Enum.Material.Neon
    p.Color = color
    p.Size = Vector3.new(size, size, size)
    p.Transparency = 1
    p.Parent = markers
    return p
end
local mHit = marker(Color3.fromRGB(255, 220, 0), 1.2)
local mPostL = marker(Color3.fromRGB(0, 200, 255), 0.8)
local mPostR = marker(Color3.fromRGB(0, 200, 255), 0.8)

-- ===== auto goal =====
local BAD_GOAL_WORDS = { "area", "box", "keeper", "gk", "spawn", "kick", "light", "cam", "sound", "ui", "gui" }

local function aabbOf(parts)
    local mn, mx
    for _, pt in ipairs(parts) do
        local cf, sz = pt.CFrame, pt.Size
        local half = Vector3.new(
            math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z,
            math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z,
            math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z) / 2
        local a, b = cf.Position - half, cf.Position + half
        mn = mn and Vector3.new(math.min(mn.X, a.X), math.min(mn.Y, a.Y), math.min(mn.Z, a.Z)) or a
        mx = mx and Vector3.new(math.max(mx.X, b.X), math.max(mx.Y, b.Y), math.max(mx.Z, b.Z)) or b
    end
    return mn, mx
end

-- every goal-ish thing in the map, merged into one box per end of the pitch
local function goalClusters()
    local parts = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and not inCharacter(d) then
            -- the part or any ancestor (up to 4 levels) named like a goal
            local x, hit = d, false
            for _ = 1, 5 do
                if not x or x == workspace then break end
                local nm = string.lower(x.Name)
                if nm:find("goal", 1, true) or nm == "net" or nm == "nets" then
                    hit = true
                    for _, w in ipairs(BAD_GOAL_WORDS) do
                        if nm:find(w, 1, true) then hit = false end
                    end
                    if hit then break end
                end
                x = x.Parent
            end
            local s = d.Size
            if hit and s.X < 80 and s.Y < 40 and s.Z < 80 then parts[#parts + 1] = d end
        end
    end
    -- cluster by distance
    local clusters = {}
    for _, pt in ipairs(parts) do
        local placed = false
        for _, c in ipairs(clusters) do
            if (c.anchor - pt.Position).Magnitude < 40 then
                table.insert(c.parts, pt)
                placed = true
                break
            end
        end
        if not placed then clusters[#clusters + 1] = { anchor = pt.Position, parts = { pt } } end
    end
    for _, c in ipairs(clusters) do
        c.min, c.max = aabbOf(c.parts)
        c.center = (c.min + c.max) / 2
        c.size = c.max - c.min
    end
    return clusters
end

-- the two clusters furthest apart = the two goals
local function pickGoals(clusters)
    local a, b, best = nil, nil, 0
    for i = 1, #clusters do
        for j = i + 1, #clusters do
            local d = flat(clusters[i].center - clusters[j].center).Magnitude
            if d > best then a, b, best = clusters[i], clusters[j], d end
        end
    end
    if best < 60 then return nil end
    return a, b
end

local function snapAxis(n)
    local ax = math.abs(n.X) >= math.abs(n.Z) and Vector3.new(math.sign(n.X), 0, 0) or Vector3.new(0, 0, math.sign(n.Z))
    return (n:Dot(ax) > math.cos(math.rad(25))) and ax or n
end

local function autoGoal(why)
    local b = body()
    if not b then return false end
    local me = b.root.Position
    local clusters = goalClusters()
    local g1, g2 = pickGoals(clusters)
    if g1 then
        local mine, other = g1, g2
        if flat(g2.center - me).Magnitude < flat(g1.center - me).Magnitude then mine, other = g2, g1 end
        local n = snapAxis(flat(other.center - mine.center).Unit)
        local r = n:Cross(Vector3.new(0, 1, 0)).Unit
        -- front face of the goal box (towards the pitch), on the ground
        local depth = math.abs(mine.size:Dot(n))
        local front = mine.center + n * (depth / 2)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { LP.Character, workspace.CurrentCamera, ball }
        local hit = workspace:Raycast(front + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
        -- your own feet are on the same grass; the raycast above can land on the crossbar
        local gy = groundY(b.hum, b.root)
        if hit and math.abs(hit.Position.Y - gy) < 2 then gy = hit.Position.Y end
        local pos = Vector3.new(front.X, gy, front.Z)
        local width = math.abs(mine.size:Dot(r))
        if width >= 8 and width <= 70 then cfg.width = math.floor(width + 0.5) end
        goal = { pos = pos, n = n, r = r }
        log(string.format("auto goal (%s): from map parts, %d clusters, mouth %.0f wide at (%.1f, %.1f, %.1f) facing (%.0f, %.0f)",
            why, #clusters, width, pos.X, pos.Y, pos.Z, n.X, n.Z))
        return true
    end
    -- nothing named like a goal: the keeper spawn is the goal, facing the pitch centre
    local ref = Vector3.new(0, me.Y, 0)
    if validBall() and flat(ball.Position - me).Magnitude > 60 then ref = ball.Position end
    local toField = flat(ref - me)
    if toField.Magnitude < 5 then return false end
    local n = snapAxis(toField.Unit)
    goal = { pos = Vector3.new(me.X, groundY(b.hum, b.root), me.Z), n = n, r = n:Cross(Vector3.new(0, 1, 0)).Unit }
    log(string.format("auto goal (%s): no goal parts in map (%d clusters), using your keeper spot facing (%.0f, %.0f)",
        why, #clusters, n.X, n.Z))
    return true
end

-- ===== sprint =====
local sprintBtn, lastSprintScan, sprinting = nil, 0, false
local function findSprintButton()
    lastSprintScan = os.clock()
    sprintBtn = nil
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") and d.Visible then
            local top = d:FindFirstAncestorWhichIsA("LayerCollector")
            if not (top and top.Name == "RagdollGKGUI") then
                local label = d.Name
                if d:IsA("TextButton") then label = label .. " " .. d.Text end
                for _, c in ipairs(d:GetChildren()) do if c:IsA("TextLabel") then label = label .. " " .. c.Text end end
                label = string.lower(label)
                if label:find("sprint", 1, true) then sprintBtn = d; return d end
            end
        end
    end
end

-- phone sprint = TAP the button (a toggle), never hold it. state: untested / toggle / broken
local sprintTap = { state = "untested", lastTap = 0, ours = false, taps = {} }
local FAST = 26   -- BaseMoveSpeed at or above this = sprinting (walk 19, sprint 31 in your logs)
local function curSpeed()
    local b = body()
    return b and b.cm and tonumber(b.cm.BaseMoveSpeed) or nil
end
local function tapSprint(why)
    local now = os.clock()
    sprintTap.lastTap = now
    table.insert(sprintTap.taps, now)
    while #sprintTap.taps > 0 and now - sprintTap.taps[1] > 10 do table.remove(sprintTap.taps, 1) end
    if #sprintTap.taps > 8 then
        sprintTap.state = "broken"
        log("sprint: 8 taps in 10s and it won't settle - leaving sprint off")
        return
    end
    tapButton(sprintBtn)
    if sprintTap.state == "untested" then
        local before = curSpeed() or 0
        task.delay(0.4, function()
            local after = curSpeed() or 0
            if sprintTap.state ~= "untested" then return end
            if after >= FAST and after > before + 3 then
                sprintTap.state = "toggle"
                sprintTap.ours = true
                log(string.format("sprint: tapping %s works (speed %.0f -> %.0f) - using it", sprintBtn and sprintBtn.Name or "?", before, after))
            else
                sprintTap.state = "broken"
                log(string.format("sprint: a tap on %s didn't speed you up (%.0f -> %.0f) - sprint stays off this session",
                    sprintBtn and sprintBtn.Name or "?", before, after))
            end
        end)
    end
end
function setSprint(on)
    if not VIM then sprinting = false return end
    if not touchDevice then
        -- pc: hold the sprint key
        if on == sprinting then return end
        sprinting = on
        local kc = Enum.KeyCode[cfg.sprintKey]
        if kc then pcall(VIM.SendKeyEvent, VIM, on, kc, false, game) end
        return
    end
    if os.clock() - lastSprintScan > 3 then findSprintButton() end
    local spd = curSpeed()
    local fast = spd ~= nil and spd >= FAST
    sprinting = fast
    if sprintTap.state == "broken" or not (sprintBtn and sprintBtn.Parent) or spd == nil then return end
    if os.clock() - sprintTap.lastTap < 0.6 then return end
    if on and not fast then
        tapSprint("on")
        if sprintTap.state == "toggle" then sprintTap.ours = true end
    elseif not on and fast and sprintTap.ours then
        tapSprint("off")         -- only switch OFF a sprint it switched on itself
        sprintTap.ours = false
    elseif not fast then
        sprintTap.ours = false
    end
end

-- ===== brain =====
local S = { status = "off", mode = "-", t = nil, lat = nil, h = nil, saves = 0, jumps = 0, dives = 0,
    lastJump = 0, lastDive = 0, shotId = 0, cur = nil, stops = 0, goals = 0 }

-- smallest t > 0 with dist + v*t + 0.5*a*t^2 = 0 (dist = studs to go, v < 0 = coming)
local function solveT(dist, v, a)
    if dist <= 0 then return 0 end
    if math.abs(a) < 1 then
        if v < -0.1 then return dist / -v end
        return nil
    end
    local A, B, C = 0.5 * a, v, dist
    local disc = B * B - 4 * A * C
    if disc < 0 then return nil end
    local sq = math.sqrt(disc)
    local best = math.huge
    for _, t in ipairs({ (-B - sq) / (2 * A), (-B + sq) / (2 * A) }) do
        if t > 0 and t < best then best = t end
    end
    return best < math.huge and best or nil
end

-- nobody (team-mate or attacker) is clearly closer to the ball than you
local function closestToBall(myRoot, ballPos)
    local myD = flat(ballPos - myRoot.Position).Magnitude
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP then
            local r = rootOf(pl.Character)
            if r and flat(ballPos - r.Position).Magnitude < myD - 1.5 then return false end
        end
    end
    return true
end

local function think()
    local b = body()
    if not (b and goal) then return nil end
    local root = b.root
    if not validBall() then return nil end
    local gpos, n, r = goal.pos, goal.n, goal.r
    local half = cfg.width / 2
    local nowT = os.clock()
    local dtT = math.clamp(nowT - (S.lastThink or nowT), 0, 0.1)
    S.lastThink = nowT

    -- velocity + real acceleration (curve, dip, drag) measured over the last 0.2s
    local v, acc = trackBall(nowT)
    local rawP, rawV = ball.Position, v
    -- you see the ball late by your ping: predict where it really is now
    local okP, ping = pcall(function() return LP:GetNetworkPing() end)
    local lag = (okP and type(ping) == "number") and math.clamp(ping, 0, 0.3) or 0.08
    S.lag = lag
    local p = rawP + v * lag + acc * (0.5 * lag * lag)
    v = v + acc * lag
    local toBall = flat(p - root.Position)
    faceDir = toBall.Magnitude > 0.5 and toBall.Unit or n

    -- who has it? (glued to someone's feet / hands, or welded to them)
    local owner = ballOwner(rawV)
    local myCh = b.ch
    local ballUp = rawP.Y - gpos.Y
    S.ownerName = owner and owner.Name or nil
    if owner == myCh and ballUp > 2.5 then
        S.mode = "holding the ball - your move"
        S.wantSprint = false
        S.smoothT = nil
        return nil
    end
    local ownerPl = owner and Players:GetPlayerFromCharacter(owner)
    local oppHasIt = owner ~= nil and owner ~= myCh and not (ownerPl and LP.Team and ownerPl.Team == LP.Team)

    local ballSpeed = flat(v).Magnitude
    local d0 = (p - gpos):Dot(n)          -- how far in front of the line the ball is
    local vn = v:Dot(n)                   -- <0 = heading at the goal
    local an = acc:Dot(n)
    local latNow = (p - gpos):Dot(r)
    local isShot = vn < -cfg.minShot and not oppHasIt

    -- smother (X): loose ball on top of you, or an attacker dribbling into you, in front of goal
    if cfg.smother and VIM and cfg.diveKey == "keys" and os.clock() - S.lastDive > 1.2
        and not isShot and d0 > 0 and d0 < 18 and math.abs(latNow) < half + 6 and ballUp < 3.5
        and ((oppHasIt and toBall.Magnitude <= 5.5)
            or ((not owner or owner == myCh) and toBall.Magnitude <= cfg.smotherDist and ballSpeed < 20)) then
        S.lastDive = os.clock()
        lastKeyAt = os.clock()
        pcall(VIM.SendKeyEvent, VIM, true, Enum.KeyCode.X, false, game)
        task.delay(0.12, function()
            pcall(VIM.SendKeyEvent, VIM, false, Enum.KeyCode.X, false, game)
            task.delay(0.02, restoreTouch)
        end)
        S.dives = S.dives + 1
        log(string.format("smother (ball %.1f studs away%s)", toBall.Magnitude, oppHasIt and (", " .. owner.Name .. " dribbling") or ""))
        S.smoothT = nil
        return Vector3.new(p.X, gpos.Y, p.Z)
    end

    mPostL.Position = gpos - r * half + Vector3.new(0, 1, 0)
    mPostR.Position = gpos + r * half + Vector3.new(0, 1, 0)
    mPostL.Transparency, mPostR.Transparency = 0.2, 0.2

    local head = myCh and myCh:FindFirstChild("Head")
    local headTop = head and (head.Position.Y + head.Size.Y / 2) or (root.Position.Y + 3)
    local reachH = headTop - gpos.Y                       -- your height above the grass
    local bR = ball.Size.Y / 2

    -- shot?
    if isShot and d0 > -1 and d0 < cfg.range then
        -- when does it cross the goal line, following its curve and dip?
        local t0 = solveT(d0, vn, an)
        if t0 and t0 <= cfg.shotHorizon then
            local cross0 = p + v * t0 + acc * (0.5 * t0 * t0)
            local lat0 = (cross0 - gpos):Dot(r)
            local h0 = math.max(cross0.Y - gpos.Y, 0)
            local onTarget = math.abs(lat0) <= half + 2 and h0 <= cfg.height + 2
            mHit.Position = gpos + r * lat0 + Vector3.new(0, math.max(h0, 0.6), 0)
            mHit.Transparency = onTarget and 0 or 0.6
            if onTarget then
                -- meet it where YOU are standing, not back on the line: you're already on its path
                local myDep = (root.Position - gpos):Dot(n)
                local myLat = (root.Position - gpos):Dot(r)
                local plane = math.clamp(myDep, cfg.lineOffset, cfg.advance + 2)
                local t, cross, lob = nil, nil, false
                if d0 > plane + 0.5 then
                    local tp = solveT(d0 - plane, vn, an)
                    if tp and tp < t0 then
                        local cp = p + v * tp + acc * (0.5 * tp * tp)
                        if (cp.Y - gpos.Y - bR) > reachH + 5 then
                            lob = true    -- it'd go over you out here (lob / chip): get back to the line
                        else
                            t, cross = tp, cp
                        end
                    end
                end
                if not t then
                    plane = cfg.lineOffset
                    t = solveT(math.max(d0 - plane, 0), vn, an) or t0
                    cross = p + v * t + acc * (0.5 * t * t)
                end
                local lat = (cross - gpos):Dot(r)
                local h = math.max(cross.Y - gpos.Y, 0)
                S.t, S.lat, S.h = t, lat, h

                if not S.cur then
                    S.shotId = S.shotId + 1
                    S.saves = S.saves + 1
                    local aim = (S.aim and nowT - S.aim.t < 0.6) and S.aim or nil
                    S.cur = { id = S.shotId, ball = ball, start = os.clock(), t = t0, lat = lat0, h = h0,
                        read = aim and string.format("read: %s faced %+.1f", aim.who, aim.lat) or "no read" }
                    log(string.format("SHOT #%d: %.0f studs/s, crosses %+.1f across %.1f up in %.2fs | you %+.1f across %.1f out | meet it %.1f out%s | %s",
                        S.shotId, v.Magnitude, lat0, h0, t0, myLat, myDep, plane, lob and " (LOB: backing up)" or "", S.cur.read))
                end

                local tgtLat = math.clamp(lat, -half - 1, half + 1)
                local target = gpos + r * tgtLat + n * plane
                faceDir = n   -- square up to the pitch: dives then go along the goal line
                local need = flat(target - root.Position).Magnitude
                local latNeed = math.abs(tgtLat - myLat)          -- dives go sideways: only this counts
                S.wantSprint = need > 3 or lob
                -- what running can still cover sideways: ~14/s from a standstill, more if already moving that way
                local dirLat = r * (tgtLat - myLat)
                local myVel = flat(root.AssemblyLinearVelocity)
                local toward = dirLat.Magnitude > 0.1 and math.max(0, myVel:Dot(dirLat.Unit)) or 0
                local runReach = math.max(cfg.reachSpeed, toward) * t
                local ballBottom = h - bR
                -- run first; dive only in the last ~0.45s, when running won't get there
                local canDive = not lob and not S.down and t >= cfg.diveMinT
                -- dive at the latest moment it still gets there: the extra time lets the curve show
                -- + half your ping: the server sees your keeper where he was that long ago
                local diveT = math.clamp(latNeed / cfg.diveSpeed + 0.06 + 0.5 * (S.lag or 0), 0.2, cfg.diveLead)
                local timeToDive = canDive and t <= diveT and latNeed > runReach + 1.5 and latNeed > cfg.diveMin
                local lastChance = canDive and t <= 0.2 and latNeed > 4
                -- Q/E are left/right of the CAMERA (v20's wrong-way dive only fits that); body kept for the log
                local function sideOf(look)
                    look = flat(look)
                    if look.Magnitude < 0.1 then return 0 end
                    return dirLat:Dot(look.Unit:Cross(Vector3.new(0, 1, 0)))
                end
                local cam = workspace.CurrentCamera
                local sideCam = cam and sideOf(cam.CFrame.LookVector) or 0
                local sideBody = sideOf(root.CFrame.LookVector)
                local wantDive = cfg.diveKey ~= "none" and (timeToDive or lastChance) and os.clock() - S.lastDive > cfg.diveCooldown
                if wantDive and cfg.diveKey == "keys" and math.abs(sideCam) < 0.5 * latNeed then
                    -- camera looks along the goal line: Q/E would throw you in/out of the goal, not across it
                    wantDive = false
                    if os.clock() - (S.lastSkipLog or 0) > 1 then
                        S.lastSkipLog = os.clock()
                        log(string.format("no dive: camera looks along the goal line (across %.1f of %.1f) - running instead", math.abs(sideCam), latNeed))
                    end
                end
                if wantDive then
                    S.lastDive = os.clock()
                    local side = sideCam
                    local sideKey = side >= 0 and "E" or "Q"
                    local kind, keys
                    if ballBottom > reachH * 0.75 then
                        kind, keys = "high", { "Space", sideKey }
                    elseif h < 2.2 then
                        kind, keys = "low", { side >= 0 and "C" or "Z" }
                    else
                        kind, keys = "normal", { sideKey }
                    end
                    if cfg.diveKey == "btn" and not (diveBtn and diveBtn.Parent) then findDiveButton() end
                    local from = root.Position
                    local cur = S.cur
                    task.delay(0.02, function()
                        local how
                        if cfg.diveKey == "btn" and diveBtn and diveBtn.Parent and tapButton(diveBtn) then
                            how = "dive button (" .. diveBtn.Name .. ")"
                        elseif cfg.diveKey == "keys" and VIM then
                            lastKeyAt = os.clock()
                            for _, k in ipairs(keys) do pcall(VIM.SendKeyEvent, VIM, true, Enum.KeyCode[k], false, game) end
                            task.delay(0.12, function()
                                for _, k in ipairs(keys) do pcall(VIM.SendKeyEvent, VIM, false, Enum.KeyCode[k], false, game) end
                                task.delay(0.02, restoreTouch)
                            end)
                            how = kind .. " dive " .. table.concat(keys, "+")
                        end
                        if not how then log("dive wanted but nothing to press"); return end
                        S.dives = S.dives + 1
                        if cur then cur.dove = how end
                        log(string.format("%s (t=%.2f, %s %.1f studs by camera | body says %s %.1f, could run %.1f, ball %.1f up)", how, t,
                            side >= 0 and "right" or "left", math.abs(side), sideBody >= 0 and "right" or "left", math.abs(sideBody), runReach, h))
                        task.delay(0.4, function()
                            local bb = body()
                            if not bb then return end
                            local moved = flat(bb.root.Position - from)
                            local want = flat(target - from)
                            local along = (moved.Magnitude > 0.1 and want.Magnitude > 0.1) and moved.Unit:Dot(want.Unit) or 0
                            log(string.format("  dive result: moved %.1f studs, %s (dot %.2f)", moved.Magnitude,
                                along > 0.5 and "toward the ball" or (along < -0.5 and "WRONG WAY" or "sideways/none"), along))
                        end)
                    end)
                elseif cfg.jump and not S.down and ballBottom > reachH + cfg.jumpPad and ballBottom < reachH + 6 and t <= cfg.jumpWindow
                    and os.clock() - S.lastJump > 0.8 and os.clock() - S.lastDive > 0.8 then
                    -- right at you but over your head: straight jump
                    S.lastJump = os.clock()
                    doJump(b)
                    S.jumps = S.jumps + 1
                    if S.cur then S.cur.dove = "jump" end
                    log(string.format("jump (t=%.2f ball bottom %.1f, your head %.1f)", t, ballBottom, reachH))
                end
                S.mode = string.format("%s in %.2fs  %+.1f across  %.1f up", lob and "LOB-back" or "SAVE", t, lat, h)
                S.smoothT = nil
                return target
            end
            S.mode = "shot wide/over - holding"
        else
            S.mode = "slow ball - playing the angle"
            mHit.Transparency = 1
        end
    else
        S.t, S.lat, S.h = nil, nil, nil
        mHit.Transparency = 1
    end

    -- no shot: cut the angle, or sit in the middle if the ball's far away
    S.wantSprint = flat(root.Position - gpos).Magnitude > 8   -- got pulled away: hurry back
    local rel = flat(p - gpos)
    if rel.Magnitude > cfg.range or rel:Dot(n) <= 0 then
        S.mode = (rel:Dot(n) <= 0) and "ball behind the line" or "ball far - centre"
        S.smoothT = nil
        return gpos + n * cfg.lineOffset
    end
    -- loose ball near goal and you're the closest player: run through it, away from goal
    if cfg.sweep and (not owner or owner == myCh) and rel.Magnitude <= cfg.sweepRadius and ballSpeed < cfg.sweepSpeed
        and ballUp < 3.5 and closestToBall(root, rawP) then
        local out = rel.Unit
        local meD = flat(root.Position - gpos):Dot(out)
        S.mode = "sweeping the loose ball"
        S.wantSprint = true
        S.smoothT = nil
        if meD > rel.Magnitude - 1 then
            -- we're on the wrong side of it: get goal-side first
            return p - out * 3
        end
        return p + out * 4
    end
    -- angle play: stand on the line that splits the angle between the ball and the two posts,
    -- using where the ball is about to be, a bit further out the closer it gets
    local B = flat(p + v * cfg.lookAhead)
    local G0 = flat(gpos)
    if (B - G0):Dot(n) < 2 then B = flat(p) end
    local relB = B - G0
    local depthB = relB:Dot(n)
    -- ball far: stay near the line (lobs); ball close: come out to shrink the angle
    local adv = math.clamp(3 + (70 - relB.Magnitude) * 0.18, 3, cfg.advance)
    -- 1v1: an attacker is dribbling at you inside the box -> close him down, 3.5 studs off the ball
    local oneVone = oppHasIt and depthB < 18 and math.abs(relB:Dot(r)) < half + 4
    if oneVone then
        adv = math.clamp(depthB - 3.5, cfg.lineOffset, cfg.advance + 2)
        S.wantSprint = true
    end
    local postL, postR = G0 - r * half, G0 + r * half
    local uL, uR = postL - B, postR - B
    local bis = (uL.Magnitude > 0 and uR.Magnitude > 0) and (uL.Unit + uR.Unit) or (G0 - B)
    local spot
    if bis.Magnitude > 1e-3 and bis.Unit:Dot(n) < -0.05 then
        bis = bis.Unit
        local sAlong = (adv - depthB) / bis:Dot(n)      -- walk from the ball along the bisector to depth adv
        spot = B + bis * sAlong
    else
        spot = G0 + relB.Unit * adv
    end
    local lat = math.clamp((spot - G0):Dot(r), -(half - 1), half - 1)
    local fwd = math.clamp((spot - G0):Dot(n), cfg.lineOffset, oneVone and cfg.advance + 2 or cfg.advance)
    -- read the shooter: the attacker next to the ball, and where he's facing. Lean toward the
    -- point where his facing line passes your spot, before he even kicks
    S.aimNow = nil
    if cfg.read then
        local shooter, sd = nil, cfg.readRange
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and not (LP.Team and pl.Team == LP.Team) then
                local rr = rootOf(pl.Character)
                if rr then
                    local d = flat(rr.Position - rawP).Magnitude
                    if d < sd then shooter, sd = rr, d end
                end
            end
        end
        if shooter then
            local f = flat(shooter.CFrame.LookVector)
            local Bn = flat(p)
            local depthNow = (Bn - G0):Dot(n)
            if f.Magnitude > 0.1 and depthNow > fwd + 1 then
                f = f.Unit
                local fn = f:Dot(n)
                if fn < -0.3 then
                    local aimGoal = ((Bn + f * (depthNow / -fn)) - G0):Dot(r)
                    if math.abs(aimGoal) <= half + 4 then
                        local aimHere = ((Bn + f * ((depthNow - fwd) / -fn)) - G0):Dot(r)
                        local w = cfg.readWeight * math.clamp((cfg.readRange - sd) / 5, 0, 1)
                        lat = math.clamp(lat + (aimHere - lat) * w, -(half - 1), half - 1)
                        S.aim = { lat = aimGoal, t = nowT, who = shooter.Parent and shooter.Parent.Name or "?" }
                        S.aimNow = aimGoal
                    end
                end
            end
        end
    end
    local tgt = gpos + r * lat + n * fwd
    -- smooth out ball jitter so you don't twitch on the spot (big moves still go straight there)
    if not oneVone and S.smoothT and (S.smoothT - tgt).Magnitude < 8 then
        tgt = S.smoothT:Lerp(tgt, 1 - math.exp(-dtT * 10))
    end
    S.smoothT = tgt
    S.mode = string.format("%s: %+.1f across, %.1f out%s", oneVone and "1v1 closing down" or "angle", lat, fwd,
        S.aimNow and string.format(" (he faces %+.1f)", S.aimNow) or "")
    return tgt
end

-- Stepped runs after the thumbstick and before physics, so this is the move that counts
-- you're steering if you touch the left side of the screen (the stick), press WASD/arrows,
-- or push a gamepad stick
local MOVE_KEYS = { [Enum.KeyCode.W] = true, [Enum.KeyCode.A] = true, [Enum.KeyCode.S] = true,
    [Enum.KeyCode.D] = true, [Enum.KeyCode.Up] = true, [Enum.KeyCode.Down] = true,
    [Enum.KeyCode.Left] = true, [Enum.KeyCode.Right] = true }
local manualTouches, manualKeys = {}, {}
local panelFrame = nil   -- filled in once the panel exists, so tapping it isn't "steering"
local function insetY()
    local ok, v = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
    return ok and v.Y or 0
end
-- touch positions may or may not include the top bar, so test both
local function onPanel(pos)
    if not panelFrame then return false end
    local p, sz = panelFrame.AbsolutePosition, panelFrame.AbsoluteSize
    for _, y in ipairs({ pos.Y, pos.Y - insetY() }) do
        if pos.X >= p.X and pos.X <= p.X + sz.X and y >= p.Y and y <= p.Y + sz.Y then return true end
    end
    return false
end
local function isOurVirtual(pos)
    if os.clock() - lastVirtual.t > 0.3 then return false end
    local iy = insetY()
    return math.abs(pos.X - lastVirtual.x) < 16
        and (math.abs(pos.Y - lastVirtual.y) < 16 or math.abs(pos.Y + iy - lastVirtual.y) < 16)
end
connect(UIS.InputBegan, function(input)
    local ty = input.UserInputType
    if ty == Enum.UserInputType.Touch then
        local vp = workspace.CurrentCamera.ViewportSize
        local pos = input.Position
        if pos.X < vp.X * 0.45 and not onPanel(pos) and not isOurVirtual(pos) then
            manualTouches[input] = { t = os.clock(), x = pos.X, y = pos.Y, moved = false }
        end
    elseif ty == Enum.UserInputType.Keyboard and os.clock() - lastKeyAt > 0.3 then
        if cfg.walk ~= "keys" and MOVE_KEYS[input.KeyCode] then manualKeys[input.KeyCode] = true end
    end
end)
connect(UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        manualTouches[input] = nil
    elseif input.UserInputType == Enum.UserInputType.Keyboard then
        manualKeys[input.KeyCode] = nil
    end
end)
local padStickAt = -math.huge
connect(UIS.InputChanged, function(input)
    if input.KeyCode == Enum.KeyCode.Thumbstick1 and input.Position.Magnitude > 0.25 then padStickAt = os.clock() end
    if input.UserInputType == Enum.UserInputType.Touch then
        local m = manualTouches[input]
        local pos = input.Position
        if m then
            -- your thumb dragging the stick (a virtual tap never drags)
            if not m.moved and math.abs(pos.X - m.x) + math.abs(pos.Y - m.y) > 8 then m.moved = true end
            m.t = os.clock()
        elseif input.UserInputState == Enum.UserInputState.Change
            and pos.X < workspace.CurrentCamera.ViewportSize.X * 0.45 and not onPanel(pos) then
            -- a drag we'd dropped (or missed the start of): it's you
            manualTouches[input] = { t = os.clock(), x = pos.X, y = pos.Y, moved = true }
        end
    end
end)
local function userSteering()
    -- a finger that already lifted, or sat dead still for 6s, isn't steering (its "lifted"
    -- event can get lost - v17 stayed in "you're steering" for 100s because of one)
    local now = os.clock()
    local dragging = false
    for inp, m in pairs(manualTouches) do
        local st = inp.UserInputState
        if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel or now - m.t > 6 then
            manualTouches[inp] = nil
            if m.moved then log(string.format("dropped a stuck touch (%s, still for %.1fs)", tostring(st), now - m.t)) end
        elseif m.moved then
            dragging = true
        end
    end
    for kc in pairs(manualKeys) do
        if not UIS:IsKeyDown(kc) then manualKeys[kc] = nil end
    end
    if dragging or next(manualKeys) then return true end
    if os.clock() - padStickAt < 0.2 then return true end
    local mv = userMoveVector()
    return mv ~= nil and mv.Magnitude > 0.15
end

-- what happened to the shot: goal, save, or wide - written to the log
local function watchShot()
    local c = S.cur
    if not c then return end
    if not goal or not validBall() or ball ~= c.ball then S.cur = nil return end
    local now = os.clock()
    local rel = ball.Position - goal.pos
    local dep, lat, h = rel:Dot(goal.n), rel:Dot(goal.r), rel.Y
    local vn = ball.AssemblyLinearVelocity:Dot(goal.n)
    local bme = body()
    if bme then
        local dme = (ball.Position - bme.root.Position).Magnitude
        if not c.minDist or dme < c.minDist then c.minDist = dme end
    end
    local near = c.minDist and c.minDist < 7
    -- someone kicked it again on the way (not you): this shot is over, the next one gets its own line
    local bv = ball.AssemblyLinearVelocity
    local retouched = c.lastV and (bv - c.lastV).Magnitude > 25 and not near and now - c.start > 0.1
    c.lastV = bv
    local result
    if retouched then
        result = "re-touched before it reached you (new shot follows)"
    elseif dep < -0.5 then
        result = (math.abs(lat) <= cfg.width / 2 and h <= cfg.height) and "GOAL" or "wide/over"
    elseif vn > 3 and now - c.start > 0.1 then
        result = near and "SAVED (you got it back out)" or "back out (not off you)"
    elseif now - c.start > c.t + 1.5 then
        result = near and "SAVED (stopped)" or "stopped short / rolled wide"
    end
    if not result then return end
    local b = body()
    local me = b and (b.root.Position - goal.pos) or Vector3.zero
    log(string.format("SHOT #%d -> %s | predicted %+.1f across %.1f up | went %+.1f across %.1f up | you %+.1f across %.1f out | closest %.1f | %s | %s",
        c.id, result, c.lat, c.h, lat, math.max(h, 0), me:Dot(goal.r), me:Dot(goal.n), c.minDist or -1, c.dove or "no dive", c.read or "no read"))
    if result == "GOAL" then S.goals = S.goals + 1
    elseif result:sub(1, 5) == "SAVED" then S.stops = S.stops + 1 end
    S.cur = nil
end
connect(RunService.Heartbeat, function()
    if alive then pcall(watchShot) end
end)

-- knocked flat? (standing, your Root is ~4.7 above the grass; lying ~1). A body on the floor
-- doesn't walk, so get up: the game's jump button, Space, or a W tap - logs which one worked
local function findJumpButton()
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") and d.Visible and d.AbsoluteSize.X > 4 then
            local top = d:FindFirstAncestorWhichIsA("LayerCollector")
            if not (top and top.Name == "RagdollGKGUI") and top and top.Enabled then
                local label = d.Name
                if d:IsA("TextButton") then label = label .. " " .. d.Text end
                for _, c in ipairs(d:GetChildren()) do if c:IsA("TextLabel") then label = label .. " " .. c.Text end end
                label = string.lower(label)
                if label:find("jump", 1, true) or label:find("get up", 1, true) or label:find("getup", 1, true) then return d end
            end
        end
    end
    return nil
end
local downSince, lastGetUp, getUpTries, getUpHow = nil, 0, 0, nil
local function checkDown(b, now)
    local gy = goal and goal.pos.Y or groundY(b.hum, b.root)
    local down = (b.root.Position.Y - gy) < 2.4
    if not down then
        if downSince and now - downSince > 1.5 then
            log(string.format("back up after %.1fs (%s)", now - downSince, getUpHow and ("last tried " .. getUpHow) or "on its own"))
        end
        downSince, getUpTries, getUpHow = nil, 0, nil
        S.down = false
        return
    end
    S.down = true
    if not downSince then downSince = now end
    if cfg.getUp and now - downSince > 1.5 and now - S.lastDive > 1.5 and now - lastGetUp > 1.2 then
        lastGetUp = now
        getUpTries = getUpTries + 1
        local m = getUpTries % 3
        local how
        if m == 1 then
            local jb = findJumpButton()
            if jb and tapButton(jb) then how = "jump button (" .. jb.Name .. ")"
            elseif pressKey("Space") then how = "Space" end
        elseif m == 2 then
            if pressKey("Space") then how = "Space" end
        else
            if pressKey("W") then how = "W tap" end
        end
        getUpHow = how
        log(string.format("knocked down %.1fs - getting up: %s", now - downSince, how or "nothing to press"))
    end
end

-- told to move but not moving: let go of sprint, lift any virtual finger, log what the controller says
local function onStuck(b, want, moved)
    S.stuckCount = (S.stuckCount or 0) + 1
    S.lastStuck = os.clock()
    local wasSprint = sprinting
    local info = {}
    pcall(function()
        local cm = b.cm
        if cm then
            local md = cm.MovingDirection
            info[#info + 1] = string.format("movedir=(%.1f,%.1f) base=%.0f", md.X, md.Z, cm.BaseMoveSpeed)
            local ac = cm.ActiveController
            if ac then
                info[#info + 1] = "ctrl=" .. ac.ClassName
                pcall(function() info[#info + 1] = string.format("speedFactor=%.2f", ac.MoveSpeedFactor) end)
            end
        elseif b.hum then
            info[#info + 1] = string.format("walkspeed=%.0f state=%s", b.hum.WalkSpeed, b.hum:GetState().Name)
        end
        info[#info + 1] = "anchored=" .. tostring(b.root.Anchored)
        info[#info + 1] = string.format("speed=%.1f", flat(b.root.AssemblyLinearVelocity).Magnitude)
        local movers = {}
        for _, d in ipairs(b.ch:GetDescendants()) do
            if d:IsA("LinearVelocity") or d:IsA("BodyVelocity") or d:IsA("AlignPosition") or d:IsA("BodyPosition")
                or d:IsA("VectorForce") or d:IsA("BodyGyro") or d:IsA("AlignOrientation") then
                local on = true
                pcall(function() if d:IsA("Constraint") then on = d.Enabled end end)
                if on then movers[#movers + 1] = d.ClassName .. ":" .. d.Name end
            end
        end
        info[#info + 1] = "movers=" .. (#movers > 0 and table.concat(movers, ",") or "none")
    end)
    local lifted = releaseVirtualTouches()
    log(string.format("STUCK #%d: told to go %.1f studs, moved %.1f in 0.8s | sprint=%s (btn %s) | lifted %d virtual finger(s) | %s",
        S.stuckCount, want, moved, tostring(wasSprint), sprintBtn and sprintBtn.Name or "none", lifted, table.concat(info, " ")))
    if wasSprint then
        setSprint(false)
        S.sprintBanUntil = os.clock() + 15
        S.stuckFromSprint = (S.stuckFromSprint or 0) + 1
        if S.stuckFromSprint >= 2 and cfg.sprint then
            cfg.sprint = false
            log("sprint OFF for good: holding the sprint button froze your keeper twice")
        end
    end
end
local function checkStuck(b, target)
    local now = os.clock()
    local want = flat(target - b.root.Position).Magnitude
    if want > 2.5 and not S.down and now - S.lastDive > 1.5 then
        if not S.stuckRef then
            S.stuckRef = { t = now, p = b.root.Position }
        elseif now - S.stuckRef.t > 0.8 then
            local moved = flat(b.root.Position - S.stuckRef.p).Magnitude
            if moved < 1.0 then
                onStuck(b, want, moved)
            elseif S.lastStuck and now - S.lastStuck < 3 and moved > 2 then
                log(string.format("moving again (%.1f studs in 0.8s, sprint=%s)", moved, tostring(sprinting)))
                S.lastStuck = nil
            end
            S.stuckRef = { t = now, p = b.root.Position }
        end
    else
        S.stuckRef = nil
    end
end

local wasGK, lastGKCheck, lastAutoTry, gkSeenAt = false, 0, 0, -math.huge
local paused = false
local lastErr, errCount = nil, 0
local function stepKeeper()
    if not alive then return end
    if not cfg.enabled then S.status = "off"; return end
    local b = body()
    if not b then S.status = "no character"; return end

    -- are we the keeper? (the Dive button only exists for the GK)
    local now = os.clock()
    if now - lastGKCheck > 0.5 then
        lastGKCheck = now
        findDiveButton()
        if diveBtn ~= nil or keeperHintsShown() then gkSeenAt = now end
        local isGK = (now - gkSeenAt) < 3          -- 3s memory: a flicker can't pause you
        if isGK and not wasGK then
            log("you're keeper now")
            if cfg.autoGoal then autoGoal("became keeper"); saveGoal() end
        end
        wasGK = isGK
    end
    if cfg.onlyGK and not wasGK then
        faceDir = nil
        if not paused then paused = true; stopWalking(b); setControls(true) end
        S.status = "not keeper - paused"
        return
    end
    if paused then paused = false end
    -- you're steering: hands off until you let go
    if cfg.walk ~= "keys" or next(manualTouches) then
        if userSteering() then S.manualUntil = now + cfg.manualHold end
        if S.manualUntil and now < S.manualUntil then
            releaseKeys()
            setSprint(false)
            faceDir = nil
            S.status = "you're steering"
            return
        end
    end
    checkDown(b, now)
    if not goal and cfg.autoGoal and now - lastAutoTry > 2 then
        lastAutoTry = now
        if autoGoal("no goal yet") then saveGoal() end
    end
    if not goal then S.status = "set your goal first"; stopWalking(b); return end
    if not validBall() and os.clock() - lastBallScan > 1 then findBall() end
    if not validBall() then S.status = "no ball found"; stopWalking(b); return end
    -- lobby / respawn / walking out: don't drag you across the map
    local gDist = flat(b.root.Position - goal.pos).Magnitude
    if gDist > cfg.maxGoalDist then
        S.status = string.format("too far from goal (%.0f studs) - waiting", gDist)
        setSprint(false)
        stopWalking(b)
        return
    end

    S.wantSprint = false
    local target = think()
    if not target then
        setSprint(false); stopWalking(b)
        if S.mode == "holding the ball - your move" then S.status = "holding the ball" end
        return
    end
    walkToward(b, target)
    setSprint(cfg.sprint and S.wantSprint and os.clock() > (S.sprintBanUntil or 0)
        and flat(target - b.root.Position).Magnitude > 2)
    checkStuck(b, target)
    S.status = "keeping"
    S.lastTarget = target
end

connect(RunService.Stepped, function()
    local ok, err = pcall(stepKeeper)
    if not ok then
        errCount = errCount + 1
        S.status = "ERROR - see log"
        local e = tostring(err)
        if e ~= lastErr then
            lastErr = e
            log("keeper loop error: " .. e)
        end
    end
end)

local lastWatch = 0
connect(RunService.Heartbeat, function()
    if not (alive and touchDevice) or os.clock() - lastWatch < 0.5 then return end
    lastWatch = os.clock()
    local okT, lt = pcall(function() return UIS:GetLastInputType() end)
    if okT and lt == Enum.UserInputType.Keyboard and os.clock() - lastKeyAt < 3 then restoreTouch() end
end)

local lastDiag = 0
connect(RunService.Heartbeat, function()
    if not (alive and cfg.enabled) or os.clock() - lastDiag < 1 then return end
    lastDiag = os.clock()
    local ch, hum, root, cm = charParts()
    local function v3(v) return v and string.format("(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) or "-" end
    local nT, nD = 0, 0
    for _, m in pairs(manualTouches) do
        nT = nT + 1
        if m.moved then nD = nD + 1 end
    end
    log(string.format("diag %s%s | %s | touches=%d held/%d dragging | owner=%s | lag=%dms | sprint=%s | walk=%s ball=%s bpos=%s bvel=%s me=%s target=%s dist=%s movedir=%s state=%s ws=%s | input=%s",
        S.status, S.down and " [DOWN]" or "", S.mode, nT, nD, S.ownerName or "-", math.floor((S.lag or 0) * 1000 + 0.5), tostring(sprinting), cfg.walk, ball and ball.Name or "-", v3(ball and ball.Position),
        v3(ball and ball.AssemblyLinearVelocity), v3(root and root.Position), v3(S.lastTarget),
        (root and S.lastTarget) and string.format("%.1f", flat(S.lastTarget - root.Position).Magnitude) or "-",
        v3((hum and hum.MoveDirection) or (cm and cm.MovingDirection)),
        hum and tostring(hum:GetState()) or (cm and ("cm active=" .. tostring(cm.ActiveController and cm.ActiveController.Name)))
            or "no mover",
        string.format("%.0f", (hum and hum.WalkSpeed) or (cm and cm.BaseMoveSpeed) or 0),
        (function()
            local okT, lt = pcall(function() return UIS:GetLastInputType() end)
            return okT and lt.Name or "?"
        end)()))
    if ch and not hum and not cm and not S.loggedChar then
        S.loggedChar = true
        local names = {}
        for _, c in ipairs(ch:GetChildren()) do names[#names + 1] = c.ClassName .. ":" .. c.Name end
        log("character has no Humanoid or ControllerManager: " .. table.concat(names, ", "))
    end
end)

-- ===== UI =====
local sg = Instance.new("ScreenGui")
sg.Name = "RagdollGKGUI"; sg.ResetOnSpawn = false; sg.DisplayOrder = 999
do -- executor's hidden GUI layer if it has one (game scripts can't see or delete it), else PlayerGui
    local okH, hui = pcall(function() return gethui and gethui() end)
    local okP = okH and hui and pcall(function() sg.Parent = hui end)
    if not (okP and sg.Parent) then sg.Parent = pg end
end

local FULL_H = 275
local frame = Instance.new("Frame", sg)
frame.Size = UDim2.new(0, 236, 0, FULL_H)
frame.Position = UDim2.new(0, 12, 0, 8)
frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
frame.BackgroundTransparency = 0.08
frame.BorderSizePixel = 0
frame.ClipsDescendants = true
frame.Active = true
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
Instance.new("UIStroke", frame).Color = Color3.fromRGB(70, 70, 80)
panelFrame = frame
panelRef = frame

local title = Instance.new("TextLabel", frame)
title.Size = UDim2.new(1, 0, 0, 22)
title.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
title.BorderSizePixel = 0
title.Text = "Auto Keeper " .. VERSION
title.TextColor3 = Color3.fromRGB(230, 230, 230)
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.Active = true
Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)

do -- touch drag
    local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
    title.InputBegan:Connect(function(input)
        local ty = input.UserInputType
        if ty == Enum.UserInputType.Touch or ty == Enum.UserInputType.MouseButton1 then
            dragging, dragInput, dragStart, startPos = true, input, input.Position, frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    connect(UIS.InputChanged, function(input)
        if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

local minBtn = Instance.new("TextButton", frame)
minBtn.Size = UDim2.new(0, 22, 0, 22)
minBtn.Position = UDim2.new(1, -22, 0, 0)
minBtn.BackgroundTransparency = 1
minBtn.Text = "-"
minBtn.TextColor3 = Color3.fromRGB(230, 230, 230)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 16
minBtn.ZIndex = 3
local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    frame.Size = UDim2.new(0, 236, 0, minimized and 22 or FULL_H)
    minBtn.Text = minimized and "+" or "-"
end)

local toggleBtn = Instance.new("TextButton", frame)
toggleBtn.Size = UDim2.new(1, -16, 0, 26)
toggleBtn.Position = UDim2.new(0, 8, 0, 28)
toggleBtn.BorderSizePixel = 0
toggleBtn.TextColor3 = Color3.new(1, 1, 1)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 13
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)
toggleBtn.MouseButton1Click:Connect(function()
    cfg.enabled = not cfg.enabled
    setControls(true)
    if cfg.enabled then findBall() end
    if not cfg.enabled then
        stopWalking(body())
        mHit.Transparency = 1
    end
end)

local function cycle(list, cur)
    local k = 1
    for i, v in ipairs(list) do if v == cur then k = i end end
    return list[k % #list + 1]
end

local function chip(i, getText, onClick)
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    local b = Instance.new("TextButton", frame)
    b.Size = UDim2.new(0, 52, 0, 20)
    b.Position = UDim2.new(0, 8 + col * 55, 0, 60 + row * 23)
    b.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
    b.BorderSizePixel = 0
    b.TextColor3 = Color3.fromRGB(195, 215, 255)
    b.Font = Enum.Font.Gotham
    b.TextSize = 10
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
    b.Text = getText()
    b.MouseButton1Click:Connect(function() onClick(b); b.Text = getText() end)
    return b
end

chip(1, function() return "set goal" end, function(b)
    -- snap to the real goal nearest you when the map has goal parts
    if autoGoal("set goal button") then saveGoal(); return end
    local _, hum, root = charParts()
    if not root then log("set goal: no character root found"); return end
    local pos = Vector3.new(root.Position.X, groundY(hum, root), root.Position.Z)
    -- where's the pitch? the ball if it's well away from you, else the map's centre
    local ref = Vector3.new(0, pos.Y, 0)
    if validBall() and flat(ball.Position - pos).Magnitude > 60 then ref = ball.Position end
    if setGoalFrom(pos, workspace.CurrentCamera.CFrame.LookVector, ref) then
        cfg.autoGoal = false
        saveGoal()
        log(string.format("goal set at %.1f %.1f %.1f facing %.2f %.2f", pos.X, pos.Y, pos.Z, goal.n.X, goal.n.Z))
    end
end)
chip(2, function() return "w " .. cfg.width end, function()
    cfg.width = cycle({ 24, 32, 40, 16, 20 }, cfg.width)
    saveGoal()
end)
chip(3, function() return "out " .. cfg.advance end, function() cfg.advance = cycle({ 12, 8, 5, 3 }, cfg.advance) end)
chip(4, function() return "jump " .. (cfg.jump and "on" or "off") end, function() cfg.jump = not cfg.jump end)
chip(5, function() return "dive " .. cfg.diveKey end,
    function() cfg.diveKey = cycle({ "keys", "btn", "none" }, cfg.diveKey) end)
chip(6, function() return "rng " .. cfg.range end, function() cfg.range = cycle({ 250, 120, 180 }, cfg.range) end)
chip(7, function() return "find ball" end, function() findBall() end)
chip(9, function() return "walk " .. cfg.walk end, function()
    stopWalking(body())
    cfg.walk = cycle({ "move", "moveto", "keys" }, cfg.walk)
    setControls(true)
    log("walk mode " .. cfg.walk)
end)
chip(8, function() return "find goal" end, function()
    if autoGoal("button") then saveGoal() end
end)
chip(10, function() return "gk only " .. (cfg.onlyGK and "on" or "off") end, function() cfg.onlyGK = not cfg.onlyGK end)
chip(11, function() return "sweep " .. (cfg.sweep and "on" or "off") end, function() cfg.sweep = not cfg.sweep end)
chip(12, function() return "auto " .. (cfg.autoGoal and "on" or "off") end, function() cfg.autoGoal = not cfg.autoGoal end)
chip(13, function() return "sprint " .. (cfg.sprint and "on" or "off") end, function()
    cfg.sprint = not cfg.sprint
    if not cfg.sprint then setSprint(false) end
end)
chip(14, function() return "read " .. (cfg.read and "on" or "off") end, function() cfg.read = not cfg.read end)
chip(15, function() return "getup " .. (cfg.getUp and "on" or "off") end, function() cfg.getUp = not cfg.getUp end)

local function infoLine(y, color)
    local l = Instance.new("TextLabel", frame)
    l.Size = UDim2.new(1, -16, 0, 14)
    l.Position = UDim2.new(0, 8, 0, y)
    l.BackgroundTransparency = 1
    l.TextColor3 = color
    l.Font = Enum.Font.Code
    l.TextSize = 11
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextTruncate = Enum.TextTruncate.AtEnd
    l.Text = ""
    return l
end
local lStatus = infoLine(179, Color3.fromRGB(230, 230, 230))
local lMode   = infoLine(194, Color3.fromRGB(255, 220, 120))
local lBall   = infoLine(209, Color3.fromRGB(150, 150, 150))
local lStats  = infoLine(224, Color3.fromRGB(120, 255, 150))

local function smallBtn(i, text, fn)
    local b = Instance.new("TextButton", frame)
    b.Size = UDim2.new(0, 70, 0, 20)
    b.Position = UDim2.new(0, 8 + (i - 1) * 74, 0, 247)
    b.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = Color3.fromRGB(195, 215, 255)
    b.Font = Enum.Font.Gotham
    b.TextSize = 10
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
    b.MouseButton1Click:Connect(function() fn(b) end)
    return b
end

smallBtn(1, "copy log", function(b)
    local text = table.concat(LOG, "\n")
    local saved = writefile and pcall(writefile, "RagdollGK_log.txt", text)
    local ok = clip and pcall(clip, text)
    b.Text = (ok or saved) and "done" or "no clip"
    task.delay(1.2, function() if b.Parent then b.Text = "copy log" end end)
end)

local function unload()
    if not alive then return end
    alive = false
    cfg.enabled = false
    setControls(true)
    stopWalking(body())
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    table.clear(conns)
    markers:Destroy()
    sg:Destroy()
    if G.RagdollGK == GK then G.RagdollGK = nil end
end
GK.unload = unload
smallBtn(2, "touch", function(b)
    restoreTouch()
    b.Text = "done"
    task.delay(1, function() if b.Parent then b.Text = "touch" end end)
end)
smallBtn(3, "unload", function() unload() end)

task.spawn(function()
    while alive and sg.Parent do
        toggleBtn.Text = cfg.enabled and "ON" or "OFF"
        toggleBtn.BackgroundColor3 = cfg.enabled and Color3.fromRGB(0, 140, 60) or Color3.fromRGB(50, 50, 60)
        lStatus.Text = "status: " .. S.status .. (goal and "" or "  (no goal yet)")
            .. (errCount > 0 and string.format("  [%d errors]", errCount) or "")
        lMode.Text = cfg.enabled and S.mode or "-"
        lBall.Text = "ball: " .. (validBall() and ball.Name or "none")
            .. (validBall() and string.format("  %.0f studs/s", ball.AssemblyLinearVelocity.Magnitude) or "")
            .. (S.ownerName and ("  (" .. S.ownerName .. ")") or "")
        if cfg.enabled and os.clock() - lastDiveScan > 2 then findDiveButton() end
        lStats.Text = string.format("faced %d saved %d goals %d dives %d %s", S.saves, S.stops, S.goals, S.dives,
            wasGK and "GK" or "-")
        if not cfg.enabled or not goal then
            mPostL.Transparency, mPostR.Transparency = goal and 0.2 or 1, goal and 0.2 or 1
            if goal then
                mPostL.Position = goal.pos - goal.r * cfg.width / 2 + Vector3.new(0, 1, 0)
                mPostR.Position = goal.pos + goal.r * cfg.width / 2 + Vector3.new(0, 1, 0)
            end
        end
        task.wait(0.15)
    end
end)

findBall()
loadControls()
log("loaded " .. VERSION .. ", goal " .. (goal and "loaded" or "not set"))

end, function(e)
    return tostring(e) .. "\n" .. tostring(debug.traceback())
end)
if not startOk then showStartError(startErr) end
