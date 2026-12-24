local _, ns = ...

--[[
    Quest focus for JTS Quest Tracker.

    WoW Forever's built-in quest helper (the on-screen arrow with distance, the map waypoint and
    the highlighted objective area) follows one "focused" quest, which Blizzard calls super-tracking.
    Blizzard's own tracker lets you pick it from its right-click menu; we hide that tracker, so this
    file gives ours the same:

      - "Focus Quest" / "Stop Focusing" in the right-click menu
      - middle-click a quest to focus it (or stop focusing it)
      - a marker in front of the focused quest's name
      - optional Auto-focus: the quest you just accepted or made progress on becomes the focus
]]

local JQT = JTS_QuestTracker;
local QLH = LibStub("JTSQTQuestLogHelper-1.0");
local Compat = LibStub("JTSQTCompat-1.0");

-- The same icon WoW's own navigation arrow uses. Classic has no such arrow: there, the minimap's
-- quest arrow.
local FOCUS_ICON = Compat:HasQuestArrow() and "|A:Navigation-Tracked-Icon:13:13|a "
    or "|TInterface\\Minimap\\MiniMap-QuestArrow:13:13|t ";

--[[
    Mainline: WoW's super-tracking (its arrow, map waypoint and highlighted area follow the focus).
    Classic has no super-tracking, so the focus is kept by us (per character): it still gets its
    marker, Auto-focus, and a TomTom waypoint if you use TomTom.
]]
local ownFocus = {
    GetSuperTrackedQuestID = function()
        return JQT.db and JQT.db.char.FocusedQuest or 0;
    end,
    SetSuperTrackedQuestID = function(questID)
        if JQT.db then JQT.db.char.FocusedQuest = (questID and questID ~= 0) and questID or nil end
    end,
};

local function superTrack()
    if Compat:HasQuestArrow() then return C_SuperTrack end
    return ownFocus;
end

-- Classic: forget the focus when that quest leaves the log.
if not Compat:HasQuestArrow() then
    QLH:OnQuestUpdated(function(updates)
        local focused = JQT.db and JQT.db.char.FocusedQuest;
        if focused and updates[focused] and updates[focused].abandoned then
            JQT.db.char.FocusedQuest = nil;
        end
    end);
end

-- A focus change waiting for combat to end or the map to close (0 = stop focusing), or nil.
local pendingFocus;

function JQT:GetFocusedQuestID()
    if pendingFocus ~= nil then
        return pendingFocus ~= 0 and pendingFocus or nil;
    end

    local api = superTrack();
    if not api or not api.GetSuperTrackedQuestID then return nil end

    local ok, questID = pcall(api.GetSuperTrackedQuestID);

    return ok and questID and questID ~= 0 and questID or nil;
end

function JQT:IsFocused(questID)
    return questID ~= nil and questID == self:GetFocusedQuestID();
end

-- questID 0 or nil stops focusing. Changing the focus redraws the world map's quest pins, so it
-- waits until you are out of combat and the map is closed (see Compat:RunWhenMapSafe); the tracker
-- shows the new focus straight away. Returns true when it happened now.
function JQT:SetFocusedQuest(questID)
    local api = superTrack();
    if not api or not api.SetSuperTrackedQuestID then return end

    questID = questID or 0;

    -- Our own focus (Classic) has nothing to wait for.
    if api == ownFocus then
        api.SetSuperTrackedQuestID(questID);
        if self.tracker then self:RefreshView() end
        return true;
    end

    pendingFocus = questID;

    local now = Compat:RunWhenMapSafe("focus", function()
        pendingFocus = nil;
        pcall(api.SetSuperTrackedQuestID, questID);

        if JQT.tracker then JQT:RefreshView() end
    end);

    if not now and self.tracker then self:RefreshView() end

    return now;
end

local function say(message)
    print(ns.CONSTANTS.LOGGER.PREFIX .. ns.CONSTANTS.LOGGER.TYPES.INFO.COLOR, message);
end

-- By hand (middle-click or the menu): say so when it has to wait.
function JQT:ToggleFocus(quest)
    if not quest or not quest.questID then return end

    if not self:SetFocusedQuest(self:IsFocused(quest.questID) and 0 or quest.questID) and pendingFocus ~= nil then
        local inCombat = InCombatLockdown and InCombatLockdown();
        say("The map arrow switches when " .. (inCombat and "combat ends." or "you close the map."));
    end
