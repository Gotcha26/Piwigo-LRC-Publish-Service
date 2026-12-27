--[[
    Tests for "Check and Link Piwigo Structure" (issue #57):
      - a collection linked to an album that exists on Piwigo is never relinked
      - nothing changes before the user confirms
      - relinkByPath (clone to another host) matches by name and does not ask
    Run from the repository root:
        luajit tests/lua/test_check_and_link.lua
    The real PiwigoAPI.validatePiwigoStructure runs against a fake catalog and a fake Piwigo.
]]

import = function() return {} end
log = { info = function() end, warn = function() end }
LOC = function(s, ...)
    local args = { ... }
    local text = s:match("^%$%$%$/[^=]*=(.*)$") or s
    return (text:gsub("%^(%d)", function(n) return tostring(args[tonumber(n)]) end))
end
JSON = dofile("piwigoPublish.lrplugin/JSON.lua")
utils = dofile("piwigoPublish.lrplugin/utils.lua")
local confirms, messages, answer = {}, {}, "ok"
LrDialogs = {
    message = function(title, info) messages[#messages + 1] = tostring(title) .. " | " .. tostring(info) end,
    confirm = function(title, info)
        confirms[#confirms + 1] = tostring(title) .. " | " .. tostring(info)
        return answer
    end,
}
LrTasks = { startAsyncTask = function(f) f() end, sleep = function() end, pcall = pcall }
LrFunctionContext = { callWithContext = function(_, f, ...) return f({}, ...) end }
LrProgressScope = function()
    return { setPortionComplete = function() end, setCaption = function() end, done = function() end }
end

local PiwigoAPI = dofile("piwigoPublish.lrplugin/PiwigoAPI.lua")

local failures, total = 0, 0
local function check(name, got, expected)
    total = total + 1
    if got ~= expected then
        failures = failures + 1
        print(string.format("FAIL %s: expected %s, got %s", name, tostring(expected), tostring(got)))
    end
end
local function contains(text, needle)
    return type(text) == "string" and text:find(needle, 1, true) ~= nil
end

-- *************************************************
-- fake catalog
-- *************************************************
local byId, nextLocalId
local function node(kind, name, remoteId, children)
    nextLocalId = nextLocalId + 1
    local n = { localIdentifier = nextLocalId, name = name, remoteId = remoteId, kind = kind }
    function n:getName() return self.name end
    function n:getRemoteId() return self.remoteId end
    function n:getParent() return self.parent end
    function n:setName(v) self.name = v end
    function n:setRemoteId(v) self.remoteId = v end
    function n:setRemoteUrl(v) self.remoteUrl = v end
    function n:setParent(v) self.parent = v end
    n.settings = {}
    function n:getCollectionInfoSummary() return { collectionSettings = self.settings } end
    function n:getCollectionSetInfoSummary() return { collectionSettings = self.settings } end
    local function childrenOf(wanted)
        local list = {}
        for _, c in ipairs(children or {}) do
            if c.kind == wanted then list[#list + 1] = c end
        end
        return list
    end
    function n:getChildCollectionSets() return childrenOf("set") end
    function n:getChildCollections() return childrenOf("collection") end
    for _, c in ipairs(children or {}) do
        if kind == "set" then c.parent = n end
    end
    byId[n.localIdentifier] = n
    return n
end
local function set(name, remoteId, children) return node("set", name, remoteId, children) end
local function coll(name, remoteId) return node("collection", name, remoteId) end
LrApplication = { activeCatalog = function()
    return {
        withReadAccessDo = function(_, f) f() end,
        withWriteAccessDo = function(_, _, f) f() end,
        getPublishedCollectionByLocalIdentifier = function(_, id) return byId[id] end,
    }
end }

-- *************************************************
-- fake Piwigo: albums = { { id, name, uppercats } }
-- *************************************************
local created, refuse, sent, readBack
local function run(build, albums, options, reply)
    byId, nextLocalId = {}, 100
    confirms, messages, created, answer = {}, {}, {}, reply or "ok"
    sent, readBack = {}, {}
    refuse = refuse or {}
    local c = {}
    local service = node("service", "Piwigo", nil, build(c))
    PiwigoAPI.getPublishService = function(pt)
        pt._service = service
        return true, service
    end
    PiwigoAPI.pwCategoriesGet = function()
        local cats = {}
        for i, a in ipairs(albums) do cats[i] = { id = a[1], name = a[2], uppercats = a[3] } end
        return true, cats
    end
    local newId = 900
    PiwigoAPI.pwCategoriesAdd = function(_, _, metaData, callStatus)
        if refuse[metaData.name] then
            callStatus.status = false
            return callStatus
        end
        newId = newId + 1
        sent[metaData.name] = metaData
        created[#created + 1] = metaData.name .. "<" .. tostring(metaData.parentCat)
        callStatus.status, callStatus.newCatId = true, newId
        return callStatus
    end
    PiwigoAPI.syncAlbumVisibility = function(_, _, albumId)
        readBack[#readBack + 1] = tostring(albumId)
        error("server gone", 0) -- a failed read-back must not stop anything
    end
    local ok, err = pcall(PiwigoAPI.validatePiwigoStructure, { host = "https://piwigo.example" }, options)
    refuse = nil
    check("no error raised", ok and "none" or tostring(err), "none")
    return c
end

-- 1. everything in place (ids as strings in Lightroom, numbers on Piwigo): nothing to do, no question
local c = run(function(c)
    c.b = coll("B", "2")
    return { set("A", "1", { c.b }) }
end, { { 1, "A", "1" }, { 2, "B", "1,2" } })
check("in place: no question", #confirms, 0)
check("in place: one message", #messages, 1)
check("in place: says so", contains(messages[1], "Nothing to create or link"), true)
check("in place: nothing created", #created, 0)

-- 2. album moved, album renamed on Piwigo: left alone, only the moved set is listed, not its child
c = run(function(c)
    c.child = coll("Child", 6)
    c.moved = set("Moved", 5, { c.child })
    c.renamed = coll("Old name", 7)
    return { c.moved, c.renamed }
end, { { 4, "Elsewhere", "4" }, { 5, "Moved", "4,5" }, { 6, "Child", "4,5,6" }, { 7, "New name", "7" } })
check("moved: nothing created", #created, 0)
check("moved: link kept", c.moved.remoteId, 5)
check("renamed: link kept", c.renamed.remoteId, 7)
check("renamed: Lightroom name kept", c.renamed.name, "Old name")
check("moved: no question", #confirms, 0)
check("moved: listed with its Piwigo place", contains(messages[1], "Moved  (Piwigo: Elsewhere/Moved)"), true)
check("renamed: listed", contains(messages[1], "Old name  (Piwigo: New name)"), true)
check("moved: child not listed", contains(messages[1], "Moved/Child"), false)

-- 3. another album has the name and place of a linked collection: link kept
c = run(function(c)
    c.x = coll("X", 11)
    return { c.x }
end, { { 10, "X", "10" }, { 4, "Elsewhere", "4" }, { 11, "X", "4,11" } })
check("homonym: link kept", c.x.remoteId, 11)

-- 4. set moved on Piwigo: its unlinked children are matched and created under the real album
c = run(function(c)
    c.known, c.new = coll("Known"), coll("New")
    return { set("Moved", 5, { c.known, c.new }) }
end, { { 4, "Elsewhere", "4" }, { 5, "Moved", "4,5" }, { 6, "Known", "4,5,6" } })
check("in moved set: existing album linked", c.known.remoteId, 6)
check("in moved set: one album created", #created, 1)
check("in moved set: created under the real album", created[1], "New<5")
check("in moved set: new link", c.new.remoteId, 901)
check("in moved set: asked once", #confirms, 1)
check("in moved set: parent kept", c.new.parent and c.new.parent.name, "Moved")

-- 5. no link, or link to an album that no longer exists: linked by name, or created
c = run(function(c)
    c.dead, c.empty, c.gone = coll("Dead", 77), coll("Empty", ""), coll("Gone", 78)
    return { c.dead, c.empty, c.gone }
end, { { 1, "Dead", "1" }, { 2, "Empty", "2" } })
check("dead link: linked by name", c.dead.remoteId, 1)
check("empty link: linked by name", c.empty.remoteId, 2)
check("album gone: created", c.gone.remoteId, 901)
check("album gone: told before", contains(confirms[1], "whose Piwigo album no longer exists: 2"), true)
check("counts", contains(messages[1], "Albums created on Piwigo: 1, Piwigo links updated: 2, Albums unable to create: 0"), true)

-- 6. cancel: nothing changes
c = run(function(c)
    c.link, c.new = coll("Link"), coll("New")
    return { c.link, c.new }
end, { { 1, "Link", "1" } }, nil, "cancel")
check("cancel: asked", #confirms, 1)
check("cancel: nothing created", #created, 0)
check("cancel: nothing linked", c.link.remoteId, nil)
check("cancel: no result message", #messages, 0)

-- 7. the album with that name is used by another collection: not linked, nothing created below it
c = run(function(c)
    c.user = coll("Renamed in LrC", 1)
    c.below = coll("Below")
    c.dup = set("Album", nil, { c.below })
    return { c.user, c.dup }
end, { { 1, "Album", "1" } })
check("in use: not linked", c.dup.remoteId, nil)
check("in use: nothing created", #created, 0)
check("in use: child not linked", c.below.remoteId, nil)
check("in use: listed", contains(messages[1], "used by another collection: 1"), true)
check("in use: child listed", contains(messages[1], "Album/Below"), true)

-- 8. two albums with the same name in the same place: the free one is taken
c = run(function(c)
    c.first, c.second = coll("Twin 1", 1), coll("Twin")
    return { c.first, c.second }
end, { { 1, "Twin", "1" }, { 2, "Twin", "2" } })
check("twins: free album linked", c.second.remoteId, 2)

-- 9. parent creation refused: the sub-album is not created at the root
refuse = { Parent = true }
c = run(function(c)
    c.sub = coll("Sub")
    c.special = coll("[Photos in Parent ]")
    c.parent = set("Parent", nil, { c.sub, c.special })
    return { c.parent, coll("Other") }
end, {})
check("parent refused: only the other album created", table.concat(created, ","), "Other<nil")
check("parent refused: sub not linked", c.sub.remoteId, nil)
check("parent refused: special collection untouched", c.special.remoteId, nil)
check("parent refused: counted", contains(messages[1], "Albums unable to create: 2"), true)

-- 10. new set and its content: created top-down, special collection follows its set
c = run(function(c)
    c.sub, c.special = coll("Sub"), coll("[Photos in Trips ]")
    c.trips = set("Trips", nil, { c.sub, c.special })
    return { c.trips }
end, {})
check("new set: order and parents", table.concat(created, ","), "Trips<nil,Sub<901")
check("new set: special collection follows", c.special.remoteId, 901)
check("new set: special collection announced", contains(confirms[1], "Special collections to update to match their set: 1"), true)

-- 11. a set about to be linked: albums are created under its new link, not under the dead one
c = run(function(c)
    c.new = coll("New")
    return { set("S", 50, { c.new }) }
end, { { 3, "S", "3" } })
check("relinked set: child created under the new link", created[1], "New<3")

-- 12. clone to another host: ids belong to the other server, match by name without asking
c = run(function(c)
    c.b, c.new = coll("B", 1), coll("New", 2)
    c.a = set("A", 2, { c.b, c.new })
    return { c.a }
end, { { 1, "A", "1" }, { 2, "B", "1,2" } }, { relinkByPath = true })
check("clone: not asked", #confirms, 0)
check("clone: set relinked by name", c.a.remoteId, 1)
check("clone: collection relinked by name", c.b.remoteId, 2)
check("clone: missing album created", created[1], "New<1")
check("clone: missing album linked", c.new.remoteId, 901)

-- 12b. content of a special set (Alloy Photo): it belongs to the album of the set above
c = run(function(c)
    c.known, c.new = coll("Known"), coll("New")
    return { set("A", 1, { set("※Super", 99, { c.known, c.new }) }) }
end, { { 1, "A", "1" }, { 2, "Known", "1,2" } })
check("special set: existing album linked", c.known.remoteId, 2)
check("special set: created under the album above", table.concat(created, ","), "New<1")

-- 12c. #59: a created album takes the visibility and the description of its collection or set
c = run(function(c)
    c.sub, c.pub, c.root = coll("Sub"), coll("Pub"), coll("Root")
    c.set = set("Set", nil, { c.sub, c.pub })
    c.set.settings = { albumPrivate = true, albumDescription = "About the set" }
    c.sub.settings = { albumPrivate = true }
    c.pub.settings = { albumPrivate = false }
    return { c.set, c.root }
end, {})
check("private set: created private", sent.Set.status, "private")
check("private set: description passed on", sent.Set.description, "About the set")
check("private collection: created private", sent.Sub.status, "private")
check("public collection: created public", sent.Pub.status, "public")
check("setting absent: created public", sent.Root.status, "public")
check("read-back: once for the whole new tree", #readBack, 1)
c = run(function() return { coll("Alone") } end, {})
check("read-back: not needed for a lone root album", #readBack, 0)
c = run(function() return { set("Old", 1, { coll("N1"), coll("N2") }) } end, { { 1, "Old", "1" } })
check("read-back: once for two albums of the same set", #readBack, 1)

-- 13. long lists are cut in the dialog
c = run(function()
    local list = {}
    for i = 1, 12 do list[i] = coll(string.format("L%02d", i), i) end
    return list
end, (function()
    local albums = {}
    for i = 1, 12 do albums[i] = { i, "P" .. i, tostring(i) } end
    return albums
end)())
check("long list: tenth shown", contains(messages[1], "L10  ("), true)
check("long list: eleventh not shown", contains(messages[1], "L11  ("), false)
check("long list: rest counted", contains(messages[1], "and 2 more"), true)

print(string.format("%d checks, %d failure(s)", total, failures))
os.exit(failures == 0 and 0 or 1)
