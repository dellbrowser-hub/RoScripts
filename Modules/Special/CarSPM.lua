--[[
    Special/CarSPM  — UNC-S v1 (game adapter, library module)
    Midnight Chasers NPC traffic control.
        Game.SetNPCVehiclesRemoved(true)   deletes workspace.NPCVehicles.Vehicles (traffic disappears)
        Game.SetNPCVehiclesRemoved(false)  recreates the empty folder structure (rejoin to restore traffic)
]]
local Ren = ...

local Game = {Name = "CarSPM", Version = "1.0.0", Api = 1}

function Game.SetNPCVehiclesRemoved(removed)
    local npcVehicles = workspace:FindFirstChild("NPCVehicles")
    local vehicles = npcVehicles and npcVehicles:FindFirstChild("Vehicles")
    if removed then
        if vehicles then vehicles:Destroy() end
        return
    end
    if not npcVehicles then
        npcVehicles = Ren.Instance("Folder", {Name = "NPCVehicles"}, workspace)
    end
    if not vehicles then
        Ren.Instance("Folder", {Name = "Vehicles"}, npcVehicles)
    end
end

return Game
