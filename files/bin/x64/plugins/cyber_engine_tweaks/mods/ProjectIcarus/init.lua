-- Proyecto Ícaro (Project Icarus) — Panel CET de Captura Numerada, Campaña, Vuelo y Estudio

local IcarusUI = {
    overlayOpen = false,
    showPanel = true,
    pendingStudioShoot = false,
    savedPoints = {},
    lastCapture = "",
    selected31Summary = "",
    selected31Ok = true,
    selected32A = nil,
    selected32ASummary = "",
    selected32AOk = true,
    selected32BSummary = "",
    selected32BOk = true,
    selected41Summary = "",
    selected41Ok = true,
    selected51Summary = "",
    selected51Ok = true,
    statusText = "Todas las localizaciones (Actos I-V) confirmadas.",
}

local IcarusSettings = {
    activationMode = 0, -- 0=Clasico, 1=Mantener Salto (Doble Salto OK), 2=Solo Tecla CET
    fallImmunityAlways = true,
    syncTimer = 0.0,
}

local function loadSettings()
    local ok, data = pcall(function()
        local f = io.open("settings.json", "r")
        if not f then return nil end
        local raw = f:read("*a")
        f:close()
        if not raw or raw == "" then return nil end
        return json.decode(raw)
    end)
    if ok and type(data) == "table" then
        if type(data.activationMode) == "number" then
            local m = math.floor(data.activationMode)
            if m < 0 then m = 0 elseif m > 2 then m = 2 end
            IcarusSettings.activationMode = m
        end
        if type(data.fallImmunityAlways) == "boolean" then
            IcarusSettings.fallImmunityAlways = data.fallImmunityAlways
        end
    end
end

local function saveSettings()
    pcall(function()
        local payload = json.encode({
            activationMode = IcarusSettings.activationMode,
            fallImmunityAlways = IcarusSettings.fallImmunityAlways,
        })
        local f = io.open("settings.json", "w")
        if f then
            f:write(payload)
            f:close()
        end
    end)
end

local function applySettingsToSystem(sys)
    if not sys then return end
    pcall(function()
        sys:SetActivationMode(IcarusSettings.activationMode)
        sys:SetFallImmunityAlways(IcarusSettings.fallImmunityAlways)
        sys:MarkConfigSyncedFromCET()
    end)
end

-- Localizaciones ocupadas de docs/REGISTRO_LOCALIZACIONES_MODS.md (norma >= 250 m)
local OCCUPIED_LOCATIONS = {
    { x = -1338.7, y = 1264.5,  label = "chispa_nc Ep00 (Little China)" },
    { x = -990.0,  y = 1620.0,  label = "chispa_nc Ep01 (Kabuki Norte)" },
    { x = -1556.0, y = 2651.0,  label = "chispa_nc Ep02 (Northside)" },
    { x = -2022.0, y = 1560.0,  label = "chispa_nc Ep03 (Muelle LCh)" },
    { x = -913.5,  y = -1028.0, label = "chispa_nc Ep04 (Heywood)" },
    { x = -2520.0, y = -2344.0, label = "chispa_nc Ep05 (Pacifica)" },
    { x = -1148.5, y = 1659.4,  label = "dead_channel Act00 (Puente Kabuki)" },
    { x = -1680.0, y = 2384.5,  label = "dead_channel Act01 (Clinica Koga)" },
    { x = 1630.0,  y = -798.5,  label = "dead_channel Act01 (Bar Badlands)" },
    { x = -699.0,  y = 822.8,   label = "dead_channel Act03 (Penthouse)" },
    { x = -2414.0, y = 3535.0,  label = "dead_channel Act04 (AshShore)" },
    { x = -1176.5, y = 2079.2,  label = "ghost_echo (Kabuki Norte)" },
    { x = -1481.5, y = 2157.5,  label = "ghost_echo (Watson Yard)" },
    { x = -582.0,  y = 1276.0,  label = "ghost_echo (Japantown)" },
    { x = -1402.1, y = 1289.8,  label = "hei_gui_stealth (H10)" },
    { x = -1381.9, y = 1272.9,  label = "specter_protocol (H10)" },
    { x = -1546.0, y = 1209.0,  label = "crimson_veil (Esoterica)" },
    { x = -1837.8, y = 3841.9,  label = "crimson_veil (Northside Oil)" },
    { x = -1033.3, y = 1291.1,  label = "crimson_veil (Kabuki Sur)" },
    { x = -1578.4, y = 1767.0,  label = "crimson_veil (Valdes)" },
    { x = -1903.5, y = 2747.0,  label = "crimson_veil (Muelle Oeste)" },
    { x = -753.3,  y = -3641.0, label = "crimson_veil (Convoy Flats)" },
    { x = -362.0,  y = -2543.1, label = "crimson_veil (Bunker Badlands)" },
    { x = 56.6,    y = -507.5,  label = "crimson_veil (Laberinto Subt.)" },
    { x = -1325.4, y = 162.1,   label = "project_icarus Acto I 1.1 (Plaza Dante)" },
    { x = -660.3,  y = -1621.3, label = "project_icarus Acto I 1.2 (Taller Salgado Arroyo)" },
    { x = -302.7,  y = -2586.1, label = "project_icarus Acto I 1.3 (Hangar Exterior)" },
    { x = -1580.0, y = 3042.0,  label = "project_icarus Acto I 1.3 (Almacen Interior)" },
    { x = -1788.0, y = -528.2,  label = "project_icarus Acto II 2.1 (Refugio Ines Wellsprings)" },
    { x = -644.8,  y = -1978.5, label = "project_icarus Acto II 2.2 (Subestacion Arroyo Sur)" },
    { x = 357.8,   y = -1220.6, label = "project_icarus Acto III 3.1 (Torre Telemetria)" },
    { x = -1878.6, y = 390.9,   label = "project_icarus Acto III 3.2A (Mirador V)" },
    { x = -1786.4, y = 313.3,   label = "project_icarus Acto III 3.2B (Azotea Vera)" },
    { x = -1708.2, y = -1810.9, label = "project_icarus Acto IV 4.1 (Hotel Marquess)" },
    { x = -127.3,  y = 1026.3,  label = "project_icarus Acto V 5.1 (Azotea North Oak)" },
}

