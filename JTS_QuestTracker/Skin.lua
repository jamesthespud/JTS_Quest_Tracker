local _, ns = ...

--[[
    Skins (2.0).

      Classic: the tracker as it has always looked.
      Modern:  a dark rounded panel, an accent bar and count pill on the header, small caps zone
               names with counts on the right, level badges, tag labels, objective counts on the
               right, rounded progress bars, check marks on finished objectives and a pill for
               "Ready to turn in". The focused quest gets a soft row highlight.
      Minimal: (2.2, idea from Waltrapalo's fork) the Modern layout pared back: a faint panel with
               no border, plain text instead of badges, labels and pills, zone names with -/+ to
               show whether they're open, and progress bars only if you want them.
      EllesmereUI and Naowh Forever: (3.2) the Minimal layout on a flat, square panel, made to sit
               next to those addons. EllesmereUI takes its accent colour and font from EllesmereUI
               itself when it's installed (through its skinning API, so it follows the player's
               EllesmereUI theme live). Naowh Forever reads the colours of the Naowh Forever theme
               the player picked (panel, 1px border, text and accent) and its font, or uses Naowh
               Forever's own default theme without it.

    Credit: the EllesmereUI skin's look (flat near-black panel, accent line along the top, accent
    zone names) and its fallback accent colours are Ellesmere's, from EllesmereUI and its quest
    tracker (https://www.curseforge.com/wow/addons/ellesmereui). The Naowh Forever skin's palette (panel, line,
    text and accent, and the default theme below) is Naowh's, from Naowh Forever
    (https://github.com/naowh-gaming/NaowhForever). Thank you both. Neither skin is made or endorsed by
    Ellesmere or Naowh, and no code or files of theirs are included.

    Modern doesn't replace any drawing code: the Classic code builds the rows as usual and this file
    restyles them right after. Pooled rows are reset every time they are handed out, so switching
    back to Classic leaves nothing behind. If restyling a row fails, that row stays Classic.
]]

local JQT = JTS_QuestTracker;
local JQTL = JTS_QuestTrackerLocale;
local Compat = LibStub("JTSQTCompat-1.0");
local Font = JTS_QuestTrackerFont;
local Container = JTS_QuestTrackerContainer;

local TEX = "Interface\\AddOns\\JTS_QuestTracker\\Textures\\";
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t ";

local TEXT = { r = 0.914, g = 0.925, b = 0.937 };      -- #e9ecef
local MUTED = { r = 0.769, g = 0.788, b = 0.808 };     -- #c4c9ce
local ZONE = { r = 0.604, g = 0.631, b = 0.663 };      -- #9aa1a9
local ZONE_COUNT = { r = 0.486, g = 0.514, b = 0.545 }; -- #7c838b
local PANEL = { r = 0.067, g = 0.078, b = 0.094 };     -- #111418

--[[
    What each skin drawn by the Modern code does differently.
      plain     no level badges, tag labels or pills, and -/+ in front of zone names (Minimal's layout)
      flat      square panel, progress bars and highlight, instead of rounded ones
      opacity   the setting for how solid the panel is, and its default
      bars      always draws progress bars (Minimal asks MinimalProgressBars)
]]
local LOOKS = {
    Modern = { opacity = "ModernOpacity", opacityDefault = 0.88 },
    Minimal = { plain = true, opacity = "MinimalOpacity", opacityDefault = 0.45 },
    Ellesmere = { plain = true, flat = true, bars = true, opacity = "EllesmereOpacity", opacityDefault = 0.75,
        panel = { r = 0.035, g = 0.035, b = 0.035 }, topLine = true },
    Naowh = { plain = true, flat = true, bars = true, opacity = "NaowhOpacity", opacityDefault = 0.97,
        pixelBorder = true },
};

function JQT:GetSkinLook()
    return self.db ~= nil and LOOKS[self.db.profile.Skin] or nil;
end

-- Every skin but Classic is drawn by the Modern code, so they all count as Modern.
function JQT:IsModernSkin()
    return self:GetSkinLook() ~= nil;
end

-- Minimal's layout (also used by the EllesmereUI and Naowh Forever skins).
function JQT:IsMinimalSkin()
    local look = self:GetSkinLook();
    return look ~= nil and look.plain == true;
end

local function look()
    return JQT:GetSkinLook() or LOOKS.Modern;
end

-- The skin's panel and text colours (Naowh Forever's come from its theme).
local function skinPanel()
    local l = look();
    return (l.panelColor and l.panelColor()) or l.panel or PANEL;
end

local function skinText()
    local l = look();
    return (l.text and l.text()) or TEXT;
end

local function panelOpacity()
    local l = look();
    return tonumber(JQT.db.profile[l.opacity]) or l.opacityDefault;
end

local function hexColor(hex, fallback)
    hex = type(hex) == "string" and hex:gsub("#", "") or "";
    if #hex == 8 then hex = hex:sub(3) end
    if #hex ~= 6 or hex:find("%X") then return fallback end

    return { r = tonumber(hex:sub(1, 2), 16) / 255, g = tonumber(hex:sub(3, 4), 16) / 255, b = tonumber(hex:sub(5, 6), 16) / 255 };
end

-- ---------------------------------------------------------------------------
-- EllesmereUI and Naowh Forever: colours and fonts from the addon you play with
-- ---------------------------------------------------------------------------

local euiSkin; -- EllesmereUI's skinning API, once it has handed it to us

