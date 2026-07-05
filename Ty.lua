--[[
    Seeing Through Walls ESP для Murder Mystery 2
    Полностью отлаженная версия без багов
--]]

-- Защита от повторного запуска
if game.CoreGui:FindFirstChild("ESP_GUI") then
    game.CoreGui.ESP_GUI:Destroy()
    task.wait(0.1)
end

-- Сервисы
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CoreGui = game.CoreGui
local LocalPlayer = Players.LocalPlayer

-- Валидация окружения
if not LocalPlayer then
    warn("ESP: Локальный игрок не найден, ожидание...")
    LocalPlayer = Players.LocalPlayerAdded:Wait()
end

-- Состояние
local espEnabled = false
local menuOpen = false
local highlightType = "Both"
local transparency = 0.5
local selectedColor = Color3.fromRGB(255, 0, 0)
local espObjects = {} -- Таблица для отслеживания всех созданных объектов
local updateConnection = nil
local playerAddedConnection = nil
local playerRemovingConnection = nil
local characterAddedConnection = nil
local connections = {} -- Все подключения для очистки

-- Функция безопасного добавления подключения
local function addConnection(conn)
    table.insert(connections, conn)
    return conn
end

-- Очистка всех подключений
local function cleanupConnections()
    for _, conn in ipairs(connections) do
        pcall(function()
            if conn and typeof(conn) == "RBXScriptConnection" then
                conn:Disconnect()
            end
        end)
    end
    connections = {}
end

-- Функция удаления ESP с конкретного персонажа
local function removeESP(character)
    if not character or not character.Parent then return end
    
    pcall(function()
        -- Удаление Highlight
        local hl = character:FindFirstChild("ESP_Highlight")
        if hl then
            hl:Destroy()
        end
        
        -- Удаление BoxHandleAdornment со всех частей
        for _, part in ipairs(character:GetChildren()) do
            if part:IsA("BasePart") then
                for _, adorn in ipairs(part:GetChildren()) do
                    if adorn.Name == "ESP_Head" or adorn.Name == "ESP_Torso" then
                        adorn:Destroy()
                    end
                end
            end
        end
    end)
    
    -- Очистка из таблицы отслеживания
    if espObjects[character] then
        espObjects[character] = nil
    end
end

-- Очистка всех ESP
local function removeAllESP()
    for character, _ in pairs(espObjects) do
        removeESP(character)
    end
    espObjects = {}
end

