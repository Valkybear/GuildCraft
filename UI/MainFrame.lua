--[[
    UI\MainFrame.lua
    Builds and manages the main addon window.
    
    Layout:
    ┌─────────────────────────────────────────┐
    │  🔨 GuildCraft               [?] [X]   │  <- Title bar
    ├──────────────────────┬──────────────────┤
    │ Search: [__________] │ Prof: [Dropdown] │  <- Filter bar
    │                      │ [x] Online Only  │
    ├──────────────────────┴──────────────────┤
    │  Crafter     Profession    Recipe        │  <- Column headers
    ├─────────────────────────────────────────┤
    │  Arindel  ● Blacksmithing  Heavy Armor  │
    │  Bormak   ● Alchemy        Flask of...  │  <- Scrollable results
    │  Celwyn   ○ Tailoring      Robe of...   │
    │  ...                                    │
    ├─────────────────────────────────────────┤
    │  12 crafters │ 847 recipes │ [Scan] [Share]│  <- Status bar
    └─────────────────────────────────────────┘
    
    WoW UI Basics:
    - CreateFrame(type, name, parent, template) creates UI elements
    - Frames are positioned with SetPoint(anchor, relativeTo, relativeAnchor, xOffset, yOffset)
    - Common frame types: "Frame", "Button", "EditBox", "ScrollFrame", "Texture", "FontString"
--]]

GuildCraft.MainFrame = {}
local MF = GuildCraft.MainFrame

-- UI constants
local FRAME_WIDTH   = 680
local FRAME_HEIGHT  = 500
local ROW_HEIGHT    = 22
local MAX_ROWS      = 18  -- how many rows to show at once

