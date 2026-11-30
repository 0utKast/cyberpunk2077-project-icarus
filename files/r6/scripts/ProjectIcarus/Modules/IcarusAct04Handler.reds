module ProjectIcarus

public class IcarusAct04Handler {
    private let m_sys: wref<IcarusQuestSystem>;

    private let m_podRigId: EntityID;
    private let m_veraId: EntityID;
    private let m_veraWsId: EntityID;
    private let m_droneIds: array<EntityID>;
    private let m_droneReady: array<Bool>;
    private let m_dronesSpawned: Bool;
    private let m_dronesSpawnedAt: Float;

    private let m_veraWsAttempts: Int32;
    private let m_veraWsLastTry: Float;
    private let m_podOnRoofMode: Bool;
    private let m_veraOnRoofMode: Bool;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        ArrayResize(this.m_droneIds, 4);
        ArrayResize(this.m_droneReady, 4);
        this.m_dronesSpawned = false;
        this.m_dronesSpawnedAt = 0.00;
        this.m_veraWsAttempts = 0;
        this.m_veraWsLastTry = 0.00;
        this.m_podOnRoofMode = false;
        this.m_veraOnRoofMode = false;
    }

    public final func OnSaveRestored() -> Void {
        this.m_podRigId = new EntityID();
        this.m_veraId = new EntityID();
        this.m_veraWsId = new EntityID();
        ArrayClear(this.m_droneIds);
        ArrayClear(this.m_droneReady);
        ArrayResize(this.m_droneIds, 4);
        ArrayResize(this.m_droneReady, 4);
        this.m_dronesSpawned = false;
        this.m_dronesSpawnedAt = 0.00;
        this.m_veraWsAttempts = 0;
        this.m_veraWsLastTry = 0.00;
        this.m_podOnRoofMode = false;
        this.m_veraOnRoofMode = false;
    }

    public final func GetVeraEntityID() -> EntityID {
        return this.m_veraId;
    }

    public final func OwnsActorEntity(targetId: EntityID) -> Bool {
        if !EntityID.IsDefined(targetId) {
            return false;
        }
        return Equals(targetId, this.m_veraId);
    }

    private final func GetPodBasePos() -> Vector4 {
        return new Vector4(-1708.20, -1810.91, 198.10, 1.00);
    }

    private final func GetVeraBasePos() -> Vector4 {
        return new Vector4(-1716.80, -1810.91, 198.10, 1.00);
    }

    private final func GetAct5RooftopPinPos() -> Vector4 {
        return new Vector4(-127.34, 1026.31, 254.10, 1.00);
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

    public final func CleanupEntities() -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            this.SafeDeleteDynamic(des, n"IcarusA4Vera", this.m_veraId);
            this.SafeDeleteDynamic(des, n"IcarusA4VeraWS", this.m_veraWsId);
            let i: Int32 = 0;
            while i < ArraySize(this.m_droneIds) {
                if EntityID.IsDefined(this.m_droneIds[i]) && des.IsManaged(this.m_droneIds[i]) {
                    des.DeleteEntity(this.m_droneIds[i]);
                }
                i += 1;
            }
            des.DeleteTagged(n"IcarusA4Drone");
        }
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) {
            if EntityID.IsDefined(this.m_podRigId) && (ses.IsSpawned(this.m_podRigId) || ses.IsSpawning(this.m_podRigId)) {
                ses.DespawnEntity(this.m_podRigId);
            }
        }
        this.m_podRigId = new EntityID();
        this.m_veraId = new EntityID();
        this.m_veraWsId = new EntityID();
        ArrayClear(this.m_droneIds);
        ArrayClear(this.m_droneReady);
        ArrayResize(this.m_droneIds, 4);
        ArrayResize(this.m_droneReady, 4);
        this.m_dronesSpawned = false;
        this.m_dronesSpawnedAt = 0.00;
        this.m_veraWsAttempts = 0;
        this.m_veraWsLastTry = 0.00;
        this.m_podOnRoofMode = false;
        this.m_veraOnRoofMode = false;
        this.m_sys.HideWorldInteractionForRange(400, 419);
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

    private final func EnsurePodSpawned() -> Vector4 {
        let basePos: Vector4 = this.GetPodBasePos();
        let roofZ: Float = this.SafeRooftopZ(basePos);
        let podPos: Vector4 = new Vector4(basePos.X, basePos.Y, roofZ, 1.00);
        this.EnsureStaticTemplateSpawned(n"IcarusA4TyphoonPod", r"project_icarus\\entities\\icarus_typhoon_pod_rig.ent", podPos, 87.80, this.m_podRigId);
        return podPos;
    }

    private final func SpawnDronesIfNeeded(roofZ: Float) -> Void {
        if this.m_dronesSpawned {
            return;
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsReady() {
            return;
        }
        let coords: array<Vector4>;
        ArrayPush(coords, new Vector4(-1700.00, -1804.00, roofZ + 4.50, 1.00));
        ArrayPush(coords, new Vector4(-1716.50, -1803.50, roofZ + 5.50, 1.00));
        ArrayPush(coords, new Vector4(-1715.00, -1818.50, roofZ + 7.00, 1.00));
        ArrayPush(coords, new Vector4(-1700.50, -1818.00, roofZ + 4.00, 1.00));

        let yaws: array<Float>;
        ArrayPush(yaws, -135.00);
        ArrayPush(yaws, -45.00);
        ArrayPush(yaws, 45.00);
        ArrayPush(yaws, 135.00);

        let tags: array<CName> = [n"IcarusA4Drone0", n"IcarusA4Drone1", n"IcarusA4Drone2", n"IcarusA4Drone3"];
        let i: Int32 = 0;
        while i < 4 {
            let spec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
            spec.recordID = ((i % 2) == 0) ? t"Character.Icarus_NetWatch_Drone_Wyvern" : t"Character.Icarus_NetWatch_Drone_Bombus";
            spec.position = coords[i];
            spec.orientation = EulerAngles.ToQuat(this.YawEuler(yaws[i]));
            spec.persistState = false;
            spec.persistSpawn = false;
            spec.alwaysSpawned = true;
            spec.spawnInView = true;
            spec.active = true;
            spec.tags = [n"IcarusA4Drone", tags[i]];
            this.m_droneIds[i] = des.CreateEntity(spec);
            this.m_droneReady[i] = false;
            i += 1;
        }
        this.m_dronesSpawned = true;
        this.m_dronesSpawnedAt = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
    }

    private final func RefreshDronesReadinessAndHostility(player: ref<PlayerPuppet>) -> Void {
        if !this.m_dronesSpawned || !IsDefined(player) {
            return;
        }
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) {
            return;
        }
        let pAtt: ref<AttitudeAgent> = player.GetAttitudeAgent();
        let i: Int32 = 0;
        while i < ArraySize(this.m_droneIds) {
            let id: EntityID = this.m_droneIds[i];
            if !this.m_droneReady[i] && EntityID.IsDefined(id) && des.IsSpawned(id) {
                let puppet: ref<ScriptedPuppet> = des.GetEntity(id) as ScriptedPuppet;
                if IsDefined(puppet) && ScriptedPuppet.IsActive(puppet) {
                    this.m_droneReady[i] = true;
                    let dAtt: ref<AttitudeAgent> = puppet.GetAttitudeAgent();
                    if IsDefined(dAtt) && IsDefined(pAtt) {
                        dAtt.SetAttitudeTowards(pAtt, EAIAttitude.AIA_Hostile);
                        pAtt.SetAttitudeTowards(dAtt, EAIAttitude.AIA_Hostile);
                    }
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
        let ss: ref<StatPoolsSystem> = GameInstance.GetStatPoolsSystem(this.m_sys.GetGameInstance());
        if IsDefined(ss) {
            let hpPct: Float = ss.GetStatPoolValue(Cast<StatsObjectID>(npcId), gamedataStatPoolType.Health, false);
            if hpPct <= 1.50 {
                return true;
            }
        }
        return false;
    }

    private final func AreDronesCleared() -> Bool {
        if !this.m_dronesSpawned {
            return false;
        }
        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.m_sys.GetGameInstance()));
        if (nowSim - this.m_dronesSpawnedAt) < 1.50 {
            return false;
        }
        let i: Int32 = 0;
        while i < ArraySize(this.m_droneIds) {
            if this.m_droneReady[i] {
                if !this.IsNpcNeutralized(this.m_droneIds[i], true) {
                    return false;
                }
            } else if (nowSim - this.m_dronesSpawnedAt) < 6.00 {
                return false;
            }
            i += 1;
        }
        return true;
    }

    private final func EnsureVeraSpawned(player: ref<PlayerPuppet>) -> Vector4 {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        let veraBase: Vector4 = this.GetVeraBasePos();
        let veraPos: Vector4 = new Vector4(veraBase.X, veraBase.Y, this.SafeRooftopZ(veraBase), 1.00);
        if !IsDefined(des) || !des.IsReady() {
            return veraPos;
        }

        if !EntityID.IsDefined(this.m_veraId) || (!des.IsSpawned(this.m_veraId) && !des.IsSpawning(this.m_veraId)) {
            let spec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
            spec.recordID = t"Character.Icarus_Vera";
            spec.appearanceName = n"default";
            spec.position = veraPos;
            spec.orientation = EulerAngles.ToQuat(this.YawEuler(0.00));
            spec.persistState = false;
            spec.persistSpawn = false;
            spec.alwaysSpawned = true;
            spec.spawnInView = true;
            spec.active = true;
            spec.tags = [n"IcarusNPC", n"IcarusA4Vera"];
            this.m_veraId = des.CreateEntity(spec);
            this.m_veraWsAttempts = 0;
            this.m_veraWsLastTry = 0.00;
        }

        if !EntityID.IsDefined(this.m_veraWsId) || (!des.IsSpawned(this.m_veraWsId) && !des.IsSpawning(this.m_veraWsId)) {
            let wsSpec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
            wsSpec.templatePath = r"project_icarus\\entities\\icarus_ws_vera.ent";
            wsSpec.position = veraPos;
            wsSpec.orientation = EulerAngles.ToQuat(this.YawEuler(0.00));
            wsSpec.persistState = false;
            wsSpec.persistSpawn = false;
            wsSpec.alwaysSpawned = true;
            wsSpec.spawnInView = true;
            wsSpec.active = true;
            wsSpec.tags = [n"IcarusWorkspot", n"IcarusA4VeraWS"];
            this.m_veraWsId = des.CreateEntity(wsSpec);
        }

        if EntityID.IsDefined(this.m_veraId) && des.IsSpawned(this.m_veraId) {
            let veraNpc: ref<NPCPuppet> = des.GetEntity(this.m_veraId) as NPCPuppet;
            if IsDefined(veraNpc) && !veraNpc.IsDead() {
                let gms: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
                if IsDefined(gms) {
                    gms.AddGodMode(this.m_veraId, gameGodModeType.Immortal, n"IcarusAct04");
                }
                veraNpc.IcarusDisableVanillaInteraction();
                let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
                if IsDefined(ws) && !ws.IsActorInWorkspot(veraNpc) && EntityID.IsDefined(this.m_veraWsId) && des.IsSpawned(this.m_veraWsId) {
                    let anchor: ref<GameObject> = des.GetEntity(this.m_veraWsId) as GameObject;
                    if IsDefined(anchor) {
                        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
                        if this.m_veraWsAttempts < 24 && (this.m_veraWsAttempts == 0 || (nowSim - this.m_veraWsLastTry) >= 1.25) {
                            if this.m_sys.ComputeDistanceSq(veraNpc.GetWorldPosition(), anchor.GetWorldPosition()) <= 64.00 {
                                ws.PlayNpcInWorkspot(veraNpc, anchor, anchor, n"workspot", n"None", 0.00);
                            }
                            this.m_veraWsAttempts += 1;
                            this.m_veraWsLastTry = nowSim;
                        }
                    }
                }
                if IsDefined(player) {
                    this.m_sys.ApplyNpcLookAt(veraNpc, player);
                }
            }
        }
        return veraPos;
    }

    private final func OpenVeraDialogHub() -> Void {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let askedBlink: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a4_asked_blink") > 0;
        let askedControl: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a4_asked_control") > 0;
        let askedHunt: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a4_asked_hunt") > 0;

        let choices: array<ListChoiceData>;
        let optionIds: array<Int32>;
        if !askedBlink {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a4_blink", "Dijiste que el Muro Negro pestañeó. ¿Qué significa eso?"), false, false));
            ArrayPush(optionIds, 4021);
        }
        if !askedControl {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a4_control", "Si es una única IA gigante, ¿quién manda ahí dentro?"), false, false));
            ArrayPush(optionIds, 4022);
        }
        if !askedHunt {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a4_hunt", "Si el Muro dejó salir el archivo, ¿por qué nos persigues?"), false, false));
            ArrayPush(optionIds, 4023);
        }
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a4_leave", "Guárdate tus informes. Salgado y los demás me esperan arriba."), true, false));
        ArrayPush(optionIds, 4024);

        this.m_sys.PushDialogHub(n"act4_vera", this.m_sys.GetLoc(n"icarus_spk_vera", "Agente Vera Lindqvist"), choices, optionIds, 0);
    }

    public final func HandleDialogOption(optionId: Int32) -> Bool {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let steps: array<ref<IcarusQuestSpeechStep>>;
        if optionId == 4021 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a4_asked_blink", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_v_blink", n"v", n"V", 12.92, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_vera_blink_1", n"vera", n"Agente Vera Lindqvist", 14.04, 2));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_v_what_is_it", n"v", n"V", 2.13, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_vera_blink_2", n"vera", n"Agente Vera Lindqvist", 23.73, 3));
            this.m_sys.PlaySpeechSequence(steps, true, 402);
            return true;
        }
        if optionId == 4022 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a4_asked_control", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_v_control", n"v", n"V", 7.72, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_vera_control", n"vera", n"Agente Vera Lindqvist", 21.54, 4));
            this.m_sys.PlaySpeechSequence(steps, true, 402);
            return true;
        }
        if optionId == 4023 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a4_asked_hunt", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_v_why_hunt", n"v", n"V", 10.52, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_vera_why_hunt", n"vera", n"Agente Vera Lindqvist", 16.76, 5));
            this.m_sys.PlaySpeechSequence(steps, true, 402);
            return true;
        }
        if optionId == 4024 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a4_state", 50);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_v_leave", n"v", n"V", 10.36, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_vera_leave", n"vera", n"Agente Vera Lindqvist", 12.27, 6));
            this.m_sys.PlaySpeechSequence(steps, true, 403);
            return true;
        }
        return false;
    }

    public final func Tick(player: ref<PlayerPuppet>, ready: Bool) -> Float {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) {
            return 0.50;
        }

        let a3State: Int32 = qs.GetFact(n"icarus_a3_state");
        let a4State: Int32 = qs.GetFact(n"icarus_a4_state");
        if a3State < 40 && a4State == 0 {
            return 0.80;
        }

        if a4State == 0 {
            if this.m_sys.IsPlayingDialogueSequence() || this.m_sys.IsDialogActive() {
                return 0.35;
            }
            qs.SetFact(n"icarus_a4_state", 10);
            this.m_podOnRoofMode = false;
            this.m_veraOnRoofMode = false;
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
            return 0.30;
        }

        let playerPos: Vector4 = player.GetWorldPosition();
        let basePod: Vector4 = this.GetPodBasePos();
        let distPodSq: Float = this.m_sys.ComputeDistanceSq(playerPos, basePod);

        if a4State == 10 {
            if !this.m_podOnRoofMode && distPodSq <= 676.00 {
                this.m_podOnRoofMode = true;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            } else if this.m_podOnRoofMode && distPodSq > 1296.00 {
                this.m_podOnRoofMode = false;
                this.m_sys.ClearMappin();
            }

            if distPodSq <= 67600.00 {
                let podPos: Vector4 = this.EnsurePodSpawned();
                this.SpawnDronesIfNeeded(podPos.Z);
                this.RefreshDronesReadinessAndHostility(player);
                if this.m_podOnRoofMode {
                    this.m_sys.UpdateAlwaysVisibleMappin(
                        401,
                        new Vector4(podPos.X, podPos.Y, podPos.Z + 1.65, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a4", "Proyecto Ícaro: Acto IV"),
                        this.m_sys.GetLoc(n"icarus_mappin_a4_platform", "Plataforma del Hotel Marquess — Recuperar Tifón-5")
                    );
                } else {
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
                        new Vector4(podPos.X, podPos.Y, podPos.Z + 1.30, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a4", "Proyecto Ícaro: Acto IV"),
                        this.m_sys.GetLoc(n"icarus_mappin_a4_platform", "Plataforma del Hotel Marquess — Recuperar Tifón-5")
                    );
                }

                if distPodSq <= 19600.00 && qs.GetFact(n"icarus_a4_narr_played") == 0 && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                    qs.SetFact(n"icarus_a4_narr_played", 1);
                    let narrSteps: array<ref<IcarusQuestSpeechStep>>;
                    ArrayPush(narrSteps, this.m_sys.MakeSpeechStep(n"icarus_a4_s1_narrator_clouds", n"narrator", n"Narrador", 15.61, 0));
                    this.m_sys.PlaySpeechSequence(narrSteps, true, 0);
                }

                if this.AreDronesCleared() {
                    qs.SetFact(n"icarus_a4_state", 20);
                    this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
                    this.m_sys.ShowRelicBanner(n"icarus_banner_a4_drones_clear", "CIELO DESPEJADO — ABRE LA CÁPSULA DEL TIFÓN-5 EN CUBIERTA");
                    return 0.20;
                }
                return 0.25;
            } else {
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
                    new Vector4(basePod.X, basePod.Y, basePod.Z + 1.30, 1.00),
                    this.m_sys.GetLoc(n"icarus_map_title_a4", "Proyecto Ícaro: Acto IV"),
                    this.m_sys.GetLoc(n"icarus_mappin_a4_platform", "Plataforma del Hotel Marquess — Recuperar Tifón-5")
                );
                return 0.45;
            }
        }

        if a4State == 20 {
            let podPos20: Vector4 = basePod;
            if distPodSq <= 67600.00 {
                podPos20 = this.EnsurePodSpawned();
            }
            if !this.m_podOnRoofMode {
                this.m_podOnRoofMode = true;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            }
            this.m_sys.UpdateAlwaysVisibleMappin(
                401,
                new Vector4(podPos20.X, podPos20.Y, podPos20.Z + 1.45, 1.00),
                this.m_sys.GetLoc(n"icarus_map_title_a4", "Proyecto Ícaro: Acto IV"),
                this.m_sys.GetLoc(n"icarus_mappin_a4_platform", "Plataforma del Hotel Marquess — Recuperar Tifón-5")
            );
            if ready && distPodSq <= 25.00 && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                this.m_sys.ShowWorldInteraction(
                    401,
                    n"icarus_mappin_a4_platform",
                    "Cápsula blindada Ícaro (Tifón-5)",
                    n"icarus_inter_a4_pod",
                    "Recuperar cañón aéreo Tifón-5",
                    false
                );
                return 0.12;
            }
            this.m_sys.HideWorldInteractionForRange(400, 419);
            return 0.25;
        }

        if a4State == 25 {
            this.m_sys.HideWorldInteractionForRange(400, 419);
            if distPodSq <= 67600.00 {
                this.EnsurePodSpawned();
            }
            return 0.25;
        }

        if a4State >= 30 && a4State < 60 {
            if distPodSq <= 67600.00 {
                this.EnsurePodSpawned();
                let veraPos: Vector4 = this.EnsureVeraSpawned(player);
                let distVeraSq: Float = this.m_sys.ComputeDistanceSq(playerPos, veraPos);

                if a4State == 30 {
                    if !this.m_veraOnRoofMode || this.m_sys.HasActiveJournalQuestMappin("quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera") {
                        this.m_veraOnRoofMode = true;
                        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                    }
                    this.m_sys.UpdateAlwaysVisibleMappin(
                        402,
                        new Vector4(veraPos.X, veraPos.Y, veraPos.Z + 1.95, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a4", "Proyecto Ícaro: Acto IV"),
                        this.m_sys.GetLoc(n"icarus_mappin_a4_vera", "Agente Vera Lindqvist (Azotea Marquess)")
                    );
                    if ready && distVeraSq <= 30.25 && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                        this.m_sys.ShowWorldInteraction(
                            402,
                            n"icarus_npc_vera_name",
                            "Agente Vera Lindqvist",
                            n"icarus_inter_a4_vera",
                            "Hablar con Vera Lindqvist",
                            true
                        );
                        return 0.12;
                    }
                    this.m_sys.HideWorldInteractionForRange(400, 419);
                    return 0.20;
                }
            }
            this.m_sys.HideWorldInteractionForRange(400, 419);
            return 0.25;
        }

        if a4State >= 60 {
            this.m_sys.HideWorldInteractionForRange(400, 419);
            if distPodSq > 102400.00 {
                this.CleanupEntities();
            } else if distPodSq <= 67600.00 {
                this.EnsurePodSpawned();
                if qs.GetFact(n"icarus_a5_state") == 0 {
                    this.EnsureVeraSpawned(player);
                }
            }
            if qs.GetFact(n"icarus_a5_state") == 0 {
                this.m_sys.SyncObjectivePinLoop(
                    501,
                    "quests/side_quest/project_icarus_quest",
                    "quests/side_quest/project_icarus_quest/phase_05",
                    "quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights",
                    "quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights/mp_a5_above_the_lights",
                    this.m_sys.GetAllJournalPinPaths()
                );
                this.m_sys.UpdateFallbackMappin(
                    501,
                    "quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights",
                    this.GetAct5RooftopPinPos(),
                    this.m_sys.GetLoc(n"icarus_map_title_a5", "Proyecto Ícaro: Acto V"),
                    this.m_sys.GetLoc(n"icarus_mappin_a5_rooftop", "Azotea Panorámica de North Oak (Acto V)")
                );
            }
        }

        return 0.65;
    }

    public final func HandleInteraction(kind: Int32) -> Bool {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(qs) {
            return false;
        }

        if kind == 401 && qs.GetFact(n"icarus_a4_state") == 20 {
            qs.SetFact(n"icarus_a4_state", 25);
            this.m_sys.HideWorldInteractionForRange(400, 419);
            this.m_sys.ClearMappin();
            this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");

            let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
            if IsDefined(flightSys) {
                flightSys.GiveAndEquipArmCannon();
            }
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 1800);
                }
            }
            if IsDefined(jm) {
                jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a4_typhoon_spec", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.Notify);
            }
            this.m_sys.ShowRelicBanner(n"icarus_banner_a4_typhoon", "CAÑÓN AÉREO TIFÓN-5 INTEGRADO (+1800 €$) — ALGUIEN SUBE A CUBIERTA");

            let steps: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a4_s1_salgado_typhoon", n"salgado", n"Dr. Tomás Salgado", 15.56, 0));
            this.m_sys.PlaySpeechSequence(steps, true, 401);
            return true;
        }

        if kind == 402 && qs.GetFact(n"icarus_a4_state") == 30 {
            qs.SetFact(n"icarus_a4_state", 35);
            this.m_sys.HideWorldInteractionForRange(400, 419);
            this.m_sys.ClearMappin();
            this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");

            let steps2: array<ref<IcarusQuestSpeechStep>>;
            ArrayPush(steps2, this.m_sys.MakeSpeechStep(n"icarus_a4_s2_vera_open", n"vera", n"Agente Vera Lindqvist", 14.41, 1));
            this.m_sys.PlaySpeechSequence(steps2, true, 402);
            return true;
        }
        return false;
    }

    public final func OnPostSpeech(actionId: Int32) -> Void {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(qs) {
            return;
        }

        if actionId == 401 {
            qs.SetFact(n"icarus_a4_state", 30);
            if IsDefined(jm) {
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
            }
            this.m_veraOnRoofMode = true;
            this.m_sys.ActivateObjectiveWithPin(
                402,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_04",
                "quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera",
                "quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera/mp_a4_confront_vera",
                "",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
            this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            let veraPos: Vector4 = this.EnsureVeraSpawned(player);
            this.m_sys.UpdateAlwaysVisibleMappin(
                402,
                new Vector4(veraPos.X, veraPos.Y, veraPos.Z + 1.95, 1.00),
                this.m_sys.GetLoc(n"icarus_map_title_a4", "Proyecto Ícaro: Acto IV"),
                this.m_sys.GetLoc(n"icarus_mappin_a4_vera", "Agente Vera Lindqvist (Azotea Marquess)")
            );
            this.m_sys.ShowRelicBanner(n"icarus_banner_a4_vera_arrived", "AGENTE VERA LINDQVIST EN CUBIERTA — ACÉRCATE PARA HABLAR");
            return;
        }

        if actionId == 402 {
            this.OpenVeraDialogHub();
            return;
        }

        if actionId == 403 {
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 3000);
                }
            }
            qs.SetFact(n"icarus_a4_state", 60);
            this.m_veraOnRoofMode = false;
            if IsDefined(jm) {
                jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a4_blackwall_ai", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.Notify);
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
            }
            this.m_sys.ActivateObjectiveWithPin(
                501,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_05",
                "quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights",
                "quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights/mp_a5_above_the_lights",
                "",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
            this.m_sys.ShowRelicBanner(n"icarus_banner_a4_done", "ACTO IV COMPLETADO (+3000 €$) — VUELA A NORTH OAK PARA EL ACTO V");
        }
    }

    public final func GetStatusText() -> String {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        if !IsDefined(qs) {
            return "Sin QuestsSystem";
        }
        let s: Int32 = qs.GetFact(n"icarus_a4_state");
        if s == 0 {
            return "a4=0 (Esperando fin Acto III 3.2)";
        }
        if s == 10 {
            return "a4=10 (4.1 Combate drones NetWatch en Hotel Marquess)";
        }
        if s == 20 {
            return "a4=20 (4.1 Drones abatidos -> Recoger Tifón-5 en cápsula)";
        }
        if s == 25 {
            return "a4=25 (4.1 Tifón-5 equipado -> Llega Vera Lindqvist)";
        }
        if s == 30 || s == 35 {
            return "a4=30/35 (4.2 Cara a cara con Vera Lindqvist en azotea)";
        }
        if s == 50 {
            return "a4=50 (4.2 Despedida de Vera)";
        }
        return "a4=60 (Acto IV completado -> Acto V North Oak)";
    }

    private final func PrepareFactsForAct4(qs: ref<QuestsSystem>, jm: ref<JournalManager>, targetA4State: Int32) -> Void {
        if IsDefined(qs) {
            qs.SetFact(n"icarus_p0_state", 20);
            qs.SetFact(n"icarus_a1_state", 60);
            qs.SetFact(n"icarus_a2_state", 60);
            qs.SetFact(n"icarus_a3_state", 40);
            qs.SetFact(n"icarus_a4_state", targetA4State);
            qs.SetFact(n"icarus_a4_narr_played", targetA4State >= 30 ? 1 : 0);
            qs.SetFact(n"icarus_a4_asked_blink", 0);
            qs.SetFact(n"icarus_a4_asked_control", 0);
            qs.SetFact(n"icarus_a4_asked_hunt", 0);
            qs.SetFact(n"icarus_a5_state", 0);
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
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);

            if targetA4State <= 20 {
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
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
            } else {
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
                this.m_sys.ActivateObjectiveWithPin(
                    402,
                    "quests/side_quest/project_icarus_quest",
                    "quests/side_quest/project_icarus_quest/phase_04",
                    "quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera",
                    "quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera/mp_a4_confront_vera",
                    "",
                    this.m_sys.GetAllJournalPinPaths(),
                    true
                );
            }
        }
    }

    public final func DebugTeleportToAct4S1() -> Void {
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
        this.PrepareFactsForAct4(qs, jm, 10);
        if IsDefined(player) {
            GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(-1704.00, -1822.00, 198.20, 1.00), this.YawEuler(25.00));
        }
        let podPos: Vector4 = this.EnsurePodSpawned();
        this.SpawnDronesIfNeeded(podPos.Z);
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
    }

    public final func DebugTeleportToAct4S2() -> Void {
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
            flightSys.GiveAndEquipArmCannon();
        }
        this.m_sys.StopActiveSpeechAndDialog();
        this.CleanupEntities();
        this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
        this.m_sys.ClearMappin();
        this.PrepareFactsForAct4(qs, jm, 30);
        if IsDefined(player) {
            GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(-1710.50, -1810.91, 198.20, 1.00), this.YawEuler(90.00));
        }
        this.EnsurePodSpawned();
        this.EnsureVeraSpawned(player);
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
    }

    public final func DebugResetAct4() -> Void {
        this.DebugTeleportToAct4S1();
    }
}
