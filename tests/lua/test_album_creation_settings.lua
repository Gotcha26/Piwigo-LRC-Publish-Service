--[[
    Tests for the settings of albums and collections (issues #59 and #60):
      - publishing a collection whose album is missing creates it with the collection's visibility
      - "Import Piwigo Albums" keeps the description of existing collections when descriptions are
        not synchronised
    Run from the repository root:
        luajit tests/lua/test_album_creation_settings.lua
    The real processRenderedPhotos runs up to the creation of the album, which the fake Piwigo
    refuses: nothing after that point is needed here.
]]

import = function() return {} end
log = { info = function() end, warn = function() end }
LOC = function(s, ...)
    local args = { ... }
    local text = s:match("^%$%$%$/[^=]*=(.*)$") or s
    return (text:gsub("%^(%d)", function(n) return tostring(args[tonumber(n)]) end))
end
_PLUGIN = { VERSION = {} }
JSON = dofile("piwigoPublish.lrplugin/JSON.lua")
utils = dofile("piwigoPublish.lrplugin/utils.lua")
LrDialogs = { message = function() end }
LrErrors = { throwUserError = function(msg) error(msg, 0) end }
LrTasks = { startAsyncTask = function(f) f() end, sleep = function() end, pcall = pcall }
PWStatusManager = {
    acquireBusy = function() return "token" end,
    releaseBusy = function() end,
}
LrApplication = { activeCatalog = function()
    return { withWriteAccessDo = function(_, _, f) f() end }
end }
PiwigoAPI = dofile("piwigoPublish.lrplugin/PiwigoAPI.lua")
dofile("piwigoPublish.lrplugin/PublishTaskImageProcessing.lua")

local failures, total = 0, 0
local function check(name, got, expected)
    total = total + 1
    if got ~= expected then
        failures = failures + 1
        print(string.format("FAIL %s: expected %s, got %s", name, tostring(expected), tostring(got)))
    end
end

-- *************************************************
-- #59: album created while publishing
-- *************************************************
PiwigoAPI.login = function() return true end
PiwigoAPI.pwCategoriesGet = function() return true, {} end -- the album no longer exists
local realAdd, sent = PiwigoAPI.pwCategoriesAdd, nil
PiwigoAPI.pwCategoriesAdd = function(_, _, metaData)
    sent = metaData
    return { status = false }
end

local function publish(name, settings, parentSettings)
    sent = nil
    local parent = parentSettings and {
        getName = function() return "Trips" end,
        getRemoteId = function() return 5 end,
        getCollectionSetInfoSummary = function() return { collectionSettings = parentSettings } end,
    } or nil
    local service = { localIdentifier = 1, getName = function() return "Piwigo" end }
    local coll = {
        getService = function() return service end,
        getCollectionInfoSummary = function() return { collectionSettings = settings } end,
        getName = function() return name end,
        getParent = function() return parent end,
        getRemoteId = function() return 12 end,
        getRemoteUrl = function() return "" end,
    }
    local scope = { isCanceled = function() return false end, setCaption = function() end }
    local ok, err = pcall(PublishTaskImageProcessing.processRenderedPhotos, { addCleanupHandler = function() end }, {
        exportSession = { countRenditions = function() return 1 end },
        propertyTable = { host = "https://piwigo.example" },
        publishedCollection = coll,
        configureProgress = function() return scope end,
    })
    check(name .. ": stopped at the refused creation", not ok and tostring(err):find("cannot create", 1, true) ~= nil, true)
    if not sent then
        print("  " .. tostring(err))
        sent = {}
    end
end

publish("Private", { albumPrivate = true, albumDescription = "Family" })
check("publish: private collection, private album", sent.status, "private")
check("publish: description passed on", sent.description, "Family")
publish("Public", { albumPrivate = false })
check("publish: public collection, public album", sent.status, "public")
publish("Unset", {})
check("publish: setting absent, public album", sent.status, "public")
publish("Below", { albumPrivate = true }, { albumPrivate = false })
check("publish: own setting, not the one of the set", sent.status, "private")
check("publish: under the album of the set", sent.parentCat, 5)
publish("[Photos in Trips ]", { albumPrivate = false }, { albumPrivate = true })
check("publish: special collection follows its set", sent.status, "private")
PiwigoAPI.pwCategoriesAdd = realAdd

-- *************************************************
-- #60: import over existing collections
-- *************************************************
local function import(kind, sync, isLeaf)
    local isSet = kind == "LrPublishedCollectionSet"
    local coll = { settings = { albumDescription = "Mine", albumPrivate = false, mdTitle = "kept" } }
    coll.type = function() return kind end
    coll.getName = function() return "Album" end
    local function summary() return { collectionSettings = coll.settings } end
    coll.getCollectionInfoSummary = (not isSet) and summary or nil
    coll.getCollectionSetInfoSummary = isSet and summary or nil
    coll.setCollectionSettings = function(_, s) coll.settings = s end
    coll.setCollectionSetSettings = function(_, s) coll.settings = s end
    PiwigoAPI.getPublishService = function(pt) pt._service = {}; return true end
    utils.recursivePubCollectionSearchByRemoteID = function() return coll end
    local converted = { settings = {} }
    converted.type = function() return "LrPublishedCollectionSet" end
    converted.getCollectionSetInfoSummary = function() return { collectionSettings = converted.settings } end
    converted.setCollectionSetSettings = function(_, s) converted.settings = s end
    utils.convertCollectionToSet = function() return converted end
    local _, result = PiwigoAPI.createCollection({ host = "h", syncAlbumDescriptions = sync },
        { id = 12, name = "Album", comment = "Piwigo's", status = "private" }, "", isLeaf,
        { errors = 0, existing = 0, collections = 0, collectionSets = 0 })
    return result.settings
end
for _, kind in ipairs({ "LrPublishedCollection", "LrPublishedCollectionSet" }) do
    local isLeaf = kind == "LrPublishedCollection"
    local s = import(kind, false, isLeaf)
    check(kind .. ", no sync: description kept", s.albumDescription, "Mine")
    check(kind .. ", no sync: visibility from Piwigo", s.albumPrivate, true)
    check(kind .. ", no sync: other settings kept", s.mdTitle, "kept")
    check(kind .. ", sync: description from Piwigo", import(kind, true, isLeaf).albumDescription, "Piwigo's")
end
check("converted to a set, no sync: description kept", import("LrPublishedCollection", false, false).albumDescription, "Mine")
check("converted to a set, sync: from Piwigo", import("LrPublishedCollection", true, false).albumDescription, "Piwigo's")

print(string.format("%d checks, %d failure(s)", total, failures))
os.exit(failures == 0 and 0 or 1)
