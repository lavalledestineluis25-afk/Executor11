--[[
    DH Executor  v1.0   -   a script editor, runner and console made of Lua
    (a companion to the DH UI library; it also works on its own)

    local Executor = loadstring(game:HttpGet("https://.../DHExecutor_v1.lua"))()
    local Exec = Executor.new({
        Library = Library,            -- optional: your DH UI library (uses its themes + Lucide icons)
        Theme = "Black",              -- Black, BlackOrg, Crimson, Violet, Ocean, Emerald, Rose, Sunset, Gold, Cyber
        Title = "DH Executor",
        Folder = "DHUI/Executor",     -- where scripts / settings / the last session are saved (needs writefile)
        ToggleKey = Enum.KeyCode.Insert,
        Width = 720, Height = 430,
        StartVisible = true,
    })

    Exec:Show()  Exec:Hide()  Exec:Toggle()  Exec:Destroy()
    Exec:Run(code, name)        -- run code through the console
    Exec:Log("print" | "warn" | "error" | "info", text)
    Exec:OpenScript(name, code) -- open code in a new editor tab
    Exec:SetTheme(name)  Exec:SetToggleKey(key)  Exec:ClearConsole()

    In the editor:   Ctrl+Enter / F5 run   Ctrl+S save   Ctrl+F find   Ctrl+N new tab   Ctrl+W close tab   Ctrl+L clear console
    Inside scripts:  print / warn go to the console,  clear() clears it,  globals you set stay set between runs.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local HttpService = game:GetService("HttpService")
local LogService = game:GetService("LogService")
local CoreGui = game:GetService("CoreGui")

local Executor = {Version = "1.0"}
Executor.__index = Executor

local DEFAULT_FOLDER = "DHUI/Executor"
local MAX_CONSOLE_LINES = 400
local MAX_HISTORY = 40
local HIGHLIGHT_LIMIT = 60000      -- bigger scripts are shown without live highlighting

local function rgb(r, g, b)
    return Color3.fromRGB(r, g, b)
end

---------------------------------------------------------------------
-- themes (used when no DH UI library is passed in) + semantic colors
---------------------------------------------------------------------
local THEMES = {
    Black = {
        Background = rgb(10, 10, 13), Topbar = rgb(14, 14, 18), Section = rgb(17, 17, 22), Element = rgb(23, 23, 30),
        ElementHover = rgb(33, 33, 42), Stroke = rgb(44, 44, 58), Accent = rgb(112, 140, 255), Accent2 = rgb(160, 124, 255),
        OnAccent = rgb(255, 255, 255), Text = rgb(232, 234, 242), SubText = rgb(128, 134, 156),
    },
    BlackOrg = {
        Background = rgb(0, 0, 0), Topbar = rgb(0, 0, 0), Section = rgb(0, 0, 0), Element = rgb(10, 10, 10),
        ElementHover = rgb(22, 22, 22), Stroke = rgb(36, 36, 36), Accent = rgb(255, 255, 255), Accent2 = rgb(255, 255, 255),
        OnAccent = rgb(0, 0, 0), Text = rgb(255, 255, 255), SubText = rgb(150, 150, 150),
    },
    Crimson = {
        Background = rgb(11, 5, 7), Topbar = rgb(18, 8, 11), Section = rgb(22, 10, 13), Element = rgb(32, 14, 19),
        ElementHover = rgb(48, 20, 27), Stroke = rgb(92, 34, 46), Accent = rgb(236, 60, 88), Accent2 = rgb(255, 128, 92),
        OnAccent = rgb(255, 255, 255), Text = rgb(250, 236, 240), SubText = rgb(178, 128, 140),
    },
    Violet = {
        Background = rgb(8, 6, 16), Topbar = rgb(14, 10, 26), Section = rgb(18, 13, 32), Element = rgb(27, 20, 46),
        ElementHover = rgb(40, 30, 68), Stroke = rgb(72, 54, 120), Accent = rgb(150, 96, 255), Accent2 = rgb(206, 120, 255),
        OnAccent = rgb(255, 255, 255), Text = rgb(240, 236, 252), SubText = rgb(146, 134, 184),
    },
    Ocean = {
        Background = rgb(4, 9, 18), Topbar = rgb(8, 15, 27), Section = rgb(9, 18, 32), Element = rgb(14, 27, 46),
        ElementHover = rgb(22, 42, 72), Stroke = rgb(36, 72, 120), Accent = rgb(56, 152, 255), Accent2 = rgb(80, 220, 255),
        OnAccent = rgb(255, 255, 255), Text = rgb(236, 244, 253), SubText = rgb(130, 156, 190),
    },
    Emerald = {
        Background = rgb(4, 13, 9), Topbar = rgb(8, 20, 14), Section = rgb(9, 24, 17), Element = rgb(14, 36, 26),
        ElementHover = rgb(22, 56, 40), Stroke = rgb(36, 100, 70), Accent = rgb(52, 214, 128), Accent2 = rgb(150, 240, 100),
        OnAccent = rgb(4, 20, 10), Text = rgb(236, 252, 242), SubText = rgb(126, 176, 150),
    },
    Rose = {
        Background = rgb(16, 6, 12), Topbar = rgb(24, 9, 18), Section = rgb(28, 10, 21), Element = rgb(40, 16, 30),
        ElementHover = rgb(62, 24, 46), Stroke = rgb(110, 44, 82), Accent = rgb(255, 92, 170), Accent2 = rgb(255, 150, 205),
        OnAccent = rgb(255, 255, 255), Text = rgb(253, 238, 246), SubText = rgb(190, 136, 164),
    },
    Sunset = {
        Background = rgb(16, 8, 4), Topbar = rgb(24, 12, 7), Section = rgb(28, 14, 8), Element = rgb(40, 21, 12),
        ElementHover = rgb(62, 34, 18), Stroke = rgb(112, 58, 30), Accent = rgb(255, 128, 40), Accent2 = rgb(255, 196, 70),
        OnAccent = rgb(30, 12, 0), Text = rgb(253, 242, 232), SubText = rgb(190, 150, 120),
    },
    Gold = {
        Background = rgb(13, 11, 4), Topbar = rgb(21, 18, 7), Section = rgb(25, 21, 8), Element = rgb(36, 30, 12),
        ElementHover = rgb(56, 47, 18), Stroke = rgb(104, 86, 30), Accent = rgb(255, 200, 50), Accent2 = rgb(255, 236, 130),
        OnAccent = rgb(24, 18, 0), Text = rgb(252, 248, 232), SubText = rgb(186, 172, 126),
    },
    Cyber = {
        Background = rgb(5, 6, 14), Topbar = rgb(10, 10, 22), Section = rgb(13, 12, 28), Element = rgb(20, 18, 40),
        ElementHover = rgb(32, 28, 64), Stroke = rgb(60, 52, 120), Accent = rgb(0, 238, 255), Accent2 = rgb(255, 60, 220),
        OnAccent = rgb(0, 10, 16), Text = rgb(238, 250, 255), SubText = rgb(140, 150, 190),
    },
}
local THEME_ORDER = {"Black", "BlackOrg", "Crimson", "Violet", "Ocean", "Emerald", "Rose", "Sunset", "Gold", "Cyber"}

local SEMANTIC = {
    Success = rgb(92, 214, 130), Warning = rgb(255, 196, 80), Error = rgb(255, 98, 98),
}

-- colors of the code (the same in every theme)
local SYN = {
    keyword = "#c678dd", builtin = "#56b6c2", string = "#98c379", number = "#d19a66", comment = "#5c6a80",
    func = "#61afef", funcdef = "#e5c07b", op = "#aab2c0", punct = "#8a92a6",
}

---------------------------------------------------------------------
-- a few Lucide icons (used when no DH UI library is passed in)
---------------------------------------------------------------------
local ICONS = {
    ["play"] = "rbxassetid://109039889229614",
    ["square"] = "rbxassetid://107410263353142",
    ["circle-stop"] = "rbxassetid://136296306672720",
    ["trash-2"] = "rbxassetid://117439689014882",
    ["save"] = "rbxassetid://112400162486605",
    ["folder-open"] = "rbxassetid://113494038068082",
    ["copy"] = "rbxassetid://135359646165693",
    ["clipboard-paste"] = "rbxassetid://110434479988386",
    ["search"] = "rbxassetid://91945241943601",
    ["x"] = "rbxassetid://77236530693648",
    ["plus"] = "rbxassetid://125345744382215",
    ["settings"] = "rbxassetid://133220441796193",
    ["file-text"] = "rbxassetid://137500879695259",
    ["history"] = "rbxassetid://79033288810835",
    ["terminal"] = "rbxassetid://126365458678145",
    ["link"] = "rbxassetid://91337265184176",
    ["eraser"] = "rbxassetid://87620745097900",
    ["menu"] = "rbxassetid://96553995054331",
    ["check"] = "rbxassetid://93912665739148",
    ["pencil"] = "rbxassetid://99130927275468",
    ["file-plus"] = "rbxassetid://98643056751396",
    ["list-checks"] = "rbxassetid://118587692416092",
    ["minus"] = "rbxassetid://94928568214894",
    ["chevron-down"] = "rbxassetid://117180161825809",
    ["chevron-right"] = "rbxassetid://88401619016130",
    ["chevrons-down"] = "rbxassetid://72887284340313",
    ["funnel"] = "rbxassetid://106376006166648",
    ["download"] = "rbxassetid://91190904673424",
    ["refresh-cw"] = "rbxassetid://95894749312708",
    ["type"] = "rbxassetid://100309040972104",
    ["globe"] = "rbxassetid://92212450589588",
    ["file-code"] = "rbxassetid://131393077932985",
    ["scroll-text"] = "rbxassetid://95298693214604",
    ["bug"] = "rbxassetid://84630028414530",
    ["zap"] = "rbxassetid://124496590373771",
    ["triangle-alert"] = "rbxassetid://124509031427373",
    ["circle-x"] = "rbxassetid://88505630454141",
    ["info"] = "rbxassetid://126633647239092",
    ["circle-check"] = "rbxassetid://138308485898114",
    ["panel-left"] = "rbxassetid://117883251448874",
    ["panel-left-close"] = "rbxassetid://108143682326223",
    ["wand-sparkles"] = "rbxassetid://107072792831504",
    ["grip"] = "rbxassetid://89523786391090",
    ["code"] = "rbxassetid://113882494754985",
    ["maximize-2"] = "rbxassetid://131246110913732",
    ["bookmark"] = "rbxassetid://137563418751591",
}

---------------------------------------------------------------------
-- small helpers
---------------------------------------------------------------------
local function create(class, props, children)
    local inst = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then
            parent = v
        else
            inst[k] = v
        end
    end
    for _, c in ipairs(children or {}) do
        c.Parent = inst
    end
    if parent then
        inst.Parent = parent
    end
    return inst
end

local function tween(obj, props, t, style, dir)
    local tw = TweenService:Create(obj, TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function corner(r)
    return create("UICorner", {CornerRadius = UDim.new(0, r or 6)})
end

local function padding(l, t, r, b)
    return create("UIPadding", {
        PaddingLeft = UDim.new(0, l or 0), PaddingTop = UDim.new(0, t or l or 0),
        PaddingRight = UDim.new(0, r or l or 0), PaddingBottom = UDim.new(0, b or t or l or 0),
    })
end

local function hex(c)
    return string.format("#%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function esc(s)
    s = string.gsub(s, "&", "&amp;")
    s = string.gsub(s, "<", "&lt;")
    s = string.gsub(s, ">", "&gt;")
    s = string.gsub(s, '"', "&quot;")
    s = string.gsub(s, "'", "&apos;")
    return s
end

local function safeCall(fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        warn("[DH Executor] " .. tostring(err))
    end
    return ok
end

local function guiParent()
    local ok, ui = pcall(function()
        if type(gethui) == "function" then
            return gethui()
        end
    end)
    if ok and ui then
        return ui
    end
    local ok2 = pcall(function()
        return CoreGui.Name
    end)
    if ok2 then
        return CoreGui
    end
    return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function screenSize()
    local cam = workspace.CurrentCamera
    if cam then
        return cam.ViewportSize
    end
    return Vector2.new(1280, 720)
end

---------------------------------------------------------------------
-- file helpers (only work in executors that have writefile and friends)
---------------------------------------------------------------------
local FS = {}

function FS.available()
    return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
        and type(makefolder) == "function" and type(isfolder) == "function" and type(listfiles) == "function"
end

function FS.ensure(dir)
    local built = ""
    for part in string.gmatch(dir, "[^/\\]+") do
        built = built == "" and part or (built .. "/" .. part)
        local ok, exists = pcall(isfolder, built)
        if ok and not exists then
            pcall(makefolder, built)
        end
    end
end

function FS.write(path, data)
    return (pcall(writefile, path, data))
end

function FS.read(path)
    local ok, data = pcall(readfile, path)
    if ok then
        return data
    end
    return nil
end

function FS.exists(path)
    local ok, v = pcall(isfile, path)
    return ok and v
end

function FS.list(dir)
    local ok, list = pcall(listfiles, dir)
    if ok and type(list) == "table" then
        return list
    end
    return {}
end

function FS.delete(path)
    if type(delfile) == "function" then
        return (pcall(delfile, path))
    end
    return false
end

local function baseName(path)
    return string.match(path, "([^/\\]+)$") or path
end

local function cleanName(name)
    name = string.gsub(tostring(name or ""), "[^%w%-%._ ]", "_")
    name = string.gsub(name, "^%s+", "")
    name = string.gsub(name, "%s+$", "")
    if name == "" then
        name = "script"
    end
    return name
end

---------------------------------------------------------------------
-- Lua syntax highlighter  (returns RichText)
---------------------------------------------------------------------
local function set(list)
    local t = {}
    for _, v in ipairs(list) do
        t[v] = true
    end
    return t
end

local KEYWORDS = set({
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil", "not", "or",
    "repeat", "return", "then", "true", "until", "while", "continue",
})

local BUILTINS = set({
    "print", "warn", "error", "assert", "pcall", "xpcall", "pairs", "ipairs", "next", "select", "type", "typeof", "tostring",
    "tonumber", "require", "loadstring", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal", "rawlen", "unpack",
    "game", "workspace", "script", "shared", "_G", "_VERSION", "Instance", "Vector3", "Vector2", "CFrame", "Color3", "UDim2",
    "UDim", "Enum", "Ray", "Region3", "TweenInfo", "BrickColor", "NumberSequence", "NumberRange", "ColorSequence", "Random",
    "Rect", "task", "math", "string", "table", "os", "coroutine", "utf8", "debug", "bit32", "wait", "spawn", "delay", "tick",
    "time", "getgenv", "getfenv", "setfenv", "getrenv", "getrawmetatable", "setreadonly", "isreadonly", "hookfunction",
    "hookmetamethod", "newcclosure", "checkcaller", "clonefunction", "getconnections", "firesignal", "fireclickdetector",
    "fireproximityprompt", "firetouchinterest", "request", "http_request", "setclipboard", "getclipboard", "writefile",
    "readfile", "isfile", "isfolder", "makefolder", "listfiles", "delfile", "appendfile", "identifyexecutor", "gethui",
    "getinstances", "getnilinstances", "queue_on_teleport", "clear",
})

function Executor.Highlight(code, plainColor)
    local out, n = {}, 0
    local function push(text, color)
        if text == "" then
            return
        end
        n = n + 1
        if color then
            out[n] = '<font color="' .. color .. '">' .. esc(text) .. "</font>"
        else
            out[n] = esc(text)
        end
    end

    local len = #code
    local i = 1
    local prevSig = ""         -- last significant token
    local prevMember = false   -- previous token was "." or ":" (member access)
    local fnState = 0          -- 0 none, 1 after "function", 2 after a name part, 3 after "." / ":" in a function name

    while i <= len do
        local c = string.sub(code, i, i)
        local ws = string.match(code, "^%s+", i)
        if ws then
            push(ws, nil)
            i = i + #ws
        elseif string.sub(code, i, i + 1) == "--" then
            local eqs = string.match(code, "^%-%-%[(=*)%[", i)
            local j
            if eqs then
                local _, e2 = string.find(code, "]" .. eqs .. "]", i, true)
                j = e2 or len
            else
                j = (string.find(code, "\n", i, true) or (len + 1)) - 1
            end
            push(string.sub(code, i, j), SYN.comment)
            i = j + 1
            fnState, prevMember = 0, false
        elseif c == '"' or c == "'" then
            local j = i + 1
            local closed = false
            while j <= len do
                local d = string.sub(code, j, j)
                if d == "\\" then
                    j = j + 2
                elseif d == c then
                    closed = true
                    break
                elseif d == "\n" then
                    break
                else
                    j = j + 1
                end
            end
            local e = closed and j or (j - 1)
            if e > len then
                e = len
            end
            push(string.sub(code, i, e), SYN.string)
            i = e + 1
            prevSig, prevMember, fnState = "str", false, 0
        elseif c == "[" and string.match(code, "^%[=*%[", i) then
            local eqs = string.match(code, "^%[(=*)%[", i)
            local _, e2 = string.find(code, "]" .. eqs .. "]", i + #eqs + 2, true)
            local e = e2 or len
            push(string.sub(code, i, e), SYN.string)
            i = e + 1
            prevSig, prevMember, fnState = "str", false, 0
        elseif string.match(c, "%d") or (c == "." and string.match(code, "^%.%d", i)) then
            local num = string.match(code, "^0[xX][%x_]+", i)
                or string.match(code, "^0[bB][01_]+", i)
                or string.match(code, "^%d[%d_]*%.?[%d_]*[eE][%+%-]?%d+", i)
                or string.match(code, "^%.%d[%d_]*[eE][%+%-]?%d+", i)
                or string.match(code, "^%d[%d_]*%.?[%d_]*", i)
                or string.match(code, "^%.%d[%d_]*", i)
                or c
            push(num, SYN.number)
            i = i + #num
            prevSig, prevMember, fnState = "num", false, 0
        elseif string.match(c, "[%a_]") then
            local word = string.match(code, "^[%a_][%w_]*", i)
            local after = string.match(code, "^%s*(.)", i + #word)
            local color
            if fnState == 1 or fnState == 3 then
                color = SYN.funcdef
                fnState = 2
            elseif prevMember then
                if after == "(" or after == '"' or after == "'" or after == "{" then
                    color = SYN.func
                end
                fnState = 0
            elseif KEYWORDS[word] then
                color = SYN.keyword
                fnState = (word == "function") and 1 or 0
            elseif BUILTINS[word] then
                color = SYN.builtin
                fnState = 0
            elseif after == "(" or after == '"' or after == "'" then
                color = SYN.func
                fnState = 0
            else
                fnState = 0
            end
            push(word, color)
            i = i + #word
            prevSig, prevMember = word, false
        else
            local op = string.match(code, "^%.%.%.", i)
                or string.match(code, "^[=~<>]=", i)
                or string.match(code, "^%.%.", i)
                or string.match(code, "^//", i)
                or string.match(code, "^::", i)
                or string.match(code, "^[%+%-%*/%%%^]=", i)
                or c
            local color = SYN.punct
            if string.find("+-*/%^#=~<>&|", string.sub(op, 1, 1), 1, true) or op == ".." or op == "..." then
                color = SYN.op
            end
            push(op, color)
            i = i + #op
            if op == "." or op == ":" then
                prevMember = true
                if fnState == 2 then
                    fnState = 3
                else
                    fnState = 0
                end
            else
                prevMember = false
                fnState = 0
            end
            prevSig = op
        end
    end
    return table.concat(out)
end

---------------------------------------------------------------------
-- text helpers for the editor (pure functions, easy to test)
---------------------------------------------------------------------
-- indentation for the line that follows `prevLine`
function Executor.IndentFor(prevLine)
    local indent = string.match(prevLine, "^[ ]*") or ""
    local code = string.gsub(prevLine, "%-%-.*$", "")
    code = string.match(code, "^%s*(.-)%s*$") or ""
    local opens = string.match(code, "%f[%w]then$") or string.match(code, "%f[%w]do$") or string.match(code, "%f[%w]else$")
        or string.match(code, "%f[%w]repeat$") or string.match(code, "[%({%[]$")
        or (string.find(code, "%f[%w]function%f[%W]") and string.match(code, "%)$"))
    if opens then
        return indent .. "    "
    end
    return indent
end

-- 1-based character index -> line number and 0-based column
function Executor.IndexToLineCol(text, idx)
    local before = string.sub(text, 1, math.max(idx - 1, 0))
    local _, nl = string.gsub(before, "\n", "")
    local lastNl = string.match(before, ".*\n()") or 1
    return nl + 1, (idx - lastNl)
end

-- first character index of line `n`
function Executor.LineStart(text, n)
    if n <= 1 then
        return 1
    end
    local idx, line = 1, 1
    while line < n do
        local nl = string.find(text, "\n", idx, true)
        if not nl then
            return #text + 1
        end
        idx = nl + 1
        line = line + 1
    end
    return idx
end

-- find `query` in `text`, plain, optional case-insensitive / backwards. returns start, end
function Executor.Find(text, query, from, caseSensitive, backwards)
    if query == "" then
        return nil
    end
    local hay, needle = text, query
    if not caseSensitive then
        hay, needle = string.lower(text), string.lower(query)
    end
    if backwards then
        local last, init = nil, 1
        while true do
            local s, e = string.find(hay, needle, init, true)
            if not s or s >= from then
                break
            end
            last = {s, e}
            init = s + 1
        end
        if last then
            return last[1], last[2]
        end
        -- wrap around
        init = from
        while true do
            local s, e = string.find(hay, needle, init, true)
            if not s then
                break
            end
            last = {s, e}
            init = s + 1
        end
        if last then
            return last[1], last[2]
        end
        return nil
    end
    local s, e = string.find(hay, needle, from, true)
    if not s and from > 1 then
        s, e = string.find(hay, needle, 1, true)
    end
    return s, e
end

function Executor.ReplaceAll(text, query, replacement, caseSensitive)
    if query == "" then
        return text, 0
    end
    local hay, needle = text, query
    if not caseSensitive then
        hay, needle = string.lower(text), string.lower(query)
    end
    local out, init, count = {}, 1, 0
    while true do
        local s, e = string.find(hay, needle, init, true)
        if not s then
            break
        end
        out[#out + 1] = string.sub(text, init, s - 1)
        out[#out + 1] = replacement
        init = e + 1
        count = count + 1
    end
    out[#out + 1] = string.sub(text, init)
    return table.concat(out), count
end

-- parses "name:12: message" style errors
function Executor.ParseErrorLine(msg)
    local chunk, line = string.match(msg, "^%[?string \"?([^\"%]:]+)\"?%]?:(%d+):")
    if not chunk then
        chunk, line = string.match(msg, "^([^:\n]+):(%d+):")
    end
    if chunk and line then
        return chunk, tonumber(line)
    end
    return nil
end

---------------------------------------------------------------------
-- UI building blocks
---------------------------------------------------------------------
local OPENERS = {["("] = ")", ["["] = "]", ["{"] = "}", ['"'] = '"', ["'"] = "'"}
local CLOSERS = {[")"] = true, ["]"] = true, ["}"] = true, ['"'] = true, ["'"] = true}

function Executor:Themed(fn)
    fn()
    table.insert(self.Painters, fn)
end

function Executor:Icon(name)
    local lib = self.Library
    if lib and type(lib.GetIcon) == "function" then
        local ok, id = pcall(lib.GetIcon, lib, name)
        if ok and id then
            return id
        end
    end
    return ICONS[name] or ""
end

function Executor:_setPalette(name)
    local lib = self.Library
    local base = (lib and type(lib.Themes) == "table" and lib.Themes[name]) or THEMES[name] or THEMES.Black
    local C = {}
    for _, key in ipairs({"Background", "Topbar", "Section", "Element", "ElementHover", "Stroke", "Accent", "Accent2", "OnAccent", "Text", "SubText"}) do
        C[key] = base[key] or THEMES.Black[key]
    end
    C.Success = SEMANTIC.Success
    C.Warning = SEMANTIC.Warning
    C.Error = SEMANTIC.Error
    C.Info = C.Accent
    self.C = C
    self.ThemeName = name
end

function Executor:ThemeNames()
    local lib = self.Library
    if lib and type(lib.GetThemes) == "function" then
        local ok, list = pcall(lib.GetThemes, lib)
        if ok and type(list) == "table" and #list > 0 then
            return list
        end
    end
    return THEME_ORDER
end

function Executor:Connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(self.Connections, c)
    return c
end

-- small message at the bottom of the window
function Executor:Toast(text, kind)
    local U = self.UI
    if not U or not U.ToastHost then
        return
    end
    local color = (kind == "error" and self.C.Error) or (kind == "warn" and self.C.Warning) or (kind == "success" and self.C.Success) or self.C.Accent
    local t = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 20), Size = UDim2.fromOffset(10, 28),
        AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = self.C.Element, BorderSizePixel = 0, ZIndex = 60, Parent = U.ToastHost,
    }, {
        corner(8),
        create("UIStroke", {Color = color, Transparency = 0.35, Thickness = 1}),
        padding(12, 0, 12, 0),
    })
    create("TextLabel", {
        Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = tostring(text),
        Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = self.C.Text, ZIndex = 61, Parent = t,
    })
    tween(t, {Position = UDim2.new(0.5, 0, 1, -14)}, 0.28, Enum.EasingStyle.Back)
    task.delay(2.2, function()
        if t.Parent then
            local tw = tween(t, {Position = UDim2.new(0.5, 0, 1, 24)}, 0.22)
            tw.Completed:Connect(function()
                t:Destroy()
            end)
        end
    end)
end

-- generic button. Style: "primary" | "ghost" | "danger" | "flat".  Toggle = true makes it an on/off button.
function Executor:_button(parent, o)
    local style = o.Style or "ghost"
    local z = o.ZIndex or 2
    local b = create("TextButton", {
        Name = o.Name or "Button", AutoButtonColor = false, Text = "", BorderSizePixel = 0,
        Size = o.Size or UDim2.fromOffset(80, 28), Position = o.Position or UDim2.new(),
        AnchorPoint = o.AnchorPoint or Vector2.new(), LayoutOrder = o.LayoutOrder or 0, ZIndex = z, Parent = parent,
    }, {corner(o.Radius or 6)})
    local content = create("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = b}, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })
    local icon, text
    local isz = o.IconSize or 15
    if o.Icon then
        icon = create("ImageLabel", {
            Size = UDim2.fromOffset(isz, isz), BackgroundTransparency = 1, Image = self:Icon(o.Icon), LayoutOrder = 1,
            ScaleType = Enum.ScaleType.Fit, ZIndex = z + 2, Parent = content,
        })
    end
    if o.Text and o.Text ~= "" then
        text = create("TextLabel", {
            Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = o.Text,
            Font = Enum.Font.GothamMedium, TextSize = o.TextSize or 12, LayoutOrder = 2, ZIndex = z + 2, Parent = content,
        })
    end
    local btn = {Button = b, Icon = icon, Label = text, On = o.On == true, Hover = false}

    local function paint(animate)
        local C = self.C
        local bg, bgT, fg
        if style == "primary" then
            bg = btn.Hover and C.Accent:Lerp(Color3.new(1, 1, 1), 0.14) or C.Accent
            bgT, fg = 0, C.OnAccent
        elseif style == "danger" then
            bg, bgT = C.Error, btn.Hover and 0.55 or 0.85
            fg = btn.Hover and C.Text or C.Error
        elseif style == "flat" then
            bg, bgT = C.ElementHover, btn.Hover and 0.35 or 1
            fg = btn.Hover and C.Text or C.SubText
        else
            bg, bgT = btn.Hover and C.ElementHover or C.Element, 0
            fg = C.Text
        end
        if o.Toggle then
            if btn.On then
                bg, bgT, fg = C.Accent, btn.Hover and 0.65 or 0.78, C.Accent
            else
                fg = btn.Hover and C.Text or C.SubText
            end
        end
        if animate then
            tween(b, {BackgroundColor3 = bg, BackgroundTransparency = bgT}, 0.12)
        else
            b.BackgroundColor3, b.BackgroundTransparency = bg, bgT
        end
        if icon then
            icon.ImageColor3 = fg
        end
        if text then
            text.TextColor3 = fg
        end
    end
    btn.Paint = paint
    self:Themed(function()
        paint(false)
    end)

    function btn:SetOn(v)
        btn.On = v and true or false
        paint(true)
    end
    function btn:SetText(t)
        if text then
            text.Text = t
        end
    end
    function btn:SetIcon(name)
        if icon then
            icon.Image = self.Executor:Icon(name)
        end
    end
    btn.Executor = self

    self:Connect(b.MouseEnter, function()
        btn.Hover = true
        paint(true)
    end)
    self:Connect(b.MouseLeave, function()
        btn.Hover = false
        paint(true)
    end)
    self:Connect(b.MouseButton1Click, function()
        if o.Toggle then
            btn.On = not btn.On
            paint(true)
        end
        if o.Callback then
            safeCall(o.Callback, btn.On)
        end
    end)
    return btn
end

function Executor:_text(parent, text, o)
    o = o or {}
    local l = create("TextLabel", {
        Name = o.Name or "Label", BackgroundTransparency = 1, Text = text, Font = o.Font or Enum.Font.Gotham,
        TextSize = o.Size or 12, TextXAlignment = o.Align or Enum.TextXAlignment.Left,
        TextYAlignment = o.YAlign or Enum.TextYAlignment.Center, Position = o.Position or UDim2.new(),
        AnchorPoint = o.AnchorPoint or Vector2.new(), Size = o.UISize or UDim2.fromScale(1, 1), ZIndex = o.ZIndex or 2,
        TextTruncate = o.Truncate or Enum.TextTruncate.None, LayoutOrder = o.LayoutOrder or 0, RichText = o.RichText == true,
        TextWrapped = o.Wrapped == true, Parent = parent,
    })
    local key = o.Color or "Text"
    self:Themed(function()
        l.TextColor3 = self.C[key]
    end)
    return l
end

function Executor:_frame(parent, o)
    o = o or {}
    local f = create("Frame", {
        Name = o.Name or "Frame", Position = o.Position or UDim2.new(), Size = o.Size or UDim2.fromScale(1, 1),
        AnchorPoint = o.AnchorPoint or Vector2.new(), BorderSizePixel = 0, ZIndex = o.ZIndex or 1, ClipsDescendants = o.Clips == true,
        BackgroundTransparency = o.Transparency or 0, LayoutOrder = o.LayoutOrder or 0, Parent = parent,
    })
    if o.Radius then
        corner(o.Radius).Parent = f
    end
    if o.Stroke then
        local st = create("UIStroke", {Thickness = 1, Transparency = o.StrokeTransparency or 0.2, Parent = f})
        self:Themed(function()
            st.Color = self.C.Stroke
        end)
        f.UIStroke = nil
    end
    local key = o.Color or "Section"
    self:Themed(function()
        f.BackgroundColor3 = self.C[key]
    end)
    return f
end

---------------------------------------------------------------------
-- the code editor: line numbers, live highlighting, auto indent / pairs, find highlight
---------------------------------------------------------------------
local PADX, PADY = 8, 6

local function newEditor(self, parent)
    local ed = {Internal = false, LineCount = 1, Token = 0, Last = "", FontSize = self.Settings.FontSize, GutterW = 44}
    local font = Enum.Font.Code

    local frame = self:_frame(parent, {Name = "Editor", Color = "Background", Radius = 8, Clips = true, Stroke = true})
    local gutter = self:_frame(frame, {Name = "Gutter", Color = "Topbar", Size = UDim2.new(0, ed.GutterW, 1, 0), Clips = true, ZIndex = 2})
    local nums = create("TextLabel", {
        Name = "Numbers", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, PADY), Size = UDim2.new(1, -8, 0, 100),
        Text = "1", Font = font, TextSize = ed.FontSize, TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3, Parent = gutter,
    })
    local scroll = create("ScrollingFrame", {
        Name = "Scroll", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(ed.GutterW, 0),
        Size = UDim2.new(1, -ed.GutterW, 1, 0), CanvasSize = UDim2.new(), ScrollBarThickness = 5, ScrollBarImageTransparency = 0.35,
        ScrollingDirection = Enum.ScrollingDirection.XY, ZIndex = 2, Parent = frame,
    })
    local lineHL = create("Frame", {Name = "CurrentLine", BackgroundTransparency = 0.94, BorderSizePixel = 0, Visible = false, ZIndex = 1, Parent = scroll})
    local match = create("Frame", {Name = "Match", BackgroundTransparency = 0.62, BorderSizePixel = 0, Visible = false, ZIndex = 2, Parent = scroll}, {corner(3)})
    local errHL = create("Frame", {Name = "ErrorLine", BackgroundTransparency = 0.7, BorderSizePixel = 0, Visible = false, ZIndex = 2, Parent = scroll})
    local box = create("TextBox", {
        Name = "Code", BackgroundTransparency = 1, BorderSizePixel = 0, ClearTextOnFocus = false, MultiLine = true,
        TextWrapped = false, Font = font, TextSize = ed.FontSize, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top, Text = "", PlaceholderText = "-- write your script here",
        Position = UDim2.fromOffset(PADX, PADY), Size = UDim2.fromOffset(400, 200), ZIndex = 3, Parent = scroll,
    })
    local lbl = create("TextLabel", {
        Name = "Highlight", BackgroundTransparency = 1, RichText = true, Font = font, TextSize = ed.FontSize,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = "", Visible = false,
        Position = UDim2.fromOffset(PADX, PADY), Size = UDim2.fromOffset(400, 200), ZIndex = 4, Parent = scroll,
    })

    ed.Frame, ed.Box, ed.Scroll, ed.Label = frame, box, scroll, lbl

    self:Themed(function()
        nums.TextColor3 = self.C.SubText
        box.TextColor3 = self.C.Text
        lbl.TextColor3 = self.C.Text
        box.PlaceholderColor3 = self.C.SubText
        scroll.ScrollBarImageColor3 = self.C.SubText
        lineHL.BackgroundColor3 = self.C.Text
        match.BackgroundColor3 = self.C.Accent
        errHL.BackgroundColor3 = self.C.Error
        if ed.Refresh then
            ed.Refresh()
        end
    end)

    local function measure()
        local big = Vector2.new(100000, 100000)
        ed.CharW = TextService:GetTextSize(string.rep("M", 40), ed.FontSize, font, big).X / 40
        ed.LineH = TextService:GetTextSize("Ag", ed.FontSize, font, big).Y
        if not ed.LineH or ed.LineH < 8 then
            ed.LineH = ed.FontSize + 2
        end
        if not ed.CharW or ed.CharW < 3 then
            ed.CharW = ed.FontSize * 0.55
        end
    end
    measure()

    local function setGutter(w)
        if w == ed.GutterW then
            return
        end
        ed.GutterW = w
        gutter.Size = UDim2.new(0, w, 1, 0)
        scroll.Position = UDim2.fromOffset(w, 0)
        scroll.Size = UDim2.new(1, -w, 1, 0)
    end

    local function relayout()
        local b = box.TextBounds
        local w = math.max(scroll.AbsoluteSize.X, b.X + PADX * 2 + 60)
        local h = math.max(scroll.AbsoluteSize.Y, b.Y + PADY * 2 + 60)
        box.Size = UDim2.fromOffset(w - PADX, h - PADY)
        lbl.Size = box.Size
        scroll.CanvasSize = UDim2.fromOffset(w, h)
        lineHL.Size = UDim2.fromOffset(w, ed.LineH)
        nums.Size = UDim2.new(1, -8, 0, h)
    end

    local function renumber()
        local parts = {}
        for i = 1, ed.LineCount do
            parts[i] = tostring(i)
        end
        nums.Text = table.concat(parts, "\n")
        setGutter(math.floor(math.max(3, #tostring(ed.LineCount)) * ed.CharW + 22))
    end

    local function plainMode()
        lbl.Visible = false
        box.TextTransparency = 0
    end

    local function applyHighlight()
        if not self.Settings.Highlight or #box.Text > HIGHLIGHT_LIMIT then
            plainMode()
            return
        end
        local markup = Executor.Highlight(box.Text)
        if #markup > 190000 then
            plainMode()
            return
        end
        lbl.Text = markup
        lbl.Visible = true
        box.TextTransparency = 0.88   -- the real text stays (faintly) so the caret and the selection keep working
    end

    local function scheduleHighlight()
        ed.Token = ed.Token + 1
        local token = ed.Token
        if not self.Settings.Highlight or #box.Text > HIGHLIGHT_LIMIT then
            plainMode()
            return
        end
        task.delay(0.03, function()
            if token == ed.Token and not self.Destroyed then
                applyHighlight()
            end
        end)
    end

    function ed.Refresh()
        local _, nl = string.gsub(box.Text, "\n", "")
        local lines = nl + 1
        if lines ~= ed.LineCount then
            ed.LineCount = lines
            renumber()
        end
        relayout()
        scheduleHighlight()
    end

    local function ensureVisible(line, col)
        local view = scroll.AbsoluteSize
        local cp = scroll.CanvasPosition
        local cy = PADY + (line - 1) * ed.LineH
        local cx = PADX + col * ed.CharW
        local ny, nx = cp.Y, cp.X
        if cy < cp.Y then
            ny = math.max(cy - 6, 0)
        elseif cy + ed.LineH > cp.Y + view.Y - 6 then
            ny = cy + ed.LineH - view.Y + 12
        end
        if cx < cp.X then
            nx = math.max(cx - 30, 0)
        elseif cx > cp.X + view.X - 30 then
            nx = cx - view.X + 60
        end
        if nx ~= cp.X or ny ~= cp.Y then
            scroll.CanvasPosition = Vector2.new(math.max(nx, 0), math.max(ny, 0))
        end
    end

    -- keeps text edits tidy: tabs -> spaces, auto indent, auto pairs, auto dedent
    local function onText()
        if ed.Internal then
            return
        end
        local text = box.Text
        local pos = box.CursorPosition
        local old = ed.Last
        local changed = false

        if string.find(text, "\t", 1, true) then
            local before = string.sub(text, 1, math.max(pos - 1, 0))
            local _, tabsBefore = string.gsub(before, "\t", "")
            text = string.gsub(text, "\t", "    ")
            pos = pos + tabsBefore * 3
            changed = true
        elseif pos and pos > 1 and #text == #old + 1 then
            local ch = string.sub(text, pos - 1, pos - 1)
            if string.sub(text, 1, pos - 2) .. string.sub(text, pos) == old then
                local nextCh = string.sub(text, pos, pos)
                if ch == "\n" and ed.SuppressNewline then
                    text = old   -- Ctrl+Enter runs the script, it must not add a line
                    pos = pos - 1
                    changed = true
                elseif ch == "\n" then
                    if self.Settings.AutoIndent then
                        local before = string.sub(text, 1, pos - 2)
                        local prevLine = string.match(before, "([^\n]*)$") or ""
                        local indent = Executor.IndentFor(prevLine)
                        if indent ~= "" then
                            text = string.sub(text, 1, pos - 1) .. indent .. string.sub(text, pos)
                            pos = pos + #indent
                            changed = true
                        end
                    end
                elseif self.Settings.AutoPairs then
                    if CLOSERS[ch] and nextCh == ch then
                        text = old   -- typed a closer that is already there: just step over it
                        changed = true
                    elseif OPENERS[ch] then
                        local prevCh = string.sub(text, pos - 2, pos - 2)
                        local quote = ch == '"' or ch == "'"
                        local blocked = (quote and string.match(prevCh, "[%w_]") ~= nil) or string.match(nextCh, "[%w_]") ~= nil
                        if not blocked then
                            text = string.sub(text, 1, pos - 1) .. OPENERS[ch] .. string.sub(text, pos)
                            changed = true
                        end
                    end
                end
                -- put `end` / `else` / `until` / `}` back one level when it is typed on its own line
                if not changed and self.Settings.AutoIndent and ch ~= "\n" then
                    local lineStart = string.match(string.sub(text, 1, pos - 1), ".*\n()") or 1
                    local lineBefore = string.sub(text, lineStart, pos - 1)
                    local rest = string.match(string.sub(text, pos), "^[^\n]*") or ""
                    local word = string.match(lineBefore, "^%s+(end)$") or string.match(lineBefore, "^%s+(else)$")
                        or string.match(lineBefore, "^%s+(until)$") or string.match(lineBefore, "^%s+([}%)])$")
                    if word and rest == "" and string.sub(lineBefore, 1, 4) == "    " then
                        text = string.sub(text, 1, lineStart - 1) .. string.sub(text, lineStart + 4)
                        pos = pos - 4
                        changed = true
                    end
                end
            end
        end

        if changed then
            ed.Internal = true
            box.Text = text
            box.CursorPosition = pos
            ed.Internal = false
        end
        ed.Last = box.Text
        ed.SelText = nil
        ed.Refresh()
        if ed.OnChange then
            safeCall(ed.OnChange, box.Text)
        end
    end

    self:Connect(box:GetPropertyChangedSignal("Text"), onText)

    self:Connect(box:GetPropertyChangedSignal("CursorPosition"), function()
        local pos = box.CursorPosition
        if not pos or pos < 1 then
            lineHL.Visible = false
            return
        end
        local line, col = Executor.IndexToLineCol(box.Text, pos)
        lineHL.Visible = true
        lineHL.Position = UDim2.fromOffset(0, PADY + (line - 1) * ed.LineH)
        ensureVisible(line, col)
    end)
    local function trackSelection()
        local a, b = box.SelectionStart, box.CursorPosition
        if not b or b < 1 then
            return   -- not focused: keep the last selection (the toolbar buttons take the focus away)
        end
        if a and a ~= -1 and a ~= b then
            local s, e = math.min(a, b), math.max(a, b)
            ed.SelText = string.sub(box.Text, s, e - 1)
        else
            ed.SelText = nil
        end
    end
    self:Connect(box:GetPropertyChangedSignal("SelectionStart"), trackSelection)
    self:Connect(box:GetPropertyChangedSignal("CursorPosition"), trackSelection)
    self:Connect(box.FocusLost, function()
        lineHL.Visible = false
        if ed.OnFocusLost then
            safeCall(ed.OnFocusLost)
        end
    end)
    self:Connect(box.Focused, function()
        lineHL.Visible = true
    end)
    self:Connect(scroll:GetPropertyChangedSignal("CanvasPosition"), function()
        nums.Position = UDim2.fromOffset(0, PADY - scroll.CanvasPosition.Y)
    end)
    self:Connect(scroll:GetPropertyChangedSignal("AbsoluteSize"), relayout)

    ---------------- public methods
    function ed:SetText(text, keepScroll)
        local cp = scroll.CanvasPosition
        ed.Internal = true
        box.Text = text or ""
        ed.Internal = false
        ed.Last = box.Text
        ed.SelText = nil
        ed:ClearMarks()
        ed.Refresh()
        scroll.CanvasPosition = keepScroll and cp or Vector2.new(0, 0)
    end

    function ed:GetText()
        return box.Text
    end

    -- selected text (or nil) and its first / last character index
    function ed:GetSelection()
        local a, b = box.SelectionStart, box.CursorPosition
        if a and b and a ~= -1 and b ~= -1 and a ~= b then
            local s, e = math.min(a, b), math.max(a, b)
            return string.sub(box.Text, s, e - 1), s, e - 1
        end
        if ed.SelText and ed.SelText ~= "" then
            return ed.SelText
        end
        return nil
    end

    function ed:ShowMatch(s, e)
        local line, col = Executor.IndexToLineCol(box.Text, s)
        local len = math.max(1, e - s + 1)
        match.Position = UDim2.fromOffset(PADX + col * ed.CharW - 1, PADY + (line - 1) * ed.LineH)
        match.Size = UDim2.fromOffset(len * ed.CharW + 2, ed.LineH)
        match.Visible = true
        ensureVisible(line, col)
        ed.ShownMatch = {s, e}
    end

    function ed:ClearMatch()
        match.Visible = false
        ed.ShownMatch = nil
    end

    function ed:FlashError(line)
        errHL.Position = UDim2.fromOffset(0, PADY + (line - 1) * ed.LineH)
        errHL.Size = UDim2.fromOffset(math.max(scroll.CanvasSize.X.Offset, 200), ed.LineH)
        errHL.BackgroundTransparency = 0.55
        errHL.Visible = true
        ed.ErrToken = (ed.ErrToken or 0) + 1
        local token = ed.ErrToken
        task.delay(3, function()
            if token == ed.ErrToken and errHL.Parent then
                local tw = tween(errHL, {BackgroundTransparency = 1}, 0.5)
                tw.Completed:Connect(function()
                    if token == ed.ErrToken then
                        errHL.Visible = false
                    end
                end)
            end
        end)
    end

    function ed:ClearMarks()
        match.Visible = false
        errHL.Visible = false
        ed.ShownMatch = nil
    end

    function ed:GoToLine(n, flashErr)
        n = math.clamp(math.floor(n), 1, ed.LineCount)
        local idx = Executor.LineStart(box.Text, n)
        ensureVisible(n, 0)
        scroll.CanvasPosition = Vector2.new(0, math.max(PADY + (n - 1) * ed.LineH - scroll.AbsoluteSize.Y / 3, 0))
        if flashErr then
            ed:FlashError(n)
        else
            local lineEnd = (string.find(box.Text, "\n", idx, true) or (#box.Text + 1)) - 1
            ed:ShowMatch(idx, math.max(lineEnd, idx))
        end
    end

    function ed:SetFontSize(n)
        ed.FontSize = n
        box.TextSize, lbl.TextSize, nums.TextSize = n, n, n
        measure()
        renumber()
        relayout()
        ed.Refresh()
    end

    function ed:Focus()
        box:CaptureFocus()
    end

    function ed:Insert(text)
        local pos = box.CursorPosition
        local cur = box.Text
        if not pos or pos < 1 then
            pos = #cur + 1
        end
        box.Text = string.sub(cur, 1, pos - 1) .. text .. string.sub(cur, pos)
        box.CursorPosition = pos + #text
    end

    function ed:Rehighlight()
        scheduleHighlight()
    end

    renumber()
    relayout()
    return ed
end

---------------------------------------------------------------------
-- the window
---------------------------------------------------------------------
local function textW(text, size, font)
    return TextService:GetTextSize(text, size, font or Enum.Font.GothamMedium, Vector2.new(100000, 100)).X
end

function Executor:_makeDraggable(handle, target, onDone)
    local dragging, startPos, startInput
    self:Connect(handle.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            startInput = input.Position
            startPos = target.Position
            local c
            c = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    c:Disconnect()
                    if onDone then
                        safeCall(onDone)
                    end
                end
            end)
        end
    end)
    self:Connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - startInput
            local scr = screenSize()
            local sz = target.AbsoluteSize
            local x = math.clamp(startPos.X.Offset + d.X, -sz.X + 80, scr.X - 80)
            local y = math.clamp(startPos.Y.Offset + d.Y, 0, scr.Y - 30)
            target.Position = UDim2.fromOffset(x, y)
        end
    end)
end

function Executor:SetStatus(text, kind)
    local U = self.UI
    self.Status = text
    if not U or not U.StatusLbl then
        return
    end
    U.StatusLbl.Text = text
    local key = (kind == "running" and "Warning") or (kind == "success" and "Success") or (kind == "error" and "Error") or "SubText"
    U.StatusKey = key
    tween(U.StatusDot, {BackgroundColor3 = self.C[key]}, 0.2)
    U.StatusLbl.TextColor3 = self.C[key == "SubText" and "SubText" or key]
end

function Executor:_buildGui()
    local U = {}
    self.UI = U
    local parent = guiParent()
    pcall(function()
        for _, g in ipairs(parent:GetChildren()) do
            if g.Name == "DHExecutor" then
                g:Destroy()
            end
        end
    end)
    local gui = create("ScreenGui", {
        Name = "DHExecutor", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 9000, IgnoreGuiInset = true,
    })
    pcall(function()
        if syn and syn.protect_gui then
            syn.protect_gui(gui)
        end
    end)
    gui.Parent = parent
    self.Gui = gui

    local scr = screenSize()
    local w = math.min(self.Opts.Width or 720, scr.X - 16)
    local h = math.min(self.Opts.Height or 430, scr.Y - 16)
    local root = create("CanvasGroup", {
        Name = "Window", Position = UDim2.fromOffset((scr.X - w) / 2, (scr.Y - h) / 2), Size = UDim2.fromOffset(w, h),
        BorderSizePixel = 0, Visible = false, GroupTransparency = 1, Parent = gui,
    }, {corner(10)})
    self.Root = root
    U.Root = root
    self:Themed(function()
        root.BackgroundColor3 = self.C.Background
    end)
    local edge = create("Frame", {
        Name = "Edge", BackgroundTransparency = 1, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), ZIndex = 90, Parent = root,
    }, {corner(9)})
    local edgeStroke = create("UIStroke", {Thickness = 1.5, Transparency = 0.05, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = edge})
    self:Themed(function()
        edgeStroke.Color = self.C.Stroke
    end)

    ---------------- top bar
    local top = self:_frame(root, {Name = "Topbar", Color = "Topbar", Size = UDim2.new(1, 0, 0, 38), ZIndex = 5})
    U.Top = top
    U.SideBtn = self:_button(top, {
        Name = "SidebarToggle", Icon = "panel-left", Style = "flat", Size = UDim2.fromOffset(30, 28), Position = UDim2.fromOffset(6, 5),
        Callback = function()
            self:ToggleSidebar()
        end,
    })
    local logo = create("ImageLabel", {
        Position = UDim2.fromOffset(44, 11), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, Image = self:Icon("terminal"),
        ScaleType = Enum.ScaleType.Fit, ZIndex = 6, Parent = top,
    })
    self:Themed(function()
        logo.ImageColor3 = self.C.Accent
    end)
    self:_text(top, self.Title, {
        Font = Enum.Font.GothamBold, Size = 13, Position = UDim2.fromOffset(66, 0), UISize = UDim2.new(0, 150, 1, 0), ZIndex = 6,
        Truncate = Enum.TextTruncate.AtEnd,
    })
    self:_makeDraggable(top, root)

    local right = create("Frame", {
        Name = "Right", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(10, 28),
        AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 6, Parent = top,
    }, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = Enum.HorizontalAlignment.Right,
        }),
    })
    local pill = self:_frame(right, {Name = "Status", Color = "Element", Size = UDim2.fromOffset(10, 22), Radius = 11, LayoutOrder = 1, ZIndex = 6})
    pill.AutomaticSize = Enum.AutomaticSize.X
    create("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12), Parent = pill})
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder, Parent = pill,
    })
    U.StatusDot = create("Frame", {
        Size = UDim2.fromOffset(8, 8), BackgroundColor3 = self.C.SubText, BorderSizePixel = 0, LayoutOrder = 1, ZIndex = 7, Parent = pill,
    }, {corner(4)})
    U.StatusLbl = create("TextLabel", {
        Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = "Ready",
        Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = self.C.SubText, LayoutOrder = 2, ZIndex = 7, Parent = pill,
    })
    U.SettingsBtn = self:_button(right, {
        Name = "Settings", Icon = "settings", Style = "flat", Size = UDim2.fromOffset(30, 28), LayoutOrder = 2,
        Callback = function()
            self:ToggleSettings()
        end,
    })
    self:_button(right, {
        Name = "Minimize", Icon = "minus", Style = "flat", Size = UDim2.fromOffset(30, 28), LayoutOrder = 3,
        Callback = function()
            self:Hide()
        end,
    })
    self:_button(right, {
        Name = "Close", Icon = "x", Style = "danger", Size = UDim2.fromOffset(30, 28), LayoutOrder = 4,
        Callback = function()
            self:Destroy()
        end,
    })

    ---------------- body containers
    U.Sidebar = self:_frame(root, {Name = "Sidebar", Color = "Section", Size = UDim2.fromOffset(180, 100), ZIndex = 3, Clips = true})
    U.Main = create("Frame", {Name = "Main", BackgroundTransparency = 1, Size = UDim2.fromOffset(100, 100), ZIndex = 2, Parent = root})
    U.ToastHost = create("Frame", {Name = "Toasts", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 70, Parent = root})

    self:_buildSidebar()
    self:_buildTabs()
    self:_buildToolbar()
    U.Editor = newEditor(self, U.Main)
    self.Editor = U.Editor
    self:_buildFind()
    self:_buildSplitter()
    self:_buildConsole()
    self:_buildSettings()
    self:_buildDialogs()
    self:_buildResize()
    self:_buildPill()

    self:Connect(root:GetPropertyChangedSignal("AbsoluteSize"), function()
        self:_layout()
    end)
    self:_layout()
end

function Executor:_layout()
    local U = self.UI
    local root = self.Root
    if not U or not root then
        return
    end
    local W, H = root.AbsoluteSize.X, root.AbsoluteSize.Y
    local TOP = 38
    local side = self.Settings.Sidebar and math.min(190, math.floor(W * 0.34)) or 0
    U.Sidebar.Visible = side > 0
    U.Sidebar.Position = UDim2.fromOffset(0, TOP)
    U.Sidebar.Size = UDim2.fromOffset(side, H - TOP)
    local aw, ah = W - side, H - TOP
    U.Main.Position = UDim2.fromOffset(side, TOP)
    U.Main.Size = UDim2.fromOffset(aw, ah)

    local tabsH, toolH = 30, 38
    local findH = self.FindOpen and 40 or 0
    local splitH = 10
    local edY = tabsH + toolH
    local maxConsole = math.max(60, ah - edY - findH - splitH - 90 - 6)
    local consoleH = math.clamp(self.Settings.ConsoleHeight or 150, 60, maxConsole)
    local edH = ah - edY - findH - splitH - consoleH - 6

    U.Tabs.Position = UDim2.fromOffset(6, 0)
    U.Tabs.Size = UDim2.fromOffset(aw - 12, tabsH)
    U.Toolbar.Position = UDim2.fromOffset(6, tabsH)
    U.Toolbar.Size = UDim2.fromOffset(aw - 12, toolH)
    U.Editor.Frame.Position = UDim2.fromOffset(6, edY)
    U.Editor.Frame.Size = UDim2.fromOffset(aw - 12, edH)
    U.Find.Visible = self.FindOpen == true
    U.Find.Position = UDim2.fromOffset(6, edY + edH + 4)
    U.Find.Size = UDim2.fromOffset(aw - 12, math.max(findH - 6, 0))
    U.Split.Position = UDim2.fromOffset(0, edY + edH + findH)
    U.Split.Size = UDim2.fromOffset(aw, splitH)
    U.Console.Position = UDim2.fromOffset(6, edY + edH + findH + splitH)
    U.Console.Size = UDim2.fromOffset(aw - 12, consoleH)
    U.Grip.Position = UDim2.new(1, -18, 1, -18)
end

function Executor:ToggleSidebar(state)
    if state == nil then
        state = not self.Settings.Sidebar
    end
    self.Settings.Sidebar = state
    self:_layout()
    self:_saveSettings()
end

---------------- sidebar: scripts + history
function Executor:_buildSidebar()
    local U = self.UI
    local sb = U.Sidebar

    local header = create("Frame", {Name = "Modes", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 28), ZIndex = 4, Parent = sb}, {
        create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
    })
    U.ModeBtns = {}
    local function mode(name, icon, order)
        U.ModeBtns[name] = self:_button(header, {
            Name = name, Text = name, Icon = icon, Style = "flat", Toggle = false, Size = UDim2.new(0.5, -2, 1, 0), LayoutOrder = order, ZIndex = 5,
            Callback = function()
                self:SetSidebarMode(name)
            end,
        })
    end
    mode("Scripts", "file-text", 1)
    mode("History", "history", 2)

    local searchBox = self:_frame(sb, {Name = "SearchBox", Color = "Element", Position = UDim2.fromOffset(8, 42), Size = UDim2.new(1, -16, 0, 28), Radius = 6, ZIndex = 4})
    local sIcon = create("ImageLabel", {
        Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Image = self:Icon("search"),
        ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = searchBox,
    })
    local search = create("TextBox", {
        Name = "Search", BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -34, 1, 0), Text = "",
        PlaceholderText = "Search scripts", Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false, ZIndex = 5, Parent = searchBox,
    })
    self:Themed(function()
        sIcon.ImageColor3 = self.C.SubText
        search.TextColor3 = self.C.Text
        search.PlaceholderColor3 = self.C.SubText
    end)
    U.Search = search
    self:Connect(search:GetPropertyChangedSignal("Text"), function()
        self:RefreshScripts()
    end)

    U.List = create("ScrollingFrame", {
        Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 76), Size = UDim2.new(1, -12, 1, -124),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ZIndex = 4, Parent = sb,
    }, {
        create("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}),
        padding(2, 2, 2, 2),
    })
    self:Themed(function()
        U.List.ScrollBarImageColor3 = self.C.SubText
    end)

    local bottom = create("Frame", {Name = "Bottom", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), Size = UDim2.new(1, -16, 0, 30), ZIndex = 4, Parent = sb}, {
        create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
    })
    self:_button(bottom, {
        Name = "New", Text = "New script", Icon = "file-plus", Style = "primary", Size = UDim2.new(1, -34, 1, 0), LayoutOrder = 1, ZIndex = 5,
        Callback = function()
            self:NewDoc()
        end,
    })
    self:_button(bottom, {
        Name = "Refresh", Icon = "refresh-cw", Style = "ghost", Size = UDim2.fromOffset(30, 30), LayoutOrder = 2, ZIndex = 5,
        Callback = function()
            self:RefreshScripts()
            self:RefreshHistory()
        end,
    })
end

function Executor:SetSidebarMode(name)
    local U = self.UI
    self.Settings.SidebarTab = name
    for n, b in pairs(U.ModeBtns) do
        b.On = (n == name)
        b.Paint(true)
    end
    U.Search.Parent.Visible = (name == "Scripts")
    if name == "Scripts" then
        self:RefreshScripts()
    else
        self:RefreshHistory()
    end
end

---------------- document tabs
function Executor:_buildTabs()
    local U = self.UI
    U.Tabs = create("Frame", {Name = "Tabs", BackgroundTransparency = 1, ZIndex = 3, Parent = U.Main})
    U.TabScroll = create("ScrollingFrame", {
        Name = "TabScroll", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, -34, 1, -4),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X,
        ZIndex = 3, Parent = U.Tabs,
    }, {
        create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
    })
    self:_button(U.Tabs, {
        Name = "NewTab", Icon = "plus", Style = "flat", Size = UDim2.fromOffset(28, 24), AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -2, 0.5, 0), ZIndex = 4,
        Callback = function()
            self:NewDoc()
        end,
    })