local function getSystem()
    if not Game or not Game.GetScriptableSystemsContainer then
        return nil
    end
    local ok, sys = pcall(function()
        return Game.GetScriptableSystemsContainer():Get("ProjectIcarus.ProjectIcarusSystem")
    end)
    if ok then
        return sys
    end
    return nil
end

local function getQuestSystem()
    if not Game or not Game.GetScriptableSystemsContainer then
        return nil
    end
    local ok, qsys = pcall(function()
        return Game.GetScriptableSystemsContainer():Get("ProjectIcarus.IcarusQuestSystem")
    end)
    if ok then
        return qsys
    end
    return nil
end

local function getStudioSystem()
    if not Game or not Game.GetScriptableSystemsContainer then
        return nil
    end
    local ok, studio = pcall(function()
        return Game.GetScriptableSystemsContainer():Get("ProjectIcarus.IcarusHolocallStudioSystem")
    end)
    if ok then
        return studio
    end
    return nil
end

local function withQuest(fn)
    local qsys = getQuestSystem()
    if not qsys then
        IcarusUI.statusText = "Error: IcarusQuestSystem aun no inicializado."
        return
    end
    fn(qsys)
end

local function withStudio(fn)
    local studio = getStudioSystem()
    if not studio then
        IcarusUI.statusText = "Error: IcarusHolocallStudioSystem aun no inicializado."
        return
    end
    fn(studio)
end

local function getNearestOccupied(x, y)
    local minDist = 999999.0
    local nearestLabel = "Ninguno"
    for _, loc in ipairs(OCCUPIED_LOCATIONS) do
        local dx = x - loc.x
        local dy = y - loc.y
        local dist = math.sqrt(dx * dx + dy * dy)
        if dist < minDist then
            minDist = dist
            nearestLabel = loc.label
        end
    end
    return minDist, nearestLabel
end

local function buildCaptureRecord(player, labelTag)
    local p = player:GetWorldPosition()
    local yaw = player:GetWorldYaw()
    local timeStr = "--:--"
    local okTime, gt = pcall(function()
        return Game.GetTimeSystem():GetGameTime()
    end)
    if okTime and gt and GameTime and GameTime.Hours and GameTime.Minutes then
        timeStr = string.format("%02d:%02d", GameTime.Hours(gt), GameTime.Minutes(gt))
    end

    local sys = getSystem()
    local flightTag = "TIERRA"
    if sys then
        local okFly, flying = pcall(function()
            return sys:IsFlightActive()
        end)
        if okFly and flying then
            flightTag = "VUELO"
        end
    end

    local nearestDist, nearestLabel = getNearestOccupied(p.x, p.y)
    local radarTag = nearestDist >= 250.0 and "OK" or "ALERTA"
    local vecStr = string.format("new Vector4(%.2f, %.2f, %.2f, 1.00)", p.x, p.y, p.z)
    local entry = string.format(
        "[%s] [%s] [%s] pos=(%.2f, %.2f, %.2f) yaw=%.1f hora=%s libre=%.1fm(%s vs %s) | %s",
        os.date("%Y-%m-%d %H:%M:%S"),
        labelTag,
        flightTag,
        p.x, p.y, p.z,
        yaw,
        timeStr,
        nearestDist,
        radarTag,
        nearestLabel,
        vecStr
    )
    return {
        x = p.x, y = p.y, z = p.z, yaw = yaw,
        flightTag = flightTag,
        dist = nearestDist,
        radarTag = radarTag,
        radarOk = (nearestDist >= 250.0),
        entry = entry,
    }
end

