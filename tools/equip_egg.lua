local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local hum = char:WaitForChild("Humanoid")

local equippedTools = {}

-- 1. Standard Tool Equipping from Backpack
for _, item in ipairs(LocalPlayer.Backpack:GetChildren()) do
    if item:IsA("Tool") then
        local ok, err = pcall(function() hum:EquipTool(item) end)
        if ok then
            table.insert(equippedTools, item.Name)
        end
    end
end

-- 2. Game-Specific Network Remotes in Steal An Egg
local networkEventsCalled = {}
if ReplicatedStorage:FindFirstChild("Network") then
    local net = ReplicatedStorage.Network
    
    -- Check for EquipBest remote
    for _, r in ipairs(net:GetChildren()) do
        local n = r.Name:lower()
        if n:find("equipbest") or n:find("equip_best") then
            if r:IsA("RemoteEvent") then
                pcall(function() r:FireServer() end)
                table.insert(networkEventsCalled, r.Name .. " (Fired)")
            elseif r:IsA("RemoteFunction") then
                pcall(function() r:InvokeServer() end)
                table.insert(networkEventsCalled, r.Name .. " (Invoked)")
            end
        end
    end
end

return {
    status = "Equip executed",
    equippedTools = equippedTools,
    remotesCalled = networkEventsCalled
}