end

---------------- toolbar
function Executor:_buildToolbar()
    local U = self.UI
    U.Toolbar = create("ScrollingFrame", {
        Name = "Toolbar", BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X, ZIndex = 3, Parent = U.Main,
    }, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        }),
        create("UIPadding", {PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3)}),
    })
    local order = 0
    local function add(name, text, icon, style, cb)
        order = order + 1
        local width = textW(text, 12) + 15 + 5 + 22
        U["Btn" .. name] = self:_button(U.Toolbar, {
            Name = name, Text = text, Icon = icon, Style = style, Size = UDim2.fromOffset(width, 30), LayoutOrder = order, ZIndex = 4, Callback = cb,
        })
    end
    local function divider()
        order = order + 1
        local d = create("Frame", {Size = UDim2.fromOffset(1, 20), BorderSizePixel = 0, LayoutOrder = order, ZIndex = 4, Parent = U.Toolbar})
        self:Themed(function()
            d.BackgroundColor3 = self.C.Stroke
        end)
    end
    add("Run", "Run", "play", "primary", function()
        self:RunEditor()
    end)
    add("Stop", "Stop", "circle-stop", "danger", function()
        self:StopAll()
    end)
    add("Check", "Check", "list-checks", "ghost", function()
        self:CheckSyntax()
    end)
    divider()
    add("Save", "Save", "save", "ghost", function()
        self:SaveActive()
    end)
    add("Copy", "Copy", "copy", "ghost", function()
        self:CopyEditor()
    end)
    add("Paste", "Paste", "clipboard-paste", "ghost", function()
        self:PasteIntoEditor()
    end)
    add("Clear", "Clear", "eraser", "ghost", function()
        self:ClearEditor()
    end)
    divider()
    add("Find", "Find", "search", "ghost", function()
        self:ToggleFind()
    end)
    add("URL", "URL", "link", "ghost", function()
        self:OpenUrlDialog()
    end)
