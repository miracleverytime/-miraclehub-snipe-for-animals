-- ======================================================================
-- Miracle Hub — pages.lua  [Snipe For Animals]
-- All page builders registered via ctx.registerPage.
-- ======================================================================

return function(ctx)
    local Colors = ctx.Colors
    local States = ctx.States
    local Data   = ctx.Data
    local player = ctx.player

    local UI    = ctx.UI
    local Logic = ctx.Logic

    local Notify                = UI.Notify
    local CreateSectionCard     = UI.CreateSectionCard
    local CreateSubHeader       = UI.CreateSubHeader
    local CreateToggle          = UI.CreateToggle
    local CreateSlider          = UI.CreateSlider
    local CreateActionButton    = UI.CreateActionButton
    local CreateDropdown        = UI.CreateDropdown
    local CreateMultiSelect     = UI.CreateMultiSelect
    local CreateInfoText        = UI.CreateInfoText
    local CreateStatRow         = UI.CreateStatRow

    -- ====================== PAGE 1: AUTOMATION ======================
    ctx.registerPage("Automation", function()
        local _, snipeContent = CreateSectionCard(" Auto Snipe", 1, Colors.Success)
        local _, _, setAutoSnipeVisual = CreateToggle(snipeContent, "Auto Snipe Animals", "autoSnipe",
            "Auto opens scope, aims at highest-value reachable animal & shoots",
            function(state)
                if state then
                    if Logic.MinimizeMenuOnPC then
                        Logic.MinimizeMenuOnPC()
                    end
                elseif Logic.OnAutoSnipeStopped then
                    Logic.OnAutoSnipeStopped(true)
                end
            end)
        ctx._setAutoSnipeVisual = setAutoSnipeVisual
        CreateDropdown(snipeContent, "Snipe Mode", Data.SNIPE_MODES, "snipeMode")
        CreateInfoText(snipeContent, "Quick Stop",
            "Click [STOP] on the scope bar, press [X], or step off the line to stop.")
        CreateToggle(snipeContent, "Auto Stand at Scope Line", "autoStandScopeLine",
            "Moves you onto the Scope Zone if required by the server")
        CreateDropdown(snipeContent, "Target Stage", Data.STAGE_OPTIONS, "snipeStage")
        CreateMultiSelect(snipeContent, "Filter Tiers (Empty = All)", Data.TIERS, "selectedTiers")
        CreateSlider(snipeContent, "Shot Cooldown (KillLock = 4s)", 0.4, 10.0, "snipeDelay", "s")

        local _, ecoContent = CreateSectionCard(" Economy & Progression", 2, Colors.Gold)
        CreateToggle(ecoContent, "Auto Sell All Pets", "autoSell",
            "Sells unequipped & unlocked pets automatically")
        CreateSlider(ecoContent, "Sell Interval", 1, 30, "sellInterval", "s")
        CreateToggle(ecoContent, "Auto Equip Best Pets", "autoEquipBest")
        CreateToggle(ecoContent, "Auto Buy & Equip Next Gun", "autoBuyGun")
        CreateToggle(ecoContent, "Auto Upgrade Farm", "autoUpgradeFarm")
        CreateToggle(ecoContent, "Auto Claim Rewards", "autoClaimRewards",
            "Claims Free Chest, Offline Earnings, Daily Bounties & Trails")

        local _, afkContent = CreateSectionCard(" AFK Station", 3, Colors.Electric)
        CreateToggle(afkContent, "Auto Upgrade AFK Target", "autoAfkUpgrade")
        CreateToggle(afkContent, "Auto AFK Boost", "autoAfkBoost")
    end)

    -- ====================== PAGE 2: INVENTORY ======================
    ctx.registerPage("Inventory", function()
        local _, statusContent = CreateSectionCard(" Player Stats", 1, Colors.Accent)
        CreateStatRow(statusContent, "Caught", tostring(player:GetAttribute("Caught") or 0), Colors.Success)
        CreateStatRow(statusContent, "Farm Level", tostring(player:GetAttribute("FarmLevel") or 1), Colors.Gold)
        CreateStatRow(statusContent, "Gun ID", tostring(player:GetAttribute("GunId") or 1), Colors.Electric)
        CreateStatRow(statusContent, "AFK Level", tostring(player:GetAttribute("AfkTargetLevel") or 1), Colors.Frozen)

        local _, actContent = CreateSectionCard(" Quick Actions", 2, Colors.Gold)
        CreateActionButton(actContent, "Sell All Pets", function()
            Logic.SellAllPets()
            Notify("Inventory", "Sell All sent!", Colors.Success, 3)
        end, Colors.Success)
        CreateActionButton(actContent, "Equip Best Pets", function()
            Logic.EquipBestPets()
            Notify("Inventory", "Equip Best sent!", Colors.Electric, 3)
        end, Colors.Electric)
        CreateActionButton(actContent, "Claim All Rewards (Chest / Offline / Bounty)", function()
            Logic.ClaimAllRewards()
            Notify("Rewards", "Claimed available rewards!", Colors.Gold, 3)
        end, Colors.Gold)

        local _, tpContent = CreateSectionCard(" Teleports", 3, Colors.Electric)
        CreateActionButton(tpContent, "Teleport to Scope Line", function()
            Logic.TeleportToScopeLine()
        end, Colors.Success)
        CreateActionButton(tpContent, "Teleport to My Farm Plot", function()
            if not Logic.TeleportToMyPlot() then
                Notify("Teleport", "Farm plot not found!", Colors.Error, 3)
            end
        end, Colors.Gold)
        CreateActionButton(tpContent, "Teleport to Sell Shop", function()
            Logic.TeleportTo(Data.LOCATIONS.SellPad)
        end, Colors.Electric)
        CreateActionButton(tpContent, "Teleport to Gun Shop", function()
            Logic.TeleportTo(Data.LOCATIONS.GunPad)
        end, Colors.Electric)
        CreateActionButton(tpContent, "Teleport to Free Chest", function()
            Logic.TeleportToFreeChest()
        end, Colors.Warning)
        CreateActionButton(tpContent, "Teleport to Quest Giver", function()
            Logic.TeleportToQuestGiver()
        end, Colors.Accent)
        CreateActionButton(tpContent, "Teleport to AFK Station", function()
            Logic.TeleportToAfkStation()
        end, Colors.Frozen)
    end)

    -- ====================== PAGE 3: SHOW ======================
    ctx.registerPage("Show", function()
        local _, visContent = CreateSectionCard(" Visuals", 1, Colors.Electric)
        CreateToggle(visContent, "Full Bright", "fullBright")
        CreateSlider(visContent, "Brightness", 1, 10, "brightness")
        CreateToggle(visContent, "No Fog", "noFog")
        CreateToggle(visContent, "No Shadows", "noShadows")

        local _, espContent = CreateSectionCard(" ESP", 2, Colors.Accent)
        CreateToggle(espContent, "ESP Animals (HerdView)", "espAnimals")
        CreateToggle(espContent, "ESP Players", "espPlayers")
    end)

    -- ====================== PAGE 4: MISC (GENERIC) ======================
    ctx.registerPage("Misc", function()
        local _, moveContent = CreateSectionCard(" Movement", 1, Colors.Electric)
        CreateToggle(moveContent, "Lock WalkSpeed", "lockWalkSpeed")
        CreateSlider(moveContent, "WalkSpeed", 1, 500, "walkSpeed")
        CreateToggle(moveContent, "Lock JumpPower", "lockJumpPower")
        CreateSlider(moveContent, "JumpPower", 1, 500, "jumpPower")
        CreateToggle(moveContent, "Infinite Jump", "infiniteJump")

        local _, flyContent = CreateSectionCard(" Fly", 2, Colors.TextSecondary)
        CreateInfoText(flyContent, "Controls", "[F] Toggle Fly | [W/A/S/D] Move | [Space] Up | [Ctrl] Down")
        local _, _, setFlyVisual = CreateToggle(flyContent, "Fly", "fly",
            "Hold WASD to fly, Space=up, Ctrl=down",
            function(state)
                if ctx.ToggleFly then
                    ctx.ToggleFly(state)
                else
                    Notify("Misc", "Fly " .. (state and "ON" or "OFF"), state and Colors.Success or Colors.TextMuted)
                end
            end)
        ctx._setFlyVisual = setFlyVisual
        CreateSlider(flyContent, "Fly Speed", 1, 300, "flySpeed")

        local _, afkMisc = CreateSectionCard(" Anti-AFK", 3, Colors.Success)
        CreateToggle(afkMisc, "Anti-AFK Enabled", "antiAfk")
    end)

    -- ====================== PAGE 5: SETTINGS ======================
    ctx.registerPage("Settings", function()
        local _, genContent = CreateSectionCard(" General", 1, Colors.Accent)
        CreateToggle(genContent, "Show Notifications", "showNotifications")
        CreateToggle(genContent, "Minimize to Tray (close button)", "minimizeToTray")

        if ctx.UltraLow then
            CreateActionButton(genContent, "Enable Ultra Low Graphics", function()
                ctx.UltraLow.Apply()
            end, Colors.Warning)
        end
    end)

    return ctx
end
