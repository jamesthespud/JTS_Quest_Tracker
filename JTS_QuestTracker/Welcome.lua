local _, ns = ...

--[[
    Welcome screen.

    Shown once (per account) the first time this version of JTS Quest Tracker loads, and any time with
    /jtsqt welcome or the button in Advanced. It walks through the features people might not know
    about, one section per page (Questing, Group, Tracker; Next / Back, Finish on the last page), each
    with a checkbox that turns it on or off right there.

    Other files can add rows or sections with JQT:AddWelcomeSection(section) (the skin picker does).

    What's new: features carry the version they arrived in (added = "1.4.0"). When someone who has
    seen the welcome screen before loads a newer version with new features, they get a single
    "New in X.Y" page with just those (and a button for the full tour) instead of the whole tour.
    In the full tour, features new in this version are marked NEW.
]]

local JQT = JTS_QuestTracker;

local WIDTH, HEIGHT = 700, 450;

-- Footer, from the bottom edge up: the credit line, a thin rule, then the buttons and page names.
local CREDIT_STRIP = 26;              -- the rule sits here; the credit is below it
local BUTTONS_Y = CREDIT_STRIP + 10;  -- bottom of All Settings / Back / Next
local FOOTER = BUTTONS_Y + 24 + 14;   -- pages end here (buttons are 24 high, plus a gap)
local GREEN = { r = 0.2, g = 1, b = 0.6 };

local function p() return JQT.db.profile end

local function refresh() JQT:RefreshView() end

