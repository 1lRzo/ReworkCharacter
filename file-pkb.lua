--[[
    Venice UI Mover
    - Tecla padrão para abrir/fechar: RightControl (configurável abaixo)
    - "Selecionar": clique numa UI do jogo para selecioná-la
    - "Mover": arraste o mouse para reposicionar a UI selecionada
    - Setas do teclado movem 1px (Shift = 10px)
    - Botão flutuante aparece quando o menu está fechado
]]

local CONFIG = {
    ToggleKey = Enum.KeyCode.RightControl,
    NudgeStep = 1,
    NudgeStepFast = 10,
}

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LP = Players.LocalPlayer
local PG = LP and LP:WaitForChild("PlayerGui", 15)
if not PG then return end

local ACCENT  = Color3.fromRGB(110, 90, 255)
local ACCENT2 = Color3.fromRGB(60, 50, 130)
local BG      = Color3.fromRGB(18, 18, 24)
local BG2     = Color3.fromRGB(28, 28, 36)
local TXT     = Color3.fromRGB(235, 235, 245)
local DIM     = Color3.fromRGB(150, 150, 165)

local conns = {}
local function bind(sig, fn)
    local c = sig:Connect(fn)
    table.insert(conns, c)
    return c
end

local function new(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props or {}) do
        pcall(function() o[k] = v end)
    end
    if parent then pcall(function() o.Parent = parent end) end
    return o
end

--// GUI principal
local gui = new("ScreenGui", {
    Name = "VeniceMover_" .. tostring(math.random(1000, 9999)),
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 2 ^ 20,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
do
    local ok = pcall(function()
        gui.Parent = (function()
            local ok2, h = pcall(function() return gethui() end)
            if ok2 and h then return h end
            return game:GetService("CoreGui")
        end)()
    end)
    if not ok or not gui.Parent then gui.Parent = PG end
end

--// Botão flutuante
local toggleBtn = new("TextButton", {
    Size = UDim2.fromOffset(46, 46),
    Position = UDim2.new(0, 18, 0, 110),
    BackgroundColor3 = ACCENT,
    Text = "◫",
    TextSize = 22,
    TextColor3 = TXT,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 50,
}, gui)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, toggleBtn)

--// Janela
local main = new("Frame", {
    Size = UDim2.fromOffset(268, 404),
    Position = UDim2.new(0, 18, 0, 18),
    BackgroundColor3 = BG,
    BorderSizePixel = 0,
    ZIndex = 60,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, main)
new("UIStroke", { Color = Color3.fromRGB(58, 58, 78), Thickness = 1 }, main)

local header = new("Frame", {
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = BG2,
    BorderSizePixel = 0,
    ZIndex = 61,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, header)
new("Frame", { Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10),
    BackgroundColor3 = BG2, BorderSizePixel = 0, ZIndex = 61 }, header)

new("TextLabel", {
    Size = UDim2.new(1, -70, 1, 0), Position = UDim2.new(0, 10, 0, 0),
    BackgroundTransparency = 1, Text = "VENICE · UI MOVER",
    TextColor3 = TXT, TextSize = 12, Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 62,
}, header)

local minBtn = new("TextButton", {
    Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -54, 0, 5),
    BackgroundColor3 = BG, Text = "–", TextColor3 = TXT, TextSize = 14,
    Font = Enum.Font.GothamBold, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 62,
}, header)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, minBtn)

local closeBtn = new("TextButton", {
    Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -27, 0, 5),
    BackgroundColor3 = Color3.fromRGB(200, 55, 70), Text = "✕", TextColor3 = TXT,
    TextSize = 13, Font = Enum.Font.GothamBold, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 62,
}, header)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

--// Conteúdo
local body = new("Frame", {
    Size = UDim2.new(1, -20, 1, -44), Position = UDim2.new(0, 10, 0, 40),
    BackgroundTransparency = 1, ZIndex = 61,
}, main)

local function makeBtn(text, y, height, parent, color)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, height or 28), Position = UDim2.new(0, 0, 0, y),
        BackgroundColor3 = color or BG2, Text = text, TextColor3 = TXT, TextSize = 12,
        Font = Enum.Font.GothamBold, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 62,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, parent or body)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
    return b
end

local pickBtn = makeBtn("SELECIONAR UI (clique no jogo)", 0, 30, body, ACCENT2)
local moveBtn = makeBtn("MOVER: DESATIVADO", 36, 30, body, ACCENT2)

local infoLbl = new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 0, 72),
    BackgroundColor3 = BG2, Text = "Nenhuma UI selecionada", TextColor3 = DIM,
    TextSize = 11, Font = Enum.Font.Gotham, TextWrapped = true, ZIndex = 62,
    BorderSizePixel = 0,
}, body)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, infoLbl)

