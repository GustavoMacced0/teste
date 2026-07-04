local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local BadgeService = game:GetService("BadgeService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local hrp = character:WaitForChild("HumanoidRootPart")

-- Configurações Iniciais de Movimento
local isFlying = false
local isBoosting = false
local flySpeed = 50
local boostSpeed = 150
local boostDuration = 0.3
local boostCooldown = 1
local lastBoostTime = 0

-- Variáveis das Funções de Velocidade e Pulo
local speedActive = false
local customWalkSpeed = 50
local jumpActive = false
local customJumpPower = 50

-- Variáveis das Funções de Vida
local healthActive = false
local customHealthValue = 100

-- Variáveis de Fake Lag
local fakeLagActive = false
local fakeLagValue = 1000 -- em milissegundos (ex: 1000ms = 1s de lag)
local physicalLagActive = false
local physicalLagDelay = 0.3

-- Variáveis de Especiais / Proteções
local antiRespawnActive = false
local lastAliveCFrame = nil

-- ========================================== --
-- SISTEMA DE GAMEPASS & PRODUTO SPOOFER
-- ========================================== --
local spoofedItems = {}
local gpContainer

local function rebuildGamepassUI()
	if not gpContainer then return end

	-- Limpa os itens antigos da lista para redesenhar
	for _, child in ipairs(gpContainer:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end

	-- Desenha os itens registrados
	for id, item in pairs(spoofedItems) do
		local itemFrame = Instance.new("Frame")
		itemFrame.Size = UDim2.new(1, 0, 0, 42)
		itemFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
		itemFrame.Parent = gpContainer
		local cIF = Instance.new("UICorner")
		cIF.CornerRadius = UDim.new(0, 6)
		cIF.Parent = itemFrame

		local itemLabel = Instance.new("TextLabel")
		itemLabel.Size = UDim2.new(1, -110, 1, 0)
		itemLabel.Position = UDim2.new(0, 10, 0, 0)
		itemLabel.BackgroundTransparency = 1

		local typeStr = "GP"
		if item.Type == Enum.InfoType.Product then
			typeStr = "Prod"
		elseif item.Type == Enum.InfoType.Asset then
			typeStr = "Asset"
		elseif item.Type == "Badge" then
			typeStr = "Badge"
		end

		itemLabel.Text = string.format("%s (%s)\nID: %d", item.Name, typeStr, id)
		itemLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		itemLabel.Font = Enum.Font.GothamBold
		itemLabel.TextSize = 10
		itemLabel.TextXAlignment = Enum.TextXAlignment.Left
		itemLabel.Parent = itemFrame

		local toggleBtn = Instance.new("TextButton")
		toggleBtn.Size = UDim2.new(0, 90, 0, 28)
		toggleBtn.Position = UDim2.new(1, -100, 0.5, -14)
		toggleBtn.BackgroundColor3 = item.Active and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
		toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		toggleBtn.Text = item.Active and "ATIVADO" or "DESATIVADO"
		toggleBtn.Font = Enum.Font.GothamBold
		toggleBtn.TextSize = 10
		toggleBtn.Parent = itemFrame
		local cTB = Instance.new("UICorner")
		cTB.CornerRadius = UDim.new(0, 6)
		cTB.Parent = toggleBtn

		toggleBtn.MouseButton1Click:Connect(function()
			item.Active = not item.Active
			toggleBtn.BackgroundColor3 = item.Active and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
			toggleBtn.Text = item.Active and "ATIVADO" or "DESATIVADO"
			print(string.format("[Gamepass Spoofer] Status de %s (%d) definido para: %s", item.Name, id, tostring(item.Active)))
		end)
	end
end

-- Função principal do Spoofer de Itens
local function Gamepass(name, id, infoType, defaultState)
	id = tonumber(id)
	if not id then return end
	spoofedItems[id] = { 
		Name = name, 
		Type = infoType or Enum.InfoType.GamePass, 
		Active = (defaultState ~= nil and defaultState or false) 
	}
	rebuildGamepassUI()
end

-- Registro do item solicitado por padrão (Cursed King)
Gamepass("Cursed King", 3600227863, Enum.InfoType.Product, false)

-- Função auxiliar para extrair coordenadas de um texto flexível
local function parseCoords(text)
	text = text:gsub("[%[%]%{%}%(%)%a%.:=]", "") -- Remove letras e formatações comuns
	local coords = {}
	for num in text:gmatch("[%-%d%.]+") do
		table.insert(coords, tonumber(num))
	end
	if #coords >= 3 then 
		return Vector3.new(coords[1], coords[2], coords[3]) 
	end
	return nil
end

-- Atualização das referências do personagem ao renascer e retorno de posição segura
local function updateCharacterRefs(char)
	character = char
	humanoid = char:WaitForChild("Humanoid")
	hrp = char:WaitForChild("HumanoidRootPart")

	if isFlying then 
		isFlying = false 
		pcall(function()
			humanoid.PlatformStand = false 
		end)
	end
end

player.CharacterAdded:Connect(function(char)
	updateCharacterRefs(char)

	-- Anti-Respawn Robustecido: Retorna ao ponto salvo com ancoragem de segurança para carregar mapa
	if antiRespawnActive and lastAliveCFrame then
		task.spawn(function()
			local newHrp = char:WaitForChild("HumanoidRootPart", 10)
			local newHumanoid = char:WaitForChild("Humanoid", 10)
			if newHrp and newHumanoid then
				pcall(function()
					newHrp.Anchored = true -- Força o servidor a carregar as redondezas antes do desancoramento
				end)
				pcall(function()
					player:RequestStreamAroundAsync(lastAliveCFrame.Position)
				end)
				task.wait(0.2)

				-- Mantém posição estabilizada por alguns frames
				for i = 1, 10 do
					pcall(function()
						if newHrp and newHrp.Parent then
							newHrp.CFrame = lastAliveCFrame
							newHrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
						end
					end)
					RunService.Heartbeat:Wait()
				end

				pcall(function()
					if newHrp and newHrp.Parent then
						newHrp.Anchored = false
					end
				end)
			end
		end)
	end
end)

-- Loop de salvamento de posição segura ativa, Anti-Void e estabilidade de física
RunService.Heartbeat:Connect(function()
	pcall(function()
		if not hrp or not hrp.Parent or not humanoid or humanoid.Health <= 0 then return end
		local destroyHeight = workspace.FallenPartsDestroyHeight or -500
		local currentPos = hrp.Position

		if antiRespawnActive then
			-- Proteção de Queda Livre / Void (Evita morrer e ter que esperar renascer)
			if currentPos.Y < (destroyHeight + 35) and lastAliveCFrame then
				hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				hrp.CFrame = lastAliveCFrame
			end
		else
			-- Só salva a posição se o jogador estiver fora da zona de destruição do void
			if currentPos.Y > (destroyHeight + 50) then
				lastAliveCFrame = hrp.CFrame
			end
		end

		-- Mantém ancorado se morreu mas o Anti-Respawn estiver ativo (evita cair no limbo)
		if antiRespawnActive and lastAliveCFrame then
			if humanoid.Health <= 0 then
				hrp.Anchored = true
				hrp.CFrame = lastAliveCFrame
			end
		end
	end)
end)

-- Loop de aplicação e estabilização de Vida Customizada
RunService.Heartbeat:Connect(function()
	if healthActive and humanoid and humanoid.Health > 0 then
		pcall(function()
			if humanoid.MaxHealth ~= customHealthValue then
				humanoid.MaxHealth = customHealthValue
			end
			if humanoid.Health ~= customHealthValue then
				humanoid.Health = customHealthValue
			end
		end)
	end
end)

-- ========================================== --
-- CRIAÇÃO DA INTERFACE GRÁFICA (GUI)
-- ========================================== --
local PlayerGui = player:WaitForChild("PlayerGui")

if PlayerGui:FindFirstChild("FlyMenuGui") then
	PlayerGui.FlyMenuGui:Destroy()
end

-- Seleciona o container mais seguro para evitar varredura de UI por parte de scripts do jogo
local targetParent = PlayerGui
local successParent, safeParent = pcall(function()
	if gethui then
		return gethui()
	else
		local coreGui = game:GetService("CoreGui")
		if coreGui then return coreGui end
	end
end)
if successParent and safeParent then
	targetParent = safeParent
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FlyMenuGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = targetParent

-- Botão de Abrir Menu
local openBtn = Instance.new("TextButton")
openBtn.Size = UDim2.new(0, 110, 0, 40)
openBtn.Position = UDim2.new(0, 15, 0.5, -20)
openBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
openBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
openBtn.Text = "Abrir Menu"
openBtn.Font = Enum.Font.GothamBold
openBtn.TextSize = 13
openBtn.Parent = screenGui
local openCorner = Instance.new("UICorner")
openCorner.CornerRadius = UDim.new(0, 6)
openCorner.Parent = openBtn

-- Frame Principal do Menu (Horizontalizado)
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 500, 0, 320)
mainFrame.Position = UDim2.new(0.5, -250, 0.5, -160)
mainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
mainFrame.ClipsDescendants = false
mainFrame.Visible = false
mainFrame.Parent = screenGui
local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 8)
mainCorner.Parent = mainFrame

-- Barra de Título (Usada para arrastar)
local title = Instance.new("Frame")
title.Size = UDim2.new(1, 0, 0, 35)
title.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
title.Active = true
title.Parent = mainFrame
local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 8)
titleCorner.Parent = title

-- Texto do Título
local titleText = Instance.new("TextLabel")
titleText.Size = UDim2.new(1, -60, 1, 0)
titleText.Position = UDim2.new(0, 12, 0, 0)
titleText.BackgroundTransparency = 1
titleText.TextColor3 = Color3.fromRGB(240, 240, 240)
titleText.Text = "Painel de Voo & Utilidades"
titleText.Font = Enum.Font.GothamBold
titleText.TextSize = 13
titleText.TextXAlignment = Enum.TextXAlignment.Left
titleText.Parent = title

