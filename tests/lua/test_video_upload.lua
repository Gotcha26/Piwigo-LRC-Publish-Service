--[[
    Tests for video publishing without a Pro licence:
      - vtk_core.checkServerSupport: only a server known to refuse videos blocks them
      - PiwigoAPI.uploadVideoChunked: what Piwigo core expects from pwg.images.upload
      - vtk_core.uploadVariants: poster and video details are only sent to a Pro Companion
    Run from the repository root:
        luajit tests/lua/test_video_upload.lua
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
local dialogs = {}
LrDialogs = { message = function(title, info) dialogs[#dialogs + 1] = tostring(title) .. " | " .. tostring(info) end }
LrTasks = { startAsyncTask = function(f) f() end, sleep = function() end, pcall = pcall }
PWStatusManager = { setRenderPhotos = function() end, touchBusy = function() end }
local tmp = os.tmpname()
if not tmp:find("[/\\]") or tmp:match("^\\[^\\]*$") then
    tmp = (os.getenv("TEMP") or ".") .. "/" .. tmp:gsub("[/\\]", "")
end
LrPathUtils = {
    leafName = function(p) return p:match("([^/\\]+)$") end,
    extension = function(p) return p:match("%.([^.]+)$") or "" end,
    getStandardFilePath = function() return "" end,
    child = function(_, name) return tmp .. name end,
}
local sizes = {}
LrFileUtils = {
    fileAttributes = function(p) return { fileSize = sizes[p] or 0 } end,
    exists = function() return true end,
    delete = function(p) if p:find(tmp, 1, true) then os.remove(p) end end,
}
PiwigoAPI = dofile("piwigoPublish.lrplugin/PiwigoAPI.lua")
local vtk_core = dofile("piwigoPublish.lrplugin/vtk_core.lua")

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
-- checkServerSupport
-- *************************************************
local realSupport = PiwigoAPI.getServerVideoSupport
local function support(answer, options)
    options = options or {}
    dialogs = {}
    PiwigoAPI.getServerVideoSupport = function() return answer end
    local removed = 0
    local photo = {
        getFormattedMetadata = function() return "clip.mp4" end,
        getRawMetadata = function() return "clip.mp4" end,
    }
    sizes["clip.mp4"] = options.size or 10
    local videos = { { photo = photo, republishMode = "new" } }
    local session = { removePhoto = function() removed = removed + 1 end }
    local blocked, maxBytes, enrich, abort = vtk_core.checkServerSupport(
        { host = "h", vtkIncludeVideo = options.include }, videos, 1, options.batch or 2, session, {})
    return { blocked = blocked, max = maxBytes, enrich = enrich, abort = abort, removed = removed,
        kept = #videos, text = table.concat(dialogs, "\n") }
end
local function config(ready, pro)
    return { piwigo = { video_ready = ready, upload_form_all_types = ready, video_ext_configured = ready and { "mp4" } or {} },
        php = { upload_max_filesize = "8M", post_max_size = "16M" }, companion = { pro_active = pro } }
end
local function answer(companion, pro, cfg, player, videojs)
    return { status = true, companionAvailable = companion, companionProActive = pro, serverConfig = cfg,
        builtinPlayer = player or false, videoJsInstalled = videojs or false, videoJsActive = videojs or false }
end

local r = support(answer(true, false, config(true, false), false, true))
check("Free, server ready: not blocked", r.blocked, false)
check("Free: no Pro calls", r.enrich, false)
check("Free: server limit read", r.max, 8 * 1024 * 1024)
check("Free: no dialog", r.text, "")
check("Free: no video removed", r.removed, 0)

r = support(answer(false, true, nil, false, true))
check("no Companion: not blocked", r.blocked, false)
check("no Companion: no Pro calls", r.enrich, false)
check("no Companion: a limit is assumed", type(r.max), "number")
check("no Companion: no dialog", r.text, "")

r = support(answer(true, true, config(true, true), true))
check("Pro: not blocked", r.blocked, false)
check("Pro: Pro calls allowed", r.enrich, true)
check("Pro: no dialog", r.text, "")

r = support(answer(true, false, config(false, false)))
check("Free, server refuses videos: blocked", r.blocked, true)
check("Free, server refuses: video removed", r.removed, 1)
check("Free, server refuses: photos go on", r.abort, false)
check("Free, server refuses: says how to allow", contains(r.text, "upload_form_all_types"), true)
check("Free, server refuses: no Pro button suggested", contains(r.text, "Enable Video Support"), false)
r = support(answer(true, true, config(false, true)))
check("Pro, server refuses videos: blocked", r.blocked, true)
check("Pro, server refuses: button suggested", contains(r.text, "Enable Video Support"), true)
r = support(answer(true, false, config(false, false)), { batch = 1 })
check("only videos, refused: stops", r.abort, true)

r = support(answer(true, false, {}, false, true))
check("Companion without configuration: not blocked", r.blocked, false)
r = support(answer(false, true, nil, false, false))
check("no player: warned", contains(r.text, "VideoJS plugin is NOT installed"), true)
check("no player: not blocked", r.blocked, false)
r = support(answer(true, false, config(true, false), false, true), { size = 50 * 1024 * 1024 })
check("over the limit: kept, sent in chunks", r.kept, 1)
check("over the limit: no dialog", r.text, "")
r = support(answer(true, true, config(true, true), true), { include = false })
check("videos excluded by the user: blocked", r.blocked, true)

-- *************************************************
-- uploadVideoChunked, against what ws_images_upload of Piwigo core does
-- *************************************************
local source = tmp .. "movie.mp4"
local fh = assert(io.open(source, "wb"))
fh:write(string.rep("a", 10) .. string.rep("b", 10) .. "ccc")
fh:close()

local calls, stored, failAt
LrHttp = {
    postMultipart = function(_, params)
        local p = {}
        for _, param in ipairs(params) do p[param.name] = param.value or param.filePath end
        calls[#calls + 1] = p
        if failAt == #calls then return '{"stat":"fail","message":"disk full"}', { status = 200 } end
        local chunk, chunks = tonumber(p.chunk) or 0, tonumber(p.chunks) or 0
        local part = assert(io.open(p.file, "rb"))
        stored = (chunks > 0 and stored or "") .. part:read("*a")
        part:close()
        if chunks > 0 and chunk ~= chunks - 1 then return '{"stat":"ok","result":null}', { status = 200 } end
        if not tostring(p.name):find("%.mp4$") then return "unexpected file type", { status = 200 } end
        return '{"stat":"ok","result":{"image_id":321,"src":"x"}}', { status = 200 }
    end,
    get = function() return '{"stat":"ok","result":{}}', { status = 200 } end,
}
local function chunked(remoteId)
    calls, stored = {}, ""
    return PiwigoAPI.uploadVideoChunked({ host = "https://p.example", pwurl = "https://p.example/ws.php", token = "t" },
        source, { Albumid = 5, Title = "My film", Remoteid = remoteId or "" }, 10)
end
local s = chunked()
check("chunks: success", s.status, true)
check("chunks: three calls", #calls, 3)
check("chunks: whole file rebuilt", stored, string.rep("a", 10) .. string.rep("b", 10) .. "ccc")
check("chunks: image id", s.remoteid, "321")
check("chunks: page url, needed to republish", s.remoteurl, "https://p.example/picture.php?/321/category/5")
check("chunks: id found back in the url",
    tostring(utils.extractPwImageIdFromUrl(s.remoteurl, "https://p.example")), "321")
check("chunks: new video, no update mode", calls[1] and calls[1].update_mode, nil)
s = chunked("321")
check("chunks, republish: update mode", calls[1] and calls[1].update_mode, "true")
failAt = 2
s = chunked()
check("chunks, refused: failure", s.status, false)
check("chunks, refused: reason", contains(s.statusMsg, "disk full"), true)
check("chunks, refused: stops there", #calls, 2)
failAt = nil
os.remove(source)

-- *************************************************
-- uploadVariants: Pro calls only with a Pro Companion, the video is published anyway
-- *************************************************
local function publish(enrich)
    local seen = { pro = 0, published = 0 }
    local function pro() seen.pro = seen.pro + 1; return { status = true } end
    PiwigoAPI.setRepresentative, PiwigoAPI.setVideoInfo, PiwigoAPI.setVideoMeta = pro, pro, pro
    PiwigoAPI.updateGallery = function() return { status = true, remoteid = "9", remoteurl = "u" } end
    PiwigoAPI.updateMetadata = function() return { status = true } end
    PiwigoAPI.storeMetaData = function() end
    utils.getPhotoMetadata = function() return {} end
    local photo = { getFormattedMetadata = function() return "clip.mp4" end, getRawMetadata = function() return "v.mp4" end }
    vtk_core.uploadVariants({ { photo = photo, status = "ok", variantPath = "v.mp4", thumbnailPath = "t.jpg",
        videoWidth = 4, videoHeight = 3, videoSize = 1, origData = {} } },
        { host = "h" }, {}, 5, "A", "u", { withWriteAccessDo = function(_, _, f) f() end },
        { addPhotoByRemoteId = function() seen.published = seen.published + 1 end }, enrich, nil,
        { setCaption = function() end, setPortionComplete = function() end })
    return seen
end
local seen = publish(false)
check("Free: published", seen.published, 1)
check("Free: no Pro call", seen.pro, 0)
seen = publish(true)
check("Pro: published", seen.published, 1)
check("Pro: poster, dimensions, details", seen.pro, 3)
PiwigoAPI.getServerVideoSupport = realSupport

print(string.format("%d checks, %d failure(s)", total, failures))
os.remove(tmp)
os.exit(failures == 0 and 0 or 1)