-- Class color lookup table (WoW's standard class colors)
local CLASS_COLORS = {
    WARRIOR     = { r=0.78, g=0.61, b=0.43 },
    PALADIN     = { r=0.96, g=0.55, b=0.73 },
    HUNTER      = { r=0.67, g=0.83, b=0.45 },
    ROGUE       = { r=1.00, g=0.96, b=0.41 },
    PRIEST      = { r=1.00, g=1.00, b=1.00 },
    DEATHKNIGHT = { r=0.77, g=0.12, b=0.23 },
    SHAMAN      = { r=0.00, g=0.44, b=0.87 },
    MAGE        = { r=0.41, g=0.80, b=0.94 },
    WARLOCK     = { r=0.58, g=0.51, b=0.79 },
    MONK        = { r=0.00, g=1.00, b=0.59 },
    DRUID       = { r=1.00, g=0.49, b=0.04 },
    DEMONHUNTER = { r=0.64, g=0.19, b=0.79 },
    EVOKER      = { r=0.20, g=0.58, b=0.50 },
}

-- Internal state
local currentResults = {}
local scrollOffset   = 0
local filterProf     = "All"
local onlineOnly     = false

-- Build the entire UI. Called once when the addon loads.
function MF:Build()
    if self.frame then return end  -- already built

    --====================--
    --   MAIN FRAME       --
    --====================--
    local f = CreateFrame("Frame", "GuildCraftMainFrame", UIParent, "BackdropTemplate")
    f:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("MEDIUM")
    f:Hide()  -- start hidden

    -- Background and border using BackdropTemplate
    f:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left=11, right=12, top=12, bottom=11 },
    })
    f:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    f:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)  -- gold border

    self.frame = f

    --====================--
    --   TITLE BAR        --
    --====================--
    -- WoW convention: drag handle at the top
    local titleBar = CreateFrame("Frame", nil, f)
    titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -8)
    titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -8)
    titleBar:SetHeight(28)

    -- Addon icon (hammer texture)
    local icon = titleBar:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", titleBar, "LEFT", 4, 0)

    -- Title text
    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    title:SetText("|cffFFD700Guild|r|cffFFFFFFCraft|r")

    -- Member count subtitle (updated dynamically)
    self.subtitleText = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    self.subtitleText:SetPoint("LEFT", title, "RIGHT", 10, 0)
    self.subtitleText:SetTextColor(0.7, 0.7, 0.7, 1)
    self.subtitleText:SetText("Loading...")

    -- Close button (X)
    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    --====================--
    --   DIVIDER LINE     --
    --====================--
    local divider1 = f:CreateTexture(nil, "ARTWORK")
    divider1:SetTexture("Interface\\Tooltips\\UI-Tooltip-Border")
    divider1:SetHeight(2)
    divider1:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -42)
    divider1:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -42)
    divider1:SetVertexColor(0.5, 0.4, 0.1, 0.8)

    --====================--
    --   FILTER BAR       --
    --====================--
    local filterBar = CreateFrame("Frame", nil, f)
    filterBar:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -52)
    filterBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -52)
    filterBar:SetHeight(30)

    -- Search label
    local searchLabel = filterBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    searchLabel:SetPoint("LEFT", filterBar, "LEFT", 0, 0)
    searchLabel:SetText("Search:")
    searchLabel:SetTextColor(0.9, 0.8, 0.5, 1)

    -- Search edit box
    local searchBox = CreateFrame("EditBox", "GuildCraftSearchBox", filterBar, "SearchBoxTemplate")
    searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 6, 0)
    searchBox:SetSize(220, 22)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(60)
    self.searchBox = searchBox

    -- Update results when the user types
    searchBox:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            MF:UpdateResults()
        end
    end)
    -- Clear placeholder text on focus
    searchBox:SetScript("OnEditFocusGained", function(self)
        self:SetText("")
    end)

    -- "Online Only" checkbox
    local onlineCheck = CreateFrame("CheckButton", nil, filterBar, "UICheckButtonTemplate")
    onlineCheck:SetPoint("LEFT", searchBox, "RIGHT", 16, 0)
    onlineCheck:SetSize(22, 22)
    self.onlineCheck = onlineCheck

    local onlineLabel = filterBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    onlineLabel:SetPoint("LEFT", onlineCheck, "RIGHT", 2, 0)
    onlineLabel:SetText("Online only")
    onlineLabel:SetTextColor(0.8, 0.8, 0.8, 1)

    onlineCheck:SetScript("OnClick", function(self)
        onlineOnly = self:GetChecked()
        MF:UpdateResults()
    end)

    -- Profession dropdown
    local profLabel = filterBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    profLabel:SetPoint("LEFT", onlineLabel, "RIGHT", 20, 0)
    profLabel:SetText("Profession:")
    profLabel:SetTextColor(0.9, 0.8, 0.5, 1)

    -- We build the dropdown using WoW's UIDropDownMenu template
    local profDropdown = CreateFrame("Frame", "GuildCraftProfDropdown", filterBar, "UIDropDownMenuTemplate")
    profDropdown:SetPoint("LEFT", profLabel, "RIGHT", -14, 0)
    UIDropDownMenu_SetWidth(profDropdown, 140)
    UIDropDownMenu_SetText(profDropdown, "All")
    self.profDropdown = profDropdown

    UIDropDownMenu_Initialize(profDropdown, function(self, level)
        local professions = GuildCraft.Search:GetAllProfessionNames()
        for _, profName in ipairs(professions) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = profName
            info.func = function()
                filterProf = profName
                UIDropDownMenu_SetText(profDropdown, profName)
                MF:UpdateResults()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    --====================--
    --   COLUMN HEADERS   --
    --====================--
    local headerFrame = CreateFrame("Frame", nil, f)
    headerFrame:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 0, -8)
    headerFrame:SetPoint("TOPRIGHT", filterBar, "BOTTOMRIGHT", 0, -8)
    headerFrame:SetHeight(20)

    -- Draw a subtle header background
    local headerBG = headerFrame:CreateTexture(nil, "BACKGROUND")
    headerBG:SetAllPoints()
    headerBG:SetColorTexture(0.15, 0.13, 0.05, 0.8)

    local function MakeHeader(parent, label, x, width)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("LEFT", parent, "LEFT", x, 0)
        fs:SetWidth(width)
        fs:SetText(label)
        fs:SetTextColor(1.0, 0.85, 0.0, 1)  -- gold headers
        return fs
    end

    MakeHeader(headerFrame, "● Crafter",   4,   140)
    MakeHeader(headerFrame, "Profession",  148, 130)
    MakeHeader(headerFrame, "Skill",       282, 60)
    MakeHeader(headerFrame, "Recipe",      346, 310)

    --====================--
    --   SCROLL AREA      --
    --====================--
    -- ScrollFrame + its child ContentFrame hold the result rows
    local scrollFrame = CreateFrame("ScrollFrame", "GuildCraftScrollFrame", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", headerFrame, "BOTTOMLEFT", 0, -2)
    scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -30, 48)
    self.scrollFrame = scrollFrame

    local contentFrame = CreateFrame("Frame", nil, scrollFrame)
    contentFrame:SetSize(FRAME_WIDTH - 50, ROW_HEIGHT * MAX_ROWS)
    scrollFrame:SetScrollChild(contentFrame)
    self.contentFrame = contentFrame

    -- Pre-create row frames (reused for performance - this is called "virtual scrolling")
    self.rows = {}
    for i = 1, MAX_ROWS do
        local row = self:CreateResultRow(contentFrame, i)
        self.rows[i] = row
    end

    -- Mouse wheel scrolling
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local newOffset = math.max(0, scrollOffset - delta * 3)
        local maxOffset = math.max(0, #currentResults - MAX_ROWS)
        scrollOffset = math.min(newOffset, maxOffset)
        MF:RenderRows()
    end)

    --====================--
    --   STATUS BAR       --
    --====================--
    local statusBar = CreateFrame("Frame", nil, f)
    statusBar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 12)
    statusBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 12)
    statusBar:SetHeight(28)

    local statusBG = statusBar:CreateTexture(nil, "BACKGROUND")
    statusBG:SetAllPoints()
    statusBG:SetColorTexture(0.1, 0.08, 0.02, 0.6)

    self.statusText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    self.statusText:SetPoint("LEFT", statusBar, "LEFT", 8, 0)
    self.statusText:SetTextColor(0.7, 0.7, 0.7, 1)

    -- "Scan" button
    local scanBtn = CreateFrame("Button", nil, statusBar, "UIPanelButtonTemplate")
    scanBtn:SetSize(80, 22)
    scanBtn:SetPoint("RIGHT", statusBar, "RIGHT", -90, 0)
    scanBtn:SetText("Scan Mine")
    scanBtn:SetScript("OnClick", function()
        GuildCraft.Scanner:ScanAllProfessions()
    end)

    -- "Request Data" button
    local requestBtn = CreateFrame("Button", nil, statusBar, "UIPanelButtonTemplate")
    requestBtn:SetSize(90, 22)
    requestBtn:SetPoint("RIGHT", statusBar, "RIGHT", 0, 0)
    requestBtn:SetText("Request All")
    requestBtn:SetScript("OnClick", function()
        GuildCraft.Messaging:RequestGuildData()
        GuildCraft:Print("Requested profession data from all online guild members.")
    end)

    -- Initial population
    self:UpdateResults()