end

-- Menu labels: Blizzard's own (translated) text, so it reads like their tracker.
function JQT:GetFocusMenuLabel(questID)
    if self:IsFocused(questID) then
        return STOP_SUPER_TRACK_QUEST or "Stop Focusing";
    end

    return SUPER_TRACK_QUEST or "Focus Quest";
end

-- ---------------------------------------------------------------------------
-- Marker in front of the focused quest's name
-- ---------------------------------------------------------------------------

local getQuestHeader = JQT.GetQuestHeader;

function JQT:GetQuestHeader(quest)
    local header = getQuestHeader(self, quest);

    -- The focus button (FocusButton.lua) already shows it.
    local button = self.HasFocusButton and self:HasFocusButton(quest);

    if self.db and self.db.profile.ShowFocusMarker and quest and not button and self:IsFocused(quest.questID) then
        header = FOCUS_ICON .. header;
    end

    return header;
end

-- ---------------------------------------------------------------------------
-- Keeping it up to date
-- ---------------------------------------------------------------------------

local events = CreateFrame("Frame");

-- The focus can also change from the quest map or Blizzard's own UI.
pcall(events.RegisterEvent, events, "SUPER_TRACKING_CHANGED");

events:SetScript("OnEvent", function()
    -- You picked a quest on the map (or the game changed it) while ours was waiting: yours wins.
    if pendingFocus ~= nil then
        pendingFocus = nil;
        Compat:CancelMapChange("focus");
    end

    if JQT.tracker and JQT.db and JQT.db.profile.ShowFocusMarker then
        JQT:RefreshView();
    end
end);

-- Auto-focus: the quest you just accepted or made progress on (the latest one, if several).
QLH:OnQuestUpdated(function(updates)
    if not JQT.db or not JQT.db.profile.AutoFocusQuest then return end

    local latest, latestTime;

    for questID, update in pairs(updates) do
        if not update.abandoned and (update.accepted or update.updated) and QLH:GetQuest(questID) then
            local when = update.lastUpdated or 0;

            if not latest or when >= latestTime then
                latest, latestTime = questID, when;
            end
        end
    end

    if latest and not JQT:IsFocused(latest) then
        JQT:SetFocusedQuest(latest);
    end
end);

-- ---------------------------------------------------------------------------
-- Options (Questing)
-- ---------------------------------------------------------------------------

JQT.focusOptions = function()
    return {
        name = Compat:HasQuestArrow() and "Quest Focus (map arrow)" or "Quest Focus",
        type = "group",
        inline = true,
        order = 3,

        args = {
            desc = {
                name = Compat:HasQuestArrow()
                    and "The focused quest is the one WoW's built-in quest helper points you to: the arrow with distance on your screen, its map waypoint and its highlighted area. Focus a quest from its right-click menu or by middle-clicking it."
                    or "The focused quest is the one you're working on: it gets a marker in the tracker, and a TomTom waypoint if you use TomTom (Questing > Other Addons). Focus a quest from its right-click menu or by middle-clicking it.",
                type = "description",
                fontSize = "medium",
                order = 1
            },

            showMarker = {
                name = "Mark the Focused Quest",
                desc = "Shows the navigation icon in front of the focused quest's name.",
                type = "toggle",
                width = 1.6,
                order = 2,

                get = function() return JQT.db.profile.ShowFocusMarker end,
                set = function(_, value)
                    JQT.db.profile.ShowFocusMarker = value;
                    JQT:RefreshView();
                end
            },

            autoFocus = {
                name = "Auto-focus",
                desc = Compat:HasQuestArrow() and "Focuses the quest you just accepted or made progress on, so the arrow follows what you are doing."
                    or "Focuses the quest you just accepted or made progress on.",
                type = "toggle",
                width = 1.2,
                order = 3,

                get = function() return JQT.db.profile.AutoFocusQuest end,
                set = function(_, value) JQT.db.profile.AutoFocusQuest = value end
            },

            focusButton = {
                name = "Focus Button",
                desc = "Puts a small arrow in front of each quest. Click it to focus the quest, click it again to stop. It lights up on the focused quest.",
                type = "toggle",
                width = 1.2,
                order = 4,

                get = function() return JQT.db.profile.ShowFocusButton ~= false end,
                set = function(_, value)
                    JQT.db.profile.ShowFocusButton = value;
                    JQT:RefreshView();
                end
            },
        }
    };
end
