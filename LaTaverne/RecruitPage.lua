-- The Recruiting page (Recruit.lua): moving a character between the guilds of the alliance.
-- - Top: recruiting for my guild (members who may invite to the guild): the switch, until I log
--   out, then who's looking for a recruiter of my guild, to whisper.
-- - A line, then below: looking to join one or more guilds of the alliance (ticked, a note, until
--   I turn it off or this session only), then who is recruiting right now in the allied guilds.
local ADDON, ns = ...
local L = ns.L

local function Kit() return ns.UIKit end

local ROW_H = 40
local NOTE_MAX = 80
local CANDIDATE_ROWS = 3   -- rows of the "looking for a recruiter of your guild" list
local LIST_TOP = 106       -- that list's top, under the page's top
local PICK_STEP = 28       -- a line of guild boxes
local PICK_COL = 360       -- a column of guild boxes (two columns)

local panel
local draft = {} -- the guilds ticked before Start: [lowercased name] = true

local function Key(name) return strtrim(name):lower() end

local function Who(e)
    local K = Kit()
    return K.ClassColored(e.name, e.class) .. (ns.Vouch and ns.Vouch:Mark(e.name) or "")
        .. (e.tag and ("  |cff8fb8e8[" .. e.tag .. "]|r") or "")
end

-- Rows ----------------------------------------------------------------------------------------

