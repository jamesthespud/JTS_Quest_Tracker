local _, ns = ...

--[[
    World Quests & Bonus Objectives (3.0, Retail and WoW Forever).

    Blizzard's own tracker shows more than your quest log: the bonus objectives and world quests of
    the area you're in, and the world quests you track from the map. They live outside the quest log,
    so they're collected here and handed to the tracker as quests of their own (quest.isAreaQuest).

    By default they're pinned at the top, in their own foldable section; turn "Pin at the Top" off
    and they're sorted in with your other quests, under the zone they're in.

    Classic has neither, so there this file does nothing and its settings are hidden.
]]

local JQT = JTS_QuestTracker;
local Compat = LibStub("JTSQTCompat-1.0");
local QLH = LibStub("JTSQTQuestLogHelper-1.0");

local function Q(name) return C_QuestLog and C_QuestLog[name] end

local AVAILABLE = Compat.isMainline and type(GetTasksTable) == "function" and type(GetTaskInfo) == "function";

local function try(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...);
    if ok then return a, b, c, d, e end
end

function JQT:HasAreaQuests()
    return AVAILABLE;
end

local function enabled()
    return AVAILABLE and JQT.db ~= nil and JQT.db.profile.ShowAreaQuests ~= false;
end

-- Pinned at the top (their own section with zone headers on, or simply first without).
function JQT:PinsAreaQuests()
    return AVAILABLE and self.db ~= nil and self.db.profile.PinAreaQuests ~= false;
end

-- ---------------------------------------------------------------------------
-- Collecting them
-- ---------------------------------------------------------------------------

local known = {}; -- questID -> quest, kept so "last updated" sorting and progress survive redraws

local function zoneName(questID)
    local mapID = try(C_TaskQuest and C_TaskQuest.GetQuestZoneID, questID);
    local info = mapID and try(C_Map and C_Map.GetMapInfo, mapID);

    return (type(info) == "table" and info.name) or GetRealZoneText() or "";
end

local function objectivesOf(questID)
    local objectives = {};

    for _, objective in ipairs(Compat:GetQuestObjectives(questID)) do
        if objective.type == "progressbar" then
            -- Bonus objectives often count in percent ("kill things in the area").
            local percent = objective.finished and 100 or tonumber((try(GetQuestProgressBarPercent, questID))) or 0;
            objectives[#objectives + 1] = {
                text = (objective.text and objective.text:match("%S") and objective.text .. ": " or "")
                    .. string.format("%d%%", percent),
                type = objective.type,
                completed = objective.finished,
                fulfilled = percent,
                required = 100
            };
        elseif objective.text and objective.text:match("%S") then
            objectives[#objectives + 1] = {
                text = objective.text,
                type = objective.type,
                completed = objective.finished,
                fulfilled = objective.numFulfilled,
                required = objective.numRequired
            };
        end
    end

    return objectives;
end

local function percentOf(objectives)
    if #objectives == 0 then return 0 end

    local total = 0;
    for _, objective in ipairs(objectives) do
        if objective.completed then
            total = total + 1;
        elseif objective.fulfilled and objective.required and objective.required > 0 then
            total = total + math.min(objective.fulfilled / objective.required, 1);
        end
    end

    return total / #objectives;
end

