// ============================================================================
// Project Icarus — Acto II Escena 2.3: El Despegue
// Vuelta al taller cerrado de Salgado (Z = -180.0 m), calibracion del implante
// Proyecto Icaro (NervousSystemCW) y primer vuelo antigravedad libre en Arroyo.
// 100% Base Game 2.x, 0 ep1
// ============================================================================

module ProjectIcarus

public class IcarusAct02TakeoffHandler {
    private let m_sys: wref<IcarusQuestSystem>;

    // Elenco dentro del taller cerrado (Salgado, Ines y Dante)
    private let m_salgadoId: EntityID;
    private let m_salgadoWsId: EntityID;
    private let m_inesId: EntityID;
    private let m_inesWsId: EntityID;
    private let m_danteId: EntityID;
    private let m_danteWsId: EntityID;

    private let m_salgadoWsAttempts: Int32;
    private let m_salgadoWsLastTry: Float;
    private let m_inesWsAttempts: Int32;
    private let m_inesWsLastTry: Float;
    private let m_danteWsAttempts: Int32;
    private let m_danteWsLastTry: Float;

    private let m_salgadoLookEvt: ref<LookAtAddEvent>;
    private let m_inesLookEvt: ref<LookAtAddEvent>;
    private let m_danteLookEvt: ref<LookAtAddEvent>;
    private let m_lastLookKey: CName;