-- { title, text, get, set } per feature.
local FEATURES = {
    {
        title = "Announce to Party", group = "Group",
        text = "Your group sees each objective you finish in party chat.",
        get = function() return p().AlertParty end,
        set = function(v) p().AlertParty = v end
    },
    {
        title = "Party Progress", group = "Group",
        text = "See group members' progress under your quests (they need JTS QT too).",
        get = function() return p().PartyProgress ~= false end,
        set = function(v) p().PartyProgress = v; refresh() end
    },
    {
        title = "Auto-focus", group = "Questing",
        text = "WoW's quest arrow follows the quest you just progressed. Middle-click any quest to focus it.",
        get = function() return p().AutoFocusQuest end,
        set = function(v) p().AutoFocusQuest = v end
    },
    {
        title = "Show Distance", group = "Questing",
        text = "How far away each quest is, like 120 yd, after its name.",
        get = function() return p().ShowQuestDistance end,
        set = function(v)
            p().ShowQuestDistance = v;
            if JQT.UpdateDistanceTicker then JQT:UpdateDistanceTicker() end
            refresh();
        end
    },
    {
        title = "Rewards in Tooltip", group = "Questing",
        text = "Hover a quest to see its XP, money and item rewards.",
        get = function() return p().ShowQuestRewards end,
        set = function(v) p().ShowQuestRewards = v end
    },
    {
        title = "Turn-in XP", group = "Questing",
        text = "The header shows quests ready to turn in and their XP.",
        get = function() return p().TurnInXPSummary end,
        set = function(v) p().TurnInXPSummary = v; refresh() end
    },
    {
        title = "Quest Item Buttons", group = "Questing",
        text = "Use a quest's item straight from the tracker.",
        get = function() return p().ShowQuestItems end,
        set = function(v)
            p().ShowQuestItems = v;
            if JQT.RefreshQuestItemData then JQT:RefreshQuestItemData() end
        end
    },
    {
        title = "Fade in Combat", group = "Tracker",
        text = "The tracker turns see-through while you fight.",
        get = function() return p().CombatVisibility == "Fade" end,
        set = function(v)
            p().CombatVisibility = v and "Fade" or "Show";
            if JQT.UpdateVisibility then JQT:UpdateVisibility() end
        end
    },
    {
        title = "Dungeon & Raid Quests Only", group = "Group",
        text = "Inside an instance, only its kind of quests are listed.",
        get = function() return p().DungeonQuestsOnly and p().RaidQuestsOnly end,
        set = function(v) p().DungeonQuestsOnly, p().RaidQuestsOnly = v, v; refresh() end
    },
    {
        title = "Expand Current Zone Only", group = "Tracker",
        text = "Your zone opens and the others fold away as you travel.",
        get = function() return p().ExpandCurrentZoneOnly end,
        set = function(v)
            p().ExpandCurrentZoneOnly = v;
            if JQT.ExpandCurrentZoneOnly then JQT:ExpandCurrentZoneOnly(true) end
        end
    },
    {
        title = "Quest Timers", group = "Questing",
        text = "Timed quests count down under their name.",
        get = function() return p().ShowQuestTimers end,
        set = function(v) p().ShowQuestTimers = v; refresh() end
    },
    {
        title = "Mark New Forever Quests", group = "Questing",
        text = "A blue infinity symbol on quests that are new in WoW Forever.",
        get = function() return p().ShowForeverMarker ~= false end,
        set = function(v) p().ShowForeverMarker = v; refresh() end
    },
    {
        title = "Share All on Dungeon Headers", group = "Group",
        text = "In a group, dungeon and raid headers get a Share all button.",
        get = function() return p().ShareAllOnInstanceHeaders ~= false end,
        set = function(v) p().ShareAllOnInstanceHeaders = v; refresh() end
    },
    {
        title = "Grow Upwards", group = "Tracker",
        text = "For a tracker near the bottom of the screen: it grows up, header below.",
        get = function() return p().GrowUp end,
        set = function(v) JQT:SetGrowUpwards(v) end
    },
    {
        title = "Keep Header in View", group = "Tracker",
        text = "The header with your counts stays pinned while you scroll.",
        get = function() return p().StickyHeader ~= false end,
        set = function(v)
            p().StickyHeader = v;
            if JQT.UpdateStickyHeader then JQT:UpdateStickyHeader() end
        end
    },
    {
        title = "Always Show Scroll Bar", group = "Tracker",
        text = "The scroll bar stays up instead of fading (long lists only).",
        get = function() return p().ShowScrollBar and p().ScrollBarAlways end,
        set = function(v)
            p().ScrollBarAlways = v;
            if v then p().ShowScrollBar = true end
            if JQT.tracker then JQT.tracker:UpdateSettings({ scrollBar = p().ShowScrollBar, scrollBarAlways = v }) end
        end
    },
    {
        title = "Minimap Button", group = "Tracker",
        text = "Left-click for settings, right-click to show or hide the tracker.",
        get = function() return not (p().MinimapIcon and p().MinimapIcon.hide) end,
        set = function(v)
            p().MinimapIcon = p().MinimapIcon or {};
            p().MinimapIcon.hide = not v;
            if JQT.UpdateMinimapButton then JQT:UpdateMinimapButton() end
        end
    },

    -- 1.4.0
    {
        title = "Auto-accept Quests", group = "Questing", added = "1.4.0",
        text = "Accepts the quests NPCs offer you. Hold Shift to do it yourself. Grey quests are skipped.",
        get = function() return p().AutoAcceptQuests end,
        set = function(v) p().AutoAcceptQuests = v end
    },
    {
        title = "Auto-turn-in Quests", group = "Questing", added = "1.4.0",
        text = "Hands in finished quests. Stops so you can pick when there's a choice of rewards.",
        get = function() return p().AutoTurnInQuests end,
        set = function(v) p().AutoTurnInQuests = v end
    },
    {
        title = "TomTom Waypoint When Focusing", group = "Questing", added = "1.4.0",
        text = "Needs TomTom. Focusing a quest also sets a TomTom arrow; right-click quests for one any time.",
        get = function() return p().TomTomOnFocus end,
        set = function(v) p().TomTomOnFocus = v end
    },
    {
        title = "Party Progress as a Count", group = "Group", added = "1.4.0",
        text = "A small group icon and a number by each quest instead of a row per member. Hover for details.",
        get = function() return p().PartyProgressDisplay ~= "Rows" end,
        set = function(v) p().PartyProgressDisplay = v and "Count" or "Rows"; refresh() end
    },
    {
        title = "Collapse in Instances", group = "Group", added = "1.4.0",
        text = "Dungeons, raids, battlegrounds: the tracker folds up to its header, and opens again when you leave.",
        get = function() return p().AutoCollapseInInstance end,
        set = function(v) p().AutoCollapseInInstance = v end
    },
    {
        title = "Drag to Reorder", group = "Tracker", added = "1.4.0",
        text = "Sorts quests by hand: drag one up or down to move it (the tracker must be unlocked).",
        get = function() return p().Sorting == "ByManual" end,
        set = function(v)
            if v then
                if p().Sorting ~= "ByManual" then p().SortingBeforeManual = p().Sorting end
                p().Sorting = "ByManual";
            elseif p().Sorting == "ByManual" then
                p().Sorting = p().SortingBeforeManual or "Disabled";
            end
            pcall(JQT.UpdateQuestProximityTimer, JQT);
            JQT:Sort();
        end
    },

    -- 1.5.0
    {
        title = "Quest Notes", group = "Questing", added = "1.5.0",
        text = "Right-click a quest > Add Note. It shows in the tooltip; the tick shows a note icon after the name.",
        get = function() return p().ShowQuestNoteIcon ~= false end,
        set = function(v) p().ShowQuestNoteIcon = v; refresh() end
    },

    -- 2.0.0
    {
        -- The full tour has its own Look page, so this one is only on the "New in" page.
        title = "Modern Skin", group = "Tracker", added = "2.0.0", newOnly = true,
        text = "A dark rounded panel, level badges and counts on the right. Untick for the classic look.",
        get = function() return p().Skin == "Modern" end,
        set = function(v) p().Skin = v and "Modern" or "Classic"; if JQT.ApplySkin then JQT:ApplySkin() end end
    },
    {
        title = "XP Bar", group = "Tracker", added = "2.0.0",
        text = "A thin bar under the header, with what your finished quests will add. Gold when they level you up.",
        get = function() return p().ShowXPBar ~= false end,
        set = function(v) p().ShowXPBar = v; refresh() end
    },
    {
        title = "Highlight Quest Objects", group = "World", added = "2.0.0",
        text = "Marks and outlines the nearest thing you can use, which in quest areas is mostly quest objects.",
        get = function() return JQT.IsHighlightingQuestObjects and JQT:IsHighlightingQuestObjects() end,
        set = function(v) if JQT.SetHighlightQuestObjects then JQT:SetHighlightQuestObjects(v) end end
    },
    {
        title = "Quest Item Glow", group = "World", added = "2.0.0",
        text = "A quest item button glows and sparkles when your target is in range for it.",
        get = function() return p().QuestItemGlow ~= false end,
        set = function(v) p().QuestItemGlow = v end
    },
    {
        title = "Quest Icons on Nameplates", group = "World", added = "2.0.0",
        text = "A gold ! by the nameplate of enemies you still need for a quest (nameplates on, V key).",
        get = function() return p().NameplateQuestIcons ~= false end,
        set = function(v) p().NameplateQuestIcons = v; if JQT.UpdateNameplateQuestIcons then JQT:UpdateNameplateQuestIcons() end end
    },

    -- 2.0.5
    {
        title = "Hide the Map's Quest Log", group = "Tracker", added = "2.0.5",
        text = "The map opens without its quest log for now. The arrow at the bottom of the map still opens it.",
        get = function() return p().HideMapQuestLog ~= false end,
        set = function(v)
            local option = JQT.mapQuestLogOptions and JQT.mapQuestLogOptions().hideMapQuestLog;
            if option then option.set(nil, v) else p().HideMapQuestLog = v end
        end
    },

    -- 2.0.6
    {
        title = "Colour Quest Names by Difficulty", group = "Tracker", added = "2.0.6",
        text = "Now in the Modern skin too. Untick to use your own colour (Colors).",
        get = function() return p().ColorHeadersByDifficultyLevel ~= false end,
        set = function(v) p().ColorHeadersByDifficultyLevel = v; refresh() end
    },

    -- 2.1.0
    {
        title = "Fade When Idle", group = "Tracker", added = "2.1.0",
        text = "The tracker fades while your mouse isn't over it and comes straight back when you point at it. Set how faint in Window > Visibility.",
        get = function() return p().FadeWhenIdle == true end,
        set = function(v) p().FadeWhenIdle = v; JTS_QuestTracker:UpdateIdleFade() end
    },

    -- 3.1.0
    {
        title = "Scenarios, Achievements & More", group = "Questing", added = "3.1.0",
        text = "Delves and scenarios, tracked achievements, tracked recipes and Traveler's Log activities join the world quests at the top.",
        get = function() return p().ShowScenarios ~= false and p().ShowTrackedAchievements ~= false end,
        set = function(v)
            p().ShowScenarios, p().ShowTrackedAchievements, p().ShowTrackedRecipes, p().ShowMonthlyActivities = v, v, v, v;
            refresh();
        end
    },
    {
        title = "Point to the Turn-in When Done", group = "Questing", added = "3.1.0",
        text = "When a quest is ready to hand in, you're pointed to where you turn it in.",
        get = function() return p().WaypointWhenDone == true end,
        set = function(v) p().WaypointWhenDone = v end
    },
    {
        title = "Daily & Weekly Reset Timers", group = "Tracker", added = "3.1.0",
        text = "Daily and weekly quests say when they reset, like  |cff9e9e9eDaily · resets in 4h 12m|r.",
        get = function() return p().ShowResetTimers ~= false end,
        set = function(v) p().ShowResetTimers = v; refresh() end
    },

    -- 3.2.0
    {
        title = "Focus Button", group = "Questing", added = "3.2.0",
        text = "A small arrow in front of each quest: click it to focus that quest, click again to stop.",
        get = function() return p().ShowFocusButton ~= false end,
        set = function(v) p().ShowFocusButton = v; refresh() end
    },

    -- 3.0.0
    {
        title = "World Quests & Bonus Objectives", group = "Questing", added = "3.0.0",
        text = "The bonus objectives and world quests around you, and the world quests you track from the map, pinned at the top.",
        get = function() return p().ShowAreaQuests ~= false end,
        set = function(v) p().ShowAreaQuests = v; refresh() end
    },

    -- 2.2.0 (ideas from Waltrapalo's fork)
    {
        title = "Minimal Skin", group = "Tracker", added = "2.2.0", newOnly = true,
        text = "A faint panel and plain text, with no badges or pills. Untick to go back to Modern.",
        get = function() return p().Skin == "Minimal" end,
        set = function(v)
            if v then
                if p().Skin ~= "Minimal" then p().SkinBeforeMinimal = p().Skin end
                p().Skin = "Minimal";
            else
                p().Skin = p().SkinBeforeMinimal or "Modern";
            end
            if JQT.ApplySkin then JQT:ApplySkin() end
        end
    },
    {
        title = "Ready Quests in Their Own Section", group = "Questing", added = "2.2.0",
        text = "Quests you can hand in sit together above the zones, in a section you can fold (Tracking > Sorting).",
        get = function() return p().TurnInPlacement == "Section" end,
        set = function(v) p().TurnInPlacement = v and "Section" or "Normal"; refresh() end
    },
    {
        title = "Turned In Today", group = "Questing", added = "2.2.0",
        text = "A foldable list at the bottom of the tracker of the quests you handed in today, with the time.",
        get = function() return p().ShowTurnedInToday == true end,
        set = function(v) p().ShowTurnedInToday = v; refresh() end
    },
    {
        title = "Move It in Edit Mode", group = "Tracker", added = "2.2.0",
        text = "In WoW's Edit Mode (Esc > Edit Mode), drag the tracker's blue box to move it, or its corner to resize it.",
        get = function() return p().ShowInEditMode ~= false end,
        set = function(v) p().ShowInEditMode = v end
    },
};

-- 3.0: drop what this version of the game can't do, and word the rest for it.
do
    local Compat = LibStub("JTSQTCompat-1.0");
    local unavailable = {
        ["Mark New Forever Quests"] = not Compat.isForever,
        ["Hide the Map's Quest Log"] = not Compat.isForever,
        ["Highlight Quest Objects"] = not Compat:HasInteractHighlight(),
        ["Quest Icons on Nameplates"] = not Compat:HasNameplateQuestCheck(),
        ["Move It in Edit Mode"] = not Compat:HasEditMode(),
        ["Scenarios, Achievements & More"] = not (Compat.isMainline and type(C_ContentTracking) == "table"),
        ["World Quests & Bonus Objectives"] = not (Compat.isMainline and type(GetTasksTable) == "function" and type(GetTaskInfo) == "function"),
    };

    for i = #FEATURES, 1, -1 do
        local feature = FEATURES[i];
        if unavailable[feature.title] then
            table.remove(FEATURES, i);
        elseif feature.title == "Auto-focus" and not Compat:HasQuestArrow() then
            feature.text = "The quest you just progressed becomes your focused quest. Middle-click any quest to focus it.";
        elseif feature.title == "Show Distance" and not Compat:HasBuiltInQuestDistance() then
            feature.text = "How far away each quest is, like 120 yd, after its name (needs Questie).";
        end
    end
end

-- Extra lines for the "New in" page, per version (things without an on/off switch).
local NEW_NOTES = {
    ["3.2.0"] = "|cffffd100Also new:|r two more skins, |cffffffffEllesmereUI|r and |cffffffffNaowh Forever|r, using Ellesmere's and Naowh's colours (thank you both; General > Look)  ·  every color is on one |cffffffffColors|r page, and your header, zone and background colors work in Modern and Minimal too  ·  resizing in Edit Mode shows on the tracker as you drag",
    ["3.1.0"] = "|cffffd100Also new:|r right-click a quest to share it with whoever in your group doesn't have it  ·  |cffffffff/jtsqt bug|r opens a bug report ready to copy",
    ["3.0.0"] = "|cffffd100Also new:|r JTS Quest Tracker now runs on WoW Forever, Retail, Classic Era, TBC Anniversary and MoP Classic",
    ["2.2.0"] = "|cffffd100Also new:|r the settings have a |cffffffffSearch|r page and a tidier layout (General, Tracking, Questing, Appearance, Alerts & Group, Window)  ·  TomTom waypoints use Questie's location when WoW has none",
    ["2.1.0"] = "|cffffd100Also new:|r a Tracker Scale slider (Window > Position & Size)  ·  rested XP shows as a faint band on the XP bar  ·  hover the header for this session's quests, XP per hour and time to level",
    ["2.0.6"] = "|cffffd100Also new:|r in the Modern skin, objectives follow your objective colour and Colour by Progress (Appearance > Objectives)",
    ["2.0.5"] = "|cffffd100Also new:|r more room above and below quest names so they aren't cut off (Appearance > Quest Names > Space Around Quest Names; 0 is the old look)",
    ["2.0.0"] = "|cffffd100Also new:|r bind a key to |cffffffffUse Quest Item|r (Key Bindings > AddOns > JTS Quest Tracker): it uses the focused or closest quest's item  ·  Safe to try: everything here can be turned off again",
    ["1.5.0"] = "|cffffd100Also new:|r right-click the tracker header > Clean Up Quest Log abandons your grey and failed quests in one go (it lists them first)  ·  /jtsqt cleanup",
    ["1.4.0"] = "|cffffd100Also new:|r Masque can skin the quest item buttons (Masque > JTS Quest Tracker > Quest Items)  ·  right-click a quest for a TomTom waypoint",
};

-- "1.3.10" -> { 1, 3, 10 }; nil when it isn't a version number.
local function parseVersion(version)
    if type(version) ~= "string" or not version:match("^%d") then return nil end

    local parts = {};
    for n in version:gmatch("%d+") do parts[#parts + 1] = tonumber(n) end

    return parts;
end

-- true when a is a newer version than b.
local function newer(a, b)
    local va, vb = parseVersion(a), parseVersion(b);
    if not va or not vb then return false end

    for i = 1, math.max(#va, #vb) do
        local x, y = va[i] or 0, vb[i] or 0;
        if x ~= y then return x > y end
    end

    return false;
end

-- The features added after the version the player last saw (and up to this one).
local function newSince(seen)
    local list = {};

    for _, feature in ipairs(FEATURES) do
        if feature.added and newer(feature.added, seen) and not newer(feature.added, ns.CONSTANTS.VERSION) then
            list[#list + 1] = feature;
        end
    end

    return list;
end

function JQT:GetNewWelcomeFeatures(seen)
    local titles = {};
    for _, feature in ipairs(newSince(seen or self.db.global.WelcomeSeen)) do titles[#titles + 1] = feature.title end

    return titles;
end

-- The order of the sections.
local GROUPS = { "Questing", "World", "Group", "Tracker" };

-- Extra sections from other files: { title = ..., build = function(parent, width) return height end }
local sections = {};

function JQT:AddWelcomeSection(section)
    table.insert(sections, section);
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local frame;
local checkboxes = {};

local function text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal");
    local path, _, flags = fs:GetFont();
    if path then fs:SetFont(path, size, flags) end
    fs:SetTextColor(color.r, color.g, color.b);
    fs:SetJustifyH(justify or "LEFT");
    fs:SetWordWrap(true);

    return fs;
end

local function featureRow(parent, feature, x, y, width)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate");
    check:SetSize(24, 24);
    check.feature = feature;
    check:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
    check:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false;
        pcall(feature.set, on);
        if PlaySound and SOUNDKIT then pcall(PlaySound, on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF) end
    end);

    local title = text(parent, 13, HIGHLIGHT_FONT_COLOR or { r = 1, g = 1, b = 1 });
    title:SetPoint("TOPLEFT", check, "TOPRIGHT", 4, -4);
    title:SetWidth(width - 32);
    local base = tostring(ns.CONSTANTS.VERSION or ""):match("^[%d%.]+");
    local isNew = feature.added and feature.added == base and not parent.isNewPage;
    title:SetText(feature.title .. (isNew and "  |cff33ff99NEW|r" or ""));

    local desc = text(parent, 11, { r = 0.7, g = 0.7, b = 0.7 });
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2);
    desc:SetWidth(width - 32);
    desc:SetText(feature.text);

    checkboxes[#checkboxes + 1] = { check = check, feature = feature };
end

-- One page per section; what each page is about.
local INTROS = {
    Questing = "Help with finding, tracking and finishing quests.",
    Group = "For questing with friends and in dungeons.",
    Tracker = "How the tracker looks and where it sits.",
    World = "Help spotting what your quests need, out in the world.",
};

local TIPS = "|cffffd100Tips:|r middle-click a quest to point WoW's quest arrow at it  ·  right-click quests and headers for menus  ·  Color Blind Mode (all 9 types) is in the settings";

local function build()
    if frame then return frame end

    frame = CreateFrame("Frame", "JTS_QuestTrackerWelcome", UIParent);
    frame:SetSize(WIDTH, HEIGHT);
    frame:SetPoint("CENTER");
    frame:SetFrameStrata("DIALOG");
    frame:SetToplevel(true);
    frame:SetClampedToScreen(true);
    frame:EnableMouse(true);
    frame:SetMovable(true);
    frame:RegisterForDrag("LeftButton");
    frame:SetScript("OnDragStart", frame.StartMoving);
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing);
    frame:Hide();

    -- Esc closes it.
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "JTS_QuestTrackerWelcome") end

    local bg = frame:CreateTexture(nil, "BACKGROUND");
    bg:SetAllPoints();
    bg:SetColorTexture(0.067, 0.078, 0.094, 0.96);

    local edge = frame:CreateTexture(nil, "BORDER");
    edge:SetPoint("TOPLEFT", -1, 1);
    edge:SetPoint("BOTTOMRIGHT", 1, -1);
    edge:SetColorTexture(1, 1, 1, 0.12);
    edge:SetDrawLayer("BACKGROUND", -1);

    local bar = frame:CreateTexture(nil, "ARTWORK");
    bar:SetPoint("TOPLEFT", 0, 0);
    bar:SetPoint("TOPRIGHT", 0, 0);
    bar:SetHeight(3);
    bar:SetColorTexture(GREEN.r, GREEN.g, GREEN.b, 1);

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton");
    close:SetPoint("TOPRIGHT", -2, -4);

    local icon = frame:CreateTexture(nil, "ARTWORK");
    icon:SetTexture("Interface\\AddOns\\JTS_QuestTracker\\Icon");
    icon:SetSize(40, 40);
    icon:SetPoint("TOPLEFT", 24, -20);

    local heading = text(frame, 20, GREEN);
    heading:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -2);
    heading:SetText("Welcome to JTS Quest Tracker");

    local version = text(frame, 12, { r = 0.6, g = 0.6, b = 0.6 });
    version:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -3);
    -- Kept clear of the close button, and allowed a second line rather than running off the edge.
    version:SetPoint("RIGHT", frame, "RIGHT", -40, 0);
    version:SetWordWrap(true);
    version:SetMaxLines(2);
    version:SetText("Version " .. tostring(ns.CONSTANTS.VERSION) .. "  ·  a quick tour of what you can turn on or off. Change any of it later in the settings.");

    -- Pages: extra sections first (the skin picker), then one per feature section.
    -- `tour` is the full walk-through; `pages` is what is showing (the tour, or the "New in" page).
    local tour = {};
    local pages = tour;
    -- A row of tabs (one per page) sits under the heading; the pages start below it.
    local TABS_Y, TAB_HEIGHT = -80, 22;
    local top, pageWidth = TABS_Y - TAB_HEIGHT - 12, WIDTH - 48;

    local function newPage(title)
        local page = CreateFrame("Frame", nil, frame);
        page:SetPoint("TOPLEFT", 24, top);
        page:SetPoint("BOTTOMRIGHT", -24, FOOTER);
        page:Hide();

        page.title = text(page, 16, NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 });
        page.title:SetPoint("TOPLEFT", 0, 0);
        page.title:SetText(title);
        page.name = title;

        tour[#tour + 1] = page;

        return page;
    end

    for _, section in ipairs(sections) do
        local page = newPage(section.title);

        local holder = CreateFrame("Frame", nil, page);
        holder:SetPoint("TOPLEFT", 0, -34);
        holder:SetSize(pageWidth, 10);

        local ok, height = pcall(section.build, holder, pageWidth);
        holder:SetHeight(math.max(1, ok and tonumber(height) or 1));
    end

    local columns, rowHeight = 2, 58;
    local columnWidth = (pageWidth - (columns - 1) * 28) / columns;

    for _, group in ipairs(GROUPS) do
        local members = {};
        for _, feature in ipairs(FEATURES) do
            if feature.group == group and not feature.newOnly then members[#members + 1] = feature end
        end

        if #members > 0 then
            local page = newPage(group);

            local intro = text(page, 12, { r = 0.7, g = 0.7, b = 0.7 });
            intro:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -4);
            intro:SetText(INTROS[group] or "");

            for i, feature in ipairs(members) do
                local column = (i - 1) % columns;
                local row = math.floor((i - 1) / columns);
                featureRow(page, feature, column * (columnWidth + 28), -50 - row * rowHeight, columnWidth);
            end
        end
    end

    -- Tips on the last page.
    local last = tour[#tour];
    if last then
        local tips = text(last, 11, { r = 0.75, g = 0.75, b = 0.75 });
        tips:SetPoint("BOTTOMLEFT", 0, 4);
        tips:SetWidth(pageWidth);
        tips:SetText(TIPS);
    end

    -- Footer: settings on the left, where you are in the middle, Back / Next on the right.
    local settings = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
    settings:SetSize(130, 24);
    settings:SetPoint("BOTTOMLEFT", 24, BUTTONS_Y);
    settings:SetText("All Settings");
    settings:SetScript("OnClick", function()
        frame:Hide();
        JQT:ToggleOptions();
    end);

    local nextButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
    nextButton:SetSize(110, 24);
    nextButton:SetPoint("BOTTOMRIGHT", -24, BUTTONS_Y);

    local backButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
    backButton:SetSize(90, 24);
    backButton:SetPoint("RIGHT", nextButton, "LEFT", -8, 0);
    backButton:SetText("Back");

    -- Tabs: every page by name across the full width, the current one in green and underlined.
    local tabs = {};

    local tabLine = frame:CreateTexture(nil, "ARTWORK");
    tabLine:SetPoint("TOPLEFT", 24, TABS_Y - TAB_HEIGHT);
    tabLine:SetPoint("TOPRIGHT", -24, TABS_Y - TAB_HEIGHT);
    tabLine:SetHeight(1);
    tabLine:SetColorTexture(1, 1, 1, 0.08);

    local credit = text(frame, 10, { r = 0.45, g = 0.45, b = 0.45 }, "CENTER");
    -- The credit has its own strip under the buttons, with a thin line between them.
    credit:SetPoint("BOTTOM", 0, 9);
    credit:SetWidth(WIDTH - 48);
    credit:SetWordWrap(false);

    local rule = frame:CreateTexture(nil, "ARTWORK");
    rule:SetPoint("BOTTOMLEFT", 24, CREDIT_STRIP);
    rule:SetPoint("BOTTOMRIGHT", -24, CREDIT_STRIP);
    rule:SetHeight(1);
    rule:SetColorTexture(1, 1, 1, 0.08);
    credit:SetText("A fork of Butter Quest Tracker by Butter Cookie Kitkat (MIT). Not affiliated with the original author.");

    local current = 1;
    local newPage; -- the "New in" page, rebuilt for whatever is new since the last visit

    local function showPage(index)
        current = math.max(1, math.min(#pages, index));

        for _, page in ipairs(tour) do page:Hide() end
        if newPage then newPage:Hide() end

        for i, page in ipairs(pages) do
            if i == current then page:Show() end
        end

        -- One page (the "New in" page) needs no tabs; it has its own title.
        local showTabs = #pages > 1;
        local tabWidth = pageWidth / math.max(1, #pages);

        for i = 1, math.max(#pages, #tabs) do
            local tab = tabs[i];

            if not tab and i <= #pages then
                tab = CreateFrame("Button", nil, frame);
                tab.label = text(tab, 13, { r = 0.6, g = 0.6, b = 0.6 }, "CENTER");
                tab.label:SetPoint("LEFT", 2, 0);
                tab.label:SetPoint("RIGHT", -2, 0);
                tab.underline = tab:CreateTexture(nil, "OVERLAY");
                tab.underline:SetPoint("BOTTOMLEFT", 8, 0);
                tab.underline:SetPoint("BOTTOMRIGHT", -8, 0);
                tab.underline:SetHeight(2);
                tab.underline:SetColorTexture(GREEN.r, GREEN.g, GREEN.b, 1);
                tab:SetScript("OnEnter", function(self) if not self.selected then self.label:SetTextColor(1, 1, 1) end end);
                tab:SetScript("OnLeave", function(self) if not self.selected then self.label:SetTextColor(0.6, 0.6, 0.6) end end);
                tabs[i] = tab;
            end

            if tab then
                if showTabs and i <= #pages then
                    local index = i;
                    tab:ClearAllPoints();
                    tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 24 + (i - 1) * tabWidth, TABS_Y);
                    tab:SetSize(tabWidth, TAB_HEIGHT);
                    tab:SetScript("OnClick", function() showPage(index) end);
                    tab.label:SetText(pages[i].name);
                    tab.selected = i == current;
                    if tab.selected then
                        tab.label:SetTextColor(GREEN.r, GREEN.g, GREEN.b);
                        tab.underline:Show();
                    else
                        tab.label:SetTextColor(0.6, 0.6, 0.6);
                        tab.underline:Hide();
                    end
                    tab:Show();
                else
                    tab:Hide();
                end
            end
        end
        if showTabs then tabLine:Show() else tabLine:Hide() end

        if current > 1 then backButton:Show() else backButton:Hide() end
        nextButton:SetText(current < #pages and "Next" or "Finish");
    end

    nextButton:SetScript("OnClick", function()
        if current < #pages then showPage(current + 1) else frame:Hide() end
    end);
    backButton:SetScript("OnClick", function() showPage(current - 1) end);

    frame.ShowPage = function(_, index) showPage(index) end;
    frame.GetPage = function() return current, #pages end;

    -- The "New in" page: just the features added since `seen`, with a way into the full tour.
    frame.ShowNew = function(_, seen)
        local features = newSince(seen);
        if #features == 0 then return false end

        if newPage then newPage:Hide() end

        newPage = CreateFrame("Frame", nil, frame);
        newPage:SetPoint("TOPLEFT", 24, top);
        newPage:SetPoint("BOTTOMRIGHT", -24, FOOTER);
        newPage.isNewPage = true;
        newPage.name = "New in " .. (tostring(ns.CONSTANTS.VERSION):match("^[%d%.]+") or tostring(ns.CONSTANTS.VERSION));

        -- "Also new" lines for each version in the list, under the checkboxes. They wrap to the page
        -- width, and the window grows to fit them.
        local rows = math.ceil(#features / columns);
        local noteVersions, notes = {}, {};
        for _, feature in ipairs(features) do noteVersions[feature.added] = true end
        local versionList = {};
        for version in pairs(noteVersions) do versionList[#versionList + 1] = version end
        table.sort(versionList, function(a, b) return a > b end); -- newest first
        for _, version in ipairs(versionList) do
            if NEW_NOTES[version] then notes[#notes + 1] = NEW_NOTES[version] end
        end

        local extra, noteHeight = nil, 0;
        if #notes > 0 then
            extra = text(newPage, 11, { r = 0.75, g = 0.75, b = 0.75 });
            extra:SetPoint("TOPLEFT", newPage, "TOPLEFT", 0, -50 - rows * rowHeight - 8);
            extra:SetWidth(pageWidth);
            extra:SetJustifyV("TOP");
            extra:SetSpacing(2);
            extra:SetText(table.concat(notes, "\n\n"));
            noteHeight = math.ceil(extra:GetStringHeight() or 0) + 8;
        end

        -- Tall enough for everything new (a long list when someone skipped several versions).
        local needed = -top + 50 + rows * rowHeight + noteHeight + 30 + FOOTER;
        if needed > frame:GetHeight() then
            frame:SetHeight(needed);
            local screenHeight = UIParent and UIParent:GetHeight();
            if type(screenHeight) == "number" and screenHeight > 0 and needed > screenHeight * 0.92 then
                frame:SetScale(screenHeight * 0.92 / needed);
            end
        end

        local title = text(newPage, 16, GREEN);
        title:SetPoint("TOPLEFT", 0, 0);
        title:SetText(newPage.name);

        local intro = text(newPage, 12, { r = 0.7, g = 0.7, b = 0.7 });
        intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4);
        intro:SetWidth(pageWidth - 140);
        intro:SetText("New since you last looked" .. (parseVersion(seen) and (" (" .. seen .. ")") or "") .. ". Tick what you'd like on, untick what you don't.");

        local tourButton = CreateFrame("Button", nil, newPage, "UIPanelButtonTemplate");
        tourButton:SetSize(120, 22);
        tourButton:SetPoint("TOPRIGHT", 0, 2);
        tourButton:SetText("Full Tour");
        tourButton:SetScript("OnClick", function()
            pages = tour;
            showPage(1);
        end);
        newPage.tourButton = tourButton;

        for i, feature in ipairs(features) do
            local column = (i - 1) % columns;
            local row = math.floor((i - 1) / columns);
            featureRow(newPage, feature, column * (columnWidth + 28), -50 - row * rowHeight, columnWidth);
        end

        for _, entry in ipairs(checkboxes) do
            local ok, value = pcall(entry.feature.get);
            entry.check:SetChecked(ok and value and true or false);
        end

        pages = { newPage };
        showPage(1);

        return true;
    end;

    -- Tall enough for the biggest page, smaller on small screens.
    local tallest = 0;
    for _, group in ipairs(GROUPS) do
        local n = 0;
        for _, feature in ipairs(FEATURES) do if feature.group == group and not feature.newOnly then n = n + 1 end end
        tallest = math.max(tallest, math.ceil(n / columns));
    end

    local height = -top + 50 + tallest * rowHeight + 40 + FOOTER;
    frame:SetHeight(math.max(HEIGHT, height));

    local screenHeight = UIParent and UIParent:GetHeight();
    if type(screenHeight) == "number" and screenHeight > 0 and frame:GetHeight() > screenHeight * 0.92 then
        frame:SetScale(screenHeight * 0.92 / frame:GetHeight());
    end

    frame:SetScript("OnShow", function()
        for _, entry in ipairs(checkboxes) do
            local ok, value = pcall(entry.feature.get);
            entry.check:SetChecked(ok and value and true or false);
        end

        if not frame.keepPage then
            pages = tour;
            showPage(1);
        end
        frame.keepPage = nil;
    end);

    frame:SetScript("OnHide", function()
        JQT.db.global.WelcomeSeen = ns.CONSTANTS.VERSION;
    end);

    showPage(1);

    return frame;
end

-- onlyNewSince: a version; shows just the "New in" page for features added after it.
function JQT:ShowWelcome(onlyNewSince)
    local ok, window = pcall(build);
    if not ok or not window then
        self:LogError("Welcome screen:", window);
        return;
    end

    if window:IsShown() then window.keepPage = nil end

    if onlyNewSince then
        local shown, hasNew = pcall(window.ShowNew, window, onlyNewSince);
        if shown and hasNew then
            window.keepPage = not window:IsShown();
        elseif not shown then
            self:LogError("Welcome screen:", hasNew);
        end
    end

    window:Show();
end

-- First login: the full tour. A returning player on a version with new features: just those.
-- Shown once things have settled (and never in combat).
hooksecurefunc(JQT, "Initialize", function(self)
    local seen = self.db.global.WelcomeSeen;
    local onlyNew;

    if seen then
        if #newSince(seen) == 0 then
            if newer(ns.CONSTANTS.VERSION, seen) then self.db.global.WelcomeSeen = ns.CONSTANTS.VERSION end
            return;
        end
        onlyNew = seen;
    end

    C_Timer.After(4, function()
        if InCombatLockdown and InCombatLockdown() then
            local wait = CreateFrame("Frame");
            wait:RegisterEvent("PLAYER_REGEN_ENABLED");
            wait:SetScript("OnEvent", function(w) w:UnregisterAllEvents(); JQT:ShowWelcome(onlyNew) end);
        else
            JQT:ShowWelcome(onlyNew);
        end
    end);
end);

-- General > Welcome Screen
JQT.welcomeOptions = function()
    return {
        name = "Show Welcome Screen", type = "execute", width = 1.2,
        desc = "Opens the welcome screen again: a quick tour of the features you can turn on or off. Also /jtsqt welcome.",
        func = function()
            local ACD = LibStub("AceConfigDialog-3.0", true);
            if ACD then pcall(ACD.Close, ACD, "JTS_QuestTracker") end
            if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
            JQT:ShowWelcome();
        end
    };
end
