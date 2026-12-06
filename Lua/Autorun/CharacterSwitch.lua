if SERVER or Game.IsSingleplayer then return end

print("[CharacterSwitch] CLIENT SCRIPT LOADED")


local playableCharacterList = {}
local initialized = false
local requestedData = false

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
    msg.WriteUInt16(targetChar.ID)
    Networking.Send(msg)
end

local function AskForPlayableCharacterList()
    local msg = Networking.Start("GetPlayableCharacterIDList")
    msg.WriteBoolean(true)
    Networking.Send(msg)
end

local function CycleCharacter(offset)
    local currentCharacter = Character.Controlled
    local amount = #playableCharacterList
    local currentCharacterIndex = 0

    if amount <= 1 then return end

    for _, character in pairs(playableCharacterList) do
        if (character == currentCharacter) then
            currentCharacterIndex = _
            break
        end
    end

    for i = 1, amount - 1 do
        local index = ((currentCharacterIndex - 1 + offset * i) % amount) + 1
        local character = playableCharacterList[index]

        if character ~= nil and Util.FindClientCharacter(character) == nil then
            ChangeCharacter(character)
            return
        end
    end
end

local function RefreshData()
    print("[CharacterSwitch] Requesting playable characters from server")
    AskForPlayableCharacterList()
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

Networking.Receive("PlayableCharacterIDList", function(msg)
    playableCharacterList = {}

    local amount = msg.ReadInt32()

    for i = 1, amount do
        local id = msg.ReadUInt16()

        local character = Entity.FindEntityByID(id)

        if character ~= nil then
            table.insert(playableCharacterList, character)
        end
    end

    initialized = true
end)

Hook.Add("think", "Initialize", function()
    if Character.Controlled == nil then return end

    if not requestedData then
        RefreshData()
        requestedData = true
    end
end)

Hook.Add("roundStart", "ResetInitializedOnRoundStart", function()
    initialized = false
    requestedData = false
    local playableCharacterList = {}
end)

Hook.Add("roundEnd", "ResetInitializedOnRoundEnd", function()
    initialized = false
    requestedData = false
    local playableCharacterList = {}
end)
