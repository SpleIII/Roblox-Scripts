-- Телепорт на точку Stage_25 Win и возврат обратно для кастомного сервера SpleIII.
-- Тип элемента: Toggle. Пока тумблер включён — персонаж находится в заданной точке,
-- при выключении возвращается в исходную точку.
local SpleIII, task, wait, sleep, spawn, delay = ...

local CONFIG = {
    -- Точка телепорта (CFrame из игры).
    TargetCFrame = CFrame.new(-3617.8, 22.9859, -19.7, 1, 0, 0, 0, 1, 0, 0, 0, 1),

    -- Как часто удерживать персонажа в целевой точке, пока тумблер включён.
    HoldInterval = 0.05,

    -- Попытаться подгрузить область вокруг точки телепорта (Roblox streaming).
    RequestStream = true,

    -- Если после телепорта WinPart появится в workspace — выключить у него коллизию.
    DisableTargetCollision = true,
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
local anchoredRoots = {}
local originalCFrame = nil
local teleported = false

local function holdAtTarget(root)
    if not root then
        return
    end
    if anchoredRoots[root] == nil then
        anchoredRoots[root] = root.Anchored
        pcall(function()
            root.Anchored = true
        end)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    root.CFrame = CONFIG.TargetCFrame
end

local root = getRoot()
if root then
    originalCFrame = root.CFrame
    holdAtTarget(root)

    if CONFIG.RequestStream then
        pcall(function()
            workspace:RequestStreamAroundAsync(CONFIG.TargetCFrame.Position)
        end)
    end

    holdAtTarget(root)
    teleported = true
    log("Телепорт в точку", tostring(CONFIG.TargetCFrame.Position))
else
    log("Персонаж/HumanoidRootPart не найден")
end

while SpleIII.isActive() do
    local currentRoot = getRoot()
    if currentRoot then
        holdAtTarget(currentRoot)
    end

    if CONFIG.DisableTargetCollision and next(savedCollision) == nil then
        local targetPart = getTargetPart()
        if targetPart then
            disablePartCollision(targetPart, savedCollision)
            log("Коллизия WinPart отключена")
        end
    end
    task.wait(CONFIG.HoldInterval)
end

-- Код после выключения тумблера: возвращаем персонажа и коллизию WinPart.
restoreCollision(savedCollision)

for heldRoot, oldAnchored in pairs(anchoredRoots) do
    if heldRoot and heldRoot.Parent ~= nil then
        pcall(function()
            heldRoot.Anchored = oldAnchored
        end)
    end
end
table.clear(anchoredRoots)

local returnRoot = getRoot()
if returnRoot then
    if teleported and originalCFrame then
        returnRoot.AssemblyLinearVelocity = Vector3.zero
        returnRoot.CFrame = originalCFrame
        log("Возврат в исходную точку")
    end
end