local function lsmFont(...)
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true);
    if not lsm then return nil end

    for i = 1, select("#", ...) do
        local name = select(i, ...);
        local ok, path = pcall(lsm.Fetch, lsm, "font", name, true);
        if ok and path then return path end
    end
end

local FONT_DIR = "Interface\\AddOns\\JTS_QuestTracker\\Fonts\\";

-- EllesmereUI's own accent: the player's theme (green by default, bronze on WoW Forever).
local function euiAccent()
    local source = (euiSkin and euiSkin.GetAccentColor) or (EllesmereUI and EllesmereUI.GetAccentColor);
    if source then
        local ok, r, g, b = pcall(source);
        if ok and type(r) == "table" then r, g, b = r.r, r.g, r.b end
        if ok and tonumber(r) and tonumber(g) and tonumber(b) then return { r = r, g = g, b = b } end
    end

    return Compat.isForever and { r = 220 / 255, g = 167 / 255, b = 127 / 255 } or { r = 12 / 255, g = 210 / 255, b = 157 / 255 };
end

-- Naowh Forever's default theme (Naowh's palette, credited above), for when it isn't installed or
-- the client doesn't run it.
local NAOWH_DEFAULT = {
    panel = { r = 0x1e / 255, g = 0x20 / 255, b = 0x22 / 255 },
    line = { r = 0x37 / 255, g = 0x3b / 255, b = 0x40 / 255 },
    fg = { r = 0xf0 / 255, g = 0xf1 / 255, b = 0xf3 / 255 },
    accent = { r = 0x00 / 255, g = 0x91 / 255, b = 0xed / 255 },
};

-- One colour of the Naowh Forever theme the player picked (Naowh, Midnight, Slate, ...).
local function naowhColor(key)
    local theme = type(NaowhForever) == "table" and type(NaowhForever.THEME) == "table" and NaowhForever.THEME;
    local c = theme and theme[key];
    if type(c) == "table" and tonumber(c.r) and tonumber(c.g) and tonumber(c.b) then
        return { r = c.r, g = c.g, b = c.b };
    end

    return NAOWH_DEFAULT[key];
end

LOOKS.Ellesmere.accent = euiAccent;
LOOKS.Naowh.accent = function() return naowhColor("accent") end;
LOOKS.Naowh.panelColor = function() return naowhColor("panel") end;
LOOKS.Naowh.borderColor = function() return naowhColor("line") end;
LOOKS.Naowh.text = function() return naowhColor("fg") end;

-- A theme picked in Naowh Forever repaints the tracker too.
if type(NaowhForever) == "table" and type(NaowhForever.ApplyThemeColors) == "function" then
    hooksecurefunc(NaowhForever, "ApplyThemeColors", function()
        if JQT.db and JQT.db.profile.Skin == "Naowh" and JQT.tracker then JQT:ApplySkin() end
    end);
end

-- EllesmereUI's font when it's installed (the one the player picked there), or Expressway, which
-- EllesmereUI and ElvUI both share through SharedMedia, or our own narrow sans.
LOOKS.Ellesmere.font = function()
    if euiSkin and euiSkin.GetFont then
        local ok, path = pcall(euiSkin.GetFont);
        if ok and type(path) == "string" and path ~= "" then return path end
    end

    return lsmFont("Expressway") or (FONT_DIR .. "BarlowSemiCondensed-Medium.ttf");
end

-- The font picked in Naowh Forever (the Naowh font unless changed there), or the Naowh font from
-- SharedMedia, or our closest font.
LOOKS.Naowh.font = function()
    if type(NaowhForever) == "table" and type(NaowhForever.UIFontPath) == "function" then
        local ok, path = pcall(NaowhForever.UIFontPath);
        if ok and type(path) == "string" and path ~= "" then return path end
    end

    return lsmFont("Naowh", "Avant Garde") or (FONT_DIR .. "TitilliumWeb-SemiBold.ttf");
end

-- Hands our tracker to EllesmereUI's skinning, which players can switch off per addon there (Blizzard
-- Skins+ > Window Skins > Third-Party Addons). We only ask it for colours and the font.
if EllesmereUI and EllesmereUI.RegisterSkin then
    pcall(EllesmereUI.RegisterSkin, "JTS_QuestTracker", function(S)
        euiSkin = S;

        if S.OnLooksChanged then
            S.OnLooksChanged(function()
                if JQT.db and JQT.db.profile.Skin == "Ellesmere" then JQT:ApplySkin() end
            end);
        end

        if JQT.db and JQT.db.profile.Skin == "Ellesmere" then JQT:ApplySkin() end
    end);
end

-- The skin's font, while Font (Appearance > Text) is on Game Default.
local getFontPath = JQT.GetFontPath;
function JQT:GetFontPath(...)
    local path = getFontPath and getFontPath(self, ...);
    if path then return path end

    local l = self:GetSkinLook();
    if l and l.font then
        local ok, skinPath = pcall(l.font);
        if ok then return skinPath end
    end
end

-- The accent: yours (Colors page), or the skin's own while yours is the default.
local function accent()
    local l = look();
    local own = l.accent and l.accent() or { r = 0.2, g = 1, b = 0.6 };
    local value = JQT.db.profile.ModernAccent;

    if l.accent and (type(value) ~= "string" or value:upper() == ns.CONSTANTS.DB_DEFAULTS.profile.ModernAccent) then
        return own;
    end

    return hexColor(value, own);
end

-- A colour from the settings (Colors page), or the skin's own while that colour is still the default:
-- the defaults (gold text on black) are Classic's (3.2, idea from YourExBestFriend's fork).
local function chosenColor(key, own)
    local value = JQT.db.profile[key];
    if type(value) ~= "string" or value:upper() == ns.CONSTANTS.DB_DEFAULTS.profile[key] then return own end
    return hexColor(value, own);
