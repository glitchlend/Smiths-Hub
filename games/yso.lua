-- SMITH'S HUB V16.0  |  CHRISTMAS 2026
-- github.com/glitchlend/Smiths-Hub
-- YSO, based on V15.4 (974fc9b). Original A-Chassis logic and logo loader.
-- Movement: sliders and decimal entry from 0.1x to 20.0x
-- Auto Farm: Vehicle ESP, Auto Deliver and Auto Claim Rewards

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("RunService")
local TS = game:GetService("TweenService")
local WS = game:GetService("Workspace")
local CP = game:GetService("ContentProvider")

local Player = Players.LocalPlayer
local PG = Player:WaitForChild("PlayerGui")
local ENV = (getgenv and getgenv()) or _G

for _, name in ipairs({
    "SmithHubV16Unload",
    "SmithHubV154Unload",
    "SmithHubV153Unload",
    "SmithHubV152Unload",
    "SmithHubV15Unload",
    "SmithHubV14Unload",
    "SmithHubV13Unload",
    "SmithBoostV3Cleanup",
    "SmithBoostV2Cleanup",
    "SmithBoostCleanup",
    "YSOBoostCleanup"
}) do
    if type(ENV[name]) == "function" then
        pcall(ENV[name])
    end
end

local LOGO_URL =
    "https://raw.githubusercontent.com/glitchlend/Smiths-Hub/main/assets/logo.png"

local LOGO_FILE = "SmithsHub_YSO_Logo.png"

local C = {
    Acceleration = 1,
    GearSpeed = 1,

    ESP = false,
    AutoDeliver = false,
    AutoClaimRewards = false,
    PickupDelay = 2,
    HoldSeconds = 2,
    SeatDelay = 0.5,
    DropoffDelay = 2
}

local alive = true
local connections = {}
local session = nil
local vehicleLoad = nil

-- Christmas colours
local BG = Color3.fromRGB(11,31,31)
local PANEL = Color3.fromRGB(33,69,63)
local DARK = Color3.fromRGB(17,47,44)
local WHITE = Color3.fromRGB(255,249,234)
local GREY = Color3.fromRGB(187,213,200)
local GOLD = Color3.fromRGB(255,207,115)
local MINT = Color3.fromRGB(116,239,177)
local RED = Color3.fromRGB(172,39,62)
local RUBY = Color3.fromRGB(255,103,112)
local OFF = Color3.fromRGB(45,79,74)

local function connect(signal,callback)
    local c = signal:Connect(callback)
    table.insert(connections,c)
    return c
end

local function make(class,parent,props)
    local obj = Instance.new(class)
    for k,v in pairs(props or {}) do
        obj[k] = v
    end
    obj.Parent = parent
    return obj
end

local function corner(obj,r)
    make("UICorner",obj,{
        CornerRadius=UDim.new(0,r)
    })
end

local function tween(obj,duration,props,style)
    local info = TweenInfo.new(
        duration,
        style or Enum.EasingStyle.Quart,
        Enum.EasingDirection.Out
    )
    local t = TS:Create(obj,info,props)
    t:Play()
    return t
end

local function getHumanoid()
    local char = Player.Character
    return char and
        char:FindFirstChildOfClass("Humanoid")
end

-- =========================================
-- VEHICLE BOOST
-- =========================================

local POWER_FIELDS = {
    "PeakTorque",
    "IdleTorque",
    "RedlineTorque",
    "VVLTorque",
    "E_Torque",
    "E_RedlineTorque",
    "T_Efficiency",
    "S_Efficiency",
    "Horsepower",
    "Torque",
    "HPLimit"
}

local function restoreVehicle()
    -- Invalidates any outstanding require before restoring the active session.
    vehicleLoad = nil
    local s = session
    session = nil
    if not s then return end
    local function restore(fn)
        local ok, err = pcall(fn)
        if not ok then warn("[Smith's Hub] Vehicle restore:", err) end
    end
    for field, value in pairs(s.power) do
        restore(function() s.tune[field] = value end)
    end
    for i, ratio in ipairs(s.ratios) do
        restore(function() s.tune.Ratios[i] = ratio end)
    end
    restore(function() s.tune.SpeedLimit = s.speedLimit end)
end

local function findVehicle()
    local hum = getHumanoid()
    local seat = hum and hum.SeatPart

    if not seat or seat.Name ~= "DriveSeat" then
        return nil
    end

    local node = seat.Parent

    while node and node ~= WS do
        local module = node:FindFirstChild("A-Chassis Tune")
        if module and module:IsA("ModuleScript") then
            return node,seat,module
        end
        node = node.Parent
    end

    return nil
end

local function chassisValues(car)
    local fallback

    for _,obj in ipairs(PG:GetDescendants()) do
        if obj.Name == "Values"
            and obj:FindFirstChild("Gear")
            and obj:FindFirstChild("RPM") then

            local interface = obj.Parent

            if interface
                and interface.Name == "A-Chassis Interface" then

                local ref = interface:FindFirstChild("Car")

                if ref and ref:IsA("ObjectValue") then
                    if ref.Value == car then
                        return obj
                    end
                else
                    fallback = obj
                end
            end
        end
    end

    return fallback
end

local function loadVehicle(car, seat, module)
    if not alive or session or vehicleLoad then return end
    if not chassisValues(car) then return end
    local job = {car=car, seat=seat, module=module}
    vehicleLoad = job

    task.spawn(function()
        local ok, tune = pcall(require, module)
        -- require may yield: never revive an unloaded or superseded session.
        if not alive or vehicleLoad ~= job then return end
        local currentCar, currentSeat, currentModule = findVehicle()
        if currentCar ~= car or currentSeat ~= seat or currentModule ~= module then
            vehicleLoad = nil
            return
        end
        local values = chassisValues(car)
        if not ok or type(tune) ~= "table" or type(tune.Ratios) ~= "table"
            or not values or not values.Parent then
            vehicleLoad = nil
            return
        end

        local neutralIndex
        local ratios, power = {}, {}
        for i, ratio in ipairs(tune.Ratios) do
            if type(ratio) ~= "number" or ratio ~= ratio
                or math.abs(ratio) == math.huge then
                vehicleLoad = nil
                return
            end
            ratios[i] = ratio
            if not neutralIndex and math.abs(ratio) < 0.00001 then
                neutralIndex = i
            end
        end
        for _, field in ipairs(POWER_FIELDS) do
            local value = tune[field]
            if type(value) == "number" and value == value
                and math.abs(value) < math.huge then power[field] = value end
        end
        if not neutralIndex or next(power) == nil then
            vehicleLoad = nil
            return
        end
        session = {
            car=car, seat=seat, module=module, values=values, tune=tune,
            ratios=ratios, power=power, speedLimit=tune.SpeedLimit,
            firstGearIndex=neutralIndex+1, currentPower=1,
        }
        vehicleLoad = nil
    end)
end

local function updateVehicle(s,dt)
    local gearObj = s.values:FindFirstChild("Gear")
    if not gearObj then return end

    local throttleObj =
        s.values:FindFirstChild("InputThrottle")
        or s.values:FindFirstChild("Throttle")

    local brakeObj =
        s.values:FindFirstChild("InputBrake")
        or s.values:FindFirstChild("Brake")

    local throttle = throttleObj and throttleObj.Value or 0
    local brake = brakeObj and brakeObj.Value or 0

    local accelerating =
        gearObj.Value > 0
        and throttle > 0.05
        and brake < 0.1

    local desired =
        accelerating and C.Acceleration or 1

    local response = math.clamp(dt*8,0,1)

    s.currentPower = s.currentPower
        + (desired-s.currentPower)*response

    for field,original in pairs(s.power) do
        if field == "HPLimit" and original <= 0 then
            s.tune[field] = original
        else
            s.tune[field] =
                original*s.currentPower
        end
    end

    -- All forward gears scale equally
    for i=s.firstGearIndex,#s.ratios do
        local original = s.ratios[i]

        if type(original) == "number" then
            s.tune.Ratios[i] =
                original/C.GearSpeed
        end
    end

    if type(s.speedLimit) == "number" then
        s.tune.SpeedLimit =
            s.speedLimit > 0
            and s.speedLimit*C.GearSpeed
            or s.speedLimit
    end
