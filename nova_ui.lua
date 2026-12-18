-- NOVA Mono UI Library (Standalone Black & White Edition)
-- Usage as library:
--   local NovaUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/einmee43/racket-afk/main/nova_ui.lua"))()
--   local Win = NovaUI:CreateWindow({ Title = "NOVA", Subtitle = "Mono UI" })
--   local Tab = Win:AddTab("Main")
--   Tab:AddToggle({ Title = "Example", Default = false, Callback = function(v) print(v) end })
-- Or run the loadstring directly to open a clean blank Mono UI window.

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local lp = Players.LocalPlayer
local env = (type(getgenv) == "function" and getgenv()) or _G

if type(env.__NovaMonoUICleanup) == "function" then
    pcall(env.__NovaMonoUICleanup)
end

local PALETTES = {
    pure = {
        main = Color3.fromRGB(4, 4, 5),
        side = Color3.fromRGB(7, 7, 9),
        card = Color3.fromRGB(11, 11, 14),
        tile = Color3.fromRGB(17, 17, 21),
        border = Color3.fromRGB(58, 58, 66),
        muted = Color3.fromRGB(142, 142, 152),
        text = Color3.fromRGB(248, 248, 250),
        accent = Color3.fromRGB(255, 255, 255),
        accentText = Color3.fromRGB(10, 10, 12),
    },
    graphite = {
        main = Color3.fromRGB(11, 11, 14),
        side = Color3.fromRGB(15, 15, 19),
        card = Color3.fromRGB(20, 20, 25),
        tile = Color3.fromRGB(27, 27, 33),
        border = Color3.fromRGB(72, 72, 82),
        muted = Color3.fromRGB(154, 154, 165),
        text = Color3.fromRGB(248, 248, 250),
        accent = Color3.fromRGB(255, 255, 255),
        accentText = Color3.fromRGB(12, 12, 15),
    },
    silver = {
        main = Color3.fromRGB(22, 22, 27),
        side = Color3.fromRGB(27, 27, 33),
        card = Color3.fromRGB(33, 33, 40),
        tile = Color3.fromRGB(41, 41, 49),
        border = Color3.fromRGB(92, 92, 104),
        muted = Color3.fromRGB(176, 176, 188),
        text = Color3.fromRGB(252, 252, 255),
        accent = Color3.fromRGB(255, 255, 255),
        accentText = Color3.fromRGB(16, 16, 20),
    },
}

local function addCorner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = inst
    return c
end

