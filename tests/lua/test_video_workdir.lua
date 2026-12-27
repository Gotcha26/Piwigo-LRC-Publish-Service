-- #68: after an upload, the plugin only deletes files of its own work folder.
-- Run from the repository root: luajit tests/lua/test_video_workdir.lua

LOC = LOC or function(s) return (s:gsub("^%$%$%$/[^=]*=", "")) end

local TEMP = "C:\\Temp"
LrPathUtils = {
    child = function(dir, name) return dir .. "\\" .. name end,
    getStandardFilePath = function() return TEMP end,
}
local deleted = {}
LrFileUtils = {
    exists = function() return true end,
    delete = function(path) deleted[#deleted + 1] = path end,
    fileAttributes = function() return { fileSize = 10 } end,
}
LrDialogs = { message = function() end }
log = { info = function() end, warn = function() end }
utils = { getPhotoMetadata = function() return {} end }
PiwigoAPI = {
    updateGallery = function() return { status = true, remoteid = "1", remoteurl = "u" } end,
    updateMetadata = function() end,
    storeMetaData = function() end,
}

local vtk_core = dofile("piwigoPublish.lrplugin/vtk_core.lua")

local failures = 0
local function check(name, got, expected)
    if got ~= expected then
        failures = failures + 1
        print("FAIL " .. name .. ": got " .. tostring(got) .. ", expected " .. tostring(expected))
    end
end

local work = TEMP .. "\\piwigoPublish_vtk\\123\\1\\"
check("work file", vtk_core.isWorkFile(work .. "clip.mp4"), true)
check("spelling of the folder", vtk_core.isWorkFile("c:/temp/piwigopublish_vtk/1/clip.mp4"), true)
check("original", vtk_core.isWorkFile("D:\\Photos\\CLIP.MP4"), false)
check("sibling folder", vtk_core.isWorkFile(TEMP .. "\\piwigoPublish_vtk2\\clip.mp4"), false)
check("way out", vtk_core.isWorkFile(work .. "..\\..\\..\\clip.mp4"), false)
check("empty", vtk_core.isWorkFile(""), false)

local function upload(variant, poster)
    deleted = {}
    local photo = {
        getFormattedMetadata = function() return "CLIP.MP4" end,
        getRawMetadata = function() return "D:\\Photos\\CLIP.MP4" end,
    }
    vtk_core.uploadVariants(
        { { photo = photo, status = "ok", variantPath = variant, thumbnailPath = poster,
            videoWidth = 0, videoHeight = 0 } },
        {}, {}, 1, "album", "url",
        { withWriteAccessDo = function(_, _, f) f() end },
        { addPhotoByRemoteId = function() end },
        false, nil, { setCaption = function() end, setPortionComplete = function() end })
    return #deleted
end

-- the toolkit reports the source under another spelling: it must survive
check("source kept", upload("D:\\Photos\\CLIP.mp4", ""), 0)
check("files beside the source kept", upload("D:\\Photos\\clip.mp4", "D:\\Photos\\clip_poster.jpg"), 0)
check("work files removed", upload(work .. "CLIP.mp4", work .. "CLIP_poster.jpg"), 2)

if failures > 0 then
    print(failures .. " failure(s)")
    os.exit(1)
end
print("OK test_video_workdir")
