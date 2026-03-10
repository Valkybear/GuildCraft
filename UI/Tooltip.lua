--[[
    UI\Tooltip.lua
    Enhances tooltips: when hovering over an item in-game, if any guild
    member can craft it, we append that info to the standard item tooltip.
    
    WoW's tooltip system works via hooks. We "hook" into the SetItem/SetHyperlink
    functions that run whenever a tooltip is shown, and add our own lines.
--]]

GuildCraft.Tooltip = {}
local TT = GuildCraft.Tooltip

-- Hook the main GameTooltip to add crafting info
function TT:Initialize()
    -- TooltipDataProcessor is the modern (Dragonflight+) way to add tooltip lines
    -- It replaces the old GameTooltip:HookScript("OnTooltipSetItem") approach
    
    -- We hook both the old and new method for compatibility
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
        -- Modern API (Dragonflight / War Within / Midnight)
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            if data and data.id then
                TT:AddCraftingLines(tooltip, data.id)
            end
        end)
    else
        -- Fallback for older clients
        GameTooltip:HookScript("OnTooltipSetItem", function(tooltip)
            local _, itemLink = tooltip:GetItem()
            if itemLink then
                local itemID = GetItemInfoFromHyperlink(itemLink)
                if itemID then
                    TT:AddCraftingLines(tooltip, tonumber(itemID))
                end
            end
        end)
    end
end

-- Look up crafters for this item ID and add lines to the tooltip
function TT:AddCraftingLines(tooltip, itemID)
    if not itemID or itemID == 0 then return end

    -- Search our database for anyone who can craft this specific item
    local crafters = {}

    for memberKey, memberData in pairs(GuildCraft.Database:GetAllMembers()) do
        if memberData.professions then
            for _, prof in ipairs(memberData.professions) do
                if prof.recipes then
                    for recipeID, recipe in pairs(prof.recipes) do
                        if recipe.itemID == itemID then
                            table.insert(crafters, {
                                name    = memberData.name,
                                class   = memberData.class,
                                profName = prof.name,
                            })
                        end
                    end
                end
            end
        end
    end

    if #crafters == 0 then return end  -- nobody can craft it, don't add anything

    -- Add a separator line then our crafting info
    tooltip:AddLine(" ")  -- blank line spacer
    tooltip:AddLine("|cffFFD700Guild Crafters:|r")

    -- Build a lookup of who's online for the green dot
    local onlineSet = {}
    if IsInGuild() then
        for i = 1, GetNumGuildMembers() do
            local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
            if name and online then
                -- Strip realm from name for comparison
                local shortName = name:match("^([^-]+)") or name
                onlineSet[shortName] = true
            end
        end
    end

    -- Class color lookup
    local CLASS_COLORS = {
        WARRIOR="c79c6e", PALADIN="f58cba", HUNTER="abd473", ROGUE="fff569",
        PRIEST="ffffff", DEATHKNIGHT="c41f3b", SHAMAN="0070de", MAGE="69ccf0",
        WARLOCK="9482c9", MONK="00ff96", DRUID="ff7d0a", DEMONHUNTER="a330c9",
        EVOKER="33937f",
    }

    local maxShow = 5  -- don't list more than 5 to avoid huge tooltips
    for i, crafter in ipairs(crafters) do
        if i > maxShow then
            tooltip:AddLine(string.format("  |cff888888...and %d more|r", #crafters - maxShow))
            break
        end

        local isOnline = onlineSet[crafter.name]
        local dot = isOnline and "|cff00ff00●|r " or "|cff666666●|r "
        local classHex = CLASS_COLORS[crafter.class] or "ffffff"
        local nameColored = string.format("|cff%s%s|r", classHex, crafter.name)
        local profStr = string.format("|cffaaaaaa%s|r", crafter.profName)

        tooltip:AddLine(string.format("  %s%s  %s", dot, nameColored, profStr))
    end

    tooltip:Show()  -- force tooltip to resize to fit new lines
end

-- Initialize the tooltip hooks
TT:Initialize()