local titlePatch = Instance.new("Frame")
titlePatch.Size = UDim2.new(1, 0, 0, 8)
titlePatch.Position = UDim2.new(0, 0, 1, -8)
titlePatch.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
titlePatch.BorderSizePixel = 0
titlePatch.ZIndex = 1
titlePatch.Parent = title

-- Botão Fechar (X)
local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 22, 0, 22)
closeBtn.Position = UDim2.new(1, -30, 0.5, -11)
closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Text = "×"
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 16
closeBtn.ZIndex = 3
closeBtn.Parent = title
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

-- Alça de Redimensionamento
local resizeHandle = Instance.new("ImageButton")
resizeHandle.Size = UDim2.new(0, 15, 0, 15)
resizeHandle.Position = UDim2.new(1, -15, 1, -15)
resizeHandle.BackgroundTransparency = 1
resizeHandle.Image = "rbxassetid://6031291167"
resizeHandle.ImageColor3 = Color3.fromRGB(150, 150, 150)
resizeHandle.ZIndex = 10
resizeHandle.Parent = mainFrame

-- ========================================== --
-- ESTRUTURA VERTICAL DE ABAS (SIDEBAR)
-- ========================================== --
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 140, 1, -35)
sidebar.Position = UDim2.new(0, 0, 0, 35)
sidebar.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
sidebar.BorderSizePixel = 0
sidebar.Parent = mainFrame

local sidebarCornerPatch = Instance.new("Frame")
sidebarCornerPatch.Size = UDim2.new(0, 8, 0, 8)
sidebarCornerPatch.Position = UDim2.new(0, 0, 1, -8)
sidebarCornerPatch.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
sidebarCornerPatch.BorderSizePixel = 0
sidebarCornerPatch.Parent = sidebar

local tabButtonsContainer = Instance.new("Frame")
tabButtonsContainer.Size = UDim2.new(1, 0, 1, -10)
tabButtonsContainer.Position = UDim2.new(0, 0, 0, 5)
tabButtonsContainer.BackgroundTransparency = 1
tabButtonsContainer.Parent = sidebar

local sidebarLayout = Instance.new("UIListLayout")
sidebarLayout.Padding = UDim.new(0, 4)
sidebarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
sidebarLayout.Parent = tabButtonsContainer

-- Container das Telas de Conteúdo
local contentArea = Instance.new("Frame")
contentArea.Size = UDim2.new(1, -140, 1, -35)
contentArea.Position = UDim2.new(0, 140, 0, 35)
contentArea.BackgroundTransparency = 1
contentArea.Parent = mainFrame

local tabs = {}
local contentPanels = {}

local function createTabButton(name, iconId)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -10, 0, 32)
	btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.Parent = tabButtonsContainer

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn

	local icon = Instance.new("ImageLabel")
	icon.Size = UDim2.new(0, 16, 0, 16)
	icon.Position = UDim2.new(0, 8, 0.5, -8)
	icon.BackgroundTransparency = 1
	icon.Image = iconId
	icon.ImageColor3 = Color3.fromRGB(150, 150, 150)
	icon.Parent = btn

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -32, 1, 0)
	label.Position = UDim2.new(0, 28, 0, 0)
	label.BackgroundTransparency = 1
	label.Text = name
	label.TextColor3 = Color3.fromRGB(150, 150, 150)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = btn

	return btn, label, icon
end

local function createContentPanel(name)
	local panel = Instance.new("ScrollingFrame")
	panel.Size = UDim2.new(1, 0, 1, 0)
	panel.BackgroundTransparency = 1
	panel.ScrollBarThickness = 3
	panel.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 100)
	panel.Active = true
	panel.Visible = false
	panel.Parent = contentArea

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 10)
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 15)
	padding.PaddingRight = UDim.new(0, 15)
	padding.PaddingTop = UDim.new(0, 15)
	padding.PaddingBottom = UDim.new(0, 15)
	padding.Parent = panel

	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		panel.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 30)
	end)

	contentPanels[name] = panel
	return panel
end

-- Botões do Sidebar
local btnFly, lblFly, icoFly = createTabButton("Voo", "rbxassetid://6034509993")
local btnSpeed, lblSpeed, icoSpeed = createTabButton("Física", "rbxassetid://6031265975")
local btnTeleport, lblTeleport, icoTeleport = createTabButton("Teleporte", "rbxassetid://6031768782")
local btnBypass, lblBypass, icoBypass = createTabButton("Bypass", "rbxassetid://6031068426")
local btnInspect, lblInspect, icoInspect = createTabButton("Inspetor", "rbxassetid://6031154871")
local btnSpecials, lblSpecials, icoSpecials = createTabButton("Especiais", "rbxassetid://6034287525")
local btnGamepass, lblGamepass, icoGamepass = createTabButton("Gamepass", "rbxassetid://6031068421")
local btnFakeLag, lblFakeLag, icoFakeLag = createTabButton("Fake Lag", "rbxassetid://6034287535")

local panelFly = createContentPanel("Voo")
local panelSpeed = createContentPanel("Física")
local panelTeleport = createContentPanel("Teleporte")
local panelBypass = createContentPanel("Bypass")
local panelInspect = createContentPanel("Inspetor")
local panelSpecials = createContentPanel("Especiais")
local panelGamepass = createContentPanel("Gamepass")
local panelFakeLag = createContentPanel("Fake Lag")

local function showTab(tabName)
	for name, panel in pairs(contentPanels) do
		panel.Visible = (name == tabName)
	end

	local tabWidgets = {
		["Voo"] = {btn = btnFly, lbl = lblFly, ico = icoFly},
		["Física"] = {btn = btnSpeed, lbl = lblSpeed, ico = icoSpeed},
		["Teleporte"] = {btn = btnTeleport, lbl = lblTeleport, ico = icoTeleport},
		["Bypass"] = {btn = btnBypass, lbl = lblBypass, ico = icoBypass},
		["Inspetor"] = {btn = btnInspect, lbl = lblInspect, ico = icoInspect},
		["Especiais"] = {btn = btnSpecials, lbl = lblSpecials, ico = icoSpecials},
		["Gamepass"] = {btn = btnGamepass, lbl = lblGamepass, ico = icoGamepass},
		["Fake Lag"] = {btn = btnFakeLag, lbl = lblFakeLag, ico = icoFakeLag}
	}

	for name, widgets in pairs(tabWidgets) do
		if name == tabName then
			widgets.btn.BackgroundTransparency = 0.88
			widgets.btn.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
			widgets.lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			widgets.ico.ImageColor3 = Color3.fromRGB(255, 255, 255)
		else
			widgets.btn.BackgroundTransparency = 1
			widgets.lbl.TextColor3 = Color3.fromRGB(150, 150, 150)
			widgets.ico.ImageColor3 = Color3.fromRGB(150, 150, 150)
		end
	end
end

btnFly.MouseButton1Click:Connect(function() showTab("Voo") end)
btnSpeed.MouseButton1Click:Connect(function() showTab("Física") end)
btnTeleport.MouseButton1Click:Connect(function() showTab("Teleporte") end)
btnBypass.MouseButton1Click:Connect(function() showTab("Bypass") end)
btnInspect.MouseButton1Click:Connect(function() showTab("Inspetor") end)
btnSpecials.MouseButton1Click:Connect(function() showTab("Especiais") end)
btnGamepass.MouseButton1Click:Connect(function() showTab("Gamepass") end)
btnFakeLag.MouseButton1Click:Connect(function() showTab("Fake Lag") end)

-- ========================================== --
-- ELEMENTOS DE CONFIGURAÇÃO INTERNA DAS ABAS
-- ========================================== --

-- 1. Painel de Voo
local flyHeader = Instance.new("TextLabel")
flyHeader.Size = UDim2.new(1, 0, 0, 15)
flyHeader.BackgroundTransparency = 1
flyHeader.Text = "CONFIGURAÇÕES DE VOO"
flyHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
flyHeader.Font = Enum.Font.GothamBold
flyHeader.TextSize = 11
flyHeader.TextXAlignment = Enum.TextXAlignment.Left
flyHeader.Parent = panelFly

local toggleFlyBtn = Instance.new("TextButton")
toggleFlyBtn.Size = UDim2.new(1, 0, 0, 38)
toggleFlyBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
toggleFlyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleFlyBtn.Text = "Voo: DESATIVADO"
toggleFlyBtn.Font = Enum.Font.GothamBold
toggleFlyBtn.TextSize = 12
toggleFlyBtn.Parent = panelFly
local c1 = Instance.new("UICorner")
c1.CornerRadius = UDim.new(0, 6)
c1.Parent = toggleFlyBtn

local speedHeader = Instance.new("TextLabel")
speedHeader.Size = UDim2.new(1, 0, 0, 15)
speedHeader.BackgroundTransparency = 1
speedHeader.Text = "Velocidade do Voo:"
speedHeader.TextColor3 = Color3.fromRGB(150, 150, 150)
speedHeader.Font = Enum.Font.GothamBold
speedHeader.TextSize = 11
speedHeader.TextXAlignment = Enum.TextXAlignment.Left
speedHeader.Parent = panelFly

local speedInput = Instance.new("TextBox")
speedInput.Size = UDim2.new(1, 0, 0, 35)
speedInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
speedInput.TextColor3 = Color3.fromRGB(255, 255, 255)
speedInput.Text = tostring(flySpeed)
speedInput.PlaceholderText = "Velocidade"
speedInput.Font = Enum.Font.Gotham
speedInput.TextSize = 12
speedInput.Parent = panelFly
local c2 = Instance.new("UICorner")
c2.CornerRadius = UDim.new(0, 6)
c2.Parent = speedInput

