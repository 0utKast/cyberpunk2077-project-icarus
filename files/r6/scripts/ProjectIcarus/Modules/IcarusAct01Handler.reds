// Proyecto Ícaro (Project Icarus) — Acto I: El Día que Ardió la Red (Escenas 1.1 y 1.2)
// Escena 1.1 (exterior_-21_2_0_0): Centro Urbano Peatonal — Dante «Rastro» Morales + Narrador Noir.
// Escena 1.2 Exterior (exterior_-11_-26_0_0): Arroyo — Dante de frente junto a puerta blindada del taller.
// Escena 1.2 Interior Cerrado (Z = -180.0 m): Taller aislado de Faraday del Dr. Salgado con mesa iluminada y prototipo Ícaro.

module ProjectIcarus

public class IcarusAct01Handler {
    private let m_sys: wref<IcarusQuestSystem>;
    private let m_activeSceneSpawn: Int32; // 0 = nada, 1 = Escena 1.1, 2 = 1.2 Exterior Arroyo, 3 = 1.2 Interior Taller, 4 = 1.2 Solo Trampilla post-escena

    // Entidad y pose de Dante (compartido entre 1.1, 1.2 exterior y 1.2 interior)
    private let m_danteId: EntityID;
    private let m_danteWsId: EntityID;
    private let m_danteWsAttempts: Int32;
    private let m_danteWsLastTryAt: Float;
    private let m_lookAtDanteEvt: ref<LookAtAddEvent>;

    // Entidad y pose del Dr. Tomás Salgado (solo dentro del taller cerrado en Escena 1.2)
    private let m_salgadoId: EntityID;
    private let m_salgadoWsId: EntityID;
    private let m_salgadoWsAttempts: Int32;
    private let m_salgadoWsLastTryAt: Float;
    private let m_lookAtSalgadoEvt: ref<LookAtAddEvent>;

    // Props estáticos de entrada al taller y sala cerrada subterránea
    private let m_hatchPropId: EntityID;
    private let m_workshopShellId: EntityID;
    private let m_tpToken: Int32;
    private let m_enteringWorkshop: Bool;
    private let m_danteLookMode: Int32;   // 0 = ninguno, 1 = V, 2 = Salgado
    private let m_salgadoLookMode: Int32; // 0 = ninguno, 1 = V, 2 = Dante