end

---------------- find / replace bar
function Executor:_buildFind()
    local U = self.UI
    local bar = self:_frame(U.Main, {Name = "FindBar", Color = "Section", Radius = 8, Stroke = true, Clips = true, ZIndex = 3})
    bar.Visible = false
    U.Find = bar
    local row = create("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X, ZIndex = 4, Parent = bar,
    }, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        }),
        padding(6, 0, 6, 0),
    })
    local function input(name, placeholder, width, order)
        local f = self:_frame(row, {Name = name, Color = "Element", Size = UDim2.fromOffset(width, 26), Radius = 6, LayoutOrder = order, ZIndex = 5})
        local tb = create("TextBox", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -12, 1, 0), Text = "", PlaceholderText = placeholder,
            Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 6, Parent = f,
        })
        self:Themed(function()
            tb.TextColor3 = self.C.Text
            tb.PlaceholderColor3 = self.C.SubText
        end)
        return tb
    end
    U.FindBox = input("Query", "Find", 150, 1)
    U.ReplaceBox = input("Replace", "Replace with", 130, 2)
    local function small(name, text, icon, order, cb, toggle)
        return self:_button(row, {
            Name = name, Text = text, Icon = icon, Style = "ghost", Toggle = toggle, Size = UDim2.fromOffset(textW(text or "", 11) + (icon and 20 or 0) + 18, 26),
            LayoutOrder = order, ZIndex = 5, TextSize = 11, Callback = cb,
        })
    end
    small("Prev", "Prev", nil, 3, function()
        self:FindStep(true)
    end)
    small("Next", "Next", nil, 4, function()
        self:FindStep(false)
    end)
    small("Replace", "Replace", nil, 5, function()
        self:ReplaceCurrent()
    end)
    small("All", "All", nil, 6, function()
        self:ReplaceEverything()
    end)
    U.CaseBtn = small("Case", "Aa", nil, 7, function(on)
        self.FindCase = on
        self:FindStep(false, true)
    end, true)
    U.FindCount = self:_text(row, "", {Name = "Count", Color = "SubText", Size = 11, UISize = UDim2.fromOffset(60, 26), LayoutOrder = 8, ZIndex = 5})
    small("CloseFind", nil, "x", 9, function()
        self:ToggleFind(false)
    end)

    self:Connect(U.FindBox:GetPropertyChangedSignal("Text"), function()
        self:FindStep(false, true)
    end)
    self:Connect(U.FindBox.FocusLost, function(enter)
        if enter then
            self:FindStep(false)
        end
    end)