-- 2. Painel de Física (Velocidade e Pulo Indetectáveis)
local runHeader = Instance.new("TextLabel")
runHeader.Size = UDim2.new(1, 0, 0, 15)
runHeader.BackgroundTransparency = 1
runHeader.Text = "VELOCIDADE INDETECTÁVEL (BYPASS CFRAME)"
runHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
runHeader.Font = Enum.Font.GothamBold
runHeader.TextSize = 11
runHeader.TextXAlignment = Enum.TextXAlignment.Left
runHeader.Parent = panelSpeed

local toggleSpeedBtn = Instance.new("TextButton")
toggleSpeedBtn.Size = UDim2.new(1, 0, 0, 38)
toggleSpeedBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
toggleSpeedBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleSpeedBtn.Text = "Bypass Speed: DESATIVADO"
toggleSpeedBtn.Font = Enum.Font.GothamBold
toggleSpeedBtn.TextSize = 12
toggleSpeedBtn.Parent = panelSpeed
local cS1 = Instance.new("UICorner")
cS1.CornerRadius = UDim.new(0, 6)
cS1.Parent = toggleSpeedBtn

local setSpeedHeader = Instance.new("TextLabel")
setSpeedHeader.Size = UDim2.new(1, 0, 0, 15)
setSpeedHeader.BackgroundTransparency = 1
setSpeedHeader.Text = "Definir Velocidade:"
setSpeedHeader.TextColor3 = Color3.fromRGB(150, 150, 150)
setSpeedHeader.Font = Enum.Font.GothamBold
setSpeedHeader.TextSize = 11
setSpeedHeader.TextXAlignment = Enum.TextXAlignment.Left
setSpeedHeader.Parent = panelSpeed

local runSpeedInput = Instance.new("TextBox")
runSpeedInput.Size = UDim2.new(1, 0, 0, 35)
runSpeedInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
runSpeedInput.TextColor3 = Color3.fromRGB(255, 255, 255)
runSpeedInput.Text = tostring(customWalkSpeed)
runSpeedInput.PlaceholderText = "Velocidade"
runSpeedInput.Font = Enum.Font.Gotham
runSpeedInput.TextSize = 12
runSpeedInput.Parent = panelSpeed
local cS2 = Instance.new("UICorner")
cS2.CornerRadius = UDim.new(0, 6)
cS2.Parent = runSpeedInput

local runDesc = Instance.new("TextLabel")
runDesc.Size = UDim2.new(1, 0, 0, 50)
runDesc.BackgroundTransparency = 1
runDesc.Text = "Bypass de velocidade avançado. A propriedade WalkSpeed original do seu personagem permanece inalterada em 16 para evitar detecções de memória do anticheat local ou do servidor."
runDesc.TextColor3 = Color3.fromRGB(150, 150, 150)
runDesc.Font = Enum.Font.Gotham
runDesc.TextSize = 10
runDesc.TextWrapped = true
runDesc.TextXAlignment = Enum.TextXAlignment.Left
runDesc.TextYAlignment = Enum.TextYAlignment.Top
runDesc.Parent = panelSpeed

-- Ajuste de Pulo Indetectável
local jumpHeader = Instance.new("TextLabel")
jumpHeader.Size = UDim2.new(1, 0, 0, 15)
jumpHeader.BackgroundTransparency = 1
jumpHeader.Text = "PULO INDETECTÁVEL (BYPASS PHYSICS)"
jumpHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
jumpHeader.Font = Enum.Font.GothamBold
jumpHeader.TextSize = 11
jumpHeader.TextXAlignment = Enum.TextXAlignment.Left
jumpHeader.Parent = panelSpeed

local toggleJumpBtn = Instance.new("TextButton")
toggleJumpBtn.Size = UDim2.new(1, 0, 0, 38)
toggleJumpBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
toggleJumpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleJumpBtn.Text = "Bypass Jump: DESATIVADO"
toggleJumpBtn.Font = Enum.Font.GothamBold
toggleJumpBtn.TextSize = 12
toggleJumpBtn.Parent = panelSpeed
local cJ1 = Instance.new("UICorner")
cJ1.CornerRadius = UDim.new(0, 6)
cJ1.Parent = toggleJumpBtn

local setJumpHeader = Instance.new("TextLabel")
setJumpHeader.Size = UDim2.new(1, 0, 0, 15)
setJumpHeader.BackgroundTransparency = 1
setJumpHeader.Text = "Definir Força do Pulo (Impulso):"
setJumpHeader.TextColor3 = Color3.fromRGB(150, 150, 150)
setJumpHeader.Font = Enum.Font.GothamBold
setJumpHeader.TextSize = 11
setJumpHeader.TextXAlignment = Enum.TextXAlignment.Left
setJumpHeader.Parent = panelSpeed

local jumpInput = Instance.new("TextBox")
jumpInput.Size = UDim2.new(1, 0, 0, 35)
jumpInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
jumpInput.TextColor3 = Color3.fromRGB(255, 255, 255)
jumpInput.Text = tostring(customJumpPower)
jumpInput.PlaceholderText = "Força do Pulo"
jumpInput.Font = Enum.Font.Gotham
jumpInput.TextSize = 12
jumpInput.Parent = panelSpeed
local cJ2 = Instance.new("UICorner")
cJ2.CornerRadius = UDim.new(0, 6)
cJ2.Parent = jumpInput

local jumpDesc = Instance.new("TextLabel")
jumpDesc.Size = UDim2.new(1, 0, 0, 50)
jumpDesc.BackgroundTransparency = 1
jumpDesc.Text = "Bypass de pulo avançado. Altera a força do pulo aplicando impulso vertical fisicamente, mantendo as propriedades do Humanoid inalteradas para evitar que scripts locais detectem a modificação."
jumpDesc.TextColor3 = Color3.fromRGB(150, 150, 150)
jumpDesc.Font = Enum.Font.Gotham
jumpDesc.TextSize = 10
jumpDesc.TextWrapped = true
jumpDesc.TextXAlignment = Enum.TextXAlignment.Left
jumpDesc.TextYAlignment = Enum.TextYAlignment.Top
jumpDesc.Parent = panelSpeed

-- 3. Painel de Teleporte
local tpHeader = Instance.new("TextLabel")
tpHeader.Size = UDim2.new(1, 0, 0, 15)
tpHeader.BackgroundTransparency = 1
tpHeader.Text = "COORDENADAS DO PERSONAGEM (FORMATO LIMPO)"
tpHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
tpHeader.Font = Enum.Font.GothamBold
tpHeader.TextSize = 11
tpHeader.TextXAlignment = Enum.TextXAlignment.Left
tpHeader.Parent = panelTeleport

local coordsBox = Instance.new("TextBox")
coordsBox.Size = UDim2.new(1, 0, 0, 35)
coordsBox.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
coordsBox.TextColor3 = Color3.fromRGB(0, 255, 100)
coordsBox.Text = "0, 0, 0"
coordsBox.Font = Enum.Font.Gotham
coordsBox.TextSize = 12
coordsBox.TextEditable = false
coordsBox.ClearTextOnFocus = false
coordsBox.Parent = panelTeleport
local c3 = Instance.new("UICorner")
c3.CornerRadius = UDim.new(0, 6)
c3.Parent = coordsBox

local copyBtn = Instance.new("TextButton")
copyBtn.Size = UDim2.new(1, 0, 0, 35)
copyBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 200)
copyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
copyBtn.Text = "Copiar Coordenadas Atuais"
copyBtn.Font = Enum.Font.GothamBold
copyBtn.TextSize = 12
copyBtn.Parent = panelTeleport
local c4 = Instance.new("UICorner")
c4.CornerRadius = UDim.new(0, 6)
c4.Parent = copyBtn

local tpDestHeader = Instance.new("TextLabel")
tpDestHeader.Size = UDim2.new(1, 0, 0, 15)
tpDestHeader.BackgroundTransparency = 1
tpDestHeader.Text = "TELEPORTAR PARA COORDENADA ESPECÍFICA (FIXA)"
tpDestHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
tpDestHeader.Font = Enum.Font.GothamBold
tpDestHeader.TextSize = 11
tpDestHeader.TextXAlignment = Enum.TextXAlignment.Left
tpDestHeader.Parent = panelTeleport

local tpCoordsInput = Instance.new("TextBox")
tpCoordsInput.Size = UDim2.new(1, 0, 0, 35)
tpCoordsInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
tpCoordsInput.TextColor3 = Color3.fromRGB(255, 255, 255)
tpCoordsInput.Text = "21164.0, 63.6, -723.3"
tpCoordsInput.PlaceholderText = "Insira as coordenadas X, Y, Z"
tpCoordsInput.Font = Enum.Font.Gotham
tpCoordsInput.TextSize = 12
tpCoordsInput.ClearTextOnFocus = false
tpCoordsInput.Parent = panelTeleport
local cCoords = Instance.new("UICorner")
cCoords.CornerRadius = UDim.new(0, 6)
cCoords.Parent = tpCoordsInput

local teleportBtn = Instance.new("TextButton")
teleportBtn.Size = UDim2.new(1, 0, 0, 35)
teleportBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
teleportBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
teleportBtn.Text = "Teleportar"
teleportBtn.Font = Enum.Font.GothamBold
teleportBtn.TextSize = 12
teleportBtn.Parent = teleportBtn