end

-- =========================================
-- GUI CREATION
-- =========================================

local guiParent = PG

if type(gethui) == "function" then
    local ok,result = pcall(gethui)
    if ok and typeof(result) == "Instance" then guiParent = result end
end

local gui = make("ScreenGui",guiParent,{
    Name="SmithsHubV16",
    ResetOnSpawn=false,
    IgnoreGuiInset=true,
    DisplayOrder=9000,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling
})

local window = make("Frame",gui,{
    Size=UDim2.fromOffset(660,350),
    Position=UDim2.new(0.5,-330,0.32,0),
    BackgroundColor3=BG,
    BorderSizePixel=0,
    Active=true,
    Visible=false
})
corner(window,12)

local border = make("UIStroke",window,{
    Color=GOLD,
    Thickness=2
})

local windowScale = make("UIScale",window,{
    Scale=0.92
})

local header = make("Frame",window,{
    Size=UDim2.new(1,0,0,48),
    BackgroundTransparency=1,
    Active=true
})

local headerLogo = make("ImageLabel",header,{
    Position=UDim2.fromOffset(12,7),
    Size=UDim2.fromOffset(34,34),
    BackgroundTransparency=1,
    Image="",
    ScaleType=Enum.ScaleType.Fit,
    ZIndex=3
})

local headerFallback = make("TextLabel",header,{
    Position=UDim2.fromOffset(12,7),
    Size=UDim2.fromOffset(34,34),
    BackgroundColor3=PANEL,
    Text="S",
    TextColor3=WHITE,
    Font=Enum.Font.GothamBlack,
    TextSize=23,
    ZIndex=2
})
corner(headerFallback,7)

make("TextLabel",header,{
    Text="SMITH'S HUB  |  V16.0",
    Position=UDim2.fromOffset(56,2),
    Size=UDim2.fromOffset(300,44),
    BackgroundTransparency=1,
    TextColor3=WHITE,
    Font=Enum.Font.GothamBold,
    TextSize=17,
    TextXAlignment=Enum.TextXAlignment.Left
})

-- Christmas lights on the existing title bar.
do
    local colours = {RUBY,GOLD,MINT,WHITE,MINT,GOLD,RUBY}
    for index,colour in ipairs(colours) do
        local x = 262+(index-1)*19
        local y = 12-(index-4)^2
        local wire=make("Frame",header,{
            Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(20,2),
            BorderSizePixel=0,BackgroundColor3=PANEL,Rotation=(4-index)*5
        })
        corner(wire,1)
        local bulb=make("Frame",header,{
            Position=UDim2.fromOffset(x+7,y+2),Size=UDim2.fromOffset(7,10),
            BorderSizePixel=0,BackgroundColor3=colour
        })
        corner(bulb,4)
    end
    make("TextLabel",header,{
        Text="CHRISTMAS 2026",
        Position=UDim2.fromOffset(404,2),
        Size=UDim2.fromOffset(157,44),
        BackgroundTransparency=1,
        TextColor3=GOLD,
        Font=Enum.Font.GothamBold,
        TextSize=13,
        TextXAlignment=Enum.TextXAlignment.Right
    })
end

local function headerButton(text,x,color)
    local button = make("TextButton",header,{
        Text=text,
        Position=UDim2.new(1,x,0,9),
        Size=UDim2.fromOffset(30,28),
        BackgroundColor3=color,
        TextColor3=WHITE,
        Font=Enum.Font.GothamBold,
        TextSize=20,
        BorderSizePixel=0
    })
    corner(button,6)
    return button
end

local minimize = headerButton("−",-80,PANEL)
local close = headerButton(
    "×",-43,Color3.fromRGB(150,44,48)
)

local mini = make("TextButton",gui,{
    Text="S",
    Size=UDim2.fromOffset(52,52),
    Position=window.Position,
    BackgroundColor3=BG,
    BorderSizePixel=0,
    TextColor3=WHITE,
    Font=Enum.Font.GothamBlack,
    TextSize=26,
    Active=true,
    Visible=false
})
corner(mini,11)

local miniLogo = make("ImageLabel",mini,{
    Size=UDim2.new(1,-8,1,-8),
    Position=UDim2.fromOffset(4,4),
    BackgroundTransparency=1,
    Image="",
    ScaleType=Enum.ScaleType.Fit
})

local miniBorder = make("UIStroke",mini,{
    Color=GOLD,
    Thickness=2
})

-- =========================================
-- 3 SECOND WELCOME ANIMATION
-- =========================================

local splash = make("Frame",gui,{
    Name="WelcomeOverlay",
    Size=UDim2.fromScale(1,1),
    Position=UDim2.fromScale(0,0),
    BackgroundColor3=Color3.fromRGB(5,19,20),
    BackgroundTransparency=0.25,
    BorderSizePixel=0,
    ZIndex=20
})

local splashCard = make("Frame",splash,{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.fromOffset(76,76),
    BackgroundColor3=BG,
    BorderSizePixel=0,
    ClipsDescendants=true,
    ZIndex=21
})
corner(splashCard,18)

local splashBorder = make("UIStroke",splashCard,{
    Color=GOLD,
    Thickness=2.5
})

local splashLogo = make("ImageLabel",splashCard,{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.fromOffset(52,52),
    Image="",
    BackgroundTransparency=1,
    ScaleType=Enum.ScaleType.Fit,
    ZIndex=24
})

local splashFallback = make("TextLabel",splashCard,{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.fromOffset(52,52),
    BackgroundColor3=PANEL,
    Text="S",
    TextColor3=WHITE,
    Font=Enum.Font.GothamBlack,
    TextSize=34,
    ZIndex=23
})
corner(splashFallback,12)

local welcomeTitle = make("TextLabel",splashCard,{
    Text="WELCOME TO SMITH'S HUB",
    Position=UDim2.fromOffset(115,39),
    Size=UDim2.fromOffset(380,42),
    BackgroundTransparency=1,
    TextTransparency=1,
    TextColor3=WHITE,
    Font=Enum.Font.GothamBold,
    TextSize=21,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=23
})

local welcomeSubtitle = make("TextLabel",splashCard,{
    Text="Christmas 2026  •  Movement  •  Auto Farm",
    Position=UDim2.fromOffset(116,88),
    Size=UDim2.fromOffset(370,25),
    BackgroundTransparency=1,
    TextTransparency=1,
    TextColor3=GREY,
    Font=Enum.Font.GothamMedium,
    TextSize=13,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=23
})

local loadingText = make("TextLabel",splashCard,{
    Text="LOADING SMITH'S HUB...",
    Position=UDim2.fromOffset(116,122),
    Size=UDim2.fromOffset(370,20),
    BackgroundTransparency=1,
    TextTransparency=1,
    TextColor3=GOLD,
    Font=Enum.Font.Gotham,
    TextSize=11,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=23
})

local progressTrack = make("Frame",splashCard,{
    Position=UDim2.fromOffset(116,151),
    Size=UDim2.fromOffset(365,5),
    BackgroundColor3=PANEL,
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ZIndex=23
})
corner(progressTrack,4)

local progressFill = make("Frame",progressTrack,{
    Size=UDim2.fromScale(0,1),
    BackgroundColor3=GOLD,
    BorderSizePixel=0,
    ZIndex=24
})
corner(progressFill,4)

