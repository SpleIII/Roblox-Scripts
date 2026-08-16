local DiscordLib = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/SpleIII-UI-Discord.lua"))()
local win = DiscordLib:Window("SpleIII Tools")

-- Вкладки (Сервера)
local serv = win:Server("Функции", "")
local Cheats = win:Server("Шутеры", "")
local Rost = win:Server("Rost Alpha", "rbxthumb://type=GameIcon&w=150&h=150&id=13769775130")
local MultiplierSimulatorX = win:Server("Multiplier X", "")
local OneStatPointEveryClick = win:Server("+1 Stat", "")
local Clicker = win:Server("Кликер", "")
local World = win:Server("Мир", "")
local Misc = win:Server("Прочее", "")
local Settings = win:Server("Настройки", "")
local Socials = win:Server("Ссылки", "")
local Screamer = win:Server("СКРИМЕР", "")

-- Функции
local Section = serv:Channel("Простые функции")

Section:Button("Включить флай (B)", function()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    
    local LocalPlayer = Players.LocalPlayer
    local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local Humanoid = Character:WaitForChild("Humanoid")
    local HumanoidRootPart = Character:WaitForChild("HumanoidRootPart")

    local flying = false
    local flySpeed = 100
    local maxFlySpeed = 1000
    local speedIncrement = 0.4
    local originalGravity = workspace.Gravity

    LocalPlayer.CharacterAdded:Connect(function(newCharacter) 
        Character = newCharacter
        Humanoid = Character:WaitForChild("Humanoid")
        HumanoidRootPart = Character:WaitForChild("HumanoidRootPart")
    end)

    local function randomizeValue(value, range)
        return value + (value * (math.random(-range, range) / 100))
    end

    local function fly()
        while flying do
            local MoveDirection = Vector3.new()
            local cameraCFrame = workspace.CurrentCamera.CFrame

            MoveDirection = MoveDirection + (UserInputService:IsKeyDown(Enum.KeyCode.W) and cameraCFrame.LookVector or Vector3.new())
            MoveDirection = MoveDirection - (UserInputService:IsKeyDown(Enum.KeyCode.S) and cameraCFrame.LookVector or Vector3.new())
            MoveDirection = MoveDirection - (UserInputService:IsKeyDown(Enum.KeyCode.A) and cameraCFrame.RightVector or Vector3.new())
            MoveDirection = MoveDirection + (UserInputService:IsKeyDown(Enum.KeyCode.D) and cameraCFrame.RightVector or Vector3.new())
            MoveDirection = MoveDirection + (UserInputService:IsKeyDown(Enum.KeyCode.Space) and Vector3.new(0, 1, 0) or Vector3.new())
            MoveDirection = MoveDirection - (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and Vector3.new(0, 1, 0) or Vector3.new())

            if MoveDirection.Magnitude > 0 then
                flySpeed = math.min(flySpeed + speedIncrement, maxFlySpeed) 
                MoveDirection = MoveDirection.Unit * math.min(randomizeValue(flySpeed, 10), maxFlySpeed)
                HumanoidRootPart.Velocity = MoveDirection * 0.5
            else
                HumanoidRootPart.Velocity = Vector3.new(0, 0, 0) 
            end

            RunService.RenderStepped:Wait() 
        end
    end

    UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if not gameProcessed and input.KeyCode == Enum.KeyCode.B then
            flying = not flying
            DiscordLib:Notification("Читы", "Флай - " .. (flying and "Включён" or "Выключен"), "Ок")
            if flying then
                workspace.Gravity = 0 
                fly()
            else
                flySpeed = 100 
                HumanoidRootPart.Velocity = Vector3.new(0, 0, 0)
                workspace.Gravity = originalGravity
            end
        end
    end)
end)

Section:Button("Включить Ноуклип (N)", function()
    loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/SpleIII-Noclip.lua"))()
end)

Section:Button("Свободная камера (Shift+P)", function()
    loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/Freecam.lua"))()
end)

Section:Slider("Скорость бега", 0, 250, 16, function(s)
    game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = s
end)

Section:Button("Сбросить скорость", function()
    game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = 16
end)

Section:Slider("Сила прыжка", 0, 500, 50, function(j)
    game.Players.LocalPlayer.Character.Humanoid.JumpPower = j
end)

