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
    local Farm_m        = safeRequire(SharedFolder and SharedFolder:FindFirstChild("Farm"))
    local AnimalIndex_m = safeRequire(SharedFolder and SharedFolder:FindFirstChild("AnimalIndex"))
    local ClientFolder  = player:WaitForChild("PlayerScripts"):FindFirstChild("Client")
    local Inventory_m   = safeRequire(ClientFolder and ClientFolder:FindFirstChild("Inventory"))

    -- ====================== REMOTE REFS ======================
    local function getRemote(name)
        return Remotes and Remotes:FindFirstChild(name) or nil
    end

    local HerdList         = getRemote("HerdList")
    local HerdShoot        = getRemote("HerdShoot")
    local HerdKill         = getRemote("HerdKill")
    local HerdRefused      = getRemote("HerdRefused")
    local ShotFx           = getRemote("ShotFx")
    local ScopeUse         = getRemote("ScopeUse")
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
                    local ok, res = pcall(ScopeReach_m.canShoot, player, st.startZ + 16)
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
        for _, v in pairs(tbl) do
            if v then return true end
        end
        return false
    end

    function Logic.PassesAnimalFilter(animal)
        if type(animal) ~= "table" or not animal.Id then return false end
        if hasAnySelected(States.selectedTiers) then
            local info = Eggs_m and Eggs_m.info and Eggs_m.info(animal.Name)
            local tier = info and info.tier
            if not tier or not States.selectedTiers[tier] then
                return false
            end
        end
        return true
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
    -- 1. Auto Snipe Loop (KillLock + HerdKill/HerdRefused aware)
    local nextAllowedShotAt = 0
    local skippedHerdIds = {}
    local killConn, refusedConn

    if HerdKill then
        killConn = HerdKill.OnClientEvent:Connect(function(herdId, shooterId, _animalName, size, mutation)
            if _G._MiracleHubSession ~= SESSION then
                if killConn then killConn:Disconnect() end
                return
            end
            if herdId then
                skippedHerdIds[herdId] = true
            end
            if shooterId == player.UserId then
                local lockDur = States.snipeDelay or 4.1
                if Herd_m and Herd_m.killLockFor then
                    local ok, res = pcall(Herd_m.killLockFor, false, Logic.GetSelectedStageIndex(), false, size or 1, mutation)
                    if ok and type(res) == "number" then
                        lockDur = math.max(lockDur, res + 0.3)
                    end
                end
                nextAllowedShotAt = os.clock() + lockDur
            end
        end)
    end

    if HerdRefused then
        refusedConn = HerdRefused.OnClientEvent:Connect(function(herdId, reason)
            if _G._MiracleHubSession ~= SESSION then
                if refusedConn then refusedConn:Disconnect() end
                return
            end
            if reason == "Wait" then
                nextAllowedShotAt = math.max(nextAllowedShotAt, os.clock() + 1.0)
            elseif reason == "Gone" or reason == "Yours" or reason == "Tutorial" then
                if herdId then skippedHerdIds[herdId] = true end
                nextAllowedShotAt = os.clock() + 0.35
            elseif reason == "Line" then
                if States.autoStandScopeLine then
                    Logic.TeleportToScopeLine()
                end
                nextAllowedShotAt = os.clock() + 0.5
            elseif reason == "Far" then
                if herdId then skippedHerdIds[herdId] = true end
                nextAllowedShotAt = os.clock() + 0.35
            end
        end)
    end

    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoSnipe and HerdList and HerdShoot then
                local now = os.clock()
                if now < nextAllowedShotAt then
                    task.wait(math.min(nextAllowedShotAt - now, 0.25))
                else
                    pcall(function()
                        if player:GetAttribute("AfkTraining") == true and AfkLeave then
                            AfkLeave:FireServer()
                            task.wait(0.45)
                        end
                        Logic.EnsureGunEquipped()
                        if States.autoStandScopeLine and player:GetAttribute("OnScopeLine") ~= true then
                            Logic.TeleportToScopeLine()
                            task.wait(0.35)
                        end

                        local isAuto = (States.snipeStage or "Auto (Max Reach)") == "Auto (Max Reach)"
                        local startStage = Logic.GetSelectedStageIndex()
                        local endStage = isAuto and 1 or startStage
                        local target, targetStage = nil, startStage

                        for sIdx = startStage, endStage, -1 do
                            local ok, list = pcall(HerdList.InvokeServer, HerdList, sIdx)
                            if ok and type(list) == "table" then
                                for _, animal in ipairs(list) do
                                    if not skippedHerdIds[animal.Id] and Logic.PassesAnimalFilter(animal) then
                                        local z = animal.Z or Data.STAGES[sIdx].startZ
                                        local inRange = true
                                        if ScopeReach_m and ScopeReach_m.canShoot then
                                            local rOk, rRes = pcall(ScopeReach_m.canShoot, player, z)
                                            if rOk then inRange = rRes end
                                        end
                                        if inRange then
                                            target = animal
                                            targetStage = sIdx
                                            break
                                        end
                                    end
                                end
                            end
                            if target then break end
                        end

                        if target then
                            local z = target.Z or Data.STAGES[targetStage].startZ
                            if ScopeUse then
                                local zoom = (ScopeReach_m and ScopeReach_m.zoomOf and ScopeReach_m.zoomOf(player))
                                    or player:GetAttribute("ScopeZoom")
                                    or 10
                                pcall(function() ScopeUse:FireServer(zoom) end)
                            end
                            if ShotFx then
                                pcall(function() ShotFx:FireServer(Vector3.new(0, target.Y or 0, z)) end)
                            end
                            nextAllowedShotAt = os.clock() + math.max(States.snipeDelay or 4.1, 0.4)
                            pcall(function() HerdShoot:FireServer(target.Id) end)
                        else
                            nextAllowedShotAt = os.clock() + 0.5
                        end
                    end)
                end
            else
                task.wait(0.3)
            end
        end
        if killConn then killConn:Disconnect() end
        if refusedConn then refusedConn:Disconnect() end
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
