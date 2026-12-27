-- Logging choice of the Plug-in Manager: off / log file / Lightroom console.
-- Run from the repository root: luajit tests/lua/test_log_mode.lua

local state = "disabled"

function import() return {} end
function LOC(s) return (s:match("=(.*)$")) or s end
_G.prefs = {}
_G.log = {
    enable = function(_, target) state = target end,
    disable = function() state = "disabled" end,
}
_G.UpdateChecker = { getUpdateState = function() return "uptodate" end }

dofile("piwigoPublish.lrplugin/PluginInfoDialogSections.lua")

local failures = 0
local function check(label, got, want)
    if got ~= want then
        failures = failures + 1
        print(string.format("FAIL %s: got %s, want %s", label, tostring(got), tostring(want)))
    end
end

-- what the stored preferences select when the dialog opens
for _, case in ipairs({
    { "new install", nil, nil, "off", "disabled" },
    { "off, file box was ticked", false, true, "off", "disabled" },
    { "file", true, true, "file", "logfile" },
    { "console", true, false, "console", "print" },
}) do
    local label, enabled, toFile, mode, target = unpack(case, 1, 5)
    _G.prefs = { debugEnabled = enabled, debugToFile = toFile }
    state = "?"
    local props = {}
    PluginInfoDialogSections.startDialog(props)
    check(label .. " / selected", props.logMode, mode)
    check(label .. " / logger", state, target)
end

-- what each choice stores when the dialog closes (Init.lua reads these two keys)
for _, case in ipairs({
    { "off", false, "disabled" },
    { "file", true, "logfile", true },
    { "console", true, "print", false },
}) do
    local mode, enabled, target, toFile = unpack(case, 1, 4)
    _G.prefs = {}
    local props = {}
    PluginInfoDialogSections.startDialog(props)
    props.logMode = mode
    PluginInfoDialogSections.endDialog(props)
    check(mode .. " / debugEnabled", prefs.debugEnabled, enabled)
    if toFile ~= nil then check(mode .. " / debugToFile", prefs.debugToFile, toFile) end
    check(mode .. " / logger after close", state, target)
end

-- "extra information for failed uploads": the box is remembered
for _, ticked in ipairs({ true, false }) do
    _G.prefs = { debugEnabled = true, debugToFile = true }
    local props = {}
    PluginInfoDialogSections.startDialog(props)
    props.debugFailedUpload = ticked
    PluginInfoDialogSections.endDialog(props)
    check("failed upload box " .. tostring(ticked) .. " / stored", prefs.debugFailedUpload, ticked)
    local reopened = {}
    PluginInfoDialogSections.startDialog(reopened)
    check("failed upload box " .. tostring(ticked) .. " / shown again", reopened.debugFailedUpload, ticked)
end

if failures > 0 then os.exit(1) end
print("test_log_mode: OK")
