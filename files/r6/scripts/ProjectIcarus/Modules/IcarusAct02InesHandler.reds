// ============================================================================
// Project Icarus — Acto II Escena 2.1: El Refugio de Ines "Bruma" Navarro
// Patios interiores peatonales de Wellsprings (0 trafico, 0 ep1, 100% Base 2.x)
// ============================================================================

module ProjectIcarus

public class IcarusAct02InesHandler {
    private let m_sys: wref<IcarusQuestSystem>;

    // Entidades dinamicas en el patio de Wellsprings (Ines, Salgado, Dante + Workspots)
    private let m_inesId: EntityID;
    private let m_inesWsId: EntityID;
    private let m_salgadoId: EntityID;
    private let m_salgadoWsId: EntityID;
    private let m_danteId: EntityID;
    private let m_danteWsId: EntityID;
    private let m_crtCornerId: EntityID;

    private let m_inesWsAttempts: Int32;
    private let m_inesWsLastTry: Float;
    private let m_salgadoWsAttempts: Int32;
    private let m_salgadoWsLastTry: Float;
    private let m_danteWsAttempts: Int32;
    private let m_danteWsLastTry: Float;

    private let m_inesLookEvt: ref<LookAtAddEvent>;
    private let m_salgadoLookEvt: ref<LookAtAddEvent>;
    private let m_danteLookEvt: ref<LookAtAddEvent>;
    private let m_lastLookSpeaker: CName;
    private let m_lastSyncedStage: Int32;
    private let m_tpToken: Int32;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_inesLookEvt = null;
        this.m_salgadoLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookSpeaker = n"None";
        this.m_lastSyncedStage = -1;
        this.m_tpToken = 0;
    }

    public final func OnSaveRestored() -> Void {
        this.m_inesId = new EntityID();
        this.m_inesWsId = new EntityID();
        this.m_salgadoId = new EntityID();
        this.m_salgadoWsId = new EntityID();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_crtCornerId = new EntityID();
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_inesLookEvt = null;
        this.m_salgadoLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookSpeaker = n"None";
        this.m_lastSyncedStage = -1;
    }

    public final func GetInesEntityID() -> EntityID = this.m_inesId;
    public final func GetSalgadoEntityID() -> EntityID = this.m_salgadoId;
    public final func GetDanteEntityID() -> EntityID = this.m_danteId;

    public final func OwnsActorEntity(id: EntityID) -> Bool {
        return EntityID.IsDefined(id) && (Equals(id, this.m_inesId) || Equals(id, this.m_salgadoId) || Equals(id, this.m_danteId));
    }

    // ---------------------------------------------------------------------------
    // Coordenadas auditadas (LOD0+LOD1 streamingsector Wellsprings, 0 trafico)
    // ---------------------------------------------------------------------------

    private final func GetInesPos() -> Vector4 = new Vector4(-1788.00, -528.15, 10.14, 1.00);
    private final func GetSalgadoPos() -> Vector4 = new Vector4(-1789.25, -529.10, 10.14, 1.00);
    private final func GetDantePos() -> Vector4 = new Vector4(-1786.75, -529.10, 10.14, 1.00);
    private final func GetCrtCornerPos() -> Vector4 = new Vector4(-1788.00, -526.85, 10.14, 1.00);
    private final func GetArrivalPos() -> Vector4 = new Vector4(-1788.00, -530.95, 10.14, 1.00);
    private final func GetJournalPinPos() -> Vector4 = new Vector4(-1788.00, -528.15, 11.95, 1.00);

    private final func YawEuler(yawDeg: Float) -> EulerAngles {
        let ang: EulerAngles;
        ang.Yaw = yawDeg;
        return ang;
    }

    private final func FindGroundZBounded(basePos: Vector4, maxUp: Float, maxDown: Float) -> Float {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let sq: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(game);
        if !IsDefined(sq) {
            return basePos.Z;
        }
        let startPos: Vector4 = new Vector4(basePos.X, basePos.Y, basePos.Z + maxUp, 1.00);
        let endPos: Vector4 = new Vector4(basePos.X, basePos.Y, basePos.Z - maxDown, 1.00);
        let hit: TraceResult;
        if sq.SyncRaycastByCollisionGroup(startPos, endPos, n"Static", hit, true, false) && TraceResult.IsValid(hit) {
            let hz: Float = hit.position.Z;
            if hz <= basePos.Z + maxUp && hz >= basePos.Z - maxDown {
                return hz;
            }
        }
        return basePos.Z;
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
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            this.SafeDeleteDynamic(des, n"IcarusInes", this.m_inesId);
            this.SafeDeleteDynamic(des, n"IcarusInesWS", this.m_inesWsId);
            this.SafeDeleteDynamic(des, n"IcarusA2Salgado", this.m_salgadoId);
            this.SafeDeleteDynamic(des, n"IcarusA2SalgadoWS", this.m_salgadoWsId);
            this.SafeDeleteDynamic(des, n"IcarusA2Dante", this.m_danteId);
            this.SafeDeleteDynamic(des, n"IcarusA2DanteWS", this.m_danteWsId);
        }
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) {
            if EntityID.IsDefined(this.m_crtCornerId) && (ses.IsSpawned(this.m_crtCornerId) || ses.IsSpawning(this.m_crtCornerId)) {
                ses.DespawnEntity(this.m_crtCornerId);
            }
        }
        this.m_inesId = new EntityID();
        this.m_inesWsId = new EntityID();
        this.m_salgadoId = new EntityID();
        this.m_salgadoWsId = new EntityID();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_crtCornerId = new EntityID();
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_inesLookEvt = null;
        this.m_salgadoLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookSpeaker = n"None";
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
            gms.AddGodMode(npcId, gameGodModeType.Immortal, n"IcarusAct02Ines");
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

    private final func EnsureScene21Spawned(player: ref<PlayerPuppet>) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return;
        }

        // 1. Mobiliario retro CRT de Ines
        let crtBase: Vector4 = this.GetCrtCornerPos();
        let crtZ: Float = this.FindGroundZBounded(crtBase, 0.55, 2.20);
        let crtPos: Vector4 = new Vector4(crtBase.X, crtBase.Y, crtZ, 1.00);
        this.EnsureStaticTemplateSpawned(
            n"IcarusInesCRTCorner",
            r"project_icarus\\entities\\icarus_ines_crt_corner.ent",
            crtPos,
            0.00,
            this.m_crtCornerId
        );

        // 2. Anclas de workspot en DynamicEntitySystem (requerido por WorkspotGameSystem)
        let inesBase: Vector4 = this.GetInesPos();
        let inesZ: Float = this.FindGroundZBounded(inesBase, 0.55, 2.20);
        let inesPos: Vector4 = new Vector4(inesBase.X, inesBase.Y, inesZ, 1.00);
        this.EnsureWorkspotAnchor(
            des,
            n"IcarusInesWS",
            r"project_icarus\\entities\\icarus_ws_ines.ent",
            inesPos,
            180.00,
            this.m_inesWsId
        );

        let salBase: Vector4 = this.GetSalgadoPos();
        let salZ: Float = this.FindGroundZBounded(salBase, 0.55, 2.20);
        let salPos: Vector4 = new Vector4(salBase.X, salBase.Y, salZ, 1.00);
        this.EnsureWorkspotAnchor(
            des,
            n"IcarusA2SalgadoWS",
            r"project_icarus\\entities\\icarus_ws_salgado.ent",
            salPos,
            -108.00,
            this.m_salgadoWsId
        );

        let danBase: Vector4 = this.GetDantePos();
        let danZ: Float = this.FindGroundZBounded(danBase, 0.55, 2.20);
        let danPos: Vector4 = new Vector4(danBase.X, danBase.Y, danZ, 1.00);
        this.EnsureWorkspotAnchor(
            des,
            n"IcarusA2DanteWS",
            r"project_icarus\\entities\\icarus_ws_dante.ent",
            danPos,
            108.00,
            this.m_danteWsId
        );

        // 3. Actores dinamicos
        if this.EnsureDynamicNpc(des, n"IcarusInes", t"Character.Icarus_Ines", inesPos, 180.00, this.m_inesId) {
            this.m_inesWsAttempts = 0;
            this.m_inesWsLastTry = 0.00;
            this.m_inesLookEvt = null;
        }
        if this.EnsureDynamicNpc(des, n"IcarusA2Salgado", t"Character.Icarus_Salgado", salPos, -108.00, this.m_salgadoId) {
            this.m_salgadoWsAttempts = 0;
            this.m_salgadoWsLastTry = 0.00;
            this.m_salgadoLookEvt = null;
        }
        if this.EnsureDynamicNpc(des, n"IcarusA2Dante", t"Character.Icarus_Dante", danPos, 108.00, this.m_danteId) {
            this.m_danteWsAttempts = 0;
            this.m_danteWsLastTry = 0.00;
            this.m_danteLookEvt = null;
        }

        // 4. Montaje en workspot de 3 niveles + miradas dinamicas
        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let triedInes: Bool = false;
        let ines: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_inesId, this.m_inesWsId, this.m_inesWsAttempts, this.m_inesWsLastTry, triedInes);
        if triedInes {
            this.m_inesWsAttempts += 1;
            this.m_inesWsLastTry = nowSim;
        }
        let triedSalgado: Bool = false;
        let salgado: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_salgadoId, this.m_salgadoWsId, this.m_salgadoWsAttempts, this.m_salgadoWsLastTry, triedSalgado);
        if triedSalgado {
            this.m_salgadoWsAttempts += 1;
            this.m_salgadoWsLastTry = nowSim;
        }
        let triedDante: Bool = false;
        let dante: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_danteId, this.m_danteWsId, this.m_danteWsAttempts, this.m_danteWsLastTry, triedDante);
        if triedDante {
            this.m_danteWsAttempts += 1;
            this.m_danteWsLastTry = nowSim;
        }

        if !IsDefined(player) || !IsDefined(ines) || !IsDefined(salgado) || !IsDefined(dante) {
            return;
        }
        let activeEvt: CName = this.m_sys.GetActiveSpeechEvent();
        if Equals(activeEvt, n"icarus_a2_s1_narrator_01") {
            activeEvt = n"None";
        }
        if Equals(activeEvt, this.m_lastLookSpeaker) && IsDefined(this.m_inesLookEvt) {
            return;
        }
        this.m_lastLookSpeaker = activeEvt;

        // Miradas dinamicas en circulo hacia el interlocutor real de cada linea
        if Equals(activeEvt, n"icarus_a2_s1_ines_intro") {
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, salgado, false, this.m_inesLookEvt);
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, ines, false, this.m_salgadoLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, ines, false, this.m_danteLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s1_salgado_intro") {
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, ines, false, this.m_salgadoLookEvt);
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, salgado, false, this.m_inesLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, salgado, false, this.m_danteLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s1_dante_ask_2044") {
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, ines, false, this.m_danteLookEvt);
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, dante, false, this.m_inesLookEvt);
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, dante, false, this.m_salgadoLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s1_ines_ans_2044_2") {
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, dante, false, this.m_inesLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, ines, false, this.m_danteLookEvt);
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, ines, false, this.m_salgadoLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s1_ines_ans_2044_1") || Equals(activeEvt, n"icarus_a2_s1_ines_ans_ice") || Equals(activeEvt, n"icarus_a2_s1_ines_accept") {
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, player, true, this.m_inesLookEvt);
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, ines, false, this.m_salgadoLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, ines, false, this.m_danteLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s1_dante_ans_2044") {
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, player, true, this.m_danteLookEvt);
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, dante, false, this.m_inesLookEvt);
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, dante, false, this.m_salgadoLookEvt);
        } else {
            // Lineas de V, narrador o espera en hub: los tres miran a V
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, player, true, this.m_inesLookEvt);
            this.m_salgadoLookEvt = this.ApplySingleLookAt(salgado, player, true, this.m_salgadoLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, player, true, this.m_danteLookEvt);
        }
    }

    // ---------------------------------------------------------------------------
    // Bucle Principal Acto II — Escena 2.1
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
        if a1State < 60 {
            return 0.85;
        }
        let a2State: Int32 = qs.GetFact(n"icarus_a2_state");
        let pPos: Vector4 = player.GetWorldPosition();
        let inesPos: Vector4 = this.GetInesPos();
        let distSq: Float = this.m_sys.ComputeDistanceSq(pPos, inesPos);

        // Si V aun esta dentro del almacen de Northside (1.3), ceder el pin a la puerta de salida
        if a2State < 20 && this.m_sys.ComputeDistanceSq(pPos, new Vector4(-1580.00, 3042.00, 9.00, 1.00)) < 6400.00 {
            this.m_sys.DeactivateJournalPinList(this.m_sys.GetAllJournalPinPaths());
            return 0.50;
        }

        // Marcador GPS / Diario mientras Scene 2.1 sigue abierta (icarus_a2_state < 20)
        if a2State < 20 {
            let objPath: String = "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines";
            let pinPath: String = "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines/mp_a2_meet_ines";
            this.m_sys.SyncObjectivePinLoop(
                201,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                objPath,
                pinPath,
                this.m_sys.GetAllJournalPinPaths()
            );
            this.m_sys.UpdateFallbackMappin(
                201,
                objPath,
                this.GetJournalPinPos(),
                this.m_sys.GetLoc(n"icarus_map_title", "Proyecto Ícaro"),
                this.m_sys.GetLoc(n"icarus_map_desc_a2_s1", "Reúnete con Inés «Bruma» Navarro en el patio trasero de Wellsprings")
            );
        }

        if distSq > 10000.00 {
            if EntityID.IsDefined(this.m_inesId) || EntityID.IsDefined(this.m_crtCornerId) {
                this.CleanupEntities();
            }
            this.m_sys.HideWorldInteractionForRange(200, 219);
            return 0.70;
        }

        if distSq <= 5625.00 {
            this.EnsureScene21Spawned(player);
        }

        // Narracion automatica al acercarse al patio (<= 55m), una sola vez
        if a2State == 0 && distSq <= 3025.00 && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
            qs.SetFact(n"icarus_a2_state", 10);
            let navSteps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(navSteps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_narrator_01", n"narrator", n"Narrador", 20.21, 0));
            this.m_sys.PlaySpeechSequence(navSteps, true, 200);
            return 0.25;
        }

        // Interaccion nativa [F] con Ines (<= 3.8m) cuando aun no se ha aceptado el plan
        if a2State < 20 && distSq <= 14.44 && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !player.IsInCombat() {
            this.m_sys.ShowWorldInteraction(
                201,
                n"icarus_ines_title",
                "Inés «Bruma» Navarro — Ex-Enlace NetWatch",
                n"icarus_inter_talk_ines",
                "Hablar con Inés «Bruma» Navarro",
                true
            );
            return 0.16;
        }

        this.m_sys.HideWorldInteractionForRange(200, 219);
        return 0.22;
    }

    public final func HandleInteraction(kind: Int32) -> Bool {
        if kind != 201 {
            return false;
        }
        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_ines_intro", n"ines", n"Inés Navarro", 19.38, 1));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_salgado_intro", n"salgado", n"Dr. Tomas Salgado", 13.56, 10));
        this.m_sys.PlaySpeechSequence(steps, true, 201);
        return true;
    }

    public final func OnPostSpeech(actionId: Int32) -> Void {
        if actionId == 201 {
            this.OpenInesDialogHub();
        } else if actionId == 202 {
            this.CompleteScene21AndUnlock22();
        }
    }

    private final func OpenInesDialogHub() -> Void {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let asked2044: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_s1_asked_2044") > 0;
        let askedIce: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_s1_asked_ice") > 0;
        let askedDante: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_s1_asked_dante") > 0;

        let choices: array<ListChoiceData>;
        let optionIds: array<Int32>;

        if !asked2044 {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s1_ask_2044", "¿Por qué el tratado de 2044 habla de un corredor en el Muro?"), false, false));
            ArrayPush(optionIds, 1);
        }
        if !askedIce {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s1_ask_ice", "¿Cómo esquivaremos los escáneres de NetWatch en la subestación?"), false, false));
            ArrayPush(optionIds, 2);
        }
        if !askedDante {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s1_ask_dante", "Dante, ¿sigues creyendo que el Muro Negro es solo propaganda corporativa?"), false, false));
            ArrayPush(optionIds, 3);
        }
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s1_accept", "Dame ese enlace. Vamos a por esa subestación antes de que cambien la clave."), true, false));
        ArrayPush(optionIds, 4);

        this.m_sys.PushDialogHub(
            n"Act02_InesRefuge",
            this.m_sys.GetLoc(n"icarus_dlg_a2_s1_title", "Inés «Bruma» Navarro — Refugio de Wellsprings"),
            choices,
            optionIds,
            0
        );
    }

    public final func HandleDialogOption(optionId: Int32) -> Bool {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let steps: array<ref<IcarusQuestSpeechStep>>;

        if optionId == 1 {
            if IsDefined(qs) { qs.SetFact(n"icarus_a2_s1_asked_2044", 1); }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_v_ask_2044", n"v", n"V", 11.86, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_ines_ans_2044_1", n"ines", n"Inés Navarro", 26.42, 2));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_dante_ask_2044", n"dante", n"Dante Morales", 5.84, 10));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_ines_ans_2044_2", n"ines", n"Inés Navarro", 23.92, 3));
            this.m_sys.PlaySpeechSequence(steps, true, 201);
            return true;
        }
        if optionId == 2 {
            if IsDefined(qs) { qs.SetFact(n"icarus_a2_s1_asked_ice", 1); }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_v_ask_ice", n"v", n"V", 11.32, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_ines_ans_ice", n"ines", n"Inés Navarro", 23.95, 4));
            this.m_sys.PlaySpeechSequence(steps, true, 201);
            return true;
        }
        if optionId == 3 {
            if IsDefined(qs) { qs.SetFact(n"icarus_a2_s1_asked_dante", 1); }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_v_ask_dante", n"v", n"V", 8.08, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_dante_ans_2044", n"dante", n"Dante Morales", 16.96, 11));
            this.m_sys.PlaySpeechSequence(steps, true, 201);
            return true;
        }
        if optionId == 4 {
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_v_accept", n"v", n"V", 12.92, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s1_ines_accept", n"ines", n"Inés Navarro", 21.70, 5));
            this.m_sys.PlaySpeechSequence(steps, true, 202);
            return true;
        }
        return false;
    }

    private final func CompleteScene21AndUnlock22() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let alreadyDone: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_state") >= 20;
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 20);
        }
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        if !alreadyDone {
            let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 1200);
                }
            }
        }

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            let optNotify: JournalNotifyOption = alreadyDone ? JournalNotifyOption.DoNotNotify : JournalNotifyOption.Notify;
            jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a2_2044_treaty", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, optNotify);
            this.m_sys.ActivateObjectiveWithPin(
                202,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation",
                "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation/mp_a2_border_substation",
                "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation/desc_a2_s2",
                this.m_sys.GetAllJournalPinPaths(),
                !alreadyDone
            );
        }
        if !alreadyDone {
            this.m_sys.ShowRelicBanner(n"icarus_banner_a2_s1_done", "ESCENA 2.1 COMPLETADA — CLAVE NETWATCH 2044 OBTENIDA (ESCENA 2.2 EN CAMINO)");
        }
    }

    // ---------------------------------------------------------------------------
    // Controles CET / Diagnostico
    // ---------------------------------------------------------------------------

    public final func GetStatusText() -> String {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let a1: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a1_state") : 0;
        let a2: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a2_state") : 0;
        if a1 < 60 {
            return "Bloqueado (completa o salta Acto I 1.3 para Acto II)";
        }
        if a2 < 10 {
            return "2.1 Listo — Reúnete con Inés «Bruma» Navarro en Wellsprings";
        }
        if a2 < 20 {
            return "2.1 En curso — Habla con Inés en el patio retro CRT";
        }
        return "2.1 Completada — Subestación fronteriza desbloqueada";
    }

    public final func DebugTeleportToInesRefuge() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        this.m_tpToken += 1;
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
            if qs.GetFact(n"icarus_a2_state") >= 20 {
                qs.SetFact(n"icarus_a2_state", 0);
                qs.SetFact(n"icarus_a2_s1_asked_2044", 0);
                qs.SetFact(n"icarus_a2_s1_asked_ice", 0);
                qs.SetFact(n"icarus_a2_s1_asked_dante", 0);
            }
        }
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                201,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines",
                "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines/mp_a2_meet_ines",
                "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines/desc_a2_s1",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
        }
        let arrBase: Vector4 = this.GetArrivalPos();
        let arrZ: Float = this.FindGroundZBounded(arrBase, 0.55, 2.20);
        let tpPos: Vector4 = new Vector4(arrBase.X, arrBase.Y, arrZ + 0.05, 1.00);
        GameInstance.GetTeleportationFacility(game).Teleport(player, tpPos, this.YawEuler(0.00));
        this.m_sys.ClearMappin();
        this.m_lastSyncedStage = -1;
        this.EnsureScene21Spawned(player);
    }

    public final func DebugResetAct2S1() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 0);
            qs.SetFact(n"icarus_a2_s1_asked_2044", 0);
            qs.SetFact(n"icarus_a2_s1_asked_ice", 0);
            qs.SetFact(n"icarus_a2_s1_asked_dante", 0);
        }
        this.DebugTeleportToInesRefuge();
    }
}