end

function Executor:_buildSplitter()
    local U = self.UI
    local split = create("TextButton", {
        Name = "Splitter", BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 4, Parent = U.Main,
    })
    local grip = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(44, 3), BorderSizePixel = 0, ZIndex = 5, Parent = split,
    }, {corner(2)})
    self:Themed(function()
        grip.BackgroundColor3 = self.C.Stroke
    end)
    U.Split = split
    local dragging, startY, startH
    self:Connect(split.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, startY, startH = true, input.Position.Y, self.Settings.ConsoleHeight
            local c
            c = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    c:Disconnect()
                    self:_saveSettings()
                end
            end)
        end
    end)
    self:Connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            self.Settings.ConsoleHeight = startH - (input.Position.Y - startY)
            self:_layout()
        end
    end)
end

---------------- console
function Executor:_buildConsole()
    local U = self.UI
    local con = self:_frame(U.Main, {Name = "Console", Color = "Section", Radius = 8, Stroke = true, Clips = true, ZIndex = 3})
    U.Console = con
    local head = create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), ZIndex = 4, Parent = con})
    local ic = create("ImageLabel", {
        Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Image = self:Icon("terminal"),
        ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = head,
    })
    self:Themed(function()
        ic.ImageColor3 = self.C.Accent
    end)
    self:_text(head, "Console", {Font = Enum.Font.GothamBold, Size = 12, Position = UDim2.fromOffset(30, 0), UISize = UDim2.new(0, 60, 1, 0), ZIndex = 5})

    local chips = create("ScrollingFrame", {
        Name = "Filters", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(92, 2), Size = UDim2.new(1, -92 - 96, 1, -4),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X,
        ZIndex = 5, Parent = head,
    }, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        }),
    })
    U.FilterBtns = {}
    for i, name in ipairs({"All", "Print", "Warn", "Error", "Info"}) do
        U.FilterBtns[name] = self:_button(chips, {
            Name = name, Text = name, Style = "flat", Size = UDim2.fromOffset(textW(name, 11) + 16, 22), LayoutOrder = i, ZIndex = 6, TextSize = 11,
            Callback = function()
                self:SetFilter(name)
            end,
        })
    end
    local acts = create("Frame", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 3), Size = UDim2.fromOffset(90, 24), ZIndex = 5, Parent = head,
    }, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
        }),
    })
    U.AutoScrollBtn = self:_button(acts, {
        Name = "AutoScroll", Icon = "chevrons-down", Style = "flat", Toggle = true, On = self.Settings.AutoScroll, Size = UDim2.fromOffset(26, 24),
        LayoutOrder = 1, ZIndex = 6,
        Callback = function(on)
            self.Settings.AutoScroll = on
            self:_saveSettings()
        end,
    })
    self:_button(acts, {
        Name = "CopyLog", Icon = "copy", Style = "flat", Size = UDim2.fromOffset(26, 24), LayoutOrder = 2, ZIndex = 6,
        Callback = function()
            self:CopyConsole()
        end,
    })
    self:_button(acts, {
        Name = "ClearLog", Icon = "trash-2", Style = "flat", Size = UDim2.fromOffset(26, 24), LayoutOrder = 3, ZIndex = 6,
        Callback = function()
            self:ClearConsole()
        end,
    })

    local sep = create("Frame", {Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, ZIndex = 4, Parent = con})
    self:Themed(function()
        sep.BackgroundColor3 = self.C.Stroke
    end)
    U.Log = create("ScrollingFrame", {
        Name = "Log", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 1, -32),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ZIndex = 4, Parent = con,
    }, {
        create("UIListLayout", {Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder}),
        padding(10, 4, 10, 4),
    })
    self:Themed(function()
        U.Log.ScrollBarImageColor3 = self.C.SubText
    end)
