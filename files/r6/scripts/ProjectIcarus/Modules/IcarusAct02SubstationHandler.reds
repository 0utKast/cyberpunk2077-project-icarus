// ============================================================================
// Project Icarus — Acto II Escenas 2.2 y 2.2B:
// Los Cuatro Segundos en la Frontera (Arroyo Sur) + El Limbo de Alt Cunningham
// 100% Base Game 2.x, 0 ep1
// ============================================================================

module ProjectIcarus

public class IcarusAct02SubstationHandler {
    private let m_sys: wref<IcarusQuestSystem>;

    // Subestacion fisica en Arroyo Sur (-644.80, -1978.50, 6.11)
    private let m_rigId: EntityID;
    private let m_inesId: EntityID;
    private let m_inesWsId: EntityID;
    private let m_danteId: EntityID;
    private let m_danteWsId: EntityID;

    private let m_inesWsAttempts: Int32;
    private let m_inesWsLastTry: Float;
    private let m_danteWsAttempts: Int32;
    private let m_danteWsLastTry: Float;

    private let m_inesLookEvt: ref<LookAtAddEvent>;
    private let m_danteLookEvt: ref<LookAtAddEvent>;
    private let m_lastLookKey: CName;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_inesLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookKey = n"None";
    }

    public final func OnSaveRestored() -> Void {
        this.m_rigId = new EntityID();
        this.m_inesId = new EntityID();
        this.m_inesWsId = new EntityID();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_inesLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookKey = n"None";
    }

    public final func GetInesEntityID() -> EntityID = this.m_inesId;
    public final func GetDanteEntityID() -> EntityID = this.m_danteId;

    public final func OwnsActorEntity(id: EntityID) -> Bool {
        return EntityID.IsDefined(id) && (Equals(id, this.m_inesId) || Equals(id, this.m_danteId));
    }

    // ---------------------------------------------------------------------------
    // Coordenadas auditadas (LOD0+LOD1 Arroyo Sur)
    // ---------------------------------------------------------------------------

    private final func GetSubstationCenterPos() -> Vector4 = new Vector4(-644.80, -1978.50, 6.11, 1.00);
    private final func GetRigPos() -> Vector4 = new Vector4(-644.80, -1977.00, 6.11, 1.00);
    private final func GetInesPos() -> Vector4 = new Vector4(-645.95, -1978.10, 6.11, 1.00);
    private final func GetDantePos() -> Vector4 = new Vector4(-643.65, -1978.10, 6.11, 1.00);
    private final func GetSubstationArrivalPos() -> Vector4 = new Vector4(-644.80, -1981.15, 6.11, 1.00);
    private final func GetSubstationPinPos() -> Vector4 = new Vector4(-644.80, -1978.50, 7.95, 1.00);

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

    public final func CleanupLimboEntities() -> Void {
        if IsDefined(this.m_sys) {
            this.m_sys.HideAltLimboVideoOverlay(true);
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            des.DeleteTagged(n"IcarusAlt");
            des.DeleteTagged(n"IcarusAltWS");
        }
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
            this.SafeDeleteDynamic(des, n"IcarusA2S2Ines", this.m_inesId);
            this.SafeDeleteDynamic(des, n"IcarusA2S2InesWS", this.m_inesWsId);
            this.SafeDeleteDynamic(des, n"IcarusA2S2Dante", this.m_danteId);
            this.SafeDeleteDynamic(des, n"IcarusA2S2DanteWS", this.m_danteWsId);
        }
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) {
            if EntityID.IsDefined(this.m_rigId) && (ses.IsSpawned(this.m_rigId) || ses.IsSpawning(this.m_rigId)) {
                ses.DespawnEntity(this.m_rigId);
            }
        }
        this.m_rigId = new EntityID();
        this.m_inesId = new EntityID();
        this.m_inesWsId = new EntityID();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_inesLookEvt = null;
        this.m_danteLookEvt = null;
        this.m_lastLookKey = n"None";
        this.CleanupLimboEntities();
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
        spec.orientation = EulerAngles.ToQuat(this.YawEuler(yaw));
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
            gms.AddGodMode(npcId, gameGodModeType.Immortal, n"IcarusAct02Substation");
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

    private final func EnsureSubstationExteriorSpawned(player: ref<PlayerPuppet>) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return;
        }

        let rigBase: Vector4 = this.GetRigPos();
        let rigZ: Float = this.FindGroundZBounded(rigBase, 0.55, 2.20);
        let rigPos: Vector4 = new Vector4(rigBase.X, rigBase.Y, rigZ, 1.00);
        this.EnsureStaticTemplateSpawned(
            n"IcarusSubstationRig",
            r"project_icarus\\entities\\icarus_substation_rig.ent",
            rigPos,
            0.00,
            this.m_rigId
        );

        let inesBase: Vector4 = this.GetInesPos();
        let inesZ: Float = this.FindGroundZBounded(inesBase, 0.55, 2.20);
        let inesPos: Vector4 = new Vector4(inesBase.X, inesBase.Y, inesZ, 1.00);
        this.EnsureWorkspotAnchor(
            des,
            n"IcarusA2S2InesWS",
            r"project_icarus\\entities\\icarus_ws_ines.ent",
            inesPos,
            -118.00,
            this.m_inesWsId
        );

        let danBase: Vector4 = this.GetDantePos();
        let danZ: Float = this.FindGroundZBounded(danBase, 0.55, 2.20);
        let danPos: Vector4 = new Vector4(danBase.X, danBase.Y, danZ, 1.00);
        this.EnsureWorkspotAnchor(
            des,
            n"IcarusA2S2DanteWS",
            r"project_icarus\\entities\\icarus_ws_dante.ent",
            danPos,
            118.00,
            this.m_danteWsId
        );

        if this.EnsureDynamicNpc(des, n"IcarusA2S2Ines", t"Character.Icarus_Ines", inesPos, -118.00, this.m_inesId) {
            this.m_inesWsAttempts = 0;
            this.m_inesWsLastTry = 0.00;
            this.m_inesLookEvt = null;
        }
        if this.EnsureDynamicNpc(des, n"IcarusA2S2Dante", t"Character.Icarus_Dante", danPos, 118.00, this.m_danteId) {
            this.m_danteWsAttempts = 0;
            this.m_danteWsLastTry = 0.00;
            this.m_danteLookEvt = null;
        }

        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let triedInes: Bool = false;
        let ines: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_inesId, this.m_inesWsId, this.m_inesWsAttempts, this.m_inesWsLastTry, triedInes);
        if triedInes {
            this.m_inesWsAttempts += 1;
            this.m_inesWsLastTry = nowSim;
        }
        let triedDante: Bool = false;
        let dante: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_danteId, this.m_danteWsId, this.m_danteWsAttempts, this.m_danteWsLastTry, triedDante);
        if triedDante {
            this.m_danteWsAttempts += 1;
            this.m_danteWsLastTry = nowSim;
        }

        if !IsDefined(player) || !IsDefined(ines) || !IsDefined(dante) {
            return;
        }
        let activeEvt: CName = this.m_sys.GetActiveSpeechEvent();
        if Equals(activeEvt, n"icarus_a2_s2_narrator_01") {
            activeEvt = n"None";
        }
        if Equals(activeEvt, this.m_lastLookKey) && IsDefined(this.m_inesLookEvt) {
            return;
        }
        this.m_lastLookKey = activeEvt;

        if Equals(activeEvt, n"icarus_a2_s2_ines_open") {
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, dante, false, this.m_inesLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, ines, false, this.m_danteLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s2_dante_spike") || Equals(activeEvt, n"icarus_a2_s2_dante_wake") {
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, player, true, this.m_danteLookEvt);
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, dante, false, this.m_inesLookEvt);
        } else if Equals(activeEvt, n"icarus_a2_s2_ines_wake") {
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, player, true, this.m_inesLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, ines, false, this.m_danteLookEvt);
        } else {
            this.m_inesLookEvt = this.ApplySingleLookAt(ines, player, true, this.m_inesLookEvt);
            this.m_danteLookEvt = this.ApplySingleLookAt(dante, player, true, this.m_danteLookEvt);
        }
    }

    // ---------------------------------------------------------------------------
    // Entrada y salida al Limbo de Alt Cunningham (.bk2 Fullscreen Escena 2.2B)
    // ---------------------------------------------------------------------------

    private final func BeginEnterLimbo() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 30);
        }
        this.m_sys.HideWorldInteractionForRange(220, 239);
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        this.m_sys.ShowAltLimboVideoOverlay(true);

        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_narrator_limbo", n"narrator", n"Narrador", 19.17, 0));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_alt_intro", n"alt", n"Alt Cunningham", 24.10, 0));
        this.m_sys.PlaySpeechSequence(steps, true, 222);
    }

    private final func ReturnFromLimboAndWake() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        this.m_sys.HideAltLimboVideoOverlay(false);
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 35);
        }
        if IsDefined(player) {
            let arrBase: Vector4 = this.GetSubstationArrivalPos();
            if this.m_sys.ComputeDistanceSq(player.GetWorldPosition(), arrBase) > 144.00 {
                let arrZ: Float = this.FindGroundZBounded(arrBase, 0.55, 2.20);
                GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(arrBase.X, arrBase.Y, arrZ + 0.05, 1.00), this.YawEuler(0.00));
            }
            this.EnsureSubstationExteriorSpawned(player);
        }
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_dante_wake", n"dante", n"Dante Morales", 8.19, 13));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_ines_wake", n"ines", n"Inés Navarro", 16.86, 7));
        this.m_sys.PlaySpeechSequence(steps, true, 224);
    }

    // ---------------------------------------------------------------------------
    // Bucle Principal Acto II — Escenas 2.2 y 2.2B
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
        if a1State < 60 || a2State < 20 {
            return 0.80;
        }

        let pPos: Vector4 = player.GetWorldPosition();
        let centerPos: Vector4 = this.GetSubstationCenterPos();
        let distSq: Float = this.m_sys.ComputeDistanceSq(pPos, centerPos);

        // En Limbo de Alt (a2State == 30 -> overlay fullscreen .bk2, sin pines ni TP subterraneo)
        if a2State == 30 {
            if !this.m_sys.IsAltLimboVideoActive() {
                this.m_sys.ShowAltLimboVideoOverlay(false);
            }
            this.m_sys.HideWorldInteractionForRange(220, 239);
            if !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                this.OpenAltLimboDialogHub();
            }
            return 0.22;
        }

        // Marcador GPS / Diario mientras Escena 2.2 exterior esta activa (20 <= a2State < 30)
        if a2State < 30 {
            let objPath: String = "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation";
            let pinPath: String = "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation/mp_a2_border_substation";
            this.m_sys.SyncObjectivePinLoop(
                202,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                objPath,
                pinPath,
                this.m_sys.GetAllJournalPinPaths()
            );
            this.m_sys.UpdateFallbackMappin(
                202,
                objPath,
                this.GetSubstationPinPos(),
                this.m_sys.GetLoc(n"icarus_map_title", "Proyecto Ícaro"),
                this.m_sys.GetLoc(n"icarus_mappin_substation", "Conéctate en la Subestación Fronteriza de 2044")
            );
        }

        if distSq > 10000.00 {
            if EntityID.IsDefined(this.m_rigId) || EntityID.IsDefined(this.m_inesId) {
                this.CleanupEntities();
            }
            this.m_sys.HideWorldInteractionForRange(220, 239);
            return 0.70;
        }

        if distSq <= 5625.00 {
            this.EnsureSubstationExteriorSpawned(player);
        }

        // Narracion automatica al acercarse a la subestacion (<= 55m), una sola vez
        if a2State == 20 && distSq <= 3025.00 && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
            qs.SetFact(n"icarus_a2_state", 25);
            let navSteps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(navSteps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_narrator_01", n"narrator", n"Narrador", 16.36, 0));
            this.m_sys.PlaySpeechSequence(navSteps, true, 220);
            return 0.25;
        }

        // Interaccion nativa [F] en el puente de aislamiento fisico (<= 3.8m)
        let distRigSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetRigPos());
        if a2State < 30 && distRigSq <= 14.44 && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !player.IsInCombat() {
            this.m_sys.ShowWorldInteraction(
                221,
                n"icarus_substation_title",
                "Puente de Aislamiento 2044 — Subestación Fronteriza",
                n"icarus_inter_substation_jack",
                "Conectarse como ancla neuronal con Inés y Dante",
                true
            );
            return 0.16;
        }

        this.m_sys.HideWorldInteractionForRange(220, 239);
        return 0.22;
    }

    public final func HandleInteraction(kind: Int32) -> Bool {
        if kind != 221 {
            return false;
        }
        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_ines_open", n"ines", n"Inés Navarro", 15.86, 6));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_dante_spike", n"dante", n"Dante Morales", 11.88, 12));
        this.m_sys.PlaySpeechSequence(steps, true, 221);
        return true;
    }

    public final func OnPostSpeech(actionId: Int32) -> Void {
        if actionId == 221 {
            this.BeginEnterLimbo();
        } else if actionId == 222 {
            this.OpenAltLimboDialogHub();
        } else if actionId == 223 {
            this.ReturnFromLimboAndWake();
        } else if actionId == 224 {
            this.CompleteScene22AndUnlock23();
        }
    }

    private final func OpenAltLimboDialogHub() -> Void {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let askedWho: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_s2_asked_who") > 0;
        let askedBeyond: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_s2_asked_beyond") > 0;
        let askedWhy: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_s2_asked_why") > 0;

        let choices: array<ListChoiceData>;
        let optionIds: array<Int32>;

        if !askedWho {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s2_ask_who", "Alt Cunningham… ¿Dónde demonios estamos ahora mismo?"), false, false));
            ArrayPush(optionIds, 1);
        }
        if !askedBeyond {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s2_ask_beyond", "¿Qué hay de verdad más allá del Muro… y dónde encajas tú?"), false, false));
            ArrayPush(optionIds, 2);
        }
        if !askedWhy {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s2_ask_why_icarus", "¿Por qué ayudarnos a sacar un firmware de vuelo de 2022?"), false, false));
            ArrayPush(optionIds, 3);
        }
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a2_s2_accept", "Dame el núcleo limpio de Ícaro y sácame de aquí antes de que pasen los 4 segundos."), true, false));
        ArrayPush(optionIds, 4);

        this.m_sys.PushDialogHub(
            n"Act02_AltLimbo",
            this.m_sys.GetLoc(n"icarus_dlg_a2_s2_title", "Alt Cunningham — Umbral del Muro Negro (4,00 s)"),
            choices,
            optionIds,
            0
        );
    }

    public final func HandleDialogOption(optionId: Int32) -> Bool {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let steps: array<ref<IcarusQuestSpeechStep>>;

        if optionId == 1 {
            if IsDefined(qs) { qs.SetFact(n"icarus_a2_s2_asked_who", 1); }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_v_ask_who", n"v", n"V", 10.82, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_alt_ans_who", n"alt", n"Alt Cunningham", 30.86, 2));
            this.m_sys.PlaySpeechSequence(steps, true, 222);
            return true;
        }
        if optionId == 2 {
            if IsDefined(qs) { qs.SetFact(n"icarus_a2_s2_asked_beyond", 1); }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_v_ask_beyond", n"v", n"V", 9.71, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_alt_ans_beyond_1", n"alt", n"Alt Cunningham", 33.60, 3));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_v_ask_ghost_world", n"v", n"V", 3.39, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_alt_ans_beyond_2", n"alt", n"Alt Cunningham", 37.58, 4));
            this.m_sys.PlaySpeechSequence(steps, true, 222);
            return true;
        }
        if optionId == 3 {
            if IsDefined(qs) { qs.SetFact(n"icarus_a2_s2_asked_why", 1); }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_v_ask_why_icarus", n"v", n"V", 8.66, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_alt_ans_why_1", n"alt", n"Alt Cunningham", 29.70, 5));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_v_ask_why_fly", n"v", n"V", 4.37, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_alt_ans_why_2", n"alt", n"Alt Cunningham", 20.56, 6));
            this.m_sys.PlaySpeechSequence(steps, true, 222);
            return true;
        }
        if optionId == 4 {
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_v_accept_limbo", n"v", n"V", 10.68, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a2_s2_alt_ans_accept", n"alt", n"Alt Cunningham", 12.79, 7));
            this.m_sys.PlaySpeechSequence(steps, true, 223);
            return true;
        }
        return false;
    }

    private final func CompleteScene22AndUnlock23() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let alreadyDone: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a2_state") >= 40;
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 40);
        }
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        if !alreadyDone {
            let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 1800);
                }
            }
        }

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            let optNotify: JournalNotifyOption = alreadyDone ? JournalNotifyOption.DoNotNotify : JournalNotifyOption.Notify;
            jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a2_ghost_world", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, optNotify);
            this.m_sys.ActivateObjectiveWithPin(
                203,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop",
                "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop/mp_a2_return_workshop",
                "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop/desc_a2_s3",
                this.m_sys.GetAllJournalPinPaths(),
                !alreadyDone
            );
        }
        if !alreadyDone {
            this.m_sys.ShowRelicBanner(n"icarus_banner_a2_s2_done", "NÚCLEO ÍCARO EXTRAÍDO SIN CORRUPCIÓN — VUELVE AL TALLER DE SALGADO (ESCENA 2.3)");
        }
    }

    // ---------------------------------------------------------------------------
    // Controles CET / Diagnostico
    // ---------------------------------------------------------------------------

    public final func GetStatusText() -> String {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let a1: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a1_state") : 0;
        let a2: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a2_state") : 0;
        if a1 < 60 || a2 < 20 {
            return "2.2 Bloqueada (completa o salta Escena 2.1 primero)";
        }
        if a2 < 30 {
            return "2.2 Listo — Puente de aislamiento en Arroyo Sur";
        }
        if a2 < 35 {
            return "2.2B En Limbo — Habla con Alt Cunningham (00:04,00 s)";
        }
        if a2 < 40 {
            return "2.2 Despertar — Regresando de la frontera";
        }
        return "2.2 Completada — Regresa al taller de Salgado (2.3 próx.)";
    }

    private final func PrepareFactsAndJournalFor22(qs: ref<QuestsSystem>, jm: ref<JournalManager>, targetA2State: Int32) -> Void {
        if IsDefined(qs) {
            if qs.GetFact(n"icarus_p0_state") < 20 {
                qs.SetFact(n"icarus_p0_state", 20);
                qs.SetFact(n"icarus_force_start", 1);
            }
            if qs.GetFact(n"icarus_a1_state") < 60 {
                qs.SetFact(n"icarus_a1_state", 60);
            }
            qs.SetFact(n"icarus_a2_state", targetA2State);
            qs.SetFact(n"icarus_a2_s2_asked_who", 0);
            qs.SetFact(n"icarus_a2_s2_asked_beyond", 0);
            qs.SetFact(n"icarus_a2_s2_asked_why", 0);
        }
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                202,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation",
                "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation/mp_a2_border_substation",
                "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation/desc_a2_s2",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
        }
    }

    public final func DebugTeleportToSubstation() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let curA2: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a2_state") : 0;
        let nextA2: Int32 = (curA2 >= 20 && curA2 < 30) ? curA2 : 20;
        this.PrepareFactsAndJournalFor22(qs, GameInstance.GetJournalManager(game), nextA2);

        let arrBase: Vector4 = this.GetSubstationArrivalPos();
        let arrZ: Float = this.FindGroundZBounded(arrBase, 0.55, 2.20);
        GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(arrBase.X, arrBase.Y, arrZ + 0.05, 1.00), this.YawEuler(0.00));
        this.m_sys.ClearMappin();
        this.EnsureSubstationExteriorSpawned(player);
    }

    public final func DebugTeleportToLimbo() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        let arrBase: Vector4 = this.GetSubstationArrivalPos();
        let arrZ: Float = this.FindGroundZBounded(arrBase, 0.55, 2.20);
        GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(arrBase.X, arrBase.Y, arrZ + 0.05, 1.00), this.YawEuler(0.00));
        this.EnsureSubstationExteriorSpawned(player);
        this.PrepareFactsAndJournalFor22(GameInstance.GetQuestsSystem(game), GameInstance.GetJournalManager(game), 30);
        this.BeginEnterLimbo();
    }

    public final func DebugResetAct2S2() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a2_state", 20);
        }
        this.DebugTeleportToSubstation();
    }
}
