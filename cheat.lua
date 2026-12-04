-- language: Luau, target: Roblox Player (Windows 10), executor: Delta/Wave/Xeno
-- *roda dentro do executor; o executor já bypassa o Hyperion. não injeta DLL manualmente.*

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- ============ CONFIG ============
local Config = {
    ESP = {
        Enabled = true,
        BoxColor = Color3.fromRGB(255, 60, 60),
        NameColor = Color3.fromRGB(255, 255, 255),
        HealthColor = Color3.fromRGB(0, 255, 120),
        MaxDistance = 500,
    },
    Aimbot = {
        Enabled = true,
        Key = Enum.UserInputType.MouseButton2, -- botão direito
        FOV = 120,
        Smoothness = 0.15, -- 0 = instantâneo, 1 = lento
        TargetPart = "Head",
        VisibleCheck = true,
    }
}

-- ============ ESP ============
local esp_cache = {}

local function create_esp(player)
    if player == LocalPlayer then return end
    if esp_cache[player] then return end

    local char = player.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local head = char:FindFirstChild("Head")
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not head or not humanoid then return end

    local box = Drawing.new("Square")
    box.Thickness = 1
    box.Color = Config.ESP.BoxColor
    box.Filled = false
    box.Visible = false

    local name_tag = Drawing.new("Text")
    name_tag.Size = 14
    name_tag.Center = true
    name_tag.Outline = true
    name_tag.Color = Config.ESP.NameColor
    name_tag.Visible = false

    local health_bar = Drawing.new("Square")
    health_bar.Thickness = 1
    health_bar.Filled = true
    health_bar.Color = Config.ESP.HealthColor
    health_bar.Visible = false

    esp_cache[player] = {box = box, name = name_tag, health = health_bar, char = char}
end

local function remove_esp(player)
    local data = esp_cache[player]
    if not data then return end
    data.box:Remove()
    data.name:Remove()
    data.health:Remove()
    esp_cache[player] = nil
end

local function update_esp()
    if not Config.ESP.Enabled then
        for player, _ in pairs(esp_cache) do remove_esp(player) end
        return
    end

    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            create_esp(player)
            local data = esp_cache[player]
            if not data then continue end

            local char = data.char
            local hrp = char:FindFirstChild("HumanoidRootPart")
            local head = char:FindFirstChild("Head")
            local humanoid = char:FindFirstChildOfClass("Humanoid")

            if hrp and head and humanoid and humanoid.Health > 0 then
                local distance = (Camera.CFrame.Position - hrp.Position).Magnitude
                if distance > Config.ESP.MaxDistance then
                    data.box.Visible = false
                    data.name.Visible = false
                    data.health.Visible = false
                else
                    local head_screen, head_on = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))
                    local root_screen, root_on = Camera:WorldToViewportPoint(hrp.Position - Vector3.new(0, 2.5, 0))

                    if head_on and root_on then
                        local height = math.abs(root_screen.Y - head_screen.Y)
                        local width = height * 0.55

                        data.box.Size = Vector2.new(width, height)
                        data.box.Position = Vector2.new(head_screen.X - width / 2, head_screen.Y)
                        data.box.Visible = true

                        data.name.Text = string.format("%s [%dm]", player.Name, math.floor(distance))
                        data.name.Position = Vector2.new(head_screen.X, head_screen.Y - 20)
                        data.name.Visible = true

                        local hp_ratio = humanoid.Health / humanoid.MaxHealth
                        data.health.Size = Vector2.new(2, height * hp_ratio)
                        data.health.Position = Vector2.new(head_screen.X - width / 2 - 5, head_screen.Y + height * (1 - hp_ratio))
                        data.health.Visible = true
                    else
                        data.box.Visible = false
                        data.name.Visible = false
                        data.health.Visible = false
                    end
                end
            else
                data.box.Visible = false
                data.name.Visible = false
                data.health.Visible = false
            end
        end
    end
end

-- ============ AIMBOT ============
local aim_held = false

local function get_closest_target()
    local closest = nil
    local shortest = Config.Aimbot.FOV
    local mouse_pos = UserInputService:GetMouseLocation()

    for _, player in pairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        local char = player.Character
        if not char then continue end
        local part = char:FindFirstChild(Config.Aimbot.TargetPart)
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if not part or not humanoid or humanoid.Health <= 0 then continue end

        local screen_pos, on_screen = Camera:WorldToViewportPoint(part.Position)
        if not on_screen then continue end

        local dist = (Vector2.new(screen_pos.X, screen_pos.Y) - mouse_pos).Magnitude
        if dist < shortest then
            -- visible check: raycast do camera até o target
            if Config.Aimbot.VisibleCheck then
                local ray_params = RaycastParams.new()
                ray_params.FilterDescendantsInstances = {LocalPlayer.Character, char}
                ray_params.FilterType = Enum.RaycastFilterType.Exclude
                local origin = Camera.CFrame.Position
                local direction = (part.Position - origin).Unit * (part.Position - origin).Magnitude
                local hit = workspace:Raycast(origin, direction, ray_params)
                if hit then continue end -- parede entre você e o alvo
            end
            shortest = dist
            closest = part
        end
    end
    return closest
end

local function do_aim()
    if not Config.Aimbot.Enabled or not aim_held then return end
    local target = get_closest_target()
    if not target then return end

    local target_cf = CFrame.new(Camera.CFrame.Position, target.Position)
    Camera.CFrame = Camera.CFrame:Lerp(target_cf, Config.Aimbot.Smoothness)
end

-- ============ INPUT ============
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.UserInputType == Config.Aimbot.Key then
        aim_held = true
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Config.Aimbot.Key then
        aim_held = false
    end
end)

-- ============ LOOPS ============
RunService.RenderStepped:Connect(function()
    pcall(update_esp)
end)

RunService.RenderStepped:Connect(function()
    pcall(do_aim)
end)

-- cleanup ao sair
Players.PlayerRemoving:Connect(function(player)
    remove_esp(player)
end)

print("[Lunar] ESP + Aimbot carregado. RMB = aimbot.")