end

---------------- settings popover
function Executor:_buildSettings()
    local U = self.UI
    local pop = self:_frame(U.Root, {
        Name = "Settings", Color = "Element", Position = UDim2.new(1, -232, 0, 44), Size = UDim2.fromOffset(224, 330), Radius = 10, Stroke = true,
        Clips = true, ZIndex = 40,
    })
    pop.Visible = false
    U.SettingsPop = pop
    local list = create("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, ZIndex = 41, Parent = pop,
    }, {
        create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
        padding(8, 8, 8, 8),
    })
    self:Themed(function()
        list.ScrollBarImageColor3 = self.C.SubText
    end)
    local order = 0
    local function head(text)
        order = order + 1
        self:_text(list, text, {Font = Enum.Font.GothamBold, Size = 10, Color = "Accent", UISize = UDim2.new(1, 0, 0, 18), LayoutOrder = order, ZIndex = 42})
    end
    U.SettingToggles = {}
    local function toggle(text, key, onChange)
        order = order + 1
        U.SettingToggles[key] = self:_button(list, {
            Name = key, Text = text, Style = "flat", Toggle = true, On = self.Settings[key], Size = UDim2.new(1, 0, 0, 28), LayoutOrder = order, ZIndex = 42,
            Callback = function(on)
                self.Settings[key] = on
                if onChange then
                    safeCall(onChange, on)
                end
                self:_saveSettings()
            end,
        })
    end
    head("EDITOR")
    toggle("Syntax highlighting", "Highlight", function()
        self.Editor:Rehighlight()
    end)
    toggle("Auto close brackets", "AutoPairs")
    toggle("Auto indent", "AutoIndent")
    head("CONSOLE")
    toggle("Timestamps", "Timestamps")
    toggle("Forward print to Roblox output", "ForwardOutput")
    toggle("Show game output too", "CaptureGame", function(on)
        self:_setCapture(on)
    end)
    head("FONT SIZE")
    order = order + 1
    local sizeRow = create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = order, ZIndex = 42, Parent = list}, {
        create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center}),
    })
    local sizeLbl
    local function setSize(n)
        n = math.clamp(n, 10, 22)
        self.Settings.FontSize = n
        self.Editor:SetFontSize(n)
        if sizeLbl then
            sizeLbl.Text = tostring(n)
        end
        self:_saveSettings()
    end
    self:_button(sizeRow, {Name = "Smaller", Icon = "minus", Style = "ghost", Size = UDim2.fromOffset(40, 26), LayoutOrder = 1, ZIndex = 43, Callback = function()
        setSize(self.Settings.FontSize - 1)
    end})
    sizeLbl = self:_text(sizeRow, tostring(self.Settings.FontSize), {Font = Enum.Font.Code, Size = 13, UISize = UDim2.fromOffset(40, 26), Align = Enum.TextXAlignment.Center, LayoutOrder = 2, ZIndex = 43})
    self:_button(sizeRow, {Name = "Bigger", Icon = "plus", Style = "ghost", Size = UDim2.fromOffset(40, 26), LayoutOrder = 3, ZIndex = 43, Callback = function()
        setSize(self.Settings.FontSize + 1)
    end})
    head("THEME")
    U.ThemeBtns = {}
    for _, name in ipairs(self:ThemeNames()) do
        order = order + 1
        U.ThemeBtns[name] = self:_button(list, {
            Name = name, Text = name, Style = "flat", Toggle = true, On = (name == self.ThemeName), Size = UDim2.new(1, 0, 0, 26), LayoutOrder = order, ZIndex = 42,
            Callback = function()
                self:SetTheme(name)
            end,
        })
    end
end

function Executor:ToggleSettings(state)
    local pop = self.UI.SettingsPop
    if state == nil then
        state = not pop.Visible
    end
    pop.Visible = state
    if state then
        pop.Position = UDim2.new(1, -232, 0, 36)
        tween(pop, {Position = UDim2.new(1, -232, 0, 44)}, 0.18)
    end
end

function Executor:SetTheme(name)
    self:_setPalette(name)
    self.Settings.Theme = name
    for _, fn in ipairs(self.Painters) do
        pcall(fn)
    end
    for n, b in pairs(self.UI.ThemeBtns or {}) do
        b.On = (n == self.ThemeName)
        b.Paint(false)
    end
    self:SetStatus(self.Status, self.StatusKind)
    self:_saveSettings()
end