    private let m_lastSyncedStage: Int32;
    private let m_narratorPlayedSession: Bool;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        this.m_activeSceneSpawn = 0;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTryAt = -10.00;
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTryAt = -10.00;
        this.m_tpToken = 0;
        this.m_enteringWorkshop = false;
        this.m_danteLookMode = 0;
        this.m_salgadoLookMode = 0;
        this.m_lastSyncedStage = -1;
        this.m_narratorPlayedSession = false;
    }

    public final func OnSaveRestored() -> Void {
        this.m_activeSceneSpawn = 0;
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTryAt = -10.00;
        this.m_lookAtDanteEvt = null;
        this.m_danteLookMode = 0;
        this.m_salgadoId = new EntityID();
        this.m_salgadoWsId = new EntityID();
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTryAt = -10.00;
        this.m_lookAtSalgadoEvt = null;
        this.m_salgadoLookMode = 0;
        this.m_hatchPropId = new EntityID();
        this.m_workshopShellId = new EntityID();
        this.m_tpToken += 1;
        this.m_enteringWorkshop = false;
        this.m_lastSyncedStage = -1;
        this.m_narratorPlayedSession = false;
    }

    public final func GetDanteEntityID() -> EntityID {
        return this.m_danteId;
    }

    public final func GetSalgadoEntityID() -> EntityID {
        return this.m_salgadoId;
    }

    // Coordenadas Escena 1.1 (Plaza Centro Urbano)
    public final func GetDanteBasePos() -> Vector4 {
        return new Vector4(-1325.40, 162.10, 8.86, 1.00);
    }

    public final func GetArrivalPos() -> Vector4 {
        return new Vector4(-1325.00, 164.80, 8.86, 1.00);
    }

    // Coordenadas Escena 1.2 Exterior Arroyo (Esquina sur capturada por usuario + Dante junto a Trampilla del Suelo)
    public final func GetWorkshopArrivalPos() -> Vector4 {
        return new Vector4(-658.45, -1617.46, 7.31, 1.00);
    }

    public final func GetExteriorDantePos() -> Vector4 {
        return new Vector4(-660.83, -1619.02, 7.31, 1.00);
    }

    public final func GetWorkshopHatchPos() -> Vector4 {
        return new Vector4(-659.93, -1620.51, 7.31, 1.00);
    }

    // Coordenadas Escena 1.2 Interior Cerrado (Taller Faraday del Dr. Salgado, Z = -180.0 m)
    public final func GetWorkshopShellPos() -> Vector4 {
        return new Vector4(-660.00, -1615.00, -180.00, 1.00);
    }

    public final func GetWorkshopInsideArrivalPos() -> Vector4 {
        return new Vector4(-660.00, -1616.70, -179.85, 1.00);
    }

    public final func GetWorkshopInsideExitPos() -> Vector4 {
        return new Vector4(-660.00, -1618.55, -180.00, 1.00);
    }

    public final func GetSalgadoBasePos() -> Vector4 {
        return new Vector4(-660.35, -1612.95, -180.00, 1.00);
    }

    public final func GetWorkshopDantePos() -> Vector4 {
        return new Vector4(-658.70, -1613.35, -180.00, 1.00);
    }

    private final func StopActorWorkspotSafely(des: ref<DynamicEntitySystem>, ws: ref<WorkspotGameSystem>, entId: EntityID) -> Void {
        if IsDefined(des) && IsDefined(ws) && EntityID.IsDefined(entId) && des.IsSpawned(entId) {
            let npc: ref<GameObject> = des.GetEntity(entId) as GameObject;
            if IsDefined(npc) && ws.IsActorInWorkspot(npc) {
                ws.SendFastExitSignal(npc, new Vector3(0.00, 0.00, 0.00), false, false, true, false);
                ws.StopNpcInWorkspot(npc);
            }
        }
    }

    private final func CleanupNpcsOnly() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
        if IsDefined(des) {
            this.StopActorWorkspotSafely(des, ws, this.m_danteId);
            this.StopActorWorkspotSafely(des, ws, this.m_salgadoId);
            des.DeleteTagged(n"IcarusDante");
            des.DeleteTagged(n"IcarusDanteWS");
            des.DeleteTagged(n"IcarusSalgado");
            des.DeleteTagged(n"IcarusSalgadoWS");
        }
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_danteWsAttempts = 0;
        this.m_lookAtDanteEvt = null;
        this.m_danteLookMode = 0;
        this.m_salgadoId = new EntityID();
        this.m_salgadoWsId = new EntityID();
        this.m_salgadoWsAttempts = 0;
        this.m_lookAtSalgadoEvt = null;
        this.m_salgadoLookMode = 0;
    }

    public final func CleanupEntities() -> Void {
        this.CleanupNpcsOnly();
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) {
            ses.DespawnTagged(n"IcarusBeacon2021");
            ses.DespawnTagged(n"IcarusWorkshopHatch");
            ses.DespawnTagged(n"IcarusWorkshopShell");
        }
        this.m_activeSceneSpawn = 0;
        this.m_hatchPropId = new EntityID();
        this.m_workshopShellId = new EntityID();
    }

    public final func GetStatusText() -> String {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) {
            return "Esperando partida";
        }
        let p0: Int32 = qs.GetFact(n"icarus_p0_state");
        let a1: Int32 = qs.GetFact(n"icarus_a1_state");
        if a1 >= 60 {
            return "Acto I COMPLETADO — Ruta 2044 obtenida (Acto II Escena 2.1 prox.)";
        }
        if a1 >= 50 {
            return "Escena 1.3 EN CURSO — Analizando disco optico con Dante en la periferia sur";
        }
        if a1 >= 40 {
            return "Escena 1.3 ACTIVA — Infíltrate en el Archivo de 2022 en la periferia sur";
        }
        if a1 >= 30 {
            return "Escena 1.2 EN CURSO — En el taller cerrado del Dr. Salgado";
        }
        if a1 >= 20 {
            return "Escena 1.2 ACTIVA — Ve al acceso del taller oculto en Arroyo";
        }
        if p0 < 20 {
            return "Bloqueada hasta completar Preambulo (o usa TP a Plaza Dante)";
        }
        if a1 >= 10 {
            return "Escena 1.1 EN CURSO — Habla con Dante en Centro Urbano";
        }
        return "Escena 1.1 ACTIVA — Ve al marcador amarillo en Centro Urbano";
    }

    // ---------------------------------------------------------------------------
    // Controles CET de Prueba y Reinicio (1.1 y 1.2)
    // ---------------------------------------------------------------------------

    public final func DebugTeleportToPlaza() -> Void {
        this.m_tpToken += 1;
        this.m_enteringWorkshop = false;
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            if qs.GetFact(n"icarus_p0_state") < 20 {
                qs.SetFact(n"icarus_p0_state", 20);
                qs.SetFact(n"icarus_force_start", 1);
            }
            if qs.GetFact(n"icarus_a1_state") >= 20 {
                qs.SetFact(n"icarus_a1_state", 0);
                qs.SetFact(n"icarus_a1_narr_01", 0);
                qs.SetFact(n"icarus_a1_s1_asked_merc", 0);
                qs.SetFact(n"icarus_a1_s1_asked_krash", 0);
            }
        }
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                101,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_00",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/mp_p0_meet_dante",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/desc_p0_01",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
        }
        let tpBase: Vector4 = this.GetArrivalPos();
        let z: Float = this.m_sys.FindGroundZUrban(tpBase);
        let tpPos: Vector4 = new Vector4(tpBase.X, tpBase.Y, z + 0.05, 1.00);
        GameInstance.GetTeleportationFacility(game).Teleport(player, tpPos, this.YawEuler(190.00));
        this.m_sys.ClearMappin();
        this.m_lastSyncedStage = -1;
        this.EnsureScene1Spawned(player);
    }

    public final func DebugResetScene1() -> Void {
        this.m_tpToken += 1;
        this.m_enteringWorkshop = false;
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a1_state", 0);
            qs.SetFact(n"icarus_a1_narr_01", 0);
            qs.SetFact(n"icarus_a1_s1_asked_merc", 0);
            qs.SetFact(n"icarus_a1_s1_asked_krash", 0);
            qs.SetFact(n"icarus_a1_s2_asked_reprogram", 0);
            qs.SetFact(n"icarus_a1_s2_asked_bartmoss", 0);
            qs.SetFact(n"icarus_a1_s2_asked_lead", 0);
        }
        this.m_lastSyncedStage = -1;
        this.m_narratorPlayedSession = false;
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) && IsDefined(qs) && qs.GetFact(n"icarus_p0_state") >= 20 {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                101,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_00",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/mp_p0_meet_dante",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/desc_p0_01",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
        }
    }

    public final func DebugTeleportToSalgadoWorkshop() -> Void {
        this.m_tpToken += 1;
        this.m_enteringWorkshop = false;
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            if qs.GetFact(n"icarus_p0_state") < 20 {
                qs.SetFact(n"icarus_p0_state", 20);
                qs.SetFact(n"icarus_force_start", 1);
            }
            qs.SetFact(n"icarus_a1_state", 20);
            qs.SetFact(n"icarus_a1_s2_asked_reprogram", 0);
            qs.SetFact(n"icarus_a1_s2_asked_bartmoss", 0);
            qs.SetFact(n"icarus_a1_s2_asked_lead", 0);
        }
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                102,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/mp_a1_meet_salgado",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/desc_a1_s2",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
        }
        let tpBase: Vector4 = this.GetWorkshopArrivalPos();
        let z: Float = this.m_sys.FindGroundZUrban(tpBase);
        let tpPos: Vector4 = new Vector4(tpBase.X, tpBase.Y, z + 0.05, 1.00);
        GameInstance.GetTeleportationFacility(game).Teleport(player, tpPos, this.YawEuler(154.20));
        this.m_sys.ClearMappin();
        this.m_lastSyncedStage = -1;
        this.EnsureScene2ExteriorSpawned(player);
    }

    public final func DebugResetScene2() -> Void {
        this.m_tpToken += 1;
        this.m_enteringWorkshop = false;
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            if qs.GetFact(n"icarus_p0_state") < 20 {
                qs.SetFact(n"icarus_p0_state", 20);
                qs.SetFact(n"icarus_force_start", 1);
            }
            qs.SetFact(n"icarus_a1_state", 20);
            qs.SetFact(n"icarus_a1_s2_asked_reprogram", 0);
            qs.SetFact(n"icarus_a1_s2_asked_bartmoss", 0);
            qs.SetFact(n"icarus_a1_s2_asked_lead", 0);
        }
        this.m_lastSyncedStage = -1;
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                102,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/mp_a1_meet_salgado",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/desc_a1_s2",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
        }
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            let playerPos: Vector4 = player.GetWorldPosition();
            if playerPos.Z < -120.00 {
                let tpBase: Vector4 = this.GetWorkshopArrivalPos();
                let z: Float = this.m_sys.FindGroundZUrban(tpBase);
                GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(tpBase.X, tpBase.Y, z + 0.05, 1.00), this.YawEuler(154.20));
            }
        }
    }

    private final func YawEuler(yaw: Float) -> EulerAngles {
        let rot: EulerAngles;
        rot.Yaw = yaw;
        return rot;
    }

    // ---------------------------------------------------------------------------
    // Helpers de Spawn, Props Estáticos y Prewarm de Instancia Cerrada
    // ---------------------------------------------------------------------------

    private final func EnsureDynamicNpc(
        des: ref<DynamicEntitySystem>,
        tag: CName,
        recordID: TweakDBID,
        pos: Vector4,
        yaw: Float,
        out targetId: EntityID
    ) -> Bool {
        let existing: EntityID = des.GetTaggedID(tag);
        if EntityID.IsDefined(existing) && des.IsManaged(existing) {
            targetId = existing;
            return false;
        }
        let spec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
        spec.recordID = recordID;
        spec.appearanceName = n"default";
        spec.position = pos;
        let ang: EulerAngles;
        ang.Yaw = yaw;
        spec.orientation = EulerAngles.ToQuat(ang);
        spec.persistState = false;
        spec.persistSpawn = false;
        spec.alwaysSpawned = true;
        spec.spawnInView = true;
        spec.active = true;
        spec.tags = [n"IcarusNPC", tag];
        targetId = des.CreateEntity(spec);
        return true;
    }

    private final func EnsureWorkspotAnchor(
        des: ref<DynamicEntitySystem>,
        tag: CName,
        templatePath: ResRef,
        pos: Vector4,
        yaw: Float,
        out wsId: EntityID
    ) -> Void {
        let existing: EntityID = des.GetTaggedID(tag);
        if EntityID.IsDefined(existing) && des.IsManaged(existing) {
            wsId = existing;
            return;
        }
        let spec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
        spec.templatePath = templatePath;
        spec.position = pos;
        let ang: EulerAngles;
        ang.Yaw = yaw;
        spec.orientation = EulerAngles.ToQuat(ang);
        spec.persistState = false;
        spec.persistSpawn = false;
        spec.alwaysSpawned = true;
        spec.spawnInView = true;
        spec.active = true;
        spec.tags = [n"IcarusWorkspot", tag];
        wsId = des.CreateEntity(spec);
    }

    private final func EnsureStaticTemplateSpawned(
        tag: CName,
        templatePath: ResRef,
        pos: Vector4,
        yaw: Float,
        attached: Bool,
        out targetId: EntityID
    ) -> Void {
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if !IsDefined(ses) || !ses.IsReady() {
            return;
        }
        if EntityID.IsDefined(targetId) && (ses.IsSpawned(targetId) || ses.IsSpawning(targetId)) {
            return;
        }
        let spec: ref<StaticEntitySpec> = new StaticEntitySpec();
        spec.templatePath = templatePath;
        spec.position = pos;
        let ang: EulerAngles;
        ang.Yaw = yaw;
        spec.orientation = EulerAngles.ToQuat(ang);
        spec.attached = true;
        spec.tags = [n"IcarusProp", tag];
        targetId = ses.SpawnEntity(spec);
    }

    private final func HasWorkshopStaticFloor(pos: Vector4) -> Bool {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let sqs: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(game);
        if !IsDefined(sqs) {
            return false;
        }
        let startPos: Vector4 = new Vector4(pos.X, pos.Y, pos.Z + 1.20, 1.00);
        let endPos: Vector4 = new Vector4(pos.X, pos.Y, pos.Z - 2.20, 1.00);
        let staticHit: TraceResult;
        if sqs.SyncRaycastByCollisionGroup(startPos, endPos, n"Static", staticHit, true, false) && TraceResult.IsValid(staticHit) {
            return AbsF(staticHit.position.Z - (-180.00)) <= 0.60;
        }
        return false;
    }

    private final func TryDriveNpcPose(
        npcId: EntityID,
        wsId: EntityID,
        attempts: Int32,
        lastTryAt: Float,
        out outNewAttempt: Bool
    ) -> ref<NPCPuppet> {
        outNewAttempt = false;
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !EntityID.IsDefined(npcId) || !des.IsSpawned(npcId) {
            return null;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(npcId) as NPCPuppet;
        if !IsDefined(npc) || npc.IsDead() {
            return null;
        }
        let gms: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
        if IsDefined(gms) {
            gms.AddGodMode(npcId, gameGodModeType.Immortal, n"ProjectIcarus");
        }
        npc.IcarusDisableVanillaInteraction();

        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
        if IsDefined(ws) && !ws.IsActorInWorkspot(npc) && EntityID.IsDefined(wsId) && des.IsSpawned(wsId) {
            let anchor: ref<GameObject> = des.GetEntity(wsId) as GameObject;
            if IsDefined(anchor) {
                NPCPuppet.ChangeHighLevelState(npc, gamedataNPCHighLevelState.Relaxed);
                NPCPuppet.ChangeStanceState(npc, gamedataNPCStanceState.Stand);
                let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
                let interval: Float = attempts <= 5 ? 0.50 : 2.50;
                if (nowSim - lastTryAt) >= interval {
                    let tier: Int32 = (attempts % 3) + 1;
                    if tier == 1 {
                        ws.PlayInDeviceSimple(anchor, npc, false, n"workspot", n"None", n"None", 0.00, WorkspotSlidingBehaviour.PlayAtResourcePosition);
                    } else if tier == 2 {
                        ws.PlayInDevice(anchor, npc, n"lockedCamera", n"workspot", n"None", n"None", 0.00, WorkspotSlidingBehaviour.PlayAtResourcePosition);
                    } else {
                        ws.PlayNpcInWorkspot(npc, anchor, anchor, n"workspot", n"None", 0.00);
                    }
                    outNewAttempt = true;
                }
            }
        }
        return npc;
    }

    private final func UpdateNpcLookAt(npc: ref<NPCPuppet>, player: ref<PlayerPuppet>, distSq: Float, currentEvt: ref<LookAtAddEvent>) -> ref<LookAtAddEvent> {
        let unusedMode: Int32 = 0;
        let curMode: Int32 = IsDefined(currentEvt) ? 1 : 0;
        return this.UpdateNpcLookAtTarget(npc, player, true, 1, distSq, currentEvt, curMode, unusedMode);
    }

    private final func UpdateNpcLookAtTarget(
        npc: ref<NPCPuppet>,
        target: ref<GameObject>,
        isPlayerTarget: Bool,
        desiredMode: Int32,
        distSq: Float,
        currentEvt: ref<LookAtAddEvent>,
        currentMode: Int32,
        out outMode: Int32
    ) -> ref<LookAtAddEvent> {
        outMode = currentMode;
        if !IsDefined(npc) {
            outMode = 0;
            return null;
        }
        if !IsDefined(target) || distSq > 256.00 {
            if IsDefined(currentEvt) {
                LookAtRemoveEvent.QueueRemoveLookatEvent(npc, currentEvt);
            }
            outMode = 0;
            return null;
        }
        if IsDefined(currentEvt) && currentMode == desiredMode {
            return currentEvt;
        }
        if distSq <= 144.00 {
            if IsDefined(currentEvt) {
                LookAtRemoveEvent.QueueRemoveLookatEvent(npc, currentEvt);
            }
            outMode = desiredMode;
            return this.m_sys.ApplyNpcLookAtTarget(npc, target, isPlayerTarget);
        }
        return currentEvt;
    }

    private final func EnsureScene1Spawned(player: ref<PlayerPuppet>) -> Void {
        if this.m_activeSceneSpawn != 0 && this.m_activeSceneSpawn != 1 {
            this.CleanupEntities();
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return;
        }
        let dBase: Vector4 = this.GetDanteBasePos();
        let dPos: Vector4 = new Vector4(dBase.X, dBase.Y, this.m_sys.FindGroundZUrban(dBase), 1.00);
        if this.EnsureDynamicNpc(des, n"IcarusDante", t"Character.Icarus_Dante", dPos, 10.00, this.m_danteId) {
            this.m_danteWsAttempts = 0;
        }
        this.EnsureWorkspotAnchor(des, n"IcarusDanteWS", r"project_icarus\\entities\\icarus_ws_dante.ent", dPos, 10.00, this.m_danteWsId);
        this.m_activeSceneSpawn = 1;
    }

    private final func EnsureScene2ExteriorSpawned(player: ref<PlayerPuppet>) -> Void {
        if this.m_activeSceneSpawn != 0 && this.m_activeSceneSpawn != 2 {
            this.CleanupEntities();
        }
        let hBase: Vector4 = this.GetWorkshopHatchPos();
        let hPos: Vector4 = new Vector4(hBase.X, hBase.Y, this.m_sys.FindGroundZUrban(hBase), 1.00);
        this.EnsureStaticTemplateSpawned(n"IcarusWorkshopHatch", r"project_icarus\\entities\\icarus_workshop_hatch.ent", hPos, -25.80, true, this.m_hatchPropId);

        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) && des.IsReady() {
            let dBase: Vector4 = this.GetExteriorDantePos();
            let dPos: Vector4 = new Vector4(dBase.X, dBase.Y, this.m_sys.FindGroundZUrban(dBase), 1.00);
            if this.EnsureDynamicNpc(des, n"IcarusDante", t"Character.Icarus_Dante", dPos, -50.00, this.m_danteId) {
                this.m_danteWsAttempts = 0;
            }
            this.EnsureWorkspotAnchor(des, n"IcarusDanteWS", r"project_icarus\\entities\\icarus_ws_dante.ent", dPos, -50.00, this.m_danteWsId);
        }
        this.m_activeSceneSpawn = 2;
    }

    private final func EnsureWorkshopHatchOnlySpawned() -> Void {
        if this.m_activeSceneSpawn != 0 && this.m_activeSceneSpawn != 4 {
            this.CleanupEntities();
        }
        let hBase: Vector4 = this.GetWorkshopHatchPos();
        let hPos: Vector4 = new Vector4(hBase.X, hBase.Y, this.m_sys.FindGroundZUrban(hBase), 1.00);
        this.EnsureStaticTemplateSpawned(n"IcarusWorkshopHatch", r"project_icarus\\entities\\icarus_workshop_hatch.ent", hPos, -25.80, true, this.m_hatchPropId);
        this.m_activeSceneSpawn = 4;
    }

    private final func EnsureScene2InteriorSpawned(player: ref<PlayerPuppet>) -> Void {
        if this.m_activeSceneSpawn != 0 && this.m_activeSceneSpawn != 3 {
            this.CleanupEntities();
        }
        let shellPos: Vector4 = this.GetWorkshopShellPos();
        this.EnsureStaticTemplateSpawned(n"IcarusWorkshopShell", r"project_icarus\\entities\\icarus_salgado_workshop_shell.ent", shellPos, 0.00, true, this.m_workshopShellId);

        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if !IsDefined(ses) || !EntityID.IsDefined(this.m_workshopShellId) || !ses.IsSpawned(this.m_workshopShellId) {
            this.m_activeSceneSpawn = 3;
            return;
        }
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let a2State: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a2_state") : 0;
        if a2State >= 40 {
            this.CleanupNpcsOnly();
            this.m_activeSceneSpawn = 3;
            return;
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) && des.IsReady() {
            let sPos: Vector4 = this.GetSalgadoBasePos();
            if this.EnsureDynamicNpc(des, n"IcarusSalgado", t"Character.Icarus_Salgado", sPos, 180.00, this.m_salgadoId) {
                this.m_salgadoWsAttempts = 0;
            }
            this.EnsureWorkspotAnchor(des, n"IcarusSalgadoWS", r"project_icarus\\entities\\icarus_ws_salgado.ent", sPos, 180.00, this.m_salgadoWsId);

            let dPos: Vector4 = this.GetWorkshopDantePos();
            if this.EnsureDynamicNpc(des, n"IcarusDante", t"Character.Icarus_Dante", dPos, 142.00, this.m_danteId) {
                this.m_danteWsAttempts = 0;
            }
            this.EnsureWorkspotAnchor(des, n"IcarusDanteWS", r"project_icarus\\entities\\icarus_ws_dante.ent", dPos, 142.00, this.m_danteWsId);
        }
        this.m_activeSceneSpawn = 3;
    }

    private final func MaintainDantePoseAndLookAt(player: ref<PlayerPuppet>, distSq: Float) -> Void {
        let tried: Bool = false;
        let npc: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_danteId, this.m_danteWsId, this.m_danteWsAttempts, this.m_danteWsLastTryAt, tried);
        if tried {
            this.m_danteWsAttempts += 1;
            this.m_danteWsLastTryAt = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
        }
        let nextMode: Int32 = this.m_danteLookMode;
        this.m_lookAtDanteEvt = this.UpdateNpcLookAtTarget(npc, player, true, 1, distSq, this.m_lookAtDanteEvt, this.m_danteLookMode, nextMode);
        this.m_danteLookMode = nextMode;
    }

    private final func MaintainScene2InteriorPosesAndLookAt(player: ref<PlayerPuppet>, distSq: Float) -> Void {
        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
        let triedS: Bool = false;
        let salgado: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_salgadoId, this.m_salgadoWsId, this.m_salgadoWsAttempts, this.m_salgadoWsLastTryAt, triedS);
        if triedS {
            this.m_salgadoWsAttempts += 1;
            this.m_salgadoWsLastTryAt = nowSim;
        }
        let triedD: Bool = false;
        let dante: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_danteId, this.m_danteWsId, this.m_danteWsAttempts, this.m_danteWsLastTryAt, triedD);
        if triedD {
            this.m_danteWsAttempts += 1;
            this.m_danteWsLastTryAt = nowSim;
        }

        let activeEvt: CName = this.m_sys.GetActiveSpeechEvent();
        let activeTag: CName = this.m_sys.GetActiveSpeechSpeakerTag();

        let danteDesiredMode: Int32 = 1;
        let salgadoDesiredMode: Int32 = 1;
        if Equals(activeEvt, n"icarus_a1_s2_dante_ask_bartmoss") || Equals(activeEvt, n"icarus_a1_s2_salgado_ans_bartmoss_1") {
            danteDesiredMode = 2;
            salgadoDesiredMode = 2;
        } else if Equals(activeTag, n"salgado") {
            danteDesiredMode = 2;
            salgadoDesiredMode = 1;
        }

        let sTarget: ref<GameObject> = player;
        let sIsPlayer: Bool = true;
        if salgadoDesiredMode == 2 && IsDefined(dante) {
            sTarget = dante;
            sIsPlayer = false;
        } else {
            salgadoDesiredMode = 1;
        }
        let nextSalgadoMode: Int32 = this.m_salgadoLookMode;
        this.m_lookAtSalgadoEvt = this.UpdateNpcLookAtTarget(salgado, sTarget, sIsPlayer, salgadoDesiredMode, distSq, this.m_lookAtSalgadoEvt, this.m_salgadoLookMode, nextSalgadoMode);
        this.m_salgadoLookMode = nextSalgadoMode;

        let dTarget: ref<GameObject> = player;
        let dIsPlayer: Bool = true;
        if danteDesiredMode == 2 && IsDefined(salgado) {
            dTarget = salgado;
            dIsPlayer = false;
        } else {
            danteDesiredMode = 1;
        }
        let nextDanteMode: Int32 = this.m_danteLookMode;
        this.m_lookAtDanteEvt = this.UpdateNpcLookAtTarget(dante, dTarget, dIsPlayer, danteDesiredMode, distSq, this.m_lookAtDanteEvt, this.m_danteLookMode, nextDanteMode);
        this.m_danteLookMode = nextDanteMode;
    }

    private final func BeginEnterWorkshop() -> Void {
        if this.m_enteringWorkshop {
            return;
        }
        this.m_enteringWorkshop = true;
        this.m_tpToken += 1;
        this.m_sys.HideWorldInteraction();
        this.m_sys.StopActiveSpeechAndDialog();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        this.CleanupEntities();

        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) {
            ses.DespawnTagged(n"IcarusWorkshopShell");
        }
        let shellPos: Vector4 = this.GetWorkshopShellPos();
        this.EnsureStaticTemplateSpawned(n"IcarusWorkshopShell", r"project_icarus\\entities\\icarus_salgado_workshop_shell.ent", shellPos, 0.00, true, this.m_workshopShellId);
        this.m_activeSceneSpawn = 3;

        let cb: ref<IcarusWorkshopTeleportCallback> = new IcarusWorkshopTeleportCallback();
        cb.system = this.m_sys;
        cb.token = this.m_tpToken;
        cb.intoWorkshop = true;
        cb.attempt = 0;
        GameInstance.GetDelaySystem(this.m_sys.GetGameInstance()).DelayCallback(cb, 0.08, false);
    }

    private final func ExitWorkshopToArroyo() -> Void {
        this.m_enteringWorkshop = false;
        this.m_tpToken += 1;
        this.m_sys.StopActiveSpeechAndDialog();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        this.CleanupEntities();

        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        let tpBase: Vector4 = this.GetWorkshopArrivalPos();
        let z: Float = this.m_sys.FindGroundZUrban(tpBase);
        GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(tpBase.X, tpBase.Y, z + 0.05, 1.00), this.YawEuler(-25.80));
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) && qs.GetFact(n"icarus_a1_state") >= 40 {
            this.EnsureWorkshopHatchOnlySpawned();
        } else {
            this.EnsureScene2ExteriorSpawned(player);
        }
    }

    public final func ProcessWorkshopTeleportTick(token: Int32, intoWorkshop: Bool, attempt: Int32) -> Void {
        if token != this.m_tpToken || !intoWorkshop {
            return;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            this.m_enteringWorkshop = false;
            return;
        }
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        let spawned: Bool = IsDefined(ses) && EntityID.IsDefined(this.m_workshopShellId) && ses.IsSpawned(this.m_workshopShellId);
        let insidePos: Vector4 = this.GetWorkshopInsideArrivalPos();
        let floorReady: Bool = spawned && this.HasWorkshopStaticFloor(insidePos);
        if floorReady || (spawned && attempt >= 4) || attempt >= 20 {
            this.m_enteringWorkshop = false;
            this.m_sys.ClearMappin();
            GameInstance.GetTeleportationFacility(game).Teleport(player, insidePos, this.YawEuler(0.00));
            this.EnsureScene2InteriorSpawned(player);
            return;
        }
        let cb: ref<IcarusWorkshopTeleportCallback> = new IcarusWorkshopTeleportCallback();
        cb.system = this.m_sys;
        cb.token = token;
        cb.intoWorkshop = true;
        cb.attempt = attempt + 1;
        GameInstance.GetDelaySystem(game).DelayCallback(cb, 0.10, false);
    }

    // ---------------------------------------------------------------------------
    // Bucle Principal Acto I (Escenas 1.1 y 1.2 Exterior + Interior Cerrado)
    // ---------------------------------------------------------------------------

    public final func Tick(player: ref<PlayerPuppet>, freeRoamReady: Bool) -> Float {
        if !IsDefined(player) || !freeRoamReady {
            return 0.50;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) {
            return 0.50;
        }
        let p0State: Int32 = qs.GetFact(n"icarus_p0_state");
        if p0State < 20 {
            return 0.70;
        }
        if this.m_enteringWorkshop {
            this.m_sys.HideWorldInteraction();
            return 0.12;
        }

        let pPos: Vector4 = player.GetWorldPosition();
        let a1State: Int32 = qs.GetFact(n"icarus_a1_state");

        // Si el jugador está dentro de la sala cerrada subterránea de Salgado (funciona incluso tras completar 1.2)
        if pPos.Z < -120.00 && this.m_sys.ComputeDistanceSq(pPos, this.GetWorkshopShellPos()) < 900.00 {
            return this.TickScene2WorkshopInterior(player, qs, pPos, a1State);
        }

        if a1State >= 40 {
            let distHatchSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetWorkshopHatchPos());
            if distHatchSq <= 3025.00 {
                this.EnsureWorkshopHatchOnlySpawned();
                if distHatchSq <= 10.24 && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !player.IsInCombat() {
                    this.m_sys.ShowWorldInteraction(
                        105,
                        n"icarus_workshop_hatch_title",
                        "Trampilla del Taller Oculto (Dr. Salgado)",
                        n"icarus_inter_enter_workshop",
                        "Abrir trampilla y bajar al taller",
                        false
                    );
                    return 0.20;
                }
                this.m_sys.HideWorldInteractionForRange(100, 109);
                return 0.25;
            } else if distHatchSq > 7225.00 {
                this.CleanupEntities();
                return 1.00;
            }
            return 0.50;
        }

        if a1State < 20 {
            return this.TickScene1Plaza(player, qs, pPos, a1State);
        }
        return this.TickScene2WorkshopExterior(player, pPos, a1State);
    }

    private final func TickScene1Plaza(player: ref<PlayerPuppet>, qs: ref<QuestsSystem>, pPos: Vector4, a1State: Int32) -> Float {
        let objPath: String = "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante";
        let pinPath: String = "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/mp_p0_meet_dante";
        this.m_sys.SyncObjectivePinLoop(
            101,
            "quests/side_quest/project_icarus_quest",
            "quests/side_quest/project_icarus_quest/phase_00",
            objPath,
            pinPath,
            this.m_sys.GetAllJournalPinPaths()
        );
        let pinPos: Vector4 = new Vector4(-1325.40, 162.10, 10.66, 1.00);
        this.m_sys.UpdateFallbackMappin(
            101,
            objPath,
            pinPos,
            this.m_sys.GetLoc(n"icarus_quest_title", "Proyecto Ícaro: El Fantasma de 2022"),
            this.m_sys.GetLoc(n"icarus_mappin_dante", "Reúnete con Dante Morales")
        );
        this.m_lastSyncedStage = a1State;

        let distSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetDanteBasePos());
        if distSq <= 3025.00 {
            this.EnsureScene1Spawned(player);
            this.MaintainDantePoseAndLookAt(player, distSq);
        } else if distSq > 7225.00 {
            this.m_sys.HideWorldInteraction();
            this.CleanupEntities();
            return 0.70;
        } else {
            this.m_sys.HideWorldInteraction();
            return 0.50;
        }

        if distSq <= 576.00 && qs.GetFact(n"icarus_a1_narr_01") == 0 && !this.m_narratorPlayedSession && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() {
            this.m_narratorPlayedSession = true;
            qs.SetFact(n"icarus_a1_narr_01", 1);
            let introSteps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(introSteps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_narrator_01", n"narrator", n"Narrador", 25.90, 0));
            this.m_sys.PlaySpeechSequence(introSteps, true, 0);
            return 0.25;
        }

        if distSq <= 12.96 && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !player.IsInCombat() {
            this.m_sys.ShowWorldInteraction(
                101,
                n"icarus_npc_dante_name",
                "Dante «Rastro» Morales",
                n"icarus_inter_talk_dante",
                "Hablar con Dante Morales",
                true
            );
            return 0.20;
        } else {
            this.m_sys.HideWorldInteraction();
        }
        return 0.25;
    }

    private final func TickScene2WorkshopExterior(player: ref<PlayerPuppet>, pPos: Vector4, a1State: Int32) -> Float {
        let objPath: String = "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado";
        let pinPath: String = "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/mp_a1_meet_salgado";
        this.m_sys.SyncObjectivePinLoop(
            102,
            "quests/side_quest/project_icarus_quest",
            "quests/side_quest/project_icarus_quest/phase_01",
            objPath,
            pinPath,
            this.m_sys.GetAllJournalPinPaths()
        );
        let pinPos: Vector4 = new Vector4(-659.93, -1620.51, 9.11, 1.00);
        this.m_sys.UpdateFallbackMappin(
            102,
            objPath,
            pinPos,
            this.m_sys.GetLoc(n"icarus_quest_title", "Proyecto Ícaro: El Fantasma de 2022"),
            this.m_sys.GetLoc(n"icarus_mappin_salgado", "Reúnete con el Dr. Tomás Salgado")
        );
        this.m_lastSyncedStage = a1State;

        let hatchPos: Vector4 = this.GetWorkshopHatchPos();
        let dantePos: Vector4 = this.GetExteriorDantePos();
        let distHatchSq: Float = this.m_sys.ComputeDistanceSq(pPos, hatchPos);
        let distDanteSq: Float = this.m_sys.ComputeDistanceSq(pPos, dantePos);

        if distDanteSq <= 3025.00 {
            this.EnsureScene2ExteriorSpawned(player);
            this.MaintainDantePoseAndLookAt(player, distDanteSq);
        } else if distDanteSq > 7225.00 {
            this.m_sys.HideWorldInteraction();
            this.CleanupEntities();
            return 0.70;
        } else {
            this.m_sys.HideWorldInteraction();
            return 0.50;
        }

        if (distHatchSq <= 12.96 || distDanteSq <= 12.25) && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !player.IsInCombat() {
            this.m_sys.ShowWorldInteraction(
                105,
                n"icarus_workshop_hatch_title",
                "Trampilla del Taller Oculto (Dr. Salgado)",
                n"icarus_inter_enter_workshop",
                "Abrir trampilla y bajar al taller",
                false
            );
            return 0.20;
        } else {
            this.m_sys.HideWorldInteraction();
        }
        return 0.25;
    }

    private final func TickScene2WorkshopInterior(player: ref<PlayerPuppet>, qs: ref<QuestsSystem>, pPos: Vector4, a1State: Int32) -> Float {
        this.m_sys.ClearMappin();
        this.EnsureScene2InteriorSpawned(player);
        if pPos.Z < -182.50 {
            let safePos: Vector4 = this.GetWorkshopInsideArrivalPos();
            GameInstance.GetTeleportationFacility(this.m_sys.GetGameInstance()).Teleport(player, safePos, this.YawEuler(0.00));
            return 0.15;
        }
        let a2State: Int32 = qs.GetFact(n"icarus_a2_state");
        let distSalgadoSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetSalgadoBasePos());
        let distExitSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetWorkshopInsideExitPos());
        if a2State < 40 {
            this.MaintainScene2InteriorPosesAndLookAt(player, distSalgadoSq);
        }

        if this.m_sys.IsDialogActive() || this.m_sys.IsPlayingDialogueSequence() || this.m_sys.IsUiBlockingWorldInput() || this.m_sys.IsNativeInteractionHubBlocking() || player.IsInCombat() {
            this.m_sys.HideWorldInteractionForRange(100, 109);
            return 0.20;
        }

        if distExitSq <= 2.25 {
            this.m_sys.ShowWorldInteraction(
                106,
                n"icarus_workshop_exit_title",
                "Escalera de salida a Arroyo",
                n"icarus_inter_exit_workshop",
                "Subir por la trampilla a Arroyo",
                false
            );
            return 0.20;
        }

        if a1State < 40 && a2State < 40 && distSalgadoSq <= 16.00 {
            this.m_sys.ShowWorldInteraction(
                102,
                n"icarus_npc_salgado_name",
                "Dr. Tomás Salgado",
                n"icarus_inter_talk_salgado",
                "Hablar con el Dr. Tomás Salgado",
                true
            );
            return 0.20;
        }

        this.m_sys.HideWorldInteractionForRange(100, 109);
        return 0.25;
    }

    // ---------------------------------------------------------------------------
    // Interacciones [F] y Diálogos (1.1 Plaza, 1.2 Puerta Exterior e Interior)
    // ---------------------------------------------------------------------------

    public final func HandleInteraction(kind: Int32) -> Bool {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if kind == 101 {
            if IsDefined(qs) && qs.GetFact(n"icarus_a1_state") < 10 {
                qs.SetFact(n"icarus_a1_state", 10);
            }
            let steps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_dante_intro", n"dante", n"Dante Morales", 23.65, 1));
            this.m_sys.PlaySpeechSequence(steps, true, 101);
            return true;
        }
        if kind == 105 {
            this.BeginEnterWorkshop();
            return true;
        }
        if kind == 106 {
            this.ExitWorkshopToArroyo();
            return true;
        }
        if kind == 102 {
            if IsDefined(qs) && qs.GetFact(n"icarus_a1_state") < 30 {
                qs.SetFact(n"icarus_a1_state", 30);
            }
            let steps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_salgado_intro", n"salgado", n"Dr. Tomas Salgado", 23.80, 3));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_v_intro", n"v", n"V", 15.88, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_salgado_explains", n"salgado", n"Dr. Tomas Salgado", 27.08, 4));
            this.m_sys.PlaySpeechSequence(steps, true, 103);
            return true;
        }
        return false;
    }

    public final func OpenDanteDialogHub() -> Void {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let askedMerc: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_s1_asked_merc") > 0;
        let askedKrash: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_s1_asked_krash") > 0;

        let choices: array<ListChoiceData>;
        let optionIds: array<Int32>;
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a1_s1_ask_merc", "¿Por qué necesitas un mercenario si solo es un viejo ingeniero?"), false, askedMerc));
        ArrayPush(optionIds, 1);
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a1_s1_ask_krash", "¿De verdad era tan distinto conectarse en 2022?"), false, askedKrash));
        ArrayPush(optionIds, 2);
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a1_s1_go_workshop", "Veamos qué tiene ese fantasma en el sótano."), true, false));
        ArrayPush(optionIds, 3);

        let initialIdx: Int32 = 0;
        if askedMerc && !askedKrash {
            initialIdx = 1;
        } else if askedMerc && askedKrash {
            initialIdx = 2;
        }
        this.m_sys.PushDialogHub(
            n"Act01_DantePlaza",
            this.m_sys.GetLoc(n"icarus_dlg_a1_s1_title", "Dante «Rastro» Morales — Baliza de 2021"),
            choices,
            optionIds,
            initialIdx
        );
    }

    public final func HandleDialogOption(optionId: Int32) -> Bool {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let steps: array<ref<IcarusQuestSpeechStep>>;
        if optionId == 1 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a1_s1_asked_merc", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_v_ask_merc", n"v", n"V", 9.80, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_dante_ans_merc", n"dante", n"Dante Morales", 25.40, 2));
            this.m_sys.PlaySpeechSequence(steps, true, 101);
            return true;
        }
        if optionId == 2 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a1_s1_asked_krash", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_v_ask_krash", n"v", n"V", 6.40, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_dante_ans_krash", n"dante", n"Dante Morales", 24.50, 3));
            this.m_sys.PlaySpeechSequence(steps, true, 101);
            return true;
        }
        if optionId == 3 {
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_v_go_workshop", n"v", n"V", 7.80, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s1_dante_go_workshop", n"dante", n"Dante Morales", 11.65, 4));
            this.m_sys.PlaySpeechSequence(steps, true, 102);
            return true;
        }
        return false;
    }

    public final func OpenSalgadoWorkshopDialogHub() -> Void {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let askedRepro: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_s2_asked_reprogram") > 0;
        let askedBartmoss: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_s2_asked_bartmoss") > 0;
        let askedLead: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_s2_asked_lead") > 0;

        let choices: array<ListChoiceData>;
        let optionIds: array<Int32>;
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a1_s2_ask_reprogram", "¿Por qué nadie ha reescrito el software en cincuenta y cinco años?"), false, askedRepro));
        ArrayPush(optionIds, 1);
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a1_s2_ask_bartmoss", "[Dante] ¿Qué pasó exactamente con Rache Bartmoss en junio de 2022?"), false, askedBartmoss));
        ArrayPush(optionIds, 2);
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a1_s2_ask_lead", "¿Qué ha cambiado esta semana para que salte la baliza?"), false, askedLead));
        ArrayPush(optionIds, 3);
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a1_s2_accept", "Recuperaré el disco óptico pre-DataKrash del archivo."), true, false));
        ArrayPush(optionIds, 4);

        let initialIdx: Int32 = 0;
        if askedRepro && !askedBartmoss {
            initialIdx = 1;
        } else if askedRepro && askedBartmoss && !askedLead {
            initialIdx = 2;
        } else if askedRepro && askedBartmoss && askedLead {
            initialIdx = 3;
        }
        this.m_sys.PushDialogHub(
            n"Act01_SalgadoWorkshop",
            this.m_sys.GetLoc(n"icarus_dlg_a1_s2_title", "Dr. Tomás Salgado — El Chasis Mudo (2022)"),
            choices,
            optionIds,
            initialIdx
        );
    }

    public final func HandleWorkshopDialogOption(optionId: Int32) -> Bool {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let steps: array<ref<IcarusQuestSpeechStep>>;
        if optionId == 1 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a1_s2_asked_reprogram", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_v_ask_reprogram", n"v", n"V", 12.21, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_salgado_ans_reprogram", n"salgado", n"Dr. Tomas Salgado", 28.74, 5));
            this.m_sys.PlaySpeechSequence(steps, true, 103);
            return true;
        }
        if optionId == 2 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a1_s2_asked_bartmoss", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_dante_ask_bartmoss", n"dante", n"Dante Morales", 11.86, 5));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_salgado_ans_bartmoss_1", n"salgado", n"Dr. Tomas Salgado", 28.63, 6));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_v_ask_bartmoss_2", n"v", n"V", 2.69, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_salgado_ans_bartmoss_2", n"salgado", n"Dr. Tomas Salgado", 26.99, 7));
            this.m_sys.PlaySpeechSequence(steps, true, 103);
            return true;
        }
        if optionId == 3 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a1_s2_asked_lead", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_v_ask_lead", n"v", n"V", 7.24, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_salgado_ans_lead", n"salgado", n"Dr. Tomas Salgado", 23.11, 8));
            this.m_sys.PlaySpeechSequence(steps, true, 103);
            return true;
        }
        if optionId == 4 {
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_v_accept", n"v", n"V", 9.78, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s2_salgado_accept", n"salgado", n"Dr. Tomas Salgado", 13.24, 9));
            this.m_sys.PlaySpeechSequence(steps, true, 104);
            return true;
        }
        return false;
    }

    public final func OnPostSpeech(actionId: Int32) -> Void {
        if actionId == 101 {
            this.OpenDanteDialogHub();
        } else if actionId == 102 {
            this.CompleteScene1AndOpenWorkshopLead();
        } else if actionId == 103 {
            this.OpenSalgadoWorkshopDialogHub();
        } else if actionId == 104 {
            this.CompleteScene2AndOpenArchiveLead();
        }
    }

    private final func CompleteScene1AndOpenWorkshopLead() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let alreadyDone: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_state") >= 20;
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a1_state", 20);
        }
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            let optNotify: JournalNotifyOption = alreadyDone ? JournalNotifyOption.DoNotNotify : JournalNotifyOption.Notify;
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, optNotify);
            this.m_sys.ActivateObjectiveWithPin(
                102,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/mp_a1_meet_salgado",
                "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/desc_a1_s2",
                this.m_sys.GetAllJournalPinPaths(),
                !alreadyDone
            );
        }
        if !alreadyDone {
            this.m_sys.ShowRelicBanner(n"icarus_banner_a1_s1_done", "TALLER DE SALGADO LOCALIZADO — REÚNETE CON ÉL EN ARROYO");
        }
    }

    private final func CompleteScene2AndOpenArchiveLead() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let alreadyDone: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_state") >= 40;
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a1_state", 40);
        }
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            let optNotify: JournalNotifyOption = alreadyDone ? JournalNotifyOption.DoNotNotify : JournalNotifyOption.Notify;
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, optNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                1025,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                "quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive",
                "quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive/mp_a1_dante_briefing",
                "quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive/desc_a1_s3_brief",
                this.m_sys.GetAllJournalPinPaths(),
                !alreadyDone
            );
        }
        if !alreadyDone {
            this.m_sys.ShowRelicBanner(n"icarus_banner_a1_s2_done", "ARCHIVO DE 2022 LOCALIZADO — INFILTRACIÓN EN LA PERIFERIA SUR");
        }
    }
}
