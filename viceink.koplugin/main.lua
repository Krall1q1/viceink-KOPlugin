-- Vice Ink: Oceanic 3D (v2.0) - KOReader Plugin Entry Point
-- Copy the entire "viceink.koplugin" folder into: /mnt/us/koreader/plugins/

local WidgetContainer = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local ViceInkPlugin = WidgetContainer:extend{
    name = "viceink",
    is_doc_only = false,
}

function ViceInkPlugin:init()
    if self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end
end

function ViceInkPlugin:addToMainMenu(menu_items)
    menu_items.viceink = {
        text = _("Vice Ink: Oceanic 3D"),
        sorting_hint = "more_tools",
        callback = function()
            self:launchGame()
        end,
    }
end

function ViceInkPlugin:launchGame()
    local ViceInkGame = require("viceink_game")
    local game = ViceInkGame:new{}
    UIManager:show(game)
end

return ViceInkPlugin