end

-- A texture drawn from one of our rounded shapes, stretched without stretching its corners.
local function rounded(texture, file, margin)
    texture:SetTexture(TEX .. file);

    if texture.SetTextureSliceMargins then
        pcall(texture.SetTextureSliceMargins, texture, margin, margin, margin, margin);
        if texture.SetTextureSliceMode then pcall(texture.SetTextureSliceMode, texture, 0) end
    end
end

local function plain(texture)
    if texture.ClearTextureSlice then pcall(texture.ClearTextureSlice, texture) end
end

local function luminance(c)
    return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
end

-- ---------------------------------------------------------------------------
-- Row decorations (added to the tracker's text rows)
-- ---------------------------------------------------------------------------

local function regions(self)
    local d = self.modern;
    if d then return d end

    d = {};
    d.badgeBg = self:CreateTexture(nil, "ARTWORK");
    rounded(d.badgeBg, "Round4", 4);
    d.badgeText = self:CreateFontString(nil, "OVERLAY", "GameFontNormal");

    d.accent = self:CreateTexture(nil, "ARTWORK");
    rounded(d.accent, "Round4", 1);

    d.rightBg = self:CreateTexture(nil, "ARTWORK");
    d.rightText = self:CreateFontString(nil, "OVERLAY", "GameFontNormal");
    d.rightText:SetJustifyH("RIGHT");

    d.pill = self:CreateTexture(nil, "BACKGROUND");
    rounded(d.pill, "Round6", 6);

    d.all = { d.badgeBg, d.badgeText, d.accent, d.rightBg, d.rightText, d.pill };
    self.modern = d;

    return d;
end

local function fontInfo(self)
    local path, size, flags = self.font:GetFont();

    return path, size or 12, flags;
end

function Font:ModernReset()
    if self.modern then
        for _, region in ipairs(self.modern.all) do region:Hide() end
    end

    self.modernLeft, self.modernRight, self.modernPadY, self.modernMinHeight, self.modernLine = 0, 0, 0, 0, nil;
    self.shareReserve = nil;

    if self.barTrack then plain(self.barTrack); plain(self.barFill) end
end

function Font:ModernLayout()
    self.font:ClearAllPoints();
    self.font:SetPoint("TOPLEFT", self.modernLeft or 0, -((self.modernPadY or 0) + (self.namePadY or 0)));
    self.font:SetPoint("RIGHT", -(self.modernRight or 0), 0);
end

-- Coloured badge in front of the text (the quest level).
function Font:ModernBadge(text, bg)
    local d = regions(self);
    local path, size, flags = fontInfo(self);
    -- Dark text on light badges (yellow, green, the grey of easy quests), white on dark ones.
    local fg = luminance(bg) > 0.45 and { r = 0.06, g = 0.08, b = 0.06 } or { r = 1, g = 1, b = 1 };

    -- No outline on the badge: an outline around dark text on a light badge smudges the number.
    -- Nearly the size of the quest name, so the level reads at a glance.
    d.badgeText:SetFont(path, math.max(9, size - 1), "");
    d.badgeText:SetText(text);
    d.badgeText:SetTextColor(fg.r, fg.g, fg.b);
    if d.badgeText.SetShadowOffset then
        if fg.r > 0.5 then
            -- White on a dark badge: a soft shadow lifts it.
            d.badgeText:SetShadowColor(0, 0, 0, 0.6);
            d.badgeText:SetShadowOffset(1, -1);
        else
            d.badgeText:SetShadowOffset(0, 0);
        end
    end

    local width = math.max(18, math.ceil(d.badgeText:GetStringWidth()) + 10);
    local height = math.ceil(size) + 4;

    d.badgeBg:SetVertexColor(bg.r, bg.g, bg.b, 1);
    d.badgeBg:ClearAllPoints();
    d.badgeBg:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 2 - (self.namePadY or 0));
    d.badgeBg:SetSize(width, height);
    d.badgeText:ClearAllPoints();
    d.badgeText:SetPoint("CENTER", d.badgeBg, "CENTER", 0, 0);
    d.badgeBg:Show();
    d.badgeText:Show();

    self.modernLeft = width + 6;
    self.modernMinHeight = height - 2 + 2 * (self.namePadY or 0);
    self:ModernLayout();
end

-- Thin accent bar in front of the text (the tracker header).
function Font:ModernAccent(color)
    local d = regions(self);
    local _, size = fontInfo(self);

    d.accent:SetVertexColor(color.r, color.g, color.b, 1);
    d.accent:ClearAllPoints();
    d.accent:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0);
    d.accent:SetSize(3, math.ceil(size) + 1);
    d.accent:Show();

    self.modernLeft = 10;
    self:ModernLayout();
end

