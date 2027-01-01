-- Телепорт к Winning-части Stage_25 и возврат обратно для кастомного сервера SpleIII.
-- Тип элемента: Toggle. Пока тумблер включён — персонаж находится у WinPart,
-- при выключении возвращается в исходную точку, коллизия персонажа восстанавливается.
local SpleIII, task, wait, sleep, spawn, delay = ...

local CONFIG = {
    -- Путь: Workspace.Map.Stage_25.Win.WinPart.TouchInterest.
    -- TouchInterest — не BasePart, поэтому берём его родителя WinPart.
    TargetMapName = "Map",
    TargetStageName = "Stage_25",
    TargetFolderName = "Win",
    TargetPartName = "WinPart",

    -- Смещение относительно WinPart (над поверхностью, чтобы не застрять в детали).
    TeleportOffset = Vector3.new(0, 3, 0),

    -- Выключать коллизию у модели персонажа при включении тумблера.
    DisableCharacterCollision = true,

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

local function saveAndDisableCollision(character, savedCollision)
    if not character or not CONFIG.DisableCharacterCollision then
        return
    end

    for _, d in ipairs(character:GetDescendants()) do
        if d:IsA("BasePart") and savedCollision[d] == nil then
            savedCollision[d] = d.CanCollide
            pcall(function()
                d.CanCollide = false
            end)
        end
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

local root, character = getRoot()
if root then
    originalCFrame = root.CFrame
    saveAndDisableCollision(character, savedCollision)

    local targetPart = getTargetPart()
    if targetPart then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(targetPart.Position + CONFIG.TeleportOffset)
        teleported = true
        log("Телепорт к", targetPart:GetFullName())
    else
        log("WinPart не найден, телепорт не выполнен")
    end
else
    log("Персонаж/HumanoidRootPart не найден")
end

while SpleIII.isActive() do
    task.wait(0.25)
end

-- Код после выключения тумблера: возвращаем персонажа и коллизию.
restoreCollision(savedCollision)

local returnRoot = getRoot()
if returnRoot then
    if teleported and originalCFrame then
        returnRoot.AssemblyLinearVelocity = Vector3.zero
        returnRoot.CFrame = originalCFrame
        log("Возврат в исходную точку")
    end
end
