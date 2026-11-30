local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "InterfaceBonita"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local function arredondar(objeto, raio)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, raio)
	corner.Parent = objeto
	return corner
end

local function contornar(objeto, cor, transparencia, espessura)
	local stroke = Instance.new("UIStroke")
	stroke.Color = cor
	stroke.Transparency = transparencia or 0
	stroke.Thickness = espessura or 1
	stroke.Parent = objeto
	return stroke
end

local painel = Instance.new("Frame")
painel.Name = "Painel"
painel.Size = UDim2.fromOffset(350, 235)
painel.Position = UDim2.new(0.5, -175, 0.5, -118)
painel.BackgroundColor3 = Color3.fromRGB(20, 23, 35)
painel.BorderSizePixel = 0
painel.Parent = gui
arredondar(painel, 18)
contornar(painel, Color3.fromRGB(110, 125, 255), 0.65, 1.4)

local gradientePainel = Instance.new("UIGradient")
gradientePainel.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 36, 55)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 20, 31)),
})
gradientePainel.Rotation = 35
gradientePainel.Parent = painel

local topo = Instance.new("Frame")
topo.Name = "Topo"
topo.Size = UDim2.new(1, 0, 0, 58)
topo.BackgroundTransparency = 1
topo.Parent = painel

-- Esta área serve para arrastar a janela.
local areaArrastavel = Instance.new("Frame")
areaArrastavel.Name = "AreaArrastavel"
areaArrastavel.Size = UDim2.new(1, -65, 1, 0)
areaArrastavel.BackgroundTransparency = 1
areaArrastavel.Active = true
areaArrastavel.Parent = topo

local icone = Instance.new("TextLabel")
icone.Size = UDim2.fromOffset(34, 34)
icone.Position = UDim2.fromOffset(18, 12)
icone.BackgroundColor3 = Color3.fromRGB(106, 92, 255)
icone.Text = "✦"
icone.TextColor3 = Color3.new(1, 1, 1)
icone.TextSize = 20
icone.Font = Enum.Font.GothamBold
icone.Parent = areaArrastavel
arredondar(icone, 11)

local titulo = Instance.new("TextLabel")
titulo.Position = UDim2.fromOffset(62, 10)
titulo.Size = UDim2.new(1, -70, 0, 22)
titulo.BackgroundTransparency = 1
titulo.Text = "CENTRAL DE CONTROLE"
titulo.TextColor3 = Color3.fromRGB(245, 246, 255)
titulo.TextSize = 14
titulo.Font = Enum.Font.GothamBold
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Parent = areaArrastavel

local subtitulo = Instance.new("TextLabel")
subtitulo.Position = UDim2.fromOffset(62, 31)
subtitulo.Size = UDim2.new(1, -70, 0, 17)
subtitulo.BackgroundTransparency = 1
subtitulo.Text = "Sua interface personalizada"
subtitulo.TextColor3 = Color3.fromRGB(150, 156, 180)
subtitulo.TextSize = 11
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextXAlignment = Enum.TextXAlignment.Left
subtitulo.Parent = areaArrastavel

local fechar = Instance.new("TextButton")
fechar.Name = "Fechar"
fechar.Size = UDim2.fromOffset(30, 30)
fechar.Position = UDim2.new(1, -44, 0, 14)
fechar.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
fechar.Text = "×"
fechar.TextColor3 = Color3.fromRGB(220, 222, 235)
fechar.TextSize = 22
fechar.Font = Enum.Font.Gotham
fechar.AutoButtonColor = false
fechar.Parent = topo
arredondar(fechar, 10)

local divisor = Instance.new("Frame")
divisor.Position = UDim2.fromOffset(18, 58)
divisor.Size = UDim2.new(1, -36, 0, 1)
divisor.BackgroundColor3 = Color3.fromRGB(70, 74, 96)
divisor.BackgroundTransparency = 0.55
divisor.BorderSizePixel = 0
divisor.Parent = painel

local statusBox = Instance.new("Frame")
statusBox.Position = UDim2.fromOffset(20, 78)
statusBox.Size = UDim2.new(1, -40, 0, 57)
statusBox.BackgroundColor3 = Color3.fromRGB(29, 33, 49)
statusBox.BorderSizePixel = 0
statusBox.Parent = painel
arredondar(statusBox, 12)
contornar(statusBox, Color3.fromRGB(100, 108, 145), 0.8, 1)

local statusDot = Instance.new("Frame")
statusDot.Position = UDim2.fromOffset(15, 21)
statusDot.Size = UDim2.fromOffset(12, 12)
statusDot.BackgroundColor3 = Color3.fromRGB(255, 115, 130)
statusDot.BorderSizePixel = 0
statusDot.Parent = statusBox
arredondar(statusDot, 99)