local teleportBtn = Instance.new("TextButton")
teleportBtn.Size = UDim2.new(1, 0, 0, 35)
teleportBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
teleportBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
teleportBtn.Text = "Teleportar"
teleportBtn.Font = Enum.Font.GothamBold
teleportBtn.TextSize = 12
teleportBtn.Parent = panelTeleport
local c5 = Instance.new("UICorner")
c5.CornerRadius = UDim.new(0, 6)
c5.Parent = teleportBtn

-- 4. Painel de Bypass/Gamepass Spoofer
local bypassHeader = Instance.new("TextLabel")
bypassHeader.Size = UDim2.new(1, 0, 0, 15)
bypassHeader.BackgroundTransparency = 1
bypassHeader.Text = "SPOOFER E BURLADOR (BYPASS)"
bypassHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
bypassHeader.Font = Enum.Font.GothamBold
bypassHeader.TextSize = 11
bypassHeader.TextXAlignment = Enum.TextXAlignment.Left
bypassHeader.Parent = panelBypass

local toggleSpoofBtn = Instance.new("TextButton")
toggleSpoofBtn.Size = UDim2.new(1, 0, 0, 38)
toggleSpoofBtn.BackgroundColor3 = Color3.fromRGB(180, 120, 30)
toggleSpoofBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleSpoofBtn.Text = "Simular Posse (Bypass): OFF"
toggleSpoofBtn.Font = Enum.Font.GothamBold
toggleSpoofBtn.TextSize = 12
toggleSpoofBtn.Parent = panelBypass
local c9 = Instance.new("UICorner")
c9.CornerRadius = UDim.new(0, 6)
c9.Parent = toggleSpoofBtn

local bypassDesc = Instance.new("TextLabel")
bypassDesc.Size = UDim2.new(1, 0, 0, 80)
bypassDesc.BackgroundTransparency = 1
bypassDesc.Text = "Força o retorno verdadeiro para funções locais como 'UserOwnsGamePassAsync' do MarketplaceService. Simula a posse de passes de jogo e inspeciona modificações de inventários de scripts locais do mapa de forma invisível."
bypassDesc.TextColor3 = Color3.fromRGB(150, 150, 150)
bypassDesc.Font = Enum.Font.Gotham
bypassDesc.TextSize = 11
bypassDesc.TextWrapped = true
bypassDesc.TextXAlignment = Enum.TextXAlignment.Left
bypassDesc.TextYAlignment = Enum.TextYAlignment.Top
bypassDesc.Parent = panelBypass

-- 5. Painel do Inspetor
local inspectHeader = Instance.new("TextLabel")
inspectHeader.Size = UDim2.new(1, 0, 0, 15)
inspectHeader.BackgroundTransparency = 1
inspectHeader.Text = "INSPEÇÃO DE PROMPTS ROBUX"
inspectHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
inspectHeader.Font = Enum.Font.GothamBold
inspectHeader.TextSize = 11
inspectHeader.TextXAlignment = Enum.TextXAlignment.Left
inspectHeader.Parent = panelInspect

local toggleInspectBtn = Instance.new("TextButton")
toggleInspectBtn.Size = UDim2.new(1, 0, 0, 35)
toggleInspectBtn.BackgroundColor3 = Color3.fromRGB(200, 100, 50)
toggleInspectBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleInspectBtn.Text = "Modo Inspeção: DESATIVADO"
toggleInspectBtn.Font = Enum.Font.GothamBold
toggleInspectBtn.TextSize = 12
toggleInspectBtn.Parent = panelInspect
local c6 = Instance.new("UICorner")
c6.CornerRadius = UDim.new(0, 6)
c6.Parent = toggleInspectBtn

local robuxStatus = Instance.new("TextLabel")
robuxStatus.Size = UDim2.new(1, 0, 0, 20)
robuxStatus.BackgroundTransparency = 1
robuxStatus.TextColor3 = Color3.fromRGB(200, 200, 200)
robuxStatus.Text = "Aguardando item ou clique..."
robuxStatus.Font = Enum.Font.GothamBold
robuxStatus.TextSize = 11
robuxStatus.Parent = panelInspect

local robuxDetailsBox = Instance.new("TextBox")
robuxDetailsBox.Size = UDim2.new(1, 0, 0, 120)
robuxDetailsBox.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
robuxDetailsBox.TextColor3 = Color3.fromRGB(0, 180, 255)
robuxDetailsBox.Text = [[local Item_Nome = "Tapete de Corrida ADMIN " local Item_ID = 1799430547 local Item_Preco = "1599" local Item_Enum = Enum.InfoType.GamePass -- Codigo para comprar: game:GetService('MarketplaceService'):PromptGamePassPurchase(game.Players.LocalPlayer, 1799430547)]]
robuxDetailsBox.Font = Enum.Font.Code
robuxDetailsBox.TextSize = 10
robuxDetailsBox.TextXAlignment = Enum.TextXAlignment.Left
robuxDetailsBox.TextYAlignment = Enum.TextYAlignment.Top
robuxDetailsBox.MultiLine = true
robuxDetailsBox.TextEditable = false
robuxDetailsBox.ClearTextOnFocus = false
robuxDetailsBox.Parent = panelInspect
local c7 = Instance.new("UICorner")
c7.CornerRadius = UDim.new(0, 6)
c7.Parent = robuxDetailsBox

local copyRobuxBtn = Instance.new("TextButton")
copyRobuxBtn.Size = UDim2.new(1, 0, 0, 35)
copyRobuxBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 150)
copyRobuxBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
copyRobuxBtn.Text = "Copiar Variáveis"
copyRobuxBtn.Font = Enum.Font.GothamBold
copyRobuxBtn.TextSize = 12
copyRobuxBtn.Parent = panelInspect
local c8 = Instance.new("UICorner")
c8.CornerRadius = UDim.new(0, 6)
c8.Parent = copyRobuxBtn

-- 6. Painel de Especiais (Anti-Respawn / Vida / Anchor)
local specHeader = Instance.new("TextLabel")
specHeader.Size = UDim2.new(1, 0, 0, 15)
specHeader.BackgroundTransparency = 1
specHeader.Text = "FUNÇÕES ESPECIAIS & PROTEÇÃO"
specHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
specHeader.Font = Enum.Font.GothamBold
specHeader.TextSize = 11
specHeader.TextXAlignment = Enum.TextXAlignment.Left
specHeader.Parent = panelSpecials

local toggleRespawnBtn = Instance.new("TextButton")
toggleRespawnBtn.Size = UDim2.new(1, 0, 0, 38)
toggleRespawnBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
toggleRespawnBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleRespawnBtn.Text = "Manter Posição (Anti-Respawn): OFF"
toggleRespawnBtn.Font = Enum.Font.GothamBold
toggleRespawnBtn.TextSize = 12
toggleRespawnBtn.Parent = panelSpecials
local cS3 = Instance.new("UICorner")
cS3.CornerRadius = UDim.new(0, 6)
cS3.Parent = toggleRespawnBtn

local respawnDesc = Instance.new("TextLabel")
respawnDesc.Size = UDim2.new(1, 0, 0, 70)
respawnDesc.BackgroundTransparency = 1
respawnDesc.Text = "Se você morrer, reiniciar ou cair no void, seu personagem será estabilizado instantaneamente na mesma coordenada sem que você seja reenviado para o spawn."
respawnDesc.TextColor3 = Color3.fromRGB(150, 150, 150)
respawnDesc.Font = Enum.Font.Gotham
respawnDesc.TextSize = 11
respawnDesc.TextWrapped = true
respawnDesc.TextXAlignment = Enum.TextXAlignment.Left
respawnDesc.TextYAlignment = Enum.TextYAlignment.Top
respawnDesc.Parent = panelSpecials

-- Modificador de Vida Indetectável (Spoof Avançado)
local healthHeader = Instance.new("TextLabel")
healthHeader.Size = UDim2.new(1, 0, 0, 15)
healthHeader.BackgroundTransparency = 1
healthHeader.Text = "MODIFICADOR DE VIDA (BYPASS SPOOF)"
healthHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
healthHeader.Font = Enum.Font.GothamBold
healthHeader.TextSize = 11
healthHeader.TextXAlignment = Enum.TextXAlignment.Left
healthHeader.Parent = panelSpecials

local toggleHealthBtn = Instance.new("TextButton")
toggleHealthBtn.Size = UDim2.new(1, 0, 0, 38)
toggleHealthBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
toggleHealthBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleHealthBtn.Text = "Bypass Vida: DESATIVADO"
toggleHealthBtn.Font = Enum.Font.GothamBold
toggleHealthBtn.TextSize = 12
toggleHealthBtn.Parent = panelSpecials
local cH1 = Instance.new("UICorner")
cH1.CornerRadius = UDim.new(0, 6)
cH1.Parent = toggleHealthBtn

local setHealthHeader = Instance.new("TextLabel")
setHealthHeader.Size = UDim2.new(1, 0, 0, 15)
setHealthHeader.BackgroundTransparency = 1
setHealthHeader.Text = "Definir Valor de Vida:"
setHealthHeader.TextColor3 = Color3.fromRGB(150, 150, 150)
setHealthHeader.Font = Enum.Font.GothamBold
setHealthHeader.TextSize = 11
setHealthHeader.TextXAlignment = Enum.TextXAlignment.Left
setHealthHeader.Parent = panelSpecials

local healthInput = Instance.new("TextBox")
healthInput.Size = UDim2.new(1, 0, 0, 35)
healthInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
healthInput.TextColor3 = Color3.fromRGB(255, 255, 255)
healthInput.Text = tostring(customHealthValue)
healthInput.PlaceholderText = "Valor de Vida"
healthInput.Font = Enum.Font.Gotham
healthInput.TextSize = 12
healthInput.Parent = panelSpecials
local cH2 = Instance.new("UICorner")
cH2.CornerRadius = UDim.new(0, 6)
cH2.Parent = healthInput

