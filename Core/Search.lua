--[[
    Core\Search.lua
    Provides search and filtering logic for the UI.
    Separating this from the UI keeps the code clean and testable.
--]]

GuildCraft.Search = {}
local Search = GuildCraft.Search

-- Perform a search and return formatted results ready for the UI to display.
-- @param searchText   string   What the user typed (empty = show all)
-- @param filterProf   string   Optional: filter by profession name, e.g. "Blacksmithing"
-- @param onlineOnly   boolean  If true, only show members currently online
-- @return results     table    Array of result rows for the UI
function Search:Query(searchText, filterProf, onlineOnly)
    searchText = (searchText or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")  -- trim + lowercase
    filterProf = filterProf or "All"

    -- Build a quick lookup table of who is online right now
    local onlineMembers = {}
    if IsInGuild() then
        local numMembers = GetNumGuildMembers()
        for i = 1, numMembers do
            -- GetGuildRosterInfo returns lots of fields; we care about name and status (connected=true/false)
            local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
            if name then
                -- Guild roster returns "Name-Realm" format
                onlineMembers[name] = online
            end
        end
    end

    local results = {}
    local allMembers = GuildCraft.Database:GetAllMembers()

    for memberKey, memberData in pairs(allMembers) do
        -- Check online filter
        local isOnline = onlineMembers[memberData.name .. "-" .. (memberData.realm or "")] or
                         onlineMembers[memberData.name] or false

        if onlineOnly and not isOnline then
            -- Skip this member if we're filtering to online-only
        else
            if memberData.professions then
                for _, prof in ipairs(memberData.professions) do
                    -- Apply profession filter
                    local profMatches = (filterProf == "All") or (prof.name == filterProf)

                    if profMatches and prof.recipes then
                        for recipeID, recipe in pairs(prof.recipes) do
                            -- Apply text search filter
                            local nameMatches = (searchText == "") or
                                               recipe.name:lower():find(searchText, 1, true)

                            if nameMatches then
                                table.insert(results, {
                                    memberKey   = memberKey,
                                    memberName  = memberData.name,
                                    class       = memberData.class or "WARRIOR",
                                    profName    = prof.name,
                                    skillLevel  = prof.skillLevel,
                                    maxLevel    = prof.maxLevel,
                                    recipeName  = recipe.name,
                                    recipeID    = recipeID,
                                    itemID      = recipe.itemID,
                                    itemLink    = recipe.itemLink,
                                    difficulty  = recipe.difficulty,
                                    isOnline    = isOnline,
                                    lastUpdated = memberData.lastUpdated,
                                })
                            end
                        end
                    end
                end
            end
        end
    end

    -- Sort: online members first, then by crafter name, then by recipe name
    table.sort(results, function(a, b)
        if a.isOnline ~= b.isOnline then
            return a.isOnline  -- online = true sorts before offline = false
        end
        if a.memberName ~= b.memberName then
            return a.memberName < b.memberName
        end
        return a.recipeName < b.recipeName
    end)

    return results
end

-- Get a list of all unique profession names across all stored members.
-- Used to populate the profession filter dropdown.
function Search:GetAllProfessionNames()
    local profSet = {}
    local profList = { "All" }  -- "All" is always the first option

    for _, memberData in pairs(GuildCraft.Database:GetAllMembers()) do
        if memberData.professions then
            for _, prof in ipairs(memberData.professions) do
                if not profSet[prof.name] then
                    profSet[prof.name] = true
                    table.insert(profList, prof.name)
                end
            end
        end
    end

    table.sort(profList, function(a, b)
        if a == "All" then return true end
        if b == "All" then return false end
        return a < b
    end)

    return profList
end

-- Get statistics for the status bar at the bottom of the UI
function Search:GetStats()
    local memberCount = GuildCraft.Database:GetMemberCount()
    local totalRecipes = 0

    for _, memberData in pairs(GuildCraft.Database:GetAllMembers()) do
        if memberData.professions then
            for _, prof in ipairs(memberData.professions) do
                if prof.recipes then
                    for _ in pairs(prof.recipes) do
                        totalRecipes = totalRecipes + 1
                    end
                end
            end
        end
    end

    return memberCount, totalRecipes
end