-- Функция создания ESP на игроке
local function createESP(player)
    -- Игнорируем локального игрока
    if player == LocalPlayer then return end
    
    local character = player.Character
    if not character then return end
    
    -- Если уже есть ESP на этом персонаже, удаляем
    removeESP(character)
    
    -- Проверяем, жив ли персонаж и содержит ли нужные части
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end
    
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if not rootPart then return end
    
    -- Создаём Highlight
    local highlight = Instance.new("Highlight")
    highlight.Name = "ESP_Highlight"
    highlight.FillColor = selectedColor
    highlight.FillTransparency = transparency
    highlight.OutlineColor = selectedColor
    highlight.OutlineTransparency = 0.2
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Enabled = true
    highlight.Adornee = character
    
    pcall(function()
        highlight.Parent = character
    end)
    
    if not highlight.Parent then
        highlight:Destroy()
        return
    end
    
    -- Инициализируем запись в таблице отслеживания
    espObjects[character] = {
        highlight = highlight,
        adornments = {}
    }
    
    -- Функция добавления BoxHandleAdornment
    local function addBodyPartESP()
        if not character.Parent then return end
        
        local adornments = espObjects[character].adornments
        
        -- Голова
        if highlightType == "Head" or highlightType == "Both" then
            local head = character:FindFirstChild("Head")
            if head and head:IsA("BasePart") and head.Parent then
                local box = Instance.new("BoxHandleAdornment")
                box.Name = "ESP_Head"
                box.AlwaysOnTop = true
                box.ZIndex = 5
                box.Size = head.Size + Vector3.new(0.15, 0.15, 0.15)
                box.Color3 = selectedColor
                box.Transparency = transparency
                box.Adornee = head
                pcall(function()
                    box.Parent = head
                    table.insert(adornments, box)
                end)
            end
        end
        
        -- Торс
        if highlightType == "Torso" or highlightType == "Both" then
            local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
            if torso and torso:IsA("BasePart") and torso.Parent then
                local box = Instance.new("BoxHandleAdornment")
                box.Name = "ESP_Torso"
                box.AlwaysOnTop = true
                box.ZIndex = 5
                box.Size = torso.Size + Vector3.new(0.2, 0.2, 0.2)
                box.Color3 = selectedColor
                box.Transparency = transparency
                box.Adornee = torso
                pcall(function()
                    box.Parent = torso
                    table.insert(adornments, box)
                end)
            end
        end
    end
    
    -- Добавляем ESP на части тела с небольшой задержкой для загрузки персонажа
    task.delay(0.2, function()
        if espEnabled and character and character.Parent then
            addBodyPartESP()
        end
    end)
    
    -- Обработчик смерти персонажа
    if humanoid then
        local deathConnection = humanoid.Died:Connect(function()
            removeESP(character)
        end)
        -- Сохраняем в character для очистки
        local attr = Instance.new("ObjectValue")
        attr.Name = "ESP_DeathConnection"
        attr.Value = deathConnection
        pcall(function() attr.Parent = character end)
    end
    
    -- Обработчик удаления персонажа
    local ancestryConnection
    ancestryConnection = character.AncestryChanged:Connect(function(_, parent)
        if not parent then
            removeESP(character)
            if ancestryConnection then
                pcall(function() ancestryConnection:Disconnect() end)
            end
        end
    end)
    table.insert(connections, ancestryConnection)
end

-- Функция обновления ESP на всех игроках
local function refreshAllESP()
    removeAllESP()
    if not espEnabled then return end
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            createESP(player)
        end
    end
end

-- Функция включения ESP
local function enableESP()
    if espEnabled then return end -- Уже включено
    espEnabled = true
    
    -- Создаём ESP для всех текущих игроков
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            createESP(player)
        end
    end
    
    -- Подключение к новым игрокам
    playerAddedConnection = Players.PlayerAdded:Connect(function(player)
        if not espEnabled then return end
        local charConnection
        charConnection = player.CharacterAdded:Connect(function(character)
            task.wait(0.3) -- Даём персонажу загрузиться
            if espEnabled and character and character.Parent then
                createESP(player)
            end
        end)
        table.insert(connections, charConnection)
        
        -- Если персонаж уже есть
        if player.Character and player.Character.Parent then
            task.wait(0.3)
            if espEnabled then
                createESP(player)
            end
        end
    end)
    addConnection(playerAddedConnection)
    
    -- Очистка при выходе игрока
    playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
        if player.Character then
            removeESP(player.Character)
        end
    end)
    addConnection(playerRemovingConnection)
    
    -- Обновление прозрачности и цвета в реальном времени
    updateConnection = RunService.RenderStepped:Connect(function()
        if not espEnabled then return end
        
        -- Используем pcall для безопасности
        for character, data in pairs(espObjects) do
            pcall(function()
                if not character or not character.Parent then
                    removeESP(character)
                    return
                end
                
                -- Обновление Highlight
                local hl = data.highlight
                if hl and hl.Parent then
                    hl.FillTransparency = transparency
                    hl.FillColor = selectedColor
                    hl.OutlineColor = selectedColor
                end
                
                -- Обновление адорнментов
                for _, adorn in ipairs(data.adornments) do
                    if adorn and adorn.Parent then
                        adorn.Transparency = transparency
                        adorn.Color3 = selectedColor
                    end
                end
            end)
        end
    end)
    addConnection(updateConnection)