local healthDesc = Instance.new("TextLabel")
healthDesc.Size = UDim2.new(1, 0, 0, 60)
healthDesc.BackgroundTransparency = 1
healthDesc.Text = "Altera sua vida atual/máxima localmente. O metatable hook mascara as consultas de scripts do mapa fazendo-os ler que você permanece com 100 de vida padrão."
healthDesc.TextColor3 = Color3.fromRGB(150, 150, 150)
healthDesc.Font = Enum.Font.Gotham
healthDesc.TextSize = 10
healthDesc.TextWrapped = true
healthDesc.TextXAlignment = Enum.TextXAlignment.Left
healthDesc.TextYAlignment = Enum.TextYAlignment.Top
healthDesc.Parent = panelSpecials

-- 7. Painel de Gamepass
local gamepassHeader = Instance.new("TextLabel")
gamepassHeader.Size = UDim2.new(1, 0, 0, 15)
gamepassHeader.BackgroundTransparency = 1
gamepassHeader.Text = "SPOOFER SELETIVO DE ITENS & GAMEPASS"
gamepassHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
gamepassHeader.Font = Enum.Font.GothamBold
gamepassHeader.TextSize = 11
gamepassHeader.TextXAlignment = Enum.TextXAlignment.Left
gamepassHeader.Parent = panelGamepass

gpContainer = Instance.new("Frame")
gpContainer.Size = UDim2.new(1, 0, 0, 0)
gpContainer.BackgroundTransparency = 1
gpContainer.Parent = panelGamepass

local gpLayout = Instance.new("UIListLayout")
gpLayout.Padding = UDim.new(0, 6)
gpLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
gpLayout.Parent = gpContainer
gpLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	gpContainer.Size = UDim2.new(1, 0, 0, gpLayout.AbsoluteContentSize.Y)
end)

local addHeader = Instance.new("TextLabel")
addHeader.Size = UDim2.new(1, 0, 0, 15)
addHeader.BackgroundTransparency = 1
addHeader.Text = "ADICIONAR NOVO ITEM"
addHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
addHeader.Font = Enum.Font.GothamBold
addHeader.TextSize = 11
addHeader.TextXAlignment = Enum.TextXAlignment.Left
addHeader.Parent = panelGamepass

local addNameInput = Instance.new("TextBox")
addNameInput.Size = UDim2.new(1, 0, 0, 32)
addNameInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
addNameInput.TextColor3 = Color3.fromRGB(255, 255, 255)
addNameInput.Text = ""
addNameInput.PlaceholderText = "Nome do Item"
addNameInput.Font = Enum.Font.Gotham
addNameInput.TextSize = 11
addNameInput.Parent = panelGamepass
local cN = Instance.new("UICorner")
cN.CornerRadius = UDim.new(0, 6)
cN.Parent = addNameInput

local addIdInput = Instance.new("TextBox")
addIdInput.Size = UDim2.new(1, 0, 0, 32)
addIdInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
addIdInput.TextColor3 = Color3.fromRGB(255, 255, 255)
addIdInput.Text = ""
addIdInput.PlaceholderText = "ID do Item / Gamepass"
addIdInput.Font = Enum.Font.Gotham
addIdInput.TextSize = 11
addIdInput.Parent = panelGamepass
local cI = Instance.new("UICorner")
cI.CornerRadius = UDim.new(0, 6)
cI.Parent = addIdInput

local selectedType = Enum.InfoType.GamePass
local typeBtn = Instance.new("TextButton")
typeBtn.Size = UDim2.new(1, 0, 0, 32)
typeBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
typeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
typeBtn.Text = "Tipo: GamePass"
typeBtn.Font = Enum.Font.GothamBold
typeBtn.TextSize = 11
typeBtn.Parent = panelGamepass
local cT = Instance.new("UICorner")
cT.CornerRadius = UDim.new(0, 6)
cT.Parent = typeBtn

typeBtn.MouseButton1Click:Connect(function()
	if selectedType == Enum.InfoType.GamePass then
		selectedType = Enum.InfoType.Product
		typeBtn.Text = "Tipo: Product (Dev Product)"
	elseif selectedType == Enum.InfoType.Product then
		selectedType = Enum.InfoType.Asset
		typeBtn.Text = "Tipo: Asset (Catalog Item)"
	elseif selectedType == Enum.InfoType.Asset then
		selectedType = "Badge"
		typeBtn.Text = "Tipo: Badge (Emblema)"
	else
		selectedType = Enum.InfoType.GamePass
		typeBtn.Text = "Tipo: GamePass"
	end
end)

local addNewBtn = Instance.new("TextButton")
addNewBtn.Size = UDim2.new(1, 0, 0, 32)
addNewBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 200)
addNewBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
addNewBtn.Text = "Adicionar à Lista"
addNewBtn.Font = Enum.Font.GothamBold
addNewBtn.TextSize = 11
addNewBtn.Parent = panelGamepass
local cAN = Instance.new("UICorner")
cAN.CornerRadius = UDim.new(0, 6)
cAN.Parent = addNewBtn

addNewBtn.MouseButton1Click:Connect(function()
	local name = addNameInput.Text
	local id = tonumber(addIdInput.Text)
	if name ~= "" and id then
		Gamepass(name, id, selectedType, true)
		addNameInput.Text = ""
		addIdInput.Text = ""
	else
		addNewBtn.Text = "Preencha os campos!"
		addNewBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
		task.wait(1.5)
		addNewBtn.Text = "Adicionar à Lista"
		addNewBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 200)
	end
end)

-- Renderização inicial da lista com Cursed King pré-registrado
rebuildGamepassUI()

-- 8. Painel de Fake Lag
local lagHeader = Instance.new("TextLabel")
lagHeader.Size = UDim2.new(1, 0, 0, 15)
lagHeader.BackgroundTransparency = 1
lagHeader.Text = "SIMULADOR DE PING & NETWORK LAG"
lagHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
lagHeader.Font = Enum.Font.GothamBold
lagHeader.TextSize = 11
lagHeader.TextXAlignment = Enum.TextXAlignment.Left
lagHeader.Parent = panelFakeLag

local toggleLagBtn = Instance.new("TextButton")
toggleLagBtn.Size = UDim2.new(1, 0, 0, 38)
toggleLagBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
toggleLagBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleLagBtn.Text = "Simular Ping Alto: DESATIVADO"
toggleLagBtn.Font = Enum.Font.GothamBold
toggleLagBtn.TextSize = 12
toggleLagBtn.Parent = panelFakeLag
local cDL1 = Instance.new("UICorner")
cDL1.CornerRadius = UDim.new(0, 6)
cDL1.Parent = toggleLagBtn

local lagValueHeader = Instance.new("TextLabel")
lagValueHeader.Size = UDim2.new(1, 0, 0, 15)
lagValueHeader.BackgroundTransparency = 1
lagValueHeader.Text = "Definir Ping Simulado (em ms):"
lagValueHeader.TextColor3 = Color3.fromRGB(150, 150, 150)
lagValueHeader.Font = Enum.Font.GothamBold
lagValueHeader.TextSize = 11
lagValueHeader.TextXAlignment = Enum.TextXAlignment.Left
lagValueHeader.Parent = panelFakeLag

local lagValueInput = Instance.new("TextBox")
lagValueInput.Size = UDim2.new(1, 0, 0, 35)
lagValueInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
lagValueInput.TextColor3 = Color3.fromRGB(255, 255, 255)
lagValueInput.Text = tostring(fakeLagValue)
lagValueInput.PlaceholderText = "Ping (Ex: 1000)"
lagValueInput.Font = Enum.Font.Gotham
lagValueInput.TextSize = 12
lagValueInput.Parent = panelFakeLag
local cDL2 = Instance.new("UICorner")
cDL2.CornerRadius = UDim.new(0, 6)
cDL2.Parent = lagValueInput

local togglePhysLagBtn = Instance.new("TextButton")
togglePhysLagBtn.Size = UDim2.new(1, 0, 0, 35)
togglePhysLagBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
togglePhysLagBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
togglePhysLagBtn.Text = "Blink Lag (Físico): DESATIVADO"
togglePhysLagBtn.Font = Enum.Font.GothamBold
togglePhysLagBtn.TextSize = 11
togglePhysLagBtn.Parent = panelFakeLag
local cDL3 = Instance.new("UICorner")
cDL3.CornerRadius = UDim.new(0, 6)
cDL3.Parent = togglePhysLagBtn

local physLagHeader = Instance.new("TextLabel")
physLagHeader.Size = UDim2.new(1, 0, 0, 15)
physLagHeader.BackgroundTransparency = 1
physLagHeader.Text = "Duração de Congelamento do Blink (em segundos):"
physLagHeader.TextColor3 = Color3.fromRGB(150, 150, 150)
physLagHeader.Font = Enum.Font.GothamBold
physLagHeader.TextSize = 11
physLagHeader.TextXAlignment = Enum.TextXAlignment.Left
physLagHeader.Parent = panelFakeLag

local physLagInput = Instance.new("TextBox")
physLagInput.Size = UDim2.new(1, 0, 0, 35)
physLagInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
physLagInput.TextColor3 = Color3.fromRGB(255, 255, 255)
physLagInput.Text = tostring(physicalLagDelay)
physLagInput.PlaceholderText = "Segundos (Ex: 0.3)"
physLagInput.Font = Enum.Font.Gotham
physLagInput.TextSize = 12
physLagInput.Parent = panelFakeLag
local cDL4 = Instance.new("UICorner")
cDL4.CornerRadius = UDim.new(0, 6)
cDL4.Parent = physLagInput