local function saveNumberedPosition(sourceTag)
    local player = Game and Game.GetPlayer and Game.GetPlayer() or nil
    if not player then
        IcarusUI.statusText = "Error: jugador no cargado para capturar posicion."
        return
    end

    local idx = #IcarusUI.savedPoints + 1
    local rec = buildCaptureRecord(player, string.format("#%d|%s", idx, sourceTag or "Boton"))

    table.insert(IcarusUI.savedPoints, {
        idx = idx,
        x = rec.x,
        y = rec.y,
        z = rec.z,
        yaw = rec.yaw,
        flightTag = rec.flightTag,
        dist = rec.dist,
        radarOk = rec.radarOk,
        summary = string.format("#%d: (%.2f, %.2f, %.2f) yaw=%.1f [%s %.0fm]", idx, rec.x, rec.y, rec.z, rec.yaw, rec.radarTag, rec.dist),
    })

    local f = io.open("captured_coords.txt", "a")
    if f then
        f:write(rec.entry .. "\n")
        f:close()
    end
    pcall(function()
        ImGui.SetClipboardText(rec.entry)
    end)

    print("[ProjectIcarus][CAPTURE] " .. rec.entry)
    IcarusUI.lastCapture = rec.entry
    IcarusUI.statusText = string.format(
        "Guardada Localizacion #%d (%.2f, %.2f, %.2f) en captured_coords.txt y portapapeles.",
        idx, rec.x, rec.y, rec.z
    )
end

local function clearSavedPoints()
    IcarusUI.savedPoints = {}
    IcarusUI.lastCapture = ""
    local f = io.open("captured_coords.txt", "a")
    if f then
        f:write(string.format("--- NUEVA SESION (%s) ---\n", os.date("%Y-%m-%d %H:%M:%S")))
        f:close()
    end
    IcarusUI.statusText = "Lista limpiada. La siguiente captura sera #1."
end

local function teleportToScoutZone(x, y, z, yawDeg, statusMsg)
    local player = Game and Game.GetPlayer and Game.GetPlayer() or nil
    if not player then
        IcarusUI.statusText = "Error: jugador no cargado para teletransporte."
        return
    end
    local sys = getSystem()
    if sys then
        pcall(function()
            if not sys:IsImplantEquipped(player) then
                sys:GiveAndEquipImplant(false)
            end
        end)
    end
    local target = Vector4.new(x, y, z, 1.0)
    local rot = EulerAngles.new(0.0, 0.0, yawDeg or 0.0)
    Game.GetTeleportationFacility():Teleport(player, target, rot)
    IcarusUI.statusText = statusMsg
end

local function writeIsolatedCapture(tag, fileName, extraNote)
    local player = Game and Game.GetPlayer and Game.GetPlayer() or nil
    if not player then
        IcarusUI.statusText = "Error: jugador no cargado para capturar."
        return nil
    end
    local rec = buildCaptureRecord(player, tag)
    local line = extraNote and (rec.entry .. " | " .. extraNote) or rec.entry
    local fa = io.open("captured_coords.txt", "a")
    if fa then
        fa:write(line .. "\n")
        fa:close()
    end
    local fs = io.open(fileName, "w")
    if fs then
        fs:write(line .. "\n")
        fs:close()
    end
    pcall(function()
        ImGui.SetClipboardText(line)
    end)
    print("[ProjectIcarus][" .. tag .. "] " .. line)
    IcarusUI.lastCapture = line
    return rec
end

local function teleportToScoutZone32()
    teleportToScoutZone(
        -1969.88, 377.76, 8.60, 0.0,
        "En zona 3.2 (Downtown / Azoteas). Busca dos azoteas enfrentadas (60-140 m) y marca 3.2A y 3.2B."
    )
end

local function confirmLocation32A()
    local rec = writeIsolatedCapture("3.2A_MIRADOR_V", "selected_3_2_a_vantage.txt", nil)
    if not rec then return end
    IcarusUI.selected32A = { x = rec.x, y = rec.y, z = rec.z }
    IcarusUI.selected32AOk = rec.radarOk
    IcarusUI.selected32ASummary = string.format(
        "Confirmada 3.2A (Mirador V): (%.2f, %.2f, %.2f) yaw=%.1f [%s | %s %.0fm]",
        rec.x, rec.y, rec.z, rec.yaw, rec.flightTag, rec.radarTag, rec.dist
    )
    IcarusUI.statusText = "3.2A (Mirador V) guardado. Vuela a la azotea de enfrente (60-140 m) y pulsa 'Confirmar 3.2B'."
end

local function confirmLocation32B()
    local note = nil
    local distTxt = ""
    if IcarusUI.selected32A ~= nil then
        -- Peek current position distance to 3.2A before saving
        local player = Game and Game.GetPlayer and Game.GetPlayer() or nil
        if player then
            local p = player:GetWorldPosition()
            local dx = p.x - IcarusUI.selected32A.x
            local dy = p.y - IcarusUI.selected32A.y
            local dz = p.z - IcarusUI.selected32A.z
            local d3 = math.sqrt(dx * dx + dy * dy + dz * dz)
            note = string.format("dist_A_B=%.1fm", d3)
            distTxt = string.format(" | A<->B=%.1fm", d3)
        end
    end
    local rec = writeIsolatedCapture("3.2B_AZOTEA_VERA", "selected_3_2_b_vera.txt", note)
    if not rec then return end
    IcarusUI.selected32BOk = rec.radarOk
    IcarusUI.selected32BSummary = string.format(
        "Confirmada 3.2B (Vera): (%.2f, %.2f, %.2f) yaw=%.1f [%s%s]",
        rec.x, rec.y, rec.z, rec.yaw, rec.flightTag, distTxt
    )
    IcarusUI.statusText = "3.2B (Azotea Vera) guardado en selected_3_2_b_vera.txt y captured_coords.txt."