-- Text on the right: plain, in a soft pill ("pill") or an outlined box ("box").
function Font:ModernRight(text, color, style)
    local d = regions(self);
    local path, size, flags = fontInfo(self);

    d.rightText:SetFont(path, math.max(8, size - (style == "box" and 3 or 1)), flags);
    d.rightText:SetText(text);
    d.rightText:SetTextColor(color.r, color.g, color.b);
    d.rightText:ClearAllPoints();

    local width = math.ceil(d.rightText:GetStringWidth());

    if style then
        if style == "box" then
            rounded(d.rightBg, "Round4Border", 4);
            d.rightBg:SetVertexColor(1, 1, 1, 0.22);
        else
            rounded(d.rightBg, "Round6", 6);
            d.rightBg:SetVertexColor(1, 1, 1, 0.07);
        end

        d.rightBg:ClearAllPoints();
        d.rightBg:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, 2);
        d.rightBg:SetSize(width + (style == "box" and 8 or 14), math.ceil(size) + (style == "box" and 2 or 4));
        d.rightText:SetPoint("CENTER", d.rightBg, "CENTER", 0, 0);
        d.rightBg:Show();

        self.modernRight = width + (style == "box" and 8 or 14) + 6;
    else
        d.rightText:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, 0);
        self.modernRight = width + 8;
    end

    d.rightText:Show();
    self:ModernLayout();
end

-- Soft pill behind the text itself ("Ready to turn in").
function Font:ModernPill(color)
    local d = regions(self);
    local _, size = fontInfo(self);

    self.modernLeft, self.modernPadY = 8, 3;
    self:ModernLayout();

    local width = math.ceil(self.font:GetStringWidth()) + 16;
    local available = (self:GetWidth() or 0);
    if available > 0 then width = math.min(width, available) end

    d.pill:SetVertexColor(color.r, color.g, color.b, 0.16);
    d.pill:ClearAllPoints();
    d.pill:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0);
    d.pill:SetSize(width, math.ceil(size) + 6);
    d.pill:Show();
end

-- Rounded progress bars.
function Font:ModernBar()
    if self.progress == nil or not self.barTrack then return end

    local c = self.progressColor or { r = 1, g = 0.85, b = 0.2 };

    if look().flat then
        -- Square bars on a black track.
        plain(self.barTrack);
        self.barTrack:SetTexture("Interface\\Buttons\\WHITE8X8");
        self.barTrack:SetVertexColor(0, 0, 0, 0.6);
        plain(self.barFill);
        self.barFill:SetTexture("Interface\\Buttons\\WHITE8X8");
        self.barFill:SetVertexColor(c.r or 1, c.g or 1, c.b or 1, 1);
        return;
    end

    rounded(self.barTrack, "Bar", 2);
    self.barTrack:SetVertexColor(1, 1, 1, 0.09);
    rounded(self.barFill, "Bar", 2);
    self.barFill:SetVertexColor(c.r or 1, c.g or 1, c.b or 1, 1);
end

-- Every row is reset when it is handed out, so nothing carries over between skins.
local fontAcquire = Font.OnAcquire;
function Font:OnAcquire(...)
    fontAcquire(self, ...);
    self.modernMeasure = nil; -- a re-measure still waiting from the row's last use is dropped
    self:ModernReset();
    self:ModernLayout();
end

local setProgress = Font.SetProgress;
function Font:SetProgress(fraction, color)
    self.progressColor = color;

    if self.barTrack then plain(self.barTrack); plain(self.barFill) end

    return setProgress(self, fraction, color);
end

-- Objective rows keep their " - " prefix in Classic only (the timer updates its row in place).
local setLabel = Font.SetLabel;
function Font:SetLabel(label)
    if self.modernLine and type(label) == "string" then
        label = label:gsub("^ %- ", "");
    end

    return setLabel(self, label);
end

local textHeight = Font._textHeight;
function Font:_textHeight()
    local height = textHeight(self) + 2 * (self.modernPadY or 0);
    local minimum = (self.modernMinHeight or 0) + self:_barExtra();

    return math.max(height, minimum);
end

local containerAcquire = Container.OnAcquire;
function Container:OnAcquire(...)
    containerAcquire(self, ...);

    if self.modernRowBg then self.modernRowBg:Hide() end
    if self.modernDivider then self.modernDivider:Hide() end
    self.timerFont, self.headerFont = nil, nil;
end

-- Re-measures a row after restyling it, and tells the rows above about any change in height.
local function remeasure(font)
    local before = font:GetFullHeight();
    font:SetHeight(font:_textHeight());

    local delta = font:GetFullHeight() - before;
    if delta ~= 0 then font:UpdateParentsHeight(delta) end
end

local function restyle(font, fn)
    local before = font:GetFullHeight();
    fn();
    font:SetHeight(font:_textHeight());

    local delta = font:GetFullHeight() - before;
    if delta ~= 0 then font:UpdateParentsHeight(delta) end

    -- Modern squeezes the text between the level badge and the right-hand label, and the game
    -- only works out how wrapped text lays out a moment later: a name that wraps because of the
    -- squeeze ("Conflict at Darkspear / Islands") would keep a one-line row and run into the
    -- objective below. Measure again on the next frame (unless the row has been reused since).
    local token = {};
    font.modernMeasure = token;
    C_Timer.After(0, function()
        if font.modernMeasure == token and not font.__released and font:IsShown() then remeasure(font) end
    end);
end

-- ---------------------------------------------------------------------------
-- The panel
-- ---------------------------------------------------------------------------

