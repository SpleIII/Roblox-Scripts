local DiscordLib = loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/173a51b/SpleIII-UI-Discord.lua"))()
local win = DiscordLib:Window("SpleIII Tools")

-- Вкладки (Сервера)
local serv = win:Server("Функции", "")
local Cheats = win:Server("Шутеры", "")
local Clicker = win:Server("Кликер", "")
local World = win:Server("Мир", "")
local Misc = win:Server("Прочее", "")
local Socials = win:Server("Ссылки", "")
local Screamer = win:Server("СКРИМЕР", "")

-- Панельки-группы внутри канала (если UI-библиотека их поддерживает).
local function uiPanel(channel, title)
    if channel and channel.Panel then
        local ok, panel = pcall(function()
            return channel:Panel(title)
        end)
        if ok and panel then
            return panel
        end
    end
    return channel
end

local function notify(text)
    pcall(function()
        DiscordLib:Notification("Читы", text, "Ок")
    end)
end

-- Скрытие UI регистрируем сразу, до всех остальных секций: даже если какая-то
-- функция ниже вызовет ошибку при загрузке, бинд скрытия продолжит работать.
-- Основной бинд живёт в настройках UI (вкладка «Горячие клавиши»); fallback
-- остаётся только для старых версий UI-библиотеки.
local HideUiInput = game:GetService("UserInputService")
local function toggleMainUI()
    local ok, coreGui = pcall(function()
        return game:GetService("CoreGui")
    end)
    if not ok or not coreGui then return end
    local ui = coreGui:FindFirstChild("SpleIII")
    if ui then
        ui.Enabled = not ui.Enabled
    end
end

local hideUiBoundByUI = false
pcall(function()
    if DiscordLib.HasBuiltinHideUiBind or DiscordLib.GetHideUiKeybind then
        hideUiBoundByUI = true
    end
end)
HideUiInput.InputBegan:Connect(function(input, gameProcessed)
    if hideUiBoundByUI then return end
    if input.KeyCode ~= Enum.KeyCode.RightShift then return end
    if gameProcessed then
        local ok, focused = pcall(function()
            return HideUiInput:GetFocusedTextBox() ~= nil
        end)
        if not ok or focused then return end
    end
    toggleMainUI()
end)

-- Функции
local Section = serv:Channel("Простые функции")

-- Простые функции: флай, ноклип и свободная камера реализованы прямо в хабе
-- (без внешних модулей/loadstring) и имеют отдельные переключатели и бинды.
local simpleOk, simpleErr = pcall(function()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local ContextActionService = game:GetService("ContextActionService")
    local localPlayer = Players.LocalPlayer

    local function syncToggle(text, state)
        local setters = Section._toggleSetters
        if setters and setters[text] then
            pcall(setters[text], state and true or false)
        end
    end

    local function getCharacterRoot()
        local character = localPlayer.Character
        if not character then return nil, nil end
        local root = character:FindFirstChild("HumanoidRootPart")
            or character:FindFirstChild("RootPart")
            or character.PrimaryPart
        return character, root
    end

    --// Флай
    local flyEnabled = false
    local flyActive = false
    local flyConnection = nil
    local flySpeed = 100
    local flyMaxSpeed = 1000
    local flySpeedIncrement = 0.4
    local flyOriginalGravity = nil

    local function updateFly()
        local _, root = getCharacterRoot()
        if not root then return end
        local camera = workspace.CurrentCamera
        if not camera then return end
        local cameraCFrame = camera.CFrame
        local move = Vector3.new()
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + cameraCFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - cameraCFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + cameraCFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - cameraCFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0, 1, 0) end
        if move.Magnitude > 0 then
            flySpeed = math.min(flySpeed + flySpeedIncrement, flyMaxSpeed)
            local randomized = flySpeed + (flySpeed * (math.random(-10, 10) / 100))
            root.Velocity = move.Unit * math.min(randomized, flyMaxSpeed) * 0.5
        else
            root.Velocity = Vector3.new(0, 0, 0)
        end
    end

    local function startFly()
        if flyOriginalGravity == nil then
            flyOriginalGravity = workspace.Gravity
        end
        workspace.Gravity = 0
        flySpeed = 100
        if flyConnection then flyConnection:Disconnect() end
        flyConnection = RunService.RenderStepped:Connect(updateFly)
    end

    local function stopFly()
        if flyConnection then
            flyConnection:Disconnect()
            flyConnection = nil
        end
        if flyOriginalGravity ~= nil then
            workspace.Gravity = flyOriginalGravity
            flyOriginalGravity = nil
        end
        local _, root = getCharacterRoot()
        if root then root.Velocity = Vector3.new(0, 0, 0) end
    end

    local function setFlyActive(state)
        state = state and true or false
        if not flyEnabled then state = false end
        if flyActive == state then return end
        flyActive = state
        if flyActive then
            startFly()
            notify("Флай - Активен")
        else
            stopFly()
            notify("Флай - На паузе")
        end
    end

    local function setFlyEnabled(state)
        state = state and true or false
        if flyEnabled == state then
            syncToggle("Флай", flyEnabled)
            return
        end
        flyEnabled = state
        flyActive = false
        if not flyEnabled then
            stopFly()
        end
        notify("Флай - На паузе")
        syncToggle("Флай", flyEnabled)
    end

    local flyPanel = uiPanel(Section, "Флай")

    flyPanel:Toggle("Флай", false, function(state)
        setFlyEnabled(state)
    end)

    flyPanel:Bind("Клавиша флая", Enum.KeyCode.B, function(_, pressed)
        if not pressed then return end
        if not flyEnabled then return end
        setFlyActive(not flyActive)
    end)

    --// Ноклип
    -- Сохраняем исходный CanCollide каждой части и возвращаем именно его.
    -- Раньше при выключении всем частям ставилось CanCollide = true, из-за чего
    -- части, которые должны были оставаться без коллизии, начинали мешать ходьбе.
    local noclipEnabled = false
    local noclipActive = false
    local noclipConnection = nil
    local noclipOriginalCollide = setmetatable({}, { __mode = "k" })

    local function applyNoclip(character)
        if not character then return end
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                if noclipOriginalCollide[part] == nil then
                    noclipOriginalCollide[part] = part.CanCollide
                end
                if part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    end

    local function restoreNoclip()
        if noclipConnection then
            noclipConnection:Disconnect()
            noclipConnection = nil
        end
        for part, original in pairs(noclipOriginalCollide) do
            if part and part.Parent then
                pcall(function()
                    part.CanCollide = original
                end)
            end
        end
        noclipOriginalCollide = setmetatable({}, { __mode = "k" })
    end

    local function startNoclip()
        applyNoclip(localPlayer.Character)
        if noclipConnection then noclipConnection:Disconnect() end
        noclipConnection = RunService.Stepped:Connect(function()
            if noclipEnabled and noclipActive then
                applyNoclip(localPlayer.Character)
            end
        end)
    end

    local function setNoclipActive(state)
        state = state and true or false
        if not noclipEnabled then state = false end
        if noclipActive == state then return end
        noclipActive = state
        if noclipActive then
            startNoclip()
            notify("Ноклип - Активен")
        else
            restoreNoclip()
            notify("Ноклип - На паузе")
        end
    end

    local function setNoclipEnabled(state)
        state = state and true or false
        if noclipEnabled == state then
            syncToggle("Ноклип", noclipEnabled)
            return
        end
        noclipEnabled = state
        noclipActive = false
        if not noclipEnabled then
            restoreNoclip()
        end
        notify("Ноклип - На паузе")
        syncToggle("Ноклип", noclipEnabled)
    end

    local noclipPanel = uiPanel(Section, "Ноклип")

    noclipPanel:Toggle("Ноклип", false, function(state)
        setNoclipEnabled(state)
    end)

    noclipPanel:Bind("Клавиша ноклипа", Enum.KeyCode.N, function(_, pressed)
        if not pressed then return end
        if not noclipEnabled then return end
        setNoclipActive(not noclipActive)
    end)

    --// Свободная камера
    local freecamEnabled = false
    local freecamActive = false
    local freecamRenderBound = false
    local freecamRenderName = "SpleIIISimpleFreecam"
    local freecamKeyAction = "SpleIIISimpleFreecamKeys"
    local freecamMouseAction = "SpleIIISimpleFreecamMouse"
    local freecamSaved = nil
    local freecamPosition = Vector3.new()
    local freecamPitch = 0
    local freecamYaw = 0
    local freecamSpeed = 64
    local FREECAM_MOUSE_SENSITIVITY = 0.005

    local function freecamStep(dt)
        local camera = workspace.CurrentCamera
        if not camera then return end
        local rotation = CFrame.fromOrientation(freecamPitch, freecamYaw, 0)
        local move = Vector3.new()
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + rotation.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - rotation.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + rotation.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - rotation.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move = move - Vector3.new(0, 1, 0) end
        if move.Magnitude > 0 then
            local speed = freecamSpeed
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                speed = speed * 2
            end
            freecamPosition = freecamPosition + move.Unit * speed * dt
        end
        camera.CFrame = CFrame.new(freecamPosition) * rotation
    end

    local function freecamKeyHandler()
        return Enum.ContextActionResult.Sink
    end

    local function freecamMouseHandler(_, _, input)
        local delta = input.Delta
        freecamYaw = freecamYaw - delta.X * FREECAM_MOUSE_SENSITIVITY
        freecamPitch = math.clamp(
            freecamPitch - delta.Y * FREECAM_MOUSE_SENSITIVITY,
            -math.rad(89),
            math.rad(89)
        )
        return Enum.ContextActionResult.Sink
    end

    local function restoreCameraState(saved)
        if not saved then return end
        local camera = saved.camera
        if camera then
            pcall(function()
                camera.FieldOfView = saved.fieldOfView
                camera.CameraType = saved.cameraType
                camera.CameraSubject = saved.cameraSubject
                camera.CFrame = saved.cameraCFrame
                camera.Focus = saved.cameraFocus
            end)
        end
        pcall(function()
            UserInputService.MouseBehavior = saved.mouseBehavior
            UserInputService.MouseIconEnabled = saved.mouseIconEnabled
        end)
    end

    local function startFreecam()
        local camera = workspace.CurrentCamera
        if not camera then return false end
        freecamSaved = {
            camera = camera,
            cameraType = camera.CameraType,
            cameraSubject = camera.CameraSubject,
            cameraCFrame = camera.CFrame,
            cameraFocus = camera.Focus,
            fieldOfView = camera.FieldOfView,
            mouseBehavior = UserInputService.MouseBehavior,
            mouseIconEnabled = UserInputService.MouseIconEnabled,
        }
        local rx, ry = camera.CFrame:ToEulerAnglesYXZ()
        freecamPitch = rx
        freecamYaw = ry
        freecamPosition = camera.CFrame.Position
        camera.CameraType = Enum.CameraType.Scriptable
        camera.CameraSubject = nil
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        UserInputService.MouseIconEnabled = false
        if not freecamRenderBound then
            RunService:BindToRenderStep(freecamRenderName, Enum.RenderPriority.Camera.Value + 1, freecamStep)
            freecamRenderBound = true
        end
        pcall(function()
            ContextActionService:BindActionAtPriority(
                freecamKeyAction,
                freecamKeyHandler,
                false,
                Enum.ContextActionPriority.High.Value,
                Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
                Enum.KeyCode.Space, Enum.KeyCode.LeftShift, Enum.KeyCode.LeftControl
            )
            ContextActionService:BindActionAtPriority(
                freecamMouseAction,
                freecamMouseHandler,
                false,
                Enum.ContextActionPriority.High.Value,
                Enum.UserInputType.MouseMovement
            )
        end)
        return true
    end

    local function stopFreecam()
        if freecamRenderBound then
            pcall(function()
                RunService:UnbindFromRenderStep(freecamRenderName)
            end)
            freecamRenderBound = false
        end
        pcall(function()
            ContextActionService:UnbindAction(freecamKeyAction)
            ContextActionService:UnbindAction(freecamMouseAction)
        end)
        local saved = freecamSaved
        freecamSaved = nil
        restoreCameraState(saved)
    end

    local function setFreecamActive(state)
        state = state and true or false
        if not freecamEnabled then state = false end
        if freecamActive == state then return end
        if state then
            if not startFreecam() then return end
            freecamActive = true
            notify("Свободная камера - Активна")
        else
            freecamActive = false
            stopFreecam()
            notify("Свободная камера - На паузе")
        end
    end

    local function setFreecamEnabled(state)
        state = state and true or false
        if freecamEnabled == state then
            syncToggle("Свободная камера", freecamEnabled)
            return
        end
        if state then
            freecamEnabled = true
            freecamActive = false
            notify("Свободная камера - На паузе")
        else
            freecamEnabled = false
            freecamActive = false
            stopFreecam()
            notify("Свободная камера - На паузе")
        end
        syncToggle("Свободная камера", freecamEnabled)
    end

    local freecamPanel = uiPanel(Section, "Свободная камера")

    freecamPanel:Toggle("Свободная камера", false, function(state)
        setFreecamEnabled(state)
    end)

    freecamPanel:Bind("Клавиша свободной камеры", Enum.KeyCode.P, function(_, pressed)
        if not pressed then return end
        if not freecamEnabled then return end
        setFreecamActive(not freecamActive)
    end)
end)
if not simpleOk then
    warn("[SpleIII] Simple functions init error: " .. tostring(simpleErr))
end

local characterPanel = uiPanel(Section, "Параметры персонажа")

characterPanel:Slider("Скорость бега", 0, 250, 16, function(s)
    game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = s
end)

characterPanel:Button("Сбросить скорость", function()
    game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = 16
end)

characterPanel:Slider("Сила прыжка", 0, 500, 50, function(j)
    game.Players.LocalPlayer.Character.Humanoid.JumpPower = j
end)

characterPanel:Button("Сбросить прыжок", function()
    game.Players.LocalPlayer.Character.Humanoid.JumpPower = 50
end)

characterPanel:Slider("Гравитация", 0, 1000, 300, function(g)
    game.Workspace.Gravity = g
end)

characterPanel:Button("Сбросить гравитацию", function()
    game.Workspace.Gravity = 300
end)

-- Шутеры

-- Шутеры
local WallHackChannel = Cheats:Channel("WallHack")

local wallhackESP = nil

--// Поиск тела игрока для игр с кастомными моделями (Minecraft-стиль и т.п.).
-- Иногда Player.Character пустой/служебный, а реальное тело — отдельная модель
-- в workspace с Humanoid, другим именем корня и без стандартной связи с игроком.
local customBodyPlayers = game:GetService("Players")
local customBodyCache = {}
local customBodyStrong = {}
local customBodyOwners = {}
local customBodyOrphans = {}
local customBodyQueued = {}
local customBodyQueue = {}
local customBodyQueueHead = 1
local customBodyQueueTail = 0
local customBodyRetry = {}
local customBodyLastPump = 0
local customBodyLastCleanup = 0
local customBodyScanQueue = {}
local customBodyScanHead = 1
local customBodyScanTail = 0
local CUSTOM_BODY_PUMP_INTERVAL = 0.1
local CUSTOM_BODY_CLEANUP_INTERVAL = 2

local CHARACTER_PARTS_CACHE_TTL = 1
local characterPartsCache = setmetatable({}, { __mode = "k" })
-- Результат resolvePlayerCharacter кэшируем на короткое время: ESP и аимбот
-- вызывают его для каждого игрока по несколько раз за кадр.
local resolvedPlayerCharacterCache = setmetatable({}, { __mode = "k" })
local RESOLVED_CHARACTER_CACHE_TTL = 0.15

--// Оружие/инструменты в руках тоже являются потомками персонажа (Tool/Model).
-- Их части нельзя путать с головой/корнем тела (иначе аимбот целится в оружие).
local WEAPON_NAME_HINTS = {
    "weapon", "viewmodel", "firearm", "pistol", "rifle", "shotgun", "sniper",
    "handgun", "revolver", "carbine", "knife", "sword", "melee",
    "оружие", "оружи", "пистолет", "автомат", "винтовк", "ружь", "нож", "меч"
}
local WEAPON_EXACT_NAMES = {
    gun = true, guns = true, tool = true, tools = true, blade = true,
    weapon = true, weapons = true
}
local WEAPON_PART_HINTS = {
    "muzzle", "barrel", "magazine", "trigger", "grip", "scope", "bolt",
    "chamber", "receiver", "suppressor", "silencer", "slide", "hilt",
    "blade", "crosshair", "ammo", "handle"
}

local function isWeaponContainerName(name)
    if not name or name == "" then return false end
    local lower = string.lower(tostring(name))
    if WEAPON_EXACT_NAMES[lower] then return true end
    if lower:find("gunmodel", 1, true) or lower:find("gun_", 1, true) or lower:find("_gun", 1, true) then
        return true
    end
    for _, hint in ipairs(WEAPON_NAME_HINTS) do
        if string.find(lower, hint, 1, true) then return true end
    end
    return false
end

local function isWeaponPartName(name)
    if not name or name == "" then return false end
    local lower = string.lower(tostring(name))
    for _, hint in ipairs(WEAPON_PART_HINTS) do
        if string.find(lower, hint, 1, true) then return true end
    end
    return false
end

local function hasWeaponContainerAncestor(instance, stopAt)
    local current = instance
    local depth = 0
    while current and current ~= stopAt and depth < 12 do
        if current:IsA("Tool") or current:IsA("Accoutrement") or current:IsA("Accessory") then
            return true
        end
        if current ~= instance
            and (current:IsA("Model") or current:IsA("Folder") or current:IsA("Configuration"))
            and isWeaponContainerName(current.Name) then
            return true
        end
        current = current.Parent
        depth = depth + 1
    end
    return false
end

local function isWeaponOrAccessoryPart(part, character)
    if not part then return false end
    if hasWeaponContainerAncestor(part, character) then return true end
    if isWeaponPartName(part.Name) then return true end
    return false
end

local weaponModelCache = setmetatable({}, { __mode = "k" })
local WEAPON_MODEL_CACHE_TTL = 1

local function computeWeaponLikeModel(model)
    if isWeaponContainerName(model.Name) then return true end
    if hasWeaponContainerAncestor(model, workspace) then return true end
    if model:FindFirstChildOfClass("Humanoid") then return false end
    local scanned, weaponParts = 0, 0
    for _, child in ipairs(model:GetChildren()) do
        scanned = scanned + 1
        if child:IsA("BasePart") and (isWeaponPartName(child.Name) or isWeaponContainerName(child.Name)) then
            weaponParts = weaponParts + 1
        elseif child:IsA("Model") and isWeaponContainerName(child.Name) then
            weaponParts = weaponParts + 1
        end
        if scanned >= 12 then break end
    end
    return scanned > 0 and weaponParts >= 2
end

local function isWeaponLikeModel(model)
    if not model then return false end
    local now = os.clock()
    local cached = weaponModelCache[model]
    if cached and now - cached.time < WEAPON_MODEL_CACHE_TTL then
        return cached.value
    end
    local value = computeWeaponLikeModel(model)
    weaponModelCache[model] = { value = value, time = now }
    return value
end

-- Отсекаем постройки/контейнеры с вложенными моделями и огромные модели:
-- Highlight по такому «персонажу» красит целое строение и сильно лагает.
local bodyUtil = {}

local likelyCharacterCache = setmetatable({}, { __mode = "k" })
local LIKELY_CHARACTER_CACHE_TTL = 1

local function computeLikelyCharacterModel(model)
    if not model or not model:IsA("Model") or model:IsA("Player") then return false end
    if isWeaponLikeModel(model) then return false end
    local ok, children = pcall(function()
        return model:GetChildren()
    end)
    if not ok or not children then return false end
    local directHumanoid = nil
    local directParts = 0
    for _, child in ipairs(children) do
        if child:IsA("Humanoid") then
            if not directHumanoid then directHumanoid = child end
        elseif child:IsA("BasePart") then
            directParts = directParts + 1
        elseif child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
            -- Это контейнер/постройка, внутри которой лежит отдельный персонаж.
            return false
        end
    end
    if directHumanoid then
        if directParts > 40 then return false end
    else
        if directParts < 2 or directParts > 24 then return false end
    end
    local okSize, size = pcall(function()
        return model:GetExtentsSize()
    end)
    if okSize and typeof(size) == "Vector3" then
        local maxDim = math.max(size.X, size.Y, size.Z)
        local maxAllowed = directHumanoid and 40 or 24
        if maxDim > maxAllowed or maxDim < 1 then return false end
    end
    return true
end

bodyUtil.isLikelyCharacterModel = function(model)
    if not model then return false end
    local now = os.clock()
    local cached = likelyCharacterCache[model]
    if cached and now - cached.time < LIKELY_CHARACTER_CACHE_TTL then
        return cached.value
    end
    local value = computeLikelyCharacterModel(model)
    likelyCharacterCache[model] = { value = value, time = now }
    return value
end

local function queryCharacterParts(character)
    local root = character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("RootPart")
        or character:FindFirstChild("Root")
        or character:FindFirstChild("Body")
    if not (root and root:IsA("BasePart")) then
        root = character.PrimaryPart
        if not (root and root:IsA("BasePart")) then root = nil end
    end

    local head = character:FindFirstChild("Head") or character:FindFirstChild("head")
    if not (head and head:IsA("BasePart")) then head = nil end

    local humanoid = character:FindFirstChildOfClass("Humanoid")

    if not root or not head or not humanoid then
        -- Один проход по потомкам вместо отдельных GetDescendants для корня,
        -- головы и Humanoid: раньше это вызывалось по несколько раз за кадр.
        local bestRootPart, bestRootVolume = nil, -1
        local bestHeadPart, bestHeadY = nil, -math.huge
        local scanned = 0
        for _, descendant in ipairs(character:GetDescendants()) do
            scanned = scanned + 1
            if scanned > 300 then break end
            if not isWeaponOrAccessoryPart(descendant, character) then
                if not humanoid and descendant:IsA("Humanoid") then
                    humanoid = descendant
                end
                if descendant:IsA("BasePart") then
                    if not root then
                        local lowerName = string.lower(descendant.Name)
                        if string.find(lowerName, "root", 1, true)
                            or string.find(lowerName, "hip", 1, true)
                            or string.find(lowerName, "torso", 1, true)
                            or string.find(lowerName, "body", 1, true) then
                            root = descendant
                        else
                            local volume = descendant.Size.X * descendant.Size.Y * descendant.Size.Z
                            if volume > bestRootVolume then
                                bestRootVolume = volume
                                bestRootPart = descendant
                            end
                        end
                    end
                    if not head then
                        local lowerName = string.lower(descendant.Name)
                        if string.find(lowerName, "head", 1, true) then
                            head = descendant
                        else
                            local y = descendant.Position.Y
                            if y > bestHeadY then
                                bestHeadY = y
                                bestHeadPart = descendant
                            end
                        end
                    end
                    if root and head and humanoid then break end
                end
            end
        end
        if not root then root = bestRootPart end
        if not head then head = bestHeadPart end
    end
    return root, head, humanoid
end

local function getCachedCharacterParts(character)
    if not character or not character:IsA("Model") then return nil, nil, nil end
    local now = os.clock()
    local entry = characterPartsCache[character]
    if entry then
        local complete = entry.root ~= nil and entry.head ~= nil
        local ttl = complete and CHARACTER_PARTS_CACHE_TTL or 0.15
        if now - entry.time < ttl then
            local root, head, humanoid = entry.root, entry.head, entry.humanoid
            if (root == nil or root.Parent) and (head == nil or head.Parent)
                and (humanoid == nil or humanoid.Parent) then
                return root, head, humanoid
            end
        end
    end
    if not bodyUtil.isLikelyCharacterModel(character) then
        characterPartsCache[character] = {
            root = nil,
            head = nil,
            humanoid = nil,
            time = now,
        }
        return nil, nil, nil
    end
    local root, head, humanoid = queryCharacterParts(character)
    characterPartsCache[character] = {
        root = root,
        head = head,
        humanoid = humanoid,
        time = now,
    }
    return root, head, humanoid
end

local function getCharacterHumanoid(character)
    local _, _, humanoid = getCachedCharacterParts(character)
    return humanoid
end

local function getCharacterRoot(character)
    local root = getCachedCharacterParts(character)
    return root
end