end

-- Create a single result row frame. Rows are pre-created and reused.
function MF:CreateResultRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(FRAME_WIDTH - 50, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * ROW_HEIGHT))

    -- Alternating row background for readability
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    if index % 2 == 0 then
        bg:SetColorTexture(0.1, 0.09, 0.05, 0.4)
    else
        bg:SetColorTexture(0.08, 0.07, 0.03, 0.2)
    end
    row.bg = bg

    -- Highlight texture on mouseover
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(0.8, 0.7, 0.2, 0.15)

    -- Online indicator dot
    row.onlineDot = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.onlineDot:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.onlineDot:SetWidth(12)

    -- Crafter name (colored by class)
    row.crafterText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.crafterText:SetPoint("LEFT", row, "LEFT", 18, 0)
    row.crafterText:SetWidth(126)
    row.crafterText:SetJustifyH("LEFT")

    -- Profession name
    row.profText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.profText:SetPoint("LEFT", row, "LEFT", 148, 0)
    row.profText:SetWidth(130)
    row.profText:SetJustifyH("LEFT")
    row.profText:SetTextColor(0.8, 0.8, 0.8, 1)

    -- Skill level (e.g. "425/425")
    row.skillText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.skillText:SetPoint("LEFT", row, "LEFT", 282, 0)
    row.skillText:SetWidth(60)
    row.skillText:SetJustifyH("LEFT")
    row.skillText:SetTextColor(0.6, 0.6, 0.6, 1)

    -- Recipe name (item link if available, otherwise plain text)
    row.recipeText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.recipeText:SetPoint("LEFT", row, "LEFT", 346, 0)
    row.recipeText:SetWidth(310)
    row.recipeText:SetJustifyH("LEFT")

    -- Enable mouse interaction for tooltip on recipe name
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        if self.itemLink then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.itemLink)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    row:Hide()
    return row
