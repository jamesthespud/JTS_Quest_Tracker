local _, ns = ...

--[[
    Reset timers (3.1).

    Daily and weekly quests get a small line under their objectives saying when the game resets
    them, like  "Daily · resets in 4h 12m". On by default; Appearance > Objectives turns it off.
]]

local JQT = JTS_QuestTracker;
local Compat = LibStub("JTSQTCompat-1.0");

local MUTED = { r = 0.62, g = 0.62, b = 0.62 };

local function enabled()
    return JQT.db ~= nil and JQT.db.profile.ShowResetTimers ~= false;
end

function JQT:FormatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0));

    local days, hours, minutes = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60);

    if days > 0 then return days .. "d " .. hours .. "h" end
    if hours > 0 then return hours .. "h " .. minutes .. "m" end
    if minutes > 0 then return minutes .. "m" end
    return "<1m";
end

-- "Daily · resets in 4h 12m", or nil for a quest that doesn't reset.
function JQT:GetResetText(quest)
    local kind = quest and quest.reset;
    if not kind then return nil end

    local label = kind == "weekly" and "Weekly" or "Daily";
    local seconds = Compat:GetSecondsUntilReset(kind);

    return seconds and (label .. " · resets in " .. self:FormatDuration(seconds)) or label;
end

-- Pooled rows: a reused row must not still be an info row.
local fontAcquire = JTS_QuestTrackerFont.OnAcquire;
function JTS_QuestTrackerFont:OnAcquire(...)
    fontAcquire(self, ...);
    self.infoRow = nil;
end

local addQuest = JQT.AddQuest;

function JQT:AddQuest(quest, parent, ...)
    local result = addQuest(self, quest, parent, ...);

    local text = enabled() and self:GetResetText(quest);
    if not text then return result end

    local p = self.db.profile;
    local questContainer = self.questContainers[#self.questContainers];
    if not questContainer then return result end

    local row = self.tracker:Font({
        label = "    " .. text,
        size = math.max(8, (p.ObjectiveFontSize or 12) - 1),
        color = MUTED,
        container = questContainer,
        margin = { bottom = 2 }
    });

    row.infoRow = true; -- not an objective (Skin.lua)

    return result;
end

-- Keep the countdown current: once a minute while a daily or weekly quest is shown.
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(60, function()
        if not enabled() or not JQT.tracker or not JQT.questContainers then return end

        for _, container in pairs(JQT.questContainers) do
            local quest = container.metadata and container.metadata.quest;
            if quest and quest.reset then
                JQT:RefreshView();
                return;
            end
        end
    end);
end

-- Option (Appearance > Objectives)
JQT.resetTimerOptions = function()
    return {
        showResetTimers = {
            name = "Daily & Weekly Reset Timers", order = 50, width = 1.6, type = "toggle",
            desc = "Daily and weekly quests get a small line saying when they reset, like  |cff9e9e9eDaily · resets in 4h 12m|r.",
            get = function() return JQT.db.profile.ShowResetTimers ~= false end,
            set = function(_, value) JQT.db.profile.ShowResetTimers = value; JQT:RefreshView() end
        },
    };
end