local rowA = new("Frame", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0, 108),
    BackgroundTransparency = 1, ZIndex = 62 }, body)
local rowB = new("Frame", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0, 138),
    BackgroundTransparency = 1, ZIndex = 62 }, body)

local function halfBtn(text, x, parent)
    local b = new("TextButton", {
        Size = UDim2.new(0.5, -3, 1, 0), Position = UDim2.new(x, x > 0 and 6 or 0, 0, 0),
        BackgroundColor3 = BG2, Text = text, TextColor3 = TXT, TextSize = 11,
        Font = Enum.Font.GothamBold, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 62,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
    return b
end

local hideBtn = halfBtn("OCULTAR", 0, rowA)
local restoreBtn = halfBtn("RESTAURAR", 0.5, rowA)
local deselectBtn = halfBtn("DESELECIONAR", 0, rowB)
local refreshBtn = halfBtn("ATUALIZAR LISTA", 0.5, rowB)

local searchBox = new("TextBox", {
    Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0, 172),
    BackgroundColor3 = BG2, Text = "", PlaceholderText = "filtrar por nome...",
    PlaceholderColor3 = DIM, TextColor3 = TXT, TextSize = 11, Font = Enum.Font.Gotham,
    ClearTextOnFocus = false, BorderSizePixel = 0, ZIndex = 62,
    TextXAlignment = Enum.TextXAlignment.Left,
}, body)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, searchBox)
new("UIPadding", { PaddingLeft = UDim.new(0, 8) }, searchBox)

local list = new("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 148), Position = UDim2.new(0, 0, 0, 206),
    BackgroundColor3 = BG2, BorderSizePixel = 0, ZIndex = 62,
    ScrollBarThickness = 4, CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, list)
new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4),
    PaddingRight = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, list)
new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, list)

--// Estado
local pickMode, moveMode = false, false
local selected, selectedOriginal

local function updateInfo()
    if selected and selected.Parent then
        local ok, pos = pcall(function() return selected.AbsolutePosition end)
        infoLbl.Text = selected.Name .. "  [" .. selected.ClassName .. "]"
        infoLbl.TextColor3 = TXT
    else
        infoLbl.Text = "Nenhuma UI selecionada"
        infoLbl.TextColor3 = DIM
    end
end

local function select(obj)
    selected = obj
    selectedOriginal = nil
    local ok, p = pcall(function() return obj.Position end)
    if ok then selectedOriginal = p end
    updateInfo()
end

local function deselect()
    selected, selectedOriginal = nil, nil
    updateInfo()
end

local function setPick(v)
    pickMode = v
    pickBtn.BackgroundColor3 = v and ACCENT or ACCENT2
    if v and moveMode then setMove(false) end
end

local function setMove(v)
    moveMode = v
    moveBtn.Text = v and "MOVER: ATIVADO" or "MOVER: DESATIVADO"
    moveBtn.BackgroundColor3 = v and ACCENT or ACCENT2
    if v and pickMode then setPick(false) end
end

--// Varredura de UIs
local function refreshList()
    for _, c in ipairs(list:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    local filter = string.lower(searchBox.Text)
    local found = {}
    for _, d in ipairs(PG:GetDescendants()) do
        if d:IsA("GuiObject") and d.Visible and not d:IsDescendantOf(gui) then
            local ok, scr = pcall(function()
                local s = d:FindFirstAncestorOfClass("ScreenGui")
                return s and s.Enabled
            end)
            if ok and scr and (filter == "" or string.find(string.lower(d.Name), filter, 1, true)) then
                table.insert(found, d)
            end
            if #found >= 150 then break end
        end
    end
    table.sort(found, function(a, b) return a.Name < b.Name end)
    for i, d in ipairs(found) do
        local b = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = BG, Text = d.Name,
            TextColor3 = TXT, TextSize = 10, Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false,
            BorderSizePixel = 0, LayoutOrder = i, TextTruncate = Enum.TextTruncate.AtEnd,
        }, list)
        new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
        new("UIPadding", { PaddingLeft = UDim.new(0, 6) }, b)
        b.MouseButton1Click:Connect(function() select(d); updateInfo() end)
    end
    if #found == 0 then
        new("TextLabel", {
            Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1,
            Text = "nenhuma UI encontrada", TextColor3 = DIM, TextSize = 10,
            Font = Enum.Font.Gotham,
        }, list)
    end
end

