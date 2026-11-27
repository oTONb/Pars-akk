-- WatchBot: раз в 60 секунд сообщает серверу, что аккаунт в игре.
-- Перед загрузкой задаются getgenv().WatchCode и getgenv().WatchRepo ("login/repo/main").
local env = getgenv and getgenv() or _G
local code, repo = env.WatchCode, env.WatchRepo
if not code or not repo then
    warn("[watch] не заданы WatchCode / WatchRepo")
    return
end

local send = (syn and syn.request) or (http and http.request) or http_request or request
if not send then
    warn("[watch] этот executor не умеет отправлять HTTP-запросы")
    return
end

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

if not game:IsLoaded() then game.Loaded:Wait() end
while not Players.LocalPlayer do task.wait(1) end
local account = Players.LocalPlayer.Name

-- повторный запуск останавливает предыдущую копию
local run = {}
env.WatchRun = run

local server

local function fetchServer()
    local ok, text = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/" .. repo .. "/url.txt?t=" .. os.time())
    end)
    if ok then
        local url = string.match(text, "https://[%w%-]+%.trycloudflare%.com")
        if url then server = url end
    end
end

-- окно "Disconnected" / кик: скрипт ещё жив, но игра уже нет
local function disconnected()
    local ok, found = pcall(function()
        local gui = CoreGui:FindFirstChild("RobloxPromptGui")
        local overlay = gui and gui:FindFirstChild("promptOverlay")
        return overlay ~= nil and overlay:FindFirstChild("ErrorPrompt") ~= nil
    end)
    return ok and found
end

local function ping()
    local ok, response = pcall(send, {
        Url = server .. "/ping",
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = HttpService:JSONEncode({ code = code, account = account }),
    })
    if not ok or type(response) ~= "table" then return nil end
    return response.StatusCode or response.status_code
end

task.spawn(function()
    task.wait(math.random(0, 10))
    while env.WatchRun == run do
        if not disconnected() then
            if not server then fetchServer() end
            if server then
                local status = ping()
                if status == 403 then
                    warn("[watch] код не принят, возьми новый скрипт в боте")
                    server = nil
                    task.wait(240)
                elseif status ~= 200 and status ~= 409 and status ~= 429 then
                    -- адрес мог смениться: берём заново и пробуем сразу
                    local old = server
                    fetchServer()
                    if server ~= old then ping() end
                end
            end
        end
        task.wait(60)
    end
end)
print("[watch] запущен для " .. account)