---------------- dialogs (prompt / confirm)
function Executor:_buildDialogs()
    local U = self.UI
    local overlay = create("TextButton", {
        Name = "Overlay", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false,
        Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 80, Parent = U.Root,
    })
    local box = self:_frame(overlay, {
        Name = "Dialog", Color = "Element", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(320, 150),
        Radius = 10, Stroke = true, ZIndex = 81,
    })
    U.Dialog = {Overlay = overlay, Box = box}
    U.Dialog.Title = self:_text(box, "Title", {Font = Enum.Font.GothamBold, Size = 14, Position = UDim2.fromOffset(16, 12), UISize = UDim2.new(1, -32, 0, 20), ZIndex = 82})
    U.Dialog.Message = self:_text(box, "", {Color = "SubText", Size = 12, Position = UDim2.fromOffset(16, 36), UISize = UDim2.new(1, -32, 0, 34), YAlign = Enum.TextYAlignment.Top, Wrapped = true, ZIndex = 82})
    local inputFrame = self:_frame(box, {Name = "Input", Color = "Background", Position = UDim2.fromOffset(16, 74), Size = UDim2.new(1, -32, 0, 30), Radius = 6, Stroke = true, ZIndex = 82})
    U.Dialog.InputFrame = inputFrame
    U.Dialog.Input = create("TextBox", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -16, 1, 0), Text = "", Font = Enum.Font.Code, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 83, Parent = inputFrame,
    })
    self:Themed(function()
        U.Dialog.Input.TextColor3 = self.C.Text
        U.Dialog.Input.PlaceholderColor3 = self.C.SubText
    end)
    local btnRow = create("Frame", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12), Size = UDim2.fromOffset(240, 30), ZIndex = 82, Parent = box}, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Right,
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })
    U.Dialog.Buttons = btnRow
    U.Dialog.Cancel = self:_button(btnRow, {Name = "Cancel", Text = "Cancel", Style = "ghost", Size = UDim2.fromOffset(80, 30), LayoutOrder = 1, ZIndex = 83, Callback = function()
        self:_closeDialog(false)
    end})
    U.Dialog.Alt = self:_button(btnRow, {Name = "Alt", Text = "Alt", Style = "ghost", Size = UDim2.fromOffset(90, 30), LayoutOrder = 2, ZIndex = 83, Callback = function()
        self:_closeDialog("alt")
    end})
    U.Dialog.Ok = self:_button(btnRow, {Name = "Ok", Text = "OK", Style = "primary", Size = UDim2.fromOffset(80, 30), LayoutOrder = 3, ZIndex = 83, Callback = function()
        self:_closeDialog(true)
    end})
    self:Connect(U.Dialog.Input.FocusLost, function(enter)
        if enter and U.Dialog.Overlay.Visible and U.Dialog.WantsInput then
            self:_closeDialog(true)
        end
    end)
end

-- o = {Title, Message, Input = bool, Placeholder, Default, Ok = "OK", Alt = "Run", Danger = bool}; cb(result, text)
function Executor:Dialog(o, cb)
    local D = self.UI.Dialog
    D.Callback = cb
    D.WantsInput = o.Input == true
    D.Title.Text = o.Title or ""
    D.Message.Text = o.Message or ""
    D.InputFrame.Visible = D.WantsInput
    D.Input.PlaceholderText = o.Placeholder or ""
    D.Input.Text = o.Default or ""
    D.Box.Size = UDim2.fromOffset(o.Width or 320, D.WantsInput and 152 or 118)
    D.Message.Size = UDim2.new(1, -32, 0, D.WantsInput and 34 or 40)
    D.Ok:SetText(o.Ok or "OK")
    D.Ok.Button.Visible = true
    D.Alt.Button.Visible = o.Alt ~= nil
    if o.Alt then
        D.Alt:SetText(o.Alt)
    end
    D.Overlay.Visible = true
    if D.WantsInput then
        D.Input:CaptureFocus()
    end
end

function Executor:_closeDialog(result)
    local D = self.UI.Dialog
    if not D.Overlay.Visible then
        return
    end
    D.Overlay.Visible = false
    local cb = D.Callback
    D.Callback = nil
    if cb and result then
        safeCall(cb, result, D.Input.Text)
    end
end

function Executor:Prompt(title, placeholder, default, cb)
    self:Dialog({Title = title, Input = true, Placeholder = placeholder, Default = default, Ok = "OK"}, function(_, text)
        cb(text)
    end)
end

function Executor:Confirm(title, message, cb, okText)
    self:Dialog({Title = title, Message = message, Ok = okText or "Yes"}, function()
        cb()
    end)
end

---------------- resize grip + floating pill
function Executor:_buildResize()
    local U = self.UI
    local grip = create("TextButton", {
        Name = "Grip", BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(18, 18), ZIndex = 60, Parent = U.Root,
    })
    local gi = create("ImageLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = self:Icon("grip"), ScaleType = Enum.ScaleType.Fit, ImageTransparency = 0.4,
        ZIndex = 61, Parent = grip,
    })
    self:Themed(function()
        gi.ImageColor3 = self.C.SubText
    end)
    U.Grip = grip
    local dragging, start, startSize
    self:Connect(grip.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, start, startSize = true, input.Position, U.Root.AbsoluteSize
            local c
            c = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    c:Disconnect()
                end
            end)
        end
    end)
    self:Connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - start
            local scr = screenSize()
            local pos = U.Root.AbsolutePosition
            local w = math.clamp(startSize.X + d.X, 480, math.max(480, scr.X - pos.X))
            local h = math.clamp(startSize.Y + d.Y, 300, math.max(300, scr.Y - pos.Y))
            U.Root.Size = UDim2.fromOffset(w, h)
        end
    end)
end

function Executor:_buildPill()
    local U = self.UI
    local pill = create("TextButton", {
        Name = "Pill", AutoButtonColor = false, Text = "", BorderSizePixel = 0, Size = UDim2.fromOffset(42, 42), Position = UDim2.new(0, 14, 0.5, -21),
        Visible = false, ZIndex = 100, Parent = self.Gui,
    }, {corner(21)})
    local pi = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1,
        Image = self:Icon("terminal"), ScaleType = Enum.ScaleType.Fit, ZIndex = 101, Parent = pill,
    })
    local ps = create("UIStroke", {Thickness = 1.5, Parent = pill})
    self:Themed(function()
        pill.BackgroundColor3 = self.C.Accent
        pi.ImageColor3 = self.C.OnAccent
        ps.Color = self.C.Accent2
    end)
    U.Pill = pill
    local dragging, moved, start, startPos
    self:Connect(pill.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, moved, start, startPos = true, false, input.Position, pill.Position
            local c
            c = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    c:Disconnect()
                    if not moved then
                        self:Show()
                    end
                end
            end)
        end
    end)
    self:Connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - start
            if d.Magnitude > 6 then
                moved = true
            end
            if moved then
                local scr = screenSize()
                pill.Position = UDim2.fromOffset(math.clamp(startPos.X.Offset + d.X, 0, scr.X - 42), math.clamp(startPos.Y.Offset + d.Y + (startPos.Y.Scale * scr.Y), 0, scr.Y - 42))
            end
        end
    end)
end

---------------------------------------------------------------------
-- documents (editor tabs)
---------------------------------------------------------------------
function Executor:_onEdited(text)
    local d = self.Active
    if not d then
        return
    end
    d.Code = text
    local dirty = text ~= d.Saved
    if dirty ~= d.Dirty then
        d.Dirty = dirty
        self:_paintTabs()
    end
    self:_scheduleSession()
end

function Executor:_paintTabs()
    for _, d in ipairs(self.Docs) do
        local t = d.Tab
        if t then
            local active = d == self.Active
            t.Button.BackgroundColor3 = self.C.Element
            t.Button.BackgroundTransparency = active and 0 or 1
            t.Label.TextColor3 = active and self.C.Text or self.C.SubText
            t.Label.Text = (d.Dirty and "• " or "") .. d.Name
            t.Bar.Visible = active
            t.Bar.BackgroundColor3 = self.C.Accent
            t.Close.ImageColor3 = self.C.SubText
        end
    end
end

function Executor:_addTab(doc)
    local U = self.UI
    local width = math.clamp(textW(doc.Name, 12) + 52, 84, 190)
    local tab = create("TextButton", {
        Name = "Tab", Text = "", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.fromOffset(width, 26), LayoutOrder = doc.Id, ZIndex = 4,
        Parent = U.TabScroll,
    }, {corner(6)})
    local lbl = create("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0), Text = doc.Name, Font = Enum.Font.GothamMedium,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5, Parent = tab,
    })
    local bar = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, -14, 0, 2), BorderSizePixel = 0, ZIndex = 5, Parent = tab,
    }, {corner(1)})
    local close = create("ImageButton", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(14, 14),
        Image = self:Icon("x"), ScaleType = Enum.ScaleType.Fit, ZIndex = 6, Parent = tab,
    })
    doc.Tab = {Button = tab, Label = lbl, Bar = bar, Close = close}
    local lastClick = 0
    self:Connect(tab.MouseButton1Click, function()
        local now = os.clock()
        if self.Active == doc and now - lastClick < 0.4 then
            self:RenameDoc(doc)
        else
            self:SwitchDoc(doc)
        end
        lastClick = now
    end)
    self:Connect(close.MouseButton1Click, function()
        self:CloseDoc(doc)
    end)
end

function Executor:NewDoc(name, code, path)
    self.DocCounter = self.DocCounter + 1
    local doc = {Id = self.DocCounter, Name = name or ("Script " .. self.DocCounter), Code = code or "", Saved = (path and code) or "", Path = path, Dirty = false}
    table.insert(self.Docs, doc)
    self:_addTab(doc)
    self:SwitchDoc(doc)
    return doc
end

function Executor:SwitchDoc(doc)
    if self.Active and self.Active ~= doc then
        self.Active.Code = self.Editor:GetText()
    end
    self.Active = doc
    self.Editor:SetText(doc.Code)
    doc.Dirty = doc.Code ~= doc.Saved
    self:_paintTabs()
    self:_scheduleSession()
    if doc.Tab then
        local btn, scroll = doc.Tab.Button, self.UI.TabScroll
        task.defer(function()
            if btn.Parent then
                local x = btn.AbsolutePosition.X - scroll.AbsolutePosition.X + scroll.CanvasPosition.X
                if x < scroll.CanvasPosition.X or x + btn.AbsoluteSize.X > scroll.CanvasPosition.X + scroll.AbsoluteSize.X then
                    scroll.CanvasPosition = Vector2.new(math.max(x - 10, 0), 0)
                end
            end
        end)
    end
end

function Executor:CloseDoc(doc, force)
    if doc.Dirty and not force and doc.Code ~= "" then
        self:Dialog({Title = "Close '" .. doc.Name .. "'?", Message = "It has changes that are not saved.", Ok = "Close anyway", Alt = "Save"}, function(result)
            if result == "alt" then
                self:SaveDoc(doc, function()
                    self:CloseDoc(doc, true)
                end)
            else
                self:CloseDoc(doc, true)
            end
        end)
        return
    end
    local idx = table.find(self.Docs, doc)
    if not idx then
        return
    end
    table.remove(self.Docs, idx)
    if doc.Tab then
        doc.Tab.Button:Destroy()
    end
    if #self.Docs == 0 then
        self.Active = nil
        self:NewDoc()
    elseif self.Active == doc then
        self.Active = nil
        self:SwitchDoc(self.Docs[math.max(idx - 1, 1)])
    end
    self:_scheduleSession()
end

function Executor:RenameDoc(doc)
    self:Prompt("Rename tab", "Name", doc.Name, function(text)
        text = cleanName(text)
        doc.Name = text
        if doc.Tab then
            doc.Tab.Button.Size = UDim2.fromOffset(math.clamp(textW(text, 12) + 52, 84, 190), 26)
        end
        self:_paintTabs()
        self:_scheduleSession()
    end)
end

function Executor:FindDocByName(name)
    for _, d in ipairs(self.Docs) do
        if d.Name == name then
            return d
        end
    end
    return nil
end

---------------------------------------------------------------------
-- saved scripts (files when writefile exists, otherwise kept in memory for this session)
---------------------------------------------------------------------
function Executor:_scriptsDir()
    return self.Folder .. "/scripts"
end

function Executor:_storeList()
    local out = {}
    if self.FS then
        for _, p in ipairs(FS.list(self:_scriptsDir())) do
            local n = baseName(p)
            local stem = string.match(n, "^(.+)%.lua$") or string.match(n, "^(.+)%.txt$")
            if stem then
                out[#out + 1] = {name = stem, path = self:_scriptsDir() .. "/" .. n}
            end
        end
    else
        for name in pairs(self.Mem or {}) do
            out[#out + 1] = {name = name}
        end
    end
    table.sort(out, function(a, b)
        return string.lower(a.name) < string.lower(b.name)
    end)
    return out
end

function Executor:_storeRead(item)
    if self.FS then
        return FS.read(item.path)
    end
    return (self.Mem or {})[item.name]
end

function Executor:_storeWrite(name, code)
    name = cleanName(name)
    if self.FS then
        local path = self:_scriptsDir() .. "/" .. name .. ".lua"
        if FS.write(path, code) then
            return path
        end
        return nil
    end
    self.Mem = self.Mem or {}
    self.Mem[name] = code
    return name
end

function Executor:_storeDelete(item)
    if self.FS then
        return FS.delete(item.path)
    end
    if self.Mem then
        self.Mem[item.name] = nil
    end
    return true
end

function Executor:SaveDoc(doc, after)
    local function write(name)
        name = cleanName(name)
        local code = (doc == self.Active) and self.Editor:GetText() or doc.Code
        local path = self:_storeWrite(name, code)
        if not path then
            self:Toast("Could not save the file", "error")
            return
        end
        doc.Name, doc.Path, doc.Code, doc.Saved, doc.Dirty = name, path, code, code, false
        if doc.Tab then
            doc.Tab.Button.Size = UDim2.fromOffset(math.clamp(textW(name, 12) + 52, 84, 190), 26)
        end
        self:_paintTabs()
        self:RefreshScripts()
        self:_scheduleSession()
        self:Toast("Saved " .. name, "success")
        if after then
            safeCall(after)
        end
    end
    if doc.Path then
        write(doc.Name)
    else
        self:Prompt("Save script as", "Script name", doc.Name, write)
    end
end

function Executor:SaveActive()
    if self.Active then
        self:SaveDoc(self.Active)
    end
end

function Executor:OpenSaved(item)
    local path = item.path or item.name
    for _, d in ipairs(self.Docs) do
        if d.Path == path then
            self:SwitchDoc(d)
            return
        end
    end
    local code = self:_storeRead(item)
    if not code then
        self:Toast("Could not read " .. item.name, "error")
        return
    end
    self:NewDoc(item.name, code, path)
end

function Executor:_clearList()
    for _, c in ipairs(self.UI.List:GetChildren()) do
        if c.Name == "Row" or c.Name == "Empty" then
            c:Destroy()
        end
    end
end

function Executor:_emptyNote(text)
    local l = create("TextLabel", {
        Name = "Empty", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 60), Text = text, Font = Enum.Font.Gotham, TextSize = 11,
        TextWrapped = true, TextColor3 = self.C.SubText, ZIndex = 5, Parent = self.UI.List,
    })
    return l
end

function Executor:_row(height, order)
    local row = create("TextButton", {
        Name = "Row", Text = "", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, height), LayoutOrder = order, ZIndex = 5,
        Parent = self.UI.List,
    }, {corner(6)})
    local hover = false
    local function paint()
        row.BackgroundColor3 = hover and self.C.ElementHover or self.C.Element
    end
    paint()
    self:Connect(row.MouseEnter, function()
        hover = true
        paint()
    end)
    self:Connect(row.MouseLeave, function()
        hover = false
        paint()
    end)
    return row
