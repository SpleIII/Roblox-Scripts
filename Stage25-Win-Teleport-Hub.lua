-- Телепорт на точку Stage_25 Win и возврат обратно для кастомного сервера SpleIII.
-- Тип элемента: Toggle. Пока тумблер включён — персонаж находится в заданной точке,
-- при выключении возвращается в исходную точку.
local SpleIII, task, wait, sleep, spawn, delay = ...

local CONFIG = {
    -- Точка телепорта (CFrame из игры).
    TargetCFrame = CFrame.new(-3617.8, 22.9859, -19.7, 1, 0, 0, 0, 1, 0, 0, 0, 1),

    -- Как часто проверять, не ушёл ли персонаж от целевой точки.
    HoldInterval = 0.1,
    -- Если персонаж отошёл/упал дальше этого радиуса — телепортируем обратно.
    -- Небольшой радиус оставляет физике шанс сработать триггеру награды.
    HoldRadius = 15,

    -- Ускорение получения наград: «пульсация» касания WinPart.
    -- Каждый PulseInterval персонаж на миг выходит из WinPart и возвращается,
    -- чтобы Touched/TouchInterest срабатывал заново.
    PulseEnabled = true,
    PulseInterval = 0.05,
    -- Смещение при пульсации. nil = вычислить автоматически по размеру WinPart.
    PulseOffset = nil,
    PulseFallbackOffset = Vector3.new(0, 6, 0),

    -- Дополнительно дергать касание через firetouchinterest (если есть в экзекуторе).
    TouchSpamEnabled = true,

    -- Попытаться подгрузить область вокруг точки телепорта (Roblox streaming).
    RequestStream = true,

    -- По умолчанию не трогаем коллизию WinPart, чтобы не мешать срабатыванию награды.
    DisableTargetCollision = false,
    TargetMapName = "Map",
    TargetStageName = "Stage_25",
    TargetFolderName = "Win",
    TargetPartName = "WinPart",

    Debug = false,
}

local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local function log(...)
    if CONFIG.Debug then
        print("[Stage25Win]", ...)
    end
end

local function getTargetPart()
    local map = workspace:FindFirstChild(CONFIG.TargetMapName)
    local stage = map and map:FindFirstChild(CONFIG.TargetStageName)
    local win = stage and stage:FindFirstChild(CONFIG.TargetFolderName)
    local part = win and win:FindFirstChild(CONFIG.TargetPartName)

    if part and part:IsA("BasePart") then
        return part
    end
    if part then
        if part:IsA("Model") and part.PrimaryPart then
            return part.PrimaryPart
        end
        local basePart = part:FindFirstChildWhichIsA("BasePart", true)
        if basePart then
            return basePart
        end
    end

    return nil
end

local function getRoot()
    local character = localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then
        return root, character
    end
    return nil, character
end

local function disablePartCollision(part, savedCollision)
    if not part or not CONFIG.DisableTargetCollision then
        return
    end
    if savedCollision[part] == nil then
        savedCollision[part] = part.CanCollide
        pcall(function()
            part.CanCollide = false
        end)
    end
end

local function restoreCollision(savedCollision)
    for part, oldValue in pairs(savedCollision) do
        if part and part.Parent ~= nil then
            pcall(function()
                part.CanCollide = oldValue
            end)
        end
    end
    table.clear(savedCollision)
end

local savedCollision = {}
local originalCFrame = nil
local teleported = false

local function teleportToTarget(root)
    if not root then
        return
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    root.CFrame = CONFIG.TargetCFrame
end

local function holdNearTarget(root)
    if not root then
        return
    end
    local distance = (root.Position - CONFIG.TargetCFrame.Position).Magnitude
    if distance > CONFIG.HoldRadius then
        teleportToTarget(root)
    end
end

local pulseState = false
local pulseOffsetCache = CONFIG.PulseOffset

local function getPulseOffset()
    if pulseOffsetCache then
        return pulseOffsetCache
    end
    local part = getTargetPart()
    if part then
        -- Гарантированно выходим за пределы WinPart (радиус описанной сферы + запас).
        local radius = part.Size.Magnitude * 0.5 + 2
        pulseOffsetCache = Vector3.new(0, radius, 0)
        return pulseOffsetCache
    end
    return CONFIG.PulseFallbackOffset
end

local function applyPulse(root, offset, outside)
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    if outside then
        root.CFrame = CONFIG.TargetCFrame + offset
    else
        root.CFrame = CONFIG.TargetCFrame
    end
end

local function fireTouch(root, part)
    if not CONFIG.TouchSpamEnabled or type(firetouchinterest) ~= "function" then
        return
    end
    pcall(function()
        firetouchinterest(part, root, 0)
        firetouchinterest(part, root, 1)
    end)
end

local root = getRoot()
if root then
    originalCFrame = root.CFrame
    teleportToTarget(root)

    if CONFIG.RequestStream then
        pcall(function()
            workspace:RequestStreamAroundAsync(CONFIG.TargetCFrame.Position)
        end)
    end

    teleportToTarget(root)
    teleported = true
    log("Телепорт в точку", tostring(CONFIG.TargetCFrame.Position))
else
    log("Персонаж/HumanoidRootPart не найден")
end

while SpleIII.isActive() do
    local currentRoot = getRoot()
    if currentRoot then
        local targetPart = getTargetPart()
        if targetPart then
            fireTouch(currentRoot, targetPart)
        end

        if CONFIG.PulseEnabled then
            pulseState = not pulseState
            applyPulse(currentRoot, getPulseOffset(), pulseState)
        else
            holdNearTarget(currentRoot)
        end

        if CONFIG.DisableTargetCollision and next(savedCollision) == nil and targetPart then
            disablePartCollision(targetPart, savedCollision)
            log("Коллизия WinPart отключена")
        end
    end
    task.wait(CONFIG.PulseEnabled and CONFIG.PulseInterval or CONFIG.HoldInterval)
end

-- Код после выключения тумблера: возвращаем персонажа и коллизию WinPart.
restoreCollision(savedCollision)

local returnRoot = getRoot()
if returnRoot then
    if teleported and originalCFrame then
        returnRoot.AssemblyLinearVelocity = Vector3.zero
        returnRoot.CFrame = originalCFrame
        log("Возврат в исходную точку")
    end
end
