local _, ns = ...

-- Demo mode (/taverne demo): the window fills with made-up players, groups and guilds, to take
-- screenshots of La Taverne in use. Display only: nothing goes out and nothing that comes in is
-- handled (Comm), the buttons do nothing, and the real data (saved or not) is never touched:
-- the window just asks these made-up answers instead. For the session: a /reload ends it.
-- Works with or without test mode (the test badge and the Debug tab hide while it's on).

local Demo = {}
ns.Demo = Demo
local L = ns.L

-- Made-up names ("Firstname Lastname", like WoW Forever's) and classes.
local NAMES = {
    { "Aldren Corbeau", "WARRIOR" }, { "Mira Vallon", "PRIEST" }, { "Thoren Brisefer", "PALADIN" },
    { "Elsa Moreau", "MAGE" }, { "Kael Ombrelune", "ROGUE" }, { "Brann Pierrefeu", "WARRIOR" },
    { "Lysa Clairval", "DRUID" }, { "Doran Grisaile", "HUNTER" }, { "Nora Beaulieu", "WARLOCK" },
    { "Garrick Hautemont", "PALADIN" }, { "Ysolde Marchand", "SHAMAN" }, { "Fenn Rivelame", "ROGUE" },
    { "Aurel Dumont", "PRIEST" }, { "Sable Noirbois", "HUNTER" }, { "Tobin Lacroix", "MAGE" },
    { "Maelis Fontaine", "DRUID" }, { "Ivo Brumeval", "WARLOCK" }, { "Rhea Solmont", "SHAMAN" },
    { "Corin Valdor", "WARRIOR" }, { "Anouk Duval", "PRIEST" }, { "Edric Montclair", "MAGE" },
    { "Tessa Roncevaux", "HUNTER" }, { "Bastien Lefort", "PALADIN" }, { "Oriane Belcourt", "ROGUE" },
    { "Hugo Ferrand", "DRUID" }, { "Clara Mistral", "MAGE" }, { "Joran Dutertre", "WARRIOR" },
    { "Lina Vasseur", "SHAMAN" }, { "Pell Ardoise", "WARLOCK" }, { "Sienne Godard", "PRIEST" },
    { "Marek Duchesne", "PALADIN" }, { "Iris Lamarre", "DRUID" }, { "Gaspard Vernier", "ROGUE" },
    { "Elowen Castel", "MAGE" }, { "Roland Gerbault", "WARRIOR" }, { "Nina Courtois", "HUNTER" },
    { "Silas Darnel", "WARLOCK" }, { "Agathe Morin", "SHAMAN" }, { "Quentin Rosier", "PRIEST" },
    { "Basile Fournel", "WARRIOR" }, { "Celeste Aubry", "MAGE" }, { "Victor Lanoue", "HUNTER" },
}
local ALLY_GUILD, ALLY_TAG = "Les Veilleurs du Nord", "VEIL"

local data       -- the made-up world, built when demo mode starts
local patched = false

local function Now() return GetServerTime() end

-- A made-up note (its English text starts with "Demo: " so it can't clash with a real one).
local function Note(key) return (L[key]:gsub("^Demo: ", ""):gsub("^%l", string.upper)) end

local function RoleFor(class, prefer)
    for _, role in ipairs(prefer or { "TANK", "HEALER", "DAMAGER" }) do
        if ns.CanTakeRole(class, role) then return role end
    end
    return "DAMAGER"
end

local function RoleSet(class, ...)
    local set = {}
    for _, role in ipairs({ ... }) do
        if ns.CanTakeRole(class, role) then set[role] = true end
    end
    if not next(set) then set.DAMAGER = true end
    return set
end

-- The dungeons closest to my level (the ones a group would really run), shown for my faction.
local function NearDungeons(count)
    local level = UnitLevel("player") or 60
    local list = {}
    for _, d in ipairs(ns.Dungeons) do
        if d.min and d.max and not d.test and ns.DungeonShown(d) and ns.DungeonSize(d.key) == 5 then
            list[#list + 1] = d
        end
    end
    table.sort(list, function(a, b)
        return math.abs((a.min + a.max) / 2 - level) < math.abs((b.min + b.max) / 2 - level)
    end)
    local out = {}
    for i = 1, math.min(count, #list) do out[i] = list[i].key end
    return out
end

local function Level(around)
    local level = UnitLevel("player") or 60
    return math.max(1, math.min(level + (around or 0), GetMaxPlayerLevel and GetMaxPlayerLevel() or 60))
end

-- One made-up world: my group (with requests), other groups (one an invitation, one in
-- progress, some allied), available players, the guild's and the allied guild's players with
-- La Taverne, an auto-invite queue.
local function Build()
    local now = Now()
    local me = ns.FullName("player")
    local myKey = ns.NameKey(me)
    local _, myClass = UnitClass("player")
    local dungeons = NearDungeons(6)
    local nextName = 0
    local people = {} -- everyone in a group or available, for the Alliance page
    local function Person(tag)
        nextName = nextName % #NAMES + 1
        local n = NAMES[nextName]
        local p = { name = n[1], key = ns.NameKey(n[1]), class = n[2], tag = tag }
        people[#people + 1] = p
        return p
    end
    local function Member(p, role, level)
        return { key = p.key, name = p.name, class = p.class, level = level or Level(math.random(-2, 1)),
            role = role, tag = p.tag, guest = p.tag ~= nil }
    end
    local function Pending(p, status, roles, level)
        return { key = p.key, name = p.name, class = p.class, level = level or Level(math.random(-2, 1)),
            roles = roles, status = status, tag = p.tag, time = now + 86400 } -- (never expires)
    end
    local function Listing(leader, dungeon, minutesAgo, note, extra)
        local l = {
            id = leader.name .. "#demo" .. dungeon, leader = leader.name, dungeon = dungeon, note = note or "",
            created = now - minutesAgo * 60, seen = now, size = 5,
            composition = { TANK = 1, HEALER = 1, DAMAGER = 3 }, members = {}, pending = {},
            tag = leader.tag, shared = leader.tag and true or nil,
        }
        for k, v in pairs(extra or {}) do l[k] = v end
        return l
    end

    -- My group: me, a tank already in, two requests, one invited.
    local mine = Listing({ name = me }, dungeons[1], 4, Note("Demo: chain runs, quests welcome"), { newbies = true })
    mine.members[myKey] = { key = myKey, name = me, class = myClass, level = UnitLevel("player"),
        role = RoleFor(myClass, { "HEALER", "DAMAGER", "TANK" }) }
    local tank = Person()
    mine.members[tank.key] = Member(tank, "TANK")
    local r1, r2, inv = Person(), Person(ALLY_TAG), Person()
    mine.pending[r1.key] = Pending(r1, "request", RoleSet(r1.class, "DAMAGER"))
    mine.pending[r2.key] = Pending(r2, "request", RoleSet(r2.class, "DAMAGER", "HEALER"))
    mine.pending[inv.key] = Pending(inv, "invited", RoleSet(inv.class, "DAMAGER"))
    mine.pending[inv.key].role = "DAMAGER"

    -- Other groups.
    local others = {}
    local function Add(l, people)
        for _, entry in ipairs(people) do l.members[entry[1].key] = Member(entry[1], entry[2]) end
        others[#others + 1] = l
    end
    local lead1 = Person()
    local invitation = Listing(lead1, dungeons[2] or dungeons[1], 6, Note("Demo: one more DPS and we go"))
    invitation.pending[myKey] = { key = myKey, name = me, class = myClass, level = UnitLevel("player"),
        status = "invited", role = "DAMAGER", time = now + 86400 }
    Add(invitation, { { lead1, RoleFor(lead1.class) }, { Person(), "HEALER" }, { Person(), "DAMAGER" } })
    local lead2 = Person(ALLY_TAG)
    Add(Listing(lead2, dungeons[3] or dungeons[1], 2, Note("Demo: new players welcome, we explain the fights"), { newbies = true }),
        { { lead2, RoleFor(lead2.class) }, { Person(ALLY_TAG), "DAMAGER" } })
    local lead3 = Person()
    Add(Listing(lead3, dungeons[4] or dungeons[1], 12, Note("Demo: full run, Discord for the calls"),
        { discord = true, discordChannel = "Donjons" }),
        { { lead3, RoleFor(lead3.class) }, { Person(), "HEALER" }, { Person(), "DAMAGER" }, { Person(), "DAMAGER" } })
    local lead4 = Person(ALLY_TAG)
    Add(Listing(lead4, dungeons[5] or dungeons[1], 1, ""), { { lead4, RoleFor(lead4.class) } })
    -- In progress (complete).
    local lead5 = Person()
    Add(Listing(lead5, dungeons[6] or dungeons[1], 35, "", { started = true }),
        { { lead5, "TANK" }, { Person(), "HEALER" }, { Person(), "DAMAGER" }, { Person(), "DAMAGER" }, { Person(), "DAMAGER" } })

    -- Available players: roles, some for chosen dungeons, a note, one AFK.
    local available = {}
    local notes = { Note("Demo: free all evening"), "", Note("Demo: need the quest inside"), "", Note("Demo: first time there"), "" }
    for i = 1, 12 do
        local p = Person(i % 3 == 0 and ALLY_TAG or nil)
        local roles = i % 4 == 1 and RoleSet(p.class, "TANK", "DAMAGER") or i % 4 == 2 and RoleSet(p.class, "HEALER")
            or RoleSet(p.class, "DAMAGER")
        local chosen
        if i % 2 == 0 then chosen = { [dungeons[1]] = true, [dungeons[(i % 3) + 2] or dungeons[1]] = true } end
        available[#available + 1] = { key = p.key, name = p.name, class = p.class, level = Level(math.random(-3, 2)),
            roles = roles, dungeons = chosen, note = notes[(i % #notes) + 1] ~= "" and notes[(i % #notes) + 1] or nil,
            afk = i == 11 or nil, seen = now, scope = p.tag and "ally" or "guild", tag = p.tag }
    end
    table.sort(available, function(a, b)
        if (a.afk or false) ~= (b.afk or false) then return not a.afk end
        return a.name < b.name
    end)

    -- Players with La Taverne: the people above, by guild (all online), and a few more not
    -- heard from lately.
    local guildUsers, allyUsers = {}, {}
    local inUse = {}
    for _, p in ipairs(people) do
        if not inUse[p.key] then
            inUse[p.key] = true
            if p.tag then
                allyUsers[#allyUsers + 1] = { name = p.name, guild = ALLY_GUILD, tag = ALLY_TAG, state = "confirmed",
                    seen = now - #allyUsers * 60, online = true }
            else
                guildUsers[#guildUsers + 1] = { name = p.name, class = p.class, level = Level(math.random(-3, 1)),
                    seen = now - #guildUsers * 60, online = true }
            end
        end
    end
    for i = 1, 3 do
        local p = Person(i == 3 and ALLY_TAG or nil)
        if p.tag then
            allyUsers[#allyUsers + 1] = { name = p.name, guild = ALLY_GUILD, tag = ALLY_TAG, state = "confirmed",
                seen = now - 3 * 3600, online = false }
        else
            guildUsers[#guildUsers + 1] = { name = p.name, class = p.class, level = Level(math.random(-8, 0)),
                seen = now - i * 5400, online = false }
        end
    end
    -- Online but not available (Availability page, under the available players).
    local onlineOthers = {}
    for i = 1, 4 do
        local p = Person()
        onlineOthers[#onlineOthers + 1] = { key = p.key, name = p.name, class = p.class, level = Level(math.random(-10, 0)),
            tier = i <= 3 and "addon" or "none" }
    end

    -- Auto-invite queue.
    local queue = {}
    for i = 1, 3 do
        local p = Person()
        queue[#queue + 1] = { name = p.name, key = p.key, source = i == 3 and "whisper" or "guild",
            time = now - (4 - i) * 20, status = "queued" }
    end
    -- Last results.
    local recent = {}
    for i, result in ipairs({ "joined", "joined", "declined", "joined" }) do
        local p = Person()
        recent[#recent + 1] = { name = p.name, result = result, time = now - i * 90 }
    end

    local myGuild = ns.Guild:GetName()
    if not myGuild or myGuild == "" then myGuild = "La Taverne" end
    return {
        mine = mine, invitation = invitation, others = others, available = available,
        guildUsers = guildUsers, allyUsers = allyUsers, onlineOthers = onlineOthers, queue = queue, recent = recent,
        myGuild = myGuild, myTag = ns.Alliance:GetTag(myGuild) or "TAV", started = now,
    }
end

-- The made-up answers ---------------------------------------------------------------------------

local function Patch(tbl, name, fn)
    if tbl and tbl[name] ~= nil then tbl[name] = fn end
end
local function Nothing() end

local function FitsMine(a)
    return not a.afk and ns.Players:FitsGroup(a, data.mine)
end

local function PatchAll()
    if patched then return end
    patched = true
    local G, P, I, A, V, C = ns.Groups, ns.Players, ns.Invites, ns.Alliance, ns.Vouch, ns.Comm

    -- Groups: what the window reads.
    Patch(G, "GetMine", function() return data.mine end)
    Patch(G, "GetJoined", function() return nil end)
    Patch(G, "GetListings", function()
        local out = { data.mine }
        for _, l in ipairs(data.others) do out[#out + 1] = l end
        return out
    end)
    Patch(G, "GetInvitations", function() return { data.invitation } end)
    Patch(G, "GetApplication", function() return nil end)
    Patch(G, "GetInviteReply", function() return nil end)
    Patch(G, "IsLeaderAway", function() return false end)
    Patch(G, "IsLeading", function() return true end)
    Patch(G, "CountOpen", function() return 1 + #data.others end)
    Patch(G, "CountNewInvitations", function() return 1 end)
    Patch(G, "HasUnseenInvitation", function() return false end)
    Patch(G, "HasRepost", function() return false end)
    Patch(G, "TakeRepost", function() return nil end)
    Patch(G, "CanPost", function() return true end)
    Patch(G, "CanPostInGuild", function() return true end)
    Patch(G, "GuildPostWait", function() return 0 end)
    -- Groups: what the buttons do (nothing), and what runs on its own (nothing goes out anyway).
    for _, name in ipairs({ "Accept", "RemovePending", "InviteMember", "InviteAgain", "ReplyInvitation", "Apply",
        "CancelApply", "Create", "Delist", "Reopen", "StopReopen", "SetNote", "SetOptions", "SetComposition",
        "SetMemberRole", "ChangeMyRole", "PostInGuild", "Broadcast", "SyncParty" }) do
        Patch(G, name, Nothing)
    end

    -- Players: I'm available (45 minutes left), the others, who runs La Taverne.
    Patch(P, "IsActive", function() return true end)
    Patch(P, "IsPaused", function() return false end)
    Patch(P, "Remaining", function() return 45 * 60 - (Now() - data.started) % (45 * 60) end)
    Patch(P, "GetAvailable", function() return data.available end)
    Patch(P, "CountAvailable", function() return #data.available end)
    Patch(P, "CountFitting", function()
        local n = 0
        for _, a in ipairs(data.available) do if FitsMine(a) then n = n + 1 end end
        return n
    end)
    Patch(P, "GetFittingFor", function(_, dungeon, missing)
        local out = {}
        for _, a in ipairs(data.available) do
            if not a.afk and dungeon and P:FitsNeed(a, dungeon, missing) then out[#out + 1] = a end
        end
        return out
    end)
    Patch(P, "GetOnline", function()
        local out = {}
        for _, a in ipairs(data.available) do
            out[#out + 1] = { key = a.key, name = a.name, class = a.class, level = a.level, tier = "available", avail = a, tag = a.tag }
        end
        for _, e in ipairs(data.onlineOthers) do out[#out + 1] = e end
        return out
    end)
    Patch(P, "GetDemand", function()
        local byKey, anyCount = {}, 0
        for _, a in ipairs(data.available) do
            if not a.afk then
                if a.dungeons then
                    for key in pairs(a.dungeons) do
                        local d = byKey[key] or { dungeon = key, total = 0 }
                        byKey[key] = d
                        d.total = d.total + 1
                        for role in pairs(a.roles) do d[role] = (d[role] or 0) + 1 end
                    end
                else
                    anyCount = anyCount + 1
                end
            end
        end
        local list = {}
        for _, d in pairs(byKey) do list[#list + 1] = d end
        table.sort(list, function(a, b) return a.total > b.total end)
        return list, anyCount
    end)
    Patch(P, "GetGuildAddonUsers", function() return data.guildUsers end)
    for _, name in ipairs({ "Start", "Stop", "Extend", "AskWho", "Broadcast" }) do Patch(P, name, Nothing) end

    -- Auto-invite: on, with a queue.
    Patch(I, "IsActive", function() return true end)
    Patch(I, "IsAllowed", function() return true end)
    Patch(I, "GetQueue", function() return data.queue end)
    Patch(I, "GetRecent", function() return data.recent end)
    Patch(I, "MinutesLeft", function() return 25 end)
    for _, name in ipairs({ "InviteNow", "InviteNext", "Remove", "Clear", "ClearResults", "Start", "Stop", "Toggle", "Process" }) do
        Patch(I, name, Nothing)
    end

    -- Alliance: my guild and one allied guild, the channel ready.
    local guilds = { { name = data.myGuild, tag = data.myTag }, { name = ALLY_GUILD, tag = ALLY_TAG } }
    Patch(A, "IsActive", function() return true end)
    Patch(A, "IsLoaded", function() return true end)
    Patch(A, "GetGuilds", function() return guilds end)
    Patch(A, "GetTag", function(_, name)
        if type(name) ~= "string" then return nil end
        if name:lower() == ALLY_GUILD:lower() then return ALLY_TAG end
        if name:lower() == data.myGuild:lower() then return data.myTag end
        return nil
    end)
    Patch(A, "IsAllied", function(_, name) return type(name) == "string" and name:lower() == ALLY_GUILD:lower() end)
    Patch(V, "GetPlayers", function() return data.allyUsers end)
    Patch(V, "GetState", function() return "confirmed" end)
    Patch(C, "AllyStatusText", function()
        return "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t |cff20ff20" .. L["ready"] .. "|r"
    end)
    Patch(C, "GetVersion", function() return ns.version end) -- everyone up to date

    -- Test mode's badge and Debug tab hide (and the real guild's name shows).
    Patch(ns.Guild, "IsSandbox", function() return false end)
end

-- On -----------------------------------------------------------------------------------------------

function Demo:IsOn() return ns.demo == true end

function Demo:Start()
    if ns.demo then
        ns.Print(L["Demo mode is on. Type /reload to leave it."])
        return
    end
    -- My real things would stop going out while it's on: not with any of them running.
    if ns.Groups:GetMine() or ns.Groups:GetJoined() or ns.Players:IsActive() or ns.Invites:IsActive() then
        ns.Print(L["Demo mode: first remove your group, leave the one you joined, stop your availability and auto-invite."])
        return
    end
    ns.demo = true
    local realSandbox = ns.Guild.IsSandbox
    ns.Guild.IsSandbox = function() return false end -- (the real guild's name, in Build)
    data = Build()
    ns.Guild.IsSandbox = realSandbox
    PatchAll()
    ns.Print(L["Demo mode: La Taverne shows made-up players and groups, for screenshots. Nothing is sent, the buttons do nothing. Type /reload to leave it."])
    if ns.UI then
        ns.UI:Open()
        ns.UI:ShowPage("mygroup")
    end
    if ns.Minimap and ns.Minimap.Update then ns.Minimap.Update() end
end

ns.commands.demo = function() Demo:Start() end