end

local function teleportToScoutZone51()
    teleportToScoutZone(
        203.22, 864.46, 164.00, 90.0,
        "En zona 5.1 (North Oak / Charter Hill, mirando al Oeste hacia Night City). Busca azotea panoramica elevada (>=8x8m)."
    )
end

local function confirmLocation51()
    local rec = writeIsolatedCapture("5.1_AZOTEA_FINAL", "selected_5_1_finale.txt", nil)
    if not rec then return end
    IcarusUI.selected51Ok = rec.radarOk
    IcarusUI.selected51Summary = string.format(
        "Confirmada 5.1: (%.2f, %.2f, %.2f) yaw=%.1f [%s | %s %.0fm]",
        rec.x, rec.y, rec.z, rec.yaw, rec.flightTag, rec.radarTag, rec.dist
    )
    if rec.flightTag == "VUELO" then
        IcarusUI.statusText = "5.1 guardada (en vuelo). Comprueba pisada solida a pie para reunir a Salgado, Ines y Dante."
    else
        IcarusUI.statusText = "5.1 (La Azotea sobre las Luces) confirmada en selected_5_1_finale.txt y portapapeles."
    end
end

local function phaseLabel(phase, isFlying)
    if not isFlying then
        return "En tierra"
    end
    if phase == 1 then
        return "Elevacion (Ascenso)"
    elseif phase == 2 then
        return "Flotacion Estable (Hover)"
    elseif phase == 3 then
        return "Crucero 3D"
    elseif phase == 4 then
        return "Descenso Controlado"
    elseif phase == 5 then
        return "Planeo Frontal"
    end
    return "Vuelo Activo"
end

local function cameraLabel(mode)
    if mode == 1 then
        return "3.a Persona Cercana"
    elseif mode == 2 then
        return "3.a Persona Media"
    elseif mode == 3 then
        return "3.a Persona Lejana"
    end
    return "1.a Persona (FPP)"
end

registerHotkey("icarus_toggle_panel", "Mostrar/Ocultar panel de Proyecto Icaro", function()
    IcarusUI.showPanel = not IcarusUI.showPanel
end)

registerHotkey("icarus_capture_pos", "Capturar Posicion Aqui (Proyecto Icaro)", function()
    saveNumberedPosition("Hotkey")
end)

registerHotkey("icarus_toggle_flight", "Activar / Cortar Vuelo (Toggle Flight)", function()
    local sys = getSystem()
    if not sys then
        IcarusUI.statusText = "Error: ProjectIcarusSystem no cargado."
        return
    end
    local ok, toggled = pcall(function()
        return sys:ToggleFlightFromHotkey()
    end)
    if ok and toggled then
        local flying = false
        pcall(function() flying = sys:IsFlightActive() end)
        IcarusUI.statusText = flying and "Vuelo activado (tecla dedicada)." or "Vuelo desactivado / despegue solicitado."
    end
end)

registerHotkey("icarus_studio_take", "Estudio Salgado: Lanzar Toma (Hablando + Callado)", function()
    withStudio(function(studio)
        studio:EnsureStudioUnblurredAndLive()
        studio:PlayStudioFullTake(0.5)
        IcarusUI.statusText = "Toma lanzada por hotkey (14s Hablando + 10s Callado)."
    end)
end)

registerHotkey("icarus_studio_idle", "Estudio Salgado: Pasar a Callado (Idle)", function()
    withStudio(function(studio)
        studio:PlayStudioIdleOnly()
        IcarusUI.statusText = "Dr. Salgado en postura CALLADO / escuchando (boca cerrada)."
    end)
end)

registerForEvent("onInit", function()
    loadSettings()
    print("[ProjectIcarus] CET Panel loaded (Captura Numerada + Campana + Vuelo + Config).")
end)

registerForEvent("onUpdate", function(dt)
    IcarusSettings.syncTimer = IcarusSettings.syncTimer + (dt or 0.0)
    if IcarusSettings.syncTimer < 0.5 then
        return
    end
    IcarusSettings.syncTimer = 0.0
    local sys = getSystem()
    if sys then
        local ok, synced = pcall(function()
            return sys:IsConfigSyncedFromCET()
        end)
        if ok and not synced then
            applySettingsToSystem(sys)
        end
    end
end)

registerForEvent("onOverlayOpen", function()
    IcarusUI.overlayOpen = true
end)

registerForEvent("onOverlayClose", function()
    IcarusUI.overlayOpen = false
    if IcarusUI.pendingStudioShoot then
        IcarusUI.pendingStudioShoot = false
        withStudio(function(studio)
            studio:EnsureStudioUnblurredAndLive()
            studio:PlayStudioFullTake(1.5)
        end)
    end
end)

