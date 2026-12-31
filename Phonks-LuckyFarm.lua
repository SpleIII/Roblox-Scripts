-- Jump To Steal Phonks — авто-фарм подходящих лаки блоков (часть 1).
-- Сканирует Workspace.ItemSpawns, выбирает блоки по атрибутам
-- (Rarity / Mutation / OriginalName), телепортируется к упавшему блоку
-- и активирует его ProximityPrompt (GrabPrompt).

local CONFIG = {
    -- Включить авто-фарм сразу после запуска скрипта.
    -- Остановить можно в консоли: getgenv().PhonksLuckyFarmEnabled = false
    EnabledByDefault = true,

    -- Интервал между проверками появления/приземления блоков.
    ScanInterval = 0.25,

    -- Ждать, пока блок упадёт на землю (по атрибуту GroundY), прежде чем лететь к нему.
    WaitLanding = true,
    LandingTolerance = 4,

    -- Куда телепортировать HumanoidRootPart относительно блока.
    TeleportOffset = Vector3.new(0, 3, 4),

    -- Точка за территорией: после подбора блока телепортируемся сюда,
    -- чтобы игра засчитала предмет.
    EscapePosition = Vector3.new(97.65412902832031, 1213.7066650390625, 1201.94921875),
    EscapeWait = 0.8,

    -- Фильтр подходящих блоков.
    -- Пустая таблица = не ограничивать по этому полю.
    UseFilter = true,
    AllowedRarities = {
        Godly = true,
    },
    BlockedRarities = {
        -- Common = true,
    },
    AllowedMutations = {
        -- true = подбирать, false = пропускать. Можно выключать по одной.
        Normal = false,
        Golden = false,
        Diamond = true,
        Ruby = true,
        Neon = true,
    },
    BlockedMutations = {
        -- Например: Neon = true, -- дополнительно запретить мутацию
    },
    -- Приоритет мутаций: чем выше в списке, тем раньше выбирается блок.
    -- Если на карте есть Neon и Diamond — сначала берём Neon.
    MutationPriority = {
        "Neon",
        "Diamond",
        "Ruby",
        "Golden",
        "Normal",
    },
    AllowedNames = {
        -- ["Godly Lucky Block"] = true,
    },

    Debug = true,
}

-- Одноразовый режим: установи getgenv().PhonksLuckyFarmOneShot = true
-- перед запуском — скрипт соберёт один подходящий блок и завершится.
local oneShot = getgenv().PhonksLuckyFarmOneShot == true
getgenv().PhonksLuckyFarmOneShot = nil

getgenv().PhonksLuckyFarmEnabled = CONFIG.EnabledByDefault

local Players = game:GetService("Players")
local VirtualInputManager = game:GetService("VirtualInputManager")
local localPlayer = Players.LocalPlayer

local function log(...)
    if CONFIG.Debug then
        print("[LuckyFarm]", ...)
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

    log("Выхожу за территорию...")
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
    local prompt = findGrabPrompt(item)
    if not prompt then
        return false
    end

    local part = findPart(prompt.Parent) or findPart(item)
    if not part then
        return false
    end

    if not isLanded(item, prompt) then
        return false
    end

    if isExpired(item) then
        return false
    end

    log(
        "Найден:",
        tostring(item:GetAttribute("OriginalName")),
        "| Rarity:", tostring(item:GetAttribute("Rarity")),
        "| Mutation:", tostring(item:GetAttribute("Mutation"))
    )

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
    local collected = isItemGone(item, prompt)
    if collected then
        log("Забрал:", tostring(item:GetAttribute("OriginalName")))
    end
    return collected
end

log("Авто-фарм запущен. Остановить: getgenv().PhonksLuckyFarmEnabled = false")

local oneShotTarget = nil
if oneShot then
    log("Одноразовый режим: ищу один подходящий блок.")
end

while getgenv().PhonksLuckyFarmEnabled do
    local character = localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    if root and humanoid and humanoid.Health > 0 then
        if oneShot then
            -- В одноразовом режиме держим одну цель и не переключаемся на другие,
            -- пока она не исчезнет после сбора.
            if oneShotTarget ~= nil
                and (oneShotTarget.Parent == nil or isExpired(oneShotTarget)) then
                oneShotTarget = nil
            end

            if oneShotTarget == nil then
                oneShotTarget = selectBestTarget()
                if oneShotTarget ~= nil then
                    log(
                        "Выбрана цель:",
                        tostring(oneShotTarget:GetAttribute("OriginalName")),
                        "| Rarity:", tostring(oneShotTarget:GetAttribute("Rarity")),
                        "| Mutation:", tostring(oneShotTarget:GetAttribute("Mutation"))
                    )
                end
            end

            if oneShotTarget ~= nil then
                if tryCollect(oneShotTarget) or oneShotTarget.Parent == nil then
                    escapeTerritory()
                    log("Одноразовый сбор завершён.")
                    break
                end
            end
        else
            local target = selectBestTarget()
            if target ~= nil and getgenv().PhonksLuckyFarmEnabled then
                if tryCollect(target) then
                    escapeTerritory()
                    log("Блок собран.")
                end
            end
        end
    end

    task.wait(CONFIG.ScanInterval)
end

log("Авто-фарм остановлен.")