local function getCharacterHead(character)
    local _, head = getCachedCharacterParts(character)
    return head
end

-- Для ESP/аимбота достаточно корня и головы: у кастомных моделей Humanoid
-- может отсутствовать (или быть вложенным) — тогда просто не показываем HP.
local function isUsableCharacter(character)
    if not bodyUtil.isLikelyCharacterModel(character) then return false end
    local root, head = getCachedCharacterParts(character)
    if not (root and head) then return false end
    if root == head and not getCharacterHumanoid(character) then return false end
    local dx = root.Position.X - head.Position.X
    local dy = root.Position.Y - head.Position.Y
    local dz = root.Position.Z - head.Position.Z
    if dx * dx + dy * dy + dz * dz > 400 then return false end
    return true
end

local function getPlayerByValue(value)
    if value == nil then return nil end
    if typeof(value) == "Instance" then
        if value:IsA("Player") then return value end
        return nil
    end
    local text = tostring(value)
    if text == "" then return nil end
    local player = customBodyPlayers:FindFirstChild(text)
    if player and player:IsA("Player") then return player end
    local userId = tonumber(text)
    for _, candidate in ipairs(customBodyPlayers:GetPlayers()) do
        if (userId and candidate.UserId == userId)
            or candidate.Name == text
            or candidate.DisplayName == text then
            return candidate
        end
    end
    return nil
end

local function attributeKeyHintsPlayer(key)
    local lower = string.lower(tostring(key))
    return lower:find("owner", 1, true) ~= nil
        or lower:find("player", 1, true) ~= nil
        or lower:find("user", 1, true) ~= nil
        or lower:find("char", 1, true) ~= nil
        or lower:find("creator", 1, true) ~= nil
        or lower:find("controller", 1, true) ~= nil
end

local function resolvePlayerValue(value)
    if value == nil then return nil end
    if typeof(value) == "Instance" then
        if value:IsA("Player") then return value end
        return nil
    end
    local kind = typeof(value)
    if kind ~= "string" and kind ~= "number" then return nil end
    return getPlayerByValue(value)
end

local function findPlayerInAttributes(container)
    if not container then return nil end
    local ok, attrs = pcall(function()
        return container:GetAttributes()
    end)
    if not ok or type(attrs) ~= "table" then return nil end
    for key, value in pairs(attrs) do
        if typeof(value) == "Instance" and value:IsA("Player") then
            return value
        end
        if attributeKeyHintsPlayer(key) then
            local player = resolvePlayerValue(value)
            if player then return player end
        end
    end
    return nil
end

local playerModelLinks = {}
local playerModelLinksRefreshed = nil
local function refreshPlayerModelLinks()
    local now = os.clock()
    if playerModelLinksRefreshed and now - playerModelLinksRefreshed < 2 then return end
    playerModelLinksRefreshed = now
    local links = {}
    for _, player in ipairs(customBodyPlayers:GetPlayers()) do
        local okAttrs, attrs = pcall(function()
            return player:GetAttributes()
        end)
        if okAttrs and type(attrs) == "table" then
            for _, value in pairs(attrs) do
                if typeof(value) == "Instance" and not value:IsA("Player") then
                    links[value] = player
                end
            end
        end
        for _, child in ipairs(player:GetChildren()) do
            if child:IsA("ObjectValue") then
                local value = child.Value
                if typeof(value) == "Instance" and value:IsA("Model") then
                    links[value] = player
                end
            elseif child:IsA("Folder") or child:IsA("Configuration") then
                for _, sub in ipairs(child:GetChildren()) do
                    if sub:IsA("ObjectValue") then
                        local value = sub.Value
                        if typeof(value) == "Instance" and value:IsA("Model") then
                            links[value] = player
                        end
                    end
                end
            end
        end
    end
    playerModelLinks = links
end

local function getLinkedPlayer(model)
    local attrPlayer = findPlayerInAttributes(model)
    if attrPlayer then return attrPlayer end
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if humanoid then
        attrPlayer = findPlayerInAttributes(humanoid)
        if attrPlayer then return attrPlayer end
    end

    local visited = 0
    local function scanValues(container, depth)
        if depth > 2 then return nil end
        for _, child in ipairs(container:GetChildren()) do
            visited = visited + 1
            if visited > 120 then return nil end
            if child:IsA("ObjectValue") then
                local value = child.Value
                if typeof(value) == "Instance" and value:IsA("Player") then return value end
            elseif child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue") then
                local childName = string.lower(child.Name)
                local hinted = attributeKeyHintsPlayer(childName)
                    or childName:find("id", 1, true) ~= nil
                    or childName:find("name", 1, true) ~= nil
                if hinted then
                    local player = getPlayerByValue(child.Value)
                    if player then return player end
                end
            elseif depth < 2 and (child:IsA("Folder") or child:IsA("Configuration") or child:IsA("Model")) then
                local found = scanValues(child, depth + 1)
                if found then return found end
            end
        end
        return nil
    end
    local linked = scanValues(model, 0)
    if linked then return linked end

    -- Ссылка со стороны игрока (ObjectValue / атрибут), обновляется раз в 2 секунды.
    refreshPlayerModelLinks()
    linked = playerModelLinks[model]
    if linked then return linked end
    return nil
end

local function getPartNetworkOwner(part)
    if not part or not part:IsA("BasePart") then return nil end
    local ok, owner = pcall(function()
        return part:GetNetworkOwner()
    end)
    if ok and owner and owner:IsA("Player") then
        return owner
    end
    return nil
end

-- Проверяем только корень/голову и пару деталей, а не GetDescendants каждый раз.
local function getModelNetworkOwner(model)
    if not model then return nil end
    local owner = getPartNetworkOwner(getCharacterRoot(model))
        or getPartNetworkOwner(getCharacterHead(model))
        or getPartNetworkOwner(model.PrimaryPart)
    if owner then return owner end
    local scanned = 0
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("BasePart") then
            owner = getPartNetworkOwner(child)
            if owner then return owner end
            scanned = scanned + 1
            if scanned >= 3 then break end
        end
    end
    return nil
end

local function matchesPlayerName(name, player)
    if not name or name == "" or not player then return false end
    local lower = string.lower(name)
    local playerName = string.lower(player.Name)
    local displayName = string.lower(player.DisplayName or "")
    if lower == playerName or (displayName ~= "" and lower == displayName) then
        return true
    end
    local userId = tostring(player.UserId)
    if name == userId or lower:find(userId, 1, true) then
        return true
    end
    -- "Player_123", "Character@Name", "Rig Name" и т.п.
    if #playerName >= 4 and lower:find(playerName, 1, true) then
        return true
    end
    if #displayName >= 4 and displayName ~= playerName
        and lower:find(displayName, 1, true) then
        return true
    end
    return false
end

local function getBodyNameScore(model, humanoid, player)
    if matchesPlayerName(model.Name, player) then return 2 end
    if humanoid and matchesPlayerName(humanoid.DisplayName, player) then return 2 end
    local ancestor = model.Parent
    local depth = 0
    while ancestor and ancestor ~= workspace and depth < 4 do
        if matchesPlayerName(ancestor.Name, player) then return 2 end
        ancestor = ancestor.Parent
        depth = depth + 1
    end
    return 0
end

-- Быстрая проверка: стоит ли вообще ставить модель в очередь на разбор.
-- Нужна для ригов без Humanoid, которые привязаны к игроку атрибутом/значением/именем.
local function hasCustomBodyHint(model)
    if not model or not model:IsA("Model") or model:IsA("Player") then return false end
    if not bodyUtil.isLikelyCharacterModel(model) then return false end
    if isWeaponLikeModel(model) then return false end
    if getCharacterHumanoid(model) then return true end
    if getLinkedPlayer(model) then return true end
    for _, player in ipairs(customBodyPlayers:GetPlayers()) do
        if getBodyNameScore(model, nil, player) >= 2 then return true end
    end
    return false
end

