--[[
    Core\Messaging.lua
    Handles all addon-to-addon communication between guild members.
    
    WoW allows addons to send messages to each other using:
      C_ChatInfo.SendAddonMessage(prefix, message, channel, target)
    
    Channel options:
      "GUILD"   - sends to all online guild members
      "WHISPER" - sends to a specific player
      "PARTY"   - sends to your party
      "RAID"    - sends to your raid
    
    The "prefix" is a unique identifier for your addon (max 16 chars).
    WoW limits message size to 255 bytes, so large data must be chunked.
    
    We use AceComm-3.0 which handles:
      - Registering the addon prefix automatically
      - Splitting large messages into chunks
      - Reassembling chunks on the receiving end
      - Compression (via AceSerializer + LibDeflate if available)
--]]

GuildCraft.Messaging = {}
local Msg = GuildCraft.Messaging

-- Our unique addon message prefix (max 16 characters)
local ADDON_PREFIX = "GuildCraft"

-- Message type identifiers
local MSG_SHARE_DATA    = "SHARE"    -- "Here is my profession data"
local MSG_REQUEST_DATA  = "REQUEST"  -- "Please send me your profession data"
local MSG_PING          = "PING"     -- "Is anyone out there?"

function Msg:Initialize()
    -- Register our prefix with WoW so we can receive messages
    -- Without this, WoW will silently drop our addon messages
    if not C_ChatInfo.RegisterAddonMessagePrefix(ADDON_PREFIX) then
        GuildCraft:Print("|cffFF0000Warning:|r Could not register addon prefix. Messaging disabled.")
        return
    end

    -- Register the AceComm message handler
    -- AceComm is mixed into GuildCraft in GuildCraft.lua, so we call it on GuildCraft
    GuildCraft:RegisterComm(ADDON_PREFIX, function(prefix, message, channel, sender)
        Msg:OnMessageReceived(prefix, message, channel, sender)
    end)

    GuildCraft:Print("Messaging system initialized.")
end

-- Send our own profession data to the entire guild
function Msg:ShareMyData()
    local playerName = UnitName("player")
    local playerRealm = GetRealmName():gsub("%s+", "")
    local memberKey = GuildCraft.Database:MakeKey(playerName, playerRealm)
    local myData = GuildCraft.Database:GetMemberData(memberKey)

    if not myData then
        GuildCraft:Print("No profession data found. Run |cff00ff00/gc scan|r first.")
        return
    end

    -- Serialize our data table into a string that can be transmitted
    -- AceSerializer turns a Lua table into a compact string
    local serialized = GuildCraft:Serialize(MSG_SHARE_DATA, myData)

    -- Send to guild. AceComm handles chunking if the message is too large.
    GuildCraft:SendCommMessage(ADDON_PREFIX, serialized, "GUILD")
end

-- Broadcast a request asking all online guild members to send their data
function Msg:RequestGuildData()
    -- Only request if we're actually in a guild
    if not IsInGuild() then return end

    local serialized = GuildCraft:Serialize(MSG_REQUEST_DATA, {
        requester = UnitName("player")
    })
    GuildCraft:SendCommMessage(ADDON_PREFIX, serialized, "GUILD")
end

-- Called when we receive a message from another GuildCraft user
-- @param prefix   The addon prefix (always "GuildCraft" for us)
-- @param message  The raw message string
-- @param channel  "GUILD", "WHISPER", etc.
-- @param sender   The player who sent it, e.g. "Playername-Realm"
function Msg:OnMessageReceived(prefix, message, channel, sender)
    -- Don't process our own messages
    local myName = UnitName("player")
    local myRealm = GetRealmName():gsub("%s+", "")
    local myKey = myName .. "-" .. myRealm

    -- WoW may send sender as just "Name" or "Name-Realm" depending on context
    if sender == myName or sender == myKey then return end

    -- Deserialize the message back into Lua values
    -- AceSerializer:Deserialize returns: success (bool), messageType, data
    local success, msgType, data = GuildCraft:Deserialize(message)
    if not success then
        -- Failed to deserialize - message might be corrupted or from an older version
        return
    end

    if msgType == MSG_SHARE_DATA then
        -- Another player is sharing their profession data with us
        self:HandleSharedData(sender, data)

    elseif msgType == MSG_REQUEST_DATA then
        -- Another player is asking everyone to share their data
        -- Respond by sending our own data back to them (with a small random delay
        -- to prevent all guild members from responding simultaneously)
        local delay = math.random(1, 5)
        C_Timer.After(delay, function()
            Msg:ShareMyData()
        end)

    elseif msgType == MSG_PING then
        -- Simple ping - just share our data
        Msg:ShareMyData()
    end
end

-- Process incoming shared data from a guild member
function Msg:HandleSharedData(senderName, data)
    if type(data) ~= "table" then return end
    if not data.name then return end

    -- Build the member key from the data itself (more reliable than sender string)
    local memberKey = GuildCraft.Database:MakeKey(data.name, data.realm)

    -- Count how many recipes they have
    local totalRecipes = 0
    if data.professions then
        for _, prof in ipairs(data.professions) do
            if prof.recipes then
                for _ in pairs(prof.recipes) do
                    totalRecipes = totalRecipes + 1
                end
            end
        end
    end

    -- Store the data
    GuildCraft.Database:SetMemberData(memberKey, data)

    -- Refresh the UI if it's open
    if GuildCraft.MainFrame and GuildCraft.MainFrame:IsShown() then
        GuildCraft.MainFrame:Refresh()
    end

    -- Optional: show a subtle notification
    -- We only show this if the player has the UI open to avoid spam
    if GuildCraft.MainFrame and GuildCraft.MainFrame:IsShown() then
        GuildCraft:Print(string.format("Updated data from |cff00ff00%s|r (%d recipes across %d professions)",
            data.name, totalRecipes, data.professions and #data.professions or 0))
    end
end
