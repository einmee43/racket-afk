-- Racket Rivals: NOVA AFK (Monochrome Edition) - Auto 30-Min AFK Room Cycler
-- Loops: AFK Lobby (wait for 30:00 ¥400 Guarantee "COLLECTED") -> Return to Lobby -> Main Lobby -> Re-enter AFK Lobby
-- Place in /sdcard/Delta/Autoexecute/ so it persists seamlessly across Place teleports.

if game.GameId ~= 7883776681 then
    return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local MAIN_PLACE_ID = 80707338839740
local AFK_PLACE_ID = 82492382424045
local CFG_FILE = "racket_afk_cycle_cfg.json"

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.__RacketAfkCycleCleanup) == "function" then
    pcall(env.__RacketAfkCycleCleanup)
end

if not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end

local lp = Players.LocalPlayer
while not lp do
    task.wait(0.25)
    lp = Players.LocalPlayer
end

-- ==========================================
-- 1. PERSISTENT CONFIG ACROSS TELEPORTS
-- ==========================================
local cfg = {
    enabled = false,
    cycles = 0,
    totalYen = 0,
    leaveWaitSec = 1805, -- fallback if label fails: 30m 05s
    exitTrigger = "At COLLECTED (¥400)", -- or "Strict 30:05"
    contrast = "graphite", -- "pure" | "graphite" | "silver"
    artTone = "mono", -- "mono" | "orig"
    antiIdle = true,
    autoRejoin = true,
    whiteScreen = false,
    lockFps = false,
    fpsCap = 15,
    minimized = false,
}

local function loadConfig()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(CFG_FILE) then
        local ok, raw = pcall(readfile, CFG_FILE)
        if ok and type(raw) == "string" and raw ~= "" then
            local okJ, data = pcall(HttpService.JSONDecode, HttpService, raw)
            if okJ and type(data) == "table" then
                if type(data.enabled) == "boolean" then cfg.enabled = data.enabled end
                if type(data.cycles) == "number" then cfg.cycles = data.cycles end
                if type(data.totalYen) == "number" then cfg.totalYen = data.totalYen end
                if type(data.leaveWaitSec) == "number" then cfg.leaveWaitSec = data.leaveWaitSec end
                if type(data.exitTrigger) == "string" then cfg.exitTrigger = data.exitTrigger end
                if type(data.contrast) == "string" then cfg.contrast = data.contrast end
                if type(data.artTone) == "string" then cfg.artTone = data.artTone end
                if type(data.antiIdle) == "boolean" then cfg.antiIdle = data.antiIdle end
                if type(data.autoRejoin) == "boolean" then cfg.autoRejoin = data.autoRejoin end
                if type(data.whiteScreen) == "boolean" then cfg.whiteScreen = data.whiteScreen end
                if type(data.lockFps) == "boolean" then cfg.lockFps = data.lockFps end
                if type(data.fpsCap) == "number" then cfg.fpsCap = data.fpsCap end
                if type(data.minimized) == "boolean" then cfg.minimized = data.minimized end
            end
        end
    end
end

local function saveConfig()
    if type(writefile) == "function" then
        pcall(function()
            writefile(CFG_FILE, HttpService:JSONEncode(cfg))
        end)
    end
end

loadConfig()

local state = {
    alive = true,
    status = "Initializing...",
    timerText = "--:-- / 30:00",
    remText = "--:--",
    pct = 0,
    sessionYenText = "0",
    leavingNow = false,
    history = {},
}

local conns = {}
local function trackConn(c)
    table.insert(conns, c)
    return c
end

local function pushHistory(msg, tag)
    local t = os.date("%H:%M:%S")
    table.insert(state.history, 1, { time = t, msg = msg, tag = tag or "INFO" })
    if #state.history > 18 then
        table.remove(state.history)
    end
end

pushHistory(game.PlaceId == AFK_PLACE_ID and "Entered AFK Lobby" or "Loaded in Main Lobby", "SYS")

-- Anti-idle kick insurance
trackConn(lp.Idled:Connect(function()
    if not cfg.antiIdle then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

-- ==========================================
-- 2. SAFE INPUT HELPERS (VIM + TOUCH)
-- ==========================================
local function getScreenInset(guiObj)
    local sg = guiObj:FindFirstAncestorWhichIsA("ScreenGui")
    if sg and sg.IgnoreGuiInset then
        return Vector2.zero
    end
    local ok, inset = pcall(GuiService.GetGuiInset, GuiService)
    return (ok and inset) or Vector2.new(0, 58)
end

local function clickGuiButton(btn)
    if not btn or not btn.Parent then return false end
    local absPos = btn.AbsolutePosition
    local absSize = btn.AbsoluteSize
    if absSize.X <= 1 or absSize.Y <= 1 then return false end

    local inset = getScreenInset(btn)
    local cx = absPos.X + absSize.X * 0.5 + inset.X
    local cy = absPos.Y + absSize.Y * 0.5 + inset.Y

    pcall(function()
        VirtualInputManager:SendMouseMoveEvent(cx, cy, game)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
        task.wait(0.08)
        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
    end)
    return true
end

local function touchGuiButton(btn)
    if not btn or not btn.Parent then return false end
    local absPos = btn.AbsolutePosition
    local absSize = btn.AbsoluteSize
    if absSize.X <= 1 or absSize.Y <= 1 then return false end
    local inset = getScreenInset(btn)
    local cx = absPos.X + absSize.X * 0.5 + inset.X
    local cy = absPos.Y + absSize.Y * 0.5 + inset.Y
    pcall(function()
        VirtualInputManager:SendTouchEvent(77, 0, cx, cy)
        task.wait(0.08)
        VirtualInputManager:SendTouchEvent(77, 2, cx, cy)
    end)
    return true
end

local function pressButtonReliable(btn)
    clickGuiButton(btn)
    task.wait(0.15)
    if btn and btn.Parent then
        touchGuiButton(btn)
    end
end

-- ==========================================
-- 3. NOVA AFK MONOCHROME UI (ROBLOX LUAU)
-- ==========================================
local guiParent = pcall(function() return CoreGui:GetFullName() end) and CoreGui or lp:WaitForChild("PlayerGui")
for _, oldName in ipairs({ "RacketAfkCycleGui", "NovaAfkMonoGui" }) do
    local old = guiParent:FindFirstChild(oldName)
    if old then old:Destroy() end
end

local gui = Instance.new("ScreenGui")
gui.Name = "NovaAfkMonoGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = guiParent

-- White Screen AFK Overlay (sits under MainWindow & NovaLauncher so controls remain usable)
local whiteOverlay = Instance.new("Frame")
whiteOverlay.Name = "WhiteScreenOverlay"
whiteOverlay.Size = UDim2.fromScale(1, 1)
whiteOverlay.BackgroundColor3 = Color3.fromRGB(246, 246, 248)
whiteOverlay.BorderSizePixel = 0
whiteOverlay.Visible = false
whiteOverlay.ZIndex = 1
whiteOverlay.Parent = gui

local wsCenter = Instance.new("Frame")
wsCenter.Size = UDim2.fromOffset(290, 96)
wsCenter.Position = UDim2.fromScale(0.5, 0.5)
wsCenter.AnchorPoint = Vector2.new(0.5, 0.5)
wsCenter.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
wsCenter.BorderSizePixel = 0
wsCenter.ZIndex = 2
wsCenter.Parent = whiteOverlay
do
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 12)
    c.Parent = wsCenter
    local s = Instance.new("UIStroke")
    s.Color = Color3.fromRGB(20, 20, 24)
    s.Thickness = 1
    s.Transparency = 0.85
    s.Parent = wsCenter
end

local wsTitle = Instance.new("TextLabel")
wsTitle.Size = UDim2.new(1, -24, 0, 22)
wsTitle.Position = UDim2.fromOffset(12, 10)
wsTitle.BackgroundTransparency = 1
wsTitle.Text = "NOVA  •  WHITE SCREEN"
wsTitle.Font = Enum.Font.GothamBold
wsTitle.TextSize = 13
wsTitle.TextColor3 = Color3.fromRGB(16, 16, 20)
wsTitle.ZIndex = 3
wsTitle.Parent = wsCenter

local wsStatLbl = Instance.new("TextLabel")
wsStatLbl.Size = UDim2.new(1, -24, 0, 18)
wsStatLbl.Position = UDim2.fromOffset(12, 34)
wsStatLbl.BackgroundTransparency = 1
wsStatLbl.Text = "--:-- / 30:00  •  Remain --:--"
wsStatLbl.Font = Enum.Font.GothamSemibold
wsStatLbl.TextSize = 11
wsStatLbl.TextColor3 = Color3.fromRGB(72, 72, 82)
wsStatLbl.ZIndex = 3
wsStatLbl.Parent = wsCenter

local wsExitBtn = Instance.new("TextButton")
wsExitBtn.Size = UDim2.fromOffset(156, 24)
wsExitBtn.Position = UDim2.new(0.5, -78, 0, 60)
wsExitBtn.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
wsExitBtn.Text = "Turn Off White Screen"
wsExitBtn.Font = Enum.Font.GothamSemibold
wsExitBtn.TextSize = 10
wsExitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
wsExitBtn.ZIndex = 3
wsExitBtn.Parent = wsCenter
do
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 7)
    c.Parent = wsExitBtn
end

local PALETTES = {
    pure = {
        main = Color3.fromRGB(4, 4, 5),
        side = Color3.fromRGB(7, 7, 9),
        card = Color3.fromRGB(11, 11, 14),
        tile = Color3.fromRGB(17, 17, 21),
        border = Color3.fromRGB(62, 62, 70),
    },
    graphite = {
        main = Color3.fromRGB(11, 11, 14),
        side = Color3.fromRGB(15, 15, 19),
        card = Color3.fromRGB(20, 20, 25),
        tile = Color3.fromRGB(27, 27, 33),
        border = Color3.fromRGB(72, 72, 82),
    },
    silver = {
        main = Color3.fromRGB(22, 22, 27),
        side = Color3.fromRGB(27, 27, 33),
        card = Color3.fromRGB(34, 34, 41),
        tile = Color3.fromRGB(43, 43, 52),
        border = Color3.fromRGB(110, 110, 124),
    },
}

local function pal()
    return PALETTES[cfg.contrast] or PALETTES.graphite
end