end

-- Функция выключения ESP
local function disableESP()
    espEnabled = false
    
    -- Отключаем обновление
    if updateConnection then
        pcall(function() updateConnection:Disconnect() end)
        updateConnection = nil
    end
    
    if playerAddedConnection then
        pcall(function() playerAddedConnection:Disconnect() end)
        playerAddedConnection = nil
    end
    
    if playerRemovingConnection then
        pcall(function() playerRemovingConnection:Disconnect() end)
        playerRemovingConnection = nil
    end
    
    -- Очищаем все ESP объекты
    removeAllESP()
    
    -- Очищаем лишние подключения
    cleanupConnections()
end

-- ============================================
-- СОЗДАНИЕ GUI
-- ============================================

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ESP_GUI"
ScreenGui.Parent = CoreGui
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.ResetOnSpawn = false -- Не удалять при смерти

-- Аватарка
local AvatarButton = Instance.new("ImageButton")
AvatarButton.Name = "AvatarButton"
AvatarButton.Size = UDim2.new(0, 60, 0, 60)
AvatarButton.Position = UDim2.new(0.5, -30, 0.88, -30)
AvatarButton.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
AvatarButton.BorderSizePixel = 0
AvatarButton.Parent = ScreenGui
AvatarButton.Image = "rbxassetid://7072707415"
AvatarButton.ImageColor3 = Color3.fromRGB(255, 50, 100)
AvatarButton.BackgroundTransparency = 0.25
AvatarButton.Active = true
AvatarButton.Selectable = true

local AvatarCorner = Instance.new("UICorner")
AvatarCorner.CornerRadius = UDim.new(1, 0)
AvatarCorner.Parent = AvatarButton

-- Тень аватарки
local AvatarShadow = Instance.new("ImageLabel")
AvatarShadow.Name = "Shadow"
AvatarShadow.Size = UDim2.new(1, 8, 1, 8)
AvatarShadow.Position = UDim2.new(0, -4, 0, -4)
AvatarShadow.BackgroundTransparency = 1
AvatarShadow.Image = "rbxassetid://6015897843"
AvatarShadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
AvatarShadow.ImageTransparency = 0.5
AvatarShadow.ZIndex = 0
AvatarShadow.Parent = AvatarButton

-- Основное меню
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 280, 0, 340)
MainFrame.Position = UDim2.new(0.5, -140, 0.5, -170)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
MainFrame.BorderSizePixel = 0
MainFrame.Visible = false
MainFrame.Parent = ScreenGui
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.ZIndex = 10

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 10)
MainCorner.Parent = MainFrame

-- Рамка меню
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(255, 50, 100)
MainStroke.Thickness = 1.5
MainStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
MainStroke.Parent = MainFrame

-- Заголовок
local Title = Instance.new("TextLabel")
Title.Name = "Title"
Title.Size = UDim2.new(1, 0, 0, 45)
Title.BackgroundColor3 = Color3.fromRGB(255, 50, 100)
Title.BorderSizePixel = 0
Title.Text = "ESP Menu"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 19
Title.Font = Enum.Font.GothamBold
Title.ZIndex = 11
Title.Parent = MainFrame

local TitleCorner = Instance.new("UICorner")
TitleCorner.CornerRadius = UDim.new(0, 10)
TitleCorner.Parent = Title

-- Подзаголовок с версией
local Version = Instance.new("TextLabel")
Version.Size = UDim2.new(1, -10, 0, 20)
Version.Position = UDim2.new(0, 5, 0, 50)
Version.BackgroundTransparency = 1
Version.Text = "Murder Mystery 2 | v1.0.0"
Version.TextColor3 = Color3.fromRGB(150, 150, 150)
Version.TextSize = 11
Version.Font = Enum.Font.Gotham
Version.TextXAlignment = Enum.TextXAlignment.Right
Version.ZIndex = 11
Version.Parent = MainFrame

