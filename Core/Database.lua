--[[
    Core\Database.lua
    Handles all reading and writing of data to/from SavedVariables.
    
    Data structure stored per guild member:
    GuildCraftDB.members["Playername-Realm"] = {
        name        = "Playername",
        realm       = "Realm",
        class       = "WARRIOR",
        professions = {
            [1] = {
                name      = "Blacksmithing",
                skillLevel = 425,
                maxLevel   = 425,
                recipes    = {
                    [itemID] = {
                        name      = "Titansteel Destroyer",
                        itemID    = 12345,
                        itemLink  = "|cff...|Hitem:...|h[Titansteel Destroyer]|h|r",
                        reagents  = { ... },  -- optional, if we can read them
                    },
                    ...
                }
            },
        },
        lastUpdated = 1700000000,  -- Unix timestamp
    }
--]]

GuildCraft.Database = {}
local DB = GuildCraft.Database

-- Save or update a guild member's profession data
-- @param memberKey  string  "Playername-Realm"
-- @param data       table   The member data table (see structure above)
function DB:SetMemberData(memberKey, data)
    GuildCraftDB.members[memberKey] = data
    GuildCraftDB.members[memberKey].lastUpdated = time()  -- current Unix timestamp
end

-- Retrieve a guild member's data, or nil if we have none
function DB:GetMemberData(memberKey)
    return GuildCraftDB.members[memberKey]
end

-- Returns all stored member data as a table
function DB:GetAllMembers()
    return GuildCraftDB.members
end

-- Remove a member's data (e.g. if they left the guild)
function DB:RemoveMember(memberKey)
    GuildCraftDB.members[memberKey] = nil
end

-- Build a key from name + realm.
-- If no realm is provided, uses the player's own realm.
function DB:MakeKey(name, realm)
    realm = realm or GetRealmName()
    -- Remove spaces from realm name for consistency
    realm = realm:gsub("%s+", "")
    return name .. "-" .. realm
end

-- Search across ALL stored members for recipes matching a search term.
-- Returns a list of results: { memberKey, memberName, profName, recipeName, itemLink }
-- @param searchText  string  What the player typed in the search box
function DB:SearchRecipes(searchText)
    local results = {}
    searchText = searchText:lower()

    for memberKey, memberData in pairs(GuildCraftDB.members) do
        if memberData.professions then
            for _, prof in ipairs(memberData.professions) do
                if prof.recipes then
                    for itemID, recipe in pairs(prof.recipes) do
                        -- Check if the recipe name contains the search text
                        if recipe.name:lower():find(searchText, 1, true) then
                            table.insert(results, {
                                memberKey   = memberKey,
                                memberName  = memberData.name,
                                realm       = memberData.realm,
                                class       = memberData.class,
                                profName    = prof.name,
                                skillLevel  = prof.skillLevel,
                                maxLevel    = prof.maxLevel,
                                recipeName  = recipe.name,
                                itemID      = recipe.itemID,
                                itemLink    = recipe.itemLink,
                                lastUpdated = memberData.lastUpdated,
                            })
                        end
                    end
                end
            end
        end
    end

    -- Sort results: guild members who are currently online first, then alphabetically
    table.sort(results, function(a, b)
        return a.memberName < b.memberName
    end)

    return results
end

-- Wipes ALL stored data. Used by /gc reset
function DB:Reset()
    GuildCraftDB.members = {}
end

-- Returns a count of how many members we have data for
function DB:GetMemberCount()
    local count = 0
    for _ in pairs(GuildCraftDB.members) do
        count = count + 1
    end
    return count
end