-- Keep the registered PNG available for later minimising and reopening.
local function loadLogo()
    task.spawn(function()
        local ok, err = pcall(function()
            local assetLoader = type(getcustomasset) == "function"
                and getcustomasset or getsynasset
            if type(writefile) ~= "function" or type(assetLoader) ~= "function" then
                error("Executor lacks writefile/getcustomasset support.")
            end
            local bytes = game:HttpGet(LOGO_URL)
            if not alive then return end
            if type(bytes) ~= "string" or bytes:sub(1,8) ~= "\137PNG\r\n\26\n" then
                error("assets/logo.png did not return a valid PNG.")
            end
            writefile(LOGO_FILE, bytes)
            local asset = assetLoader(LOGO_FILE)
            if type(asset) ~= "string" or asset == "" then error("Invalid logo asset.") end
            if not alive then return end
            headerLogo.Image = asset
            miniLogo.Image = asset
            if splashLogo.Parent then splashLogo.Image = asset end
            local fetched = false
            CP:PreloadAsync({asset}, function(_, result)
                if result == Enum.AssetFetchStatus.Success then fetched = true end
            end)
            if not alive then return end
            if not fetched and not headerLogo.IsLoaded and not miniLogo.IsLoaded then
                error("The logo could not be displayed.")
            end
            headerFallback.Visible = false
            if splashFallback.Parent then splashFallback.Visible = false end
            mini.Text = ""
        end)
        if not ok and alive then
            headerFallback.Visible = true
            if splashFallback.Parent then splashFallback.Visible = true end
            mini.Text = "S"
            warn("[Smith's Hub] Logo unavailable:", err)
        end
    end)
end
loadLogo()

-- Stage 1: logo stays centered for 0.5s
task.delay(0.5,function()
    if not alive or not splashCard.Parent then return end

    -- Stage 2: panel expands outward from logo
    tween(splashCard,0.68,{
        Size=UDim2.fromOffset(520,180)
    })

    tween(splashLogo,0.68,{
        Position=UDim2.new(0,63,0.5,0)
    })

    tween(splashFallback,0.68,{
        Position=UDim2.new(0,63,0.5,0)
    })
end)

task.delay(1.15,function()
    if not alive or not splashCard.Parent then return end

    -- Stage 3: reveal welcome message
    tween(welcomeTitle,0.35,{
        TextTransparency=0
    })

    tween(welcomeSubtitle,0.45,{
        TextTransparency=0
    })

    tween(loadingText,0.45,{
        TextTransparency=0
    })

    tween(progressTrack,0.3,{
        BackgroundTransparency=0
    })

    tween(progressFill,1.35,{
        Size=UDim2.fromScale(1,1)
    },Enum.EasingStyle.Sine)
end)

task.delay(2.65,function()
    if not alive or not splashCard.Parent then return end

    -- Fade the intro out
    tween(splash,0.32,{
        BackgroundTransparency=1
    })

    tween(splashCard,0.32,{
        BackgroundTransparency=1
    })

    tween(splashBorder,0.32,{
        Transparency=1
    })

    for _,label in ipairs({
        welcomeTitle,
        welcomeSubtitle,
        loadingText
    }) do
        tween(label,0.25,{
            TextTransparency=1
        })
    end

    tween(splashLogo,0.25,{
        ImageTransparency=1
    })

    tween(splashFallback,0.25,{
        TextTransparency=1,
        BackgroundTransparency=1
    })

    tween(progressTrack,0.25,{
        BackgroundTransparency=1
    })

    tween(progressFill,0.25,{
        BackgroundTransparency=1
    })
end)

task.delay(3,function()
    if not alive then return end

    if splash.Parent then
        splash:Destroy()
    end

    window.Visible=true

    tween(windowScale,0.38,{
        Scale=1
    },Enum.EasingStyle.Back)
end)

-- =========================================
-- DRAGGING
-- =========================================

local function draggable(handle,target)
    local dragging=false
    local moved=false
    local activeInput
    local startMouse
    local startPos

    connect(handle.InputBegan,function(input)
        if input.UserInputType ==
            Enum.UserInputType.MouseButton1
            or input.UserInputType ==
            Enum.UserInputType.Touch then

            dragging=true
            moved=false
            activeInput=input
            startMouse=input.Position
            startPos=target.Position
        end
    end)

    connect(UIS.InputChanged,function(input)
        if not dragging then return end

        if input==activeInput
            or (activeInput
                and activeInput.UserInputType ==
                    Enum.UserInputType.MouseButton1
                and input.UserInputType ==
                    Enum.UserInputType.MouseMovement) then

            local delta=input.Position-startMouse
            if delta.Magnitude>8 then moved=true end

            target.Position=UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset+delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset+delta.Y
            )
        end
    end)

    connect(UIS.InputEnded,function(input)
        if input==activeInput
            or (activeInput
                and activeInput.UserInputType ==
                    Enum.UserInputType.MouseButton1
                and input.UserInputType ==
                    Enum.UserInputType.MouseButton1) then

            dragging=false
            activeInput=nil
        end
    end)

    return function()
        return moved
    end
end

draggable(header,window)
local miniMoved=draggable(mini,mini)

-- =========================================
-- TABS
-- =========================================

local nav=make("Frame",window,{
    Position=UDim2.fromOffset(16,55),
    Size=UDim2.new(1,-32,0,39),
    BackgroundColor3=DARK,
    BorderSizePixel=0
})
corner(nav,8)

local function tabButton(text,x)
    local btn=make("TextButton",nav,{
        Text=text,
        Position=UDim2.new(x,3,0,3),
        Size=UDim2.new(0.5,-6,1,-6),
        BackgroundColor3=PANEL,
        BorderSizePixel=0,
        TextColor3=WHITE,
        Font=Enum.Font.GothamBold,
        TextSize=13
    })
    corner(btn,7)
    return btn
end

local movementTab=tabButton("MOVEMENT",0)
local farmTab=tabButton("AUTO FARM",0.5)

local movementPage=make("Frame",window,{
    Position=UDim2.fromOffset(16,105),
    Size=UDim2.new(1,-32,1,-120),
    BackgroundTransparency=1
})

local farmPage=make("Frame",window,{
    Position=UDim2.fromOffset(16,105),
    Size=UDim2.new(1,-32,1,-120),
    BackgroundTransparency=1,
    Visible=false
})

local function setTab(movement)
    movementPage.Visible=movement
    farmPage.Visible=not movement

    movementTab.BackgroundColor3=
        movement and RED or PANEL

    farmTab.BackgroundColor3=
        movement and PANEL or RED
end

connect(movementTab.MouseButton1Click,function()
    setTab(true)
end)

connect(farmTab.MouseButton1Click,function()
    setTab(false)
end)

setTab(true)

-- =========================================
-- MOVEMENT: SLIDERS AND DECIMAL INPUTS
-- =========================================

