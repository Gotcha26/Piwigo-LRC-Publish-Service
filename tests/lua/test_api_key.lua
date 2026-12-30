--[[
    Tests for the authentication by personal API key (issue #75):
      1. key handling (clean, format, ID / secret, mode, credentials, accepted statuses)
      2. the authentication headers of both modes
      3. PiwigoAPI.login with a key: who the key belongs to, refusals, nothing but getStatus
      4. requests carry the key, never a cookie; password mode is unchanged
      5. a key refused while working: no retry, checked again by the next login
      6. the connection fields of the dialog (the view itself, observers, ID and secret fields,
         saved secrets)
      7. the key never reaches the log
      8. no request of PiwigoAPI.lua builds its authentication headers by hand
    Run from the repository root:
        luajit tests/lua/test_api_key.lua
    Lightroom globals are stubbed; JSON.lua, utils.lua, PiwigoAPI.lua, PWConnectionManager.lua and
    PublishDialogSections.lua are the real ones.
]]

-- Lightroom / plugin globals stubs
local prefsStore = {}
import = function(name)
    if name == "LrPrefs" then
        return { prefsForPlugin = function() return prefsStore end }
    end
    return {}
end
log = { info = function() end, warn = function() end }
-- LOC stub: English default text after "=", with ^1..^9 replaced by the arguments
LOC = function(s, ...)
    local args = { ... }
    local text = s:match("^%$%$%$/[^=]*=(.*)$") or s
    return (text:gsub("%^(%d)", function(n) return tostring(args[tonumber(n)]) end))
end
JSON = dofile("piwigoPublish.lrplugin/JSON.lua")
utils = dofile("piwigoPublish.lrplugin/utils.lua")
local dialogs = {}
LrDialogs = { message = function(msg, info)
    dialogs[#dialogs + 1] = tostring(msg) .. " | " .. tostring(info or "")
end, confirm = function() return "ok" end }
LrTasks = { startAsyncTask = function(f) f() end, sleep = function() end, pcall = pcall }
LrMD5 = { digest = function(s) return "md5:" .. tostring(s) end }

-- HTTP layer: replies are chosen by Piwigo method; every call is recorded with its headers
local calls, routes = {}, {}
local NOT_A_METHOD = { '{"stat":"fail","err":501,"message":"Method name is not valid"}', { status = 501 } }
local function methodOf(text)
    return tostring(text):match("method=([%w%._]+)")
end
LrHttp = {
    get = function(url, headers)
        local method = methodOf(url)
        calls[#calls + 1] = { kind = "get", method = method, url = url, headers = headers }
        local reply = routes[method] or NOT_A_METHOD
        if type(reply) == "function" then
            reply = reply() -- lets a test act while the request is "in flight"
        end
        return reply[1], reply[2]
    end,
    post = function(url, body, headers)
        local method = methodOf(body)
        calls[#calls + 1] = { kind = "post", method = method, url = url, headers = headers }
        local reply = routes[method] or NOT_A_METHOD
        return reply[1], reply[2]
    end,
    postMultipart = function(url, params, headers)
        local method
        for _, p in ipairs(params) do
            if p.name == "method" then method = p.value end
        end
        calls[#calls + 1] = { kind = "multipart", method = method, url = url, headers = headers }
        local reply = routes[method] or NOT_A_METHOD
        return reply[1], reply[2]
    end,
    openUrlInBrowser = function() end,
}

local catalogServices = {}
LrApplication = { activeCatalog = function()
    return { getPublishServices = function() return catalogServices end }
end }

PiwigoAPI = dofile("piwigoPublish.lrplugin/PiwigoAPI.lua")
PWConnectionManager = dofile("piwigoPublish.lrplugin/PWConnectionManager.lua")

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
local function reset()
    calls, routes, dialogs = {}, {}, {}
end
local function shown()
    return table.concat(dialogs, "\n")
end
local function countCalls(method)
    local n = 0
    for _, c in ipairs(calls) do
        if c.method == method then n = n + 1 end
    end
    return n
end

local HOST = "https://piwigo.example"
local KEY_ID = "pkid-20261229-abcdefghij0123456789"
local KEY_SECRET = "0123456789abcdef0123456789abcdef01234567"
local KEY = KEY_ID .. ":" .. KEY_SECRET

local function statusReply(username, status, version)
    return { string.format(
        '{"stat":"ok","result":{"username":"%s","status":"%s","pwg_token":"tok","version":"%s","connected_with":"api_key"}}',
        username, status, version or "16.5.0"), { status = 200 } }
end
local function keySettings(extra)
    local pt = { host = HOST, PWP_authMode = "apikey", PWP_apiKey = KEY }
    for k, v in pairs(extra or {}) do pt[k] = v end
    return pt
end
-- true when headers are exactly what a key request must carry
local function carriesKey(headers)
    return type(headers) == "table" and #headers == 1 and headers[1].field == "X-PIWIGO-API"
        and headers[1].value == KEY and headers.Cookie == nil and headers.headers == nil
end

-- *************************************************
-- 1. key handling
-- *************************************************
check("clean: spaces and line breaks removed", PiwigoAPI.cleanApiKey("  " .. KEY_ID .. " :\n" .. KEY_SECRET .. "\r\n"), KEY)
check("clean: nil", PiwigoAPI.cleanApiKey(nil), "")

check("format: a real key", PiwigoAPI.isApiKeyFormat(KEY), true)
check("format: upper case prefix", PiwigoAPI.isApiKeyFormat("PKID" .. KEY:sub(5)), true)
check("format: ID only", PiwigoAPI.isApiKeyFormat(KEY_ID), false)
check("format: secret only", PiwigoAPI.isApiKeyFormat(KEY_SECRET), false)
check("format: secret one character short", PiwigoAPI.isApiKeyFormat(KEY:sub(1, -2)), false)
check("format: secret one character long", PiwigoAPI.isApiKeyFormat(KEY .. "0"), false)
check("format: ID one character short", PiwigoAPI.isApiKeyFormat(KEY_ID:sub(1, -2) .. ":" .. KEY_SECRET), false)
check("format: date of 6 digits", PiwigoAPI.isApiKeyFormat("pkid-202612-abcdefghij0123456789:" .. KEY_SECRET), false)
check("format: space left in", PiwigoAPI.isApiKeyFormat(KEY_ID .. ": " .. KEY_SECRET), false)
check("format: empty", PiwigoAPI.isApiKeyFormat(""), false)
check("format: nil", PiwigoAPI.isApiKeyFormat(nil), false)

check("join: ID and secret", PiwigoAPI.joinApiKey(" " .. KEY_ID .. " ", KEY_SECRET .. "\n"), KEY)
check("join: nothing typed", PiwigoAPI.joinApiKey("", nil), "")
check("join: ID alone stays incomplete", PiwigoAPI.isApiKeyFormat(PiwigoAPI.joinApiKey(KEY_ID, "")), false)
local id, secret = PiwigoAPI.splitApiKey(KEY)
check("split: ID", id, KEY_ID)
check("split: secret", secret, KEY_SECRET)
id, secret = PiwigoAPI.splitApiKey(nil)
check("split: nothing stored, ID", id, "")
check("split: nothing stored, secret", secret, "")
id, secret = PiwigoAPI.splitApiKey(KEY_ID)
check("split: ID alone, ID", id, KEY_ID)
check("split: ID alone, secret", secret, "")

check("mode: stored apikey", PiwigoAPI.authMode({ PWP_authMode = "apikey", userPW = "p" }), "apikey")
check("mode: stored password", PiwigoAPI.authMode({ PWP_authMode = "password", PWP_apiKey = KEY }), "password")
check("mode: service saved before #75", PiwigoAPI.authMode({ host = HOST, userName = "u", userPW = "p" }), "password")
check("mode: empty stored mode, password service", PiwigoAPI.authMode({ PWP_authMode = "", userName = "u", userPW = "p" }), "password")
check("mode: upstream 3.x service (key, typed user name)", PiwigoAPI.authMode({ userName = "u", PWP_apiKey = KEY }), "apikey")
check("mode: upstream 3.x service that still holds its older password", PiwigoAPI.authMode({ userPW = "p", PWP_apiKey = KEY }), "apikey")
check("mode: nothing at all", PiwigoAPI.authMode({}), "password")
check("mode: wrapped settings", PiwigoAPI.authMode({ ["< contents >"] = { PWP_authMode = "apikey" } }), "apikey")
check("mode: not a table", PiwigoAPI.authMode(nil), "password")

check("credentials: key mode, key present", PiwigoAPI.hasCredentials(keySettings()), true)
check("credentials: key mode, no user name needed", PiwigoAPI.hasCredentials(keySettings({ userName = nil })), true)
check("credentials: key mode, no key", PiwigoAPI.hasCredentials({ host = HOST, PWP_authMode = "apikey", userName = "u", userPW = "p" }), false)
check("credentials: key mode, no host", PiwigoAPI.hasCredentials({ PWP_authMode = "apikey", PWP_apiKey = KEY }), false)
check("credentials: password mode", PiwigoAPI.hasCredentials({ host = HOST, userName = "u", userPW = "p" }), true)
check("credentials: password mode, no password", PiwigoAPI.hasCredentials({ host = HOST, userName = "u", PWP_authMode = "password", PWP_apiKey = KEY }), false)

check("status: webmaster", PiwigoAPI.isAdminStatus("webmaster"), true)
check("status: admin", PiwigoAPI.isAdminStatus("admin"), true)
check("status: normal", PiwigoAPI.isAdminStatus("normal"), false)
check("status: guest", PiwigoAPI.isAdminStatus("guest"), false)
check("status: empty", PiwigoAPI.isAdminStatus(""), false)
check("status: nil", PiwigoAPI.isAdminStatus(nil), false)

check("profile url", PiwigoAPI.profileUrl(HOST), HOST .. "/profile.php")
check("profile url: trailing slash", PiwigoAPI.profileUrl(HOST .. "/"), HOST .. "/profile.php")

-- *************************************************
-- 2. authentication headers
-- *************************************************
-- a key service that still holds the cookie of an earlier password connection: the key only
local leftover = keySettings({ cookieHeader = "pwg_id=old", SessionCookie = "pwg_id=old" })
check("headers: key mode carries the key only", carriesKey(PiwigoAPI.authHeaders(leftover)), true)
check("multipart headers: key mode carries the key only", carriesKey(PiwigoAPI.authMultipartHeaders(leftover)), true)
check("headers: key sent clean", PiwigoAPI.authHeaders(keySettings({ PWP_apiKey = " " .. KEY .. "\n" }))[1].value, KEY)
check("headers: wrapped settings", carriesKey(PiwigoAPI.authHeaders({ ["< contents >"] = keySettings() })), true)

-- password mode: exactly what was sent before #75
local pw = { host = HOST, userName = "u", userPW = "p", cookieHeader = "pwg_id=abc; pwg_x=1", SessionCookie = "pwg_id=abc" }
local h = PiwigoAPI.authHeaders(pw)
check("headers: password mode sends the cookies", h.Cookie, "pwg_id=abc; pwg_x=1")
check("headers: password mode sends no key", h[1], nil)
check("headers: password mode, not connected yet", next(PiwigoAPI.authHeaders({ host = HOST, userName = "u", userPW = "p" })), nil)
h = PiwigoAPI.authMultipartHeaders(pw)
check("multipart headers: password mode field", h.headers and h.headers.field, "Cookie")
check("multipart headers: password mode value", h.headers and h.headers.value, "pwg_id=abc")
check("multipart headers: password mode sends no key", h[1], nil)
-- a stale key left in a password service is never sent
h = PiwigoAPI.authHeaders({ host = HOST, userName = "u", userPW = "p", PWP_authMode = "password", PWP_apiKey = KEY, cookieHeader = "pwg_id=abc" })
check("headers: password mode ignores a stored key", h.Cookie == "pwg_id=abc" and h[1] == nil, true)

-- *************************************************
-- 3. PiwigoAPI.login with a key
-- *************************************************
-- webmaster
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster", "16.5.0")
-- the service was working with a password before: its session must not outlive the switch
local pt = keySettings({ cookieHeader = "pwg_id=old", SessionCookie = "pwg_id=old", cookies = { "pwg_id=old" } })
check("webmaster: connected", PiwigoAPI.login(pt), true)
check("webmaster: one request", #calls, 1)
check("webmaster: it is getStatus", calls[1].method, "pwg.session.getStatus")
check("webmaster: sent by GET", calls[1].kind, "get")
check("webmaster: the key is in the header", carriesKey(calls[1].headers), true)
check("webmaster: the key is not in the URL", contains(calls[1].url, KEY_SECRET), false)
check("webmaster: Connected", pt.Connected, true)
check("webmaster: status", pt.userStatus, "webmaster")
check("webmaster: version", pt.pwVersion, "16.5.0")
-- outside the dialog the saved user name is left alone, even empty: it identifies the service
check("webmaster: saved user name untouched", pt.userName, nil)
check("webmaster: no connection name made up without a user name", pt.LR_publish_connectionName, nil)
check("webmaster: ws url", pt.pwurl, HOST .. "/ws.php?format=json")
check("webmaster: no cookie kept", pt.cookieHeader, nil)
check("webmaster: no session cookie kept", pt.SessionCookie, "")
check("webmaster: no cookie list kept", pt.cookies, nil)
check("webmaster: status line", contains(pt.ConStatus, "16.5.0"), true)
check("webmaster: no dialog", shown(), "")
-- already checked in this task: no request
check("webmaster: second login", PiwigoAPI.login(pt), true)
check("webmaster: second login sends nothing", #calls, 1)
-- the shared-session manager hands over, and never touches its stored sessions
prefsStore = setmetatable({}, { __newindex = function() error("session store written in API key mode") end })
check("manager: ensureConnection", PWConnectionManager.ensureConnection(pt), true)
check("manager: ensureConnection sends nothing", #calls, 1)
check("manager: renew checks the key again", PWConnectionManager.renew(pt, nil), true)
check("manager: renew sent one getStatus", #calls, 2)
check("manager: no login request ever", countCalls("pwg.session.login"), 0)
prefsStore = {}

-- a key pasted with a line break connects all the same
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
pt = keySettings({ PWP_apiKey = KEY .. "\r\n" })
check("pasted with a line break: connected", PiwigoAPI.login(pt), true)
check("pasted with a line break: clean key sent", carriesKey(calls[1].headers), true)

-- an administrator on a gallery without Community
reset()
routes["pwg.session.getStatus"] = statusReply("anne", "admin")
pt = keySettings()
check("admin: connected", PiwigoAPI.login(pt), true)
check("admin: status", pt.userStatus, "admin")
check("admin: real status asked once", countCalls("community.session.getStatus"), 1)
check("admin: that request carries the key", carriesKey(calls[2].headers), true)
check("admin: no dialog", shown(), "")

-- an administrator on a gallery with Community
reset()
routes["pwg.session.getStatus"] = statusReply("anne", "admin")
routes["community.session.getStatus"] = { '{"stat":"ok","result":{"real_user_status":"admin","upload_categories_getList_method":"pwg.categories.getAdminList"}}', { status = 200 } }
pt = keySettings()
check("admin with Community: connected", PiwigoAPI.login(pt), true)
check("admin with Community: status", pt.userStatus, "admin")

-- a member that Community announces as "admin": refused, with the real status
reset()
routes["pwg.session.getStatus"] = statusReply("marc", "admin")
routes["community.session.getStatus"] = { '{"stat":"ok","result":{"real_user_status":"normal","upload_categories_getList_method":"community.categories.getList"}}', { status = 200 } }
pt = keySettings()
check("member: refused", PiwigoAPI.login(pt), false)
check("member: not connected", pt.Connected, false)
check("member: dialog names the account", contains(shown(), "marc"), true)
check("member: dialog gives the real status", contains(shown(), "normal"), true)
check("member: dialog says what is needed", contains(shown(), "administrator"), true)

-- a plain registered user
reset()
routes["pwg.session.getStatus"] = statusReply("lea", "normal")
pt = keySettings()
check("normal user: refused", PiwigoAPI.login(pt), false)
check("normal user: dialog gives the status", contains(shown(), "normal"), true)
check("normal user: Community not asked", countCalls("community.session.getStatus"), 0)

-- key refused by Piwigo (unknown, expired, revoked)
reset()
routes["pwg.session.getStatus"] = { '{"stat":"fail","err":401,"message":"Invalid api_key"}', { status = 401 } }
pt = keySettings()
check("refused key: not connected", PiwigoAPI.login(pt), false)
check("refused key: one request", #calls, 1)
check("refused key: dialog says refused", contains(shown(), "refused this API key"), true)
check("refused key: dialog names the causes", contains(shown(), "expired") and contains(shown(), "revoked"), true)
check("refused key: dialog names the host", contains(shown(), HOST), true)
check("refused key: one dialog", #dialogs, 1)
check("refused key: the secret is not shown", contains(shown(), KEY_SECRET), false)

-- header ignored: Piwigo older than 16.1 answers as a guest
reset()
routes["pwg.session.getStatus"] = { '{"stat":"ok","result":{"username":"guest","status":"guest","pwg_token":"tok","version":"15.6.0"}}', { status = 200 } }
pt = keySettings()
check("old Piwigo: not connected", PiwigoAPI.login(pt), false)
check("old Piwigo: dialog explains", contains(shown(), "did not take the API key into account"), true)
check("old Piwigo: dialog gives the version found", contains(shown(), "15.6.0"), true)
check("old Piwigo: dialog gives the version needed", contains(shown(), "16.1"), true)
check("old Piwigo: dialog points to the other mode", contains(shown(), "user name and password"), true)

-- header ignored while a session cookie of an earlier password connection is still alive: Piwigo
-- answers "webmaster" for that session. It is not the key that was accepted.
reset()
routes["pwg.session.getStatus"] = { '{"stat":"ok","result":{"username":"julien","status":"webmaster","pwg_token":"tok","version":"16.0.0","connected_with":"ws_session_login"}}', { status = 200 } }
pt = keySettings()
check("key ignored, live session: not connected", PiwigoAPI.login(pt), false)
check("key ignored, live session: Connected stays false", pt.Connected, false)
check("key ignored, live session: dialog explains", contains(shown(), "did not take the API key into account"), true)
check("key ignored, live session: one dialog", #dialogs, 1)

-- incomplete key: nothing is sent
for label, badKey in pairs({
    ["ID only"] = KEY_ID,
    ["secret only"] = KEY_SECRET,
    ["truncated secret"] = KEY:sub(1, -5),
    ["ID with an empty secret"] = KEY_ID .. ":",
}) do
    reset()
    routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
    pt = keySettings({ PWP_apiKey = badKey })
    check("incomplete key (" .. label .. "): not connected", PiwigoAPI.login(pt), false)
    check("incomplete key (" .. label .. "): nothing sent", #calls, 0)
    check("incomplete key (" .. label .. "): dialog", contains(shown(), "incomplete"), true)
end

-- no key at all, no host: refused without request nor dialog (as an empty password always was)
reset()
check("no key: not connected", PiwigoAPI.login({ host = HOST, PWP_authMode = "apikey" }), false)
check("no host: not connected", PiwigoAPI.login({ PWP_authMode = "apikey", PWP_apiKey = KEY }), false)
check("no key / no host: nothing sent", #calls, 0)
check("no key / no host: no dialog", shown(), "")

-- server unreachable
reset()
routes["pwg.session.getStatus"] = { nil, { error = { errorCode = "cannotFindHost", name = "A server with the specified hostname could not be found." } } }
pt = keySettings()
check("unreachable: not connected", PiwigoAPI.login(pt), false)
check("unreachable: one dialog", #dialogs, 1)
check("unreachable: dialog names the host", contains(shown(), HOST), true)
check("unreachable: not blamed on the key", contains(shown(), "refused this API key"), false)

-- server answers something that is not Piwigo
reset()
routes["pwg.session.getStatus"] = { "<html><body>It works!</body></html>", { status = 200 } }
pt = keySettings()
check("not Piwigo: not connected", PiwigoAPI.login(pt), false)
check("not Piwigo: one dialog", #dialogs, 1)

-- a service saved with its user name gets its default connection name, as with a password
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
pt = keySettings({ userName = "julien" })
check("connection name: connected", PiwigoAPI.login(pt), true)
check("connection name: default", pt.LR_publish_connectionName, "julien@" .. HOST)
pt = keySettings({ userName = "julien", LR_publish_connectionName = "My gallery" })
PiwigoAPI.login(pt)
check("connection name: a chosen name is kept", pt.LR_publish_connectionName, "My gallery")

-- the saved user name: kept while publishing, replaced in the dialog
reset()
routes["pwg.session.getStatus"] = statusReply("Julien", "webmaster")
pt = keySettings({ userName = "julien" })
check("saved name, publishing: connected", PiwigoAPI.login(pt), true)
check("saved name, publishing: kept (it identifies the service)", pt.userName, "julien")
reset()
routes["pwg.session.getStatus"] = statusReply("Julien", "webmaster")
pt = keySettings({ userName = "julien", savedUsername = "julien", unsavedConnectionChanges = false })
check("saved name, dialog: connected", PiwigoAPI.login(pt), true)
check("saved name, dialog: replaced by the key's user", pt.userName, "Julien")
check("saved name, dialog: change to save", pt.unsavedConnectionChanges, true)
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
pt = keySettings({ userName = "julien", savedUsername = "julien", unsavedConnectionChanges = false })
check("same name, dialog: connected", PiwigoAPI.login(pt), true)
check("same name, dialog: nothing to save", pt.unsavedConnectionChanges, false)

-- *************************************************
-- 4. requests carry the key
-- *************************************************
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
routes["pwg.categories.getAdminList"] = { '{"stat":"ok","result":{"categories":[]}}', { status = 200 } }
routes["pwg.images.setInfo"] = { '{"stat":"ok","result":null}', { status = 200 } }
pt = keySettings()
PiwigoAPI.login(pt)
PiwigoAPI.pwCategoriesGet(pt, "", true)
local last = calls[#calls]
check("GET request: method", last.method, "pwg.categories.getAdminList")
check("GET request: carries the key", carriesKey(last.headers), true)
local posted = PiwigoAPI.httpPostMultiPart(pt, { { name = "method", value = "pwg.images.setInfo" }, { name = "image_id", value = "12" } })
last = calls[#calls]
check("multipart request: accepted", posted.status, true)
check("multipart request: method", last.method, "pwg.images.setInfo")
check("multipart request: carries the key", carriesKey(last.headers), true)
check("key mode: never a login request", countCalls("pwg.session.login"), 0)

-- the server plugin probe of a connected key service: one request, with the key, no new check of the key
reset()
routes["pwg.plugins.getList"] = { '{"stat":"ok","result":[{"id":"piwigoPublish","name":"x","state":"active"}]}', { status = 200 } }
pt = keySettings({ Connected = true, _apiKeyChecked = KEY, userStatus = "webmaster", pwurl = HOST .. "/ws.php?format=json" })
PiwigoAPI.hasPiwigoPublishServerPlugin(pt, true)
check("plugin probe: one request", #calls, 1)
check("plugin probe: it is the plugin list", calls[1] and calls[1].method, "pwg.plugins.getList")
check("plugin probe: carries the key", carriesKey(calls[1] and calls[1].headers), true)
-- not connected yet (reduced settings table): the key is checked first, then the probe
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
routes["pwg.plugins.getList"] = { '{"stat":"ok","result":[]}', { status = 200 } }
pt = keySettings()
PiwigoAPI.hasPiwigoPublishServerPlugin(pt, true)
check("plugin probe, not connected: key checked once", countCalls("pwg.session.getStatus"), 1)
check("plugin probe, not connected: then the plugin list", countCalls("pwg.plugins.getList"), 1)
check("plugin probe, not connected: no login request", countCalls("pwg.session.login"), 0)

-- a key service saved before its first connection has no user name: it is still found
local function fakeService(name, settings)
    return { getPublishSettings = function() return settings end, getPluginId = function() return "p" end,
        getName = function() return name end }
end
catalogServices = { fakeService("Other", { host = HOST, userName = "julien" }), fakeService("Mine", { host = HOST }) }
pt = keySettings({ LR_publish_connectionName = "Mine" })
local found, service = PiwigoAPI.getPublishService(pt)
check("service without user name: found", found, true)
check("service without user name: the right one", service == catalogServices[2], true)
catalogServices = { fakeService("Mine", { host = HOST, userName = "" }) }
check("service with an empty user name: found", (PiwigoAPI.getPublishService(pt)), true)
catalogServices = { fakeService("Mine", { host = HOST, userName = "julien" }) }
check("service of another user: not found", (PiwigoAPI.getPublishService(pt)), false)
catalogServices = {}

-- password mode: same requests, same headers as before #75
reset()
routes["pwg.categories.getAdminList"] = { '{"stat":"ok","result":{"categories":[]}}', { status = 200 } }
routes["pwg.images.setInfo"] = { '{"stat":"ok","result":null}', { status = 200 } }
local realEnsure = PWConnectionManager.ensureConnection
PWConnectionManager.ensureConnection = function() return true end
pt = { host = HOST, userName = "u", userPW = "p", pwurl = HOST .. "/ws.php?format=json", Connected = true,
    userStatus = "webmaster", token = "tok", cookieHeader = "pwg_id=abc", SessionCookie = "pwg_id=abc" }
PiwigoAPI.pwCategoriesGet(pt, "", true)
last = calls[#calls]
check("password GET: cookie header", last.headers and last.headers.Cookie, "pwg_id=abc")
check("password GET: no key", last.headers and last.headers[1], nil)
PiwigoAPI.httpPostMultiPart(pt, { { name = "method", value = "pwg.images.setInfo" }, { name = "image_id", value = "12" } })
last = calls[#calls]
check("password multipart: cookie field", last.headers and last.headers.headers and last.headers.headers.field, "Cookie")
check("password multipart: cookie value", last.headers and last.headers.headers and last.headers.headers.value, "pwg_id=abc")
PWConnectionManager.ensureConnection = realEnsure

-- an administrator (not webmaster) is let through by the role checks, in both modes
reset()
routes["pwg.categories.getAdminList"] = { '{"stat":"ok","result":{"categories":[{"id":"7","name":"A","status":"public","uppercats":"7"}]}}', { status = 200 } }
routes["pwg.categories.add"] = { '{"stat":"ok","result":{"info":"Album added","id":8}}', { status = 200 } }
PWConnectionManager.ensureConnection = function() return true end
for _, mode in ipairs({ "password", "apikey" }) do
    local admin = { host = HOST, userName = "anne", userPW = "p", PWP_authMode = mode, PWP_apiKey = KEY,
        pwurl = HOST .. "/ws.php?format=json", Connected = true, _apiKeyChecked = KEY, userStatus = "admin", token = "tok",
        cookieHeader = "pwg_id=abc", SessionCookie = "pwg_id=abc" }
    local st = PiwigoAPI.pwCategoriesAdd(admin, nil, { name = "Holidays", parentCat = "" }, {})
    check("admin may create an album (" .. mode .. ")", st.status, true)
    local normal = { host = HOST, userName = "lea", userPW = "p", PWP_authMode = mode, PWP_apiKey = KEY,
        pwurl = HOST .. "/ws.php?format=json", Connected = true, _apiKeyChecked = KEY, userStatus = "normal", token = "tok" }
    local before = #calls
    st = PiwigoAPI.pwCategoriesAdd(normal, nil, { name = "Holidays", parentCat = "" }, {})
    check("a plain user may not (" .. mode .. ")", st.status, false)
    check("a plain user: nothing sent (" .. mode .. ")", #calls, before)
    check("a plain user: message names the role (" .. mode .. ")", contains(st.statusMsg, "administrator role"), true)
end
PWConnectionManager.ensureConnection = realEnsure

-- *************************************************
-- 5. a key refused while working
-- *************************************************
check("rejected: HTTP 401 with Piwigo's message", PiwigoAPI.isSessionRejected({ statusMsg = "HTTP error 401 - Invalid api_key" }), true)
check("rejected: Piwigo's message alone (multipart)", PiwigoAPI.isSessionRejected({ statusMsg = "Invalid api_key" }), true)
check("rejected: an unrelated failure", PiwigoAPI.isSessionRejected({ statusMsg = "HTTP error 500 - boom" }), false)

-- key mode: no second try, the key is checked again by the next login
reset()
pt = keySettings({ Connected = true, _apiKeyChecked = KEY, userStatus = "webmaster" })
local tries = 0
local st = PiwigoAPI.withTokenRetry(pt, "test", function()
    tries = tries + 1
    return { status = false, statusMsg = "HTTP error 401 - Invalid api_key" }
end)
check("key refused: tried once", tries, 1)
check("key refused: failure passed on", st.status, false)
check("key refused: nothing sent by the retry logic", #calls, 0)
check("key refused: check forgotten", pt._apiKeyChecked, nil)
check("key refused: no longer connected", pt.Connected, false)
routes["pwg.session.getStatus"] = { '{"stat":"fail","err":401,"message":"Invalid api_key"}', { status = 401 } }
check("key refused: next login asks Piwigo and fails", PiwigoAPI.login(pt), false)
check("key refused: one getStatus", #calls, 1)
check("key refused: the user is told once", #dialogs, 1)
check("key refused: told that the key is refused", contains(shown(), "refused this API key"), true)

-- key mode: a failure that says nothing about the key leaves the check alone
reset()
pt = keySettings({ Connected = true, _apiKeyChecked = KEY, userStatus = "webmaster" })
tries = 0
PiwigoAPI.withTokenRetry(pt, "test", function()
    tries = tries + 1
    return { status = false, statusMsg = "HTTP error 500 - boom" }
end)
check("other failure: tried once", tries, 1)
check("other failure: check kept", pt._apiKeyChecked, KEY)
check("other failure: still connected", pt.Connected, true)
check("note: success is not a rejection", PiwigoAPI.noteApiKeyRejection(pt, { status = true, statusMsg = "" }), false)
check("note: multipart refusal", PiwigoAPI.noteApiKeyRejection(pt, { status = false, statusMsg = "Invalid api_key" }), true)
check("note: check forgotten", pt._apiKeyChecked, nil)

-- password mode: unchanged, reconnects and tries again
reset()
local realRenew = PWConnectionManager.renew
local renewed = 0
PWConnectionManager.renew = function() renewed = renewed + 1; return true end
pt = { host = HOST, userName = "u", userPW = "p", Connected = true, cookieHeader = "pwg_id=abc" }
tries = 0
st = PiwigoAPI.withTokenRetry(pt, "test", function()
    tries = tries + 1
    return { status = tries > 1, statusMsg = tries > 1 and "" or "HTTP error 401 - Access denied" }
end)
check("password mode: session renewed", renewed, 1)
check("password mode: tried twice", tries, 2)
check("password mode: second try wins", st.status, true)
check("password mode: a rejection is not noted as a key problem", PiwigoAPI.noteApiKeyRejection(pt, { status = false, statusMsg = "Invalid api_key" }), false)
check("password mode: still connected", pt.Connected, true)
PWConnectionManager.renew = realRenew

-- *************************************************
-- 6. the connection fields of the dialog
-- *************************************************
-- stand-in for LrObservableTable: values in "< contents >", observers called on a real change
local function observable(init)
    local contents, observers = {}, {}
    for k, v in pairs(init or {}) do contents[k] = v end
    local proxy = { ["< contents >"] = contents }
    function proxy:addObserver(key, fn)
        observers[key] = observers[key] or {}
        table.insert(observers[key], fn)
    end
    return setmetatable(proxy, {
        __index = contents,
        __newindex = function(t, k, v)
            if contents[k] == v then return end
            contents[k] = v
            for _, fn in ipairs(observers[k] or {}) do fn(t, k, v) end
        end,
    })
end

package.path = "piwigoPublish.lrplugin/?.lua;" .. package.path
-- a binding is recorded as { bound = <key> }, so the view can be inspected
LrView = {
    bind = function(x) return { bound = type(x) == "table" and x.key or x } end,
    share = function(x) return x end,
}
iconPath, pluginVersion = "", "0.0.0"
vtk_ui = { videoDialog = function() return {} end }
PiwigoAPI.refreshServerPluginStatus = function() end
dofile("piwigoPublish.lrplugin/PublishDialogSections.lua")

-- the view: every setting the connection needs has its field. Built with a factory that returns
-- each control as its argument table, tagged with its kind.
local factory = setmetatable({}, { __index = function(_, kind)
    return function(_, args)
        if type(args) ~= "table" then return args end
        args.kind = kind
        return args
    end
end })
local sections = PublishDialogSections.sectionsForTopOfDialog(factory, { LR_editingExistingPublishConnection = false })
local fields = {} -- ["<kind>:<bound key>"] = number of controls whose value is bound to that key
local function walk(node)
    if type(node) ~= "table" then return end
    if type(node.value) == "table" and node.value.bound then
        local name = tostring(node.kind) .. ":" .. tostring(node.value.bound)
        fields[name] = (fields[name] or 0) + 1
    end
    for _, child in ipairs(node) do walk(child) end
end
walk(sections[1])
check("view: host field", fields["edit_field:host"], 1)
check("view: one radio button per mode", fields["radio_button:PWP_authMode"], 2)
check("view: key ID field", fields["edit_field:apiKeyId"], 1)
check("view: key secret field, masked", fields["password_field:apiKeySecret"], 1)
check("view: user name field", fields["edit_field:userName"], 1)
check("view: password field, masked", fields["password_field:userPW"], 1)
check("view: the secret is never in a plain field", fields["edit_field:apiKeySecret"], nil)
check("view: the whole key has no field of its own", fields["edit_field:PWP_apiKey"], nil)

-- key mode: the user name shown is the key's, not the one a password connection left behind
local shownName -- the binding of the read-only name (computed from two settings)
local function findName(node)
    if type(node) ~= "table" then return end
    local bound = type(node.title) == "table" and node.title.bound
    if type(bound) == "table" and bound.operation then shownName = bound end
    for _, child in ipairs(node) do findName(child) end
end
findName(sections[1])
local placeholder = "(read from the key when connecting)"
local function nameShown(values)
    return shownName and shownName.operation(nil, values, true)
end
check("view: key mode, not connected: no stored name shown",
    nameShown({ userName = "webmaster", Connected = false }), placeholder)
check("view: key mode, connected: the key's user", nameShown({ userName = "Julien", Connected = true }), "Julien")

-- a new service: API key mode, empty fields, no connection attempt
reset()
local dlg = observable({ LR_editingExistingPublishConnection = false, host = "leftover", userName = "leftover", userPW = "leftover", PWP_apiKey = "leftover" })
PublishDialogSections.startDialog(dlg)
check("new service: API key mode", dlg.PWP_authMode, "apikey")
check("new service: empty ID", dlg.apiKeyId, "")
check("new service: empty secret", dlg.apiKeySecret, "")
check("new service: no password", dlg.userPW, nil)
check("new service: nothing sent", #calls, 0)
check("new service: no dialog", shown(), "")

-- typing the two values stores "ID:secret"
dlg.host = HOST
dlg.apiKeyId = KEY_ID
check("typing: ID alone is stored incomplete", dlg.PWP_apiKey, KEY_ID .. ":")
dlg.apiKeySecret = " " .. KEY_SECRET .. " "
check("typing: ID and secret stored joined and clean", dlg.PWP_apiKey, KEY)

-- connect, then change a field: the connection is no longer valid
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
check("dialog: connected", PiwigoAPI.login(dlg), true)
check("dialog: the user name written by the connection does not undo it", dlg.Connected, true)
check("dialog: user name shown", dlg.userName, "julien")
check("dialog: Check Connection greyed", dlg.ConCheck, false)
dlg.apiKeySecret = KEY_SECRET:sub(1, -2) .. "f"
check("dialog: another secret disconnects", dlg.Connected, false)
check("dialog: Check Connection available again", dlg.ConCheck, true)
check("dialog: the earlier check is forgotten", dlg._apiKeyChecked, nil)
dlg.apiKeySecret = KEY_SECRET
check("dialog: connected again", PiwigoAPI.login(dlg), true)
dlg.userPW = "typed by mistake"
check("dialog: a password typed in key mode changes nothing", dlg.Connected, true)
dlg.host = HOST .. "/other"
check("dialog: another host disconnects", dlg.Connected, false)
dlg.host = HOST
check("dialog: connected a third time", PiwigoAPI.login(dlg), true)
dlg.PWP_authMode = "password"
check("dialog: switching mode disconnects", dlg.Connected, false)
dlg.PWP_authMode = "apikey"

-- a whole key pasted in the ID field
dlg = observable({ LR_editingExistingPublishConnection = false })
PublishDialogSections.startDialog(dlg)
dlg.apiKeyId = KEY
check("whole key pasted: ID", dlg.apiKeyId, KEY_ID)
check("whole key pasted: secret", dlg.apiKeySecret, KEY_SECRET)
check("whole key pasted: stored", dlg.PWP_apiKey, KEY)

-- a whole key pasted in the secret field
dlg = observable({ LR_editingExistingPublishConnection = false })
PublishDialogSections.startDialog(dlg)
dlg.apiKeySecret = KEY
check("whole key pasted in the secret field: ID", dlg.apiKeyId, KEY_ID)
check("whole key pasted in the secret field: secret", dlg.apiKeySecret, KEY_SECRET)
check("whole key pasted in the secret field: stored", dlg.PWP_apiKey, KEY)
-- an ID ending with a colon does not wipe a secret already typed
dlg.apiKeyId = KEY_ID .. ":"
check("ID with a trailing colon: ID", dlg.apiKeyId, KEY_ID)
check("ID with a trailing colon: secret kept", dlg.apiKeySecret, KEY_SECRET)

-- a field changed while Piwigo is answering: the answer is about a key that is no longer typed
reset()
dlg = observable({ LR_editingExistingPublishConnection = false })
PublishDialogSections.startDialog(dlg)
dlg.host = HOST
dlg.apiKeyId = KEY_ID
dlg.apiKeySecret = KEY_SECRET
local otherSecret = KEY_SECRET:sub(1, -2) .. "f"
routes["pwg.session.getStatus"] = function()
    dlg.apiKeySecret = otherSecret
    return statusReply("julien", "webmaster")
end
check("changed during the check: not connected", PiwigoAPI.login(dlg), false)
check("changed during the check: Connected stays false", dlg.Connected, false)
check("changed during the check: Check Connection stays available", dlg.ConCheck, true)
check("changed during the check: nothing remembered as checked", dlg._apiKeyChecked, nil)
check("changed during the check: no dialog", shown(), "")
routes["pwg.session.getStatus"] = function()
    dlg.apiKeySecret = KEY_SECRET
    return { '{"stat":"fail","err":401,"message":"Invalid api_key"}', { status = 401 } }
end
check("changed during a refused check: not connected", PiwigoAPI.login(dlg), false)
check("changed during a refused check: the new key is not called refused", shown(), "")
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
check("then, unchanged: connected", PiwigoAPI.login(dlg), true)

-- an existing password service opens as it was, and connects the way it always did
reset()
local ensured = 0
PWConnectionManager.ensureConnection = function() ensured = ensured + 1; return true end
dlg = observable({ LR_editingExistingPublishConnection = true, host = HOST, userName = "u", userPW = "p" })
PublishDialogSections.startDialog(dlg)
check("existing password service: mode", dlg.PWP_authMode, "password")
check("existing password service: password kept", dlg.userPW, "p")
check("existing password service: user name kept", dlg.userName, "u")
check("existing password service: connection attempted through the session manager", ensured, 1)
check("existing password service: no key request", #calls, 0)
dlg.Connected = true
dlg.PWP_apiKey = KEY
check("existing password service: a key typed in password mode changes nothing", dlg.Connected, true)
dlg.userPW = "other"
check("existing password service: another password disconnects", dlg.Connected, false)
PWConnectionManager.ensureConnection = realEnsure

-- an existing key service (also one made by the upstream plugin: key, typed user name, no mode)
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
dlg = observable({ LR_editingExistingPublishConnection = true, host = HOST, userName = "julien", PWP_apiKey = KEY })
PublishDialogSections.startDialog(dlg)
check("existing key service: mode", dlg.PWP_authMode, "apikey")
check("existing key service: ID field", dlg.apiKeyId, KEY_ID)
check("existing key service: secret field", dlg.apiKeySecret, KEY_SECRET)
check("existing key service: connected on opening", dlg.Connected, true)
check("existing key service: stored key untouched", dlg.PWP_apiKey, KEY)
check("existing key service: nothing to save", dlg.unsavedConnectionChanges, false)

-- saving: the secret of the mode that is not used is dropped, once the chosen mode has connected
dlg = observable({ LR_editingExistingPublishConnection = true, host = HOST, userName = "julien", userPW = "old password", PWP_authMode = "apikey", PWP_apiKey = KEY })
PublishDialogSections.startDialog(dlg)
PublishDialogSections.endDialog(dlg, "ok")
check("save in key mode, connected: password dropped", dlg.userPW, "")
check("save in key mode, connected: key kept", dlg.PWP_apiKey, KEY)
check("save in key mode, connected: still connected", dlg.Connected, true)

reset()
routes["pwg.session.getStatus"] = { '{"stat":"fail","err":401,"message":"Invalid api_key"}', { status = 401 } }
dlg = observable({ LR_editingExistingPublishConnection = true, host = HOST, userName = "julien", userPW = "old password", PWP_authMode = "apikey", PWP_apiKey = KEY })
PublishDialogSections.startDialog(dlg)
PublishDialogSections.endDialog(dlg, "ok")
check("save in key mode, key refused: password kept", dlg.userPW, "old password")

reset()
dlg = observable({ LR_editingExistingPublishConnection = true, host = HOST, userName = "u", userPW = "p", PWP_authMode = "password", PWP_apiKey = KEY })
PWConnectionManager.ensureConnection = function(t) t.Connected = true; return true end
PublishDialogSections.startDialog(dlg)
PublishDialogSections.endDialog(dlg, "ok")
check("save in password mode, connected: key dropped", dlg.PWP_apiKey, "")
check("save in password mode, connected: password kept", dlg.userPW, "p")
check("save in password mode, connected: still connected", dlg.Connected, true)
PWConnectionManager.ensureConnection = realEnsure

dlg = observable({ LR_editingExistingPublishConnection = true, host = HOST, userName = "julien", userPW = "old password", PWP_authMode = "apikey", PWP_apiKey = KEY })
reset()
routes["pwg.session.getStatus"] = statusReply("julien", "webmaster")
PublishDialogSections.startDialog(dlg)
PublishDialogSections.endDialog(dlg, "cancel")
check("cancel: password kept", dlg.userPW, "old password")

-- *************************************************
-- 7. the key never reaches the log
-- *************************************************
local logged = utils.serialiseForLog(PiwigoAPI.authHeaders(keySettings()))
check("log: header value masked", contains(logged, KEY_SECRET), false)
check("log: header name kept", contains(logged, "X-PIWIGO-API"), true)
logged = utils.serialiseForLog(keySettings({ apiKeyId = KEY_ID, apiKeySecret = KEY_SECRET, _apiKeyChecked = KEY }))
check("log: settings masked", contains(logged, KEY_SECRET), false)
logged = utils.serialiseVar(utils.anonymisePropertyTable(keySettings({ apiKeySecret = KEY_SECRET, _apiKeyChecked = KEY })))
check("log: anonymised settings masked", contains(logged, KEY_SECRET), false)
local text = utils.redactString("curl -H 'X-PIWIGO-API: " .. KEY .. "' " .. HOST)
check("log: key inside a text, secret masked", contains(text, KEY_SECRET), false)
check("log: key inside a text, ID readable", contains(text, KEY_ID), true)
check("log: the rest of the text is kept", contains(text, HOST), true)
check("log: a text without key is untouched", utils.redactString("album 12: 34 photos"), "album 12: 34 photos")

-- *************************************************
-- 8. no request of PiwigoAPI.lua builds its authentication headers by hand
-- *************************************************
local fh = assert(io.open("piwigoPublish.lrplugin/PiwigoAPI.lua", "r"))
local source = fh:read("*a")
fh:close()
local function count(pattern)
    local n = 0
    for _ in source:gmatch(pattern) do n = n + 1 end
    return n
end
-- "Cookie" as a header name: the two builders, and the liveness check of a stored session
check("source: Cookie header written in three places only", count('"Cookie"'), 3)
check("source: the key header is named once", count('"X%-PIWIGO%-API"'), 1)
-- every multipart request takes its headers from the builder
local multipart, viaBuilder = 0, 0
for args in source:gmatch("LrHttp%.postMultipart(%b())") do
    -- "( url, content, headers, ... )" is the signature quoted in a comment, not a request
    if not args:find("^%( url,") then
        multipart = multipart + 1
        if args:find("PiwigoAPI.authMultipartHeaders(", 1, true) or args:find(", sendHeaders)", 1, true) then
            viaBuilder = viaBuilder + 1
        end
    end
end
check("source: multipart requests found", multipart > 5, true)
check("source: every multipart request uses the builder", viaBuilder, multipart)
check("source: no cookie read outside the session code", count("%.cookieHeader ~= nil"), 1)

print(string.format("%d checks, %d failure(s)", total, failures))
os.exit(failures == 0 and 0 or 1)