-- EllesmereUI's line along the top, or Naowh Forever's 1px border.
local function edges(background, l)
    if background.topLine then background.topLine:Hide() end
    if background.pixelBorder then
        for _, edge in ipairs(background.pixelBorder) do edge:Hide() end
    end

    if l.topLine then
        background.topLine = background.topLine or background:CreateTexture(nil, "BORDER");
        local c = accent();
        background.topLine:SetColorTexture(c.r, c.g, c.b, 0.9);
        background.topLine:ClearAllPoints();
        background.topLine:SetPoint("TOPLEFT", background, "TOPLEFT", 0, 0);
        background.topLine:SetPoint("TOPRIGHT", background, "TOPRIGHT", 0, 0);
        background.topLine:SetHeight(1);
        background.topLine:Show();
    end

    if l.pixelBorder then
        if not background.pixelBorder then
            background.pixelBorder = {};
            for i = 1, 4 do background.pixelBorder[i] = background:CreateTexture(nil, "BORDER") end
        end

        local top, bottom, left, right = unpack(background.pixelBorder);
        local c = (l.borderColor and l.borderColor()) or { r = 0, g = 0, b = 0 };
        for _, edge in ipairs(background.pixelBorder) do
            edge:SetColorTexture(c.r, c.g, c.b, 1);
            edge:ClearAllPoints();
            edge:Show();
        end
        top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(1);
        bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT"); bottom:SetHeight(1);
        left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(1);
        right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(1);
    end
end

local function modernPanel(background)
    local l = look();
    background.texture = background.texture or background:CreateTexture(nil, "BACKGROUND");
    background.texture:SetAllPoints();
    if l.flat then
        plain(background.texture);
        background.texture:SetTexture("Interface\\Buttons\\WHITE8X8");
    else
        rounded(background.texture, "Round8", 8);
    end

    -- How solid it is comes from Panel Opacity, not from the colour's own transparency.
    local panel = chosenColor("BackgroundColor", skinPanel());
    background.texture:SetVertexColor(panel.r, panel.g, panel.b, panelOpacity());
    background.texture:Show();

    edges(background, l);

    if l.plain then
        if background.modernBorder then background.modernBorder:Hide() end
        return;
    end

    background.modernBorder = background.modernBorder or background:CreateTexture(nil, "BORDER");
    background.modernBorder:SetAllPoints();
    rounded(background.modernBorder, "Round8Border", 8);
    background.modernBorder:SetVertexColor(1, 1, 1, 0.08);
    background.modernBorder:Show();
end

local function classicPanel(background)
    if background.texture then
        plain(background.texture);
        background.texture:SetVertexColor(1, 1, 1, 1);
    end

    if background.modernBorder then background.modernBorder:Hide() end
    edges(background, {});
end

-- Hooked onto the tracker's own background once it exists.
local function hookPanel(tracker)
    local background = tracker.background;
    if not background or background.modernHooked then return end
    background.modernHooked = true;

    local setColor = background.SetBackgroundColor;
    function background:SetBackgroundColor(color)
        if JQT:IsModernSkin() then
            modernPanel(self);
        else
            classicPanel(self);
            setColor(self, color);
        end
    end

    local setVisibility = background.SetBackgroundVisibility;
    function background:SetBackgroundVisibility(visible)
        -- The Modern panel is always there.
        return setVisibility(self, JQT:IsModernSkin() or visible);
    end
end

function JQT:ApplySkin()
    if not self.tracker then return end

    hookPanel(self.tracker);
    -- The EllesmereUI and Naowh Forever skins bring their own font.
    if self.ApplyTextStyle then self:ApplyTextStyle() end

    local p = self.db.profile;
    self.tracker:SetBackgroundColor(p.BackgroundColor);
    self.tracker:SetBackgroundVisibility(p.BackgroundAlwaysVisible or p.DeveloperMode);
    self:RefreshView();
end

hooksecurefunc(JQT, "Initialize", function(self)
    if self:IsModernSkin() then self:ApplySkin() else hookPanel(self.tracker) end
end);

JQT:OnSettingsApplied(function(self) self:ApplySkin() end);

-- ---------------------------------------------------------------------------
-- Restyling the rows
-- ---------------------------------------------------------------------------

-- The quest name without the level and tag (those get their own badge and label). Minimal has no
-- badge or label, so there the name keeps them as your Quest Names settings say.
function JQT:GetModernQuestTitle(quest)
    local p = self.db.profile;
    local level, tags = p.QuestLevelDisplay, p.QuestTagStyle;

    if not self:IsMinimalSkin() then p.QuestLevelDisplay, p.QuestTagStyle = "None", "Off" end
    local ok, title = pcall(self.GetQuestHeader, self, quest);
    p.QuestLevelDisplay, p.QuestTagStyle = level, tags;

    if not ok then return quest.title or "" end

    -- The distance ("120 yd", Distance.lua) is a dim grey made for the Classic look; on the dark
    -- Modern panel it gets the same light grey as the objective counts.
    if type(title) == "string" then title = title:gsub("|cff9d9d9d", "|cffc4c9ce") end

    return title;
end

-- What the quest name row should say (Distance.lua keeps it up to date with this).
function JQT:GetQuestRowTitle(quest)
    if self:IsModernSkin() then return self:GetModernQuestTitle(quest) end

    return self:GetQuestHeader(quest);
end