local statusTexto = Instance.new("TextLabel")
statusTexto.Position = UDim2.fromOffset(39, 9)
statusTexto.Size = UDim2.new(1, -50, 0, 20)
statusTexto.BackgroundTransparency = 1
statusTexto.Text = "Status"
statusTexto.TextColor3 = Color3.fromRGB(150, 156, 180)
statusTexto.TextSize = 11
statusTexto.Font = Enum.Font.Gotham
statusTexto.TextXAlignment = Enum.TextXAlignment.Left
statusTexto.Parent = statusBox

local statusValor = Instance.new("TextLabel")
statusValor.Position = UDim2.fromOffset(39, 27)
statusValor.Size = UDim2.new(1, -50, 0, 20)
statusValor.BackgroundTransparency = 1
statusValor.Text = "Desativado"
statusValor.TextColor3 = Color3.fromRGB(235, 236, 245)
statusValor.TextSize = 14
statusValor.Font = Enum.Font.GothamSemibold
statusValor.TextXAlignment = Enum.TextXAlignment.Left
statusValor.Parent = statusBox

local botao = Instance.new("TextButton")
botao.Name = "AtivarDesativar"
botao.Position = UDim2.fromOffset(20, 151)
botao.Size = UDim2.new(1, -40, 0, 45)
botao.BackgroundColor3 = Color3.fromRGB(104, 91, 255)
botao.Text = "Ativar"
botao.TextColor3 = Color3.new(1, 1, 1)
botao.TextSize = 14
botao.Font = Enum.Font.GothamBold
botao.AutoButtonColor = false
botao.Parent = painel
arredondar(botao, 12)

local gradienteBotao = Instance.new("UIGradient")
gradienteBotao.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(127, 105, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(76, 122, 255)),
})
gradienteBotao.Rotation = 0
gradienteBotao.Parent = botao

local rodape = Instance.new("TextLabel")
rodape.Position = UDim2.fromOffset(20, 204)
rodape.Size = UDim2.new(1, -40, 0, 18)
rodape.BackgroundTransparency = 1
rodape.Text = "Arraste pelo topo para mover"
rodape.TextColor3 = Color3.fromRGB(125, 131, 155)
rodape.TextSize = 10
rodape.Font = Enum.Font.Gotham
rodape.Parent = painel

local reabrir = Instance.new("TextButton")
reabrir.Name = "Reabrir"
reabrir.Size = UDim2.fromOffset(145, 42)
reabrir.Position = UDim2.new(0, 18, 0.5, -21)
reabrir.BackgroundColor3 = Color3.fromRGB(35, 39, 58)
reabrir.Text = "✦   Abrir interface"
reabrir.TextColor3 = Color3.fromRGB(240, 240, 255)
reabrir.TextSize = 13
reabrir.Font = Enum.Font.GothamSemibold
reabrir.Visible = false
reabrir.AutoButtonColor = false
reabrir.Parent = gui
arredondar(reabrir, 12)
contornar(reabrir, Color3.fromRGB(110, 125, 255), 0.55, 1)

local ativo = false

botao.Activated:Connect(function()
	ativo = not ativo

	if ativo then
		statusValor.Text = "Ativado"
		statusDot.BackgroundColor3 = Color3.fromRGB(89, 220, 155)
		botao.Text = "Desativar"
		gradienteBotao.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 105, 135)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 75, 110)),
		})

		-- Coloque aqui a ação do seu jogo para quando ativar.
	else
		statusValor.Text = "Desativado"
		statusDot.BackgroundColor3 = Color3.fromRGB(255, 115, 130)
		botao.Text = "Ativar"
		gradienteBotao.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(127, 105, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(76, 122, 255)),
		})

		-- Coloque aqui a ação do seu jogo para quando desativar.
	end
end)

botao.MouseEnter:Connect(function()
	TweenService:Create(botao, TweenInfo.new(0.15), {
		Size = UDim2.new(1, -36, 0, 47),
		Position = UDim2.fromOffset(18, 150),
	}):Play()
end)

botao.MouseLeave:Connect(function()
	TweenService:Create(botao, TweenInfo.new(0.15), {
		Size = UDim2.new(1, -40, 0, 45),
		Position = UDim2.fromOffset(20, 151),
	}):Play()
end)

fechar.Activated:Connect(function()
	painel.Visible = false
	reabrir.Visible = true
end)

reabrir.Activated:Connect(function()
	painel.Visible = true
	reabrir.Visible = false
end)

-- Arrastar com mouse ou toque.
local arrastando = false
local entradaMovimento
local pontoInicial
local posicaoInicial

areaArrastavel.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		arrastando = true
		pontoInicial = input.Position
		posicaoInicial = painel.Position

		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				arrastando = false
			end
		end)
	end
end)

areaArrastavel.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		entradaMovimento = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if arrastando and input == entradaMovimento then
		local deslocamento = input.Position - pontoInicial
		painel.Position = UDim2.new(
			posicaoInicial.X.Scale,
			posicaoInicial.X.Offset + deslocamento.X,
			posicaoInicial.Y.Scale,
			posicaoInicial.Y.Offset + deslocamento.Y
		)
	end
end)