local function addCorner(obj, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = obj
    return c
end

local function addStroke(obj, color, thickness, trans)
    local s = Instance.new("UIStroke")
    s.Color = color or Color3.fromRGB(255, 255, 255)
    s.Thickness = thickness or 1
    s.Transparency = trans or 0.82
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = obj
    return s
end

-- Root Container (530x304 auto-scaled cleanly for mobile & desktop)
local mainWin = Instance.new("Frame")
mainWin.Name = "MainWindow"
mainWin.Size = UDim2.fromOffset(530, 304)
mainWin.Position = UDim2.new(0.5, -265, 0.5, -152)
mainWin.BackgroundColor3 = pal().main
mainWin.BorderSizePixel = 0
mainWin.ClipsDescendants = true
mainWin.ZIndex = 10
mainWin.Visible = not cfg.minimized
mainWin.Parent = gui
addCorner(mainWin, 14)
local mainStroke = addStroke(mainWin, Color3.fromRGB(255, 255, 255), 1.2, 0.72)

local uiScale = Instance.new("UIScale")
uiScale.Parent = mainWin

local function updateUIScale()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(800, 450)
    -- With IgnoreGuiInset = true, vp.Y is full screen height; top bar is ~52px
    local topReserve = 56
    local botReserve = 10
    local s = math.min(1, math.min((vp.X - 28) / 530, (vp.Y - topReserve - botReserve) / 304))
    s = math.clamp(s, 0.56, 1)
    uiScale.Scale = s
    local winW = math.floor(530 * s)
    local winH = math.floor(304 * s)
    local topY = math.max(topReserve, math.floor((vp.Y + topReserve - botReserve - winH) * 0.5))
    mainWin.Position = UDim2.fromOffset(math.floor((vp.X - winW) * 0.5), topY)
end
updateUIScale()
if workspace.CurrentCamera then
    trackConn(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateUIScale))
end

-- Floating Gargantua Launcher / Toggle Button (always visible, draggable, tap to Open/Close UI)
local launcherBtn = Instance.new("Frame")
launcherBtn.Name = "NovaLauncher"
launcherBtn.Size = UDim2.fromOffset(56, 34)
launcherBtn.Position = UDim2.new(0, 14, 0, 62)
launcherBtn.BackgroundColor3 = Color3.fromRGB(4, 4, 6)
launcherBtn.BorderSizePixel = 0
launcherBtn.ZIndex = 30
launcherBtn.Parent = gui
addCorner(launcherBtn, 10)

local launcherImg = Instance.new("ImageLabel")
launcherImg.Size = UDim2.fromScale(1, 1)
launcherImg.BackgroundTransparency = 1
launcherImg.ScaleType = Enum.ScaleType.Crop
launcherImg.ZIndex = 31
launcherImg.Parent = launcherBtn
addCorner(launcherImg, 10)

local launcherRing = Instance.new("Frame")
launcherRing.Size = UDim2.fromScale(1, 1)
launcherRing.BackgroundTransparency = 1
launcherRing.ZIndex = 32
launcherRing.Parent = launcherBtn
addCorner(launcherRing, 10)
local launcherStroke = addStroke(launcherRing, Color3.fromRGB(255, 255, 255), 1.3, cfg.minimized and 0.65 or 0.28)

-- Draggable + Tap-to-Toggle detection on launcherBtn
local toggleUIVisible
do
    local dragging, dragStart, startPos
    trackConn(launcherBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = launcherBtn.Position
        end
    end))
    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            launcherBtn.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))
    trackConn(UserInputService.InputEnded:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            if (input.Position - dragStart).Magnitude < 10 and type(toggleUIVisible) == "function" then
                toggleUIVisible()
            end
        end
    end))
end

-- Dragging support (mouse + touch) for mainWin
local function makeDraggable(target, handle)
    local dragging, dragStart, startPos
    trackConn(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
        end
    end))
    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))
    trackConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

-- ==========================================
-- SIDEBAR (128px)
-- ==========================================
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 128, 1, 0)
sidebar.BackgroundColor3 = pal().side
sidebar.BorderSizePixel = 0
sidebar.Parent = mainWin

local sideSep = Instance.new("Frame")
sideSep.Size = UDim2.new(0, 1, 1, 0)
sideSep.Position = UDim2.new(1, -1, 0, 0)
sideSep.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
sideSep.BackgroundTransparency = 0.90
sideSep.BorderSizePixel = 0
sideSep.Parent = sidebar

makeDraggable(mainWin, sidebar)

-- Eclipse Black-Hole Logo Builder
local function buildEclipseArt(parent, centerPos, coreSize, ringW, ringH)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.fromOffset(ringW, ringW * 0.65)
    holder.Position = centerPos
    holder.AnchorPoint = Vector2.new(0.5, 0.5)
    holder.BackgroundTransparency = 1
    holder.Parent = parent

    local ringOuter = Instance.new("Frame")
    ringOuter.Size = UDim2.fromOffset(ringW, ringH)
    ringOuter.Position = UDim2.fromScale(0.5, 0.5)
    ringOuter.AnchorPoint = Vector2.new(0.5, 0.5)
    ringOuter.Rotation = -18
    ringOuter.BackgroundTransparency = 1
    ringOuter.Parent = holder
    addCorner(ringOuter, math.floor(ringH * 0.5))
    addStroke(ringOuter, Color3.fromRGB(244, 244, 245), 2, 0.25)

    local ringInner = Instance.new("Frame")
    ringInner.Size = UDim2.fromOffset(math.floor(ringW * 0.72), math.floor(ringH * 0.72))
    ringInner.Position = UDim2.fromScale(0.5, 0.5)
    ringInner.AnchorPoint = Vector2.new(0.5, 0.5)
    ringInner.Rotation = -18
    ringInner.BackgroundTransparency = 1
    ringInner.Parent = holder
    addCorner(ringInner, math.floor(ringH * 0.4))
    addStroke(ringInner, Color3.fromRGB(255, 255, 255), 1.2, 0.45)

    local core = Instance.new("Frame")
    core.Size = UDim2.fromOffset(coreSize, coreSize)
    core.Position = UDim2.fromScale(0.5, 0.5)
    core.AnchorPoint = Vector2.new(0.5, 0.5)
    core.BackgroundColor3 = Color3.fromRGB(4, 4, 6)
    core.Parent = holder
    addCorner(core, math.floor(coreSize * 0.5))
    addStroke(core, Color3.fromRGB(255, 255, 255), 1.8, 0.15)
    return holder
end

local customAssetFn = (type(getcustomasset) == "function" and getcustomasset)
    or (type(getsynasset) == "function" and getsynasset)

local b64DecodeFn = (type(crypt) == "table" and type(crypt.base64decode) == "function" and crypt.base64decode)
    or (type(base64) == "table" and type(base64.decode) == "function" and base64.decode)
    or (type(base64decode) == "function" and base64decode)

local function ensureEmbeddedPngAsset(fileName, b64Str)
    if type(customAssetFn) ~= "function" then return nil end
    if type(writefile) == "function" and type(b64DecodeFn) == "function" then
        if type(isfile) ~= "function" or not isfile(fileName) then
            local okDec, raw = pcall(b64DecodeFn, b64Str)
            if okDec and type(raw) == "string" and #raw > 8 then
                pcall(writefile, fileName, raw)
            end
        end
    end
    if type(isfile) == "function" and isfile(fileName) then
        local ok, uri = pcall(customAssetFn, fileName)
        if ok and type(uri) == "string" and uri ~= "" then
            return uri
        end
    end
    return nil
end

local EMBED_ICONS = {
    timer = "iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAAE60lEQVR42u2ZTWhcVRTH/2cyEzVaaVSMlqKUtkqhFRNNUlzUr3YlujGIK0MDXaoILgQrUcRuVLoQBQuGFlyIK3fiB4hgEappJTVi/UIxFZUkjWJLkmbm5+Y8OT7eTN+8vETRXBjuzJ17zz0f/3vuOedKa22t/b+blUkMMKdpGbTxvmFm/KsEADokmZkttTG/FGGsBMb/YsJ/3yBpo6QBSbWg+QlJU5ImzexcpGFm9VXFHWBBiwJuA54HJoFFWrcfgDHgPqAz0KusFvOV8P1u4F2Kt5PASKBXXVEIJeYG1kl6TtLDGdOmJH3tkJnzsapDaqOkbRlr3pH0iJl9tWKQSiAD9ALHXYPnvV8AXnOLXN6CRhUYAEaBn31t3fsZ4IGilsjLfD9wJrXxGLC9yfyLgPUpz5PM6XFBfk/R21eqEAnmgR3ALNDwzWYTjSUM+qfih/Ja4ChwGhhMDqp/qmFdX7DovPfDWUIX9jbAZcBE0NQs0O9zaqmDXfV+NBzWjzIcgAE1/94NHPO5i8BZ4Kb0muVA5+WA+b8xn4Vz7592YRvAwWYaDXt0A58EoU8Ana5AWw7ztwfN1IGhZsxnCJC0/a1wHfbaBEwH5/BkYSgFvH4QGDnSivkWAjxzoYMZ4DQcoDoDXO1wy7RCpYW/b0jql3SHpIakRUkHHJPt+uk88c6Sa/oNSaf8jrpC0rCHKh25BQgX3FCY97qZnfKgrVF6WOzxlJktSDoQBL/fldZoR4C6m/TeMHak0GFqrzV8j7ck/eaK7JW02cwaWR6pkoV918YWSZt8+EcPDdRMEyVawST9IelDH+6UtKsZv5UW8LneF0vSN2Y25/ApEr9X2rBexSF6IoxtbTq5hQC3hLGJAsFfFPSsC17NIUiy7mQY621m/Va3XGf4PlNAgJp7qyVJu4ENZjZvZuT069NNeMktQJS2SEzyi6+rStot6TiwH+j0kNwucMt2NOEltwAdKW3mPYhLztSrkl6U9J3/1SPpWUnjwIiZYWZ1t0iliQXbV2C41ofCTfp20cAKWO+B3WwqG3sP2AN0NbnJnwhzX8odYofwuQ9YcgJfABe3ew+k8uYbPXeYTwnyLTAYwpdEgWNhzqPtCGDeXwpMOYEGcHM6mW8jJI/x/86QRydJzKchYzNX1ukw59a2EBC0cNiZBxhdTpIRteu/H/RgDWCvjyVVijvd+g3gS8/srMg5uCdYYBq4Ksm4lpPhBZhuAXZm7Bsj4BfaTjGT8BW4xDVQT1mhJpWTZ2dgf1eAzjywrZADCQQfCtnYHLCjlHw1MB5yjy7gs+A8Di9rr0D8/WDSCaC7bCHCmUu0/ytwTYTccioSm92PJ2XDY0GIWtEzkYLRIad9zvuhsioT6YttPgixNWUta6PSkShnnRfF8GoEoQhQWm0ouR33+QYJRqeBvYn7C5CohjpR8qlmFLf2AOMpxRyKd0KZ1blEiJGMatrnLsiVOeh0OeNZReGDQQm2EsXdqgdrfZJekTSYmjIj6agnIxOSzoTAbEDSZkl3SbouxP4m6SdJj5nZmw4tynzFaXYmasBToUhbpC14zLNhRYq6Od8IeoDHvQ56Pifjk/4gsj3LI63KE5NjtBJr+X5rDjpU+j2Tik9M30v6WNJ4si79TLXqLYk2C4Ta1TKelWwFoFUJB5SM7I9/VONrba39x9qfoH5RIcDPMW4AAAAASUVORK5CYII=",
    history = "iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAAAz0lEQVR42u2VMQ4CIRBF/+x6BktLShtvYuMdPIyx8JrewPBtKDYmsgSDg/JfAwmQ/AwDDxBCCCGEH7a2geRcsq9ZQLNH9WGS9rM3QNLMjCSPAPYAIoDpS7mYxruZ3ZZ5Sis/p/FEf67LTK9MKzez66BLQm5x8+7hpP6/ANgCOHi1EIBzmsehv1E65ovFj1eMauKPbCsTe9m2MxNnbZujFxOH2oOeJh7Htr2bWLaVid1MKxN7mdbBxNWm7cXEoVWxW5pYpu3FxDKtEEII8bc8AevTvedOidxaAAAAAElFTkSuQmCC",
}

