-- Ragdoll Track n Field | Auto Run  (Delta, mobile) - sprints done the Realistic Athletics way
-- (the version is the VERSION line further down - it's what the panel and the loader show)
-- v13 (your vault + 100m log): 100m 7.800, vault 5.69 m (LATE!).
--   * 100m: the game showed GO! but took only 1 tap in the next second (your race position started
--     streaming ~1s later) - lag between your client and the race. that second is in the 7.80.
--     GUN line now shows your ping and START shows how many taps the game took in the 1st second
--   * start check: let go at 0.982 but the game read 0.934 - the fill turns around at the top and
--     comes back down. GODLY (0.98-1.00) is really 0.98 -> 1.00 -> 0.98, so it now aims at the turn
--     (1.0) and works out the bounce when it picks the frame
--   * vault: pressed with the marker dead centre of the green and the game still said LATE!. so
--     the green's middle isn't the sweet spot - it now listens to the game's EARLY / LATE / PERFECT
--     and moves its aim inside the green
--   * field run-ups 18 taps/s
--   * recon (at load and the recon chip) logs the all-time boards, so we can see what the
--     leaderboard times actually are
-- v12 (your high jump + 60m log): 60m 6.332 with 18 taps/s (best of the recent ones).
--   * ran in heat 1 when you weren't in it: you tapped RUN in the lobby and v11 took that as a
--     start. that trigger is gone - it only goes on the gun, and only in your heat
--   * high jump: "JUMP!" in the HUD means jump now - you get ~0.6s, then LATE / NO JUMP. v10 only
--     handled the long jump so it never pressed. now it presses on the prompt and moves its delay
--     after EARLY / LATE
--   * start check: PERFECT not GODLY - it let go one frame early (0.952, GODLY is 0.98-1.00). your
--     phone runs ~50 fps there, so the fill jumps 0.05 a frame. it now measures how long the game
--     takes to see the let-go (9-16ms) and picks the frame that lands closest to 0.99
-- v11 (your 60m log): start check got GODLY. but the 60m was 6.542 - slower than v4's 6.491 at
--   16 taps/s. lining up every race so far: walkspeed 1s / 2s / 4.7s after the gun is
--     10 taps/s: 26 / 36 / ~56      16 taps/s: 28-29 / 40-41 / 62-63
--   so faster taps DO accelerate faster - v10's "same at 9 and 16" came from one comparison where
--   the 9/s run restarted from walkspeed 18 after the collapse. my mistake.
--   * back to flat out until top speed: 18 taps/s off the gun (every race)
--   * at top speed extra taps don't add speed (capped ~64), they only burn stamina, so it still
--     steps down to the fewest taps that hold it, and the 12% stamina guard stays
--   * START line shows the tap rate, so starts can be compared
-- v10 (your long jump + 200m log): 200m 21.876 with a collapse at 0% stamina (2s on the floor,
--   then a whole new acceleration).
--   * taps: acceleration was the same at 9 taps/s as at 16 (ws 18 -> 62 in ~5s both times), and
--     stamina drained 12%/s at 16 taps vs 5%/s at 9 at the same speed. so the taps were burning
--     stamina for nothing: races now go 10 taps/s, and at top speed it steps down to the fewest
--     taps that hold it (floor 4). under 12% stamina it drops to 3/s until you're back over 30%
--   * that also means the slow acceleration is just the race, not an autoclicker penalty
--   * start check: aimed at GOOD by mistake (got GOOD). the bar has GODLY / PERFECT / GREAT / GOOD /
--     SHAKY zones - now aims at the best one, and lets go on the frame that lands closest
--   * long jump: the JUMP! label is a sign in the world that shows ~30 studs early; v9 jumped right
--     then -> FOUL. now it finds the sign's spot and jumps when you reach it, learns from FOUL / the
--     distance (shown on the top clock). if it can't place the sign it leaves the jump to you
--   * fps chip (60/120/240) for finer timing if your phone can run it
-- v9 (your javelin + 400m log): found the start boost. it's a skill check - StartCheck.Canvas
--   .SkillBar: hold jump, the Fill charges, let go at the right fill -> StartCheck("GREAT"). you
--   got GREAT letting go at 0.93. v8's long hold started before the bar was live, so it never counted.
--   * presses jump in the blocks, checks the bar is charging (re-presses if it's not live yet),
--     lets go on the target, reads the grade back. aims for a zone on the bar if there is one,
--     otherwise works up fill levels (0.93, 0.97, 0.99 ...) until it gets PERFECT and keeps that
--   * javelin: aim press was in the green (+16px late, corrected), but the run-up never got tapped
--     (the aim press counted as "done"). now it taps the run-up until the throw goes
--   * 400m: walkspeed crashed 63 -> 31 three times (stamina). stamina shows in the 1s lines, and
--     "pace" (chip, on) eases to 9 taps/s under 15% stamina until it's back over 40%
-- v8 (your vault + 100m log): vault PERFECT (0.903, marker 4px past centre, fixed for next time).
--   100m: 8.276s. the gun was caught on time (your race position started streaming), but the
--   start was slow: walkspeed 12 -> 29 after 1s and 4.7s to top speed. in the lobby the same
--   taps get you to top speed in 1.6s.
--   * GUN / START lines on every race, auto on or off: whether jump was held at the gun (by auto
--     or by you), when you let go, and walkspeed 0.25/0.5/1/2s after. do one start by hand the
--     way you know works and compare the START lines
--   * boost default is now "hold" (holding at the gun, lets go 0.5s after). "let go" didn't do it
--   * checks the jump hold actually reaches your character; if the touch hold doesn't, it holds
--     Space instead
--   * top speed = walkspeed stops climbing (v7 waited for a number it never hit, so the smart
--     rate never eased off in the 100m)
-- v7 (your pole vault log): the recorder caught the vault bar - VaultHUD RunUpBar, your marker
--   "You" slides toward a 14px "Green" takeoff zone. v6 found it but skipped it as "too slow to be
--   a timing needle" (40 px/s) and that also switched off the run-up taps, so it did nothing. Your
--   takeoff went in at the end of the runway, past the green -> "TOO LATE!", score 0.
--   * presses JUMP as the marker hits the middle of the green (it read "PRESS JUMP TO VAULT!")
--   * after each press it checks where the marker really was when the game took it, logs it
--     (TIMING: ... IN / missed the green, + px late / - early) and fixes its timing next attempt
--   * if jump doesn't register it tries the next way (RUN, space key, screen) on the next attempt
--   * taps RUN through the run-up, logs how fast the marker moves with the taps
--   * same bar logic for javelin aim / long jump if they use a marker + green zone
--   * recorder ignores the lobby icon wobble, confetti and the results screen
-- v6 (your 800m + 60m log):
--   * the start boost never fired: after heat 1 the race clock kept counting, v5 took that as a
--     gun and "ran" through RESULTS, so it was still mid-fake-race when you got in the blocks for
--     heat 2 (tapping at 9/s in the blocks, no boost, slow real start - still ran 5.863)
--   * the clock-counting backup is gone. races now go by the Phase label: HEAT n arms it,
--     RESULTS / CEREMONY / INTERMISSION stand it down, and it stays done after your finish
--   * it only runs heats you're in: your "HOLD JUMP" tip in the blocks = you're in. in the 800m and
--     60m heat 1 you weren't racing - it ran your guy into a wall. if the game starts streaming your
--     race position after GO anyway (NetSyncRelay), it joins late instead of sitting out
--   * getting knocked over no longer counts as "race over" (it stopped tapping on a 1.5s slowdown)
--   * boost chip: "let go" (release on GO!) / "hold" (keep holding 0.5s past GO!) / off. every start
--     logs walkspeed 0.5s and 1s after the gun so you can see which style starts faster
-- v5 (your 60m + pole vault logs): the 60m was 6.491s with a 0.000s reaction off the gun.
--   * START BOOST ("HOLD JUMP FOR A BETTER START"): holds the jump button in the blocks and lets go
--     on the same frame as GO!, then logs the start result text (chip "boost")
--   * stops pressing at the finish line: your game reports the finish (FinishReport, 6.491) - v4
--     kept tapping for 5 more seconds after it. Logs the finish time per race
--   * pole vault timing: v4 only looked for bars named Needle/Fill under "IN THE GREEN" text, and
--     the vault one isn't named or worded like that, so it never saw it. v5 watches EVERYTHING that
--     appears or moves on screen in field events (logged), and treats anything sliding across a
--     bar with a green zone as the timing QTE: taps in the middle of the green (ping allowed for),
--     finds the right button itself (RUN / jump / screen), keeps the one the game responds to
--   * run-up taps are checked: in your first vault the taps went out but the game counted none
--     (no ClickLog, walkspeed stuck at 12). Now if taps stop counting it switches how it taps
--     (normal / the button's own handler / slower long presses) and logs which one works
--   * your own taps vs its taps: the log was counting its taps as yours. Fixed
-- v4 (your javelin log): auto did nothing there because v3 sat out field events on purpose. And
--   v3 stopped recording your taps while auto was on, so the log never said which button you used
--   to aim / throw - fixed, every tap you make in a field event is now logged with the needle.
--   Field assist (chip "field"):
--   * AIM: "TAP WHEN IT'S IN THE GREEN" - finds the green zone in the aim bar, follows the needle
--     and taps as it crosses the middle of the green (allowing for your ping). It doesn't know yet
--     which button the game wants: tries RUN, then the jump button, then the screen, and keeps the
--     one that makes the game send its "aim"
--   * RUN-UP: taps RUN while "RUN FASTER" is on screen (javelin + long jump)
--   * LONG JUMP: taps jump the instant "JUMP!" shows (you were 2.2s late -> foul "trip")
--   * the javelin THROW and high jump are still yours - do them and the log shows how they work
-- From your 200m log: the race clock (TopHud Timer "Time") flips to "GO!" at the gun. Each RUN press
-- adds ~2.5 walkspeed, top speed is walkspeed ~64 (63 studs/s), and 12/s already holds it.
-- v3:
--   * THE GUN: it listens to the race clock itself, so the first RUN press goes out the same frame
--     the clock says GO! (v2.1 checked 10 times a second, and once started on "you started moving",
--     which looks like it jumped the gun: that race died after 2.7s). Logs your reaction per race
--   * flat out off the gun (16/s) until you hit top speed, then it drops to the fewest presses per
--     second that keep you there (down to 9/s) - less stamina burnt for the same speed
--   * DIRECT mode (what made the athletics script goated): if the RUN button has the game's own
--     handler on it, it calls that instead of tapping the screen. It's tested while you're already
--     at top speed (never at the start), kept if it counts, dropped if it doesn't. "tap" chip:
--     auto / direct / screen
--   * race summary per race: reaction (gun -> first press), time to top speed, presses, final clock
--   * long jump / high jump / javelin / vault: still recorded for the next version (you're on it)
-- (still: every press sends ClickLog to the server and the game has an anti-cheat. Nothing here
--  hides from it; auto turns itself off if the server sends an anti-cheat message)

local VERSION = "v13"

local function showStartError(msg)
    msg = tostring(msg)
    pcall(warn, "[Auto Run] " .. msg)
    pcall(function() (setclipboard or toclipboard)(msg) end)
    pcall(function()
        local sg = Instance.new("ScreenGui")
        sg.Name = "RTnFError"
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
        t.Text = "Auto Run " .. VERSION .. " didn't start. The error is copied, send it:\n\n" .. msg:sub(1, 700) .. "\n\n(tap to close)"
        t.Parent = sg
        t.MouseButton1Click:Connect(function() sg:Destroy() end)
        local okH, hui = pcall(function() return gethui and gethui() end)
        sg.Parent = (okH and hui) or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
    end)
end

local startOk, startErr = xpcall(function()

local G = (getgenv and getgenv()) or _G
if type(G.RTnFRun) == "table" and type(G.RTnFRun.unload) == "function" then pcall(G.RTnFRun.unload) end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local CAS = game:GetService("ContextActionService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local pg = LP:WaitForChild("PlayerGui")
local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)
local touchDevice = UIS.TouchEnabled
local GUI_NAME = "RTnFRunGUI"
local LOG_FILE = "RTnF_log.txt"
local T0 = os.clock()

local alive = true
local conns = {}
local function connect(sig, fn)
    local c = sig:Connect(fn)
    conns[#conns + 1] = c
    return c
end

-- ===================== log =====================
local logLines = {}
local function log(s)
    logLines[#logLines + 1] = string.format("%7.2f %s", os.clock() - T0, tostring(s))
    if #logLines > 900 then table.remove(logLines, 1) end
end
local function copyLog()
    local text = table.concat(logLines, "\n")
    if writefile then pcall(writefile, LOG_FILE, text) end
    if setclipboard then return (pcall(setclipboard, text)) end
    return false
end

local function clamp(x, a, b) if x < a then return a elseif x > b then return b end return x end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function hasAny(s, words)
    for _, w in ipairs(words) do if s:find(w, 1, true) then return w end end
    return nil
end
local function insetY()
    local ok, v = pcall(function() return GuiService:GetGuiInset() end)
    return ok and v.Y or 0
end

-- ===================== character =====================
local function charParts()
    local ch = LP.Character
    if not ch then return nil end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    local root = ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Root") or ch.PrimaryPart
        or ch:FindFirstChild("Torso") or ch:FindFirstChild("UpperTorso")
    local cm = nil
    pcall(function() cm = ch:FindFirstChildWhichIsA("ControllerManager", true) end)
    return ch, hum, root, cm
end

-- ===================== virtual input =====================
local panelRef = nil
local lastVirtual = { t = -10, x = 0, y = 0 }
local lastKeyAt = -math.huge
local function markVirtual(x, y) lastVirtual.t, lastVirtual.x, lastVirtual.y = os.clock(), x, y end
local function isOurVirtual(pos)
    local dt = os.clock() - lastVirtual.t
    if dt < 0.05 then return true end           -- same moment as one of ours: ours
    if dt > 0.3 then return false end
    local iy = insetY()
    return math.abs(pos.X - lastVirtual.x) < 40
        and (math.abs(pos.Y - lastVirtual.y) < 40 or math.abs(pos.Y + iy - lastVirtual.y) < 40)
end
local function vtap(id, x, y, hold)
    if not VIM then return false end
    markVirtual(x, y)
    pcall(VIM.SendTouchEvent, VIM, id, 0, x, y)
    task.delay(hold or 0.03, function() pcall(VIM.SendTouchEvent, VIM, id, 2, x, y) end)
    return true
end
local function btnCenter(btn)
    local p, sz = btn.AbsolutePosition, btn.AbsoluteSize
    return p.X + sz.X / 2, p.Y + sz.Y / 2 + insetY()
end
local function restoreTouch()
    if not (VIM and touchDevice and panelRef and panelRef.Parent) then return end
    local p = panelRef.AbsolutePosition
    vtap(4300, p.X + 10, p.Y + 11 + insetY(), 0.03)
end
local function keyTap(kc, hold)
    if not VIM then return false end
    lastKeyAt = os.clock()
    pcall(VIM.SendKeyEvent, VIM, true, kc, false, game)
    task.delay(hold or 0.03, function() pcall(VIM.SendKeyEvent, VIM, false, kc, false, game) end)
    return true
end

local function onPanel(pos)
    if not (panelRef and panelRef.Parent) then return false end
    local p, sz = panelRef.AbsolutePosition, panelRef.AbsoluteSize
    for _, y in ipairs({ pos.Y, pos.Y - insetY() }) do
        if pos.X >= p.X and pos.X <= p.X + sz.X and y >= p.Y and y <= p.Y + sz.Y then return true end
    end
    return false
end

local function visibleChain(d)
    local x = d
    while x and x ~= pg and x ~= game do
        if x:IsA("GuiObject") and not x.Visible then return false end
        if x:IsA("LayerCollector") and not x.Enabled then return false end
        x = x.Parent
    end
    return true
end

-- the game's button under a screen point (touch positions may or may not include the top bar)
local function buttonAt(pos)
    for _, y in ipairs({ pos.Y, pos.Y - insetY() }) do
        local ok, list = pcall(function() return pg:GetGuiObjectsAtPosition(pos.X, y) end)
        if ok and type(list) == "table" then
            for _, o in ipairs(list) do
                if o:IsA("GuiButton") and not o:FindFirstAncestor(GUI_NAME) and visibleChain(o) then return o end
            end
        end
    end
    return nil
end

local function btnLabel(d)
    local label = d.Name
    if d:IsA("TextButton") and d.Text ~= "" then label = label .. "'" .. d.Text:sub(1, 16) .. "'" end
    for _, c in ipairs(d:GetChildren()) do
        if c:IsA("TextLabel") and c.Text ~= "" then label = label .. "'" .. c.Text:sub(1, 16) .. "'" end
    end
    return label
end

-- ===================== learn from you =====================
-- every input you make while auto is off: what it was and when
local events = {}          -- { t, key }
local sources = {}         -- [key] = { kind, kc, btn, x, y, label }
local secInputs = {}       -- this second's counts, for the 1s summary
local auto = false
local hooks = {}           -- filled in further down (these run before later locals exist)
local function noteInput(key, src)
    if hooks.onUserInput then pcall(hooks.onUserInput, src.label) end
    sources[key] = src
    events[#events + 1] = { t = os.clock(), key = key }
    if #events > 600 then table.remove(events, 1) end
    secInputs[src.label] = (secInputs[src.label] or 0) + 1
end

local myJump = { down = nil, up = nil, input = nil }   -- your own finger on jump (not ours)
connect(UIS.InputEnded, function(input)
    if alive and myJump.input == input then
        myJump.up = os.clock()
        myJump.input = nil
        if hooks.onMyJumpUp then pcall(hooks.onMyJumpUp, myJump.up) end
    end
end)
connect(UIS.InputBegan, function(input, gp)
    if not alive then return end
    local ty = input.UserInputType
    if ty == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Space and os.clock() - lastKeyAt >= 0.15 then
        myJump.down, myJump.up, myJump.input = os.clock(), nil, input
    elseif (ty == Enum.UserInputType.Touch or ty == Enum.UserInputType.MouseButton1)
        and not isOurVirtual(input.Position) then
        local b = buttonAt(input.Position)
        if b and b.Name == "JumpButton" then myJump.down, myJump.up, myJump.input = os.clock(), nil, input end
    end
    if ty == Enum.UserInputType.Keyboard then
        if os.clock() - lastKeyAt < 0.15 then return end -- ours
        local kc = input.KeyCode
        noteInput("key:" .. kc.Name, { kind = "key", kc = kc, label = kc.Name })
    elseif ty == Enum.UserInputType.Touch or ty == Enum.UserInputType.MouseButton1 then
        local pos = input.Position
        if onPanel(pos) or isOurVirtual(pos) then return end
        local b = buttonAt(pos)
        if b then
            noteInput("btn:" .. b:GetFullName(), { kind = "btn", btn = b, label = "btn " .. btnLabel(b) })
        else
            local gx, gy = math.floor(pos.X / 50), math.floor(pos.Y / 50)
            local iy = insetY()
            noteInput(string.format("pos:%d,%d", gx, gy), { kind = "pos", x = pos.X, y = pos.Y + iy,
                label = string.format("screen@%d,%d", pos.X, pos.Y) })
        end
    elseif ty == Enum.UserInputType.Gamepad1 then
        noteInput("pad:" .. input.KeyCode.Name, { kind = "key", kc = input.KeyCode, label = "pad " .. input.KeyCode.Name })
    end
end)

-- the two inputs you used most in your last 60s of manual play
local function topSources()
    local now = os.clock()
    local counts = {}
    for _, e in ipairs(events) do
        if now - e.t < 60 then counts[e.key] = (counts[e.key] or 0) + 1 end
    end
    local list = {}
    for k, c in pairs(counts) do list[#list + 1] = { key = k, n = c } end
    table.sort(list, function(a, b) return a.n > b.n end)
    return list
end

-- ===================== remotes the game sends (read-only, counts only) =====================
local secRemotes = {}
local remoteArgs = {}
local hooked = false
if hookmetamethod and getnamecallmethod then
    pcall(function()
        local old
        local handler = function(self, ...)
            if alive then
                local m = getnamecallmethod()
                if (m == "FireServer" or m == "InvokeServer") and not (checkcaller and checkcaller()) then
                    local okN, nm = pcall(function() return self.Name end)
                    if okN and nm and hooks.onSend then pcall(hooks.onSend, nm, ...) end
                    if okN and nm then
                        secRemotes[nm] = (secRemotes[nm] or 0) + 1
                        if not remoteArgs[nm] then
                            local parts = {}
                            for i, a in ipairs({ ... }) do
                                if i > 4 then break end
                                local ta = typeof(a)
                                if ta == "string" or ta == "number" or ta == "boolean" then
                                    parts[#parts + 1] = ta .. "=" .. tostring(a):sub(1, 20)
                                else
                                    parts[#parts + 1] = ta
                                end
                            end
                            remoteArgs[nm] = table.concat(parts, ",")
                        end
                    end
                end
            end
            return old(self, ...)
        end
        old = hookmetamethod(game, "__namecall", newcclosure and newcclosure(handler) or handler)
        hooked = true
    end)
end

-- ===================== race texts =====================
-- whole words only ("go" not "good"), and not the leaderboards / signs in the world
local TEXT_WORDS = { "go", "ready", "set", "tap", "spam", "press", "run", "sprint", "start", "finish",
    "place", "time", "jump", "power", "angle", "lean", "false", "foul", "win", "lap", "hurdle", "q", "e",
    "marks", "stamina", "tired", "release", "throw", "attempt", "no", "hold", "boost", "now", "plant", "push", "perfect", "good", "early", "late" }
local function hasWord(low, words)
    for _, w in ipairs(words) do
        if low:find("%f[%w]" .. w .. "%f[%W]") then return w end
    end
    return nil
end
local seenTexts = {}
local function scanTexts()
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local t = d.Text
            if t ~= "" and #t <= 40 and not d:FindFirstAncestor(GUI_NAME)
                and not d:FindFirstAncestorWhichIsA("SurfaceGui") and not d:FindFirstAncestorWhichIsA("BillboardGui") then
                local low = " " .. string.lower(t) .. " "
                if hasWord(low, TEXT_WORDS) and visibleChain(d) then
                    local key = d:GetFullName() .. "|" .. t
                    if not seenTexts[key] then
                        seenTexts[key] = true
                        log(string.format("text: '%s' (%s)", t, d.Name))
                    end
                end
            end
        end
    end
end

-- ===================== recon =====================
local function recon()
    log("===== RECON =====")
    local exe = "?"
    pcall(function() exe = tostring(identifyexecutor()) end)
    log(string.format("place=%s touch=%s vim=%s hook=%s getconnections=%s executor=%s", tostring(game.PlaceId),
        tostring(touchDevice), tostring(VIM ~= nil), tostring(hooked), tostring(getconnections ~= nil), exe))
    local ch, hum, root, cm = charParts()
    log(string.format("char=%s humanoid=%s root=%s controller=%s walkspeed=%s base=%s", ch and ch.Name or "-",
        tostring(hum ~= nil), root and root.Name or "-", tostring(cm ~= nil),
        tostring(hum and hum.WalkSpeed), tostring(cm and cm.BaseMoveSpeed)))
    local btns = {}
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") and d.AbsoluteSize.X > 4 and not d:FindFirstAncestor(GUI_NAME) and visibleChain(d) then
            btns[#btns + 1] = string.format("%s@%d,%d", btnLabel(d), d.AbsolutePosition.X, d.AbsolutePosition.Y)
            if #btns >= 50 then break end
        end
    end
    log("on-screen buttons: " .. table.concat(btns, " | "))
    local okI, info = pcall(function() return CAS:GetAllBoundActionInfo() end)
    if okI and type(info) == "table" then
        local parts = {}
        for name, data in pairs(info) do
            local keys = {}
            if type(data) == "table" and type(data.inputTypes) == "table" then
                for _, it in ipairs(data.inputTypes) do keys[#keys + 1] = (tostring(it):gsub("Enum%.", "")) end
            end
            parts[#parts + 1] = tostring(name) .. "[" .. table.concat(keys, ",") .. "]"
        end
        log("bound actions: " .. table.concat(parts, " | "))
    end
    if getconnections then
        for _, sigName in ipairs({ "InputBegan", "InputEnded", "TouchTap", "TouchStarted", "JumpRequest" }) do
            local srcs = {}
            local okS, sig = pcall(function() return UIS[sigName] end)
            if okS and sig then
                local okL, list = pcall(getconnections, sig)
                if okL and type(list) == "table" then
                    for _, c in ipairs(list) do
                        local okF, fn = pcall(function() return c.Function end)
                        if okF and type(fn) == "function" then
                            local okSrc, src = pcall(debug.info, fn, "s")
                            if okSrc and type(src) == "string" and not src:find("CoreGui", 1, true)
                                and not src:find("CorePackages", 1, true) then
                                srcs[#srcs + 1] = src:match("[^%.]+%.[^%.]+$") or src
                            end
                        end
                    end
                end
            end
            if #srcs > 0 then log("UIS." .. sigName .. " handled by: " .. table.concat(srcs, ", ")) end
        end
    end
    local rem = {}
    for _, d in ipairs(RS:GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("UnreliableRemoteEvent") then
            rem[#rem + 1] = d.Name
            if #rem >= 70 then break end
        end
    end
    log("remotes: " .. table.concat(rem, ", "))
    local texts = {}
    for _, d in ipairs(pg:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and not d:FindFirstAncestor(GUI_NAME) and visibleChain(d) then
            texts[#texts + 1] = d.Name .. "='" .. d.Text:sub(1, 24) .. "'"
            if #texts >= 40 then break end
        end
    end
    log("visible texts: " .. table.concat(texts, " | "))
    local top = {}
    for _, c in ipairs(workspace:GetChildren()) do
        top[#top + 1] = c.Name
        if #top >= 40 then break end
    end
    log("workspace: " .. table.concat(top, ", "))
    -- the all-time boards: what "leaderboard worthy" actually is
    local function boardTexts(root)
        local t = {}
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" and d.Text ~= "Label" and not d.Text:find("^@") then
                t[#t + 1] = (d.Text:gsub("\n", " "))
                if #t >= 36 then break end
            end
        end
        return t
    end
    local nb = 0
    for _, g in ipairs(pg:GetChildren()) do
        if g.Name:match("^Board_") then
            nb = nb + 1
            log("board " .. g.Name:sub(7) .. ": " .. table.concat(boardTexts(g), " | "))
        end
    end
    local lb = workspace:FindFirstChild("Leaderboards")
    if lb then
        for _, m in ipairs(lb:GetChildren()) do
            local t = boardTexts(m)
            if #t > 0 then
                nb = nb + 1
                log("board (stadium) " .. m.Name .. ": " .. table.concat(t, " | "))
            end
        end
    end
    if nb == 0 then log("boards: none found") end
    log("===== END RECON =====")
end

-- ===================== auto run =====================

-- ===================== helpers for args =====================
local function argSummary(...)
    local parts = {}
    for i, a in ipairs({ ... }) do
        if i > 6 then break end
        local ta = typeof(a)
        if ta == "string" or ta == "boolean" then
            parts[#parts + 1] = tostring(a):sub(1, 24)
        elseif ta == "number" then
            parts[#parts + 1] = string.format("%.3f", a)
        elseif ta == "Vector3" then
            parts[#parts + 1] = string.format("V3(%.1f,%.1f,%.1f)", a.X, a.Y, a.Z)
        elseif ta == "Instance" then
            parts[#parts + 1] = "I:" .. a.Name
        elseif ta == "table" then
            local n, sub = 0, {}
            for k, v in pairs(a) do
                n = n + 1
                if n <= 4 then sub[#sub + 1] = tostring(k) .. "=" .. tostring(v):sub(1, 12) end
            end
            parts[#parts + 1] = "{" .. table.concat(sub, ",") .. (n > 4 and ",..." or "") .. "}"
        else
            parts[#parts + 1] = ta
        end
    end
    return table.concat(parts, ", ")
end

-- ===================== meters (stamina / power / angle bars) =====================
local METER_WORDS = { "stamina", "energy", "fill", "bar", "power", "meter", "progress", "charge", "angle",
    "gauge", "fatigue", "boost", "needle", "pointer", "marker", "speed", "timing", "zone" }
local meters, nMeters = {}, 0
local function meterReading(d)
    local s = d.Size
    local v = (s.Y.Scale > 0.95 or s.Y.Scale == 0) and s.X.Scale or s.Y.Scale
    return v, d.Rotation, d.Position.X.Scale
end
local function scanMeters()
    for _, d in ipairs(pg:GetDescendants()) do
        if nMeters >= 60 then break end
        if (d:IsA("Frame") or d:IsA("ImageLabel")) and not meters[d] and not d:FindFirstAncestor(GUI_NAME) then
            local nm = string.lower(d.Name .. " " .. (d.Parent and d.Parent.Name or ""))
            if hasAny(nm, METER_WORDS) then
                local v, rot, px = meterReading(d)
                meters[d] = { v = v, rot = rot, px = px, changedAt = -10,
                    label = (d.Parent and (d.Parent.Name .. ".") or "") .. d.Name }
                nMeters = nMeters + 1
            end
        end
    end
end
local secMeters = {}
local function pollMeters(now)
    for d, m in pairs(meters) do
        if not d.Parent then
            meters[d] = nil
            nMeters = nMeters - 1
        else
            local v, rot, px = meterReading(d)
            if math.abs(v - m.v) > 0.02 or math.abs(rot - m.rot) > 2 or math.abs(px - m.px) > 0.02 then
                m.v, m.rot, m.px, m.changedAt = v, rot, px, now
                if visibleChain(d) then
                    secMeters[m.label] = string.format("%.2f%s%s", v, math.abs(rot) > 0.5 and string.format(" rot%.0f", rot) or "",
                        (px > 0.01 and px < 0.99) and string.format(" x%.2f", px) or "")
                end
            end
        end
    end
end
local function liveMeters(now)
    local parts = {}
    for d, m in pairs(meters) do
        if d.Parent and now - m.changedAt < 3 and visibleChain(d) then
            parts[#parts + 1] = string.format("%s=%.2f%s", m.label, m.v, math.abs(m.rot) > 0.5 and string.format("/rot%.0f", m.rot) or "")
        end
    end
    return #parts > 0 and table.concat(parts, " ") or "none moving"
end

-- ===================== event state =====================
local FIELD_WORDS = { "jump", "javelin", "vault", "throw", "shot put", "discus", "hammer" }
local evLabel, phaseLabel = nil, nil
local curEvent, curPhase, curKind = "?", "?", "?"
local function findLabels()
    if evLabel and evLabel.Parent and phaseLabel and phaseLabel.Parent then return end
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") then
            if d.Name == "EventValue" then evLabel = d elseif d.Name == "Phase" then phaseLabel = d end
        end
    end
end
-- the Phase text ("HEAT 2" / "HIGH JUMP 0/9") decides; the Event text flips to the NEXT event
-- before the race is over (v1: it said "High Jump" while you were still running at 55)
local function eventKindOf(ev, phase)
    local p = string.lower(phase or "")
    if p ~= "" then
        if hasAny(p, FIELD_WORDS) then return "field" end
        if p:match("%d+%s*m") or hasAny(p, { "heat", "final", "semi", "hurdle", "dash", "sprint", "relay", "race" }) then return "run" end
    end
    local s = string.lower(ev or "")
    if hasAny(s, FIELD_WORDS) then return "field" end
    if s:match("%d+%s*m") or hasAny(s, { "hurdle", "dash", "sprint", "relay" }) then return "run" end
    return "?"
end
local function updateEvent()
    findLabels()
    local ev = evLabel and evLabel.Parent and evLabel.Text or curEvent
    local ph = (phaseLabel and phaseLabel.Parent and visibleChain(phaseLabel)) and phaseLabel.Text or ""
    local kind = eventKindOf(ev, ph)
    if ev ~= curEvent or ph ~= curPhase then
        log(string.format("event: %s | phase: %s | kind: %s", ev, ph ~= "" and ph or "-", kind))
        curEvent, curPhase = ev, ph
    end
    curKind = kind
end

-- ===================== what the server tells you (read-only) =====================
local LISTEN = { StartCheck = true, Status = true, ACNotice = true, ACKicked = true, FinishReport = true,
    ChooseNextEvent = true, HighJumpInput = true, LongJumpInput = true, JavelinInput = true, VaultInput = true,
    AthleteKnock = true, AthleteKnockDone = true, ForceRecover = true, HurdleHit = true, EventCoins = true,
    WorldRecordAnnouncement = true }
local lastServerLog = {}
local setAutoRef = nil
for _, d in ipairs(RS:GetDescendants()) do
    if d:IsA("RemoteEvent") and LISTEN[d.Name] then
        local nm = d.Name
        connect(d.OnClientEvent, function(...)
            if not alive then return end
            local now = os.clock()
            if nm ~= "ACNotice" and nm ~= "ACKicked" and now - (lastServerLog[nm] or 0) < 0.25 then return end
            lastServerLog[nm] = now
            log(string.format("server -> %s: %s", nm, argSummary(...)))
            if (nm == "ACNotice" or nm == "ACKicked") and setAutoRef then
                log("!! anti-cheat message from the server - auto switched OFF")
                pcall(setAutoRef, false)
            end
        end)
    end
end

-- what your game sends on a jump / throw / vault / start, with the meters at that moment
local FIELD_SEND = { LongJumpInput = true, HighJumpInput = true, JavelinInput = true, VaultInput = true, StartCheck = true }
hooks.onSend = function(nm, ...)
    if FIELD_SEND[nm] then
        local now = os.clock()
        log(string.format("you sent %s(%s) | event %s | meters: %s", nm, argSummary(...), curEvent, liveMeters(now)))
    end
end

-- ===================== auto run (v3: the Realistic Athletics way) =====================
-- rate = RUN presses per second. "smart": sprint off the gun, then hold the top speed with as few
-- presses as it takes. fixed rates are there to compare.
local cfg = { adapt = true, rate = 16, startMode = "watch", tapMode = "auto",
    burst = 18, minRate = 4, maxRate = 18, field = true, autoJump = true, boost = "auto", pace = true, fps = 60,
    fieldBurst = 18 }
local R = { state = "idle", startT = 0, slowSince = nil, topSpeed = 0, goTextAt = -10, doneAt = 0,
    fieldNoted = nil, goAt = nil, firstPressAt = nil, capAt = nil, presses = 0,
    phase = nil, inHeat = false, syncAt = -10, syncStartAt = -10, tipAt = -10, tipLabel = nil, autoOnAt = -10 }
local nextPress, pressN = 0, 0
local AR = { lastAdj = 0, cap = 63.5 }
local runBtn = nil

local function findRunButton()
    if runBtn and runBtn.Parent and visibleChain(runBtn) then return runBtn end
    runBtn = nil
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") and not d:FindFirstAncestor(GUI_NAME) then
            local lab = string.lower(btnLabel(d))
            if (d.Name == "RunButton" or lab:find("'run'", 1, true)) and visibleChain(d) then
                runBtn = d
                break
            end
        end
    end
    return runBtn
end

-- ---- direct mode: call the game's own RUN handler instead of tapping the screen ----
local direct = { state = "untested", sig = nil, fns = nil, tests = 0, ok = 0, clickLogAt = -10, btn = nil }
local function gameHandlers(btn, sigName)
    local out = {}
    if not getconnections then return out end
    local okS, sig = pcall(function() return btn[sigName] end)
    if not okS or not sig then return out end
    local ok, list = pcall(getconnections, sig)
    if not ok or type(list) ~= "table" then return out end
    for _, c in ipairs(list) do
        local okF, fn = pcall(function() return c.Function end)
        if okF and type(fn) == "function" then
            local okSrc, src = pcall(debug.info, fn, "s")
            if okSrc and type(src) == "string" and not src:find("CoreGui", 1, true) and not src:find("CorePackages", 1, true) then
                out[#out + 1] = fn
            end
        end
    end
    return out
end
local function prepDirect(b)
    if direct.btn == b and direct.fns then return true end
    direct.btn, direct.sig, direct.fns = b, nil, nil
    for _, sigName in ipairs({ "Activated", "MouseButton1Down", "MouseButton1Click", "InputBegan", "TouchTap" }) do
        local list = gameHandlers(b, sigName)
        if #list > 0 then
            direct.sig, direct.fns = sigName, list
            log(string.format("direct: RUN button has %d game handler(s) on %s", #list, sigName))
            return true
        end
    end
    if direct.state == "untested" then
        direct.state = "no"
        log("direct: RUN button has no handlers of its own (the game reads the touch itself) - screen taps it is")
    end
    return false
end
local function callDirect(b)
    local p, sz = b.AbsolutePosition, b.AbsoluteSize
    local cx, cy = p.X + sz.X / 2, p.Y + sz.Y / 2
    local fake = { UserInputType = Enum.UserInputType.Touch, UserInputState = Enum.UserInputState.Begin,
        Position = Vector3.new(cx, cy, 0), KeyCode = Enum.KeyCode.Unknown, Delta = Vector3.zero }
    for _, fn in ipairs(direct.fns) do
        task.spawn(function()
            if direct.sig == "MouseButton1Down" then pcall(fn, cx, cy)
            elseif direct.sig == "MouseButton1Click" then pcall(fn)
            elseif direct.sig == "TouchTap" then pcall(fn, { Vector2.new(cx, cy) }, false)
            else pcall(fn, fake, false) end
        end)
    end
end
local function screenTap(b)
    local x, y = btnCenter(b)
    vtap((pressN % 2 == 0) and 4102 or 4101, x, y, 0.03)
end
local function humWS()
    local _, hum = charParts()
    return hum and tonumber(hum.WalkSpeed) or 0
end
-- one RUN press, the best way that works
local function press(now)
    local b = findRunButton()
    if not b then return end
    pressN = pressN + 1
    R.presses = R.presses + 1
    if not R.firstPressAt then R.firstPressAt = now end
    -- the start is never spent testing: direct gets tried only once you're cruising at top speed
    local useDirect = cfg.tapMode == "direct"
        or (cfg.tapMode == "auto" and (direct.state == "works" or (direct.state == "untested" and R.capAt ~= nil)))
    if useDirect and prepDirect(b) then
        local before = humWS()
        callDirect(b)
        if direct.state == "untested" then
            -- did it count? (ClickLog went out, or your speed went up) - if not, tap for real right away
            direct.tests = direct.tests + 1
            local t0 = now
            task.delay(0.15, function()
                if direct.clickLogAt >= t0 or humWS() > before + 0.5 then
                    direct.ok = direct.ok + 1
                else
                    screenTap(b)
                end
                if direct.tests >= 4 and direct.state == "untested" then
                    if direct.ok >= 3 then
                        direct.state = "works"
                        log(string.format("direct: calling the RUN handler works (%d/%d counted) - no screen taps from now on", direct.ok, direct.tests))
                    else
                        direct.state = "no"
                        log(string.format("direct: only %d/%d calls counted - back to screen taps", direct.ok, direct.tests))
                    end
                end
            end)
        end
    else
        screenTap(b)
    end
end

-- what your game sends: the field-event recorder from before + ClickLog for the direct check
local prevOnSend = hooks.onSend
hooks.onSend = function(nm, ...)
    if nm == "ClickLog" then
        direct.clickLogAt = os.clock()
        R.clicks = (R.clicks or 0) + 1
    end
    if nm == "NetSyncRelay" then
        local t = os.clock()
        if t - R.syncAt > 1 then
            R.syncStartAt = t                              -- a fresh stream = a race just started
            if hooks.onGun then pcall(hooks.onGun, "your race position started streaming") end
        end
        R.syncAt = t
    end
    if prevOnSend then prevOnSend(nm, ...) end
end

local releaseBoost              -- defined with the start boost further down
local function setAuto(on)
    if on == auto then return true end
    auto = on
    if on then
        R.state = "idle"
        R.phase, R.inHeat, R.autoOnAt = nil, false, os.clock()
        log(string.format("auto ON (start: %s, presses: %s, tap: %s)", cfg.startMode,
            cfg.adapt and "smart" or (cfg.rate .. "/s"), cfg.tapMode))
    else
        releaseBoost("auto off")
        log("auto OFF")
        task.delay(0.1, restoreTouch)
    end
    return true
end
setAutoRef = setAuto

-- ---- the gun: the race clock flips to "GO!" (seen the same frame it happens) ----
local clockLabel, clockVal, clockRunningAt = nil, nil, -10
local clockConn = nil
local goNow -- forward
local function isGoText(t)
    t = string.lower(t):gsub("<[^>]->", ""):gsub("%s", "")
    return t == "go" or t == "go!" or t == "go!!" or t == "go!!!"
end
local function readClock(now)
    if not (clockLabel and clockLabel.Parent) then
        clockLabel = nil
        if clockConn then clockConn:Disconnect() clockConn = nil end
        for _, d in ipairs(pg:GetDescendants()) do
            if d:IsA("TextLabel") and d.Name == "Time" and not d:FindFirstAncestor(GUI_NAME) then
                clockLabel = d
                break
            end
        end
        if clockLabel then
            clockConn = clockLabel:GetPropertyChangedSignal("Text"):Connect(function()
                if not alive then return end
                local t = clockLabel.Text
                if isGoText(t) then
                    R.goTextAt = os.clock()
                    if auto and R.state == "waiting" and goNow then goNow("GO! on the race clock") end
                    if hooks.onGun then pcall(hooks.onGun, "GO! on the race clock") end
                end
            end)
            conns[#conns + 1] = clockConn
        end
    end
    if not clockLabel then return nil end
    local digits = clockLabel.Text:gsub("[^%d%.]", "")
    local v = tonumber(digits)
    if v then
        if clockVal and v > clockVal + 0.001 and v - clockVal < 3 then clockRunningAt = now end
        clockVal = v
    end
    return v
end
local userTappedRunAt = -10
connect(UIS.InputBegan, function(input)
    if not (alive and auto) then return end
    local ty = input.UserInputType
    if ty == Enum.UserInputType.Touch or ty == Enum.UserInputType.MouseButton1 then
        local pos = input.Position
        if isOurVirtual(pos) then return end
        local b = buttonAt(pos)
        if b and runBtn and b == runBtn then userTappedRunAt = os.clock() end
    end
end)

-- START BOOST: "HOLD JUMP FOR A BETTER START" - hold the jump button in the blocks, let go on GO!
local function jumpButton()
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") and d.Name == "JumpButton" and visibleChain(d) then return d end
    end
    return nil
end
-- the "HOLD JUMP FOR A BETTER START" tip only shows when YOU are in the blocks for this heat
local function holdTipVisible()
    local t = R.tipLabel
    if not (t and t.Parent) then
        t = pg:FindFirstChild("HoldTip", true)
        if not (t and t:IsA("TextLabel")) then
            t = nil
            for _, d in ipairs(pg:GetDescendants()) do
                if d:IsA("TextLabel") and string.lower(d.Text):find("hold jump", 1, true) then t = d break end
            end
        end
        R.tipLabel = t
    end
    return t ~= nil and t.Text ~= "" and visibleChain(t)
end
releaseBoost = function(why)
    if R.boostHeld and VIM then
        if R.boostHeld.key then
            lastKeyAt = os.clock()
            pcall(VIM.SendKeyEvent, VIM, false, Enum.KeyCode.Space, false, game)
        else
            pcall(VIM.SendTouchEvent, VIM, 4120, 2, R.boostHeld.x, R.boostHeld.y)
        end
        if why then log(string.format("boost: let go of jump (%s) after holding %.2fs", why, os.clock() - R.boostHeld.t)) end
    end
    R.boostHeld = nil
end
-- is the jump hold actually reaching your character? (the jump button keeps Humanoid.Jump on while held)
local function checkBoostHold(now)
    local bh = R.boostHeld
    if not bh or bh.checked or now - bh.t < 0.3 then return end
    if now - (bh.lastCheck or 0) < 0.25 then return end
    bh.lastCheck = now
    local _, hum = charParts()
    local on = hum and hum.Jump
    bh.checks = (bh.checks or 0) + 1
    if on then
        bh.checked = true
        log("boost: hold registered (your character sees jump held)")
    elseif bh.checks >= 4 then
        bh.checked = true
        if not bh.key then
            pcall(VIM.SendTouchEvent, VIM, 4120, 2, bh.x, bh.y)
            lastKeyAt = os.clock()
            pcall(VIM.SendKeyEvent, VIM, true, Enum.KeyCode.Space, false, game)
            bh.key = true
            log("boost: touch hold isn't registering on your character - holding Space instead")
        else
            log("boost: neither the touch nor Space hold shows up on your character - can't confirm the hold")
        end
    end
end
local function holdBoost(now)
    if R.boostHeld or not VIM or now - (R.boostTried or -10) < 1 then return end
    R.boostTried = now
    local jb = jumpButton()
    if not jb then return end
    local x, y = btnCenter(jb)
    markVirtual(x, y)
    pcall(VIM.SendTouchEvent, VIM, 4120, 0, x, y)
    R.boostHeld = { x = x, y = y, t = now }
    log("boost: holding jump in the blocks (" .. (cfg.boost == "hold" and "keeps holding 0.5s past GO" or "lets go on GO") .. ")")
end
local activePhaseRef               -- set once the phase helper exists (field section)
local START = { phase = nil }
hooks.onGun = function(how)
    if START.phase == curPhase or not (curKind == "run" and activePhaseRef and activePhaseRef(curPhase)) then return end
    -- only races you're in: your blocks tip was up, you're holding jump, or your race position streams
    if not (R.inHeat or myJump.input or R.boostHeld or os.clock() - R.syncAt < 0.5) then return end
    START.phase = curPhase
    local g = os.clock()
    START.gun = g
    local jumpTxt
    if R.boostHeld then
        jumpTxt = string.format("auto holding jump for %.1fs (%s)", g - R.boostHeld.t, tostring(cfg.boost))
    elseif myJump.input and myJump.down then
        jumpTxt = string.format("you holding jump since %.2fs before", g - myJump.down)
    elseif myJump.down and myJump.up and g - myJump.up < 3 then
        jumpTxt = string.format("you let go %.2fs BEFORE the gun", g - myJump.up)
    else
        jumpTxt = "jump not held"
    end
    local okP, ping = pcall(function() return LP:GetNetworkPing() end)
    log(string.format("GUN (%s) | %s | ws %.0f | auto %s | ping %s", how, jumpTxt, humWS(), auto and R.state or "off",
        (okP and type(ping) == "number") and string.format("%.0fms", ping * 1000) or "?"))
    local w = {}
    local c0 = R.clicks or 0
    local c1 = c0
    task.delay(1, function() c1 = R.clicks or 0 end)
    for i, dt in ipairs({ 0.25, 0.5, 1, 2 }) do
        task.delay(dt, function()
            w[i] = humWS()
            if i == 4 then
                log(string.format("START (%s): ws after 0.25s %.0f | 0.5s %.0f | 1s %.0f | 2s %.0f   <- higher = better start | taps the game took in the 1st second: %d",
                    auto and string.format("auto %.0f taps/s", cfg.rate) or "your taps", w[1] or 0, w[2] or 0, w[3] or 0, w[4] or 0, c1 - c0))
                if auto and c1 - c0 < 5 then
                    log("  ^ the game barely took your taps for a second after GO! - it showed GO before your client was" ..
                        " racing (lag). that second is in your time and nothing on this side can win it back")
                end
            end
        end)
    end
end
hooks.onMyJumpUp = function(t)
    if START.gun and t - START.gun < 3 and t - START.gun > -0.05 then
        log(string.format("you let go of jump %.3fs after the gun", t - START.gun))
    end
end

local function endRace(why)
    if R.state ~= "running" then return end
    R.state = "done"
    R.doneAt = os.clock()
    log(string.format("race over (%s) | reaction %.3fs | top speed %.1f | %d presses | to top speed %s | clock '%s'",
        why, R.firstPressAt and (R.firstPressAt - R.goAt) or -1, R.topSpeed, R.presses,
        R.capAt and string.format("%.2fs", R.capAt - R.goAt) or "never", clockLabel and clockLabel.Text or "?"))
end
-- your game reports the finish (FinishReport: place-ish number, your time) - stop pressing right there
hooks.onFinish = function(a, b)
    if R.state == "running" then
        local now = os.clock()
        R.state = "done"
        R.doneAt = now
        log(string.format("FINISH: %s s (FinishReport %s, %s) | reaction %.3fs | top speed %.1f | %d presses | to top speed %s",
            type(b) == "number" and string.format("%.3f", b) or "?", tostring(a), tostring(b),
            R.firstPressAt and (R.firstPressAt - R.goAt) or -1, R.topSpeed, R.presses,
            R.capAt and string.format("%.2fs", R.capAt - R.goAt) or "never"))
    end
end

goNow = function(how, force)
    local now = os.clock()
    if R.state ~= "waiting" then return end
    if not force and not R.inHeat then
        R.state = "out"
        R.outAt = now
        log("GO (" .. how .. ") but you're not in this heat (no start blocks for you) - sitting it out")
        return
    end
    releaseBoost("GO")
    R.saving = false
    R.state = "running"
    R.startT = now
    R.goAt = now
    R.slowSince = nil
    R.topSpeed = 0
    R.capAt = nil
    R.firstPressAt = nil
    R.presses = 0
    if cfg.adapt then cfg.rate = cfg.burst end
    nextPress = now
    press(now)                     -- first press this very frame
    nextPress = now + 1 / clamp(cfg.rate, 2, 30)
    log("GO: " .. how)
    R.wsPeak, R.wsPeakAt = humWS(), now
    if hooks.onGun then pcall(hooks.onGun, how) end
end

-- ===================== field events (v7) =====================
-- pole vault (from your v6 log): VaultHUD.Canvas.RunUpBar = a run-up bar. "You" is your marker
-- sliding along it (~40 px/s), "Green" is the takeoff zone (14 px wide), "JUMP HERE" floats over it.
-- "PRESS JUMP TO VAULT!" shows just before the green. press jump with You inside Green, or it's
-- "TOO LATE!" -> VaultInput("takeoff", t, 0 ...). a good one was VaultInput(.., 0.894, ..).
-- javelin: "TAP WHEN IT'S IN THE GREEN" needle -> JavelinInput("aim", 0..1), run-up, throw.
-- long jump: "CLICK TO RUN FASTER", "JUMP!" at the board.
-- same idea everywhere: a marker moving along a bar with a green zone -> press as it hits the
-- middle of the green. it measures where the marker really was when the game took the press and
-- corrects its timing for the next attempt.
local NOT_RACE = { "result", "ceremony", "intermission", "lobby", "vote", "voting", "break", "podium", "award",
    "waiting", "loading", "next" }
local function activePhase(ph)
    local p = string.lower(ph or "")
    if p == "" or p == "?" then return true end
    for _, w in ipairs(NOT_RACE) do
        if p:find(w, 1, true) then return false end
    end
    return true
end
activePhaseRef = activePhase

local F = { phase = nil, qteDone = false, qteTries = 0, lastQteTap = -10, jumped = false,
    lastSend = nil, layoutLogged = {}, hist = {}, promptSeen = {}, runTaps = 0, runClicks = 0,
    runMode = 1, runCheckAt = 0, qte = nil, qteGaveUp = false, prompt = "", pending = nil,
    cal = {}, methodFor = {}, methodIdx = {}, doneBars = {}, thrown = false, runLog = 0, hudSeen = {}, aimOff = {}, runStart = nil, runBase = nil, markerV = 0 }
local LJ = { aim = 0.5, minAim = nil, best = nil, pending = nil }    -- long jump: aim = studs before the sign
local HJ = { delay = 0.1, pending = nil }   -- high jump: seconds after "JUMP!" to press (you get ~0.6s, then LATE)
local QTE_METHODS = { "RUN button", "jump button", "jump key", "screen centre" }
local RUN_MODES = { "screen 16/s", "direct", "screen 9/s long press" }
local clickCount = 0

-- ---- prompts ----
local promptLabels, promptScanAt = {}, -10
connect(pg.DescendantAdded, function(d)
    if d:IsA("TextLabel") then promptLabels[#promptLabels + 1] = d end
end)
local function refreshPromptLabels(now)
    if now - promptScanAt < 2 then return end
    promptScanAt = now
    promptLabels = {}
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") and not d:FindFirstAncestor(GUI_NAME)
            and not d:FindFirstAncestorWhichIsA("SurfaceGui") and not d:FindFirstAncestorWhichIsA("BillboardGui") then
            promptLabels[#promptLabels + 1] = d
        end
    end
end
local function readPrompts(now)
    refreshPromptLabels(now)
    local p = { runFaster = false, inGreen = false, jumpNow = false, pressJump = false, text = nil }
    for _, d in ipairs(promptLabels) do
        if d.Parent and d.Text ~= "" then
            local t = string.lower(d.Text)
            local compact = t:gsub("%s", "")
            local rf = t:find("run faster", 1, true) ~= nil
            local ig = t:find("in the green", 1, true) ~= nil
            local jn = compact == "jump!" or compact == "jump!!"
            local pj = t:find("press jump", 1, true) ~= nil or t:find("tap jump", 1, true) ~= nil
            if (rf or ig or jn or pj) and visibleChain(d) then
                p.runFaster = p.runFaster or rf
                p.inGreen = p.inGreen or ig
                p.jumpNow = p.jumpNow or jn
                p.pressJump = p.pressJump or pj
                p.text = d.Text
                if jn then p.jumpLabel = d end
            end
            -- the field HUD's instruction line, whatever it says
            local par = d.Parent
            if par and par.Name == "Canvas" and par.Parent and par.Parent.Name:find("HUD", 1, true)
                and F.hudSeen[d] ~= d.Text and visibleChain(d) then
                F.hudSeen[d] = d.Text
                log("hud: '" .. d.Text:gsub("\n", " ") .. "' (" .. par.Parent.Name .. ")")
                -- timing bar verdict -> move the aim point inside the green for next time
                local lb = F.lastBar
                if lb and os.clock() - lb.t < 1.5 then
                    local tl0 = string.lower(d.Text)
                    local o = F.aimOff[lb.key] or 0
                    if tl0:find("late", 1, true) and not tl0:find("too late", 1, true) then
                        F.aimOff[lb.key] = math.max(-0.45, o - 0.3)
                    elseif tl0:find("early", 1, true) and not tl0:find("too early", 1, true) then
                        F.aimOff[lb.key] = math.min(0.45, o + 0.3)
                    end
                    if F.aimOff[lb.key] ~= o then
                        F.lastBar = nil
                        log(string.format("timing: game said '%s' with the marker where we aimed -> next time aim %s of the green's middle",
                            d.Text, F.aimOff[lb.key] < 0 and string.format("%.0f%% before", -F.aimOff[lb.key] * 100)
                                or string.format("%.0f%% past", F.aimOff[lb.key] * 100)))
                    elseif tl0:find("perfect", 1, true) then
                        F.lastBar = nil
                        log("timing: PERFECT - keeping that aim")
                    end
                end
                -- high jump result -> adjust the press delay
                local pd = HJ.pending
                if pd and os.clock() - pd.t < 3 then
                    local tl = string.lower(d.Text)
                    if tl:find("early", 1, true) then
                        HJ.pending = nil
                        HJ.delay = pd.delay + 0.08
                        log(string.format("jump: EARLY -> next time %.2fs after JUMP!", HJ.delay))
                    elseif tl:find("late", 1, true) then
                        HJ.pending = nil
                        HJ.delay = math.max(0, pd.delay - 0.08)
                        log(string.format("jump: LATE -> next time %.2fs after JUMP!", HJ.delay))
                    elseif tl:find("perfect", 1, true) or tl:find("great", 1, true) or tl:find("good", 1, true)
                        or tl:find("clear", 1, true) then
                        HJ.pending = nil
                        log(string.format("jump: '%s' at %.2fs after JUMP! - keeping that", d.Text, pd.delay))
                    end
                end
            end
        end
    end
    return p
end

-- ---- GUI recorder: what appears / moves on screen during field events (skips the lobby wobble) ----
local GM_IGNORE = { "LobbyPassButtons", "Confetti", "TouchGui", "Timer", "CoinHud", "ScoresWindow", "Donate",
    "DailyQuest", "SideHud" }
local function gmIgnored(d)
    local full = d:GetFullName()
    for _, w in ipairs(GM_IGNORE) do
        if full:find(w, 1, true) then return true end
    end
    return false
end
local GM = { objs = {}, scanAt = -10, snap = {}, vis = {}, changes = {}, lastLog = 0, appearLog = 0, stepAt = -10,
    newCount = 0, newPhase = nil }
local function gmRefresh(now)
    if now - GM.scanAt < 1.5 then return end
    GM.scanAt = now
    GM.objs = {}
    for _, sg in ipairs(pg:GetChildren()) do
        if sg:IsA("ScreenGui") and sg.Enabled and sg.Name ~= GUI_NAME and sg.Name ~= "Confetti" and sg.Name ~= "TouchGui" then
            for _, d in ipairs(sg:GetDescendants()) do
                if d:IsA("GuiObject") and not gmIgnored(d) then
                    GM.objs[#GM.objs + 1] = d
                    if #GM.objs >= 1200 then break end
                end
            end
        end
    end
end
local function shortName(d)
    return (d:GetFullName():gsub("^Players%.[^%.]+%.PlayerGui%.", ""))
end
local function gmLogNew(kind, d)
    if GM.newPhase ~= curPhase then GM.newPhase, GM.newCount = curPhase, 0 end
    if GM.newCount >= 25 then return end
    GM.newCount = GM.newCount + 1
    local ap, as = d.AbsolutePosition, d.AbsoluteSize
    log(string.format("%s: %s [%s %.0fx%.0f @%.0f,%.0f]", kind, shortName(d), d.ClassName, as.X, as.Y, ap.X, ap.Y))
end
connect(pg.DescendantAdded, function(d)
    if alive and curKind == "field" and activePhase(curPhase) and d:IsA("GuiObject") and not d:FindFirstAncestor(GUI_NAME) then
        task.defer(function()
            if d.Parent and not gmIgnored(d) and visibleChain(d) and os.clock() - GM.appearLog > 0.05 then
                GM.appearLog = os.clock()
                gmLogNew("gui new", d)
            end
        end)
    end
end)
local function gmKey(d)
    local ap, as = d.AbsolutePosition, d.AbsoluteSize
    return math.floor(ap.X) .. "," .. math.floor(ap.Y) .. "," .. math.floor(as.X) .. "," .. math.floor(as.Y) .. "," .. math.floor(d.Rotation)
end
local function gmStep(now)
    if now - GM.stepAt < 0.05 then return end
    GM.stepAt = now
    gmRefresh(now)
    local active = activePhase(curPhase)
    for _, d in ipairs(GM.objs) do
        if d.Parent then
            local key = gmKey(d)
            local prev = GM.snap[d]
            if prev and prev ~= key then
                local c = GM.changes[d]
                if not c then c = { n = 0 } GM.changes[d] = c end
                c.n = c.n + 1
                c.last = now
            end
            GM.snap[d] = key
            local v = d.Visible
            if active and GM.vis[d] == false and v and visibleChain(d) and now - GM.appearLog > 0.05 then
                GM.appearLog = now
                gmLogNew("gui shows", d)
            end
            GM.vis[d] = v
        end
    end
    if now - GM.lastLog >= 1 then
        GM.lastLog = now
        local parts = {}
        if active then
            for d, c in pairs(GM.changes) do
                if c.n >= 3 and d.Parent and visibleChain(d) then
                    local ap, as = d.AbsolutePosition, d.AbsoluteSize
                    parts[#parts + 1] = string.format("%s[%.0fx%.0f @%.0f,%.0f]", shortName(d), as.X, as.Y, ap.X, ap.Y)
                    if #parts >= 6 then break end
                end
            end
        end
        if #parts > 0 then log("gui moving: " .. table.concat(parts, " | ")) end
        GM.changes = {}
    end
end
local function movingNow()
    local parts = {}
    for d, c in pairs(GM.changes) do
        if c.n >= 1 and d.Parent and visibleChain(d) then
            local ap, as = d.AbsolutePosition, d.AbsoluteSize
            parts[#parts + 1] = string.format("%s[%.0fx%.0f @%.0f,%.0f]", shortName(d), as.X, as.Y, ap.X, ap.Y)
            if #parts >= 5 then break end
        end
    end
    return #parts > 0 and table.concat(parts, " | ") or "nothing moving"
end

-- ---- timing bars: a marker moving along a bar with a green zone ----
-- 2 = named like a zone, 1 = just coloured green, 0 = no
local function greenness(c)
    local nm = string.lower(c.Name)
    if nm:find("green", 1, true) or nm:find("zone", 1, true) or nm:find("target", 1, true)
        or nm:find("perfect", 1, true) or nm:find("sweet", 1, true) or nm:find("good", 1, true) then return 2 end
    if nm:find("fill", 1, true) or nm:find("progress", 1, true) then return 0 end
    local col, trans = c.BackgroundColor3, c.BackgroundTransparency
    if (c:IsA("ImageLabel") or c:IsA("ImageButton")) and trans > 0.9 then col, trans = c.ImageColor3, c.ImageTransparency end
    return (col.G > 0.5 and col.R < 0.55 and col.B < 0.55 and trans < 0.9) and 1 or 0
end
local function axisOf(bar)
    local bs = bar.AbsoluteSize
    return (bs.X >= bs.Y) and "X" or "Y"
end
local function alongFrac(o, bar, axis)
    local os_, bs = o.AbsoluteSize, bar.AbsoluteSize
    return axis == "X" and os_.X / math.max(bs.X, 1) or os_.Y / math.max(bs.Y, 1)
end
local MARKER_WORDS = { "you", "needle", "marker", "cursor", "arrow", "pointer", "indicator", "player", "slider", "line" }
-- best marker + zone inside one bar
local function pickInBar(bar)
    if not (bar and bar:IsA("GuiObject")) then return nil end
    local axis = axisOf(bar)
    local zone, needle, best, zg = nil, nil, -1, 0
    for _, s in ipairs(bar:GetChildren()) do
        if s:IsA("GuiObject") and s.Visible then
            local g = greenness(s)
            local f = alongFrac(s, bar, axis)
            if g > zg and f > 0.01 and f < 0.8 then zone, zg = s, g end
        end
    end
    if not zone then return nil end
    for _, s in ipairs(bar:GetChildren()) do
        if s ~= zone and s:IsA("GuiObject") and s.Visible then
            local nm = string.lower(s.Name)
            local f = alongFrac(s, bar, axis)
            if f < 0.12 and not nm:find("fill", 1, true) and not nm:find("green", 1, true) then
                local score = 1 - f
                for _, w in ipairs(MARKER_WORDS) do
                    if nm == w or nm:find(w, 1, true) then score = score + 2 break end
                end
                if score > best then best, needle = score, s end
            end
        end
    end
    if not needle then return nil end
    return needle, zone, bar, axis
end
local knownBarAt, knownBar = -10, nil
local function barKey(bar, needle) return shortName(bar) .. "/" .. needle.Name end
local function findQTE(now)
    local q = F.qte
    if q and q.needle.Parent and q.zone.Parent and visibleChain(q.needle) and q.zone.Visible
        and not F.doneBars[barKey(q.bar, q.needle)] then
        return q.needle, q.zone, q.bar, q.axis
    end
    F.qte = nil
    -- the ones we know by name first (pole vault run-up bar)
    if now - knownBarAt > 0.4 then
        knownBarAt = now
        knownBar = pg:FindFirstChild("RunUpBar", true) or pg:FindFirstChild("AimBar", true)
    end
    local cands = {}
    if knownBar and knownBar.Parent and visibleChain(knownBar) then cands[#cands + 1] = knownBar end
    for d, c in pairs(GM.changes) do
        if c.n >= 1 and d.Parent and d.Visible and d.Parent:IsA("GuiObject") then cands[#cands + 1] = d.Parent end
    end
    for _, bar in ipairs(cands) do
        local needle, zone, b, axis = pickInBar(bar)
        if needle and visibleChain(needle) and not F.doneBars[barKey(b, needle)] and b.Name ~= "SkillBar" then
            F.qte = { needle = needle, zone = zone, bar = b, axis = axis }
            return needle, zone, b, axis
        end
    end
    return nil
end
local function center(o, axis)
    local p, s = o.AbsolutePosition, o.AbsoluteSize
    if axis == "X" then return p.X + s.X / 2 end
    return p.Y + s.Y / 2
end
local function span(o, axis)
    local p, s = o.AbsolutePosition, o.AbsoluteSize
    if axis == "X" then return p.X, p.X + s.X end
    return p.Y, p.Y + s.Y
end

local function jumpBtn()
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") and d.Name == "JumpButton" and visibleChain(d) then return d end
    end
    return nil
end
local function tapMethod(method)
    if method == "RUN button" then
        local b = findRunButton()
        if b then screenTap(b) return true end
    elseif method == "jump button" then
        local jb = jumpBtn()
        if jb then
            local x, y = btnCenter(jb)
            vtap(4105, x, y, 0.06)
            return true
        end
    elseif method == "jump key" then
        if VIM then
            pcall(VIM.SendKeyEvent, VIM, true, Enum.KeyCode.Space, false, game)
            task.delay(0.06, function() pcall(VIM.SendKeyEvent, VIM, false, Enum.KeyCode.Space, false, game) end)
            return true
        end
    elseif method == "screen centre" then
        local vp = workspace.CurrentCamera.ViewportSize
        vtap(4103, vp.X / 2, vp.Y / 2, 0.04)
        return true
    end
    return false
end
-- which button the prompt is asking for
local function methodOrder(barKey)
    local known = F.methodFor[barKey]
    local pr = string.lower(F.prompt or "")
    local first = known or ((pr:find("jump", 1, true) or barKey:find("RunUp", 1, true)) and "jump button" or "RUN button")
    local order = { first }
    for _, m in ipairs(QTE_METHODS) do
        if m ~= first then order[#order + 1] = m end
    end
    return order
end

-- what the game sends: where the marker really was at that moment (that's what it scored)
local prevOnSend2 = hooks.onSend
hooks.onSend = function(nm, ...)
    if nm == "ClickLog" then clickCount = clickCount + 1 end
    if FIELD_SEND[nm] then
        local args = { ... }
        F.lastSend = { nm = nm, kind = tostring(args[1]), t = os.clock() }
        local kind = string.lower(tostring(args[1]))
        if nm ~= "StartCheck" and kind ~= "aim" then F.thrown = true end   -- takeoff / throw / jump: run-up over
        local pd = F.pending
        if pd and pd.needle.Parent and os.clock() - pd.t < 0.6 then
            local x = center(pd.needle, pd.axis)
            local zl, zr = span(pd.zone, pd.axis)
            local c = pd.aimX or (zl + zr) / 2
            local off = x - c
            local v = pd.v ~= 0 and pd.v or 1
            local errT = off / v                              -- + = we were late, - = early
            local cal = F.cal[pd.key] or 0
            F.cal[pd.key] = math.max(-0.15, math.min(0.25, cal + errT * 0.8))
            F.methodFor[pd.key] = pd.method
            F.methodIdx[pd.key] = 0
            F.doneBars[pd.key] = true
            F.qte = nil
            F.pending = nil
            log(string.format("TIMING: %s took it | marker %.0f vs green %.0f-%.0f (centre %.0f) -> %+.0f px = %+.3fs %s | score arg %s | timing fix now %+.3fs",
                nm, x, zl, zr, c, off, errT, math.abs(off) <= (zr - zl) / 2 and "IN the green" or "missed the green",
                tostring(args[3]), F.cal[pd.key]))
        elseif curKind == "field" then
            log("  (on screen right then: " .. movingNow() .. ")")
        end
        if nm == "LongJumpInput" then
            local _, _, root = charParts()
            local pd = LJ.pending
            if root then
                local extra = ""
                if pd then
                    extra = string.format(" | %.2f studs before the sign", (pd.sign - root.Position):Dot(pd.dir))
                end
                log(string.format("  long jump sent at you=(%.1f, %.1f, %.1f)%s", root.Position.X, root.Position.Y, root.Position.Z, extra))
            end
        end
    end
    if hooks.onFinish and nm == "FinishReport" then pcall(hooks.onFinish, ...) end
    if prevOnSend2 then prevOnSend2(nm, ...) end
end

local function qteStep(now)
    local needle, zone, bar, axis = findQTE(now)
    if not needle then return false end
    local key = barKey(bar, needle)
    if not F.layoutLogged[key .. curPhase] then
        F.layoutLogged[key .. curPhase] = true
        local zl, zr = span(zone, axis)
        local bl, br = span(bar, axis)
        log(string.format("timing bar: %s | marker %s, green %s (%.0f-%.0f of %.0f-%.0f) | press with %s | timing fix %+.3fs",
            shortName(bar), needle.Name, zone.Name, zl, zr, bl, br, methodOrder(key)[1], F.cal[key] or 0))
    end
    local x = center(needle, axis)
    local h = F.hist
    h[#h + 1] = { t = now, x = x }
    while #h > 2 and now - h[1].t > 0.15 do table.remove(h, 1) end
    local v = (#h >= 2 and h[#h].t > h[1].t) and (h[#h].x - h[1].x) / (h[#h].t - h[1].t) or 0
    F.markerV = v
    if F.doneBars[key] or F.pending then return true end
    if F.qteTries >= 4 then
        if not F.qteGaveUp then F.qteGaveUp = true log("timing: 4 presses, none counted - leaving it to you this attempt") end
        return true
    end
    if math.abs(v) < 4 or #h < 3 then return true end              -- not moving yet
    local zl, zr = span(zone, axis)
    local w = zr - zl
    -- aim point: middle of the green, shifted by what the game said last time (LATE -> earlier)
    local c = (zl + zr) / 2 + (F.aimOff[key] or 0) * w * (v > 0 and 1 or -1)
    local tToC = (c - x) / v
    local lead = 0.02 + (F.cal[key] or 0)                          -- one frame + what we learned
    local passing = tToC <= lead and tToC > -(w * 0.4) / math.abs(v)
    if passing and now - F.lastQteTap > 0.45 then
        local order = methodOrder(key)
        local method = order[((F.methodIdx[key] or 0) % #order) + 1]
        F.lastQteTap = now
        F.qteTries = F.qteTries + 1
        F.pending = { needle = needle, zone = zone, axis = axis, v = v, t = now, key = key, method = method, aimX = c }
        F.lastBar = { key = key, t = now }
        tapMethod(method)
        log(string.format("timing: pressed (%s) | marker %.0f moving %.0f px/s | green %.0f-%.0f | aimed %.3fs ahead",
            method, x, v, zl, zr, lead))
        local sentBefore = F.lastSend and F.lastSend.t or -10
        task.delay(0.4, function()
            if F.pending and F.pending.t == now then
                F.pending = nil
                if not (F.lastSend and F.lastSend.t > sentBefore) then
                    F.methodFor[key] = nil
                    F.methodIdx[key] = (F.methodIdx[key] or 0) + 1
                    log("timing: " .. method .. " didn't register - next press tries " .. order[(F.methodIdx[key] % #order) + 1])
                end
            end
        end)
    end
    return true
end

-- run-up: tap RUN while it says RUN FASTER. counts as working if ClickLogs go out OR the marker speeds up
local function runUpStep(now)
    local mode = RUN_MODES[F.runMode]
    local rate = (mode == "screen 9/s long press") and 9 or cfg.fieldBurst
    local interval = 1 / rate
    if nextPress < now - interval then nextPress = now end
    local guard = 0
    while now >= nextPress and guard < 3 do
        guard = guard + 1
        local b = findRunButton()
        if b then
            if mode == "direct" and prepDirect(b) then
                callDirect(b)
            elseif mode == "screen 9/s long press" then
                local x, y = btnCenter(b)
                vtap(4104, x, y, 0.07)
            else
                screenTap(b)
            end
            F.runTaps = F.runTaps + 1
        end
        nextPress = nextPress + interval
    end
    if not F.runStart then
        F.runStart, F.runBase = now, math.abs(F.markerV)
    end
    if now - F.runCheckAt > 1 then
        local taps, clicks = F.runTaps, clickCount - F.runClicks
        local mv = math.abs(F.markerV)
        log(string.format("run-up: %s | %d taps, %d counted | marker %.0f px/s (was %.0f) | ws %.0f",
            mode, taps, clicks, mv, F.runBase or 0, humWS()))
        local speeding = F.runBase and F.runBase > 0 and mv > F.runBase * 1.15
        if taps >= 8 and clicks < taps * 0.3 and not speeding and now - F.runStart > 1.5 and not F.runSwitched then
            F.runSwitched = true
            F.runMode = F.runMode % #RUN_MODES + 1
            log("run-up: taps aren't doing anything - switching to " .. RUN_MODES[F.runMode])
        end
        F.runCheckAt = now
        F.runTaps, F.runClicks = 0, clickCount
    end
end

-- long jump (your v9 log): the "JUMP!" label is a sign in the world that shows up ~30 studs out.
-- v9 jumped the moment it appeared -> took off way short of the board -> FOUL. now it finds where
-- the sign actually is and jumps when you reach it, then learns from the result.
local ljStep
do
local function worldPosOf(gui)
    local lc = gui:FindFirstAncestorWhichIsA("LayerCollector")
    local ad = nil
    if lc and (lc:IsA("BillboardGui") or lc:IsA("SurfaceGui")) then ad = lc.Adornee or lc.Parent end
    if typeof(ad) ~= "Instance" then return nil end
    if ad:IsA("BasePart") then return ad.Position end
    if ad:IsA("Attachment") then return ad.WorldPosition end
    if ad:IsA("Model") then
        local ok, cf = pcall(ad.GetPivot, ad)
        if ok then return cf.Position end
    end
    return nil
end
local signCache, signAt = {}, -10
local function jumpSigns(now, label)
    if now - signAt > 3 then
        signAt = now
        signCache = {}
        local fs = workspace:FindFirstChild("FieldSigns")
        if fs then
            for _, d in ipairs(fs:GetDescendants()) do
                if d:IsA("TextLabel") and string.lower(d.Text):find("jump", 1, true) then
                    local pos = worldPosOf(d)
                    if pos then signCache[#signCache + 1] = pos end
                elseif d:IsA("BasePart") and string.lower(d.Name):find("jump", 1, true) then
                    signCache[#signCache + 1] = d.Position
                end
            end
        end
    end
    local out = { table.unpack(signCache) }
    if label then
        local pos = worldPosOf(label)
        if pos then table.insert(out, 1, pos) end
    end
    return out
end
ljStep = function(now, root, p)
    if F.jumped or F.thrown or not cfg.autoJump then return end
    local vel = root.AssemblyLinearVelocity
    local hv = Vector3.new(vel.X, 0, vel.Z)
    local spd = hv.Magnitude
    if spd < 8 then return end
    local dir = hv.Unit
    local best, bestAhead, bestLat = nil, math.huge, 0
    for _, pos in ipairs(jumpSigns(now, p.jumpLabel)) do
        local rel = pos - root.Position
        local ahead = rel:Dot(dir)
        local side = rel - dir * ahead
        local lat = Vector3.new(side.X, 0, side.Z).Magnitude
        if ahead > -3 and lat < 25 and ahead < bestAhead then best, bestAhead, bestLat = pos, ahead, lat end
    end
    if not best then
        if p.jumpNow and not F.ljNoSign then
            F.ljNoSign = true
            log("long jump: JUMP! is up but i can't place the sign in the world - not jumping blind (that's what fouled). your jump")
        end
        return
    end
    if not F.ljSignLogged then
        F.ljSignLogged = true
        log(string.format("long jump: JUMP sign %.1f studs ahead (%.1f to the side), you at %.0f studs/s | jumping %.1f before it",
            bestAhead, bestLat, spd, LJ.aim))
    end
    if bestAhead - spd * 0.03 <= LJ.aim then
        F.jumped = true
        LJ.pending = { aim = LJ.aim, ahead = bestAhead, sign = best, dir = dir, t = now }
        tapMethod("jump button")
        log(string.format("long jump: JUMP - %.2f studs before the sign at %.0f studs/s (aim %.1f)", bestAhead, spd, LJ.aim))
        -- the result shows on the top clock: "FOUL" or "6.01 M"
        local lbl = clockLabel
        if lbl then
            local before = lbl.Text
            local c
            c = lbl:GetPropertyChangedSignal("Text"):Connect(function()
                local t = lbl.Text
                if t == before then return end
                local dist = tonumber(t:match("([%d%.]+)%s*[Mm]"))
                local foul = string.lower(t):find("foul", 1, true) ~= nil
                if not (dist or foul) then return end
                c:Disconnect()
                local pd = LJ.pending
                LJ.pending = nil
                if foul then
                    LJ.minAim = math.max(LJ.minAim or -math.huge, (pd and pd.aim or LJ.aim) + 0.5)
                    LJ.aim = (pd and pd.aim or LJ.aim) + 1.5
                    log(string.format("long jump result: FOUL -> next time jump %.1f studs before the sign", LJ.aim))
                else
                    if not LJ.best or dist > LJ.best then LJ.best = dist end
                    local nxt = (pd and pd.aim or LJ.aim) - 0.5
                    if LJ.minAim then nxt = math.max(nxt, LJ.minAim) end
                    LJ.aim = nxt
                    log(string.format("long jump result: %.2f m (best %.2f) -> next time %.1f studs before the sign", dist, LJ.best, LJ.aim))
                end
            end)
            conns[#conns + 1] = c
            task.delay(25, function() pcall(function() c:Disconnect() end) end)
        end
    end
end
end

local function fieldStep(now, root, spd)
    if curPhase ~= F.phase then
        F.phase = curPhase
        F.qteDone, F.qteTries, F.jumped, F.hist, F.qte, F.qteGaveUp, F.pending = false, 0, false, {}, nil, false, nil
        F.doneBars, F.thrown, F.ljSignLogged, F.ljNoSign, F.hjPromptAt = {}, false, false, false, nil
        F.runStart, F.runBase, F.runSwitched = nil, nil, false
    end
    gmStep(now)
    if not activePhase(curPhase) then return end
    local p = readPrompts(now)
    if p.text then F.prompt = p.text end
    if p.text and not F.promptSeen[p.text .. curPhase] then
        F.promptSeen[p.text .. curPhase] = true
        log("field prompt: '" .. p.text .. "' (" .. curPhase .. ")")
    end
    local qte = qteStep(now)
    -- keep the run-up going until the takeoff / throw press has gone in
    if p.runFaster and not F.thrown and not F.pending then runUpStep(now) end
    -- long jump: jump at the JUMP sign, not when its label first shows up
    if not qte and string.lower(curEvent):find("long", 1, true) and root then ljStep(now, root, p) end
    -- high jump: "JUMP!" in the HUD means now (v10 only handled the long jump, so it never jumped -> LATE)
    if not qte and p.jumpNow and not F.jumped and cfg.autoJump and not string.lower(curEvent):find("long", 1, true) then
        F.hjPromptAt = F.hjPromptAt or now
        if now - F.hjPromptAt >= HJ.delay then
            F.jumped = true
            HJ.pending = { delay = HJ.delay, t = now }
            tapMethod("jump button")
            log(string.format("jump: pressed jump %.2fs after JUMP! (%s)", now - F.hjPromptAt, curEvent))
        end
    end
end

local scStep, staminaFrac        -- (start check + stamina live in their own block)
do
-- ===================== start skill check (v9) =====================
-- from your 400m log: the start boost is StartCheck.Canvas.SkillBar. press jump in the blocks and
-- HOLD: the Fill charges (~1 bar per second); LET GO at the right fill -> StartCheck("GREAT").
-- you let go at fill 0.93 = GREAT. a press made before the bar is live does nothing (that's why the
-- old 16s hold never counted), so it presses, checks the fill actually starts charging, and if not
-- lets go and presses again a bit later.
local GRADE_RANK = { GODLY = 7, PERFECT = 6, EXCELLENT = 5, GREAT = 4, GOOD = 3, OK = 2, OKAY = 2, EARLY = 1,
    LATE = 1, SLOW = 1, SHAKY = 1, BAD = 0, MISS = 0, FAIL = 0 }
local ZONE_PRIO = { GODLY = 1, PERFECT = 2, EXCELLENT = 3, GREAT = 4, GOOD = 5 }
local SC = { phase = nil, sent = false, tries = 0, lastTry = -10, pressAt = 0, startFrac = 0, hist = {},
    charging = false, released = false, layoutLogged = false,
    targets = { 0.93, 0.97, 0.99, 0.90, 0.86 }, ti = 1, results = {}, lock = nil, cal = 0, L = 0.012 }
local function skillBar()
    local sg = pg:FindFirstChild("StartCheck")
    local bar = sg and sg:FindFirstChild("SkillBar", true)
    if bar and bar:IsA("GuiObject") then return bar end
    return nil
end
local function gradeRank(g)
    g = string.upper(tostring(g or "")):gsub("[^%u]", "")
    return GRADE_RANK[g] or 1
end
local function scTarget(bar)
    if SC.zone and SC.zone.Parent then
        local axis = axisOf(bar)
        local zl, zr = span(SC.zone, axis)
        local bl, br = span(bar, axis)
        local w = math.max(br - bl, 1)
        -- top zone (GODLY, 0.98-1.00): the fill turns around at 1.0, so 0.98..1.02 all land in it.
        -- aim at the turn itself
        if (zr - bl) / w >= 0.995 then return 1.0 end
        return ((zl + zr) / 2 - bl) / w
    end
    return SC.lock or SC.targets[SC.ti]
end
local function scPress(now)
    local jb = jumpButton()
    if not (jb and VIM) then return end
    local x, y = btnCenter(jb)
    markVirtual(x, y)
    pcall(VIM.SendTouchEvent, VIM, 4120, 0, x, y)
    R.boostHeld = { x = x, y = y, t = now }
end
local function scLetGo()
    if R.boostHeld and VIM then
        markVirtual(R.boostHeld.x, R.boostHeld.y)
        pcall(VIM.SendTouchEvent, VIM, 4120, 2, R.boostHeld.x, R.boostHeld.y)
    end
    R.boostHeld = nil
end
scStep = function(now)
    if SC.phase ~= curPhase then
        SC.phase = curPhase
        SC.sent, SC.tries, SC.lastTry, SC.hist, SC.charging, SC.released, SC.layoutLogged =
            false, 0, -10, {}, false, false, false
        SC.zone = nil
    end
    if SC.sent or SC.released then return end
    if myJump.input then return end                           -- you're doing it yourself
    local bar = skillBar()
    if not (bar and visibleChain(bar)) then return end
    local fill = bar:FindFirstChild("Fill")
    if not (fill and fill:IsA("GuiObject")) then return end
    local axis = axisOf(bar)
    if not SC.layoutLogged then
        SC.layoutLogged = true
        local parts = {}
        for _, c in ipairs(bar:GetChildren()) do
            if c:IsA("GuiObject") then
                local f = alongFrac(c, bar, axis)
                local col = c.BackgroundColor3
                parts[#parts + 1] = string.format("%s(%.2f wide, rgb %d,%d,%d)", c.Name, f,
                    col.R * 255, col.G * 255, col.B * 255)
                local pr = ZONE_PRIO[string.upper(c.Name)]
                if pr and (not SC.zone or pr < ZONE_PRIO[string.upper(SC.zone.Name)]) then SC.zone = c end
                if pr then
                    local zl, zr = span(c, axis)
                    local bl, br = span(bar, axis)
                    local w = math.max(br - bl, 1)
                    parts[#parts] = parts[#parts] .. string.format(" [%.3f-%.3f]", (zl - bl) / w, (zr - bl) / w)
                end
            end
        end
        log("start check bar: " .. table.concat(parts, " | ") ..
            (SC.zone and (" -> aiming at zone " .. SC.zone.Name) or string.format(" -> no zone, aiming at fill %.2f", scTarget(bar))))
    end
    local frac = alongFrac(fill, bar, axis)
    local h = SC.hist
    h[#h + 1] = { t = now, f = frac }
    while #h > 2 and now - h[1].t > 0.15 do table.remove(h, 1) end
    local v = (#h >= 2 and h[#h].t > h[1].t) and (h[#h].f - h[1].f) / (h[#h].t - h[1].t) or 0
    if not R.boostHeld then
        if now - SC.lastTry > 1.0 then
            SC.lastTry = now
            SC.tries = SC.tries + 1
            SC.pressAt, SC.startFrac = now, frac
            scPress(now)
            if SC.tries == 1 then log(string.format("start check: pressing jump (fill %.2f)", frac)) end
        end
        return
    end
    if not SC.charging then
        if math.abs(frac - SC.startFrac) > 0.02 then
            SC.charging = true
            log(string.format("start check: charging (fill %.2f, try %d)", frac, SC.tries))
        elseif now - SC.pressAt > 0.45 then
            scLetGo()                                         -- bar wasn't live yet: nothing happens
            if SC.tries % 5 == 0 then log("start check: bar not live yet, still trying (" .. SC.tries .. " presses)") end
        end
        return
    end
    -- charging: let go so the fill stops right on the target
    local target = scTarget(bar)
    -- where the fill will be when the game sees the let-go if we let go now, vs one frame later.
    -- SC.L = how long the game takes to see it (measured every start: 9ms and 16ms so far)
    local lead = SC.L
    local dt = (#h >= 2) and math.clamp(h[#h].t - h[#h - 1].t, 1 / 240, 0.05) or (1 / 60)
    local function bounce(x) if x > 1 then return 2 - x elseif x < 0 then return -x end return x end
    local pNow, pNext = frac + v * SC.L, frac + v * (dt + SC.L)
    local dNow = math.abs(bounce(pNow) - target)
    local dNext = math.abs(bounce(pNext) - target)
    -- let go on the frame that lands closest (the next one would land further away)
    local hitting = math.abs(v) > 0.05 and dNow <= dNext and dNow < 0.08
    local full = frac >= 0.995 and math.abs(v) < 0.05
    if hitting or full then
        SC.released = true
        SC.relFrac, SC.relV, SC.relTarget, SC.relAt = frac, v, target, now
        scLetGo()
        log(string.format("start check: let go at fill %.3f (moving %.2f/s, target %.3f, aimed %.3fs ahead)%s",
            frac, v, target, lead, full and " - bar was full" or ""))
        task.delay(0.6, function()
            if SC.phase == curPhase and not SC.sent then log("start check: let go but no StartCheck went out") end
        end)
    end
end
-- the grade comes back in what your game sends: StartCheck("GREAT")
local prevOnSend3 = hooks.onSend
hooks.onSend = function(nm, ...)
    if nm == "StartCheck" then
        local grade = tostring((...))
        SC.sent = true
        local bar = skillBar()
        local fill = bar and bar:FindFirstChild("Fill")
        local fracNow = (bar and fill) and alongFrac(fill, bar, axisOf(bar)) or -1
        local mine = SC.released and os.clock() - (SC.relAt or 0) < 0.6
        if mine then
            local tgt = SC.relTarget
            if SC.relV and math.abs(SC.relV) > 0.05 and fracNow >= 0 and SC.relFrac then
                local seen = fracNow
                if SC.relV > 0 and fracNow < SC.relFrac then seen = 2 - fracNow end   -- it had turned at the top
                local Lobs = (seen - SC.relFrac) / SC.relV           -- how long the game took to see it
                if Lobs > 0 and Lobs < 0.06 then SC.L = SC.L * 0.5 + Lobs * 0.5 end
            end
            if not SC.zone then
                local key = string.format("%.2f", tgt)
                SC.results[key] = grade
                local r = gradeRank(grade)
                if r >= 7 then
                    SC.lock = tgt
                elseif not SC.lock then
                    -- best so far?
                    local bestT, bestR = nil, -1
                    for k, g in pairs(SC.results) do
                        if gradeRank(g) > bestR then bestR, bestT = gradeRank(g), tonumber(k) end
                    end
                    if SC.ti < #SC.targets then
                        SC.ti = SC.ti + 1                              -- try the next fill level
                    elseif bestT then
                        SC.lock = bestT
                    end
                end
            end
            log(string.format("START CHECK: %s | fill %.3f when the game took it (target %.3f) | game sees a let-go %.0fms later | next start aims at %.3f",
                grade, fracNow, tgt or -1, SC.L * 1000, bar and scTarget(bar) or -1))
        else
            log(string.format("START CHECK: %s (yours) | fill %.3f", grade, fracNow))
        end
    end
    if prevOnSend3 then prevOnSend3(nm, ...) end
end

-- ===================== stamina (400m and up) =====================
-- AthleteHUD.Canvas.Stamina. in your 400m you held top speed ~10s, then walkspeed crashed 63 -> 31
-- and came back, three times, each one sooner. "pace" eases the taps when it's nearly empty.
local stamBar, stamFill, stamAt = nil, nil, -10
staminaFrac = function(now)
    if now - stamAt > 2 or not (stamBar and stamBar.Parent and stamFill and stamFill.Parent) then
        stamAt = now
        stamBar, stamFill = nil, nil
        local hud = pg:FindFirstChild("AthleteHUD")
        local s = hud and hud:FindFirstChild("Stamina", true)
        if s and s:IsA("GuiObject") then
            local best, bestW = nil, -1
            for _, c in ipairs(s:GetDescendants()) do
                if c:IsA("GuiObject") then
                    local nm = string.lower(c.Name)
                    local w = (nm:find("fill", 1, true) or nm:find("bar", 1, true) or nm:find("inner", 1, true)) and 2 or 1
                    if w > bestW then best, bestW = c, w end
                end
            end
            stamBar, stamFill = s, best
        end
    end
    if not (stamBar and stamFill and visibleChain(stamBar)) then return nil end
    local bs = stamBar.AbsoluteSize.X
    if bs <= 0 then return nil end
    return math.clamp(stamFill.AbsoluteSize.X / bs, 0, 1)
end
hooks.staminaText = function()
    local f = staminaFrac(os.clock())
    return f and string.format(" | stamina %.0f%%", f * 100) or ""
end
end

-- every input you make during a field event, with what's moving on screen at that moment
hooks.onUserInput = function(label)
    if curKind == "field" then
        log(string.format("field input: %s | %s | %s", label, curPhase, movingNow()))
    end
end

local function isRacePhase(ph)
    return curKind == "run" and activePhase(ph)
end

local function stepAuto(now, root, spd)
    if not auto then return end
    if curKind == "field" and R.state == "running" and spd > 8 then curKind = "run" end
    if curKind == "field" then
        if R.fieldNoted ~= curEvent then
            R.fieldNoted = curEvent
            log("field event (" .. curEvent .. ")" .. (cfg.field and " - timing bar + run-up + jump on, recording what shows on screen" or " - assist off, still recording"))
        end
        R.state = "idle"
        if cfg.field then fieldStep(now, root, spd) end
        return
    end
    -- a new phase (HEAT 1 -> RESULTS -> HEAT 2 ...) resets everything; only race phases get armed
    if curPhase ~= R.phase then
        R.phase = curPhase
        if R.state == "running" and not (isRacePhase(curPhase) and now - R.syncAt < 1) then
            endRace("phase -> " .. curPhase)
        end
        if R.state ~= "running" then
            releaseBoost("new phase")
            R.state = "idle"
            R.inHeat = false
        end
    end
    if R.state ~= "running" and not isRacePhase(curPhase) then
        if R.state ~= "idle" then releaseBoost("not a race phase") R.state = "idle" end
        if now - (R.lastIdleLog or 0) > 10 then
            R.lastIdleLog = now
            log("between races (" .. curPhase .. ") - waiting for the next heat")
        end
        return
    end
    if R.state == "done" or R.state == "out" then
        -- out: GO went without you. if the game starts streaming your race position anyway, join late
        if R.state == "out" and now - R.syncAt < 0.3 and now - R.outAt < 5 and R.syncStartAt > R.outAt - 1 then
            R.state = "waiting"
            goNow("you ARE in it after all (race sync started) - late start", true)
        end
        return
    end
    if R.state == "idle" then
        R.state = "waiting"
        R.waitSince = now
        R.lastWaitLog = 0
        clockRunningAt = -10
        readClock(now)
        log(string.format("waiting for the gun | RUN button %s | race clock %s | event %s (%s)",
            findRunButton() and "found" or "NOT FOUND", clockLabel and ("'" .. clockLabel.Text .. "'") or "not found",
            curEvent, curKind))
        return
    end
    if R.state == "waiting" then
        -- are you in this heat? (your start-blocks tip is up)
        if now - R.tipAt > 0.25 then
            R.tipAt = now
            local tip = holdTipVisible()
            if tip and not R.inHeat then
                R.inHeat = true
                log("you're in this heat (" .. curPhase .. ") - in the blocks")
            end
        end
        if R.inHeat and cfg.boost ~= "off" then
            local ok, err = pcall(scStep, now)
            if not ok then log("start check error: " .. tostring(err)) end
        end
        -- the gun is the clock flipping to GO! (handled the instant it happens); these are backups
        if cfg.startMode == "now" then
            goNow("start mode NOW", true)
        elseif now - R.goTextAt < 0.6 then
            goNow("GO text")
        elseif now - R.syncAt < 0.3 and (R.syncStartAt > R.waitSince or now - R.autoOnAt < 2) then
            goNow("race already going (your race position is streaming)", true)
        elseif now - (R.lastWaitLog or 0) > 3 then
            R.lastWaitLog = now
            log(string.format("waiting: clock %s | you %.1f | ws %.0f", clockLabel and ("'" .. clockLabel.Text .. "'") or "none", spd, humWS()))
        end
        return
    end
    if R.state == "running" then
        -- stamina guard: every tap costs stamina, and at 0% you collapse (2s on the floor + a whole
        -- new acceleration). under 12% it drops to 3 taps/s until you're back over 30%
        local st = cfg.pace and staminaFrac(now) or nil
        if st then
            if not R.saving and st < 0.12 then
                R.saving = true
                log(string.format("pace: stamina %.0f%% - down to 3 taps/s so you don't collapse", st * 100))
            elseif R.saving and st > 0.30 then
                R.saving = false
                log(string.format("pace: stamina back to %.0f%%", st * 100))
            end
        end
        -- presses at the current rate
        local interval = 1 / clamp(R.saving and 3 or cfg.rate, 2, 30)
        if nextPress < now - interval then nextPress = now end
        local guard = 0
        while now >= nextPress and guard < 3 do
            guard = guard + 1
            press(now)
            nextPress = nextPress + interval
        end
        if spd > R.topSpeed then R.topSpeed = spd end
        local ws = humWS()
        if ws > AR.cap then AR.cap = ws end
        -- smart rate: flat out until you're at top speed, then the fewest presses that keep you there
        if cfg.adapt and now - AR.lastAdj > 0.25 then
            AR.lastAdj = now
            if ws > (R.wsPeak or 0) + 0.3 then R.wsPeak, R.wsPeakAt = ws, now end
            if not R.capAt then
                if ws > 40 and now - (R.wsPeakAt or now) > 0.6 then
                    R.capAt = now
                    AR.cap = R.wsPeak
                    log(string.format("top speed (ws %.1f) after %.2fs, %d presses", R.wsPeak, R.wsPeakAt - R.goAt, R.presses))
                end
            elseif ws < AR.cap - 1.5 then
                cfg.rate = math.min(cfg.maxRate, cfg.rate + 1)
            elseif ws >= AR.cap - 0.5 then
                cfg.rate = math.max(cfg.minRate, cfg.rate - 0.25)
            end
        end
        -- ends on your finish (FinishReport) or the phase changing. getting knocked over doesn't end it
        if now - R.startT > 240 then endRace("4 min safety stop") end
    end
end

-- a GO text anywhere else on screen (backup for the clock signal)
local function checkGoText(now)
    readClock(now)
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") and not d:FindFirstAncestor(GUI_NAME) then
            if isGoText(d.Text) and visibleChain(d) then
                if now - R.goTextAt > 3 then log("text GO seen (" .. d:GetFullName() .. ")") end
                R.goTextAt = now
                return
            end
        end
    end
end

-- ===================== loops =====================
local secSpeedSum, secSpeedN = 0, 0
connect(RunService.Heartbeat, function()
    if not alive then return end
    local now = os.clock()
    local _, _, root = charParts()
    local spd = root and flat(root.AssemblyLinearVelocity).Magnitude or 0
    secSpeedSum, secSpeedN = secSpeedSum + spd, secSpeedN + 1
    pollMeters(now)
    if root then
        local ok, err = pcall(stepAuto, now, root, spd)
        if not ok then log("auto error: " .. tostring(err)) end
    end
    if curKind == "field" and not (auto and cfg.field) then
        local ok, err = pcall(gmStep, now)
        if not ok then log("recorder error: " .. tostring(err)) end
    end
end)

local lastSec, lastText, lastEv, lastMeterScan, lastGo = os.clock(), 0, 0, 0, 0
connect(RunService.Heartbeat, function()
    if not alive then return end
    local now = os.clock()
    if now - lastEv > 0.3 then
        lastEv = now
        pcall(updateEvent)
    end
    if auto and R.state == "waiting" and now - lastGo > 0.1 then
        lastGo = now
        pcall(checkGoText, now)
    end
    if auto and R.state == "waiting" then
        pcall(readClock, now)
    elseif curKind == "run" and now - lastGo > 1 then
        lastGo = now
        pcall(readClock, now)                           -- keeps the gun watcher on with auto off too
    end
    if now - lastText > 0.5 then
        lastText = now
        pcall(scanTexts)
    end
    if now - lastMeterScan > 3 then
        lastMeterScan = now
        pcall(scanMeters)
    end
    if now - lastSec >= 1 then
        local spd = secSpeedN > 0 and secSpeedSum / secSpeedN or 0
        local inParts, remParts, mParts = {}, {}, {}
        for k, n in pairs(secInputs) do inParts[#inParts + 1] = k .. "x" .. n end
        for k, n in pairs(secRemotes) do remParts[#remParts + 1] = k .. "x" .. n end
        for k, v in pairs(secMeters) do
            mParts[#mParts + 1] = k .. "=" .. v
            if #mParts >= 6 then break end
        end
        if #inParts > 0 or #remParts > 0 or spd > 1 or #mParts > 0 or (auto and R.state ~= "idle") then
            local _, hum, _, cm = charParts()
            local ws = (hum and hum.WalkSpeed) or (cm and cm.BaseMoveSpeed) or 0
            log(string.format("1s | you: %s | sent: %s | speed %.1f | ws %.0f%s%s",
                #inParts > 0 and table.concat(inParts, " ") or "-",
                #remParts > 0 and table.concat(remParts, " ") or "-",
                spd, tonumber(ws) or 0,
                (auto and string.format(" | auto %s %.1f/s", R.state, cfg.rate) or "") ..
                    ((curKind == "run" and hooks.staminaText) and hooks.staminaText() or ""),
                #mParts > 0 and (" | meters: " .. table.concat(mParts, " ")) or ""))
            for k in pairs(secRemotes) do
                if remoteArgs[k] and not remoteArgs[k .. "#logged"] then
                    remoteArgs[k .. "#logged"] = true
                    log(string.format("  remote %s args: %s", k, remoteArgs[k]))
                end
            end
        end
        secInputs, secRemotes, secMeters = {}, {}, {}
        secSpeedSum, secSpeedN = 0, 0
        lastSec = now
    end
end)

-- ===================== ui =====================
local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
do
    local okH, hui = pcall(function() return gethui and gethui() end)
    local okP = okH and hui and pcall(function() gui.Parent = hui end)
    if not (okP and gui.Parent) then gui.Parent = pg end
end

local W, FULL_H = 236, 182
local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, W, 0, FULL_H)
frame.Position = UDim2.new(0, 12, 0, 8)
frame.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
panelRef = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 22)
title.BackgroundColor3 = Color3.fromRGB(35, 38, 52)
title.BorderSizePixel = 0
title.Text = "Auto Run " .. VERSION
title.TextColor3 = Color3.fromRGB(230, 230, 230)
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.Active = true
title.Parent = frame
Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)

do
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

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.new(0, 22, 0, 22)
minBtn.Position = UDim2.new(1, -22, 0, 0)
minBtn.BackgroundTransparency = 1
minBtn.Text = "-"
minBtn.TextColor3 = Color3.fromRGB(230, 230, 230)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 16
minBtn.ZIndex = 3
minBtn.Parent = frame

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 0, 44)
statusLbl.Position = UDim2.new(0, 8, 0, 25)
statusLbl.BackgroundTransparency = 1
statusLbl.TextColor3 = Color3.fromRGB(200, 205, 215)
statusLbl.Font = Enum.Font.Gotham
statusLbl.TextSize = 11
statusLbl.TextWrapped = true
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.TextYAlignment = Enum.TextYAlignment.Top
statusLbl.Text = "starting..."
statusLbl.Parent = frame

local buttons = {}
local function mkBtn(col, row, text, fn)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 70, 0, 22)
    b.Position = UDim2.new(0, 8 + (col - 1) * 74, 0, 74 + (row - 1) * 26)
    b.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = Color3.fromRGB(235, 235, 235)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.Parent = frame
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function() pcall(fn, b) end)
    buttons[#buttons + 1] = b
    return b
end
local function flash(b, text, back)
    b.Text = text
    task.delay(1.2, function() if b.Parent then b.Text = back end end)
end

local autoBtn = mkBtn(1, 1, "auto: off", function(b)
    setAuto(not auto)
end)
local startBtn = mkBtn(2, 1, "start: watch", function(b)
    cfg.startMode = (cfg.startMode == "watch") and "now" or "watch"
    b.Text = "start: " .. cfg.startMode
    log("start mode: " .. cfg.startMode .. (cfg.startMode == "now" and " (taps right away - practice / no-start events)" or ""))
end)
local rateBtn = mkBtn(3, 1, "rate: smart", function(b)
    if cfg.adapt then
        cfg.adapt = false
        cfg.rate = 10
    else
        cfg.rate = cfg.rate + 2
        if cfg.rate > 16 then cfg.adapt = true; cfg.rate = cfg.burst end
    end
    b.Text = cfg.adapt and "rate: smart" or string.format("rate: %d/s", cfg.rate)
end)
mkBtn(1, 2, "recon", function(b)
    recon()
    scanMeters()
    log("meters tracked: " .. nMeters)
    flash(b, copyLog() and "copied" or "saved", "recon")
end)
mkBtn(2, 2, "touch", function(b)
    restoreTouch()
    flash(b, "done", "touch")
end)
mkBtn(3, 2, "copy log", function(b)
    flash(b, copyLog() and "copied" or "saved", "copy log")
end)
local unload
mkBtn(1, 3, "unload", function() unload() end)
mkBtn(2, 3, "tap: auto", function(b)
    local order = { "auto", "direct", "screen" }
    local idx = table.find(order, cfg.tapMode) or 1
    cfg.tapMode = order[idx % #order + 1]
    b.Text = "tap: " .. cfg.tapMode
    log("tap mode: " .. cfg.tapMode .. (cfg.tapMode == "auto" and " (direct if it counts, else screen taps)" or ""))
end)
mkBtn(3, 3, "field: on", function(b)
    cfg.field = not cfg.field
    b.Text = "field: " .. (cfg.field and "on" or "off")
    log("field assist " .. (cfg.field and "on (aim, run-up, jump)" or "off (field events are all yours, still recorded)"))
end)
mkBtn(1, 4, "boost: auto", function(b)
    cfg.boost = cfg.boost == "off" and "auto" or "off"
    if cfg.boost == "off" then releaseBoost("boost off") end
    b.Text = "boost: " .. cfg.boost
    log("start check " .. (cfg.boost == "auto" and "auto (charges the start bar and lets go on target)" or "off - yours"))
end)
mkBtn(3, 4, "fps: 60", function(b)
    cfg.fps = (cfg.fps == 60 and 120) or (cfg.fps == 120 and 240) or 60
    local ok = setfpscap and pcall(setfpscap, cfg.fps)
    b.Text = "fps: " .. cfg.fps
    log("fps cap " .. cfg.fps .. (ok and "" or " (your executor has no setfpscap)") ..
        " - more frames = finer timing on the start bar and timing bars, if your phone can draw them")
end)
mkBtn(2, 4, "pace: on", function(b)
    cfg.pace = not cfg.pace
    if not cfg.pace then R.saving = false end
    b.Text = "pace: " .. (cfg.pace and "on" or "off")
    log("pace " .. (cfg.pace and "on (3 taps/s under 12% stamina so you don't collapse)" or "off"))
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    frame.Size = UDim2.new(0, W, 0, minimized and 22 or FULL_H)
    minBtn.Text = minimized and "+" or "-"
    statusLbl.Visible = not minimized
    for _, b in ipairs(buttons) do b.Visible = not minimized end
end)

local lastUI = 0
connect(RunService.Heartbeat, function()
    if not alive or minimized or os.clock() - lastUI < 0.25 then return end
    lastUI = os.clock()
    local _, _, root = charParts()
    local spd = root and flat(root.AssemblyLinearVelocity).Magnitude or 0
    local stateTxt
    if not auto then
        stateTxt = "auto off - watching you"
    elseif curKind == "field" then
        stateTxt = "field event - your turn (recording)"
    else
        stateTxt = ({ idle = "auto: between races", waiting = "auto: waiting for the start",
            running = "auto: RUNNING", done = "auto: finished", out = "auto: not your heat" })[R.state] or R.state
        if R.state == "waiting" then
            stateTxt = R.boostHeld and "auto: in the blocks, holding jump" or (R.inHeat and "auto: in the blocks" or "auto: waiting for the gun")
        end
    end
    statusLbl.Text = string.format("%s\nevent: %s %s (%s)\nspeed %.1f | %.1f/s | press: %s",
        stateTxt, curEvent, curPhase ~= "" and ("/ " .. curPhase) or "", curKind, spd, cfg.rate,
        (cfg.tapMode == "screen" or direct.state == "no") and "screen" or (direct.state == "works" and "direct" or "testing"))
    autoBtn.Text = auto and "auto: ON" or "auto: off"
    autoBtn.BackgroundColor3 = auto and Color3.fromRGB(40, 120, 70) or Color3.fromRGB(45, 50, 65)
    if cfg.adapt then rateBtn.Text = "rate: smart" end
end)

unload = function()
    if not alive then return end
    pcall(releaseBoost, "unload")
    alive = false
    auto = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    G.RTnFRun = nil
end
G.RTnFRun = { unload = unload }

log(string.format("loaded Auto Run %s | place %s | touch=%s | remote counter=%s", VERSION, tostring(game.PlaceId),
    tostring(touchDevice), tostring(hooked)))
task.delay(1, function()
    if alive then
        pcall(recon)
        pcall(scanMeters)
        log("meters tracked: " .. nMeters)
    end
end)

end, function(e)
    return tostring(e) .. "\n" .. tostring(debug.traceback())
end)
if not startOk then showStartError(startErr) end
