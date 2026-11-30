// Proyecto Ícaro (Project Icarus) — Acto I Escena 1.3: El Archivo de Contratistas de 2022
// Arquitectura en 2 fases con compañero de combate real e interior real del Juego Base (0 ep1):
//   1) Hangar exterior elegido por el usuario (-302.70, -2586.14, 28.58):
//      - Puerta exterior (#1), Dante agachado en cobertura (#2) esperando inicio de combate/sigilo,
//        5 hostiles (#3 área) y combate activo de Dante (Icarus_DanteCombat + AINoRole + AIMoveToCommand).
//   2) Almacén Industrial real de Northside (-1580.00, 3042.00, 9.00, 134 luces, NavMesh real):
//      - 6 amenazas interiores entre tanques CHOOH2 y cámaras + consola brillante del Archivo de 2022.
//      - Dante avanza sala por sala junto a V y pasa a diálogo limpio JALI 30 FPS al extraer el disco.

module ProjectIcarus

public class IcarusAct01ArchiveHandler {
    private let m_sys: wref<IcarusQuestSystem>;
    private let m_activeSceneSpawn: Int32; // 0=ninguno, 1=exterior, 2=interior almacén
    private let m_enteringArchive: Bool;
    private let m_tpToken: Int32;
    private let m_debriefToken: Int32;
    private let m_debriefMode: Int32;
    private let m_debriefWaitTicks: Int32;
    private let m_briefingActive: Bool;

    private let m_consolePropId: EntityID;

    private let m_extHostilesSpawned: Bool;
    private let m_extHostilesSpawnedAt: Float;
    private let m_extHostileIds: array<EntityID>;
    private let m_extHostileReady: array<Bool>;

    private let m_intHostilesSpawned: Bool;
    private let m_intHostilesSpawnedAt: Float;
    private let m_intHostileIds: array<EntityID>;
    private let m_intHostileReady: array<Bool>;

    private let m_danteCombatId: EntityID;
    private let m_allyCombatStartedAt: Float;
    private let m_allyCombatLastDrawAt: Float;
    private let m_allyLastMoveAt: Float;
    private let m_allyLastFollowAt: Float;
    private let m_allyCombatLatched: Bool;
    private let m_allyDisengagedDone: Bool;
    private let m_allyCoverPoseApplied: Bool;
    private let m_allyPresetApplied: Bool;
    private let m_allyCombatLookAt: ref<LookAtAddEvent>;

    private let m_danteId: EntityID;
    private let m_danteWsId: EntityID;
    private let m_danteWsAttempts: Int32;
    private let m_danteWsLastTryAt: Float;
    private let m_lookAtDanteEvt: ref<LookAtAddEvent>;