Section:Button("Сбросить прыжок", function()
    game.Players.LocalPlayer.Character.Humanoid.JumpPower = 50
end)

Section:Slider("Гравитация", 0, 1000, 300, function(g)
    game.Workspace.Gravity = g
end)

Section:Button("Сбросить гравитацию", function()
    game.Workspace.Gravity = 300
end)

-- Шутеры

-- Шутеры
local WallHackChannel = Cheats:Channel("WallHack")

local wallhackESP = nil

local function initializeESP()
    if not wallhackESP then
        wallhackESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/ESP/library.lua"))()
    end
    return wallhackESP
end

WallHackChannel:Toggle("ВаллХак", false, function(state)
    if state then
        local esp = initializeESP()
        esp.Enabled = true
        DiscordLib:Notification("Читы", "WallHack - Включён", "Ок")
    else
        if wallhackESP then
            wallhackESP.Enabled = false
        end
        DiscordLib:Notification("Читы", "WallHack - Выключен", "Ок")
    end
end)

WallHackChannel:Toggle("Бокс", false, function(state)
    local esp = initializeESP()
    esp.ShowBox = state
end)

WallHackChannel:Toggle("Никнейм", false, function(state)
    local esp = initializeESP()
    esp.ShowName = state
end)

WallHackChannel:Toggle("Здоровье", false, function(state)
    local esp = initializeESP()
    esp.ShowHealth = state
end)

WallHackChannel:Toggle("Трасер", false, function(state)
    local esp = initializeESP()
    esp.ShowTracer = state
end)

WallHackChannel:Toggle("Дистанция", false, function(state)
    local esp = initializeESP()
    esp.ShowDistance = state
end)

-- AimBot
local AimBotChannel = Cheats:Channel("AimBot")

local aimbotEnabled = false
local fov = 120
local aimbotLoop = nil

local function getClosestPlayer()
    local Players = game:GetService("Players")
    local LocalPlayer = Players.LocalPlayer
    local Camera = workspace.CurrentCamera
    local closestPlayer = nil
    local closestDistance = fov
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and player.Character:FindFirstChild("Humanoid") and player.Character.Humanoid.Health > 0 then
            local humanoidRootPart = player.Character:FindFirstChild("HumanoidRootPart")
            if humanoidRootPart then
                local screenPoint, onScreen = Camera:WorldToViewportPoint(humanoidRootPart.Position)
                if onScreen then
                    local mouse = game:GetService("UserInputService"):GetMouseLocation()
                    local distance = (Vector2.new(screenPoint.X, screenPoint.Y) - Vector2.new(mouse.X, mouse.Y)).Magnitude
                    if distance < closestDistance then
                        closestDistance = distance
                        closestPlayer = player
                    end
                end
            end
        end
    end
    return closestPlayer
end