local function lastElement(container)
    return container and container.elements and container.elements[#container.elements];
end

local function headerCount(self, visible, questCount)
    local p = self.db.profile;
    local max = Compat:GetMaxQuests();

    if p.QuestLogFullWarning and tonumber(questCount) then
        if questCount >= max then
            return "Log full", self:GetStatusColor("failed");
        elseif questCount >= (tonumber(p.QuestLogWarnAt) or 36) then
            return "Log " .. questCount .. "/" .. max, self:GetDifficultyColor(3);
        end
    end

    if p.TrackerHeaderFormat == "QuestsNumberVisible" then
        return visible .. " / " .. questCount, MUTED;
    elseif p.TrackerHeaderFormat == "QuestsNumberVisibleTotal" then
        return visible .. " / " .. max, MUTED;
    end
end

local function styleTrackerHeader(self, trackerContainer, visible, questCount)
    local header = lastElement(trackerContainer);
    local font = header and header.elements and header.elements[1];
    if not font or font.type ~= "font" then return end

    restyle(font, function()
        local label = JQTL:GetString('QT_QUESTS'):upper();

        -- What you are carrying back to town (Rewards.lua).
        local summary = self.db.profile.TurnInXPSummary and self.GetTurnInSummaryText and self:GetTurnInSummaryText();
        if summary then label = label .. "  " .. self:GetStatusColorCode("complete") .. summary .. "|r" end

        font:SetLabel(label);
        local color = chosenColor("TrackerHeaderFontColor", look().topLine and accent() or skinText());
        font:SetColor(color);
        font:SetHoverColor(color);
        font:ModernAccent(accent());

        local text, countColor = headerCount(self, visible, questCount);
        if text then font:ModernRight(text, countColor, not self:IsMinimalSkin() and "pill" or nil) end
    end);

    if self:IsMinimalSkin() then
        if header.modernDivider then header.modernDivider:Hide() end
        return;
    end

    -- A faint line between the header and the list.
    header.modernDivider = header.modernDivider or header:CreateTexture(nil, "ARTWORK");
    header.modernDivider:SetColorTexture(1, 1, 1, 0.07);
    header.modernDivider:ClearAllPoints();
    if self.db.profile.HeaderPosition == "Bottom" then
        -- Header below the list: the line goes between the list and the header.
        header.modernDivider:SetPoint("BOTTOMLEFT", header, "TOPLEFT", -10, 5);
        header.modernDivider:SetPoint("BOTTOMRIGHT", header, "TOPRIGHT", 10, 5);
    else
        header.modernDivider:SetPoint("TOPLEFT", header, "BOTTOMLEFT", -10, -5);
        header.modernDivider:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 10, -5);
    end
    header.modernDivider:SetHeight(1);
    header.modernDivider:Show();
end

-- The pinned header copy (StickyHeader.lua) looks like the real header.
function JQT:StyleStickyHeader(sticky, visible, questCount)
    local font = sticky.text;

    font:ModernReset();
    font:ModernLayout();

    if not self:IsModernSkin() then return end

    local label = JQTL:GetString('QT_QUESTS'):upper();
    local summary = self.db.profile.TurnInXPSummary and self.GetTurnInSummaryText and self:GetTurnInSummaryText();
    if summary then label = label .. "  " .. self:GetStatusColorCode("complete") .. summary .. "|r" end

    local headerColor = chosenColor("TrackerHeaderFontColor", look().topLine and accent() or skinText());
    font:SetLabel(label);
    font:SetColor(headerColor);
    font:SetHoverColor(headerColor);
    font:ModernAccent(accent());

    local minimal = self:IsMinimalSkin();
    local text, color = headerCount(self, visible, questCount);
    if text then font:ModernRight(text, color, not minimal and "pill" or nil) end

    -- Solid, so the rows scrolling underneath don't show through (Minimal: nearly, to suit its faint panel).
    local alpha = minimal and math.min(1, panelOpacity() + 0.45) or 1;
    local panel = chosenColor("BackgroundColor", skinPanel());
    sticky.bg:SetColorTexture(panel.r, panel.g, panel.b, alpha);
    sticky:SetHeight((font:GetRealHeight() or 12) + 14);
end

-- Zone names in small caps; Minimal adds - (open) or + (folded) in front.
function JQT:GetModernZoneLabel(zone)
    local label = tostring(self:GetZoneLabel(zone)):upper();

    if self:IsMinimalSkin() then
        local folded = self.db.char.CollapsedSections["Z-" .. zone];
        label = (folded and "+  " or "\226\136\146  ") .. label; -- U+2212 minus sign
    end

    return label;
end

-- Folding a zone (JTS_QuestTracker.lua) flips Minimal's -/+.
function JQT:OnZoneToggled(zone, font)
    if self:IsMinimalSkin() and font then pcall(font.SetLabel, font, self:GetModernZoneLabel(zone)) end
end