-- Обход только контейнеров и моделей с Humanoid (без перебора всех Part'ов).
local function forEachCharacterModel(container, callback, depth)
    depth = depth or 1
    if depth > 6 then return end
    for _, child in ipairs(container:GetChildren()) do
        if child:IsA("Model") and not child:IsA("Player") and not isWeaponLikeModel(child) then
            if child:FindFirstChildOfClass("Humanoid") ~= nil then
                callback(child)
            else
                forEachCharacterModel(child, callback, depth + 1)
            end
        elseif child:IsA("Folder") or child:IsA("Configuration") or child:IsA("Actor") then
            forEachCharacterModel(child, callback, depth + 1)
        end
    end
end

--// Асинхронный обход workspace небольшими порциями по кадрам: включение
--// WallHack/аимбота не должно блокировать кадр полным обходом всех моделей.
local function scanCharacterModelsAsync(callback, isCancelled)
    local stack = {}
    local function push(container, depth)
        if not container or depth > 6 then return end
        stack[#stack + 1] = {
            container = container,
            depth = depth,
            children = nil,
            index = 1,
        }
    end
    push(workspace, 1)
    return task.spawn(function()
        local budget = 0.002
        while #stack > 0 do
            if isCancelled and isCancelled() then return end
            local frameStart = os.clock()
            while #stack > 0 do
                if isCancelled and isCancelled() then return end
                local entry = stack[#stack]
                if not entry.container then
                    stack[#stack] = nil
                else
                    if not entry.children then
                        local ok, children = pcall(function()
                            return entry.container:GetChildren()
                        end)
                        entry.children = (ok and children) or {}
                        entry.index = 1
                    end
                    local children = entry.children
                    local child = children[entry.index]
                    entry.index = entry.index + 1
                    if entry.index > #children then
                        stack[#stack] = nil
                    end
                    if child then
                        local descend = false
                        if child:IsA("Model") and not child:IsA("Player") and not isWeaponLikeModel(child) then
                            if child:FindFirstChildOfClass("Humanoid") ~= nil then
                                local okCallback, callbackErr = pcall(callback, child)
                                if not okCallback then
                                    warn("[SpleIII] Character scan error: " .. tostring(callbackErr))
                                end
                            else
                                descend = true
                            end
                        elseif child:IsA("Folder") or child:IsA("Configuration") or child:IsA("Actor") then
                            descend = true
                        end
                        if descend and entry.depth < 6 then
                            push(child, entry.depth + 1)
                        end
                    end
                end
                if os.clock() - frameStart >= budget then
                    break
                end
            end
            if #stack > 0 then
                task.wait()
            end
        end
    end)
end

local function clearCustomBodyForPlayer(player)
    local old = customBodyCache[player]
    if old and customBodyOwners[old] == player then
        customBodyOwners[old] = nil
    end
    customBodyCache[player] = nil
    customBodyStrong[player] = nil
    resolvedPlayerCharacterCache[player] = nil
end

local function setCustomBodyForPlayer(player, model, strong)
    local old = customBodyCache[player]
    if old and old ~= model and customBodyOwners[old] == player then
        customBodyOwners[old] = nil
    end
    customBodyCache[player] = model
    customBodyStrong[player] = strong and true or false
    customBodyOwners[model] = player
    resolvedPlayerCharacterCache[player] = nil
end

local function enqueueCustomBodyModel(model)
    if not model or not model:IsA("Model") or model:IsA("Player") then return end
    if customBodyQueued[model] then return end
    local assigned = customBodyOwners[model]
    if assigned and customBodyStrong[assigned] then return end
    customBodyQueued[model] = true
    customBodyQueueTail = customBodyQueueTail + 1
    customBodyQueue[customBodyQueueTail] = model
end

local function scheduleCustomBodyRetry(model)
    local retry = customBodyRetry[model]
    if retry then
        if retry.tries >= 6 then
            customBodyRetry[model] = nil
            return
        end
        retry.tries = retry.tries + 1
        retry.time = os.clock() + 0.25
        return
    end
    local count = 0
    for _ in pairs(customBodyRetry) do
        count = count + 1
        if count >= 128 then return end
    end
    customBodyRetry[model] = {time = os.clock() + 0.25, tries = 1}
end

local function inspectCustomBodyModel(model)
    if not model or not model.Parent then return end
    if not model:IsA("Model") or model:IsA("Player") then return end
    if not bodyUtil.isLikelyCharacterModel(model) then return end
    if isWeaponLikeModel(model) then return end
    local localPlayer = customBodyPlayers.LocalPlayer
    if localPlayer and model == localPlayer.Character then return end
    if customBodyPlayers:GetPlayerFromCharacter(model) then return end

    local linked = getLinkedPlayer(model)
    local namePlayer = nil
    if not linked then
        local humanoid = getCharacterHumanoid(model)
        for _, player in ipairs(customBodyPlayers:GetPlayers()) do
            if getBodyNameScore(model, humanoid, player) >= 2 then
                namePlayer = player
                break
            end
        end
    end
    local owner = nil
    if not linked and not namePlayer then
        owner = getModelNetworkOwner(model)
    end
    local directPlayer = linked or namePlayer or owner
    if not directPlayer then return end
    if directPlayer.Parent ~= customBodyPlayers then
        customBodyOrphans[directPlayer] = model
        return
    end

    local newStrong = linked ~= nil or namePlayer ~= nil
    local assignedOwner = customBodyOwners[model]
    if assignedOwner and assignedOwner.Parent and customBodyCache[assignedOwner] == model then
        if linked ~= nil and assignedOwner ~= directPlayer then
            -- Явная привязка к другому игроку важнее прежней догадки по network owner.
            clearCustomBodyForPlayer(assignedOwner)
        elseif assignedOwner == directPlayer then
            if newStrong and not customBodyStrong[assignedOwner] then
                customBodyStrong[assignedOwner] = true
            end
            if isUsableCharacter(model) then
                customBodyRetry[model] = nil
            end
            return
        else
            return
        end
    end

    -- У кастомных ригов Humanoid может отсутствовать или появиться позже —
    -- ориентируемся на корень и голову модели.
    local humanoid = getCharacterHumanoid(model)
    if not isUsableCharacter(model) then
        if humanoid or newStrong then
            scheduleCustomBodyRetry(model)
        end
        return
    end
    if not humanoid then
        -- Без Humanoid доверяем только явной привязке и модели из нескольких частей,
        -- чтобы случайный объект с network owner игрока не стал его телом.
        if not newStrong then return end
        local root = getCharacterRoot(model)
        local head = getCharacterHead(model)
        if not (root and head) or root == head then return end
    end
    customBodyRetry[model] = nil

    local existing = customBodyCache[directPlayer]
    if existing == model then
        if newStrong and not customBodyStrong[directPlayer] then
            customBodyStrong[directPlayer] = true
        end
        return
    end
    local oldHum = existing and getCharacterHumanoid(existing)
    local existingAlive = existing and existing.Parent
        and customBodyStrong[directPlayer]
        and not (oldHum and oldHum.Health <= 0)
    -- Не перетираем живое сильное тело слабой привязкой (network owner).
    if not existingAlive or (newStrong and not customBodyStrong[directPlayer]) then
        setCustomBodyForPlayer(directPlayer, model, newStrong)
    end
end

local function pushCustomBodyScan(container, depth)
    if not container or depth > 6 then return end
    customBodyScanTail = customBodyScanTail + 1
    customBodyScanQueue[customBodyScanTail] = {container = container, depth = depth}
end

local function validateCustomBodies()
    for player, body in pairs(customBodyCache) do
        if not player.Parent or not body or not body.Parent then
            clearCustomBodyForPlayer(player)
        elseif not isUsableCharacter(body) then
            -- Модель могла временно пересоздавать части (респавн) — попробуем найти её снова.
            scheduleCustomBodyRetry(body)
            clearCustomBodyForPlayer(player)
        elseif customBodyOwners[body] ~= player then
            customBodyOwners[body] = player
        end
    end
    for player, body in pairs(customBodyOrphans) do
        if not player or not body or not body.Parent then
            customBodyOrphans[player] = nil
        end
    end
    for model in pairs(customBodyRetry) do
        if not model.Parent then
            customBodyRetry[model] = nil
        end
    end
end

local function pumpCustomBodies(now)
    local retryBudget = 4
    for model, info in pairs(customBodyRetry) do
        if not model.Parent or not model:IsA("Model") then
            customBodyRetry[model] = nil
        elseif info.time <= now then
            customBodyRetry[model] = nil
            enqueueCustomBodyModel(model)
            retryBudget = retryBudget - 1
            if retryBudget <= 0 then break end
        end
    end

    -- Первичный обход workspace идёт небольшими порциями, без фризов раз в 2 сек.
    local visitedChildren = 0
    while customBodyScanHead <= customBodyScanTail and visitedChildren < 80 do
        local entry = customBodyScanQueue[customBodyScanHead]
        if not entry or not entry.container
            or (entry.container ~= workspace and not entry.container.Parent) then
            customBodyScanQueue[customBodyScanHead] = nil
            customBodyScanHead = customBodyScanHead + 1
        else
            if not entry.children then
                local ok, children = pcall(function()
                    return entry.container:GetChildren()
                end)
                entry.children = (ok and children) or {}
                entry.index = 1
            end
            local children = entry.children
            local index = entry.index
            while index <= #children and visitedChildren < 80 do
                local child = children[index]
                index = index + 1
                visitedChildren = visitedChildren + 1
                if child and child.Parent then
                    if child:IsA("Model") and not child:IsA("Player") then
                        if hasCustomBodyHint(child) then
                            enqueueCustomBodyModel(child)
                        elseif entry.depth < 6 then
                            pushCustomBodyScan(child, entry.depth + 1)
                        end
                    elseif child:IsA("Folder") or child:IsA("Configuration") or child:IsA("Actor") then
                        if entry.depth < 6 then
                            pushCustomBodyScan(child, entry.depth + 1)
                        end
                    end
                end
            end
            entry.index = index
            if index > #children then
                customBodyScanQueue[customBodyScanHead] = nil
                customBodyScanHead = customBodyScanHead + 1
            end
        end
    end
    if customBodyScanHead > customBodyScanTail then
        customBodyScanQueue = {}
        customBodyScanHead = 1
        customBodyScanTail = 0
    end

    local processed = 0
    local deadline = now + 0.0015
    while customBodyQueueHead <= customBodyQueueTail and processed < 3 and os.clock() < deadline do
        local model = customBodyQueue[customBodyQueueHead]
        customBodyQueue[customBodyQueueHead] = nil
        customBodyQueueHead = customBodyQueueHead + 1
        processed = processed + 1
        if model then
            customBodyQueued[model] = nil
            if model.Parent then
                inspectCustomBodyModel(model)
            end
        end
    end
    if customBodyQueueHead > customBodyQueueTail then
        customBodyQueue = {}
        customBodyQueueHead = 1
        customBodyQueueTail = 0
    end
end

local function refreshCustomBodies(force)
    local now = os.clock()
    if now - customBodyLastCleanup >= CUSTOM_BODY_CLEANUP_INTERVAL then
        customBodyLastCleanup = now
        validateCustomBodies()
    end
    if not force and now - customBodyLastPump < CUSTOM_BODY_PUMP_INTERVAL then
        return
    end
    customBodyLastPump = now
    pumpCustomBodies(now)
end

--// Принудительный пересбор кастомных тел: сбрасываем старую очередь сканирования
--// и заново обходим workspace порциями, чтобы не ловить фриз.
bodyUtil.forceRefreshCustomBodies = function()
    customBodyScanQueue = {}
    customBodyScanHead = 1
    customBodyScanTail = 0
    customBodyLastCleanup = 0
    customBodyLastPump = 0
    for player in pairs(resolvedPlayerCharacterCache) do
        resolvedPlayerCharacterCache[player] = nil
    end
    pushCustomBodyScan(workspace, 1)
    refreshCustomBodies(true)
end

workspace.DescendantAdded:Connect(function(instance)
    if instance:IsA("Model") and not instance:IsA("Player") then
        enqueueCustomBodyModel(instance)
    elseif instance:IsA("Humanoid") then
        local model = instance.Parent
        while model and model ~= workspace and not model:IsA("Model") do
            model = model.Parent
        end
        if model and model ~= workspace then
            enqueueCustomBodyModel(model)
        end
    end
end)

workspace.DescendantRemoving:Connect(function(instance)
    local model
    if instance:IsA("Model") then
        model = instance
    elseif instance:IsA("Humanoid") then
        model = instance.Parent
        while model and model ~= workspace and not model:IsA("Model") do
            model = model.Parent
        end
    end
    if not model or model == workspace then return end
    customBodyRetry[model] = nil
    local owner = customBodyOwners[model]
    if owner then
        customBodyOwners[model] = nil
        if customBodyCache[owner] == model then
            customBodyCache[owner] = nil
            customBodyStrong[owner] = nil
        end
    end
end)

customBodyPlayers.PlayerAdded:Connect(function(player)
    clearCustomBodyForPlayer(player)
    local orphan = customBodyOrphans[player]
    if orphan and orphan.Parent and isUsableCharacter(orphan) then
        customBodyOrphans[player] = nil
        setCustomBodyForPlayer(player, orphan, true)
    end
end)

customBodyPlayers.PlayerRemoving:Connect(function(player)
    clearCustomBodyForPlayer(player)
    customBodyOrphans[player] = nil
end)

pushCustomBodyScan(workspace, 1)

local function isPlayerSameTeam(player, otherPlayer)
    if not player or not otherPlayer then return false end
    local team = player.Team
    local otherTeam = otherPlayer.Team
    if team ~= nil and otherTeam ~= nil then
        return team == otherTeam
    end
    return false
end

local function isCustomPlayerBody(model)
    return customBodyOwners[model] ~= nil
end

local characterVisibleCache = setmetatable({}, { __mode = "k" })

local function isCharacterVisible(character)
    if not character or not character:IsA("Model") then return false end
    local now = os.clock()
    local cached = characterVisibleCache[character]
    if cached and now - cached.time < 0.5 then
        return cached.visible
    end
    local visible = false
    local ok, descendants = pcall(function()
        return character:GetDescendants()
    end)
    if ok and descendants then
        local scanned = 0
        for _, descendant in ipairs(descendants) do
            scanned = scanned + 1
            if scanned > 150 then break end
            if descendant:IsA("BasePart") then
                local transparency = descendant.Transparency
                local okMod, modifier = pcall(function()
                    return descendant.LocalTransparencyModifier
                end)
                if okMod and type(modifier) == "number" and modifier > transparency then
                    transparency = modifier
                end
                local size = descendant.Size
                if transparency < 0.95 and size.X > 0.01 and size.Y > 0.01 and size.Z > 0.01 then
                    visible = true
                    break
                end
            end
        end
    end
    characterVisibleCache[character] = { visible = visible, time = now }
    return visible
end

bodyUtil.resetCharacterPartCaches = function()
    for model in pairs(characterPartsCache) do
        characterPartsCache[model] = nil
    end
    for model in pairs(characterVisibleCache) do
        characterVisibleCache[model] = nil
    end
    for model in pairs(likelyCharacterCache) do
        likelyCharacterCache[model] = nil
    end
    for model in pairs(weaponModelCache) do
        weaponModelCache[model] = nil
    end
    for player in pairs(resolvedPlayerCharacterCache) do
        resolvedPlayerCharacterCache[player] = nil
    end
end

--// Команды: список для multi-select и проверка «Игрока» / «Свой».
local teamFilter = {}

teamFilter.players = game:GetService("Players")
teamFilter.teams = game:GetService("Teams")
teamFilter.listeners = {}
teamFilter.refreshScheduled = false
teamFilter.modeOptions = {"Игрока", "Свой"}

function teamFilter.collectNames()
    local names = {}
    local seen = {}
    local function addTeam(team)
        if not team then return end
        local ok, name = pcall(function()
            return team.Name
        end)
        if ok and type(name) == "string" and name ~= "" and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    local ok, teams = pcall(function()
        return teamFilter.teams:GetTeams()
    end)
    if ok and type(teams) == "table" then
        for _, team in ipairs(teams) do
            addTeam(team)
        end
    end
    for _, player in ipairs(teamFilter.players:GetPlayers()) do
        addTeam(player.Team)
    end
    return names
end

function teamFilter.scheduleRefresh()
    if teamFilter.refreshScheduled then return end
    teamFilter.refreshScheduled = true
    task.defer(function()
        teamFilter.refreshScheduled = false
        local names = teamFilter.collectNames()
        for _, listener in ipairs(teamFilter.listeners) do
            pcall(listener, names)
        end
    end)
end

function teamFilter.watchChanges()
    pcall(function()
        teamFilter.teams.ChildAdded:Connect(teamFilter.scheduleRefresh)
        teamFilter.teams.ChildRemoved:Connect(teamFilter.scheduleRefresh)
    end)
    teamFilter.players.PlayerAdded:Connect(function(player)
        pcall(function()
            player:GetPropertyChangedSignal("Team"):Connect(teamFilter.scheduleRefresh)
        end)
        teamFilter.scheduleRefresh()
    end)
    teamFilter.players.PlayerRemoving:Connect(teamFilter.scheduleRefresh)
    for _, player in ipairs(teamFilter.players:GetPlayers()) do
        pcall(function()
            player:GetPropertyChangedSignal("Team"):Connect(teamFilter.scheduleRefresh)
        end)
    end
end
teamFilter.watchChanges()

function teamFilter.isPlayerIgnored(player, mode, ignoredTeams, localPlayer)
    if not player then return false end
    if mode == "custom" then
        local team = player.Team
        local teamName = team and team.Name or nil
        return teamName ~= nil and ignoredTeams ~= nil and ignoredTeams[teamName] == true
    end
    if mode == "player" then
        local me = localPlayer or teamFilter.players.LocalPlayer
        return isPlayerSameTeam(player, me)
    end
    return false
end

function teamFilter.modeFromSelection(selected)
    if selected == "Свой" then return "custom" end
    return "player"
end

function teamFilter.selectionToSet(selected)
    local set = {}
    if type(selected) == "table" then
        for _, name in ipairs(selected) do
            if type(name) == "string" and name ~= "" then
                set[name] = true
            end
        end
    end
    return set
end

function teamFilter.setupUI(panel, state)
    state.mode = state.mode or "player"
    state.ignored = state.ignored or {}
    local modeDropdown = panel:Dropdown("Режим проверки команды", teamFilter.modeOptions, function(selected)
        state.mode = teamFilter.modeFromSelection(selected)
        if state.onChange then pcall(state.onChange) end
    end)
    if modeDropdown and modeDropdown.Set then
        modeDropdown:Set(state.mode == "custom" and "Свой" or "Игрока")
    end
    local multi = panel:MultiSelect("Игнорировать команды (режим «Свой»)", teamFilter.collectNames(), function(selected)
        state.ignored = teamFilter.selectionToSet(selected)
        if state.onChange then pcall(state.onChange) end
    end)
    if multi then
        teamFilter.listeners[#teamFilter.listeners + 1] = function(names)
            if multi.SetList then
                multi:SetList(names)
            end
        end
    end
    return modeDropdown, multi
end

teamFilter.espState = {
    mode = "player",
    ignored = {},
    onChange = function()
        if wallhackESP then
            wallhackESP.TeamcheckMode = teamFilter.espState.mode
            wallhackESP.IgnoredTeams = teamFilter.espState.ignored
        end
    end,
}

teamFilter.chamsState = {
    mode = "player",
    ignored = {},
    onChange = function()
        if wallhackESP then
            wallhackESP.ChamsTeamCheckMode = teamFilter.chamsState.mode
            wallhackESP.ChamsIgnoredTeams = teamFilter.chamsState.ignored
        end
    end,
}

local function resolvePlayerCharacterUncached(player)
    refreshCustomBodies(false)
    local customBody = customBodyCache[player]
    if customBody and isWeaponLikeModel(customBody) then
        clearCustomBodyForPlayer(player)
        customBody = nil
    end
    if customBody and (not customBody.Parent or not isUsableCharacter(customBody)) then
        if customBody.Parent then
            scheduleCustomBodyRetry(customBody)
        end
        clearCustomBodyForPlayer(player)
        customBody = nil
    end

    local character = player.Character
    local usableStandard = isUsableCharacter(character)
    local usableCustom = customBody and customBody ~= character and customBody.Parent
        and isUsableCharacter(customBody) and not isWeaponLikeModel(customBody)

    if usableCustom and customBodyStrong[player] then
        -- Явная привязка (атрибут/ObjectValue/имя): в играх с кастомными моделями
        -- Player.Character часто остаётся пустой/скрытой заготовкой. Но живой
        -- обычный персонаж важнее, иначе постройка/чужая модель может перекрыть игрока.
        local customHum = getCharacterHumanoid(customBody)
        local standardHum = usableStandard and getCharacterHumanoid(character) or nil
        local standardAlive = usableStandard and not (standardHum and standardHum.Health <= 0)
        local standardVisible = usableStandard and isCharacterVisible(character)
        if not (customHum and customHum.Health <= 0)
            and (not usableStandard or not standardAlive or not standardVisible) then
            return customBody
        end
    end

    if usableCustom and usableStandard and not customBodyStrong[player] then
        -- Слабая привязка по network owner: предпочитаем её только если
        -- стандартный персонаж полностью скрыт, а кастомная модель видна.
        if not isCharacterVisible(character) and isCharacterVisible(customBody) then
            return customBody
        end
    end

    if usableStandard then
        if usableCustom then
            local standardHumanoid = getCharacterHumanoid(character)
            local customHumanoid = getCharacterHumanoid(customBody)
            if standardHumanoid and customHumanoid
                and standardHumanoid.Health <= 0 and customHumanoid.Health > 0 then
                return customBody
            end
        end
        return character
    end
    if usableCustom then
        return customBody
    end
    return character
end

local function resolvePlayerCharacter(player)
    if not player then return nil end
    local now = os.clock()
    local cached = resolvedPlayerCharacterCache[player]
    if cached and now - cached.time < RESOLVED_CHARACTER_CACHE_TTL then
        local cachedCharacter = cached.character
        if cachedCharacter == false then return nil end
        if cachedCharacter and cachedCharacter.Parent then
            return cachedCharacter
        end
    end
    local character = resolvePlayerCharacterUncached(player)
    resolvedPlayerCharacterCache[player] = {
        character = character or false,
        time = now,
    }
    return character
end

-- Встроенная версия ESP/library.lua, чтобы не зависеть от старой версии на GitHub.
local function createESPManager()
    -- esp.lua
    --// Variables
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local localPlayer = Players.LocalPlayer
    -- camera берём каждый кадр в updateEsp: некоторые игры подменяют CurrentCamera.
    local cache = {}

    local skeletonBoneAliases = {
        {"Head", {"head"}},
        {"Torso", {"uppertorso", "torso", "body", "chest", "trunk", "humanoidrootpart", "root"}},
        {"LowerTorso", {"lowertorso", "hips", "pelvis"}},
        {"LeftArm", {"leftupperarm", "leftarm", "armleft", "arml", "larm"}},
        {"LeftLowerArm", {"leftlowerarm", "leftforearm"}},
        {"LeftHand", {"lefthand"}},
        {"RightArm", {"rightupperarm", "rightarm", "armright", "armr", "rarm"}},
        {"RightLowerArm", {"rightlowerarm", "rightforearm"}},
        {"RightHand", {"righthand"}},
        {"LeftLeg", {"leftupperleg", "leftleg", "legleft", "legl", "lleg"}},
        {"LeftLowerLeg", {"leftlowerleg", "leftcalf", "leftshin"}},
        {"LeftFoot", {"leftfoot"}},
        {"RightLeg", {"rightupperleg", "rightleg", "legright", "legr", "rleg"}},
        {"RightLowerLeg", {"rightlowerleg", "rightcalf", "rightshin"}},
        {"RightFoot", {"rightfoot"}},
    }

    --// Settings
    local ESP_SETTINGS = {
        BoxOutlineColor = Color3.new(0, 0, 0),
        BoxColor = Color3.new(1, 1, 1),
        NameColor = Color3.new(1, 1, 1),
        HealthOutlineColor = Color3.new(0, 0, 0),
        HealthHighColor = Color3.new(0, 1, 0),
        HealthLowColor = Color3.new(1, 0, 0),
        CharSize = Vector2.new(4, 6),
        Teamcheck = false,
        TeamcheckMode = "player",
        IgnoredTeams = {},
        IgnoreBots = false,
        WallCheck = false,
        Chams = false,
        ChamsVisible = true,
        ChamsVisibleColor = Color3.fromRGB(255, 0, 0),
        ChamsHidden = false,
        ChamsHiddenColor = Color3.fromRGB(0, 170, 255),
        ChamsTransparency = 0.5,
        ChamsWallCheck = false,
        ChamsTeamCheck = false,
        ChamsTeamCheckMode = "player",
        ChamsIgnoredTeams = {},
        ChamsIgnoreBots = false,
        InstanceESP = false,
        Enabled = false,
        ShowBox = false,
        BoxType = "2D",
        ShowName = false,
        ShowHealth = false,
        ShowDistance = false,
        ShowSkeletons = false,
        ShowTracer = false,
        TracerColor = Color3.new(1, 1, 1),
        TracerThickness = 2,
        SkeletonsColor = Color3.new(1, 1, 1),
        TracerPosition = "Bottom",
    }

    local function create(class, properties)
        local drawing = Drawing.new(class)
        drawing.Visible = false
        for property, value in pairs(properties) do
            drawing[property] = value
        end
        return drawing
    end

    -- Drawing-объекты создаём лениво: для каждого NPC/игрока только те, что
    -- реально включены и понадобились на экране. Раньше на каждую цель сразу
    -- создавалось 7 Drawing-объектов, что сильно нагружало исполнитель и движок.
    local function createLazy(class, properties)
        local ok, drawing = pcall(create, class, properties)
        if ok then return drawing end
        return nil
    end

    local function ensureNameDrawing(esp)
        if not esp.name then
            esp.name = createLazy("Text", {
                Color = ESP_SETTINGS.NameColor,
                Outline = true,
                Center = true,
                Size = 13
            })
        end
        return esp.name
    end

    local function ensureBoxDrawings(esp)
        if not esp.boxOutline then
            esp.boxOutline = createLazy("Square", {
                Color = ESP_SETTINGS.BoxOutlineColor,
                Thickness = 3,
                Filled = false
            })
        end
        if not esp.box then
            esp.box = createLazy("Square", {
                Color = ESP_SETTINGS.BoxColor,
                Thickness = 1,
                Filled = false
            })
        end
        return esp.box, esp.boxOutline
    end

    local function ensureHealthDrawings(esp)
        if not esp.healthOutline then
            esp.healthOutline = createLazy("Line", {
                Thickness = 3,
                Color = ESP_SETTINGS.HealthOutlineColor
            })
        end
        if not esp.health then
            esp.health = createLazy("Line", {
                Thickness = 1
            })
        end
        return esp.health, esp.healthOutline
    end

    local function ensureDistanceDrawing(esp)
        if not esp.distance then
            esp.distance = createLazy("Text", {
                Color = Color3.new(1, 1, 1),
                Size = 12,
                Outline = true,
                Center = true
            })
        end
        return esp.distance
    end

    local function ensureTracerDrawing(esp)
        if not esp.tracer then
            esp.tracer = createLazy("Line", {
                Thickness = ESP_SETTINGS.TracerThickness,
                Color = ESP_SETTINGS.TracerColor,
                Transparency = 1
            })
        end
        return esp.tracer
    end

    local function createEsp(target)
        local esp = {
            target = target,
            isPlayer = target:IsA("Player"),
            visible = false,
            nameOn = false,
            boxOn = false,
            cornerOn = false,
            healthOn = false,
            distanceOn = false,
            tracerOn = false,
            skeletonOn = false,
            chamsOn = false,
            chams = nil,
            chamsCharacter = nil,
            chamsColor = nil,
            chamsTransparency = nil,
            chamsDepthMode = nil,
            boxLines = {},
            skeletonLines = {},
            cachedCharacter = nil,
            skeletonCharacter = nil,
            rootPart = nil,
            head = nil,
            humanoid = nil,
            partsRetryAt = 0,
        }

        cache[target] = esp
    end

        local function createInstanceEspObjects(esp, rootPart)
            if esp.bb then return esp.bb end
            local ok, gui = pcall(function()
                local bb = Instance.new("BillboardGui")
                bb.Name = "SpleIII_WH"
                bb.AlwaysOnTop = true
                bb.ResetOnSpawn = false
                bb.LightInfluence = 0
                bb.ClipsDescendants = false
                bb.Enabled = false
                bb.Size = UDim2.new(0, 60, 0, 90)
                bb.StudsOffsetWorldSpace = Vector3.new(0, 0.3, 0)

                local outline = Instance.new("Frame")
                outline.Name = "Outline"
                outline.BackgroundTransparency = 1
                outline.Size = UDim2.new(1, 0, 1, 0)
                outline.Position = UDim2.new(0, 0, 0, 0)
                outline.BorderSizePixel = 0
                outline.ZIndex = 1
                local stroke = Instance.new("UIStroke")
                stroke.Color = ESP_SETTINGS.BoxColor
                stroke.Thickness = 1.5
                stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                stroke.Parent = outline

                local nameLabel = Instance.new("TextLabel")
                nameLabel.Name = "Name"
                nameLabel.BackgroundTransparency = 1
                nameLabel.AnchorPoint = Vector2.new(0.5, 1)
                nameLabel.Position = UDim2.new(0.5, 0, 0, -2)
                nameLabel.Size = UDim2.new(1, 120, 0, 16)
                nameLabel.Font = Enum.Font.SourceSansSemibold
                nameLabel.TextSize = 14
                nameLabel.TextColor3 = ESP_SETTINGS.NameColor
                nameLabel.TextStrokeTransparency = 0
                nameLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
                nameLabel.Text = ""
                nameLabel.Visible = false
                nameLabel.ZIndex = 3

                local distLabel = Instance.new("TextLabel")
                distLabel.Name = "Distance"
                distLabel.BackgroundTransparency = 1
                distLabel.AnchorPoint = Vector2.new(0.5, 0)
                distLabel.Position = UDim2.new(0.5, 0, 1, 2)
                distLabel.Size = UDim2.new(1, 120, 0, 14)
                distLabel.Font = Enum.Font.SourceSans
                distLabel.TextSize = 12
                distLabel.TextColor3 = Color3.new(1, 1, 1)
                distLabel.TextStrokeTransparency = 0
                distLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
                distLabel.Text = ""
                distLabel.Visible = false
                distLabel.ZIndex = 3

                local healthBg = Instance.new("Frame")
                healthBg.Name = "HealthBg"
                healthBg.BackgroundColor3 = Color3.new(0, 0, 0)
                healthBg.BorderSizePixel = 0
                healthBg.AnchorPoint = Vector2.new(1, 0)
                healthBg.Position = UDim2.new(0, -4, 0, 0)
                healthBg.Size = UDim2.new(0, 4, 1, 0)
                healthBg.Visible = false
                healthBg.ZIndex = 2

                local healthFill = Instance.new("Frame")
                healthFill.Name = "HealthFill"
                healthFill.BackgroundColor3 = ESP_SETTINGS.HealthHighColor
                healthFill.BorderSizePixel = 0
                healthFill.AnchorPoint = Vector2.new(0, 1)
                healthFill.Position = UDim2.new(0, 0, 1, 0)
                healthFill.Size = UDim2.new(1, 0, 1, 0)
                healthFill.ZIndex = 3
                healthFill.Parent = healthBg

                outline.Parent = bb
                nameLabel.Parent = bb
                distLabel.Parent = bb
                healthBg.Parent = bb
                return bb
            end)
            if not ok or not gui then return nil end
            local parented = false
            pcall(function()
                gui.Parent = game:GetService("CoreGui")
                parented = gui.Parent ~= nil
            end)
            if not parented then
                pcall(function()
                    local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
                    if playerGui then
                        gui.Parent = playerGui
                        parented = gui.Parent ~= nil
                    end
                end)
            end
            if not parented and rootPart then
                pcall(function()
                    gui.Parent = rootPart
                end)
            end
            esp.bb = gui
            esp.bbOutline = gui:FindFirstChild("Outline")
            esp.bbStroke = esp.bbOutline and esp.bbOutline:FindFirstChildOfClass("UIStroke")
            esp.bbNameLabel = gui:FindFirstChild("Name")
            esp.bbDistLabel = gui:FindFirstChild("Distance")
            esp.bbHealthBg = gui:FindFirstChild("HealthBg")
            esp.bbHealthFill = esp.bbHealthBg and esp.bbHealthBg:FindFirstChild("HealthFill")
            esp.bbOn = false
            esp.bbAdornee = nil
            esp.bbW = 0
            esp.bbH = 0
            esp.bbNameText = nil
            esp.bbDistText = nil
            esp.bbHealthPct = nil
            esp.bbOutlineVisible = nil
            return gui
        end

        local function updateInstanceEsp(esp, rootPart, humanoid, target, isPlayer, cameraPosition,
            pixelsPerStudAtUnit, showBox, showName, showHealth, showDistance)
            local bb = esp.bb or createInstanceEspObjects(esp, rootPart)
            if not bb then return end
            if not bb.Parent then
                local reparented = false
                pcall(function()
                    bb.Parent = game:GetService("CoreGui")
                    reparented = bb.Parent ~= nil
                end)
                if not reparented then
                    pcall(function() bb.Parent = rootPart end)
                end
            end
            if esp.bbAdornee ~= rootPart then
                esp.bbAdornee = rootPart
                pcall(function() bb.Adornee = rootPart end)
            end
            if not esp.bbOn then
                esp.bbOn = true
                pcall(function() bb.Enabled = true end)
            end

            local rootPos = rootPart.Position
            local dx = cameraPosition.X - rootPos.X
            local dy = cameraPosition.Y - rootPos.Y
            local dz = cameraPosition.Z - rootPos.Z
            local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
            local pixelsPerStud = pixelsPerStudAtUnit / math.max(distance, 0.5)
            local width = math.clamp(math.floor(5.04 * pixelsPerStud), 12, 520)
            local height = math.clamp(math.floor(5.32 * pixelsPerStud), 14, 560)
            if esp.bbW ~= width or esp.bbH ~= height then
                esp.bbW, esp.bbH = width, height
                pcall(function()
                    bb.Size = UDim2.new(0, width, 0, height)
                end)
            end

            local outline = esp.bbOutline
            if outline then
                if esp.bbOutlineVisible ~= showBox then
                    esp.bbOutlineVisible = showBox
                    pcall(function()
                        outline.Visible = showBox
                    end)
                end
            end

            local nameLabel = esp.bbNameLabel
            if nameLabel then
                local displayName = nil
                if showName then
                    displayName = target.Name
                    if not isPlayer and humanoid then
                        local humanoidName = humanoid.DisplayName
                        if humanoidName and humanoidName ~= "" and humanoidName ~= "Humanoid" then
                            displayName = humanoidName
                        end
                    end
                    displayName = string.lower(displayName)
                end
                if esp.bbNameText ~= displayName then
                    esp.bbNameText = displayName
                    pcall(function()
                        nameLabel.Visible = displayName ~= nil
                        nameLabel.Text = displayName or ""
                    end)
                end
            end

            local distLabel = esp.bbDistLabel
            if distLabel then
                local distText = nil
                if showDistance then
                    local distanceTenth = math.floor(distance * 10 + 0.5)
                    distText = string.format("%.1f studs", distanceTenth / 10)
                end
                if esp.bbDistText ~= distText then
                    esp.bbDistText = distText
                    pcall(function()
                        distLabel.Visible = distText ~= nil
                        distLabel.Text = distText or ""
                    end)
                end
            end

            local healthBg = esp.bbHealthBg
            if healthBg then
                local pct = nil
                if showHealth and humanoid then
                    local maxHealth = humanoid.MaxHealth
                    pct = maxHealth > 0 and math.clamp(humanoid.Health / maxHealth, 0, 1) or 0
                end
                local pctKey = pct and math.floor(pct * 100 + 0.5) or -1
                if esp.bbHealthPct ~= pctKey then
                    esp.bbHealthPct = pctKey
                    pcall(function()
                        healthBg.Visible = pct ~= nil
                        if pct then
                            esp.bbHealthFill.Size = UDim2.new(1, 0, pct, 0)
                            esp.bbHealthFill.BackgroundColor3 = ESP_SETTINGS.HealthLowColor:Lerp(ESP_SETTINGS.HealthHighColor, pct)
                        end
                    end)
                end
            end
        end

        local function hideInstanceEsp(esp)
            if esp.bb and esp.bbOn then
                esp.bbOn = false
                pcall(function()
                    esp.bb.Enabled = false
                end)
            end
        end

    local function hideChams(esp)
        if esp.chams and esp.chamsOn then
            esp.chamsOn = false
            pcall(function()
                local chams = esp.chams
                chams.Enabled = false
                -- Отвязываем Adornee: выключенный Highlight не должен продолжать
                -- висеть на персонаже и тратить ресурсы движка.
                chams.Adornee = nil
            end)
            esp.chamsCharacter = nil
        end
    end

    -- Полностью удаляем Highlight, когда раздел «Чамсы» выключен: держать
    -- десятки Highlight в workspace даже выключенными незачем.
    local function destroyChams(esp)
        hideChams(esp)
        if esp.chams then
            local highlight = esp.chams
            esp.chams = nil
            pcall(function()
                highlight:Destroy()
            end)
        end
    end

    local function ensureChams(esp, character, transparency, depthMode)
        if esp.chams and esp.chams.Parent then
            return esp.chams
        end
        local ok, highlight = pcall(function()
            local instance = Instance.new("Highlight")
            instance.FillTransparency = transparency
            instance.OutlineTransparency = 1
            instance.DepthMode = depthMode
            instance.Adornee = character
            instance.Parent = workspace
            return instance
        end)
        if ok and highlight then
            esp.chams = highlight
            esp.chamsOn = false
            esp.chamsCharacter = nil
            esp.chamsColor = nil
            esp.chamsTransparency = nil
            esp.chamsDepthMode = nil
            return highlight
        end
        return nil
    end

    local function updateChams(esp, character, enabled, color, transparency, depthMode)
        if not enabled or not character or not character.Parent then
            hideChams(esp)
            return
        end
        if transparency == nil then
            transparency = 0.5
        end
        if depthMode == nil then
            depthMode = Enum.HighlightDepthMode.AlwaysOnTop
        end
        local highlight = ensureChams(esp, character, transparency, depthMode)
        if not highlight then return end
        if esp.chamsCharacter ~= character then
            esp.chamsCharacter = character
            pcall(function()
                highlight.Adornee = character
            end)
        end
        if esp.chamsColor ~= color then
            esp.chamsColor = color
            pcall(function()
                highlight.FillColor = color
            end)
        end
        if esp.chamsTransparency ~= transparency then
            esp.chamsTransparency = transparency
            pcall(function()
                highlight.FillTransparency = transparency
            end)
        end
        if esp.chamsDepthMode ~= depthMode then
            esp.chamsDepthMode = depthMode
            pcall(function()
                highlight.DepthMode = depthMode
            end)
        end
        if not esp.chamsOn then
            esp.chamsOn = true
            pcall(function()
                highlight.Enabled = true
            end)
        end
    end

    local function applyTargetChams(esp, character, showVisible, showHidden, fullyHidden, wallBlocked,
        visibleColor, hiddenColor, transparency)
        if showHidden and fullyHidden then
            updateChams(esp, character, true, hiddenColor, transparency, Enum.HighlightDepthMode.AlwaysOnTop)
        elseif showVisible then
            -- Occluded красит только реально видимую часть тела, даже если часть модели за стеной.
            updateChams(esp, character, true, visibleColor, transparency, Enum.HighlightDepthMode.Occluded)
        elseif showHidden and wallBlocked then
            updateChams(esp, character, true, hiddenColor, transparency, Enum.HighlightDepthMode.AlwaysOnTop)
        else
            hideChams(esp)
        end
    end

    local function hideDrawings(esp)
        if not esp.visible then
            return
        end

        if esp.nameOn then
            if esp.name then esp.name.Visible = false end
            esp.nameOn = false
        end
        if esp.boxOn then
            if esp.box then esp.box.Visible = false end
            if esp.boxOutline then esp.boxOutline.Visible = false end
            esp.boxOn = false
        end
        if esp.cornerOn then
            for i = 1, #esp.boxLines do
                esp.boxLines[i].Visible = false
            end
            esp.cornerOn = false
        end
        if esp.healthOn then
            if esp.healthOutline then esp.healthOutline.Visible = false end
            if esp.health then esp.health.Visible = false end
            esp.healthOn = false
        end
        if esp.distanceOn then
            if esp.distance then esp.distance.Visible = false end
            esp.distanceOn = false
        end
        if esp.tracerOn then
            if esp.tracer then esp.tracer.Visible = false end
            esp.tracerOn = false
        end
        if esp.skeletonOn then
            for i = 1, #esp.skeletonLines do
                esp.skeletonLines[i][1].Visible = false
            end
            esp.skeletonOn = false
        end

        esp.visible = false
    end

    local function hideAll(esp)
        hideDrawings(esp)
        hideInstanceEsp(esp)
        hideChams(esp)
    end

    local function removeEsp(target)
        local esp = cache[target]
        if not esp then return end

        local function safeRemove(drawing)
            if not drawing then return end
            pcall(function()
                drawing:Remove()
            end)
        end

        safeRemove(esp.name)
        esp.name = nil
        safeRemove(esp.box)
        esp.box = nil
        safeRemove(esp.boxOutline)
        esp.boxOutline = nil
        safeRemove(esp.healthOutline)
        esp.healthOutline = nil
        safeRemove(esp.health)
        esp.health = nil
        safeRemove(esp.distance)
        esp.distance = nil
        safeRemove(esp.tracer)
        esp.tracer = nil

        for i = 1, #esp.boxLines do
            safeRemove(esp.boxLines[i])
        end
        for i = 1, #esp.skeletonLines do
            safeRemove(esp.skeletonLines[i][1])
        end

        if esp.chams then
            safeRemove(esp.chams)
            esp.chams = nil
        end

        if esp.bb then
            pcall(function()
                esp.bb:Destroy()
            end)
            esp.bb = nil
            esp.bbOn = false
        end

        cache[target] = nil
    end

    -- Кэшируем ссылки на части персонажа, чтобы не искать их каждый кадр.
    local function getCharacterParts(esp, character)
        local now = os.clock()
        if esp.cachedCharacter == character then
            if esp.rootPart and esp.rootPart.Parent and esp.head and esp.head.Parent then
                return esp.rootPart, esp.head, esp.humanoid
            end
            -- Не пересканируем потомков модели каждый кадр, если корень/голова
            -- не найдены: пробуем снова не чаще раза в секунду.
            if now < (esp.partsRetryAt or 0) then
                return nil, nil, nil
            end
        end
        esp.cachedCharacter = character
        esp.partsRetryAt = now + 1
        esp.rootPart = getCharacterRoot(character)
        esp.head = getCharacterHead(character)
        esp.humanoid = getCharacterHumanoid(character)
        if esp.rootPart and esp.head then
            esp.partsRetryAt = 0
        end
        return esp.rootPart, esp.head, esp.humanoid
    end

    local function ensureCornerLines(esp)
        if #esp.boxLines > 0 then
            return
        end
        for i = 1, 16 do
            local isInner = i >= 9
            local line = create("Line", {
                Thickness = isInner and 2 or 1,
                Color = isInner and ESP_SETTINGS.BoxOutlineColor or ESP_SETTINGS.BoxColor,
                Transparency = 1
            })
            esp.boxLines[#esp.boxLines + 1] = line
        end
    end

    local function normalizeBoneName(name)
        return string.lower(name):gsub("[%s_%-]", "")
    end

    local function clearSkeletonLines(esp)
        for i = 1, #esp.skeletonLines do
            local lineData = esp.skeletonLines[i]
            pcall(function()
                lineData[1]:Remove()
            end)
        end
        esp.skeletonLines = {}
    end

    local function ensureSkeletonLines(esp, character)
        local needRebuild = esp.skeletonCharacter ~= character
        if not needRebuild and #esp.skeletonLines > 0 then
            for i = 1, #esp.skeletonLines do
                local lineData = esp.skeletonLines[i]
                if not lineData[2].Parent or not lineData[3].Parent then
                    needRebuild = true
                    break
                end
            end
        end
        if needRebuild then
            if #esp.skeletonLines > 0 then
                clearSkeletonLines(esp)
            end
            esp.skeletonCharacter = character
        elseif #esp.skeletonLines > 0 then
            return
        end

        local parts = {}
        for _, child in ipairs(character:GetChildren()) do
            if child:IsA("BasePart") then
                local key = normalizeBoneName(child.Name)
                if not parts[key] then
                    parts[key] = child
                end
            end
        end

        local resolved = {}
        for i = 1, #skeletonBoneAliases do
            local entry = skeletonBoneAliases[i]
            local key = entry[1]
            local aliases = entry[2]
            for j = 1, #aliases do
                local part = parts[aliases[j]]
                if part then
                    resolved[key] = part
                    break
                end
            end
        end

        local function addPair(parentKey, childKey)
            local parentPart = resolved[parentKey]
            local childPart = resolved[childKey]
            if parentPart and childPart then
                local skeletonLine = create("Line", {
                    Thickness = 1,
                    Color = ESP_SETTINGS.SkeletonsColor,
                    Transparency = 1
                })
                esp.skeletonLines[#esp.skeletonLines + 1] = {skeletonLine, parentPart, childPart}
            end
        end

        addPair("Head", "Torso")
        addPair("Torso", "LowerTorso")
        addPair("Torso", "LeftArm")
        addPair("LeftArm", "LeftLowerArm")
        addPair("LeftLowerArm", "LeftHand")
        addPair("Torso", "RightArm")
        addPair("RightArm", "RightLowerArm")
        addPair("RightLowerArm", "RightHand")
        if resolved.LowerTorso then
            addPair("LowerTorso", "LeftLeg")
            addPair("LowerTorso", "RightLeg")
        else
            addPair("Torso", "LeftLeg")
            addPair("Torso", "RightLeg")
        end
        addPair("LeftLeg", "LeftLowerLeg")
        addPair("LeftLowerLeg", "LeftFoot")
        addPair("RightLeg", "RightLowerLeg")
        addPair("RightLowerLeg", "RightFoot")
    end

    local wallRaycastParams = RaycastParams.new()
    wallRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
    wallRaycastParams.IgnoreWater = true

    -- Для проверки «цель полностью за стеной» достаточно головы, корня и
    -- пары точек торса: 5 рейкастов вместо 12 на цель.
    local visibilitySampleNames = {
        "UpperTorso", "Torso", "LowerTorso"
    }

    local function isPointVisible(cameraPosition, part, character)
        if not part then return false end
        local direction = part.Position - cameraPosition
        if direction.Magnitude <= 0.01 then return true end
        local result = workspace:Raycast(cameraPosition, direction, wallRaycastParams)
        return result == nil or result.Instance:IsDescendantOf(character)
    end

    -- Проверяет, скрыта ли цель целиком. Если виден хотя бы один сэмпл тела,
    -- видимые чамсы должны красить только видимые части, а не отключаться полностью.
    local function isCharacterFullyHidden(character, rootPart, head, cameraPosition)
        if isPointVisible(cameraPosition, rootPart, character) then return false end
        if isPointVisible(cameraPosition, head, character) then return false end
        for i = 1, #visibilitySampleNames do
            local part = character:FindFirstChild(visibilitySampleNames[i])
            if part and part:IsA("BasePart") and isPointVisible(cameraPosition, part, character) then
                return false
            end
        end
        return true
    end

    local espWasEnabled = false
    local chamsWasEnabled = false
    local espScanGeneration = 0
    -- Чамсы нет смысла пересчитывать чаще 10 раз в секунду: Highlight всё равно
    -- рендерится движком, а переключение DepthMode/цвета каждый кадр дорого.
    local ESP_DRAWINGS_INTERVAL = 1 / 45
    local ESP_CHAMS_INTERVAL = 1 / 10
    local VISIBILITY_CACHE_TTL = 0.3
    local lastChamsApplyAt = 0

    local function isPointInsideViewport(viewportSize, point)
        return point.Z > 0.15
            and point.X >= 0 and point.X <= viewportSize.X
            and point.Y >= 0 and point.Y <= viewportSize.Y
    end

    -- Возвращает экранную точку-якорь для ESP/чамсов или nil, если персонаж
    -- вне экрана (за камерой / вне FOV). Проверяем корень, голову и центр тела:
    -- если видна хотя бы одна из этих точек — рендерим, иначе полностью скрываем.
    local function getCharacterScreenPoint(camera, viewportSize, rootPart, head)
        local rootPos = rootPart.Position
        local rootPoint, rootOnScreen = camera:WorldToViewportPoint(rootPos)
        -- Корень за камерой: персонаж целиком вне зоны видимости, не тратим
        -- дополнительные проекции головы/центра тела.
        if rootPoint.Z <= 0.15 then return nil end
        if rootOnScreen and isPointInsideViewport(viewportSize, rootPoint) then
            return rootPoint
        end
        if not head then return nil end
        local headPos = head.Position
        local headPoint, headOnScreen = camera:WorldToViewportPoint(headPos)
        if headOnScreen and isPointInsideViewport(viewportSize, headPoint) then
            return rootPoint
        end
        if (headPos - rootPos).Magnitude > 0.05 then
            local midPoint, midOnScreen = camera:WorldToViewportPoint((rootPos + headPos) * 0.5)
            if midOnScreen and isPointInsideViewport(viewportSize, midPoint) then
                return rootPoint
            end
        end
        return nil
    end

    local function updateEsp(now)
        local showName = ESP_SETTINGS.ShowName
        local showBox = ESP_SETTINGS.ShowBox
        local boxType = ESP_SETTINGS.BoxType
        local showHealth = ESP_SETTINGS.ShowHealth
        local showDistance = ESP_SETTINGS.ShowDistance
        local showSkeletons = ESP_SETTINGS.ShowSkeletons
        local showChams = ESP_SETTINGS.Chams
        local showChamsVisible = showChams and ESP_SETTINGS.ChamsVisible
        local showChamsHidden = showChams and ESP_SETTINGS.ChamsHidden
        local chamsVisibleColor = ESP_SETTINGS.ChamsVisibleColor
        local chamsHiddenColor = ESP_SETTINGS.ChamsHiddenColor
        local chamsTransparency = ESP_SETTINGS.ChamsTransparency
        local chamsWallCheck = ESP_SETTINGS.ChamsWallCheck
        local chamsTeamCheck = ESP_SETTINGS.ChamsTeamCheck
        local chamsTeamCheckMode = ESP_SETTINGS.ChamsTeamCheckMode or "player"
        local chamsIgnoredTeams = ESP_SETTINGS.ChamsIgnoredTeams
        local chamsIgnoreBots = ESP_SETTINGS.ChamsIgnoreBots
        local showTracer = ESP_SETTINGS.ShowTracer
        local instanceEsp = ESP_SETTINGS.InstanceESP and true or false
        local teamCheck = ESP_SETTINGS.Teamcheck
        local teamCheckMode = ESP_SETTINGS.TeamcheckMode or "player"
        local ignoredTeams = ESP_SETTINGS.IgnoredTeams
        local wallCheck = ESP_SETTINGS.WallCheck
        local ignoreBots = ESP_SETTINGS.IgnoreBots

        local anyWhDrawings = showName or showBox or showHealth or showDistance or showSkeletons or showTracer
        local whEnabled = ESP_SETTINGS.Enabled and (anyWhDrawings or instanceEsp)
        -- Чамсы работают из своего раздела и не требуют включённого WallHack.
        local chamsEnabled = showChamsVisible or showChamsHidden

        -- При выключении чамсов уничтожаем их Highlight, а не держим в workspace.
        if not chamsEnabled and chamsWasEnabled then
            chamsWasEnabled = false
            for _, esp in pairs(cache) do
                destroyChams(esp)
            end
        elseif chamsEnabled then
            chamsWasEnabled = true
        end

        -- Ничего не включено: прячем всё один раз и выходим без цикла по целям.
        if not whEnabled and not chamsEnabled then
            if espWasEnabled then
                for _, esp in pairs(cache) do
                    hideAll(esp)
                end
                espWasEnabled = false
            end
            return
        end
        espWasEnabled = true

        local camera = workspace.CurrentCamera
        if not camera then return end

        local chamsDue = chamsEnabled and (not whEnabled
            or now - lastChamsApplyAt >= ESP_CHAMS_INTERVAL)
        if chamsDue then
            lastChamsApplyAt = now
        end

        -- Проверка видимости нужна для проверки стен или для окраски чамсов
        -- за стеной. Если включены только видимые чамсы, Highlight.Occluded
        -- сам скрывает их за геометрией карты.
        local checkVisibility = (whEnabled and wallCheck)
            or (chamsDue and (showChamsHidden or (chamsEnabled and chamsWallCheck)))
        local viewportSize = camera.ViewportSize
        local cameraPosition = camera.CFrame.Position
        local pixelsPerStudAtUnit = 1
        if whEnabled then
            pixelsPerStudAtUnit = (viewportSize.Y * 0.5) / math.tan(math.rad(camera.FieldOfView) * 0.5)
        end
        refreshCustomBodies(false)

        if checkVisibility then
            local localCharacter = resolvePlayerCharacter(localPlayer) or localPlayer.Character
            if localCharacter then
                wallRaycastParams.FilterDescendantsInstances = {localCharacter}
            else
                wallRaycastParams.FilterDescendantsInstances = {}
            end
        end

        for target, esp in pairs(cache) do
            local isPlayer = esp.isPlayer
            local character
            if isPlayer then
                character = resolvePlayerCharacter(target)
            else
                character = target
            end
            if not character then
                hideAll(esp)
                continue
            end

            -- У WallHack и чамсов свои проверки команды/ботов/стен.
            local whAllowed = whEnabled
            local chamsAllowed = chamsEnabled
            if not isPlayer and customBodyOwners[target] ~= nil then
                -- Кастомное тело игрока рисует запись самого игрока, а не «бот».
                whAllowed = false
                chamsAllowed = false
            end
            if not isPlayer and ignoreBots then
                whAllowed = false
            end
            if not isPlayer and chamsIgnoreBots then
                chamsAllowed = false
            end
            if isPlayer then
                if whAllowed and teamCheck
                    and teamFilter.isPlayerIgnored(target, teamCheckMode, ignoredTeams, localPlayer) then
                    whAllowed = false
                end
                if chamsAllowed and chamsTeamCheck
                    and teamFilter.isPlayerIgnored(target, chamsTeamCheckMode, chamsIgnoredTeams, localPlayer) then
                    chamsAllowed = false
                end
            end
            if not whAllowed and not chamsAllowed then
                hideAll(esp)
                continue
            end

            local rootPart, head, humanoid = getCharacterParts(esp, character)
            if not (rootPart and head) then
                hideAll(esp)
                continue
            end

            local rootPos = rootPart.Position

            -- Жёсткое отсечение: если корень, голова и центр тела не попадают
            -- в экран (игрок за камерой или вне FOV), полностью скрываем чамсы,
            -- боксы, текст, трейсеры и не тратим рейкасты/рендер Highlight.
            local screenPoint = getCharacterScreenPoint(camera, viewportSize, rootPart, head)
            if not screenPoint then
                hideAll(esp)
                continue
            end
            local depth = screenPoint.Z
            if depth < 0.05 then depth = 0.05 end

            local wallBlocked = false
            local fullyHidden = false
            if checkVisibility then
                -- Видимость меняется не каждый кадр: кэшируем на 0.3 с, чтобы
                -- не делать рейкасты на каждую цель каждый тик ESP.
                local cached = esp.visCheckedAt
                    and now - esp.visCheckedAt < VISIBILITY_CACHE_TTL
                    and esp.visCharacter == character
                    and esp.visRoot == rootPart
                    and esp.visHead == head
                    and esp.visShowHidden == showChamsHidden
                if cached then
                    wallBlocked = esp.visWallBlocked and true or false
                    fullyHidden = esp.visFullyHidden and true or false
                else
                    local direction = rootPos - cameraPosition
                    if direction.Magnitude > 0.01 then
                        local result = workspace:Raycast(cameraPosition, direction, wallRaycastParams)
                        if result and not result.Instance:IsDescendantOf(character) then
                            wallBlocked = true
                        end
                    end
                    -- Полностью ли цель за стеной: если видна только часть тела,
                    -- видимые чамсы красят лишь видимые участки через DepthMode.Occluded.
                    if showChamsHidden and wallBlocked then
                        fullyHidden = isCharacterFullyHidden(character, rootPart, head, cameraPosition)
                    end
                    esp.visCheckedAt = now
                    esp.visCharacter = character
                    esp.visRoot = rootPart
                    esp.visHead = head
                    esp.visWallBlocked = wallBlocked
                    esp.visFullyHidden = fullyHidden
                    esp.visShowHidden = showChamsHidden
                end
            end

            -- Чамсы: отдельные проверки стены/команды/ботов из раздела «Чамсы».
            -- При «Проверке стен» в разделе чамсов цель за стеной не подсвечиваем.
            -- Пересчитываем Highlight не чаще 10 Гц (chamsDue).
            if chamsAllowed then
                if chamsDue then
                    local chamsShouldRender = not (chamsWallCheck and wallBlocked)
                    if chamsShouldRender then
                        applyTargetChams(esp, character, showChamsVisible, showChamsHidden,
                            fullyHidden, wallBlocked, chamsVisibleColor, chamsHiddenColor,
                            chamsTransparency)
                    else
                        hideChams(esp)
                    end
                end
            else
                hideChams(esp)
            end

            if not whAllowed then
                hideDrawings(esp)
                hideInstanceEsp(esp)
                continue
            end

            if wallBlocked and wallCheck then
                -- Цель за стеной: рисунки ESP скрываем, чамсы уже обработаны выше.
                hideDrawings(esp)
                hideInstanceEsp(esp)
                continue
            end

            if instanceEsp then
                -- Обход №2: ESP через BillboardGui на самом персонаже (AlwaysOnTop).
                -- Не зависит от Drawing/WorldToViewportPoint и виден через стены.
                hideDrawings(esp)
                updateInstanceEsp(esp, rootPart, humanoid, target, isPlayer, cameraPosition,
                    pixelsPerStudAtUnit, showBox, showName, showHealth, showDistance)
            else
            if esp.bbOn then hideInstanceEsp(esp) end
            esp.visible = true

            -- Размер бокса считаем через перспективу: 1 WorldToViewportPoint вместо 3.
            local pixelsPerStud = pixelsPerStudAtUnit / depth
            if pixelsPerStud > 400 then
                pixelsPerStud = 400
            end
            local charSize = 2.8 * pixelsPerStud
            local boxWidth = math.max(6, math.floor(charSize * 1.8))
            local boxHeight = math.max(8, math.floor(charSize * 1.9))
            local boxX = math.floor(screenPoint.X - boxWidth * 0.5)
            local boxY = math.floor(screenPoint.Y - charSize * 0.8)

            if showName then
                local nameDrawing = ensureNameDrawing(esp)
                if nameDrawing then
                    local displayName = target.Name
                    if not isPlayer and humanoid then
                        local humanoidName = humanoid.DisplayName
                        if humanoidName and humanoidName ~= "" and humanoidName ~= "Humanoid" then
                            displayName = humanoidName
                        end
                    end
                    displayName = string.lower(displayName)
                    local nameX = boxX + boxWidth / 2
                    local nameY = boxY - 16
                    if not esp.nameOn then
                        nameDrawing.Text = displayName
                        esp.lastNameText = displayName
                        nameDrawing.Position = Vector2.new(nameX, nameY)
                        esp.namePosX, esp.namePosY = nameX, nameY
                        nameDrawing.Color = ESP_SETTINGS.NameColor
                        nameDrawing.Visible = true
                        esp.nameOn = true
                    else
                        if esp.lastNameText ~= displayName then
                            esp.lastNameText = displayName
                            nameDrawing.Text = displayName
                        end
                        if esp.namePosX ~= nameX or esp.namePosY ~= nameY then
                            esp.namePosX, esp.namePosY = nameX, nameY
                            nameDrawing.Position = Vector2.new(nameX, nameY)
                        end
                    end
                end
            elseif esp.nameOn then
                if esp.name then esp.name.Visible = false end
                esp.nameOn = false
            end

            if showBox then
                if boxType == "2D" then
                    if esp.cornerOn then
                        for i = 1, #esp.boxLines do
                            esp.boxLines[i].Visible = false
                        end
                        esp.cornerOn = false
                    end
                    local boxDrawing, boxOutlineDrawing = ensureBoxDrawings(esp)
                    if boxDrawing and boxOutlineDrawing then
                        -- Белый бокс чуть внутри чёрной обводки: при одинаковом размере
                        -- обводка толщиной 3 полностью перекрывала белый бокс (чёрные боксы).
                        local boxInset = 2
                        if esp.lastBoxX ~= boxX or esp.lastBoxY ~= boxY
                            or esp.lastBoxW ~= boxWidth or esp.lastBoxH ~= boxHeight then
                            esp.lastBoxX, esp.lastBoxY = boxX, boxY
                            esp.lastBoxW, esp.lastBoxH = boxWidth, boxHeight
                            boxOutlineDrawing.Size = Vector2.new(boxWidth, boxHeight)
                            boxOutlineDrawing.Position = Vector2.new(boxX, boxY)
                            boxDrawing.Size = Vector2.new(math.max(2, boxWidth - boxInset * 2), math.max(2, boxHeight - boxInset * 2))
                            boxDrawing.Position = Vector2.new(boxX + boxInset, boxY + boxInset)
                        end
                        if not esp.boxOn then
                            boxDrawing.Color = ESP_SETTINGS.BoxColor
                            boxOutlineDrawing.Color = ESP_SETTINGS.BoxOutlineColor
                            boxDrawing.Visible = true
                            boxOutlineDrawing.Visible = true
                            esp.boxOn = true
                        end
                    end
                else
                    if esp.boxOn then
                        if esp.box then esp.box.Visible = false end
                        if esp.boxOutline then esp.boxOutline.Visible = false end
                        esp.boxOn = false
                    end
                    ensureCornerLines(esp)
                    local boxLines = esp.boxLines
                    if esp.lastCornerX ~= boxX or esp.lastCornerY ~= boxY
                        or esp.lastCornerW ~= boxWidth or esp.lastCornerH ~= boxHeight then
                        esp.lastCornerX, esp.lastCornerY = boxX, boxY
                        esp.lastCornerW, esp.lastCornerH = boxWidth, boxHeight
                        local lineW = boxWidth / 5
                        local lineH = boxHeight / 6
                        local lineT = 1
                        -- top left
                        boxLines[1].From = Vector2.new(boxX - lineT, boxY - lineT)
                        boxLines[1].To = Vector2.new(boxX + lineW, boxY - lineT)
                        boxLines[2].From = Vector2.new(boxX - lineT, boxY - lineT)
                        boxLines[2].To = Vector2.new(boxX - lineT, boxY + lineH)
                        -- top right
                        boxLines[3].From = Vector2.new(boxX + boxWidth - lineW, boxY - lineT)
                        boxLines[3].To = Vector2.new(boxX + boxWidth + lineT, boxY - lineT)
                        boxLines[4].From = Vector2.new(boxX + boxWidth + lineT, boxY - lineT)
                        boxLines[4].To = Vector2.new(boxX + boxWidth + lineT, boxY + lineH)
                        -- bottom left
                        boxLines[5].From = Vector2.new(boxX - lineT, boxY + boxHeight - lineH)
                        boxLines[5].To = Vector2.new(boxX - lineT, boxY + boxHeight + lineT)
                        boxLines[6].From = Vector2.new(boxX - lineT, boxY + boxHeight + lineT)
                        boxLines[6].To = Vector2.new(boxX + lineW, boxY + boxHeight + lineT)
                        -- bottom right
                        boxLines[7].From = Vector2.new(boxX + boxWidth - lineW, boxY + boxHeight + lineT)
                        boxLines[7].To = Vector2.new(boxX + boxWidth + lineT, boxY + boxHeight + lineT)
                        boxLines[8].From = Vector2.new(boxX + boxWidth + lineT, boxY + boxHeight - lineH)
                        boxLines[8].To = Vector2.new(boxX + boxWidth + lineT, boxY + boxHeight + lineT)
                        -- inline
                        boxLines[9].From = Vector2.new(boxX, boxY)
                        boxLines[9].To = Vector2.new(boxX, boxY + lineH)
                        boxLines[10].From = Vector2.new(boxX, boxY)
                        boxLines[10].To = Vector2.new(boxX + lineW, boxY)
                        boxLines[11].From = Vector2.new(boxX + boxWidth - lineW, boxY)
                        boxLines[11].To = Vector2.new(boxX + boxWidth, boxY)
                        boxLines[12].From = Vector2.new(boxX + boxWidth, boxY)
                        boxLines[12].To = Vector2.new(boxX + boxWidth, boxY + lineH)
                        boxLines[13].From = Vector2.new(boxX, boxY + boxHeight - lineH)
                        boxLines[13].To = Vector2.new(boxX, boxY + boxHeight)
                        boxLines[14].From = Vector2.new(boxX, boxY + boxHeight)
                        boxLines[14].To = Vector2.new(boxX + lineW, boxY + boxHeight)
                        boxLines[15].From = Vector2.new(boxX + boxWidth - lineW, boxY + boxHeight)
                        boxLines[15].To = Vector2.new(boxX + boxWidth, boxY + boxHeight)
                        boxLines[16].From = Vector2.new(boxX + boxWidth, boxY + boxHeight)
                        boxLines[16].To = Vector2.new(boxX + boxWidth, boxY + boxHeight - lineH)
                    end
                    if not esp.cornerOn then
                        for i = 1, #boxLines do
                            boxLines[i].Visible = true
                        end
                        esp.cornerOn = true
                    end
                end
            else
                if esp.boxOn then
                    if esp.box then esp.box.Visible = false end
                    if esp.boxOutline then esp.boxOutline.Visible = false end
                    esp.boxOn = false
                end
                if esp.cornerOn then
                    for i = 1, #esp.boxLines do
                        esp.boxLines[i].Visible = false
                    end
                    esp.cornerOn = false
                end
            end

            if showHealth and humanoid then
                local healthDrawing, healthOutlineDrawing = ensureHealthDrawings(esp)
                if healthDrawing and healthOutlineDrawing then
                    local maxHealth = humanoid.MaxHealth
                    local healthPercentage = maxHealth > 0 and math.clamp(humanoid.Health / maxHealth, 0, 1) or 0
                    local healthPctInt = math.floor(healthPercentage * 100 + 0.5)
                    if not esp.healthOn or esp.healthPctInt ~= healthPctInt
                        or esp.healthBoxX ~= boxX or esp.healthBoxY ~= boxY or esp.healthBoxH ~= boxHeight then
                        esp.healthBoxX, esp.healthBoxY, esp.healthBoxH = boxX, boxY, boxHeight
                        esp.healthPctInt = healthPctInt
                        healthOutlineDrawing.From = Vector2.new(boxX - 6, boxY + boxHeight)
                        healthOutlineDrawing.To = Vector2.new(boxX - 6, boxY)
                        healthDrawing.From = Vector2.new(boxX - 5, boxY + boxHeight)
                        healthDrawing.To = Vector2.new(boxX - 5, boxY + boxHeight - healthPercentage * boxHeight)
                        healthDrawing.Color = ESP_SETTINGS.HealthLowColor:Lerp(ESP_SETTINGS.HealthHighColor, healthPercentage)
                        if not esp.healthOn then
                            healthOutlineDrawing.Visible = true
                            healthDrawing.Visible = true
                            esp.healthOn = true
                        end
                    end
                end
            elseif esp.healthOn then
                if esp.healthOutline then esp.healthOutline.Visible = false end
                if esp.health then esp.health.Visible = false end
                esp.healthOn = false
            end

            if showDistance then
                local distanceDrawing = ensureDistanceDrawing(esp)
                if distanceDrawing then
                    local dx = cameraPosition.X - rootPos.X
                    local dy = cameraPosition.Y - rootPos.Y
                    local dz = cameraPosition.Z - rootPos.Z
                    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
                    local distanceTenth = math.floor(distance * 10 + 0.5)
                    local distanceX = boxX + boxWidth / 2
                    local distanceY = boxY + boxHeight + 5
                    if not esp.distanceOn then
                        distanceDrawing.Text = string.format("%.1f studs", distanceTenth / 10)
                        distanceDrawing.Position = Vector2.new(distanceX, distanceY)
                        distanceDrawing.Visible = true
                        esp.distanceOn = true
                        esp.distanceTenth = distanceTenth
                        esp.distancePosX, esp.distancePosY = distanceX, distanceY
                    else
                        if esp.distanceTenth ~= distanceTenth then
                            esp.distanceTenth = distanceTenth
                            distanceDrawing.Text = string.format("%.1f studs", distanceTenth / 10)
                        end
                        if esp.distancePosX ~= distanceX or esp.distancePosY ~= distanceY then
                            esp.distancePosX, esp.distancePosY = distanceX, distanceY
                            distanceDrawing.Position = Vector2.new(distanceX, distanceY)
                        end
                    end
                end
            elseif esp.distanceOn then
                if esp.distance then esp.distance.Visible = false end
                esp.distanceOn = false
            end

            if showSkeletons then
                ensureSkeletonLines(esp, character)
                -- Кости повторяются в нескольких линиях (торс, конечности):
                -- кэшируем проекцию каждой части на один тик.
                local proj = esp.skeletonProj
                if not proj then
                    proj = {}
                    esp.skeletonProj = proj
                end
                local frame = (esp.skeletonProjFrame or 0) + 1
                esp.skeletonProjFrame = frame
                for i = 1, #esp.skeletonLines do
                    local lineData = esp.skeletonLines[i]
                    local skeletonLine = lineData[1]
                    local parentPart = lineData[2]
                    local childPart = lineData[3]
                    if parentPart and parentPart.Parent and childPart and childPart.Parent then
                        local parentEntry = proj[parentPart]
                        if not parentEntry or parentEntry.frame ~= frame then
                            local p = camera:WorldToViewportPoint(parentPart.Position)
                            if parentEntry then
                                parentEntry.frame = frame
                                parentEntry.x, parentEntry.y = p.X, p.Y
                            else
                                parentEntry = {frame = frame, x = p.X, y = p.Y}
                                proj[parentPart] = parentEntry
                            end
                        end
                        local childEntry = proj[childPart]
                        if not childEntry or childEntry.frame ~= frame then
                            local p = camera:WorldToViewportPoint(childPart.Position)
                            if childEntry then
                                childEntry.frame = frame
                                childEntry.x, childEntry.y = p.X, p.Y
                            else
                                childEntry = {frame = frame, x = p.X, y = p.Y}
                                proj[childPart] = childEntry
                            end
                        end
                        skeletonLine.From = Vector2.new(parentEntry.x, parentEntry.y)
                        skeletonLine.To = Vector2.new(childEntry.x, childEntry.y)
                        if not skeletonLine.Visible then
                            skeletonLine.Visible = true
                        end
                    elseif skeletonLine.Visible then
                        skeletonLine.Visible = false
                    end
                end
                esp.skeletonOn = true
            elseif esp.skeletonOn then
                for i = 1, #esp.skeletonLines do
                    esp.skeletonLines[i][1].Visible = false
                end
                esp.skeletonOn = false
            end

            if showTracer then
                local hideTracer = teamCheck and isPlayer
                    and teamFilter.isPlayerIgnored(target, teamCheckMode, ignoredTeams, localPlayer)
                if hideTracer then
                    if esp.tracerOn then
                        if esp.tracer then esp.tracer.Visible = false end
                        esp.tracerOn = false
                    end
                else
                    local tracerDrawing = ensureTracerDrawing(esp)
                    if tracerDrawing then
                        local tracerY
                        local tracerPosition = ESP_SETTINGS.TracerPosition
                        if tracerPosition == "Top" then
                            tracerY = 0
                        elseif tracerPosition == "Middle" then
                            tracerY = viewportSize.Y / 2
                        else
                            tracerY = viewportSize.Y
                        end
                        local fromX, fromY = viewportSize.X / 2, tracerY
                        local toX, toY = screenPoint.X, screenPoint.Y
                        if not esp.tracerOn then
                            tracerDrawing.Color = ESP_SETTINGS.TracerColor
                            tracerDrawing.Thickness = ESP_SETTINGS.TracerThickness
                            tracerDrawing.From = Vector2.new(fromX, fromY)
                            tracerDrawing.To = Vector2.new(toX, toY)
                            esp.tracerFX, esp.tracerFY = fromX, fromY
                            esp.tracerTX, esp.tracerTY = toX, toY
                            tracerDrawing.Visible = true
                            esp.tracerOn = true
                        elseif esp.tracerFX ~= fromX or esp.tracerFY ~= fromY
                            or esp.tracerTX ~= toX or esp.tracerTY ~= toY then
                            tracerDrawing.From = Vector2.new(fromX, fromY)
                            tracerDrawing.To = Vector2.new(toX, toY)
                            esp.tracerFX, esp.tracerFY = fromX, fromY
                            esp.tracerTX, esp.tracerTY = toX, toY
                        end
                    end
                end
            elseif esp.tracerOn then
                if esp.tracer then esp.tracer.Visible = false end
                esp.tracerOn = false
            end
            end
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer then
            createEsp(player)
        end
    end

    Players.PlayerAdded:Connect(function(player)
        if player ~= localPlayer and not cache[player] then
            createEsp(player)
        end
    end)

    Players.PlayerRemoving:Connect(function(player)
        removeEsp(player)
    end)

    --// Боты/НПС: модели в workspace с Humanoid, не привязанные к игрокам
    local function isNpcModel(model)
        if not model or not model:IsA("Model") then return false end
        if not bodyUtil.isLikelyCharacterModel(model) then return false end
        if model == localPlayer.Character or model == resolvePlayerCharacter(localPlayer) then return false end
        if Players:GetPlayerFromCharacter(model) then return false end
        -- Кастомные тела игроков не должны считаться ботами.
        if isCustomPlayerBody(model) then return false end
        return model:FindFirstChildOfClass("Humanoid") ~= nil
    end

    local function addNpcFromInstance(instance)
        if instance:IsA("Model") then
            if isNpcModel(instance) and not cache[instance] then
                createEsp(instance)
            end
        elseif instance:IsA("Humanoid") then
            local model = instance.Parent
            while model and model ~= workspace and not model:IsA("Model") do
                model = model.Parent
            end
            if model and model ~= workspace and isNpcModel(model) and not cache[model] then
                createEsp(model)
            end
        end
    end

    espScanGeneration = espScanGeneration + 1
    local initialScanGeneration = espScanGeneration
    scanCharacterModelsAsync(function(model)
        if initialScanGeneration == espScanGeneration then
            addNpcFromInstance(model)
        end
    end, function()
        return initialScanGeneration ~= espScanGeneration
    end)

    workspace.DescendantAdded:Connect(addNpcFromInstance)

    workspace.DescendantRemoving:Connect(function(instance)
        if instance:IsA("Model") then
            if cache[instance] then removeEsp(instance) end
        elseif instance:IsA("Humanoid") then
            local model = instance.Parent
            while model and model ~= workspace and not model:IsA("Model") do
                model = model.Parent
            end
            if model and cache[model] then removeEsp(model) end
        end
    end)

    --// Повторная проверка всех игроков/ботов при включении ESP/чамсов:
    --// подчищаем устаревшие цели, пересобираем кэши частей и кастомных тел,
    --// заново добавляем всех игроков и проходим workspace на NPC.
    local function refreshTargets()
        bodyUtil.resetCharacterPartCaches()
        bodyUtil.forceRefreshCustomBodies()
        for target, esp in pairs(cache) do
            if target:IsA("Player") then
                if target.Parent ~= Players or target == localPlayer then
                    removeEsp(target)
                else
                    esp.cachedCharacter = nil
                    esp.visCheckedAt = nil
                end
            elseif not target.Parent or not isNpcModel(target) then
                removeEsp(target)
            else
                esp.cachedCharacter = nil
                esp.visCheckedAt = nil
            end
        end
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer then
                if not cache[player] then
                    createEsp(player)
                end
                local character = resolvePlayerCharacter(player)
                if character then
                    getCachedCharacterParts(character)
                end
            end
        end
        espScanGeneration = espScanGeneration + 1
        local scanGeneration = espScanGeneration
        scanCharacterModelsAsync(function(model)
            if scanGeneration == espScanGeneration then
                addNpcFromInstance(model)
            end
        end, function()
            return scanGeneration ~= espScanGeneration
        end)
    end

    ESP_SETTINGS.RefreshTargets = refreshTargets
    -- Рисунки ESP обновляем 45 Гц, а если включены только чамсы — 10 Гц:
    -- цикл по целям с проекциями не крутится каждый кадр зря.
    local lastEspUpdateAt = 0
    RunService.RenderStepped:Connect(function()
        local now = os.clock()
        local showChams = ESP_SETTINGS.Chams
        local chamsActive = showChams and (ESP_SETTINGS.ChamsVisible or ESP_SETTINGS.ChamsHidden)
        local whActive = ESP_SETTINGS.Enabled and (ESP_SETTINGS.ShowName or ESP_SETTINGS.ShowBox
            or ESP_SETTINGS.ShowHealth or ESP_SETTINGS.ShowDistance or ESP_SETTINGS.ShowSkeletons
            or ESP_SETTINGS.ShowTracer or ESP_SETTINGS.InstanceESP)
        if not whActive and not chamsActive then
            if espWasEnabled or chamsWasEnabled then
                updateEsp(now)
            end
            return
        end
        local interval = whActive and ESP_DRAWINGS_INTERVAL or ESP_CHAMS_INTERVAL
        local elapsed = now - lastEspUpdateAt
        if elapsed < interval then
            return
        end
        -- Сохраняем фазу, чтобы на 60/120 Гц получалось именно ~45 обновлений/с,
        -- а не 30 из-за округления до целых кадров.
        lastEspUpdateAt = now - (elapsed % interval)
        updateEsp(now)
    end)
    return ESP_SETTINGS
end

local function initializeESP()
    if not wallhackESP then
        wallhackESP = createESPManager()
    end
    if wallhackESP then
        wallhackESP.TeamcheckMode = teamFilter.espState.mode
        wallhackESP.IgnoredTeams = teamFilter.espState.ignored
        wallhackESP.ChamsTeamCheckMode = teamFilter.chamsState.mode
        wallhackESP.ChamsIgnoredTeams = teamFilter.chamsState.ignored
    end
    return wallhackESP
end

local wallhackPanel = uiPanel(WallHackChannel, "WallHack")

wallhackPanel:Toggle("ВаллХак", false, function(state)
    if state then
        local esp = initializeESP()
        esp.Enabled = true
        if esp.RefreshTargets then
            esp.RefreshTargets()
        end
        DiscordLib:Notification("Читы", "WallHack - Активен", "Ок")
    else
        if wallhackESP then
            wallhackESP.Enabled = false
        end
        DiscordLib:Notification("Читы", "WallHack - На паузе", "Ок")
    end
end)

wallhackPanel:Toggle("Бокс", false, function(state)
    local esp = initializeESP()
    esp.ShowBox = state
end)

wallhackPanel:Toggle("Никнейм", false, function(state)
    local esp = initializeESP()
    esp.ShowName = state
end)

wallhackPanel:Toggle("Здоровье", false, function(state)
    local esp = initializeESP()
    esp.ShowHealth = state
end)

wallhackPanel:Toggle("Трасер", false, function(state)
    local esp = initializeESP()
    esp.ShowTracer = state
end)

wallhackPanel:Toggle("Дистанция", false, function(state)
    local esp = initializeESP()
    esp.ShowDistance = state
end)

wallhackPanel:Toggle("Игнорировать ботов", false, function(state)
    local esp = initializeESP()
    esp.IgnoreBots = state
end)

wallhackPanel:Toggle("Проверка команды", false, function(state)
    local esp = initializeESP()
    esp.Teamcheck = state
end)
teamFilter.setupUI(wallhackPanel, teamFilter.espState)

wallhackPanel:Toggle("Проверка стен", false, function(state)
    local esp = initializeESP()
    esp.WallCheck = state
end)

wallhackPanel:Toggle("Скелет", false, function(state)
    local esp = initializeESP()
    esp.ShowSkeletons = state
end)

wallhackPanel:Toggle("Обход №2: ESP объектами", false, function(state)
    local esp = initializeESP()
    esp.InstanceESP = state
end)

-- Чамсы: отдельный раздел, работает независимо от «ВаллХак».
local ChamsChannel = Cheats:Channel("Чамсы")
local chamsPanel = uiPanel(ChamsChannel, "Чамсы")

chamsPanel:Toggle("Чамсы", false, function(state)
    local esp = initializeESP()
    esp.Chams = state
    if state and esp.RefreshTargets then
        esp.RefreshTargets()
    end
    notify(state and "Чамсы - Активны" or "Чамсы - На паузе")
end)

chamsPanel:Toggle("Видимые", true, function(state)
    local esp = initializeESP()
    esp.ChamsVisible = state
end)

chamsPanel:Colorpicker("Цвет видимых", Color3.fromRGB(255, 0, 0), function(color)
    local esp = initializeESP()
    esp.ChamsVisibleColor = color
end)

chamsPanel:Toggle("Невидимые", false, function(state)
    local esp = initializeESP()
    esp.ChamsHidden = state
end)

chamsPanel:Colorpicker("Цвет невидимых", Color3.fromRGB(0, 170, 255), function(color)
    local esp = initializeESP()
    esp.ChamsHiddenColor = color
end)

chamsPanel:Slider("Прозрачность чамсов", 0, 100, 50, function(value)
    local esp = initializeESP()
    esp.ChamsTransparency = value / 100
end)

chamsPanel:Toggle("Проверка стен", false, function(state)
    local esp = initializeESP()
    esp.ChamsWallCheck = state
end)

chamsPanel:Toggle("Проверка команды", false, function(state)
    local esp = initializeESP()
    esp.ChamsTeamCheck = state
end)
teamFilter.setupUI(chamsPanel, teamFilter.chamsState)

chamsPanel:Toggle("Игнорировать ботов", false, function(state)
    local esp = initializeESP()
    esp.ChamsIgnoreBots = state
end)

-- AimBot
-- Обёртка в функцию: локальные переменные AimBot не должны расходовать общий
-- лимит регистров главного чанка Luau (200 локальных переменных на функцию).
local getBotCharacters = (function()
local AimBotChannel = Cheats:Channel("AimBot")
local aimbotMainPanel = uiPanel(AimBotChannel, "AimBot")
local aimbotChecksPanel = uiPanel(AimBotChannel, "Проверки")
local aimbotSettingsPanel = uiPanel(AimBotChannel, "Настройки наведения")

local aimbotEnabled = false
local aimbotActive = false
local aimbotHeld = false
local aimbotBindActive = false
local silentAimEnabled = false
local silentAimTarget = nil
local silentAimHooksInstalled = false
local silentAimOldIndex = nil
local silentAimOldNamecall = nil
local aimbotMode = "Toggle"
local aimbotPriority = "fov" -- "fov", "distance", "health"
local ignoreBots = false
local aimbotWallCheck = false
local aimbotKeepTarget = false
local fov = 120
local aimbotMaxDistance = 0 -- 0 = без ограничения дистанции
local aimbotLoop = nil
local aimbotFOVRing = nil
local aimbotFOVRingX = nil
local aimbotFOVRingY = nil
local aimbotFOVRingRadius = nil
local aimbotFOVRingColor = nil
local aimbotNextValidateAt = 0
local aimbotNextFovCheckAt = 0
local currentTarget = nil
local currentHighlight = nil
-- Проверку валидности/выхода из FOV и рейкаст стен не нужно делать каждый кадр.
local AIMBOT_VALIDATE_INTERVAL = 0.06
local AIMBOT_FOV_CHECK_INTERVAL = 0.06
local AIMBOT_WALL_CACHE_TTL = 0.15
local aimbotWallCache = setmetatable({}, { __mode = "k" })
local aimbotHeldCache = setmetatable({}, { __mode = "k" })
local aimbotLockedCamera = nil
local aimbotOriginalCameraType = nil
local aimbotLockOffset = nil
local aimbotRenderBound = false
local aimbotLateRenderBound = false
local AIMBOT_RENDER_BIND_NAME = "SpleIIIAimbotRender"
local AIMBOT_LATE_RENDER_BIND_NAME = "SpleIIIAimbotDirectLate"

local aimbotPlayers = game:GetService("Players")
local aimbotRunService = game:GetService("RunService")
local aimbotInputService = game:GetService("UserInputService")

local function getLocalAimCharacter()
    return resolvePlayerCharacter(aimbotPlayers.LocalPlayer)
end

local aimbotTeamCheck = false
teamFilter.aimbotState = { mode = "player", ignored = {} }
local aimbotSmoothing = 0.3
local aimbotPredictionFactor = 0
local aimbotLockPart = "Head"

-- Ищем mousemoverel у экзекутора: наведение реальным движением мыши
-- поворачивает не только камеру, но и персонажа/оружие/трейсеры игры.
local aimbotMouseMove = nil
if type(mousemoverel) == "function" then
    aimbotMouseMove = mousemoverel
elseif type(getgenv) == "function" then
    local ok, env = pcall(getgenv)
    if ok and type(env) == "table" and type(env.mousemoverel) == "function" then
        aimbotMouseMove = env.mousemoverel
    end
end

local aimbotMouseMode = aimbotMouseMove ~= nil
local aimbotMouseGain = 0.3 -- пикселей движения мыши на пиксель экрана, калибруется на лету
local AIMBOT_MAX_MOUSE_GAIN = 10
local aimbotMouseCalibrated = false
local aimbotAimMode = "camera" -- "camera" (центр экрана), "cursor" (свободный курсор), "direct" (камера напрямую), "weapon" (хук оружия/bodycam)
local aimbotForcedMode = "auto" -- "auto", "camera", "cursor", "direct", "weapon"
local aimbotLastAimError = nil
local aimbotLastMouseMove = nil
local aimbotLastTargetScreen = nil
local aimbotLastCursorPos = nil
local aimbotMouseMissFrames = 0
local aimbotCursorMissFrames = 0
local aimbotLastAppliedCameraCFrame = nil
local aimbotLastTargetScan = 0
local silentAimLastScan = 0
local silentAimLastValidate = 0
local ensureWeaponAimHooks
local weaponAimRuntime = {
    ready = false,
    firing = false,
    shotResolved = false,
    shotTarget = nil,
    lastAttempt = 0,
}
local aimbotLockedRoot = nil
local aimbotLockedHumanoid = nil
local aimbotOriginalAutoRotate = nil

local aimbotGetMouseLocation = aimbotInputService.GetMouseLocation

local function getAimCursorPosition()
    local ok, pos = pcall(aimbotGetMouseLocation, aimbotInputService)
    if ok and typeof(pos) == "Vector2" then
        return pos
    end
    return nil
end

local function resetAimTracking()
    aimbotLastAimError = nil
    aimbotLastMouseMove = nil
    aimbotLastTargetScreen = nil
    aimbotLastCursorPos = nil
    aimbotMouseMissFrames = 0
    aimbotCursorMissFrames = 0
    aimbotLastAppliedCameraCFrame = nil
    aimbotNextValidateAt = 0
    aimbotNextFovCheckAt = 0
end

-- Экранная ошибка «куда надо двигать мышь». Если цель позади камеры,
-- переводим углы в экранные пиксели, чтобы не терять цель и не дёргать камеру.
local function getAimScreenError(camera, targetPosition, reference)
    local screenPoint = camera:WorldToViewportPoint(targetPosition)
    if screenPoint.Z > 0 then
        return Vector2.new(screenPoint.X - reference.X, screenPoint.Y - reference.Y)
    end
    local rel = camera.CFrame:PointToObjectSpace(targetPosition)
    local yaw = math.atan2(rel.X, -rel.Z)
    local flat = math.sqrt(rel.X * rel.X + rel.Z * rel.Z)
    local pitch = math.atan2(rel.Y, flat)
    local viewport = camera.ViewportSize
    local focal = (viewport.Y * 0.5) / math.tan(math.rad(camera.FieldOfView) * 0.5)
    return Vector2.new(yaw * focal, -pitch * focal)
end

local function applyAimModeOverride()
    if aimbotForcedMode == "auto" then
        -- Если в игре есть оружейная система с bodycam-камерой (RocoreRuntime),
        -- автоматически выбираем наводку через хук оружия.
        if ensureWeaponAimHooks and ensureWeaponAimHooks() then
            aimbotAimMode = "weapon"
        else
            aimbotAimMode = "camera"
        end
    else
        aimbotAimMode = aimbotForcedMode
        if aimbotAimMode == "weapon" and not (ensureWeaponAimHooks and ensureWeaponAimHooks()) then
            aimbotAimMode = "camera"
        end
    end
end

local function getTargetCharacter(target)
    if not target then return nil end
    if target:IsA("Player") then
        return resolvePlayerCharacter(target)
    elseif target:IsA("Model") then
        return target
    end
    return nil
end

local aimbotBotCache = {}
local aimbotBotCacheReady = false
local aimbotBotList = {}
local aimbotBotListDirty = true
local aimbotBotInfo = {}
local botScanGeneration = 0

local function computeIsHeldByPlayerCharacter(model)
    for _, pl in ipairs(aimbotPlayers:GetPlayers()) do
        local char = pl.Character
        if char and (model == char or model:IsDescendantOf(char)) then
            return true
        end
    end
    local ancestor = model.Parent
    local depth = 0
    while ancestor and ancestor ~= workspace and depth < 8 do
        if isCustomPlayerBody(ancestor) then return true end
        ancestor = ancestor.Parent
        depth = depth + 1
    end
    return false
end

local function isHeldByPlayerCharacter(model)
    if not model then return false end
    local now = os.clock()
    local cached = aimbotHeldCache[model]
    if cached and now - cached.time < 0.5 then
        return cached.value
    end
    local value = computeIsHeldByPlayerCharacter(model)
    aimbotHeldCache[model] = { value = value, time = now }
    return value
end

local function isBotCharacterModel(model)
    if not model or not model:IsA("Model") then return false end
    -- Быстрый отсев: у бота Humanoid должен быть прямым потомком модели.
    -- Без этой проверки на каждый новый Model в workspace считались бы
    -- GetChildren/GetExtentsSize и прочие тяжёлые проверки.
    if not model:FindFirstChildOfClass("Humanoid") then return false end
    -- isLikelyCharacterModel уже отсекает оружейные модели (isWeaponLikeModel).
    if not bodyUtil.isLikelyCharacterModel(model) then return false end
    if isHeldByPlayerCharacter(model) then return false end
    local localPlayer = aimbotPlayers.LocalPlayer
    if model == localPlayer.Character or model == resolvePlayerCharacter(localPlayer) then return false end
    if aimbotPlayers:GetPlayerFromCharacter(model) then return false end
    -- Кастомные тела игроков не считаем ботами.
    if isCustomPlayerBody(model) then return false end
    return getCharacterHumanoid(model) ~= nil
end

local function registerBotFromInstance(instance)
    if instance:IsA("Model") then
        if not aimbotBotCache[instance] and isBotCharacterModel(instance) then
            aimbotBotCache[instance] = true
            aimbotBotListDirty = true
        end
    elseif instance:IsA("Humanoid") then
        local model = instance.Parent
        while model and model ~= workspace and not model:IsA("Model") do
            model = model.Parent
        end
        if model and model ~= workspace and not aimbotBotCache[model] and isBotCharacterModel(model) then
            aimbotBotCache[model] = true
            aimbotBotListDirty = true
        end
    end
end

local function scheduleBotRescan()
    botScanGeneration = botScanGeneration + 1
    local generation = botScanGeneration
    scanCharacterModelsAsync(function(model)
        if generation == botScanGeneration then
            registerBotFromInstance(model)
        end
    end, function()
        return generation ~= botScanGeneration
    end)
end

local function ensureBotCache()
    if aimbotBotCacheReady then return end
    aimbotBotCacheReady = true
    workspace.DescendantAdded:Connect(registerBotFromInstance)
    workspace.DescendantRemoving:Connect(function(instance)
        if instance:IsA("Model") then
            if aimbotBotCache[instance] then
                aimbotBotCache[instance] = nil
                aimbotBotInfo[instance] = nil
                aimbotBotListDirty = true
            end
        elseif instance:IsA("Humanoid") then
            local model = instance.Parent
            while model and model ~= workspace and not model:IsA("Model") do
                model = model.Parent
            end
            if model and aimbotBotCache[model] then
                aimbotBotCache[model] = nil
                aimbotBotInfo[model] = nil
                aimbotBotListDirty = true
            end
        end
    end)
    scheduleBotRescan()
end

local function getBotCharacters()
    ensureBotCache()
    if aimbotBotListDirty then
        local list = {}
        for model in pairs(aimbotBotCache) do
            if model.Parent then
                list[#list + 1] = model
            else
                aimbotBotCache[model] = nil
                aimbotBotInfo[model] = nil
            end
        end
        aimbotBotList = list
        aimbotBotListDirty = false
    end
    return aimbotBotList
end

--// Принудительный пересбор списка ботов: очищаем кэш и заново обходим workspace.
--// Вызывается при включении аимбота/триггера и смене их проверок.
bodyUtil.rescanBotCache = function()
    aimbotBotCache = {}
    aimbotBotInfo = {}
    aimbotBotList = {}
    aimbotBotListDirty = true
    aimbotLastTargetScan = 0
    silentAimLastScan = 0
    local wasReady = aimbotBotCacheReady
    ensureBotCache()
    if wasReady then
        scheduleBotRescan()
    end
end

local aimbotWallParams = RaycastParams.new()
aimbotWallParams.FilterType = Enum.RaycastFilterType.Exclude
aimbotWallParams.IgnoreWater = true
local aimbotWallFilter = {nil, nil}

local function isTargetBehindWall(targetCharacter, localCharacter)
    if not targetCharacter then return false end
    local now = os.clock()
    local cached = aimbotWallCache[targetCharacter]
    if cached and now - cached.time < AIMBOT_WALL_CACHE_TTL then
        return cached.blocked
    end
    localCharacter = localCharacter or getLocalAimCharacter()
    if not localCharacter then
        return false
    end
    local originPart = getCharacterHead(localCharacter) or getCharacterRoot(localCharacter)
    local targetPart = getCharacterHead(targetCharacter) or getCharacterRoot(targetCharacter)
    if not originPart or not targetPart then return false end

    aimbotWallFilter[1] = localCharacter
    aimbotWallFilter[2] = targetCharacter
    aimbotWallParams.FilterDescendantsInstances = aimbotWallFilter

    local result = workspace:Raycast(originPart.Position, targetPart.Position - originPart.Position, aimbotWallParams)
    local blocked = result ~= nil
    aimbotWallCache[targetCharacter] = { blocked = blocked, time = now }
    return blocked
end

local function isValidTarget(target)
    if not target then return false end
    if target:IsA("Player") then
        if not target.Parent then return false end
        if target == aimbotPlayers.LocalPlayer then return false end
        if aimbotTeamCheck and teamFilter.isPlayerIgnored(target,
            teamFilter.aimbotState.mode, teamFilter.aimbotState.ignored,
            aimbotPlayers.LocalPlayer) then return false end
    elseif target:IsA("Model") then
        if not target.Parent then return false end
        if isWeaponLikeModel(target) or isHeldByPlayerCharacter(target) then return false end
        if aimbotPlayers:GetPlayerFromCharacter(target) then return false end
        if ignoreBots and not isCustomPlayerBody(target) then return false end
    else
        return false
    end
    local character = getTargetCharacter(target)
    if not character or not character.Parent then return false end
    local head = getCharacterHead(character)
    local root = getCharacterRoot(character)
    if not (head and root) then return false end
    local humanoid = getCharacterHumanoid(character)
    if humanoid and humanoid.Health <= 0 then return false end
    if aimbotMaxDistance > 0 then
        local localRoot = getCharacterRoot(getLocalAimCharacter())
        if localRoot and (head.Position - localRoot.Position).Magnitude > aimbotMaxDistance then
            return false
        end
    end
    if aimbotWallCheck and isTargetBehindWall(character) then return false end
    return true
end

local AIMBOT_CURSOR_MODE = "cursor"

-- Точка, относительно которой считается FOV и приоритет "FOV".
-- В режиме курсора это сам курсор, в остальных режимах — центр экрана (прицел).
local function getAimFovReference(camera)
    local center = camera.ViewportSize / 2
    if aimbotAimMode == AIMBOT_CURSOR_MODE then
        return getAimCursorPosition() or center
    end
    return center
end

local function getTargetViewportPosition(camera, target)
    local character = getTargetCharacter(target)
    if not character then return nil end
    local head = getCharacterHead(character)
    if not head then return nil end
    local screenPoint, onScreen = camera:WorldToViewportPoint(head.Position)
    if not onScreen then return nil end
    return Vector2.new(screenPoint.X, screenPoint.Y)
end

local function getAimTargetScore(target, camera, priority)
    local character = getTargetCharacter(target)
    if not character then return math.huge end
    local head = getCharacterHead(character)
    if not head then return math.huge end
    if priority == "distance" then
        local localCharacter = getLocalAimCharacter()
        local localRoot = getCharacterRoot(localCharacter)
        local playerPosition = localRoot and localRoot.Position or camera.CFrame.Position
        return (head.Position - playerPosition).Magnitude
    elseif priority == "health" then
        local humanoid = getCharacterHumanoid(character)
        return humanoid and humanoid.Health or math.huge
    end
    local screenPos = getTargetViewportPosition(camera, target)
    if not screenPos then return math.huge end
    local reference = getAimFovReference(camera)
    local dx, dy = screenPos.X - reference.X, screenPos.Y - reference.Y
    return math.sqrt(dx * dx + dy * dy)
end

local function isTargetInFov(target, camera)
    local screenPos = getTargetViewportPosition(camera, target)
    if not screenPos then return false end
    local reference = getAimFovReference(camera)
    local dx, dy = screenPos.X - reference.X, screenPos.Y - reference.Y
    return (dx * dx + dy * dy) <= (fov * fov)
end

local function getClosest(cframe)
    local localPlayer = aimbotPlayers.LocalPlayer
    local camera = workspace.CurrentCamera
    local localCharacter = getLocalAimCharacter()
    local localRoot = getCharacterRoot(localCharacter)
    -- Для приоритета «Дистанция» считаем расстояние именно от персонажа игрока, а не от камеры.
    local playerPosition = localRoot and localRoot.Position or camera.CFrame.Position
    local ray = Ray.new(cframe.Position, cframe.LookVector).Unit
    local bestTarget = nil
    local bestScore = math.huge
    local bestRayDistance = math.huge
    local fovReference = getAimFovReference(camera)

    local scanNow = os.clock()
    local function consider(target, character, cachedHead, cachedHumanoid, cachedRoot, skipWeaponCheck)
        if not character then return end
        if not skipWeaponCheck and isWeaponLikeModel(character) then return end
        local head = cachedHead or getCharacterHead(character)
        local humanoid = cachedHumanoid or getCharacterHumanoid(character)
        local root = cachedRoot or getCharacterRoot(character)
        if not (head and root) then return end
        -- Мёртвые цели всегда пропускаем, чтобы сразу взять следующего живого.
        if humanoid and humanoid.Health <= 0 then return end
        -- Ограничение максимальной дистанции от персонажа игрока (0 = без лимита).
        if aimbotMaxDistance > 0 and (head.Position - playerPosition).Magnitude > aimbotMaxDistance then return end
        -- Если включена проверка стен — не берём цели, закрытые препятствием.
        local screenPoint, onScreen = camera:WorldToViewportPoint(head.Position)
        if not onScreen then return end
        local screenX, screenY = screenPoint.X, screenPoint.Y
        local dx, dy = screenX - fovReference.X, screenY - fovReference.Y
        local distanceFromCenter = math.sqrt(dx * dx + dy * dy)
        if distanceFromCenter > fov then return end

        -- Проверяем стену только для целей, которые уже прошли FOV/дистанцию.
        if aimbotWallCheck and isTargetBehindWall(character, localCharacter) then return end

        local rayDistance = (head.Position - ray:ClosestPoint(head.Position)).Magnitude
        local score
        if aimbotPriority == "distance" then
            score = (head.Position - playerPosition).Magnitude
        elseif aimbotPriority == "health" then
            score = humanoid and humanoid.Health or math.huge
        else
            score = distanceFromCenter
        end

        if score < bestScore or (score == bestScore and rayDistance < bestRayDistance) then
            bestScore = score
            bestRayDistance = rayDistance
            bestTarget = target
        end
    end

    for _, player in pairs(aimbotPlayers:GetPlayers()) do
        if player ~= localPlayer and (not aimbotTeamCheck
            or not teamFilter.isPlayerIgnored(player, teamFilter.aimbotState.mode,
                teamFilter.aimbotState.ignored, localPlayer)) then
            consider(player, getTargetCharacter(player))
        end
    end

    if not ignoreBots then
        for _, model in ipairs(getBotCharacters()) do
            if not isCustomPlayerBody(model) then
                local info = aimbotBotInfo[model]
                if not info then
                    info = {}
                    aimbotBotInfo[model] = info
                end
                local validParts = info.head and info.head.Parent
                    and info.humanoid and info.humanoid.Parent
                    and info.root and info.root.Parent
                if not validParts then
                    -- Не перепроверяем «пустых» ботов 20 раз в секунду:
                    -- повторная попытка не чаще раза в секунду.
                    if not info.retryAt or scanNow >= info.retryAt then
                        info.retryAt = scanNow + 1
                        info.head = getCharacterHead(model)
                        info.humanoid = getCharacterHumanoid(model)
                        info.root = getCharacterRoot(model)
                        validParts = info.head and info.head.Parent
                            and info.humanoid and info.humanoid.Parent
                            and info.root and info.root.Parent
                        if validParts then
                            info.retryAt = nil
                        end
                    end
                end
                if validParts then
                    -- Боты уже прошли isWeaponLikeModel при регистрации в кэше.
                    consider(model, model, info.head, info.humanoid, info.root, true)
                end
            end
        end
    end

    return bestTarget, bestScore
end


--// Оружейный Silent Aim для игр с bodycam/внутренней оружейной системой (RocoreRuntime).
-- В отличие от обычного Silent Aim, здесь не двигается камера и не меняется персонаж:
-- перехватывается muzzleCFrame оружейной системы, и пуля летит в предсказанную точку
-- цели с учётом скорости пули, гравитации и скорости движения цели.
ensureWeaponAimHooks = function()
    local rt = weaponAimRuntime
    if rt.ready then return true end
    local now = os.clock()
    if rt.lastAttempt > 0 and now - rt.lastAttempt < 2 then return false end
    rt.lastAttempt = now

    local okRS, replicatedStorage = pcall(function()
        return game:GetService("ReplicatedStorage")
    end)
    if not okRS or not replicatedStorage then return false end
    local runtime = replicatedStorage:FindFirstChild("RocoreRuntime")
    local systems = runtime and runtime:FindFirstChild("Systems")
    local weaponSystem = systems and systems:FindFirstChild("WeaponSystem")
    if not weaponSystem then return false end

    local function getModule(name)
        local module = weaponSystem:FindFirstChild(name)
        if not module then return nil end
        local ok, result = pcall(require, module)
        if ok and result ~= nil then
            return result
        end
        return nil
    end

    local control = getModule("WeaponControlServiceClient")
    local ballistics = getModule("Ballistics")
    if type(control) ~= "table" or type(ballistics) ~= "table" then return false end
    if type(control.muzzleCFrame) ~= "function" or type(control.fire) ~= "function" then return false end
    local view = getModule("ViewmodelServiceClient")
    local weaponConfig = getModule("WeaponConfig")

    local function isActive()
        if silentAimEnabled then return true end
        return aimbotActive and aimbotAimMode == "weapon"
    end

    local function getWeaponAimTarget()
        local camera = workspace.CurrentCamera
        if not camera then return nil end
        if aimbotActive and aimbotAimMode == "weapon"
            and currentTarget and isValidTarget(currentTarget)
            and (aimbotKeepTarget or isTargetInFov(currentTarget, camera)) then
            return currentTarget
        end
        local target = getClosest(camera.CFrame)
        if not target then return nil end
        if not isValidTarget(target) or not isTargetInFov(target, camera) then return nil end
        return target
    end

    local function getWeaponAimPart(target)
        local character = getTargetCharacter(target)
        if not character then return nil end
        return getCharacterHead(character) or getCharacterRoot(character)
    end

    local function applyWeaponPrediction(session, shotPart, aimPoint, muzzlePosition)
        if type(aimPoint) ~= "Vector3" or type(muzzlePosition) ~= "Vector3" then return aimPoint end
        if type(weaponConfig) ~= "table" or type(session) ~= "table" then return aimPoint end
        local profile = session.profile
        if type(profile) ~= "table" or type(profile.muzzleVelocity) ~= "number" then return aimPoint end
        local studsPerMetre = tonumber(weaponConfig.studsPerMetre) or 1
        local speed = profile.muzzleVelocity * studsPerMetre
        if speed <= 0 then return aimPoint end
        local travel = math.clamp((aimPoint - muzzlePosition).Magnitude / math.max(speed, 1), 0, 1)
        local velocity = shotPart.AssemblyLinearVelocity or Vector3.zero
        local gravity = Vector3.zero
        pcall(function()
            if type(weaponConfig.gravity) == "function" then
                gravity = weaponConfig.gravity() or Vector3.zero
            end
        end)
        return aimPoint + velocity * travel - gravity * (0.5 * travel * travel)
    end

    local originalMuzzle = control.muzzleCFrame
    control.muzzleCFrame = function(session, ...)
        local cf = originalMuzzle(session, ...)
        if not isActive() or not rt.firing or type(cf) ~= "CFrame" then return cf end
        if not rt.shotResolved then
            rt.shotResolved = true
            rt.shotTarget = getWeaponAimTarget()
        end
        local target = rt.shotTarget
        if target then
            local shotPart = getWeaponAimPart(target)
            if shotPart and shotPart.Parent then
                local aimPoint = shotPart.Position
                pcall(function()
                    aimPoint = applyWeaponPrediction(session, shotPart, aimPoint, cf.Position)
                end)
                local direction = aimPoint - cf.Position
                if direction.Magnitude > 0.001 then
                    return CFrame.lookAt(cf.Position, cf.Position + direction.Unit)
                end
            end
        end
        return cf
    end

    local originalFire = control.fire
    control.fire = function(self, ...)
        local wasFiring, wasResolved, previousTarget = rt.firing, rt.shotResolved, rt.shotTarget
        rt.firing = true
        rt.shotResolved = false
        rt.shotTarget = nil
        local results = table.pack(pcall(originalFire, self, ...))
        rt.firing, rt.shotResolved, rt.shotTarget = wasFiring, wasResolved, previousTarget
        if not results[1] then error(results[2], 0) end
        return table.unpack(results, 2, results.n)
    end

    if type(ballistics.spread) == "function" then
        local originalSpread = ballistics.spread
        ballistics.spread = function(cf, angle, random, ...)
            local result = originalSpread(cf, angle, random, ...)
            if isActive() and rt.firing and type(cf) == "CFrame" then
                return cf.LookVector
            end
            return result
        end
    end

    if type(view) == "table" and type(view.kick) == "function" then
        local originalKick = view.kick
        view.kick = function(...)
            if isActive() then return end
            return originalKick(...)
        end
    end

    rt.ready = true
    return true
end

--// Silent Aim: не двигаем камеру, а подменяем точку попадания / направление
-- выстрела на голову выбранной цели. Работает в играх, которые используют
-- Mouse.Hit/Mouse.Target или шлют направление/CFrame через aim-remote.
local function getSilentAimTarget()
    if not silentAimEnabled then return nil end
    local camera = workspace.CurrentCamera
    if not camera then return nil end
    local now = os.clock()
    -- Валидируем цель не чаще 20 раз в секунду: игрушка может читать
    -- Mouse.Hit/Target много раз за кадр.
    if silentAimTarget and now - silentAimLastValidate >= 0.05 then
        silentAimLastValidate = now
        if not isValidTarget(silentAimTarget) or not isTargetInFov(silentAimTarget, camera) then
            silentAimTarget = nil
        end
    end
    if now - silentAimLastScan >= 0.1 then
        silentAimLastScan = now
        local bestTarget, bestScore = getClosest(camera.CFrame)
        if not silentAimTarget then
            silentAimTarget = bestTarget
        elseif bestTarget and bestTarget ~= silentAimTarget then
            local currentScore = getAimTargetScore(silentAimTarget, camera, aimbotPriority)
            if currentScore == math.huge or bestScore < currentScore * 0.85 then
                silentAimTarget = bestTarget
            end
        end
    end
    return silentAimTarget
end

local function getSilentAimHead()
    local target = getSilentAimTarget()
    if not target then return nil, nil end
    local character = getTargetCharacter(target)
    return getCharacterHead(character), character
end

local silentAimRemoteCache = setmetatable({}, { __mode = "k" })

local function isSilentAimRemote(instance)
    if not instance then return false end
    local cached = silentAimRemoteCache[instance]
    if cached ~= nil then return cached end
    local result = false
    if instance.Name then
        if instance:IsA("RemoteEvent")
            or instance:IsA("RemoteFunction")
            or instance:IsA("BindableEvent")
            or instance:IsA("UnreliableRemoteEvent") then
            local name = string.lower(instance.Name)
            local patterns = {"aim", "shoot", "shot", "fire", "attack", "bullet", "projectile", "weapon", "gun", "hit", "damage", "combat", "mouse", "ray"}
            for _, pattern in ipairs(patterns) do
                if name:find(pattern, 1, true) then
                    result = true
                    break
                end
            end
        end
    end
    silentAimRemoteCache[instance] = result
    return result
end

local function rewriteSilentAimArg(arg, targetHead)
    local camera = workspace.CurrentCamera
    if not camera or not targetHead then return nil end
    local cameraCFrame = camera.CFrame
    local cameraPosition = cameraCFrame.Position
    local lookVector = cameraCFrame.LookVector
    local argType = typeof(arg)

    if argType == "Vector3" then
        local magnitude = arg.Magnitude
        -- Меняем только единичные векторы направления, похожие на взгляд камеры.
        -- Координаты, скорости и импульсы не трогаем, чтобы не ломать движение.
        if magnitude > 0.5 and magnitude < 1.5 and arg:Dot(lookVector) > 0.5 then
            local direction = targetHead.Position - cameraPosition
            if direction.Magnitude > 0.01 then
                return direction.Unit
            end
        end
    elseif argType == "CFrame" then
        -- Переписываем только «камерные» CFrame рядом с игроком.
        local offset = (arg.Position - cameraPosition).Magnitude
        if offset < 12 and arg.LookVector:Dot(lookVector) > 0.3 then
            local direction = targetHead.Position - arg.Position
            if direction.Magnitude > 0.01 then
                return CFrame.lookAt(arg.Position, arg.Position + direction.Unit)
            end
        end
    end
    return nil
end

local function installSilentAimHooks()
    if silentAimHooksInstalled then return true end
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false
    end

    local mouse = aimbotPlayers.LocalPlayer:GetMouse()
    local oldIndex
    local oldNamecall
    local unpackArgs = table.unpack or unpack

    -- Луч от камеры точно в голову выбранной цели (для Mouse.UnitRay и
    -- Camera:ScreenPointToRay/ViewportPointToRay, которыми пользуются шутеры).
    local function silentAimRay()
        local head = getSilentAimHead()
        if not head then return nil end
        local camera = workspace.CurrentCamera
        if not camera then return nil end
        local origin = camera.CFrame.Position
        local direction = head.Position - origin
        if direction.Magnitude < 0.01 then return nil end
        return Ray.new(origin, direction.Unit * 1000)
    end

    local indexOk = pcall(function()
        oldIndex = hookmetamethod(game, "__index", function(self, key)
            if silentAimEnabled and self == mouse then
                if key == "Hit" then
                    local head = getSilentAimHead()
                    if head then return CFrame.new(head.Position) end
                elseif key == "Target" then
                    local head = getSilentAimHead()
                    if head then return head end
                elseif key == "UnitRay" then
                    local ray = silentAimRay()
                    if ray then return ray end
                end
            end
            return oldIndex(self, key)
        end)
    end)

    local namecallOk = pcall(function()
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            if silentAimEnabled then
                local method = getnamecallmethod()
                -- Сначала отсекаем по имени метода: не читаем workspace.CurrentCamera
                -- и не проверяем ремоуты для каждого вызова в игре.
                if method == "FireServer" or method == "InvokeServer"
                    or method == "Fire" or method == "Invoke" then
                    if isSilentAimRemote(self) then
                        local targetHead = getSilentAimHead()
                        if targetHead then
                            -- table.pack сохраняет nil-аргументы и их количество.
                            local args = table.pack and table.pack(...) or {n = select("#", ...), ...}
                            local changed = false
                            for i = 1, args.n do
                                local replacement = rewriteSilentAimArg(args[i], targetHead)
                                if replacement ~= nil then
                                    args[i] = replacement
                                    changed = true
                                end
                            end
                            if changed then
                                return oldNamecall(self, unpackArgs(args, 1, args.n))
                            end
                        end
                    end
                elseif method == "ScreenPointToRay" or method == "ViewportPointToRay" then
                    local camera = workspace.CurrentCamera
                    if camera and self == camera then
                        local ray = silentAimRay()
                        if ray then return ray end
                    end
                end
            end
            return oldNamecall(self, ...)
        end)
    end)

    if not indexOk and not namecallOk then return false end
    silentAimHooksInstalled = true
    silentAimOldIndex = indexOk and oldIndex or nil
    silentAimOldNamecall = namecallOk and oldNamecall or nil
    return true
end

-- Хуки __index/__namecall глобально замедляют ВСЕ обращения к инстансам в игре,
-- поэтому держим их только пока Silent Aim реально включён и снимаем при выключении.
local function uninstallSilentAimHooks()
    if not silentAimHooksInstalled then return end
    silentAimHooksInstalled = false
    local oldIndex, oldNamecall = silentAimOldIndex, silentAimOldNamecall
    silentAimOldIndex, silentAimOldNamecall = nil, nil
    if type(hookmetamethod) == "function" then
        if oldIndex then
            pcall(function()
                hookmetamethod(game, "__index", oldIndex)
            end)
        end
        if oldNamecall then
            pcall(function()
                hookmetamethod(game, "__namecall", oldNamecall)
            end)
        end
    end
end

local function removeHighlight()
    if currentHighlight then
        pcall(function()
            currentHighlight.Adornee = nil
        end)
    end
end

local function destroyHighlight()
    if currentHighlight then
        pcall(function()
            currentHighlight:Destroy()
        end)
        currentHighlight = nil
    end
end

-- Переиспользуем один Highlight вместо Destroy/Instance.new при каждой смене
-- цели: частая пересоздание Highlight вызывало микрофризы.
local function highlightTarget(target)
    local character = getTargetCharacter(target)
    if not character then
        removeHighlight()
        return
    end
    local highlight = currentHighlight
    if not highlight or not highlight.Parent then
        highlight = Instance.new("Highlight")
        highlight.FillColor = Color3.fromRGB(255, 128, 128)
        highlight.OutlineColor = Color3.fromRGB(255, 0, 0)
        highlight.Parent = workspace
        currentHighlight = highlight
    end
    if highlight.Adornee ~= character then
        highlight.Adornee = character
    end
end

local AIMBOT_RING_IDLE_COLOR = Color3.fromRGB(255, 128, 128)
local AIMBOT_RING_ACTIVE_COLOR = Color3.fromRGB(0, 255, 0)

local function setAimbotRingColor(color)
    if aimbotFOVRing and aimbotFOVRingColor ~= color then
        aimbotFOVRingColor = color
        aimbotFOVRing.Color = color
    end
end

local function updateAimbotRingTransform(x, y, radius)
    if not aimbotFOVRing then return end
    if aimbotFOVRingX ~= x or aimbotFOVRingY ~= y then
        aimbotFOVRingX, aimbotFOVRingY = x, y
        aimbotFOVRing.Position = Vector2.new(x, y)
    end
    if aimbotFOVRingRadius ~= radius then
        aimbotFOVRingRadius = radius
        aimbotFOVRing.Radius = radius
    end
end

local function clearTarget()
    removeHighlight()
    currentTarget = nil
    resetAimTracking()
    setAimbotRingColor(AIMBOT_RING_IDLE_COLOR)
end

local function predictPosition(target)
    local character = getTargetCharacter(target)
    local root = getCharacterRoot(character)
    local head = getCharacterHead(character)
    if root and head then
        local velocity = root.Velocity
        return head.Position + (velocity * aimbotPredictionFactor)
    end
    return nil
end

local function unlockCharacter()
    if aimbotLockedHumanoid then
        pcall(function()
            aimbotLockedHumanoid.AutoRotate = aimbotOriginalAutoRotate ~= false
        end)
    end
    aimbotLockedRoot = nil
    aimbotLockedHumanoid = nil
    aimbotOriginalAutoRotate = nil
end

-- Поворачиваем персонажа (HumanoidRootPart) в сторону цели только по горизонтали
-- (yaw). Наклон root по pitch нельзя: в bodycam/физических играх это опрокидывает
-- персонажа, и его уносит физикой/контроллером. Для bodycam-режима direct рут
-- вообще не трогаем — см. updateDirectAimbotLate.
local function alignCharacter(targetPosition)
    local character = getLocalAimCharacter()
    local root = getCharacterRoot(character)
    local humanoid = getCharacterHumanoid(character)
    if not root then
        unlockCharacter()
        return
    end
    if humanoid then
        if aimbotLockedRoot ~= root or aimbotLockedHumanoid ~= humanoid then
            unlockCharacter()
            aimbotLockedRoot = root
            aimbotLockedHumanoid = humanoid
            aimbotOriginalAutoRotate = humanoid.AutoRotate
        end
        if humanoid.AutoRotate then
            humanoid.AutoRotate = false
        end
    else
        aimbotLockedRoot = root
        aimbotLockedHumanoid = nil
    end
    local lookTarget = Vector3.new(targetPosition.X, root.Position.Y, targetPosition.Z)
    if (lookTarget - root.Position).Magnitude > 0.05 then
        local targetCFrame = CFrame.lookAt(root.Position, lookTarget)
        root.CFrame = root.CFrame:Lerp(targetCFrame, math.clamp(aimbotSmoothing, 0.05, 1))
    end
end

local function restoreCamera()
    if aimbotLockedCamera then
        local lockedCamera = aimbotLockedCamera
        local originalType = aimbotOriginalCameraType
        aimbotLockedCamera = nil
        aimbotOriginalCameraType = nil
        aimbotLockOffset = nil
        pcall(function()
            lockedCamera.CameraType = originalType or Enum.CameraType.Custom
        end)
    end
end

local function lockCamera(camera)
    if aimbotLockedCamera ~= camera then
        restoreCamera()
        aimbotLockedCamera = camera
        aimbotOriginalCameraType = camera.CameraType
        local localCharacter = getLocalAimCharacter()
        local root = getCharacterRoot(localCharacter)
        if root then
            -- Храним смещение камеры в локальных координатах персонажа,
            -- чтобы в bodycam-режиме камера поворачивалась вместе с телом.
            aimbotLockOffset = root.CFrame:PointToObjectSpace(camera.CFrame.Position)
        else
            aimbotLockOffset = nil
        end
    end
    if camera.CameraType ~= Enum.CameraType.Scriptable then
        camera.CameraType = Enum.CameraType.Scriptable
    end
end

-- Резервный режим (если mousemoverel недоступен): разворачиваем камеру напрямую.
local function aimCameraAt(camera, targetPosition)
    lockCamera(camera)

    local cameraPosition = camera.CFrame.Position
    local localCharacter = getLocalAimCharacter()
    local root = getCharacterRoot(localCharacter)
    if root and aimbotLockOffset then
        cameraPosition = root.CFrame:PointToWorldSpace(aimbotLockOffset)
    end

    if (targetPosition - cameraPosition).Magnitude > 0.01 then
        local targetCFrame = CFrame.lookAt(cameraPosition, targetPosition)
        camera.CFrame = camera.CFrame:Lerp(targetCFrame, math.clamp(aimbotSmoothing, 0.05, 1))
    end
end

-- Универсальное наведение:
--  * "camera" — крутим камеру мышью, чтобы голова цели была в центре экрана (как раньше);
--  * "cursor" — для игр без прицела со свободным курсором: двигаем сам курсор к голове;
--  * "direct" — если мышь вообще не влияет на камеру/курсор, крутим камеру напрямую через CFrame.
-- Режим определяется автоматически по отклику камеры и курсора на движение мыши.
local function updateMouseAim(camera, targetPosition)
    if not aimbotMouseMove then return end
    if aimbotAimMode == "direct" then return end

    local viewport = camera.ViewportSize
    local center = viewport / 2
    local cursorPosition = getAimCursorPosition() or center
    local reference = aimbotAimMode == "cursor" and cursorPosition or center
    local errorVector = getAimScreenError(camera, targetPosition, reference)
    local errorMagnitude = math.sqrt(errorVector.X * errorVector.X + errorVector.Y * errorVector.Y)

    if errorMagnitude < 0.5 then
        aimbotLastAimError = nil
        aimbotLastMouseMove = nil
        aimbotLastCursorPos = cursorPosition
        return
    end

    local switchedMode = false
    -- Оцениваем отклик камеры/курсора на прошлое движение мыши.
    if aimbotLastAimError and aimbotLastMouseMove then
        local moved = aimbotLastMouseMove
        local movedMag2 = moved.X * moved.X + moved.Y * moved.Y
        if movedMag2 > 0.25 then
            local errorChange = aimbotLastAimError - errorVector
            local cameraResponse = (errorChange.X * moved.X + errorChange.Y * moved.Y) / movedMag2
            local cursorResponse = 0
            if aimbotLastCursorPos then
                local cursorDelta = cursorPosition - aimbotLastCursorPos
                cursorResponse = (cursorDelta.X * moved.X + cursorDelta.Y * moved.Y) / movedMag2
            end

            if aimbotForcedMode == "auto" then
                if aimbotAimMode == "camera" then
                    if cameraResponse > 0.05 then
                        aimbotMouseMissFrames = 0
                    elseif cursorResponse > 0.4 then
                        -- Мышь двигает свободный курсор, а не камеру.
                        aimbotAimMode = "cursor"
                        aimbotMouseGain = 1
                        aimbotMouseCalibrated = true
                        resetAimTracking()
                        switchedMode = true
                    elseif math.abs(errorChange.X) < 0.5 and math.abs(errorChange.Y) < 0.5 then
                        aimbotMouseMissFrames = aimbotMouseMissFrames + 1
                        if aimbotMouseMissFrames >= 45 then
                            aimbotAimMode = "direct"
                            resetAimTracking()
                            switchedMode = true
                        end
                    end
                elseif aimbotAimMode == "cursor" then
                    if cursorResponse > 0.4 then
                        aimbotMouseMissFrames = 0
                    elseif cameraResponse > 0.05 then
                        -- Камера всё же реагирует на мышь — переключаемся на неё.
                        aimbotAimMode = "camera"
                        aimbotMouseCalibrated = false
                        resetAimTracking()
                        switchedMode = true
                    elseif math.abs(errorChange.X) < 0.5 and math.abs(errorChange.Y) < 0.5 then
                        aimbotMouseMissFrames = aimbotMouseMissFrames + 1
                        if aimbotMouseMissFrames >= 45 then
                            aimbotAimMode = "direct"
                            resetAimTracking()
                            switchedMode = true
                        end
                    end
                end
            end

            if not switchedMode then
                local response = aimbotAimMode == "cursor" and cursorResponse or cameraResponse
                if aimbotAimMode ~= "cursor" and cameraResponse <= 0.02 and cursorResponse > 0.4 then
                    response = cursorResponse
                end
                -- Мягкая калибровка: ограничиваем множитель, чтобы прицел не уводило.
                if response > 0.02 and response < 50 then
                    local wantedGain = 1 / response
                    if not aimbotMouseCalibrated then
                        aimbotMouseGain = math.clamp(wantedGain, 0.05, AIMBOT_MAX_MOUSE_GAIN)
                        aimbotMouseCalibrated = true
                    else
                        aimbotMouseGain = math.clamp(aimbotMouseGain + (wantedGain - aimbotMouseGain) * 0.12, 0.05, AIMBOT_MAX_MOUSE_GAIN)
                    end
                elseif response < -0.02 then
                    -- Перелёт: режем чувствительность, чтобы мышь не кидало.
                    aimbotMouseGain = math.clamp(aimbotMouseGain * 0.6, 0.05, AIMBOT_MAX_MOUSE_GAIN)
                end
            end
        end
    end

    if aimbotAimMode == "direct" or switchedMode then
        return
    end

    -- Плавное доведение: за кадр проходим только часть ошибки (зависит от сглаживания)
    -- и ограничиваем шаг, чтобы мышь не кидало. При сглаживании 0 (smoothing = 1)
    -- наводим резко: проходим всю ошибку за один кадр без ограничения шага.
    local smoothing = math.clamp(aimbotSmoothing, 0.05, 1)
    local instant = smoothing >= 0.999
    local fraction = math.clamp(aimbotMouseGain * smoothing, 0.01, instant and AIMBOT_MAX_MOUSE_GAIN or 1)
    local maxStep
    if instant then
        maxStep = math.huge
    else
        local smoothCurve = smoothing * smoothing * smoothing * smoothing
        maxStep = math.max(viewport.X, viewport.Y) * (0.02 + 0.48 * smoothCurve)
    end
    if not aimbotMouseCalibrated then
        maxStep = math.min(maxStep, 4)
    end

    local moveX = errorVector.X * fraction
    local moveY = errorVector.Y * fraction
    local magnitude = math.sqrt(moveX * moveX + moveY * moveY)
    if magnitude > maxStep and magnitude > 0 then
        local scale = maxStep / magnitude
        moveX = moveX * scale
        moveY = moveY * scale
        magnitude = maxStep
    end

    if magnitude < 0.05 then
        aimbotLastAimError = nil
        aimbotLastMouseMove = nil
        aimbotLastCursorPos = cursorPosition
        return
    end

    aimbotMouseMove(moveX, moveY)
    aimbotLastAimError = errorVector
    aimbotLastCursorPos = cursorPosition
    aimbotLastMouseMove = Vector2.new(moveX, moveY)
end

local function updateDirectAimbotLate()
    if not aimbotActive or aimbotAimMode ~= "direct" then return end
    -- Полная проверка isValidTarget уже идёт в updateAimbot с троттлингом;
    -- здесь достаточно дешёвой проверки, что цель ещё существует.
    if not currentTarget or not currentTarget.Parent then return end
    local targetPosition = predictPosition(currentTarget)
    if not targetPosition then return end
    local camera = workspace.CurrentCamera
    if not camera then return end
    -- Только камера: HumanoidRootPart не трогаем, иначе в bodycam-играх
    -- персонажа уносит (камера/физика/контроллер реагируют на сдвиг рута).
    aimCameraAt(camera, targetPosition)
end

local function startAimbot()
    if aimbotLoop or aimbotRenderBound or aimbotLateRenderBound then return end

    applyAimModeOverride()
    -- Стартуем с малого множителя: первый кадр — короткий пробный сдвиг для
    -- калибровки чувствительности, затем множитель подстроится под игру.
    aimbotMouseGain = 0.3
    aimbotMouseCalibrated = false
    resetAimTracking()

    aimbotFOVRingX, aimbotFOVRingY = nil, nil
    aimbotFOVRingRadius, aimbotFOVRingColor = nil, nil
    if Drawing and Drawing.new then
        local ok, ring = pcall(Drawing.new, "Circle")
        if ok and ring then
            aimbotFOVRing = ring
            local initialCamera = workspace.CurrentCamera
            local ringPos = initialCamera and initialCamera.ViewportSize / 2 or Vector2.zero
            aimbotFOVRing.Visible = true
            aimbotFOVRing.Thickness = 1
            aimbotFOVRing.Radius = fov
            aimbotFOVRing.Transparency = 0.8
            aimbotFOVRing.Color = AIMBOT_RING_IDLE_COLOR
            aimbotFOVRing.Position = ringPos
            aimbotFOVRingX, aimbotFOVRingY = ringPos.X, ringPos.Y
            aimbotFOVRingRadius = fov
            aimbotFOVRingColor = AIMBOT_RING_IDLE_COLOR
        end
    end

    local lastWeaponModeTickAt = 0

    local function updateAimbot()
        local camera = workspace.CurrentCamera
        if not camera then return end
        local now = os.clock()

        -- В режиме оружия (bodycam) наводка идёт в хуке muzzleCFrame, а цикл
        -- нужен только для выбора цели и FOV-кольца — обновляем его 20 Гц.
        if aimbotActive and aimbotAimMode == "weapon" then
            if now - lastWeaponModeTickAt < 0.05 then return end
            lastWeaponModeTickAt = now
        end

        if aimbotFOVRing then
            local viewport = camera.ViewportSize
            local ringX, ringY = viewport.X / 2, viewport.Y / 2
            if aimbotAimMode == "cursor" then
                local cursorPosition = getAimCursorPosition()
                if cursorPosition then
                    ringX, ringY = cursorPosition.X, cursorPosition.Y
                end
            end
            -- Drawing-свойства пишем только при реальном изменении.
            updateAimbotRingTransform(ringX, ringY, fov)
        end

        if aimbotActive then
            if aimbotForcedMode == "auto"
                and aimbotAimMode ~= "weapon"
                and ensureWeaponAimHooks and ensureWeaponAimHooks() then
                -- Модули оружейной системы могли подгрузиться уже после запуска аимбота.
                aimbotAimMode = "weapon"
            end

            -- Цель сбрасывается, если она умерла/скрылась за стеной.
            -- С «Сохранять цель» не теряем её просто из-за выхода из FOV:
            -- она держится до выключения/паузы аимбота или пока цель не станет невалидной.
            -- Полная проверка валидности и FOV-проверка — 16 раз в секунду,
            -- а не каждый кадр (рейкаст стен/поиск частей дорогие).
            if currentTarget then
                if now >= aimbotNextValidateAt then
                    aimbotNextValidateAt = now + AIMBOT_VALIDATE_INTERVAL
                    if not isValidTarget(currentTarget) then
                        clearTarget()
                    end
                end
                if currentTarget and not aimbotKeepTarget and now >= aimbotNextFovCheckAt then
                    aimbotNextFovCheckAt = now + AIMBOT_FOV_CHECK_INTERVAL
                    if not isTargetInFov(currentTarget, camera) then
                        clearTarget()
                    end
                end
            end

            -- Периодически пересматриваем цель, чтобы не залипать на одном боте,
            -- когда в FOV их много. С «Сохранять цель» не меняем цель, пока аимбот
            -- активен; при выключении/паузе stopAimbot сбрасывает её сам.
            -- Когда цели нет, скан идёт не чаще ~14 раз в секунду, с целью — ~7.
            local scanInterval = currentTarget and 0.15 or 0.07
            local shouldScan = not (aimbotKeepTarget and currentTarget)
                and now - aimbotLastTargetScan >= scanInterval
            if shouldScan then
                aimbotLastTargetScan = now
                local bestTarget, bestScore = getClosest(camera.CFrame)
                if not currentTarget then
                    currentTarget = bestTarget
                    if currentTarget then
                        aimbotNextValidateAt = now + AIMBOT_VALIDATE_INTERVAL
                        aimbotNextFovCheckAt = now + AIMBOT_FOV_CHECK_INTERVAL
                        highlightTarget(currentTarget)
                    end
                elseif not aimbotKeepTarget and bestTarget and bestTarget ~= currentTarget then
                    local currentScore = getAimTargetScore(currentTarget, camera, aimbotPriority)
                    if currentScore == math.huge or bestScore < currentScore * 0.85 then
                        clearTarget()
                        currentTarget = bestTarget
                        aimbotNextValidateAt = now + AIMBOT_VALIDATE_INTERVAL
                        aimbotNextFovCheckAt = now + AIMBOT_FOV_CHECK_INTERVAL
                        highlightTarget(currentTarget)
                    end
                end
            end

            local targetPosition = nil
            if currentTarget then
                targetPosition = predictPosition(currentTarget)
                if not targetPosition then
                    clearTarget()
                end
            end

            if targetPosition then
                if aimbotAimMode == "weapon" then
                    -- В режиме оружия (bodycam) направление пули подменяется в хуке
                    -- muzzleCFrame; камеру и персонажа не двигаем.
                elseif aimbotAimMode == "direct" then
                    if not aimbotMouseMode then
                        -- Только камера: рут не двигаем, чтобы игрока не уносило.
                        aimCameraAt(camera, targetPosition)
                    end
                elseif aimbotMouseMode then
                    -- В мышином режиме НЕ крутим HumanoidRootPart вручную: игра сама
                    -- поворачивает тело/камеру по движению мыши, и ручной CFrame
                    -- складывался с мышью — камеру резко срывало.
                    updateMouseAim(camera, targetPosition)
                else
                    alignCharacter(targetPosition)
                    aimCameraAt(camera, targetPosition)
                end
                setAimbotRingColor(AIMBOT_RING_ACTIVE_COLOR)
            else
                if currentTarget then
                    clearTarget()
                end
                unlockCharacter()
                restoreCamera()
                resetAimTracking()
                setAimbotRingColor(AIMBOT_RING_IDLE_COLOR)
            end
        else
            if currentTarget then
                clearTarget()
            end
            unlockCharacter()
            restoreCamera()
            resetAimTracking()
            setAimbotRingColor(AIMBOT_RING_IDLE_COLOR)
        end
    end

    -- В резервном режиме камеру наводим до RenderStepped и ещё раз в PreRender,
    -- чтобы игра не успела перезаписать её своей камерой.
    -- updateAimbot вызывается ровно один раз за кадр (раньше в обычном режиме
    -- он был подписан и на RenderStep, и на PreRender — двойная работа каждый кадр).
    if not aimbotMouseMode then
        aimbotRunService:BindToRenderStep(AIMBOT_RENDER_BIND_NAME, Enum.RenderPriority.Last.Value, updateAimbot)
        aimbotRenderBound = true
    else
        local renderEvent = aimbotRunService.PreRender or aimbotRunService.RenderStepped
        aimbotLoop = renderEvent:Connect(updateAimbot)

        -- В bodycam-режиме (direct) финальную доводку CFrame делаем позже
        -- основного рендера, чтобы игра не перезаписала её своим обновлением камеры.
        local latePriority = Enum.RenderPriority.Last.Value + 1
        local lateBound = pcall(function()
            aimbotRunService:BindToRenderStep(AIMBOT_LATE_RENDER_BIND_NAME, latePriority, updateDirectAimbotLate)
        end)
        if not lateBound then
            aimbotRunService:BindToRenderStep(AIMBOT_LATE_RENDER_BIND_NAME, Enum.RenderPriority.Last.Value, updateDirectAimbotLate)
        end
        aimbotLateRenderBound = true
    end
end

local function stopAimbot()
    if aimbotRenderBound then
        pcall(function()
            aimbotRunService:UnbindFromRenderStep(AIMBOT_RENDER_BIND_NAME)
        end)
        aimbotRenderBound = false
    end
    if aimbotLateRenderBound then
        pcall(function()
            aimbotRunService:UnbindFromRenderStep(AIMBOT_LATE_RENDER_BIND_NAME)
        end)
        aimbotLateRenderBound = false
    end
    if aimbotLoop then
        aimbotLoop:Disconnect()
        aimbotLoop = nil
    end
    clearTarget()
    destroyHighlight()
    unlockCharacter()
    restoreCamera()
    resetAimTracking()
    if aimbotFOVRing then
        pcall(function()
            aimbotFOVRing:Remove()
        end)
        aimbotFOVRing = nil
    end
    aimbotFOVRingX, aimbotFOVRingY = nil, nil
    aimbotFOVRingRadius, aimbotFOVRingColor = nil, nil
end

-- Единая синхронизация состояния:
--  * тумблер «АимБот» — мастер-включение: пока он выключен, бинд ничего не делает;
--  * Toggle — после включения тумблера бинд ставит наведение на паузу/возобновляет;
--  * Hold — после включения тумблера наведение работает, пока зажата клавиша бинда.
local function syncAimbotState()
    if not aimbotEnabled then
        aimbotActive = false
    elseif aimbotMode == "Hold" then
        aimbotActive = aimbotHeld and true or false
    else
        aimbotActive = aimbotBindActive and true or false
    end
    if aimbotActive then
        startAimbot()
    else
        stopAimbot()
    end
end

local function setAimbotToggleVisual(state)
    local setters = AimBotChannel._toggleSetters
    if setters and setters["АимБот"] then
        pcall(setters["АимБот"], state and true or false)
    end
end

local function restartAimbotForModeChange()
    stopAimbot()
    clearTarget()
    unlockCharacter()
    restoreCamera()
    resetAimTracking()
    applyAimModeOverride()
    syncAimbotState()
end

aimbotMainPanel:Toggle("АимБот", false, function(state)
    aimbotEnabled = state and true or false
    if aimbotEnabled then
        aimbotBindActive = false
        aimbotHeld = false
        bodyUtil.forceRefreshCustomBodies()
        bodyUtil.resetCharacterPartCaches()
        bodyUtil.rescanBotCache()
        clearTarget()
    else
        aimbotHeld = false
        aimbotBindActive = false
    end
    syncAimbotState()
    notify(aimbotActive and "АимБот - Активен" or "АимБот - На паузе")
end)

aimbotMainPanel:Toggle("Silent Aim", false, function(state)
    silentAimEnabled = state
    silentAimTarget = nil
    if state then
        -- Если доступна оружейная система bodycam-игры, используем её хук muzzleCFrame
        -- и не трогаем общие перехваты ремоутов/мыши, чтобы не конфликтовать с игрой.
        local weaponOk = ensureWeaponAimHooks and ensureWeaponAimHooks()
        local ok = false
        if not weaponOk then
            ok = installSilentAimHooks()
        end
        if weaponOk then
            DiscordLib:Notification("Читы", "Silent Aim - Активен (оружие/bodycam)", "Ок")
        elseif ok then
            DiscordLib:Notification("Читы", "Silent Aim - Активен", "Ок")
        else
            DiscordLib:Notification("Читы", "Silent Aim не поддерживается этим экзекутором", "Ок")
        end
    else
        weaponAimRuntime.firing = false
        weaponAimRuntime.shotResolved = false
        weaponAimRuntime.shotTarget = nil
        uninstallSilentAimHooks()
        DiscordLib:Notification("Читы", "Silent Aim - На паузе", "Ок")
    end
end)

aimbotChecksPanel:Toggle("Игнорировать ботов", false, function(state)
    ignoreBots = state
    if state and currentTarget and currentTarget:IsA("Model") then
        clearTarget()
    end
end)

aimbotChecksPanel:Toggle("Проверка стен", false, function(state)
    aimbotWallCheck = state
    if not state then return end
    local character = getTargetCharacter(currentTarget)
    if character and isTargetBehindWall(character) then
        clearTarget()
    end
end)

aimbotMainPanel:Toggle("Сохранять цель", false, function(state)
    aimbotKeepTarget = state and true or false
    -- При включении фиксируем текущую цель, при выключении возвращаем автопереключение.
    if not aimbotKeepTarget then
        aimbotLastTargetScan = 0
    end
end)

aimbotMainPanel:Dropdown("Режим аимбота (Toggle/Hold)", {"Toggle", "Hold"}, function(selected)
    aimbotMode = selected == "Hold" and "Hold" or "Toggle"
    aimbotHeld = false
    aimbotBindActive = false
    restartAimbotForModeChange()
    DiscordLib:Notification("Читы", "Режим аимбота: " .. tostring(selected), "Ок")
end)

aimbotMainPanel:Bind("Клавиша аимбота", Enum.KeyCode.H, function(input, pressed)
    pressed = pressed and true or false
    if not aimbotEnabled then
        -- Бинд не работает, пока аимбот не включён тумблером «АимБот».
        if aimbotHeld then
            aimbotHeld = false
            syncAimbotState()
        end
        return
    end
    if aimbotMode == "Hold" then
        -- Hold: наведение только пока зажата клавиша, при включённом тумблере.
        if aimbotHeld == pressed then return end
        aimbotHeld = pressed
        syncAimbotState()
        notify(aimbotHeld and "АимБот: Активен" or "АимБот: На паузе")
        return
    end
    -- Toggle: нажатие ставит наведение на паузу/возобновляет, отпускание игнорируем.
    if not pressed then return end
    aimbotBindActive = not aimbotBindActive
    syncAimbotState()
    pcall(DiscordLib.Notification, DiscordLib, "Читы", "АимБот: " .. (aimbotBindActive and "Активен" or "На паузе"), "Ок")
end)

aimbotChecksPanel:Toggle("Проверка команды", false, function(state)
    aimbotTeamCheck = state
    if state then
        bodyUtil.forceRefreshCustomBodies()
        bodyUtil.resetCharacterPartCaches()
        bodyUtil.rescanBotCache()
    end
    if state and currentTarget and currentTarget:IsA("Player")
        and teamFilter.isPlayerIgnored(currentTarget, teamFilter.aimbotState.mode,
            teamFilter.aimbotState.ignored, aimbotPlayers.LocalPlayer) then
        clearTarget()
    end
end)

teamFilter.aimbotState.onChange = function()
    if aimbotTeamCheck and currentTarget and currentTarget:IsA("Player")
        and teamFilter.isPlayerIgnored(currentTarget, teamFilter.aimbotState.mode,
            teamFilter.aimbotState.ignored, aimbotPlayers.LocalPlayer) then
        clearTarget()
    end
end
teamFilter.setupUI(aimbotChecksPanel, teamFilter.aimbotState)

aimbotSettingsPanel:Slider("FOV", 0, 360, 120, function(fovrange)
    fov = fovrange
end)

aimbotSettingsPanel:Slider("Сглаживание (0 — резко, 100 — плавно)", 0, 100, 70, function(value)
    aimbotSmoothing = math.clamp(1 - (value / 100), 0.05, 1)
end)

aimbotSettingsPanel:Slider("Макс. дистанция (0 = без лимита)", 0, 2000, 0, function(maxDistance)
    aimbotMaxDistance = maxDistance
end)

aimbotSettingsPanel:Dropdown("Приоритет цели", {"FOV", "Дистанция", "Здоровье"}, function(selected)
    if selected == "Дистанция" then
        aimbotPriority = "distance"
    elseif selected == "Здоровье" then
        aimbotPriority = "health"
    else
        aimbotPriority = "fov"
    end
    DiscordLib:Notification("Читы", "Приоритет: " .. tostring(selected), "Ок")
end)

aimbotSettingsPanel:Dropdown("Режим наведения", {"Авто", "Мышь (камера)", "Курсор", "CFrame (bodycam)", "Оружие (bodycam)"}, function(selected)
    local modes = {
        ["Авто"] = "auto",
        ["Мышь (камера)"] = "camera",
        ["Курсор"] = "cursor",
        ["CFrame (bodycam)"] = "direct",
        ["Оружие (bodycam)"] = "weapon"
    }
    aimbotForcedMode = modes[selected] or "auto"
    if aimbotForcedMode == "weapon" and not (ensureWeaponAimHooks and ensureWeaponAimHooks()) then
        DiscordLib:Notification("Читы", "Оружие bodycam не найдено, включён авто-режим", "Ок")
        aimbotForcedMode = "auto"
    end
    restartAimbotForModeChange()
    DiscordLib:Notification("Читы", "Наведение: " .. tostring(selected), "Ок")
end);

    return getBotCharacters
end)()

-- TriggerBot
local triggerBotOk, triggerBotErr = pcall(function()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local VirtualInputManager = game:GetService("VirtualInputManager")
    local localPlayer = Players.LocalPlayer

    local triggerEnabled = false
    local triggerActive = false
    local triggerMode = "Toggle"
    local triggerTeamCheck = false
    local triggerTeamState = { mode = "player", ignored = {} }
    local triggerWallCheck = false
    local triggerIncludeBots = false
    local triggerFov = 12
    local triggerMaxDistance = 0
    local triggerDelay = 0.08

    local TRIGGER_HOLD_TIME = 0.03
    local triggerConnection = nil
    local triggerMouseDown = false
    local triggerMouseReleaseAt = 0
    local triggerNextShotAt = 0
    local triggerPartCache = {}
    local triggerPartCacheLastCleanup = 0
    local triggerRayParams = RaycastParams.new()
    triggerRayParams.FilterType = Enum.RaycastFilterType.Exclude
    triggerRayParams.IgnoreWater = true

    -- Собираем точки тела (голова, корпус, конечности), чтобы триггер
    -- срабатывал при наведении в любую часть модели, а не только в голову.
    local function buildTriggerParts(character)
        local parts = {}
        local seen = {}
        local function add(part)
            if part and part:IsA("BasePart") and not seen[part] then
                if isWeaponOrAccessoryPart(part, character) then return end
                seen[part] = true
                parts[#parts + 1] = part
            end
        end
        add(getCharacterHead(character))
        add(getCharacterRoot(character))
        local names = {
            "UpperTorso", "Torso", "LowerTorso", "Chest", "Body", "Trunk",
            "Left Arm", "Right Arm", "Left Leg", "Right Leg",
            "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg",
            "Arm", "Leg", "Hand", "Foot"
        }
        for _, name in ipairs(names) do
            if #parts >= 10 then break end
            add(character:FindFirstChild(name))
        end
        if #parts < 12 then
            local scanned = 0
            for _, child in ipairs(character:GetChildren()) do
                if child:IsA("BasePart") then add(child) end
                scanned = scanned + 1
                if #parts >= 12 or scanned >= 40 then break end
            end
        end
        if #parts < 12 then
            local scanned = 0
            for _, desc in ipairs(character:GetDescendants()) do
                if desc:IsA("BasePart") then add(desc) end
                scanned = scanned + 1
                if #parts >= 12 or scanned >= 80 then break end
            end
        end
        return parts
    end

    local function getTriggerParts(character, now)
        local entry = triggerPartCache[character]
        if entry and now - entry.time < 1 then
            local valid = true
            local parts = entry.parts
            for i = 1, #parts do
                if not parts[i].Parent then
                    valid = false
                    break
                end
            end
            if valid then return parts end
        end
        local parts = buildTriggerParts(character)
        triggerPartCache[character] = {parts = parts, time = now}
        if now - triggerPartCacheLastCleanup >= 2 then
            triggerPartCacheLastCleanup = now
            for model in pairs(triggerPartCache) do
                if not model.Parent then
                    triggerPartCache[model] = nil
                end
            end
        end
        return parts
    end

    local function isTriggerBlocked(camera, part, localCharacter, targetCharacter)
        local origin = camera.CFrame.Position
        local direction = part.Position - origin
        if direction.Magnitude < 0.05 then return false end
        local filter = {}
        if localCharacter then filter[#filter + 1] = localCharacter end
        local standardLocal = localPlayer.Character
        if standardLocal and standardLocal ~= localCharacter then
            filter[#filter + 1] = standardLocal
        end
        if targetCharacter then filter[#filter + 1] = targetCharacter end
        triggerRayParams.FilterDescendantsInstances = filter
        return workspace:Raycast(origin, direction, triggerRayParams) ~= nil
    end

    local function findTriggerTarget(camera, now)
        local viewport = camera.ViewportSize
        local centerX = viewport.X / 2
        local centerY = viewport.Y / 2
        local fovSq = triggerFov * triggerFov
        local localCharacter = resolvePlayerCharacter(localPlayer) or localPlayer.Character
        local localRoot = getCharacterRoot(localCharacter)
        local distanceOrigin = localRoot and localRoot.Position or camera.CFrame.Position
        local checked = {}
        local found = false

        local function consider(character, ownerPlayer)
            if found or not character or checked[character] then return end
            checked[character] = true
            if not character.Parent or not character:IsA("Model") then return end
            if isWeaponLikeModel(character) then return end
            if not isUsableCharacter(character) then return end
            local humanoid = getCharacterHumanoid(character)
            if humanoid and humanoid.Health <= 0 then return end
            if ownerPlayer and triggerTeamCheck and teamFilter.isPlayerIgnored(ownerPlayer,
                triggerTeamState.mode, triggerTeamState.ignored, localPlayer) then return end
            local parts = getTriggerParts(character, now)
            for i = 1, #parts do
                if found then return end
                local part = parts[i]
                if part.Parent then
                    local partPosition = part.Position
                    if triggerMaxDistance <= 0 or (partPosition - distanceOrigin).Magnitude <= triggerMaxDistance then
                        local screenPoint, onScreen = camera:WorldToViewportPoint(partPosition)
                        if onScreen and screenPoint.Z > 0 then
                            local dx = screenPoint.X - centerX
                            local dy = screenPoint.Y - centerY
                            if dx * dx + dy * dy <= fovSq then
                                if not triggerWallCheck
                                    or not isTriggerBlocked(camera, part, localCharacter, character) then
                                    found = true
                                    return
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Игроки: проверяем и обычное тело, и кастомное тело (когда игрок не в своем теле).
        for _, player in ipairs(Players:GetPlayers()) do
            if found then break end
            if player ~= localPlayer then
                consider(resolvePlayerCharacter(player), player)
                consider(player.Character, player)
                consider(customBodyCache[player], player)
            end
        end
        if not found then
            for model, ownerPlayer in pairs(customBodyOwners) do
                if found then break end
                if model and model.Parent and ownerPlayer then
                    consider(model, ownerPlayer)
                end
            end
        end
        if not found and triggerIncludeBots then
            local bots = getBotCharacters()
            for i = 1, #bots do
                if found then break end
                consider(bots[i], nil)
            end
        end
        return found
    end

    local function releaseTriggerMouse()
        if not triggerMouseDown then return end
        triggerMouseDown = false
        local mouseLocation = UserInputService:GetMouseLocation()
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(mouseLocation.X, mouseLocation.Y, 0, false, game, 0)
        end)
    end

    local function pressTriggerMouse()
        local mouseLocation = UserInputService:GetMouseLocation()
        local ok = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(mouseLocation.X, mouseLocation.Y, 0, true, game, 0)
        end)
        if ok then
            triggerMouseDown = true
        end
    end

    local function updateTrigger()
        local now = os.clock()
        if not (triggerEnabled and triggerActive) then
            if triggerMouseDown then releaseTriggerMouse() end
            return
        end
        if triggerMouseDown then
            if now < triggerMouseReleaseAt then return end
            releaseTriggerMouse()
        end
        if now < triggerNextShotAt then return end
        local camera = workspace.CurrentCamera
        if not camera then return end
        if not findTriggerTarget(camera, now) then return end
        pressTriggerMouse()
        triggerMouseReleaseAt = now + TRIGGER_HOLD_TIME
        triggerNextShotAt = now + math.max(triggerDelay, TRIGGER_HOLD_TIME)
    end

    local function startTriggerLoop()
        if triggerConnection then return end
        triggerConnection = RunService.RenderStepped:Connect(updateTrigger)
    end

    local function stopTriggerLoop()
        if triggerConnection then
            triggerConnection:Disconnect()
            triggerConnection = nil
        end
        releaseTriggerMouse()
    end

    local TriggerBotChannel = Cheats:Channel("TriggerBot")
    local triggerPanel = uiPanel(TriggerBotChannel, "TriggerBot")

    triggerPanel:Toggle("Включить", false, function(state)
        triggerEnabled = state
        if state then
            triggerPartCache = {}
            bodyUtil.resetCharacterPartCaches()
            bodyUtil.forceRefreshCustomBodies()
            bodyUtil.rescanBotCache()
            triggerActive = false
            triggerNextShotAt = 0
            startTriggerLoop()
        else
            triggerActive = false
            stopTriggerLoop()
        end
        notify(triggerActive and "Триггер - Активен" or "Триггер - На паузе")
    end)

    triggerPanel:Dropdown("Режим (Toggle/Hold)", {"Toggle", "Hold"}, function(selected)
        triggerMode = selected == "Hold" and "Hold" or "Toggle"
        triggerActive = false
        triggerNextShotAt = 0
        releaseTriggerMouse()
    end)

    triggerPanel:Bind("Клавиша триггера", Enum.KeyCode.C, function(_, pressed)
        pressed = pressed and true or false
        if not triggerEnabled then
            -- Бинд не работает, пока триггер не включён тумблером «Включить».
            if triggerMode == "Hold" and triggerActive then
                triggerActive = false
                releaseTriggerMouse()
            end
            return
        end
        if triggerMode == "Hold" then
            if triggerActive == pressed then return end
            triggerActive = pressed
            if pressed then
                triggerNextShotAt = 0
            else
                releaseTriggerMouse()
            end
            notify(triggerActive and "Триггер: Активен" or "Триггер: На паузе")
            return
        end
        if not pressed then return end
        triggerActive = not triggerActive
        if triggerActive then
            triggerNextShotAt = 0
        else
            releaseTriggerMouse()
        end
        notify(triggerActive and "Триггер: Активен" or "Триггер: На паузе")
    end)

    triggerPanel:Toggle("Проверка команды", false, function(state)
        triggerTeamCheck = state
    end)
    teamFilter.setupUI(triggerPanel, triggerTeamState)

    triggerPanel:Toggle("Проверка стен", false, function(state)
        triggerWallCheck = state
    end)

    triggerPanel:Toggle("Стрелять по ботам/NPC", false, function(state)
        triggerIncludeBots = state
        if state then bodyUtil.rescanBotCache() end
    end)

    triggerPanel:Slider("Радиус захвата (px)", 1, 200, 12, function(value)
        triggerFov = value
    end)

    triggerPanel:Slider("Макс. дистанция (0 = без лимита)", 0, 2000, 0, function(value)
        triggerMaxDistance = value
    end)

    triggerPanel:Slider("Задержка между выстрелами (мс)", 0, 1000, 80, function(value)
        triggerDelay = value / 1000
    end)
end)
if not triggerBotOk then
    warn("[SpleIII] TriggerBot init error: " .. tostring(triggerBotErr))
end

-- Кликер
local UserInputService = game:GetService("UserInputService")
local clickerOk, clickerErr = pcall(function()
    local ClickerChannel = Clicker:Channel("Кликер")
    local clickerPanel = uiPanel(ClickerChannel, "Кликер")

    local autoClickerEnabled = false
    local autoClicking = false
    local clickSpeed = 0.1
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

    clickerPanel:Toggle("Авто-кликер", false, function(state)
        autoClickerEnabled = state
        autoClicking = false
        notify("Авто-кликер - На паузе")
    end)

    clickerPanel:Textbox("Скорость (сек)", "0.1", true, function(txt)
        local speed = tonumber(txt)
        if speed and speed > 0 then
            clickSpeed = speed
        end
    end)

    clickerPanel:Bind("Клавиша кликера", Enum.KeyCode.F, function(input, pressed)
        if pressed == false then return end
        if not autoClickerEnabled then return end
        autoClicking = not autoClicking
        notify(autoClicking and "Кликер: Активен" or "Кликер: На паузе")
    end)
end)
if not clickerOk then
    warn("[SpleIII] Clicker init error: " .. tostring(clickerErr))
end

-- Мир
local worldOk, worldErr = pcall(function()
    local WorldChannel = World:Channel("Мир")
    local worldPanel = uiPanel(WorldChannel, "Мир")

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

    worldPanel:Toggle("Изменить время", false, function(state)
        timeEnabled = state
        if state then
            startTimeLoop()
        else
            stopTimeLoop()
            lighting.ClockTime = originalClockTime
        end
        notify(state and "Время - Активно" or "Время - На паузе")
    end)

    worldPanel:Slider("Время суток", 0, 24, 12, function(hour)
        customTime = hour
    end)

    worldPanel:Button("Сбросить время", function()
        timeEnabled = false
        stopTimeLoop()
        lighting.ClockTime = originalClockTime
    end)
end)
if not worldOk then
    warn("[SpleIII] World init error: " .. tostring(worldErr))
end

-- Прочее
local miscOk, miscErr = pcall(function()
    local MiscChannel = Misc:Channel("Зум")
    local zoomPanel = uiPanel(MiscChannel, "Зум")

    local zoomEnabled = false
    local zoomHolding = false
    local zoomFov = 30
    local DEFAULT_ZOOM_RESTORE_FOV = 70
    local zoomRestoreFov = nil

    local function getZoomCamera()
        return workspace.CurrentCamera
    end

    local function restoreZoomFov()
        local cam = getZoomCamera()
        if cam then
            cam.FieldOfView = zoomRestoreFov or DEFAULT_ZOOM_RESTORE_FOV
        end
    end

    local function setZoomHolding(state)
        state = state and true or false
        if not zoomEnabled then
            if zoomHolding then
                zoomHolding = false
                restoreZoomFov()
            end
            return
        end
        if zoomHolding == state then return end
        zoomHolding = state
        local cam = getZoomCamera()
        if state then
            if cam then
                if zoomRestoreFov == nil then
                    zoomRestoreFov = cam.FieldOfView
                end
                cam.FieldOfView = math.clamp(zoomFov, 20, 70)
            end
            notify("Зум: Активен")
        else
            restoreZoomFov()
            notify("Зум: На паузе")
        end
    end

    zoomPanel:Toggle("Включить зум", false, function(state)
        zoomEnabled = state and true or false
        if zoomEnabled then
            local cam = getZoomCamera()
            zoomRestoreFov = cam and cam.FieldOfView or DEFAULT_ZOOM_RESTORE_FOV
            zoomHolding = false
            notify("Зум - На паузе")
        else
            zoomHolding = false
            restoreZoomFov()
            zoomRestoreFov = nil
            notify("Зум - На паузе")
        end
    end)

    zoomPanel:Bind("Клавиша зума", Enum.KeyCode.Z, function(_, pressed)
        if not zoomEnabled then return end
        setZoomHolding(pressed and true or false)
    end)

    zoomPanel:Slider("Сила зума (FOV)", 20, 70, 30, function(value)
        zoomFov = math.clamp(tonumber(value) or 30, 20, 70)
        if zoomEnabled and zoomHolding then
            local cam = getZoomCamera()
            if cam then
                cam.FieldOfView = zoomFov
            end
        end
    end)

    local TeleportChannel = Misc:Channel("Телепорт к игрокам")
    local teleportPanel = uiPanel(TeleportChannel, "Телепорт к игрокам")

    local players = {}
    for i, v in pairs(game:GetService("Players"):GetChildren()) do
        table.insert(players, v.DisplayName)
    end

    local selectedPlayer = nil

    local playerDropdown = teleportPanel:Dropdown("Выбрать игрока", players, function(selected)
        selectedPlayer = selected
    end)

    teleportPanel:Button("Обновить список", function()
        players = {}
        for i, v in pairs(game:GetService("Players"):GetChildren()) do
            table.insert(players, v.DisplayName)
        end
        playerDropdown:Clear()
        for i, v in ipairs(players) do
            playerDropdown:Add(v)
        end
    end)

    teleportPanel:Button("Телепорт к игроку", function()
        if selectedPlayer and game.Players[selectedPlayer] and game.Players[selectedPlayer].Character then
            game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = game.Players[selectedPlayer].Character.HumanoidRootPart.CFrame
        end
    end)
end)
if not miscOk then
    warn("[SpleIII] Misc init error: " .. tostring(miscErr))
end

-- Ссылки
local socialsOk, socialsErr = pcall(function()
    local SocialsChannel = Socials:Channel("Ссылки")
    local socialsPanel = uiPanel(SocialsChannel, "Ссылки")

    socialsPanel:Button("Дискорд Сервер", function()
        setclipboard("https://dsc.gg/cosmods")
    end)

    socialsPanel:Button("Дискорд Студия", function()
        setclipboard("https://dsc.gg/cosmostd")
    end)

    socialsPanel:Button("Телеграм", function()
        setclipboard("https://t.me/cosmowrd")
    end)
end)
if not socialsOk then
    warn("[SpleIII] Socials init error: " .. tostring(socialsErr))
end

-- Скример
local screamerOk, screamerErr = pcall(function()
    local ScreamerChannel = Screamer:Channel("НЕ НАЖИМАЙ")
    local screamerPanel = uiPanel(ScreamerChannel, "НЕ НАЖИМАЙ")

    screamerPanel:Button("НЕ НАЖИМАЙ", function()
        local ui = game.CoreGui:FindFirstChild("SpleIII")
        if ui then
            ui.Enabled = false
        end
        loadstring(game:HttpGet("https://raw.githubusercontent.com/SpleIII/Roblox-Scripts/refs/heads/main/SpleIII-do-not-use-this-script."))()
    end)
end)
if not screamerOk then
    warn("[SpleIII] Screamer init error: " .. tostring(screamerErr))
end