    private let m_lastSyncedStage: Int32;
    private let m_narratorPlayedSession: Bool;
    private let m_warehouseSanitized: Bool;
    private let m_lastVanillaSweepAt: Float;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        this.m_activeSceneSpawn = 0;
        this.m_enteringArchive = false;
        this.m_tpToken = 0;
        this.m_debriefToken = 0;
        this.m_debriefMode = 0;
        this.m_debriefWaitTicks = 0;
        this.m_briefingActive = false;
        this.m_extHostilesSpawned = false;
        this.m_extHostilesSpawnedAt = -10.00;
        this.m_intHostilesSpawned = false;
        this.m_intHostilesSpawnedAt = -10.00;
        this.ResetAllyCombatState();
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTryAt = -10.00;
        this.m_lastSyncedStage = -1;
        this.m_narratorPlayedSession = false;
        this.m_warehouseSanitized = false;
        this.m_lastVanillaSweepAt = -10.00;
        this.ResetHostileTracking();
    }

    public final func OnSaveRestored() -> Void {
        this.m_activeSceneSpawn = 0;
        this.m_enteringArchive = false;
        this.m_tpToken += 1;
        this.m_debriefToken += 1;
        this.m_debriefMode = 0;
        this.m_debriefWaitTicks = 0;
        this.m_briefingActive = false;
        this.m_consolePropId = new EntityID();
        this.m_extHostilesSpawned = false;
        this.m_extHostilesSpawnedAt = -10.00;
        this.m_intHostilesSpawned = false;
        this.m_intHostilesSpawnedAt = -10.00;
        this.ResetAllyCombatState();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTryAt = -10.00;
        this.m_lookAtDanteEvt = null;
        this.m_lastSyncedStage = -1;
        this.m_narratorPlayedSession = false;
        this.m_warehouseSanitized = false;
        this.m_lastVanillaSweepAt = -10.00;
        this.ResetHostileTracking();
    }

    private final func ResetAllyCombatState() -> Void {
        this.m_danteCombatId = new EntityID();
        this.m_allyCombatStartedAt = 0.00;
        this.m_allyCombatLastDrawAt = -10.00;
        this.m_allyLastMoveAt = -10.00;
        this.m_allyLastFollowAt = -10.00;
        this.m_allyCombatLatched = false;
        this.m_allyDisengagedDone = false;
        this.m_allyCoverPoseApplied = false;
        this.m_allyPresetApplied = false;
        this.m_allyCombatLookAt = null;
    }

    private final func ResetHostileTracking() -> Void {
        ArrayClear(this.m_extHostileIds);
        ArrayClear(this.m_extHostileReady);
        let i: Int32 = 0;
        while i < 5 {
            ArrayPush(this.m_extHostileIds, new EntityID());
            ArrayPush(this.m_extHostileReady, false);
            i += 1;
        }
        ArrayClear(this.m_intHostileIds);
        ArrayClear(this.m_intHostileReady);
        i = 0;
        while i < 6 {
            ArrayPush(this.m_intHostileIds, new EntityID());
            ArrayPush(this.m_intHostileReady, false);
            i += 1;
        }
    }

    public final func GetDanteEntityID() -> EntityID {
        if EntityID.IsDefined(this.m_danteId) {
            return this.m_danteId;
        }
        return this.m_danteCombatId;
    }

    public final func IsInsideWarehouseSanitizedZone() -> Bool {
        return this.m_activeSceneSpawn == 2 || this.m_warehouseSanitized;
    }

    public final func OwnsEntityId(id: EntityID) -> Bool {
        if !EntityID.IsDefined(id) {
            return false;
        }
        if id == this.m_danteId || id == this.m_danteCombatId || id == this.m_consolePropId || id == this.m_danteWsId {
            return true;
        }
        let i: Int32 = 0;
        while i < ArraySize(this.m_extHostileIds) {
            if this.m_extHostileIds[i] == id {
                return true;
            }
            i += 1;
        }
        i = 0;
        while i < ArraySize(this.m_intHostileIds) {
            if this.m_intHostileIds[i] == id {
                return true;
            }
            i += 1;
        }
        return false;
    }

    // Capa 2 (Saneamiento Reutilizable de Interiores Vanilla): desactivar comunidades y áreas de seguridad sin ocultar NPCs con HideIrreversibly()
    private final func SetWarehouseVanillaSanitized(active: Bool) -> Void {
        if Equals(active, this.m_warehouseSanitized) {
            return;
        }
        let wss: ref<WorldStateSystem> = GameInstance.GetWorldStateSystem();
        if !IsDefined(wss) {
            return;
        }
        let communityRefs: array<NodeRef> = [
            CreateNodeRef("#sts_wat_nid_06_enemies_inside_ground_floor"),
            CreateNodeRef("#sts_wat_nid_06_enemies_outside"),
            CreateNodeRef("#nid_05_com"),
            CreateNodeRef("#nid_05_com_reinforcement")
        ];
        let triggerRefs: array<NodeRef> = [
            CreateNodeRef("#nid_06_security_area_dengerous_001"),
            CreateNodeRef("#nid_06_security_area_restricted_001"),
            CreateNodeRef("#nid_06_tr_start"),
            CreateNodeRef("#nid_05_security_area_dengerous_001"),
            CreateNodeRef("#nid_05_security_area_dengerous_002"),
            CreateNodeRef("#nid_05_security_area_restricted_001"),
            CreateNodeRef("#nid_05_security_area_restricted_002"),
            CreateNodeRef("#nid_05_security_area_restricted_003"),
            CreateNodeRef("#nid_05_tr_start_sts_001")
        ];
        if active {
            for cr in communityRefs {
                wss.DeactivateCommunity(cr);
                wss.DeactivatePopulationSpawner(cr);
            }
            for tr in triggerRefs {
                wss.ToggleNode(tr, false);
            }
            this.m_warehouseSanitized = true;
        } else {
            for cr in communityRefs {
                wss.ResetCommunity(cr);
            }
            for tr in triggerRefs {
                wss.ToggleNode(tr, true);
            }
            this.m_warehouseSanitized = false;
        }
    }

    // Capa 3b: neutralizar de forma segura cualquier NPC vanilla residual ya instanciado en el recinto
    private final func NeutralizeStrayVanillaActorsInWarehouse(player: ref<PlayerPuppet>) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        if (nowSim - this.m_lastVanillaSweepAt) < 1.50 {
            return;
        }
        this.m_lastVanillaSweepAt = nowSim;
        this.m_sys.ClearPlayerSecurityZoneBanner(player);

        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let ts: ref<TargetingSystem> = GameInstance.GetTargetingSystem(game);
        if !IsDefined(ts) || !IsDefined(player) {
            return;
        }
        let danteNpc: ref<NPCPuppet> = (IsDefined(des) && EntityID.IsDefined(this.m_danteCombatId) && des.IsSpawned(this.m_danteCombatId)) ? (des.GetEntity(this.m_danteCombatId) as NPCPuppet) : null;
        let dAtt: ref<AttitudeAgent> = IsDefined(danteNpc) ? danteNpc.GetAttitudeAgent() : null;
        let pAtt: ref<AttitudeAgent> = player.GetAttitudeAgent();

        let searchQuery: TargetSearchQuery = TSQ_ALL();
        searchQuery.testedSet = TargetingSet.Complete;
        searchQuery.maxDistance = 55.00;
        searchQuery.filterObjectByDistance = true;
        searchQuery.includeSecondaryTargets = false;
        searchQuery.ignoreInstigator = true;
        let targetParts: array<TS_TargetPartInfo>;
        ts.GetTargetParts(player, searchQuery, targetParts);

        let whCenter: Vector4 = this.GetWarehouseCenterPos();
        let i: Int32 = 0;
        while i < ArraySize(targetParts) {
            let comp: wref<TargetingComponent> = TS_TargetPartInfo.GetComponent(targetParts[i]);
            if IsDefined(comp) {
                let otherNpc: ref<NPCPuppet> = comp.GetEntity() as NPCPuppet;
                if IsDefined(otherNpc) && otherNpc.IsAttached() && !otherNpc.IsPlayer() && !otherNpc.IsCrowd() {
                    let eid: EntityID = otherNpc.GetEntityID();
                    if !this.OwnsEntityId(eid) && (!IsDefined(des) || !des.IsManaged(eid)) && this.m_sys.ComputeDistanceSq(otherNpc.GetWorldPosition(), whCenter) <= 3600.00 {
                        let ttc: ref<TargetTrackerComponent> = otherNpc.GetTargetTrackerComponent();
                        if IsDefined(ttc) {
                            ttc.ClearThreats();
                        }
                        let oAtt: ref<AttitudeAgent> = otherNpc.GetAttitudeAgent();
                        if IsDefined(oAtt) {
                            if IsDefined(pAtt) {
                                oAtt.SetAttitudeTowards(pAtt, EAIAttitude.AIA_Neutral);
                                pAtt.SetAttitudeTowards(oAtt, EAIAttitude.AIA_Neutral);
                            }
                            if IsDefined(dAtt) {
                                oAtt.SetAttitudeTowards(dAtt, EAIAttitude.AIA_Neutral);
                                dAtt.SetAttitudeTowards(oAtt, EAIAttitude.AIA_Neutral);
                            }
                        }
                        if NPCPuppet.IsInCombat(otherNpc) {
                            NPCPuppet.ChangeHighLevelState(otherNpc, gamedataNPCHighLevelState.Relaxed);
                        }
                    }
                }
            }
            i += 1;
        }
    }

    // Exterior capturado por el usuario (#1 puerta, #2 Dante cobertura, #3 enemigos)
    public final func GetArchiveDoorPos() -> Vector4 {
        return new Vector4(-302.70, -2586.14, 28.58, 1.00);
    }

    public final func GetArchiveDanteCoverPos() -> Vector4 {
        return new Vector4(-300.85, -2619.20, 28.94, 1.00);
    }

    public final func GetArchiveArrivalPos() -> Vector4 {
        return new Vector4(-303.50, -2622.00, 28.95, 1.00);
    }

    public final func GetArchiveExitReturnPos() -> Vector4 {
        return new Vector4(-302.50, -2589.00, 28.60, 1.00);
    }

    // Interior real reutilizado: Almacén Industrial de Northside (0 ep1, NavMesh real)
    public final func GetWarehouseCenterPos() -> Vector4 {
        return new Vector4(-1580.00, 3042.00, 9.00, 1.00);
    }

    public final func GetWarehouseInsideArrivalPos() -> Vector4 {
        return new Vector4(-1589.80, 3031.20, 8.70, 1.00);
    }

    public final func GetWarehouseDanteEntryPos() -> Vector4 {
        return new Vector4(-1587.60, 3030.60, 8.70, 1.00);
    }

    public final func GetWarehouseInsideExitPos() -> Vector4 {
        return new Vector4(-1591.18, 3028.40, 8.60, 1.00);
    }

    public final func GetWarehouseVaultPos() -> Vector4 {
        return new Vector4(-1587.43, 3066.97, 8.24, 1.00);
    }

    public final func GetWarehouseDanteDebriefPos() -> Vector4 {
        return new Vector4(-1585.65, 3065.45, 8.24, 1.00);
    }

    private final func YawEuler(yaw: Float) -> EulerAngles {
        let rot: EulerAngles;
        rot.Yaw = yaw;
        return rot;
    }

    private final func FindGroundZBounded(basePos: Vector4, upOffset: Float, downOffset: Float) -> Float {
        let startPos: Vector4 = new Vector4(basePos.X, basePos.Y, basePos.Z + upOffset, 1.00);
        let endPos: Vector4 = new Vector4(basePos.X, basePos.Y, basePos.Z - downOffset, 1.00);
        let sqs: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(this.m_sys.GetGameInstance());
        if !IsDefined(sqs) {
            return basePos.Z;
        }
        let staticHit: TraceResult;
        let terrainHit: TraceResult;
        let hasStatic: Bool = sqs.SyncRaycastByCollisionGroup(startPos, endPos, n"Static", staticHit, true, false) && TraceResult.IsValid(staticHit);
        let hasTerrain: Bool = sqs.SyncRaycastByCollisionGroup(startPos, endPos, n"Terrain", terrainHit, true, false) && TraceResult.IsValid(terrainHit);
        if hasStatic && hasTerrain {
            return MaxF(staticHit.position.Z, terrainHit.position.Z);
        }
        if hasStatic {
            return staticHit.position.Z;
        }
        if hasTerrain {
            return terrainHit.position.Z;
        }
        return basePos.Z;
    }

    private final func HasWarehouseStaticFloor(pos: Vector4) -> Bool {
        let sqs: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(this.m_sys.GetGameInstance());
        if !IsDefined(sqs) {
            return false;
        }
        let startPos: Vector4 = new Vector4(pos.X, pos.Y, pos.Z + 1.80, 1.00);
        let endPos: Vector4 = new Vector4(pos.X, pos.Y, pos.Z - 2.40, 1.00);
        let hit: TraceResult;
        return sqs.SyncRaycastByCollisionGroup(startPos, endPos, n"Static", hit, true, false) && TraceResult.IsValid(hit);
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

    public final func DespawnInteriorHostilesOnly() -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            des.DeleteTagged(n"IcarusArchiveIntEnemy");
        }
        this.m_intHostilesSpawned = false;
        this.m_intHostilesSpawnedAt = -10.00;
        let i: Int32 = 0;
        while i < ArraySize(this.m_intHostileIds) {
            this.m_intHostileIds[i] = new EntityID();
            this.m_intHostileReady[i] = false;
            i += 1;
        }
    }

    public final func CleanupEntities() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
        if IsDefined(des) {
            this.StopActorWorkspotSafely(des, ws, this.m_danteId);
            this.StopActorWorkspotSafely(des, ws, this.m_danteCombatId);
            des.DeleteTagged(n"IcarusArchiveDante");
            des.DeleteTagged(n"IcarusArchiveDanteWS");
            des.DeleteTagged(n"IcarusArchiveDanteCombat");
            des.DeleteTagged(n"IcarusArchiveEnemy");
            des.DeleteTagged(n"IcarusArchiveIntEnemy");
        }
        this.m_debriefToken += 1;
        this.m_debriefMode = 0;
        this.m_debriefWaitTicks = 0;
        this.m_briefingActive = false;
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) {
            ses.DespawnTagged(n"IcarusArchiveConsole");
        }
        this.m_activeSceneSpawn = 0;
        this.SetWarehouseVanillaSanitized(false);
        this.m_consolePropId = new EntityID();
        this.m_extHostilesSpawned = false;
        this.m_extHostilesSpawnedAt = -10.00;
        this.m_intHostilesSpawned = false;
        this.m_intHostilesSpawnedAt = -10.00;
        this.ResetAllyCombatState();
        this.m_danteId = new EntityID();
        this.m_danteWsId = new EntityID();
        this.m_danteWsAttempts = 0;
        this.m_lookAtDanteEvt = null;
        this.ResetHostileTracking();
    }

    private final func EnsureConsoleSpawned() -> Void {
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if !IsDefined(ses) || !ses.IsReady() {
            return;
        }
        if EntityID.IsDefined(this.m_consolePropId) && (ses.IsSpawned(this.m_consolePropId) || ses.IsSpawning(this.m_consolePropId)) {
            return;
        }
        let existing: EntityID = ses.GetTaggedID(n"IcarusArchiveConsole");
        if EntityID.IsDefined(existing) && (ses.IsSpawned(existing) || ses.IsSpawning(existing)) {
            this.m_consolePropId = existing;
            return;
        }
        let vBase: Vector4 = this.GetWarehouseVaultPos();
        let vPos: Vector4 = new Vector4(vBase.X, vBase.Y, this.FindGroundZBounded(vBase, 1.40, 2.20), 1.00);
        let spec: ref<StaticEntitySpec> = new StaticEntitySpec();
        spec.templatePath = r"project_icarus\\entities\\icarus_archive_console.ent";
        spec.position = vPos;
        spec.orientation = EulerAngles.ToQuat(this.YawEuler(58.30));
        spec.attached = true;
        spec.tags = [n"IcarusProp", n"IcarusArchiveConsole"];
        this.m_consolePropId = ses.SpawnEntity(spec);
    }

    private final func SpawnTaggedUnit(
        des: ref<DynamicEntitySystem>,
        groupTag: CName,
        tag: CName,
        recordId: TweakDBID,
        exactPos: Vector4,
        yaw: Float,
        forceDefaultApp: Bool
    ) -> EntityID {
        let existing: EntityID = des.GetTaggedID(tag);
        if EntityID.IsDefined(existing) && des.IsManaged(existing) {
            return existing;
        }
        let spec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
        spec.recordID = recordId;
        if forceDefaultApp {
            spec.appearanceName = n"default";
        }
        spec.position = exactPos;
        spec.orientation = EulerAngles.ToQuat(this.YawEuler(yaw));
        spec.persistState = false;
        spec.persistSpawn = false;
        spec.alwaysSpawned = true;
        spec.spawnInView = true;
        spec.active = true;
        spec.tags = [groupTag, tag];
        return des.CreateEntity(spec);
    }

    private final func EnsureExteriorHostilesSpawned(des: ref<DynamicEntitySystem>) -> Void {
        if this.m_extHostilesSpawned {
            return;
        }
        let z0: Float = this.FindGroundZBounded(new Vector4(-292.20, -2589.64, 28.71, 1.00), 1.40, 4.00);
        let z1: Float = this.FindGroundZBounded(new Vector4(-296.50, -2587.80, 28.65, 1.00), 1.40, 4.00);
        let z2: Float = this.FindGroundZBounded(new Vector4(-289.20, -2594.20, 28.75, 1.00), 1.40, 4.00);
        let z3: Float = this.FindGroundZBounded(new Vector4(-295.00, -2592.50, 28.70, 1.00), 1.40, 4.00);
        let z4: Float = this.FindGroundZBounded(new Vector4(-299.00, -2588.00, 28.62, 1.00), 1.40, 4.00);
        this.m_extHostileIds[0] = this.SpawnTaggedUnit(des, n"IcarusArchiveEnemy", n"IcarusArchScav0", t"Character.Icarus_Archive_Scav_Rifle", new Vector4(-292.20, -2589.64, z0, 1.00), 150.90, false);
        this.m_extHostileIds[1] = this.SpawnTaggedUnit(des, n"IcarusArchiveEnemy", n"IcarusArchScav1", t"Character.Icarus_Archive_Scav_Smg", new Vector4(-296.50, -2587.80, z1, 1.00), 175.00, false);
        this.m_extHostileIds[2] = this.SpawnTaggedUnit(des, n"IcarusArchiveEnemy", n"IcarusArchScav2", t"Character.Icarus_Archive_Scav_Melee", new Vector4(-289.20, -2594.20, z2, 1.00), 160.00, false);
        this.m_extHostileIds[3] = this.SpawnTaggedUnit(des, n"IcarusArchiveEnemy", n"IcarusArchDrone0", t"Character.Icarus_Archive_Drone_Wyvern", new Vector4(-295.00, -2592.50, z3 + 2.85, 1.00), 170.00, false);
        this.m_extHostileIds[4] = this.SpawnTaggedUnit(des, n"IcarusArchiveEnemy", n"IcarusArchDrone1", t"Character.Icarus_Archive_Drone_Bombus", new Vector4(-299.00, -2588.00, z4 + 3.00, 1.00), 165.00, false);
        this.m_extHostilesSpawned = true;
        this.m_extHostilesSpawnedAt = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
    }

    private final func EnsureInteriorHostilesSpawned(des: ref<DynamicEntitySystem>) -> Void {
        if this.m_intHostilesSpawned {
            return;
        }
        // Capa 4: Coordenadas de patio 100% despejadas (0 nodos sólidos en columna Z=[8.4..14.0], r=2.6 m)
        let z0: Float = this.FindGroundZBounded(new Vector4(-1580.00, 3038.00, 8.60, 1.00), 0.55, 2.00);
        let z1: Float = this.FindGroundZBounded(new Vector4(-1582.00, 3040.00, 8.60, 1.00), 0.55, 2.00);
        let z2: Float = this.FindGroundZBounded(new Vector4(-1588.00, 3044.00, 8.60, 1.00), 0.55, 2.00);
        let z3: Float = this.FindGroundZBounded(new Vector4(-1592.00, 3048.00, 8.50, 1.00), 0.55, 2.00);
        let z4: Float = this.FindGroundZBounded(new Vector4(-1590.00, 3060.00, 8.24, 1.00), 0.55, 2.00);
        let z5: Float = this.FindGroundZBounded(new Vector4(-1584.00, 3062.00, 8.24, 1.00), 0.55, 2.00);
        this.m_intHostileIds[0] = this.SpawnTaggedUnit(des, n"IcarusArchiveIntEnemy", n"IcarusArchIntScav0", t"Character.Icarus_Archive_Scav_Rifle", new Vector4(-1580.00, 3038.00, z0, 1.00), 165.00, false);
        this.m_intHostileIds[1] = this.SpawnTaggedUnit(des, n"IcarusArchiveIntEnemy", n"IcarusArchIntScav1", t"Character.Icarus_Archive_Scav_Melee", new Vector4(-1582.00, 3040.00, z1, 1.00), 140.00, false);
        this.m_intHostileIds[2] = this.SpawnTaggedUnit(des, n"IcarusArchiveIntEnemy", n"IcarusArchIntDrone0", t"Character.Icarus_Archive_Drone_Wyvern", new Vector4(-1588.00, 3044.00, z2 + 2.15, 1.00), 155.00, false);
        this.m_intHostileIds[3] = this.SpawnTaggedUnit(des, n"IcarusArchiveIntEnemy", n"IcarusArchIntScav2", t"Character.Icarus_Archive_Scav_Smg", new Vector4(-1592.00, 3048.00, z3, 1.00), 170.00, false);
        this.m_intHostileIds[4] = this.SpawnTaggedUnit(des, n"IcarusArchiveIntEnemy", n"IcarusArchIntScav3", t"Character.Icarus_Archive_Scav_Rifle", new Vector4(-1590.00, 3060.00, z4, 1.00), 155.00, false);
        this.m_intHostileIds[5] = this.SpawnTaggedUnit(des, n"IcarusArchiveIntEnemy", n"IcarusArchIntDrone1", t"Character.Icarus_Archive_Drone_Bombus", new Vector4(-1584.00, 3062.00, z5 + 2.15, 1.00), 160.00, false);
        this.m_intHostilesSpawned = true;
        this.m_intHostilesSpawnedAt = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
    }

    private final func EnsureDanteCombatSpawned(des: ref<DynamicEntitySystem>, pos: Vector4, yaw: Float) -> Void {
        let existing: EntityID = des.GetTaggedID(n"IcarusArchiveDanteCombat");
        if EntityID.IsDefined(existing) && des.IsManaged(existing) {
            this.m_danteCombatId = existing;
            return;
        }
        this.m_danteCombatId = this.SpawnTaggedUnit(
            des,
            n"IcarusNPC",
            n"IcarusArchiveDanteCombat",
            t"Character.Icarus_DanteCombat",
            pos,
            yaw,
            true
        );
    }

    private final func RefreshReadinessArray(ids: script_ref<array<EntityID>>, ready: script_ref<array<Bool>>) -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) {
            return;
        }
        let i: Int32 = 0;
        while i < ArraySize(Deref(ids)) {
            let id: EntityID = Deref(ids)[i];
            if !Deref(ready)[i] && EntityID.IsDefined(id) && des.IsSpawned(id) {
                let puppet: ref<ScriptedPuppet> = des.GetEntity(id) as ScriptedPuppet;
                if IsDefined(puppet) && ScriptedPuppet.IsActive(puppet) {
                    Deref(ready)[i] = true;
                }
            }
            i += 1;
        }
    }

    private final func IsNpcNeutralized(npcId: EntityID, wasReady: Bool) -> Bool {
        if !wasReady {
            return false;
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !EntityID.IsDefined(npcId) || !des.IsSpawned(npcId) {
            return true;
        }
        let puppet: ref<ScriptedPuppet> = des.GetEntity(npcId) as ScriptedPuppet;
        if !IsDefined(puppet) || puppet.IsDead() || !ScriptedPuppet.IsActive(puppet) {
            return true;
        }
        if ScriptedPuppet.IsDefeated(puppet) || ScriptedPuppet.IsUnconscious(puppet) {
            return true;
        }
        if this.m_activeSceneSpawn == 2 {
            let npcPos: Vector4 = puppet.GetWorldPosition();
            if npcPos.Z < 5.50 || npcPos.Z > 17.50 || this.m_sys.ComputeDistanceSq(npcPos, this.GetWarehouseCenterPos()) > 2704.00 {
                des.DeleteEntity(npcId);
                return true;
            }
        }
        let ss: ref<StatPoolsSystem> = GameInstance.GetStatPoolsSystem(this.m_sys.GetGameInstance());
        if IsDefined(ss) {
            let hpPct: Float = ss.GetStatPoolValue(Cast<StatsObjectID>(npcId), gamedataStatPoolType.Health, false);
            if hpPct <= 1.50 {
                return true;
            }
        }
        return false;
    }

    private final func AreHostilesCleared(spawned: Bool, spawnedAt: Float, ids: script_ref<array<EntityID>>, ready: script_ref<array<Bool>>) -> Bool {
        if !spawned {
            return false;
        }
        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
        if (nowSim - spawnedAt) < 1.50 {
            return false;
        }
        let i: Int32 = 0;
        while i < ArraySize(Deref(ids)) {
            if Deref(ready)[i] {
                if !this.IsNpcNeutralized(Deref(ids)[i], true) {
                    return false;
                }
            } else if (nowSim - spawnedAt) < 6.00 {
                return false;
            }
            i += 1;
        }
        return true;
    }

    private final func HasCombatBrokenOut(player: ref<PlayerPuppet>, ids: script_ref<array<EntityID>>, ready: script_ref<array<Bool>>) -> Bool {
        if IsDefined(player) && player.IsInCombat() {
            return true;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let ss: ref<StatPoolsSystem> = GameInstance.GetStatPoolsSystem(game);
        if !IsDefined(des) {
            return false;
        }
        if EntityID.IsDefined(this.m_danteCombatId) && des.IsSpawned(this.m_danteCombatId) {
            let danteNpc: ref<NPCPuppet> = des.GetEntity(this.m_danteCombatId) as NPCPuppet;
            if IsDefined(danteNpc) && NPCPuppet.IsInCombat(danteNpc) {
                return true;
            }
        }
        let i: Int32 = 0;
        while i < ArraySize(Deref(ids)) {
            let id: EntityID = Deref(ids)[i];
            if Deref(ready)[i] && EntityID.IsDefined(id) && des.IsSpawned(id) {
                let puppet: ref<NPCPuppet> = des.GetEntity(id) as NPCPuppet;
                if !IsDefined(puppet) || puppet.IsDead() || ScriptedPuppet.IsDefeated(puppet) {
                    return true;
                }
                if NPCPuppet.IsInCombat(puppet) {
                    return true;
                }
                if IsDefined(ss) && ss.GetStatPoolValue(Cast<StatsObjectID>(id), gamedataStatPoolType.Health, true) < 96.00 {
                    return true;
                }
            }
            i += 1;
        }
        return false;
    }

    // ---------------------------------------------------------------------------
    // Sistema Reutilizable de Compañero de Combate (basado en CP77-EP-053 + AIMoveTo)
    // ---------------------------------------------------------------------------

    private final func UnequipDanteWeaponsCleanly(npc: ref<NPCPuppet>) -> Void {
        if !IsDefined(npc) || npc.IsDead() {
            return;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let aiComp: ref<AIHumanComponent> = npc.GetAIControllerComponent();
        if IsDefined(aiComp) {
            let holsterCmd: ref<AISwitchToPrimaryWeaponCommand> = new AISwitchToPrimaryWeaponCommand();
            holsterCmd.unEquip = true;
            aiComp.SendCommand(holsterCmd);
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
        if IsDefined(ts) {
            if !ts.IsSlotEmpty(npc, t"AttachmentSlots.WeaponRight") {
                ts.RemoveItemFromSlot(npc, t"AttachmentSlots.WeaponRight", true, false, false);
            }
            if !ts.IsSlotEmpty(npc, t"AttachmentSlots.WeaponLeft") {
                ts.RemoveItemFromSlot(npc, t"AttachmentSlots.WeaponLeft", true, false, false);
            }
        }
    }

    private final func ComputeFaceTargetYaw(fromPos: Vector4, toPos: Vector4) -> Float {
        let dx: Float = toPos.X - fromPos.X;
        let dy: Float = toPos.Y - fromPos.Y;
        if (dx * dx + dy * dy) < 0.0001 {
            return 0.00;
        }
        let rot: EulerAngles = Vector4.ToRotation(new Vector4(dx, dy, 0.00, 0.00));
        return rot.Yaw;
    }

    private final func SpawnDynamicWorkspotAt(des: ref<DynamicEntitySystem>, pos: Vector4, yaw: Float) -> Void {
        if !IsDefined(des) {
            return;
        }
        let existingWs: EntityID = des.GetTaggedID(n"IcarusArchiveDanteWS");
        if EntityID.IsDefined(existingWs) {
            des.DeleteTagged(n"IcarusArchiveDanteWS");
        }
        let wsSpec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
        wsSpec.templatePath = r"project_icarus\\entities\\icarus_ws_dante.ent";
        wsSpec.position = pos;
        wsSpec.orientation = EulerAngles.ToQuat(this.YawEuler(yaw));
        wsSpec.persistState = false;
        wsSpec.persistSpawn = false;
        wsSpec.alwaysSpawned = true;
        wsSpec.spawnInView = true;
        wsSpec.active = true;
        wsSpec.tags = [n"IcarusWorkspot", n"IcarusArchiveDanteWS"];
        this.m_danteWsId = des.CreateEntity(wsSpec);
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTryAt = -10.00;
    }

    private final func MaintainDanteStealthCover(danteId: EntityID, player: ref<PlayerPuppet>, ids: script_ref<array<EntityID>>) -> Void {
        if !EntityID.IsDefined(danteId) || !IsDefined(player) {
            return;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsSpawned(danteId) {
            return;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(danteId) as NPCPuppet;
        if !IsDefined(npc) || npc.IsDead() {
            return;
        }
        let gms: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
        if IsDefined(gms) {
            gms.AddGodMode(danteId, gameGodModeType.Immortal, n"IcarusDanteAlly");
        }
        npc.IcarusDisableVanillaInteraction();

        let dAtt: ref<AttitudeAgent> = npc.GetAttitudeAgent();
        let pAtt: ref<AttitudeAgent> = player.GetAttitudeAgent();
        if IsDefined(dAtt) && IsDefined(pAtt) {
            if NotEquals(dAtt.GetAttitudeGroup(), pAtt.GetAttitudeGroup()) {
                dAtt.SetAttitudeGroup(pAtt.GetAttitudeGroup());
            }
            dAtt.SetAttitudeTowards(pAtt, EAIAttitude.AIA_Friendly);
            pAtt.SetAttitudeTowards(dAtt, EAIAttitude.AIA_Friendly);
        }
        let i: Int32 = 0;
        while i < ArraySize(Deref(ids)) {
            let eid: EntityID = Deref(ids)[i];
            if EntityID.IsDefined(eid) && des.IsSpawned(eid) {
                let enemy: ref<NPCPuppet> = des.GetEntity(eid) as NPCPuppet;
                if IsDefined(enemy) && IsDefined(enemy.GetAttitudeAgent()) && IsDefined(dAtt) {
                    dAtt.SetAttitudeTowards(enemy.GetAttitudeAgent(), EAIAttitude.AIA_Neutral);
                    enemy.GetAttitudeAgent().SetAttitudeTowards(dAtt, EAIAttitude.AIA_Neutral);
                }
            }
            i += 1;
        }
        if !NPCPuppet.IsInCombat(npc) {
            let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
            let a1State: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a1_state") : 40;
            let distPlayerSq: Float = this.m_sys.ComputeDistanceSq(npc.GetWorldPosition(), player.GetWorldPosition());
            if IsDefined(ScriptedPuppet.GetWeaponRight(npc)) {
                this.UnequipDanteWeaponsCleanly(npc);
            }
            if this.m_activeSceneSpawn == 2 || a1State >= 45 {
                if !this.m_allyCoverPoseApplied {
                    NPCPuppet.ChangeHighLevelState(npc, gamedataNPCHighLevelState.Relaxed);
                    NPCPuppet.ChangeStanceState(npc, gamedataNPCStanceState.Stand);
                    this.m_allyCoverPoseApplied = true;
                }
                if distPlayerSq > 20.25 {
                    this.SendAllyFollowPlayerCommand(npc, player, moveMovementType.Run);
                }
            } else {
                if !this.m_allyCoverPoseApplied {
                    NPCPuppet.ChangeHighLevelState(npc, gamedataNPCHighLevelState.Relaxed);
                    NPCPuppet.ChangeStanceState(npc, gamedataNPCStanceState.Crouch);
                    this.m_allyCoverPoseApplied = true;
                }
                if distPlayerSq <= 196.00 && !IsDefined(this.m_allyCombatLookAt) {
                    this.m_allyCombatLookAt = this.m_sys.ApplyNpcLookAtTarget(npc, player, true);
                } else if distPlayerSq > 225.00 && IsDefined(this.m_allyCombatLookAt) {
                    LookAtRemoveEvent.QueueRemoveLookatEvent(npc, this.m_allyCombatLookAt);
                    this.m_allyCombatLookAt = null;
                }
            }
        }
    }

    private final func SendAllyFollowPlayerCommand(npc: ref<NPCPuppet>, player: ref<PlayerPuppet>, moveType: moveMovementType) -> Void {
        if !IsDefined(npc) || !IsDefined(player) || npc.IsDead() {
            return;
        }
        let aiComp: ref<AIHumanComponent> = npc.GetAIControllerComponent();
        if !IsDefined(aiComp) || aiComp.IsCommandExecuting(n"AIFollowTargetCommand", true) {
            return;
        }
        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
        if (nowSim - this.m_allyLastFollowAt) < 2.00 {
            return;
        }
        this.m_allyLastFollowAt = nowSim;
        let followCmd: ref<AIFollowTargetCommand> = new AIFollowTargetCommand();
        followCmd.target = player;
        followCmd.desiredDistance = 3.20;
        followCmd.tolerance = 1.50;
        followCmd.stopWhenDestinationReached = false;
        followCmd.movementType = moveType;
        followCmd.lookAtTarget = player;
        followCmd.matchSpeed = true;
        followCmd.teleport = false;
        aiComp.SendCommand(followCmd);
    }

    private final func SendAllyMoveCommand(npc: ref<NPCPuppet>, targetPos: Vector4, movementType: moveMovementType, distTol: Float) -> Void {
        let aiComp: ref<AIHumanComponent> = npc.GetAIControllerComponent();
        if !IsDefined(aiComp) {
            return;
        }
        let wp: WorldPosition;
        WorldPosition.SetVector4(wp, targetPos);
        let posSpec: AIPositionSpec;
        AIPositionSpec.SetWorldPosition(posSpec, wp);
        let cmd: ref<AIMoveToCommand> = new AIMoveToCommand();
        cmd.movementTarget = posSpec;
        cmd.movementType = movementType;
        cmd.ignoreNavigation = false;
        cmd.useStart = true;
        cmd.useStop = true;
        cmd.desiredDistanceFromTarget = distTol;
        cmd.finishWhenDestinationReached = true;
        aiComp.SendCommand(cmd);
    }

    private final func EngageDanteAsCombatAlly(
        danteId: EntityID,
        player: ref<PlayerPuppet>,
        ids: script_ref<array<EntityID>>,
        ready: script_ref<array<Bool>>
    ) -> Void {
        if !EntityID.IsDefined(danteId) || !IsDefined(player) {
            return;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsSpawned(danteId) {
            return;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(danteId) as NPCPuppet;
        if !IsDefined(npc) || npc.IsDead() {
            return;
        }

        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let isFirstTick: Bool = this.m_allyCombatStartedAt <= 0.00;
        if isFirstTick {
            this.m_allyCombatStartedAt = nowSim;
            this.m_allyCombatLastDrawAt = -10.00;
            this.m_allyLastMoveAt = -10.00;
        }

        AnimationControllerComponent.SetAnimWrapperWeightOnOwnerAndItems(npc, n"Relaxed", 0.00);
        let gms: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
        if IsDefined(gms) {
            gms.AddGodMode(danteId, gameGodModeType.Immortal, n"IcarusDanteAlly");
        }
        npc.IcarusDisableVanillaInteraction();
        if !StatusEffectSystem.ObjectHasStatusEffect(npc, t"BaseStatusEffect.FollowerDamage") {
            StatusEffectHelper.ApplyStatusEffect(npc, t"BaseStatusEffect.FollowerDamage", danteId);
        }

        let aiComp: ref<AIHumanComponent> = npc.GetAIControllerComponent();
        if IsDefined(aiComp) {
            let curRole: ref<AIRole> = aiComp.GetAIRole();
            if IsDefined(curRole) && NotEquals(curRole.GetRoleEnum(), EAIRole.None) {
                AIHumanComponent.SetCurrentRole(npc, new AINoRole());
            }
        }
        if isFirstTick {
            if IsDefined(this.m_allyCombatLookAt) {
                LookAtRemoveEvent.QueueRemoveLookatEvent(npc, this.m_allyCombatLookAt);
                this.m_allyCombatLookAt = null;
            }
            if IsDefined(aiComp) {
                aiComp.CancelOrInterruptCommand(n"AIFollowTargetCommand", true, true);
                aiComp.CancelOrInterruptCommand(n"AIMoveToCommand", true, true);
                aiComp.SetCombatSpaceSizeMultiplier(1.50);
                if !this.m_allyPresetApplied {
                    let presetCmd: ref<AISetCombatPresetCommand> = new AISetCombatPresetCommand();
                    presetCmd.combatPreset = EAICombatPreset.IsAggressive;
                    presetCmd.immediately = true;
                    aiComp.SendCommand(presetCmd);
                    this.m_allyPresetApplied = true;
                }
            }
            SenseComponent.ResetPreset(npc);
        }

        let dAtt: ref<AttitudeAgent> = npc.GetAttitudeAgent();
        let pAtt: ref<AttitudeAgent> = player.GetAttitudeAgent();
        if IsDefined(dAtt) && IsDefined(pAtt) {
            if NotEquals(dAtt.GetAttitudeGroup(), pAtt.GetAttitudeGroup()) {
                dAtt.SetAttitudeGroup(pAtt.GetAttitudeGroup());
            }
            dAtt.SetAttitudeTowards(pAtt, EAIAttitude.AIA_Friendly);
            pAtt.SetAttitudeTowards(dAtt, EAIAttitude.AIA_Friendly);
        }

        let dTtc: ref<TargetTrackerComponent> = npc.GetTargetTrackerComponent();
        let dPos: Vector4 = npc.GetWorldPosition();
        let nearestEnemy: ref<NPCPuppet> = null;
        let nearestEnemyDistSq: Float = 999999.00;

        let i: Int32 = 0;
        while i < ArraySize(Deref(ids)) {
            let eid: EntityID = Deref(ids)[i];
            if EntityID.IsDefined(eid) && des.IsSpawned(eid) {
                let enemy: ref<NPCPuppet> = des.GetEntity(eid) as NPCPuppet;
                if IsDefined(enemy) && !enemy.IsDead() && !ScriptedPuppet.IsDefeated(enemy) && !ScriptedPuppet.IsUnconscious(enemy) {
                    let eDistSq: Float = this.m_sys.ComputeDistanceSq(dPos, enemy.GetWorldPosition());
                    if eDistSq < nearestEnemyDistSq {
                        nearestEnemyDistSq = eDistSq;
                        nearestEnemy = enemy;
                    }
                    let eAtt: ref<AttitudeAgent> = enemy.GetAttitudeAgent();
                    if IsDefined(dAtt) && IsDefined(eAtt) {
                        dAtt.SetAttitudeTowards(eAtt, EAIAttitude.AIA_Hostile);
                        eAtt.SetAttitudeTowards(dAtt, EAIAttitude.AIA_Hostile);
                        dAtt.SetAttitudeTowardsAgentGroup(eAtt, dAtt, EAIAttitude.AIA_Hostile);
                    }
                    TargetTrackingExtension.InjectThreat(npc, enemy);
                    if IsDefined(dTtc) {
                        dTtc.AddThreat(enemy, true, enemy.GetWorldPosition(), 1.00, 35.00, true);
                        dTtc.SetThreatAccuracy(enemy, 1.00);
                        dTtc.SetThreatBeliefAccuracy(enemy, 1.00);
                        dTtc.ActivateThreat(enemy);
                    }
                    let eTtc: ref<TargetTrackerComponent> = enemy.GetTargetTrackerComponent();
                    if IsDefined(eTtc) {
                        eTtc.AddThreat(npc, true, dPos, 0.45, 25.00, false);
                    }
                }
            }
            i += 1;
        }

        if IsDefined(nearestEnemy) {
            if !NPCPuppet.IsInCombat(npc) {
                NPCPuppet.ChangeStanceState(npc, gamedataNPCStanceState.Stand);
                NPCPuppet.ChangeHighLevelState(npc, gamedataNPCHighLevelState.Combat);
                AIActionHelper.TryStartCombatWithTarget(npc, nearestEnemy);
                let reactComp: ref<ReactionManagerComponent> = npc.GetStimReactionComponent();
                if IsDefined(reactComp) {
                    reactComp.TriggerCombat(nearestEnemy);
                }
            }
            let weaponInHand: ref<WeaponObject> = ScriptedPuppet.GetWeaponRight(npc);
            if !IsDefined(weaponInHand) && (isFirstTick || (nowSim - this.m_allyCombatLastDrawAt) >= 2.50) && IsDefined(aiComp) {
                this.m_allyCombatLastDrawAt = nowSim;
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                let shingenId: ItemID = ItemID.FromTDBID(t"Items.Preset_Shingen_Default");
                if IsDefined(ts) && ts.GetItemQuantity(npc, shingenId) == 0 {
                    ts.GiveItem(npc, shingenId, 1);
                }
                let eqCmd: ref<AIEquipCommand> = new AIEquipCommand();
                eqCmd.slotId = t"AttachmentSlots.WeaponRight";
                eqCmd.itemId = t"Items.Preset_Shingen_Default";
                eqCmd.failIfItemNotFound = false;
                aiComp.SendCommand(eqCmd);
            }

            // Avance táctico no bloqueante para mantener a Dante cerca de V (<= 14 m) y del combate (<= 18 m)
            let distPlayerSq: Float = this.m_sys.ComputeDistanceSq(dPos, player.GetWorldPosition());
            if IsDefined(aiComp) && !aiComp.IsCommandExecuting(n"AIMoveToCommand", true) && (nearestEnemyDistSq > 324.00 || distPlayerSq > 196.00) && (nowSim - this.m_allyLastMoveAt) >= 4.50 {
                this.m_allyLastMoveAt = nowSim;
                let ePos: Vector4 = nearestEnemy.GetWorldPosition();
                let pPos: Vector4 = player.GetWorldPosition();
                let toEnemyX: Float = ePos.X - pPos.X;
                let toEnemyY: Float = ePos.Y - pPos.Y;
                let toEnemyLen: Float = SqrtF(toEnemyX * toEnemyX + toEnemyY * toEnemyY);
                let stepScale: Float = toEnemyLen > 0.50 ? (3.00 / toEnemyLen) : 0.00;
                let rawFlank: Vector4 = new Vector4(
                    pPos.X + toEnemyX * stepScale - (toEnemyY * stepScale * 0.65),
                    pPos.Y + toEnemyY * stepScale + (toEnemyX * stepScale * 0.65),
                    pPos.Z,
                    1.00
                );
                let flankZ: Float = this.FindGroundZBounded(rawFlank, 1.40, 3.00);
                let flankPos: Vector4 = new Vector4(rawFlank.X, rawFlank.Y, flankZ, 1.00);
                this.SendAllyMoveCommand(npc, flankPos, moveMovementType.Sprint, 2.50);
            }
        }
    }

    private final func DisengageDanteFromCombatAlly(danteId: EntityID, player: ref<PlayerPuppet>, regroupPos: Vector4) -> Void {
        if this.m_allyDisengagedDone {
            return;
        }
        this.m_allyDisengagedDone = true;
        this.m_allyCombatStartedAt = 0.00;
        this.m_allyCombatLastDrawAt = -10.00;
        this.m_allyPresetApplied = false;
        this.m_allyCoverPoseApplied = false;
        if !EntityID.IsDefined(danteId) || !IsDefined(player) {
            return;
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsSpawned(danteId) {
            return;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(danteId) as NPCPuppet;
        if !IsDefined(npc) || npc.IsDead() {
            return;
        }
        let ttc: ref<TargetTrackerComponent> = npc.GetTargetTrackerComponent();
        if IsDefined(ttc) {
            ttc.ClearThreats();
        }
        let aiComp: ref<AIHumanComponent> = npc.GetAIControllerComponent();
        if IsDefined(aiComp) {
            aiComp.CancelOrInterruptCommand(n"AIMoveToCommand", true, true);
            aiComp.SetCombatSpaceSizeMultiplier(1.00);
        }
        this.UnequipDanteWeaponsCleanly(npc);
        NPCPuppet.ChangeHighLevelState(npc, gamedataNPCHighLevelState.Relaxed);
        NPCPuppet.ChangeStanceState(npc, gamedataNPCStanceState.Stand);
        if this.m_sys.ComputeDistanceSq(npc.GetWorldPosition(), player.GetWorldPosition()) > 16.00 {
            this.SendAllyFollowPlayerCommand(npc, player, moveMovementType.Run);
        } else if this.m_sys.ComputeDistanceSq(npc.GetWorldPosition(), regroupPos) > 16.00 {
            this.SendAllyMoveCommand(npc, regroupPos, moveMovementType.Run, 2.20);
        }
    }

    // ---------------------------------------------------------------------------
    // Dante pacífico para diálogo JALI 30 FPS junto a la consola del Archivo
    // ---------------------------------------------------------------------------

    private final func EnsureDanteWorkspotAnchorSpawned(des: ref<DynamicEntitySystem>, pos: Vector4, yaw: Float) -> Void {
        let existingWs: EntityID = des.GetTaggedID(n"IcarusArchiveDanteWS");
        if EntityID.IsDefined(existingWs) && des.IsManaged(existingWs) {
            this.m_danteWsId = existingWs;
        } else {
            let wsSpec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
            wsSpec.templatePath = r"project_icarus\\entities\\icarus_ws_dante.ent";
            wsSpec.position = pos;
            wsSpec.orientation = EulerAngles.ToQuat(this.YawEuler(yaw));
            wsSpec.persistState = false;
            wsSpec.persistSpawn = false;
            wsSpec.alwaysSpawned = true;
            wsSpec.spawnInView = true;
            wsSpec.active = true;
            wsSpec.tags = [n"IcarusWorkspot", n"IcarusArchiveDanteWS"];
            this.m_danteWsId = des.CreateEntity(wsSpec);
        }
    }

    private final func EnsureDanteDebriefSpawned(des: ref<DynamicEntitySystem>, pos: Vector4, yaw: Float) -> Void {
        let existing: EntityID = des.GetTaggedID(n"IcarusArchiveDante");
        if EntityID.IsDefined(existing) && des.IsManaged(existing) {
            this.m_danteId = existing;
        } else {
            this.m_danteId = this.SpawnTaggedUnit(des, n"IcarusNPC", n"IcarusArchiveDante", t"Character.Icarus_Dante", pos, yaw, true);
            this.m_danteWsAttempts = 0;
        }
        this.EnsureDanteWorkspotAnchorSpawned(des, pos, yaw);
    }

    private final func MaintainDanteDebriefPose(player: ref<PlayerPuppet>, distSq: Float) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let activeDanteId: EntityID = this.GetDanteEntityID();
        if !IsDefined(des) || !EntityID.IsDefined(activeDanteId) || !des.IsSpawned(activeDanteId) {
            return;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(activeDanteId) as NPCPuppet;
        if !IsDefined(npc) || npc.IsDead() {
            return;
        }
        let gms: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
        if IsDefined(gms) {
            gms.AddGodMode(activeDanteId, gameGodModeType.Immortal, n"ProjectIcarus");
        }
        npc.IcarusDisableVanillaInteraction();

        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
        if IsDefined(ws) && !ws.IsActorInWorkspot(npc) && EntityID.IsDefined(this.m_danteWsId) && des.IsSpawned(this.m_danteWsId) {
            let anchor: ref<GameObject> = des.GetEntity(this.m_danteWsId) as GameObject;
            if IsDefined(anchor) {
                NPCPuppet.ChangeHighLevelState(npc, gamedataNPCHighLevelState.Relaxed);
                NPCPuppet.ChangeStanceState(npc, gamedataNPCStanceState.Stand);
                let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
                let interval: Float = this.m_danteWsAttempts <= 5 ? 0.50 : 2.50;
                if (nowSim - this.m_danteWsLastTryAt) >= interval {
                    let tier: Int32 = (this.m_danteWsAttempts % 3) + 1;
                    if tier == 1 {
                        ws.PlayInDeviceSimple(anchor, npc, false, n"workspot", n"None", n"None", 0.00, WorkspotSlidingBehaviour.PlayAtResourcePosition);
                    } else if tier == 2 {
                        ws.PlayInDevice(anchor, npc, n"lockedCamera", n"workspot", n"None", n"None", 0.00, WorkspotSlidingBehaviour.PlayAtResourcePosition);
                    } else {
                        ws.PlayNpcInWorkspot(npc, anchor, anchor, n"workspot", n"None", 0.00);
                    }
                    this.m_danteWsAttempts += 1;
                    this.m_danteWsLastTryAt = nowSim;
                }
            }
        }

        if distSq <= 144.00 && !IsDefined(this.m_lookAtDanteEvt) {
            this.m_lookAtDanteEvt = this.m_sys.ApplyNpcLookAtTarget(npc, player, true);
        } else if distSq > 256.00 && IsDefined(this.m_lookAtDanteEvt) {
            LookAtRemoveEvent.QueueRemoveLookatEvent(npc, this.m_lookAtDanteEvt);
            this.m_lookAtDanteEvt = null;
        }
    }

    // ---------------------------------------------------------------------------
    // Spawning de Fases Exterior e Interior + Teletransporte con Streaming Seguro
    // ---------------------------------------------------------------------------

    private final func EnsureExteriorStageSpawned(a1State: Int32) -> Void {
        if this.m_activeSceneSpawn != 0 && this.m_activeSceneSpawn != 1 {
            this.CleanupEntities();
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) && des.IsReady() && a1State < 50 {
            this.EnsureExteriorHostilesSpawned(des);
            let dBase: Vector4 = this.GetArchiveDanteCoverPos();
            let dZ: Float = this.FindGroundZBounded(dBase, 1.40, 4.00);
            this.EnsureDanteCombatSpawned(des, new Vector4(dBase.X, dBase.Y, dZ, 1.00), 6.00);
        }
        this.m_activeSceneSpawn = 1;
    }

    private final func EnsureWarehouseStageSpawned(a1State: Int32) -> Void {
        if this.m_activeSceneSpawn != 0 && this.m_activeSceneSpawn != 2 {
            this.CleanupEntities();
        }
        this.m_activeSceneSpawn = 2;
        this.SetWarehouseVanillaSanitized(true);
        if !this.HasWarehouseStaticFloor(this.GetWarehouseInsideArrivalPos()) {
            return;
        }
        this.EnsureConsoleSpawned();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return;
        }
        let dbBase: Vector4 = this.GetWarehouseDanteDebriefPos();
        let dbZ: Float = this.FindGroundZBounded(dbBase, 1.40, 2.20);
        let dbPos: Vector4 = new Vector4(dbBase.X, dbBase.Y, dbZ, 1.00);
        if a1State < 50 {
            this.EnsureInteriorHostilesSpawned(des);
            let dBase: Vector4 = this.GetWarehouseDanteEntryPos();
            let dZ: Float = this.FindGroundZBounded(dBase, 1.40, 2.20);
            this.EnsureDanteCombatSpawned(des, new Vector4(dBase.X, dBase.Y, dZ, 1.00), -35.00);
        } else {
            if !EntityID.IsDefined(this.m_danteCombatId) || !des.IsSpawned(this.m_danteCombatId) {
                this.EnsureDanteDebriefSpawned(des, dbPos, -125.00);
            }
        }
    }

    private final func BeginEnterArchive() -> Void {
        if this.m_enteringArchive {
            return;
        }
        this.m_enteringArchive = true;
        this.m_tpToken += 1;
        this.m_sys.HideWorldInteraction();
        this.m_sys.StopActiveSpeechAndDialog();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        this.CleanupEntities();
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();
        this.m_activeSceneSpawn = 2;
        this.SetWarehouseVanillaSanitized(true);

        let game: GameInstance = this.m_sys.GetGameInstance();
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
        }
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            GameInstance.GetTeleportationFacility(game).Teleport(player, this.GetWarehouseInsideArrivalPos(), this.YawEuler(-35.00));
        }

        let cb: ref<IcarusArchiveTeleportCallback> = new IcarusArchiveTeleportCallback();
        cb.system = this.m_sys;
        cb.token = this.m_tpToken;
        cb.intoArchive = true;
        cb.attempt = 0;
        GameInstance.GetDelaySystem(game).DelayCallback(cb, 0.15, false);
    }

    public final func ProcessArchiveTeleportTick(token: Int32, intoArchive: Bool, attempt: Int32) -> Void {
        if token != this.m_tpToken || !intoArchive {
            return;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            this.m_enteringArchive = false;
            return;
        }
        let insidePos: Vector4 = this.GetWarehouseInsideArrivalPos();
        let floorReady: Bool = this.HasWarehouseStaticFloor(insidePos);
        if floorReady || attempt >= 20 {
            this.m_enteringArchive = false;
            let safeZ: Float = this.FindGroundZBounded(insidePos, 1.40, 2.20);
            GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(insidePos.X, insidePos.Y, safeZ + 0.05, 1.00), this.YawEuler(-35.00));
            let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
            let a1State: Int32 = IsDefined(qs) ? qs.GetFact(n"icarus_a1_state") : 40;
            this.EnsureWarehouseStageSpawned(a1State);
            return;
        }
        let curPos: Vector4 = player.GetWorldPosition();
        if curPos.Z < 7.20 {
            GameInstance.GetTeleportationFacility(game).Teleport(player, insidePos, this.YawEuler(-35.00));
        }
        let cb: ref<IcarusArchiveTeleportCallback> = new IcarusArchiveTeleportCallback();
        cb.system = this.m_sys;
        cb.token = token;
        cb.intoArchive = true;
        cb.attempt = attempt + 1;
        GameInstance.GetDelaySystem(game).DelayCallback(cb, 0.15, false);
    }

    private final func ExitArchiveToOutskirts() -> Void {
        this.m_enteringArchive = false;
        this.m_tpToken += 1;
        this.m_sys.HideWorldInteraction();
        this.m_sys.StopActiveSpeechAndDialog();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        this.CleanupEntities();
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        let game: GameInstance = this.m_sys.GetGameInstance();
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
        }
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        let retBase: Vector4 = this.GetArchiveExitReturnPos();
        let z: Float = this.FindGroundZBounded(retBase, 1.40, 4.00);
        GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(retBase.X, retBase.Y, z + 0.05, 1.00), this.YawEuler(180.00));
    }

    public final func DebugTeleportToArchive() -> Void {
        this.m_enteringArchive = false;
        this.m_tpToken += 1;
        this.m_debriefToken += 1;
        this.m_debriefMode = 0;
        this.m_debriefWaitTicks = 0;
        this.m_briefingActive = false;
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
            qs.SetFact(n"icarus_a1_state", 40);
            qs.SetFact(n"icarus_a1_s3_narr_01", 0);
        }
        this.m_lastSyncedStage = -1;
        this.m_narratorPlayedSession = false;

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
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
                true
            );
        }
        let tpBase: Vector4 = this.GetArchiveArrivalPos();
        let z: Float = this.FindGroundZBounded(tpBase, 1.40, 4.00);
        GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(tpBase.X, tpBase.Y, z + 0.05, 1.00), this.YawEuler(8.00));
        this.m_sys.ClearMappin();
        this.EnsureExteriorStageSpawned(40);
    }

    public final func DebugResetScene3() -> Void {
        this.m_enteringArchive = false;
        this.m_tpToken += 1;
        this.m_debriefToken += 1;
        this.m_debriefMode = 0;
        this.m_debriefWaitTicks = 0;
        this.m_briefingActive = false;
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
            qs.SetFact(n"icarus_a1_state", 40);
            qs.SetFact(n"icarus_a1_s3_narr_01", 0);
        }
        this.m_lastSyncedStage = -1;
        this.m_narratorPlayedSession = false;

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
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
                true
            );
        }
    }

    // ---------------------------------------------------------------------------
    // Bucle Interior (Almacén Industrial Real de Northside)
    // ---------------------------------------------------------------------------

    private final func TickWarehouseInterior(player: ref<PlayerPuppet>, pPos: Vector4, a1State: Int32) -> Float {
        this.EnsureWarehouseStageSpawned(a1State);
        this.NeutralizeStrayVanillaActorsInWarehouse(player);

        if a1State < 50 {
            this.RefreshReadinessArray(this.m_intHostileIds, this.m_intHostileReady);
            let intCleared: Bool = this.AreHostilesCleared(this.m_intHostilesSpawned, this.m_intHostilesSpawnedAt, this.m_intHostileIds, this.m_intHostileReady);

            let distVaultSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetWarehouseVaultPos());
            if !intCleared {
                if !this.m_allyCombatLatched && this.HasCombatBrokenOut(player, this.m_intHostileIds, this.m_intHostileReady) {
                    this.m_allyCombatLatched = true;
                    this.m_allyDisengagedDone = false;
                }
                if this.m_allyCombatLatched {
                    this.EngageDanteAsCombatAlly(this.m_danteCombatId, player, this.m_intHostileIds, this.m_intHostileReady);
                } else {
                    this.MaintainDanteStealthCover(this.m_danteCombatId, player, this.m_intHostileIds);
                }
            } else {
                if this.m_allyCombatLatched {
                    this.DisengageDanteFromCombatAlly(this.m_danteCombatId, player, this.GetWarehouseDanteDebriefPos());
                }
                let desInt: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
                if IsDefined(desInt) && EntityID.IsDefined(this.m_danteCombatId) && desInt.IsSpawned(this.m_danteCombatId) {
                    let danteIntNpc: ref<NPCPuppet> = desInt.GetEntity(this.m_danteCombatId) as NPCPuppet;
                    if IsDefined(danteIntNpc) && !danteIntNpc.IsDead() {
                        if distVaultSq <= 121.00 {
                            let debriefBase: Vector4 = this.GetWarehouseDanteDebriefPos();
                            let debriefPos: Vector4 = new Vector4(debriefBase.X, debriefBase.Y, this.FindGroundZBounded(debriefBase, 1.40, 2.20), 1.00);
                            if this.m_sys.ComputeDistanceSq(danteIntNpc.GetWorldPosition(), debriefPos) > 4.00 {
                                let aiDante: ref<AIHumanComponent> = danteIntNpc.GetAIControllerComponent();
                                if IsDefined(aiDante) && !aiDante.IsCommandExecuting(n"AIMoveToCommand", true) {
                                    aiDante.CancelOrInterruptCommand(n"AIFollowTargetCommand", true, true);
                                    this.SendAllyMoveCommand(danteIntNpc, debriefPos, moveMovementType.Run, 0.90);
                                }
                            }
                        } else if this.m_sys.ComputeDistanceSq(danteIntNpc.GetWorldPosition(), pPos) > 30.25 {
                            this.SendAllyFollowPlayerCommand(danteIntNpc, player, moveMovementType.Run);
                        }
                    }
                }
            }

            let jm: ref<JournalManager> = GameInstance.GetJournalManager(this.m_sys.GetGameInstance());
            if IsDefined(jm) {
                let briefEntry: wref<JournalEntry> = jm.GetEntryByString("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective");
                if IsDefined(briefEntry) && Equals(jm.GetEntryState(briefEntry), gameJournalEntryState.Active) {
                    jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
                }
                let extEntry: wref<JournalEntry> = jm.GetEntryByString("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective");
                if IsDefined(extEntry) && Equals(jm.GetEntryState(extEntry), gameJournalEntryState.Active) {
                    jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
                }
            }
            let objPath: String = "quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault";
            let vaultPinPath: String = "quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault/mp_a1_contractor_vault";
            this.m_sys.SyncObjectivePinLoop(
                104,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                objPath,
                vaultPinPath,
                this.m_sys.GetAllJournalPinPaths()
            );
            let vPin: Vector4 = new Vector4(-1587.43, 3066.97, 9.85, 1.00);
            this.m_sys.UpdateFallbackMappin(
                104,
                objPath,
                vPin,
                this.m_sys.GetLoc(n"icarus_quest_title", "Proyecto Ícaro: El Fantasma de 2022"),
                this.m_sys.GetLoc(n"icarus_mappin_archive_vault", "Recuperar disco óptico de 2022 (Consola de la Bóveda)")
            );

            if distVaultSq <= 10.24 && (!player.IsInCombat() || intCleared) && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() {
                this.m_sys.ShowWorldInteraction(
                    111,
                    n"icarus_archive_vault_title",
                    "Bóveda de Registros de 2022",
                    n"icarus_inter_extract_disc",
                    "Extraer disco óptico sellado de 2022",
                    true
                );
                return 0.15;
            }
        } else {
            let exitBase: Vector4 = this.GetWarehouseInsideExitPos();
            let exitPinPos: Vector4 = new Vector4(exitBase.X, exitBase.Y, exitBase.Z + 1.65, 1.00);
            this.m_sys.UpdateAlwaysVisibleMappin(
                112,
                exitPinPos,
                this.m_sys.GetLoc(n"icarus_archive_exit_title", "Puerta de salida del Hangar"),
                this.m_sys.GetLoc(n"icarus_inter_exit_archive", "Salir al exterior del hangar")
            );
            if this.m_debriefMode != 2 && EntityID.IsDefined(this.m_danteWsId) {
                let distDanteSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetWarehouseDanteDebriefPos());
                this.MaintainDanteDebriefPose(player, distDanteSq);
            }
        }

        let distExitSq: Float = this.m_sys.ComputeDistanceSq(pPos, this.GetWarehouseInsideExitPos());
        if distExitSq <= 9.00 && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() {
            this.m_sys.ShowWorldInteraction(
                112,
                n"icarus_archive_exit_title",
                "Puerta de salida del Hangar",
                n"icarus_inter_exit_archive",
                "Salir al exterior del hangar",
                false
            );
            return 0.15;
        }
        this.m_sys.HideWorldInteractionForRange(110, 119);
        return 0.22;
    }

    // ---------------------------------------------------------------------------
    // Bucle Principal (Exterior en Badlands <-> Interior en Northside)
    // ---------------------------------------------------------------------------

    public final func Tick(player: ref<PlayerPuppet>, freeRoamReady: Bool) -> Float {
        if !IsDefined(player) || !freeRoamReady {
            return 0.50;
        }
        if this.m_enteringArchive {
            this.m_sys.HideWorldInteraction();
            return 0.12;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) {
            return 0.50;
        }
        let p0State: Int32 = qs.GetFact(n"icarus_p0_state");
        let a1State: Int32 = qs.GetFact(n"icarus_a1_state");
        if p0State < 20 || a1State < 40 {
            return 0.50;
        }

        let pPos: Vector4 = player.GetWorldPosition();
        if pPos.Z < -120.00 {
            return 0.50;
        }

        // Si el jugador está dentro del Almacén Industrial real de Northside (80 m de margen)
        if this.m_sys.ComputeDistanceSq(pPos, this.GetWarehouseCenterPos()) < 6400.00 {
            return this.TickWarehouseInterior(player, pPos, a1State);
        }

        let doorPos: Vector4 = this.GetArchiveDoorPos();
        let distDoorSq: Float = this.m_sys.ComputeDistanceSq(pPos, doorPos);

        if a1State >= 60 {
            if distDoorSq <= 12.96 && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() {
                this.m_sys.ShowWorldInteraction(
                    110,
                    n"icarus_archive_hatch_title",
                    "Acceso al Hangar de 2022",
                    n"icarus_inter_enter_archive",
                    "Forzar acceso al hangar del Archivo de 2022",
                    false
                );
                return 0.15;
            } else if this.m_activeSceneSpawn != 0 && distDoorSq > 7225.00 {
                this.m_sys.HideWorldInteractionForRange(110, 119);
                this.CleanupEntities();
            } else {
                this.m_sys.HideWorldInteractionForRange(110, 119);
            }
            return 0.50;
        }

        let jmExt: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jmExt) {
            let vaultEntry: wref<JournalEntry> = jmExt.GetEntryByString("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective");
            if IsDefined(vaultEntry) && Equals(jmExt.GetEntryState(vaultEntry), gameJournalEntryState.Active) {
                jmExt.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            }
            if a1State < 45 {
                let archEntry: wref<JournalEntry> = jmExt.GetEntryByString("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective");
                if IsDefined(archEntry) && Equals(jmExt.GetEntryState(archEntry), gameJournalEntryState.Active) {
                    jmExt.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
                }
            } else {
                let briefEntryExt: wref<JournalEntry> = jmExt.GetEntryByString("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective");
                if IsDefined(briefEntryExt) && Equals(jmExt.GetEntryState(briefEntryExt), gameJournalEntryState.Active) {
                    jmExt.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
                }
            }
        }
        if a1State < 45 {
            let briefObjPath: String = "quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive";
            let briefPinPath: String = "quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive/mp_a1_dante_briefing";
            this.m_sys.SyncObjectivePinLoop(
                1025,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                briefObjPath,
                briefPinPath,
                this.m_sys.GetAllJournalPinPaths()
            );
            let briefPinPos: Vector4 = new Vector4(-300.85, -2619.20, 30.65, 1.00);
            this.m_sys.UpdateFallbackMappin(
                1025,
                briefObjPath,
                briefPinPos,
                this.m_sys.GetLoc(n"icarus_quest_title", "Proyecto Ícaro: El Fantasma de 2022"),
                this.m_sys.GetLoc(n"icarus_mappin_dante_brief", "Reúnete con Dante Morales (Informe de situación)")
            );
        } else {
            let objPath: String = "quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive";
            let pinPath: String = "quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive/mp_a1_contractor_archive";
            this.m_sys.SyncObjectivePinLoop(
                103,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                objPath,
                pinPath,
                this.m_sys.GetAllJournalPinPaths()
            );
            let pinPos: Vector4 = new Vector4(-302.70, -2586.14, 30.38, 1.00);
            this.m_sys.UpdateFallbackMappin(
                103,
                objPath,
                pinPos,
                this.m_sys.GetLoc(n"icarus_quest_title", "Proyecto Ícaro: El Fantasma de 2022"),
                this.m_sys.GetLoc(n"icarus_mappin_archive", "Infiltrarse en el Archivo de Contratistas de 2022")
            );
        }
        this.m_lastSyncedStage = a1State;

        let danteCoverPos: Vector4 = this.GetArchiveDanteCoverPos();
        let distDanteSq: Float = this.m_sys.ComputeDistanceSq(pPos, danteCoverPos);
        let extCleared: Bool = false;
        if distDoorSq <= 14400.00 {
            this.EnsureExteriorStageSpawned(a1State);
            this.RefreshReadinessArray(this.m_extHostileIds, this.m_extHostileReady);
            extCleared = a1State >= 50 || this.AreHostilesCleared(this.m_extHostilesSpawned, this.m_extHostilesSpawnedAt, this.m_extHostileIds, this.m_extHostileReady);

            let desExtCheck: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
            if IsDefined(desExtCheck) && EntityID.IsDefined(this.m_danteCombatId) && desExtCheck.IsSpawned(this.m_danteCombatId) {
                let danteLiveNpc: ref<NPCPuppet> = desExtCheck.GetEntity(this.m_danteCombatId) as NPCPuppet;
                if IsDefined(danteLiveNpc) {
                    distDanteSq = this.m_sys.ComputeDistanceSq(pPos, danteLiveNpc.GetWorldPosition());
                }
            }

            if this.m_briefingActive {
                if this.HasCombatBrokenOut(player, this.m_extHostileIds, this.m_extHostileReady) {
                    this.m_sys.StopActiveSpeechAndDialog();
                    this.CompleteExteriorBriefingAndStartFollow(false);
                    a1State = 45;
                } else {
                    if IsDefined(desExtCheck) && EntityID.IsDefined(this.m_danteCombatId) && desExtCheck.IsSpawned(this.m_danteCombatId) {
                        let dBriefNpc: ref<NPCPuppet> = desExtCheck.GetEntity(this.m_danteCombatId) as NPCPuppet;
                        if IsDefined(dBriefNpc) && !dBriefNpc.IsDead() {
                            dBriefNpc.IcarusDisableVanillaInteraction();
                            if IsDefined(ScriptedPuppet.GetWeaponRight(dBriefNpc)) {
                                this.UnequipDanteWeaponsCleanly(dBriefNpc);
                            }
                            if !IsDefined(this.m_allyCombatLookAt) {
                                this.m_allyCombatLookAt = this.m_sys.ApplyNpcLookAtTarget(dBriefNpc, player, true);
                            }
                        }
                    }
                    this.m_sys.HideWorldInteraction();
                    return 0.18;
                }
            }

            if !extCleared {
                if !this.m_allyCombatLatched && this.HasCombatBrokenOut(player, this.m_extHostileIds, this.m_extHostileReady) {
                    if a1State < 45 {
                        this.CompleteExteriorBriefingAndStartFollow(false);
                        a1State = 45;
                    }
                    this.m_allyCombatLatched = true;
                    this.m_allyDisengagedDone = false;
                }
                if this.m_allyCombatLatched {
                    this.EngageDanteAsCombatAlly(this.m_danteCombatId, player, this.m_extHostileIds, this.m_extHostileReady);
                } else {
                    this.MaintainDanteStealthCover(this.m_danteCombatId, player, this.m_extHostileIds);
                }
            } else {
                if a1State < 45 {
                    this.CompleteExteriorBriefingAndStartFollow(false);
                    a1State = 45;
                }
                if this.m_allyCombatLatched {
                    this.DisengageDanteFromCombatAlly(this.m_danteCombatId, player, this.GetArchiveExitReturnPos());
                }
                if IsDefined(desExtCheck) && EntityID.IsDefined(this.m_danteCombatId) && desExtCheck.IsSpawned(this.m_danteCombatId) {
                    let danteExtNpc: ref<NPCPuppet> = desExtCheck.GetEntity(this.m_danteCombatId) as NPCPuppet;
                    if IsDefined(danteExtNpc) && !danteExtNpc.IsDead() && this.m_sys.ComputeDistanceSq(danteExtNpc.GetWorldPosition(), pPos) > 30.25 {
                        this.SendAllyFollowPlayerCommand(danteExtNpc, player, moveMovementType.Run);
                    }
                }
            }
        } else if distDoorSq > 19600.00 {
            if this.m_activeSceneSpawn != 0 {
                this.m_sys.HideWorldInteraction();
                this.CleanupEntities();
            }
            return 0.70;
        } else {
            return 0.45;
        }

        if (distDanteSq <= 4225.00 || distDoorSq <= 3025.00) && qs.GetFact(n"icarus_a1_s3_narr_01") == 0 && !this.m_narratorPlayedSession && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() {
            this.m_narratorPlayedSession = true;
            qs.SetFact(n"icarus_a1_s3_narr_01", 1);
            let narrSteps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(narrSteps, this.m_sys.MakeSpeechStep(n"icarus_a1_s3_narrator_01", n"narrator", n"Narrador", 21.47, 0));
            this.m_sys.PlaySpeechSequence(narrSteps, true, 0);
            return 0.25;
        }

        if a1State == 40 && !extCleared && !this.m_allyCombatLatched && distDanteSq <= 20.25 && !player.IsInCombat() && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() {
            this.m_sys.ShowWorldInteraction(
                113,
                n"icarus_npc_dante_name",
                "Dante «Rastro» Morales",
                n"icarus_inter_brief_dante",
                "Hablar con Dante (informe de situación)",
                true
            );
            return 0.15;
        }

        if distDoorSq <= 12.96 && (!player.IsInCombat() || extCleared || a1State >= 50) && !this.m_sys.IsDialogActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() {
            this.m_sys.ShowWorldInteraction(
                110,
                n"icarus_archive_hatch_title",
                "Acceso al Hangar de 2022",
                n"icarus_inter_enter_archive",
                "Forzar acceso al hangar del Archivo de 2022",
                a1State >= 45
            );
            return 0.15;
        } else {
            this.m_sys.HideWorldInteraction();
        }
        return 0.22;
    }

    public final func HandleInteraction(kind: Int32) -> Bool {
        if kind == 110 {
            this.BeginEnterArchive();
            return true;
        }
        if kind == 111 {
            this.BeginArchiveExtraction();
            return true;
        }
        if kind == 112 {
            this.ExitArchiveToOutskirts();
            return true;
        }
        if kind == 113 {
            this.BeginExteriorBriefing();
            return true;
        }
        return false;
    }

    private final func BeginExteriorBriefing() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(des) || !des.IsReady() || !IsDefined(player) {
            return;
        }
        this.m_sys.HideWorldInteraction();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");

        let activeDanteId: EntityID = this.GetDanteEntityID();
        if !EntityID.IsDefined(activeDanteId) || !des.IsSpawned(activeDanteId) {
            this.CompleteExteriorBriefingAndStartFollow(true);
            return;
        }
        let dNpc: ref<NPCPuppet> = des.GetEntity(activeDanteId) as NPCPuppet;
        if !IsDefined(dNpc) || dNpc.IsDead() {
            this.CompleteExteriorBriefingAndStartFollow(true);
            return;
        }

        let ttc: ref<TargetTrackerComponent> = dNpc.GetTargetTrackerComponent();
        if IsDefined(ttc) {
            ttc.ClearThreats();
        }
        let aiComp: ref<AIHumanComponent> = dNpc.GetAIControllerComponent();
        if IsDefined(aiComp) {
            aiComp.CancelOrInterruptCommand(n"AIFollowTargetCommand", true, true);
            aiComp.CancelOrInterruptCommand(n"AIMoveToCommand", true, true);
        }
        this.UnequipDanteWeaponsCleanly(dNpc);
        NPCPuppet.ChangeHighLevelState(dNpc, gamedataNPCHighLevelState.Relaxed);
        NPCPuppet.ChangeStanceState(dNpc, gamedataNPCStanceState.Stand);
        dNpc.IcarusDisableVanillaInteraction();

        // NUNCA montar un compañero de combate en un workspot antes del combate (evita bloqueo de IA de combate):
        // orientarlo directamente hacia V con AIRotateToCommand + LookAtAddEvent; el lip-sync JALI funciona sin workspot.
        if IsDefined(aiComp) {
            let rotCmd: ref<AIRotateToCommand> = new AIRotateToCommand();
            rotCmd.target.entity = player;
            rotCmd.angleTolerance = 6.00;
            rotCmd.angleOffset = 0.00;
            rotCmd.speed = 180.00;
            aiComp.SendCommand(rotCmd);
        }
        if IsDefined(this.m_allyCombatLookAt) {
            LookAtRemoveEvent.QueueRemoveLookatEvent(dNpc, this.m_allyCombatLookAt);
        }
        this.m_allyCombatLookAt = this.m_sys.ApplyNpcLookAtTarget(dNpc, player, true);
        this.m_briefingActive = true;

        this.m_debriefMode = 1;
        this.m_debriefWaitTicks = 0;
        this.m_debriefToken += 1;
        let cb: ref<IcarusArchiveDebriefCallback> = new IcarusArchiveDebriefCallback();
        cb.handler = this;
        cb.token = this.m_debriefToken;
        GameInstance.GetDelaySystem(game).DelayCallback(cb, 0.35, false);
    }

    private final func CompleteExteriorBriefingAndStartFollow(notifyPin: Bool) -> Void {
        this.m_briefingActive = false;
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) && qs.GetFact(n"icarus_a1_state") < 45 {
            qs.SetFact(n"icarus_a1_state", 45);
        }

        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let activeDanteId: EntityID = this.GetDanteEntityID();
        if IsDefined(des) && EntityID.IsDefined(activeDanteId) && des.IsSpawned(activeDanteId) {
            let dNpc: ref<NPCPuppet> = des.GetEntity(activeDanteId) as NPCPuppet;
            if IsDefined(dNpc) && !dNpc.IsDead() {
                if IsDefined(this.m_allyCombatLookAt) {
                    LookAtRemoveEvent.QueueRemoveLookatEvent(dNpc, this.m_allyCombatLookAt);
                    this.m_allyCombatLookAt = null;
                }
                if IsDefined(this.m_lookAtDanteEvt) {
                    LookAtRemoveEvent.QueueRemoveLookatEvent(dNpc, this.m_lookAtDanteEvt);
                    this.m_lookAtDanteEvt = null;
                }
                NPCPuppet.ChangeHighLevelState(dNpc, gamedataNPCHighLevelState.Relaxed);
                NPCPuppet.ChangeStanceState(dNpc, gamedataNPCStanceState.Stand);
                let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
                if IsDefined(player) && !this.m_allyCombatLatched {
                    this.SendAllyFollowPlayerCommand(dNpc, player, moveMovementType.Run);
                }
            }
        }
        this.m_allyCoverPoseApplied = false;

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, notifyPin ? JournalNotifyOption.Notify : JournalNotifyOption.DoNotNotify);
            this.m_sys.ActivateObjectiveWithPin(
                103,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_01",
                "quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive",
                "quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive/mp_a1_contractor_archive",
                "quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive/desc_a1_s3",
                this.m_sys.GetAllJournalPinPaths(),
                notifyPin
            );
        }
    }

    private final func PrepareInteriorDebriefWorkspotAndMount(dNpc: ref<NPCPuppet>, player: ref<PlayerPuppet>, des: ref<DynamicEntitySystem>) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        this.UnequipDanteWeaponsCleanly(dNpc);
        let aiComp: ref<AIHumanComponent> = dNpc.GetAIControllerComponent();
        if IsDefined(aiComp) {
            aiComp.CancelOrInterruptCommand(n"AIFollowTargetCommand", true, true);
            aiComp.CancelOrInterruptCommand(n"AIMoveToCommand", true, true);
            aiComp.SetCombatSpaceSizeMultiplier(1.00);
            let rotCmd: ref<AIRotateToCommand> = new AIRotateToCommand();
            rotCmd.target.entity = player;
            rotCmd.angleTolerance = 6.00;
            rotCmd.angleOffset = 0.00;
            rotCmd.speed = 180.00;
            aiComp.SendCommand(rotCmd);
        }
        NPCPuppet.ChangeHighLevelState(dNpc, gamedataNPCHighLevelState.Relaxed);
        NPCPuppet.ChangeStanceState(dNpc, gamedataNPCStanceState.Stand);

        let dPos: Vector4 = dNpc.GetWorldPosition();
        let pPos: Vector4 = player.GetWorldPosition();
        let faceYaw: Float = this.ComputeFaceTargetYaw(dPos, pPos);
        this.SpawnDynamicWorkspotAt(des, dPos, faceYaw);
        this.MaintainDanteDebriefPose(player, this.m_sys.ComputeDistanceSq(dPos, pPos));

        this.m_debriefMode = 4;
        this.m_debriefToken += 1;
        let dbCb: ref<IcarusArchiveDebriefCallback> = new IcarusArchiveDebriefCallback();
        dbCb.handler = this;
        dbCb.token = this.m_debriefToken;
        GameInstance.GetDelaySystem(game).DelayCallback(dbCb, 0.40, false);
    }

    private final func BeginArchiveExtraction() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) && qs.GetFact(n"icarus_a1_state") < 50 {
            qs.SetFact(n"icarus_a1_state", 50);
        }
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
        this.DespawnInteriorHostilesOnly();

        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        let dbBase: Vector4 = this.GetWarehouseDanteDebriefPos();
        let dbZ: Float = this.FindGroundZBounded(dbBase, 1.40, 2.20);
        let dbPos: Vector4 = new Vector4(dbBase.X, dbBase.Y, dbZ, 1.00);

        if IsDefined(des) && des.IsReady() && IsDefined(player) {
            if EntityID.IsDefined(this.m_danteCombatId) && des.IsSpawned(this.m_danteCombatId) {
                let dNpc: ref<NPCPuppet> = des.GetEntity(this.m_danteCombatId) as NPCPuppet;
                if IsDefined(dNpc) && !dNpc.IsDead() {
                    let ttc: ref<TargetTrackerComponent> = dNpc.GetTargetTrackerComponent();
                    if IsDefined(ttc) {
                        ttc.ClearThreats();
                    }
                    let aiComp: ref<AIHumanComponent> = dNpc.GetAIControllerComponent();
                    if IsDefined(aiComp) {
                        aiComp.CancelOrInterruptCommand(n"AIFollowTargetCommand", true, true);
                        aiComp.CancelOrInterruptCommand(n"AIMoveToCommand", true, true);
                        aiComp.SetCombatSpaceSizeMultiplier(1.00);
                    }
                    this.UnequipDanteWeaponsCleanly(dNpc);
                    NPCPuppet.ChangeHighLevelState(dNpc, gamedataNPCHighLevelState.Relaxed);
                    NPCPuppet.ChangeStanceState(dNpc, gamedataNPCStanceState.Stand);

                    if this.m_sys.ComputeDistanceSq(dNpc.GetWorldPosition(), dbPos) > 7.84 {
                        this.SendAllyMoveCommand(dNpc, dbPos, moveMovementType.Sprint, 1.00);
                        this.m_debriefMode = 2;
                        this.m_debriefWaitTicks = 0;
                        this.m_debriefToken += 1;
                        let walkCb: ref<IcarusArchiveDebriefCallback> = new IcarusArchiveDebriefCallback();
                        walkCb.handler = this;
                        walkCb.token = this.m_debriefToken;
                        GameInstance.GetDelaySystem(game).DelayCallback(walkCb, 0.25, false);
                        return;
                    }
                    this.PrepareInteriorDebriefWorkspotAndMount(dNpc, player, des);
                    return;
                }
            }
            des.DeleteTagged(n"IcarusArchiveDanteCombat");
            this.ResetAllyCombatState();
            let faceYawFallback: Float = this.ComputeFaceTargetYaw(dbPos, player.GetWorldPosition());
            this.EnsureDanteDebriefSpawned(des, dbPos, faceYawFallback);
            this.MaintainDanteDebriefPose(player, this.m_sys.ComputeDistanceSq(dbPos, player.GetWorldPosition()));
        }

        this.m_debriefMode = 4;
        this.m_debriefToken += 1;
        let dbCb: ref<IcarusArchiveDebriefCallback> = new IcarusArchiveDebriefCallback();
        dbCb.handler = this;
        dbCb.token = this.m_debriefToken;
        GameInstance.GetDelaySystem(game).DelayCallback(dbCb, 0.45, false);
    }

    public final func OnArchiveDebriefTick(token: Int32) -> Void {
        if token != this.m_debriefToken {
            return;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            this.m_briefingActive = false;
            return;
        }

        if this.m_debriefMode == 1 {
            let activeBriefId: EntityID = this.GetDanteEntityID();
            if IsDefined(des) && EntityID.IsDefined(activeBriefId) && des.IsSpawned(activeBriefId) {
                let dBriefNpc: ref<NPCPuppet> = des.GetEntity(activeBriefId) as NPCPuppet;
                if IsDefined(dBriefNpc) && !dBriefNpc.IsDead() {
                    this.UnequipDanteWeaponsCleanly(dBriefNpc);
                    if !IsDefined(this.m_allyCombatLookAt) {
                        this.m_allyCombatLookAt = this.m_sys.ApplyNpcLookAtTarget(dBriefNpc, player, true);
                    }
                }
            }
            let briefSteps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(briefSteps, this.m_sys.MakeSpeechStep(n"icarus_a1_s3_dante_brief_01", n"dante", n"Dante Morales", 14.85, 8));
            ArrayPush(briefSteps, this.m_sys.MakeSpeechStep(n"icarus_a1_s3_v_brief_reply", n"v", n"V", 8.44, 0));
            ArrayPush(briefSteps, this.m_sys.MakeSpeechStep(n"icarus_a1_s3_dante_brief_02", n"dante", n"Dante Morales", 4.69, 9));
            this.m_sys.PlaySpeechSequence(briefSteps, true, 113);
            return;
        }

        if this.m_debriefMode == 2 {
            let dbBase: Vector4 = this.GetWarehouseDanteDebriefPos();
            let dbZ: Float = this.FindGroundZBounded(dbBase, 1.40, 2.20);
            let dbPos: Vector4 = new Vector4(dbBase.X, dbBase.Y, dbZ, 1.00);
            if IsDefined(des) && EntityID.IsDefined(this.m_danteCombatId) && des.IsSpawned(this.m_danteCombatId) {
                let dNpc: ref<NPCPuppet> = des.GetEntity(this.m_danteCombatId) as NPCPuppet;
                if IsDefined(dNpc) && !dNpc.IsDead() {
                    if (this.m_debriefWaitTicks % 4) == 0 {
                        this.UnequipDanteWeaponsCleanly(dNpc);
                    }
                    let distSq: Float = this.m_sys.ComputeDistanceSq(dNpc.GetWorldPosition(), dbPos);
                    if distSq <= 7.84 || this.m_debriefWaitTicks >= 24 {
                        this.PrepareInteriorDebriefWorkspotAndMount(dNpc, player, des);
                        return;
                    }
                    let aiComp: ref<AIHumanComponent> = dNpc.GetAIControllerComponent();
                    if IsDefined(aiComp) && !aiComp.IsCommandExecuting(n"AIMoveToCommand", true) {
                        this.SendAllyMoveCommand(dNpc, dbPos, moveMovementType.Sprint, 1.00);
                    }
                    this.m_debriefWaitTicks += 1;
                    let walkCb: ref<IcarusArchiveDebriefCallback> = new IcarusArchiveDebriefCallback();
                    walkCb.handler = this;
                    walkCb.token = token;
                    GameInstance.GetDelaySystem(game).DelayCallback(walkCb, 0.25, false);
                    return;
                }
            }
            this.m_debriefMode = 4;
        }

        if this.m_debriefMode == 4 {
            let activeDanteId: EntityID = this.GetDanteEntityID();
            if IsDefined(des) && EntityID.IsDefined(activeDanteId) && des.IsSpawned(activeDanteId) {
                let dNpcFinal: ref<NPCPuppet> = des.GetEntity(activeDanteId) as NPCPuppet;
                if IsDefined(dNpcFinal) && !dNpcFinal.IsDead() {
                    this.UnequipDanteWeaponsCleanly(dNpcFinal);
                }
            }
            this.MaintainDanteDebriefPose(player, 4.00);
            let steps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s3_dante_bingo", n"dante", n"Dante Morales", 23.33, 6));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s3_v_blackwall", n"v", n"V", 8.53, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a1_s3_dante_ines_lead", n"dante", n"Dante Morales", 14.99, 7));
            this.m_sys.PlaySpeechSequence(steps, true, 111);
        }
    }

    public final func OnPostSpeech(actionId: Int32) -> Void {
        if actionId == 113 {
            this.CompleteExteriorBriefingAndStartFollow(true);
            return;
        }
        if actionId == 111 {
            this.CompleteScene3AndCloseAct1();
        }
    }

    private final func CompleteScene3AndCloseAct1() -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let alreadyDone: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a1_state") >= 60;
        if IsDefined(qs) {
            qs.SetFact(n"icarus_a1_state", 60);
        }
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();

        if !alreadyDone {
            let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 1500);
                }
            }
        }

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            let optNotify: JournalNotifyOption = alreadyDone ? JournalNotifyOption.DoNotNotify : JournalNotifyOption.Notify;
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, optNotify);
            this.m_sys.ActivateObjectiveWithPin(
                201,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_02",
                "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines",
                "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines/mp_a2_meet_ines",
                "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines/desc_a2_s1",
                this.m_sys.GetAllJournalPinPaths(),
                !alreadyDone
            );
        }
        if !alreadyDone {
            this.m_sys.ShowRelicBanner(n"icarus_banner_a1_s3_done", "ACTO I COMPLETADO — RUTA DE 2044 OBTENIDA (ACTO II DISPONIBLE)");
        }
    }
}

public class IcarusArchiveDebriefCallback extends DelayCallback {
    public let handler: wref<IcarusAct01ArchiveHandler>;
    public let token: Int32;

    public func Call() -> Void {
        if IsDefined(this.handler) {
            this.handler.OnArchiveDebriefTick(this.token);
        }
    }
}