local function startAimbot()
    local teamCheck = false
    local smoothing = 1
    local predictionFactor = 0
    local highlightEnabled = true
    local lockPart = "Head"
    local ToggleKey = Enum.KeyCode.H

    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local Players = game:GetService("Players")

    local FOVring = Drawing.new("Circle")
    FOVring.Visible = true
    FOVring.Thickness = 1
    FOVring.Radius = fov
    FOVring.Transparency = 0.8
    FOVring.Color = Color3.fromRGB(255, 128, 128)
    FOVring.Position = workspace.CurrentCamera.ViewportSize / 2

    local currentTarget = nil
    local toggleState = false
    local debounce = false

    local function getClosest(cframe)
        local ray = Ray.new(cframe.Position, cframe.LookVector).Unit
        local target = nil
        local mag = math.huge
        local screenCenter = workspace.CurrentCamera.ViewportSize / 2

        for i, v in pairs(Players:GetPlayers()) do
            if v.Character and v.Character:FindFirstChild(lockPart) and v.Character:FindFirstChild("Humanoid") and v.Character:FindFirstChild("HumanoidRootPart") and v ~= Players.LocalPlayer and (v.Team ~= Players.LocalPlayer.Team or (not teamCheck)) then
                local screenPoint, onScreen = workspace.CurrentCamera:WorldToViewportPoint(v.Character[lockPart].Position)
                local distanceFromCenter = (Vector2.new(screenPoint.X, screenPoint.Y) - screenCenter).Magnitude

                if onScreen and distanceFromCenter <= fov then
                    local magBuf = (v.Character[lockPart].Position - ray:ClosestPoint(v.Character[lockPart].Position)).Magnitude
                    if magBuf < mag then
                        mag = magBuf
                        target = v
                    end
                end
            end
        end
        return target
    end

    local function updateFOVRing()
        FOVring.Position = workspace.CurrentCamera.ViewportSize / 2
        FOVring.Radius = fov
    end

    local function highlightTarget(target)
        if highlightEnabled and target and target.Character then
            local highlight = Instance.new("Highlight")
            highlight.Adornee = target.Character
            highlight.FillColor = Color3.fromRGB(255, 128, 128)
            highlight.OutlineColor = Color3.fromRGB(255, 0, 0)
            highlight.Parent = target.Character
        end
    end

    local function removeHighlight(target)
        if highlightEnabled and target and target.Character and target.Character:FindFirstChildOfClass("Highlight") then
            target.Character:FindFirstChildOfClass("Highlight"):Destroy()
        end
    end

    local function predictPosition(target)
        if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
            local velocity = target.Character.HumanoidRootPart.Velocity
            local position = target.Character[lockPart].Position
            return position + (velocity * predictionFactor)
        end
        return nil
    end

    local function handleToggle()
        if debounce then return end
        debounce = true
        toggleState = not toggleState
        wait(0.3)
        debounce = false
    end

    aimbotLoop = RunService.RenderStepped:Connect(function()
        if aimbotEnabled then
            updateFOVRing()
            local cam = workspace.CurrentCamera

            if UserInputService:IsKeyDown(ToggleKey) and not debounce then
                handleToggle()
            end

            if toggleState then
                if not currentTarget then
                    currentTarget = getClosest(cam.CFrame)
                    highlightTarget(currentTarget)
                end

                if currentTarget and currentTarget.Character and currentTarget.Character:FindFirstChild(lockPart) then
                    local predictedPosition = predictPosition(currentTarget)
                    if predictedPosition then
                        workspace.CurrentCamera.CFrame = workspace.CurrentCamera.CFrame:Lerp(CFrame.new(cam.CFrame.Position, predictedPosition), smoothing)
                    end
                    FOVring.Color = Color3.fromRGB(0, 255, 0)
                else
                    FOVring.Color = Color3.fromRGB(255, 128, 128)
                end
            else
                if currentTarget and highlightEnabled then
                    removeHighlight(currentTarget)
                end
                currentTarget = nil
                FOVring.Color = Color3.fromRGB(255, 128, 128)
            end
        end
    end)
end

local function stopAimbot()
    if aimbotLoop then
        aimbotLoop:Disconnect()
        aimbotLoop = nil
    end
end

AimBotChannel:Toggle("АимБот (H)", false, function(state)
    if state then
        aimbotEnabled = true
        startAimbot()
    else
        aimbotEnabled = false
        stopAimbot()
    end
end)

AimBotChannel:Slider("FOV", 0, 360, 120, function(fovrange)
    fov = fovrange
end)

-- Rost Alpha
local RostChannel = Rost:Channel("ВХ")

RostChannel:Button("Коптер ЕСП", function()
    local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/Rost-Alpha/Esp.lua"))()
    ESP.Players = false
    ESP.Boxes = false
    ESP.Names = true
    ESP:Toggle(true)
    ESP:AddObjectListener(Workspace.Minicopter, {
        Name = "Base",
        CustomName = "copter",
        Color = Color3.fromRGB(140, 0, 10),
        IsEnabled = "whatever"
    })
    ESP.whatever = true
end)

RostChannel:Button("Шкафы", function()
    local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/Rost-Alpha/Esp.lua"))()
    ESP.Players = false
    ESP.Boxes = false
    ESP.Names = true
    ESP:Toggle(true)
    ESP:AddObjectListener(Workspace.Builds, {
        Name = "ToolCupboardModel",
        CustomName = "Wardrobe",
        Color = Color3.fromRGB(0, 200, 150),
        IsEnabled = "whatever"
    })
    ESP.whatever = true
end)

