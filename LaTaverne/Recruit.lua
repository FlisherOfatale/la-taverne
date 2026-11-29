-- Recruiting between the allied guilds: moving a character (often an alt) from one guild of the
-- alliance to another, without catching a recruiter online by luck.
--
-- Recruiter: a member who may invite to the guild says they're available to recruit. For this
-- session only: a /reload keeps it, a logout ends it. At a real login (not a /reload) a popup asks
-- whether they are: Yes, No, or Don't ask again (until they turn it on themselves). In a dungeon
-- they stay available, marked "in a dungeon".
-- Candidate: a member of an allied guild says they'd like to join another guild of the alliance,
-- with a short note, until they turn it off or for this session only. It ends by itself once
-- they're in that guild. Only that guild's recruiters show it.
-- Popups: a candidate is told when a recruiter of the guild they want becomes available, and again
-- when that recruiter comes out of a dungeon; a recruiter who is available is told about a new
-- candidate for their guild (after a fight or a dungeon). Never during a fight.
--
-- Messages (alliance channel; the sender's guild comes with every allied message):
--   RCT       recruiter -> alliance   available to recruit: inst (in a dungeon), class, level
--   RCT_OFF   recruiter -> alliance   not anymore
--   JOIN      candidate -> alliance   I'd like to join: to (the guild), note, class, level
--   JOIN_OFF  candidate -> alliance   not anymore
-- Each one again every HEARTBEAT while on; someone silent for EXPIRE is gone.
local ADDON, ns = ...
local Recruit = ns.NewModule("Recruit")
local L = ns.L

local HEARTBEAT = 60
local EXPIRE = 150
local NOTE_MAX = 80
local ASK_DELAY = 8            -- seconds after the alliance channel is ready: the login question
local ANNOUNCE_AGAIN = 10 * 60 -- the same recruiter (or candidate) shows up again: popup only after this long

local recruiters = {} -- others: [key] = { key, name, guild, tag, inst, class, level, seen }
local candidates = {} -- others wanting my guild: [key] = { key, name, guild, tag, to, note, class, level, seen }
local announced = {}  -- [key] = GetTime() of the last popup about them
local pending = { found = {}, candidate = {} } -- popups waiting for the end of a fight / dungeon: [key] = true
local callbacks = {}
local sentRct, sentJoin = false, false
local initialLogin -- true after a real login, false after a /reload (nil until the first loading screen)

function Recruit:OnChange(fn) callbacks[#callbacks + 1] = fn end
local function Changed()
    for _, fn in ipairs(callbacks) do fn() end
    if ns.UI and ns.UI.Refresh then ns.UI:Refresh() end
end

-- Saved per character: recruit = { on, noAsk }, join = { to, note, keep }.
local function Store()
    local key = ns.FullName("player")
    ns.db.chars[key] = ns.db.chars[key] or {}
    local db = ns.db.chars[key]
    db.recruit = db.recruit or {}
    return db
end

local function InDungeon()
    if not IsInInstance then return false end
    local inside, kind = IsInInstance()
    return inside and (kind == "party" or kind == "raid") or false
end

local function Fighting()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

local function ClassLevel(p)
    local _, class = UnitClass("player")
    p.class, p.level = class, UnitLevel("player")
    return p
end

-- The guild name in a message, checked: a string the alliance knows.
local function GuildOf(p)
    return type(p.g) == "string" and p.g or nil
end

-- A guild's name with its tag after it, "Guild Name [TAG]" (the tag in the allied tags' blue),
-- as everywhere recruiting names a guild.
function Recruit.GuildLabel(name)
    if type(name) ~= "string" then return "?" end
    local tag = ns.Alliance:GetTag(name)
    return name:gsub("|", "||") .. (tag and (" |cff8fb8e8[" .. tag:gsub("|", "||") .. "]|r") or "")
end
local GuildLabel = Recruit.GuildLabel

-- Me ----------------------------------------------------------------------------------------

-- May I invite to my guild? (Everyone may in test mode, like the officer tools.)
function Recruit:CanRecruit()
    if not ns.Guild:InGuild() then return false end
    if ns.Guild:IsSandbox() then return true end
    if type(CanGuildInvite) == "function" then return CanGuildInvite() and true or false end
    if C_GuildInfo and type(C_GuildInfo.CanGuildInvite) == "function" then return C_GuildInfo.CanGuildInvite() and true or false end
    return false
end

-- Recruiting needs the alliance (the candidates are in the allied guilds).
function Recruit:IsAvailable()
    return ns.Alliance:IsActive()
end

function Recruit:IsRecruiting()
    return Store().recruit.on == true and self:CanRecruit()
end

-- My candidacy: { to, note, keep } or nil.
function Recruit:GetJoin()
    local j = Store().join
    return type(j) == "table" and type(j.to) == "string" and j or nil
end

-- A guild I can look for a recruiter of: one of the alliance, mine included.
local function InAlliance(name)
    return ns.Alliance:IsActive() and (ns.Alliance:IsAllied(name) or ns.Guild:IsMyGuild(name)) and true or false
end

-- My request is going out: the guild is still one of the alliance.
function Recruit:IsJoinSent()
    local j = self:GetJoin()
    return j ~= nil and InAlliance(j.to)
end

local broadcastPending = false
function Recruit:Broadcast()
    if broadcastPending then return end
    broadcastPending = true
    C_Timer.After(1, function()
        broadcastPending = false
        local active = ns.Alliance:IsActive()
        -- A recruiter: to the allied guilds and to my own guild (its members look for one too).
        if self:IsRecruiting() and active then
            local p = { inst = InDungeon() and 1 or nil }
            ns.Comm:SendAlly("RCT", ClassLevel(p))
            ns.Comm:Send("RCT", ClassLevel({ inst = p.inst }))
            sentRct = true
        elseif sentRct then
            if active then ns.Comm:SendAlly("RCT_OFF", {}) end
            ns.Comm:Send("RCT_OFF", {})
            sentRct = false
        end
        -- Looking for a recruiter: of my own guild on the guild channel, of another one on the
        -- alliance's.
        if self:IsJoinSent() and active then
            local j = self:GetJoin()
            local p = ClassLevel({ to = j.to, note = j.note ~= "" and j.note or nil })
            if ns.Guild:IsMyGuild(j.to) then
                ns.Comm:Send("JOIN", p)
                if sentJoin == "ally" then ns.Comm:SendAlly("JOIN_OFF", {}) end
                sentJoin = "guild"
            else
                ns.Comm:SendAlly("JOIN", p)
                if sentJoin == "guild" then ns.Comm:Send("JOIN_OFF", {}) end
                sentJoin = "ally"
            end
        elseif sentJoin then
            if sentJoin == "guild" then ns.Comm:Send("JOIN_OFF", {}) elseif active then ns.Comm:SendAlly("JOIN_OFF", {}) end
            sentJoin = false
        end
    end)
end

-- Turn recruiting on or off. byHand: turned on from the page or the slash command, which also
-- brings the login question back.
function Recruit:SetRecruiting(on, byHand)
    local s = Store().recruit
    if on and not self:CanRecruit() then return false end
    s.on = on and true or nil
    if on and byHand then s.noAsk = nil end
    if ns.CloseConfirmDialog then ns.CloseConfirmDialog("recruitAsk") end
    self:Broadcast()
    -- Candidates already waiting: told now.
    if on then
        for _, e in pairs(candidates) do Recruit.Announce("candidate", e, true) end
    end
    ns.Print(on and format(L["You're available to recruit for %s until you log out."], GuildLabel(ns.Guild:GetName()))
        or L["You're no longer available to recruit."])
    Changed()
    return true
end

-- Start (or change) my candidacy. keep: until I turn it off (true) or this session only.
-- Returns ok, error text.
function Recruit:SetJoin(to, note, keep)
    if not ns.Alliance:IsActive() then return false, L["Recruiting needs a Guild Alliance."] end
    if type(to) ~= "string" or not InAlliance(to) then return false, L["Pick a guild of the alliance first."] end
    local old = self:GetJoin()
    -- from: my guild when I asked (my own guild's recruiters: it doesn't end on being in it).
    Store().join = { to = to, note = (strtrim(note or ""):gsub("|", "")):sub(1, NOTE_MAX), keep = keep and true or nil,
        from = ns.Guild:GetName() }
    self:Broadcast()
    -- Recruiters of that guild already available: told at once.
    if not old or old.to ~= to then
        for _, e in pairs(recruiters) do
            if strtrim(e.guild):lower() == strtrim(to):lower() then Recruit.Announce("found", e, true) end
        end
    end
    Changed()
    return true
end

function Recruit:StopJoin(reason)
    if not Store().join then return end
    Store().join = nil
    self:Broadcast()
    if reason then ns.Print(reason) end
    Changed()
end

-- Others ------------------------------------------------------------------------------------

local function Sorted(list)
    local out = {}
    for _, e in pairs(list) do out[#out + 1] = e end
    table.sort(out, function(a, b)
        if (a.guild or "") ~= (b.guild or "") then return (a.guild or "") < (b.guild or "") end
        return a.name < b.name
    end)
    return out
end

-- Available recruiters of the allied guilds, by guild then name.
function Recruit:GetRecruiters()
    return Sorted(recruiters)
end

-- Candidates for my guild (only recruiters see them).
function Recruit:GetCandidates()
    if not self:CanRecruit() then return {} end
    return Sorted(candidates)
end

function Recruit:CountCandidates()
    return #self:GetCandidates()
end

-- Whisper: the chat box opened on them. With the gamepad UI on, a clickable name in the chat
-- instead (opening the chat from addon code then makes the game call protected functions).
function Recruit.Whisper(name)
    if ns.GamepadUI() then
        local text = "|cff71d5ff[" .. name .. "]|r"
        local link = GetPlayerLink and GetPlayerLink(name, text) or ("|Hplayer:" .. name .. "|h" .. text .. "|h")
        ns.Print(format(L["Click %s to whisper them."], link))
        return
    end
    local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
    if tell then tell(name) end
end

-- Invite to my guild (the game says so if they're still in another guild).
function Recruit.Invite(name)
    if C_GuildInfo and type(C_GuildInfo.Invite) == "function" then
        C_GuildInfo.Invite(name)
    elseif type(GuildInvite) == "function" then
        GuildInvite(name)
    end
end

local function OpenPage()
    if not ns.UI then return end
    ns.UI:Open()
    ns.UI:ShowSection("recruiting")
end

-- Popups --------------------------------------------------------------------------------------

local function Tagged(e)
    return e.name .. (e.tag and (" [" .. e.tag .. "]") or "")
end

local ShowPending -- (below)

-- A candidate: the recruiters of the guild I want who are waiting to be told about, in one popup.
local function ShowFound()
    local j = Recruit:GetJoin()
    if not j then wipe(pending.found) return false end
    local list = {}
    for key in pairs(pending.found) do
        local e = recruiters[key]
        if e then list[#list + 1] = e end
    end
    wipe(pending.found)
    if #list == 0 then return false end
    table.sort(list, function(a, b) return a.name < b.name end)
    local names = {}
    for i, e in ipairs(list) do
        names[i] = e.name .. (e.inst and (" |cff808080(" .. L["in a dungeon"] .. ")|r") or "")
        announced[e.key] = GetTime()
    end
    local first = list[1].name
    ns.ConfirmDialog({
        kind = "recruitFound",
        text = #list == 1 and format(L["%s is recruiting for %s now."], names[1], GuildLabel(j.to))
            or format(L["Recruiting for %s now: %s."], GuildLabel(j.to), table.concat(names, ", ")),
        buttons = {
            { text = L["Whisper"], onClick = function() Recruit.Whisper(first) ShowPending() end },
            { text = L["Recruiting"], onClick = function() OpenPage() ShowPending() end },
            { text = L["OK"], onClick = function() ShowPending() end },
        },
    })
    ns.Sound("notice")
    return true
end

-- A recruiter: one candidate per popup, the next one after an answer.
local function ShowCandidate()
    for key in pairs(pending.candidate) do
        pending.candidate[key] = nil
        local e = candidates[key]
        if e and Recruit:IsRecruiting() then
            announced[key] = GetTime()
            -- A guildmate looks for one of our recruiters (they arrange the rest): no invitation.
            local text = e.mine and format(L["%s, of your guild, is looking for a recruiter."], e.name)
                or format(L["%s would like to join %s."], Tagged(e), GuildLabel(ns.Guild:GetName()))
            if e.note then text = text .. "\n|cffffffff" .. e.note .. "|r" end
            local buttons = { { text = L["Whisper"], onClick = function() Recruit.Whisper(e.name) ShowPending() end } }
            if not e.mine then
                buttons[#buttons + 1] = { text = L["Invite to guild"], onClick = function() Recruit.Invite(e.name) ShowPending() end }
            end
            buttons[#buttons + 1] = { text = L["Later"], onClick = function() ShowPending() end }
            ns.ConfirmDialog({ kind = "recruitCandidate", text = text, buttons = buttons })
            ns.Sound("notice")
            return true
        end
    end
    return false
end

-- Whatever waits, unless now's not the time: a fight, the quiet option (dungeons, combat), and
-- for a recruiter a dungeon too.
ShowPending = function()
    if Fighting() or ns.Quiet() then return end
    if next(pending.found) and ShowFound() then return end
    if next(pending.candidate) and not InDungeon() then ShowCandidate() end
end

-- force: I just turned my flag on (the ones already there are told about once more).
function Recruit.Announce(kind, e, force)
    local last = announced[e.key]
    if last and not force and GetTime() - last < ANNOUNCE_AGAIN then return end
    pending[kind][e.key] = true
    -- (a moment later: a burst of recruiters at login makes one popup)
    C_Timer.After(2, ShowPending)
end

-- The login question: a real login, may recruit, an alliance, not asked to stop asking.
local asked = false
local function AskAtLogin()
    if asked or not initialLogin then return end
    local s = Store().recruit
    if s.noAsk or s.on or not Recruit:CanRecruit() or not ns.Alliance:IsActive() then return end
    if Fighting() then C_Timer.After(5, AskAtLogin) return end
    asked = true
    ns.ConfirmDialog({
        kind = "recruitAsk",
        text = format(L["Are you available to recruit for %s this session?"], GuildLabel(ns.Guild:GetName()))
            .. "\n|cff808080" .. L["Candidates from the allied guilds are told, and you're told about them."] .. "|r",
        buttons = {
            { text = L["Yes"], onClick = function() Recruit:SetRecruiting(true) end },
            { text = L["No"] },
            { text = L["Don't ask again"], onClick = function()
                Store().recruit.noAsk = true
                ns.Print(L["La Taverne won't ask again. To recruit: the Recruiting tab."])
            end },
        },
    })
    ns.Sound("notice")
end

-- Messages ----------------------------------------------------------------------------------

local function Note(p)
    if type(p.note) ~= "string" then return nil end
    local note = strtrim((p.note:gsub("|", ""))):sub(1, NOTE_MAX)
    return note ~= "" and note or nil
end

local function Looks(e, p)
    e.class = type(p.class) == "string" and #p.class <= 20 and p.class:match("^%u+$") and p.class or nil
    e.level = tonumber(p.level)
end

-- The sender's guild: the alliance channel says it; the guild channel is my own guild's.
local function SenderGuild(p, scope)
    if scope == "guild" then return ns.Guild:GetName() end
    local guild = GuildOf(p)
    -- (my own guild's members are heard on the guild channel)
    if not guild or ns.Guild:IsMyGuild(guild) then return nil end
    return guild
end

local function OnRecruiter(sender, p, isSelf, scope)
    local guild = SenderGuild(p, scope)
    if isSelf or not guild then return end
    local key = ns.NameKey(sender)
    local old = recruiters[key]
    local e = { key = key, name = sender, guild = guild, tag = ns.Alliance:GetTag(guild), inst = p.inst and true or nil,
        seen = GetServerTime() }
    Looks(e, p)
    recruiters[key] = e
    -- The guild I look for a recruiter of: one who just became available, or came out of a dungeon.
    local j = Recruit:GetJoin()
    if j and strtrim(guild):lower() == strtrim(j.to):lower() then
        if not old then
            Recruit.Announce("found", e)
        elseif old.inst and not e.inst then
            announced[key] = nil
            Recruit.Announce("found", e)
        end
    end
    if not old or (old.inst or false) ~= (e.inst or false) then Changed() end
end

local function OnRecruiterOff(sender, _, isSelf)
    if isSelf then return end
    local key = ns.NameKey(sender)
    if recruiters[key] then
        recruiters[key] = nil
        pending.found[key] = nil
        Changed()
    end
end

local function OnCandidate(sender, p, isSelf, scope)
    local guild = SenderGuild(p, scope)
    if isSelf or not guild then return end
    local key = ns.NameKey(sender)
    -- Only for my guild: anyone else's request isn't kept, nor shown.
    if type(p.to) ~= "string" or not ns.Guild:IsMyGuild(p.to) then
        if candidates[key] then
            candidates[key] = nil
            Changed()
        end
        return
    end
    local old = candidates[key]
    local e = { key = key, name = sender, guild = guild, tag = ns.Alliance:GetTag(guild), to = p.to, note = Note(p),
        mine = scope == "guild" or nil, seen = GetServerTime() }
    Looks(e, p)
    candidates[key] = e
    if not old and Recruit:IsRecruiting() then Recruit.Announce("candidate", e) end
    if not old or old.note ~= e.note then Changed() end
end

local function OnCandidateOff(sender, _, isSelf)
    if isSelf then return end
    local key = ns.NameKey(sender)
    if candidates[key] then
        candidates[key] = nil
        pending.candidate[key] = nil
        Changed()
    end
end

for msgType, fn in pairs({ RCT = OnRecruiter, RCT_OFF = OnRecruiterOff, JOIN = OnCandidate, JOIN_OFF = OnCandidateOff }) do
    ns.Comm:On(msgType, function(sender, p, isSelf) fn(sender, p, isSelf, "guild") end)
    ns.Comm:OnAlly(msgType, function(sender, p, isSelf) fn(sender, p, isSelf, "ally") end)
end

-- Timers and events -------------------------------------------------------------------------

local function Tick()
    local now, removed = GetServerTime(), false
    for _, list in ipairs({ recruiters, candidates }) do
        for key, e in pairs(list) do
            if now - e.seen > EXPIRE then
                list[key] = nil
                removed = true
            end
        end
    end
    -- Rank changed and can't invite anymore: not recruiting.
    local s = Store().recruit
    if s.on and not Recruit:CanRecruit() and ns.Guild:GetRosterCount() > 0 then
        s.on = nil
        Recruit:Broadcast()
        removed = true
    end
    if removed then Changed() end
    ShowPending()
end

-- In the guild I wanted: done (not when it was already mine when I asked: my own guild's
-- recruiters).
local function CheckJoined()
    local j = Recruit:GetJoin()
    local already = j and type(j.from) == "string" and strtrim(j.from):lower() == strtrim(j.to):lower()
    if j and not already and ns.Guild:IsMyGuild(j.to) then
        Recruit:StopJoin(format(L["You're in %s now: you're no longer looking to join it."], GuildLabel(j.to)))
    end
end

function Recruit:OnLogin()
    C_Timer.NewTicker(5, Tick)
    C_Timer.NewTicker(HEARTBEAT, function()
        if Recruit:IsRecruiting() or Recruit:IsJoinSent() then Recruit:Broadcast() end
    end)
    ns.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
        if initialLogin == nil then
            -- A real login ends the session's flags (a /reload keeps them). A client that doesn't
            -- say which: taken as a login (a flag lost on /reload, rather than kept past a logout).
            if isInitialLogin == nil and isReloadingUi == nil then
                initialLogin = true
            else
                initialLogin = isInitialLogin and true or false
            end
            if initialLogin then
                local db = Store()
                db.recruit.on = nil
                if db.join and not db.join.keep then db.join = nil end
            end
        end
        -- In or out of a dungeon: said at once; on the way out, what waited.
        if Recruit:IsRecruiting() then Recruit:Broadcast() end
        C_Timer.After(3, ShowPending)
        Changed()
    end)
    ns.On("PLAYER_REGEN_ENABLED", function() C_Timer.After(1, ShowPending) end)
    ns.On("PLAYER_GUILD_UPDATE", function()
        C_Timer.After(2, function()
            CheckJoined()
            Recruit:Broadcast()
            Changed()
        end)
    end)
    ns.Comm:OnReady(function(role)
        if role ~= "ally" then return end
        CheckJoined()
        Recruit:Broadcast()
        C_Timer.After(ASK_DELAY, AskAtLogin)
    end)
end

-- /taverne recruit [on | off]: turn recruiting on or off, or list what's heard (tests).
ns.commands.recruit = function(arg)
    arg = strtrim(arg or ""):lower()
    if arg == "on" or arg == "off" then
        if not Recruit:SetRecruiting(arg == "on", true) then ns.Print(L["Only members who may invite to the guild can recruit."]) end
        return
    end
    ns.Print(format("recruiting: %s (may invite: %s), asking at login: %s", Recruit:IsRecruiting() and "on" or "off",
        Recruit:CanRecruit() and "yes" or "no", Store().recruit.noAsk and "no" or "yes"))
    local j = Recruit:GetJoin()
    ns.Print(j and format("looking to join: %s (%s)%s", j.to, j.keep and "until turned off" or "this session",
        Recruit:IsJoinSent() and "" or ", not sent: not an allied guild") or "looking to join: no")
    for _, e in ipairs(Recruit:GetRecruiters()) do
        ns.Print(format("  recruiter %s [%s]%s, %d s ago", e.name, e.tag or "?", e.inst and " in a dungeon" or "",
            GetServerTime() - e.seen))
    end
    for _, e in pairs(candidates) do
        ns.Print(format("  candidate %s [%s] -> %s, %d s ago", e.name, e.tag or "?", e.to, GetServerTime() - e.seen))
    end
end