    private let m_takeoffHintShown: Bool;
    private let m_flightAirTime: Float;
    private let m_lastFlightCheckSim: Float;
    private let m_implantEnsureAttempted: Bool;
    private let m_clearedPinInBasement: Bool;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTry = 0.00;
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_salgadoLookEvt = null;
        this.m_inesLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookKey = n"None";
        this.m_takeoffHintShown = false;
        this.m_flightAirTime = 0.00;
        this.m_lastFlightCheckSim = 0.00;
        this.m_implantEnsureAttempted = false;
    }

    public final func OnSaveRestored() -> Void {
        this.m_salgadoId = new EntityID();
        this.m_salgadoWsId = new EntityID();
        this.m_inesId = new EntityID();
        this.m_inesWsId = new EntityID();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTry = 0.00;
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_salgadoLookEvt = null;
        this.m_inesLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookKey = n"None";
        this.m_takeoffHintShown = false;
        this.m_flightAirTime = 0.00;
        this.m_lastFlightCheckSim = 0.00;
        this.m_implantEnsureAttempted = false;
    }

    public final func GetSalgadoEntityID() -> EntityID = this.m_salgadoId;
    public final func GetInesEntityID() -> EntityID = this.m_inesId;
    public final func GetDanteEntityID() -> EntityID = this.m_danteId;

    public final func OwnsActorEntity(id: EntityID) -> Bool {
        return EntityID.IsDefined(id) && (Equals(id, this.m_salgadoId) || Equals(id, this.m_inesId) || Equals(id, this.m_danteId));
    }

    // ---------------------------------------------------------------------------
    // Coordenadas (Taller cerrado Z=-180.0 m + Exterior Arroyo)
    // ---------------------------------------------------------------------------

    private final func GetWorkshopShellPos() -> Vector4 = new Vector4(-660.00, -1615.00, -180.00, 1.00);
    private final func GetSalgadoPos() -> Vector4 = new Vector4(-660.35, -1612.95, -180.00, 1.00);
    private final func GetInesPos() -> Vector4 = new Vector4(-658.45, -1613.55, -180.00, 1.00);
    private final func GetDantePos() -> Vector4 = new Vector4(-661.75, -1613.60, -180.00, 1.00);
    private final func GetHatchPinPos() -> Vector4 = new Vector4(-660.30, -1621.30, 9.10, 1.00);
    private final func GetYardFlightPinPos() -> Vector4 = new Vector4(-658.45, -1617.46, 9.00, 1.00);

    private final func YawEuler(yawDeg: Float) -> EulerAngles {
        let ang: EulerAngles;
        ang.Yaw = yawDeg;
        return ang;
    }

    private final func SafeDeleteDynamic(des: ref<DynamicEntitySystem>, tag: CName, id: EntityID) -> Void {
        if EntityID.IsDefined(id) && des.IsManaged(id) {
            des.DeleteEntity(id);
        } else {
            let byTag: EntityID = des.GetTaggedID(tag);
            if EntityID.IsDefined(byTag) && des.IsManaged(byTag) {
                des.DeleteEntity(byTag);
            }
        }
    }

    public final func CleanupEntities() -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            this.SafeDeleteDynamic(des, n"IcarusA2S3Salgado", this.m_salgadoId);
            this.SafeDeleteDynamic(des, n"IcarusA2S3SalgadoWS", this.m_salgadoWsId);
            this.SafeDeleteDynamic(des, n"IcarusA2S3Ines", this.m_inesId);
            this.SafeDeleteDynamic(des, n"IcarusA2S3InesWS", this.m_inesWsId);
            this.SafeDeleteDynamic(des, n"IcarusA2S3Dante", this.m_danteId);
            this.SafeDeleteDynamic(des, n"IcarusA2S3DanteWS", this.m_danteWsId);
        }
        this.m_salgadoId = new EntityID();
        this.m_salgadoWsId = new EntityID();
        this.m_inesId = new EntityID();
        this.m_inesWsId = new EntityID();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTry = 0.00;
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_salgadoLookEvt = null;
        this.m_inesLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookKey = n"None";
    }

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
        spec.orientation = EulerAngles.ToQuat(this.YawEuler(yaw));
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
        spec.orientation = EulerAngles.ToQuat(this.YawEuler(yaw));
        spec.persistState = false;
        spec.persistSpawn = false;
        spec.alwaysSpawned = true;
        spec.spawnInView = true;
        spec.active = true;
        spec.tags = [n"IcarusWorkspot", tag];
        wsId = des.CreateEntity(spec);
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
            gms.AddGodMode(npcId, gameGodModeType.Immortal, n"IcarusAct02Takeoff");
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

    private final func ApplySingleLookAt(
        npc: ref<NPCPuppet>,
        target: ref<GameObject>,
        isPlayerTarget: Bool,
        prevEvt: ref<LookAtAddEvent>
    ) -> ref<LookAtAddEvent> {
        if !IsDefined(npc) || !IsDefined(target) || npc.IsDead() {
            return prevEvt;
        }
        if IsDefined(prevEvt) {
            LookAtRemoveEvent.QueueRemoveLookatEvent(npc, prevEvt);
        }
        return this.m_sys.ApplyNpcLookAtTarget(npc, target, isPlayerTarget);
    }

    private final func EnsureWorkshopActorsSpawned(player: ref<PlayerPuppet>) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return;
        }

        let sPos: Vector4 = this.GetSalgadoPos();
        let iPos: Vector4 = this.GetInesPos();
        let dPos: Vector4 = this.GetDantePos();

        this.EnsureWorkspotAnchor(des, n"IcarusA2S3SalgadoWS", r"project_icarus\\entities\\icarus_ws_salgado.ent", sPos, 180.00, this.m_salgadoWsId);
        this.EnsureWorkspotAnchor(des, n"IcarusA2S3InesWS", r"project_icarus\\entities\\icarus_ws_ines.ent", iPos, 138.00, this.m_inesWsId);
        this.EnsureWorkspotAnchor(des, n"IcarusA2S3DanteWS", r"project_icarus\\entities\\icarus_ws_dante.ent", dPos, -135.00, this.m_danteWsId);

        if this.EnsureDynamicNpc(des, n"IcarusA2S3Salgado", t"Character.Icarus_Salgado", sPos, 180.00, this.m_salgadoId) {
            this.m_salgadoWsAttempts = 0;
            this.m_salgadoWsLastTry = 0.00;
            this.m_salgadoLookEvt = null;
        }
        if this.EnsureDynamicNpc(des, n"IcarusA2S3Ines", t"Character.Icarus_Ines", iPos, 138.00, this.m_inesId) {
            this.m_inesWsAttempts = 0;
            this.m_inesWsLastTry = 0.00;
            this.m_inesLookEvt = null;
        }
        if this.EnsureDynamicNpc(des, n"IcarusA2S3Dante", t"Character.Icarus_Dante", dPos, -135.00, this.m_danteId) {
            this.m_danteWsAttempts = 0;
            this.m_danteWsLastTry = 0.00;
            this.m_danteLookEvt = null;
        }

        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let triedS: Bool = false;
        let salgado: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_salgadoId, this.m_salgadoWsId, this.m_salgadoWsAttempts, this.m_salgadoWsLastTry, triedS);
        if triedS {
            this.m_salgadoWsAttempts += 1;
            this.m_salgadoWsLastTry = nowSim;
        }
        let triedI: Bool = false;
        let ines: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_inesId, this.m_inesWsId, this.m_inesWsAttempts, this.m_inesWsLastTry, triedI);
        if triedI {
            this.m_inesWsAttempts += 1;
            this.m_inesWsLastTry = nowSim;
        }
        let triedD: Bool = false;
        let dante: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_danteId, this.m_danteWsId, this.m_danteWsAttempts, this.m_danteWsLastTry, triedD);
        if triedD {
            this.m_danteWsAttempts += 1;
            this.m_danteWsLastTry = nowSim;
        }

        if !IsDefined(player) || !IsDefined(salgado) || !IsDefined(ines) || !IsDefined(dante) {
            return;
        }

        let activeEvt: CName = this.m_sys.GetActiveSpeechEvent();
        if Equals(activeEvt, this.m_lastLookKey) && IsDefined(this.m_salgadoLookEvt) {
            return;
        }
        this.m_lastLookKey = activeEvt;

        if Equals(activeEvt, n"icarus_a2_s3_salgado_compile") {
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, player, true, this.m_salgadoLookEvt);
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, salgado, false, this.m_inesLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, salgado, false, this.m_danteLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s3_ines_alarm") {
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, salgado, false, this.m_inesLookEvt);
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, ines, false, this.m_salgadoLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, ines, false, this.m_danteLookEvt);
        } else {
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, player, true, this.m_salgadoLookEvt);
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, player, true, this.m_inesLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, player, true, this.m_danteLookEvt);
        }
    }

    // ---------------------------------------------------------------------------
    // Bucle Principal Acto II — Escena 2.3: El Despegue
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
        let a1State: Int32 = qs.GetFact(n"icarus_a1_state");
        let a2State: Int32 = qs.GetFact(n"icarus_a2_state");
        if a1State < 60 || a2State < 40 {
            return 0.80;
        }

        let pPos: Vector4 = player.GetWorldPosition();
        let insideWorkshop: Bool = pPos.Z < -120.00 && this.m_sys.ComputeDistanceSq(pPos, this.GetWorkshopShellPos()) < 900.00;

        if insideWorkshop {
            if !this.m_clearedPinInBasement {
                this.m_clearedPinInBasement = true;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            }
            this.m_sys.ClearMappin();
            this.EnsureWorkshopActorsSpawned(player);
            if a2State == 40 {
                let distSalgadoSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetSalgadoPos());
                if distSalgadoSq <= 16.00 && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !player.IsInCombat() {
                    this.m_sys.ShowWorldInteraction(
                        241,
                        n"icarus_npc_salgado_name",
                        "Dr. Tomás Salgado",
                        n"icarus_inter_install_icarus",
                        "Entregar el firmware de 2022 e instalar Proyecto Ícaro",
                        true
                    );
                    return 0.16;
                }
            }
            this.m_sys.HideWorldInteractionForRange(240, 259);
            return 0.22;
        }

        this.m_clearedPinInBasement = false;

        // En superficie: limpiar elenco de Escena 2.3 si estaba spawneado
        if EntityID.IsDefined(this.m_salgadoId) || EntityID.IsDefined(this.m_inesId) || EntityID.IsDefined(this.m_danteId) {
            this.CleanupEntities();
        }
        this.m_sys.HideWorldInteractionForRange(240, 259);

        if a2State == 40 {
            let objPath: String = "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop";
            let pinPath: String = "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop/mp_a2_return_workshop";
            this.m_sys.SyncObjectivePinLoop(
                203,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                objPath,
                pinPath,
                this.m_sys.GetAllJournalPinPaths()
            );
            this.m_sys.UpdateFallbackMappin(
                203,
                objPath,
                this.GetHatchPinPos(),
                this.m_sys.GetLoc(n"icarus_quest_title", "Proyecto Ícaro: El Fantasma de 2022"),
                this.m_sys.GetLoc(n"icarus_mappin_return_workshop", "Regresar al taller oculto de Salgado (Arroyo)")
            );
            return 0.28;
        }

        if a2State == 50 {
            let objPath: String = "quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight";
            let pinPath: String = "quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight/mp_a2_first_flight";
            this.m_sys.SyncObjectivePinLoop(
                204,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                objPath,
                pinPath,
                this.m_sys.GetAllJournalPinPaths()
            );
            this.m_sys.UpdateFallbackMappin(
                204,
                objPath,
                this.GetYardFlightPinPos(),
                this.m_sys.GetLoc(n"icarus_quest_title", "Proyecto Ícaro: El Fantasma de 2022"),
                this.m_sys.GetLoc(n"icarus_mappin_first_flight", "Despega desde el patio de Arroyo")
            );

            let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
            if IsDefined(flightSys) {
                if !this.m_implantEnsureAttempted && !flightSys.IsImplantEquipped(player) {
                    this.m_implantEnsureAttempted = true;
                    flightSys.GiveAndEquipImplant(true);
                }
                if !this.m_takeoffHintShown && !this.m_sys.IsPlayingDialogueSequence() {
                    this.m_takeoffHintShown = true;
                    this.m_sys.ShowRelicBanner(n"icarus_banner_a2_s3_hint", "SALTA Y MANTÉN [SALTO] EN EL AIRE PARA ACTIVAR EL VUELO ANTIGRAVEDAD");
                }
                let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
                let dt: Float = this.m_lastFlightCheckSim > 0.00 ? ClampF(nowSim - this.m_lastFlightCheckSim, 0.00, 0.50) : 0.16;
                this.m_lastFlightCheckSim = nowSim;

                if flightSys.IsFlightActive() {
                    this.m_flightAirTime += dt;
                    if (this.m_flightAirTime >= 1.20 || pPos.Z >= 10.50) && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                        qs.SetFact(n"icarus_a2_state", 60);
                        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                        this.m_sys.ClearMappin();
                        let steps: array<ref<IcarusQuestSpeechStep>>;
                        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s3_narrator_takeoff", n"narrator", n"Narrador", 19.46, 0));
                        this.m_sys.PlaySpeechSequence(steps, true, 242);
                        return 0.25;
                    }
                    return 0.14;
                } else {
                    this.m_flightAirTime = 0.00;
                }
            }
            return 0.16;
        }

        return 0.70;
    }

    public final func HandleInteraction(kind: Int32) -> Bool {
        if kind != 241 {
            return false;
        }
        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s3_salgado_compile", n"salgado", n"Dr. Tomas Salgado", 23.70, 11));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s3_ines_alarm", n"ines", n"Ines Navarro", 11.61, 8));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s3_v_sky", n"v", n"V", 2.32, 0));
        this.m_sys.PlaySpeechSequence(steps, true, 241);
        return true;
    }

    public final func OnPostSpeech(actionId: Int32) -> Void {
        if actionId == 241 {
            this.CompleteWorkshopCalibrationAndUnlockFlight();
        } else if actionId == 242 {
            this.CompleteAct2TakeoffAndUnlockAct3();
        }
    }

    private final func CompleteWorkshopCalibrationAndUnlockFlight() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let alreadyDone: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_state") >= 50;
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 50);
        }
        this.m_takeoffHintShown = false;
        this.m_flightAirTime = 0.00;
        this.m_lastFlightCheckSim = 0.00;
        this.m_implantEnsureAttempted = true;

        let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
        if IsDefined(flightSys) {
            flightSys.GiveAndEquipImplant(true);
        }

        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            let optNotify: JournalNotifyOption = alreadyDone ? JournalNotifyOption.DoNotNotify : JournalNotifyOption.Notify;
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, optNotify);
            this.m_sys.ActivateObjectiveWithPin(
                204,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                "quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight",
                "quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight/mp_a2_first_flight",
                "quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight/desc_a2_s3_flight",
                this.m_sys.GetAllJournalPinPaths(),
                false
            );
        }
        if !alreadyDone {
            this.m_sys.ShowRelicBanner(n"icarus_banner_a2_s3_installed", "IMPLANTE PROYECTO ÍCARO CALIBRADO — SUBE AL PATIO DE ARROYO Y DESPEGA");
        }
    }

    private final func CompleteAct2TakeoffAndUnlockAct3() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 60);
        }
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
            if IsDefined(ts) {
                ts.GiveItemByTDBID(player, t"Items.money", 2500);
            }
        }

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a2_flight_telemetry", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
        }
        this.m_sys.ActivateObjectiveWithPin(
            301,
            "quests/side_quest/project_icarus_quest",
            "quests/side_quest/project_icarus_quest/phase_03",
            "quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower",
            "quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower/mp_a3_telemetry_tower",
            "",
            this.m_sys.GetAllJournalPinPaths(),
            true
        );
        this.m_sys.ShowRelicBanner(n"icarus_banner_a2_s3_done", "ACTO II COMPLETADO — VUELO LIBRE PROYECTO ÍCARO DESBLOQUEADO");
    }

    // ---------------------------------------------------------------------------
    // Controles CET / Diagnostico
    // ---------------------------------------------------------------------------

    public final func GetStatusText() -> String {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let a1: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a1_state") : 0;
        let a2: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a2_state") : 0;
        if a1 < 60 || a2 < 40 {
            return "2.3 Bloqueada (completa o salta Escena 2.2 primero)";
        }
        if a2 < 50 {
            return "2.3 Lista — Baja al taller de Salgado en Arroyo";
        }
        if a2 < 60 {
            return "2.3 Despegue — Sube al patio y activa el vuelo libre";
        }
        return "Acto II COMPLETADO — Vuelo libre desbloqueado (Acto III próx.)";
    }

    public final func DebugTeleportToWorkshop23() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();

        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            if qs.GetFact(n"icarus_p0_state") < 20 {
                qs.SetFact(n"icarus_p0_state", 20);
                qs.SetFact(n"icarus_force_start", 1);
            }
            if qs.GetFact(n"icarus_a1_state") < 60 {
                qs.SetFact(n"icarus_a1_state", 60);
            }
            qs.SetFact(n"icarus_a2_state", 40);
        }
        this.m_takeoffHintShown = false;
        this.m_flightAirTime = 0.00;
        this.m_lastFlightCheckSim = 0.00;
        this.m_implantEnsureAttempted = false;

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                203,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop",
                "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop/mp_a2_return_workshop",
                "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop/desc_a2_s3",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
        }

        let tpBase: Vector4 = this.GetYardFlightPinPos();
        let z: Float = this.m_sys.FindGroundZUrban(tpBase);
        GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(tpBase.X, tpBase.Y, z + 0.05, 1.00), this.YawEuler(154.20));
        this.m_sys.ClearMappin();
    }

    public final func DebugResetAct2S3() -> Void {
        this.DebugTeleportToWorkshop23();
    }
}