local lagDesc = Instance.new("TextLabel")
lagDesc.Size = UDim2.new(1, 0, 0, 90)
lagDesc.BackgroundTransparency = 1
lagDesc.Text = "1. Simular Ping: Retarda a replicação de rede recebida/enviada usando a API de testes do Roblox. Você ainda poderá comprar itens, farmar e pegar coisas normalmente, pois a comunicação permanece ativa.\n2. Blink Lag: Interrompe momentaneamente o envio de física ao servidor ancorando seu personagem localmente, fazendo parecer que você está teleportando para os outros."
lagDesc.TextColor3 = Color3.fromRGB(150, 150, 150)
lagDesc.Font = Enum.Font.Gotham
lagDesc.TextSize = 10
lagDesc.TextWrapped = true
lagDesc.TextXAlignment = Enum.TextXAlignment.Left
lagDesc.TextYAlignment = Enum.TextYAlignment.Top
lagDesc.Parent = panelFakeLag

-- ========================================== --
-- LÓGICA DE DRAG (ARRASTAR) & RESIZE (REDIMENSIONAR)
-- ========================================== --
local dragging, dragInput, dragStart, startPos
local function updateDrag(input)
	local delta = input.Position - dragStart
	mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
end

title.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
		local connection
		connection = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				connection:Disconnect()
			end
		end)
	end
end)

title.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input == dragInput and dragging then
		updateDrag(input)
	end
end)

local resizing, resizeStart, startSize
resizeHandle.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		resizing = true
		resizeStart = input.Position
		startSize = mainFrame.Size
		local connection
		connection = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				resizing = false
				connection:Disconnect()
			end
		end)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - resizeStart
		local newWidth = math.clamp(startSize.X.Offset + delta.X, 380, 800)
		local newHeight = math.clamp(startSize.Y.Offset + delta.Y, 220, 600)
		mainFrame.Size = UDim2.new(0, newWidth, 0, newHeight)
	end
end)

-- ========================================== --
-- LÓGICA DO VOO SEGURO (ANTI-BLOCK BYPASS)
-- ========================================== --
local flyConnection

local function flyStep(dt)
	pcall(function()
		if not isFlying or not hrp or not hrp.Parent or not humanoid then return end

		humanoid:ChangeState(Enum.HumanoidStateType.Physics)

		local targetVelocity = Vector3.new(0, 0, 0)

		if isBoosting then
			targetVelocity = camera.CFrame.LookVector * boostSpeed
		else
			local moveDir = humanoid.MoveDirection
			if moveDir.Magnitude > 0 then
				local look = camera.CFrame.LookVector
				local right = camera.CFrame.RightVector

				local flatLook = Vector3.new(look.X, 0, look.Z).Unit
				local flatRight = Vector3.new(right.X, 0, right.Z).Unit

				local targetDirection = (look * moveDir:Dot(flatLook) + right * moveDir:Dot(flatRight))
				if targetDirection.Magnitude > 0 then
					targetVelocity = targetDirection.Unit * flySpeed
				end
			end
		end

		hrp.AssemblyLinearVelocity = targetVelocity
		hrp.CFrame = hrp.CFrame + (targetVelocity * dt)
	end)
end

local function startFlying()
	isFlying = true
	pcall(function()
		humanoid.PlatformStand = true
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end)

	if flyConnection then flyConnection:Disconnect() end
	flyConnection = RunService.Heartbeat:Connect(flyStep)

	toggleFlyBtn.Text = "Voo: ATIVADO"; toggleFlyBtn.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
end

local function stopFlying()
	isFlying = false
	if flyConnection then
		flyConnection:Disconnect()
		flyConnection = nil
	end
	pcall(function()
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)

	toggleFlyBtn.Text = "Voo: DESATIVADO"; toggleFlyBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
end

UserInputService.JumpRequest:Connect(function()
	if isFlying then
		if not isBoosting and (tick() - lastBoostTime) > boostCooldown then
			isBoosting = true; lastBoostTime = tick()
			task.wait(boostDuration); isBoosting = false
		end
	end
end)

-- ========================================== --
-- LÓGICA DE VELOCIDADE & PULO (BYPASS TOTAL)
-- ========================================== --
RunService.Heartbeat:Connect(function(dt)
	pcall(function()
		-- Desloca o CFrame baseado no MoveDirection. O WalkSpeed da memória se mantém inalterado.
		if speedActive and hrp and hrp.Parent and humanoid and humanoid.MoveDirection.Magnitude > 0 then
			local extraSpeed = math.max(0, customWalkSpeed - humanoid.WalkSpeed)
			local offset = humanoid.MoveDirection * extraSpeed * dt
			hrp.CFrame = hrp.CFrame + offset
		end
	end)
end)

-- Processamento físico de Pulo Customizado por impulso direto
UserInputService.JumpRequest:Connect(function()
	pcall(function()
		if jumpActive and hrp and hrp.Parent and humanoid then
			if humanoid.FloorMaterial ~= Enum.Material.Air and not isFlying then
				-- Aplica o impulso vertical diretamente sem alterar a propriedade do humanoid
				hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, customJumpPower, hrp.AssemblyLinearVelocity.Z)
			end
		end
	end)
end)

-- Registrar a mudança de coordenadas
RunService.RenderStepped:Connect(function()
	pcall(function()
		if hrp and hrp.Parent then
			local pos = hrp.Position
			coordsBox.Text = string.format("%.1f, %.1f, %.1f", pos.X, pos.Y, pos.Z)
		end
	end)
end)

-- ========================================== --
-- SISTEMA DE TELEPORTE BYPASS SEGURO (CONVERSÃO DE SOLO)
-- ========================================== --
local function teleportBypass(targetVector)
	if not hrp or not humanoid then return false end
	local startPos = hrp.Position
	local distance = (targetVector - startPos).Magnitude

	-- 1. Detecção Inteligente de Solo (Evita teleportar para fora do mapa/limbo)
	local rayOrigin = targetVector + Vector3.new(0, 100, 0)
	local rayDirection = Vector3.new(0, -200, 0)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = {character}
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude

	local raycastResult = workspace:Raycast(rayOrigin, rayDirection, raycastParams)
	local safeDestination = targetVector
	if raycastResult then
		safeDestination = raycastResult.Position + Vector3.new(0, 3.5, 0)
	end

	-- 2. Carrega fisicamente as redondezas do destino no servidor (Evita queda livre)
	pcall(function() player:RequestStreamAroundAsync(safeDestination) end)

	-- 3. Ancoragem de Segurança para carregar o mapa
	pcall(function()
		hrp.Anchored = true
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end)
	task.wait(0.05)

	-- 4. Travessia rápida por CFrame fracionado em Heartbeat lógicos
	if distance > 60 then
		local steps = math.clamp(math.floor(distance / 85), 6, 25)
		for i = 1, steps do
			if not hrp then break end
			local alpha = i / steps
			local currentIntermediate = startPos:Lerp(safeDestination, alpha)
			pcall(function()
				hrp.CFrame = CFrame.new(currentIntermediate)
				hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			end)
			RunService.Heartbeat:Wait()
		end
	end

	-- 5. Estabilização no ponto final seguro e desancoramento
	if hrp then
		pcall(function()
			hrp.CFrame = CFrame.new(safeDestination)
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end)
		task.wait(0.3)
		pcall(function()
			hrp.CFrame = CFrame.new(safeDestination)
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			hrp.Anchored = false
		end)
	end
	return true
end

-- ========================================== --
-- SISTEMA HACK/SPOOF ULTRA AVANÇADO (BYPASS)
-- ========================================== --
local isSpoofing = false

toggleSpoofBtn.MouseButton1Click:Connect(function()
	isSpoofing = not isSpoofing
	if isSpoofing then
		toggleSpoofBtn.Text = "Simular Posse (Bypass): ON"
		toggleSpoofBtn.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
		print("[Bypass] Ativado!")
	else
		toggleSpoofBtn.Text = "Simular Posse (Bypass): OFF"
		toggleSpoofBtn.BackgroundColor3 = Color3.fromRGB(180, 120, 30)
		print("[Bypass] Desativado!")
	end
end)

-- Metatable Hook Avançado de Segurança (Invisibilidade de Propriedades e Bypasses de Remotes)
local getrawmetatable = getrawmetatable
local hookmetamethod = hookmetamethod
local hookfunction = hookfunction
local newcclosure = newcclosure or function(f) return f end
local checkcaller = checkcaller or function() return false end
local getnamecallmethod = getnamecallmethod or function() return "" end