--// Arrastar o próprio menu
local dragMenu, dragStart, menuStart
bind(header.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragMenu, dragStart, menuStart = true, input.Position, main.Position
        bind(input.Changed, function()
            if input.UserInputState == Enum.UserInputState.End then dragMenu = false end
        end)
    end
end)

bind(UIS.InputChanged, function(input)
    if not dragMenu then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local d = input.Position - dragStart
        main.Position = UDim2.new(menuStart.X.Scale, menuStart.X.Offset + d.X,
            menuStart.Y.Scale, menuStart.Y.Offset + d.Y)
    end
end)

--// Arrastar o alvo
local dragObj, objStart, objPos
local function overMenu(p)
    for _, f in ipairs({ main, toggleBtn }) do
        if f and f.Visible then
            local a, s = f.AbsolutePosition, f.AbsoluteSize
            if p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y then
                return true
            end
        end
    end
    return false
end

local function hitTest(x, y)
    local ok, objs = pcall(function() return PG:GetGuiObjectsAtPosition(x, y) end)
    if not ok or not objs then return nil end
    for _, o in ipairs(objs) do
        if o:IsA("GuiObject") and o.Visible and not o:IsDescendantOf(gui)
            and o.AbsoluteSize.X > 4 and o.AbsoluteSize.Y > 4 then
            return o
        end
    end
    return nil
end

bind(UIS.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then return end
    local p = input.Position
    if overMenu(p) then return end

    if pickMode then
        local hit = hitTest(p.X, p.Y)
        if hit then select(hit); setPick(false) end
        return
    end

    if moveMode and selected and selected.Parent then
        dragObj = selected
        objStart = p
        objPos = selected.Position
        bind(input.Changed, function()
            if input.UserInputState == Enum.UserInputState.End then dragObj = nil end
        end)
    end
end)

bind(UIS.InputChanged, function(input)
    if not dragObj then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local d = input.Position - objStart
        pcall(function()
            dragObj.Position = UDim2.new(objPos.X.Scale, objPos.X.Offset + d.X,
                objPos.Y.Scale, objPos.Y.Offset + d.Y)
        end)
    end
end)

--// Teclas
bind(UIS.InputBegan, function(input, gpe)
    if UIS:GetFocusedTextBox() then return end
    if input.KeyCode == CONFIG.ToggleKey then
        main.Visible = not main.Visible
        toggleBtn.Visible = not main.Visible
        return
    end
    if not selected or not selected.Parent then return end
    local step = input.UserInputType == Enum.UserInputType.Keyboard and CONFIG.NudgeStep or 0
    if UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift) then
        step = CONFIG.NudgeStepFast
    end
    local dx, dy = 0, 0
    if input.KeyCode == Enum.KeyCode.Left then dx = -step end
    if input.KeyCode == Enum.KeyCode.Right then dx = step end
    if input.KeyCode == Enum.KeyCode.Up then dy = -step end
    if input.KeyCode == Enum.KeyCode.Down then dy = step end
    if dx ~= 0 or dy ~= 0 then
        pcall(function()
            selected.Position = UDim2.new(selected.Position.X.Scale, selected.Position.X.Offset + dx,
                selected.Position.Y.Scale, selected.Position.Y.Offset + dy)
        end)
    end
end)

--// Botões
pickBtn.MouseButton1Click:Connect(function() setPick(not pickMode) end)
moveBtn.MouseButton1Click:Connect(function() setMove(not moveMode) end)

hideBtn.MouseButton1Click:Connect(function()
    if not selected or not selected.Parent then return end
    selected.Visible = not selected.Visible
    hideBtn.Text = selected.Visible and "OCULTAR" or "MOSTRAR"
    updateInfo()
end)

restoreBtn.MouseButton1Click:Connect(function()
    if selected and selected.Parent and selectedOriginal then
        pcall(function() selected.Position = selectedOriginal end)
    end
end)

deselectBtn.MouseButton1Click:Connect(deselect)
refreshBtn.MouseButton1Click:Connect(refreshList)
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    task.delay(0.25, refreshList)
end)

minBtn.MouseButton1Click:Connect(function()
    main.Visible = false
    toggleBtn.Visible = true
end)
toggleBtn.MouseButton1Click:Connect(function()
    main.Visible = true
    toggleBtn.Visible = false
end)
closeBtn.MouseButton1Click:Connect(function()
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    gui:Destroy()
end)

--// Loop de manutenção
task.spawn(function()
    while gui.Parent do
        if selected and not selected.Parent then deselect() end
        task.wait(1)
    end
end)

bind(RunService.Heartbeat, function()
    if not gui.Parent then return end
    updateInfo()
end)

refreshList()
main.Visible = true
