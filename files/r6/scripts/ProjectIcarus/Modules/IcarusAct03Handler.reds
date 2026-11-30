module ProjectIcarus

public class IcarusAct03Handler {
    private let m_sys: wref<IcarusQuestSystem>;

    private let m_towerRigId: EntityID;
    private let m_projectorRigId: EntityID;
    private let m_veraId: EntityID;
    private let m_veraWsId: EntityID;
    private let m_techId: EntityID;
    private let m_techWsId: EntityID;

    private let m_veraWsAttempts: Int32;
    private let m_veraWsLastTry: Float;
    private let m_techWsAttempts: Int32;
    private let m_techWsLastTry: Float;

    private let m_lastSimTime: Float;
    private let m_scopeLockTime: Float;
    private let m_towerOnRoofMode: Bool;
    private let m_watchOnRoofMode: Bool;
    private let m_watchSolidZ: Float;
    private let m_hasWatchSolidZ: Bool;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        this.m_veraWsAttempts = 0;
        this.m_veraWsLastTry = 0.00;
        this.m_techWsAttempts = 0;
        this.m_techWsLastTry = 0.00;
        this.m_lastSimTime = 0.00;
        this.m_scopeLockTime = 0.00;
        this.m_towerOnRoofMode = false;
        this.m_watchOnRoofMode = false;
        this.m_watchSolidZ = 115.50;
        this.m_hasWatchSolidZ = false;
    }

    public final func OnSaveRestored() -> Void {
        this.m_towerRigId = new EntityID();
        this.m_projectorRigId = new EntityID();
        this.m_veraId = new EntityID();
        this.m_veraWsId = new EntityID();
        this.m_techId = new EntityID();
        this.m_techWsId = new EntityID();
        this.m_veraWsAttempts = 0;
        this.m_veraWsLastTry = 0.00;
        this.m_techWsAttempts = 0;
        this.m_techWsLastTry = 0.00;
        this.m_lastSimTime = 0.00;
        this.m_scopeLockTime = 0.00;
        this.m_towerOnRoofMode = false;
        this.m_watchOnRoofMode = false;
        this.m_watchSolidZ = 115.50;
        this.m_hasWatchSolidZ = false;
    }

    private final func GetTowerBasePos() -> Vector4 {
        return new Vector4(357.84, -1220.56, 84.90, 1.00);
    }

    private final func GetWatchVantagePos() -> Vector4 {
        return new Vector4(-1878.60, 390.89, this.m_watchSolidZ, 1.00);
    }

    private final func ResolveWatchSolidZ() -> Float {
        if this.m_hasWatchSolidZ {
            return this.m_watchSolidZ;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let sqs: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(game);
        if IsDefined(sqs) {
            let startPos: Vector4 = new Vector4(-1878.60, 390.89, 121.80, 1.00);
            let endPos: Vector4 = new Vector4(-1878.60, 390.89, 92.00, 1.00);
            let staticHit: TraceResult;
            let terrainHit: TraceResult;
            let hasStatic: Bool = sqs.SyncRaycastByCollisionGroup(startPos, endPos, n"Static", staticHit, true, false) && TraceResult.IsValid(staticHit) && staticHit.position.Z >= 95.00 && staticHit.position.Z <= 120.50;
            let hasTerrain: Bool = sqs.SyncRaycastByCollisionGroup(startPos, endPos, n"Terrain", terrainHit, true, false) && TraceResult.IsValid(terrainHit) && terrainHit.position.Z >= 95.00 && terrainHit.position.Z <= 120.50;
            if hasStatic && hasTerrain {
                this.m_watchSolidZ = MaxF(staticHit.position.Z, terrainHit.position.Z);
                this.m_hasWatchSolidZ = true;
            } else if hasStatic {
                this.m_watchSolidZ = staticHit.position.Z;
                this.m_hasWatchSolidZ = true;
            } else if hasTerrain {
                this.m_watchSolidZ = terrainHit.position.Z;
                this.m_hasWatchSolidZ = true;
            }
        }
        return this.m_watchSolidZ;
    }

    private final func GetProjectorPos() -> Vector4 {
        return new Vector4(-1786.35, 313.29, 91.73, 1.00);
    }

    private final func GetVeraBasePos() -> Vector4 {
        return new Vector4(-1785.30, 312.35, 91.73, 1.00);
    }

    private final func GetTechBasePos() -> Vector4 {
        return new Vector4(-1787.90, 314.60, 91.73, 1.00);
    }

    private final func GetAct4PlatformPinPos() -> Vector4 {
        return new Vector4(-1708.20, -1810.91, 199.10, 1.00);
    }

    private final func YawEuler(yaw: Float) -> EulerAngles {
        let e: EulerAngles;
        e.Yaw = yaw;
        return e;
    }

    private final func SafeRooftopZ(basePos: Vector4) -> Float {
        let z: Float = this.m_sys.FindGroundZUrban(basePos);
        if z < basePos.Z - 2.00 || z > basePos.Z + 0.55 {
            return basePos.Z;
        }
        return z;
    }

    private final func SafeDeleteDynamic(des: ref<DynamicEntitySystem>, tag: CName, id: EntityID) -> Void {
        if EntityID.IsDefined(id) && des.IsManaged(id) {
            des.DeleteEntity(id);
        } else {
            des.DeleteTagged(tag);
        }
    }

    public final func OwnsActorEntity(targetId: EntityID) -> Bool {
        if !EntityID.IsDefined(targetId) {
            return false;
        }
        return Equals(targetId, this.m_veraId) || Equals(targetId, this.m_techId);
    }

    public final func CleanupEntities() -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            this.SafeDeleteDynamic(des, n"IcarusA3Vera", this.m_veraId);
            this.SafeDeleteDynamic(des, n"IcarusA3VeraWS", this.m_veraWsId);
            this.SafeDeleteDynamic(des, n"IcarusA3Tech", this.m_techId);
            this.SafeDeleteDynamic(des, n"IcarusA3TechWS", this.m_techWsId);
        }
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) {
            if EntityID.IsDefined(this.m_towerRigId) && (ses.IsSpawned(this.m_towerRigId) || ses.IsSpawning(this.m_towerRigId)) {
                ses.DespawnEntity(this.m_towerRigId);
            }
            if EntityID.IsDefined(this.m_projectorRigId) && (ses.IsSpawned(this.m_projectorRigId) || ses.IsSpawning(this.m_projectorRigId)) {
                ses.DespawnEntity(this.m_projectorRigId);
            }
        }
        this.m_towerRigId = new EntityID();
        this.m_projectorRigId = new EntityID();
        this.m_veraId = new EntityID();
        this.m_veraWsId = new EntityID();
        this.m_techId = new EntityID();
        this.m_techWsId = new EntityID();
        this.m_veraWsAttempts = 0;
        this.m_veraWsLastTry = 0.00;
        this.m_techWsAttempts = 0;
        this.m_techWsLastTry = 0.00;
        this.m_scopeLockTime = 0.00;
        this.m_towerOnRoofMode = false;
        this.m_watchOnRoofMode = false;
        this.m_watchSolidZ = 115.50;
        this.m_hasWatchSolidZ = false;
        this.m_sys.HideWorldInteractionForRange(300, 319);
    }

    private final func CleanupWatchEntities() -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            this.SafeDeleteDynamic(des, n"IcarusA3Vera", this.m_veraId);
            this.SafeDeleteDynamic(des, n"IcarusA3VeraWS", this.m_veraWsId);
            this.SafeDeleteDynamic(des, n"IcarusA3Tech", this.m_techId);
            this.SafeDeleteDynamic(des, n"IcarusA3TechWS", this.m_techWsId);
        }
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) && EntityID.IsDefined(this.m_projectorRigId) && (ses.IsSpawned(this.m_projectorRigId) || ses.IsSpawning(this.m_projectorRigId)) {
            ses.DespawnEntity(this.m_projectorRigId);
        }
        this.m_projectorRigId = new EntityID();
        this.m_veraId = new EntityID();
        this.m_veraWsId = new EntityID();
        this.m_techId = new EntityID();
        this.m_techWsId = new EntityID();
        this.m_veraWsAttempts = 0;
        this.m_veraWsLastTry = 0.00;
        this.m_techWsAttempts = 0;
        this.m_techWsLastTry = 0.00;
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

    private final func EnsureDynamicNpc(
        tag: CName,
        recordID: TweakDBID,
        pos: Vector4,
        yaw: Float,
        out targetId: EntityID
    ) -> Bool {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return false;
        }
        if EntityID.IsDefined(targetId) && (des.IsSpawned(targetId) || des.IsSpawning(targetId)) {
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
        tag: CName,
        templatePath: ResRef,
        pos: Vector4,
        yaw: Float,
        out wsId: EntityID
    ) -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return;
        }
        if EntityID.IsDefined(wsId) && (des.IsSpawned(wsId) || des.IsSpawning(wsId)) {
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
            gms.AddGodMode(npcId, gameGodModeType.Immortal, n"IcarusAct03");
        }
        npc.IcarusDisableVanillaInteraction();

        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
        if IsDefined(ws) && !ws.IsActorInWorkspot(npc) && EntityID.IsDefined(wsId) && des.IsSpawned(wsId) {
            let anchor: ref<GameObject> = des.GetEntity(wsId) as GameObject;
            if IsDefined(anchor) {
                let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
                if attempts < 24 && (attempts == 0 || (nowSim - lastTryAt) >= 1.25) {
                    if this.m_sys.ComputeDistanceSq(npc.GetWorldPosition(), anchor.GetWorldPosition()) <= 64.00 {
                        ws.PlayNpcInWorkspot(npc, anchor, anchor, n"workspot", n"None", 0.00);
                    }
                    outNewAttempt = true;
                }
            }
        }
        return npc;
    }

    private final func EnsureTowerSpawned() -> Void {
        let basePos: Vector4 = this.GetTowerBasePos();
        let z: Float = this.SafeRooftopZ(basePos);
        let pos: Vector4 = new Vector4(basePos.X, basePos.Y, z, 1.00);
        this.EnsureStaticTemplateSpawned(n"IcarusA3TowerRig", r"project_icarus\\entities\\icarus_telemetry_tower_rig.ent", pos, 8.40, this.m_towerRigId);
    }

    private final func EnsureWatchSceneSpawned() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let projBase: Vector4 = this.GetProjectorPos();
        let projPos: Vector4 = new Vector4(projBase.X, projBase.Y, this.SafeRooftopZ(projBase), 1.00);
        this.EnsureStaticTemplateSpawned(n"IcarusA3ProjectorRig", r"project_icarus\\entities\\icarus_vera_projector_rig.ent", projPos, 49.90, this.m_projectorRigId);

        let veraBase: Vector4 = this.GetVeraBasePos();
        let veraPos: Vector4 = new Vector4(veraBase.X, veraBase.Y, this.SafeRooftopZ(veraBase), 1.00);
        if this.EnsureDynamicNpc(n"IcarusA3Vera", t"Character.Icarus_Vera", veraPos, 49.90, this.m_veraId) {
            this.m_veraWsAttempts = 0;
            this.m_veraWsLastTry = 0.00;
        }
        this.EnsureWorkspotAnchor(n"IcarusA3VeraWS", r"project_icarus\\entities\\icarus_ws_vera.ent", veraPos, 49.90, this.m_veraWsId);

        let techBase: Vector4 = this.GetTechBasePos();
        let techPos: Vector4 = new Vector4(techBase.X, techBase.Y, this.SafeRooftopZ(techBase), 1.00);
        if this.EnsureDynamicNpc(n"IcarusA3Tech", t"Character.Icarus_NetWatch_Tech", techPos, 135.00, this.m_techId) {
            this.m_techWsAttempts = 0;
            this.m_techWsLastTry = 0.00;
        }
        this.EnsureWorkspotAnchor(n"IcarusA3TechWS", r"project_icarus\\entities\\icarus_ws_dante.ent", techPos, 135.00, this.m_techWsId);

        let newTryVera: Bool = false;
        let veraNpc: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_veraId, this.m_veraWsId, this.m_veraWsAttempts, this.m_veraWsLastTry, newTryVera);
        if newTryVera {
            this.m_veraWsAttempts += 1;
            this.m_veraWsLastTry = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        }

        let newTryTech: Bool = false;
        let techNpc: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_techId, this.m_techWsId, this.m_techWsAttempts, this.m_techWsLastTry, newTryTech);
        if newTryTech {
            this.m_techWsAttempts += 1;
            this.m_techWsLastTry = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        }

        if IsDefined(veraNpc) && IsDefined(techNpc) {
            this.m_sys.ApplyNpcLookAtTarget(veraNpc, techNpc, false);
            this.m_sys.ApplyNpcLookAtTarget(techNpc, veraNpc, false);
        }
    }

    private final func IsScopeLockedOnVera(player: ref<PlayerPuppet>) -> Bool {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
        if !IsDefined(flightSys) || !flightSys.IsAerialScopeAiming() {
            return false;
        }
        let playerPos: Vector4 = player.GetWorldPosition();
        let targetPos: Vector4 = new Vector4(-1786.35, 313.29, 93.00, 1.00);
        let distSq: Float = this.m_sys.ComputeDistanceSq(playerPos, targetPos);
        if distSq < 900.00 || distSq > 44100.00 {
            return false;
        }
        let camSys: ref<CameraSystem> = GameInstance.GetCameraSystem(game);
        if !IsDefined(camSys) {
            return false;
        }
        let camFwd: Vector4 = camSys.GetActiveCameraForward();
        let camLen: Float = SqrtF(camFwd.X * camFwd.X + camFwd.Y * camFwd.Y + camFwd.Z * camFwd.Z);
        if camLen < 0.01 {
            return false;
        }
        let dx: Float = targetPos.X - playerPos.X;
        let dy: Float = targetPos.Y - playerPos.Y;
        let dz: Float = targetPos.Z - (playerPos.Z + 1.60);
        let dirLen: Float = SqrtF(dx * dx + dy * dy + dz * dz);
        if dirLen < 0.01 {
            return false;
        }
        let dot: Float = ((camFwd.X * dx) + (camFwd.Y * dy) + (camFwd.Z * dz)) / (camLen * dirLen);
        return dot >= 0.92;
    }

    private final func TriggerSilentWatchClimax(qs: ref<QuestsSystem>) -> Void {
        this.m_scopeLockTime = 0.00;
        qs.SetFact(n"icarus_a3_state", 30);
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        this.m_sys.ShowRelicBanner(n"icarus_banner_a3_s2_lock", "TELEMETRÍA FIJADA: AGENTE VERA LINDQVIST (NETWATCH)");

        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a3_s2_narrator_watch", n"narrator", n"Narrador", 18.44, 0));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a3_s2_v_beacon", n"v", n"V", 13.78, 0));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a3_s2_ines_platform", n"ines", n"Inés Navarro", 16.58, 0));
        this.m_sys.PlaySpeechSequence(steps, true, 302);
    }

    public final func Tick(player: ref<PlayerPuppet>, ready: Bool) -> Float {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) {
            return 0.50;
        }

        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let dt: Float = (this.m_lastSimTime > 0.00 && nowSim > this.m_lastSimTime) ? MinF(0.50, nowSim - this.m_lastSimTime) : 0.00;
        this.m_lastSimTime = nowSim;

        let a2State: Int32 = qs.GetFact(n"icarus_a2_state");
        let a3State: Int32 = qs.GetFact(n"icarus_a3_state");
        if a2State < 60 && a3State == 0 {
            return 0.80;
        }

        if a3State == 0 {
            if this.m_sys.IsPlayingDialogueSequence() || this.m_sys.IsDialogActive() {
                return 0.35;
            }
            this.m_towerOnRoofMode = false;
            this.m_watchOnRoofMode = false;
            qs.SetFact(n"icarus_a3_state", 10);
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
            let briefSteps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(briefSteps, this.m_sys.MakeSpeechStep(n"icarus_a3_s1_salgado_brief", n"salgado", n"Dr. Tomás Salgado", 18.94, 0));
            this.m_sys.PlaySpeechSequence(briefSteps, true, 0);
            return 0.35;
        }

        let playerPos: Vector4 = player.GetWorldPosition();
        let towerPos: Vector4 = this.GetTowerBasePos();
        let distTowerSq: Float = this.m_sys.ComputeDistanceSq(playerPos, towerPos);

        if a3State == 10 || a3State == 15 {
            if a3State == 10 {
                if !this.m_towerOnRoofMode && distTowerSq <= 484.00 {
                    this.m_towerOnRoofMode = true;
                    this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                } else if this.m_towerOnRoofMode && distTowerSq > 1024.00 {
                    this.m_towerOnRoofMode = false;
                    this.m_sys.ClearMappin();
                }

                if this.m_towerOnRoofMode {
                    this.m_sys.UpdateAlwaysVisibleMappin(
                        301,
                        new Vector4(towerPos.X, towerPos.Y, towerPos.Z + 1.35, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a3", "Proyecto Ícaro: Acto III"),
                        this.m_sys.GetLoc(n"icarus_mappin_a3_tower", "Torre de telemetría 2022 (solo vuelo)")
                    );
                } else {
                    this.m_sys.SyncObjectivePinLoop(
                        301,
                        "quests/side_quest/project_icarus_quest",
                        "quests/side_quest/project_icarus_quest/phase_03",
                        "quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower",
                        "quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower/mp_a3_telemetry_tower",
                        this.m_sys.GetAllJournalPinPaths()
                    );
                    this.m_sys.UpdateFallbackMappin(
                        301,
                        "quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower",
                        new Vector4(towerPos.X, towerPos.Y, towerPos.Z + 1.30, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a3", "Proyecto Ícaro: Acto III"),
                        this.m_sys.GetLoc(n"icarus_mappin_a3_tower", "Torre de telemetría 2022 (solo vuelo)")
                    );
                }
            } else {
                this.m_towerOnRoofMode = false;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                this.m_sys.ClearMappin();
            }

            if distTowerSq <= 67600.00 {
                this.EnsureTowerSpawned();
            } else {
                let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
                if IsDefined(ses) && EntityID.IsDefined(this.m_towerRigId) && (ses.IsSpawned(this.m_towerRigId) || ses.IsSpawning(this.m_towerRigId)) {
                    ses.DespawnEntity(this.m_towerRigId);
                    this.m_towerRigId = new EntityID();
                }
            }

            if a3State == 10 && ready && distTowerSq <= 25.00 && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                this.m_sys.ShowWorldInteraction(
                    301,
                    n"icarus_mappin_a3_tower",
                    "Repetidor orbital Ícaro (2022)",
                    n"icarus_inter_a3_tower",
                    "Sincronizar caja negra y calibrar Valkyrie-9",
                    false
                );
                return 0.12;
            }
            this.m_sys.HideWorldInteractionForRange(300, 319);
            return distTowerSq <= 3600.00 ? 0.25 : 0.45;
        }

        if distTowerSq > 78400.00 && EntityID.IsDefined(this.m_towerRigId) {
            let sesFar: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
            if IsDefined(sesFar) && (sesFar.IsSpawned(this.m_towerRigId) || sesFar.IsSpawning(this.m_towerRigId)) {
                sesFar.DespawnEntity(this.m_towerRigId);
            }
            this.m_towerRigId = new EntityID();
        }
        this.m_sys.HideWorldInteractionForRange(300, 319);

        let watchPos: Vector4 = this.GetWatchVantagePos();
        let projPos: Vector4 = this.GetProjectorPos();
        let distProjSq: Float = this.m_sys.ComputeDistanceSq(playerPos, projPos);

        if a3State >= 20 && a3State < 40 {
            let distWatchSq: Float = this.m_sys.ComputeDistanceSq(playerPos, watchPos);
            if distWatchSq <= 40000.00 && !this.m_hasWatchSolidZ {
                this.ResolveWatchSolidZ();
                watchPos = this.GetWatchVantagePos();
                distWatchSq = this.m_sys.ComputeDistanceSq(playerPos, watchPos);
            }
            if a3State == 20 {
                if !this.m_watchOnRoofMode && ((this.m_hasWatchSolidZ && distWatchSq <= 14400.00) || distWatchSq <= 484.00) {
                    this.m_watchOnRoofMode = true;
                    this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                } else if this.m_watchOnRoofMode && distWatchSq > 21025.00 {
                    this.m_watchOnRoofMode = false;
                    this.m_sys.ClearMappin();
                }

                if this.m_watchOnRoofMode {
                    this.m_sys.UpdateAlwaysVisibleMappin(
                        302,
                        new Vector4(watchPos.X, watchPos.Y, watchPos.Z + 1.10, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a3", "Proyecto Ícaro: Acto III"),
                        this.m_sys.GetLoc(n"icarus_mappin_a3_watch", "Mirador de vigilancia aérea")
                    );
                } else {
                    this.m_sys.SyncObjectivePinLoop(
                        302,
                        "quests/side_quest/project_icarus_quest",
                        "quests/side_quest/project_icarus_quest/phase_03",
                        "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch",
                        "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch/mp_a3_silent_watch",
                        this.m_sys.GetAllJournalPinPaths()
                    );
                    this.m_sys.UpdateFallbackMappin(
                        302,
                        "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch",
                        new Vector4(watchPos.X, watchPos.Y, watchPos.Z + 1.00, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a3", "Proyecto Ícaro: Acto III"),
                        this.m_sys.GetLoc(n"icarus_mappin_a3_watch", "Mirador de vigilancia aérea")
                    );
                }
            } else if a3State == 25 {
                if !this.m_watchOnRoofMode || this.m_sys.HasActiveJournalQuestMappin("quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch") {
                    this.m_watchOnRoofMode = true;
                    this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                }
                this.m_sys.UpdateAlwaysVisibleMappin(
                    303,
                    new Vector4(projPos.X, projPos.Y, projPos.Z + 2.20, 1.00),
                    this.m_sys.GetLoc(n"icarus_map_title_a3", "Proyecto Ícaro: Acto III"),
                    "Objetivo de vigilancia: Agente Vera Lindqvist"
                );
            } else {
                this.m_watchOnRoofMode = false;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                this.m_sys.ClearMappin();
            }

            if distProjSq <= 78400.00 {
                this.EnsureWatchSceneSpawned();
            } else {
                this.CleanupWatchEntities();
            }

            if a3State == 20 && ready && distWatchSq <= 1600.00 && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                qs.SetFact(n"icarus_a3_state", 25);
                this.m_scopeLockTime = 0.00;
                this.m_watchOnRoofMode = true;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                this.m_sys.ShowRelicBanner(n"icarus_banner_a3_s2_intro", "INÉS: SEÑAL DEL MURO NEGRO DETECTADA EN LA AZOTEA OPUESTA");
                let introSteps: array<ref<IcarusQuestSpeechStep>>;
                ArrayPush(introSteps, this.m_sys.MakeSpeechStep(n"icarus_a3_s2_ines_intercept", n"ines", n"Inés Navarro", 15.04, 0));
                this.m_sys.PlaySpeechSequence(introSteps, true, 0);
                return 0.25;
            }

            if a3State == 25 && ready && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                if distProjSq < 1225.00 {
                    this.TriggerSilentWatchClimax(qs);
                    return 0.25;
                }
                if this.IsScopeLockedOnVera(player) {
                    this.m_scopeLockTime += dt;
                    if this.m_scopeLockTime >= 1.10 {
                        this.TriggerSilentWatchClimax(qs);
                        return 0.25;
                    }
                    return 0.12;
                }
                this.m_scopeLockTime = MaxF(0.00, this.m_scopeLockTime - dt * 0.50);
                return 0.15;
            }
            return 0.25;
        }

        if a3State >= 40 {
            if distProjSq > 102400.00 {
                this.CleanupWatchEntities();
            } else if distProjSq <= 78400.00 && qs.GetFact(n"icarus_a4_state") == 0 {
                this.EnsureWatchSceneSpawned();
            }
            if qs.GetFact(n"icarus_a4_state") == 0 {
                let platPos: Vector4 = this.GetAct4PlatformPinPos();
                this.m_sys.SyncObjectivePinLoop(
                    401,
                    "quests/side_quest/project_icarus_quest",
                    "quests/side_quest/project_icarus_quest/phase_04",
                    "quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform",
                    "quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform/mp_a4_cloud_platform",
                    this.m_sys.GetAllJournalPinPaths()
                );
                this.m_sys.UpdateFallbackMappin(
                    401,
                    "quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform",
                    platPos,
                    this.m_sys.GetLoc(n"icarus_map_title_a4", "Proyecto Ícaro: Acto IV"),
                    this.m_sys.GetLoc(n"icarus_mappin_a4_platform", "Azotea del Hotel Marquess (solo vuelo)")
                );
            }
        }

        return 0.65;
    }

    public final func HandleInteraction(kind: Int32) -> Bool {
        if kind != 301 {
            return false;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) || qs.GetFact(n"icarus_a3_state") != 10 {
            return false;
        }
        qs.SetFact(n"icarus_a3_state", 15);
        this.m_sys.HideWorldInteractionForRange(300, 319);
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");

        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a3_s1_v_found", n"v", n"V", 18.92, 0));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a3_s1_salgado_valkyrie", n"salgado", n"Dr. Tomás Salgado", 17.19, 0));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a3_s1_log_2022", n"log2022", n"Caja Negra 2022", 22.08, 0));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a3_s1_dante_date", n"dante", n"Dante Morales", 16.56, 0));
        this.m_sys.PlaySpeechSequence(steps, true, 301);
        return true;
    }

    public final func OnPostSpeech(actionId: Int32) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(qs) {
            return;
        }

        if actionId == 301 {
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 1500);
                }
            }
            let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
            if IsDefined(flightSys) {
                flightSys.GiveAndEquipAerialSniper();
            }
            if IsDefined(jm) {
                jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a3_log_2022", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.Notify);
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
            }
            qs.SetFact(n"icarus_a3_state", 20);
            this.m_towerOnRoofMode = false;
            this.m_watchOnRoofMode = false;
            this.m_sys.ActivateObjectiveWithPin(
                302,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_03",
                "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch",
                "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch/mp_a3_silent_watch",
                "",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
            this.m_sys.ShowRelicBanner(n"icarus_banner_a3_s1_done", "SISTEMA VALKYRIE-9 CALIBRADO (+1500 €$) — MIRA AÉREA ACTIVA");
            return;
        }

        if actionId == 302 {
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 2200);
                }
            }
            qs.SetFact(n"icarus_a3_state", 40);
            this.m_watchOnRoofMode = false;
            if IsDefined(jm) {
                jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a3_vera_dossier", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.Notify);
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
            }
            this.m_sys.ActivateObjectiveWithPin(
                401,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_04",
                "quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform",
                "quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform/mp_a4_cloud_platform",
                "",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
            this.m_sys.ShowRelicBanner(n"icarus_banner_a3_done", "ACTO III COMPLETADO (+2200 €$) — RUMBO AL HOTEL MARQUESS");
        }
    }

    public final func GetStatusText() -> String {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        if !IsDefined(qs) {
            return "Sin QuestsSystem";
        }
        let s: Int32 = qs.GetFact(n"icarus_a3_state");
        if s == 0 {
            return "a3=0 (Esperando fin Acto II 2.3)";
        }
        if s == 10 {
            return "a3=10 (3.1 Torre de telemetría Rancho Coronado)";
        }
        if s == 15 {
            return "a3=15 (3.1 Sincronizando caja negra 2022)";
        }
        if s == 20 {
            return "a3=20 (3.2 Rumbo al mirador de vigilancia)";
        }
        if s == 25 {
            return "a3=25 (3.2 Apuntar con Valkyrie-9/Eagle-4 o volar a azotea Vera)";
        }
        if s == 30 {
            return "a3=30 (3.2 Dialogo tras fijar telemetria de Vera)";
        }
        return "a3=40 (Acto III completado -> Acto IV Hotel Marquess)";
    }

    private final func PrepareFactsForAct3(qs: ref<QuestsSystem>, jm: ref<JournalManager>, targetA3State: Int32) -> Void {
        if IsDefined(qs) {
            qs.SetFact(n"icarus_p0_state", 20);
            qs.SetFact(n"icarus_a1_state", 60);
            qs.SetFact(n"icarus_a2_state", 60);
            qs.SetFact(n"icarus_a3_state", targetA3State);
            qs.SetFact(n"icarus_a4_state", 0);
        }
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest", "gameJournalQuest", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);

            if targetA3State == 10 {
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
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
            } else {
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
                this.m_sys.ActivateObjectiveWithPin(
                    302,
                    "quests/side_quest/project_icarus_quest",
                    "quests/side_quest/project_icarus_quest/phase_03",
                    "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch",
                    "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch/mp_a3_silent_watch",
                    "",
                    this.m_sys.GetAllJournalPinPaths(),
                    true
                );
            }
        }
    }

    public final func DebugTeleportToAct3S1() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
        if IsDefined(flightSys) && IsDefined(player) && !flightSys.IsImplantEquipped(player) {
            flightSys.GiveAndEquipImplant(true);
        }
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();
        this.PrepareFactsForAct3(qs, jm, 10);
        if IsDefined(player) {
            GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(354.50, -1222.50, 84.95, 1.00), this.YawEuler(8.40));
        }
        this.EnsureTowerSpawned();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
    }

    public final func DebugTeleportToAct3S2() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
        if IsDefined(flightSys) && IsDefined(player) {
            if !flightSys.IsImplantEquipped(player) {
                flightSys.GiveAndEquipImplant(true);
            }
            flightSys.GiveAndEquipAerialSniper();
        }
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();
        this.PrepareFactsForAct3(qs, jm, 20);
        if IsDefined(player) {
            let solidZ: Float = this.ResolveWatchSolidZ();
            GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(-1878.60, 390.89, solidZ + 0.10, 1.00), this.YawEuler(-130.10));
            this.ResolveWatchSolidZ();
        }
        this.EnsureWatchSceneSpawned();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
    }

    public final func DebugResetAct3() -> Void {
        this.DebugTeleportToAct3S1();
    }
}
