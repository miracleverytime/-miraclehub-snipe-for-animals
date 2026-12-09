-- ======================================================================
-- Miracle Hub — core.lua  [Snipe For Animals]
-- Foundation module: services, player refs, Colors, game Data, States.
-- ======================================================================

return function(ctx)
    -- ====================== SERVICES ======================
    local Players           = game:GetService("Players")
    local TweenService      = game:GetService("TweenService")
    local UserInputService  = game:GetService("UserInputService")
    local RunService        = game:GetService("RunService")
    local CollectionService = game:GetService("CollectionService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local TeleportService   = game:GetService("TeleportService")
    local HttpService       = game:GetService("HttpService")

    ctx.Players           = Players
    ctx.TweenService      = TweenService
    ctx.UserInputService  = UserInputService
    ctx.RunService        = RunService
    ctx.CollectionService = CollectionService
    ctx.ReplicatedStorage = ReplicatedStorage
    ctx.TeleportService   = TeleportService
    ctx.HttpService       = HttpService

    -- ====================== PLATFORM DETECTION ======================
    ctx.isMobile = _G._MiracleHubIsMobile
    if ctx.isMobile == nil then
        ctx.isMobile = UserInputService.TouchEnabled
        _G._MiracleHubIsMobile = ctx.isMobile
    end

    -- ====================== PLAYER REFS ======================
    local player    = Players.LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")
    local character = player.Character or player.CharacterAdded:Wait()
    local humanoid  = character:WaitForChild("Humanoid")

    ctx.player    = player
    ctx.playerGui = playerGui
    ctx.character = character
    ctx.humanoid  = humanoid

    -- ====================== SESSION GUARD ======================
    _G._MiracleHubSession = (_G._MiracleHubSession or 0) + 1
    ctx.SESSION = _G._MiracleHubSession

    local existingGui = playerGui:FindFirstChild("MiracleHub")
    if existingGui then existingGui:Destroy() end
    local existingSnipeHud = playerGui:FindFirstChild("MiracleHubSnipeHud")
    if existingSnipeHud then existingSnipeHud:Destroy() end

    -- ====================== COLORS (NEO DEFAULT) ======================
    ctx.Colors = {
        Background = Color3.fromRGB(12, 12, 14),
        BackgroundLight = Color3.fromRGB(20, 20, 24),
        BackgroundLighter = Color3.fromRGB(30, 30, 36),
        Surface = Color3.fromRGB(40, 40, 48),
        SurfaceLight = Color3.fromRGB(55, 55, 65),
        Border = Color3.fromRGB(60, 60, 72),
        BorderLight = Color3.fromRGB(80, 80, 95),
        TextPrimary = Color3.fromRGB(255, 255, 255),
        TextSecondary = Color3.fromRGB(180, 180, 190),
        TextMuted = Color3.fromRGB(120, 120, 135),
        Accent = Color3.fromRGB(200, 200, 210),
        AccentHover = Color3.fromRGB(220, 220, 230),
        ToggleOn = Color3.fromRGB(80, 200, 120),
        ToggleOnDark = Color3.fromRGB(40, 100, 60),
        ToggleOff = Color3.fromRGB(40, 40, 48),
        ToggleKnob = Color3.fromRGB(255, 255, 255),
        SliderTrack = Color3.fromRGB(40, 40, 48),
        SliderFill = Color3.fromRGB(200, 200, 210),
        Success = Color3.fromRGB(50, 255, 100),
        Error = Color3.fromRGB(180, 80, 80),
        Warning = Color3.fromRGB(255, 200, 60),
        Gold = Color3.fromRGB(255, 215, 0),
        Electric = Color3.fromRGB(80, 160, 255),
        Rainbow = Color3.fromRGB(255, 100, 200),
        Frozen = Color3.fromRGB(100, 210, 255),
        BadgeRare = Color3.fromRGB(60, 120, 255),
        BadgeLegend = Color3.fromRGB(200, 100, 255),
    }

    -- ====================== HUB & GAME METADATA ======================
    ctx.GAME_NAME   = "Snipe For Animals"
    ctx.HubVersion  = "v1.0.0"

    -- ====================== NAVIGATION DEFINITION ======================
    ctx.PAGES_CONFIG = {
        { name = "Automation", icon = "rbxassetid://94453083847569",  unicode = "\226\154\153", section = "MAIN" },
        { name = "Inventory",  icon = "rbxassetid://132085929213539", unicode = "\226\151\143", section = "MAIN" },
        { name = "Show",       icon = "rbxassetid://119728161663428", unicode = "\226\151\142", section = "MAIN" },
        { name = "Misc",       icon = "rbxassetid://84735219386165",  unicode = "\226\152\134", section = "MISC" },
        { name = "Settings",   icon = "rbxassetid://70852659887126",  unicode = "\226\154\153", section = "MISC" },
    }

    -- ====================== SEARCH KEYWORDS ======================
    ctx.SEARCH_ITEMS = {
        {"snipe", "Automation"}, {"auto", "Automation"}, {"hunt", "Automation"},
        {"gun", "Automation"}, {"farm", "Automation"}, {"afk", "Automation"},
        {"bounty", "Automation"}, {"quest", "Automation"}, {"reward", "Automation"},
        {"inventory", "Inventory"}, {"sell", "Inventory"}, {"pet", "Inventory"},
        {"equip", "Inventory"}, {"teleport", "Inventory"}, {"shop", "Inventory"},
        {"esp", "Show"}, {"visual", "Show"}, {"highlight", "Show"}, {"bright", "Show"},
        {"walk", "Misc"}, {"speed", "Misc"}, {"fly", "Misc"}, {"jump", "Misc"},
        {"settings", "Settings"}, {"config", "Settings"}, {"ultra", "Settings"},
    }

    -- ====================== ACTIVE LOOPS TRACKING ======================
    ctx.ACTIVE_LOOP_KEYS = {
        "autoSnipe", "autoSell", "autoEquipBest", "autoBuyGun",
        "autoUpgradeFarm", "autoAfkUpgrade", "autoAfkBoost", "autoClaimRewards",
        "espAnimals", "espPlayers",
        "fly", "lockWalkSpeed", "lockJumpPower", "infiniteJump",
        "fullBright", "noFog", "noShadows", "antiAfk",
    }
    ctx.ACTIVE_LOOP_LABELS = {
        autoSnipe         = "Auto Snipe",
        autoSell          = "Auto Sell All",
        autoEquipBest     = "Auto Equip Best",
        autoBuyGun        = "Auto Buy Gun",
        autoUpgradeFarm   = "Auto Upgrade Farm",
        autoAfkUpgrade    = "Auto AFK Upgrade",
        autoAfkBoost      = "Auto AFK Boost",
        autoClaimRewards  = "Auto Claim Rewards",
        espAnimals        = "ESP Animals",
        espPlayers        = "ESP Players",
        fly               = "Fly",
        lockWalkSpeed     = "Lock Walk Speed",
        lockJumpPower     = "Lock Jump Power",
        infiniteJump      = "Infinite Jump",
        fullBright        = "Full Bright",
        noFog             = "No Fog",
        noShadows         = "No Shadows",
        antiAfk           = "Anti AFK",
    }

    -- ====================== GAME DATA ======================
    local Data = {}

    Data.STAGES = {
        { index = 1,  name = "Farm",         startZ = 28,   endZ = 124 },
        { index = 2,  name = "Forest",       startZ = 124,  endZ = 220 },
        { index = 3,  name = "Savanna",      startZ = 220,  endZ = 316 },
        { index = 4,  name = "Jungle",       startZ = 316,  endZ = 412 },
        { index = 5,  name = "Desert",       startZ = 412,  endZ = 508 },
        { index = 6,  name = "Snow",         startZ = 508,  endZ = 604 },
        { index = 7,  name = "Swamp",        startZ = 604,  endZ = 700 },
        { index = 8,  name = "Ocean",        startZ = 700,  endZ = 796 },
        { index = 9,  name = "Deep Sea",     startZ = 796,  endZ = 892 },
        { index = 10, name = "Dino",         startZ = 892,  endZ = 988 },
        { index = 11, name = "Circus",       startZ = 988,  endZ = 1084 },
        { index = 12, name = "Spooky",       startZ = 1084, endZ = 1180 },
        { index = 13, name = "Volcano",      startZ = 1180, endZ = 1276 },
        { index = 14, name = "Sakura",       startZ = 1276, endZ = 1372 },
        { index = 15, name = "Robot City",   startZ = 1372, endZ = 1468 },
        { index = 16, name = "Kingdom",      startZ = 1468, endZ = 1564 },
        { index = 17, name = "Myth",         startZ = 1564, endZ = 1660 },
        { index = 18, name = "Alien Planet", startZ = 1660, endZ = 1756 },
    }

    Data.SNIPE_MODES = {
        "Fast (Stay in Scope)",
        "Cinematic (Full Animation)",
    }

    Data.STAGE_OPTIONS = { "Auto (Max Reach)" }
    for _, st in ipairs(Data.STAGES) do
        table.insert(Data.STAGE_OPTIONS, st.index .. " - " .. st.name)
    end

    Data.TIERS = {
        "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic",
        "Humanoid", "Secret", "Ancient", "Divine", "Ethereal", "Cosmic",
        "Eternal", "Infinite", "Mystery", "Scaled", "Event",
    }

    Data.GUNS = {
        { id = 1,  name = "Sidekick",          price = 0 },
        { id = 2,  name = "Bandit Six",        price = 30 },
        { id = 3,  name = "Thumper",           price = 2000 },
        { id = 4,  name = "Prairie Lever",     price = 25000 },
        { id = 5,  name = "Talon",             price = 300000 },
        { id = 6,  name = "Bushwhacker",       price = 1500000 },
        { id = 7,  name = "Ridgeback",         price = 20000000 },
        { id = 8,  name = "Longhorn",          price = 300000000 },
        { id = 9,  name = "Riptide",           price = 3000000000 },
        { id = 10, name = "Glacier",           price = 40000000000 },
        { id = 11, name = "Stormcaller",       price = 500000000000 },
        { id = 12, name = "Venomfang",         price = 6000000000000 },
        { id = 13, name = "Hexblade",          price = 75000000000000 },
        { id = 14, name = "Overdrive",         price = 750000000000000 },
        { id = 15, name = "Magma Core",        price = 6000000000000000 },
        { id = 16, name = "Sunspear",          price = 40000000000000000 },
        { id = 17, name = "Phoenix",           price = 300000000000000000 },
        { id = 18, name = "Dragonbone",        price = 1500000000000000000 },
        { id = 19, name = "Void Reaper",       price = 6000000000000000000 },
        { id = 20, name = "Celestial Eclipse", price = 20000000000000000000 },
        { id = 24, name = "Abductor",          price = 300000000000000000000 },
    }

    Data.LOCATIONS = {
        ScopeLine = Vector3.new(0, 4, 24),
        SellPad   = Vector3.new(57.48, 4, 8.99),
        GunPad    = Vector3.new(-64.48, 4, 8.99),
    }

    ctx.Data = Data

    -- ====================== REMOTE REFERENCES ======================
    local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
    ctx.Remotes = Remotes
    ctx.PacketRemote = Remotes and Remotes:FindFirstChild("HerdShoot") or nil
    ctx.Networking   = Remotes

    -- ====================== STATES ======================
    ctx.States = {
        -- Snipe Automation
        autoSnipe          = false,
        snipeMode          = "Fast (Stay in Scope)",
        autoStandScopeLine = true,
        snipeStage         = "Auto (Max Reach)",
        snipeDelay         = 4.1,
        selectedTiers      = {},

        -- Economy & Progression
        autoSell           = false,
        sellInterval       = 5,
        autoEquipBest      = false,
        autoBuyGun         = false,
        autoUpgradeFarm    = false,
        autoClaimRewards   = false,

        -- AFK Station
        autoAfkUpgrade     = false,
        autoAfkBoost       = false,

        -- Visuals
        espAnimals         = false,
        espPlayers         = false,
        fullBright         = false,
        brightness         = 5,
        noFog              = false,
        noShadows          = false,

        -- Movement & Misc
        lockWalkSpeed      = false,
        walkSpeed          = 31,
        lockJumpPower      = false,
        jumpPower          = 50,
        infiniteJump       = false,
        fly                = false,
        flySpeed           = 25,
        antiAfk            = true,

        -- Settings
        minimizeToTray     = false,
        showNotifications  = true,
    }

    return ctx
end
