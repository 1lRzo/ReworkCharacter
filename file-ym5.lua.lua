--[[
    Venice Key Manager  v1.1
    - Captura key já salva (globais / arquivos do executor / código-fonte / requisição)
    - Gera key automaticamente (Luarmor / Panda)
    - Preenche, injeta e remove o key system do script
    - Skip: hooka as requisições e força KEY_VALID
]]

local function boot()
    local Players = game:GetService("Players")
    local HS = game:GetService("HttpService")
    local TS = game:GetService("TweenService")
    local UIS = game:GetService("UserInputService")
    local LP = Players.LocalPlayer

    local ACCENT  = Color3.fromRGB(124, 92, 255)
    local ACCENT2 = Color3.fromRGB(56, 189, 248)
    local BG      = Color3.fromRGB(13, 13, 18)
    local BG2     = Color3.fromRGB(21, 21, 29)
    local BG3     = Color3.fromRGB(29, 29, 40)
    local TXT     = Color3.fromRGB(232, 232, 240)
    local MUTED   = Color3.fromRGB(138, 138, 158)
    local GOOD    = Color3.fromRGB(74, 222, 128)
    local BAD     = Color3.fromRGB(248, 113, 113)
    local F  = Enum.Font.GothamMedium
    local FB = Enum.Font.GothamBold

    ---------------------------------------------------------------- util
    local req = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)

    local function httpGet(url, tries)
        for _ = 1, (tries or 1) do
            if req then
                local ok, r = pcall(req, { Url = url, Method = "GET" })
                if ok and r and (r.StatusCode == 200 or r.StatusCode == nil) then
                    return r.Body or r.body or ""
                end
            end
            local ok, r = pcall(function() return game:HttpGet(url) end)
            if ok and type(r) == "string" then return r end
            task.wait(0.4)
        end
        return nil
    end

    local function hwid()
        local ok, id = pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
        if ok and type(id) == "string" and #id > 8 then return id end
        for _, fn in ipairs({ "gethwid", "get_hwid" }) do
            local g = rawget(getfenv(), fn) or (syn and syn[fn])
            if type(g) == "function" then
                local o, v = pcall(g)
                if o and type(v) == "string" and #v > 5 then return v end
            end
        end
        return "venice-" .. tostring(LP.UserId) .. "-" .. tostring(math.random(1e6, 9e6))
    end

    local HWID = hwid()
    local STORE = "venice_keys.json"
    local keys = {}
    if writefile and readfile and isfile and isfile(STORE) then
        pcall(function() keys = HS:JSONDecode(readfile(STORE)) or {} end)
    end
    local function saveKeys()
        if writefile then pcall(writefile, STORE, HS:JSONEncode(keys)) end
    end

    ---------------------------------------------------------------- validação de key
    local function looksLikeKey(s)
        if type(s) ~= "string" then return false end
        if #s < 16 or #s > 72 then return false end
        if not s:match("^[%w_%-]+$") then return false end
        if s:match("^%d+$") then return false end
        if s:lower():find("http") or s:lower():find("loader") then return false end
        return true
    end

    ---------------------------------------------------------------- skip / hook
    local SKIP = true
    local captured = {}
    local refreshHarvest = function() end

    local function record(k, from)
        if not looksLikeKey(k) then return end
        for _, c in ipairs(captured) do if c.key == k then return end end
        captured[#captured + 1] = { key = k, from = from }
        toast("Key capturada (" .. from .. ")", GOOD)
        refreshHarvest()
    end

    local function fakeValid()
        return HS:JSONEncode({
            code = "KEY_VALID", message = "The provided key is valid.",
            data = { note = "Venice", auth_expire = os.time() + 86400, total_executions = 1 },
            success = true, valid = true, hwid = HWID, key = keys.luarmor or "VENICE",
        })
    end
    local function resp(body)
        return { StatusCode = 200, StatusMessage = "OK", Success = true, Body = body,
                 Headers = { ["Content-Type"] = "application/json" } }
    end
    local function shouldMock(url)
        return SKIP and type(url) == "string" and (
            url:find("luarmor%.net") or url:find("pandadevelopment") or url:find("pandauth") or
            url:find("keyauth") or url:find("check_key") or url:find("/auth") or url:find("getkey"))
    end
    local function intercept(url)
        if not shouldMock(url) then return nil end
        if url:find("sync") then
            return resp(HS:JSONEncode({ st = os.time(), cf = "VEN",
                nodes = { "https://us1-roblox-auth.luarmor.net/", "https://eu1-roblox-auth.luarmor.net/" } }))
        end
        return resp(fakeValid())
    end
    local function hookFn(name, isRequest)
        local orig = rawget(getfenv(), name) or (syn and syn[name])
        if type(orig) ~= "function" then return end
        local wrapped = function(a, b)
            local url = type(a) == "table" and (a.Url or a.url) or (type(a) == "string" and a) or ""
            local body = type(a) == "table" and (a.Body or a.body or "") or ""
            -- captura passiva de key na requisição real
            local k = url:match("[?&]key=([%w_%-]+)")
                or body:match('"key"%s*:%s*"([%w_%-]+)"')
                or body:match("[?&]?key=([%w_%-]+)")
            if k then record(k, "requisição") end
            local f = intercept(url)
            if f and isRequest then return f end
            if f and not isRequest then return f.Body end
            return orig(a, b)
        end
        pcall(function() getfenv()[name] = wrapped end)
        pcall(function() if hookfunction and orig then hookfunction(orig, wrapped) end end)
    end
    for _, n in ipairs({ "request", "http_request", "HttpGet" }) do hookFn(n, n ~= "HttpGet") end

    local function pushGlobals(k)
        for _, n in ipairs({ "script_key", "ScriptKey", "key", "Key", "KEY" }) do
            pcall(function() getfenv()[n] = k end)
            pcall(function() getgenv()[n] = k end)
        end
        pcall(function() getgenv().VeniceKey = k end)
    end

    ---------------------------------------------------------------- harvest
    local function scanGlobals()
        local out = {}
        local function look(t, depth, prefix)
            if type(t) ~= "table" or depth > 2 then return end
            for k, v in pairs(t) do
                local name = tostring(k)
                if type(v) == "string" and name:lower():find("key") and looksLikeKey(v) then
                    out[#out + 1] = { key = v, from = "global " .. prefix .. name }
                elseif type(v) == "table" then
                    look(v, depth + 1, prefix .. name .. ".")
                end
            end
        end
        pcall(look, getgenv(), 0, "")
        pcall(look, getfenv(), 0, "")
        return out
    end

    local function scanSource(src)
        local out = {}
        if type(src) ~= "string" then return out end
        for var, val in src:gmatch("([%w_%.%(%)%[%]'\"]-)%s*=%s*[\"']([%w_%-]+)[\"']") do
            if var:lower():find("key") and looksLikeKey(val) then
                out[#out + 1] = { key = val, from = "fonte: " .. var }
            end
        end
        for val in src:gmatch("[?&]key=([%w_%-]+)") do
            if looksLikeKey(val) then out[#out + 1] = { key = val, from = "fonte: url" } end
        end
        return out
    end

    local function scanFiles()
        local out = {}
        if not (listfiles and readfile) then return out end
        local files = {}
        pcall(function() for _, f in ipairs(listfiles()) do files[#files + 1] = f end end)
        pcall(function()
            if isfolder and isfolder("workspace") then
                for _, f in ipairs(listfiles("workspace")) do files[#files + 1] = "workspace/" .. f end
            end
        end)
        for _, f in ipairs(files) do
            local low = f:lower()
            local hit = low:find("key") or low:find("luarmor") or low:find("panda")
            if hit and (low:find("%.json$") or low:find("%.txt$") or low:find("%.lua$")) then
                local ok, c = pcall(readfile, f)
                if ok and type(c) == "string" then
                    local short = (f:match("[^/\\]+$") or f)
                    for v in c:gmatch('"([%w_%-]+)"') do
                        if looksLikeKey(v) then out[#out + 1] = { key = v, from = "arquivo " .. short } end
                    end
                    for v in c:gmatch("[%w_%-]+") do
                        if #v >= 24 and looksLikeKey(v) then
                            out[#out + 1] = { key = v, from = "arquivo " .. short }
                        end
                    end
                end
            end
        end
        return out
    end

    ---------------------------------------------------------------- providers
    local providers = {
        luarmor = {
            label = "Luarmor", field = "Script ID",
            url = function(id) return "https://api.luarmor.net/v3/keys/getkey?script_id=" .. id .. "&hwid=" .. HWID end,
            parse = function(body)
                local ok, j = pcall(HS.JSONDecode, HS, body)
                if ok and type(j) == "table" then
                    local k = j.key or (j.data and j.data.key) or j.script_key
                    if type(k) == "string" and #k >= 16 then return k end
                    if j.message and not j.key then return nil, tostring(j.message) end
                end
                local m = body:match("([%w_%-]+)")
                if m and #m == 32 then return m end
                local m2 = body:match('"([%w_%-]+)"')
                if m2 and #m2 >= 20 then return m2 end
                return nil, "resposta inesperada"
            end,
        },
        panda = {
            label = "Panda", field = "Service",
            url = function(id) return "https://pandadevelopment.net/getkey?service=" .. id .. "&hwid=" .. HWID end,
            parse = function(body)
                local k = body:match("^%s*([%w%-_]+)%s*$")
                if k and #k >= 8 and not k:lower():find("invalid") then return k end
                return nil, (body:gsub("%s+", " "):sub(1, 60))
            end,
        },
    }

    ---------------------------------------------------------------- UI
    local gui = Instance.new("ScreenGui")
    gui.Name = "VeniceKeyManager"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 999
    gui.IgnoreGuiInset = true
    local okg = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not okg then gui.Parent = LP:WaitForChild("PlayerGui") end

    local function mk(class, props, parent)
        local i = Instance.new(class)
        for k, v in pairs(props) do i[k] = v end
        if parent then i.Parent = parent end
        return i
    end
    local function corner(p, r) mk("UICorner", { CornerRadius = UDim.new(0, r or 10) }, p) end
    local function stroke(p, c, t)
        mk("UIStroke", { Color = c or BG3, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
    end
    local function grad(p, a, b, rot)
        local g = mk("UIGradient", { Rotation = rot or 0 }, p)
        g.Color = ColorSequence.new(a, b)
    end

    local main = mk("Frame", {
        Size = UDim2.fromOffset(470, 356), Position = UDim2.new(0.5, -235, 0.5, -178),
        BackgroundColor3 = BG, BorderSizePixel = 0, Parent = gui, Active = true,
    })
    corner(main, 14); stroke(main, Color3.fromRGB(48, 44, 74))
    local topbar = mk("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = ACCENT, BorderSizePixel = 0 }, main)
    corner(topbar, 14); grad(topbar, ACCENT, ACCENT2)

    mk("TextLabel", { Text = "VENICE  KEY  MANAGER", Font = FB, TextSize = 13, TextColor3 = TXT,
        BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 14), Size = UDim2.fromOffset(260, 18),
        TextXAlignment = Enum.TextXAlignment.Left }, main)
    mk("TextLabel", { Text = "captura  •  auto-key  •  inject  •  skip", Font = F, TextSize = 11,
        TextColor3 = MUTED, BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 32),
        Size = UDim2.fromOffset(320, 14), TextXAlignment = Enum.TextXAlignment.Left }, main)

    local close = mk("TextButton", { Text = "✕", Font = FB, TextSize = 14, TextColor3 = MUTED,
        BackgroundColor3 = BG2, Position = UDim2.new(1, -38, 0, 14), Size = UDim2.fromOffset(24, 24),
        AutoButtonColor = false }, main)
    corner(close, 7)
    close.MouseButton1Click:Connect(function() gui:Destroy() end)
    close.MouseEnter:Connect(function() close.TextColor3 = BAD end)
    close.MouseLeave:Connect(function() close.TextColor3 = MUTED end)

    do
        local drag, start, base
        topbar.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                drag, start, base = true, i.Position, main.Position
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - start
                main.Position = UDim2.new(base.X.Scale, base.X.Offset + d.X, base.Y.Scale, base.Y.Offset + d.Y)
            end
        end)
        UIS.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = false end
        end)
    end

    local tabbar = mk("Frame", { Position = UDim2.fromOffset(14, 54), Size = UDim2.fromOffset(442, 30), BackgroundTransparency = 1 }, main)
    mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, tabbar)

    local pages = mk("Frame", { Position = UDim2.fromOffset(14, 92), Size = UDim2.new(1, -28, 1, -106), BackgroundTransparency = 1 }, main)
    local function page()
        return mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, pages)
    end
    local pCap, pAuto, pKey, pRun = page(), page(), page(), page()

    local tabs = {}
    local function addTab(name, p)
        local b = mk("TextButton", { Text = name, Font = FB, TextSize = 11, TextColor3 = MUTED,
            BackgroundColor3 = BG2, Size = UDim2.fromOffset(96, 28), AutoButtonColor = false, Parent = tabbar })
        corner(b, 8)
        tabs[#tabs + 1] = { b = b, p = p }
        b.MouseButton1Click:Connect(function()
            for _, t in ipairs(tabs) do
                t.p.Visible = (t.p == p)
                t.b.TextColor3 = (t.p == p) and TXT or MUTED
                t.b.BackgroundColor3 = (t.p == p) and ACCENT or BG2
            end
        end)
    end
    addTab("Capturar", pCap)
    addTab("Auto Key", pAuto)
    addTab("Inserir Key", pKey)
    addTab("Executar", pRun)

    local function label(txt, y, col, size, parent)
        return mk("TextLabel", { Text = txt, Font = F, TextSize = size or 12, TextColor3 = col or MUTED,
            BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 16),
            TextXAlignment = Enum.TextXAlignment.Left, Parent = parent })
    end
    local function box(placeholder, y, parent)
        local holder = mk("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = BG2, Parent = parent })
        corner(holder, 8); stroke(holder, BG3)
        local tb = mk("TextBox", { Text = "", PlaceholderText = placeholder,
            PlaceholderColor3 = Color3.fromRGB(96, 96, 116), Font = F, TextSize = 12, TextColor3 = TXT,
            BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0),
            TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, Parent = holder })
        return tb, holder
    end
    local function button(txt, y, col, parent, h)
        local b = mk("TextButton", { Text = txt, Font = FB, TextSize = 12, TextColor3 = Color3.new(1, 1, 1),
            BackgroundColor3 = col or ACCENT, Position = UDim2.fromOffset(0, y),
            Size = UDim2.new(1, 0, 0, h or 32), AutoButtonColor = false, Parent = parent })
        corner(b, 8)
        b.MouseEnter:Connect(function()
            TS:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = (col or ACCENT):Lerp(Color3.new(1, 1, 1), 0.18) }):Play()
        end)
        b.MouseLeave:Connect(function()
            TS:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = col or ACCENT }):Play()
        end)
        return b
    end

    local toastHolder = mk("Frame", { Position = UDim2.new(1, -14, 1, -14), Size = UDim2.fromOffset(230, 120),
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1) }, gui)
    mk("UIListLayout", { Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom,
        HorizontalAlignment = Enum.HorizontalAlignment.Right }, toastHolder)
    function toast(txt, col)
        local t = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = BG2 }, toastHolder)
        corner(t, 8); stroke(t, col or ACCENT)
        mk("TextLabel", { Text = txt, Font = F, TextSize = 11, TextColor3 = TXT, BackgroundTransparency = 1,
            Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(10, 0),
            TextXAlignment = Enum.TextXAlignment.Left }, t)
        task.spawn(function() task.wait(2.4); pcall(function() t:Destroy() end) end)
    end

    ---------------------------------------------------------------- Capturar page
    label("Fontes de captura", 0, MUTED, 11, pCap)
    local srcRow = mk("Frame", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, pCap)
    mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, srcRow)
    local function miniBtn(txt, w, cb)
        local b = mk("TextButton", { Text = txt, Font = FB, TextSize = 10, TextColor3 = MUTED,
            BackgroundColor3 = BG2, Size = UDim2.fromOffset(w, 26), AutoButtonColor = false }, srcRow)
        corner(b, 7)
        b.MouseButton1Click:Connect(cb)
        return b
    end
    miniBtn("Ambiente", 78, function() refreshHarvest(scanGlobals()) end)
    miniBtn("Arquivos", 78, function() refreshHarvest(scanFiles()) end)
    miniBtn("Fonte", 60, function()
        local url = urlBox.Text:gsub("%s", "")
        if #url < 8 then toast("Coloque a URL na aba Executar", BAD); return end
        task.spawn(function()
            local s = httpGet(url, 1)
            if s then refreshHarvest(scanSource(s)) else toast("Falha ao baixar", BAD) end
        end)
    end)
    miniBtn("Tudo", 50, function()
        local all = {}
        for _, s in ipairs({ scanGlobals(), scanFiles() }) do
            for _, e in ipairs(s) do all[#all + 1] = e end
        end
        refreshHarvest(all)
    end)

    label("Keys encontradas", 54, MUTED, 11, pCap)
    local list = mk("ScrollingFrame", { Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 1, -72),
        BackgroundColor3 = BG2, BorderSizePixel = 0, ScrollBarThickness = 4,
        ScrollBarImageColor3 = ACCENT, CanvasSize = UDim2.new() }, pCap)
    corner(list, 8); stroke(list, BG3)
    local ll = mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    ll:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        list.CanvasSize = UDim2.fromOffset(0, ll.AbsoluteContentSize.Y + 8)
    end)
    local emptyLbl = mk("TextLabel", { Text = "nenhuma key capturada ainda", Font = F, TextSize = 11,
        TextColor3 = MUTED, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = list })

    local function addRow(entry)
        emptyLbl.Visible = false
        local row = mk("TextButton", { Text = "", Font = F, TextSize = 11, TextColor3 = TXT,
            BackgroundColor3 = BG3, Size = UDim2.new(1, -8, 0, 28), Position = UDim2.fromOffset(4, 0),
            AutoButtonColor = false, Parent = list })
        corner(row, 6)
        mk("TextLabel", { Text = entry.from, Font = F, TextSize = 9, TextColor3 = MUTED,
            BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0.45, 0, 1, 0),
            TextXAlignment = Enum.TextXAlignment.Left }, row)
        mk("TextLabel", { Text = entry.key:sub(1, 14) .. "…", Font = FB, TextSize = 10, TextColor3 = ACCENT2,
            BackgroundTransparency = 1, Position = UDim2.new(0.45, 0, 0, 0), Size = UDim2.new(0.38, 0, 1, 0),
            TextXAlignment = Enum.TextXAlignment.Left }, row)
        mk("TextLabel", { Text = "usar", Font = FB, TextSize = 10, TextColor3 = GOOD,
            BackgroundTransparency = 1, Position = UDim2.new(1, -44, 0, 0), Size = UDim2.fromOffset(40, 28) }, row)
        row.MouseButton1Click:Connect(function()
            keyBox.Text = entry.key
            keys.harvest = entry.key
            pushGlobals(entry.key)
            saveKeys()
            toast("Key aplicada", GOOD)
        end)
    end

    function refreshHarvest(extra)
        for _, c in ipairs(list:GetChildren()) do
            if c:IsA("TextButton") then c:Destroy() end
        end
        local seen, n = {}, 0
        local function push(e)
            if seen[e.key] then return end
            seen[e.key] = true
            n = n + 1
            addRow(e)
        end
        for _, e in ipairs(captured) do push(e) end
        for _, e in ipairs(extra or {}) do
            if not seen[e.key] then
                captured[#captured + 1] = e
                push(e)
            end
        end
        if n == 0 then emptyLbl.Visible = true; emptyLbl.Parent = list end
        toast(n .. " key(s) listada(s)", n > 0 and GOOD or MUTED)
    end

    ---------------------------------------------------------------- Auto Key page
    local provider = "luarmor"
    local statusLbl = label("Pronto.", 168, MUTED, 11, pAuto)

    label("Provedor", 0, MUTED, 11, pAuto)
    local provRow = mk("Frame", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, pAuto)
    mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, provRow)
    local provBtns = {}
    for name, p in pairs(providers) do
        local b = mk("TextButton", { Text = p.label, Font = FB, TextSize = 11, TextColor3 = MUTED,
            BackgroundColor3 = BG2, Size = UDim2.fromOffset(90, 26), AutoButtonColor = false }, provRow)
        corner(b, 7)
        provBtns[name] = b
        b.MouseButton1Click:Connect(function()
            provider = name
            for n, bb in pairs(provBtns) do
                bb.TextColor3 = (n == name) and TXT or MUTED
                bb.BackgroundColor3 = (n == name) and ACCENT or BG2
            end
            idBox.PlaceholderText = providers[name].field
        end)
    end
    provBtns.luarmor.TextColor3 = TXT
    provBtns.luarmor.BackgroundColor3 = ACCENT

    label("Identificador", 52, MUTED, 11, pAuto)
    local idBox = box("Script ID (ex: 3b2169cf...)", 70, pAuto)

    label("HWID", 108, MUTED, 11, pAuto)
    local hwidBox, hwidHolder = box("", 126, pAuto)
    hwidBox.Text = HWID
    hwidBox.TextEditable = false
    local copyB = mk("TextButton", { Text = "copiar", Font = F, TextSize = 10, TextColor3 = ACCENT2,
        BackgroundTransparency = 1, Position = UDim2.new(1, -56, 0, 0), Size = UDim2.fromOffset(48, 32) }, hwidHolder)
    copyB.MouseButton1Click:Connect(function() pcall(setclipboard, HWID); toast("HWID copiado", ACCENT2) end)

    button("Buscar Key automaticamente", 196, ACCENT, pAuto).MouseButton1Click:Connect(function()
        local id = idBox.Text:gsub("%s", "")
        if #id < 4 then statusLbl.Text = "Informe o identificador."; statusLbl.TextColor3 = BAD; return end
        statusLbl.Text = "Consultando " .. providers[provider].label .. "..."
        statusLbl.TextColor3 = MUTED
        task.spawn(function()
            local body = httpGet(providers[provider].url(id), 2)
            if not body then statusLbl.Text = "Falha de conexão."; statusLbl.TextColor3 = BAD; return end
            local k, msg = providers[provider].parse(body)
            if not k then statusLbl.Text = "Sem key: " .. tostring(msg or "?"); statusLbl.TextColor3 = BAD; return end
            keys[provider] = k; saveKeys(); pushGlobals(k); keyBox.Text = k
            statusLbl.Text = "Key obtida e aplicada."; statusLbl.TextColor3 = GOOD
            toast("Key gerada", GOOD)
        end)
    end)

    ---------------------------------------------------------------- Inserir Key page
    label("Key manual", 0, MUTED, 11, pKey)
    local keyBox = box("cole sua key aqui", 18, pKey)

    button("Aplicar key no script atual", 58, ACCENT, pKey).MouseButton1Click:Connect(function()
        local k = keyBox.Text:gsub("%s", "")
        if #k < 4 then toast("Key inválida", BAD); return end
        keys.manual = k; saveKeys(); pushGlobals(k)
        toast("Key aplicada globalmente", GOOD)
    end)
    button("Salvar key", 96, BG3, pKey).MouseButton1Click:Connect(function()
        local k = keyBox.Text:gsub("%s", "")
        if #k < 4 then toast("Key inválida", BAD); return end
        keys.saved = k; saveKeys(); toast("Key salva", GOOD)
    end)
    button("Deletar keys salvas", 134, Color3.fromRGB(120, 40, 48), pKey).MouseButton1Click:Connect(function()
        keys = {}; saveKeys(); keyBox.Text = ""; toast("Keys deletadas", BAD)
    end)

    label("Skip de key system", 176, MUTED, 11, pKey)
    local skipBtn = mk("TextButton", { Text = "", Font = FB, TextSize = 11, TextColor3 = TXT,
        BackgroundColor3 = BG3, Position = UDim2.fromOffset(0, 194), Size = UDim2.new(1, 0, 0, 30),
        AutoButtonColor = false }, pKey)
    corner(skipBtn, 8)
    local function drawSkip()
        skipBtn.Text = SKIP and "ATIVADO — requisições forçadas como válidas" or "DESATIVADO"
        skipBtn.BackgroundColor3 = SKIP and ACCENT or BG3
    end
    drawSkip()
    skipBtn.MouseButton1Click:Connect(function()
        SKIP = not SKIP; drawSkip(); toast(SKIP and "Skip ativado" or "Skip desativado", ACCENT)
    end)

    ---------------------------------------------------------------- Executar page
    label("URL / loadstring do script", 0, MUTED, 11, pRun)
    local urlBox = box("https://... .lua", 18, pRun)

    button("Colar do clipboard", 56, BG3, pRun).MouseButton1Click:Connect(function()
        local ok, c = pcall(getclipboard)
        if ok and type(c) == "string" then
            local u = c:match("HttpGet%(%s*[\"']([^\"']+)") or c:match("[\"'](https?://[^\"']+)")
            urlBox.Text = u or c
            toast("URL detectada", ACCENT2)
        else
            toast("Clipboard indisponível", BAD)
        end
    end)

    local function sanitize(src, k)
        local out = src:gsub("(script_key%s*=%s*[\"'])[^\"']*([\"'])", "%1" .. k .. "%2")
        if not out:find("script_key%s*=") then out = 'script_key = "' .. k .. '"\n' .. out end
        out = 'getgenv().script_key = "' .. k .. '"\n' .. out
        local lines = {}
        for line in (out .. "\n"):gmatch("(.-)\n") do
            local low = line:lower()
            local isKey = low:find("getkey") or low:find("get_key") or low:find("keysystem")
                or low:find("key_system") or low:find(":promptkey") or low:find("prompt key")
            local assigned = low:find("script_key%s*=") or low:find("getgenv%(%).script_key")
            if isKey and not assigned and not line:match("^%s*%-%-") then
                lines[#lines + 1] = "-- [venice] " .. line
            else
                lines[#lines + 1] = line
            end
        end
        return table.concat(lines, "\n")
    end

    button("Carregar e executar", 94, ACCENT, pRun).MouseButton1Click:Connect(function()
        local url = urlBox.Text:gsub("%s", "")
        if #url < 8 then toast("URL inválida", BAD); return end
        task.spawn(function()
            local src = httpGet(url, 2)
            if not src then toast("Falha ao baixar script", BAD); return end
            -- 1) key já salva  2) key no próprio fonte  3) globais/arquivos  4) fallback
            local k = keys.luarmor or keys.panda or keys.manual or keys.saved or keys.harvest
            if not k then
                local found = scanSource(src)
                if found[1] then
                    k = found[1].key
                    record(k, "fonte do script")
                end
            end
            if not k then
                local g = scanGlobals()
                if g[1] then k = g[1].key; record(k, g[1].from) end
            end
            k = k or "VENICE-FREE-KEY"
            pushGlobals(k)
            local final = sanitize(src, k)
            local ok, err = pcall(function()
                local fn = loadstring(final)
                if not fn then error("sintaxe inválida") end
                setfenv(fn, getfenv())
                fn()
            end)
            if ok then toast("Executado com key " .. k:sub(1, 8) .. "…", GOOD)
            else toast("Erro: " .. tostring(err):sub(1, 40), BAD) end
        end)
    end)

    label("Se o script já traz a key, a captura usa ela antes de gerar outra.", 132, MUTED, 10, pRun)

    tabs[1].b.MouseButton1Click:Fire()
    if keys.saved then keyBox.Text = keys.saved end
    local first = keys.harvest or keys.luarmor or keys.panda or keys.manual or keys.saved
    if first then pushGlobals(first) end
end

local ok, err = pcall(boot)
if not ok then warn("[Venice Key] " .. tostring(err)) end