local function resolveGargantuaAsset()
    if type(customAssetFn) ~= "function" then return nil end
    local candidates = (cfg.artTone == "orig")
        and { "gargantua.png", "gargantua.jpg", "gargantua_bw.png", "gargantua_bw.jpg" }
        or { "gargantua_bw.png", "gargantua_bw.jpg", "gargantua.png", "gargantua.jpg" }
    for _, name in ipairs(candidates) do
        if type(isfile) == "function" and isfile(name) then
            local ok, uri = pcall(customAssetFn, name)
            if ok and type(uri) == "string" and uri ~= "" then
                return uri
            end
        end
    end
    return nil
end

local launcherFallbackArt = buildEclipseArt(launcherBtn, UDim2.fromScale(0.5, 0.5), 14, 40, 11)
launcherFallbackArt.ZIndex = 31

local sideLogoImg = Instance.new("ImageLabel")
sideLogoImg.Size = UDim2.fromOffset(72, 38)
sideLogoImg.Position = UDim2.fromOffset(64, 24)
sideLogoImg.AnchorPoint = Vector2.new(0.5, 0.5)
sideLogoImg.BackgroundColor3 = Color3.fromRGB(4, 4, 6)
sideLogoImg.ScaleType = Enum.ScaleType.Crop
sideLogoImg.BorderSizePixel = 0
sideLogoImg.Parent = sidebar
addCorner(sideLogoImg, 10)
addStroke(sideLogoImg, Color3.fromRGB(255, 255, 255), 1, 0.72)

local sideFallbackArt = buildEclipseArt(sidebar, UDim2.fromOffset(64, 24), 18, 52, 14)

local brandLbl = Instance.new("TextLabel")
brandLbl.Size = UDim2.new(1, -12, 0, 18)
brandLbl.Position = UDim2.fromOffset(6, 48)
brandLbl.BackgroundTransparency = 1
brandLbl.RichText = true
brandLbl.Text = '<b><i><font color="#FFFFFF">NOVA</font></i></b>'
brandLbl.Font = Enum.Font.GothamBold
brandLbl.TextSize = 15
brandLbl.Parent = sidebar

local subBrand = Instance.new("TextLabel")
subBrand.Size = UDim2.new(1, -12, 0, 12)
subBrand.Position = UDim2.fromOffset(6, 66)
subBrand.BackgroundTransparency = 1
subBrand.Text = "Left Ctrl • Toggle UI"
subBrand.Font = Enum.Font.Gotham
subBrand.TextSize = 9
subBrand.TextColor3 = Color3.fromRGB(130, 130, 142)
subBrand.Parent = sidebar

-- Sidebar Nav Buttons
local navHolder = Instance.new("Frame")
navHolder.Size = UDim2.new(1, -16, 0, 148)
navHolder.Position = UDim2.fromOffset(8, 88)
navHolder.BackgroundTransparency = 1
navHolder.Parent = sidebar

local navList = Instance.new("UIListLayout")
navList.Padding = UDim.new(0, 5)
navList.Parent = navHolder

local sideStatusCard = Instance.new("Frame")
sideStatusCard.Size = UDim2.new(1, -16, 0, 38)
sideStatusCard.Position = UDim2.new(0, 8, 1, -46)
sideStatusCard.BackgroundColor3 = pal().card
sideStatusCard.Parent = sidebar
addCorner(sideStatusCard, 9)
addStroke(sideStatusCard, Color3.fromRGB(255, 255, 255), 1, 0.88)

local sideDot = Instance.new("Frame")
sideDot.Size = UDim2.fromOffset(6, 6)
sideDot.Position = UDim2.fromOffset(10, 11)
sideDot.BackgroundColor3 = Color3.new(1, 1, 1)
sideDot.Parent = sideStatusCard
addCorner(sideDot, 3)

local sideStatusTitle = Instance.new("TextLabel")
sideStatusTitle.Size = UDim2.new(1, -24, 0, 14)
sideStatusTitle.Position = UDim2.fromOffset(20, 6)
sideStatusTitle.BackgroundTransparency = 1
sideStatusTitle.Text = "Online"
sideStatusTitle.Font = Enum.Font.GothamBold
sideStatusTitle.TextSize = 10
sideStatusTitle.TextColor3 = Color3.new(1, 1, 1)
sideStatusTitle.TextXAlignment = Enum.TextXAlignment.Left
sideStatusTitle.Parent = sideStatusCard

local sideStatusVer = Instance.new("TextLabel")
sideStatusVer.Size = UDim2.new(1, -24, 0, 12)
sideStatusVer.Position = UDim2.fromOffset(20, 20)
sideStatusVer.BackgroundTransparency = 1
sideStatusVer.Text = "v1.0.0 • Mono"
sideStatusVer.Font = Enum.Font.Gotham
sideStatusVer.TextSize = 9
sideStatusVer.TextColor3 = Color3.fromRGB(130, 130, 145)
sideStatusVer.TextXAlignment = Enum.TextXAlignment.Left
sideStatusVer.Parent = sideStatusCard

-- ==========================================
-- MAIN PANEL AREA (402px wide)
-- ==========================================
local mainArea = Instance.new("Frame")
mainArea.Size = UDim2.new(1, -128, 1, 0)
mainArea.Position = UDim2.fromOffset(128, 0)
mainArea.BackgroundTransparency = 1
mainArea.Parent = mainWin

-- Top Chrome Drag Bar
local topChrome = Instance.new("Frame")
topChrome.Size = UDim2.new(1, 0, 0, 24)
topChrome.BackgroundTransparency = 1
topChrome.Parent = mainArea
makeDraggable(mainWin, topChrome)

local slashRow = Instance.new("Frame")
slashRow.Size = UDim2.fromOffset(70, 10)
slashRow.Position = UDim2.fromOffset(14, 8)
slashRow.BackgroundTransparency = 1
slashRow.Parent = topChrome
for i = 0, 4 do
    local tick = Instance.new("Frame")
    tick.Size = UDim2.fromOffset(8, 3)
    tick.Position = UDim2.fromOffset(i * 11, 2)
    tick.Rotation = -25
    tick.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    tick.BackgroundTransparency = 0.65
    tick.BorderSizePixel = 0
    tick.Parent = slashRow
    addCorner(tick, 1)
end

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(22, 18)
minBtn.Position = UDim2.new(1, -52, 0, 4)
minBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
minBtn.Text = "—"
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 11
minBtn.TextColor3 = Color3.fromRGB(212, 212, 216)
minBtn.Parent = topChrome
addCorner(minBtn, 5)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(22, 18)
closeBtn.Position = UDim2.new(1, -26, 0, 4)
closeBtn.BackgroundColor3 = Color3.fromRGB(38, 38, 46)
closeBtn.Text = "X"
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 11
closeBtn.TextColor3 = Color3.fromRGB(244, 244, 245)
closeBtn.Parent = topChrome
addCorner(closeBtn, 5)

-- Header Row
local headerRow = Instance.new("Frame")
headerRow.Size = UDim2.new(1, -24, 0, 34)
headerRow.Position = UDim2.fromOffset(12, 24)
headerRow.BackgroundTransparency = 1
headerRow.Parent = mainArea

local headerBar = Instance.new("Frame")
headerBar.Size = UDim2.fromOffset(4, 28)
headerBar.Position = UDim2.fromOffset(0, 2)
headerBar.BackgroundColor3 = Color3.new(1, 1, 1)
headerBar.BorderSizePixel = 0
headerBar.Parent = headerRow
addCorner(headerBar, 2)

local pageTitleLbl = Instance.new("TextLabel")
pageTitleLbl.Size = UDim2.new(1, -16, 0, 18)
pageTitleLbl.Position = UDim2.fromOffset(10, 0)
pageTitleLbl.BackgroundTransparency = 1
pageTitleLbl.Text = "AFK Timer"
pageTitleLbl.Font = Enum.Font.GothamBold
pageTitleLbl.TextSize = 16
pageTitleLbl.TextColor3 = Color3.new(1, 1, 1)
pageTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
pageTitleLbl.Parent = headerRow

local pageSubLbl = Instance.new("TextLabel")
pageSubLbl.Size = UDim2.new(1, -16, 0, 12)
pageSubLbl.Position = UDim2.fromOffset(10, 18)
pageSubLbl.BackgroundTransparency = 1
pageSubLbl.Text = "30-minute AFK reward cycler & controls."
pageSubLbl.Font = Enum.Font.Gotham
pageSubLbl.TextSize = 10
pageSubLbl.TextColor3 = Color3.fromRGB(161, 161, 170)
pageSubLbl.TextXAlignment = Enum.TextXAlignment.Left
pageSubLbl.Parent = headerRow

-- Toast Banner inside mainArea
local toastFrame = Instance.new("Frame")
toastFrame.Size = UDim2.fromOffset(210, 24)
toastFrame.Position = UDim2.new(1, -222, 1, -30)
toastFrame.BackgroundColor3 = Color3.fromRGB(24, 24, 29)
toastFrame.Visible = false
toastFrame.ZIndex = 20
toastFrame.Parent = mainArea
addCorner(toastFrame, 8)
addStroke(toastFrame, Color3.fromRGB(255, 255, 255), 1, 0.55)

local toastLbl = Instance.new("TextLabel")
toastLbl.Size = UDim2.new(1, -16, 1, 0)
toastLbl.Position = UDim2.fromOffset(8, 0)
toastLbl.BackgroundTransparency = 1
toastLbl.Text = ""
toastLbl.Font = Enum.Font.GothamSemibold
toastLbl.TextSize = 10
toastLbl.TextColor3 = Color3.new(1, 1, 1)
toastLbl.ZIndex = 21
toastLbl.Parent = toastFrame

local toastVer = 0
local function showToast(msg)
    toastVer = toastVer + 1
    local myV = toastVer
    toastLbl.Text = msg
    toastFrame.Visible = true
    task.delay(2.0, function()
        if state.alive and toastVer == myV and toastFrame then
            toastFrame.Visible = false
        end
    end)
end

