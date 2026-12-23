local _, ns = ...

--[[
    Waypoint to the turn-in (3.1, off by default).

    When a quest becomes ready to hand in, the tracker focuses it, so you're pointed to where you
    turn it in:
      - WoW Forever and Retail: WoW's own quest arrow and map waypoint lead to the turn-in.
      - Classic: TomTom gets a waypoint to the turn-in (from Questie), if you have them installed.
    With "TomTom Waypoint When Focusing" on (Questing > Other Addons), TomTom follows on every game.
]]

local JQT = JTS_QuestTracker;
local QLH = LibStub("JTSQTQuestLogHelper-1.0");
local Compat = LibStub("JTSQTCompat-1.0");

local function enabled()
    return JQT.db ~= nil and JQT.db.profile.WaypointWhenDone == true;
end

local function say(message)
    print("|cff33ff99JTS QT:|r " .. message);
end

function JQT:PointToTurnIn(quest)
    if not quest then return end

    -- Focusing moves WoW's arrow (Forever / Retail) and, with that option on, TomTom (Integrations.lua).
    if self.SetFocusedQuest then self:SetFocusedQuest(quest.questID) end

    local pointed = Compat:HasQuestArrow();

    -- Classic has no arrow of its own: TomTom, unless focusing already set one.
    if not Compat:HasQuestArrow() and self.HasTomTom and self:HasTomTom() and not self.db.profile.TomTomOnFocus then
        pointed = self:SetTomTomWaypoint(quest, true) or pointed;
    elseif self.db.profile.TomTomOnFocus and self.HasTomTom and self:HasTomTom() then
        pointed = true;
    end

    if pointed then
        say(tostring(quest.title) .. " is done: pointing you to where you hand it in.");
    end
end

-- A quest just became ready: its progress moved up to done, or it was done the moment you took it
-- (talk-to quests).
QLH:OnQuestUpdated(function(updates)
    if not enabled() then return end

    local quests = QLH:GetQuests() or {};

    for questID, info in pairs(updates) do
        local quest = quests[questID];
        local justDone = info.accepted or (info.updated and (tonumber(info.previousCompletionPercent) or 0) < 1);

        if quest and quest.completed and not quest.failed and justDone then
            JQT:PointToTurnIn(quest);
            return; -- one at a time: the last arrow would win anyway
        end
    end
end);

-- Option (Questing > Quest Focus)
JQT.turnInWaypointOptions = function()
    return {
        waypointWhenDone = {
            name = "Point to the Turn-in When Done", order = 20, width = 1.8, type = "toggle",
            desc = Compat:HasQuestArrow()
                and "When a quest is ready to hand in, it becomes your focused quest, so WoW's arrow and map waypoint lead you to where you turn it in."
                or "When a quest is ready to hand in, it becomes your focused quest and TomTom gets a waypoint to where you turn it in (needs TomTom, and Questie for the location).",
            get = function() return JQT.db.profile.WaypointWhenDone == true end,
            set = function(_, value) JQT.db.profile.WaypointWhenDone = value end
        },
    };
end
