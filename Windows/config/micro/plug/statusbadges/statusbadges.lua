local micro = import("micro")
local shell = import("micro/shell")

local cachedBranch = ""

local function refreshBranch()
    local out, err = shell.ExecCommand("git", "rev-parse", "--abbrev-ref", "HEAD")
    if err == nil and out ~= nil and out ~= "" then
        local branch = out:gsub("%s+", "")
        cachedBranch = branch ~= "" and ("  " .. branch .. " ") or ""
    else
        cachedBranch = ""
    end
end

function onBufferOpen(buf)
    refreshBranch()
end

function onSave(bp)
    refreshBranch()
end

function modeBadge(b)
    local ib = micro.InfoBar()
    if ib ~= nil and ib.HasPrompt then
        if ib.PromptType == "Find" then
            return "  SEARCH "
        end
        return " ⌘ COMMAND "
    end
    return "  TYPE "
end

function gitBranch(b)
    return cachedBranch
end

function init()
    refreshBranch()
    micro.SetStatusInfoFn("statusbadges.modeBadge")
    micro.SetStatusInfoFn("statusbadges.gitBranch")
end