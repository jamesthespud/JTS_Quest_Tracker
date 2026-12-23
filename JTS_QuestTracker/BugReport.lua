local _, ns = ...

--[[
    Copyable bug report (3.1): /jtsqt bug

    Opens a window with everything a bug report needs, already selected so Ctrl+C copies it:
    the addon and game version, /jtsqt status, the recent JTS Quest Tracker errors (from BugSack /
    BugGrabber if installed, otherwise WoW's own error window and our own error messages), the
    settings you changed, and your other loaded addons.
]]

local JQT = JTS_QuestTracker;
local Compat = LibStub("JTSQTCompat-1.0");
local QLH = LibStub("JTSQTQuestLogHelper-1.0");

local MAX_ERRORS = 5;
local STACK_LINES = 8;

-- ---------------------------------------------------------------------------
-- Errors
-- ---------------------------------------------------------------------------

local ownErrors = {}; -- the latest messages from JQT:LogError, newest last

local logError = JQT.LogError;
function JQT:LogError(...)
    local parts = {};
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end

    ownErrors[#ownErrors + 1] = { message = table.concat(parts, " "), time = date and date("%H:%M:%S") };
    if #ownErrors > MAX_ERRORS then table.remove(ownErrors, 1) end

    return logError(self, ...);
end

local function ours(text)
    return type(text) == "string" and text:find("JTS_QuestTracker", 1, true) ~= nil;
end

local function trimStack(stack)
    if type(stack) ~= "string" then return nil end

    local lines = {};
    for line in stack:gmatch("[^\n]+") do
        lines[#lines + 1] = line;
        if #lines >= STACK_LINES then break end
    end

    return table.concat(lines, "\n");
end

local function recentErrors()
    local found = {};

    -- BugSack / BugGrabber keeps every error.
    local grabber = _G.BugGrabber;
    if type(grabber) == "table" and type(grabber.GetDB) == "function" then
        local ok, db = pcall(grabber.GetDB, grabber);
        if ok and type(db) == "table" then
            for i = #db, 1, -1 do
                local err = db[i];
                if type(err) == "table" and (ours(err.message) or ours(err.stack)) then
                    found[#found + 1] = { message = err.message, stack = err.stack, count = err.counter, time = err.time };
                    if #found >= MAX_ERRORS then break end
                end
            end
        end
    end

    -- WoW's own error window (only reads what it already has).
    local frame = _G.ScriptErrorsFrame;
    if #found == 0 and type(frame) == "table" and type(frame.errorData) == "table" then
        for i = #frame.errorData, 1, -1 do
            local err = frame.errorData[i];
            if type(err) == "table" and (ours(err.message) or ours(err.stack)) then
                found[#found + 1] = { message = err.message, stack = err.stack, count = err.count };
                if #found >= MAX_ERRORS then break end
            end
        end
    end

    for i = #ownErrors, 1, -1 do
        if #found >= MAX_ERRORS then break end
        found[#found + 1] = { message = ownErrors[i].message, time = ownErrors[i].time, own = true };
    end

    return found;
end

-- ---------------------------------------------------------------------------
-- The report
-- ---------------------------------------------------------------------------

local function changedSettings()
    local defaults = ns.CONSTANTS.DB_DEFAULTS and ns.CONSTANTS.DB_DEFAULTS.profile or {};
    local list = {};

    for key, value in pairs(JQT.db and JQT.db.profile or {}) do
        local default = defaults[key];
        if type(value) ~= "table" and value ~= default then
            list[#list + 1] = key .. " = " .. tostring(value);
        end
    end

    table.sort(list);

    return list;
end

local function loadedAddons()
    local api = _G.C_AddOns;
    local count = tonumber((api and api.GetNumAddOns and select(2, pcall(api.GetNumAddOns))) or (_G.GetNumAddOns and _G.GetNumAddOns())) or 0;
    local list = {};

    for i = 1, count do
        local name = api and api.GetAddOnInfo and select(2, pcall(api.GetAddOnInfo, i));
        if type(name) ~= "string" and _G.GetAddOnInfo then name = _G.GetAddOnInfo(i) end

        local loaded = api and api.IsAddOnLoaded and select(2, pcall(api.IsAddOnLoaded, i));
        if loaded == nil and _G.IsAddOnLoaded then loaded = _G.IsAddOnLoaded(i) end

        if type(name) == "string" and loaded and name ~= "JTS_QuestTracker" then
            local version = api and api.GetAddOnMetadata and select(2, pcall(api.GetAddOnMetadata, name, "Version"));
            list[#list + 1] = (type(version) == "string" and version ~= "") and (name .. " " .. version) or name;
        end
    end

    table.sort(list);

    return list;
end

function JQT:BuildBugReport()
    local lines = {};
    local function add(text) lines[#lines + 1] = text or "" end

    local version, build = GetBuildInfo();
    add("JTS Quest Tracker " .. tostring(ns.CONSTANTS.VERSION));
    add("Game: " .. Compat:GetFlavorName() .. " " .. tostring(version) .. " (build " .. tostring(build) .. ", interface " .. tostring(Compat.interface) .. "), " .. tostring(GetLocale()));
    add("When: " .. (date and date("%Y-%m-%d %H:%M") or "?"));
    add("");

    add("## Status");
    for _, line in ipairs(Compat:Describe()) do add(line) end

    local watched = 0;
    local QWH = LibStub("JTSQTQuestWatchHelper-1.0");
    for questID in pairs(QLH:GetQuests() or {}) do
        if QWH:IsWatched(questID) then watched = watched + 1 end
    end
    add("Quests found: " .. tostring(QLH:GetQuestCount()) .. ", tracked: " .. watched);
    add("Skin: " .. tostring(self.db.profile.Skin) .. ", sorting: " .. tostring(self.db.profile.Sorting));
    add("");

    add("## Recent errors");
    local errors = recentErrors();
    if #errors == 0 then
        add("None recorded.");
    else
        for i, err in ipairs(errors) do
            add(i .. ". " .. (err.time and ("[" .. tostring(err.time) .. "] ") or "") .. tostring(err.message)
                .. ((err.count and err.count > 1) and (" (x" .. err.count .. ")") or ""));
            local stack = trimStack(err.stack);
            if stack then add(stack) end
        end
    end
    add("");

    add("## Settings changed from the defaults");
    local settings = changedSettings();
    add(#settings > 0 and table.concat(settings, ", ") or "None.");
    add("");

    add("## Other addons loaded");
    local addons = loadedAddons();
    add(#addons > 0 and table.concat(addons, ", ") or "None.");

    return table.concat(lines, "\n");
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local window;

local function createWindow()
    local frame = CreateFrame("Frame", "JTS_QuestTrackerBugReport", UIParent, "BackdropTemplate");
    frame:SetSize(560, 420);
    frame:SetPoint("CENTER");
    frame:SetFrameStrata("DIALOG");
    frame:SetMovable(true);
    frame:EnableMouse(true);
    frame:RegisterForDrag("LeftButton");
    frame:SetScript("OnDragStart", frame.StartMoving);
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing);
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1,
    });
    frame:SetBackdropColor(0.07, 0.08, 0.10, 0.97);
    frame:SetBackdropBorderColor(0.25, 0.27, 0.30, 1);
    tinsert(UISpecialFrames, "JTS_QuestTrackerBugReport"); -- Esc closes it

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge");
    title:SetPoint("TOPLEFT", 16, -14);
    title:SetText("JTS Quest Tracker bug report");

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6);
    hint:SetPoint("RIGHT", frame, "RIGHT", -16, 0);
    hint:SetJustifyH("LEFT");
    hint:SetText("It's already selected: press Ctrl+C to copy it, then paste it into your report on GitHub or CurseForge, with what you were doing.");

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton");
    close:SetPoint("TOPRIGHT", -4, -4);

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate");
    scroll:SetPoint("TOPLEFT", 16, -64);
    scroll:SetPoint("BOTTOMRIGHT", -34, 46);

    local box = CreateFrame("EditBox", nil, scroll);
    box:SetMultiLine(true);
    box:SetAutoFocus(false);
    box:SetFontObject(ChatFontNormal);
    box:SetWidth(500);
    box:SetScript("OnEscapePressed", function() frame:Hide() end);
    -- Read-only: typing puts the report back.
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput and frame.report then self:SetText(frame.report); self:HighlightText() end
    end);
    scroll:SetScrollChild(box);
    frame.box = box;

    local selectAll = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
    selectAll:SetSize(120, 22);
    selectAll:SetPoint("BOTTOMLEFT", 16, 14);
    selectAll:SetText("Select All");
    selectAll:SetScript("OnClick", function() box:SetFocus(); box:HighlightText() end);

    local refresh = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
    refresh:SetSize(120, 22);
    refresh:SetPoint("LEFT", selectAll, "RIGHT", 8, 0);
    refresh:SetText("Refresh");
    refresh:SetScript("OnClick", function() JQT:ShowBugReport() end);

    return frame;
end

function JQT:ShowBugReport()
    window = window or createWindow();

    local ok, report = pcall(self.BuildBugReport, self);
    if not ok then report = "Couldn't build the report: " .. tostring(report) end

    window.report = report;
    window.box:SetText(report);
    window:Show();
    window.box:SetFocus();
    window.box:HighlightText();
end

-- Option (Advanced)
JQT.bugReportOptions = function()
    return {
        bugReport = {
            name = "Copy a Bug Report", order = 1, width = 1.2, type = "execute",
            desc = "Opens a window with your version, game, recent errors and settings, ready to copy into a bug report. Same as /jtsqt bug.",
            func = function() JQT:ShowBugReport() end
        },
    };
end
