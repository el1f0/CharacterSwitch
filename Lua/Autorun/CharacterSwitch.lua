if SERVER or Game.IsSingleplayer then return end

print("[CharacterSwitch] CLIENT SCRIPT LOADED")

local localClient = nil
local mainCharacter = nil
local myTeamID = nil
local playableCharacterList = {}
local initialized = false
local refreshedData = false
local playableCharacterAmount = #playableCharacterList

local function FindMainCharacter()
    print("[CharacterSwitch] Finding main character")
    for _, client in pairs(Client.ClientList) do
        if client.Character == Character.Controlled and Character.Controlled ~= nil then
            localClient = client
            mainCharacter = localClient.Character
            myTeamID = mainCharacter.TeamID
            print("[CharacterSwitch] Found main character: ", mainCharacter.Name)
            return true
        end
    end
    print("[CharacterSwitch] Failed to find main character")
    return false
end

local function EnableOrderGlow(character)
    -- Currently broken
    local cm = Game.GameSession.CrewManager

    if Character.Controlled ~= character then
        if character.CurrentOrders ~= nil then
            for _, order in pairs(character.CurrentOrders) do
                if order ~= nil then
                    print("[CharacterSwitch] Refreshing highlight: ", character.Name)
                    cm.SetOrderHighlight(
                        character,
                        order.Identifier,
                        order.Option
                    )
                end
            end
        end
    else
        print("[CharacterSwitch] Waiting for character switch")
        Timer.Wait(function()
            EnableOrderGlow(character)
        end, 10)
    end
end


local function ChangeCharacter(targetChar)
    --EnableOrderGlow(Character.Controlled)
    local msg = Networking.Start("ChangeCharacter")
    msg.WriteString(targetChar.Name)
    Networking.Send(msg)
end

local function RefreshPlayableCharacterList()
    print("[CharacterSwitch] Refreshing character list")
    playableCharacterList = {}

    for _, character in pairs(Character.CharacterList) do
        if character ~= nil
                        and not character.IsDead
                        and character.TeamID == myTeamID then
            table.insert(playableCharacterList, character)
        end
    end
end

local function CycleCharacter(offset)
    local startOffset = offset
    if #playableCharacterList <= 1 then return end
    for _, character in pairs(playableCharacterList) do
        if character == localClient.Character then
            currentCharacterIndex = _
            break
        else
            currentCharacterIndex = 0
        end
    end

    while true do
        if (currentCharacterIndex + offset > #playableCharacterList) then
            currentCharacterIndex = 0
            offset = startOffset
        elseif (currentCharacterIndex + offset <= 0) then
            currentCharacterIndex = #playableCharacterList + 1
            offset = startOffset
        end

        if Util.FindClientCharacter(playableCharacterList[currentCharacterIndex+offset]) == nil then
            ChangeCharacter(playableCharacterList[currentCharacterIndex+offset])
            break
        elseif offset >= #playableCharacterList then
            break
        else
            if offset > 0 then
                offset = offset + 1
            elseif offset < 0 then
                offset = offset - 1
            end
        end
    end
end

local function RefreshData(loop)
    if loop == true then
        Timer.Wait(function()
            if FindMainCharacter() then
                RefreshPlayableCharacterList()
                refreshedData = true
                return
            else
                Timer.Wait(function()
                    RefreshData(true)
                end, 500)
            end
        end, 500)
    else
        FindMainCharacter()
        RefreshPlayableCharacterList()
        refreshedData = true
    end
end

Hook.Add("think", "CycleCharacter", function()
    if not initialized then return end
    if GUI.KeyboardDispatcher.Subscriber ~= nil then
        return
    end

    if PlayerInput.KeyHit(InputType.SelectNextCharacter) then
        print("[CharacterSwitch] Next character")
        CycleCharacter(1)

    elseif PlayerInput.KeyHit(InputType.SelectPreviousCharacter) then
        print("[CharacterSwitch] Previous character")
        CycleCharacter(-1)
    end
end)

Hook.Patch(
    "CrewOrderReordered",
    "Barotrauma.CrewManager",
    "OnCrewListRearranged",
    {
        "Barotrauma.GUIListBox",
        "System.Object"
    },
    function(instance, ptable)

        local crewList = ptable["crewList"]
        local draggedElementData = ptable["draggedElementData"]
        local character = draggedElementData
        local children = crewList.Content.Children

        if (crewList.HasDraggedElementIndexChanged) then
            print("[CharacterSwitch] CREW REORDERED")
            playableCharacterList = {}
            for component in children do
                if component ~= nil then
                    table.insert(playableCharacterList, component.UserData)
                end
            end
        else
            for playableCharacter in playableCharacterList do
                if character == playableCharacter and Util.FindClientCharacter(character) == nil then
                    ChangeCharacter(character)
                end
            end
        end


        return nil
    end,
    Hook.HookMethodType.After
)

Networking.Receive("PlayableCharacterAmount", function(msg)
   playableCharacterAmount = msg.ReadInt32()
   print("amount: ", playableCharacterAmount)
end)

local function AskForPlayableCharacterAmount()
    local msg = Networking.Start("GetPlayableCharacterAmount")
    msg.WriteBoolean(true)
    Networking.Send(msg)
end

Hook.Add("think", "Initialize", function()
    local character = Character.Controlled
    if character == nil then return end

    if not refreshedData then
        RefreshData(True)
    elseif (#playableCharacterList ~= playableCharacterAmount) then
        initialized = false
        print("[CharacterSwitch] CharacterList size mismatch: ", playableCharacterAmount, " ", #playableCharacterList)
        AskForPlayableCharacterAmount()
        RefreshPlayableCharacterList()
    elseif refreshedData then
        initialized = true
    end
end)

Hook.Add("roundStart", "ResetInitializedOnRoundStart", function()
    initialized = false
    refreshedData = false
    playableCharacterAmount = 0
end)

Hook.Add("roundEnd", "ResetInitializedOnRoundEnd", function()
    initialized = false
    refreshedData = false
    playableCharacterAmount = 0
end)
