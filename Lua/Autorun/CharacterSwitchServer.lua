if CLIENT then return end

print("[CharacterSwitch] SERVER SCRIPT LOADED")

local clientNameList = {}

local function UpdateClientNameList()
    clientNameList = {}
    for _, client in pairs(Client.ClientList) do
        if client.Character ~= nil then
            table.insert(clientNameList, client.Name)
        end
    end
end

local function ChangeCharacter(clientName, targetName)
    local command = string.format('setclientcharacter "%s" "%s"', clientName, targetName)
    Game.ExecuteCommand(command)
    print("[CharacterSwitch] Changed Character to ", targetName)
end

local function SendPlayableCharacterAmount(client)
    if (client == nil) then
        print("send all")
        for _, client in pairs(Client.ClientList) do
            if client.Character ~= nil then
                local characterListSize = 0
                for _, character in pairs(Character.CharacterList) do
                    if character ~= nil
                                    and not character.IsDead
                                    and character.TeamID == client.Character.TeamID then
                        characterListSize = characterListSize + 1
                    end
                end


                local msg = Networking.Start("PlayableCharacterAmount")

                msg.WriteInt32(characterListSize)
                Networking.Send(msg, client.Connection)

            end
        end
    else
        print("send specific")
        if client.Character ~= nil then
            local characterListSize = 0
            for _, character in pairs(Character.CharacterList) do
                if character ~= nil
                                and not character.IsDead
                                and character.TeamID == client.Character.TeamID then
                    characterListSize = characterListSize + 1
                end
            end

            local msg = Networking.Start("PlayableCharacterAmount")

            msg.WriteInt32(characterListSize)
            Networking.Send(msg, client.Connection)

        end
    end
end

Networking.Receive("ChangeCharacter", function(msg, client)
    local text = msg.ReadString()
    ChangeCharacter(client.Name, text)
end)

Networking.Receive("GetPlayableCharacterAmount", function(msg, client)
    local shouldSend = msg.ReadBoolean()
    if shouldSend then
        SendPlayableCharacterAmount(client)
    end
end)

Hook.Patch(
    "EnableCharacterAI",
    "Barotrauma.Character",
    "Create",
    {
        "Barotrauma.CharacterPrefab",
        "Microsoft.Xna.Framework.Vector2",
        "System.String",
        "Barotrauma.CharacterInfo",
        "System.UInt16",
        "System.Boolean",
        "System.Boolean",
        "System.Boolean",
        "Barotrauma.RagdollParams",
        "System.Boolean"
    },
    function(instance, ptable)
        if ptable["isRemotePlayer"] == true and ptable["hasAi"] == false then
            print("[CharacterSwitch] Forcing hasAi=true")
            ptable["hasAi"] = true
        end

        return nil
    end,
    Hook.HookMethodType.Before
)

Hook.Patch(
    "CharacterSwitchBeforePlayerSave",
    "Barotrauma.MultiPlayerCampaign",
    "SavePlayers",
    function(instance, ptable)
        print("[CharacterSwitch] CHANGE BEFORE PLAYER SAVE")

        UpdateClientNameList()
        for clientName in clientNameList do
            ChangeCharacter(clientName, clientName)
        end
    end,
    Hook.HookMethodType.Before
)

Hook.Patch(
    "CharacterSwitchBeforeXP",
    "Barotrauma.Mission",
    "DistributeExperienceToCrew",
    function(instance, ptable)
        print("[CharacterSwitch] CHANGE BEFORE XP DISTRIBUTION")

        UpdateClientNameList()
        for clientName in clientNameList do
            ChangeCharacter(clientName, clientName)
        end
    end,
    Hook.HookMethodType.Before
)

Hook.Add("character.created", "SendPlayableCharacterAmount", function()
    SendPlayableCharacterAmount()
end)

Hook.Add("character.death", "SendPlayableCharacterAmount", function()
    SendPlayableCharacterAmount()
end)

Hook.Add("character.giveJobItems", "SendPlayableCharacterAmount", function()
    SendPlayableCharacterAmount()
end)

Hook.Add("roundStart", "SendPlayableCharacterAmount", function()
    SendPlayableCharacterAmount()
end)
