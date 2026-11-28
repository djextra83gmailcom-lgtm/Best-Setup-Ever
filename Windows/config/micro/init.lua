local micro = import("micro")
local shell = import("micro/shell")

local currentMode = "INSERT"

function onPrompt(bp)
    currentMode = "COMMAND"
    return true
end

function onFind(bp)
    currentMode = "SEARCH"
    return true
end

function onRune(bp, r)
    currentMode = "INSERT"
    return true
end

function onAnyEvent()
    local pane = micro.CurPane()
    if pane ~= nil and pane:Name() == "InfoBar" then
        if currentMode ~= "SEARCH" then
            currentMode = "COMMAND"
        end
    else
        currentMode = "INSERT"
    end
end

function modeBadge(b)
    if currentMode == "COMMAND" then
        return "  COMMAND "
    elseif currentMode == "SEARCH" then
        return "  SEARCH "
    end
    return "  INSERT "
end

function gitBranch(b)
    local out, err = shell.ExecCommand("git", "rev-parse", "--abbrev-ref", "HEAD")
    if err == nil and out ~= "" then
        return "  " .. out:gsub("%s+", "") .. " "
    end
    return ""
end

function init()
    micro.SetStatusInfoFn("init.modeBadge")
    micro.SetStatusInfoFn("init.gitBranch")
end