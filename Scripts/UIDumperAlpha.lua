--// GUI Dumper v3 — RenCore UNC-S v1
--// Select any GUI by path, generate a standalone LocalScript that rebuilds it (complete nested capture).

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("UIDumper")
Ren.UI.Warmup()
local GuiSerializer = Ren.Import("Universal/GuiSerializer")
local RenLib = Ren.UI.Start(Session)

local PAGE_LENGTH = 16384
local DEFAULT_PATH = 'game:GetService("StarterGui").Shop'
local State = {Selected = nil, Code = "", Pages = {}, Page = 1, Count = 0}

local function copy(text)
    local clipboard = setclipboard or toclipboard or writeclipboard or (syn and syn.write_clipboard)
    return clipboard ~= nil and (pcall(clipboard, text))
end

local Window = RenLib:CreateWindow({Name = "GUI Dumper", Subtitle = "GUI -> LocalScript"})
local Tab = Window:CreateTab({Name = "Dumper", Icon = "Edit"})
local Source = Tab:CreateSection({Name = "Source", Side = "Left"})
local Output = Tab:CreateSection({Name = "Output", Side = "Right"})

local Status = Source:CreateParagraph({Title = "Status", Content = "Ready"})
local function status(text) Status:SetContent(text) end

local PageLabel = Output:CreateLabel("No code generated yet")
local Preview = Output:CreateInput({Name = "Generated Code", MultiLine = true, Height = 260, Placeholder = "Generate code to see it here"})
local function showPage()
    PageLabel:SetText(("Page %d/%d"):format(State.Page, math.max(#State.Pages, 1)))
    pcall(Preview.Set, Preview, State.Pages[State.Page] or "", true)
end

local PathInput = Source:CreateInput({Name = "GUI Path", Default = DEFAULT_PATH, Placeholder = DEFAULT_PATH, Flag = "UIDumperPath", Callback = function() end})

Source:CreateButton({Name = "Select GUI", Callback = function()
    local path = tostring(PathInput:Get() or "")
    if path == "" then status("Please enter a GUI path!") return end
    local object = GuiSerializer.Resolve(path)
    if object and (object:IsA("GuiObject") or object:IsA("LayerCollector")) then
        State.Selected = object
        status(("Selected: %s (%d total elements found)"):format(object.Name, #object:GetDescendants() + 1))
    else
        status("Invalid GUI path or object not found!")
    end
end})

Source:CreateButton({Name = "Generate Code", Callback = function()
    if not State.Selected then status("Please select a GUI first!") return end
    status("Generating code...")
    local ok, code, count = pcall(GuiSerializer.Serialize, State.Selected)
    if not ok then status("Error: " .. tostring(code)) return end
    State.Code, State.Count, State.Page = code, count, 1
    State.Pages = GuiSerializer.Split(code, PAGE_LENGTH)
    status(("Code generated! %d elements, %d chars, %d page(s)"):format(count, #code, #State.Pages))
    showPage()
end})

Source:CreateButton({Name = "Clear", Callback = function()
    State.Selected, State.Code, State.Pages, State.Page, State.Count = nil, "", {}, 1, 0
    pcall(PathInput.Set, PathInput, DEFAULT_PATH)
    PageLabel:SetText("No code generated yet")
    pcall(Preview.Set, Preview, "", true)
    status("Cleared - Ready for action!")
end})

Output:CreateButton({Name = "< Previous Page", Callback = function()
    if State.Page > 1 then State.Page -= 1 showPage() end
end})
Output:CreateButton({Name = "Next Page >", Callback = function()
    if State.Page < #State.Pages then State.Page += 1 showPage() end
end})
Output:CreateButton({Name = "Copy Current Page", Callback = function()
    local page = State.Pages[State.Page]
    if not page then status("No code to copy!") return end
    status(copy(page) and ("Page " .. State.Page .. " copied!") or "Clipboard not available. Use console or file instead.")
end})
Output:CreateButton({Name = "Copy All Code", Callback = function()
    if State.Code == "" then status("No code to copy!") return end
    status(copy(State.Code) and ("All code copied! " .. State.Count .. " elements") or "Clipboard not available. Use console or file instead.")
end})
Output:CreateButton({Name = "Save To File", Callback = function()
    if State.Code == "" then status("No code to save!") return end
    local name = (State.Selected and State.Selected.Name or "Gui"):gsub("[^%w_%-]", "_")
    local path = "RenCore/UIDumper/" .. name .. ".lua"
    status(Ren.FS.Write(path, State.Code) and ("Saved to workspace/" .. path) or "File writing is not available.")
end})
Output:CreateButton({Name = "Print Full Code to Console", Callback = function()
    if State.Code == "" then status("No code to print!") return end
    local bar = string.rep("=", 60)
    print(("\n%s\nGUI CODE — %d elements, ready for a LocalScript\n%s"):format(bar, State.Count, bar))
    for _, page in ipairs(State.Pages) do print(page) end
    print(bar .. "\nEND - Copy from console to LocalScript\n" .. bar .. "\n")
    status("Code printed to console! F9 to view")
end})

status("GUI Dumper loaded! Generates clean LocalScript code.")