end

-- Re-run the search query and refresh the displayed rows
function MF:UpdateResults()
    scrollOffset = 0
    local searchText = self.searchBox and self.searchBox:GetText() or ""
    -- Ignore the placeholder text
    if searchText == SEARCH_BOX_TEXT then searchText = "" end

    currentResults = GuildCraft.Search:Query(searchText, filterProf, onlineOnly)
    self:RenderRows()
    self:UpdateStatusBar()
end

-- Populate the visible rows with the current results (respecting scroll offset)
function MF:RenderRows()
    for i = 1, MAX_ROWS do
        local row = self.rows[i]
        local resultIndex = i + scrollOffset
        local result = currentResults[resultIndex]

        if result then
            -- Online indicator
            if result.isOnline then
                row.onlineDot:SetText("|cff00ff00●|r")
                row.onlineDot:SetText("|cff00ff00●|r")
            else
                row.onlineDot:SetText("|cff666666●|r")
            end

            -- Crafter name colored by class
            local cc = CLASS_COLORS[result.class] or { r=1, g=1, b=1 }
            row.crafterText:SetTextColor(cc.r, cc.g, cc.b, 1)
            row.crafterText:SetText(result.memberName)

            -- Profession
            row.profText:SetText(result.profName)

            -- Skill level
            if result.skillLevel and result.maxLevel then
                row.skillText:SetText(result.skillLevel .. "/" .. result.maxLevel)
            else
                row.skillText:SetText("")
            end

            -- Recipe name - use item link if we have one, otherwise plain name
            if result.itemLink then
                row.recipeText:SetText(result.itemLink)
                row.itemLink = result.itemLink
            else
                row.recipeText:SetText(result.recipeName)
                row.recipeText:SetTextColor(0.9, 0.9, 0.9, 1)
                row.itemLink = nil
            end

            row:Show()
        else
            -- Hide unused rows
            row.crafterText:SetText("")
            row.profText:SetText("")
            row.skillText:SetText("")
            row.recipeText:SetText("")
            row.onlineDot:SetText("")
            row.itemLink = nil
            row:Hide()
        end
    end

    -- Update scroll child height to match result count for proper scrollbar sizing
    local totalHeight = math.max(#currentResults * ROW_HEIGHT, self.scrollFrame:GetHeight())
    self.contentFrame:SetHeight(totalHeight)
end

-- Update the bottom status bar text
function MF:UpdateStatusBar()
    local memberCount, totalRecipes = GuildCraft.Search:GetStats()
    local showing = math.min(#currentResults, MAX_ROWS)
    local total = #currentResults

    self.statusText:SetText(string.format(
        "|cffFFD700%d|r crafters tracked  •  |cffFFD700%d|r total recipes  •  showing |cffFFD700%d/%d|r results",
        memberCount, totalRecipes, showing, total
    ))

    -- Also update the subtitle
    if self.subtitleText then
        self.subtitleText:SetText(string.format("(%d crafters, %d recipes)", memberCount, totalRecipes))
    end
end

-- Refresh the UI (called when new data comes in)
function MF:Refresh()
    if self.frame and self.frame:IsShown() then
        self:UpdateResults()
    end
end

-- Toggle the window open/closed
function MF:Toggle()
    if not self.frame then
        self:Build()
    end

    if self.frame:IsShown() then
        self.frame:Hide()
    else
        self:UpdateResults()
        self.frame:Show()
        -- Refresh profession dropdown options
        UIDropDownMenu_Initialize(self.profDropdown, function(self, level)
            local professions = GuildCraft.Search:GetAllProfessionNames()
            for _, profName in ipairs(professions) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = profName
                info.func = function()
                    filterProf = profName
                    UIDropDownMenu_SetText(MF.profDropdown, profName)
                    MF:UpdateResults()
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end)
    end
end

-- IsShown proxy
function MF:IsShown()
    return self.frame and self.frame:IsShown()
end

-- Build the UI when the addon loads
-- We defer this to PLAYER_LOGIN so all APIs are ready
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    GuildCraft.MainFrame:Build()
end)