-- Content Container (for 4 tabs)
local contentRoot = Instance.new("Frame")
contentRoot.Size = UDim2.new(1, -24, 1, -66)
contentRoot.Position = UDim2.fromOffset(12, 60)
contentRoot.BackgroundTransparency = 1
contentRoot.Parent = mainArea

-- Helper: Monochrome Animated Switch
local switchRegistry = {}
local function createSwitch(parent, pos, initial, onToggle)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.fromOffset(38, 20)
    btn.Position = pos
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.Parent = parent
    addCorner(btn, 10)
    local st = addStroke(btn, Color3.fromRGB(255, 255, 255), 1, 0.72)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(14, 14)
    knob.BorderSizePixel = 0
    knob.Parent = btn
    addCorner(knob, 7)

    local isOn = initial == true
    local function setVisual(val, animate)
        isOn = val
        local bg = val and Color3.fromRGB(244, 244, 245) or Color3.fromRGB(44, 44, 52)
        local kb = val and Color3.fromRGB(10, 10, 12) or Color3.fromRGB(161, 161, 170)
        local kp = val and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)
        st.Transparency = val and 0.1 or 0.75
        if animate then
            TweenService:Create(btn, TweenInfo.new(0.16), { BackgroundColor3 = bg }):Play()
            TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Position = kp, BackgroundColor3 = kb }):Play()
        else
            btn.BackgroundColor3 = bg
            knob.Position = kp
            knob.BackgroundColor3 = kb
        end
    end
    setVisual(isOn, false)

    btn.MouseButton1Click:Connect(function()
        setVisual(not isOn, true)
        if onToggle then onToggle(isOn) end
    end)

    return {
        set = function(v) setVisual(v, true) end,
        get = function() return isOn end,
    }
end

-- Helper: Card Creator (tracked for Contrast presets)
local themedCards = {}
local themedTiles = {}
local function makeCard(parent, size, pos)
    local f = Instance.new("Frame")
    f.Size = size
    f.Position = pos
    f.BackgroundColor3 = pal().card
    f.BorderSizePixel = 0
    f.Parent = parent
    addCorner(f, 10)
    addStroke(f, Color3.fromRGB(255, 255, 255), 1, 0.86)
    table.insert(themedCards, f)
    return f
end

-- ==========================================
-- TABS SETUP
-- ==========================================
local tabPanels = {}
local navButtons = {}
local TAB_META = {
    timer = { "AFK Timer", "30-minute AFK reward cycler & controls." },
    history = { "History", "Session rolls, cycles & ¥400 guarantee log." },
}

local function switchTab(tabId)
    for id, panel in pairs(tabPanels) do
        panel.Visible = (id == tabId)
    end
    for id, info in pairs(navButtons) do
        local active = (id == tabId)
        info.bar.Visible = active
        info.btn.BackgroundColor3 = active and Color3.fromRGB(36, 36, 44) or pal().side
        info.btn.BackgroundTransparency = active and 0.15 or 1
        info.lbl.TextColor3 = active and Color3.new(1, 1, 1) or Color3.fromRGB(150, 150, 162)
        if info.icoImg then
            info.icoImg.ImageColor3 = active and Color3.new(1, 1, 1) or Color3.fromRGB(160, 160, 172)
        end
        if info.icoTxt then
            info.icoTxt.TextColor3 = active and Color3.new(1, 1, 1) or Color3.fromRGB(160, 160, 172)
        end
    end
    local meta = TAB_META[tabId]
    if meta then
        pageTitleLbl.Text = meta[1]
        pageSubLbl.Text = meta[2]
    end
end

local navItems = {
    { id = "timer", file = "nova_ico_timer.png", b64 = EMBED_ICONS.timer, fallback = "O", label = "AFK Timer" },
    { id = "history", file = "nova_ico_history.png", b64 = EMBED_ICONS.history, fallback = "=", label = "History" },
}

for _, item in ipairs(navItems) do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 32)
    b.Text = ""
    b.AutoButtonColor = false
    b.BorderSizePixel = 0
    b.Parent = navHolder
    addCorner(b, 8)

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 3, 0, 18)
    bar.Position = UDim2.new(0, -8, 0.5, -9)
    bar.BackgroundColor3 = Color3.new(1, 1, 1)
    bar.BorderSizePixel = 0
    bar.Parent = b
    addCorner(bar, 2)

    local iconUri = ensureEmbeddedPngAsset(item.file, item.b64)
    local icoImg, icoTxt
    if iconUri then
        icoImg = Instance.new("ImageLabel")
        icoImg.Size = UDim2.fromOffset(15, 15)
        icoImg.Position = UDim2.fromOffset(9, 8)
        icoImg.BackgroundTransparency = 1
        icoImg.Image = iconUri
        icoImg.ImageColor3 = Color3.fromRGB(220, 220, 228)
        icoImg.ScaleType = Enum.ScaleType.Fit
        icoImg.Parent = b
    else
        icoTxt = Instance.new("TextLabel")
        icoTxt.Size = UDim2.fromOffset(18, 18)
        icoTxt.Position = UDim2.fromOffset(8, 7)
        icoTxt.BackgroundTransparency = 1
        icoTxt.Text = item.fallback
        icoTxt.Font = Enum.Font.GothamBold
        icoTxt.TextSize = 12
        icoTxt.TextColor3 = Color3.fromRGB(220, 220, 228)
        icoTxt.Parent = b
    end

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -30, 1, 0)
    lbl.Position = UDim2.fromOffset(29, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = item.label
    lbl.Font = Enum.Font.GothamSemibold
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = b

    local panel = Instance.new("Frame")
    panel.Size = UDim2.fromScale(1, 1)
    panel.BackgroundTransparency = 1
    panel.Visible = false
    panel.Parent = contentRoot
    tabPanels[item.id] = panel

    navButtons[item.id] = { btn = b, bar = bar, lbl = lbl, icoImg = icoImg, icoTxt = icoTxt }
    b.MouseButton1Click:Connect(function()
        switchTab(item.id)
    end)
end

-- ==========================================
-- TAB 1: AFK TIMER (MAIN VIEW)
-- ==========================================
local tm = tabPanels.timer

-- Gargantua Hero + Progress Banner (62px)
local hero = makeCard(tm, UDim2.new(1, 0, 0, 62), UDim2.fromOffset(0, 0))
hero.ClipsDescendants = true

local heroBgImg = Instance.new("ImageLabel")
heroBgImg.Size = UDim2.new(0.76, 0, 1, 0)
heroBgImg.Position = UDim2.new(0.26, 0, 0, 0)
heroBgImg.BackgroundTransparency = 1
heroBgImg.ScaleType = Enum.ScaleType.Crop
heroBgImg.ImageTransparency = 0.08
heroBgImg.ZIndex = 1
heroBgImg.Parent = hero

local heroFade = Instance.new("Frame")
heroFade.Size = UDim2.fromScale(1, 1)
heroFade.BackgroundColor3 = Color3.fromRGB(10, 10, 13)
heroFade.BorderSizePixel = 0
heroFade.ZIndex = 2
heroFade.Parent = hero
local heroFadeGrad = Instance.new("UIGradient")
heroFadeGrad.Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 0),
    NumberSequenceKeypoint.new(0.38, 0.14),
    NumberSequenceKeypoint.new(0.70, 0.72),
    NumberSequenceKeypoint.new(1, 0.92),
})
heroFadeGrad.Parent = heroFade

local heroFallbackArt = buildEclipseArt(hero, UDim2.new(1, -68, 0.5, 0), 34, 118, 28)

local function refreshGargantuaArt()
    local uri = resolveGargantuaAsset()
    if uri then
        launcherImg.Image = uri
        launcherImg.Visible = true
        launcherFallbackArt.Visible = false
        sideLogoImg.Image = uri
        sideLogoImg.Visible = true
        sideFallbackArt.Visible = false
        heroBgImg.Image = uri
        heroBgImg.Visible = true
        heroFallbackArt.Visible = false
    else
        launcherImg.Visible = false
        launcherFallbackArt.Visible = true
        sideLogoImg.Visible = false
        sideFallbackArt.Visible = true
        heroBgImg.Visible = false
        heroFallbackArt.Visible = true
    end
end
refreshGargantuaArt()

local heroSub = Instance.new("TextLabel")
heroSub.Size = UDim2.new(1, -135, 0, 11)
heroSub.Position = UDim2.fromOffset(12, 5)
heroSub.BackgroundTransparency = 1
heroSub.Text = "¥400 Guarantee at 30:00"
heroSub.Font = Enum.Font.Gotham
heroSub.TextSize = 9
heroSub.TextColor3 = Color3.fromRGB(161, 161, 170)
heroSub.TextXAlignment = Enum.TextXAlignment.Left
heroSub.ZIndex = 3
heroSub.Parent = hero

local heroTitle = Instance.new("TextLabel")
heroTitle.Size = UDim2.new(1, -135, 0, 18)
heroTitle.Position = UDim2.fromOffset(12, 16)
heroTitle.BackgroundTransparency = 1
heroTitle.RichText = true
heroTitle.Text = '<b><i><font color="#FFFFFF">NOVA</font></i></b>'
heroTitle.Font = Enum.Font.GothamBold
heroTitle.TextSize = 16
heroTitle.TextXAlignment = Enum.TextXAlignment.Left
heroTitle.ZIndex = 3
heroTitle.Parent = hero

local stTimerSub = Instance.new("TextLabel")
stTimerSub.Size = UDim2.fromOffset(175, 13)
stTimerSub.Position = UDim2.fromOffset(12, 36)
stTimerSub.BackgroundTransparency = 1
stTimerSub.Text = "--:-- / 30:00  •  0%"
stTimerSub.Font = Enum.Font.GothamBold
stTimerSub.TextSize = 10
stTimerSub.TextColor3 = Color3.fromRGB(244, 244, 245)
stTimerSub.TextXAlignment = Enum.TextXAlignment.Left
stTimerSub.ZIndex = 3
stTimerSub.Parent = hero

local progBg = Instance.new("Frame")
progBg.Size = UDim2.fromOffset(175, 4)
progBg.Position = UDim2.fromOffset(12, 52)
progBg.BackgroundColor3 = Color3.fromRGB(45, 45, 54)
progBg.BorderSizePixel = 0
progBg.ZIndex = 3
progBg.Parent = hero
addCorner(progBg, 2)

local progFill = Instance.new("Frame")
progFill.Size = UDim2.fromScale(0, 1)
progFill.BackgroundColor3 = Color3.new(1, 1, 1)
progFill.BorderSizePixel = 0
progFill.ZIndex = 4
progFill.Parent = progBg
addCorner(progFill, 2)