if hookmetamethod and newcclosure then
	local oldIndex
	local oldNewIndex
	local oldNamecall

	-- Ofuscação de Strings sensíveis na memória para burlar varredores de strings estáticas
	local function rebuildStr(bytes)
		local t = {}
		for _, b in ipairs(bytes) do table.insert(t, string.char(b)) end
		return table.concat(t)
	end

	local mt_index = rebuildStr({95, 95, 105, 110, 100, 101, 120}) -- "__index"
	local mt_newindex = rebuildStr({95, 95, 110, 101, 119, 105, 110, 100, 101, 120}) -- "__newindex"
	local mt_namecall = rebuildStr({95, 95, 110, 97, 109, 101, 99, 97, 108, 108}) -- "__namecall"

	local prop_WalkSpeed = rebuildStr({87, 97, 108, 107, 83, 112, 101, 101, 100}) -- "WalkSpeed"
	local prop_JumpPower = rebuildStr({74, 117, 109, 112, 80, 111, 119, 101, 114}) -- "JumpPower"
	local prop_JumpHeight = rebuildStr({74, 117, 109, 112, 72, 101, 105, 103, 104, 116}) -- "JumpHeight"
	local prop_Health = rebuildStr({72, 101, 97, 108, 116}) -- "Health"
	local prop_MaxHealth = rebuildStr({77, 97, 120, 72, 101, 97, 108, 116}) -- "MaxHealth"
	local prop_Velocity = rebuildStr({86, 101, 108, 111, 99, 105, 116, 121}) -- "Velocity"
	local prop_AssemblyVelocity = rebuildStr({65, 115, 115, 101, 109, 98, 108, 121, 76, 105, 110, 101, 97, 114, 86, 101, 108, 111, 99, 105, 116, 121}) -- "AssemblyLinearVelocity"

	local method_OwnsGP = rebuildStr({85, 115, 101, 114, 79, 119, 110, 115, 71, 97, 109, 101, 80, 97, 115, 115, 65, 115, 121, 110, 99}) -- "UserOwnsGamePassAsync"
	local method_OwnsAsset = rebuildStr({80, 108, 97, 121, 101, 114, 79, 119, 110, 115, 65, 115, 115, 101, 101, 116}) -- "PlayerOwnsAsset"
	local method_HasBadge = rebuildStr({85, 115, 101, 114, 72, 97, 115, 66, 97, 100, 103, 101, 65, 115, 121, 110, 99}) -- "UserHasBadgeAsync"

	-- Captura estática da metatabela crua para evitar colisões e chamadas a nil por condições de corrida (race conditions)
	local mt = getrawmetatable and getrawmetatable(game)
	local originalIndex = mt and mt[mt_index]
	local originalNewIndex = mt and mt[mt_newindex]
	local originalNamecall = mt and mt[mt_namecall]

	-- Protege contra scripts locais tentando ler as mudanças físicas de velocidade, vida e pulo
	oldIndex = hookmetamethod(game, mt_index, newcclosure(function(self, key)
		if not checkcaller() then
			local successHum, isHumanoid = pcall(function() return self:IsA("Humanoid") end)
			if successHum and isHumanoid then
				if key == prop_WalkSpeed and speedActive then
					return 16
				elseif key == prop_JumpPower and jumpActive then
					return 50
				elseif key == prop_JumpHeight and jumpActive then
					return 7.2
				elseif (key == prop_Health or key == prop_MaxHealth) and healthActive then
					return 100
				end
			end

			-- Anti-Detecção de Física: Mascara a velocidade real do HRP para os scripts locais do jogo
			local successPart, isHrpPart = pcall(function() return self:IsA("BasePart") and self.Name == "HumanoidRootPart" end)
			if successPart and isHrpPart then
				if (key == prop_Velocity or key == prop_AssemblyVelocity) and (speedActive or isFlying) then
					return Vector3.new(0, 0, 0)
				end
			end
		end
		
		local fallback = oldIndex or originalIndex
		if fallback then
			return fallback(self, key)
		end
	end))

	-- Protege contra scripts locais tentando alterar as variáveis enquanto ativo
	oldNewIndex = hookmetamethod(game, mt_newindex, newcclosure(function(self, key, value)
		if not checkcaller() then
			local successHum, isHumanoid = pcall(function() return self:IsA("Humanoid") end)
			if successHum and isHumanoid then
				if key == prop_WalkSpeed and speedActive then
					return
				elseif key == prop_JumpPower and jumpActive then
					return
				elseif key == prop_JumpHeight and jumpActive then
					return
				elseif (key == prop_Health or key == prop_MaxHealth) and healthActive then
					return
				end
			end
		end
		
		local fallback = oldNewIndex or originalNewIndex
		if fallback then
			return fallback(self, key, value)
		end
	end))

	-- Namecall Interceptor central com validação de Caller Context e proteção de retorno nulo
	oldNamecall = hookmetamethod(game, mt_namecall, newcclosure(function(self, ...)
		local method = getnamecallmethod()
		local args = {...}

		if not checkcaller() then
			-- [BYPASS DE ITENS/GAMEPASSES]
			if self == MarketplaceService then
				if method == method_OwnsGP then
					local passId = tonumber(args[2])
					if isSpoofing or (passId and spoofedItems[passId] and spoofedItems[passId].Active) then
						return true
					end
				elseif method == method_OwnsAsset then
					local assetId = tonumber(args[2])
					if isSpoofing or (assetId and spoofedItems[assetId] and spoofedItems[assetId].Active) then
						return true
					end
				end
			elseif self == BadgeService then
				if method == method_HasBadge then
					local badgeId = tonumber(args[2])
					if isSpoofing or (badgeId and spoofedItems[badgeId] and spoofedItems[badgeId].Active) then
						return true
					end
				end
			end
		end

		local fallback = oldNamecall or originalNamecall
		if fallback then
			return fallback(self, ...)
		end
	end))

	-- Hook de Funções Diretas via hookfunction com validação de upvalue para prevenir crashes de inicialização
	if hookfunction then
		local oldUserOwnsGamePass
		local originalUserOwnsGamePass = MarketplaceService.UserOwnsGamePassAsync
		oldUserOwnsGamePass = hookfunction(MarketplaceService.UserOwnsGamePassAsync, newcclosure(function(self, userId, id)
			if not checkcaller() then
				local passId = tonumber(id)
				if isSpoofing or (passId and spoofedItems[passId] and spoofedItems[passId].Active) then
					return true
				end
			end
			local fallback = oldUserOwnsGamePass or originalUserOwnsGamePass
			if fallback then
				return fallback(self, userId, id)
			end
		end))

		local oldPlayerOwnsAsset
		local originalPlayerOwnsAsset = MarketplaceService.PlayerOwnsAsset
		oldPlayerOwnsAsset = hookfunction(MarketplaceService.PlayerOwnsAsset, newcclosure(function(self, playerInstance, id)
			if not checkcaller() then
				local assetId = tonumber(id)
				if isSpoofing or (assetId and spoofedItems[assetId] and spoofedItems[assetId].Active) then
					return true
				end
			end
			local fallback = oldPlayerOwnsAsset or originalPlayerOwnsAsset
			if fallback then
				return fallback(self, playerInstance, id)
			end
		end))

		local oldUserHasBadge
		local originalUserHasBadge = BadgeService.UserHasBadgeAsync
		oldUserHasBadge = hookfunction(BadgeService.UserHasBadgeAsync, newcclosure(function(self, userId, id)
			if not checkcaller() then
				local badgeId = tonumber(id)
				if isSpoofing or (badgeId and spoofedItems[badgeId] and spoofedItems[badgeId].Active) then
					return true
				end
			end
			local fallback = oldUserHasBadge or originalUserHasBadge
			if fallback then
				return fallback(self, userId, id)
			end
		end))
	end
else
	warn("Aviso: Seu executor não suporta injeções 'hookmetamethod' / 'hookfunction'.")
end

-- Simulação de compras bem-sucedidas quando solicitado
MarketplaceService.PromptGamePassPurchaseRequested:Connect(function(plr, id)
	local item = spoofedItems[id]
	if plr == player and (isSpoofing or (item and item.Active)) then
		task.spawn(function()
			task.wait(0.5)
			if firesignal then
				firesignal(MarketplaceService.PromptGamePassPurchaseFinished, player, id, true)
			end
		end)
	end
end)

MarketplaceService.PromptProductPurchaseRequested:Connect(function(plr, id)
	local item = spoofedItems[id]
	if plr == player and (isSpoofing or (item and item.Active)) then
		task.spawn(function()
			task.wait(0.5)
			if firesignal then
				firesignal(MarketplaceService.PromptProductPurchaseFinished, player.UserId, id, true)
			end
		end)
	end
end)

-- ========================================== --
-- SISTEMA INSPECTOR (PEGAR VARIÁVEIS DE ROBUX)
-- ========================================== --
local isInspecting = false

local function formatRobuxInfo(info, id, infoType)
	local enumStr = "Enum.InfoType." .. infoType.Name
	local purchaseCode = ""
	if infoType == Enum.InfoType.GamePass then
		purchaseCode = string.format("game:GetService('MarketplaceService'):PromptGamePassPurchase(game.Players.LocalPlayer, %d)", id)
	elseif infoType == Enum.InfoType.Product then
		purchaseCode = string.format("game:GetService('MarketplaceService'):PromptProductPurchase(game.Players.LocalPlayer, %d)", id)
	else
		purchaseCode = string.format("game:GetService('MarketplaceService'):PromptPurchase(game.Players.LocalPlayer, %d)", id)
	end
	return string.format("local Item_Nome = \"%s\"\nlocal Item_ID = %d\nlocal Item_Preco = \"%s\"\nlocal Item_Enum = %s\n\n-- Codigo para comprar:\n%s", info.Name or "Desconhecido", id, tostring(info.PriceInRobux or "Desconhecido"), enumStr, purchaseCode)
end

local function onPromptIntercepted(id, infoType)
	if isSpoofing then return end

	robuxStatus.Text = "Processando interceptação..."; robuxStatus.TextColor3 = Color3.fromRGB(255, 200, 50)
	task.spawn(function()
		local success, info = pcall(function() return MarketplaceService:GetProductInfo(id, infoType) end)
		if success and info then
			robuxDetailsBox.Text = formatRobuxInfo(info, id, infoType)
			robuxStatus.Text = "Prompt de Robux Interceptado!"
			robuxStatus.TextColor3 = Color3.fromRGB(0, 255, 100)
		else
			robuxDetailsBox.Text = string.format("Erro ao pegar info.\nID Detectado: %d", id)
			robuxStatus.Text = "Item detectado (Erro de API)"
			robuxStatus.TextColor3 = Color3.fromRGB(255, 100, 50)
		end
	end)
end

