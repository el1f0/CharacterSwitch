if CLIENT then return end

print("[CharacterSwitch] SERVER SCRIPT LOADED")

local originalCharacters = {}

local function ChangeCharacter(client, targetCharacter)
    client.SetClientCharacter(targetCharacter)
    print("[CharacterSwitch] ", client.Name,  " changed character to ", targetCharacter.Name)
end

local function RestoreOriginalCharacters()
    print("[CharacterSwitch] Restoring to original characters")
    for _, client in ipairs(Client.ClientList) do
        local originalCharacter = originalCharacters[client]

        if originalCharacter ~= nil and not originalCharacter.isDead then
            ChangeCharacter(client, originalCharacter)
            originalCharacters[client] = nil

        else
            print("[CharacterSwitch] Warning: Original character to client ", client.Name, " is either dead, not found, or hasn't switched to another character")
        end
    end
end

local function SendPlayableCharacterIDList(client)
    if (client == nil) then
        for _, client in ipairs(Client.ClientList) do
            if client.Character ~= nil then
                local characterIdList = {}
                for _, character in pairs(Character.CharacterList) do
                    if character ~= nil
                                    and not character.IsDead
                                    and character.TeamID == client.Character.TeamID then
                        table.insert(characterIdList, character.ID)
                    end
                end


                local msg = Networking.Start("PlayableCharacterIDList")

                msg.WriteInt32(#characterIdList)

                for _, id in ipairs(characterIdList) do
                    msg.WriteUInt16(id)
                end

                Networking.Send(msg, client.Connection)

            end
        end
    else
        if client.Character ~= nil then
            local characterIdList = {}
            for _, character in ipairs(Character.CharacterList) do
                if character ~= nil
                                and not character.IsDead
                                and character.TeamID == client.Character.TeamID then
                    table.insert(characterIdList, character.ID)
                end
            end


            local msg = Networking.Start("PlayableCharacterIDList")

            msg.WriteInt32(#characterIdList)

            for _, id in ipairs(characterIdList) do
                msg.WriteUInt16(id)
            end

            Networking.Send(msg, client.Connection)

        end
    end
end

Networking.Receive("ChangeCharacter", function(msg, client)
    local characterID = msg.ReadUInt16()
    local character = Entity.FindEntityByID(characterID)

    if character == nil then
        print("[CharacterSwitch] Warning: Could not find character")
        return
    end

    if originalCharacters[client] == nil then
        print("[CharacterSwitch] Adding character ", client.Character.Name, " to original character list")
        originalCharacters[client] = client.Character
    end

    ChangeCharacter(client, character)
end)

Networking.Receive("GetPlayableCharacterIDList", function(msg, client)
    local shouldSend = msg.ReadBoolean()
    if shouldSend then
        SendPlayableCharacterIDList(client)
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
            print("[CharacterSwitch] Forcing hasAi=true for player character")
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
        print("[CharacterSwitch] Reset to original character before player save")
        RestoreOriginalCharacters()
    end,
    Hook.HookMethodType.Before
)

Hook.Patch(
    "CharacterSwitchBeforeXP",
    "Barotrauma.Mission",
    "DistributeExperienceToCrew",
    function(instance, ptable)
        print("[CharacterSwitch] Reset to original character before xp distribution")
        RestoreOriginalCharacters()
    end,
    Hook.HookMethodType.Before
)

Hook.Add("character.created", "SendPlayableCharacterIDList", function()
    SendPlayableCharacterIDList()
end)

Hook.Add("character.death", "SendPlayableCharacterIDList", function()
    print("[CharacterSwitch] Some character has died, refreshing character list")
    SendPlayableCharacterIDList()
end)

Hook.Add("character.giveJobItems", "SendPlayableCharacterIDList", function()
    SendPlayableCharacterIDList()
end)

Hook.Add("client.connected", "SendPlayableCharacterIDList", function(client)
    print("[CharacterSwitch] Player joined, refreshing character list")
    SendPlayableCharacterIDList()
end)

Hook.Add("roundStart", "SendPlayableCharacterIDList", function()
    SendPlayableCharacterIDList()
    originalCharacters = {}
end)