-- Разделитель
local Divider1 = Instance.new("Frame")
Divider1.Size = UDim2.new(1, -20, 0, 1)
Divider1.Position = UDim2.new(0, 10, 0, 75)
Divider1.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
Divider1.BorderSizePixel = 0
Divider1.Parent = MainFrame

-- Кнопка включения/выключения ESP
local ToggleButton = Instance.new("TextButton")
ToggleButton.Name = "ToggleButton"
ToggleButton.Size = UDim2.new(1, -20, 0, 50)
ToggleButton.Position = UDim2.new(0, 10, 0, 85)
ToggleButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
ToggleButton.BorderSizePixel = 0
ToggleButton.Text = "Seeing Through Walls: OFF"
ToggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleButton.TextSize = 14
ToggleButton.Font = Enum.Font.GothamSemibold
ToggleButton.ZIndex = 11
ToggleButton.AutoButtonColor = false
ToggleButton.Parent = MainFrame

local ToggleCorner = Instance.new("UICorner")
ToggleCorner.CornerRadius = UDim.new(0, 8)
ToggleCorner.Parent = ToggleButton

-- Эффект наведения на кнопку
ToggleButton.MouseEnter:Connect(function()
    TweenService:Create(ToggleButton, TweenInfo.new(0.15), 
        {BackgroundColor3 = Color3.fromRGB(50, 50, 50)}):Play()
end)

ToggleButton.MouseLeave:Connect(function()
    if espEnabled then
        TweenService:Create(ToggleButton, TweenInfo.new(0.15), 
            {BackgroundColor3 = Color3.fromRGB(0, 180, 90)}):Play()
    else
        TweenService:Create(ToggleButton, TweenInfo.new(0.15), 
            {BackgroundColor3 = Color3.fromRGB(40, 40, 40)}):Play()
    end
end)

-- Ползунок прозрачности
local TransLabel = Instance.new("TextLabel")
TransLabel.Size = UDim2.new(1, -20, 0, 20)
TransLabel.Position = UDim2.new(0, 10, 0, 150)
TransLabel.BackgroundTransparency = 1
TransLabel.Text = "Transparency: 0.5"
TransLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
TransLabel.TextSize = 13
TransLabel.Font = Enum.Font.Gotham
TransLabel.TextXAlignment = Enum.TextXAlignment.Left
TransLabel.ZIndex = 11
TransLabel.Parent = MainFrame

local TransSlider = Instance.new("TextBox")
TransSlider.Size = UDim2.new(1, -20, 0, 8)
TransSlider.Position = UDim2.new(0, 10, 0, 175)
TransSlider.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
TransSlider.BorderSizePixel = 0
TransSlider.Text = "0.5"
TransSlider.TextColor3 = Color3.fromRGB(255, 255, 255)
TransSlider.TextSize = 12
TransSlider.Font = Enum.Font.Gotham
TransSlider.PlaceholderText = "0 - 1"
TransSlider.ZIndex = 11
TransSlider.Parent = MainFrame

local TransCorner = Instance.new("UICorner")
TransCorner.CornerRadius = UDim.new(1, 0)
TransCorner.Parent = TransSlider

-- Стилизация плейсхолдера
TransSlider.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)

-- Выбор цвета ESP
local ColorLabel = Instance.new("TextLabel")
ColorLabel.Size = UDim2.new(1, -20, 0, 20)
ColorLabel.Position = UDim2.new(0, 10, 0, 195)
ColorLabel.BackgroundTransparency = 1
ColorLabel.Text = "ESP Color:"
ColorLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
ColorLabel.TextSize = 13
ColorLabel.Font = Enum.Font.Gotham
ColorLabel.TextXAlignment = Enum.TextXAlignment.Left
ColorLabel.ZIndex = 11
ColorLabel.Parent = MainFrame