MarketplaceService.PromptPurchaseRequested:Connect(function(plr, assetId)
	if plr == player then onPromptIntercepted(assetId, Enum.InfoType.Asset) end
end)
MarketplaceService.PromptProductPurchaseRequested:Connect(function(plr, productId)
	if plr == player then onPromptIntercepted(productId, Enum.InfoType.Product) end
end)
MarketplaceService.PromptGamePassPurchaseRequested:Connect(function(plr, gamePassId)
	if plr == player then onPromptIntercepted(gamePassId, Enum.InfoType.GamePass) end
end)

local function scanUIAtPosition(position)
	local pos2D = Vector2.new(position.X, position.Y)
	local hitObjects = PlayerGui:GetGuiObjectsAtPosition(pos2D.X, pos2D.Y)
	for _, obj in ipairs(hitObjects) do
		if obj:IsDescendantOf(screenGui) then continue end
		if obj:IsA("GuiButton") or obj:IsA("TextLabel") or obj:IsA("ImageLabel") then
			local text = ""
			pcall(function() text = obj.Text or "" end)
			local possibleId = string.match(text, "%d+") or string.match(obj.Name, "%d+") or "Nenhum numero"
			robuxDetailsBox.Text = string.format("--- OBJETO DETECTADO ---\nNome: %s\nClasse: %s\nTexto: \"%s\"\nID Possivel: %s\n\nCaminho:\n%s", obj.Name, obj.ClassName, text, possibleId, obj:GetFullName())
			robuxStatus.Text = "UI Analisada!"; robuxStatus.TextColor3 = Color3.fromRGB(0, 180, 255)
			break
		end
	end
end

UserInputService.InputChanged:Connect(function(input)
	if isInspecting and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		scanUIAtPosition(input.Position)
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if isInspecting and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		scanUIAtPosition(input.Position)
	end
end)

-- ========================================== --
-- INTERAÇÃO DOS BOTOES INTERNOS E ACIONAMENTOS
-- ========================================== --
openBtn.MouseButton1Click:Connect(function() mainFrame.Visible = true; openBtn.Visible = false end)
closeBtn.MouseButton1Click:Connect(function() mainFrame.Visible = false; openBtn.Visible = true end)

toggleFlyBtn.MouseButton1Click:Connect(function()
	if isFlying then stopFlying() else startFlying() end
end)
speedInput.FocusLost:Connect(function()
	local newSpeed = tonumber(speedInput.Text);
	if newSpeed then flySpeed = newSpeed else speedInput.Text = tostring(flySpeed) end
end)

-- Ativação da Velocidade CFrame
toggleSpeedBtn.MouseButton1Click:Connect(function()
	speedActive = not speedActive
	toggleSpeedBtn.Text = speedActive and "Bypass Speed: ATIVADO" or "Bypass Speed: DESATIVADO"
	toggleSpeedBtn.BackgroundColor3 = speedActive and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
end)

runSpeedInput.FocusLost:Connect(function()
	local newSpeed = tonumber(runSpeedInput.Text)
	if newSpeed then customWalkSpeed = newSpeed else runSpeedInput.Text = tostring(customWalkSpeed) end
end)

-- Conexão da ativação do Pulo
toggleJumpBtn.MouseButton1Click:Connect(function()
	jumpActive = not jumpActive
	toggleJumpBtn.Text = jumpActive and "Bypass Jump: ATIVADO" or "Bypass Jump: DESATIVADO"
	toggleJumpBtn.BackgroundColor3 = jumpActive and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
end)

jumpInput.FocusLost:Connect(function()
	local newJump = tonumber(jumpInput.Text)
	if newJump then customJumpPower = newJump else jumpInput.Text = tostring(customJumpPower) end
end)

-- Conexão da ativação da Vida
toggleHealthBtn.MouseButton1Click:Connect(function()
	healthActive = not healthActive
	toggleHealthBtn.Text = healthActive and "Bypass Vida: ATIVADO" or "Bypass Vida: DESATIVADO"
	toggleHealthBtn.BackgroundColor3 = healthActive and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)

	if healthActive and humanoid then
		pcall(function()
			humanoid.MaxHealth = customHealthValue
			humanoid.Health = customHealthValue
		end)
	end
end)

healthInput.FocusLost:Connect(function()
	local newHealth = tonumber(healthInput.Text)
	if newHealth then
		customHealthValue = newHealth
		if healthActive and humanoid then
			pcall(function()
				humanoid.MaxHealth = customHealthValue
				humanoid.Health = customHealthValue
			end)
		end
	else
		healthInput.Text = tostring(customHealthValue)
	end
end)

-- Lógica e Conexão de Fake Lag (Rate Limiting Implementado)
local lastNetworkUpdate = 0
local function updateIncomingLag()
	local now = os.clock()
	if now - lastNetworkUpdate < 0.5 then return end -- Cooldown limitador de requisições de rede (500ms)
	lastNetworkUpdate = now

	pcall(function()
		if fakeLagActive then
			settings().Network.IncomingReplicationLag = fakeLagValue / 1000
		else
			settings().Network.IncomingReplicationLag = 0
		end
	end)
end

toggleLagBtn.MouseButton1Click:Connect(function()
	fakeLagActive = not fakeLagActive
	toggleLagBtn.Text = fakeLagActive and "Simular Ping Alto: ATIVADO" or "Simular Ping Alto: DESATIVADO"
	toggleLagBtn.BackgroundColor3 = fakeLagActive and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
	updateIncomingLag()
end)

lagValueInput.FocusLost:Connect(function()
	local newVal = tonumber(lagValueInput.Text)
	if newVal and newVal >= 0 then
		fakeLagValue = newVal
		if fakeLagActive then
			updateIncomingLag()
		end
	else
		lagValueInput.Text = tostring(fakeLagValue)
	end
end)

togglePhysLagBtn.MouseButton1Click:Connect(function()
	physicalLagActive = not physicalLagActive
	togglePhysLagBtn.Text = physicalLagActive and "Blink Lag (Físico): ATIVADO" or "Blink Lag (Físico): DESATIVADO"
	togglePhysLagBtn.BackgroundColor3 = physicalLagActive and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
end)

physLagInput.FocusLost:Connect(function()
	local newVal = tonumber(physLagInput.Text)
	if newVal and newVal > 0 then
		physicalLagDelay = newVal
	else
		physLagInput.Text = tostring(physicalLagDelay)
	end
end)

-- Loop que executa o Blink Lag Físico (Ancoragem por micro-segundos)
task.spawn(function()
	while true do
		task.wait(0.1)
		if physicalLagActive then
			pcall(function()
				if hrp and humanoid and humanoid.Health > 0 and not isFlying and not antiRespawnActive then
					local originalAnchored = hrp.Anchored
					hrp.Anchored = true
					task.wait(physicalLagDelay)
					hrp.Anchored = originalAnchored
				end
			end)
		end
	end
end)

copyBtn.MouseButton1Click:Connect(function()
	local success = pcall(function() setclipboard(coordsBox.Text) end)
	copyBtn.Text = success and "Copiado!" or "Copie manualmente"
	copyBtn.BackgroundColor3 = success and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 150, 50)
	task.wait(1.5);
	copyBtn.Text = "Copiar Coordenadas Atuais"; copyBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 200)
end)

-- Ação de teleporte seguro com as correções
teleportBtn.MouseButton1Click:Connect(function()
	if hrp then
		local currentInputText = tpCoordsInput.Text
		local targetVector = parseCoords(currentInputText)

		if targetVector then
			teleportBtn.Text = "Iniciando Travessia..."
			teleportBtn.BackgroundColor3 = Color3.fromRGB(200, 150, 50)

			task.spawn(function()
				local success = teleportBypass(targetVector)
				if success then
					teleportBtn.Text = "Teleportado com Sucesso!"
					teleportBtn.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
				else
					teleportBtn.Text = "Erro ao Teleportar!"
					teleportBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
				end
				task.wait(1.5)
				teleportBtn.Text = "Teleportar"
				teleportBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
			end)
		else
			teleportBtn.Text = "Formato de Coordenada Inválido!"
			teleportBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
			task.wait(1.5)
			teleportBtn.Text = "Teleportar"
			teleportBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
		end
	end
end)

toggleInspectBtn.MouseButton1Click:Connect(function()
	isInspecting = not isInspecting
	toggleInspectBtn.Text = isInspecting and "Modo Inspeção: ATIVADO" or "Modo Inspeção: DESATIVADO"
	toggleInspectBtn.BackgroundColor3 = isInspecting and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 100, 50)
	robuxStatus.Text = isInspecting and "Mova ou toque na tela..." or "Aguardando item ou clique..."
	robuxStatus.TextColor3 = isInspecting and Color3.fromRGB(0, 180, 255) or Color3.fromRGB(200, 200, 200)
end)

copyRobuxBtn.MouseButton1Click:Connect(function()
	local success = pcall(function() setclipboard(robuxDetailsBox.Text) end)
	copyRobuxBtn.Text = success and "Copiado com sucesso!" or "Selecione e copie acima"
	copyRobuxBtn.BackgroundColor3 = success and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 150, 50)
	task.wait(2); copyRobuxBtn.Text = "Copiar Variáveis"; copyRobuxBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 150)
end)

-- Botão de Ativação do Anti-Respawn / Trava de Posição
toggleRespawnBtn.MouseButton1Click:Connect(function()
	antiRespawnActive = not antiRespawnActive

	if antiRespawnActive then
		toggleRespawnBtn.Text = "Manter Posição (Anti-Respawn): ON"
		toggleRespawnBtn.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
		if hrp then lastAliveCFrame = hrp.CFrame end
	else
		toggleRespawnBtn.Text = "Manter Posição (Anti-Respawn): OFF"
		toggleRespawnBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
		pcall(function()
			if hrp then hrp.Anchored = false end
		end)
	end
end)

-- Inicialização da aba de exibição inicial padrão
showTab("Voo")