registerForEvent("onDraw", function()
    if not IcarusUI.overlayOpen or not IcarusUI.showPanel then
        return
    end

    local cond = ImGuiCond and ImGuiCond.FirstUseEver or 4
    ImGui.SetNextWindowSize(560, 520, cond)
    local open, keepOpen = ImGui.Begin("Proyecto Icaro - Captura y Campana", IcarusUI.showPanel)
    if keepOpen == false then
        IcarusUI.showPanel = false
    end

    if open then
        local player = Game and Game.GetPlayer and Game.GetPlayer() or nil
        local sys = getSystem()
        local qsys = getQuestSystem()

        if not player or not sys then
            ImGui.TextWrapped("Carga una partida en Night City para acceder a los controles de Proyecto Icaro.")
        else
            local capPos = player:GetWorldPosition()
            local capYaw = player:GetWorldYaw()
            local capFlying = sys:IsFlightActive()
            local nearestDist, nearestLabel = getNearestOccupied(capPos.x, capPos.y)

            -- 0. MAPA DE VUELO CONFIRMADO (Actos III-V)
            ImGui.TextColored(0.35, 0.95, 0.55, 1.0, "Localizaciones de Vuelo Actos III-V CONFIRMADAS:")
            ImGui.TextColored(0.55, 0.95, 0.72, 1.0, "3.1 Torre: 84.9m | 3.2 Vigilancia: 121.4/91.7m | 4.1 Marquess: 198.1m | 5.1 North Oak: 253.1m")

            ImGui.Separator()

            -- 1. CAPTURA NUMERADA SIMPLE
            ImGui.TextColored(0.98, 0.82, 0.25, 1.0, "Guardar Localizaciones (Numeradas):")
            ImGui.Text(string.format("Posicion actual: (%.2f, %.2f, %.2f) | Yaw: %.1f | %s", capPos.x, capPos.y, capPos.z, capYaw, capFlying and "VUELO" or "TIERRA"))

            if nearestDist >= 250.0 then
                ImGui.TextColored(0.25, 0.92, 0.45, 1.0, string.format("Radar >= 250 m: OK (%.1f m libre de %s)", nearestDist, nearestLabel))
            else
                ImGui.TextColored(1.0, 0.35, 0.25, 1.0, string.format("Radar < 250 m: ALERTA (a %.1f m de %s)", nearestDist, nearestLabel))
            end

            local nextIdx = #IcarusUI.savedPoints + 1
            if ImGui.Button(string.format("Guardar Localizacion #%d", nextIdx)) then
                saveNumberedPosition("Boton")
            end
            ImGui.SameLine()
            if ImGui.Button("Limpiar Lista") then
                clearSavedPoints()
            end

            if #IcarusUI.savedPoints == 0 then
                ImGui.TextColored(0.75, 0.78, 0.82, 1.0, "Lista vacia (la primera captura sera #1). Archivo: captured_coords.txt")
            else
                for _, pt in ipairs(IcarusUI.savedPoints) do
                    if pt.radarOk then
                        ImGui.TextColored(0.55, 0.95, 0.72, 1.0, pt.summary)
                    else
                        ImGui.TextColored(1.0, 0.55, 0.45, 1.0, pt.summary)
                    end
                end
            end

            ImGui.Separator()

            -- 2. ESCENAS ACTUALES (Acto V y Epilogo — North Oak: 5.1 Reunion Final + 5.2 Vuelo Final)
            local a5Txt = qsys and tostring(qsys:GetAct5StatusText()) or "IcarusQuestSystem no cargado"
            ImGui.TextColored(0.28, 0.96, 0.72, 1.0, "Estado Acto V: " .. a5Txt)
            if ImGui.Button("TP a Azotea North Oak (5.1)") then
                withQuest(function(qs)
                    qs:DebugTeleportToAct5S1()
                    IcarusUI.statusText = "Teletransportado a North Oak para Reunion Final (5.1)."
                end)
            end
            ImGui.SameLine()
            if ImGui.Button("TP a Epilogo Vuelo (5.2)") then
                withQuest(function(qs)
                    qs:DebugTeleportToAct5Epilogue()
                    IcarusUI.statusText = "Listo en el borde de North Oak para el Epilogo (5.2)."
                end)
            end
            ImGui.SameLine()
            if ImGui.Button("Resetear Acto V") then
                withQuest(function(qs)
                    qs:DebugResetAct5()
                    IcarusUI.statusText = "Acto V reiniciado."
                end)
            end

            ImGui.Separator()

            -- 3. ESCENAS ANTERIORES (Colapsadas para evitar desorden)
            if ImGui.CollapsingHeader("Escenas Anteriores (Preambulo / Actos I - IV)") then
                local a4Txt = qsys and tostring(qsys:GetAct4StatusText()) or "IcarusQuestSystem no cargado"
                ImGui.TextDisabled("Acto IV: " .. a4Txt)
                if ImGui.Button("TP a Hotel Marquess (4.1)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToAct4S1()
                        IcarusUI.statusText = "Teletransportado al Hotel Marquess para Escena 4.1 (Combate aereo + Tifon-5)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("TP a Cara a Cara Vera (4.2)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToAct4S2()
                        IcarusUI.statusText = "Teletransportado frente a Vera Lindqvist en Hotel Marquess (4.2)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Resetear Acto IV") then
                    withQuest(function(qs)
                        qs:DebugResetAct4()
                        IcarusUI.statusText = "Acto IV reiniciado."
                    end)
                end
                local a3Txt = qsys and tostring(qsys:GetAct3StatusText()) or "IcarusQuestSystem no cargado"
                ImGui.TextDisabled("Acto III: " .. a3Txt)
                if ImGui.Button("TP a Torre 3.1 (Vuelo)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToAct3S1()
                        IcarusUI.statusText = "Teletransportado a Torre de Telemetria 2022 (3.1)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("TP a Mirador 3.2 (Vigilancia)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToAct3S2()
                        IcarusUI.statusText = "Teletransportado al mirador con Valkyrie-9/Eagle-4 (3.2)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Resetear Acto III") then
                    withQuest(function(qs)
                        qs:DebugResetAct3()
                        IcarusUI.statusText = "Acto III reiniciado."
                    end)
                end
                local a2s3Txt = qsys and tostring(qsys:GetAct2S3StatusText()) or "IcarusQuestSystem no cargado"
                ImGui.TextDisabled("Acto II 2.3: " .. a2s3Txt)
                if ImGui.Button("TP a Taller (2.3)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToWorkshop23()
                        IcarusUI.statusText = "Teletransportado a Arroyo para Escena 2.3 (El Despegue)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Resetear 2.3") then
                    withQuest(function(qs)
                        qs:DebugResetAct2S3()
                        IcarusUI.statusText = "Escena 2.3 reiniciada."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("TP al Limbo Alt (2.2B)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToLimbo()
                        IcarusUI.statusText = "Entrando en el Limbo con Alt Cunningham (2.2B)."
                    end)
                end

                local a2s2Txt = qsys and tostring(qsys:GetAct2S2StatusText()) or "IcarusQuestSystem no cargado"
                ImGui.TextDisabled("Acto II 2.2: " .. a2s2Txt)
                if ImGui.Button("TP a Subestacion (2.2)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToSubstation()
                        IcarusUI.statusText = "Teletransportado a Arroyo Sur (Escena 2.2)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Resetear Escena 2.2") then
                    withQuest(function(qs)
                        qs:DebugResetAct2S2()
                        IcarusUI.statusText = "Escena 2.2 reiniciada."
                    end)
                end
                local a2Txt = qsys and tostring(qsys:GetAct2StatusText()) or "IcarusQuestSystem no cargado"
                ImGui.TextDisabled("Acto II 2.1: " .. a2Txt)
                if ImGui.Button("TP a Refugio de Ines (2.1)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToInesRefuge()
                        IcarusUI.statusText = "Teletransportado a Wellsprings (Escena 2.1)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Resetear Escena 2.1") then
                    withQuest(function(qs)
                        qs:DebugResetAct2S1()
                        IcarusUI.statusText = "Escena 2.1 reiniciada."
                    end)
                end
                local a1Txt = qsys and tostring(qsys:GetAct1StatusText()) or "IcarusQuestSystem no cargado"
                ImGui.TextDisabled("Acto I: " .. a1Txt)
                if ImGui.Button("TP a Archivo 2022 (1.3)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToArchive()
                        IcarusUI.statusText = "Teletransportado a la Escena 1.3."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Resetear Escena 1.3") then
                    withQuest(function(qs)
                        qs:DebugResetAct1S3()
                        IcarusUI.statusText = "Escena 1.3 reiniciada."
                    end)
                end
                local preTxt = qsys and tostring(qsys:GetPreambleStatusText()) or "IcarusQuestSystem no cargado"
                ImGui.TextColored(0.28, 0.94, 0.65, 1.0, "Estado Preambulo: " .. preTxt)
                if ImGui.Button("Lanzar Videollamada de Salgado") then
                    withQuest(function(qs)
                        qs:DebugTriggerPreambleCall()
                        IcarusUI.statusText = "Videollamada entrante lanzada."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Reiniciar Preambulo") then
                    withQuest(function(qs)
                        qs:DebugResetPreamble()
                        IcarusUI.statusText = "Preambulo reiniciado."
                    end)
                end

                if ImGui.Button("TP a Plaza Dante (1.1)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToDantePlaza()
                        IcarusUI.statusText = "Teletransportado a Plaza Dante (1.1)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Reiniciar Escena 1.1") then
                    withQuest(function(qs)
                        qs:DebugResetAct1S1()
                        IcarusUI.statusText = "Escena 1.1 reiniciada."
                    end)
                end

                if ImGui.Button("TP a Taller Salgado (1.2)") then
                    withQuest(function(qs)
                        qs:DebugTeleportToSalgadoWorkshop()
                        IcarusUI.statusText = "Teletransportado al Taller de Salgado (1.2)."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Resetear Escena 1.2") then
                    withQuest(function(qs)
                        qs:DebugResetAct1S2()
                        IcarusUI.statusText = "Escena 1.2 reiniciada."
                    end)
                end
            end

            -- 4. VUELO Y ARSENAL (Colapsado)
            if ImGui.CollapsingHeader("Vuelo, Implante Icaro y Arsenal") then
                local equipped = sys:IsPlayerImplantEquipped()
                local armEquipped = sys:IsPlayerArmCannonEquipped()
                local hasCarbine = sys:HasAerialSniperInInventory()
                local holdingAerial = sys:IsPlayerHoldingAerialWeapon()
                local flying = sys:IsFlightActive()
                local phase = sys:GetFlightPhase()
                local camMode = sys:GetCameraMode()
                local speed = sys:GetCurrentSpeed()
                local altZ = sys:GetCurrentAltitudeZ()
                local descendHeld = sys:IsDescendHeld()

                local weaponStatus = "NO EQUIPADA"
                if holdingAerial then
                    weaponStatus = "ACTIVA EN MANO"
                elseif hasCarbine then
                    weaponStatus = "EN INVENTARIO"
                end

                local zoomLabel = sys:GetAerialScopeZoomLabel()
                ImGui.Text("Implante (Icaro Mk. I): " .. (equipped and "EQUIPADO" or "NO EQUIPADO") .. " | Tifon-5 [RB]: " .. (armEquipped and "EQUIPADO" or "NO EQUIPADO"))
                ImGui.Text("Valquiria-9: " .. weaponStatus .. " (" .. zoomLabel .. ") | Camara: " .. cameraLabel(camMode))
                ImGui.Text(string.format("Vuelo: %s | Altitud Z: %.2f m | Vel: %.1f m/s | [B]: %s", phaseLabel(phase, flying), altZ, speed, descendHeld and "PULSADO" or "Libre"))

                if ImGui.Button("Instalar Implante Icaro") then
                    sys:GiveAndEquipImplant(true)
                end
                ImGui.SameLine()
                if ImGui.Button("Equipar Valquiria-9") then
                    sys:GiveAndEquipAerialSniper()
                end
                ImGui.SameLine()
                if ImGui.Button("Equipar Tifon-5 [RB]") then
                    sys:GiveAndEquipArmCannon()
                end

                if ImGui.Button("Camara 1P/3P") then
                    sys:CycleCameraModeFromUI()
                end
                ImGui.SameLine()
                if ImGui.Button("Recargar Municion (300)") then
                    sys:RefillAerialSniperAmmo()
                end
                ImGui.SameLine()
                if ImGui.Button("Cortar Vuelo / FPP") then
                    sys:EmergencyStopFromUI()
                end

                ImGui.Separator()
                ImGui.TextColored(0.98, 0.82, 0.25, 1.0, "Activacion y proteccion de vuelo (settings.json):")
                local curMode = IcarusSettings.activationMode
                local modeChanged = false
                if ImGui.RadioButton("Clasico (Salto)", curMode == 0) then
                    IcarusSettings.activationMode = 0
                    modeChanged = true
                end
                ImGui.SameLine()
                if ImGui.RadioButton("Mantener Salto (Doble Salto OK)", curMode == 1) then
                    IcarusSettings.activationMode = 1
                    modeChanged = true
                end
                ImGui.SameLine()
                if ImGui.RadioButton("Solo Tecla CET", curMode == 2) then
                    IcarusSettings.activationMode = 2
                    modeChanged = true
                end
                if modeChanged then
                    saveSettings()
                    applySettingsToSystem(sys)
                    local labels = { [0] = "Clasico", [1] = "Mantener Salto (Doble Salto OK)", [2] = "Solo Tecla CET" }
                    IcarusUI.statusText = "Modo de activacion guardado: " .. (labels[IcarusSettings.activationMode] or "Clasico")
                end

                local immVal, immChanged = ImGui.Checkbox("Inmunidad total a caidas (con Icaro equipado)", IcarusSettings.fallImmunityAlways)
                if immChanged then
                    IcarusSettings.fallImmunityAlways = immVal
                    saveSettings()
                    applySettingsToSystem(sys)
                    IcarusUI.statusText = immVal and "Inmunidad total a caidas ACTIVADA." or "Inmunidad total a caidas solo durante/tras volar."
                end
            end

            -- 5. ESTUDIO Y FISICAS (Colapsados)
            if ImGui.CollapsingHeader("Estudio de Grabacion (Dr. Salgado)") then
                local studio = getStudioSystem()
                local studioStateTxt = studio and tostring(studio:GetStudioStatusText()) or "Sistema de estudio no cargado"
                ImGui.TextColored(0.35, 0.88, 1.0, 1.0, "Estado Estudio: " .. studioStateTxt)

                if ImGui.Button("[1] Preparar Estudio de Salgado") then
                    IcarusUI.pendingStudioShoot = false
                    withStudio(function(st)
                        st:StartSalgadoStudio()
                        IcarusUI.statusText = "Dr. Salgado colocado a 1.35 m frente a ti."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("[2] Armar Toma") then
                    withStudio(function(st)
                        if not st:IsStudioActive() then
                            st:StartSalgadoStudio()
                        else
                            st:EnsureStudioUnblurredAndLive()
                        end
                        IcarusUI.pendingStudioShoot = true
                        IcarusUI.statusText = "ARMADO: cierra CET para iniciar toma."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("[3] Salir Estudio") then
                    IcarusUI.pendingStudioShoot = false
                    withStudio(function(st)
                        st:StopSalgadoStudio()
                        IcarusUI.statusText = "Estudio cerrado."
                    end)
                end

                if ImGui.Button("Solo Hablando") then
                    IcarusUI.pendingStudioShoot = false
                    withStudio(function(st)
                        st:PlayStudioTalkOnly()
                        IcarusUI.statusText = "Dr. Salgado hablando."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Solo Callado") then
                    IcarusUI.pendingStudioShoot = false
                    withStudio(function(st)
                        st:PlayStudioIdleOnly()
                        IcarusUI.statusText = "Dr. Salgado callado."
                    end)
                end
                ImGui.SameLine()
                if ImGui.Button("Hora Noche (22:00)") then
                    withStudio(function(st)
                        st:SetNightTime2200()
                        IcarusUI.statusText = "Hora ajustada a las 22:00."
                    end)
                end
            end

            if ImGui.CollapsingHeader("Ajuste en vivo de fisicas y camara") then
                local vAsc, chAsc = ImGui.SliderFloat("Velocidad Ascenso (m/s)", sys:GetAscentSpeed(), 2.0, 20.0, "%.1f")
                if chAsc then sys:SetAscentSpeed(vAsc) end

                local vDesc, chDesc = ImGui.SliderFloat("Velocidad Descenso (m/s)", sys:GetDescentSpeed(), 2.0, 20.0, "%.1f")
                if chDesc then sys:SetDescentSpeed(vDesc) end

                local vHov, chHov = ImGui.SliderFloat("Velocidad Hover (m/s)", sys:GetHoverSpeed(), 3.0, 30.0, "%.1f")
                if chHov then sys:SetHoverSpeed(vHov) end

                local vCru, chCru = ImGui.SliderFloat("Velocidad Crucero 3D (m/s)", sys:GetCruiseSpeed(), 10.0, 60.0, "%.1f")
                if chCru then sys:SetCruiseSpeed(vCru) end

                local d1, cd1 = ImGui.SliderFloat("Distancia 3P Cercana (m)", sys:GetTppDistClose(), 1.2, 4.0, "%.2f")
                if cd1 then sys:SetTppDistClose(d1) end

                local d2, cd2 = ImGui.SliderFloat("Distancia 3P Media (m)", sys:GetTppDistMid(), 2.0, 6.5, "%.2f")
                if cd2 then sys:SetTppDistMid(d2) end

                local d3, cd3 = ImGui.SliderFloat("Distancia 3P Lejana (m)", sys:GetTppDistFar(), 3.0, 9.5, "%.2f")
                if cd3 then sys:SetTppDistFar(d3) end
            end

            if ImGui.CollapsingHeader("Guia de Controles (Mando / Teclado)") then
                ImGui.TextWrapped("- Tecla dedicada de vuelo (suelo o aire): CET -> Bindings -> Activar / Cortar Vuelo (Toggle Flight).")
                ImGui.TextWrapped("- Modo de activacion (en Vuelo, Implante Icaro y Arsenal): Clasico, Mantener Salto (>= 0.28s, conserva Doble Salto) o Solo Tecla CET.")
                ImGui.TextWrapped("- Activar vuelo (Clasico): Salta y manten [A] / [Espacio] en el aire (o vuelve a pulsar [A]).")
                ImGui.TextWrapped("- Subir / Bajar: Manten [A]/[Espacio] para subir, [B]/[RS]/[Ctrl]/[C] para bajar; suelta para flotar.")
                ImGui.TextWrapped("- Crucero 3D: Empuja Stick Izq. adelante + [L3] / [Shift] (apunta con Stick Der.).")
                ImGui.TextWrapped("- Cortar vuelo en el aire: Doble toque rapido en [B] / [RS] / [Ctrl] / [C] o pulsa la tecla dedicada CET.")
                ImGui.TextWrapped("- Camara 1P / 3P: Pulsa [Cruceta Derecha] / [V] mientras vuelas.")
                ImGui.TextWrapped("- Zoom telescopico: Manteniendo [LT] / Clic Der. pulsa [Cruceta Arriba/Abajo] o [Rueda del raton].")
                ImGui.TextWrapped("- Canon de Brazo PEM (Tifon-5): [RB] / Clic Central (rapido o mantenido 0.7s para rafaga).")
            end

            ImGui.Separator()
            ImGui.TextWrapped(IcarusUI.statusText)
        end
    end
    ImGui.End()
end)