local function addStroke(inst, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or Color3.fromRGB(60, 60, 68)
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0.35
    s.Parent = inst
    return s
end

local function buildEclipseIcon(parent, pos, holeSize, ringW, zBase)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.fromOffset(ringW, holeSize + 8)
    holder.Position = pos
    holder.AnchorPoint = Vector2.new(0.5, 0.5)
    holder.BackgroundTransparency = 1
    holder.ZIndex = zBase
    holder.Parent = parent

    local disk = Instance.new("Frame")
    disk.Size = UDim2.fromOffset(ringW, math.max(4, math.floor(holeSize * 0.28)))
    disk.Position = UDim2.fromScale(0.5, 0.5)
    disk.AnchorPoint = Vector2.new(0.5, 0.5)
    disk.Rotation = -14
    disk.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    disk.BorderSizePixel = 0
    disk.ZIndex = zBase
    disk.Parent = holder
    addCorner(disk, 999)

    local core = Instance.new("Frame")
    core.Size = UDim2.fromOffset(holeSize, holeSize)
    core.Position = UDim2.fromScale(0.5, 0.5)
    core.AnchorPoint = Vector2.new(0.5, 0.5)
    core.BackgroundColor3 = Color3.fromRGB(6, 6, 8)
    core.BorderSizePixel = 0
    core.ZIndex = zBase + 1
    core.Parent = holder
    addCorner(core, 999)
    addStroke(core, Color3.fromRGB(255, 255, 255), 1.4, 0.15)

    return holder
end

local NovaUI = {}
local windowCreated = false

function NovaUI:CreateWindow(opts)
    windowCreated = true
    opts = opts or {}

    local titleText = opts.Title or "NOVA"
    local subtitleText = opts.Subtitle or "Mono UI"
    local toggleKey = opts.ToggleKey or Enum.KeyCode.LeftControl
    local currentTheme = (opts.Theme and PALETTES[opts.Theme]) and opts.Theme or "pure"
    local pal = PALETTES[currentTheme]

    local conns = {}
    local function trackConn(c)
        table.insert(conns, c)
        return c
    end

    local guiParent = pcall(function() return CoreGui:GetFullName() end) and CoreGui or lp:WaitForChild("PlayerGui")
    local existing = guiParent:FindFirstChild("NovaMonoUIGui")
    if existing then existing:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "NovaMonoUIGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = guiParent

    local mainWin = Instance.new("Frame")
    mainWin.Name = "MainWindow"
    mainWin.Size = UDim2.fromOffset(472, 304)
    mainWin.Position = UDim2.fromOffset(100, 70)
    mainWin.BackgroundColor3 = pal.main
    mainWin.BorderSizePixel = 0
    mainWin.ClipsDescendants = true
    mainWin.ZIndex = 10
    mainWin.Parent = gui
    addCorner(mainWin, 12)
    local mainStroke = addStroke(mainWin, pal.border, 1, 0.25)

    local uiScale = Instance.new("UIScale")
    uiScale.Parent = mainWin

    local function updateScale()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local topReserve = 52
        local botReserve = 12
        local s = math.clamp(math.min((vp.X - 36) / 472, (vp.Y - topReserve - botReserve) / 304), 0.68, 1.1)
        uiScale.Scale = s
        local winW = math.floor(472 * s)
        local winH = math.floor(304 * s)
        local topY = math.max(topReserve, math.floor((vp.Y + topReserve - botReserve - winH) * 0.5))
        mainWin.Position = UDim2.fromOffset(math.floor((vp.X - winW) * 0.5), topY)
    end
    updateScale()
    if workspace.CurrentCamera then
        trackConn(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
    end

    -- Floating Toggle Pill
    local launcher = Instance.new("Frame")
    launcher.Name = "NovaLauncher"
    launcher.Size = UDim2.fromOffset(54, 32)
    launcher.Position = UDim2.new(0, 14, 0, 62)
    launcher.BackgroundColor3 = Color3.fromRGB(6, 6, 8)
    launcher.BorderSizePixel = 0
    launcher.ZIndex = 30
    launcher.Parent = gui
    addCorner(launcher, 10)
    local launcherStroke = addStroke(launcher, Color3.fromRGB(255, 255, 255), 1.2, 0.28)
    buildEclipseIcon(launcher, UDim2.fromScale(0.5, 0.5), 16, 36, 31)

    local isVisible = true
    local function setVisible(val)
        isVisible = val and true or false
        mainWin.Visible = isVisible
        launcherStroke.Transparency = isVisible and 0.22 or 0.62
    end

    local function toggleUI()
        setVisible(not isVisible)
    end

    -- Launcher Drag + Tap
    do
        local dragging, dragStart, startPos
        trackConn(launcher.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = launcher.Position
            end
        end))
        trackConn(UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local d = input.Position - dragStart
                launcher.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end))
        trackConn(UserInputService.InputEnded:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
                if (input.Position - dragStart).Magnitude < 10 then
                    toggleUI()
                end
            end
        end))
    end

    -- Sidebar
    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 128, 1, 0)
    sidebar.BackgroundColor3 = pal.side
    sidebar.BorderSizePixel = 0
    sidebar.ZIndex = 11
    sidebar.Parent = mainWin

    local sideDiv = Instance.new("Frame")
    sideDiv.Size = UDim2.new(0, 1, 1, 0)
    sideDiv.Position = UDim2.new(1, -1, 0, 0)
    sideDiv.BackgroundColor3 = pal.border
    sideDiv.BackgroundTransparency = 0.4
    sideDiv.BorderSizePixel = 0
    sideDiv.ZIndex = 12
    sideDiv.Parent = sidebar

    local brandDrag = Instance.new("Frame")
    brandDrag.Size = UDim2.new(1, 0, 0, 62)
    brandDrag.BackgroundTransparency = 1
    brandDrag.ZIndex = 12
    brandDrag.Parent = sidebar

    do
        local dragging, dragStart, startPos
        trackConn(brandDrag.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = mainWin.Position
            end
        end))
        trackConn(UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local d = input.Position - dragStart
                mainWin.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end))
        trackConn(UserInputService.InputEnded:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))
    end

    local brandIcon = Instance.new("Frame")
    brandIcon.Size = UDim2.fromOffset(30, 30)
    brandIcon.Position = UDim2.fromOffset(10, 12)
    brandIcon.BackgroundColor3 = Color3.fromRGB(8, 8, 10)
    brandIcon.BorderSizePixel = 0
    brandIcon.ZIndex = 13
    brandIcon.Parent = brandDrag
    addCorner(brandIcon, 8)
    addStroke(brandIcon, pal.border, 1, 0.3)
    buildEclipseIcon(brandIcon, UDim2.fromScale(0.5, 0.5), 12, 24, 14)

    local brandLbl = Instance.new("TextLabel")
    brandLbl.Size = UDim2.new(1, -48, 0, 18)
    brandLbl.Position = UDim2.fromOffset(46, 11)
    brandLbl.BackgroundTransparency = 1
    brandLbl.Text = titleText
    brandLbl.Font = Enum.Font.GothamBlack
    brandLbl.TextSize = 14
    brandLbl.TextXAlignment = Enum.TextXAlignment.Left
    brandLbl.TextColor3 = pal.text
    brandLbl.ZIndex = 13
    brandLbl.Parent = brandDrag

    local subLbl = Instance.new("TextLabel")
    subLbl.Size = UDim2.new(1, -48, 0, 12)
    subLbl.Position = UDim2.fromOffset(46, 29)
    subLbl.BackgroundTransparency = 1
    subLbl.Text = subtitleText
    subLbl.Font = Enum.Font.Gotham
    subLbl.TextSize = 9
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.TextColor3 = pal.muted
    subLbl.ZIndex = 13
    subLbl.Parent = brandDrag

    local tabListFrame = Instance.new("ScrollingFrame")
    tabListFrame.Size = UDim2.new(1, -16, 1, -98)
    tabListFrame.Position = UDim2.fromOffset(8, 66)
    tabListFrame.BackgroundTransparency = 1
    tabListFrame.BorderSizePixel = 0
    tabListFrame.ScrollBarThickness = 0
    tabListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    tabListFrame.CanvasSize = UDim2.new()
    tabListFrame.ZIndex = 12
    tabListFrame.Parent = sidebar

    local tabListLayout = Instance.new("UIListLayout")
    tabListLayout.Padding = UDim.new(0, 4)
    tabListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabListLayout.Parent = tabListFrame

    local footerLbl = Instance.new("TextLabel")
    footerLbl.Size = UDim2.new(1, -16, 0, 16)
    footerLbl.Position = UDim2.new(0, 10, 1, -24)
    footerLbl.BackgroundTransparency = 1
    footerLbl.Text = "Left Ctrl • Toggle"
    footerLbl.Font = Enum.Font.Gotham
    footerLbl.TextSize = 9
    footerLbl.TextXAlignment = Enum.TextXAlignment.Left
    footerLbl.TextColor3 = pal.muted
    footerLbl.ZIndex = 12
    footerLbl.Parent = sidebar

    -- Main Content Area
    local headerBar = Instance.new("Frame")
    headerBar.Size = UDim2.new(1, -128, 0, 38)
    headerBar.Position = UDim2.fromOffset(128, 0)
    headerBar.BackgroundTransparency = 1
    headerBar.ZIndex = 11
    headerBar.Parent = mainWin

    do
        local dragging, dragStart, startPos
        trackConn(headerBar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = mainWin.Position
            end
        end))
        trackConn(UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local d = input.Position - dragStart
                mainWin.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end))
        trackConn(UserInputService.InputEnded:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))
    end

    local pageTitleLbl = Instance.new("TextLabel")
    pageTitleLbl.Size = UDim2.new(1, -60, 1, 0)
    pageTitleLbl.Position = UDim2.fromOffset(14, 0)
    pageTitleLbl.BackgroundTransparency = 1
    pageTitleLbl.Text = "Home"
    pageTitleLbl.Font = Enum.Font.GothamBold
    pageTitleLbl.TextSize = 13
    pageTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    pageTitleLbl.TextColor3 = pal.text
    pageTitleLbl.ZIndex = 12
    pageTitleLbl.Parent = headerBar

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.fromOffset(22, 22)
    minBtn.Position = UDim2.new(1, -30, 0.5, -11)
    minBtn.BackgroundColor3 = pal.tile
    minBtn.Text = "—"
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 11
    minBtn.TextColor3 = pal.muted
    minBtn.ZIndex = 13
    minBtn.Parent = headerBar
    addCorner(minBtn, 6)
    trackConn(minBtn.MouseButton1Click:Connect(toggleUI))

    local headerDiv = Instance.new("Frame")
    headerDiv.Size = UDim2.new(1, -128, 0, 1)
    headerDiv.Position = UDim2.fromOffset(128, 38)
    headerDiv.BackgroundColor3 = pal.border
    headerDiv.BackgroundTransparency = 0.45
    headerDiv.BorderSizePixel = 0
    headerDiv.ZIndex = 12
    headerDiv.Parent = mainWin

    local pagesHolder = Instance.new("Frame")
    pagesHolder.Size = UDim2.new(1, -128, 1, -39)
    pagesHolder.Position = UDim2.fromOffset(128, 39)
    pagesHolder.BackgroundTransparency = 1
    pagesHolder.ZIndex = 11
    pagesHolder.Parent = mainWin

    -- Notification stack
    local notifHolder = Instance.new("Frame")
    notifHolder.Size = UDim2.fromOffset(230, 220)
    notifHolder.Position = UDim2.new(1, -244, 1, -234)
    notifHolder.BackgroundTransparency = 1
    notifHolder.ZIndex = 40
    notifHolder.Parent = gui
    local notifLayout = Instance.new("UIListLayout")
    notifLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    notifLayout.Padding = UDim.new(0, 6)
    notifLayout.Parent = notifHolder

    trackConn(UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if toggleKey and input.KeyCode == toggleKey then
            toggleUI()
        end
    end))

    local tabs = {}
    local activeTab = nil
    local themeListeners = {}

    local function applyTheme(themeKey)
        if not PALETTES[themeKey] then return end
        currentTheme = themeKey
        pal = PALETTES[themeKey]
        mainWin.BackgroundColor3 = pal.main
        mainStroke.Color = pal.border
        sidebar.BackgroundColor3 = pal.side
        sideDiv.BackgroundColor3 = pal.border
        headerDiv.BackgroundColor3 = pal.border
        brandLbl.TextColor3 = pal.text
        subLbl.TextColor3 = pal.muted
        footerLbl.TextColor3 = pal.muted
        pageTitleLbl.TextColor3 = pal.text
        minBtn.BackgroundColor3 = pal.tile
        minBtn.TextColor3 = pal.muted
        for _, fn in ipairs(themeListeners) do
            pcall(fn, pal)
        end
        for _, t in ipairs(tabs) do
            local isSel = (t == activeTab)
            t._btn.BackgroundColor3 = isSel and pal.accent or pal.side
            t._btn.BackgroundTransparency = isSel and 0 or 1
            t._lbl.TextColor3 = isSel and pal.accentText or pal.muted
        end
    end

    local Window = {}

    function Window:SetTheme(themeKey)
        applyTheme(themeKey)
    end

    function Window:SetVisible(v)
        setVisible(v)
    end

    function Window:Toggle()
        toggleUI()
    end

    function Window:Notify(title, msg, duration)
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 48)
        card.BackgroundColor3 = pal.card
        card.BorderSizePixel = 0
        card.ZIndex = 41
        card.Parent = notifHolder
        addCorner(card, 8)
        addStroke(card, pal.border, 1, 0.25)

        local t1 = Instance.new("TextLabel")
        t1.Size = UDim2.new(1, -16, 0, 16)
        t1.Position = UDim2.fromOffset(8, 6)
        t1.BackgroundTransparency = 1
        t1.Text = tostring(title or "NOVA")
        t1.Font = Enum.Font.GothamBold
        t1.TextSize = 11
        t1.TextXAlignment = Enum.TextXAlignment.Left
        t1.TextColor3 = pal.text
        t1.ZIndex = 42
        t1.Parent = card

        local t2 = Instance.new("TextLabel")
        t2.Size = UDim2.new(1, -16, 0, 18)
        t2.Position = UDim2.fromOffset(8, 23)
        t2.BackgroundTransparency = 1
        t2.Text = tostring(msg or "")
        t2.Font = Enum.Font.Gotham
        t2.TextSize = 10
        t2.TextXAlignment = Enum.TextXAlignment.Left
        t2.TextTruncate = Enum.TextTruncate.AtEnd
        t2.TextColor3 = pal.muted
        t2.ZIndex = 42
        t2.Parent = card

        task.delay(duration or 3, function()
            if card and card.Parent then
                card:Destroy()
            end
        end)
    end

    function Window:Destroy()
        for _, c in ipairs(conns) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(conns)
        if gui and gui.Parent then
            gui:Destroy()
        end
        if env.__NovaMonoUICleanup then
            env.__NovaMonoUICleanup = nil
        end
    end

    env.__NovaMonoUICleanup = function()
        Window:Destroy()
    end

    function Window:AddTab(tabName)
        local tabBtn = Instance.new("TextButton")
        tabBtn.Size = UDim2.new(1, 0, 0, 28)
        tabBtn.BackgroundColor3 = pal.side
        tabBtn.BackgroundTransparency = 1
        tabBtn.BorderSizePixel = 0
        tabBtn.Text = ""
        tabBtn.AutoButtonColor = false
        tabBtn.ZIndex = 13
        tabBtn.Parent = tabListFrame
        addCorner(tabBtn, 7)

        local tabLbl = Instance.new("TextLabel")
        tabLbl.Size = UDim2.new(1, -16, 1, 0)
        tabLbl.Position = UDim2.fromOffset(10, 0)
        tabLbl.BackgroundTransparency = 1
        tabLbl.Text = tostring(tabName or "Tab")
        tabLbl.Font = Enum.Font.GothamSemibold
        tabLbl.TextSize = 11
        tabLbl.TextXAlignment = Enum.TextXAlignment.Left
        tabLbl.TextColor3 = pal.muted
        tabLbl.ZIndex = 14
        tabLbl.Parent = tabBtn

        local scroll = Instance.new("ScrollingFrame")
        scroll.Size = UDim2.new(1, -16, 1, -12)
        scroll.Position = UDim2.fromOffset(8, 6)
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 2
        scroll.ScrollBarImageColor3 = pal.border
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.CanvasSize = UDim2.new()
        scroll.Visible = false
        scroll.ZIndex = 12
        scroll.Parent = pagesHolder

        local layout = Instance.new("UIListLayout")
        layout.Padding = UDim.new(0, 7)
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = scroll

        local pad = Instance.new("UIPadding")
        pad.PaddingRight = UDim.new(0, 4)
        pad.PaddingBottom = UDim.new(0, 8)
        pad.Parent = scroll

        local Tab = { _btn = tabBtn, _lbl = tabLbl, _page = scroll, _name = tostring(tabName or "Tab") }
        table.insert(tabs, Tab)

        local function selectThis()
            activeTab = Tab
            pageTitleLbl.Text = Tab._name
            for _, t in ipairs(tabs) do
                local sel = (t == Tab)
                t._page.Visible = sel
                t._btn.BackgroundColor3 = sel and pal.accent or pal.side
                t._btn.BackgroundTransparency = sel and 0 or 1
                t._lbl.TextColor3 = sel and pal.accentText or pal.muted
            end
        end

        trackConn(tabBtn.MouseButton1Click:Connect(selectThis))
        if #tabs == 1 then
            selectThis()
        end

        function Tab:AddSection(text)
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1, 0, 0, 16)
            lbl.BackgroundTransparency = 1
            lbl.Text = tostring(text or "SECTION"):upper()
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 9
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextColor3 = pal.muted
            lbl.ZIndex = 13
            lbl.Parent = scroll
            table.insert(themeListeners, function(p) lbl.TextColor3 = p.muted end)
            return lbl
        end

        function Tab:AddLabel(text)
            local card = Instance.new("Frame")
            card.Size = UDim2.new(1, 0, 0, 28)
            card.BackgroundColor3 = pal.card
            card.BorderSizePixel = 0
            card.ZIndex = 13
            card.Parent = scroll
            addCorner(card, 8)
            local st = addStroke(card, pal.border, 1, 0.45)

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1, -18, 1, 0)
            lbl.Position = UDim2.fromOffset(10, 0)
            lbl.BackgroundTransparency = 1
            lbl.Text = tostring(text or "")
            lbl.Font = Enum.Font.GothamSemibold
            lbl.TextSize = 11
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextColor3 = pal.text
            lbl.ZIndex = 14
            lbl.Parent = card

            table.insert(themeListeners, function(p)
                card.BackgroundColor3 = p.card
                st.Color = p.border
                lbl.TextColor3 = p.text
            end)
            return {
                SetText = function(_, v) lbl.Text = tostring(v) end,
            }
        end

        function Tab:AddButton(bOpts)
            bOpts = bOpts or {}
            local hasDesc = bOpts.Desc and bOpts.Desc ~= ""
            local card = Instance.new("TextButton")
            card.Size = UDim2.new(1, 0, 0, hasDesc and 44 or 32)
            card.BackgroundColor3 = pal.card
            card.BorderSizePixel = 0
            card.Text = ""
            card.AutoButtonColor = false
            card.ZIndex = 13
            card.Parent = scroll
            addCorner(card, 8)
            local st = addStroke(card, pal.border, 1, 0.4)

            local t1 = Instance.new("TextLabel")
            t1.Size = UDim2.new(1, -56, 0, 16)
            t1.Position = UDim2.fromOffset(10, hasDesc and 6 or 8)
            t1.BackgroundTransparency = 1
            t1.Text = tostring(bOpts.Title or "Button")
            t1.Font = Enum.Font.GothamSemibold
            t1.TextSize = 11
            t1.TextXAlignment = Enum.TextXAlignment.Left
            t1.TextColor3 = pal.text
            t1.ZIndex = 14
            t1.Parent = card

            local t2
            if hasDesc then
                t2 = Instance.new("TextLabel")
                t2.Size = UDim2.new(1, -56, 0, 13)
                t2.Position = UDim2.fromOffset(10, 23)
                t2.BackgroundTransparency = 1
                t2.Text = tostring(bOpts.Desc)
                t2.Font = Enum.Font.Gotham
                t2.TextSize = 9
                t2.TextXAlignment = Enum.TextXAlignment.Left
                t2.TextColor3 = pal.muted
                t2.ZIndex = 14
                t2.Parent = card
            end

            local badge = Instance.new("TextLabel")
            badge.Size = UDim2.fromOffset(38, 18)
            badge.Position = UDim2.new(1, -46, 0.5, -9)
            badge.BackgroundColor3 = pal.tile
            badge.Text = "RUN"
            badge.Font = Enum.Font.GothamBold
            badge.TextSize = 9
            badge.TextColor3 = pal.text
            badge.ZIndex = 14
            badge.Parent = card
            addCorner(badge, 5)

            trackConn(card.MouseButton1Click:Connect(function()
                card.BackgroundColor3 = pal.tile
                task.delay(0.1, function()
                    if card and card.Parent then card.BackgroundColor3 = pal.card end
                end)
                if type(bOpts.Callback) == "function" then
                    task.spawn(bOpts.Callback)
                end
            end))

            table.insert(themeListeners, function(p)
                card.BackgroundColor3 = p.card
                st.Color = p.border
                t1.TextColor3 = p.text
                if t2 then t2.TextColor3 = p.muted end
                badge.BackgroundColor3 = p.tile
                badge.TextColor3 = p.text
            end)
            return card
        end

        function Tab:AddToggle(tOpts)
            tOpts = tOpts or {}
            local state = tOpts.Default and true or false
            local hasDesc = tOpts.Desc and tOpts.Desc ~= ""

            local card = Instance.new("TextButton")
            card.Size = UDim2.new(1, 0, 0, hasDesc and 44 or 34)
            card.BackgroundColor3 = pal.card
            card.BorderSizePixel = 0
            card.Text = ""
            card.AutoButtonColor = false
            card.ZIndex = 13
            card.Parent = scroll
            addCorner(card, 8)
            local st = addStroke(card, pal.border, 1, 0.4)

            local t1 = Instance.new("TextLabel")
            t1.Size = UDim2.new(1, -60, 0, 16)
            t1.Position = UDim2.fromOffset(10, hasDesc and 6 or 9)
            t1.BackgroundTransparency = 1
            t1.Text = tostring(tOpts.Title or "Toggle")
            t1.Font = Enum.Font.GothamSemibold
            t1.TextSize = 11
            t1.TextXAlignment = Enum.TextXAlignment.Left
            t1.TextColor3 = pal.text
            t1.ZIndex = 14
            t1.Parent = card

            local t2
            if hasDesc then
                t2 = Instance.new("TextLabel")
                t2.Size = UDim2.new(1, -60, 0, 13)
                t2.Position = UDim2.fromOffset(10, 23)
                t2.BackgroundTransparency = 1
                t2.Text = tostring(tOpts.Desc)
                t2.Font = Enum.Font.Gotham
                t2.TextSize = 9
                t2.TextXAlignment = Enum.TextXAlignment.Left
                t2.TextColor3 = pal.muted
                t2.ZIndex = 14
                t2.Parent = card
            end

            local track = Instance.new("Frame")
            track.Size = UDim2.fromOffset(34, 18)
            track.Position = UDim2.new(1, -44, 0.5, -9)
            track.BorderSizePixel = 0
            track.ZIndex = 14
            track.Parent = card
            addCorner(track, 9)

            local knob = Instance.new("Frame")
            knob.Size = UDim2.fromOffset(12, 12)
            knob.BorderSizePixel = 0
            knob.ZIndex = 15
            knob.Parent = track
            addCorner(knob, 6)

            local function render(instant)
                track.BackgroundColor3 = state and pal.accent or pal.tile
                knob.BackgroundColor3 = state and pal.accentText or pal.muted
                local targetPos = state and UDim2.fromOffset(19, 3) or UDim2.fromOffset(3, 3)
                if instant then
                    knob.Position = targetPos
                else
                    TweenService:Create(knob, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Position = targetPos }):Play()
                end
            end
            render(true)

            trackConn(card.MouseButton1Click:Connect(function()
                state = not state
                render(false)
                if type(tOpts.Callback) == "function" then
                    task.spawn(tOpts.Callback, state)
                end
            end))

            table.insert(themeListeners, function(p)
                card.BackgroundColor3 = p.card
                st.Color = p.border
                t1.TextColor3 = p.text
                if t2 then t2.TextColor3 = p.muted end
                render(true)
            end)

            return {
                Get = function() return state end,
                Set = function(_, v)
                    state = v and true or false
                    render(false)
                    if type(tOpts.Callback) == "function" then
                        task.spawn(tOpts.Callback, state)
                    end
                end,
            }
        end

        function Tab:AddSlider(sOpts)
            sOpts = sOpts or {}
            local minV = sOpts.Min or 0
            local maxV = sOpts.Max or 100
            local val = math.clamp(sOpts.Default or minV, minV, maxV)
            local suffix = sOpts.Suffix or ""

            local card = Instance.new("Frame")
            card.Size = UDim2.new(1, 0, 0, 44)
            card.BackgroundColor3 = pal.card
            card.BorderSizePixel = 0
            card.ZIndex = 13
            card.Parent = scroll
            addCorner(card, 8)
            local st = addStroke(card, pal.border, 1, 0.4)

            local t1 = Instance.new("TextLabel")
            t1.Size = UDim2.new(1, -76, 0, 16)
            t1.Position = UDim2.fromOffset(10, 6)
            t1.BackgroundTransparency = 1
            t1.Text = tostring(sOpts.Title or "Slider")
            t1.Font = Enum.Font.GothamSemibold
            t1.TextSize = 11
            t1.TextXAlignment = Enum.TextXAlignment.Left
            t1.TextColor3 = pal.text
            t1.ZIndex = 14
            t1.Parent = card

            local valLbl = Instance.new("TextLabel")
            valLbl.Size = UDim2.fromOffset(60, 16)
            valLbl.Position = UDim2.new(1, -70, 0, 6)
            valLbl.BackgroundTransparency = 1
            valLbl.Text = tostring(val) .. suffix
            valLbl.Font = Enum.Font.GothamBold
            valLbl.TextSize = 10
            valLbl.TextXAlignment = Enum.TextXAlignment.Right
            valLbl.TextColor3 = pal.accent
            valLbl.ZIndex = 14
            valLbl.Parent = card

            local bar = Instance.new("Frame")
            bar.Size = UDim2.new(1, -20, 0, 6)
            bar.Position = UDim2.fromOffset(10, 29)
            bar.BackgroundColor3 = pal.tile
            bar.BorderSizePixel = 0
            bar.ZIndex = 14
            bar.Parent = card
            addCorner(bar, 3)

            local fill = Instance.new("Frame")
            fill.Size = UDim2.fromScale((val - minV) / math.max(1, maxV - minV), 1)
            fill.BackgroundColor3 = pal.accent
            fill.BorderSizePixel = 0
            fill.ZIndex = 15
            fill.Parent = bar
            addCorner(fill, 3)

            local sliding = false
            local function updateFromX(x)
                local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
                val = math.floor(minV + (maxV - minV) * rel + 0.5)
                fill.Size = UDim2.fromScale((val - minV) / math.max(1, maxV - minV), 1)
                valLbl.Text = tostring(val) .. suffix
                if type(sOpts.Callback) == "function" then
                    task.spawn(sOpts.Callback, val)
                end
            end

            trackConn(bar.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    sliding = true
                    updateFromX(input.Position.X)
                end
            end))
            trackConn(UserInputService.InputChanged:Connect(function(input)
                if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                    updateFromX(input.Position.X)
                end
            end))
            trackConn(UserInputService.InputEnded:Connect(function(input)
                if sliding and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                    sliding = false
                end
            end))

            table.insert(themeListeners, function(p)
                card.BackgroundColor3 = p.card
                st.Color = p.border
                t1.TextColor3 = p.text
                valLbl.TextColor3 = p.accent
                bar.BackgroundColor3 = p.tile
                fill.BackgroundColor3 = p.accent
            end)

            return {
                Get = function() return val end,
                Set = function(_, v)
                    val = math.clamp(v, minV, maxV)
                    fill.Size = UDim2.fromScale((val - minV) / math.max(1, maxV - minV), 1)
                    valLbl.Text = tostring(val) .. suffix
                end,
            }
        end

        function Tab:AddDropdown(dOpts)
            dOpts = dOpts or {}
            local list = dOpts.Options or { "Option 1" }
            local idx = 1
            for i, v in ipairs(list) do
                if v == dOpts.Default then idx = i break end
            end

            local card = Instance.new("TextButton")
            card.Size = UDim2.new(1, 0, 0, 34)
            card.BackgroundColor3 = pal.card
            card.BorderSizePixel = 0
            card.Text = ""
            card.AutoButtonColor = false
            card.ZIndex = 13
            card.Parent = scroll
            addCorner(card, 8)
            local st = addStroke(card, pal.border, 1, 0.4)

            local t1 = Instance.new("TextLabel")
            t1.Size = UDim2.new(0.55, -10, 1, 0)
            t1.Position = UDim2.fromOffset(10, 0)
            t1.BackgroundTransparency = 1
            t1.Text = tostring(dOpts.Title or "Select")
            t1.Font = Enum.Font.GothamSemibold
            t1.TextSize = 11
            t1.TextXAlignment = Enum.TextXAlignment.Left
            t1.TextColor3 = pal.text
            t1.ZIndex = 14
            t1.Parent = card

            local valBtn = Instance.new("TextLabel")
            valBtn.Size = UDim2.new(0.45, -12, 0, 22)
            valBtn.Position = UDim2.new(0.55, 4, 0.5, -11)
            valBtn.BackgroundColor3 = pal.tile
            valBtn.Text = tostring(list[idx])
            valBtn.Font = Enum.Font.GothamSemibold
            valBtn.TextSize = 10
            valBtn.TextColor3 = pal.text
            valBtn.ZIndex = 14
            valBtn.Parent = card
            addCorner(valBtn, 6)

            trackConn(card.MouseButton1Click:Connect(function()
                idx = (idx % #list) + 1
                valBtn.Text = tostring(list[idx])
                if type(dOpts.Callback) == "function" then
                    task.spawn(dOpts.Callback, list[idx])
                end
            end))

            table.insert(themeListeners, function(p)
                card.BackgroundColor3 = p.card
                st.Color = p.border
                t1.TextColor3 = p.text
                valBtn.BackgroundColor3 = p.tile
                valBtn.TextColor3 = p.text
            end)

            return {
                Get = function() return list[idx] end,
            }
        end

        return Tab
    end

    return Window
end

-- Auto-open a clean blank Mono UI window if executed directly without calling :CreateWindow()
task.delay(0.15, function()
    if windowCreated then return end
    local win = NovaUI:CreateWindow({
        Title = "NOVA",
        Subtitle = "Mono UI",
        Theme = "pure",
    })
    local home = win:AddTab("Home")
    home:AddSection("Workspace")
    home:AddLabel("Ready • Blank Monochrome UI")
    home:AddToggle({ Title = "Sample Toggle", Desc = "Clean black & white switch", Default = false })
    home:AddSlider({ Title = "Sample Slider", Min = 0, Max = 100, Default = 50, Suffix = "%" })
    home:AddButton({
        Title = "Sample Notification",
        Desc = "Test toast popup",
        Callback = function()
            win:Notify("NOVA", "Mono UI is active.", 2.5)
        end,
    })

    local settings = win:AddTab("Settings")
    settings:AddSection("Appearance")
    settings:AddDropdown({
        Title = "Mono Theme",
        Options = { "pure", "graphite", "silver" },
        Default = "pure",
        Callback = function(v)
            win:SetTheme(v)
        end,
    })
    settings:AddButton({
        Title = "Destroy UI",
        Desc = "Close and unload NOVA UI",
        Callback = function()
            win:Destroy()
        end,
    })
end)

return NovaUI