-- 3 Big Stat Boxes (42px tall at y=67)
local function makeBigStat(xScale, wScale, label)
    local box = makeCard(tm, UDim2.new(wScale, -4, 0, 42), UDim2.new(xScale, 0, 0, 67))

    local kl = Instance.new("TextLabel")
    kl.Size = UDim2.new(1, -12, 0, 12)
    kl.Position = UDim2.fromOffset(8, 5)
    kl.BackgroundTransparency = 1
    kl.Text = label
    kl.Font = Enum.Font.Gotham
    kl.TextSize = 9
    kl.TextColor3 = Color3.fromRGB(161, 161, 170)
    kl.TextXAlignment = Enum.TextXAlignment.Left
    kl.Parent = box

    local vl = Instance.new("TextLabel")
    vl.Size = UDim2.new(1, -12, 0, 18)
    vl.Position = UDim2.fromOffset(8, 19)
    vl.BackgroundTransparency = 1
    vl.Text = "--"
    vl.Font = Enum.Font.GothamBold
    vl.TextSize = 13
    vl.TextColor3 = Color3.new(1, 1, 1)
    vl.TextXAlignment = Enum.TextXAlignment.Left
    vl.Parent = box
    return vl
end

local tileRemVal = makeBigStat(0, 0.333, "Remain")
local tileYenVal = makeBigStat(0.338, 0.333, "Session")
local tileCycVal = makeBigStat(0.676, 0.333, "Cycles / Total")

-- Controls Card (124px tall at y=114 -> 238px total)
local ctrlCard = makeCard(tm, UDim2.new(1, 0, 0, 124), UDim2.fromOffset(0, 114))

-- Row 1: Auto AFK Cycle (30m)
local r1Title = Instance.new("TextLabel")
r1Title.Size = UDim2.fromOffset(220, 13)
r1Title.Position = UDim2.fromOffset(12, 5)
r1Title.BackgroundTransparency = 1
r1Title.Text = "Auto AFK Cycle (30m)"
r1Title.Font = Enum.Font.GothamBold
r1Title.TextSize = 10
r1Title.TextColor3 = Color3.new(1, 1, 1)
r1Title.TextXAlignment = Enum.TextXAlignment.Left
r1Title.Parent = ctrlCard

local r1Sub = Instance.new("TextLabel")
r1Sub.Size = UDim2.fromOffset(250, 11)
r1Sub.Position = UDim2.fromOffset(12, 18)
r1Sub.BackgroundTransparency = 1
r1Sub.Text = "Leave at COLLECTED & walk back into AFK"
r1Sub.Font = Enum.Font.Gotham
r1Sub.TextSize = 9
r1Sub.TextColor3 = Color3.fromRGB(145, 145, 158)
r1Sub.TextXAlignment = Enum.TextXAlignment.Left
r1Sub.Parent = ctrlCard

local div1 = Instance.new("Frame")
div1.Size = UDim2.new(1, -24, 0, 1)
div1.Position = UDim2.fromOffset(12, 33)
div1.BackgroundColor3 = Color3.new(1, 1, 1)
div1.BackgroundTransparency = 0.90
div1.BorderSizePixel = 0
div1.Parent = ctrlCard

-- Row 2: Exit Trigger
local r2Title = Instance.new("TextLabel")
r2Title.Size = UDim2.fromOffset(160, 13)
r2Title.Position = UDim2.fromOffset(12, 37)
r2Title.BackgroundTransparency = 1
r2Title.Text = "Exit Trigger"
r2Title.Font = Enum.Font.GothamBold
r2Title.TextSize = 10
r2Title.TextColor3 = Color3.new(1, 1, 1)
r2Title.TextXAlignment = Enum.TextXAlignment.Left
r2Title.Parent = ctrlCard

local r2Sub = Instance.new("TextLabel")
r2Sub.Size = UDim2.fromOffset(160, 11)
r2Sub.Position = UDim2.fromOffset(12, 50)
r2Sub.BackgroundTransparency = 1
r2Sub.Text = "When to leave AFK room"
r2Sub.Font = Enum.Font.Gotham
r2Sub.TextSize = 9
r2Sub.TextColor3 = Color3.fromRGB(145, 145, 158)
r2Sub.TextXAlignment = Enum.TextXAlignment.Left
r2Sub.Parent = ctrlCard

local triggerBtn = Instance.new("TextButton")
triggerBtn.Size = UDim2.fromOffset(104, 20)
triggerBtn.Position = UDim2.new(1, -116, 0, 39)
triggerBtn.BackgroundColor3 = pal().tile
triggerBtn.Text = cfg.exitTrigger == "Strict 30:05" and "Strict 30:05" or "At COLLECTED"
triggerBtn.Font = Enum.Font.GothamSemibold
triggerBtn.TextSize = 9
triggerBtn.TextColor3 = Color3.fromRGB(244, 244, 245)
triggerBtn.Parent = ctrlCard
addCorner(triggerBtn, 6)
addStroke(triggerBtn, Color3.fromRGB(255, 255, 255), 1, 0.80)
table.insert(themedTiles, triggerBtn)

local div2 = Instance.new("Frame")
div2.Size = UDim2.new(1, -24, 0, 1)
div2.Position = UDim2.fromOffset(12, 64)
div2.BackgroundColor3 = Color3.new(1, 1, 1)
div2.BackgroundTransparency = 0.90
div2.BorderSizePixel = 0
div2.Parent = ctrlCard

-- Row 3: Anti-Idle (left) + Auto Rejoin (right)
local aiLbl = Instance.new("TextLabel")
aiLbl.Size = UDim2.fromOffset(115, 20)
aiLbl.Position = UDim2.fromOffset(12, 70)
aiLbl.BackgroundTransparency = 1
aiLbl.Text = "Anti-Idle Keepalive"
aiLbl.Font = Enum.Font.GothamSemibold
aiLbl.TextSize = 10
aiLbl.TextColor3 = Color3.new(1, 1, 1)
aiLbl.TextXAlignment = Enum.TextXAlignment.Left
aiLbl.Parent = ctrlCard

local antiIdleSwitch = createSwitch(ctrlCard, UDim2.fromOffset(132, 70), cfg.antiIdle, function(v)
    cfg.antiIdle = v
    saveConfig()
    showToast("Anti-Idle: " .. (v and "ON" or "OFF"))
end)

local arLbl = Instance.new("TextLabel")
arLbl.Size = UDim2.fromOffset(100, 20)
arLbl.Position = UDim2.new(0.5, 8, 0, 70)
arLbl.BackgroundTransparency = 1
arLbl.Text = "Auto Rejoin"
arLbl.Font = Enum.Font.GothamSemibold
arLbl.TextSize = 10
arLbl.TextColor3 = Color3.new(1, 1, 1)
arLbl.TextXAlignment = Enum.TextXAlignment.Left
arLbl.Parent = ctrlCard

local rejoinSwitch = createSwitch(ctrlCard, UDim2.new(1, -50, 0, 70), cfg.autoRejoin, function(v)
    cfg.autoRejoin = v
    saveConfig()
    showToast("Auto Rejoin: " .. (v and "ON" or "OFF"))
end)

local div3 = Instance.new("Frame")
div3.Size = UDim2.new(1, -24, 0, 1)
div3.Position = UDim2.fromOffset(12, 94)
div3.BackgroundColor3 = Color3.new(1, 1, 1)
div3.BackgroundTransparency = 0.90
div3.BorderSizePixel = 0
div3.Parent = ctrlCard

-- Row 4: White Screen (left) + Lock FPS (right)
local initialFpsCap = 60
if type(getfpscap) == "function" then
    local okCap, curCap = pcall(getfpscap)
    if okCap and type(curCap) == "number" and curCap > 0 then
        initialFpsCap = curCap
    end
end
local FPS_CHOICES = { 10, 15, 20, 30, 60 }

local function applyWhiteScreen(on)
    cfg.whiteScreen = (on == true)
    whiteOverlay.Visible = cfg.whiteScreen
    pcall(function()
        RunService:Set3dRenderingEnabled(not cfg.whiteScreen)
    end)
end

local function applyFpsLock()
    if type(setfpscap) ~= "function" then return false end
    local target = cfg.lockFps and (tonumber(cfg.fpsCap) or 15) or initialFpsCap
    return pcall(setfpscap, target)
end

local wsLbl = Instance.new("TextLabel")
wsLbl.Size = UDim2.fromOffset(115, 20)
wsLbl.Position = UDim2.fromOffset(12, 99)
wsLbl.BackgroundTransparency = 1
wsLbl.Text = "White Screen"
wsLbl.Font = Enum.Font.GothamSemibold
wsLbl.TextSize = 10
wsLbl.TextColor3 = Color3.new(1, 1, 1)
wsLbl.TextXAlignment = Enum.TextXAlignment.Left
wsLbl.Parent = ctrlCard

local whiteScreenSwitch
whiteScreenSwitch = createSwitch(ctrlCard, UDim2.fromOffset(132, 99), cfg.whiteScreen, function(v)
    applyWhiteScreen(v)
    saveConfig()
    showToast("White Screen: " .. (v and "ON (3D Off)" or "OFF"))
end)

wsExitBtn.MouseButton1Click:Connect(function()
    if whiteScreenSwitch then
        whiteScreenSwitch.set(false)
    end
    applyWhiteScreen(false)
    saveConfig()
    showToast("White Screen: OFF")
end)

local fpsLbl = Instance.new("TextLabel")
fpsLbl.Size = UDim2.fromOffset(58, 20)
fpsLbl.Position = UDim2.new(0.5, 8, 0, 99)
fpsLbl.BackgroundTransparency = 1
fpsLbl.Text = "Lock FPS"
fpsLbl.Font = Enum.Font.GothamSemibold
fpsLbl.TextSize = 10
fpsLbl.TextColor3 = Color3.new(1, 1, 1)
fpsLbl.TextXAlignment = Enum.TextXAlignment.Left
fpsLbl.Parent = ctrlCard

local fpsPickBtn = Instance.new("TextButton")
fpsPickBtn.Size = UDim2.fromOffset(38, 20)
fpsPickBtn.Position = UDim2.new(1, -94, 0, 99)
fpsPickBtn.BackgroundColor3 = pal().tile
fpsPickBtn.Text = tostring(cfg.fpsCap or 15) .. " FPS"
fpsPickBtn.Font = Enum.Font.GothamSemibold
fpsPickBtn.TextSize = 9
fpsPickBtn.TextColor3 = Color3.fromRGB(244, 244, 245)
fpsPickBtn.Parent = ctrlCard
addCorner(fpsPickBtn, 6)
addStroke(fpsPickBtn, Color3.fromRGB(255, 255, 255), 1, 0.80)
table.insert(themedTiles, fpsPickBtn)

