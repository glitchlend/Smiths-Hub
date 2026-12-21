-- Smith's Hub  |  YSO Christmas 2026  |  Studio client
-- UI and A-Chassis settings adapted from games/yso.lua V15.4 (974fc9b).
-- In a Studio Play test of your place, switch to Client and run this entire
-- file in the Command Bar. No installation or server script. Right Shift toggles.
-- Movement uses the shared A-Chassis Tune of the car you are driving.
-- Auto Farm needs the Christmas 2026 models and the real EventQuest counter.
-- Start on foot. Earlier delivery IDs can be entered as 19, 21 or 1-4, 6.
-- X unloads the session. The delivery checks run inside Studio TestService only.
local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and RunService:IsRunning() and RunService:IsClient(),
    "Start Play and use the Studio client Command Bar.")
local Tests = game:GetService("TestService")
assert(Tests.Enabled, "Run in a Studio Play test with TestService available.")
local PGService = game:GetService("Players")
local player = assert(PGService.LocalPlayer, "Wait for the Studio test player.")
local playerGui = player:WaitForChild("PlayerGui")
local UIS = game:GetService("UserInputService")
local Http = game:GetService("HttpService")
local LOGO_URL = "https://raw.githubusercontent.com/glitchlend/Smiths-Hub/main/assets/logo.png"
local GUI_NAME, VERSION = "SmithsHubYSOStudio", "V16.0"
local WIDTH, HEIGHT, WELCOME_SECONDS = 660,350,3
local TOTAL = 30
local C = {Acceleration=1, GearSpeed=1, ESP=false}
local delayAtCar, holdTime, waitOnceSeated, delayAtDepot = 2,2,0.5,2

-- Fixed car locations recorded for this test. The original list is never
-- edited so a fresh playtest can start cleanly.
local spots = {
    [1]  = {-15289.9004, 16.1574993, -8781.375},
    [2]  = {-624.284973, 7.76176405, 1269.3363},
    [3]  = {629.408264, 6.89572525, 411.024323},
    [4]  = {-10032.7451, 218.227203, -5259.75049},
    [5]  = {-3791.56641, 18.7027092, -3817.8772},
    [6]  = {-226.619919, 8.17519665, -470.830353},
    [7]  = {-7725.95752, 277.140625, -3170.05664},
    [8]  = {-7085.3501, 18.5516376, -4812.98535},
    [9]  = {-3182.53882, 16.1202984, -1895.5415},
    [10] = {-3686.63647, 17.3088589, -688.244934},
    [11] = {-1729.5918, 21.3855362, 417.585938},
    [12] = {-5023.25342, 15.5390282, -6087.60303},
    [13] = {-6185.49365, 16.2190819, -1644.88794},
    [14] = {-3711.21753, 15.5380421, -4998.5127},
    [15] = {-4088.92896, 16.2429276, -832.619629},
    [16] = {-3396.30127, 16.1982555, -7895.83545},
    [17] = {-1488.10327, 8.13986969, 510.884399},
    [18] = {-3230.35864, 10.7123642, -3454.52466},
    [19] = {-3075.08252, 18.7366371, 511.661987},
    [20] = {-2882.63696, 5.41533852, -2719.11011},
    [21] = {-2311.58179, 11.2631617, -645.567993},
    [22] = {-1857.35352, 11.8636189, -796.071594},
    [23] = {-1113.1582, 7.7497921, 1479.99536},
    [24] = {-808.344055, 7.02757454, -1018.51477},
    [25] = {191.148804, 8.86740398, 1396.65466},
    [26] = {708.525574, 9.5045557, -378.599548},
    [27] = {1338.44482, 3.89918566, 750.476929},
    [28] = {1845.66675, 3.90445495, 2562.14429},
    [29] = {1510.84692, 3.37085295, 2729.89893},
    [30] = {2415.57104, 9.49590588, 137.707062},
}
local depot = {-2327, 18, -361}

-- Keep verified pickup IDs separate from the quest total. Compact contiguous
-- IDs in the editor so even a full run fits. The raw list survives a rerun.
local function readIDs(s)
    if type(s)~="string" or #s>256 or s:find("[^%d,%s%-]") then return nil end
    if s:match("^%s*,") or s:match(",%s*,") or s:match(",%s*$") then return nil end
    s=s:gsub("%s*%-%s*","-")
    local ids={}
    for token in s:gmatch("[^,%s]+") do
        local a,b=token:match("^(%d+)%-(%d+)$")
        if not a then
            if not token:match("^%d+$") then return nil end
            a,b=token,token
        end
        a,b=tonumber(a),tonumber(b)
        if not a or not b or a<1 or a>b or b>TOTAL then return nil end
        for i=a,b do ids[i]=true end
    end
    return ids