end

function Executor:RefreshScripts()
    local U = self.UI
    if not U or self.Settings.SidebarTab ~= "Scripts" then
        return
    end
    self:_clearList()
    local filter = string.lower(U.Search.Text or "")
    local items = self:_storeList()
    local shown = 0
    for i, item in ipairs(items) do
        if filter == "" or string.find(string.lower(item.name), filter, 1, true) then
            shown = shown + 1
            local row = self:_row(32, i)
            create("TextLabel", {
                BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -66, 1, 0), Text = item.name, Font = Enum.Font.Gotham,
                TextSize = 12, TextColor3 = self.C.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6, Parent = row,
            })
            self:_button(row, {
                Name = "RunSaved", Icon = "play", Style = "flat", Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -30, 0.5, 0), ZIndex = 7, IconSize = 13,
                Callback = function()
                    local code = self:_storeRead(item)
                    if code then
                        self:Run(code, item.name)
                    end
                end,
            })
            self:_button(row, {
                Name = "DeleteSaved", Icon = "trash-2", Style = "danger", Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -4, 0.5, 0), ZIndex = 7, IconSize = 13,
                Callback = function()
                    self:Confirm("Delete '" .. item.name .. "'?", "This removes the saved script.", function()
                        self:_storeDelete(item)
                        self:RefreshScripts()
                    end, "Delete")
                end,
            })
            self:Connect(row.MouseButton1Click, function()
                self:OpenSaved(item)
            end)
        end
    end
    if shown == 0 then
        if #items == 0 then
            self:_emptyNote(self.FS and "No saved scripts yet.\nPress Save to keep a script." or "File access isn't available here, so saved scripts only last until you leave the game.")
        else
            self:_emptyNote("No script matches your search.")
        end
    end
end

---------------------------------------------------------------------
-- history
---------------------------------------------------------------------
function Executor:_addHistory(name, code, ok, ms)
    table.insert(self.History, 1, {Name = name, Code = string.sub(code, 1, 20000), Ok = ok, Ms = ms, Time = os.date("%H:%M:%S")})
    while #self.History > MAX_HISTORY do
        table.remove(self.History)
    end
    if self.Settings.SidebarTab == "History" then
        self:RefreshHistory()
    end
end

function Executor:RefreshHistory()
    local U = self.UI
    if not U or self.Settings.SidebarTab ~= "History" then
        return
    end
    self:_clearList()
    if #self.History == 0 then
        self:_emptyNote("Nothing has been run yet.")
        return
    end
    for i, h in ipairs(self.History) do
        local row = self:_row(40, i)
        local dot = create("Frame", {
            Position = UDim2.fromOffset(10, 16), Size = UDim2.fromOffset(8, 8), BorderSizePixel = 0, ZIndex = 6, Parent = row,
            BackgroundColor3 = h.Ok and self.C.Success or self.C.Error,
        }, {corner(4)})
        create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 3), Size = UDim2.new(1, -34, 0, 18), Text = h.Name, Font = Enum.Font.GothamMedium,
            TextSize = 12, TextColor3 = self.C.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6, Parent = row,
        })
        create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 21), Size = UDim2.new(1, -34, 0, 14), Text = h.Time .. "   " .. h.Ms .. " ms" .. (h.Ok and "" or "   failed"),
            Font = Enum.Font.Code, TextSize = 10, TextColor3 = self.C.SubText, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row,
        })
        self:Connect(row.MouseButton1Click, function()
            self:NewDoc(h.Name .. " (" .. h.Time .. ")", h.Code)
        end)
    end
end

---------------------------------------------------------------------
-- console
---------------------------------------------------------------------
local LOG_KEYS = {print = "Text", result = "Success", warn = "Warning", error = "Error", info = "Info"}

function Executor:_logMarkup(row)
    local color = hex(self.C[LOG_KEYS[row.Kind] or "Text"])
    local msg = esc(row.Text)
    if row.FromGame then
        msg = '<font color="' .. hex(self.C.SubText) .. '">[game]</font> ' .. msg
    end
    local ts = ""
    if self.Settings.Timestamps then
        ts = '<font color="' .. hex(self.C.SubText) .. '">' .. row.Time .. "</font>  "
    end
    return ts .. '<font color="' .. color .. '">' .. msg .. "</font>"
end

function Executor:_recolorLog()
    for _, row in ipairs(self.Rows) do
        if row.Label then
            row.Label.Text = self:_logMarkup(row)
        end
    end
    local U = self.UI
    for name, b in pairs(U and U.FilterBtns or {}) do
        b.On = (name == self.Settings.Filter)
        b.Paint(false)
    end
end

function Executor:_rowVisible(row)
    local f = self.Settings.Filter
    if f == "All" then
        return true
    end
    if f == "Print" then
        return row.Kind == "print" or row.Kind == "result"
    end
    return string.lower(f) == row.Kind
end

function Executor:SetFilter(name)
    self.Settings.Filter = name
    for n, b in pairs(self.UI.FilterBtns) do
        b.On = (n == name)
        b.Paint(true)
    end
    for _, row in ipairs(self.Rows) do
        row.Frame.Visible = self:_rowVisible(row)
    end
    self:_scrollLog()
end

function Executor:_scrollLog()
    if not self.Settings.AutoScroll then
        return
    end
    local log = self.UI.Log
    task.delay(0.04, function()
        if log.Parent then
            log.CanvasPosition = Vector2.new(0, math.max(log.AbsoluteCanvasSize.Y - log.AbsoluteSize.Y, 0))
        end
    end)
end

-- kind: "print" | "warn" | "error" | "info" | "result"
function Executor:Log(kind, text, fromGame)
    kind = string.lower(tostring(kind or "print"))
    if not LOG_KEYS[kind] then
        kind = "print"
    end
    local U = self.UI
    if not U or not U.Log or self.Destroyed then
        return
    end
    self.LogCounter = (self.LogCounter or 0) + 1
    local row = {Kind = kind, Text = tostring(text), Time = os.date("%H:%M:%S"), FromGame = fromGame}
    local frame = create("Frame", {
        Name = "Line", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self.LogCounter,
        ZIndex = 5, Parent = U.Log,
    })
    local lbl = create("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Enum.Font.Code, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, RichText = true, ZIndex = 6,
        TextColor3 = self.C.Text, Parent = frame,
    })
    row.Frame, row.Label = frame, lbl
    lbl.Text = self:_logMarkup(row)
    frame.Visible = self:_rowVisible(row)

    if kind == "error" then
        local chunk, line = Executor.ParseErrorLine(row.Text)
        if chunk and line then
            local jump = create("TextButton", {
                BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = frame,
            })
            self:Connect(jump.MouseButton1Click, function()
                self:JumpTo(chunk, line)
            end)
        end
    end

    table.insert(self.Rows, row)
    while #self.Rows > MAX_CONSOLE_LINES do
        local old = table.remove(self.Rows, 1)
        old.Frame:Destroy()
    end
    self:_scrollLog()
    return row
end

function Executor:JumpTo(chunk, line)
    local doc = self:FindDocByName(chunk) or self.Active
    if doc and doc ~= self.Active then
        self:SwitchDoc(doc)
    end
    if doc then
        self.Editor:GoToLine(line, true)
    end
end

function Executor:ClearConsole()
    for _, row in ipairs(self.Rows) do
        row.Frame:Destroy()
    end
    self.Rows = {}
end

local function setClipboard(text)
    local fn = (type(setclipboard) == "function" and setclipboard) or (type(toclipboard) == "function" and toclipboard)
    if fn then
        return (pcall(fn, text))
    end
    return false
end