RostChannel:Button("Конопля", function()
    local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/Rost-Alpha/Esp.lua"))()
    ESP.Players = false
    ESP.Boxes = false
    ESP.Names = true
    ESP:Toggle(true)
    ESP:AddObjectListener(Workspace.Hemp, {
        Name = "Hemp",
        CustomName = "Hemp",
        Color = Color3.fromRGB(0, 200, 150),
        IsEnabled = "whatever"
    })
    ESP.whatever = true
end)

RostChannel:Button("Серная руда", function()
    local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/Rost-Alpha/Esp.lua"))()
    ESP.Players = false
    ESP.Boxes = false
    ESP.Names = true
    ESP:Toggle(true)
    ESP:AddObjectListener(Workspace.ores, {
        Name = "Sulfur",
        CustomName = "Sulfur",
        Color = Color3.fromRGB(0, 200, 150),
        IsEnabled = "whatever"
    })
    ESP.whatever = true
end)

RostChannel:Button("Камень", function()
    local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/Rost-Alpha/Esp.lua"))()
    ESP.Players = false
    ESP.Boxes = false
    ESP.Names = true
    ESP:Toggle(true)
    ESP:AddObjectListener(Workspace.ores, {
        Name = "stone",
        CustomName = "stone",
        Color = Color3.fromRGB(0, 200, 150),
        IsEnabled = "whatever"
    })
    ESP.whatever = true
end)

RostChannel:Button("Железная руда", function()
    local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/Rost-Alpha/Esp.lua"))()
    ESP.Players = false
    ESP.Boxes = false
    ESP.Names = true
    ESP:Toggle(true)
    ESP:AddObjectListener(Workspace.ores, {
        Name = "iron",
        CustomName = "iron",
        Color = Color3.fromRGB(0, 200, 150),
        IsEnabled = "whatever"
    })
    ESP.whatever = true
end)

RostChannel:Button("Военный ящик", function()
    loadstring(game:HttpGet('https://pastebin.com/raw/txZYECdu'))()
end)

RostChannel:Button("Loot crate", function()
    loadstring(game:HttpGet('https://pastebin.com/raw/U12AvQcB'))()
end)

-- Multiplier Simulator X
local MSXChannel = MultiplierSimulatorX:Channel("Телепорты")

local function createTeleportDropdown(channel, name, data)
    local names = {}
    for i, v in ipairs(data) do
        table.insert(names, v[1])
    end
    channel:Dropdown(name, names, function(selected)
        for i, v in ipairs(data) do
            if v[1] == selected then
                game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = v[2]
            end
        end
    end)
end

local rebirthData = {}
local rebirthValues = {1, 3, 10, 20, 50, 100, 200, 450, 800, 1500, 3000, 5000, 7500}
for i, value in ipairs(rebirthValues) do
    local xOffset = 476.328491 + (i - 1) * 7
    table.insert(rebirthData, {value .. " Rebirth", CFrame.new(xOffset, 3.48207605, -9.50658226)})
end
createTeleportDropdown(MSXChannel, "Rebirth", rebirthData)

local ultraRebirthData = {}
local ultraRebirthValues = {1, 3, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000, 35000}
for i, value in ipairs(ultraRebirthValues) do
    local xOffset = 446.85965 - (i - 1) * 7
    table.insert(ultraRebirthData, {value .. " Ultra Rebirth", CFrame.new(xOffset, 3.6661948, 11.0857506)})
end
createTeleportDropdown(MSXChannel, "Ultra Rebirth", ultraRebirthData)

local prestigeData = {}
local prestigeValues = {1, 3, 10, 25, 50, 100, 200, 500, 1000, 2500, 5000, 10000, 20000}
for i, value in ipairs(prestigeValues) do
    local xOffset = 476.357727 + (i - 1) * 7
    table.insert(prestigeData, {value .. " Prestige", CFrame.new(xOffset, 3.66619503, 30.5769463)})
end
createTeleportDropdown(MSXChannel, "Prestige", prestigeData)

local ultraPrestigeData = {}
local ultraPrestigeValues = {1, 3, 10, 25, 50, 100, 250, 400, 800, 1400, 3000, 5000, 10000}
for i, value in ipairs(ultraPrestigeValues) do
    local xOffset = 446.85965 - (i - 1) * 7
    table.insert(ultraPrestigeData, {value .. " Ultra Prestige", CFrame.new(xOffset, 3.6661948, 61.0858421)})
