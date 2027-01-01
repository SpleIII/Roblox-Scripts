-- Авто-сбор лаки блоков для кастомного сервера SpleIII (Jump To Steal Phonks).
-- Тип элемента: Toggle. Работает, пока тумблер включён.
local SpleIII, task, wait, sleep, spawn, delay = ...

local CONFIG = {
    ScanInterval = 0.25,
    WaitLanding = true,
    LandingTolerance = 4,
    TeleportOffset = Vector3.new(0, 3, 4),

    -- Точка за территорией, куда нужно телепортироваться после подбора блока.
    EscapePosition = Vector3.new(97.65412902832031, 1213.7066650390625, 1201.94921875),
    EscapeWait = 0.8,

    UseFilter = true,
    AllowedRarities = {
        Godly = true,
    },
    BlockedRarities = {},
    AllowedMutations = {
        Normal = false,
        Golden = false,
        Diamond = false,
        Ruby = false,
        Neon = true,
    },
    BlockedMutations = {},
    -- Приоритет мутаций: сначала Neon, потом Ruby, потом Diamond.
    MutationPriority = {
        "Neon",
        "Ruby",
        "Diamond",
        "Golden",
        "Normal",
    },
    AllowedNames = {},

    Debug = false,
}

local Players = game:GetService("Players")
local VirtualInputManager = game:GetService("VirtualInputManager")
local localPlayer = Players.LocalPlayer

local function log(...)
    if CONFIG.Debug then
        print("[Phonks]", ...)
    end
end

local function hasAny(set)
    return set ~= nil and next(set) ~= nil
end

local function isAllowed(item)
    if not CONFIG.UseFilter then
        return true
    end

    local rarity = item:GetAttribute("Rarity")
    local mutation = item:GetAttribute("Mutation")
    local name = item:GetAttribute("OriginalName")

    if hasAny(CONFIG.AllowedRarities) and not CONFIG.AllowedRarities[rarity] then
        return false
    end
    if CONFIG.BlockedRarities[rarity] then
        return false
    end
    if hasAny(CONFIG.AllowedMutations) and not CONFIG.AllowedMutations[mutation] then
        return false
    end
    if CONFIG.BlockedMutations[mutation] then
        return false
    end
    if hasAny(CONFIG.AllowedNames) and not CONFIG.AllowedNames[name] then
        return false
    end

    return true
end

local function findLuckyItems()
    local result = {}
    local itemSpawns = workspace:FindFirstChild("ItemSpawns")
    if not itemSpawns then
        return result
    end

    for _, d in ipairs(itemSpawns:GetDescendants()) do
        if d:GetAttribute("IsSpawnedItem") == true
            and d:GetAttribute("IsLuckyBlock") == true then
            table.insert(result, d)
        end
    end

    return result
end

local function isExpired(item)
    local expiresAt = item:GetAttribute("ExpiresAt")
    return type(expiresAt) == "number" and expiresAt < os.time()
end

local function selectBestTarget(items)
    local priority = CONFIG.MutationPriority or {}
    local lowestRank = #priority + 1
    local best = nil
    local bestRank = math.huge

    for _, item in ipairs(items or findLuckyItems()) do
        if isAllowed(item) and not isExpired(item) then
            local mutation = item:GetAttribute("Mutation")
            local rank = lowestRank
            for i, name in ipairs(priority) do
                if name == mutation then
                    rank = i
                    break
                end
            end

            if rank < bestRank then
                best = item
                bestRank = rank
            end
        end
    end

    return best
end

local function findGrabPrompt(item)
    if item:IsA("ProximityPrompt") then
        return item
    end
    return item:FindFirstChildWhichIsA("ProximityPrompt", true)
end

local function findPart(inst)
    if not inst then
        return nil
    end
    if inst:IsA("BasePart") then
        return inst
    end
    if inst:IsA("Model") and inst.PrimaryPart then
        return inst.PrimaryPart
    end
    return inst:FindFirstChildWhichIsA("BasePart", true)
end

local function isLanded(item, prompt)
    if not CONFIG.WaitLanding then
        return true
    end

    local groundY = item:GetAttribute("GroundY")
    local part = findPart(prompt and prompt.Parent) or findPart(item)
    if part and type(groundY) == "number" then
        return part.Position.Y <= groundY + CONFIG.LandingTolerance
    end

    return true
end

local function teleportTo(part)
    local character = localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then
        return false
    end

    local target = part.Position + CONFIG.TeleportOffset
    root.AssemblyLinearVelocity = Vector3.zero
    root.CFrame = CFrame.new(target, part.Position)
    return true
end

local function escapeTerritory()
    if not CONFIG.EscapePosition then
        return false
    end

    local character = localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then
        return false
    end

    root.AssemblyLinearVelocity = Vector3.zero
    root.CFrame = CFrame.new(CONFIG.EscapePosition)
    task.wait(CONFIG.EscapeWait)
    return true
end

local function firePrompt(prompt)
    if type(fireproximityprompt) == "function" then
        local ok = pcall(fireproximityprompt, prompt)
        if ok then
            return true
        end
    end
    if type(getgenv().fireproximityprompt) == "function" then
        local ok = pcall(getgenv().fireproximityprompt, prompt)
        if ok then
            return true
        end
    end
    return false
end

local function pressE()
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
        task.wait(0.08)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
    end)
end

local function isItemGone(item, prompt)
    if item.Parent == nil then
        return true
    end
    local itemSpawns = workspace:FindFirstChild("ItemSpawns")
    if itemSpawns and not item:IsDescendantOf(itemSpawns) then
        return true
    end
    return prompt ~= nil and prompt.Parent == nil
end

local function tryCollect(item)
    if not SpleIII.isActive() then
        return false
    end

    local prompt = findGrabPrompt(item)
    if not prompt then
        return false
    end

    local part = findPart(prompt.Parent) or findPart(item)
    if not part or isExpired(item) or not isLanded(item, prompt) then
        return false
    end

    if not teleportTo(part) then
        return false
    end

    task.wait(0.12)
    if isItemGone(item, prompt) then
        return true
    end

    local fired = firePrompt(prompt)
    if not fired then
        pcall(function()
            prompt.HoldDuration = 0
        end)
        pressE()
    end

    task.wait(0.25)
    return isItemGone(item, prompt)
end

while SpleIII.isActive() do
    local character = localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    if root and humanoid and humanoid.Health > 0 then
        local target = selectBestTarget()
        if target ~= nil and SpleIII.isActive() then
            if tryCollect(target) then
                escapeTerritory()
                log("Блок собран:", tostring(target:GetAttribute("Mutation")),
                    tostring(target:GetAttribute("OriginalName")))
            end
        end
    end

    task.wait(CONFIG.ScanInterval)
end

-- Код после цикла: тумблер выключен, скрипт остановлен.
-- Соединений и временных объектов скрипт не создаёт.
print("[Phonks] Авто-сбор остановлен.")
