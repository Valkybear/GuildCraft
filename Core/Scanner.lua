--[[
    Core\Scanner.lua
    Scans the local player's professions using WoW's C_TradeSkillUI API.
    
    This only works on YOUR OWN character - WoW doesn't let you read
    other players' recipe lists directly. Instead, each player runs
    this scan and then shares the results over addon messaging.
    
    Key APIs used:
      C_TradeSkillUI.GetAllProfessionTradeSkillLines() - get list of professions
      C_TradeSkillUI.GetRecipeInfo(recipeID)           - get info about one recipe
      C_TradeSkillUI.GetAllRecipeIDs()                 - get all recipe IDs in open tradeskill
      GetProfessions()                                 - returns up to 2 primary + 2 secondary prof slots
      GetProfessionInfo(slot)                          - returns details about a profession slot
--]]

GuildCraft.Scanner = {}
local Scanner = GuildCraft.Scanner

-- Scan ALL of the player's professions and save them to the database.
-- Then share the data with the guild.
function Scanner:ScanAllProfessions()
    local playerName = UnitName("player")
    local playerRealm = GetRealmName():gsub("%s+", "")
    local memberKey = GuildCraft.Database:MakeKey(playerName, playerRealm)

    -- _, _, _, _, englishClass = UnitClass("player")
    -- englishClass will be something like "WARRIOR", "MAGE", etc.
    local _, englishClass = UnitClass("player")

    local memberData = {
        name        = playerName,
        realm       = playerRealm,
        class       = englishClass,
        professions = {},
    }

    -- GetProfessions() returns slot numbers for: prof1, prof2, archaeology, fishing, cooking
    -- Each value is a slot index you pass to GetProfessionInfo()
    local prof1, prof2, archaeology, fishing, cooking = GetProfessions()
    local slots = { prof1, prof2, archaeology, fishing, cooking }

    for _, slot in ipairs(slots) do
        if slot then  -- slot will be nil if the player doesn't have that profession
            local profData = self:ScanProfessionSlot(slot)
            if profData then
                table.insert(memberData.professions, profData)
            end
        end
    end

    -- Save our own data
    GuildCraft.Database:SetMemberData(memberKey, memberData)
    GuildCraftDB.lastScan = time()

    local profCount = #memberData.professions
    GuildCraft:Print(string.format("Scan complete! Found %d profession(s). Sharing with guild...", profCount))

    -- Now broadcast this data to the guild
    GuildCraft.Messaging:ShareMyData()

    return memberData
end

-- Scan a single profession by its slot number.
-- Returns a profData table, or nil if the slot is empty.
function Scanner:ScanProfessionSlot(slot)
    -- GetProfessionInfo returns: name, texture, rank, maxRank, numSpells, spellOffset, skillLine, rankModifier, ...
    local name, _, skillLevel, maxLevel, _, _, skillLine = GetProfessionInfo(slot)

    if not name then return nil end

    local profData = {
        name       = name,
        skillLevel = skillLevel,
        maxLevel   = maxLevel,
        skillLine  = skillLine,
        recipes    = {},
    }

    -- We need to open the tradeskill window to read recipes.
    -- CastSpellByID opens the profession UI. This is the standard way to do it.
    -- However, scanning silently in the background requires using the API carefully.
    -- 
    -- NOTE: C_TradeSkillUI.OpenTradeSkill(skillLine) can open it programmatically.
    -- We use C_TradeSkillUI.GetAllRecipeIDs() which works if the UI is already open,
    -- OR we can collect data the next time the player naturally opens their tradeskill.
    --
    -- For background scanning, we use the approach below with event hooks.
    -- For now, we attempt to read if the tradeskill is already open.

    -- Check if this profession's trade skill UI data is available
    if C_TradeSkillUI.IsTradeSkillLinked() == false or C_TradeSkillUI.GetTradeSkillLine() == skillLine then
        local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
        if recipeIDs then
            for _, recipeID in ipairs(recipeIDs) do
                local recipeInfo = C_TradeSkillUI.GetRecipeInfo(recipeID)
                if recipeInfo and recipeInfo.learned then
                    -- Only store recipes the player has actually learned
                    local itemID = recipeInfo.firstCraftedItemID or 0

                    profData.recipes[recipeID] = {
                        name      = recipeInfo.name or "Unknown",
                        recipeID  = recipeID,
                        itemID    = itemID,
                        -- Get the item link for the crafted item (for tooltip support)
                        itemLink  = itemID > 0 and select(2, GetItemInfo(itemID)) or nil,
                        difficulty = recipeInfo.difficulty,  -- "trivial", "easy", "medium", "hard", "optimal"
                    }
                end
            end
        end
    end

    return profData
end

-- This event fires whenever the player opens a TradeSkill window.
-- We hook into it to automatically scan professions when the player naturally opens them.
-- This is better than trying to force-open the UI ourselves.
function Scanner:RegisterTradeSkillEvents()
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("TRADE_SKILL_SHOW")
    frame:RegisterEvent("TRADE_SKILL_UPDATE")

    frame:SetScript("OnEvent", function(self, event)
        -- When the tradeskill UI opens or updates, do a quick scan of that profession
        C_Timer.After(0.5, function()
            -- Get the profession currently open
            local skillLineID, skillLineName = C_TradeSkillUI.GetTradeSkillLine()
            if skillLineName then
                -- Find which slot this corresponds to and update just that profession
                GuildCraft:Print("Auto-updating " .. skillLineName .. " recipes...")
                Scanner:ScanAllProfessions()
            end
        end)
    end)
end

-- Initialize trade skill event hooks
Scanner:RegisterTradeSkillEvents()
