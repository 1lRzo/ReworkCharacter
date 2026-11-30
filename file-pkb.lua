--[[
    Venice Key Manager  v1.2
    - Captura key de scripts já executados / arquivos / globais / fonte / requisição
    - Download robusto com múltiplos fallbacks
    - Aba "Mover UI": arrasta QUALQUER interface, inclusive as criadas por código
    - Menu arrastável e minimizável
]]

local function boot()
    local Players = game:GetService("Players")
    local HS = game:GetService("HttpService")
    local TS = game:GetService("TweenService")
    local UIS = game:GetService("UserInputService")
    local CoreGui = game:GetService("CoreGui")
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

    ---------------------------------------------------------------- util / download
    local req = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)

    local function resolveUrl(u)
        if type(u) ~= "string" then return u end
        local inner = u:match("HttpGet%(%s*[\"']([^\"']+)") or u:match("[\"'](https?://[^\"']+)[\"']")
        return inner or u
    end

    local function httpGet(url, tries)
        url = resolveUrl(url)
        local headers = {
            ["User-Agent"] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Roblox/WinInet",
            ["Accept"] = "*/*",
        }
        local function good(b) return type(b) == "string" and #b > 0 end
        tries = tries or 2
        for attempt = 1, tries do
            if req then
                local ok, r = pcall(req, { Url = url, Method = "GET", Headers = headers })
                if ok and r then
                    local b = r.Body or r.body
                    if good(b) then return b end
                end
            end
            local ok, b = pcall(function() return game:HttpGet(url) end)
            if ok and good(b) then return b end
            local ok2, b2 = pcall(function() return game:HttpGetAsync(url) end)
            if ok2 and good(b2) then return b2 end
            if attempt == tries and req then
                local prox = "https://api.allorigins.win/raw?url=" .. HS:UrlEncode(url)
                local okp, rp = pcall(req, { Url = prox, Method = "GET" })
                if okp and rp then
                    local pb = rp.Body or rp.body
                    if good(pb) then return pb end
                end
            end
            task.wait(0.5)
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

    local function looksLikeKey(s)
        if type(s) ~= "string" then return false end
        if #s < 16 or #s > 72 then return false end
        if not s:match("^[%w_%-]+$") then return false end
        if s:match("^%d+$") then return false end
        if s:lower():find("http") or s:lower():find("loader") then return false end
        return true
    end

    ---------------------------------------------------------------- histórico de execução
    local history = {}
    local function addHistory(name, src)
        if type(src) ~= "string" or #src < 40 then return end
        for _, h in ipairs(history) do if h.src == src then return end end
        if #history >= 25 then table.remove(history, 1) end
        history[#history + 1] = { name = tostring(name):sub(1, 60), src = src }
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
            local k = url:match("[?&]key=([%w_%-]+)")
                or body:match('"key"%s*:%s*"([%w_%-]+)"')
            if k then record(k, "requisição") end
            local f = intercept(url)
            if f then return isRequest and f or f.Body end
            local r = orig(a, b)
            local out = isRequest and (type(r) == "table" and (r.Body or r.body) or nil) or r
            if type(out) == "string" and #out > 40 and (out:find("local ") or out:find("function")) then
                addHistory(url, out)
            end
            return r
        end
        pcall(function() getfenv()[name] = wrapped end)
        pcall(function() if hookfunction and orig then hookfunction(orig, wrapped) end end)
    end
    for _, n in ipairs({ "request", "http_request", "HttpGet" }) do hookFn(n, n ~= "HttpGet") end

    -- hook em loadstring: guarda o que o usuário executou
    do
        local oldLoad = loadstring or load
        if type(oldLoad) == "function" then
            local newLoad = function(src, chunk)
                if type(src) == "string" and #src > 40 then addHistory(chunk or "loadstring", src) end
                return oldLoad(src, chunk)
            end
            pcall(function() loadstring = newLoad; load = newLoad end)
            pcall(function() if hookfunction then hookfunction(oldLoad, newLoad) end end)
        end
    end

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

    local function scanSource(src, prefix)
        local out = {}
        if type(src) ~= "string" then return out end
        for var, val in src:gmatch("([%w_%.%(%)%[%]'\"]-)%s*=%s*[\"']([%w_%-]+)[\"']") do
            if var:lower():find("key") and looksLikeKey(val) then
                out[#out + 1] = { key = val, from = (prefix or "fonte") .. ": " .. var }
            end
        end
        for val in src:gmatch("[?&]key=([%w_%-]+)") do
            if looksLikeKey(val) then out[#out + 1] = { key = val, from = (prefix or "fonte") .. ": url" } end
        end
        return out
    end

    local function scanHistory()
        local out = {}
        for _, h in ipairs(history) do
            for _, e in ipairs(scanSource(h.src, "executado")) do
                e.from = e.from .. " (" .. h.name:sub(1, 22) .. ")"
                out[#out + 1] = e
            end
        end
        return out
    end

    local function scanFiles()
        local out = {}
        if not (listfiles and readfile) then return out end
        local files, roots = {}, { "" }
        if isfolder then
            for _, d in ipairs({ "workspace", "autoexec", "scripts", "Scripts", "plugins" }) do
                if isfolder(d) then roots[#roots + 1] = d end
            end
        end
        for _, root in ipairs(roots) do
            pcall(function()
                for _, f in ipairs(listfiles(root)) do
                    files[#files + 1] = (root ~= "" and (root .. "/") or "") .. f
                end
            end)
        end
        for _, f in ipairs(files) do
            local low = f:lower()
            local hit = low:find("key") or low:find("luarmor") or low:find("panda") or low:find("%.lua$")
            if hit and (low:find("%.json$") or low:find("%.txt$") or low:find("%.lua$")) then
                local ok, c = pcall(readfile, f)
                if ok and type(c) == "string" then
                    local short = (f:match("[^/\\]+$") or f)
                    if low:find("%.lua$") then
                        for _, e in ipairs(scanSource(c, "script")) do
                            e.from = e.from .. " (" .. short:sub(1, 20) .. ")"
                            out[#out + 1] = e
                        end
                    else
                        for v in c:gmatch('"([%w_%-]+)"') do
                            if looksLikeKey(v) then out[#out + 1] = { key = v, from = "arquivo " .. short } end
                        end
                        for v in c:gmatch("[%w_%-]+") do
                            if #v >= 24 and looksLikeKey(v) then out[#out + 1] = { key = v, from = "arquivo " .. short } end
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
    local okg = pcall(function() gui.Parent = CoreGui end)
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
        Size = UDim2.fromOffset(470, 360), Position = UDim2.new(0.5, -235, 0.5, -180),
        BackgroundColor3 = BG, BorderSizePixel = 0, Parent = gui, Active = true, ClipsDescendants = true,
    })
    corner(main, 14); stroke(main, Color3.fromRGB(48, 44, 74))
    local topbar = mk("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = ACCENT, BorderSizePixel = 0 }, main)
    corner(topbar, 14); grad(topbar, ACCENT, ACCENT2)

    local title = mk("TextLabel", { Text = "VENICE  KEY  MANAGER", Font = FB, TextSize = 13, TextColor3 = TXT,
        BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 14), Size = UDim2.fromOffset(260, 18),
        TextXAlignment = Enum.TextXAlignment.Left }, main)
    local sub = mk("TextLabel", { Text = "captura  •  auto-key  •  inject  •  mover ui", Font = F, TextSize = 11,
        TextColor3 = MUTED, BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 32),
        Size = UDim2.fromOffset(320, 14), TextXAlignment = Enum.TextXAlignment.Left }, main)

    -- alça de arraste cobrindo o cabeçalho
    local handle = mk("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, ZIndex = 2 }, main)

    local btnClose = mk("TextButton", { Text = "✕", Font = FB, TextSize = 14, TextColor3 = MUTED,
        BackgroundColor3 = BG2, Position = UDim2.new(1, -38, 0, 14), Size = UDim2.fromOffset(24, 24),
        AutoButtonColor = false, ZIndex = 3 }, main)
    corner(btnClose, 7)
    local btnMin = mk("TextButton", { Text = "—", Font = FB, TextSize = 14, TextColor3 = MUTED,
        BackgroundColor3 = BG2, Position = UDim2.new(1, -68, 0, 14), Size = UDim2.fromOffset(24, 24),
        AutoButtonColor = false, ZIndex = 3 }, main)
    corner(btnMin, 7)
    btnClose.MouseButton1Click:Connect(function() gui:Destroy() end)
    btnClose.MouseEnter:Connect(function() btnClose.TextColor3 = BAD end)
    btnClose.MouseLeave:Connect(function() btnClose.TextColor3 = MUTED end)
    btnMin.MouseEnter:Connect(function() btnMin.TextColor3 = ACCENT end)
    btnMin.MouseLeave:Connect(function() btnMin.TextColor3 = MUTED end)

    do
        local drag, start, base
        handle.InputBegan:Connect(function(i)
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
    mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5) }, tabbar)

    local pages = mk("Frame", { Position = UDim2.fromOffset(14, 92), Size = UDim2.new(1, -28, 1, -106), BackgroundTransparency = 1 }, main)
    local function page()
        return mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, pages)
    end
    local pCap, pAuto, pKey, pMv, pRun = page(), page(), page(), page(), page()

    -- minimizar
    local minimized = false
    local function setMin(v)
        minimized = v
        TS:Create(main, TweenInfo.new(0.18), { Size = v and UDim2.fromOffset(220, 40) or UDim2.fromOffset(470, 360) }):Play()
        tabbar.Visible = not v
        pages.Visible = not v
        sub.Visible = not v
        btnMin.Text = v and "▢" or "—"
    end
    btnMin.MouseButton1Click:Connect(function() setMin(not minimized) end)
    title.InputBegan:Connect(function(i)
        if minimized and i.UserInputType == Enum.UserInputType.MouseButton1 then setMin(false) end
    end)

    local tabs = {}
    local function addTab(name, p)
        local b = mk("TextButton", { Text = name, Font = FB, TextSize = 11, TextColor3 = MUTED,
            BackgroundColor3 = BG2, Size = UDim2.fromOffset(80, 28), AutoButtonColor = false, Parent = tabbar })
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
    addTab("Inserir", pKey)
    addTab("Mover UI", pMv)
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

    ---------------------------------------------------------------- Capturar
    label("Fontes de captura", 0, MUTED, 11, pCap)
    local srcRow = mk("Frame", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, pCap)
    mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5) }, srcRow)
    local function miniBtn(txt, w, cb)
        local b = mk("TextButton", { Text = txt, Font = FB, TextSize = 10, TextColor3 = MUTED,
            BackgroundColor3 = BG2, Size = UDim2.fromOffset(w, 26), AutoButtonColor = false }, srcRow)
        corner(b, 7)
        b.MouseButton1Click:Connect(cb)
        return b
    end
    miniBtn("Ambiente", 74, function() refreshHarvest(scanGlobals()) end)
    miniBtn("Arquivos", 72, function() refreshHarvest(scanFiles()) end)
    miniBtn("Executados", 80, function() refreshHarvest(scanHistory()) end)
    miniBtn("Fonte", 56, function()
        local url = urlBox.Text:gsub("%s", "")
        if #url < 8 then toast("Coloque a URL na aba Executar", BAD); return end
        task.spawn(function()
            local s = httpGet(url, 2)
            if s then refreshHarvest(scanSource(s, "fonte")) else toast("Falha ao baixar", BAD) end
        end)
    end)
    miniBtn("Tudo", 44, function()
        local all = {}
        for _, s in ipairs({ scanGlobals(), scanHistory(), scanFiles() }) do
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
        mk("TextLabel", { Text = entry.from:sub(1, 26), Font = F, TextSize = 9, TextColor3 = MUTED,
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
            if not seen[e.key] then captured[#captured + 1] = e; push(e) end
        end
        emptyLbl.Visible = (n == 0)
        toast(n .. " key(s) listada(s)", n > 0 and GOOD or MUTED)
    end

    ---------------------------------------------------------------- Auto Key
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

    ---------------------------------------------------------------- Inserir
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

    ---------------------------------------------------------------- Mover UI
    local MOVER = false
    local moverBtn = button("", 0, BG3, pMv, 34)
    local function drawMover()
        moverBtn.Text = MOVER and "ATIVO — clique e arraste qualquer UI" or "DESATIVADO — clique para ativar"
        moverBtn.BackgroundColor3 = MOVER and ACCENT or BG3
    end
    drawMover()
    moverBtn.MouseButton1Click:Connect(function()
        MOVER = not MOVER
        drawMover()
        toast(MOVER and "Modo mover ativado" or "Modo mover desativado", ACCENT)
    end)

    label("Elementos por vez: pega o que estiver no topo do cursor.", 44, MUTED, 10, pMv)
    local coreToggle = mk("TextButton", { Text = "", Font = FB, TextSize = 11, TextColor3 = TXT,
        BackgroundColor3 = ACCENT, Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 30),
        AutoButtonColor = false }, pMv)
    corner(coreToggle, 8)
    local useCore = true
    local function drawCore()
        coreToggle.Text = "Incluir CoreGui: " .. (useCore and "SIM" or "NÃO")
        coreToggle.BackgroundColor3 = useCore and ACCENT2 or BG3
    end
    drawCore()
    coreToggle.MouseButton1Click:Connect(function() useCore = not useCore; drawCore() end)

    button("Destravar todas as UIs do jogo", 100, BG3, pMv).MouseButton1Click:Connect(function()
        local n = 0
        local function unlock(root)
            for _, o in ipairs(root:GetDescendants()) do
                if o:IsA("GuiObject") then
                    pcall(function()
                        o.Active = true
                        o.ClipsDescendants = false
                        if o:IsA("TextButton") or o:IsA("ImageButton") then o.Draggable = true end
                    end)
                    n = n + 1
                end
            end
        end
        pcall(unlock, LP:FindFirstChild("PlayerGui"))
        pcall(unlock, CoreGui)
        toast(n .. " elementos destravados", GOOD)
    end)

    label("Dica: arraste pelo próprio menu também — ele é livre.", 140, MUTED, 10, pMv)

    local function guiAt(x, y)
        local found
        local function scan(root)
            local ok, objs = pcall(function() return root:GetGuiObjectsAtPosition(x, y) end)
            if not ok or not objs then return end
            for _, o in ipairs(objs) do
                if o:IsA("GuiObject") and o.Visible and o.AbsoluteSize.X > 4 then found = o end
            end
        end
        pcall(scan, LP:FindFirstChild("PlayerGui"))
        if useCore then pcall(scan, CoreGui) end
        return found
    end

    local dTarget, dOff, dParentAbs
    UIS.InputBegan:Connect(function(i)
        if not MOVER then return end
        if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local t = guiAt(i.Position.X, i.Position.Y)
        if not t or t:IsDescendantOf(main) then return end
        dTarget = t
        dOff = Vector2.new(i.Position.X - t.AbsolutePosition.X, i.Position.Y - t.AbsolutePosition.Y)
        dParentAbs = t.Parent and t.Parent.AbsolutePosition or Vector2.new()
        pcall(function()
            t.AnchorPoint = Vector2.new(0, 0)
            t.Position = UDim2.fromOffset(t.AbsolutePosition.X - dParentAbs.X, t.AbsolutePosition.Y - dParentAbs.Y)
        end)
        toast("Movendo: " .. t.Name, ACCENT2)
    end)
    UIS.InputChanged:Connect(function(i)
        if not MOVER or not dTarget then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        pcall(function()
            dTarget.Position = UDim2.fromOffset(
                i.Position.X - dOff.X - dParentAbs.X,
                i.Position.Y - dOff.Y - dParentAbs.Y
            )
        end)
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dTarget = nil
        end
    end)

    ---------------------------------------------------------------- Executar
    label("URL / loadstring do script", 0, MUTED, 11, pRun)
    local urlBox = box("https://... .lua", 18, pRun)

    button("Colar do clipboard", 56, BG3, pRun).MouseButton1Click:Connect(function()
        local ok, c = pcall(getclipboard)
        if ok and type(c) == "string" then
            urlBox.Text = resolveUrl(c)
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
            local src = httpGet(url, 3)
            if not src then toast("Falha ao baixar script", BAD); return end
            -- segue wrapper loadstring de um nível
            local inner = src:match("^%s*loadstring%(game:HttpGet%(%s*[\"']([^\"']+)")
            if inner and not src:find("function") then
                local s2 = httpGet(inner, 2)
                if s2 then src = s2 end
            end
            addHistory(url, src)
            local k = keys.luarmor or keys.panda or keys.manual or keys.saved or keys.harvest
            if not k then
                local found = scanSource(src, "fonte")
                if found[1] then k = found[1].key; record(k, "fonte do script") end
            end
            if not k then
                local g = scanGlobals()
                if g[1] then k = g[1].key; record(k, g[1].from) end
            end
            k = k or "VENICE-FREE-KEY"
            pushGlobals(k)
            local ok, err = pcall(function()
                local fn = loadstring(sanitize(src, k))
                if not fn then error("sintaxe inválida") end
                setfenv(fn, getfenv())
                fn()
            end)
            if ok then toast("Executado com " .. k:sub(1, 8) .. "…", GOOD)
            else toast("Erro: " .. tostring(err):sub(1, 40), BAD) end
        end)
    end)

    label("Falhou? rode o script, depois use Capturar > Executados.", 132, MUTED, 10, pRun)

    tabs[1].b.MouseButton1Click:Fire()
    if keys.saved then keyBox.Text = keys.saved end
    local first = keys.harvest or keys.luarmor or keys.panda or keys.manual or keys.saved
    if first then pushGlobals(first) end
end

local ok, err = pcall(boot)
if not ok then warn("[Venice Key] " .. tostring(err)) end
