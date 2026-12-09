-- ======================================================================
-- Miracle Hub — logic.lua  [Snipe For Animals]
-- Game logic + automation module.
-- ======================================================================

return function(ctx)
    local Colors            = ctx.Colors
    local States            = ctx.States
    local Data              = ctx.Data
    local player            = ctx.player
    local UserInputService  = ctx.UserInputService
    local RunService        = ctx.RunService
    local CollectionService = ctx.CollectionService
    local ReplicatedStorage = ctx.ReplicatedStorage
    local HttpService       = ctx.HttpService
    local SESSION           = ctx.SESSION

    local Notify   = ctx.UI.Notify
    local humanoid = ctx.humanoid
    local Remotes  = ctx.Remotes

    local Logic = {}

    -- ====================== SHARED MODULE REFS ======================
    local SharedFolder = ReplicatedStorage:WaitForChild("Shared", 10)
    local function safeRequire(inst)
        if not inst then return nil end
        local ok, mod = pcall(require, inst)
        return ok and mod or nil
    end

    local ScopeReach_m  = safeRequire(SharedFolder and SharedFolder:FindFirstChild("ScopeReach"))
    local Herd_m        = safeRequire(SharedFolder and SharedFolder:FindFirstChild("Herd"))
    local Eggs_m        = safeRequire(SharedFolder and SharedFolder:FindFirstChild("Eggs"))
    local Creatures_m   = safeRequire(SharedFolder and SharedFolder:FindFirstChild("Creatures"))
    local Farm_m        = safeRequire(SharedFolder and SharedFolder:FindFirstChild("Farm"))
    local AnimalIndex_m = safeRequire(SharedFolder and SharedFolder:FindFirstChild("AnimalIndex"))
    local WorldEvent_m  = safeRequire(SharedFolder and SharedFolder:FindFirstChild("WorldEvent"))
    local ClientFolder  = player:WaitForChild("PlayerScripts"):FindFirstChild("Client")
    local Inventory_m        = safeRequire(ClientFolder and ClientFolder:FindFirstChild("Inventory"))
    local Scope_m            = safeRequire(ClientFolder and ClientFolder:FindFirstChild("Scope"))
    local ShotCutscene_m     = safeRequire(ClientFolder and ClientFolder:FindFirstChild("ShotCutscene"))
    local ScreenFade_m       = safeRequire(ClientFolder and ClientFolder:FindFirstChild("ScreenFade"))
    local LuckySnipeSwitch_m = safeRequire(ClientFolder and ClientFolder:FindFirstChild("LuckySnipeSwitch"))

    -- ====================== REMOTE REFS ======================
    local function getRemote(name)
        return Remotes and Remotes:FindFirstChild(name) or nil
    end

    local HerdList         = getRemote("HerdList")
    local HerdWatch        = getRemote("HerdWatch")
    local HerdSpawn        = getRemote("HerdSpawn")
    local HerdShoot        = getRemote("HerdShoot")
    local HerdKill         = getRemote("HerdKill")
    local HerdRefused      = getRemote("HerdRefused")
    local ShotFx           = getRemote("ShotFx")
    local ScopeUse         = getRemote("ScopeUse")
    local GunMissing       = getRemote("GunMissing")
    local EggAction        = getRemote("EggAction")
    local GunShopBuy       = getRemote("GunShopBuy")
    local GunShopEquip     = getRemote("GunShopEquip")
    local FarmUpgrade      = getRemote("FarmUpgrade")
    local AfkUpgrade       = getRemote("AfkUpgrade")
    local AfkBoost         = getRemote("AfkBoost")
    local AfkLeave         = getRemote("AfkLeave")
    local Bounty           = getRemote("Bounty")
    local FreeChestClaim   = getRemote("FreeChestClaim")
    local OfflineEarnings  = getRemote("OfflineEarnings")
    local ClaimTrail       = getRemote("ClaimTrail")

    -- ====================== PROXIMITY PROMPT HELPERS ======================
    local _fireprox = fireproximityprompt or function(p)
        p:InputHoldBegin()
        task.wait((p.HoldDuration or 0) + 0.05)
        p:InputHoldEnd()
    end

    function Logic.SafeFirePrompt(prompt)
        pcall(function() _fireprox(prompt) end)
    end

    -- ====================== TELEPORT & POSITION HELPERS ======================
    function Logic.TeleportTo(target)
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return false end
        if typeof(target) == "CFrame" then
            root.CFrame = target
            return true
        elseif typeof(target) == "Vector3" then
            root.CFrame = CFrame.new(target)
            return true
        end
        return false
    end

    function Logic.TeleportToScopeLine()
        local zones = CollectionService:GetTagged("ScopeZone")
        local zone = zones and zones[1]
        if zone and zone:IsA("BasePart") then
            return Logic.TeleportTo(zone.Position + Vector3.new(0, 3.5, 0))
        end
        return Logic.TeleportTo(Data.LOCATIONS.ScopeLine)
    end

    function Logic.TeleportToMyPlot()
        if Farm_m and Farm_m.frontOf then
            local ok, cf = pcall(Farm_m.frontOf, player.UserId)
            if ok and typeof(cf) == "CFrame" then
                return Logic.TeleportTo(cf + Vector3.new(0, 3, 0))
            end
        end
        return false
    end

    function Logic.TeleportToFreeChest()
        local spawnFolder = workspace:FindFirstChild("Spawn")
        local fc = spawnFolder and spawnFolder:FindFirstChild("FreeChest")
        if fc then
            return Logic.TeleportTo(fc:GetPivot().Position + Vector3.new(0, 3, 4))
        end
        return false
    end

    function Logic.TeleportToQuestGiver()
        local spawnFolder = workspace:FindFirstChild("Spawn")
        local qg = spawnFolder and spawnFolder:FindFirstChild("QuestGiver")
        if qg then
            return Logic.TeleportTo(qg:GetPivot().Position + Vector3.new(0, 3, 4))
        end
        return false
    end

    function Logic.TeleportToAfkStation()
        local stations = workspace:FindFirstChild("AfkStations")
        if not stations then return false end
        local fallback = nil
        for _, st in ipairs(stations:GetChildren()) do
            if not fallback then fallback = st end
            if st:GetAttribute("Owner") == player.UserId then
                local origin = st:GetAttribute("Origin")
                if typeof(origin) == "CFrame" then
                    return Logic.TeleportTo(origin.Position + Vector3.new(0, 4, 0))
                end
                return Logic.TeleportTo(st:GetPivot().Position + Vector3.new(0, 4, 0))
            end
        end
        if fallback then
            return Logic.TeleportTo(fallback:GetPivot().Position + Vector3.new(0, 4, 0))
        end
        return false
    end

    -- ====================== GUN & STAGE HELPERS ======================
    function Logic.EnsureGunEquipped()
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hum then return false end

        local equipped = char:FindFirstChildWhichIsA("Tool")
        if equipped and not equipped:GetAttribute("EggTool") then
            return true
        end

        local backpack = player:FindFirstChild("Backpack")
        if backpack then
            for _, tool in ipairs(backpack:GetChildren()) do
                if tool:IsA("Tool") and not tool:GetAttribute("EggTool") then
                    pcall(function() hum:EquipTool(tool) end)
                    task.wait(0.1)
                    return true
                end
            end
        end
        return false
    end

    function Logic.GetMaxReachableStage()
        local stagesFolder = workspace:FindFirstChild("Stages")
        local bestIdx = 1
        for _, st in ipairs(Data.STAGES) do
            local stageModel = stagesFolder and stagesFolder:FindFirstChild("Stage" .. st.index)
            local isOpen = true
            if stageModel and stageModel:GetAttribute("Fogged") == true then
                isOpen = false
            end
            if isOpen then
                local canReach = true
                if ScopeReach_m and ScopeReach_m.canShoot then
                    local ok, res = pcall(ScopeReach_m.canShoot, player, st.startZ + 4)
                    if ok then canReach = res end
                end
                if canReach then
                    bestIdx = st.index
                end
            end
        end
        return bestIdx
    end

    function Logic.GetSelectedStageIndex()
        local sel = States.snipeStage or "Auto (Max Reach)"
        if sel == "Auto (Max Reach)" then
            return Logic.GetMaxReachableStage()
        end
        local num = tonumber(string.match(sel, "^(%d+)"))
        return num or 1
    end

    local function hasAnySelected(tbl)
        if type(tbl) ~= "table" then return false end
        for k, v in pairs(tbl) do
            if type(k) == "number" then
                if type(v) == "string" and v ~= "" then return true end
            elseif v then
                return true
            end
        end
        return false
    end

    local function buildSelectedSet(tbl)
        local set = {}
        local list = {}
        if type(tbl) ~= "table" then return set, list end
        for k, v in pairs(tbl) do
            if type(k) == "number" then
                if type(v) == "string" and v ~= "" and not set[v] then
                    set[v] = true
                    table.insert(list, v)
                end
            elseif v and type(k) == "string" and k ~= "" and not set[k] then
                set[k] = true
                table.insert(list, k)
            end
        end
        return set, list
    end

    local function resolveAnimalTier(animal)
        if type(animal) ~= "table" then return nil end
        if Eggs_m and Eggs_m.info and animal.Name then
            local ok, info = pcall(Eggs_m.info, animal.Name)
            if ok and type(info) == "table" and type(info.tier) == "string" and info.tier ~= "" then
                return info.tier
            end
        end
        if animal.Mystery == true or animal.Name == "Mystery" then
            return "Mystery"
        end
        if Eggs_m and Eggs_m.tierOf and animal.Name then
            local ok, t = pcall(Eggs_m.tierOf, animal.Name)
            if ok and type(t) == "string" and t ~= "" then
                return t
            end
        end
        return nil
    end

    function Logic.PassesAnimalFilter(animal)
        if type(animal) ~= "table" or not animal.Id then return false end
        local selectedSet = buildSelectedSet(States.selectedTiers)
        if next(selectedSet) ~= nil then
            local tier = resolveAnimalTier(animal)
            if not tier or not selectedSet[tier] then
                return false
            end
        end
        return true
    end

    function Logic.GetAnimalValue(animal, liveModel)
        if type(animal) ~= "table" or not animal.Name then return 0, 0 end
        local cash = 0
        if Eggs_m and Eggs_m.petCash then
            local ok, res = pcall(Eggs_m.petCash, animal.Name)
            if ok and type(res) == "number" then
                cash = res
            end
        end

        local tier = resolveAnimalTier(animal)

        local stageIdx = tonumber(animal.Stage) or 1
        if cash <= 0 and (animal.Name == "Mystery" or tier == "Mystery") then
            local stageBase = (Eggs_m and Eggs_m.StageCash and Eggs_m.StageCash[stageIdx]) or stageIdx
            local mult = (Eggs_m and tonumber(Eggs_m.MysteryTimes)) or 5
            cash = stageBase * mult * 10
        end

        local scale = tonumber(animal.Scale or animal.Size)
            or (liveModel and tonumber(liveModel:GetAttribute("Scale")))
            or 1
        if scale and scale > 0 then
            cash = cash * scale
        end

        local tierRank = (tier and Eggs_m and Eggs_m.TierRank and Eggs_m.TierRank[tier]) or 0
        return cash, tierRank
    end

    -- ====================== ACTION HELPERS ======================
    function Logic.SellAllPets()
        if EggAction then
            pcall(function() EggAction:FireServer("SellAll") end)
        end
    end

    function Logic.EquipBestPets()
        if EggAction then
            pcall(function() EggAction:FireServer("EquipBest") end)
        end
    end

    function Logic.ClaimAllRewards()
        if FreeChestClaim and player:GetAttribute("FreeChestClaimed") ~= true then
            pcall(function() FreeChestClaim:FireServer() end)
        end
        if OfflineEarnings then
            pcall(function() OfflineEarnings:FireServer("claim") end)
        end
        if Bounty then
            local raw = player:GetAttribute("DailyQuests")
            if type(raw) == "string" and #raw > 0 then
                local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
                if ok and type(decoded) == "table" and type(decoded.Slots) == "table" then
                    for idx, slot in ipairs(decoded.Slots) do
                        if type(slot) == "table" and (slot.Got or 0) >= (slot.Goal or 1) and not slot.Claimed then
                            pcall(function() Bounty:FireServer("Reward", idx) end)
                        end
                    end
                end
            end
        end
        if ClaimTrail and AnimalIndex_m and AnimalIndex_m.claimable then
            local ok, claimables = pcall(AnimalIndex_m.claimable, player)
            if ok and type(claimables) == "table" then
                for stageName, canClaim in pairs(claimables) do
                    if canClaim then
                        pcall(function() ClaimTrail:FireServer(stageName) end)
                    end
                end
            end
        end
    end

    -- ====================== AUTOMATION LOOPS ======================
    -- 1. Auto Snipe Loop (Dual Mode: Fast Scope / Cinematic + Live HUD Pill + Easy Stop)
    local AUTO_AIM_STEP_NAME = "MiracleHubAutoAim"
    pcall(function() RunService:UnbindFromRenderStep(AUTO_AIM_STEP_NAME) end)

    local TweenService = ctx.TweenService
    local playerGui    = ctx.playerGui

    -- Keep MiracleHub GUI visible during Scope & ShotCutscene (UiState checks UiRole == "Always")
    local function ensureMiracleGuiAlwaysVisible()
        local mhGui = playerGui and playerGui:FindFirstChild("MiracleHub")
        if mhGui and mhGui:GetAttribute("UiRole") ~= "Always" then
            mhGui:SetAttribute("UiRole", "Always")
            if not mhGui.Enabled then
                mhGui.Enabled = true
            end
        end
    end
    ensureMiracleGuiAlwaysVisible()

    local function formatCompactCash(n)
        n = tonumber(n) or 0
        local absN = math.abs(n)
        if absN >= 1e18 then return string.format("%.2fQi", n / 1e18)
        elseif absN >= 1e15 then return string.format("%.2fQa", n / 1e15)
        elseif absN >= 1e12 then return string.format("%.2fT", n / 1e12)
        elseif absN >= 1e9  then return string.format("%.2fB", n / 1e9)
        elseif absN >= 1e6  then return string.format("%.1fM", n / 1e6)
        elseif absN >= 1e3  then return string.format("%.1fK", n / 1e3)
        end
        return tostring(math.floor(n + 0.5))
    end

    local function isCinematicSnipeMode()
        return tostring(States.snipeMode or ""):find("Cinematic", 1, true) ~= nil
    end

    local function getAnimalDisplayMeta(animalName)
        local shown = tostring(animalName or "Unknown")
        local tier  = "Common"
        if Eggs_m then
            if Eggs_m.shown then
                local okS, s = pcall(Eggs_m.shown, animalName)
                if okS and type(s) == "string" and #s > 0 then shown = s end
            end
            if Eggs_m.tierOf then
                local okT, t = pcall(Eggs_m.tierOf, animalName)
                if okT and type(t) == "string" and #t > 0 then tier = t end
            elseif Eggs_m.info then
                local okI, inf = pcall(Eggs_m.info, animalName)
                if okI and type(inf) == "table" and inf.tier then tier = inf.tier end
            end
        end
        local color = Colors.Accent
        if tier == "Mythic" or tier == "Secret" or tier == "Cosmic" or tier == "Eternal" or tier == "Infinite" then
            color = Colors.Rainbow
        elseif tier == "Legendary" or tier == "Divine" or tier == "Ancient" then
            color = Colors.Gold
        elseif tier == "Epic" or tier == "Ethereal" then
            color = Colors.BadgeLegend
        elseif tier == "Rare" then
            color = Colors.Electric
        elseif tier == "Event" or tier == "Mystery" or tier == "Scaled" then
            color = Colors.Frozen
        elseif tier == "Uncommon" then
            color = Colors.Success
        end
        return shown, tier, color
    end

    local nextAllowedShotAt      = 0
    local deadHerdIds            = {}
    local tempSkipUntil          = {}
    local shotStageByHerdId      = {}
    local herdEntriesById        = {}
    local lastStagePollAt        = 0
    local lastPruneAt            = os.clock()

    local currentTarget          = nil
    local currentAimPos          = nil
    local currentAimDir          = nil
    local isAimLocked            = false
    local targetAcquiredAt       = 0
    local wasAutoSniping         = false
    local lastSnipeStageSetting  = nil
    local scopeEnteredInSession  = false
    local lastCinematicFireAt    = 0
    local pressLineSeenAt        = nil
    local sessionCatchCount      = 0
    local sessionCatchCash       = 0
    local lastCaughtText         = "-"

    -- ====================== LIVE SNIPE STATUS HUD PILL ======================
    local oldSnipeHud = playerGui:FindFirstChild("MiracleHubSnipeHud")
    if oldSnipeHud then oldSnipeHud:Destroy() end

    local snipeHudGui = Instance.new("ScreenGui")
    snipeHudGui.Name = "MiracleHubSnipeHud"
    snipeHudGui.ResetOnSpawn = false
    snipeHudGui.IgnoreGuiInset = true
    snipeHudGui.DisplayOrder = 999998
    snipeHudGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    snipeHudGui:SetAttribute("UiRole", "Always")
    snipeHudGui.Enabled = true
    snipeHudGui.Parent = playerGui

    local pillFrame = Instance.new("Frame")
    pillFrame.Name = "StatusPill"
    pillFrame.Visible = false
    pillFrame.AnchorPoint = Vector2.new(0.5, 1)
    pillFrame.Position = UDim2.new(0.5, 0, 1, -14)
    pillFrame.Size = UDim2.fromOffset(ctx.isMobile and 370 or 430, 50)
    pillFrame.BackgroundColor3 = Colors.BackgroundLight
    pillFrame.BackgroundTransparency = 0.08
    pillFrame.BorderSizePixel = 0
    pillFrame.Parent = snipeHudGui

    local pillCorner = Instance.new("UICorner")
    pillCorner.CornerRadius = UDim.new(0, 12)
    pillCorner.Parent = pillFrame

    local pillStroke = Instance.new("UIStroke")
    pillStroke.Color = Colors.BorderLight
    pillStroke.Thickness = 1.2
    pillStroke.Transparency = 0.2
    pillStroke.Parent = pillFrame

    local statusDot = Instance.new("Frame")
    statusDot.Name = "Dot"
    statusDot.AnchorPoint = Vector2.new(0, 0.5)
    statusDot.Position = UDim2.new(0, 14, 0.5, 0)
    statusDot.Size = UDim2.fromOffset(10, 10)
    statusDot.BackgroundColor3 = Colors.Success
    statusDot.BorderSizePixel = 0
    statusDot.Parent = pillFrame

    local dotCorner = Instance.new("UICorner")
    dotCorner.CornerRadius = UDim.new(1, 0)
    dotCorner.Parent = statusDot

    local targetLabel = Instance.new("TextLabel")
    targetLabel.Name = "TargetLabel"
    targetLabel.BackgroundTransparency = 1
    targetLabel.Position = UDim2.fromOffset(32, 6)
    targetLabel.Size = UDim2.new(1, -124, 0, 20)
    targetLabel.Font = Enum.Font.GothamBold
    targetLabel.TextSize = ctx.isMobile and 12 or 13
    targetLabel.TextColor3 = Colors.TextPrimary
    targetLabel.TextXAlignment = Enum.TextXAlignment.Left
    targetLabel.TextTruncate = Enum.TextTruncate.AtEnd
    targetLabel.Text = "Auto Snipe • Initializing..."
    targetLabel.Parent = pillFrame

    local subStatusLabel = Instance.new("TextLabel")
    subStatusLabel.Name = "SubStatusLabel"
    subStatusLabel.BackgroundTransparency = 1
    subStatusLabel.Position = UDim2.fromOffset(32, 26)
    subStatusLabel.Size = UDim2.new(1, -124, 0, 18)
    subStatusLabel.Font = Enum.Font.GothamMedium
    subStatusLabel.TextSize = ctx.isMobile and 11 or 12
    subStatusLabel.TextColor3 = Colors.TextSecondary
    subStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
    subStatusLabel.TextTruncate = Enum.TextTruncate.AtEnd
    subStatusLabel.Text = "Ready • Caught: +0"
    subStatusLabel.Parent = pillFrame

    local stopBtn = Instance.new("TextButton")
    stopBtn.Name = "StopButton"
    stopBtn.AnchorPoint = Vector2.new(1, 0.5)
    stopBtn.Position = UDim2.new(1, -10, 0.5, 0)
    stopBtn.Size = UDim2.fromOffset(76, 32)
    stopBtn.BackgroundColor3 = Colors.Error
    stopBtn.BorderSizePixel = 0
    stopBtn.AutoButtonColor = true
    stopBtn.Font = Enum.Font.GothamBold
    stopBtn.TextSize = 12
    stopBtn.TextColor3 = Colors.TextPrimary
    stopBtn.Text = ctx.isMobile and "STOP" or "STOP [X]"
    stopBtn.Parent = pillFrame

    local stopBtnCorner = Instance.new("UICorner")
    stopBtnCorner.CornerRadius = UDim.new(0, 8)
    stopBtnCorner.Parent = stopBtn

    local function updateSnipeHud(topText, topColor, bottomText, dotColor)
        if not (snipeHudGui.Parent and pillFrame.Parent) then return end
        if not States.autoSnipe then
            pillFrame.Visible = false
            return
        end
        pillFrame.Visible = true
        if topText then targetLabel.Text = topText end
        if topColor then targetLabel.TextColor3 = topColor end
        if bottomText then subStatusLabel.Text = bottomText end
        if dotColor then statusDot.BackgroundColor3 = dotColor end
    end

    local function pulseHuntHitMarker(isHit)
        local huntGui = playerGui and playerGui:FindFirstChild("Hunt")
        local hm = huntGui and huntGui:FindFirstChild("HitMarker")
        if not (hm and TweenService) then return end
        local col = isHit and Color3.new(1, 1, 1) or Color3.fromRGB(255, 70, 70)
        for _, child in ipairs(hm:GetChildren()) do
            if child:IsA("Frame") then
                child.BackgroundColor3 = col
                child.BackgroundTransparency = 0
                local st = child:FindFirstChildOfClass("UIStroke")
                if st then st.Transparency = 0 end
                local ti = TweenInfo.new(isHit and 0.3 or 0.45)
                TweenService:Create(child, ti, { BackgroundTransparency = 1 }):Play()
                if st then
                    TweenService:Create(st, ti, { Transparency = 1 }):Play()
                end
            end
        end
        hm.Size = UDim2.fromOffset(isHit and 58 or 62, isHit and 58 or 62)
        hm.Rotation = 0
        TweenService:Create(hm, TweenInfo.new(0.25, Enum.EasingStyle.Back), {
            Size = UDim2.fromOffset(44, 44),
            Rotation = 0,
        }):Play()
    end

    function Logic.MinimizeMenuOnPC()
        if ctx.isMobile then return end
        task.delay(0.20, function()
            if _G._MiracleHubSession ~= SESSION then return end
            if not States.autoSnipe then return end

            local screenGui = ctx.ScreenGui or (playerGui and playerGui:FindFirstChild("MiracleHub"))
            local mainFrame = ctx.MainFrame or (screenGui and screenGui:FindFirstChild("MainFrame"))
            local pill = screenGui and screenGui:FindFirstChild("MinimizedPill")

            -- Wait out bootstrap's 0.45s restore completion delay if menu was just restored
            if ctx.isMinimized and mainFrame and mainFrame.Visible and not (pill and pill.Visible) then
                task.wait(0.28)
                if _G._MiracleHubSession ~= SESSION or not States.autoSnipe then return end
            end

            if ctx.isMinimized then return end
            if pill and pill.Visible then return end
            if mainFrame and not mainFrame.Visible then return end

            if type(ctx.DoMinimize) == "function" then
                pcall(ctx.DoMinimize)
                if ctx.isMinimized then return end
            end

            local minBtn = ctx.MinimizeButton
            if minBtn then
                if type(firesignal) == "function" then
                    pcall(firesignal, minBtn.MouseButton1Click)
                    if ctx.isMinimized then return end
                end
                if type(getconnections) == "function" then
                    local ok, conns = pcall(getconnections, minBtn.MouseButton1Click)
                    if ok and type(conns) == "table" then
                        for _, c in ipairs(conns) do
                            pcall(function()
                                if c.Fire then
                                    c:Fire()
                                elseif c.Function then
                                    c.Function()
                                end
                            end)
                        end
                        if ctx.isMinimized then return end
                    end
                end
            end

            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendKeyEvent(true, Enum.KeyCode.Insert, false, game)
                task.wait(0.03)
                vim:SendKeyEvent(false, Enum.KeyCode.Insert, false, game)
            end)
        end)
    end

    function Logic.OnAutoSnipeStopped(exitScopeToo)
        wasAutoSniping = false
        scopeEnteredInSession = false
        currentTarget = nil
        currentAimPos = nil
        currentAimDir = nil
        isAimLocked = false
        pressLineSeenAt = nil
        if pillFrame and pillFrame.Parent then
            pillFrame.Visible = false
        end
        if Scope_m and Scope_m.setZoomDrag then
            pcall(Scope_m.setZoomDrag, nil)
        end
        if exitScopeToo and Scope_m and Scope_m.isActive and Scope_m.exit then
            local okA, act = pcall(Scope_m.isActive)
            if okA and act then
                pcall(Scope_m.exit)
            end
        end
        if pillFrame and pillFrame.Parent then
            pillFrame.Visible = false
        end
    end

    function Logic.StopAutoSnipe(reason, exitScopeToo)
        if not States.autoSnipe then return end
        States.autoSnipe = false
        if ctx._setAutoSnipeVisual then
            pcall(ctx._setAutoSnipeVisual, false)
        end
        Logic.OnAutoSnipeStopped(exitScopeToo ~= false)
        if reason then
            Notify("Auto Snipe", reason, Colors.Warning, 3)
        end
    end

    stopBtn.Activated:Connect(function()
        if _G._MiracleHubSession ~= SESSION then return end
        Logic.StopAutoSnipe("Auto Snipe stopped.", true)
    end)

    local snipeKeyConn = UserInputService.InputBegan:Connect(function(input, _processed)
        if _G._MiracleHubSession ~= SESSION then return end
        if not States.autoSnipe then return end
        if UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == Enum.KeyCode.X then
            Logic.StopAutoSnipe("Auto Snipe stopped [X].", true)
        end
    end)

    local scopeChangedConn = nil
    if Scope_m and Scope_m.Changed then
        scopeChangedConn = Scope_m.Changed:Connect(function(active)
            if _G._MiracleHubSession ~= SESSION then
                if scopeChangedConn then scopeChangedConn:Disconnect() end
                return
            end
            if not States.autoSnipe then return end
            if active then
                scopeEnteredInSession = true
                return
            end
            if not scopeEnteredInSession then return end

            local inCutscene = false
            if ShotCutscene_m and ShotCutscene_m.isPlaying then
                local okC, pl = pcall(ShotCutscene_m.isPlaying)
                if okC and pl then inCutscene = true end
            end
            if (os.clock() - lastCinematicFireAt) < 2.4 then
                inCutscene = true
            end

            local inEvent = false
            if WorldEvent_m and WorldEvent_m.active then
                local okE, ev = pcall(WorldEvent_m.active)
                if okE and ev then inEvent = true end
            end

            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            local dead = (not hum) or (hum.Health <= 0)

            if not inCutscene and not inEvent and not dead then
                task.defer(function()
                    local stillCutscene = ShotCutscene_m and ShotCutscene_m.isPlaying and ShotCutscene_m.isPlaying()
                    if States.autoSnipe and not stillCutscene then
                        Logic.StopAutoSnipe("Exited scope — Auto Snipe turned OFF.", false)
                    end
                end)
            end
        end)
    end

    local _getupvalue = (debug and debug.getupvalue) or getupvalue

    local function getScopeInternalState()
        if not (_getupvalue and Scope_m and Scope_m.isActive) then return nil end
        local ok, st = pcall(_getupvalue, Scope_m.isActive, 1)
        if ok and type(st) == "table" and st.head and st.centerYaw then
            return st
        end
        return nil
    end

    local function getHerdViewModelsById()
        local map = {}
        local hv = workspace:FindFirstChild("HerdView")
        if hv then
            for _, m in ipairs(hv:GetChildren()) do
                if m:IsA("Model") then
                    local id = m:GetAttribute("HerdId")
                    if id then
                        map[id] = m
                    end
                end
            end
        end
        return map
    end

    local function computeEntryAimPosition(entry, liveModel, serverNow)
        if liveModel and liveModel.Parent then
            local hb = liveModel:FindFirstChild("Hitbox")
            if hb and hb:IsA("BasePart") then
                return hb.Position
            end
            return liveModel:GetPivot().Position + Vector3.new(0, 2.2, 0)
        end
        if Herd_m and Herd_m.pose then
            local ok, cf = pcall(Herd_m.pose, entry, serverNow or workspace:GetServerTimeNow())
            if ok and typeof(cf) == "CFrame" then
                local h = 5
                if Herd_m.walkHeight and entry.Name then
                    local hOk, hRes = pcall(Herd_m.walkHeight, entry.Name)
                    if hOk and type(hRes) == "number" then h = hRes end
                end
                return cf.Position + Vector3.new(0, h * 0.45, 0)
            end
        end
        return nil
    end

    local function updateScopeZoomForZ(targetZ)
        if not (Scope_m and Scope_m.isActive and Scope_m.isActive() and Scope_m.setZoomDrag) then
            return
        end
        local st = getScopeInternalState()
        local startZ = 24
        local maxTravelZ = nil
        if st and st.head and st.flight and type(st.flyTo) == "number" then
            if type(st.target) == "number" and st.target <= 1.05 then
                pcall(Scope_m.setZoomDrag, 0)
                return
            end
            startZ = st.head.Position.Z
            maxTravelZ = math.max(st.flight.Z * st.flyTo, 1)
        elseif ScopeReach_m and ScopeReach_m.flight and Scope_m.zoomTarget then
            local okZ, zt = pcall(Scope_m.zoomTarget)
            if okZ and type(zt) == "number" then
                local okF, fl = pcall(ScopeReach_m.flight, zt)
                if okF and type(fl) == "number" then
                    maxTravelZ = math.max(fl, 1)
                end
            end
        end
        if not maxTravelZ then return end

        local desiredCamZ = targetZ - 68
        local way = math.clamp((desiredCamZ - startZ) / maxTravelZ, 0, 1)
        pcall(Scope_m.setZoomDrag, way)
    end

    local herdRayParams = RaycastParams.new()
    herdRayParams.FilterType = Enum.RaycastFilterType.Include

    local function isCameraRayHittingModel(targetModel)
        local cam = workspace.CurrentCamera
        local hv = workspace:FindFirstChild("HerdView")
        if not (cam and hv and targetModel and targetModel.Parent) then
            return false
        end
        herdRayParams.FilterDescendantsInstances = { hv }
        local origin = cam.CFrame.Position
        local dir = cam.CFrame.LookVector
        for _ = 1, 4 do
            local res = workspace:Raycast(origin, dir * 4000, herdRayParams)
            if not res then break end
            local hitModel = res.Instance:FindFirstAncestorWhichIsA("Model")
            if hitModel == targetModel then
                return true
            end
            origin = res.Position + dir * 0.08
        end
        return false
    end

    local function triggerNativeHuntFire()
        local huntGui = playerGui and playerGui:FindFirstChild("Hunt")
        local fireBtn = huntGui and huntGui:FindFirstChild("Fire")
        if fireBtn then
            if type(firesignal) == "function" then
                local ok = pcall(firesignal, fireBtn.Activated)
                if ok then return true end
            end
            if type(getconnections) == "function" then
                local ok, conns = pcall(getconnections, fireBtn.Activated)
                if ok and type(conns) == "table" and #conns > 0 then
                    for _, c in ipairs(conns) do
                        pcall(function() c:Fire() end)
                    end
                    return true
                end
            end
        end
        local vimOk, vim = pcall(game.GetService, game, "VirtualInputManager")
        local cam = workspace.CurrentCamera
        if vimOk and vim and cam then
            local vp = cam.ViewportSize
            local cx, cy = math.floor(vp.X * 0.5), math.floor(vp.Y * 0.5)
            local ok = pcall(function()
                vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
                task.wait(0.03)
                vim:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
            end)
            if ok then return true end
        end
        return false
    end

    local function findCutsceneContinuePrompt()
        if not playerGui then return nil end
        for _, sg in ipairs(playerGui:GetChildren()) do
            if sg:IsA("ScreenGui") and sg.Enabled and sg.Name ~= "MiracleHub" and sg.Name ~= "MiracleHubSnipeHud" then
                for _, d in ipairs(sg:GetDescendants()) do
                    if d.Name == "PressLine" and d:IsA("GuiObject") then
                        for _, lbl in ipairs(d:GetDescendants()) do
                            if lbl:IsA("TextLabel") and string.find(string.upper(lbl.Text or ""), "CONTINUE", 1, true) then
                                return d
                            end
                        end
                    end
                end
            end
        end
        return nil
    end

    local function ensureReadyAndScoped()
        ensureMiracleGuiAlwaysVisible()

        if WorldEvent_m and WorldEvent_m.active then
            local okE, active = pcall(WorldEvent_m.active)
            if okE and active then
                updateSnipeHud(
                    "World Event Active • Pausing Snipe",
                    Colors.Warning,
                    string.format("Caught: +%d ($%s)", sessionCatchCount, formatCompactCash(sessionCatchCash)),
                    Colors.Warning
                )
                return false
            end
        end

        if ShotCutscene_m and ShotCutscene_m.isPlaying then
            local okC, playing = pcall(ShotCutscene_m.isPlaying)
            if okC and playing then
                if isCinematicSnipeMode() then
                    updateSnipeHud(
                        "Cutscene Playing • Last: " .. lastCaughtText,
                        Colors.Gold,
                        string.format("Auto-continuing... • Caught: +%d ($%s)", sessionCatchCount, formatCompactCash(sessionCatchCash)),
                        Colors.Gold
                    )
                    local pressLine = findCutsceneContinuePrompt()
                    if pressLine then
                        if not pressLineSeenAt then
                            pressLineSeenAt = os.clock()
                        elseif (os.clock() - pressLineSeenAt) >= 0.5 then
                            pressLineSeenAt = nil
                            pcall(function() pressLine:Destroy() end)
                        end
                    else
                        pressLineSeenAt = nil
                    end
                    return false
                else
                    pressLineSeenAt = nil
                    if ShotCutscene_m.cancel then pcall(ShotCutscene_m.cancel) end
                    if ScreenFade_m and ScreenFade_m.clear then pcall(ScreenFade_m.clear, 0.1) end
                    task.wait(0.15)
                end
            else
                pressLineSeenAt = nil
            end
        end

        if player:GetAttribute("AfkTraining") == true and AfkLeave then
            pcall(function() AfkLeave:FireServer() end)
            task.wait(0.45)
        end

        if not Logic.EnsureGunEquipped() then
            if GunMissing then
                pcall(function() GunMissing:FireServer() end)
                task.wait(0.4)
            end
            Logic.EnsureGunEquipped()
        end

        local isAutoStage = (States.snipeStage or "Auto (Max Reach)") == "Auto (Max Reach)"
        if isAutoStage and ScopeUse then
            local curUse = tonumber(player:GetAttribute("ScopeUse"))
            if curUse and curUse < 0.999 then
                pcall(function() ScopeUse:FireServer(1) end)
                task.wait(0.1)
            end
        end

        if not States.autoSnipe then return false end

        if States.autoStandScopeLine and player:GetAttribute("OnScopeLine") ~= true then
            local linePos, lineFacing = Data.LOCATIONS.ScopeLine, Vector3.new(0, 0, 1)
            if ScopeReach_m and ScopeReach_m.lines and ScopeReach_m.lineOf then
                local okL, lines = pcall(ScopeReach_m.lines)
                if okL and type(lines) == "table" and lines[1] then
                    local okO, p, f = pcall(ScopeReach_m.lineOf, lines[1])
                    if okO and typeof(p) == "Vector3" and typeof(f) == "Vector3" then
                        linePos, lineFacing = p, f
                    end
                end
            end
            Logic.TeleportTo(CFrame.lookAt(linePos + Vector3.new(0, 3.2, 0), linePos + Vector3.new(0, 3.2, 0) + lineFacing))

            local waitStart = os.clock()
            while os.clock() - waitStart < 0.9 do
                if not States.autoSnipe then return false end
                if player:GetAttribute("OnScopeLine") == true then break end
                task.wait(0.08)
            end
        end

        if not States.autoSnipe then return false end

        if Scope_m and Scope_m.isActive then
            local okS, active = pcall(Scope_m.isActive)
            if okS and active then
                scopeEnteredInSession = true
            elseif okS and not active then
                if Scope_m.inScene then
                    local okSc, inSc = pcall(Scope_m.inScene)
                    if okSc and inSc then
                        task.wait(0.2)
                        return false
                    end
                end
                if ShotCutscene_m and ShotCutscene_m.isPlaying then
                    local okPl, pl = pcall(ShotCutscene_m.isPlaying)
                    if okPl and pl then
                        task.wait(0.25)
                        return Scope_m.isActive()
                    end
                end

                local facing = Vector3.new(0, 0, 1)
                if ScopeReach_m and ScopeReach_m.lines and ScopeReach_m.lineOf then
                    local okL, lines = pcall(ScopeReach_m.lines)
                    if okL and type(lines) == "table" and lines[1] then
                        local okO, _, f = pcall(ScopeReach_m.lineOf, lines[1])
                        if okO and typeof(f) == "Vector3" then
                            facing = f
                        end
                    end
                end
                if Scope_m.enter then
                    local okEn, entered = pcall(Scope_m.enter, {
                        yaw = math.atan2(-facing.X, -facing.Z),
                        pitch = math.rad(-4),
                        introDelay = 0,
                    })
                    if okEn and entered then
                        scopeEnteredInSession = true
                    end
                    task.wait(0.15)
                end
            end
        end

        if ScreenFade_m and ScreenFade_m.isBlack and ScreenFade_m.clear then
            local okB, isBlk = pcall(ScreenFade_m.isBlack)
            if okB and isBlk then
                pcall(ScreenFade_m.clear, 0.15)
            end
        end

        return States.autoSnipe == true
    end

    local cachedTierStages = nil
    local function getTierStagesMap()
        if cachedTierStages then return cachedTierStages end
        local map = {}
        if Creatures_m and Creatures_m.index and Eggs_m and Eggs_m.stageOf then
            local ok, list = pcall(Creatures_m.index)
            if ok and type(list) == "table" then
                for _, c in ipairs(list) do
                    if type(c) == "table" and c.tier and c.name then
                        local okS, stg = pcall(Eggs_m.stageOf, c.name)
                        if okS and type(stg) == "number" and stg >= 1 then
                            map[c.tier] = map[c.tier] or {}
                            map[c.tier][stg] = true
                        end
                    end
                end
            end
        end
        cachedTierStages = map
        return map
    end

    local function getCandidateStagesForFilter(maxStage)
        local isAuto = (States.snipeStage or "Auto (Max Reach)") == "Auto (Max Reach)"
        if not isAuto then
            return { maxStage }
        end

        local selectedSet, activeList = buildSelectedSet(States.selectedTiers)
        local candidates = {}
        if #activeList > 0 then
            local tierMap = getTierStagesMap()
            local stageSet = {}
            for _, tierName in ipairs(activeList) do
                if tierName == "Mystery" then
                    for s = 1, maxStage do stageSet[s] = true end
                elseif tierMap[tierName] then
                    for s in pairs(tierMap[tierName]) do
                        if s <= maxStage then
                            stageSet[s] = true
                        end
                    end
                end
            end
            for s = maxStage, 1, -1 do
                if stageSet[s] then
                    table.insert(candidates, s)
                end
            end
        end

        if #candidates == 0 then
            for s = maxStage, 1, -1 do
                table.insert(candidates, s)
            end
        end
        return candidates
    end

    local lastWatchFireAt = 0
    local watchOffset     = 0
    local lastFilterSig   = ""

    local function ensureFilteredStagesWatched(candidates, forceRotate)
        if not HerdWatch or #candidates == 0 then return nil end
        local maxDraw = (Herd_m and tonumber(Herd_m.MaxStagesDrawn)) or 6
        local now = os.clock()
        if not forceRotate and (now - lastWatchFireAt) < 1.2 then
            return nil
        end
        if forceRotate and #candidates > maxDraw then
            watchOffset = (watchOffset + maxDraw) % #candidates
        elseif #candidates <= maxDraw then
            watchOffset = 0
        end

        local batch = {}
        for i = 1, math.min(#candidates, maxDraw) do
            local idx = ((watchOffset + i - 1) % #candidates) + 1
            table.insert(batch, candidates[idx])
        end
        lastWatchFireAt = now
        pcall(function() HerdWatch:FireServer(batch) end)
        return batch[1]
    end

    local function pollReachableStages()
        if not HerdList then return end
        local maxStage = Logic.GetSelectedStageIndex()
        local isAuto = (States.snipeStage or "Auto (Max Reach)") == "Auto (Max Reach)"
        local _, activeList = buildSelectedSet(States.selectedTiers)
        local stagesToPoll = (#activeList > 0 or not isAuto)
            and getCandidateStagesForFilter(maxStage)
            or nil

        if not stagesToPoll then
            stagesToPoll = {}
            for sIdx = maxStage, 1, -1 do
                table.insert(stagesToPoll, sIdx)
            end
        end

        local pending = 0
        local results = {}
        local totalCount = 0
        for _, sIdx in ipairs(stagesToPoll) do
            pending = pending + 1
            task.spawn(function()
                local ok, list = pcall(HerdList.InvokeServer, HerdList, sIdx)
                if ok and type(list) == "table" then
                    results[sIdx] = list
                    totalCount = totalCount + #list
                end
                pending = pending - 1
            end)
        end

        local t0 = os.clock()
        while pending > 0 and (os.clock() - t0) < 0.85 do
            task.wait(0.03)
        end

        local fresh = {}
        for sIdx, list in pairs(results) do
            for _, entry in ipairs(list) do
                if type(entry) == "table" and entry.Id then
                    entry.Stage = entry.Stage or sIdx
                    fresh[entry.Id] = entry
                end
            end
        end
        if next(fresh) ~= nil or next(results) ~= nil then
            herdEntriesById = fresh
        end
        lastStagePollAt = os.clock()
        return stagesToPoll, totalCount
    end

    local function selectBestTarget()
        local now = os.clock()
        local serverNow = workspace:GetServerTimeNow()
        local laneLimitX = ((Herd_m and tonumber(Herd_m.LeftX)) or 37) - 1.2
        local modelsById = getHerdViewModelsById()

        local isAuto = (States.snipeStage or "Auto (Max Reach)") == "Auto (Max Reach)"
        local wantedStage = Logic.GetSelectedStageIndex()
        local curId = currentTarget and currentTarget.Id or nil

        local bestEntry = nil
        local bestModel = nil
        local bestCash = -1
        local bestTierRank = -1
        local bestStage = -1
        local bestStick = -1
        local bestCenterScore = -math.huge

        for id, entry in pairs(herdEntriesById) do
            local stg = tonumber(entry.Stage) or 1
            local stageAllowed = isAuto and (stg <= wantedStage) or (stg == wantedStage)
            if stageAllowed
                and not deadHerdIds[id]
                and (tempSkipUntil[id] or 0) <= now
                and Logic.PassesAnimalFilter(entry)
            then
                local poseNow = nil
                local poseSoon = nil
                if Herd_m and Herd_m.pose then
                    local ok1, cf1 = pcall(Herd_m.pose, entry, serverNow)
                    local ok2, cf2 = pcall(Herd_m.pose, entry, serverNow + 0.18)
                    if ok1 then poseNow = cf1 end
                    if ok2 then poseSoon = cf2 end
                end

                if poseNow and poseSoon then
                    local pos = poseNow.Position
                    local futPos = poseSoon.Position
                    local inOpenLane = math.abs(pos.X) <= laneLimitX and math.abs(futPos.X) <= (laneLimitX + 0.8)
                    if inOpenLane then
                        local inRange = true
                        if ScopeReach_m and ScopeReach_m.canShoot then
                            local rOk1, r1 = pcall(ScopeReach_m.canShoot, player, pos.Z + 0.35)
                            local rOk2, r2 = pcall(ScopeReach_m.canShoot, player, futPos.Z + 0.35)
                            if rOk1 and rOk2 then
                                inRange = r1 and r2
                            elseif rOk1 then
                                inRange = r1
                            end
                        end

                        if inRange then
                            local liveModel = modelsById[id]
                            local cash, tierRank = Logic.GetAnimalValue(entry, liveModel)
                            local stick = (id == curId) and 1 or 0
                            local centerScore = -math.abs(pos.X)

                            local isBetter = false
                            if cash ~= bestCash then
                                isBetter = cash > bestCash
                            elseif tierRank ~= bestTierRank then
                                isBetter = tierRank > bestTierRank
                            elseif stg ~= bestStage then
                                isBetter = stg > bestStage
                            elseif stick ~= bestStick then
                                isBetter = stick > bestStick
                            else
                                isBetter = centerScore > bestCenterScore
                            end

                            if isBetter then
                                bestEntry       = entry
                                bestModel       = liveModel
                                bestCash        = cash
                                bestTierRank    = tierRank
                                bestStage       = stg
                                bestStick       = stick
                                bestCenterScore = centerScore
                            end
                        end
                    end
                else
                    deadHerdIds[id] = now
                end
            end
        end

        return bestEntry, bestCash, bestModel
    end

    RunService:BindToRenderStep(AUTO_AIM_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function(dt)
        if _G._MiracleHubSession ~= SESSION then
            pcall(function() RunService:UnbindFromRenderStep(AUTO_AIM_STEP_NAME) end)
            return
        end
        if not States.autoSnipe or not currentTarget then
            isAimLocked = false
            return
        end
        if not (Scope_m and Scope_m.isActive and Scope_m.isActive()) then
            isAimLocked = false
            return
        end
        if Scope_m.inScene and Scope_m.inScene() then
            isAimLocked = false
            return
        end
        if ShotCutscene_m and ShotCutscene_m.isPlaying and ShotCutscene_m.isPlaying() then
            isAimLocked = false
            return
        end

        local cam = workspace.CurrentCamera
        if not cam then
            isAimLocked = false
            return
        end

        local liveModel = nil
        local hv = workspace:FindFirstChild("HerdView")
        if hv then
            for _, m in ipairs(hv:GetChildren()) do
                if m:IsA("Model") and m:GetAttribute("HerdId") == currentTarget.Id then
                    liveModel = m
                    break
                end
            end
        end

        local aimPos = computeEntryAimPosition(currentTarget, liveModel, workspace:GetServerTimeNow())
        if not aimPos then
            isAimLocked = false
            return
        end
        currentAimPos = aimPos

        local camPos = cam.CFrame.Position
        local delta = aimPos - camPos
        if delta.Magnitude < 1 or delta.Z <= 2.5 then
            isAimLocked = false
            return
        end

        local desiredDir = delta.Unit
        if not currentAimDir then
            currentAimDir = cam.CFrame.LookVector
        end

        local alpha = 1 - math.exp(-22 * math.clamp(dt, 0.001, 0.1))
        local blended = currentAimDir:Lerp(desiredDir, alpha)
        currentAimDir = blended.Magnitude > 0.001 and blended.Unit or desiredDir

        local dot = currentAimDir:Dot(desiredDir)
        if dot >= 0.9993 then
            currentAimDir = desiredDir
            isAimLocked = true
        else
            isAimLocked = false
        end

        local st = getScopeInternalState()
        if st then
            local rawYaw = math.atan2(-currentAimDir.X, -currentAimDir.Z)
            local diffYaw = ((rawYaw - st.centerYaw + math.pi) % (2 * math.pi)) - math.pi
            st.yaw = st.centerYaw + math.clamp(diffYaw, -math.rad(89), math.rad(89))
            st.pitch = math.clamp(math.asin(math.clamp(currentAimDir.Y, -0.98, 0.98)), -1.52, 1.52)
            st.lagYaw = 0
            st.lagPitch = 0
        end

        cam.CFrame = CFrame.lookAt(camPos, camPos + currentAimDir * 100)
    end)

    local killConn, refusedConn, spawnConn

    if HerdSpawn then
        spawnConn = HerdSpawn.OnClientEvent:Connect(function(entry)
            if _G._MiracleHubSession ~= SESSION then
                if spawnConn then spawnConn:Disconnect() end
                return
            end
            if type(entry) == "table" and entry.Id then
                herdEntriesById[entry.Id] = entry
            end
        end)
    end

    if HerdKill then
        killConn = HerdKill.OnClientEvent:Connect(function(herdId, shooterId, animalName, size, mutation, mystery)
            if _G._MiracleHubSession ~= SESSION then
                if killConn then killConn:Disconnect() end
                return
            end
            if herdId then
                deadHerdIds[herdId] = os.clock()
                herdEntriesById[herdId] = nil
                if currentTarget and currentTarget.Id == herdId then
                    currentTarget = nil
                    isAimLocked = false
                end
            end
            if shooterId == player.UserId then
                local killedStage = (herdId and shotStageByHerdId[herdId]) or Logic.GetSelectedStageIndex()
                local lockDur = States.snipeDelay or 4.1
                if Herd_m and Herd_m.killLockFor then
                    local ok, res = pcall(Herd_m.killLockFor, false, killedStage, false, size or 1, mutation, mystery == true)
                    if ok and type(res) == "number" then
                        lockDur = math.max(lockDur, res + 0.15)
                    end
                end
                nextAllowedShotAt = os.clock() + lockDur

                local cashVal = Logic.GetAnimalValue({
                    Name  = animalName,
                    Stage = killedStage,
                    Scale = size or 1,
                })
                local shownName, tierName, tierColor = getAnimalDisplayMeta(animalName)
                sessionCatchCount = sessionCatchCount + 1
                sessionCatchCash  = sessionCatchCash + (cashVal or 0)
                lastCaughtText    = string.format("%s ($%s)", shownName, formatCompactCash(cashVal))

                if States.autoSnipe and not isCinematicSnipeMode() then
                    pulseHuntHitMarker(true)
                    local tags = {}
                    if type(mutation) == "string" and #mutation > 0 then
                        table.insert(tags, mutation)
                    end
                    if type(size) == "number" and size > 1.05 then
                        table.insert(tags, string.format("%.1fx", size))
                    end
                    local tagStr = #tags > 0 and (" • " .. table.concat(tags, " ")) or ""
                    Notify(
                        string.format("Caught #%d • %s", sessionCatchCount, tierName),
                        string.format("%s%s — $%s/s", shownName, tagStr, formatCompactCash(cashVal)),
                        tierColor,
                        3
                    )
                end
            end
        end)
    end

    if HerdRefused then
        refusedConn = HerdRefused.OnClientEvent:Connect(function(herdId, reason)
            if _G._MiracleHubSession ~= SESSION then
                if refusedConn then refusedConn:Disconnect() end
                return
            end
            local now = os.clock()
            if States.autoSnipe and reason ~= "Wait" then
                pulseHuntHitMarker(false)
            end
            if reason == "Wait" then
                nextAllowedShotAt = math.max(nextAllowedShotAt, now + 0.45)
            elseif reason == "Gone" or reason == "Yours" or reason == "Tutorial" then
                if herdId then
                    deadHerdIds[herdId] = now
                    herdEntriesById[herdId] = nil
                    if currentTarget and currentTarget.Id == herdId then
                        currentTarget = nil
                        isAimLocked = false
                    end
                end
                nextAllowedShotAt = math.max(nextAllowedShotAt, now + 0.2)
            elseif reason == "Line" then
                if States.autoStandScopeLine then
                    Logic.TeleportToScopeLine()
                end
                nextAllowedShotAt = math.max(nextAllowedShotAt, now + 0.45)
            elseif reason == "Far" then
                if herdId then
                    tempSkipUntil[herdId] = now + 2.0
                    if currentTarget and currentTarget.Id == herdId then
                        currentTarget = nil
                        isAimLocked = false
                    end
                end
                nextAllowedShotAt = math.max(nextAllowedShotAt, now + 0.25)
            elseif reason == "Loading" then
                nextAllowedShotAt = math.max(nextAllowedShotAt, now + 0.5)
            elseif reason == "Event" then
                nextAllowedShotAt = math.max(nextAllowedShotAt, now + 1.5)
            end
        end)
    end

    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoSnipe and HerdList and HerdShoot then
                if not wasAutoSniping then
                    wasAutoSniping = true
                    scopeEnteredInSession = false
                    sessionCatchCount = 0
                    sessionCatchCash = 0
                    lastCaughtText = "-"
                    pillFrame.Visible = true
                end
                pcall(function()
                    local now = os.clock()
                    if now - lastPruneAt > 30 then
                        lastPruneAt = now
                        for id, ts in pairs(deadHerdIds) do
                            if now - ts > 60 then deadHerdIds[id] = nil end
                        end
                        for id, untilTs in pairs(tempSkipUntil) do
                            if now > untilTs then tempSkipUntil[id] = nil end
                        end
                        shotStageByHerdId = {}
                    end

                    if not ensureReadyAndScoped() then
                        task.wait(0.2)
                        return
                    end

                    if lastSnipeStageSetting ~= States.snipeStage then
                        lastSnipeStageSetting = States.snipeStage
                        lastStagePollAt = 0
                        watchOffset = 0
                    end

                    local _, activeTiers = buildSelectedSet(States.selectedTiers)
                    local filterSig = table.concat(activeTiers, ",") .. "|" .. tostring(States.snipeStage)
                    if lastFilterSig ~= filterSig then
                        lastFilterSig = filterSig
                        lastStagePollAt = 0
                        lastWatchFireAt = 0
                        watchOffset = 0
                    end

                    if (os.clock() - lastStagePollAt) >= 0.6 or next(herdEntriesById) == nil then
                        pollReachableStages()
                    end
                    if not States.autoSnipe then return end

                    local best, bestCash, bestModel = selectBestTarget()
                    local remCooldown = math.max(0, nextAllowedShotAt - os.clock())
                    local caughtSummary = string.format(
                        "Caught: +%d ($%s)",
                        sessionCatchCount,
                        formatCompactCash(sessionCatchCash)
                    )

                    if best then
                        if not currentTarget or currentTarget.Id ~= best.Id then
                            currentTarget = best
                            isAimLocked = false
                            targetAcquiredAt = os.clock()
                        end

                        local aimPos = computeEntryAimPosition(best, bestModel, workspace:GetServerTimeNow())
                        if aimPos then
                            updateScopeZoomForZ(aimPos.Z)
                        end

                        local shownName, tierName, tierColor = getAnimalDisplayMeta(best.Name)
                        local topHud = string.format(
                            "Target: %s [%s] • $%s",
                            shownName,
                            string.upper(tierName),
                            formatCompactCash(bestCash)
                        )
                        if remCooldown > 0.05 then
                            updateSnipeHud(
                                topHud,
                                tierColor,
                                string.format("Cooldown %.1fs • %s", remCooldown, caughtSummary),
                                Colors.Gold
                            )
                        else
                            updateSnipeHud(
                                topHud,
                                tierColor,
                                string.format("%s • %s", isAimLocked and "Locked On — Firing!" or "Aiming...", caughtSummary),
                                Colors.Success
                            )
                        end

                        local readyToFire = remCooldown <= 0
                        local elapsedLock = os.clock() - targetAcquiredAt
                        local cinematic = isCinematicSnipeMode()

                        if readyToFire then
                            if cinematic then
                                local modelReady = bestModel ~= nil and isAimLocked and isCameraRayHittingModel(bestModel)
                                if modelReady then
                                    shotStageByHerdId[best.Id] = tonumber(best.Stage) or Logic.GetSelectedStageIndex()
                                    lastCinematicFireAt = os.clock()
                                    nextAllowedShotAt = os.clock() + 1.1
                                    if not triggerNativeHuntFire() then
                                        local firePos = currentAimPos or aimPos or Vector3.new(0, best.Y or 0, best.Z or 44)
                                        local useLucky = LuckySnipeSwitch_m and LuckySnipeSwitch_m.isOn and LuckySnipeSwitch_m.isOn() or false
                                        if ShotFx then pcall(function() ShotFx:FireServer(firePos) end) end
                                        pcall(function() HerdShoot:FireServer(best.Id, useLucky == true) end)
                                    end
                                elseif elapsedLock >= 1.8 then
                                    -- Fallback if 3D model hasn't streamed into HerdView yet so it never stalls
                                    local firePos = currentAimPos or aimPos or Vector3.new(0, best.Y or 0, best.Z or 44)
                                    local useLucky = false
                                    if LuckySnipeSwitch_m and LuckySnipeSwitch_m.isOn then
                                        local okL, resL = pcall(LuckySnipeSwitch_m.isOn)
                                        if okL and type(resL) == "boolean" then useLucky = resL end
                                    end
                                    shotStageByHerdId[best.Id] = tonumber(best.Stage) or Logic.GetSelectedStageIndex()
                                    if ShotFx then pcall(function() ShotFx:FireServer(firePos) end) end
                                    pulseHuntHitMarker(true)
                                    nextAllowedShotAt = os.clock() + 0.85
                                    pcall(function() HerdShoot:FireServer(best.Id, useLucky) end)
                                end
                            else
                                local aimReady = isAimLocked or (elapsedLock >= 0.75)
                                if aimReady then
                                    local firePos = currentAimPos or aimPos or Vector3.new(0, best.Y or 0, best.Z or 44)
                                    local useLucky = false
                                    if LuckySnipeSwitch_m and LuckySnipeSwitch_m.isOn then
                                        local okL, resL = pcall(LuckySnipeSwitch_m.isOn)
                                        if okL and type(resL) == "boolean" then
                                            useLucky = resL
                                        end
                                    end

                                    shotStageByHerdId[best.Id] = tonumber(best.Stage) or Logic.GetSelectedStageIndex()
                                    if ShotFx then
                                        pcall(function() ShotFx:FireServer(firePos) end)
                                    end
                                    pulseHuntHitMarker(true)
                                    nextAllowedShotAt = os.clock() + 0.85
                                    pcall(function() HerdShoot:FireServer(best.Id, useLucky) end)
                                end
                            end
                        end
                    else
                        currentTarget = nil
                        isAimLocked = false
                        local maxStage = Logic.GetSelectedStageIndex()
                        local isAuto = (States.snipeStage or "Auto (Max Reach)") == "Auto (Max Reach)"
                        local focusStage = maxStage
                        if #activeTiers > 0 or not isAuto then
                            local cands = getCandidateStagesForFilter(maxStage)
                            local shouldRotate = (lastWatchFireAt > 0) and ((os.clock() - lastWatchFireAt) >= 1.5)
                            local watchedPrimary = ensureFilteredStagesWatched(cands, shouldRotate)
                            if watchedPrimary then
                                focusStage = watchedPrimary
                                lastStagePollAt = 0
                            elseif cands[1] then
                                focusStage = cands[1]
                            end
                        end

                        local stInfo = Data.STAGES[focusStage]
                        if stInfo then
                            updateScopeZoomForZ((stInfo.startZ + stInfo.endZ) * 0.5)
                        end
                        local scanMsg = #activeTiers > 0
                            and ("Scanning [" .. table.concat(activeTiers, ", ") .. "]...")
                            or "Scanning reachable lanes..."
                        updateSnipeHud(
                            scanMsg,
                            Colors.TextSecondary,
                            (remCooldown > 0.05 and string.format("Cooldown %.1fs • ", remCooldown) or "") .. caughtSummary,
                            remCooldown > 0.05 and Colors.Gold or Colors.Electric
                        )
                    end
                end)
                task.wait(0.08)
            else
                if wasAutoSniping then
                    Logic.OnAutoSnipeStopped(false)
                end
                task.wait(0.25)
            end
        end
        pcall(function() RunService:UnbindFromRenderStep(AUTO_AIM_STEP_NAME) end)
        Logic.OnAutoSnipeStopped(false)
        if snipeHudGui and snipeHudGui.Parent then
            snipeHudGui:Destroy()
        end
        if snipeKeyConn then snipeKeyConn:Disconnect() end
        if scopeChangedConn then scopeChangedConn:Disconnect() end
        if killConn then killConn:Disconnect() end
        if refusedConn then refusedConn:Disconnect() end
        if spawnConn then spawnConn:Disconnect() end
    end)

    -- 2. Auto Sell All Loop
    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoSell and EggAction then
                pcall(function()
                    local sellableCount = 0
                    if Inventory_m and Inventory_m.state and type(Inventory_m.state.Pets) == "table" then
                        for _, pet in ipairs(Inventory_m.state.Pets) do
                            if not pet.Equipped and not pet.NoSell then
                                sellableCount = sellableCount + 1
                            end
                        end
                    else
                        sellableCount = 1
                    end
                    if sellableCount > 0 then
                        EggAction:FireServer("SellAll")
                    end
                end)
                task.wait(math.max(States.sellInterval or 5, 1))
            else
                task.wait(0.5)
            end
        end
    end)

    -- 3. Auto Equip Best Loop
    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoEquipBest and EggAction then
                pcall(function() EggAction:FireServer("EquipBest") end)
                task.wait(5)
            else
                task.wait(0.5)
            end
        end
    end)

    -- 4. Auto Buy Next Gun Loop
    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoBuyGun and GunShopBuy then
                pcall(function()
                    local money = player:GetAttribute("Money") or 0
                    local ownedRaw = tostring(player:GetAttribute("OwnedGuns") or "")
                    local ownedSet = {}
                    for idStr in string.gmatch(ownedRaw, "%d+") do
                        ownedSet[tonumber(idStr)] = true
                    end

                    local bestGun = nil
                    for _, g in ipairs(Data.GUNS) do
                        if not ownedSet[g.id] and money >= g.price then
                            if not bestGun or g.price > bestGun.price then
                                bestGun = g
                            end
                        end
                    end

                    if bestGun then
                        GunShopBuy:FireServer(bestGun.id)
                        task.wait(0.2)
                        if GunShopEquip then
                            GunShopEquip:FireServer(bestGun.id)
                        end
                        Notify("Auto Buy Gun", "Bought & Equipped: " .. bestGun.name, Colors.Success, 4)
                    end
                end)
                task.wait(3)
            else
                task.wait(0.5)
            end
        end
    end)

    -- 5. Auto Upgrade Farm Loop
    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoUpgradeFarm and FarmUpgrade and Farm_m and Farm_m.Prices then
                pcall(function()
                    local lvl = player:GetAttribute("FarmLevel") or 1
                    local nextPrice = Farm_m.Prices[lvl + 1]
                    local money = player:GetAttribute("Money") or 0
                    if nextPrice and money >= nextPrice then
                        FarmUpgrade:FireServer()
                        Notify("Auto Farm", "Upgraded Farm to Level " .. tostring(lvl + 1), Colors.Success, 4)
                    end
                end)
                task.wait(4)
            else
                task.wait(0.5)
            end
        end
    end)

    -- 6. Auto AFK Station (Upgrade + Boost)
    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoAfkUpgrade and AfkUpgrade then
                pcall(function() AfkUpgrade:FireServer() end)
            end
            if States.autoAfkBoost and AfkBoost then
                pcall(function() AfkBoost:FireServer() end)
            end
            task.wait((States.autoAfkUpgrade or States.autoAfkBoost) and 2 or 0.5)
        end
    end)

    -- 7. Auto Claim Rewards Loop
    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoClaimRewards then
                Logic.ClaimAllRewards()
                task.wait(10)
            else
                task.wait(0.5)
            end
        end
    end)

    -- ====================== ESP (ANIMALS & PLAYERS) ======================
    local ESP_TAG = "MiracleHubESP"

    local function clearHighlights(container)
        if not container then return end
        for _, d in ipairs(container:GetDescendants()) do
            if d:IsA("Highlight") and d.Name == ESP_TAG then
                d:Destroy()
            end
        end
    end

    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            local hv = workspace:FindFirstChild("HerdView")
            if States.espAnimals and hv then
                for _, model in ipairs(hv:GetChildren()) do
                    if model:IsA("Model") and model:GetAttribute("HerdId") then
                        if not model:FindFirstChild(ESP_TAG) then
                            local hl = Instance.new("Highlight")
                            hl.Name = ESP_TAG
                            hl.FillColor = Colors.Gold
                            hl.OutlineColor = Color3.new(1, 1, 1)
                            hl.FillTransparency = 0.5
                            hl.OutlineTransparency = 0
                            hl.Parent = model
                        end
                    end
                end
            elseif hv then
                clearHighlights(hv)
            end

            if States.espPlayers then
                for _, p in ipairs(ctx.Players:GetPlayers()) do
                    if p ~= player and p.Character and not p.Character:FindFirstChild(ESP_TAG) then
                        local hl = Instance.new("Highlight")
                        hl.Name = ESP_TAG
                        hl.FillColor = Colors.Electric
                        hl.OutlineColor = Color3.new(1, 1, 1)
                        hl.FillTransparency = 0.5
                        hl.OutlineTransparency = 0
                        hl.Parent = p.Character
                    end
                end
            else
                for _, p in ipairs(ctx.Players:GetPlayers()) do
                    if p.Character then
                        local old = p.Character:FindFirstChild(ESP_TAG)
                        if old then old:Destroy() end
                    end
                end
            end

            task.wait(0.75)
        end
        clearHighlights(workspace:FindFirstChild("HerdView"))
    end)

    -- ====================== VISUALS + MOVEMENT LOCK (GENERIC) ======================
    RunService.Heartbeat:Connect(function()
        local lighting = game:GetService("Lighting")
        if not Logic._lightingDefaults then
            Logic._lightingDefaults = {
                Brightness = lighting.Brightness,
                Ambient = lighting.Ambient,
                OutdoorAmbient = lighting.OutdoorAmbient,
                FogStart = lighting.FogStart,
                FogEnd = lighting.FogEnd,
                GlobalShadows = lighting.GlobalShadows,
            }
        end
        local defaults = Logic._lightingDefaults
        if States.fullBright then
            lighting.Brightness = States.brightness
            lighting.Ambient = Color3.fromRGB(255, 255, 255)
            lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        else
            lighting.Brightness = defaults.Brightness
            lighting.Ambient = defaults.Ambient
            lighting.OutdoorAmbient = defaults.OutdoorAmbient
        end
        if States.noFog then
            lighting.FogEnd = 100000
            lighting.FogStart = 100000
        else
            lighting.FogEnd = defaults.FogEnd
            lighting.FogStart = defaults.FogStart
        end
        if States.noShadows then
            lighting.GlobalShadows = false
        else
            lighting.GlobalShadows = defaults.GlobalShadows
        end

        if humanoid and not Logic._humanoidDefaults then
            Logic._humanoidDefaults = {
                WalkSpeed = humanoid.WalkSpeed,
                JumpPower = humanoid.UseJumpPower and humanoid.JumpPower or nil,
                JumpHeight = (not humanoid.UseJumpPower) and humanoid.JumpHeight or nil,
                UseJumpPower = humanoid.UseJumpPower,
            }
        end
        local humDefaults = Logic._humanoidDefaults

        if States.lockWalkSpeed and humanoid then
            humanoid.WalkSpeed = States.walkSpeed
        elseif humanoid and humDefaults then
            humanoid.WalkSpeed = humDefaults.WalkSpeed
        end

        if States.lockJumpPower and humanoid then
            if humanoid.UseJumpPower then
                humanoid.JumpPower = States.jumpPower
            else
                humanoid.JumpHeight = (States.jumpPower * States.jumpPower) / (2 * 196.2)
            end
        elseif humanoid and humDefaults then
            if humanoid.UseJumpPower and humDefaults.JumpPower then
                humanoid.JumpPower = humDefaults.JumpPower
            elseif not humanoid.UseJumpPower and humDefaults.JumpHeight then
                humanoid.JumpHeight = humDefaults.JumpHeight
            end
        end
    end)

    -- ====================== FLY (GENERIC) ======================
    local flyBody = nil
    RunService.Heartbeat:Connect(function()
        if States.fly and player.Character then
            local root = player.Character:FindFirstChild("HumanoidRootPart")
            if root then
                if not flyBody or not flyBody.Parent then
                    flyBody = Instance.new("BodyVelocity")
                    flyBody.MaxForce = Vector3.new(1e6, 1e6, 1e6)
                    flyBody.Parent = root
                end
                local vel = Vector3.new()
                local cam = game:GetService("Workspace").CurrentCamera
                local cf = cam.CFrame
                if not ctx.isMobile then
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then vel += cf.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then vel -= cf.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then vel -= cf.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then vel += cf.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then vel += Vector3.new(0, 1, 0) end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then vel -= Vector3.new(0, 1, 0) end
                end
                flyBody.Velocity = vel.Magnitude > 0 and vel.Unit * States.flySpeed or Vector3.new()
            end
        else
            if flyBody then flyBody:Destroy() flyBody = nil end
        end
    end)

    -- Infinite jump
    UserInputService.JumpRequest:Connect(function()
        if States.infiniteJump and humanoid then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)

    -- ====================== ANTI AFK (GENERIC) ======================
    local VirtualUser = game:GetService("VirtualUser")
    Logic._antiAfkStats = {
        lastTriggerTime = 0,
        triggerCount    = 0,
        lastMethod      = "none",
        active          = false,
        nextTriggerIn   = 60,
        skippedActive   = 0,
    }
    local _afkStats = Logic._antiAfkStats
    local _lastRealInput = os.clock()
    local _IDLE_THRESHOLD = 300

    UserInputService.InputBegan:Connect(function(input, processed)
        local t = input.UserInputType
        if t == Enum.UserInputType.Keyboard
            or t == Enum.UserInputType.MouseButton1
            or t == Enum.UserInputType.MouseButton2
            or t == Enum.UserInputType.MouseButton3
            or t == Enum.UserInputType.Touch
            or t == Enum.UserInputType.Gamepad1 then
            _lastRealInput = os.clock()
        end
    end)

    UserInputService.InputChanged:Connect(function(input, processed)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseMovement
            or t == Enum.UserInputType.MouseWheel
            or t == Enum.UserInputType.Touch then
            _lastRealInput = os.clock()
        end
    end)

    local VIM = nil
    pcall(function() VIM = game:GetService("VirtualInputManager") end)

    local function TriggerAntiAfk()
        local success = false
        if VIM then
            pcall(function()
                VIM:SendKeyEvent(true,  Enum.KeyCode.LeftShift, false, game)
                task.wait(0.05)
                VIM:SendKeyEvent(false, Enum.KeyCode.LeftShift, false, game)
                success = true
                _afkStats.lastMethod = "VirtualInputManager"
            end)
        end
        if not success then
            pcall(function()
                local cam = workspace.CurrentCamera
                if cam then
                    if VirtualUser.CaptureController then
                        VirtualUser:CaptureController()
                    end
                    VirtualUser:Button2Down(Vector2.new(0, 0), cam.CFrame)
                    task.wait(0.05)
                    VirtualUser:Button2Up(Vector2.new(0, 0), cam.CFrame)
                    success = true
                    _afkStats.lastMethod = "VirtualUser.Button2"
                end
            end)
        end
        if success then
            _afkStats.lastTriggerTime = os.clock()
            _afkStats.triggerCount    = _afkStats.triggerCount + 1
        end
    end

    local ANTI_AFK_INTERVAL = 60
    task.spawn(function()
        _afkStats.active = true
        local countdown  = ANTI_AFK_INTERVAL

        while _G._MiracleHubSession == SESSION do
            task.wait(1)
            if States.antiAfk then
                countdown = countdown - 1
                _afkStats.nextTriggerIn = math.max(countdown, 0)
                if countdown <= 0 then
                    countdown = ANTI_AFK_INTERVAL
                    local idleSec = os.clock() - _lastRealInput
                    if idleSec >= _IDLE_THRESHOLD then
                        TriggerAntiAfk()
                    else
                        _afkStats.skippedActive = _afkStats.skippedActive + 1
                    end
                end
            else
                countdown = ANTI_AFK_INTERVAL
                _afkStats.nextTriggerIn = ANTI_AFK_INTERVAL
            end
        end
        _afkStats.active = false
    end)

    player.Idled:Connect(function()
        if States.antiAfk then
            TriggerAntiAfk()
        end
    end)

    ctx._triggerAntiAfk = TriggerAntiAfk

    -- ====================== CHARACTER RESPAWN HANDLER ======================
    player.CharacterAdded:Connect(function(char)
        ctx.character = char
        humanoid = char:WaitForChild("Humanoid")
        ctx.humanoid = humanoid
        flyBody = nil
        Logic._humanoidDefaults = nil
    end)

    ctx.Logic = Logic
    return ctx
end
