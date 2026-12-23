--[[
    JTSQTCompat-1.0

    Every call JTS Quest Tracker makes into Blizzard's quest / map / UI APIs goes through this file,
    so the rest of the addon works the same on every version of the game. Calls are wrapped in pcall
    so one renamed function can't take the whole addon down.

    Two families of game client (3.0):
      mainline  WoW Forever and Retail. The modern C_QuestLog API (quests by quest ID), the quest
                log inside the world map, Blizzard's ObjectiveTrackerFrame.
      classic   Classic Era (with Hardcore and Season of Discovery), TBC Anniversary and MoP
                Classic (Titan Reforged isn't supported: it's China only, so it can't be tested). They share one client and its older quest log: quests by their place
                in the log (GetQuestLogTitle), many details only for the *selected* quest, a separate
                QuestLogFrame window, and QuestWatchFrame or WatchFrame as Blizzard's tracker.

    If a patch breaks the addon, this is almost always the only file that needs touching.
    Run `/jtsqt status` in game to see what was found.
]]

local Compat = LibStub:NewLibrary("JTSQTCompat-1.0", 4);
if not Compat then return end

local _G = _G;
local pcall, type, tostring, tonumber, select = pcall, type, tostring, tonumber, select;

-- Calls fn and returns its results, or nothing if it is missing or raised an error.
local function try(fn, ...)
    if type(fn) ~= "function" then return end

    local ok, a, b, c, d, e, f, g, h = pcall(fn, ...);

    if ok then return a, b, c, d, e, f, g, h end
end

local function Q(name)
    return _G.C_QuestLog and _G.C_QuestLog[name];
end

-- ---------------------------------------------------------------------------
-- Which game is this?
-- ---------------------------------------------------------------------------

local interface = tonumber((select(4, _G.GetBuildInfo()))) or 0;

-- The modern quest API (quests by ID) is what tells the two families apart.
Compat.isMainline = type(Q("GetInfo")) == "function" and type(Q("GetNumQuestLogEntries")) == "function";
Compat.isClassic = not Compat.isMainline;

--[[
    Compat.flavor:
      "forever"  WoW Forever           "retail"  Retail (Midnight)
      "vanilla"  Classic Era / HC / SoD "tbc"    TBC Anniversary
      "wrath"    Wrath Classic          "cata"   Cataclysm Classic   "mists"  MoP Classic
]]
if Compat.isMainline then
    local project, camelot = _G.WOW_PROJECT_ID, _G.WOW_PROJECT_CAMELOT;
    Compat.flavor = (camelot ~= nil and project == camelot) and "forever" or "retail";
elseif interface < 20000 then
    Compat.flavor = "vanilla";
elseif interface < 30000 then
    Compat.flavor = "tbc";
elseif interface < 40000 then
    Compat.flavor = "wrath";
elseif interface < 50000 then
    Compat.flavor = "cata";
else
    Compat.flavor = "mists";
end

Compat.isForever = Compat.flavor == "forever";
Compat.interface = interface;

local FLAVOR_NAMES = {
    forever = "WoW Forever", retail = "Retail", vanilla = "Classic Era", tbc = "TBC Anniversary",
    wrath = "Wrath Classic", cata = "Cataclysm Classic", mists = "MoP Classic"
};

function Compat:GetFlavorName()
    return FLAVOR_NAMES[self.flavor] or self.flavor;
end

-- How many quests your log holds.
function Compat:GetMaxQuests()
    local max = tonumber((try(Q("GetMaxNumQuestsCanAccept")))) or tonumber((try(Q("GetMaxNumQuests"))));
    if max and max > 0 then return max end

    return self.isForever and 40 or (self.isMainline and 35 or 25);
end

local WOWHEAD = {
    forever = "https://www.wowhead.com/forever/quest=",
    retail = "https://www.wowhead.com/quest=",
    vanilla = "https://www.wowhead.com/classic/quest=",
    tbc = "https://www.wowhead.com/tbc/quest=",
    wrath = "https://www.wowhead.com/wotlk/quest=",
    cata = "https://www.wowhead.com/cata/quest=",
    mists = "https://www.wowhead.com/mop-classic/quest="
};

function Compat:GetWowheadURL(questID)
    return (WOWHEAD[self.flavor] or WOWHEAD.retail) .. tostring(questID);
end

-- ---------------------------------------------------------------------------
-- The quest log window
-- ---------------------------------------------------------------------------

-- Mainline: the world map (the quest log lives in it). Classic: the QuestLogFrame window.
function Compat:GetQuestLogFrame()
    local frame = self.isMainline and _G.WorldMapFrame or _G.QuestLogFrame;

    return type(frame) == "table" and type(frame.IsShown) == "function" and frame or nil;
end

--[[
    While the quest log is open we keep our hands off it:
      - mainline: on WoW Forever, asking about quests by their place in the log while it was open
        made the zones you folded in it open again (2.0.4), so those answers are reused until it
        closes, and the whole log is read again then.
      - classic: many details can only be read by selecting the quest in the log, which would change
        what the player is looking at, and folded zones would have to be opened. So those answers
        are reused too.
]]
function Compat:IsQuestLogOpen()
    local frame = self:GetQuestLogFrame();

    return frame ~= nil and frame:IsShown() and true or false;
end

-- Reading the whole log waits for the quest log to close (mainline only, see above).
function Compat:ShouldDeferQuestLogReads()
    return self.isMainline and self:IsQuestLogOpen();
end

local itemCache, rewardXPCache, rewardCache, summaryCache, groupOf, pushableOf = {}, {}, {}, {}, {}, {};

-- ---------------------------------------------------------------------------
-- Classic: the selected quest
-- ---------------------------------------------------------------------------

-- Selects the quest at `index` in the quest log, runs fn, and puts the selection back.
local function withSelected(index, fn, ...)
    if not index or type(_G.SelectQuestLogEntry) ~= "function" then return end

    local previous = try(_G.GetQuestLogSelection);
    if previous ~= index then try(_G.SelectQuestLogEntry, index) end

    local ok, a, b, c, d, e = pcall(fn, ...);

    if previous and previous ~= index then try(_G.SelectQuestLogEntry, previous) end

    if ok then return a, b, c, d, e end
end

-- ---------------------------------------------------------------------------
-- Reading the quest log
-- ---------------------------------------------------------------------------

function Compat:GetLogIndex(questID)
    if not questID then return nil end

    local index;
    if self.isMainline then
        index = try(Q("GetLogIndexForQuestID"), questID);
    else
        index = try(_G.GetQuestLogIndexByID, questID);
    end

    index = tonumber(index);

    return index and index > 0 and index or nil;
end

function Compat:CanReadQuestLog()
    if self.isMainline then
        return type(Q("GetInfo")) == "function" and type(Q("GetNumQuestLogEntries")) == "function";
    end

    return type(_G.GetQuestLogTitle) == "function" and type(_G.GetNumQuestLogEntries) == "function";
end

local function mainlineEntries()
    local entries = {};

    for index = 1, try(Q("GetNumQuestLogEntries")) or 0 do
        local info = try(Q("GetInfo"), index);

        -- The quests Blizzard's own quest log lists (Retail also has bonus objectives and world
        -- quests in there, which it doesn't show).
        if info and not info.isHidden and not info.isBounty and not info.isTask then
            local questID = info.questID;
            local isQuest = not info.isHeader and questID and questID ~= 0;

            entries[#entries + 1] = {
                index = index,
                title = info.title or "",
                level = info.level or 0,
                isHeader = info.isHeader and true or false,
                questID = questID,
                completed = isQuest and try(Q("IsComplete"), questID) and true or false,
                failed = isQuest and try(Q("IsFailed"), questID) and true or false,
                frequency = info.frequency
            };
        end
    end

    return entries;
end

--[[
    Classic only lists the quests under zones that are open in the quest log. Quests under a folded
    zone are still read, by their quest ID: we remember which zone each quest was in, and open the
    folded zones for a moment (then fold them again) when we have to find out - the first time, and
    when a quest arrives in a folded zone. Never while the quest log window is open.
]]
local zoneOf = {};          -- questID -> the quest log header it was last seen under
local tagOf = {};           -- questID -> the classic quest tag text ("Elite", "Dungeon", ...)
local levelOf = {};         -- questID -> level, for quests under folded zones
local stateOf = {};         -- questID -> isComplete as the log last showed it (1 done, -1 failed)
local fullReadWanted = true;

function Compat:WantFullQuestLogRead()
    fullReadWanted = true;
end

local function classicRow(index)
    local title, level, tag, isHeader, isCollapsed, isComplete, frequency, questID = try(_G.GetQuestLogTitle, index);
    return title, level, tag, isHeader, isCollapsed, isComplete, questID, frequency;
end

local function forEachRow(fn)
    for index = 1, tonumber((try(_G.GetNumQuestLogEntries))) or 0 do
        fn(index, classicRow(index));
    end
end

local frequencyOf = {}; -- questID -> daily / weekly flag from the log, for quests under folded zones

local function classicEntries(self)
    -- Open folded zones (from the bottom, so the rows above keep their places), read, fold them again.
    local folded = {};
    local opened = false;

    if fullReadWanted and not self:IsQuestLogOpen() and type(_G.ExpandQuestHeader) == "function" then
        local rows = tonumber((try(_G.GetNumQuestLogEntries))) or 0;
        for index = rows, 1, -1 do
            local title, _, _, isHeader, isCollapsed = classicRow(index);
            if isHeader and isCollapsed and title then
                folded[title] = true;
                try(_G.ExpandQuestHeader, index);
                opened = true;
            end
        end
        fullReadWanted = false;
    end

    local entries, header, headerRow = {}, nil, nil;

    -- The quests we know of under a folded zone, read by their quest ID.
    local function addFolded(zone)
        local n = 0;
        for questID, knownZone in pairs(zoneOf) do
            if knownZone == zone and Compat:IsOnQuest(questID) ~= false then
                n = n + 1;
                -- Done when every objective is; a quest without objectives (talk to someone)
                -- keeps what the log last said.
                local objectives = Compat:GetQuestObjectives(questID);
                local done = #objectives > 0;
                for _, objective in ipairs(objectives) do
                    if not objective.finished then done = false end
                end
                if #objectives == 0 then done = stateOf[questID] == 1 end

                entries[#entries + 1] = {
                    index = headerRow + n / 100, -- keeps the log order; not a real log position
                    title = Compat:GetQuestTitle(questID) or "",
                    level = levelOf[questID] or 0,
                    isHeader = false,
                    questID = questID,
                    tag = tagOf[questID],
                    completed = done and stateOf[questID] ~= -1,
                    failed = stateOf[questID] == -1,
                    frequency = frequencyOf[questID],
                    folded = true
                };
            end
        end
    end

    local foldedNow = {};

    forEachRow(function(index, title, level, tag, isHeader, isCollapsed, isComplete, questID, frequency)
        if isHeader then
            header, headerRow = title, index;
            entries[#entries + 1] = { index = index, title = title or "", level = 0, isHeader = true };
            if isCollapsed then
                foldedNow[#foldedNow + 1] = title;
                addFolded(title);
            end
        elseif questID and questID ~= 0 then
            zoneOf[questID], tagOf[questID], levelOf[questID] = header, tag, level;
            stateOf[questID] = tonumber(isComplete) or (isComplete == true and 1) or nil;
            frequencyOf[questID] = frequency;

            entries[#entries + 1] = {
                index = index,
                title = title or "",
                level = tonumber(level) or 0,
                isHeader = false,
                questID = questID,
                tag = tag,
                completed = isComplete == 1 or isComplete == true,
                failed = isComplete == -1,
                frequency = frequency
            };
        end
    end);

    -- Fold back what we opened (from the bottom again).
    if opened then
        local rows = tonumber((try(_G.GetNumQuestLogEntries))) or 0;
        for index = rows, 1, -1 do
            local title, _, _, isHeader, isCollapsed = classicRow(index);
            if isHeader and not isCollapsed and folded[title] then
                try(_G.CollapseQuestHeader, index);
            end
        end
    end

    -- Forget quests that left the log.
    for questID in pairs(zoneOf) do
        if Compat:IsOnQuest(questID) == false then
            zoneOf[questID], tagOf[questID], levelOf[questID], stateOf[questID] = nil, nil, nil, nil;
        end
    end

    return entries;
end

-- Returns rows of { index, title, level, isHeader, questID, completed, failed[, tag] }.
function Compat:GetQuestLogEntries()
    if self.isMainline then return mainlineEntries() end

    local ok, entries = pcall(classicEntries, self);

    return ok and entries or {};
end

function Compat:GetQuestObjectives(questID)
    local objectives = questID and try(Q("GetQuestObjectives"), questID);

    return type(objectives) == "table" and objectives or {};
end

-- A quest's name from the game (also works just after it has left the quest log).
function Compat:GetQuestTitle(questID)
    if not questID then return nil end

    local title = try(Q("GetTitleForQuestID"), questID);
    if title then return title end

    -- Classic
    title = try(Q("GetQuestInfo"), questID);
    if type(title) == "string" and title ~= "" then return title end

    local index = self:GetLogIndex(questID);
    if index then return (classicRow(index)) end
end

-- Is the player currently on this quest? nil when the client can't tell.
function Compat:IsOnQuest(questID)
    local result = questID and try(Q("IsOnQuest"), questID);

    if result == nil then return nil end

    return result and true or false;
end

-- The short "objectives" text of a quest (shown for quests without objectives).
function Compat:GetQuestSummary(questID)
    if self:IsQuestLogOpen() then return summaryCache[questID] end

    local index = self:GetLogIndex(questID);
    if not index then return nil end

    local objectives;
    if self.isMainline then
        objectives = select(2, try(_G.GetQuestLogQuestText, index));
    else
        objectives = withSelected(index, function() return select(2, _G.GetQuestLogQuestText()) end);
    end

    summaryCache[questID] = objectives;

    return objectives;
end

-- ---------------------------------------------------------------------------
-- Quest actions
-- ---------------------------------------------------------------------------

function Compat:IsQuestPushable(questID)
    if self.isMainline then
        return try(Q("IsPushableQuest"), questID) and true or false;
    end

    -- Classic reads it by selecting the quest; it doesn't change, so once per quest.
    if pushableOf[questID] ~= nil then return pushableOf[questID] end
    if self:IsQuestLogOpen() then return false end

    local index = self:GetLogIndex(questID);
    if not index then return false end

    pushableOf[questID] = withSelected(index, function() return _G.GetQuestLogPushable() end) and true or false;

    return pushableOf[questID];
end

function Compat:ShareQuest(questID)
    local index = self:GetLogIndex(questID);
    if not index then return end

    if self.isMainline then
        try(_G.QuestLogPushQuest, index);
    else
        withSelected(index, function() _G.QuestLogPushQuest() end);
    end
end

function Compat:CanAbandonQuest(questID)
    local api = Q("CanAbandonQuest");
    if type(api) ~= "function" then return true end -- classic: every quest can be abandoned

    local ok, can = pcall(api, questID);

    return not ok or can ~= false;
end

function Compat:AbandonQuest(questID)
    local index = self:GetLogIndex(questID);
    if not index then return end

    if self.isMainline then
        try(Q("SetSelectedQuest"), questID);
        try(Q("SetAbandonQuest"));
        try(Q("AbandonQuest"));
    else
        try(_G.SelectQuestLogEntry, index);
        try(_G.SetAbandonQuest);
        try(_G.AbandonQuest);
    end
end

-- Puts a link into the chat box. ChatEdit_InsertLink is only kept as a deprecated name now.
function Compat:InsertChatLink(link)
    if type(link) ~= "string" or link == "" then return false end

    local util = _G.ChatFrameUtil;
    local insert = (type(util) == "table" and util.InsertLink) or _G.ChatEdit_InsertLink;

    return try(insert, link) and true or false;
end

function Compat:GetQuestChatLink(quest)
    local link = try(_G.GetQuestLink, quest.questID);

    -- Older classic clients take the place in the log instead.
    if (type(link) ~= "string" or link == "") and self.isClassic then
        local index = self:GetLogIndex(quest.questID);
        link = index and try(_G.GetQuestLink, index);
    end

    if type(link) == "string" and link ~= "" then return link end

    return "[" .. (quest.title or "?") .. "]";
end

-- ---------------------------------------------------------------------------
-- Blizzard's watch list
-- ---------------------------------------------------------------------------

-- Classic's own limit (5 before Wrath, 25 after).
function Compat:GetBlizzardWatchLimit()
    local max = tonumber(_G.MAX_WATCHABLE_QUESTS);
    if max then return max end

    local consts = type(_G.Constants) == "table" and _G.Constants.QuestWatchConsts;

    return (type(consts) == "table" and tonumber(consts.MAX_QUEST_WATCHES)) or 25;
end

function Compat:GetNumBlizzardWatches()
    if self.isMainline then return tonumber((try(Q("GetNumQuestWatches")))) or 0 end

    return tonumber((try(_G.GetNumQuestWatches))) or 0;
end

-- Is the quest in Blizzard's own watch list?
function Compat:IsInBlizzardWatchList(questID)
    if self.isMainline then
        return try(Q("GetQuestWatchType"), questID) ~= nil;
    end

    local index = self:GetLogIndex(questID);

    return index and try(_G.IsQuestWatched, index) and true or false;
end

-- Mirrors our tracked set into Blizzard's own watch list (best effort; never over its limit).
function Compat:MirrorWatch(questID, watched)
    if self.isMainline then
        try(Q(watched and "AddQuestWatch" or "RemoveQuestWatch"), questID);
        return;
    end

    local index = self:GetLogIndex(questID);
    if not index then return end

    local isWatched = try(_G.IsQuestWatched, index) and true or false;
    if isWatched == watched then return end

    if watched then
        if self:GetNumBlizzardWatches() >= self:GetBlizzardWatchLimit() then return end
        try(_G.AddQuestWatch, index);
    else
        try(_G.RemoveQuestWatch, index);
    end

    if type(_G.QuestWatch_Update) == "function" then pcall(_G.QuestWatch_Update) end
end

-- The quest ID at a place in the classic quest log.
function Compat:GetQuestIDFromLogIndex(index)
    if not index then return nil end

    if self.isMainline then
        local info = try(Q("GetInfo"), index);
        return type(info) == "table" and info.questID or nil;
    end

    local _, _, _, isHeader, _, _, questID = classicRow(index);
    if isHeader or questID == 0 then return nil end

    return questID;
end

-- ---------------------------------------------------------------------------
-- Changes that make Blizzard's world map redraw
-- ---------------------------------------------------------------------------

--[[
    Changing the focused (super-tracked) quest or the watch list makes the world map redraw its quest
    pins straight away, inside our call. In combat with the map open that redraw is blocked and blamed
    on us (ADDON_ACTION_BLOCKED: Button:SetPassThroughButtons()), and pins it creates while the map is
    open stay "ours" and can trip the same error in a later fight.

    So these changes wait until you are out of combat and the map is closed. The map redraws by
    itself the next time it opens. Each key keeps only its latest change.
]]

local pending, pendingOrder = {}, {};
local runner;

function Compat:CanChangeQuestMapState()
    if _G.InCombatLockdown and _G.InCombatLockdown() then return false end

    local map = _G.WorldMapFrame;
    if map and map.IsShown and map:IsShown() then return false end

    return true;
end

local function flush()
    if not Compat:CanChangeQuestMapState() then return end

    local order = pendingOrder;
    local jobs = pending;
    pending, pendingOrder = {}, {};

    for _, key in ipairs(order) do
        local job = jobs[key];
        if job then pcall(job) end
    end

    if runner and #pendingOrder == 0 then runner:Hide() end
end

-- Runs fn now if it is safe, otherwise as soon as it is. Returns true when it ran now.
function Compat:RunWhenMapSafe(key, fn)
    if self:CanChangeQuestMapState() and not pending[key] then
        pcall(fn);
        return true;
    end

    if not pending[key] then pendingOrder[#pendingOrder + 1] = key end
    pending[key] = fn;

    if not runner and _G.CreateFrame then
        runner = _G.CreateFrame("Frame");
        local elapsedTotal = 0;

        runner:SetScript("OnUpdate", function(_, elapsed)
            elapsedTotal = elapsedTotal + (elapsed or 0);
            if elapsedTotal < 0.25 then return end
            elapsedTotal = 0;

            flush();
        end);
    end

    if runner then runner:Show() end

    return false;
end

function Compat:CancelMapChange(key)
    pending[key] = nil;
end

-- Blizzard's own tracker, which we hide while JTS Quest Tracker runs.
function Compat:GetBlizzardTracker()
    -- Mainline and MoP-era clients: ObjectiveTrackerFrame; Wrath to MoP Classic: WatchFrame;
    -- Classic Era and TBC: QuestWatchFrame.
    for _, name in ipairs({ "ObjectiveTrackerFrame", "WatchFrame", "QuestWatchFrame" }) do
        local frame = _G[name];
        if type(frame) == "table" and type(frame.Hide) == "function" then return frame end
    end
end

-- ---------------------------------------------------------------------------
-- Quest tags (Elite, Group, Dungeon, Raid, PvP, ...)
-- ---------------------------------------------------------------------------

-- Blizzard's quest tag IDs (Enum.QuestTag).
local TAG_KINDS = {
    [1] = "group",
    [41] = "pvp",
    [62] = "raid",
    [81] = "dungeon",
    [83] = "legendary",
    [85] = "heroic",
    [88] = "raid",
    [89] = "raid"
};

--[[
    Returns { kind = "elite" | "group" | "dungeon" | "raid" | "pvp" | "heroic" | "legendary" | "other",
              name = <the game's own text for the tag, if any>, group = <suggested group size> }
    or nil when the quest has no tag.
]]
function Compat:GetQuestTag(questID)
    if not questID then return nil end

    local tagID, tagName, isElite, group;

    local info, name, _, _, elite = try(Q("GetQuestTagInfo"), questID);
    if type(info) == "table" then
        tagID, tagName, isElite = info.tagID, info.tagName, info.isElite;
    elseif self.isClassic then
        -- Classic: GetQuestTagInfo(questID) returns tagID, tagName, worldQuestType, rarity, isElite.
        tagID, tagName, _, _, isElite = try(_G.GetQuestTagInfo, questID);
        if not tagName or tagName == "" then tagName = tagOf[questID] end
    end

    if self.isMainline then
        local index = self:GetLogIndex(questID);
        local logInfo = index and try(Q("GetInfo"), index);
        group = tonumber(type(logInfo) == "table" and logInfo.suggestedGroup) or 0;
    else
        -- Classic: only for the selected quest. It never changes, so it is read once per quest.
        group = groupOf[questID];
        if group == nil and not self:IsQuestLogOpen() then
            local index = self:GetLogIndex(questID);
            if index then
                group = tonumber((withSelected(index, function() return _G.GetQuestLogGroupNum() end))) or 0;
                groupOf[questID] = group;
            end
        end
    end

    group = group or 0;

    local kind = TAG_KINDS[tonumber(tagID) or -1];

    if not kind and type(tagName) == "string" and tagName ~= "" then
        local lower = tagName:lower();
        if tagName == _G.ELITE or lower == "elite" then
            kind = "elite";
        elseif tagName == _G.DUNGEON or lower == "dungeon" then
            kind = "dungeon";
        elseif tagName == _G.RAID or lower == "raid" then
            kind = "raid";
        elseif tagName == _G.GROUP or lower == "group" then
            kind = "group";
        elseif tagName == _G.PVP or lower == "pvp" then
            kind = "pvp";
        elseif lower == "heroic" then
            kind = "heroic";
        else
            kind = "other";
        end
    end

    if isElite and (not kind or kind == "other") then kind = "elite" end
    if not kind and group > 1 then kind = "group" end
    if not kind then return nil end

    return {
        kind = kind,
        name = type(tagName) == "string" and tagName ~= "" and tagName or nil,
        group = group > 1 and group or nil
    };
end

-- ---------------------------------------------------------------------------
-- Rewards
-- ---------------------------------------------------------------------------

-- Mainline reads rewards by quest ID; classic only for the selected quest.
local function readRewards(self, questID, fn)
    if self.isMainline then return fn(questID) end

    local index = self:GetLogIndex(questID);
    if not index then return nil end

    return withSelected(index, fn, questID);
end

-- XP the quest gives when you turn it in (0 when none, or at max level).
function Compat:GetQuestRewardXP(questID)
    if not questID then return 0 end
    if self:IsQuestLogOpen() then return rewardXPCache[questID] or 0 end

    -- Classic reads it by selecting the quest; a quest's reward doesn't change, so once is enough.
    if self.isClassic and rewardXPCache[questID] ~= nil and self:GetLogIndex(questID) then
        return rewardXPCache[questID];
    end

    local xp = readRewards(self, questID, function(id) return _G.GetQuestLogRewardXP(id) end);
    local ok, value = pcall(function() return (tonumber(xp) or 0) > 0 and tonumber(xp) or 0 end);

    rewardXPCache[questID] = ok and value or 0;

    return rewardXPCache[questID];
end

local function rewardItems(countFn, infoFn, questID)
    local items = {};
    local n = tonumber((try(countFn, questID))) or 0;

    for i = 1, n do
        local name, texture, count, quality = try(infoFn, i, questID);

        if type(name) == "string" and name ~= "" then
            items[#items + 1] = { name = name, texture = texture, count = tonumber(count) or 1, quality = tonumber(quality) };
        end
    end

    return items;
end

--[[
    { xp = <number>, money = <copper>, items = { {name, texture, count, quality}, ... }, choices = { ... } }
    or nil while the game hasn't loaded the quest's rewards yet.
]]
function Compat:GetQuestRewards(questID)
    if not questID then return nil end
    if self:IsQuestLogOpen() then return rewardCache[questID] end
    if self.isClassic and rewardCache[questID] then return rewardCache[questID] end

    if type(_G.HaveQuestRewardData) == "function" and try(_G.HaveQuestRewardData, questID) == false then
        return nil;
    end

    local xp = self:GetQuestRewardXP(questID);

    local rewards = readRewards(self, questID, function(id)
        return {
            xp = xp,
            money = tonumber((try(_G.GetQuestLogRewardMoney, id))) or 0,
            items = rewardItems(_G.GetNumQuestLogRewards, _G.GetQuestLogRewardInfo, id),
            choices = rewardItems(function(qid) return _G.GetNumQuestLogChoices(qid, true) end, _G.GetQuestLogChoiceInfo, id)
        };
    end);

    if rewards then rewardCache[questID] = rewards end

    return rewards;
end

-- ---------------------------------------------------------------------------
-- Quest items (the "use this on ..." item some quests give you)
-- ---------------------------------------------------------------------------

-- Returns link, texture, charges, showWhenComplete, logIndex, or nil if the quest has no usable item.
function Compat:GetQuestItem(questID)
    if not questID then return nil end

    if self:IsQuestLogOpen() then
        local cached = itemCache[questID];
        if not cached then return nil end
        return cached[1], cached[2], cached[3], cached[4], cached[5];
    end

    local index = self:GetLogIndex(questID);
    local link, texture, charges, showWhenComplete;
    if index then link, texture, charges, showWhenComplete = try(_G.GetQuestLogSpecialItemInfo, index) end

    if not link or not texture then
        itemCache[questID] = false;
        return nil;
    end

    itemCache[questID] = { link, texture, charges, showWhenComplete, index };

    return link, texture, charges, showWhenComplete, index;
end

-- Returns start, duration, enable for the quest item's cooldown (or nil).
function Compat:GetQuestItemCooldown(logIndex)
    if logIndex and not self:IsQuestLogOpen() then
        return try(_G.GetQuestLogSpecialItemCooldown, logIndex);
    end
end

-- ---------------------------------------------------------------------------
-- Timed quests
-- ---------------------------------------------------------------------------

-- Seconds left on a timed quest, or nil.
function Compat:GetQuestTimeLeft(questID)
    if not questID then return nil end

    local api = Q("GetTimeAllowed");
    if type(api) == "function" then
        local ok, total, elapsed = pcall(api, questID);
        if ok and type(total) == "number" and total > 0 and type(elapsed) == "number" then
            return math.max(0, total - elapsed);
        end
        if self.isMainline then return nil end
    end

    -- Classic: the game lists its quest timers, and which log entry each belongs to.
    local timers = { try(_G.GetQuestTimers) };
    if #timers == 0 then return nil end

    local index = self:GetLogIndex(questID);
    if not index then return nil end

    for i, seconds in ipairs(timers) do
        if try(_G.GetQuestIndexForTimer, i) == index then
            return tonumber(seconds);
        end
    end
end

-- ---------------------------------------------------------------------------
-- Daily and weekly quests
-- ---------------------------------------------------------------------------

-- "daily", "weekly" or nil, from the quest log's frequency value (Enum.QuestFrequency on mainline:
-- 1 daily, 2 weekly; classic: 1 or true for daily, 2 for weekly).
function Compat:GetQuestReset(frequency)
    if frequency == 1 or frequency == true then return "daily" end
    if frequency == 2 then return "weekly" end
    return nil;
end

-- Seconds until the daily or weekly reset, or nil when the game can't say.
function Compat:GetSecondsUntilReset(kind)
    local api = _G.C_DateAndTime;
    local seconds;

    if kind == "daily" then
        seconds = try(api and api.GetSecondsUntilDailyReset) or try(_G.GetQuestResetTime);
    elseif kind == "weekly" then
        seconds = try(api and api.GetSecondsUntilWeeklyReset);
    end

    seconds = tonumber(seconds);

    return seconds and seconds > 0 and seconds or nil;
end

-- ---------------------------------------------------------------------------
-- Maps / distance (used for "sort by proximity")
-- ---------------------------------------------------------------------------

local function M(name)
    return _G.C_Map and _G.C_Map[name];
end

function Compat:WorldPositionFromMap(uiMapID, x, y)
    if not uiMapID then return nil end

    local _, position = try(M("GetWorldPosFromMapPos"), uiMapID, { x = x, y = y });

    return position and position.x and position.y and position or nil;
end

function Compat:GetPlayerWorldPosition()
    local uiMapID = try(M("GetBestMapForUnit"), "player");
    local mapPosition = uiMapID and try(M("GetPlayerMapPosition"), uiMapID, "player");

    if not mapPosition then return nil end

    local _, position = try(M("GetWorldPosFromMapPos"), uiMapID, mapPosition);

    return position and position.x and position.y and position or nil;
end

function Compat:HasBuiltInQuestDistance()
    return type(Q("GetDistanceSqToQuest")) == "function";
end

-- Yards to the quest's next objective (or its turn-in), as WoW's own quest arrow measures it.
-- nil when the game has no location for it, or it is on another continent.
function Compat:GetBuiltInQuestDistance(questID)
    local squared, onContinent = try(Q("GetDistanceSqToQuest"), questID);

    if onContinent == false then return nil end

    local ok, yards = pcall(function()
        if type(squared) == "number" and squared >= 0 then return math.sqrt(squared) end
    end);

    return ok and yards or nil;
end

-- ---------------------------------------------------------------------------
-- What this game can do (features that need it are hidden where it can't)
-- ---------------------------------------------------------------------------

function Compat:HasQuestArrow()       -- WoW's own quest arrow and map waypoint (super tracking)
    local api = _G.C_SuperTrack;
    return self.isMainline and type(api) == "table" and type(api.SetSuperTrackedQuestID) == "function";
end

function Compat:HasNameplateQuestCheck() -- "is this unit part of one of my quests?"
    return type(Q("UnitIsRelatedToActiveQuest")) == "function";
end

function Compat:HasInteractHighlight() -- the Interact Key's soft targeting (Highlight Quest Objects)
    local ok, value = pcall(_G.GetCVar, "softTargetInteract");
    return ok and value ~= nil;
end

function Compat:HasEditMode()
    return type(_G.EditModeManagerFrame) == "table" and type(_G.EventRegistry) == "table";
end

function Compat:HasQuestWaypoints()   -- WoW's own location for a quest's next step
    return type(Q("GetNextWaypoint")) == "function";
end

-- ---------------------------------------------------------------------------
-- Diagnostics (/jtsqt status)
-- ---------------------------------------------------------------------------

function Compat:Describe()
    local function yes(value) return value and "yes" or "no" end

    return {
        "Game: " .. self:GetFlavorName() .. " (interface " .. tostring(interface) .. ", " .. (self.isMainline and "modern" or "classic") .. " quest log)",
        "Quest log API found: " .. yes(self:CanReadQuestLog()),
        "Quest watch API found: " .. yes(self.isMainline and (Q("AddQuestWatch") and Q("RemoveQuestWatch")) or (_G.AddQuestWatch and _G.RemoveQuestWatch)),
        "Blizzard tracker found: " .. yes(self:GetBlizzardTracker()),
        "Settings panel API: " .. yes(_G.Settings and _G.Settings.RegisterCanvasLayoutCategory),
        "Context menu API: " .. yes(_G.MenuUtil and _G.MenuUtil.CreateContextMenu),
        "Quest item API: " .. yes(_G.GetQuestLogSpecialItemInfo),
        "Built-in quest distance: " .. yes(self:HasBuiltInQuestDistance()),
        "Quest arrow: " .. yes(self:HasQuestArrow()) .. ", Edit Mode: " .. yes(self:HasEditMode())
    };
end