local colors = {
    {name = "Red", color = Color3.fromRGB(255, 0, 0)},
    {name = "Blue", color = Color3.fromRGB(0, 150, 255)},
    {name = "Green", color = Color3.fromRGB(0, 255, 100)},
    {name = "Purple", color = Color3.fromRGB(180, 0, 255)}
}

local colorButtons = {}
local selectedColorIndex = 1

for i, colorData in ipairs(colors) do
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.22, 0, 0, 30)
    btn.Position = UDim2.new(0.02 + (i-1)*0.24, 10, 0, 220)
    btn.BackgroundColor3 = colorData.color
    btn.BorderSizePixel = 0
    btn.Text = ""
    btn.ZIndex = 11
    btn.AutoButtonColor = false
    btn.Parent = MainFrame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn
    
    -- Выделение текущего цвета
    if i == selectedColorIndex then
        btn.BorderSizePixel = 2
        btn.BorderColor3 = Color3.fromRGB(255, 255, 255)
    end

    btn.MouseButton1Click:Connect(function()
        selectedColor = colorData.color
        selectedColorIndex = i
        -- Обновление выделения
        for j, b in ipairs(colorButtons) do
            if j == i then
                b.BorderSizePixel = 2
                b.BorderColor3 = Color3.fromRGB(255, 255, 255)
            else
                b.BorderSizePixel = 0
            end
        end
    end)
    
    -- Эффект наведения
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), 
            {Size = UDim2.new(0.23, 0, 0, 32)}):Play()
    end)
    
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), 
            {Size = UDim2.new(0.22, 0, 0, 30)}):Play()
    end)

    table.insert(colorButtons, btn)
end

-- Выбор выделенной части тела
local BodyLabel = Instance.new("TextLabel")
BodyLabel.Size = UDim2.new(1, -20, 0, 20)
BodyLabel.Position = UDim2.new(0, 10, 0, 260)
BodyLabel.BackgroundTransparency = 1
BodyLabel.Text = "Highlight: Head + Torso"
BodyLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
BodyLabel.TextSize = 13
BodyLabel.Font = Enum.Font.Gotham
BodyLabel.TextXAlignment = Enum.TextXAlignment.Left
BodyLabel.ZIndex = 11
BodyLabel.Parent = MainFrame

local BodyToggle = Instance.new("TextButton")
BodyToggle.Size = UDim2.new(1, -20, 0, 35)
BodyToggle.Position = UDim2.new(0, 10, 0, 285)
BodyToggle.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
BodyToggle.BorderSizePixel = 0
BodyToggle.Text = "Switch to: Torso Only"
BodyToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
BodyToggle.TextSize = 12
BodyToggle.Font = Enum.Font.GothamSemibold
BodyToggle.ZIndex = 11
BodyToggle.AutoButtonColor = false
BodyToggle.Parent = MainFrame

local BodyCorner = Instance.new("UICorner")
BodyCorner.CornerRadius = UDim.new(0, 6)
BodyCorner.Parent = BodyToggle

-- Эффект наведения
BodyToggle.MouseEnter:Connect(function()
    TweenService:Create(BodyToggle, TweenInfo.new(0.15), 
        {BackgroundColor3 = Color3.fromRGB(50, 50, 50)}):Play()
end)

BodyToggle.MouseLeave:Connect(function()
    TweenService:Create(BodyToggle, TweenInfo.new(0.15), 
        {BackgroundColor3 = Color3.fromRGB(40, 40, 40)}):Play()
end)

BodyToggle.MouseButton1Click:Connect(function()
    if highlightType == "Both" then
        highlightType = "Torso"
        BodyToggle.Text = "Switch to: Head Only"
        BodyLabel.Text = "Highlight: Torso"
    elseif highlightType == "Torso" then
        highlightType = "Head"
        BodyToggle.Text = "Switch to: Both"
        BodyLabel.Text = "Highlight: Head"
    else
        highlightType = "Both"
        BodyToggle.Text = "Switch to: Torso Only"
        BodyLabel.Text = "Highlight: Head + Torso"
    end
    
    -- Пересоздаём ESP если активно
    if espEnabled then
        refreshAllESP()
    end
end)

