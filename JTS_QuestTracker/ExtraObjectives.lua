local _, ns = ...

--[[
    More of Retail's tracker (3.1): scenarios and Delves, tracked achievements, tracked profession
    recipes and tracked monthly activities (the Traveler's Log).

    Each becomes an entry the tracker draws like a quest (isAreaQuest, with extraKind) in a section
    of its own. While "Pin at the Top" is on (Tracking > World Quests & More) the sections sit at the
    top in Blizzard's order: scenario, world quests and bonus objectives, achievements, recipes,
    activities. With it off, the scenario stays on top and the rest go below your zones.

    Entries use IDs below zero so they can never clash with quest IDs.
    Every part needs its own game functions; where a game doesn't have them, that part is hidden.
]]

local JQT = JTS_QuestTracker;
local Compat = LibStub("JTSQTCompat-1.0");

local function try(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h, i, j, k, l, m = pcall(fn, ...);
    if ok then return a, b, c, d, e, f, g, h, i, j, k, l, m end
end

local function ns_(name) return type(_G[name]) == "table" and _G[name] or nil end

local SCENARIO, ACHIEVEMENTS, RECIPES, ACTIVITIES = "\001scenario", "\001achievements", "\001recipes", "\001activities";

local HAS = {
    scenario = Compat.isMainline and ns_("C_Scenario") ~= nil and type(C_Scenario.GetInfo) == "function"
        and ns_("C_ScenarioInfo") ~= nil and type(C_ScenarioInfo.GetCriteriaInfo) == "function",
    achievements = Compat.isMainline and ns_("C_ContentTracking") ~= nil and type(C_ContentTracking.GetTrackedIDs) == "function"
        and type(GetAchievementInfo) == "function",
    recipes = Compat.isMainline and ns_("C_TradeSkillUI") ~= nil and type(C_TradeSkillUI.GetRecipesTracked) == "function",
    activities = Compat.isMainline and ns_("C_PerksActivities") ~= nil and type(C_PerksActivities.GetTrackedPerksActivities) == "function",
};

function JQT:HasExtraObjectives(kind)
    if kind then return HAS[kind] == true end
    return HAS.scenario or HAS.achievements or HAS.recipes or HAS.activities;
end

JQT.SECTION_LABELS = JQT.SECTION_LABELS or {};
JQT.SECTION_ORDER = JQT.SECTION_ORDER or {};

if HAS.scenario then
    JQT.SECTION_ORDER[SCENARIO] = { pinned = -5, unpinned = -5 };
end
if HAS.achievements then
    JQT.SECTION_LABELS[ACHIEVEMENTS] = "Achievements";
    JQT.SECTION_ORDER[ACHIEVEMENTS] = { pinned = -1.9, unpinned = 1e8 + 1 };
end
if HAS.recipes then
    JQT.SECTION_LABELS[RECIPES] = "Professions";
    JQT.SECTION_ORDER[RECIPES] = { pinned = -1.8, unpinned = 1e8 + 2 };
end
if HAS.activities then
    JQT.SECTION_LABELS[ACTIVITIES] = "Traveler's Log";
    JQT.SECTION_ORDER[ACTIVITIES] = { pinned = -1.7, unpinned = 1e8 + 3 };
end

local function show(key)
    return JQT.db ~= nil and JQT.db.profile[key] ~= false;
end

local function entry(id, kind, section, title, objectives, extra)
    local quest = {
        questID = id,
        isAreaQuest = true,
        extraKind = kind,
        section = section,
        title = title or "",
        level = 0,
        difficulty = 2, -- the "even level" colour
        objectives = objectives,
        completed = false,
        failed = false,
        index = 2e6 - id, -- after the quest log in "quest log order"
        zone = JQT.SECTION_LABELS[section] or title,
    };

    for key, value in pairs(extra or {}) do quest[key] = value end

    return quest;
end

local function objective(text, done, fulfilled, required)
    return { text = text, completed = done and true or false, fulfilled = fulfilled, required = required };
end

local function stopSound()
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
end

-- ---------------------------------------------------------------------------
-- Scenario / Delve
-- ---------------------------------------------------------------------------

local function scenario(result)
    if not HAS.scenario or not show("ShowScenarios") then return end

    local name, currentStage, numStages = try(C_Scenario.GetInfo);
    if not name or name == "" then return end
    if try(C_Scenario.IsInScenario) == false then return end

    local stageName, _, numCriteria = try(C_Scenario.GetStepInfo);
    local objectives = {};

    for i = 1, tonumber(numCriteria) or 0 do
        local info = try(C_ScenarioInfo.GetCriteriaInfo, i);
        if type(info) == "table" and info.description then
            local text = info.description;
            if not info.isWeightedProgress and not info.isFormatted and info.totalQuantity and info.totalQuantity > 0 then
                text = string.format("%s: %d/%d", info.description, info.quantity or 0, info.totalQuantity);
            end
            objectives[#objectives + 1] = objective(text, info.completed, info.quantity, info.totalQuantity);
        end
    end

    -- A stage with one bar ("kill enemies in the area") reports its progress for the whole step.
    if #objectives == 0 then
        local percent = tonumber((select(10, try(C_Scenario.GetStepInfo))));
        if percent then objectives[1] = objective(string.format("%d%%", percent), percent >= 100, percent, 100) end
    end

    local stage = (tonumber(numStages) or 0) > 1 and string.format(" (%d/%d)", currentStage or 1, numStages) or "";
    local label = name .. stage;

    JQT.SECTION_LABELS[SCENARIO] = label;
    result[-1] = entry(-1, "scenario", SCENARIO, (stageName and stageName ~= "") and stageName or name, objectives, {
        clickHelp = { "A scenario stays here until you finish or leave it." },
        OnClick = function() end,
    });
end

-- ---------------------------------------------------------------------------
-- Achievements
-- ---------------------------------------------------------------------------

local MAX_CRITERIA = 5;

local function achievementType()
    return Enum and Enum.ContentTrackingType and Enum.ContentTrackingType.Achievement;
end

local function untrackAchievement(id)
    local stopType = Enum and Enum.ContentTrackingStopType and Enum.ContentTrackingStopType.Manual;
    try(C_ContentTracking.StopTracking, achievementType(), id, stopType);
    stopSound();
end

local function openAchievement(id)
    if not AchievementFrame and type(AchievementFrame_LoadUI) == "function" then pcall(AchievementFrame_LoadUI) end
    if AchievementFrame and not AchievementFrame:IsShown() and type(AchievementFrame_ToggleAchievementFrame) == "function" then
        pcall(AchievementFrame_ToggleAchievementFrame);
    end
    if type(AchievementFrame_SelectAchievement) == "function" then pcall(AchievementFrame_SelectAchievement, id) end
end

local function achievements(result)
    if not HAS.achievements or not show("ShowTrackedAchievements") or not achievementType() then return end

    for _, id in ipairs(try(C_ContentTracking.GetTrackedIDs, achievementType()) or {}) do
        local _, name, _, _, _, _, _, description, _, _, _, _, earned = try(GetAchievementInfo, id);

        if name and not earned then
            local objectives = {};
            local count = tonumber((try(GetAchievementNumCriteria, id))) or 0;

            for i = 1, count do
                local text, _, done, quantity, total, _, _, _, quantityString = try(GetAchievementCriteriaInfo, id, i);
                if not done and text then
                    if #objectives >= MAX_CRITERIA then
                        objectives[#objectives + 1] = objective("…", false);
                        break;
                    end
                    if text == "" and description then text = description end
                    if total and total > 1 then text = string.format("%s: %d/%d", text, quantity or 0, total) end
                    objectives[#objectives + 1] = objective(text, false, quantity, total);
                end
            end

            if #objectives == 0 and description then objectives[1] = objective(description, false) end

            local key = -(1e7 + id);
            result[key] = entry(key, "achievement", ACHIEVEMENTS, name, objectives, {
                clickHelp = { "Click: open achievements   Right-click: menu", "Shift: stop tracking   Ctrl: link in chat" },
                OnClick = function(_, button)
                    if button == "RightButton" then
                        if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
                        MenuUtil.CreateContextMenu(UIParent, function(_, root)
                            root:CreateTitle(name);
                            root:CreateButton("Open Achievement", function() openAchievement(id) end);
                            root:CreateButton("Stop Tracking", function() untrackAchievement(id) end);
                        end);
                    elseif IsShiftKeyDown() then
                        untrackAchievement(id);
                    elseif IsControlKeyDown() then
                        Compat:InsertChatLink(try(GetAchievementLink, id));
                    else
                        openAchievement(id);
                    end
                end,
            });
        end
    end
end

-- ---------------------------------------------------------------------------
-- Profession recipes
-- ---------------------------------------------------------------------------

local function reagentCount(reagents)
    local util = ns_("ProfessionsUtil");
    if util and type(util.AccumulateReagentsInPossession) == "function" then
        local count = try(util.AccumulateReagentsInPossession, reagents);
        if count then return count end
    end

    local total = 0;
    for _, reagent in ipairs(reagents or {}) do
        if reagent.itemID then
            total = total + (tonumber((try(C_Item and C_Item.GetItemCount, reagent.itemID, true, false, true))) or 0);
        elseif reagent.currencyID then
            local info = try(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, reagent.currencyID);
            total = total + (type(info) == "table" and tonumber(info.quantity) or 0);
        end
    end
    return total;
end

local function reagentName(reagent)
    if reagent.itemID then
        return try(C_Item and C_Item.GetItemNameByID, reagent.itemID) or ("Item " .. reagent.itemID);
    elseif reagent.currencyID then
        local info = try(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, reagent.currencyID);
        return type(info) == "table" and info.name or nil;
    end
end

local function untrackRecipe(recipeID, isRecraft)
    try(C_TradeSkillUI.SetRecipeTracked, recipeID, false, isRecraft);
    stopSound();
end

--[[
    Opening a recipe (3.2; the problem was pointed out by YourExBestFriend's fork).

    WoW's own tracker loads the profession window before it asks for a recipe, or the window can open
    without it. With the window already open on another recipe, we pick the row in its list, instead
    of having the game open the whole window again. Whenever that can't be done (another tab, a
    minimized window, a search that hides the recipe) it's WoW's own way: OpenRecipe.
]]
local wanted; -- the recipe we're waiting to pick while the window switches to another profession

-- Blizzard's recipe list, while you can see it.
local function recipeList()
    local frame = _G.ProfessionsFrame;
    local list = frame and frame.CraftingPage and frame.CraftingPage.RecipeList;
    return list and type(list.SelectRecipe) == "function" and list:IsVisible() and list or nil;
end

local function pickRecipe(recipeID)
    if try(C_TradeSkillUI.IsDataSourceChanging) then return false end

    local list, info = recipeList(), try(C_TradeSkillUI.GetRecipeInfo, recipeID);
    if not list or type(info) ~= "table" then return false end

    -- Look first, then scroll: scrolling to a recipe that isn't in the list is an error.
    if not try(list.SelectRecipe, list, info, false) then return false end
    try(list.SelectRecipe, list, info, true);
    return true;
end

local function baseProfession(info)
    if type(info) ~= "table" then return nil end
    local parent = tonumber(info.parentProfessionID);
    return parent and parent ~= 0 and parent or tonumber(info.professionID);
end

function JQT:OpenTrackedRecipe(recipeID)
    wanted = nil;

    if not _G.ProfessionsFrame then try(_G.ProfessionsFrame_LoadUI) end

    if try(C_TradeSkillUI.IsRecipeProfessionLearned, recipeID) == false then
        -- Not your profession: just show what it needs, like WoW's tracker does.
        local professions = ns_("Professions");
        if professions then try(professions.InspectRecipe, recipeID) end
        return;
    end

    if not recipeList() then
        try(C_TradeSkillUI.OpenRecipe, recipeID);
        return;
    end

    local target = baseProfession(try(C_TradeSkillUI.GetProfessionInfoByRecipeID, recipeID));
    local current = baseProfession(try(C_TradeSkillUI.GetBaseProfessionInfo));

    if not target or target == current then
        if not pickRecipe(recipeID) then try(C_TradeSkillUI.OpenRecipe, recipeID) end
        return;
    end

    -- Another profession: switch the open window to it, and pick the recipe once its list is there.
    if not try(C_TradeSkillUI.OpenTradeSkill, target) then
        try(C_TradeSkillUI.OpenRecipe, recipeID);
        return;
    end

    local request = { recipeID = recipeID, target = target };
    wanted = request;
    C_Timer.After(1.5, function()
        if wanted ~= request then return end
        wanted = nil;
        if recipeList() then try(C_TradeSkillUI.OpenRecipe, recipeID) end
    end);
end

if HAS.recipes then
    local listEvents = CreateFrame("Frame");
    pcall(listEvents.RegisterEvent, listEvents, "TRADE_SKILL_LIST_UPDATE");
    listEvents:SetScript("OnEvent", function()
        if not wanted then return end
        -- A moment later, so Blizzard's window has filled its list first.
        C_Timer.After(0, function()
            if not wanted or baseProfession(try(C_TradeSkillUI.GetBaseProfessionInfo)) ~= wanted.target then return end
            if pickRecipe(wanted.recipeID) then wanted = nil end
        end);
    end);
end

local function recipes(result)
    if not HAS.recipes or not show("ShowTrackedRecipes") then return end

    local util = ns_("ProfessionsUtil");
    local getSchematic = (util and util.GetRecipeSchematic) or C_TradeSkillUI.GetRecipeSchematic;

    for _, isRecraft in ipairs({ false, true }) do
        for _, recipeID in ipairs(try(C_TradeSkillUI.GetRecipesTracked, isRecraft) or {}) do
            local schematic = try(getSchematic, recipeID, isRecraft);

            if type(schematic) == "table" and schematic.name then
                local objectives = {};

                for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
                    local reagent = slot.required and slot.reagents and slot.reagents[1];
                    local name = reagent and reagentName(reagent);
                    if name then
                        local needed = (type(slot.GetQuantityRequired) == "function" and tonumber((try(slot.GetQuantityRequired, slot, reagent))))
                            or tonumber(slot.quantityRequired) or 1;
                        local have = reagentCount(slot.reagents);
                        objectives[#objectives + 1] = objective(string.format("%s: %d/%d", name, math.min(have, needed), needed), have >= needed, math.min(have, needed), needed);
                    end
                end

                local key = -((isRecraft and 3e7 or 2e7) + recipeID);
                local title = isRecraft and ("Recraft: " .. schematic.name) or schematic.name;

                result[key] = entry(key, "recipe", RECIPES, title, objectives, {
                    clickHelp = { "Click: open the recipe   Right-click: menu", "Shift: stop tracking   Ctrl: link in chat" },
                    OnClick = function(_, button)
                        if button == "RightButton" then
                            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
                            MenuUtil.CreateContextMenu(UIParent, function(_, root)
                                root:CreateTitle(title);
                                root:CreateButton("Open Recipe", function() JQT:OpenTrackedRecipe(recipeID) end);
                                root:CreateButton("Stop Tracking", function() untrackRecipe(recipeID, isRecraft) end);
                            end);
                        elseif IsShiftKeyDown() then
                            untrackRecipe(recipeID, isRecraft);
                        elseif IsControlKeyDown() then
                            Compat:InsertChatLink(try(C_TradeSkillUI.GetRecipeLink, recipeID));
                        else
                            JQT:OpenTrackedRecipe(recipeID);
                        end
                    end,
                });
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Monthly activities (Traveler's Log)
-- ---------------------------------------------------------------------------

local function untrackActivity(id)
    try(C_PerksActivities.RemoveTrackedPerksActivity, id);
    stopSound();
end

local function openActivity(id)
    if not EncounterJournal and type(EncounterJournal_LoadUI) == "function" then pcall(EncounterJournal_LoadUI) end
    if type(MonthlyActivitiesFrame_OpenFrameToActivity) == "function" then pcall(MonthlyActivitiesFrame_OpenFrameToActivity, id) end
end

local function activities(result)
    if not HAS.activities or not show("ShowMonthlyActivities") then return end

    local tracked = try(C_PerksActivities.GetTrackedPerksActivities);
    for _, id in ipairs(type(tracked) == "table" and tracked.trackedIDs or {}) do
        local info = try(C_PerksActivities.GetPerksActivityInfo, id);

        if type(info) == "table" and not info.completed and info.activityName then
            local objectives = {};
            for _, requirement in ipairs(info.requirementsList or {}) do
                if not requirement.completed and requirement.requirementText then
                    objectives[#objectives + 1] = objective((requirement.requirementText:gsub(" / ", "/")), false);
                end
            end

            local key = -(4e7 + id);
            result[key] = entry(key, "activity", ACTIVITIES, info.activityName, objectives, {
                clickHelp = { "Click: open the Traveler's Log   Right-click: menu", "Shift: stop tracking   Ctrl: link in chat" },
                OnClick = function(_, button)
                    if button == "RightButton" then
                        if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
                        MenuUtil.CreateContextMenu(UIParent, function(_, root)
                            root:CreateTitle(info.activityName);
                            root:CreateButton("View in Traveler's Log", function() openActivity(id) end);
                            root:CreateButton("Stop Tracking", function() untrackActivity(id) end);
                        end);
                    elseif IsShiftKeyDown() then
                        untrackActivity(id);
                    elseif IsControlKeyDown() then
                        Compat:InsertChatLink(try(C_PerksActivities.GetPerksActivityChatLink, id));
                    else
                        openActivity(id);
                    end
                end,
            });
        end
    end
end

-- ---------------------------------------------------------------------------
-- Joining the world quest list (AreaQuests.lua)
-- ---------------------------------------------------------------------------

function JQT:GetExtraObjectives()
    local result = {};

    for _, collect in ipairs({ scenario, achievements, recipes, activities }) do
        local ok, err = pcall(collect, result);
        if not ok then self:LogError("Tracked objectives:", err) end
    end

    return result;
end

local getAreaQuests = JQT.GetAreaQuests;

function JQT:GetAreaQuests()
    local result = getAreaQuests and getAreaQuests(self);
    local extras = self:GetExtraObjectives();

    if not next(extras) then return result end

    result = result or {};
    for id, quest in pairs(extras) do result[id] = quest end

    return result;
end

if JQT:HasExtraObjectives() then
    local events = CreateFrame("Frame");
    for _, event in ipairs({
        "SCENARIO_UPDATE", "SCENARIO_CRITERIA_UPDATE", "SCENARIO_COMPLETED", "PLAYER_ENTERING_WORLD",
        "CONTENT_TRACKING_UPDATE", "CONTENT_TRACKING_LIST_UPDATE", "TRACKED_ACHIEVEMENT_UPDATE", "TRACKED_ACHIEVEMENT_LIST_CHANGED",
        "ACHIEVEMENT_EARNED", "CRITERIA_UPDATE",
        "TRACKED_RECIPE_UPDATE", "BAG_UPDATE_DELAYED", "CURRENCY_DISPLAY_UPDATE",
        "PERKS_ACTIVITY_COMPLETED", "PERKS_ACTIVITIES_TRACKED_UPDATED", "PERKS_ACTIVITIES_TRACKED_LIST_CHANGED",
    }) do
        pcall(events.RegisterEvent, events, event);
    end

    events:SetScript("OnEvent", function()
        if JQT.RequestAreaRedraw then JQT:RequestAreaRedraw() end
    end);
end

-- ---------------------------------------------------------------------------
-- Options (added to Tracking > World Quests & More)
-- ---------------------------------------------------------------------------

JQT.extraObjectiveOptions = JQT:HasExtraObjectives() and function()
    local function toggle(key, name, desc, order, kind)
        return {
            name = name, desc = desc, order = order, width = 1.2, type = "toggle",
            hidden = not HAS[kind],
            get = function() return JQT.db.profile[key] ~= false end,
            set = function(_, value) JQT.db.profile[key] = value; JQT:RefreshView() end
        };
    end

    return {
        showScenarios = toggle("ShowScenarios", "Scenarios & Delves", "Shows the scenario or Delve you're in, with its current stage and objectives, at the very top.", 3, "scenario"),
        showAchievements = toggle("ShowTrackedAchievements", "Tracked Achievements", "Shows the achievements you track (in the Achievements window), with what's left to do.", 4, "achievements"),
        showRecipes = toggle("ShowTrackedRecipes", "Tracked Recipes", "Shows the profession recipes you track, with how many of each reagent you have.", 5, "recipes"),
        showActivities = toggle("ShowMonthlyActivities", "Traveler's Log", "Shows the monthly activities you track in the Traveler's Log.", 6, "activities"),
    };
end or nil;
