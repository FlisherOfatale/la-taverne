-- The Recruiting page (Recruit.lua): moving a character between the guilds of the alliance.
-- - Left: recruiting for my guild (members who may invite to the guild): the switch, until I log
--   out, then the candidates for my guild, with Whisper and Invite to guild.
-- - Right: looking to join another guild of the alliance (the guild, a note, until I turn it off
--   or this session only), then who is recruiting right now in each allied guild.
local ADDON, ns = ...
local L = ns.L

local function Kit() return ns.UIKit end

local ROW_H = 40
local NOTE_MAX = 80

local panel
local draftTo -- the guild picked in the dropdown, before Start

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
        row.name:SetPoint("RIGHT", -150, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.note = K.NewLabel(row, "", "GameFontHighlightSmall")
        row.note:SetPoint("TOPLEFT", 6, -22)
        row.note:SetPoint("RIGHT", -150, 0)
        row.note:SetJustifyH("LEFT")
        row.note:SetWordWrap(false)
        row.invite = K.NewButton(row, L["Invite"], 70)
        row.invite:SetPoint("RIGHT", -4, 0)
        row.invite:SetScript("OnClick", function(self) ns.Recruit.Invite(self:GetParent().entry.name) end)
        K.WithTooltip(row.invite, { L["Invite to guild"],
            L["A player still in another guild has to leave it first: the game refuses the invitation otherwise."] })
        row.whisper = K.NewButton(row, L["Whisper"], 70)
        row.whisper:SetPoint("RIGHT", row.invite, "LEFT", -4, 0)
        row.whisper:SetScript("OnClick", function(self) ns.Recruit.Whisper(self:GetParent().entry.name) end)
    end
    row.entry = e
    row.invite:SetShown(not e.mine) -- (a guildmate: already in the guild)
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

-- Fill ------------------------------------------------------------------------------------------

local function Fill()
    if not panel or not panel:IsShown() then return end
    local K, R, p = Kit(), ns.Recruit, panel
    local guild = ns.Recruit.GuildLabel(ns.Guild:GetName())

    -- Left: recruiting for my guild.
    local can = R:CanRecruit()
    p.recruit:SetShown(can)
    p.candidates:SetShown(can)
    p.candidatesTitle:SetShown(can)
    p.recruit.Text:SetText(format(L["Available to recruit for %s"], guild))
    p.recruit:SetChecked(R:IsRecruiting())
    local list = can and R:GetCandidates() or {}
    K.SetListData(p.candidates, list)
    if not can then
        p.leftHint:SetText(L["Only members who may invite to the guild can recruit."])
    elseif #list == 0 then
        p.leftHint:SetText(L["Nobody is looking for a recruiter of your guild right now."])
    else
        p.leftHint:SetText("")
    end

    -- Right: looking to join.
    local j = R:GetJoin()
    if j then draftTo = j.to end
    if draftTo and not (ns.Alliance:IsAllied(draftTo) or ns.Guild:IsMyGuild(draftTo)) then draftTo = nil end
    p.pick:GenerateMenu()
    if j and not p.note:HasFocus() then p.note:SetText(j.note or "") end
    if j then p.keep:SetChecked(j.keep == true) end
    p.start:SetText(j and L["Stop"] or L["Start"])
    p.start:SetEnabled(j ~= nil or draftTo ~= nil)
    if j then
        local label = ns.Recruit.GuildLabel(j.to)
        if not R:IsJoinSent() then
            p.joinState:SetText(format(L["%s isn't an allied guild anymore: nothing is sent."], label))
        elseif ns.Guild:IsMyGuild(j.to) then
            p.joinState:SetText(format(L["Looking for a recruiter of %s: they see you, and you're told when one is available."], label))
        else
            p.joinState:SetText(format(L["Looking to join %s: its recruiters see you, and you're told when one is available."], label))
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
    K.NewPageTitle(p, L["Recruiting"], { L["Recruiting"],
        L["Move a character from one guild of the alliance to another, without waiting for a recruiter by luck."],
        L["Members who may invite to the guild say they're available to recruit, until they log out. Players looking for a recruiter of a guild (an allied one, or their own) see them, are told when one becomes available, and whisper them."],
        L["Nothing is written in chat. Only the guild you pick shows your request, on its recruiters' page."] })

    -- Left: recruiting for my guild.
    p.recruit = K.NewCheckbox(p, "", function(self)
        if not ns.Recruit:SetRecruiting(self:GetChecked(), true) then self:SetChecked(false) end
        Fill()
    end)
    p.recruit:SetPoint("TOPLEFT", 8, -40)
    K.WithTooltip(p.recruit, { L["Available to recruit"],
        L["Those looking for a recruiter of your guild see you, are told, and whisper you; you see them in the list below. In a dungeon you stay available, marked so."],
        L["Until you log out (a /reload keeps it)."] })
    p.candidatesTitle = K.NewLabel(p, L["Looking for a recruiter of your guild"], "GameFontNormal")
    p.candidatesTitle:SetPoint("TOPLEFT", 12, -76)
    p.candidates = K.NewScrollList(p, ROW_H, InitCandidate)
    p.candidates:SetPoint("TOPLEFT", 8, -96)
    p.candidates:SetPoint("BOTTOMLEFT", 8, 8)
    p.candidates:SetWidth(304)
    p.leftHint = K.NewLabel(p, "", "GameFontDisable")
    p.leftHint:SetPoint("TOPLEFT", 14, -100)
    p.leftHint:SetWidth(290)
    p.leftHint:SetJustifyH("LEFT")

    -- Right: looking to join.
    local right = CreateFrame("Frame", nil, p)
    right:SetPoint("TOPLEFT", 336, -40)
    right:SetPoint("BOTTOMRIGHT", -4, 8)

    local joinTitle = K.NewLabel(right, L["Looking to join a guild"], "GameFontNormal")
    joinTitle:SetPoint("TOPLEFT", 4, -4)
    -- Every guild of the alliance in the Guild Info's order, mine too (its own recruiters).
    p.pick = ns.NewDropdown(right)
    p.pick:SetWidth(200)
    p.pick:SetupMenu(function(_, root)
        for _, g in ipairs(ns.Alliance:GetGuildsInOrder()) do
            local mine = ns.Guild:IsMyGuild(g.name)
            root:CreateRadio(ns.Recruit.GuildLabel(g.name) .. (mine and (" " .. L["(your guild)"]) or ""),
                function() return draftTo == g.name end,
                function()
                    draftTo = g.name
                    -- Changed while on: the new guild at once.
                    local j = ns.Recruit:GetJoin()
                    if j and j.to ~= g.name then ns.Recruit:SetJoin(g.name, panel.note:GetText(), panel.keep:GetChecked()) end
                    Fill()
                end)
        end
    end)
    p.pick:SetDefaultText(L["Pick a guild"])
    K.WithTooltip(p.pick, { L["The guild you'd like to join"], L["Only its recruiters see your request."] })
    p.pick:SetPoint("TOPLEFT", 4, -24)

    p.note = K.NewInput(right, 220, NOTE_MAX)
    p.note:SetPoint("TOPLEFT", 10, -58)
    K.SetPlaceholder(p.note, L["A note for the recruiters (optional)"])
    p.note:HookScript("OnEditFocusLost", function(self)
        local j = ns.Recruit:GetJoin()
        if j and (self:GetText() or "") ~= (j.note or "") then ns.Recruit:SetJoin(j.to, self:GetText(), j.keep) end
    end)

    p.keep = K.NewCheckbox(right, L["Until I turn it off"], function(self)
        local j = ns.Recruit:GetJoin()
        if j then ns.Recruit:SetJoin(j.to, j.note, self:GetChecked()) end
    end)
    p.keep:SetPoint("TOPLEFT", 4, -84)
    K.WithTooltip(p.keep, { L["Until I turn it off"],
        L["Ticked: still on after you log out, until you turn it off or join that guild. Unticked: this session only."] })

    p.start = K.NewButton(right, L["Start"], 100, 24)
    p.start:SetPoint("TOPRIGHT", -4, -24)
    p.start:SetScript("OnClick", function()
        if ns.Recruit:GetJoin() then
            ns.Recruit:StopJoin(L["You're no longer looking to join a guild."])
        else
            local ok, err = ns.Recruit:SetJoin(draftTo, p.note:GetText(), p.keep:GetChecked())
            if not ok and err then ns.Print(err) end
        end
        Fill()
    end)

    p.joinState = K.NewLabel(right, "", "GameFontHighlightSmall")
    p.joinState:SetPoint("TOPLEFT", 4, -116)
    p.joinState:SetPoint("RIGHT", -4, 0)
    p.joinState:SetJustifyH("LEFT")

    local nowTitle = K.NewLabel(right, L["Recruiting now"], "GameFontNormal")
    nowTitle:SetPoint("TOPLEFT", 4, -150)
    p.recruiters = K.NewScrollList(right, ROW_H, InitRecruiter)
    p.recruiters:SetPoint("TOPLEFT", 0, -170)
    p.recruiters:SetPoint("BOTTOMRIGHT", -20, 0)
    p.rightHint = K.NewLabel(right, L["Nobody in the allied guilds is recruiting right now."], "GameFontDisable")
    p.rightHint:SetPoint("TOPLEFT", 6, -174)
    p.rightHint:SetPoint("RIGHT", -4, 0)
    p.rightHint:SetJustifyH("LEFT")

    -- (Recruit.lua refreshes the window on every change: this page through Refresh.)
    p.Refresh = Fill
    return p
end