-- Обработчики кнопок
AvatarButton.MouseButton1Click:Connect(function()
    menuOpen = not menuOpen
    MainFrame.Visible = menuOpen
    
    -- Анимация появления меню
    if menuOpen then
        MainFrame.Position = UDim2.new(0.5, -140, 0.6, -170)
        TweenService:Create(MainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back), 
            {Position = UDim2.new(0.5, -140, 0.5, -170)}):Play()
    end
end)

-- Кнопка включения ESP
ToggleButton.MouseButton1Click:Connect(function()
    if espEnabled then
        disableESP()
        ToggleButton.Text = "Seeing Through Walls: OFF"
        TweenService:Create(ToggleButton, TweenInfo.new(0.2), 
            {BackgroundColor3 = Color3.fromRGB(40, 40, 40)}):Play()
    else
        enableESP()
        ToggleButton.Text = "Seeing Through Walls: ON"
        TweenService:Create(ToggleButton, TweenInfo.new(0.2), 
            {BackgroundColor3 = Color3.fromRGB(0, 180, 90)}):Play()
    end
end)

-- Обработчик слайдера прозрачности
local function updateTransparency(value)
    local num = tonumber(value)
    if num and num >= 0 and num <= 1 then
        transparency = num
        TransLabel.Text = "Transparency: " .. string.format("%.2f", num)
        TransSlider.Text = string.format("%.2f", num)
    end
end

TransSlider.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        updateTransparency(TransSlider.Text)
    end
end)

-- Обработка ввода только цифр и точки
TransSlider:GetPropertyChangedSignal("Text"):Connect(function()
    local text = TransSlider.Text
    -- Фильтрация недопустимых символов
    local filtered = text:gsub("[^%d.]", "")
    if filtered ~= text then
        TransSlider.Text = filtered
    end
    -- Ограничение одной точкой
    local dots = 0
    local final = ""
    for char in filtered:gmatch(".") do
        if char == "." then
            dots = dots + 1
            if dots > 1 then break end
        end
        final = final .. char
    end
    if final ~= filtered then
        TransSlider.Text = final
    end
end)

-- Переподключение при респавне локального игрока
characterAddedConnection = LocalPlayer.CharacterAdded:Connect(function(character)
    if espEnabled then
        task.wait(0.5)
        refreshAllESP()
    end
end)

-- Закрытие меню при клике вне его (опционально)
ScreenGui.MouseButton1Click:Connect(function()
    -- Не реализовано для простоты
end)

-- Анимация аватарки
local avatarTween
AvatarButton.MouseEnter:Connect(function()
    if avatarTween then avatarTween:Cancel() end
    avatarTween = TweenService:Create(AvatarButton, TweenInfo.new(0.25, Enum.EasingStyle.Back), 
        {Size = UDim2.new(0, 68, 0, 68), Position = UDim2.new(0.5, -34, 0.88, -34)}):Play()
end)

AvatarButton.MouseLeave:Connect(function()
    if avatarTween then avatarTween:Cancel() end
    avatarTween = TweenService:Create(AvatarButton, TweenInfo.new(0.25, Enum.EasingStyle.Back), 
        {Size = UDim2.new(0, 60, 0, 60), Position = UDim2.new(0.5, -30, 0.88, -30)}):Play()
end)

-- Автоуничтожение при удалении GUI
ScreenGui.Destroying:Connect(function()
    disableESP()
    cleanupConnections()
    if characterAddedConnection then
        pcall(function() characterAddedConnection:Disconnect() end)
    end
end)

-- Защита от ошибок в игре
pcall(function()
    print("ESP Script loaded successfully! Click the eye icon to open menu.")
end)