end
createTeleportDropdown(MSXChannel, "Ultra Prestige", ultraPrestigeData)

local powerValues = {1, 3, 10, 25, 50, 100, 250, 400, 800, 1400, 3000, 5000, 10000}

local powerData = {}
for i, value in ipairs(powerValues) do
    local zOffset = -5.91956329 + (i - 1) * 7
    table.insert(powerData, {value .. " Power", CFrame.new(753.863037, 3.66619503, zOffset)})
end
createTeleportDropdown(MSXChannel, "Power", powerData)

local superPowerData = {}
for i, value in ipairs(powerValues) do
    local zOffset = -5.91956329 + (i - 1) * 7
    table.insert(superPowerData, {value .. " Super Power", CFrame.new(803.863159, 3.66619503, zOffset)})
end
createTeleportDropdown(MSXChannel, "Super Power", superPowerData)

local darkMatterData = {}
for i, value in ipairs(powerValues) do
    local zOffset = -5.91956329 + (i - 1) * 7
    table.insert(darkMatterData, {value .. " Dark Matter", CFrame.new(853.863281, 3.66619503, zOffset)})
end
createTeleportDropdown(MSXChannel, "Dark Matter", darkMatterData)

local ultraDarkMatterData = {}
for i, value in ipairs(powerValues) do
    local zOffset = -5.91956329 + (i - 1) * 7
    table.insert(ultraDarkMatterData, {value .. " Ultra Dark Matter", CFrame.new(903.363403, 3.66619503, zOffset)})
end
createTeleportDropdown(MSXChannel, "Ultra Dark Matter", ultraDarkMatterData)

-- +1 Stat Point
local OSPECChannel = OneStatPointEveryClick:Channel("+1 Stat Point")

local rebith = false
local farmwins = false

task.spawn(function()
    while true do
        if rebith then
            game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(28.096077, 1, 423.349548, -1, 0, 0, 0, 1, 0, 0, 0, -1)
            task.wait(0.25)
            game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(0.0960712433, 3.7575314, -18.5569649, 1, -1.02093793e-07, 5.27248926e-13, 1.02093793e-07, 1, -1.50088528e-08, -5.25716623e-13, 1.50088528e-08, 1)
        else
            task.wait(0.1)
        end
    end
end)

task.spawn(function()
    while true do
        if farmwins then
            game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(-70.7499847, 15.75, 335.75, -1, 0, 0, 0, 1, 0, 0, 0, -1)
            task.wait(0.05)
            game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(-151.500031, 0.49999994, 367.747986, 1, 0, 0, 0, 1, 0, 0, 0, 1)
            task.wait(0.05)
            game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(144.000015, 0.5, 352.25, 1, 0, 0, 0, 1, 0, 0, 0, 1)
            task.wait(0.05)
            game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(0.0960712433, 3.7575314, -18.5569649, 1, -1.02093793e-07, 5.27248926e-13, 1.02093793e-07, 1, -1.50088528e-08, -5.25716623e-13, 1.50088528e-08, 1)
        else
            task.wait(0.1)
        end
    end
end)

OSPECChannel:Toggle("Авто-ребитх", false, function(state)
    rebith = state
end)

OSPECChannel:Toggle("Авто-фарм побед", false, function(state)
    farmwins = state
end)

-- Кликер
local ClickerChannel = Clicker:Channel("Кликер")

local autoClicking = false
local clickSpeed = 0.1
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

task.spawn(function()
    while true do
        if autoClicking then
            local mouseLocation = UserInputService:GetMouseLocation()
            VirtualInputManager:SendMouseButtonEvent(mouseLocation.X, mouseLocation.Y, 0, true, game, 0)
            task.wait()
            VirtualInputManager:SendMouseButtonEvent(mouseLocation.X, mouseLocation.Y, 0, false, game, 0)
            task.wait(clickSpeed)
        else
            task.wait(0.1)
        end
    end
end)

ClickerChannel:Toggle("Авто-кликер", false, function(state)
    autoClicking = state
end)

ClickerChannel:Textbox("Скорость (сек)", "0.1", true, function(txt)
    local speed = tonumber(txt)
    if speed and speed > 0 then
        clickSpeed = speed
    end
end)