local function build(questID, trackedWorldQuest, taskName)
    local quest = known[questID] or { questID = questID, isAreaQuest = true };

    quest.title = taskName or try(C_TaskQuest and C_TaskQuest.GetQuestInfoByQuestID, questID) or Compat:GetQuestTitle(questID) or "";
    quest.zone = zoneName(questID);
    quest.isWorldQuest = try(Q("IsWorldQuest"), questID) and true or false;
    quest.isTrackedWorldQuest = trackedWorldQuest and true or false;
    quest.level = 0;
    quest.difficulty = QLH:GetDifficulty(UnitLevel("player"));
    quest.objectives = objectivesOf(questID);
    quest.completed = try(Q("IsComplete"), questID) and true or false;
    quest.failed = false;
    quest.index = 1e6 + questID; -- not in the quest log; sorts after it in "quest log order"
    quest.clickHelp = {
        "Click: show on map   Right-click: menu   Middle-click: focus",
        trackedWorldQuest and "Shift: stop tracking   Ctrl: link in chat   Alt: Wowhead" or "Ctrl: link in chat   Alt: Wowhead",
    };

    local minutes = quest.isWorldQuest and tonumber((try(C_TaskQuest and C_TaskQuest.GetQuestTimeLeftMinutes, questID)));
    quest.timeLeftMinutes = minutes and minutes > 0 and minutes or nil;

    local percent = percentOf(quest.objectives);
    if quest.completionPercent ~= percent then quest.lastUpdated = time() end
    quest.completionPercent = percent;

    -- World quests run out: show how long is left, under the objectives.
    local left = JQT:FormatAreaTimeLeft(quest);
    if left then
        quest.objectives[#quest.objectives + 1] = { text = left .. " left", type = "time", completed = false };
    end

    known[questID] = quest;

    return quest;
end

-- questID -> quest, for every world quest and bonus objective to show now.
function JQT:GetAreaQuests()
    if not enabled() then return nil end

    local result = {};
    local inLog = QLH:GetQuests() or {};

    -- The area's bonus objectives and world quests.
    for _, questID in ipairs(try(GetTasksTable) or {}) do
        if not inLog[questID] and not try(Q("IsQuestBounty"), questID) then
            local isInArea, _, numObjectives, taskName = try(GetTaskInfo, questID);
            if isInArea and numObjectives then
                result[questID] = build(questID, false, taskName);
            end
        end
    end

    -- World quests you track from the map, wherever they are.
    for i = 1, tonumber((try(Q("GetNumWorldQuestWatches")))) or 0 do
        local questID = try(Q("GetQuestIDForWorldQuestWatchIndex"), i);
        if questID and not inLog[questID] then
            result[questID] = build(questID, true, result[questID] and result[questID].title);
        end
    end

    for questID in pairs(known) do
        if not result[questID] then known[questID] = nil end
    end

    return result;
end

-- ---------------------------------------------------------------------------
-- Clicks
-- ---------------------------------------------------------------------------

local function openMap(quest)
    local mapID = try(C_TaskQuest and C_TaskQuest.GetQuestZoneID, quest.questID);

    if WorldMapFrame and WorldMapFrame:IsShown() then
        HideUIPanel(WorldMapFrame);
    elseif type(OpenWorldMap) == "function" then
        pcall(OpenWorldMap, mapID);
    elseif type(ToggleWorldMap) == "function" then
        pcall(ToggleWorldMap);
    end
end

local function stopTracking(quest)
    if quest.isTrackedWorldQuest then
        Compat:RunWhenMapSafe("worldquest:" .. quest.questID, function()
            try(Q("RemoveWorldQuestWatch"), quest.questID);
        end);
    end
end

function JQT:OnAreaQuestClicked(quest, button)
    -- Scenarios, achievements, recipes and activities bring their own (ExtraObjectives.lua).
    if quest.OnClick then
        quest.OnClick(quest, button);
        return;
    end
    if button == "RightButton" then
        if not (MenuUtil and MenuUtil.CreateContextMenu) then return end

        MenuUtil.CreateContextMenu(UIParent, function(_, root)
            root:CreateTitle(quest.title);
            root:CreateButton(self:GetFocusMenuLabel(quest.questID), function() self:ToggleFocus(quest) end);
            root:CreateButton("Show on Map", function() openMap(quest) end);
            if quest.isTrackedWorldQuest then
                root:CreateButton("Stop Tracking", function() stopTracking(quest) end);
            end
            root:CreateButton(JQTL:GetString('QT_WOWHEAD_URL'), function() self:ShowWowheadPopup(quest.questID) end);
        end);
    elseif IsShiftKeyDown() then
        stopTracking(quest);
    elseif IsAltKeyDown() then
        self:ShowWowheadPopup(quest.questID);
    elseif IsControlKeyDown() then
        Compat:InsertChatLink(Compat:GetQuestChatLink(quest));
    else
        openMap(quest);
    end
end

-- How long a world quest has left, for its tooltip and objectives.
function JQT:FormatAreaTimeLeft(quest)
    local minutes = quest and quest.timeLeftMinutes;
    if not minutes then return nil end

    if minutes >= 1440 then return string.format("%dd %dh", math.floor(minutes / 1440), math.floor(minutes % 1440 / 60)) end
    if minutes >= 60 then return string.format("%dh %dm", math.floor(minutes / 60), minutes % 60) end
    return string.format("%dm", minutes);
end

-- ---------------------------------------------------------------------------
-- Redraw when they change (they don't go through the quest log helper)
-- ---------------------------------------------------------------------------

local lastSignature;

local function signature()
    local area = JQT:GetAreaQuests() or {};
    local ids = {};
    for questID, quest in pairs(area) do
        ids[#ids + 1] = questID .. ":" .. string.format("%.3f", quest.completionPercent or 0) .. (quest.completed and "c" or "");
    end
    table.sort(ids);
    return table.concat(ids, ",");
end

local pendingRedraw = false;

local function maybeRedraw()
    if not JQT.GetAreaQuests then return end
    if pendingRedraw then return end
    pendingRedraw = true;

    C_Timer.After(0.2, function()
        pendingRedraw = false;
        if not JQT.tracker or not JQT.db then return end

        local ok, current = pcall(signature);
        if ok and current ~= lastSignature then
            lastSignature = current;
            JQT:RefreshView();
        end
    end);
end

-- Other files whose entries join the same sections ask for a redraw this way (ExtraObjectives.lua).
function JQT:RequestAreaRedraw()
    maybeRedraw();
end

if AVAILABLE then
    local events = CreateFrame("Frame");
    for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED",
        "QUEST_TURNED_IN", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
        pcall(events.RegisterEvent, events, event);
    end
    events:SetScript("OnEvent", function() if enabled() then maybeRedraw() end end);

    -- World quest timers count down.
    if C_Timer.NewTicker then
        C_Timer.NewTicker(60, function()
            if enabled() and JQT.tracker and next(known) then JQT:RefreshView() end
        end);
    end
end

-- ---------------------------------------------------------------------------
-- Options (Tracking > World Quests & More)
-- ---------------------------------------------------------------------------

JQT.areaQuestOptions = AVAILABLE and function()
    local function set(info, value) JQT.db.profile[info.arg] = value; lastSignature = nil; JQT:RefreshView() end

    local group = {
        name = "World Quests & More", type = "group", inline = true,
        args = {
            showAreaQuests = {
                name = "World Quests & Bonus Objectives", order = 1, width = 1.6, type = "toggle", arg = "ShowAreaQuests",
                desc = "Shows the bonus objectives and world quests of the area you're in, and the world quests you track from the map, like WoW's own tracker does.",
                get = function() return JQT.db.profile.ShowAreaQuests ~= false end,
                set = set
            },
            pinAreaQuests = {
                name = "Pin at the Top", order = 2, width = 1.0, type = "toggle", arg = "PinAreaQuests",
                desc = "Keeps these above your other quests, each in its own foldable section (with zone headers on).\n\nTurn this off to sort world quests and bonus objectives in with your other quests, under the zone they're in; achievements, recipes and activities then go below your zones. A scenario always stays on top.",
                get = function() return JQT.db.profile.PinAreaQuests ~= false end,
                set = set
            },
        }
    };

    -- Scenarios, achievements, recipes and activities (ExtraObjectives.lua).
    if JQT.extraObjectiveOptions then
        for key, option in pairs(JQT.extraObjectiveOptions()) do group.args[key] = option end
    end

    return group;
end or nil;
