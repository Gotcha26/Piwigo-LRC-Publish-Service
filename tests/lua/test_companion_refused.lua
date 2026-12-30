--[[
    Tests for a Lightroom Companion that refuses the publishing account (issue #80): an
    administrator on a Companion reserved to the webmaster gets 403 forbidden_access_level,
    which must not be read as "no Companion".
    Run from the repository root:
        luajit tests/lua/test_companion_refused.lua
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
PWStatusManager = { setRenderPhotos = function() end }

-- a fake Piwigo: the plugin list, then getConfig answering as `companion` says
local companion, configCalls
local function reply(status, body) return JSON:encode(body), { status = status } end
LrHttp = {
    get = function(url)
        if url:find("pwg.plugins.getList", 1, true) then
            return reply(200, { stat = "ok", result = { { id = "lightroom_companion", state = "active" } } })
        end
        if url:find("pwg.companion.getConfig", 1, true) then
            configCalls = configCalls + 1
            if companion == "refuses" then
                return reply(403, { stat = "fail", err = 403, message = "forbidden_access_level" })
            end
            return reply(200, { stat = "ok", result = { companion = { pro_active = true,
                capabilities = { "pwg.companion.alignImageFormat" } } } })
        end
        return reply(200, { stat = "ok", result = {} })
    end,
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

local function account(status, answer)
    companion, configCalls, dialogs = answer, 0, {}
    return { host = "https://h", pwurl = "https://h/ws.php?format=json", userName = "u", userPW = "p",
        PWP_authMode = "password", Connected = true, cookieHeader = "pwg_id=a", userStatus = status }
end

-- video support
local pt = account("admin", "refuses")
local support = PiwigoAPI.getServerVideoSupport(pt)
check("refusal recognised", support.companionRefused, true)
check("refusal: no Pro calls possible", support.companionAvailable, false)
check("refusal noted for the account", pt.companionRefused, true)

pt = account("admin", "accepts")
pt.companionRefused = true
support = PiwigoAPI.getServerVideoSupport(pt)
check("accepted: not refused", support.companionRefused, false)
check("accepted: note cleared", pt.companionRefused, false)

-- the message shown before sending a video
local function publishVideo(pt)
    local photo = { getFormattedMetadata = function() return "clip.mp4" end }
    local blocked = vtk_core.checkServerSupport(pt, { { photo = photo } }, 1, 2, { removePhoto = function() end }, {})
    return blocked, table.concat(dialogs, "\n")
end
local blocked, text = publishVideo(account("admin", "refuses"))
check("refused: the video is still sent", blocked, false)
check("refused: says so", contains(text, "does not accept this account"), true)
check("refused: no VideoJS alert", contains(text, "VideoJS"), false)

-- formats
pt = account("admin", "refuses")
check("refused: no format alignment", PiwigoAPI.getFormatAlignSupport(pt), false)
check("refused: noted by the capability probe", pt.companionRefused, true)

-- status line
pt = account("admin", "refuses")
PiwigoAPI.refreshServerPluginStatus(pt, true)
check("status line, refused", pt.ServerPluginStatus,
    "Server plugin: Lightroom Companion (refuses this account) detected")
pt = account("admin", "accepts")
PiwigoAPI.refreshServerPluginStatus(pt, true)
check("status line, accepted", pt.ServerPluginStatus, "Server plugin: Lightroom Companion detected")
pt = account("webmaster", "accepts")
pt.companionRefused = true
PiwigoAPI.refreshServerPluginStatus(pt, true)
check("status line, webmaster: no extra request", configCalls, 0)
check("status line, webmaster: never refused", pt.companionRefused, false)

print(string.format("%d checks, %d failure(s)", total, failures))
os.exit(failures == 0 and 0 or 1)