local function slider(parent,x,y,width,title,callback)
    make("TextLabel",parent,{
        Text=title,
        Position=UDim2.fromOffset(x,y),
        Size=UDim2.fromOffset(width-85,22),
        BackgroundTransparency=1,
        TextColor3=WHITE,
        Font=Enum.Font.GothamBold,
        TextSize=14,
        TextXAlignment=Enum.TextXAlignment.Left
    })

    local valueLabel=make("TextLabel",parent,{
        Text="1.0x",
        Position=UDim2.fromOffset(x+width-85,y),
        Size=UDim2.fromOffset(85,22),
        BackgroundTransparency=1,
        TextColor3=GOLD,
        Font=Enum.Font.GothamBold,
        TextSize=14,
        TextXAlignment=Enum.TextXAlignment.Right
    })

    local track=make("Frame",parent,{
        Position=UDim2.fromOffset(x,y+45),
        Size=UDim2.fromOffset(width,8),
        BackgroundColor3=PANEL,
        BorderSizePixel=0
    })
    corner(track,5)

    local fill=make("Frame",track,{
        Size=UDim2.fromScale(0,1),
        BackgroundColor3=MINT,
        BorderSizePixel=0
    })
    corner(fill,5)

    local knob=make("Frame",track,{
        Size=UDim2.fromOffset(19,19),
        Position=UDim2.new(0,-9,0.5,-9.5),
        BackgroundColor3=WHITE,
        BorderSizePixel=0
    })
    corner(knob,10)

    local hitbox=make("Frame",parent,{
        Position=UDim2.fromOffset(x,y+34),
        Size=UDim2.fromOffset(width,30),
        BackgroundTransparency=1,
        Active=true,
        ZIndex=4
    })

    -- Both input methods call the same setter, including the 0.1x step.
    local field=make("TextBox",parent,{
        Name=title=="Acceleration Boost" and "AccelerationInput" or "GearSpeedInput",
        Position=UDim2.fromOffset(x,y+76),
        Size=UDim2.fromOffset(width,38),
        BackgroundColor3=DARK,
        BorderSizePixel=0,
        Text="1.0",
        ClearTextOnFocus=false,
        MultiLine=false,
        PlaceholderText="0.1 – 20.0",
        PlaceholderColor3=GREY,
        TextColor3=WHITE,
        Font=Enum.Font.GothamBold,
        TextSize=15
    })
    corner(field,7)
    local edge=make("UIStroke",field,{
        ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
        Color=PANEL,
        Thickness=1.5
    })
    make("TextLabel",field,{
        Text="×",
        Size=UDim2.fromOffset(30,38),
        Position=UDim2.new(1,-36,0,0),
        BackgroundTransparency=1,
        TextColor3=GOLD,
        Font=Enum.Font.GothamBold,
        TextSize=15
    })

    local current=1
    local function set(v)
        v=math.clamp(math.floor(v*10+0.5+1e-9)/10,0.1,20)
        local alpha=(v-0.1)/19.9
        current=v
        fill.Size=UDim2.fromScale(alpha,1)
        knob.Position=UDim2.new(alpha,-9,0.5,-9.5)
        valueLabel.Text=string.format("%.1fx",v)
        field.Text=string.format("%.1f",v)
        callback(v)
    end

    connect(field.Focused,function()
        edge.Color=GOLD
        field.CursorPosition=#field.Text+1
        field.SelectionStart=1
    end)
    connect(field.FocusLost,function(_,input)
        edge.Color=PANEL
        local text=field.Text:lower():gsub("×","x"):gsub(",",".")
        local raw=text:match("^%s*([%+%-]?%d*%.?%d*)%s*x?%s*$")
        local value=raw and tonumber(raw)
        if not value or math.abs(value)==math.huge
            or (input and input.KeyCode==Enum.KeyCode.Escape) then
            field.Text=string.format("%.1f",current)
            return
        end
        set(math.clamp(value,0.1,20))
    end)

    local activeInput
    local dragging=false

    local function update(xpos)
        if track.AbsoluteSize.X<=0 then return end

        local alpha=math.clamp(
            (xpos-track.AbsolutePosition.X)
                /track.AbsoluteSize.X,
            0,1
        )

        set(0.1+alpha*19.9)
    end

    connect(hitbox.InputBegan,function(input)
        if input.UserInputType ==
            Enum.UserInputType.MouseButton1
            or input.UserInputType ==
            Enum.UserInputType.Touch then

            dragging=true
            activeInput=input
            update(input.Position.X)
        end
    end)

    connect(UIS.InputChanged,function(input)
        if not dragging then return end

        if input==activeInput
            or (activeInput
                and activeInput.UserInputType ==
                    Enum.UserInputType.MouseButton1
                and input.UserInputType ==
                    Enum.UserInputType.MouseMovement) then

            update(input.Position.X)
        end
    end)

    connect(UIS.InputEnded,function(input)
        if input==activeInput
            or (activeInput
                and activeInput.UserInputType ==
                    Enum.UserInputType.MouseButton1
                and input.UserInputType ==
                    Enum.UserInputType.MouseButton1) then

            dragging=false
            activeInput=nil
        end
    end)

    set(1)
end

slider(
    movementPage,16,34,270,
    "Acceleration Boost",
    function(v)
        C.Acceleration=v
    end
)

slider(
    movementPage,334,34,270,
    "Gear Speed Boost",
    function(v)
        C.GearSpeed=v
    end
)

make("TextLabel",movementPage,{
    Text="Automatic A-Chassis detection  •  Normal steering and gear shifting",
    Position=UDim2.fromOffset(16,175),
    Size=UDim2.new(1,-32,0,24),
    BackgroundTransparency=1,
    TextColor3=GREY,
    Font=Enum.Font.Gotham,
    TextSize=12,
    TextXAlignment=Enum.TextXAlignment.Left
})

-- Tiny snow-covered firs in the unused corner under the sliders.
do
    local snow=make("Frame",movementPage,{
        Position=UDim2.fromOffset(498,145),
        Size=UDim2.fromOffset(125,76),
        BackgroundTransparency=1
    })
    local function trim(x,y,w,h,colour)
        local item=make("Frame",snow,{
            Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
            BackgroundColor3=colour,BorderSizePixel=0
        })
        corner(item,math.min(3,h/2))
        return item
    end
    local function fir(x,base,step,green)
        trim(x-2,base-9,4,10,GOLD)
        for i=0,12 do
            local tier=math.floor(i/5)
            local w=2+(i%5)+tier*2
            trim(x-w*step/2,base-7-(12-i)*step,w*step,step+1,green)
            if i%5==0 then
                trim(x-w*step/2,base-7-(12-i)*step,w*step,2,WHITE)
            end
        end
        trim(x-3,base-10-12*step,6,6,GOLD).Rotation=45
        trim(x-4,base-5-10*step,4,4,RUBY)
        trim(x+3,base-6-6*step,4,4,GOLD)
        trim(x-6,base-7-2*step,4,4,RUBY)
    end
    for _,p in ipairs({{9,33},{28,11},{43,20},{51,5},{85,17},{97,28},{111,13},{119,44}}) do
        trim(p[1],p[2],3,3,WHITE)
    end
    fir(27,67,3,Color3.fromRGB(43,121,92))
    fir(94,67,3,Color3.fromRGB(43,121,92))
    fir(61,67,4,Color3.fromRGB(48,158,111))
    trim(4,67,114,3,WHITE)
    trim(28,72,65,2,PANEL)
end

-- =========================================
-- AUTO FARM: CHRISTMAS 2026
-- =========================================

local function toggleButton(x,title,y,height)
    local btn=make("TextButton",farmPage,{
        Text=title.."  •  OFF",
        Position=UDim2.fromOffset(x,y or 15),
        Size=UDim2.fromOffset(296,height or 58),
        BackgroundColor3=OFF,
        BorderSizePixel=0,
        TextColor3=WHITE,
        Font=Enum.Font.GothamBold,
        TextSize=14
    })
    corner(btn,9)
    local function paint(enabled)
        btn.Text=title..(enabled and "  •  ON" or "  •  OFF")
        btn.BackgroundColor3=enabled and RED or OFF
    end
    return btn,paint
end

local espButton,showESP=toggleButton(12,"VEHICLE ESP")
local autoButton,showAuto=toggleButton(320,"AUTO DELIVER")

local farmInfo=make("TextLabel",farmPage,{
    Name="DeliveryCount",
    Text="Waiting for the event counter",
    Position=UDim2.fromOffset(12,81),
    Size=UDim2.fromOffset(388,24),
    BackgroundTransparency=1,
    TextColor3=WHITE,
    Font=Enum.Font.GothamBold,
    TextSize=15,
    TextXAlignment=Enum.TextXAlignment.Left
})
local remainingInfo=make("TextLabel",farmPage,{
    Text="",
    Position=UDim2.fromOffset(402,81),
    Size=UDim2.fromOffset(214,24),
    BackgroundTransparency=1,
    TextColor3=GOLD,
    Font=Enum.Font.GothamMedium,
    TextSize=13,
    TextXAlignment=Enum.TextXAlignment.Right
})
local progress=make("Frame",farmPage,{
    Position=UDim2.fromOffset(12,110),
    Size=UDim2.fromOffset(604,8),
    BackgroundColor3=PANEL,
    BorderSizePixel=0
})
corner(progress,4)
local progressBar=make("Frame",progress,{
    Size=UDim2.fromScale(0,1),
    BackgroundColor3=MINT,
    BorderSizePixel=0
})
corner(progressBar,4)
local collectInfo=make("TextLabel",farmPage,{
    Name="DeliveryStatus",
    Text="Start Auto Deliver on foot. The event counter confirms each delivery.",
    Position=UDim2.fromOffset(12,128),
    Size=UDim2.fromOffset(604,38),
    BackgroundColor3=DARK,
    BorderSizePixel=0,
    TextColor3=GREY,
    Font=Enum.Font.GothamMedium,
    TextSize=13,
    TextWrapped=true
})
corner(collectInfo,7)

