local json = require('bots.ts_libs.utils.json')
local Version = require 'bots.FuncLib.systems.version'
local Utils = require 'bots.FuncLib.systems.utils'
local teamNames = require 'bots.FuncLib.data.team_names'
local Localization = require 'bots/FuncLib/systems/localization'
require 'bots.FretBots.Utilities'
require 'bots.FretBots.Timers'

local Chat = { }
-- OpenAI ApiKey
local API_KEY = ''

local recordedMessages = {}
local maxpromptsLength = 3
local countErrorMsg = 0
local chatUpdateTimerName = "chatUpdate"
local chatVersionDetermineTime = -45

function Chat:SendMessageToBackend(inputText, playerInfo)
    local inputContent
    if playerInfo ~= nil then
        inputContent = {player = playerInfo, said = inputText}
    end
    local inputData = ConstructChatBotRequest(json.encode(inputContent))
    Chat:SendHttpRequest('chat', inputData)
end

local lifecycleFailures = {}
local function requestFailure(api, status, reason, serverMessage)
    -- Automatic online registration is separate from local bot/stat initialization.
    if (api == 'start' or api == 'end') and not serverMessage then
        local key = api..':'..tostring(status)..':'..reason
        if not lifecycleFailures[key] then
            lifecycleFailures[key] = true
            require('bots/FuncLib/systems/log').emit('[FRET_HTTP] api='..api..' status='..tostring(status)..' reason='..reason..' local_initialization=independent')
        end
    else
        Chat:HandleFailMessage(serverMessage or Localization.Get('fret_req_error_msg'), false)
    end
end

function Chat:SendHttpRequest(api, inputData, callback)
    local ok, err = pcall(function()
        local jsonString = json.encode(inputData)
        -- Local lobbies can expose the HTTP function but return no request handle.
        -- This optional service must not raise an exception during local initialization.
        if type(CreateHTTPRequest) ~= 'function' then
            requestFailure(api, nil, 'request_unavailable'); return
        end
        local request = CreateHTTPRequest("POST", "https://chatgpt-with-dota2bot.onrender.com/"..api)
        if request == nil then
            requestFailure(api, nil, 'request_unavailable'); return
        end
        request:SetHTTPRequestHeaderValue("Content-Type", "application/json")
        request:SetHTTPRequestRawPostBody("application/json", jsonString)
        request:SetHTTPRequestHeaderValue("Authorization", API_KEY)
        request:Send(function(response)
            local status = type(response) == 'table' and response.StatusCode or nil
            local body = type(response) == 'table' and response.Body or nil
            local decoded, value = pcall(json.decode, body or '')
            local object = decoded and type(value) == 'table' and value or nil
            if object and object.error then
                local message = object.message or object.error
                requestFailure(api, status, 'server_rejection', type(message) == 'string' and message or Localization.Get('fret_req_error_msg'))
                return
            end
            if status ~= 200 then requestFailure(api, status, 'transport'); return end
            if callback then
                if not object then requestFailure(api, status, 'invalid_json'); return end
                local success, callbackError = pcall(callback, object)
                if not success then
                    require('bots/FuncLib/systems/log').emit('[FRET_HTTP] api='..api..' reason=callback_error detail='..tostring(callbackError))
                end
            elseif type(body) == 'string' then
                Chat:HandleResponseMessage(jsonString, body)
            else requestFailure(api, status, 'missing_body') end
        end)
    end)
    if not ok then requestFailure(api, nil, 'request_setup'); require('bots/FuncLib/systems/log').emit('[FRET_HTTP] api='..api..' detail='..tostring(err)) end
end

function Chat.StartCallback(resJsonObj)
	if type(resJsonObj) == 'table' and tonumber(resJsonObj.updates_behind) and tonumber(resJsonObj.updates_behind) > 0 then
        log('Script is out of date.')
        Timers:CreateTimer(chatUpdateTimerName, {endTime = 1, callback = Chat['NotifyUpdate']} )
    end
end

function Chat:NotifyUpdate()
	local gameTime = Utilities:GetAbsoluteTime()
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_PRE_GAME and gameTime > chatVersionDetermineTime then
        Utilities:Print(Localization.Get('newer_version'), MSG_WARNING)
		Timers:RemoveTimer(chatUpdateTimerName)
        return nil
    end
	return 1
end

local function getFormattedGameTime()
    local gameTime = Utilities:GetTime()
    local minutes = math.floor(gameTime / 60)
    local seconds = math.floor(gameTime % 60)
    return string.format("%dm:%ds", minutes, seconds)
end

function ConstructChatBotRequest(inputContent)
    local contentStruct = {
        all_heroes_in_game = Utilities:HeroStatsInGame(AllUnits),
        current_game_time = getFormattedGameTime(),
        locale_language_code = Localization.GetLocale(),
    }
    table.insert(recordedMessages, 1, { role = "user", content = json.encode(contentStruct)})
    table.insert(recordedMessages, { role = "user", content = inputContent })

    -- Initialize data table
    local data = { prompts = {}, version = Version.number, scriptID = Utils.ScriptID, nameSuffix = teamNames.defaultPostfix }

    -- Copy global messages into data.prompts
    for _, message in ipairs(recordedMessages) do
        table.insert(data.prompts, message)
    end

    if #data.prompts > maxpromptsLength then
        for i = 1, #data.prompts - maxpromptsLength - 1 do
            table.remove(data.prompts, 2)
        end
    end

    return data
end

local function getRandomBot()
    local val
	for team = 2, 3 do
    local temp = math.random(1, #AllBots[team])
    for idx, value in pairs(AllBots[team]) do
        val = value
        if idx == temp then
            return value
        end
    end
    end
    return val
end

local function splitHeroNameFromMessage(message)
    local hero_pattern = "(npc_dota_hero_[%w_]+)" 
    local before_hero, hero_name, _ = message:match("^(.-)(" .. hero_pattern .. ")(.*)$")
    if before_hero and hero_name then
        return before_hero, hero_name
    else
        return message, nil  -- If no hero name is found, return the original message and nil
    end
end

function Chat:HandleFailMessage(message, isBotSay)
    -- log("API Failure: " .. message)
    countErrorMsg = countErrorMsg + 1
    if countErrorMsg <= 3 then
        if isBotSay then
            local aBot = getRandomBot()
            if aBot ~= nil then
                Say(aBot, message, false)
            end
        else
            Utilities:Print(message, MSG_WARNING)
        end
    else
        log("[ERROR] Cannot get valid repsonse from Chat server. Hide the errors to avoid spams.")
    end
    if countErrorMsg >= 6 then
        -- Reset count every 5 times so users can get re-notified about the error.
        countErrorMsg = 0
    end
end

function Chat:HandleResponseMessage(inputText, message)
    -- log("API Response: " .. message)
    local foundBot = false
    local aiText, heroHame = splitHeroNameFromMessage(message)
    if heroHame then
        for team = 2, 3 do
            for _, bot in ipairs(AllBots[team]) do
                if bot.stats.isBot and bot.stats.internalName == heroHame then
                    Say(bot, aiText, false)
                    foundBot = true
                end
            end
        end
    end
    if not foundBot then
        local aBot = getRandomBot()
        if aBot ~= nil then
            Say(aBot, aiText, false)
        end
    end
    if not heroHame then
        return
    end
    table.insert(recordedMessages, { role = "assistant", content = message })
end

return Chat