end
local function writeIDs(ids,compact)
    local list,i,count={},1,0
    while i<=TOTAL do
        if ids[i] then
            local first=i
            if compact then
                while i<TOTAL and ids[i+1] do i=i+1 end
            end
            count=count+i-first+1
            list[#list+1]=i==first and tostring(i) or (first.."-"..i)
        end
        i=i+1
    end
    local out=table.concat(list,", ")
    if compact and #out>48 then out=table.concat(list,",") end
    return out,count
end

local function parseCounter(text)
    if type(text) ~= "string" then return nil end
    local plain = text:gsub("<[^>]*>", ""):lower()
    local count, total = plain:match("vehicles%s+delivered%s*:%s*(%d+)%s*/%s*(%d+)")
    count = tonumber(count)
    if tonumber(total) == TOTAL and count and count <= TOTAL then return count end
    return nil
end
-- Keep integer tenths internally so repeated +/- clicks cannot cause decimal drift.
local function parseTenths(text)
    local s = text:lower():gsub("×", "x"):gsub(",", ".")
    s = s:match("^%s*([%+%-]?%d*%.?%d*)%s*x?%s*$")
    local number = s and tonumber(s)
    if not number or number ~= number then return nil end
    return math.floor(math.clamp(number, 0.1, 20) * 10 + 0.5)
end

local old = playerGui:FindFirstChild(GUI_NAME)
local marked = {}
if old and old:GetAttribute("SmithsHubUI") == true then
    marked = readIDs(old:GetAttribute("CheckedIDs")) or {}
    local shut = old:FindFirstChild("UnloadStudioUI")
    if shut and shut:IsA("BindableFunction") then
        pcall(function() shut:Invoke() end)
    end
    old:Destroy()
end
local cleaners = {}
local function onClose(fn) cleaners[#cleaners+1] = fn end
local BG = Color3.fromRGB(19,19,25)
local PANEL = Color3.fromRGB(36,36,45)
local DARK = Color3.fromRGB(27,27,35)
local WHITE = Color3.fromRGB(245,245,245)
local GREY = Color3.fromRGB(178,178,193)
local ORANGE = Color3.fromRGB(255,145,35)
local CYAN = Color3.fromRGB(0,255,241)
local MINT = Color3.fromRGB(119,242,190)
local RED = Color3.fromRGB(163,48,57)
local PALE_RED = Color3.fromRGB(255,145,153)
local LINE = Color3.fromRGB(66,66,82)
local FONT = Enum.Font.Gotham
local BOLD = Enum.Font.GothamBold
local LEFT, CENTRE, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local offset = UDim2.fromOffset

local alive = true
local connections = {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    connections[#connections+1] = c
    return c
end
local function make(class, parent, args)
    local object = Instance.new(class)
    for key, value in pairs(args) do object[key] = value end
    object.Parent = parent
    return object
end
local function round(obj, r)
    make("UICorner", obj, {CornerRadius = UDim.new(0, r)})
end
local function outline(obj, color, width)
    return make("UIStroke", obj, {
        Color = color, Thickness = width, ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    })
end
local function box(parent, name, x, y, w, h, color, radius)
    local f = make("Frame", parent, {
        Name = name, Position = offset(x,y), Size = offset(w,h),
        BackgroundColor3 = color or BG, BackgroundTransparency = color and 0 or 1,
        BorderSizePixel = 0
    })
    if radius then round(f, radius) end
    return f
end
local function label(parent, name, x, y, w, h, text, size, color, align, font)
    return make("TextLabel", parent, {
        Name = name, Position = offset(x,y), Size = offset(w,h),
        Text = text, Font = font or BOLD, TextSize = size,
        TextColor3 = color or WHITE, TextXAlignment = align or LEFT,
        AutoLocalize = false, BackgroundTransparency = 1, BorderSizePixel = 0
    })
end
local function button(parent, name, x, y, w, h, text, color, ink, size)
    local b = make("TextButton", parent, {
        Name = name, Position = offset(x,y), Size = offset(w,h), Text = text,
        BackgroundColor3 = color or PANEL, BorderSizePixel = 0, Active = true,
        Font = BOLD, AutoLocalize = false, TextColor3 = ink or WHITE, TextSize = size or 13
    })
    round(b, 7)
    return b
end
local function input(parent, name, x, y, w, h, size)
    local field = make("TextBox", parent, {
        Name = name, Position = offset(x,y), Size = offset(w,h), Text = "",
        Font = BOLD, TextSize = size, ClearTextOnFocus = false, MultiLine = false,
        BorderSizePixel = 0, BackgroundColor3 = BG, TextColor3 = WHITE,
        PlaceholderColor3 = GREY, AutoLocalize = false
    })
    round(field, 7)
    local edge = outline(field, LINE, 1)
    connect(field.Focused, function()
        edge.Color = CYAN
        field.CursorPosition = #field.Text + 1
        field.SelectionStart = 1
    end)
    connect(field.FocusLost, function() edge.Color = LINE end)
    return field
end
-- Studio has no local file asset loader. Decode the GitHub PNG in memory.
-- Only non-interlaced 8-bit PNGs are accepted. Limit file size and output.
local function decodeLogo(png)
    assert(#png < 12582912 and png:sub(1,8)=="\137PNG\r\n\26\n","Invalid PNG")
    local function u32(i)
        local a,b,c,d = png:byte(i,i+3)
        return ((a*256+b)*256+c)*256+d
    end
    local w,h = u32(17),u32(21)
    local kind = png:byte(26)
    local channels = ({[0]=1,[2]=3,[3]=1,[4]=2,[6]=4})[kind]
    assert(channels and w>0 and h>0 and w*h<=8388608 and math.max(w,h)<=4096
        and png:byte(25)==8 and png:byte(29)==0,"Unsupported PNG format")
    local idat,palette,alpha,i = {},nil,nil,9
    while i+11<=#png do
        local len,tag = u32(i),png:sub(i+4,i+7)
        assert(i+len+11<=#png,"Truncated PNG")
        if tag=="IDAT" then idat[#idat+1] = png:sub(i+8,i+7+len)
        elseif tag=="PLTE" then palette=png:sub(i+8,i+7+len)
        elseif tag=="tRNS" then alpha=png:sub(i+8,i+7+len)
        elseif tag=="IEND" then break end
        i = i+len+12
    end
    local s = table.concat(idat)
    local cap = (1+w*channels)*h
    local out,pos,at,bits,pool = buffer.create(cap),0,3,0,0
    assert(#s>6 and s:byte(1)%16==8 and s:byte(2)%64<32,"Invalid zlib header")
    local powers = {[0]=1}
    for j=1,16 do powers[j] = powers[j-1]*2 end
    local function read(n)
        while bits<n do
            local b=s:byte(at)
            assert(b,"Truncated logo")
            pool=pool+b*powers[bits]
            at,bits=at+1,bits+8
        end
        local v = pool%powers[n]
        pool,bits = (pool-v)/powers[n],bits-n
        return v
    end
    -- Canonical Huffman code lengths, indexed by symbol + 1.
    local function tree(lengths)
        local counts,codes,nextCode={},{},{}
        for _,n in ipairs(lengths) do
            if n>0 then counts[n]=(counts[n] or 0)+1 end
        end
        local k=0
        for n=1,15 do
            k=2*(k+(counts[n-1] or 0))
            assert(k+(counts[n] or 0)<=powers[n],"Oversubscribed tree")
            nextCode[n]=k
        end
        for sym,n in ipairs(lengths) do
            if n>0 then
                codes[powers[n]+nextCode[n]]=sym-1
                nextCode[n]=nextCode[n]+1
            end
        end
        return codes
    end
    local function symbol(codes)
        local c=1
        for _=1,15 do
            if bits==0 then pool,bits,at=assert(s:byte(at),"Invalid deflate code"),8,at+1 end
            local bit=pool%2
            pool,bits=(pool-bit)/2,bits-1
            c=c*2+bit
            local v=codes[c]
            if v then return v end
        end
        error("Invalid PNG symbol")
    end
    local function trees(mode)
        local a,b={},{}
        if mode==1 then
            for j=0,287 do a[j+1]=j<144 and 8 or j<256 and 9 or j<280 and 7 or 8 end
            for j=1,32 do b[j]=5 end
        else
            local na,nb,nc=read(5)+257,read(5)+1,read(4)+4
            local order={16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
            local lengths,all={},{}
            for j=1,19 do lengths[order[j]+1]=j<=nc and read(3) or 0 end
            local short=tree(lengths)
            while #all<na+nb do
                local v,n=symbol(short),1
                if v==16 then v,n=assert(all[#all]),3+read(2)
                elseif v==17 then v,n=0,3+read(3)
                elseif v==18 then v,n=0,11+read(7) end
                for _=1,n do all[#all+1]=v end
            end
            assert(#all==na+nb,"Invalid symbol lengths")
            for j=1,na do a[j]=all[j] end
            for j=1,nb do b[j]=all[j+na] end
        end
        return tree(a),tree(b)
    end
    local base={3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
    local function yieldStudio()
        task.wait()
        assert(alive,"Closed")
    end
    local last,step=false,0
    repeat
        last=read(1)==1
        local mode=read(2)
        if mode==0 then
            bits,pool=0,0
            local n=read(16)
            assert(read(16)==65535-n and pos+n<=cap)
            buffer.writestring(out,pos,s:sub(at,at+n-1))
            at,pos=at+n,pos+n
        else
            assert(mode~=3,"Invalid deflate block")
            local literal,distance=trees(mode)
            while true do
                local x=symbol(literal)
                if x==256 then break end
                if x<256 then
                    assert(pos<cap)
                    buffer.writeu8(out,pos,x)
                    pos=pos+1
                else
                    local n=assert(base[x-256],"Invalid run")
                    if x>=265 and x<285 then n=n+read(math.floor((x-261)/4)) end
                    local code=symbol(distance)
                    local back=code+1
                    if code>=4 then
                        local extra=math.floor(code/2)-1
                        back=(2+code%2)*powers[extra]+1+read(extra)
                    end
                    assert(code<30 and back<=pos and pos+n<=cap,"Invalid distance")
                    while n>0 do
                        local part=math.min(n,back)
                        buffer.copy(out,pos,out,pos-back,part)
                        n,pos,back=n-part,pos+part,back+part
                    end
                end
                if pos-step>=160000 then step=pos yieldStudio() end
            end
        end
    until last
    assert(pos==cap,"Unexpected PNG size")
    local size=math.min(128,math.max(w,h))
    local rgba=buffer.create(size*size*4)
    local stride=w*channels+1
    local get,put=buffer.readu8,buffer.writeu8
    local sy=0
    for y=0,h-1 do
        local row=y*stride+1
        local filter=get(out,row-1)
        assert(filter<=4,"Invalid row")
        if filter>0 then
            for j=0,stride-2 do
                local k=row+j
                local a=j>=channels and get(out,k-channels) or 0
                local b=y>0 and get(out,k-stride) or 0
                local d
                if filter==1 then d=a
                elseif filter==2 then d=b
                elseif filter==3 then d=math.floor((a+b)/2)
                else
                    local c=(j>=channels and y>0) and get(out,k-stride-channels) or 0
                    local da,db,dc=math.abs(b-c),math.abs(a-c),math.abs(a+b-2*c)
                    d=(da<=db and da<=dc) and a or (db<=dc and b or c)
                end
                put(out,k,(get(out,k)+d)%256)
            end
        end
        while sy<size and math.floor((sy+0.5)*h/size)==y do
            for sx=0,size-1 do
                local px=row+math.floor((sx+0.5)*w/size)*channels
                local dest=(sy*size+sx)*4
                local r=get(out,px)
                local g,b,a=r,r,255
                if kind==3 then
                    local idx=r
                    r,g,b=palette:byte(idx*3+1,idx*3+3)
                    a=alpha and alpha:byte(idx+1) or 255
                elseif kind==4 then a=get(out,px+1)
                elseif channels>=3 then
                    g,b=get(out,px+1),get(out,px+2)
                    if kind==6 then a=get(out,px+3) end
                end
                put(rgba,dest,r) put(rgba,dest+1,g) put(rgba,dest+2,b) put(rgba,dest+3,a)
            end
            sy=sy+1
        end
        if y%32==31 then yieldStudio() end
    end
    return rgba,size
end

-- The only image source is the original GitHub file. No code is downloaded.
local logoImages = {}
local function brand(parent,x,y,size)
    local slot = box(parent,"Logo",x,y,size,size,BG,7)
    local fallback = label(slot,"Fallback",0,0,size,size,"S",math.floor(size*.74),WHITE,CENTRE,Enum.Font.GothamBlack)
    make("UIGradient",fallback,{Color=ColorSequence.new(CYAN,Color3.fromRGB(230,72,252)),Rotation=45})
    local icon = make("ImageLabel",slot,{
        Name="LogoImage",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
        Image="",ScaleType=Enum.ScaleType.Fit,ZIndex=2
    })
    logoImages[#logoImages+1] = {icon,fallback}
end
local loadedImage
onClose(function() if loadedImage then loadedImage:Destroy() loadedImage=nil end end)
local function loadLogo()
    if not alive then return end
    local ok,err = pcall(function()
        local raw = Http:GetAsync(LOGO_URL)
        if not alive then return end
        local rgba,n = decodeLogo(raw)
        if not alive then return end
        local size = Vector2.new(n,n)
        loadedImage = assert(game:GetService("AssetService"):CreateEditableImage({Size=size}),"No image memory")
        loadedImage:WritePixelsBuffer(Vector2.zero,size,rgba)
        for _,pair in ipairs(logoImages) do
            pair[1].ImageContent = Content.fromObject(loadedImage)
            pair[2].Visible = false
        end
    end)
    if not ok and alive then
        warn("[Smith's Hub] GitHub logo unavailable in this Studio session, showing S.",err)
    end
end

local gui = make("ScreenGui",nil,{
    Name = GUI_NAME, ResetOnSpawn = false, DisplayOrder = 9000,
    ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling
})
gui:SetAttribute("SmithsHubUI",true)
local function dispose()
    if not alive then return end
    alive = false
    for i=#cleaners,1,-1 do
        local ok,why = pcall(cleaners[i])
        if not ok then warn("[Smiths Hub]",why) end
    end
    for _,c in ipairs(connections) do c:Disconnect() end
    connections = {}
end
connect(gui.Destroying, dispose)
local unload = make("BindableFunction",gui,{Name = "UnloadStudioUI"})
unload.OnInvoke = function() dispose() return true end
local surface = box(gui, "Surface",0,0,0,0)
surface.Size = UDim2.fromScale(1,1)
local window = box(surface,"Window",0,0,WIDTH,HEIGHT,BG,12)
window.Active = true
local border = outline(window, ORANGE, 2)
local scale = make("UIScale",window,{Scale = 1})
local header = box(window, "Header",0,0,570,48)
header.Active = true
brand(header,12,7,34)
label(header,"Title",56,1,258,46,"SMITH'S HUB  |  "..VERSION,17,WHITE)
label(header,"Season",300,1,262,46,"CHRISTMAS 2026    /    STUDIO",12,GREY,RIGHT)
local minimise = button(window,"Minimise",580,9,30,29,"−",PANEL,WHITE,20)
local close = button(window,"Close",617,9,30,29,"×",RED,WHITE,20)
connect(close.Activated,function()
    dispose()
    gui:Destroy()
end)
local mini = button(surface,"Compact",16,110,52,52,"",BG)
mini.Visible = false
brand(mini,4,4,44)
local miniBorder = outline(mini,ORANGE,2)

local nav = box(window,"Tabs",16,55,628,39,DARK,8)
local movementTab = button(nav,"Movement",3,3,308,33,"MOVEMENT")
local eventTab = button(nav,"Christmas",317,3,308,33,"AUTO FARM")
local movement = box(window,"Movement",16,105,628,230)
local event = box(window,"Christmas",16,105,628,230)
local function setTab(onMovement)
    movement.Visible = onMovement
    event.Visible = not onMovement
    for _,b in ipairs({movementTab,eventTab}) do
        local on = (b == movementTab) == onMovement
        b.BackgroundColor3 = on and ORANGE or PANEL
        b.TextColor3 = on and BG or WHITE
    end
end
connect(movementTab.Activated, function() setTab(true) end)
connect(eventTab.Activated, function() setTab(false) end)
setTab(true)

-- One pointer at a time. End a drag even if the release is outside the GUI.
local mouse = Enum.UserInputType.MouseButton1
local touch = Enum.UserInputType.Touch
local drag
local function bindDrag(target, begin)
    connect(target.InputBegan, function(k)
        if drag or (k.UserInputType ~= mouse and k.UserInputType ~= touch) then return end
        local move, finish = begin(k.Position)
        if move then drag = {input = k, move = move, finish = finish} end
    end)
end
connect(UIS.InputChanged, function(k)
    if not drag then return end
    local mouseMove = drag.input.UserInputType == mouse and k.UserInputType == Enum.UserInputType.MouseMovement
    if k == drag.input or mouseMove then drag.move(k.Position) end
end)
connect(UIS.InputEnded, function(k)
    if not drag then return end
    if k == drag.input or (k.UserInputType == mouse and drag.input.UserInputType == mouse) then
        local finish = drag.finish
        drag = nil
        if finish and k.UserInputState ~= Enum.UserInputState.Cancel then finish() end
    end
end)
connect(UIS.WindowFocusReleased, function() drag = nil end)

local function place(frame,x,y)
    local room = surface.AbsoluteSize
    local w,h = 52,52
    if frame == window then w,h = WIDTH*scale.Scale, HEIGHT*scale.Scale end
    frame.Position = offset(math.clamp(x,0,math.max(0,room.X-w)), math.clamp(y,0,math.max(0,room.Y-h)))
end
local positioned = false
local function layout()
    local size = surface.AbsoluteSize
    if size.X < 1 or size.Y < 1 then return end
    scale.Scale = math.max(0.01, math.min(1, (size.X-10)/WIDTH, (size.Y-10)/HEIGHT))
    if positioned then
        place(window,window.Position.X.Offset,window.Position.Y.Offset)
    else
        place(window,(size.X-WIDTH*scale.Scale)/2,(size.Y-HEIGHT*scale.Scale)/2)
        positioned = true
    end
    place(mini,mini.Position.X.Offset,mini.Position.Y.Offset)
end
connect(surface:GetPropertyChangedSignal("AbsoluteSize"),layout)
local function compact(value)
    drag = nil
    mini.Visible = value
    window.Visible = not value
    layout()
end
local function movable(handle, destination)
    bindDrag(handle,function(start)
        local original = destination.Position
        local moved = false
        return function(p)
            local dx,dy = p.X-start.X, p.Y-start.Y
            if dx*dx+dy*dy > 25 then moved = true end
            if moved then place(destination, original.X.Offset+dx, original.Y.Offset+dy) end
        end, function()
            if destination == mini and not moved then compact(false) end
        end
    end)
end
movable(header,window)
movable(mini,mini)
connect(mini.Activated,function(k)
    if k and k.UserInputType ~= mouse and k.UserInputType ~= touch then compact(false) end
end)
connect(minimise.Activated,function() compact(true) end)
connect(UIS.InputBegan,function(k,processed)
    if processed or UIS:GetFocusedTextBox() then return end
    if k.KeyCode == Enum.KeyCode.RightShift then compact(window.Visible) end
end)

local function slider(x,key,title)
    local card = box(movement,key,x,0,308,193,DARK,10)
    label(card,"Name",16,11,209,26,title,15,WHITE)
    local value = label(card,"Value",220,11,72,26,"",16,ORANGE,RIGHT)
    local bar = box(card,"Track",20,59,268,8,LINE,4)
    local fill = box(bar,"Fill",0,0,0,8,ORANGE,4)
    local thumb = box(bar,"Thumb",0,-5,18,18,WHITE,9)
    local hit = box(card,"DragArea",8,44,292,38)
    hit.Active = true
    hit.ZIndex = 3
    label(card,"Minimum",16,79,90,16,"0.1×",12,GREY)
    label(card,"Maximum",202,79,90,16,"20.0×",12,GREY,RIGHT)
    local minus = button(card,"Minus",16,107,48,40,"−",PANEL,WHITE,22)
    local plus = button(card,"Plus",244,107,48,40,"+",PANEL,WHITE,21)
    local field = input(card,"Amount",74,107,160,40,18)
    local tip = label(card,"Hint",8,155,292,25,"",12,GREY,CENTRE,FONT)
    local units10 = 10
    local function set(n)
        units10 = math.clamp(math.floor(n+0.5),1,200)
        local ratio = (units10-1)/199
        local v = units10/10
        field.Text = string.format("%.1f",v)
        value.Text = field.Text.."×"
        fill.Size = UDim2.fromScale(ratio,1)
        thumb.Position = UDim2.new(ratio,-9,0,-5)
        C[key] = v
        gui:SetAttribute(key,v)
        tip.Text = "Type a multiplier or drag the slider"
        tip.TextColor3 = GREY
    end
    connect(minus.Activated,function() set(units10-1) end)
    connect(plus.Activated,function() set(units10+1) end)
    connect(field.FocusLost,function(_,k)
        if k and k.KeyCode == Enum.KeyCode.Escape then set(units10) return end
        local n = parseTenths(field.Text)
        set(n or units10)
        if not n then
            tip.Text = "Enter a number from 0.1 to 20.0"
            tip.TextColor3 = PALE_RED
        end
    end)
    bindDrag(hit,function(pos)
        local function move(p)
            local ratio = (p.X-bar.AbsolutePosition.X)/math.max(1,bar.AbsoluteSize.X)
            set(1+199*math.clamp(ratio,0,1))
        end
        move(pos)
        return move
    end)
    set(10)
    return function() set(10) end
end
local resetAccel = slider(0,"Acceleration","Acceleration Boost")
local resetGears = slider(320,"GearSpeed","Gear Speed Boost")
local carInfo = label(movement,"Status",6,198,459,30,"Waiting for a compatible vehicle",12,GREY,LEFT,FONT)
local reset = button(movement,"Reset",478,199,149,30,"Reset to 1.0×")
connect(reset.Activated,function() resetAccel() resetGears() end)
-- V15.4 movement controls. Bind only to the playtest driver's own interface.
-- The original tune is retained while seated, including reverse and neutral.
local function driver()
    local avatar = player.Character
    local humanoid = avatar and avatar:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return nil,nil,nil end
    return avatar,humanoid,humanoid.SeatPart
end

local function driveController()
    local fields = {"PeakTorque","IdleTorque","RedlineTorque","VVLTorque","E_Torque",
        "E_RedlineTorque","T_Efficiency","S_Efficiency","Horsepower","Torque","HPLimit"}
    local session,pending
    local retry=0
    local function numeric(v) return type(v)=="number" and math.abs(v)<math.huge end
    local function restore()
        pending=nil
        local previous=session
        session=nil
        if not previous then return end
        for key,value in pairs(previous.stock) do
            pcall(function() previous.tune[key]=value end)
        end
        for i,ratio in pairs(previous.forward) do
            pcall(function() previous.ratios[i]=ratio end)
        end
    end
    onClose(restore)
    local function interface(car)
        local fallback
        for _,node in ipairs(playerGui:GetDescendants()) do
            if node.Name=="A-Chassis Interface" then
                local values=node:FindFirstChild("Values")
                local ref=node:FindFirstChild("Car")
                if values and values:FindFirstChild("Gear") and values:FindFirstChild("RPM") then
                    if ref and ref:IsA("ObjectValue") then
                        if ref.Value==car then return values end
                    else
                        fallback=values
                    end
                end
            end
        end
        return fallback
    end
    local function bind(seat)
        if seat.Name~="DriveSeat" then carInfo.Text="Waiting for an A-Chassis driver seat" return end
        local car,module=seat.Parent,nil
        while car and car~=workspace do
            module=car:FindFirstChild("A-Chassis Tune")
            if module and module:IsA("ModuleScript") then break end
            car = car.Parent
        end
        if not car or car==workspace or not module then carInfo.Text="This vehicle has no A-Chassis tune" return end
        local values=interface(car)
        if not values then carInfo.Text="Waiting for the A-Chassis interface" return end
        local job={seat=seat}
        pending=job
        task.spawn(function()
            local ok,tune=pcall(require,module)
            if not alive or pending~=job then return end
            pending=nil
            if seat~=select(3,driver()) or not values.Parent or not module.Parent then return end
            if not ok or type(tune)~="table" or type(tune.Ratios)~="table"
                or (table.isfrozen and (table.isfrozen(tune) or table.isfrozen(tune.Ratios))) then
                carInfo.Text="Incompatible or read-only tune"
                return
            end
            local stock,forward,neutral={},{},false
            for _,name in ipairs(fields) do
                if numeric(tune[name]) then stock[name]=tune[name] end
            end
            for index,value in ipairs(tune.Ratios) do
                if not numeric(value) then return end
                if neutral then forward[index]=value elseif math.abs(value)<0.00001 then neutral=true end
            end
            if not next(stock) or not next(forward) then carInfo.Text="Unrecognised A-Chassis layout" return end
            if numeric(tune.SpeedLimit) then stock.SpeedLimit=tune.SpeedLimit end
            session={seat=seat,values=values,module=module,tune=tune,stock=stock,
                forward=forward,ratios=tune.Ratios,factor=1}
            carInfo.Text=car.Name:sub(1,32).."   /   A-Chassis"
        end)
    end
    local function readValue(folder,name,fallback)
        local obj=folder:FindFirstChild(name) or (fallback and folder:FindFirstChild(fallback))
        if obj and (obj:IsA("NumberValue") or obj:IsA("IntValue")) then return obj.Value end
        return 0
    end
    local function advance(dt)
        local _,_,seat=driver()
        local s=session
        if (pending and pending.seat~=seat) or (s and (s.seat~=seat or not s.module.Parent
            or not s.values.Parent or s.tune.Ratios~=s.ratios)) then
            restore()
            s=nil
            retry=0
        end
        if C.Acceleration==1 and C.GearSpeed==1 then
            if s or pending then restore() end
            carInfo.Text="Stock settings   /   Both multipliers at 1.0×"
            return
        end
        if not seat then carInfo.Text="Enter a compatible A-Chassis vehicle" return end
        if not s then
            retry=retry-dt
            if not pending and retry<=0 then retry=0.5 bind(seat) end
            return
        end
        local up=readValue(s.values,"Gear")>0 and readValue(s.values,"InputThrottle","Throttle")>0.05
            and readValue(s.values,"InputBrake","Brake")<0.1
        local target=up and C.Acceleration or 1
        s.factor=s.factor+(target-s.factor)*math.clamp(dt*8,0,1)
        for name,value in pairs(s.stock) do
            if name=="SpeedLimit" then
                s.tune[name]=value>0 and value*C.GearSpeed or value
            elseif name=="HPLimit" and value<=0 then
                s.tune[name]=value
            else
                s.tune[name]=value*s.factor
            end
        end
        for index,value in pairs(s.forward) do s.ratios[index]=value/C.GearSpeed end
    end
    return function(dt)
        local ok,why=pcall(advance,dt)
        if not ok then
            restore()
            retry=2
            carInfo.Text="Tune restored. Check Studio Output."
            warn("[Smith's Hub] Vehicle test",why)
        end
    end
end
local tickDrive=driveController()

-- AUTO FARM. Fixed Studio waypoints are independent of streamed models.
local metadata=box(event,"Progress",0,0,628,57,DARK,8)
local headline=label(metadata,"Counter",14,5,363,27,"Waiting for the quest counter",15,WHITE)
local remaining=label(metadata,"Remaining",379,5,235,27,"",12,GREY,RIGHT)
local track=box(metadata,"Track",14,38,600,7,LINE,4)
local bar=box(track,"Progress",0,0,0,7,CYAN,4)
local markerToggle=button(event,"VehicleESP",0,67,308,47,"Vehicle ESP    /    OFF",PANEL,WHITE,14)
local auto=button(event,"AutoDeliver",320,67,308,47,"Auto Deliver    /    OFF",PANEL,WHITE,14)
local message=label(event,"Status",4,118,620,30,"Ready. Start on foot with the quest active.",13,GREY,CENTRE,FONT)
local historyCard=box(event,"History",0,153,628,75,DARK,8)
label(historyCard,"Title",12,5,142,36,"Delivered IDs",13)
local history=input(historyCard,"Confirmed",137,8,476,32,13)
history.Text=writeIDs(marked,true)
history.TextTruncate=Enum.TextTruncate.AtEnd
history.ClipsDescendants=true
local originalIDs=writeIDs(marked)
gui:SetAttribute("CheckedIDs",originalIDs)
history.PlaceholderText="Optional • enter earlier IDs, e.g. 19, 21"
local note=label(historyCard,"Info",12,42,603,27,"",12,GREY,LEFT,FONT)
local function status(text,color)
    if alive then message.Text=text message.TextColor3=color or GREY end
end
local function questCount()
    local q=playerGui:FindFirstChild("EventQuest")
    local p=q and q:FindFirstChild("Panel")
    local body=p and p:FindFirstChild("Content")
    local obj=body and body:FindFirstChild("CollectedText")
    if obj and (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then
        return parseCounter(obj.Text)
    end
    return nil
end

local pins={}
local function removePin(id)
    local item=pins[id]
    if item then
        item.gui:Destroy()
        item.anchor:Destroy()
        pins[id]=nil
    end
end
local function clearPins()
    for i=1,TOTAL do removePin(i) end
end
onClose(clearPins)
local function addPin(id)
    local loc=spots[id]
    local pos=Vector3.new(loc[1],loc[2],loc[3])
    local anchor=make("Attachment",workspace.Terrain,{Name="StudioCarPoint"..id})
    anchor.WorldPosition=pos+Vector3.new(0,6,0)
    local tag=make("BillboardGui",playerGui,{
        Name="StudioVehicle"..id,Adornee=anchor,Size=offset(136,44),AlwaysOnTop=true,
        LightInfluence=0,MaxDistance=100000,Enabled=true
    })
    local badge=box(tag,"Badge",2,2,132,40,BG,8)
    badge.BackgroundTransparency=0.12
    outline(badge,ORANGE,1)
    label(badge,"Title",0,0,132,21,string.format("VEHICLE %02d",id),13,ORANGE,CENTRE)
    local distance=label(badge,"Distance",0,19,132,19,"",12,WHITE,CENTRE,FONT)
    pins[id]={anchor=anchor,gui=tag,text=distance,pos=pos}
end
local function updateDistances()
    if not C.ESP then return end
    local avatar=player.Character
    local root=avatar and avatar:FindFirstChild("HumanoidRootPart")
    for _,pin in pairs(pins) do
        pin.text.Text=root and string.format("%.0f studs",(root.Position-pin.pos).Magnitude) or "Location saved"
    end
end
local lastSeen
local function updateMarkers()
    for id=1,TOTAL do
        if C.ESP and not marked[id] and lastSeen~=TOTAL then
            if not pins[id] then addPin(id) end
        else removePin(id) end
    end
    markerToggle.Text=C.ESP and "Vehicle ESP    /    ON" or "Vehicle ESP    /    OFF"
    markerToggle.BackgroundColor3=C.ESP and ORANGE or PANEL
    markerToggle.TextColor3=C.ESP and BG or WHITE
    updateDistances()
end
local function refreshQuest()
    local n=questCount()
    if n and n~=lastSeen then
        local _,known=writeIDs(marked)
        if (lastSeen and n<lastSeen) or n<known then
            marked={}
            history.Text=""
            gui:SetAttribute("CheckedIDs","")
            status("Quest total decreased. Cleared the old ID list.",ORANGE)
        end
        lastSeen=n
        updateMarkers()
    end
    local _,total=writeIDs(marked)
    if lastSeen then
        headline.Text=string.format("Vehicles delivered: %d/%d", lastSeen,TOTAL)
        remaining.Text=n and string.format("%d remaining     •     %.0f%%",TOTAL-n,100*n/TOTAL) or "Last seen • waiting for quest"
        bar.Size=UDim2.fromScale(lastSeen/TOTAL,1)
        bar.BackgroundColor3=n and (n==TOTAL and MINT or CYAN) or ORANGE
    else
        headline.Text="Waiting for the quest counter"
        remaining.Text="Open the event panel"
    end
    if n==TOTAL then note.Text="All 30 deliveries confirmed by the quest counter."
    elseif n and n>total then
        note.Text=string.format("Missing %d delivered ID%s. Add them here to hide their markers.",n-total,n-total==1 and "" or "s")
    else
        note.Text=string.format("%d confirmed IDs    •    Markers clear after a verified delivery.",total)
    end
    return n
end
local function saveMarks()
    local ids=writeIDs(marked)
    history.Text=writeIDs(marked,true)
    gui:SetAttribute("CheckedIDs",ids)
    updateMarkers()
    refreshQuest()
end
local run
connect(history.FocusLost,function(_,k)
    if run or (k and k.KeyCode==Enum.KeyCode.Escape) then history.Text=writeIDs(marked,true) return end
    if history.Text==writeIDs(marked,true) then return end
    local ids=readIDs(history.Text)
    local n=questCount()
    local total=0
    if ids then local _,size=writeIDs(ids) total=size end
    if not ids or total>(n or 0) then
        history.Text=writeIDs(marked,true)
        status("Enter IDs 1–30, up to the number confirmed by the quest.",ORANGE)
        return
    end
    marked=ids
    saveMarks()
    status("ID list updated. The game counter is unchanged.",MINT)
end)
connect(markerToggle.Activated,function()
    C.ESP=not C.ESP
    updateMarkers()
end)

-- Native Studio integration test, scoped to its own test suite. Registration and
-- dispatch require Studio TestService. Never clear another developer's tests.
local function updateRunButton()
    auto.Text=not run and "Auto Deliver    /    OFF" or
        (run.cancelled and "Stopping…" or "Auto Deliver    /    ON")
    auto.BackgroundColor3=run and ORANGE or PANEL
    auto.TextColor3=run and BG or WHITE
    history.TextEditable=not run
end
local function dropKey(job)
    if not job or not job.keyDown then return true end
    local ok=pcall(function() job.input:SendKey(false,Enum.KeyCode.E,false) end)
    if ok then job.keyDown=false end
    return ok
end
local function stop(reason)
    if not run then return end
    run.cancelled=true
    if not dropKey(run) then warn("[Smith's Hub] Studio could not release the test input.") end
    if alive then
        status(reason or "Stopped. Unconfirmed markers retained.",ORANGE)
        updateRunButton()
    end
end
onClose(stop)
connect(player.CharacterRemoving,function() stop("Test stopped on respawn.") end)
connect(UIS.WindowFocusReleased,function()
    if run then stop("Studio lost focus. Delivery checks stopped.") end
end)

-- Use one parameterised test per Studio session. Drop its callback on
-- unload so the Studio registry does not keep the interface or avatar alive.
local function checkDelivery(test,context)
    local job=run
    if not (alive and job and job.id and job.armed and not job.cancelled) then
        context:Skip("This test needs an active Studio UI request.")
        return
    end
    local id=job.id
    job.armed=false
    local char,hum,seat=driver()
    local before=questCount()
    local function stillTesting()
        return alive and run==job and not job.cancelled and player.Character==char
            and Tests.Enabled and RunService:IsStudio() and hum and hum.Health>0
    end
    local function waitFor(seconds)
        local untilTime=os.clock()+seconds
        while os.clock()<untilTime do
            if not stillTesting() then return false end
            task.wait(math.min(0.05,math.max(0,untilTime-os.clock())))
        end
        return stillTesting()
    end
    local function failed(messageText)
        job.reason=messageText
        test:Check(false,true,messageText)
    end
    local function stage(line)
        status(("Car %02d    •    %s"):format(id,line),CYAN)
    end

    if not char or not hum or seat then return failed("Start on foot with an active character.") end
    if before==nil or before~=job.expected or before>=TOTAL then
        return failed("Quest total unavailable or changed before pickup.")
    end
    local events=workspace:FindFirstChild("EVENTS")
    local quest=events and events:FindFirstChild("Christmas 2026")
    if not quest then return failed("Christmas 2026 is not present in this test place.") end
    if not stillTesting() then return end
    test:Require(Tests.Enabled,true,"A Studio playtest must be active")
    local spot=spots[id]
    stage("Waiting at pickup")
    -- MoveTo uses the Studio test character's collision clearance.
    char:MoveTo(Vector3.new(spot[1],spot[2],spot[3]))
    if not waitFor(delayAtCar) then return end
    local props=quest:FindFirstChild("Props")
    local vehicle=props and props:FindFirstChild(tostring(id))
    if not vehicle or not vehicle:IsA("Model") then
        job.skipped=true
        context:Skip("No vehicle here. The marker stays available.")
        return
    end
    local expectedSeat=vehicle:FindFirstChild("DriveSeat",true)
    if not expectedSeat or not expectedSeat:IsA("VehicleSeat") or expectedSeat.Occupant then
        return failed("The test vehicle has no available driver seat.")
    end
    if UIS:GetFocusedTextBox() or UIS:IsKeyDown(Enum.KeyCode.E) or hum.SeatPart then
        return failed("Clear keyboard focus and start on foot.")
    end
    if questCount()~=before then return failed("Counter changed before entry.") end
    stage("Holding E for 2 seconds")
    job.input:SendKey(true,Enum.KeyCode.E,false)
    job.keyDown=true
    local held=waitFor(holdTime)
    if not dropKey(job) then return failed("Studio did not release E.") end
    if not held or not waitFor(waitOnceSeated) then return end
    if hum.SeatPart~=expectedSeat or expectedSeat.Occupant~=hum or not expectedSeat:IsDescendantOf(vehicle) then
        return failed("Entry was not confirmed in the expected seat.")
    end
    if questCount()~=before then return failed("Counter changed before drop-off.") end
    test:Require(hum.SeatPart==expectedSeat,true,"Check the Studio driver seat")
    stage("Checking delivery total")
    local pivot=vehicle:GetPivot()
    vehicle:PivotTo(CFrame.new(depot[1],depot[2],depot[3])*pivot.Rotation)
    if not waitFor(delayAtDepot) then return end
    local after=questCount()
    -- The nominal delay is 2 s. Allow a late UI to recover without
    -- starting a second test or crediting a subsequent car by mistake.
    local deadline=os.clock()+4
    while (after==nil or after==before) and os.clock()<deadline do
        if not waitFor(0.1) then return end
        after=questCount()
    end
    if not stillTesting() then return end
    if after~=before+1 then
        return failed("Expected exactly one more delivery. Check the counter.")
    end
    test:Check(after,before+1,"Exactly one quest delivery")
    job.confirmed=after
end
local deliveryTest
local function setupChecks()
    assert(Tests.Enabled,"TestService requires a running Studio playtest")
    local suiteName="SmithsHub_Client_"..Http:GenerateGUID(false)
    local suite=Tests:RegisterSuite(suiteName,{TimeoutSec=30})
    local dispatch=checkDelivery
    onClose(function() dispatch=nil end)
    deliveryTest=suite:RegisterTest("Christmas delivery",function(test,context)
        if dispatch then return dispatch(test,context) end
        context:Skip("The Studio panel has been unloaded.")
    end)
end
local function beginChecks()
    if not alive then return end
    local start=refreshQuest()
    if not start then status("Open the event panel so the counter can be read.",ORANGE) return end
    if start==TOTAL then status("All 30 vehicles have already been delivered.",MINT) return end
    local avatar,hum,seat=driver()
    if not avatar or not hum or seat then status("Start the check on foot.",ORANGE) return end
    local ok,value=pcall(function()
        if not deliveryTest then setupChecks() end
        return UIS:CreateVirtualInput()
    end)
    if not alive or run then return end
    if not ok or not value then
        warn("[Smith's Hub] Studio test services unavailable",value)
        status("Studio testing input unavailable. See Output.",ORANGE)
        return
    end
    local job={expected=start,input=value,cancelled=false,keyDown=false}
    run=job
    updateRunButton()
    task.spawn(function()
        local success,problem=pcall(function()
            for id=1,TOTAL do
                if not alive or run~=job or job.cancelled or job.expected==TOTAL then break end
                if not marked[id] then
                    job.id,job.skipped,job.confirmed,job.reason=id,false,nil,nil
                    job.armed=true
                    local result=Tests:RunTestsAsync({TestId=deliveryTest.TestId})
                    job.armed=false
                    dropKey(job)
                    if job.cancelled or not alive or run~=job then break end
                    if job.confirmed==job.expected+1 and result.Status==Enum.TestRunStatus.Pass then
                        job.expected=job.confirmed
                        marked[id]=true
                        saveMarks()
                    elseif not job.skipped then
                        status(("Car %02d    •    %s"):format(id,job.reason or "Test failed. See Output."),ORANGE)
                        return
                    end
                end
            end
            if not job.cancelled then
                if job.expected==TOTAL then status("Quest complete. All 30 deliveries confirmed.",MINT)
                else status("Pass finished. Unconfirmed locations are still marked.",ORANGE) end
            end
        end)
        job.armed=false
        dropKey(job)
        if run==job then
            run=nil
            if alive then
                updateRunButton()
                if not success then
                    status("Studio stopped the test. Check Output.",ORANGE)
                    warn("[Smith's Hub] Delivery test",problem)
                end
            end
        end
    end)
end
connect(auto.Activated,function()
    if run then stop() else beginChecks() end
end)

-- V15.4-style intro. The counter is already active while the animation plays.
local welcome = button(window,"WelcomeOverlay",0,0,WIDTH,HEIGHT,"",BG)
welcome.AutoButtonColor = false
welcome.ZIndex = 10
brand(welcome,286,48,88)
label(welcome,"Welcome",0,146,WIDTH,39,"WELCOME TO SMITH'S HUB",25,WHITE,CENTRE)
label(welcome,"Event",0,191,WIDTH,24,"YOUNG STREET, ONTARIO    /    CHRISTMAS 2026",13,CYAN,CENTRE)
local line = box(welcome,"Line",150,246,360,5,PANEL,3)
local sweep = box(line,"Sweep",0,0,0,5,ORANGE,3)
label(welcome,"Skip",0,271,WIDTH,27,"Click to skip",12,GREY,CENTRE,FONT)
local function reveal()
    welcome.Visible = false
end
connect(welcome.Activated,reveal)
if WELCOME_SECONDS <= 0 then reveal() end

local elapsed, refresh, animation = 0,0,0
connect(RunService.Heartbeat,function(dt)
    if not alive then return end
    if gui.Parent ~= playerGui then dispose() return end
    tickDrive(dt)
    elapsed, refresh, animation = elapsed+dt, refresh+dt, animation+dt
    if refresh >= 0.25 then
        refresh = refresh % 0.25
        refreshQuest()
        updateDistances()
    end
    if animation >= 1/24 then
        animation = 0
        local rgb = Color3.fromHSV((elapsed*0.08+0.075)%1,0.78,1)
        if mini.Visible then miniBorder.Color = rgb else border.Color = rgb end
        if welcome.Visible then
            local f = math.min(1,elapsed/math.max(0.01,WELCOME_SECONDS))
            sweep.Size = UDim2.fromScale(f,1)
            sweep.BackgroundColor3 = rgb
            if f >= 1 then reveal() end
        end
    end
end)
gui.Parent = playerGui
layout()
refreshQuest()
updateMarkers()
updateRunButton()
task.spawn(loadLogo)
