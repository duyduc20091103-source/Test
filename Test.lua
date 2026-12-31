local function crimUIRoot()
    local ok, root = pcall(function() return gethui and gethui() end)
    if ok and typeof(root) == "Instance" then return root end
    return game:GetService("CoreGui")
end

do
    local log = getgenv().__CrimRunLog
    if type(log) ~= "table" then
        log = {}
        getgenv().__CrimRunLog = log
    end
    if #log < 30 then
        log[#log + 1] = "start " .. tostring(getgenv().__CrimRunId and "over" or "fresh")
    end
end

if getgenv().Crim and type(getgenv().Crim.Unload) == "function" then
    pcall(getgenv().Crim.Unload, "reload")
end

do
    local stale = getgenv().CrimPhuiConnections
    if type(stale) == "table" then
        for i = #stale, 1, -1 do
            local conn = stale[i]
            stale[i] = nil
            pcall(function() conn:Disconnect() end)
        end
        getgenv().CrimPhuiConnections = nil
    end
end

do
    local parent = crimUIRoot()
    for _, name in ipairs({ "CrimUI", "CrimNotify", "CrimQuickBar", "GunMods_UI", "InvisWarningGUI", "CrimChatLog", "CrimMeasure" }) do
        local g = parent:FindFirstChild(name)
        if g then
            pcall(function() g:Destroy() end)
        end
    end
end

local PHUI = {}
PHUI.Theme = {
    MainBg     = Color3.fromRGB(25, 25, 30),
    Sidebar    = Color3.fromRGB(20, 20, 25),
    Card       = Color3.fromRGB(32, 32, 38),
    CardHover  = Color3.fromRGB(40, 40, 48),
    Accent     = Color3.fromRGB(86, 156, 255),
    AccentDark = Color3.fromRGB(45, 100, 175),
    Text       = Color3.fromRGB(240, 240, 245),
    Muted      = Color3.fromRGB(160, 160, 170),
    Border     = Color3.fromRGB(45, 45, 55),
    Off        = Color3.fromRGB(55, 55, 65),
    Success    = Color3.fromRGB(76, 175, 80),
    Danger     = Color3.fromRGB(239, 83, 80),
}
PHUI.Font     = Enum.Font.GothamMedium
PHUI.FontBold = Enum.Font.GothamBold
PHUI.Flags    = {}
PHUI.Elements = {}
PHUI.Capturing = false
PHUI.Window   = nil
PHUI.Cards    = {}
PHUI.TabButtons = {}
PHUI.Connections = {}
function PHUI:Connect(signal, fn)
    if not signal then return nil end
    local conn = signal:Connect(fn)
    table.insert(self.Connections, conn)
    return conn
end
PHUI.Ready = false
PHUI.Loading = false
PHUI.PendingSave = false
PHUI.Touched = {}
local saveQueued = false
local function flushSave()
    local core = getgenv().CrimCoreSave
    if type(core) == "table" and type(core.Save) == "function" then
        pcall(function() core.Save() end)
        return
    end
    local cfg = getgenv().CrimSaveConfig
    if type(cfg) == "table" and type(cfg.Save) == "function" then
        pcall(function() cfg:Save() end)
    end
end
function PHUI:RequestSave(delaySeconds, flag)
    if self.Loading then return end
    if flag then
        self.Touched[flag] = true
        local cfg = getgenv().CrimSaveConfig
        if type(cfg) == "table" and type(cfg.Pending) == "table" then
            cfg.Pending[flag] = nil
        end
    end
    if not self.Ready then
        self.PendingSave = true
        return
    end
    local d = tonumber(delaySeconds)
    if not d or d <= 0 then
        saveQueued = false
        flushSave()
        return
    end
    if saveQueued then return end
    saveQueued = true
    task.delay(d, function()
        saveQueued = false
        if self.Ready then flushSave() end
    end)
end
function PHUI:SaveNow()
    if self.Loading then return false end
    if not self.Ready then
        self.PendingSave = true
        return false
    end
    saveQueued = false
    flushSave()
    return true
end
function PHUI:DisconnectAll()
    for i = #self.Connections, 1, -1 do
        local conn = self.Connections[i]
        self.Connections[i] = nil
        pcall(function() conn:Disconnect() end)
    end
end
getgenv().CrimPhuiConnections = PHUI.Connections
PHUI.BackgroundTransparency = 0

local T = PHUI.Theme
local CRIM_ACCENT = "#569CFF"
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

PHUI.Touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
function PHUI:sz(n)
    if not self.Touch then return n end
    return math.floor(n * 1.4 + 0.5)
end
function PHUI:font(n)
    if not self.Touch then return n end
    return n + 1
end
local HttpService = game:GetService("HttpService")

local function new(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do obj[k] = v end
    if parent then obj.Parent = parent end
    return obj
end

local function corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = obj
    return c
end

local function stroke(obj, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or T.Border
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = obj
    return s
end

local function pad(obj, left, top, right, bottom)
    local p = Instance.new("UIPadding")
    p.PaddingLeft = UDim.new(0, left or 0)
    p.PaddingTop = UDim.new(0, top or 0)
    p.PaddingRight = UDim.new(0, right or 0)
    p.PaddingBottom = UDim.new(0, bottom or 0)
    p.Parent = obj
    return p
end

local function vlist(parent, gap)
    local l = Instance.new("UIListLayout")
    l.FillDirection = Enum.FillDirection.Vertical
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Padding = UDim.new(0, gap or 6)
    l.Parent = parent
    return l
end

local function label(parent, props)
    return new("TextLabel", props, parent)
end

local LUCIDE_ICONS = {
    ["arrow-down"] = "rbxassetid://98764963621439",
    ["arrow-down-to-line"] = "rbxassetid://87050478931254",
    ["check"] = "rbxassetid://93898873302694",
    ["crosshair"] = "rbxassetid://134242818164054",
    ["earth"] = "rbxassetid://76231597751076",
    ["eye"] = "rbxassetid://100033680381365",
    ["flame"] = "rbxassetid://98218034436456",
    ["focus"] = "rbxassetid://87493973153317",
    ["footprints"] = "rbxassetid://139192589041315",
    ["gauge"] = "rbxassetid://110273524101447",
    ["gem"] = "rbxassetid://112904952151156",
    ["ghost"] = "rbxassetid://113822048130017",
    ["heart-pulse"] = "rbxassetid://129352925579546",
    ["keyboard"] = "rbxassetid://121474456068237",
    ["key-round"] = "rbxassetid://83619031955390",
    ["layers"] = "rbxassetid://81973586053257",
    ["lock-open"] = "rbxassetid://93597915325122",
    ["map-pin"] = "rbxassetid://84279202219901",
    ["message-square"] = "rbxassetid://83881670383280",
    ["mouse-pointer-click"] = "rbxassetid://107150227368485",
    ["palette"] = "rbxassetid://86350350950064",
    ["rabbit"] = "rbxassetid://98580518804206",
    ["radar"] = "rbxassetid://138528222906635",
    ["refresh-cw"] = "rbxassetid://138133190015277",
    ["rocket"] = "rbxassetid://87412317685854",
    ["rotate-cw"] = "rbxassetid://84183336178654",
    ["route"] = "rbxassetid://89968303228953",
    ["ruler"] = "rbxassetid://81432445547423",
    ["scan-eye"] = "rbxassetid://99244790601968",
    ["scan"] = "rbxassetid://123104789658180",
    ["settings"] = "rbxassetid://80758916183665",
    ["shield"] = "rbxassetid://110987169760162",
    ["shopping-cart"] = "rbxassetid://128420521375441",
    ["skull"] = "rbxassetid://137726256442333",
    ["sparkles"] = "rbxassetid://138635884129147",
    ["square"] = "rbxassetid://86304921356806",
    ["store"] = "rbxassetid://90338129673705",
    ["sun-medium"] = "rbxassetid://130278807964710",
    ["sword"] = "rbxassetid://124448418211665",
    ["target"] = "rbxassetid://87563802520297",
    ["timer"] = "rbxassetid://85473888890506",
    ["triangle-alert"] = "rbxassetid://125920361880643",
    ["type"] = "rbxassetid://133543553793564",
    ["user"] = "rbxassetid://81589895647169",
    ["user-round"] = "rbxassetid://136485052187963",
    ["users"] = "rbxassetid://115398113982385",
    ["wrench"] = "rbxassetid://112148279212860",
    ["x"] = "rbxassetid://110786993356448",
    ["zap"] = "rbxassetid://130551565616516",
}
local function iconAsset(name)
    if type(name) ~= "string" then return nil end
    local key = name
    local c = name:find(":", 1, true)
    if c then key = name:sub(c + 1) end
    return LUCIDE_ICONS[key]
end
local function iconLabel(parent, name, color, size)
    local asset = iconAsset(name)
    if not asset then return nil end
    return new("ImageLabel", {
        Size = UDim2.fromOffset(size or 12, size or 12),
        BackgroundTransparency = 1,
        Image = asset,
        ImageColor3 = color or T.Muted,
        ScaleType = Enum.ScaleType.Fit,
        AnchorPoint = Vector2.new(0, 0.5),
    }, parent)
end
local EDGE_KEEP = 70
local function clampToScreen(frame)
    local parent = frame.Parent
    local screen = parent and parent.AbsoluteSize or Vector2.new(0, 0)
    if screen.X <= 0 or screen.Y <= 0 then return end
    local size = frame.AbsoluteSize
    local pos = frame.Position
    local x = math.clamp(pos.X.Offset, -(size.X - EDGE_KEEP), screen.X - EDGE_KEEP)
    local y = math.clamp(pos.Y.Offset, -(size.Y - EDGE_KEEP), screen.Y - EDGE_KEEP)
    if x ~= pos.X.Offset or y ~= pos.Y.Offset then
        frame.Position = UDim2.new(pos.X.Scale, x, pos.Y.Scale, y)
    end
end

local function makeDraggable(frame, handle)
    local dragging, startInput, startPos
    PHUI:Connect(handle.InputBegan, function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging = true
            startInput = input.Position
            startPos = frame.Position
        end
    end)
    PHUI:Connect(UIS.InputChanged, function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
            local delta = input.Position - startInput
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
    PHUI:Connect(UIS.InputEnded, function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            if dragging then pcall(clampToScreen, frame) end
            dragging = false
        end
    end)
end

local notifyOrder = 0
function PHUI:Notify(opts)
    opts = opts or {}
    if not (PHUI.NotifyGui and PHUI.NotifyGui.Parent) then
        local parent = crimUIRoot()
        local gui = new("ScreenGui", {
            Name = "CrimNotify",
            ResetOnSpawn = false,
            DisplayOrder = 999,
            IgnoreGuiInset = true,
        }, parent)
        local stack = new("Frame", {
            Name = "Stack",
            Size = UDim2.new(0, 280, 1, -24),
            Position = UDim2.new(1, -292, 0, 12),
            BackgroundTransparency = 1,
        }, gui)
        local l = vlist(stack, 8)
        l.HorizontalAlignment = Enum.HorizontalAlignment.Right
        PHUI.NotifyGui, PHUI.NotifyStack = gui, stack
    end
    notifyOrder = notifyOrder + 1
    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = T.Card,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        LayoutOrder = -notifyOrder,
    }, PHUI.NotifyStack)
    corner(card, 8)
    stroke(card, T.Border)
    local iconW = 0
    if opts.Icon ~= nil then
        iconW = 16
        iconLabel(card, opts.Icon, T.Accent, 12)
            .Position = UDim2.fromOffset(10, 8)
    end
    new("Frame", {
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = T.Accent,
        BorderSizePixel = 0,
    }, card)
    local body = new("Frame", {
        Size = UDim2.new(1, -18 - iconW, 0, 0),
        Position = UDim2.fromOffset(12 + iconW, 8),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, card)
    local title = label(body, {
        Size = UDim2.new(1, 0, 0, 16),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = PHUI.FontBold,
        TextSize = 12,
        TextColor3 = T.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = tostring(opts.Title or "CRIM"),
    })
    local text = label(body, {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = PHUI.Font,
        TextSize = 11,
        TextColor3 = T.Muted,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Text = tostring(opts.Content or ""),
    })
    title.LayoutOrder = 1
    text.LayoutOrder = 2
    vlist(body, 3)
    new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, LayoutOrder = 3 }, body)
    local duration = tonumber(opts.Duration) or 4
    task.delay(duration, function()
        if not card.Parent then return end
        pcall(function()
            TweenService:Create(card, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
        end)
        task.wait(0.3)
        pcall(function() card:Destroy() end)
    end)
end

local orderCounter = 0
local function nextOrder()
    orderCounter = orderCounter + 1
    return orderCounter
end

local function toggleRow(parent, opts)
    local hasDesc = opts.Desc ~= nil
    local trackW = PHUI:sz(34)
    local trackH = PHUI:sz(18)
    local knobSize = trackH - PHUI:sz(4)
    local rowH = PHUI:sz(hasDesc and 44 or 32)
    local textPad = trackW + PHUI:sz(14)
    local row = new("TextButton", {
        Size = UDim2.new(1, 0, 0, rowH),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(),
    }, parent)
    local padLeft = 0
    if opts.Icon ~= nil then
        padLeft = PHUI:sz(20)
        iconLabel(row, opts.Icon, T.Muted, PHUI:sz(14))
            .Position = UDim2.new(0, 0, 0.5, 0)
    end
    label(row, {
        Size = UDim2.new(1, -textPad - padLeft, 0, hasDesc and PHUI:sz(15) or rowH),
        Position = UDim2.fromOffset(padLeft, hasDesc and 1 or 0),
        BackgroundTransparency = 1,
        Font = PHUI.Font,
        TextSize = 12,
        TextColor3 = T.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = tostring(opts.Title or ""),
    })
    if hasDesc then
        label(row, {
            Size = UDim2.new(1, -textPad - padLeft, 0, PHUI:sz(16)),
            Position = UDim2.fromOffset(padLeft, PHUI:sz(18)),
            BackgroundTransparency = 1,
            Font = PHUI.Font,
            TextSize = PHUI:font(11),
            TextColor3 = T.Muted,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            Text = tostring(opts.Desc),
        })
    end
    local track = new("Frame", {
        Size = UDim2.fromOffset(trackW, trackH),
        Position = UDim2.new(1, -trackW, 0, math.floor((rowH - trackH) / 2)),
        BackgroundColor3 = T.Off,
        BorderSizePixel = 0,
    }, row)
    corner(track, math.floor(trackH / 2))
    local knob = new("Frame", {
        Size = UDim2.fromOffset(knobSize, knobSize),
        Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = T.Text,
        BorderSizePixel = 0,
    }, track)
    corner(knob, math.floor(knobSize / 2))
    local state = opts.Value == true
    local el = { Value = state, Flag = opts.Flag }
    local function paint()
        track.BackgroundColor3 = state and T.Accent or T.Off
        knob.Position = UDim2.fromOffset(state and (trackW - knobSize - 2) or 2, 2)
    end
    function el:Set(value, silent)
        state = value == true
        self.Value = state
        paint()
        if self.Flag then PHUI.Flags[self.Flag] = state end
        PHUI:RequestSave(nil, self.Flag)
        if not silent and opts.Callback then pcall(opts.Callback, state) end
    end
    row.MouseButton1Click:Connect(function() el:Set(not state) end)
    row.MouseEnter:Connect(function() row.BackgroundTransparency = 0.96 end)
    row.MouseLeave:Connect(function() row.BackgroundTransparency = 1 end)
    paint()
    if opts.Flag then
        PHUI.Elements[opts.Flag] = el
        PHUI.Flags[opts.Flag] = state
    end
    return el
end

local function sliderRow(parent, opts)
    local spec = type(opts.Value) == "table" and opts.Value or { Min = 0, Max = 100, Default = tonumber(opts.Value) or 0 }
    local minValue = tonumber(spec.Min) or 0
    local maxValue = tonumber(spec.Max) or 100
    if maxValue <= minValue then maxValue = minValue + 1 end
    local step = tonumber(opts.Step) or 0
    local value = math.clamp(tonumber(spec.Default) or minValue, minValue, maxValue)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundTransparency = 1,
        LayoutOrder = nextOrder(),
    }, parent)
    label(row, {
        Size = UDim2.new(1, -70, 0, 16),
        Position = UDim2.fromOffset(0, 0),
        BackgroundTransparency = 1,
        Font = PHUI.Font,
        TextSize = 12,
        TextColor3 = T.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = tostring(opts.Title or ""),
    })
    if opts.Icon ~= nil then
        iconLabel(row, opts.Icon, T.Muted, PHUI:sz(13))
            .Position = UDim2.new(1, -80, 0.5, -8)
    end
    local valueLabel = label(row, {
        Size = UDim2.new(0, 64, 0, 16),
        Position = UDim2.new(1, -64, 0, 0),
        BackgroundTransparency = 1,
        Font = PHUI.FontBold,
        TextSize = 11,
        TextColor3 = T.Accent,
        TextXAlignment = Enum.TextXAlignment.Right,
    })
    local hit = new("TextButton", {
        Size = UDim2.new(1, 0, 0, PHUI:sz(26)),
        Position = UDim2.fromOffset(0, PHUI:sz(17)),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    }, row)
    local track = new("Frame", {
        Size = UDim2.new(1, -PHUI:sz(4), 0, PHUI:sz(5)),
        Position = UDim2.fromOffset(0, 28),
        BackgroundColor3 = T.Off,
        BorderSizePixel = 0,
    }, row)
    corner(track, 3)
    local fill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = T.Accent,
        BorderSizePixel = 0,
    }, track)
    corner(fill, 3)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(PHUI:sz(12), PHUI:sz(12)),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = T.Text,
        BorderSizePixel = 0,
    }, track)
    corner(knob, 6)
    local function fmt(v)
        if step >= 1 then return tostring(math.floor(v + 0.5)) end
        if step > 0 then return string.format("%.2f", v) end
        return string.format("%.2f", v)
    end
    local function paint()
        local alpha = (value - minValue) / (maxValue - minValue)
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        valueLabel.Text = fmt(value)
    end
    local el = { Value = value, Flag = opts.Flag }
    local function quantize(v)
        local n = tonumber(v) or value
        if step > 0 then
            n = math.floor((n - minValue) / step + 0.5) * step + minValue
        end
        return math.clamp(n, minValue, maxValue)
    end
    function el:Set(v, silent)
        value = quantize(v)
        self.Value = value
        paint()
        if self.Flag then PHUI.Flags[self.Flag] = value end
        PHUI:RequestSave(1.5, self.Flag)
        if not silent and opts.Callback then pcall(opts.Callback, value) end
    end
    local dragging = false
    local function fromX(x)
        local width = track.AbsoluteSize.X
        if width <= 0 then return end
        local alpha = math.clamp((x - track.AbsolutePosition.X) / width, 0, 1)
        el:Set(minValue + alpha * (maxValue - minValue))
    end
    local function scrollingParent()
        local node = row.Parent
        while node do
    
