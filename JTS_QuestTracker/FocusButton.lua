--[[
    A small arrow in front of each quest that focuses it with one click (3.2, idea from
    YourExBestFriend's fork). Middle-click and the right-click menu still do the same.

    It sits in the empty margin left of the quest, so the quest's own layout stays as it was. Quest
    item buttons on the left side move over to make room (QuestItems.lua asks GetFocusButtonRoom).
]]

local JQT = JTS_QuestTracker;
local Compat = LibStub("JTSQTCompat-1.0");

local SIZE = 11;

local function enabled()
    return JQT.db ~= nil and JQT.db.profile.ShowFocusButton ~= false;
end

-- Scenarios, achievements, recipes and activities can't be focused.
function JQT:HasFocusButton(quest)
    return enabled() and quest ~= nil and quest.questID ~= nil and not quest.extraKind;
end

function JQT:GetFocusButtonRoom()
    return enabled() and SIZE or 0;
end

local function onEnter(self)
    if not self.quest then return end
    self.icon:SetAlpha(1);

    GameTooltip:SetOwner(self, "ANCHOR_LEFT");
    GameTooltip:AddLine(JQT:GetFocusMenuLabel(self.quest.questID));
    GameTooltip:AddLine(Compat:HasQuestArrow() and "Points WoW's arrow and map waypoint to this quest."
        or "Marks this as the quest you're working on.", 1, 1, 1, true);
    GameTooltip:Show();
end

local function onLeave(self)
    self.icon:SetAlpha(self.restAlpha or 1);
    GameTooltip:Hide();
end

local function createButton(container)
    local button = CreateFrame("Button", nil, container);
    button:SetSize(SIZE, SIZE + 2);

    button.icon = button:CreateTexture(nil, "ARTWORK");
    button.icon:SetAllPoints();
    if not (Compat:HasQuestArrow() and button.icon.SetAtlas and pcall(button.icon.SetAtlas, button.icon, "Navigation-Tracked-Icon")) then
        button.icon:SetTexture("Interface\\Minimap\\MiniMap-QuestArrow");
    end

    button:SetScript("OnEnter", onEnter);
    button:SetScript("OnLeave", onLeave);
    button:SetScript("OnClick", function(self)
        local quest = self.quest;
        if not quest then return end
        GameTooltip:Hide();
        JQT:ToggleFocus(quest);
    end);

    return button;
end

-- Every redraw hands out pooled rows: no button unless this row asks for one again.
local containerAcquire = JTS_QuestTrackerContainer.OnAcquire;
function JTS_QuestTrackerContainer:OnAcquire(...)
    containerAcquire(self, ...);

    if self.focusButton then
        self.focusButton.quest = nil;
        self.focusButton:Hide();
    end
end

local addQuest = JQT.AddQuest;
function JQT:AddQuest(quest, ...)
    local result = addQuest(self, quest, ...);
    if not self:HasFocusButton(quest) then return result end

    local container = self.questContainers[#self.questContainers];
    local button = container.focusButton or createButton(container);
    container.focusButton = button;

    local focused = self:IsFocused(quest.questID);
    button.quest = quest;
    button.restAlpha = focused and 1 or 0.35;
    button.icon:SetAlpha(button.restAlpha);
    button.icon:SetDesaturated(not focused);

    button:SetFrameLevel((container:GetFrameLevel() or 1) + 3);
    button:ClearAllPoints();
    button:SetPoint("TOPRIGHT", container, "TOPLEFT", -1, -(self.db.profile.QuestNameSpacing or 3));
    button:Show();

    return result;
end
