--[[
    GuildCraft.lua
    Main entry point. This file ties everything together and registers
    the slash commands players will type to open the addon.
--]]

-- Create our main addon object using AceAddon.
-- Think of this like a "class" that holds all our addon's functionality.
GuildCraft = LibStub("AceAddon-3.0"):NewAddon("GuildCraft", "AceEvent-3.0", "AceComm-3.0")

-- This runs once when the addon first loads
function GuildCraft:OnInitialize()
    -- Set up our saved variables database with default values
    -- SavedVariables persist between game sessions (defined in .toc)
    GuildCraftDB = GuildCraftDB or {}
    GuildCraftDB.members = GuildCraftDB.members or {}
    GuildCraftDB.lastScan = GuildCraftDB.lastScan or 0
    GuildCraftDB.settings = GuildCraftDB.settings or {
        autoShare = true,         -- automatically share recipes when logging in
        announceInGuild = false,  -- announce in guild chat when you update recipes
    }

    -- Register our chat command. Typing /guildcraft or /gc opens the window.
    SLASH_GUILDCRAFT1 = "/guildcraft"
    SLASH_GUILDCRAFT2 = "/gc"
    SlashCmdList["GUILDCRAFT"] = function(msg)
        GuildCraft:HandleSlashCommand(msg)
    end

    GuildCraft:Print("GuildCraft loaded! Type |cff00ff00/gc|r to open, or |cff00ff00/gc scan|r to scan your professions.")
end

-- This runs when the player enters the world (after loading screens)
function GuildCraft:OnEnable()
    -- Register for guild roster updates so we know when members join/leave
    self:RegisterEvent("GUILD_ROSTER_UPDATE", "OnGuildRosterUpdate")
    -- Register for when we finish loading into the world
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")

    -- Set up our addon communication channel
    -- "GUILD" means messages go to all online guild members
    GuildCraft.Messaging:Initialize()
end

function GuildCraft:OnPlayerEnteringWorld()
    -- Small delay to let everything settle before we auto-share
    -- C_Timer.After waits X seconds then runs the function
    C_Timer.After(5, function()
        if GuildCraftDB.settings.autoShare then
            GuildCraft:Print("Auto-scanning and sharing your professions with the guild...")
            GuildCraft.Scanner:ScanAllProfessions()
        end
    end)
end

function GuildCraft:OnGuildRosterUpdate()
    -- When the roster updates, request data from any new online members
    GuildCraft.Messaging:RequestGuildData()
end

-- Handle slash commands
-- /gc            -> open the main window
-- /gc scan       -> scan your own professions
-- /gc share      -> re-share your data with guild
-- /gc reset      -> clear all stored data
-- /gc help       -> show help text
function GuildCraft:HandleSlashCommand(msg)
    local cmd = strtrim(msg:lower())

    if cmd == "" or cmd == "open" then
        GuildCraft.MainFrame:Toggle()

    elseif cmd == "scan" then
        GuildCraft.Scanner:ScanAllProfessions()
        GuildCraft:Print("Scanning your professions...")

    elseif cmd == "share" then
        GuildCraft.Messaging:ShareMyData()
        GuildCraft:Print("Sharing your profession data with the guild...")

    elseif cmd == "reset" then
        GuildCraftDB.members = {}
        GuildCraft:Print("All stored guild profession data has been cleared.")

    elseif cmd == "help" then
        GuildCraft:Print("GuildCraft commands:")
        GuildCraft:Print("  |cff00ff00/gc|r - Open the main window")
        GuildCraft:Print("  |cff00ff00/gc scan|r - Scan your professions")
        GuildCraft:Print("  |cff00ff00/gc share|r - Re-share your data")
        GuildCraft:Print("  |cff00ff00/gc reset|r - Clear all stored data")

    else
        GuildCraft:Print("Unknown command. Type |cff00ff00/gc help|r for a list of commands.")
    end
end

-- Helper: print a message to chat with our addon prefix in gold
function GuildCraft:Print(msg)
    print("|cffFFD700[GuildCraft]|r " .. tostring(msg))
end