fpsPickBtn.MouseButton1Click:Connect(function()
    local curIdx = 2
    for i, val in ipairs(FPS_CHOICES) do
        if val == cfg.fpsCap then
            curIdx = i
            break
        end
    end
    local nextVal = FPS_CHOICES[(curIdx % #FPS_CHOICES) + 1]
    cfg.fpsCap = nextVal
    fpsPickBtn.Text = tostring(nextVal) .. " FPS"
    if cfg.lockFps then
        applyFpsLock()
    end
    saveConfig()
    showToast("FPS Cap: " .. tostring(nextVal))
end)

local lockFpsSwitch = createSwitch(ctrlCard, UDim2.new(1, -50, 0, 99), cfg.lockFps, function(v)
    cfg.lockFps = v
    applyFpsLock()
    saveConfig()
    showToast("Lock FPS: " .. (v and (tostring(cfg.fpsCap) .. " FPS") or "OFF"))
end)

-- Apply persisted White Screen & Lock FPS on load
if cfg.whiteScreen then
    applyWhiteScreen(true)
end
if cfg.lockFps then
    applyFpsLock()
end

-- ==========================================
-- TAB 2: HISTORY
-- ==========================================
local hs = tabPanels.history
local hsCard = makeCard(hs, UDim2.new(1, 0, 0, 238), UDim2.fromOffset(0, 0))

local hsHead = Instance.new("TextLabel")
hsHead.Size = UDim2.new(1, -130, 0, 18)
hsHead.Position = UDim2.fromOffset(12, 8)
hsHead.BackgroundTransparency = 1
hsHead.Text = "AFK Reward & Cycle Log"
hsHead.Font = Enum.Font.GothamBold
hsHead.TextSize = 12
hsHead.TextColor3 = Color3.new(1, 1, 1)
hsHead.TextXAlignment = Enum.TextXAlignment.Left
hsHead.Parent = hsCard

local resetStatsBtn = Instance.new("TextButton")
resetStatsBtn.Size = UDim2.fromOffset(92, 20)
resetStatsBtn.Position = UDim2.new(1, -104, 0, 7)
resetStatsBtn.BackgroundColor3 = pal().tile
resetStatsBtn.Text = "Reset Stats"
resetStatsBtn.Font = Enum.Font.GothamSemibold
resetStatsBtn.TextSize = 9
resetStatsBtn.TextColor3 = Color3.fromRGB(244, 244, 245)
resetStatsBtn.Parent = hsCard
addCorner(resetStatsBtn, 6)
addStroke(resetStatsBtn, Color3.fromRGB(255, 255, 255), 1, 0.78)
table.insert(themedTiles, resetStatsBtn)

local hsScroll = Instance.new("ScrollingFrame")
hsScroll.Size = UDim2.new(1, -20, 1, -36)
hsScroll.Position = UDim2.fromOffset(10, 32)
hsScroll.BackgroundTransparency = 1
hsScroll.BorderSizePixel = 0
hsScroll.ScrollBarThickness = 3
hsScroll.ScrollBarImageColor3 = Color3.fromRGB(200, 200, 210)
hsScroll.CanvasSize = UDim2.fromOffset(0, 0)
hsScroll.Parent = hsCard

local hsLayout = Instance.new("UIListLayout")
hsLayout.Padding = UDim.new(0, 5)
hsLayout.Parent = hsScroll

local function renderHistory()
    for _, ch in ipairs(hsScroll:GetChildren()) do
        if ch:IsA("Frame") then ch:Destroy() end
    end
    for _, item in ipairs(state.history) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -6, 0, 26)
        row.BackgroundColor3 = pal().tile
        row.Parent = hsScroll
        addCorner(row, 6)
        addStroke(row, Color3.fromRGB(255, 255, 255), 1, 0.88)

        local l1 = Instance.new("TextLabel")
        l1.Size = UDim2.new(1, -64, 1, 0)
        l1.Position = UDim2.fromOffset(8, 0)
        l1.BackgroundTransparency = 1
        l1.Text = string.format("[%s] %s", item.tag, item.msg)
        l1.Font = Enum.Font.Gotham
        l1.TextSize = 9
        l1.TextColor3 = Color3.fromRGB(244, 244, 245)
        l1.TextXAlignment = Enum.TextXAlignment.Left
        l1.TextTruncate = Enum.TextTruncate.AtEnd
        l1.Parent = row

        local l2 = Instance.new("TextLabel")
        l2.Size = UDim2.fromOffset(52, 26)
        l2.Position = UDim2.new(1, -56, 0, 0)
        l2.BackgroundTransparency = 1
        l2.Text = item.time
        l2.Font = Enum.Font.Code
        l2.TextSize = 9
        l2.TextColor3 = Color3.fromRGB(161, 161, 170)
        l2.TextXAlignment = Enum.TextXAlignment.Right
        l2.Parent = row
    end
    hsScroll.CanvasSize = UDim2.fromOffset(0, #state.history * 31)
end

resetStatsBtn.MouseButton1Click:Connect(function()
    cfg.cycles = 0
    cfg.totalYen = 0
    saveConfig()
    pushHistory("Session stats reset", "CFG")
    renderHistory()
    showToast("Session stats cleared")
end)

-- ==========================================
-- WIRE ALL INTERACTIVE CALLBACKS
-- ==========================================
local function syncEnabledVisuals()
    sideStatusTitle.Text = cfg.enabled and "Online" or "Paused"
    sideDot.BackgroundTransparency = cfg.enabled and 0 or 0.6
end

local mainSwitch = createSwitch(ctrlCard, UDim2.new(1, -50, 0, 7), cfg.enabled, function(v)
    cfg.enabled = v
    saveConfig()
    syncEnabledVisuals()
    state.status = v and "Active!" or "Paused (OFF)"
    pushHistory(v and "Enabled 30m AFK Cycle" or "Paused 30m AFK Cycle", "CFG")
    renderHistory()
    showToast("Auto AFK Cycle: " .. (v and "ON" or "OFF"))
end)

local function toggleTriggerMode()
    if cfg.exitTrigger == "Strict 30:05" then
        cfg.exitTrigger = "At COLLECTED (¥400)"
        triggerBtn.Text = "At COLLECTED"
    else
        cfg.exitTrigger = "Strict 30:05"
        triggerBtn.Text = "Strict 30:05"
    end
    saveConfig()
    showToast("Trigger: " .. cfg.exitTrigger)
end
triggerBtn.MouseButton1Click:Connect(toggleTriggerMode)

local function setMinimized(val)
    cfg.minimized = val
    saveConfig()
    mainWin.Visible = not val
    launcherStroke.Transparency = val and 0.65 or 0.25
end

toggleUIVisible = function()
    setMinimized(mainWin.Visible)
end

minBtn.MouseButton1Click:Connect(function() setMinimized(true) end)

-- PC Keybind: Left Ctrl toggles UI open/close
trackConn(UserInputService.InputBegan:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.LeftControl and not UserInputService:GetFocusedTextBox() then
        toggleUIVisible()
    end
end))

syncEnabledVisuals()
switchTab("timer")
renderHistory()

-- ==========================================
-- 4. MAIN PLACE -> ENTER AFK LOBBY LOGIC
-- ==========================================
local function findTeleportAfkButton(pgui)
    local promptFolder = pgui:FindFirstChild("PROMPT")
    if not promptFolder then return nil end
    for _, child in ipairs(promptFolder:GetChildren()) do
        if child.Name:find("PromptDefault_") and (not child:IsA("GuiObject") or child.Visible) then
            local msg = child:FindFirstChild("MessageLabel", true)
            if msg and msg:IsA("TextLabel") and msg.Text:upper():find("AFK") then
                local holder = child:FindFirstChild("RightHolder", true)
                local tp = holder and holder:FindFirstChild("Teleport")
                if tp and tp:IsA("GuiButton") then
                    return tp, child
                end
            end
        end
    end
    return nil
end

local function closeErrorPromptIfAny(pgui)
    local promptFolder = pgui:FindFirstChild("PROMPT")
    if not promptFolder then return nil end
    for _, child in ipairs(promptFolder:GetChildren()) do
        if child.Name:find("PromptDefault_") then
            local titleLbl = child:FindFirstChild("TitleLabel", true)
            local msgLbl = child:FindFirstChild("MessageLabel", true)
            if titleLbl and titleLbl.Text:find("Oops") then
                local txt = msgLbl and msgLbl.Text or "Cannot join AFK"
                local okBtn = child:FindFirstChild("Back", true) or child:FindFirstChild("CloseButton", true)
                if okBtn and okBtn:IsA("GuiButton") then
                    pressButtonReliable(okBtn)
                end
                return txt
            end
        end
    end
    return nil
end

local POPUP_IGNORE_SCREENGUIS = {
    PROMPT = true,
    PAGES = true,
    INPUT_BUTTONS = true,
    HoopShotGui = true,
    ROBLUXPURCHASE = true,
    TouchGui = true,
    Chat = true,
    BubbleChat = true,
    Freecam = true,
    NovaAfkMonoGui = true,
}

local function isPopupFrameVisible(obj, pgui)
    local cur = obj
    while cur and cur ~= pgui do
        if cur:IsA("ScreenGui") then
            if not cur.Enabled then return false end
        elseif cur:IsA("GuiObject") then
            if not cur.Visible then return false end
        end
        cur = cur.Parent
    end
    return cur == pgui
end

local function isCloseButtonMatch(btn, pgui)
    if not btn:IsA("GuiButton") then return false end
    if btn.Name == "InputSinker" then return false end
    if btn.AbsoluteSize.X < 6 or btn.AbsoluteSize.Y < 6 then return false end
    if not isPopupFrameVisible(btn, pgui) then return false end
    local nm = btn.Name:lower()
    if nm:find("close") or nm:find("exit") or nm:find("dismiss") or nm:find("skip")
        or nm == "back" or nm == "cancel" or nm == "no" or nm == "nobutton" or nm == "later" then
        return true
    end
    local txt = ""
    if btn:IsA("TextButton") then
        txt = btn.Text or ""
    else
        for _, ch in ipairs(btn:GetChildren()) do
            if ch:IsA("TextLabel") and ch.Visible and ch.Text ~= "" then
                txt = ch.Text
                break
            end
        end
    end
    local upper = txt:gsub("%s+", ""):upper()
    return upper == "X" or upper == "×" or upper == "CLOSE" or upper == "SKIP"
        or upper == "CANCEL" or upper == "LATER" or upper == "NOTHANKS"
end

local function findPopupCloseButton(container, pgui)
    local fallback = nil
    for _, desc in ipairs(container:GetDescendants()) do
        if isCloseButtonMatch(desc, pgui) then
            local nm = desc.Name:lower()
            if nm:find("close") or nm:find("exit") then
                return desc
            end
            fallback = fallback or desc
        end
    end
    return fallback
end

local function dismissModalButton(btn, container, pgui)
    pressButtonReliable(btn)
    task.wait(0.18)
    if not container or not container.Parent or not isPopupFrameVisible(container, pgui) then
        return true
    end
    if type(getconnections) == "function" then
        local inset = getScreenInset()
        local cx = btn.AbsolutePosition.X + btn.AbsoluteSize.X * 0.5
        local cy = btn.AbsolutePosition.Y + btn.AbsoluteSize.Y * 0.5 + inset.Y
        local fakeInput = {
            UserInputType = Enum.UserInputType.MouseButton1,
            UserInputState = Enum.UserInputState.Begin,
            Position = Vector3.new(cx, cy, 0),
        }
        for _, sigName in ipairs({"InputBegan", "Activated", "MouseButton1Click", "MouseButton1Down"}) do
            local ok, list = pcall(getconnections, btn[sigName])
            if ok and list then
                for _, c in ipairs(list) do
                    if sigName == "InputBegan" then
                        pcall(function() c:Fire(fakeInput) end)
                    else
                        pcall(function() c:Fire() end)
                    end
                end
            end
        end
        task.wait(0.18)
    end
    if not container or not container.Parent or not isPopupFrameVisible(container, pgui) then
        return true
    end
    -- CoreGui / Roact modal fallback: select CloseButton, press Return, then clear selection
    pcall(function()
        GuiService.SelectedObject = btn
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
        task.wait(0.1)
    end)
    pcall(function() GuiService.SelectedObject = nil end)
    pcall(function() GuiService.SelectedCoreObject = nil end)
    task.wait(0.18)
    return (not container.Parent) or (not isPopupFrameVisible(container, pgui))
end

local function closeCoreBlockingPopups()
    local closed = 0
    local okCg, coreGui = pcall(function() return game:GetService("CoreGui") end)
    local rg = okCg and coreGui and coreGui:FindFirstChild("RobloxGui")
    if not rg or not rg.Enabled then return 0 end

    for _, ch in ipairs(rg:GetChildren()) do
        local nm = ch.Name:lower()
        if nm == "eventsinexperienceroot" or nm:find("experienceevent") or nm:find("eventmodal")
            or nm:find("inexperiencenotification") then
            local pr = ch:FindFirstChild("Prompt", true) or ch
            if pr and isPopupFrameVisible(pr, coreGui) then
                local closeBtn = findPopupCloseButton(pr, coreGui)
                if closeBtn then
                    local titleLbl = pr:FindFirstChild("TitleText", true)
                    local titleTxt = (titleLbl and titleLbl:IsA("TextLabel") and titleLbl.Text ~= "" and titleLbl.Text) or ch.Name
                    state.status = "Closing popup (" .. titleTxt .. ")..."
                    pushHistory("Closed popup: " .. titleTxt, "SYS")
                    renderHistory()
                    pcall(function()
                        GuiService.SelectedObject = closeBtn
                        task.wait(0.05)
                        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
                        task.wait(0.05)
                        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
                        task.wait(0.1)
                    end)
                    pcall(function() GuiService.SelectedObject = nil end)
                    pcall(function() GuiService.SelectedCoreObject = nil end)
                    task.wait(0.25)
                    if isPopupFrameVisible(pr, coreGui) then
                        dismissModalButton(closeBtn, pr, coreGui)
                    end
                    closed += 1
                end
            end
        end
    end
    return closed
end

local function closeBlockingPopups(pgui)
    if not pgui or game.PlaceId == AFK_PLACE_ID then return 0 end
    local totalClosed = 0
    for _ = 1, 4 do
        local closedThisPass = 0
        local promptFolder = pgui:FindFirstChild("PROMPT")
        if promptFolder then
            for _, child in ipairs(promptFolder:GetChildren()) do
                if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.X >= 120 and child.AbsoluteSize.Y >= 80 then
                    local skip = false
                    if child.Name:find("PromptAfkLeave_") then
                        skip = true
                    elseif child.Name:find("PromptDefault_") then
                        local msg = child:FindFirstChild("MessageLabel", true)
                        if msg and msg:IsA("TextLabel") and msg.Text:upper():find("AFK") then
                            skip = true
                        end
                    end
                    if not skip then
                        local closeBtn = findPopupCloseButton(child, pgui)
                        if closeBtn then
                            state.status = "Closing popup (" .. child.Name .. ")..."
                            pushHistory("Closed popup: " .. child.Name, "SYS")
                            renderHistory()
                            dismissModalButton(closeBtn, child, pgui)
                            closedThisPass += 1
                            totalClosed += 1
                        end
                    end
                end
            end
        end

        local pages = pgui:FindFirstChild("PAGES")
        if pages then
            for _, child in ipairs(pages:GetChildren()) do
                if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.X >= 180 and child.AbsoluteSize.Y >= 120 then
                    local closeBtn = findPopupCloseButton(child, pgui)
                    if closeBtn then
                        state.status = "Closing page (" .. child.Name .. ")..."
                        pushHistory("Closed popup: " .. child.Name, "SYS")
                        renderHistory()
                        dismissModalButton(closeBtn, child, pgui)
                        closedThisPass += 1
                        totalClosed += 1
                    end
                end
            end
        end

        for _, sg in ipairs(pgui:GetChildren()) do
            if sg:IsA("ScreenGui") and sg.Enabled and not POPUP_IGNORE_SCREENGUIS[sg.Name] then
                for _, child in ipairs(sg:GetChildren()) do
                    if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.X >= 180 and child.AbsoluteSize.Y >= 120 then
                        local nm = (sg.Name .. "_" .. child.Name):lower()
                        if nm:find("popup") or nm:find("modal") or nm:find("event") or nm:find("news")
                            or nm:find("update") or nm:find("daily") or nm:find("reward") or nm:find("shop")
                            or nm:find("offer") or nm:find("bundle") or nm:find("notice") or nm:find("announce") then
                            local closeBtn = findPopupCloseButton(child, pgui)
                            if closeBtn then
                                state.status = "Closing popup (" .. sg.Name .. ")..."
                                pushHistory("Closed popup: " .. sg.Name .. "." .. child.Name, "SYS")
                                renderHistory()
                                dismissModalButton(closeBtn, child, pgui)
                                closedThisPass += 1
                                totalClosed += 1
                            end
                        end
                    end
                end
            end
        end

        local coreClosed = closeCoreBlockingPopups()
        closedThisPass += coreClosed
        totalClosed += coreClosed

        if closedThisPass == 0 then
            break
        end
        task.wait(0.25)
    end
    return totalClosed
end

local function findAfkSafeStandPos(lobby, interactPart)
    local pPos = interactPart.Position
    local bestOtherPos, bestScore = nil, -1
    if lobby then
        for _, desc in ipairs(lobby:GetDescendants()) do
            if desc:IsA("ProximityPrompt") and not desc:IsDescendantOf(interactPart.Parent) then
                local holder = desc.Parent
                if holder and holder:IsA("BasePart") then
                    local d = (Vector3.new(holder.Position.X - pPos.X, 0, holder.Position.Z - pPos.Z)).Magnitude
                    if d > 1 and d <= 45 then
                        local txt = (tostring(desc.ObjectText) .. " " .. tostring(desc.ActionText)):lower()
                        local score = (txt:find("like") or txt:find("claim")) and 1000 or (100 - d)
                        if score > bestScore then
                            bestScore = score
                            bestOtherPos = holder.Position
                        end
                    end
                end
            end
        end
    end
    if bestOtherPos then
        local away = Vector3.new(pPos.X - bestOtherPos.X, 0, pPos.Z - bestOtherPos.Z)
        if away.Magnitude > 0.25 then
            return pPos + away.Unit * 4.0
        end
    end
    return pPos + Vector3.new(4.0, 0, 0)
end

local function flatDist(a, b)
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function walkToPosition(hrp, hum, goalPos, stopRadius)
    local reach = stopRadius or 3.5
    local path = PathfindingService:CreatePath({
        AgentRadius = 2.2,
        AgentHeight = 5.0,
        AgentCanJump = true,
        WaypointSpacing = 6,
    })

    local ok = pcall(function()
        path:ComputeAsync(hrp.Position, goalPos)
    end)

    local waypoints = {}
    if ok and path.Status == Enum.PathStatus.Success then
        waypoints = path:GetWaypoints()
    else
        -- Direct MoveTo fallback if navmesh is missing/blocked
        waypoints = { { Position = goalPos, Action = Enum.PathWaypointAction.Walk } }
    end

    for _, wp in ipairs(waypoints) do
        if not state.alive or not cfg.enabled or game.PlaceId == AFK_PLACE_ID then
            return false
        end
        if not (hrp and hrp.Parent and hum and hum.Parent) then
            return false
        end

        if flatDist(hrp.Position, goalPos) <= reach then
            return true
        end

        if wp.Action == Enum.PathWaypointAction.Jump then
            hum.Jump = true
        end

        hum:MoveTo(wp.Position)
        local wpStart = os.clock()
        local lastPos = hrp.Position
        local lastProgressAt = wpStart

        while state.alive and cfg.enabled and hrp.Parent and hum.Parent do
            if flatDist(hrp.Position, goalPos) <= reach then
                return true
            end
            if flatDist(hrp.Position, wp.Position) <= 3.0 then
                break
            end

            -- Jump automatically if stuck on a curb/fence
            if (hrp.Position - lastPos).Magnitude > 0.6 then
                lastPos = hrp.Position
                lastProgressAt = os.clock()
            elseif (os.clock() - lastProgressAt) >= 0.75 then
                hum.Jump = true
                hum:MoveTo(wp.Position)
                lastProgressAt = os.clock()
            end

            if (os.clock() - wpStart) >= 5.0 then
                break
            end
            task.wait(0.1)
        end
    end

    return hrp.Parent ~= nil and flatDist(hrp.Position, goalPos) <= (reach + 2.5)
end

local function runMainLobbyLoop()
    state.status = "In Main Lobby, waiting to walk to AFK..."
    local pgui = lp:WaitForChild("PlayerGui", 30)
    task.wait(1.5)
    closeBlockingPopups(pgui)
    task.wait(1.5)
    closeBlockingPopups(pgui)

    while state.alive and game.PlaceId ~= AFK_PLACE_ID do
        if not cfg.enabled then
            state.status = "Paused in Main Lobby (OFF)"
            task.wait(1.0)
            continue
        end

        closeBlockingPopups(pgui)
        state.status = "Finding AFK Machine..."
        local lobby = workspace:FindFirstChild("Lobby")
        local afkMachine = lobby and lobby:FindFirstChild("AFKTeleportMachine")
        local interactPart = afkMachine and afkMachine:FindFirstChild("InteractPrompt")
        local actionPrompt = interactPart and interactPart:FindFirstChild("ActionPrompt")

        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        if actionPrompt and interactPart and hrp and hum then
            local tpBtn = pgui and findTeleportAfkButton(pgui)
            if not tpBtn then
                local dest = findAfkSafeStandPos(lobby, interactPart)
                if flatDist(hrp.Position, dest) > 4.2 then
                    state.status = "Walking to AFK portal..."
                    pushHistory("Walking to AFK portal...", "WALK")
                    renderHistory()
                    walkToPosition(hrp, hum, dest, 3.0)
                    task.wait(0.25)
                end

                local maxAct = (actionPrompt.MaxActivationDistance and actionPrompt.MaxActivationDistance > 0)
                    and actionPrompt.MaxActivationDistance or 10
                if hrp.Parent and flatDist(hrp.Position, interactPart.Position) <= math.max(maxAct, 8.5) then
                    closeBlockingPopups(pgui)
                    state.status = "Opening AFK prompt..."
                    if type(fireproximityprompt) == "function" then
                        pcall(fireproximityprompt, actionPrompt)
                    else
                        pcall(function()
                            actionPrompt:InputHoldBegin()
                            task.wait((actionPrompt.HoldDuration or 0) + 0.15)
                            actionPrompt:InputHoldEnd()
                        end)
                    end
                    task.wait(0.6)
                    tpBtn = pgui and findTeleportAfkButton(pgui)
                    if not tpBtn and type(getconnections) == "function" then
                        for _, c in ipairs(getconnections(actionPrompt.Triggered)) do
                            pcall(function() c:Fire(lp) end)
                            if type(debug) == "table" and type(debug.getupvalues) == "function" and c.Function then
                                local okU, ups = pcall(debug.getupvalues, c.Function)
                                if okU and type(ups) == "table" and type(ups[1]) == "table" and type(ups[1].Function) == "function" then
                                    pcall(ups[1].Function)
                                end
                            end
                        end
                        task.wait(0.6)
                        tpBtn = pgui and findTeleportAfkButton(pgui)
                    end
                end
            end

            if tpBtn then
                state.status = "Clicking TELEPORT to AFK..."
                pushHistory("Teleporting to AFK Lobby...", "TP")
                renderHistory()
                pressButtonReliable(tpBtn)
                for _ = 1, 14 do
                    if not state.alive or not cfg.enabled then break end
                    local errTxt = pgui and closeErrorPromptIfAny(pgui)
                    if errTxt then
                        state.status = "Err: " .. errTxt .. " (retry 10s)"
                        task.wait(10)
                        break
                    end
                    task.wait(1.0)
                end
            else
                local errTxt = pgui and closeErrorPromptIfAny(pgui)
                if pgui then closeBlockingPopups(pgui) end
                state.status = errTxt and ("Blocked: " .. errTxt) or "Retrying AFK prompt..."
                task.wait(3.0)
            end
        else
            state.status = "Waiting character / Lobby..."
            task.wait(1.5)
        end
    end
end

-- ==========================================
-- 5. AFK LOBBY -> WAIT 30:00 -> RETURN TO LOBBY
-- ==========================================
local function parseNumWithCommas(txt)
    if type(txt) ~= "string" then return 0 end
    local clean = txt:gsub(",", ""):match("%d+")
    return tonumber(clean) or 0
end

local function parseCounterSeconds(txt)
    if type(txt) ~= "string" then return nil, nil end
    local m1, s1, m2, s2 = txt:match("(%d+):(%d+)%s*/%s*(%d+):(%d+)")
    if m1 and s1 and m2 and s2 then
        return tonumber(m1) * 60 + tonumber(s1), tonumber(m2) * 60 + tonumber(s2)
    end
    return nil, nil
end

local function findLeaveConfirmButton(pgui)
    local promptFolder = pgui:FindFirstChild("PROMPT")
    if not promptFolder then return nil end
    for _, child in ipairs(promptFolder:GetChildren()) do
        if child.Name:find("PromptAfkLeave_") and (not child:IsA("GuiObject") or child.Visible) then
            local inner = child:FindFirstChild("PromptAfkLeave") or child
            local leaveBtn = inner:FindFirstChild("LeaveButton")
            if leaveBtn and leaveBtn:IsA("GuiButton") then
                return leaveBtn, child
            end
        end
    end
    return nil
end

local function getAfkSessionObj(lobbyBtn)
    if not lobbyBtn or type(getconnections) ~= "function" then return nil end
    local ok, res = pcall(function()
        local conns2 = getconnections(lobbyBtn.InputBegan)
        local fn = conns2[1] and conns2[1].Function
        local btnObj = fn and debug.getupvalues(fn)[2]
        local fn2 = btnObj and btnObj.Function
        return fn2 and debug.getupvalues(fn2)[1]
    end)
    return ok and res or nil
end

local function runAfkLobbyLoop()
    state.status = "In AFK Lobby (waiting UI)..."
    local pgui = lp:WaitForChild("PlayerGui", 30)
    local pages = pgui and pgui:WaitForChild("PAGES", 30)
    local afkPage = pages and pages:WaitForChild("AfkLobbyPage", 30)
    if not afkPage then
        state.status = "AfkLobbyPage not found!"
        return
    end

    local counterLbl = afkPage:WaitForChild("Content"):WaitForChild("Body"):WaitForChild("Earnings"):WaitForChild("TimerCard"):WaitForChild("GuaranteeStrip"):WaitForChild("Body"):WaitForChild("Counter")
    local noteLbl = afkPage.Content.Body.Earnings.TimerCard.GuaranteeStrip.Body:WaitForChild("Note")
    local sessionAmtLbl = afkPage.Content.Body.Earnings.EarningsCard:WaitForChild("SessionAmount")
    local lobbyBtn = afkPage.Content.Body.Character.ActionsRow:WaitForChild("LobbyButton")

    local enteredAt = os.clock()
    local reachedTargetAt = nil
    local savedEarned = false
    local lastSeenYen = parseNumWithCommas(sessionAmtLbl.Text or "0")

    while state.alive and game.PlaceId == AFK_PLACE_ID do
        local cText = counterLbl.Text or ""
        local nText = noteLbl.Text or ""
        local sText = sessionAmtLbl.Text or "0"
        local sNum = parseNumWithCommas(sText)
        if sNum > lastSeenYen then
            pushHistory(string.format("Earned +¥%d (Session ¥%d)", sNum - lastSeenYen, sNum), "YEN")
            renderHistory()
            lastSeenYen = sNum
        end

        state.timerText = cText
        state.sessionYenText = sText

        local pageObj = getAfkSessionObj(lobbyBtn)
        local granted = pageObj and pageObj.Session and pageObj.Session.GuaranteeGranted == true
        local collectedUI = cText:upper():find("COLLECTED") ~= nil or nText:lower():find("collected") ~= nil

        local curSec, maxSec = parseCounterSeconds(cText)
        if curSec and maxSec and maxSec > 0 then
            state.pct = math.clamp(math.floor((curSec / maxSec) * 100 + 0.5), 0, 100)
            local rem = math.max(0, maxSec - curSec)
            state.remText = string.format("%02d:%02d", math.floor(rem / 60), rem % 60)
            if curSec >= maxSec then
                if not reachedTargetAt then reachedTargetAt = os.clock() end
            else
                reachedTargetAt = nil
            end
        elseif collectedUI or granted then
            state.pct = 100
            state.remText = "00:00"
        end

        local fallbackTimedOut = (os.clock() - enteredAt) >= cfg.leaveWaitSec
        local guaranteeDone
        if cfg.exitTrigger == "Strict 30:05" then
            guaranteeDone = (reachedTargetAt and (os.clock() - reachedTargetAt) >= 5.0) or collectedUI or granted or fallbackTimedOut
        else
            guaranteeDone = granted or collectedUI or (reachedTargetAt and (os.clock() - reachedTargetAt) >= 4.0) or fallbackTimedOut
        end

        if cfg.enabled and guaranteeDone then
            if not savedEarned then
                savedEarned = true
                cfg.cycles = cfg.cycles + 1
                cfg.totalYen = cfg.totalYen + sNum
                saveConfig()
                pushHistory(string.format("Cycle #%d done! Session ¥%d", cfg.cycles, sNum), "DONE")
                renderHistory()
            end

            state.leavingNow = true
            state.status = "30:00 Done! Leaving to Lobby..."
            task.wait(2.0)

            while state.alive and cfg.enabled and game.PlaceId == AFK_PLACE_ID do
                local confirmBtn = findLeaveConfirmButton(pgui)
                if not confirmBtn then
                    state.status = "Clicking Return to Lobby..."
                    pressButtonReliable(lobbyBtn)
                    task.wait(0.8)
                    confirmBtn = findLeaveConfirmButton(pgui)
                end

                if confirmBtn then
                    state.status = "Confirming Return to Lobby..."
                    pressButtonReliable(confirmBtn)
                    for _ = 1, 10 do
                        if not state.alive or not cfg.enabled then break end
                        task.wait(1.0)
                    end
                else
                    task.wait(1.5)
                end
            end
        elseif cfg.enabled then
            if curSec and maxSec then
                state.status = string.format("AFK Farming (rem %s)", state.remText)
            else
                state.status = "AFK Farming..."
            end
        else
            state.status = "Paused in AFK (OFF)"
        end

        task.wait(1.0)
    end
end

-- ==========================================
-- 6. HUD UPDATER & CLEANUP
-- ==========================================
local hudThread = task.spawn(function()
    while state.alive do
        stTimerSub.Text = string.format("%s  •  %d%%", state.timerText, state.pct)
        progFill.Size = UDim2.fromScale(math.clamp(state.pct / 100, 0, 1), 1)
        tileRemVal.Text = state.remText
        tileYenVal.Text = "¥" .. tostring(state.sessionYenText)
        tileCycVal.Text = string.format("%d  |  ¥%d", cfg.cycles, cfg.totalYen)
        if whiteOverlay.Visible then
            wsStatLbl.Text = string.format("%s  •  Remain %s  •  ¥%s", state.timerText, state.remText, tostring(state.sessionYenText))
        end
        task.wait(0.5)
    end
end)

trackConn(GuiService.ErrorMessageChanged:Connect(function(msg)
    if not state.alive or not cfg.enabled or not cfg.autoRejoin then return end
    if type(msg) == "string" and msg ~= "" then
        state.status = "Disconnected, rejoining..."
        task.delay(5.0, function()
            pcall(function()
                TeleportService:Teleport(MAIN_PLACE_ID, lp)
            end)
        end)
    end
end))

local mainThread = task.spawn(function()
    if game.PlaceId == AFK_PLACE_ID then
        runAfkLobbyLoop()
    else
        runMainLobbyLoop()
    end
end)

local function cleanup()
    state.alive = false
    pcall(function() RunService:Set3dRenderingEnabled(true) end)
    if type(setfpscap) == "function" then
        pcall(setfpscap, initialFpsCap)
    end
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    pcall(task.cancel, hudThread)
    pcall(task.cancel, mainThread)
    if gui and gui.Parent then gui:Destroy() end
end

env.__RacketAfkCycleCleanup = cleanup
closeBtn.MouseButton1Click:Connect(cleanup)

print("[NovaAfkMono] Loaded! PlaceId=" .. tostring(game.PlaceId) .. " Enabled=" .. tostring(cfg.enabled))
return { ok = true, placeId = game.PlaceId, enabled = cfg.enabled, cycles = cfg.cycles, totalYen = cfg.totalYen }