local function styleZoneHeader(self, zone, questsInZone)
    local header = self.questsContainer.elements[#self.questsContainer.elements - 1];
    local font = header and header.elements and header.elements[1];
    if not font or font.type ~= "font" then return end

    local p = self.db.profile;

    restyle(font, function()
        font:SetSize(math.max(9, (p.ObjectiveFontSize or 12) - 1));
        font:SetLabel(self:GetModernZoneLabel(zone));
        if self:IsReadySection(zone) then
            font:SetColor(self:GetStatusColor("complete"));
        else
            -- EllesmereUI and Naowh Forever colour zone names with their accent.
            font:SetColor(chosenColor("ZoneHeaderFontColor", look().accent and accent() or ZONE));
        end
        font:SetHoverColor(TEXT);

        if p.ZoneHeaderQuestCount then font:ModernRight(tostring(questsInZone), ZONE_COUNT) end

        -- "Share all" (Headers.lua) goes just left of the count.
        local share = header.jtsShareButton;
        if share and share:IsShown() then
            share:ClearAllPoints();
            share:SetPoint("TOPRIGHT", header, "TOPRIGHT", -(font.modernRight or 0), 0);
            font.modernRight = (font.modernRight or 0) + (share:GetWidth() or 40) + 6;
            font:ModernLayout();
        end
    end);
end

local function splitObjective(text)
    local name, count = text:match("^(.-):%s*(%d+%s*/%s*%d+)$");
    if name then return name, count end

    count, name = text:match("^(%d+%s*/%s*%d+)%s+(.+)$");
    if name then return name, count end

    return text, nil;
end

local function styleQuest(self, quest, questContainer)
    local p = self.db.profile;
    local title = questContainer.headerFont;
    if not title then return end

    local flashing = self:IsFlashing(quest.questID);
    local minimal = self:IsMinimalSkin();

    restyle(title, function()
        title:SetLabel(self:GetModernQuestTitle(quest));
        -- The name keeps the colour the tracker gave it (Appearance > Quest Names: by difficulty or
        -- your own colour, or flashing), the same as in Classic.

        if minimal then return end

        local level = tonumber(quest.level);
        if level and level > 0 then
            title:ModernBadge(tostring(level), self:GetDifficultyColor(quest.difficulty));
        end

        local okTag, tag = pcall(self.GetQuestTag, self, quest);
        if okTag and tag and p.QuestTagStyle ~= "Off" then
            local label = self:FormatQuestTag(tag, "Full"):match("^ %((.*)%)$");
            if label then title:ModernRight(label:upper(), MUTED, "box") end
        end
    end);

    local ready, failed = JQTL:GetString('QT_READY_TO_TURN_IN'), JQTL:GetString('QT_FAILED');
    local objectiveIndex = 0;

    for i = 1, #questContainer.elements do
        local row = questContainer.elements[i];

        if row.partyRow then
            -- A group member's progress (PartyProgress.lua): name on the left, progress on the right.
            local text = row.font:GetText() or "";
            local name, progress = text:match("^%s*(.-)  (.+)$");

            if name then
                local done = progress == "ready";
                restyle(row, function()
                    row:SetLabel(name);
                    row.modernLeft = 10;
                    row:ModernLayout();
                    row:ModernRight(done and (CHECK .. progress) or progress, done and self:GetStatusColor("complete") or ZONE);
                    row:SetColor(ZONE_COUNT);
                end);
            end
        elseif row.infoRow then
            -- A small note under the objectives (ResetTimers.lua): muted, not an objective.
            local text = (row.font:GetText() or ""):gsub("^%s+", "");
            restyle(row, function()
                row.modernLine = true;
                row:SetLabel(text);
                row:SetColor(MUTED);
                row:SetAlpha(0.7);
            end);
        elseif row ~= title and row.type == "font" then
            local text = (row.font:GetText() or ""):gsub("^ %- ", "");
            local isTimer = row == questContainer.timerFont;
            local objective;

            -- Objective rows come in the same order as the quest's objectives.
            if not isTimer and text ~= ready and text ~= failed and not quest.completed and not quest.failed then
                objectiveIndex = objectiveIndex + 1;
                objective = quest.objectives and quest.objectives[objectiveIndex];
            end

            restyle(row, function()
                row.modernLine = true;

                if text == ready then
                    local c = self:GetStatusColor("complete");
                    row:SetLabel(CHECK .. text);
                    row:SetColor(c);
                    if not minimal then row:ModernPill(c) end
                elseif text == failed then
                    local c = self:GetStatusColor("failed");
                    row:SetLabel(text);
                    row:SetColor(c);
                    if not minimal then row:ModernPill(c) end
                elseif isTimer then
                    row:SetLabel(text);
                else
                    local name, count = splitObjective(text);
                    local finished = objective and objective.completed and not flashing;

                    if finished then
                        row:SetLabel(CHECK .. text);
                        row:SetAlpha(0.45);
                    else
                        row:SetLabel(name);
                        -- The count follows the objective's colour when that carries meaning
                        -- (colour by progress, or flashing); otherwise it stays bright.
                        if count then
                            row:ModernRight(count, (flashing or p.ObjectiveColorByProgress) and row.color or TEXT);
                        end
                    end

                    -- The objective keeps the colour the tracker gave it (Appearance > Objectives).
                    if minimal and not look().bars and not p.MinimalProgressBars then
                        if row.progress ~= nil then row:SetProgress(nil) end
                    else
                        row:ModernBar();
                    end
                end
            end);
        end
    end

    -- A soft highlight behind the focused quest.
    if self:IsFocused(quest.questID) then
        local bg = questContainer.modernRowBg or questContainer:CreateTexture(nil, "BACKGROUND");
        questContainer.modernRowBg = bg;
        local glow;
        if look().flat then
            -- Square, in the accent colour unless you picked one.
            plain(bg);
            bg:SetTexture("Interface\\Buttons\\WHITE8X8");
            glow = chosenColor("FocusHighlightColor", accent());
        else
            rounded(bg, "Round8", 8);
            glow = hexColor(p.FocusHighlightColor, { r = 1, g = 1, b = 1 });
        end
        bg:SetVertexColor(glow.r, glow.g, glow.b, tonumber(p.FocusHighlightOpacity) or 0.05);
        bg:ClearAllPoints();
        bg:SetPoint("TOPLEFT", questContainer, "TOPLEFT", -6, 4);
        bg:SetPoint("BOTTOMRIGHT", questContainer, "BOTTOMRIGHT", 6, 0);
        bg:Show();
    end
end

local function guarded(name, fn)
    local ok, err = pcall(fn);
    if not ok then JQT:LogError("Modern skin (" .. name .. "):", err) end
end

local addTrackerHeader = JQT.AddTrackerHeader;
function JQT:AddTrackerHeader(trackerContainer, visibleCount, questCount, ...)
    local result = addTrackerHeader(self, trackerContainer, visibleCount, questCount, ...);

    if self:IsModernSkin() then
        guarded("header", function() styleTrackerHeader(self, trackerContainer, visibleCount, questCount) end);
    end

    return result;
end

local addZone = JQT.AddZone;
function JQT:AddZone(zone, questsInZone, ...)
    local zoneContainer = addZone(self, zone, questsInZone, ...);

    if self:IsModernSkin() then
        guarded("zone", function() styleZoneHeader(self, zone, questsInZone) end);
    end

    return zoneContainer;
end

local addQuest = JQT.AddQuest;
function JQT:AddQuest(quest, parent, ...)
    local result = addQuest(self, quest, parent, ...);

    if self:IsModernSkin() then
        local questContainer = self.questContainers[#self.questContainers];
        guarded("quest", function() styleQuest(self, quest, questContainer) end);
    end

    return result;
end

-- ---------------------------------------------------------------------------
-- Welcome screen: pick a look
-- ---------------------------------------------------------------------------

if JQT.AddWelcomeSection then
    JQT:AddWelcomeSection({
        title = "Look",
        build = function(parent, width)
            local choices = {
                { key = "Classic", text = "The tracker as it has always looked." },
                { key = "Modern", text = "Dark rounded panel, level badges, counts on the right." },
                { key = "Minimal", text = "A faint panel and plain text. Nothing extra." },
                { key = "Ellesmere", label = "EllesmereUI", text = "Ellesmere's EllesmereUI look, in your EllesmereUI colours." },
                { key = "Naowh", label = "Naowh Forever", text = "Naowh's Naowh Forever look, in your Naowh Forever theme." },
            };
            local buttons = {};
            local half = (width - 40) / 3; -- three looks to a row

            local function refresh()
                for _, b in ipairs(buttons) do
                    local selected = (JQT.db.profile.Skin or "Classic") == b.key;
                    b:SetText(selected and (b.label .. "  |TInterface\\RaidFrame\\ReadyCheck-Ready:0|t") or b.label);
                end
            end

            for i, choice in ipairs(choices) do
                local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate");
                button:SetSize(math.min(140, half), 24);
                button:SetPoint("TOPLEFT", parent, "TOPLEFT", ((i - 1) % 3) * (half + 20), -math.floor((i - 1) / 3) * 62);
                button.key = choice.key;
                button.label = choice.label or choice.key;
                button:SetScript("OnClick", function()
                    JQT.db.profile.Skin = choice.key;
                    JQT:ApplySkin();
                    refresh();
                end);

                local desc = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal");
                local path, _, flags = desc:GetFont();
                if path then desc:SetFont(path, 11, flags) end
                desc:SetTextColor(0.7, 0.7, 0.7);
                desc:SetJustifyH("LEFT");
                desc:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 2, -4);
                desc:SetWidth(half);
                desc:SetText(choice.text);

                buttons[i] = button;
            end

            parent:SetScript("OnShow", refresh);
            refresh();

            return 46 + 62;
        end
    });
end

-- ---------------------------------------------------------------------------
-- Options (General > Look)
-- ---------------------------------------------------------------------------

JQT.skinOptions = function()
    local function set(info, value)
        JQT.db.profile[info.arg] = value;
        JQT:ApplySkin();
    end

    local function notMinimal() return JQT.db.profile.Skin ~= "Minimal" end

    return {
        skin = {
            name = "Skin", order = 1, width = 1.0,
            desc = "|cffffffffClassic|r: the tracker as it has always looked.\n|cffffffffModern|r: a dark rounded panel, level badges, quest type labels, counts on the right and rounded progress bars.\n|cffffffffMinimal|r: a faint panel and plain text, with no badges, labels or pills.\n|cffffffffEllesmereUI|r: a flat panel with a line along the top, in your EllesmereUI accent colour and font (when EllesmereUI is installed).\n|cffffffffNaowh Forever|r: a dark square panel with a thin border, in the colours and font of your Naowh Forever theme (when Naowh Forever is installed).\n\nThanks to |cffffffffEllesmere|r (EllesmereUI) and |cffffffffNaowh|r (Naowh Forever): these skins use their looks and colour palettes. They aren't made or supported by Ellesmere or Naowh. Their font is used while Font (Appearance > Text) is on Game Default.\n\nNew installs start on Modern; you can switch any time.",
            type = "select", arg = "Skin",
            values = { Classic = "Classic", Modern = "Modern", Minimal = "Minimal", Ellesmere = "EllesmereUI", Naowh = "Naowh Forever" },
            sorting = { "Classic", "Modern", "Minimal", "Ellesmere", "Naowh" },
            set = set
        },
        opacity = {
            name = "Panel Opacity", order = 3, width = 1.0,
            desc = function()
                local l = JQT:GetSkinLook();
                local text = "How solid the panel is. Default is " .. math.floor((l and l.opacityDefault or 0.88) * 100 + 0.5) .. "%.";
                return JQT.db.profile.Skin == "Minimal" and (text .. " 0% leaves just the text.") or text;
            end,
            type = "range", min = 0, max = 1, step = 0.01, isPercent = true,
            get = function() return panelOpacity() end,
            set = function(_, value)
                local l = JQT:GetSkinLook();
                if not l then return end
                JQT.db.profile[l.opacity] = value;
                JQT:ApplySkin();
            end,
            hidden = function() return not JQT:IsModernSkin() end
        },
        minimalBars = {
            name = "Progress Bars in Minimal", order = 4, width = 1.4,
            desc = "Draws progress bars in the Minimal skin too. They also need Progress Bars on (Appearance > Objectives).",
            type = "toggle", arg = "MinimalProgressBars",
            set = set, hidden = notMinimal
        },
    };
end