local function InitCandidate(row, e)
    local K = Kit()
    if not row.init then
        row.init = true
        K.RowBackground(row)
        row.name = K.NewLabel(row, "")
        row.name:SetPoint("TOPLEFT", 6, -4)
        row.name:SetPoint("RIGHT", -80, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.note = K.NewLabel(row, "", "GameFontHighlightSmall")
        row.note:SetPoint("TOPLEFT", 6, -22)
        row.note:SetPoint("RIGHT", -80, 0)
        row.note:SetJustifyH("LEFT")
        row.note:SetWordWrap(false)
        row.whisper = K.NewButton(row, L["Whisper"], 70)
        row.whisper:SetPoint("RIGHT", -4, 0)
        row.whisper:SetScript("OnClick", function(self) ns.Recruit.Whisper(self:GetParent().entry.name) end)
    end
    row.entry = e
    row.name:SetText(Who(e) .. (e.level and ("  |cff808080" .. format(L["Level %d"], e.level) .. "|r") or ""))
    row.note:SetText(e.note or ("|cff808080" .. L["No note."] .. "|r"))
end

local function InitRecruiter(row, e)
    local K = Kit()
    if not row.init then
        row.init = true
        K.RowBackground(row)
        row.name = K.NewLabel(row, "")
        row.name:SetPoint("TOPLEFT", 6, -4)
        row.name:SetPoint("RIGHT", -80, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.info = K.NewLabel(row, "", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", 6, -22)
        row.info:SetPoint("RIGHT", -80, 0)
        row.info:SetJustifyH("LEFT")
        row.info:SetWordWrap(false)
        row.whisper = K.NewButton(row, L["Whisper"], 70)
        row.whisper:SetPoint("RIGHT", -4, 0)
        row.whisper:SetScript("OnClick", function(self) ns.Recruit.Whisper(self:GetParent().entry.name) end)
    end
    row.entry = e
    row.name:SetText(Who(e))
    row.info:SetText((e.guild or "?"):gsub("|", "||") .. (e.inst and ("  |cff808080(" .. L["in a dungeon"] .. ")|r") or ""))
end

-- The guild boxes -----------------------------------------------------------------------------

-- The guilds ticked on the page, in the Guild Info's order.
local function CheckedGuilds()
    local out = {}
    for _, cb in ipairs(panel.picks) do
        if cb:IsShown() and cb:GetChecked() then out[#out + 1] = cb.guild end
    end
    return out
end

local Fill -- (below)

-- A box ticked or unticked: while looking, the request changes at once (the last one unticked
-- stops it); before Start, only the draft.
local function OnPick(self)
    local R = ns.Recruit
    local j = R:GetJoin()
    if j then
        local list = CheckedGuilds()
        if #list == 0 then
            R:StopJoin(L["You're no longer looking to join a guild."])
        else
            R:SetJoin(list, panel.note:GetText(), j.keep)
        end
    else
        draft[Key(self.guild)] = self:GetChecked() and true or nil
    end
    Fill()
end

local function Pick(i)
    local K = Kit()
    local cb = panel.picks[i]
    if cb then return cb end
    cb = K.NewCheckbox(panel.bottom, "", OnPick)
    cb:SetPoint("TOPLEFT", 8 + ((i - 1) % 2) * PICK_COL, -24 - math.floor((i - 1) / 2) * PICK_STEP)
    K.WithTooltip(cb, { L["The guilds you'd like to join"],
        L["Only the guilds you tick see your request. Once started, a change goes out at once."] })
    panel.picks[i] = cb
    return cb
end

-- Fill ------------------------------------------------------------------------------------------

Fill = function()
    if not panel or not panel:IsShown() then return end
    local K, R, p = Kit(), ns.Recruit, panel
    local guild = R.GuildLabel(ns.Guild:GetName())

    -- Top: recruiting for my guild.
    local can = R:CanRecruit()
    p.recruit:SetShown(can)
    p.candidates:SetShown(can)
    p.candidatesTitle:SetShown(can)
    p.recruit.Text:SetText(format(L["Available to recruit for %s"], guild))
    p.recruit:SetChecked(R:IsRecruiting())
    local list = can and R:GetCandidates() or {}
    K.SetListData(p.candidates, list)
    p.leftHint:ClearAllPoints()
    if not can then
        p.leftHint:SetPoint("TOPLEFT", 14, -60)
        p.leftHint:SetText(L["Only members who may invite to the guild can recruit."])
    else
        p.leftHint:SetPoint("TOPLEFT", 14, -(LIST_TOP + 4))
        p.leftHint:SetText(#list == 0 and L["Nobody is looking for a recruiter of your guild right now."] or "")
    end
    p.leftHint:SetPoint("RIGHT", -14, 0)

    -- The line between them, and the lower part under it (higher when the top is one line).
    local top = can and -(LIST_TOP + CANDIDATE_ROWS * ROW_H + 10) or -84
    p.divider:ClearAllPoints()
    p.divider:SetPoint("TOPLEFT", 8, top)
    p.divider:SetPoint("TOPRIGHT", -8, top)
    p.bottom:ClearAllPoints()
    p.bottom:SetPoint("TOPLEFT", 0, top - 10)
    p.bottom:SetPoint("BOTTOMRIGHT", 0, 0)

    -- Below: looking to join. One box per guild of the alliance, mine too (its own recruiters).
    local j = R:GetJoin()
    local guilds = ns.Alliance:IsActive() and ns.Alliance:GetGuildsInOrder() or {}
    local ticked = 0
    for i, g in ipairs(guilds) do
        local cb = Pick(i)
        cb.guild = g.name
        cb.Text:SetText(R.GuildLabel(g.name) .. (ns.Guild:IsMyGuild(g.name) and (" " .. L["(your guild)"]) or ""))
        local on
        if j then on = R.Wants(j, g.name) else on = draft[Key(g.name)] and true or false end
        cb:SetChecked(on)
        if on then ticked = ticked + 1 end
        cb:Show()
    end
    for i = #guilds + 1, #p.picks do p.picks[i]:Hide() end
    p.pickHint:SetShown(#guilds == 0)
    local lines = math.max(1, math.ceil(#guilds / 2))
    p.note:ClearAllPoints()
    p.note:SetPoint("TOPLEFT", p.bottom, "TOPLEFT", 14, -24 - lines * PICK_STEP - 6)

    if j and not p.note:HasFocus() then p.note:SetText(j.note or "") end
    if j then p.keep:SetChecked(j.keep == true) end
    p.start:SetText(j and L["Stop"] or L["Start"])
    p.start:SetEnabled(j ~= nil or ticked > 0)
    if j then
        local sent = R:JoinGuilds()
        if #sent == 0 then
            p.joinState:SetText(L["None of the guilds you ticked is in the alliance anymore: nothing is sent."])
        elseif #sent > 1 then
            p.joinState:SetText(format(L["Looking for a recruiter of %d guilds: their recruiters see you, and you're told when one is available."], #sent))
        elseif ns.Guild:IsMyGuild(sent[1]) then
            p.joinState:SetText(format(L["Looking for a recruiter of %s: they see you, and you're told when one is available."], R.GuildLabel(sent[1])))
        else
            p.joinState:SetText(format(L["Looking to join %s: its recruiters see you, and you're told when one is available."], R.GuildLabel(sent[1])))
        end
    else
        p.joinState:SetText("")
    end

    K.SetListData(p.recruiters, R:GetRecruiters())
    p.rightHint:SetShown(#R:GetRecruiters() == 0)
end

-- Page ------------------------------------------------------------------------------------------

function ns.BuildRecruitPanel()
    local K = Kit()
    local p = K.NewPanel()
    panel = p
    p.picks = {}
    K.NewPageTitle(p, L["Recruiting"], { L["Recruiting"],
        L["Move a character from one guild of the alliance to another, without waiting for a recruiter by luck."],
        L["Members who may invite to the guild say they're available to recruit, until they log out. Players looking for a recruiter of a guild (an allied one, or their own) see them, are told when one becomes available, and whisper them."],
        L["Nothing is written in chat. Only the guilds you tick show your request, on their recruiters' page."] })

    -- Top: recruiting for my guild.
    local recruitTitle = K.NewLabel(p, L["Recruiting for your guild"], "GameFontNormalLarge")
    recruitTitle:SetPoint("TOPLEFT", 12, -36)
    p.recruit = K.NewCheckbox(p, "", function(self)
        if not ns.Recruit:SetRecruiting(self:GetChecked(), true) then self:SetChecked(false) end
        Fill()
    end)
    p.recruit:SetPoint("TOPLEFT", 8, -54)
    K.WithTooltip(p.recruit, { L["Available to recruit"],
        L["Those looking for a recruiter of your guild see you, are told, and whisper you; you see them in the list below. In a dungeon you stay available, marked so."],
        L["Until you log out (a /reload keeps it)."] })
    p.candidatesTitle = K.NewLabel(p, L["Looking for a recruiter of your guild"], "GameFontNormal")
    p.candidatesTitle:SetPoint("TOPLEFT", 12, -(LIST_TOP - 18))
    p.candidates = K.NewScrollList(p, ROW_H, InitCandidate)
    p.candidates:SetPoint("TOPLEFT", 8, -LIST_TOP)
    p.candidates:SetPoint("TOPRIGHT", -26, -LIST_TOP)
    p.candidates:SetHeight(CANDIDATE_ROWS * ROW_H)
    p.leftHint = K.NewLabel(p, "", "GameFontDisable") -- (placed by Fill)
    p.leftHint:SetJustifyH("LEFT")

    -- The line between recruiting and looking to join (placed by Fill).
    p.divider = p:CreateTexture(nil, "ARTWORK")
    p.divider:SetColorTexture(0.42, 0.35, 0.23, 0.6)
    p.divider:SetHeight(1)

    -- Below: looking to join (placed by Fill, under the line).
    local bottom = CreateFrame("Frame", nil, p)
    p.bottom = bottom

    local joinTitle = K.NewLabel(bottom, L["Looking to join a guild (one or more)"], "GameFontNormalLarge")
    joinTitle:SetPoint("TOPLEFT", 12, -2)

    p.start = K.NewButton(bottom, L["Start"], 100, 22)
    p.start:SetPoint("TOPRIGHT", -8, 2)
    p.start:SetScript("OnClick", function()
        local R = ns.Recruit
        local j = R:GetJoin()
        if j then
            -- (the same boxes stay ticked, to start again)
            wipe(draft)
            for _, g in ipairs(j.to) do draft[Key(g)] = true end
            R:StopJoin(L["You're no longer looking to join a guild."])
        else
            local ok, err = R:SetJoin(CheckedGuilds(), p.note:GetText(), p.keep:GetChecked())
            if ok then wipe(draft) elseif err then ns.Print(err) end
        end
        Fill()
    end)

    p.pickHint = K.NewLabel(bottom, L["Recruiting needs a Guild Alliance."], "GameFontDisable")
    p.pickHint:SetPoint("TOPLEFT", 14, -30)

    p.note = K.NewInput(bottom, 260, NOTE_MAX)
    K.SetPlaceholder(p.note, L["A note for the recruiters (optional)"])
    p.note:HookScript("OnEditFocusLost", function(self)
        local j = ns.Recruit:GetJoin()
        if j and (self:GetText() or "") ~= (j.note or "") then ns.Recruit:SetJoin(j.to, self:GetText(), j.keep) end
    end)

    p.keep = K.NewCheckbox(bottom, L["Until I turn it off"], function(self)
        local j = ns.Recruit:GetJoin()
        if j then ns.Recruit:SetJoin(j.to, j.note, self:GetChecked()) end
    end)
    p.keep:SetPoint("LEFT", p.note, "RIGHT", 16, 0)
    K.WithTooltip(p.keep, { L["Until I turn it off"],
        L["Ticked: still on after you log out, until you turn it off or join one of those guilds. Unticked: this session only."] })

    p.joinState = K.NewLabel(bottom, "", "GameFontHighlightSmall")
    p.joinState:SetPoint("TOPLEFT", p.note, "BOTTOMLEFT", -6, -10)
    p.joinState:SetPoint("RIGHT", -8, 0)
    p.joinState:SetJustifyH("LEFT")

    local nowTitle = K.NewLabel(bottom, L["Recruiting now"], "GameFontNormal")
    nowTitle:SetPoint("TOPLEFT", p.note, "BOTTOMLEFT", -6, -40)
    p.recruiters = K.NewScrollList(bottom, ROW_H, InitRecruiter)
    p.recruiters:SetPoint("TOPLEFT", nowTitle, "BOTTOMLEFT", -4, -6)
    p.recruiters:SetPoint("BOTTOMRIGHT", -26, 0)
    p.rightHint = K.NewLabel(bottom, L["Nobody in the allied guilds is recruiting right now."], "GameFontDisable")
    p.rightHint:SetPoint("TOPLEFT", nowTitle, "BOTTOMLEFT", 2, -10)
    p.rightHint:SetPoint("RIGHT", -8, 0)
    p.rightHint:SetJustifyH("LEFT")

    -- (Recruit.lua refreshes the window on every change: this page through Refresh.)
    p.Refresh = Fill
    return p
end