-- Free rewards have their own switch and status. Never select tabs, change
-- visibility or press a button outside the three reward lists.
local function setupRewards()
    local switch,paint=toggleButton(12,"AUTO CLAIM REWARDS",178,46)
    switch.Name="AutoClaimRewards"
    local caption="Tasks   •   Playtime   •   Daily"
    local info=make("TextLabel",farmPage,{
        Name="RewardsStatus",Text=caption,
        Position=UDim2.fromOffset(320,178),Size=UDim2.fromOffset(296,46),
        BackgroundColor3=DARK,BorderSizePixel=0,TextColor3=GREY,
        Font=Enum.Font.GothamMedium,TextSize=13,TextWrapped=true
    })
    corner(info,8)

    local function show(text,colour)
        info.Text=text
        info.TextColor3=colour or GREY
    end

    local function visible(obj)
        return obj and obj:IsA("GuiObject") and obj.Visible
    end

    local function textOf(obj)
        if not visible(obj) or not (obj:IsA("TextButton") or obj:IsA("TextLabel"))
            or obj.TextTransparency==1 then return "" end
        local text=obj.ContentText or obj.Text or ""
        return (text:lower():gsub("<[^>]*>",""):gsub("%s+"," "):match("^%s*(.-)%s*$"))
    end

    local function offered(text)
        text=text:gsub("[!%.]+$",""):gsub("^click to ",""):gsub("^tap to ","")
        return text=="collect" or text=="claim" or text=="claim now" or text=="collect now"
            or text=="claim reward" or text=="collect reward"
    end

    local function available(item)
        if not visible(item) or item.Interactable==false then return false end
        for _,key in ipairs({"Locked","Lock","Tick","Claimed"}) do
            if visible(item:FindFirstChild(key)) then return false end
        end
        return true
    end

    local function buttonReady(obj)
        return obj and obj:IsA("GuiButton") and obj.Active and available(obj)
    end

    -- Incomplete tasks can still say CLAIM. Check the actual progress too,
    -- including labels like "0 / 30 min" and "0.4 / 7.0 km".
    local function taskClaim(row)
        if not available(row) then return end
        local button=row:FindFirstChild("Claim")
        if not buttonReady(button) then return end
        local title=textOf(button)
        local complete=false
        for _,label in ipairs(row:GetDescendants()) do
            local text=textOf(label)
            if text~="" then
                local done,total=text:gsub(",",""):match("(%d+%.?%d*)%s*%a*%s*/%s*(%d+%.?%d*)")
                if done then
                    if tonumber(total)<=0 or tonumber(done)<tonumber(total) then return end
                    complete=true
                elseif title=="" and label:IsDescendantOf(button) then
                    title=text
                end
            end
        end
        if offered(title) or (complete and title=="") then return button end
    end

    local function playtimeClaim(step)
        if not visible(step) or visible(step:FindFirstChild("Tick")) then return end
        local left=textOf(step:FindFirstChild("Left"))
        -- A hidden Left may still contain the last countdown. A visible
        -- countdown blocks the step even if its Claim label has appeared.
        if left~="" and not offered(left) then
            local clock=left:match("(%d+:%d+[:%d]*)")
            if not clock or clock:find("[1-9]") then return nil,clock end
        end
        if buttonReady(step) and (offered(textOf(step:FindFirstChild("Claim"))) or offered(left)) then
            return step
        end
    end

    local function dailyClaim(days)
        -- The server advances the streak. Past days can also be unlocked.
        -- Accept only the numbered tile advertising collection right now.
        local ready
        for _,tile in ipairs(days:GetChildren()) do
            local day=tile.Name:match("^%d%d?$") and tonumber(tile.Name)
            if day and day>=1 and day<=30 and buttonReady(tile) then
                local locked=tile:FindFirstChild("Locked")
                if locked and not locked.Visible and offered(textOf(tile:FindFirstChild("CollectText"))) then
                    if ready then return nil,"Waiting for one daily reward" end
                    ready=tile
                end
            end
        end
        return ready
    end

    local function scan(panel)
        local list={}
        local function add(name,button,tab)
            if button then
                list[#list+1]={name=name,button=button,tab=tab}
            end
        end
        local daily=panel:FindFirstChild("Daily")
        local days=daily and daily:FindFirstChild("Days")
        local hint
        if days then
            local day,reason=dailyClaim(days)
            if day then add("Day "..tonumber(day.Name),day,"Daily") end
            hint=reason
        end
        local playtime=panel:FindFirstChild("Playtime")
        if playtime then
            for i=1,6 do
                local button,clock=playtimeClaim(playtime:FindFirstChild("Step"..i))
                add("Playtime "..i,button,"Playtime")
                if clock and not hint then hint="Next playtime reward in "..clock end
            end
        end
        local tasks=panel:FindFirstChild("Tasks")
        if tasks then
            for i=1,4 do
                add("Task "..i,taskClaim(tasks:FindFirstChild("Task"..i)),"Tasks")
            end
        end
        if not (days or playtime or tasks) then hint="Open Rewards to load the lists" end
        return list,hint
    end

    -- A direct button signal doesn't move the pointer or switch tabs.
    -- If unavailable, use Roblox's virtual input only on a visible button
    -- after a hit test. Never send a click to a guessed screen position.
    local virtual
    local function visiblePoint(button)
        if UIS:GetFocusedTextBox() or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
        local parent=button.Parent
        while parent and parent~=PG do
            if parent:IsA("GuiObject") and (not parent.Visible or not parent.Interactable) then return end
            if parent:IsA("ScreenGui") and not parent.Enabled then return end
            parent=parent.Parent
        end
        if parent~=PG then return end
        local size=button.AbsoluteSize
        if size.X<2 or size.Y<2 then return end
        local pos=button.AbsolutePosition
        local x,y=math.floor(pos.X+size.X/2),math.floor(pos.Y+size.Y/2)
        for _,overlay in ipairs({window,mini}) do
            if overlay.Visible then
                local p,s=overlay.AbsolutePosition,overlay.AbsoluteSize
                if x>=p.X and x<p.X+s.X and y>=p.Y and y<p.Y+s.Y then return end
            end
        end
        for _,obj in ipairs(PG:GetGuiObjectsAtPosition(x,y)) do
            if obj==button then return Vector2.new(x,y) end
            if not obj:IsDescendantOf(button) or obj:IsA("GuiButton") or obj.Active then return end
        end
    end

    local function sendClick(point)
        if not virtual then
            local input=UIS:CreateVirtualInput()
            if not input then return false end
            input.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
            virtual=input
        end
        virtual:SendMouseButton(point,Enum.UserInputType.MouseButton1,true,0)
        virtual:SendMouseButton(point,Enum.UserInputType.MouseButton1,false,0)
        return true
    end

    local attempts={}
    local nextScan=0
    local toggleInput
    local visibleOnly=false
    local function checkRewards(now)
        local rewards=PG:FindFirstChild("Rewards")
        local panel=rewards and rewards:FindFirstChild("Panel")
        if not panel then return show("Open Rewards to load the lists",GOLD) end
        local list,hint=scan(panel)
        local direct=not visibleOnly and type(firesignal)=="function"
        local current={}
        local candidate,waiting,blocked,point
        for _,item in ipairs(list) do
            local state=attempts[item.name]
            if not state or state.button~=item.button then
                state={button=item.button,since=now,tries=0}
            end
            current[item.name]=state
            -- Require two consecutive observations. Give the game time to
            -- change the tile before trying a different button event once.
            if state.tries==0 or (direct and state.tries==1 and now-state.sent>=6) then
                if now>state.since and not candidate then
                    if not direct then point=visiblePoint(item.button) end
                    if direct or point then candidate=item
                    else blocked=blocked or item.tab end
                end
            elseif state.sent then
                waiting=waiting or (item.name..(now-state.sent<6 and "   •   Waiting for update" or "   •   No update yet"))
            end
        end
        attempts=current
        if not candidate then
            if blocked then return show("Open Rewards and show "..blocked,GOLD) end
            if waiting then return show(waiting,GOLD) end
            if #list>0 then return show("Checking "..list[1].name.."…",GOLD) end
            return show(hint or "Waiting for rewards",MINT)
        end

        local state=current[candidate.name]
        local target=candidate.button
        state.tries=state.tries+1
        state.sent=now
        show("Claiming "..candidate.name.."…",GOLD)
        if direct then
            local ok
            if state.tries==1 then
                ok=pcall(firesignal,target.MouseButton1Click)
            else
                ok=pcall(firesignal,target.Activated,toggleInput,1)
            end
            if not ok then
                visibleOnly=true
                attempts[candidate.name]=nil
                show("Open Rewards and show "..candidate.tab,GOLD)
            end
        else
            local ok,sent=pcall(sendClick,point)
            if not ok or not sent then
                C.AutoClaimRewards=false
                paint(false)
                show("Button input unavailable",GOLD)
            end
        end
    end

    connect(switch.Activated,function(input)
        C.AutoClaimRewards=not C.AutoClaimRewards
        toggleInput=C.AutoClaimRewards and input or nil
        visibleOnly=false
        attempts={}
        nextScan=0
        paint(C.AutoClaimRewards)
        show(C.AutoClaimRewards and "Checking rewards…" or caption)
    end)

    return function()
        if not C.AutoClaimRewards then return end
        local now=os.clock()
        if now<nextScan then return end
        nextScan=now+1
        local ok,err=pcall(checkRewards,now)
        if not ok then
            C.AutoClaimRewards=false
            paint(false)
            show("Rewards paused   •   Check the console",GOLD)
            warn("[Smith's Hub] Auto Claim Rewards:",err)
        end
    end
end
local updateRewards=setupRewards()

connect(minimize.MouseButton1Click,function()
    window.Visible=false
    mini.Visible=true
end)

connect(mini.MouseButton1Click,function()
    if not miniMoved() then
        mini.Visible=false
        window.Visible=true
    end
end)


-- Saved pickup positions stay available when a vehicle streams out.
local spots = {
    [1] = Vector3.new(-15289.9004, 16.1574993, -8781.375),
    [2] = Vector3.new(-624.284973, 7.76176405, 1269.3363),
    [3] = Vector3.new(629.408264, 6.89572525, 411.024323),
    [4] = Vector3.new(-10032.7451, 218.227203, -5259.75049),
    [5] = Vector3.new(-3791.56641, 18.7027092, -3817.8772),
    [6] = Vector3.new(-226.619919, 8.17519665, -470.830353),
    [7] = Vector3.new(-7725.95752, 277.140625, -3170.05664),
    [8] = Vector3.new(-7085.3501, 18.5516376, -4812.98535),
    [9] = Vector3.new(-3182.53882, 16.1202984, -1895.5415),
    [10] = Vector3.new(-3686.63647, 17.3088589, -688.244934),
    [11] = Vector3.new(-1729.5918, 21.3855362, 417.585938),
    [12] = Vector3.new(-5023.25342, 15.5390282, -6087.60303),
    [13] = Vector3.new(-6185.49365, 16.2190819, -1644.88794),
    [14] = Vector3.new(-3711.21753, 15.5380421, -4998.5127),
    [15] = Vector3.new(-4088.92896, 16.2429276, -832.619629),
    [16] = Vector3.new(-3396.30127, 16.1982555, -7895.83545),
    [17] = Vector3.new(-1488.10327, 8.13986969, 510.884399),
    [18] = Vector3.new(-3230.35864, 10.7123642, -3454.52466),
    [19] = Vector3.new(-3075.08252, 18.7366371, 511.661987),
    [20] = Vector3.new(-2882.63696, 5.41533852, -2719.11011),
    [21] = Vector3.new(-2311.58179, 11.2631617, -645.567993),
    [22] = Vector3.new(-1857.35352, 11.8636189, -796.071594),
    [23] = Vector3.new(-1113.1582, 7.7497921, 1479.99536),
    [24] = Vector3.new(-808.344055, 7.02757454, -1018.51477),
    [25] = Vector3.new(191.148804, 8.86740398, 1396.65466),
    [26] = Vector3.new(708.525574, 9.5045557, -378.599548),
    [27] = Vector3.new(1338.44482, 3.89918566, 750.476929),
    [28] = Vector3.new(1845.66675, 3.90445495, 2562.14429),
    [29] = Vector3.new(1510.84692, 3.37085295, 2729.89893),
    [30] = Vector3.new(2415.57104, 9.49590588, 137.707062),
}
local dropoff = Vector3.new(-2351.79077, 21.9523678, -370.408142)

local delivered = {}
local entries = {}
local lastCount
local route
local observed

local function questCount()
    local quest=PG:FindFirstChild("EventQuest")
    local panel=quest and quest:FindFirstChild("Panel")
    local content=panel and panel:FindFirstChild("Content")
    local label=content and content:FindFirstChild("CollectedText")
    if not label or not (label:IsA("TextLabel") or label:IsA("TextButton")
        or label:IsA("TextBox")) then return nil end

    local plain=label.Text:gsub("<[^>]*>",""):lower()
    local count,total=plain:match("vehicles%s+delivered%s*:%s*(%d+)%s*/%s*(%d+)")
    count=tonumber(count)
    if tonumber(total)==#spots and count and count<=#spots then return count end
    return nil
end

local function createMarker(id)
    local holder=make("Part",WS,{
        Name="SmithsHubCarPoint"..id,
        Size=Vector3.new(0.2,0.2,0.2),
        Position=spots[id],
        Anchored=true,
        CanCollide=false,
        CanTouch=false,
        CanQuery=false,
        Transparency=1
    })
    local billboard=make("BillboardGui",PG,{
        Name="SmithsHubVehicle"..id,
        ResetOnSpawn=false,
        Adornee=holder,
        Size=UDim2.fromOffset(134,44),
        StudsOffsetWorldSpace=Vector3.new(0,5,0),
        AlwaysOnTop=true,
        MaxDistance=100000,
        LightInfluence=0,
        Enabled=C.ESP
    })
    local badge=make("Frame",billboard,{
        Position=UDim2.fromOffset(2,2),
        Size=UDim2.fromOffset(130,40),
        BackgroundColor3=BG,BackgroundTransparency=0.08,BorderSizePixel=0
    })
    corner(badge,8)
    make("UIStroke",badge,{Color=GOLD,Thickness=1})
    local function giftPart(x,y,w,h,colour)
        local item=make("Frame",badge,{
            Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
            BackgroundColor3=colour,BorderSizePixel=0
        })
        corner(item,2)
        return item
    end
    giftPart(13,9,7,5,GOLD).Rotation=25
    giftPart(21,9,7,5,GOLD).Rotation=-25
    giftPart(11,16,19,14,RED)
    giftPart(9,13,23,5,RUBY)
    giftPart(18,13,5,17,GOLD)
    make("TextLabel",badge,{
        Text=string.format("VEHICLE %02d",id),
        Position=UDim2.fromOffset(33,2),Size=UDim2.fromOffset(94,19),
        BackgroundTransparency=1,TextColor3=WHITE,Font=Enum.Font.GothamBold,TextSize=13
    })
    local distance=make("TextLabel",badge,{
        Position=UDim2.fromOffset(33,20),Size=UDim2.fromOffset(94,17),Text="",
        BackgroundTransparency=1,TextColor3=MINT,Font=Enum.Font.GothamMedium,TextSize=12
    })
    entries[id]={holder=holder,billboard=billboard,distance=distance}
end

local function removeEntry(id)
    local entry = entries[id]
    if not entry then return end

    if entry.billboard then
        entry.billboard:Destroy()
    end

    if entry.holder then
        entry.holder:Destroy()
    end

    entries[id] = nil
end

local function clearMarkers()
    local ids = {}

    for id in pairs(entries) do
        table.insert(ids,id)
    end

    for _,id in ipairs(ids) do
        removeEntry(id)
    end
end


local function promptPosition(prompt)
    local node = prompt.Parent

    while node and node ~= WS do
        if node:IsA("BasePart") then
            return node.Position
        end

        if node:IsA("Attachment") then
            return node.WorldPosition
        end

        if node:IsA("Model") then
            local ok,cf = pcall(function()
                return node:GetPivot()
            end)
            if ok then return cf.Position end
        end

        node = node.Parent
    end

    return nil
end


local function refreshMarkers()
    if not C.ESP or lastCount==#spots then
        if next(entries) then clearMarkers() end
        return
    end
    local char=Player.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    for id,point in ipairs(spots) do
        if not delivered[id] then
            local marker=entries[id]
            if marker and (not marker.holder.Parent or not marker.billboard.Parent) then
                removeEntry(id)
                marker=nil
            end
            if not marker then createMarker(id) end
            entries[id].distance.Text=root
                and string.format("%.0f studs",(root.Position-point).Magnitude) or "Saved"
        end
    end
end

local function status(text,colour)
    collectInfo.Text=text
    collectInfo.TextColor3=colour or GREY
end

local function release(job)
    local prompt=job and job.held
    if not prompt then return true end
    job.held=nil
    if not prompt.Parent then return true end
    return pcall(function() prompt:InputHoldEnd() end)
end

local function stopDelivery(text,colour)
    local current=route
    route=nil
    observed=nil
    C.AutoDeliver=false
    release(current)
    if not alive then return end
    showAuto(false)
    if text then status(text,colour) end
end

local function confirm(id,before,count)
    if not id or not count or count~=before+1 then return false end
    delivered[id]=true
    removeEntry(id)
    return true
end

-- A total alone does not identify pickups completed before this session.
-- For a manually driven car, remember the numbered driver seat briefly after
-- the car disappears so a delayed counter change can still identify it.
local function observeDriver(now,count)
    local hum=getHumanoid()
    local seat=hum and hum.SeatPart
    if observed then
        if not hum or hum.Health<=0 or (seat and seat~=observed.seat)
            or (observed.expires and now>observed.expires) then
            observed=nil
        elseif count and count~=observed.before then
            confirm(observed.id,observed.before,count)
            observed=nil
        elseif seat then
            observed.expires=nil
        else
            observed.expires=observed.expires or now+6
        end
    end
    if observed or not count or not seat or seat.Name~="DriveSeat" then return end
    local node=seat.Parent
    while node and node~=WS do
        local id=tonumber(node.Name)
        local props=node.Parent
        if id and spots[id] and not delivered[id] and node:IsA("Model")
            and props and props.Name=="Props" and props.Parent
            and props.Parent.Name=="Christmas 2026" then
            observed={id=id,seat=seat,before=count}
            break
        end
        node=props
    end
end

local function refreshProgress(now)
    local count=questCount()
    if count and lastCount and count<lastCount then
        delivered={}
        observed=nil
        if route then stopDelivery("Event progress changed. Auto Deliver stopped.",GOLD)
        else status("Event progress refreshed. Start Auto Deliver on foot.") end
    end
    if count then lastCount=count end
    if not route and lastCount~=#spots then observeDriver(now,count) end
    if lastCount then
        farmInfo.Text=string.format("Vehicles delivered: %d/%d",lastCount,#spots)
        remainingInfo.Text=count and string.format("%d remaining",#spots-count)
            or "Waiting for counter"
        progressBar.Size=UDim2.fromScale(lastCount/#spots,1)
        progressBar.BackgroundColor3=count and MINT or GOLD
    else
        farmInfo.Text="Waiting for the event counter"
        remainingInfo.Text="Open the event panel"
    end
    if count==#spots and not route then
        status("All 30 deliveries confirmed.",MINT)
    end
    refreshMarkers()
    return count
end

-- Look only on this numbered car or its own event spot. A nearby shop or
-- another vehicle may also have an E prompt.
local function findPickup(id,root)
    local events=WS:FindFirstChild("EVENTS")
    local christmas=events and events:FindFirstChild("Christmas 2026")
    local props=christmas and christmas:FindFirstChild("Props")
    local key=tostring(id)
    local car=props and props:FindFirstChild(key)
    if not car or not car:IsA("Model") then return end
    local seat=car:FindFirstChild("DriveSeat",true)
    if not seat or not (seat:IsA("Seat") or seat:IsA("VehicleSeat")) or seat.Occupant then return end

    local best,distance,preferred=nil,math.huge,false
    local function scan(container)
        if not container then return end
        for _,prompt in ipairs(container:GetDescendants()) do
            if prompt:IsA("ProximityPrompt") and prompt.Enabled
                and prompt.KeyboardKeyCode==Enum.KeyCode.E then
                local pos=promptPosition(prompt)
                if pos then
                    local d=(root.Position-pos).Magnitude
                    local label=((prompt.ObjectText or "").." "..(prompt.ActionText or "")):lower()
                    local matches=label:find("santa",1,true)~=nil or label:find("deliver",1,true)~=nil
                    if d<=prompt.MaxActivationDistance and ((matches and not preferred)
                        or (matches==preferred and d<distance)) then
                        best,distance,preferred=prompt,d,matches
                    end
                end
            end
        end
    end
    scan(car)
    for _,name in ipairs({"Spots","SpotsZones"}) do
        local folder=christmas:FindFirstChild(name)
        scan(folder and folder:FindFirstChild(key))
    end
    if best then return car,seat,best end
end

local function travel(model,point)
    model:PivotTo(CFrame.new(point)*model:GetPivot().Rotation)
end

-- Christmas delivery notifications. Snapshot matching messages before drop-off
-- so a popup left over from an earlier delivery cannot extend the wait.
local function newDeliveryNotice(job)
    local notifications=PG:FindFirstChild("Notifications")
    local panel=notifications and notifications:FindFirstChild("Panel")
    local content=panel and panel:FindFirstChild("Content")
    local stack=content and content:FindFirstChild("Stack")
    local previous=job.notices
    local current={}
    local fresh=false
    if stack then
        for _,item in ipairs(stack:GetChildren()) do
            local msg=item.Name=="Notification" and item:FindFirstChild("Message")
            if msg and (msg:IsA("TextLabel") or msg:IsA("TextButton") or msg:IsA("TextBox")) then
                local text=msg.ContentText or msg.Text
                local plain=text:gsub("<[^>]*>",""):lower()
                local n,total=plain:match("^%s*vehicle%s+delivered%s*%(%s*(%d+)%s*/%s*(%d+)%s*%)%s*$")
                if tonumber(n)==job.before+1 and tonumber(total)==#spots then
                    current[msg]=true
                    if previous and not previous[msg] then fresh=true end
                end
            end
        end
    end
    job.notices=current
    return fresh
end

-- One cancellable pass. Each stage runs on Heartbeat and has its own
-- deadline. The counter is read from the game and never written here.
local function deliveryStep(now)
    local job=route
    if not job or now<job.due then return end
    local hum=getHumanoid()
    local root=job.character:FindFirstChild("HumanoidRootPart")
    if Player.Character~=job.character or not root or not hum or hum.Health<=0 then
        return stopDelivery("Character changed. Start again when ready.",GOLD)
    end
    local count=questCount()

    if job.phase=="confirm" then
        if hum.SeatPart and hum.SeatPart~=job.seat then
            return stopDelivery("Vehicle changed before confirmation. Marker kept.",GOLD)
        end
        if count and count~=job.before then
            if not confirm(job.id,job.before,count) then
                return stopDelivery("Unexpected change in the counter. No vehicle ID assigned.",GOLD)
            end
            job.before=count
            job.notices=nil
            job.phase="cooldown"
            job.due=job.depart
            job.deadline=math.max(job.depart,now)+4
            status(string.format("Vehicle %02d delivered. %d remaining.",job.id,#spots-count),MINT)
            if count==#spots then stopDelivery("All 30 deliveries confirmed.",MINT) end
            refreshProgress(now)
        else
            -- A fresh popup gives the counter time to catch up, once per car.
            -- Only CollectedText advancing by one can clear the marker.
            if not job.receipt and newDeliveryNotice(job) then
                job.receipt=true
                job.notices=nil
                job.deadline=math.max(job.deadline,now+3)
                status(string.format("Delivered (%d/%d)   •   Waiting for counter",job.before+1,#spots),GOLD)
            end
            if now>=job.deadline then
                return stopDelivery(job.receipt and "Delivery shown, but counter did not update. Marker kept."
                    or "Delivery unconfirmed. The marker is still available.",GOLD)
            end
            job.due=now+0.1
        end
        return
    end

    if not count then
        if job.phase=="holding" then release(job) end
        return stopDelivery("Event counter unavailable. Open the event panel and try again.",GOLD)
    end
    if count~=job.before then
        return stopDelivery("Event progress changed outside this delivery. Check the counter.",GOLD)
    end

    if job.phase=="cooldown" then
        if hum.SeatPart then
            if hum.SeatPart~=job.seat or now>=job.deadline then
                return stopDelivery("Delivery confirmed. Leave the seat before restarting.",GOLD)
            end
            job.due=now+0.1
            return
        end
        job.phase="next"
    end

    if job.phase=="next" then
        if hum.SeatPart then return stopDelivery("Start Auto Deliver on foot.",GOLD) end
        repeat
            job.id=job.id+1
        until not delivered[job.id]
        if job.id>#spots then
            return stopDelivery("Route finished. Unconfirmed pickups are available for another pass.",GOLD)
        end
        job.car,job.seat=nil,nil
        job.phase="pickup"
        job.due=now+C.PickupDelay
        job.deadline=job.due+3
        status(string.format("Vehicle %02d   •   Waiting at pickup",job.id))
        travel(job.character, spots[job.id] + Vector3.new(0, 15, 0))
        return
    end

    if job.phase=="pickup" then
        if hum.SeatPart then return stopDelivery("Already seated. Pickup cancelled.",GOLD) end
        local car,seat,prompt=findPickup(job.id,root)
        if not prompt then
            if now>=job.deadline then
                status(string.format("Vehicle %02d unavailable. Marker kept.",job.id),GOLD)
                job.phase="next"
                job.due=now+0.25
            else
                job.due=now+0.15
            end
            return
        end
        job.car,job.seat,job.held=car,seat,prompt
        job.phase="holding"
        job.due=now+C.HoldSeconds
        status(string.format("Vehicle %02d   •   Holding E",job.id),GOLD)
        prompt:InputHoldBegin()
        return
    end

    if job.phase=="holding" then
        if not release(job) then return stopDelivery("Entry failed. Marker kept.",GOLD) end
        if route~=job then return end
        job.phase="seat"
        job.due=now+C.SeatDelay
        job.deadline=job.due+2
        status(string.format("Vehicle %02d   •   Checking driver seat",job.id))
        return
    end

    if job.phase=="seat" then
        local seat = hum.SeatPart
        if not seat and job.seat.Occupant == hum then seat = job.seat end

        local car = job.car
        if seat and not seat:IsDescendantOf(car) then
            local props = seat:FindFirstAncestor("Props")
            if props and props.Parent and props.Parent.Name == "Christmas 2026" then
                car = seat:FindFirstAncestor(tostring(job.id))
            else
                car = findVehicle() or seat:FindFirstAncestorOfClass("Model")
            end
        end

        if not seat or not car or not car:IsA("Model")
            or car == job.character or not car:IsDescendantOf(WS) then
            if now < job.deadline + 2 then
                job.due = now + 0.05
                return
            end
            return stopDelivery(seat and "Delivery car not found." or "No seat detected after Deliver.", GOLD)
        end
        job.car, job.seat = car, seat
        job.phase="confirm"
        job.depart=now+C.DropoffDelay
        job.deadline=now+15
        job.receipt,job.notices=false,nil
        newDeliveryNotice(job)
        job.due=now
        status(string.format("Vehicle %02d   •   Waiting for delivery confirmation",job.id),GOLD)
        travel(job.car,dropoff)
    end
end

connect(espButton.MouseButton1Click,function()
    C.ESP=not C.ESP
    showESP(C.ESP)
    refreshProgress(os.clock())
end)

connect(autoButton.MouseButton1Click,function()
    if route then
        stopDelivery("Auto Deliver stopped. Unconfirmed markers kept.")
        return
    end
    local now=os.clock()
    local count=refreshProgress(now)
    if not count then return status("Open the event panel so the counter can be read.",GOLD) end
    if count==#spots then return end
    local hum=getHumanoid()
    if not hum or hum.Health<=0 or hum.SeatPart then
        return status("Start Auto Deliver on foot.",GOLD)
    end
    observed=nil
    route={character=Player.Character,before=count,id=0,phase="next",due=now}
    C.AutoDeliver=true
    showAuto(true)
end)

-- Keep the event independent from V15.4's vehicle update.
local nextRefresh=0
local function updateEvent()
    local now=os.clock()
    if C.AutoDeliver then deliveryStep(now) end
    if now>=nextRefresh then
        nextRefresh=now+0.2
        refreshProgress(now)
    end
end
connect(RS.Heartbeat,function()
    if not alive then return end
    local ok,err=pcall(updateEvent)
    if not ok then
        nextRefresh=os.clock()+1
        stopDelivery("Delivery stopped. Check the console for details.",GOLD)
        warn("[Smith's Hub] Christmas event:",err)
    end
    updateRewards()
end)

-- =========================================
-- UPDATE LOOPS
-- =========================================

local hue=0
local vehicleTimer=0

connect(RS.Heartbeat,function(dt)
    if not alive then return end

    dt=math.min(dt,0.1)

    hue=(hue+dt*0.17)%1

    -- Animated festive border for the main window, intro and minimised icon.
    local t=hue*3
    local rgb
    if t<1 then rgb=RUBY:Lerp(GOLD,t)
    elseif t<2 then rgb=GOLD:Lerp(MINT,t-1)
    else rgb=MINT:Lerp(RUBY,t-2) end

    border.Color=rgb
    miniBorder.Color=rgb

    if splashBorder.Parent then
        splashBorder.Color=rgb
    end

    vehicleTimer += dt

    if vehicleTimer>=0.05 then
        local elapsed=vehicleTimer
        vehicleTimer=0

        local car,seat,module=findVehicle()

        if not car then
            if session or vehicleLoad then restoreVehicle() end
        else
            if (session and (session.car~=car or session.seat~=seat or session.module~=module))
                or (vehicleLoad and (vehicleLoad.car~=car or vehicleLoad.seat~=seat
                    or vehicleLoad.module~=module)) then
                restoreVehicle()
            end
            if not session and not vehicleLoad then loadVehicle(car,seat,module) end

            if session then
                if session.values.Parent then
                    local ok,err=pcall(
                        updateVehicle,session,elapsed
                    )

                    if not ok then
                        warn("[Smith's Hub] Vehicle:",err)
                        restoreVehicle()
                    end
                else
                    restoreVehicle()
                end
            end
        end
    end
end)

-- =========================================
-- CLEANUP
-- =========================================

local function unload(fromGui)
    if not alive then return end
    alive=false
    C.AutoClaimRewards=false

    stopDelivery()
    restoreVehicle()

    for _,c in ipairs(connections) do
        pcall(function()
            c:Disconnect()
        end)
    end

    clearMarkers()
    if not fromGui then gui:Destroy() end

    if ENV.SmithHubV16Unload==unload then
        ENV.SmithHubV16Unload=nil
    end

    print("[SMITH'S HUB V16.0] Unloaded")
end

ENV.SmithHubV16Unload=unload

connect(close.MouseButton1Click,function() unload() end)
connect(gui.Destroying,function() unload(true) end)
connect(Player.CharacterRemoving,function()
    stopDelivery("Character changed. Start again when ready.",GOLD)
    restoreVehicle()
end)

print("[SMITH'S HUB V16.0] Loaded")