ClickerChannel:Bind("Клавиша кликера", Enum.KeyCode.F, function()
    autoClicking = not autoClicking
end)

-- Мир
local WorldChannel = World:Channel("Мир")

local lighting = game:GetService("Lighting")
local originalClockTime = lighting.ClockTime
local timeEnabled = false
local customTime = 12
local timeLoop = nil

local function stopTimeLoop()
    if timeLoop then
        timeLoop:Disconnect()
        timeLoop = nil
    end
end

local function startTimeLoop()
    stopTimeLoop()
    timeLoop = game:GetService("RunService").RenderStepped:Connect(function()
        if timeEnabled then
            lighting.ClockTime = customTime
        end
    end)
end

WorldChannel:Toggle("Изменить время", false, function(state)
    timeEnabled = state
    if state then
        startTimeLoop()
    else
        stopTimeLoop()
        lighting.ClockTime = originalClockTime
    end
end)

WorldChannel:Slider("Время суток", 0, 24, 12, function(hour)
    customTime = hour
end)

WorldChannel:Button("Сбросить время", function()
    timeEnabled = false
    stopTimeLoop()
    lighting.ClockTime = originalClockTime
end)

-- Прочее
local MiscChannel = Misc:Channel("Зум")

local zoomEnabled = false
local camera = workspace.CurrentCamera

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if not zoomEnabled then return end
    if input.KeyCode == Enum.KeyCode.Z then
        camera.FieldOfView = 20
    end
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if not zoomEnabled then return end
    if input.KeyCode == Enum.KeyCode.Z then
        camera.FieldOfView = 70
    end
end)

MiscChannel:Toggle("Включить зум", false, function(state)
    zoomEnabled = state
    if not state then
        camera.FieldOfView = 70
    end
end)

local TeleportChannel = Misc:Channel("Телепорт к игрокам")

local players = {}
for i, v in pairs(game:GetService("Players"):GetChildren()) do
    table.insert(players, v.DisplayName)
end

local selectedPlayer = nil

local playerDropdown = TeleportChannel:Dropdown("Выбрать игрока", players, function(selected)
    selectedPlayer = selected
end)

TeleportChannel:Button("Обновить список", function()
    players = {}
    for i, v in pairs(game:GetService("Players"):GetChildren()) do
        table.insert(players, v.DisplayName)
    end
    playerDropdown:Clear()
    for i, v in ipairs(players) do
        playerDropdown:Add(v)
    end
end)

TeleportChannel:Button("Телепорт к игроку", function()
    if selectedPlayer and game.Players[selectedPlayer] and game.Players[selectedPlayer].Character then
        game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = game.Players[selectedPlayer].Character.HumanoidRootPart.CFrame
    end
end)

-- Настройки
local SettingsChannel = Settings:Channel("Настройки")

SettingsChannel:Bind("Скрыть UI", Enum.KeyCode.RightShift, function()
    local ui = game.CoreGui:FindFirstChild("SpleIII")
    if ui then
        ui.Enabled = not ui.Enabled
    end
end)

SettingsChannel:Button("Перезайти", function()
    local sound = Instance.new("Sound", game.Workspace)
    sound.Volume = 1
    sound.SoundId = "rbxassetid://123821894082707"
    sound.Looped = false
    sound:Play()
    wait(0.75)
    game:GetService("TeleportService"):Teleport(game.PlaceId, game:GetService("Players").LocalPlayer)
end)

-- Ссылки
local SocialsChannel = Socials:Channel("Ссылки")

SocialsChannel:Button("Дискорд Сервер", function()
    setclipboard("https://dsc.gg/cosmods")
end)

SocialsChannel:Button("Дискорд Студия", function()
    setclipboard("https://dsc.gg/cosmostd")
end)

SocialsChannel:Button("Телеграм", function()
    setclipboard("https://t.me/cosmowrd")
end)

-- Скример
local ScreamerChannel = Screamer:Channel("НЕ НАЖИМАЙ")

ScreamerChannel:Button("НЕ НАЖИМАЙ", function()
    local ui = game.CoreGui:FindFirstChild("SpleIII")
    if ui then
        ui.Enabled = false
    end
    loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/SpleIII-do-not-use-this-script."))()
end)