function Executor:CopyConsole()
    local lines = {}
    for _, row in ipairs(self.Rows) do
        lines[#lines + 1] = "[" .. row.Time .. "] " .. row.Text
    end
    if setClipboard(table.concat(lines, "\n")) then
        self:Toast("Console copied", "success")
    else
        self:Toast("Clipboard is not available here", "warn")
    end
end

function Executor:_setCapture(on)
    if self.CaptureConn then
        self.CaptureConn:Disconnect()
        self.CaptureConn = nil
    end
    if on then
        self.CaptureConn = LogService.MessageOut:Connect(function(msg, mtype)
            if self.Destroyed or self.InternalPrint then
                return
            end
            local kind = "print"
            if mtype == Enum.MessageType.MessageError then
                kind = "error"
            elseif mtype == Enum.MessageType.MessageWarning then
                kind = "warn"
            elseif mtype == Enum.MessageType.MessageInfo then
                kind = "info"
            end
            self:Log(kind, msg, true)
        end)
    end
end

---------------------------------------------------------------------
-- running scripts
---------------------------------------------------------------------
function Executor:_makeEnv()
    if type(setfenv) ~= "function" then
        return nil
    end
    local base
    local okG, g = pcall(function()
        return type(getgenv) == "function" and getgenv() or nil
    end)
    if okG and g then
        base = g
    else
        local okF, f = pcall(getfenv, 0)
        base = okF and f or _G
    end
    local function join(...)
        local t = table.pack(...)
        for i = 1, t.n do
            t[i] = tostring(t[i])
        end
        return table.concat(t, "\t", 1, t.n)
    end
    local env = {}
    env.print = function(...)
        self:Log("print", join(...))
        if self.Settings.ForwardOutput and not self.Settings.CaptureGame then
            self.InternalPrint = true
            pcall(base.print or print, ...)
            self.InternalPrint = false
        end
    end
    env.warn = function(...)
        self:Log("warn", join(...))
        if self.Settings.ForwardOutput and not self.Settings.CaptureGame then
            self.InternalPrint = true
            pcall(base.warn or warn, ...)
            self.InternalPrint = false
        end
    end
    env.clear = function()
        self:ClearConsole()
    end
    return setmetatable(env, {__index = base, __newindex = base})
end

function Executor:Run(code, name, opts)
    opts = opts or {}
    if self.Destroyed then
        return false
    end
    code = code or self.Editor:GetText()
    name = name or (self.Active and self.Active.Name) or "script"
    if string.match(code, "^%s*$") then
        self:Toast("Nothing to run", "warn")
        return false
    end
    if type(loadstring) ~= "function" then
        self:Log("error", "loadstring is not available in this environment, so scripts cannot be run here.")
        self:SetStatus("No loadstring", "error")
        return false
    end
    local fn, err = loadstring(code, "=" .. string.gsub(name, "[\r\n]", " "))
    if not fn then
        self:Log("error", tostring(err))
        self:SetStatus("Syntax error", "error")
        self:_addHistory(name, code, false, 0)
        local _, line = Executor.ParseErrorLine(tostring(err))
        if line and not opts.Selection then
            self.Editor:GoToLine(line, true)
        end
        return false
    end
    local env = self:_makeEnv()
    if env then
        pcall(setfenv, fn, env)
    end
    self.Running = (self.Running or 0) + 1
    self:SetStatus("Running...", "running")
    self:Log("info", "Running " .. name .. (opts.Selection and " (selection)" or "") .. " ...")
    local started = os.clock()
    task.spawn(function()
        local th = coroutine.running()
        self.Threads[th] = true
        local results = table.pack(xpcall(fn, function(e)
            return {Message = tostring(e), Trace = debug.traceback("", 2)}
        end))
        self.Threads[th] = nil
        local ms = math.floor((os.clock() - started) * 1000 + 0.5)
        self.Running = math.max((self.Running or 1) - 1, 0)
        if self.Destroyed then
            return
        end
        local ok = results[1]
        if ok then
            local rv = {}
            for i = 2, results.n do
                rv[#rv + 1] = tostring(results[i])
            end
            if #rv > 0 then
                self:Log("result", "=> " .. table.concat(rv, ", "))
            end
            self:Log("info", string.format("Finished in %d ms", ms))
            if self.Running == 0 then
                self:SetStatus("Done in " .. ms .. " ms", "success")
            end
        else
            local e = results[2]
            local message = type(e) == "table" and e.Message or tostring(e)
            self.LastError = message
            self:Log("error", message)
            if type(e) == "table" and e.Trace then
                local shown = 0
                for line in string.gmatch(e.Trace, "[^\n]+") do
                    if not string.find(line, "DHExecutor", 1, true) and not string.find(line, "[C]", 1, true) and shown < 6 then
                        shown = shown + 1
                        self:Log("info", "    " .. line)
                    end
                end
            end
            self:SetStatus("Error", "error")
            local chunk, line = Executor.ParseErrorLine(message)
            if line and self.Active and chunk == self.Active.Name and not opts.Selection then
                self.Editor:FlashError(line)
            end
        end
        self:_addHistory(name, code, ok, ms)
    end)
    return true
end

function Executor:RunEditor()
    local sel = self.Editor:GetSelection()
    if sel and not string.match(sel, "^%s*$") then
        return self:Run(sel, self.Active and self.Active.Name, {Selection = true})
    end
    return self:Run()
end

function Executor:StopAll()
    local n = 0
    for th in pairs(self.Threads) do
        if type(task.cancel) == "function" then
            pcall(task.cancel, th)
        end
        self.Threads[th] = nil
        n = n + 1
    end
    self.Running = 0
    if n > 0 then
        self:Log("warn", "Stopped " .. n .. " running script" .. (n == 1 and "" or "s") .. ".")
        self:SetStatus("Stopped", "idle")
    else
        self:Toast("Nothing is running", "warn")
    end
end

function Executor:CheckSyntax()
    local code = self.Editor:GetText()
    if type(loadstring) ~= "function" then
        self:Toast("loadstring is not available here", "error")
        return
    end
    local fn, err = loadstring(code, "=" .. ((self.Active and self.Active.Name) or "script"))
    if fn then
        self:Toast("No syntax errors", "success")
        self:Log("info", "Syntax check passed.")
    else
        self:Log("error", tostring(err))
        local _, line = Executor.ParseErrorLine(tostring(err))
        if line then
            self.Editor:GoToLine(line, true)
        end
        self:Toast("Syntax error found", "error")
    end
end

---------------------------------------------------------------------
-- toolbar actions
---------------------------------------------------------------------
function Executor:CopyEditor()
    local sel = self.Editor:GetSelection()
    local text = sel or self.Editor:GetText()
    if setClipboard(text) then
        self:Toast(sel and "Selection copied" or "Script copied", "success")
    else
        self:Toast("Clipboard is not available here", "warn")
    end
end

function Executor:PasteIntoEditor()
    local ok, text = pcall(function()
        if type(getclipboard) == "function" then
            return getclipboard()
        end
    end)
    if ok and type(text) == "string" and text ~= "" then
        self.Editor:Insert(text)
        self:Toast("Pasted", "success")
    else
        self:Toast("Paste isn't supported here, long-press the editor instead", "warn")
    end
end

function Executor:ClearEditor()
    if self.Editor:GetText() == "" then
        return
    end
    self:Confirm("Clear the editor?", "This removes everything in the current tab.", function()
        self.Editor:SetText("")
        self:_onEdited("")
    end, "Clear")
end

function Executor:ToggleFind(state)
    if state == nil then
        state = not self.FindOpen
    end
    self.FindOpen = state
    self:_layout()
    if state then
        local sel = self.Editor:GetSelection()
        if sel and not string.find(sel, "\n", 1, true) and #sel < 80 then
            self.UI.FindBox.Text = sel
        end
        self.UI.FindBox:CaptureFocus()
    else
        self.Editor:ClearMatch()
    end
end

function Executor:FindStep(backwards, fromStart)
    local U = self.UI
    local q = U.FindBox.Text
    if q == "" then
        self.Editor:ClearMatch()
        U.FindCount.Text = ""
        return
    end
    local text = self.Editor:GetText()
    local m = self.Editor.ShownMatch
    local from
    if fromStart then
        from = m and m[1] or 1
    elseif backwards then
        from = m and m[1] or (#text + 1)
    else
        from = m and (m[2] + 1) or 1
    end
    local s, e = Executor.Find(text, q, from, self.FindCase, backwards)
    local count, init = 0, 1
    local hay, needle = text, q
    if not self.FindCase then
        hay, needle = string.lower(text), string.lower(q)
    end
    while count < 999 do
        local a, b = string.find(hay, needle, init, true)
        if not a then
            break
        end
        count = count + 1
        init = b + 1
    end
    if s then
        self.Editor:ShowMatch(s, e)
        U.FindCount.Text = count .. " found"
    else
        self.Editor:ClearMatch()
        U.FindCount.Text = "0 found"
    end
end

function Executor:ReplaceCurrent()
    local m = self.Editor.ShownMatch
    if not m then
        self:FindStep(false)
        return
    end
    local text = self.Editor:GetText()
    local rep = self.UI.ReplaceBox.Text
    local newText = string.sub(text, 1, m[1] - 1) .. rep .. string.sub(text, m[2] + 1)
    self.Editor:SetText(newText, true)
    self:_onEdited(newText)
    local p = m[1] + #rep - 1
    self.Editor.ShownMatch = {p, p}
    self:FindStep(false)
end

function Executor:ReplaceEverything()
    local q = self.UI.FindBox.Text
    if q == "" then
        return
    end
    local newText, n = Executor.ReplaceAll(self.Editor:GetText(), q, self.UI.ReplaceBox.Text, self.FindCase)
    if n > 0 then
        self.Editor:SetText(newText, true)
        self:_onEdited(newText)
    end
    self:Toast(n .. " replaced", n > 0 and "success" or "warn")
    self.UI.FindCount.Text = ""
end

local function httpGet(url)
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(body) == "string" then
        return body
    end
    local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or (syn and syn.request)
    if req then
        local ok2, res = pcall(req, {Url = url, Method = "GET"})
        if ok2 and type(res) == "table" and res.Body then
            return res.Body
        end
    end
    return nil, "request failed"
end
Executor._httpGet = httpGet

function Executor:OpenUrlDialog()
    self:Dialog({
        Title = "Load a script from a URL", Message = "Open it in a new tab, or run it right away.", Input = true,
        Placeholder = "https://...", Ok = "Open", Alt = "Run", Width = 340,
    }, function(result, url)
        url = string.match(url or "", "^%s*(.-)%s*$")
        if url == "" then
            return
        end
        self:SetStatus("Downloading...", "running")
        task.spawn(function()
            local body, err = httpGet(url)
            if not body then
                self:Log("error", "Could not download " .. url .. " (" .. tostring(err) .. ")")
                self:SetStatus("Download failed", "error")
                return
            end
            local name = string.match(url, "([^/]+)$") or "url script"
            name = cleanName(string.gsub(name, "%.lua$", ""))
            if result == "alt" then
                self:Run(body, name)
            else
                self:NewDoc(name, body)
                self:SetStatus("Ready", "idle")
            end
        end)
    end)
end

---------------------------------------------------------------------
-- settings + session files
---------------------------------------------------------------------
local SAVED_SETTINGS = {
    "Highlight", "AutoPairs", "AutoIndent", "FontSize", "Timestamps", "AutoScroll", "CaptureGame", "ForwardOutput", "Theme", "Sidebar",
    "ConsoleHeight", "Filter", "SidebarTab",
}

function Executor:_saveSettings()
    if not self.FS or self.Destroyed then
        return
    end
    local data = {}
    for _, k in ipairs(SAVED_SETTINGS) do
        data[k] = self.Settings[k]
    end
    local ok, json = pcall(function()
        return HttpService:JSONEncode(data)
    end)
    if ok then
        FS.write(self.Folder .. "/settings.json", json)
    end
end

function Executor:_loadSettings()
    local raw = FS.read(self.Folder .. "/settings.json")
    if not raw then
        return
    end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if ok and type(data) == "table" then
        for _, k in ipairs(SAVED_SETTINGS) do
            if data[k] ~= nil and type(data[k]) == type(self.Settings[k]) then
                self.Settings[k] = data[k]
            end
        end
    end
end

function Executor:_scheduleSession()
    self.SessionToken = (self.SessionToken or 0) + 1
    local token = self.SessionToken
    task.delay(1.2, function()
        if token == self.SessionToken and not self.Destroyed then
            self:_saveSession()
        end
    end)
end

function Executor:_saveSession()
    if not self.FS then
        return
    end
    if self.Active then
        self.Active.Code = self.Editor:GetText()
    end
    local docs, active = {}, 1
    for i, d in ipairs(self.Docs) do
        docs[i] = {Name = d.Name, Code = d.Code, Path = d.Path, Saved = d.Saved}
        if d == self.Active then
            active = i
        end
    end
    local ok, json = pcall(function()
        return HttpService:JSONEncode({Docs = docs, Active = active})
    end)
    if ok then
        FS.write(self.Folder .. "/session.json", json)
    end
end

local WELCOME = [[-- DH Executor
-- Write Lua here and press Run (F5 or Ctrl+Enter).
-- print / warn go to the console below.

print("Hello from DH Executor!")
]]

function Executor:_restoreSession()
    local restored = false
    if self.FS then
        local raw = FS.read(self.Folder .. "/session.json")
        if raw then
            local ok, data = pcall(function()
                return HttpService:JSONDecode(raw)
            end)
            if ok and type(data) == "table" and type(data.Docs) == "table" and #data.Docs > 0 then
                for _, d in ipairs(data.Docs) do
                    if type(d.Name) == "string" and type(d.Code) == "string" then
                        self.DocCounter = self.DocCounter + 1
                        local doc = {Id = self.DocCounter, Name = d.Name, Code = d.Code, Path = d.Path, Saved = d.Saved or "", Dirty = false}
                        doc.Dirty = doc.Code ~= doc.Saved
                        table.insert(self.Docs, doc)
                        self:_addTab(doc)
                    end
                end
                if #self.Docs > 0 then
                    restored = true
                    self:SwitchDoc(self.Docs[math.clamp(tonumber(data.Active) or 1, 1, #self.Docs)])
                end
            end
        end
    end
    if not restored then
        self:NewDoc("Script 1", WELCOME)
        self.Active.Saved = ""
    end
    self:SetFilter(self.Settings.Filter)
    self:SetSidebarMode(self.Settings.SidebarTab)
    self.Editor.OnChange = function(text)
        self:_onEdited(text)
    end
    self:Themed(function()
        self:_recolorLog()
        self:_paintTabs()
    end)
    local caps = {
        "loadstring: " .. (type(loadstring) == "function" and "yes" or "NO"),
        "files: " .. (self.FS and "yes" or "no"),
        "clipboard: " .. ((type(setclipboard) == "function" or type(toclipboard) == "function") and "yes" or "no"),
        "setfenv: " .. (type(setfenv) == "function" and "yes" or "no"),
    }
    self:Log("info", "DH Executor " .. Executor.Version .. " ready  (" .. table.concat(caps, ", ") .. ")")
    if self.Settings.CaptureGame then
        self:_setCapture(true)
    end
end

---------------------------------------------------------------------
-- keyboard
---------------------------------------------------------------------
function Executor:_bindInput()
    self:Connect(UserInputService.InputBegan, function(input, processed)
        if self.Destroyed or input.UserInputType ~= Enum.UserInputType.Keyboard then
            return
        end
        local key = input.KeyCode
        local typing = UserInputService:GetFocusedTextBox() ~= nil
        if key == self.ToggleKey and not typing then
            self:Toggle()
            return
        end
        if not self.Visible then
            return
        end
        if processed and not typing then
            return
        end
        local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
            or UserInputService:IsKeyDown(Enum.KeyCode.LeftMeta)
        if key == Enum.KeyCode.F5 or (ctrl and key == Enum.KeyCode.Return) then
            self.Editor.SuppressNewline = true
            task.delay(0.15, function()
                self.Editor.SuppressNewline = false
            end)
            self:RunEditor()
        elseif ctrl and key == Enum.KeyCode.S then
            self:SaveActive()
        elseif ctrl and key == Enum.KeyCode.F then
            self:ToggleFind(true)
        elseif ctrl and key == Enum.KeyCode.N then
            self:NewDoc()
        elseif ctrl and key == Enum.KeyCode.W then
            if self.Active then
                self:CloseDoc(self.Active)
            end
        elseif ctrl and key == Enum.KeyCode.L then
            self:ClearConsole()
        elseif key == Enum.KeyCode.Escape then
            if self.UI.Dialog.Overlay.Visible then
                self:_closeDialog(false)
            elseif self.UI.SettingsPop.Visible then
                self:ToggleSettings(false)
            elseif self.FindOpen then
                self:ToggleFind(false)
            end
        end
    end)
end

---------------------------------------------------------------------
-- construction + public api
---------------------------------------------------------------------
function Executor.new(opts)
    opts = opts or {}
    local self = setmetatable({}, Executor)
    self.Opts = opts
    self.Library = opts.Library
    self.Folder = opts.Folder or DEFAULT_FOLDER
    self.Title = opts.Title or "DH Executor"
    self.Connections, self.Painters, self.Docs, self.History, self.Rows, self.Threads = {}, {}, {}, {}, {}, {}
    self.DocCounter, self.Running = 0, 0
    self.Visible, self.Destroyed = false, false
    self.ToggleKey = opts.ToggleKey or Enum.KeyCode.Insert
    self.FS = FS.available()
    self.Settings = {
        Highlight = true, AutoPairs = true, AutoIndent = true, FontSize = 14, Timestamps = true, AutoScroll = true, CaptureGame = false,
        ForwardOutput = true, Theme = opts.Theme or "Black", Sidebar = true, ConsoleHeight = 150, Filter = "All", SidebarTab = "Scripts",
    }
    if self.FS then
        FS.ensure(self.Folder)
        FS.ensure(self.Folder .. "/scripts")
        self:_loadSettings()
    end
    if opts.Theme then
        self.Settings.Theme = opts.Theme
    end
    local scr = screenSize()
    if scr.X < 700 and opts.Sidebar == nil then
        self.Settings.Sidebar = false   -- small screens: sidebar starts closed (button in the top left opens it)
    end
    self:_setPalette(self.Settings.Theme)
    self:_buildGui()
    self:_restoreSession()
    self:_bindInput()
    if opts.StartVisible ~= false then
        self:Show()
    else
        self.UI.Pill.Visible = true
    end
    return self
end

function Executor:Show()
    if self.Destroyed then
        return
    end
    self.Visible = true
    local U = self.UI
    U.Pill.Visible = false
    self.Root.Visible = true
    self:_layout()
    self.Editor.Refresh()
    tween(self.Root, {GroupTransparency = 0}, 0.22)
end

function Executor:Hide()
    if self.Destroyed then
        return
    end
    self.Visible = false
    self:ToggleSettings(false)
    local tw = tween(self.Root, {GroupTransparency = 1}, 0.16)
    self.UI.Pill.Visible = true
    tw.Completed:Connect(function()
        if not self.Visible and self.Root then
            self.Root.Visible = false
        end
    end)
end

function Executor:Toggle()
    if self.Visible then
        self:Hide()
    else
        self:Show()
    end
end

function Executor:SetToggleKey(key)
    self.ToggleKey = key
end

function Executor:OpenScript(name, code)
    return self:NewDoc(name, code)
end

function Executor:GetCode()
    return self.Editor:GetText()
end

function Executor:SetCode(code)
    self.Editor:SetText(code)
    self:_onEdited(code)
end

function Executor:Destroy()
    if self.Destroyed then
        return
    end
    self:_saveSession()
    self:_saveSettings()
    self.Destroyed = true
    self:StopAll()
    for _, c in ipairs(self.Connections) do
        pcall(function()
            c:Disconnect()
        end)
    end
    if self.CaptureConn then
        self.CaptureConn:Disconnect()
    end
    for _, plugin in pairs(self.Plugins or {}) do
        if type(plugin.Destroy) == "function" then
            pcall(plugin.Destroy, plugin)
        end
    end
    if self.Gui then
        self.Gui:Destroy()
    end
end

-- plugins (like the AI panel) register themselves here so they are closed together with the executor
function Executor:AddPlugin(name, plugin)
    self.Plugins = self.Plugins or {}
    self.Plugins[name] = plugin
end

Executor.FS = FS
Executor.Create = create
Executor.Tween = tween

return Executor
