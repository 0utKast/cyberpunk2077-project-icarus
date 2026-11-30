module ProjectIcarus

public class IcarusAct05Handler {
    private let m_sys: wref<IcarusQuestSystem>;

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

    private let m_rooftopMode: Bool;
    private let m_epilogueMode: Bool;
    private let m_epilogueFlightTime: Float;
    private let m_lastSimTime: Float;

    public final func Initialize(sys: ref<IcarusQuestSystem>) -> Void {
        this.m_sys = sys;
        this.m_salgadoWsAttempts = 0;
        this.m_salgadoWsLastTry = 0.00;
        this.m_inesWsAttempts = 0;
        this.m_inesWsLastTry = 0.00;
        this.m_danteWsAttempts = 0;
        this.m_danteWsLastTry = 0.00;
        this.m_rooftopMode = false;
        this.m_epilogueMode = false;
        this.m_epilogueFlightTime = 0.00;
        this.m_lastSimTime = 0.00;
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
        this.m_rooftopMode = false;
        this.m_epilogueMode = false;
        this.m_epilogueFlightTime = 0.00;
        this.m_lastSimTime = 0.00;
    }

    public final func GetSalgadoEntityID() -> EntityID = this.m_salgadoId;
    public final func GetInesEntityID() -> EntityID = this.m_inesId;
    public final func GetDanteEntityID() -> EntityID = this.m_danteId;

    public final func OwnsActorEntity(targetId: EntityID) -> Bool {
        if !EntityID.IsDefined(targetId) {
            return false;
        }
        return Equals(targetId, this.m_salgadoId) || Equals(targetId, this.m_inesId) || Equals(targetId, this.m_danteId);
    }

    private final func GetSalgadoBasePos() -> Vector4 {
        return new Vector4(-127.50, 1026.40, 253.12, 1.00);
    }

    private final func GetInesBasePos() -> Vector4 {
        return new Vector4(-126.90, 1028.15, 253.12, 1.00);
    }

    private final func GetDanteBasePos() -> Vector4 {
        return new Vector4(-128.45, 1024.75, 253.12, 1.00);
    }

    private final func GetEpilogueEdgePos() -> Vector4 {
        return new Vector4(-125.00, 1025.00, 255.00, 1.00);
    }

    private final func YawEuler(yaw: Float) -> EulerAngles {
        let e: EulerAngles;
        e.Yaw = yaw;
        return e;
    }

    private final func SafeRooftopZ(basePos: Vector4) -> Float {
        let z: Float = this.m_sys.FindGroundZUrban(basePos);
        if z < 251.00 || z > 253.70 {
            return 253.12;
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
            this.SafeDeleteDynamic(des, n"IcarusA5Salgado", this.m_salgadoId);
            this.SafeDeleteDynamic(des, n"IcarusA5SalgadoWS", this.m_salgadoWsId);
            this.SafeDeleteDynamic(des, n"IcarusA5Ines", this.m_inesId);
            this.SafeDeleteDynamic(des, n"IcarusA5InesWS", this.m_inesWsId);
            this.SafeDeleteDynamic(des, n"IcarusA5Dante", this.m_danteId);
            this.SafeDeleteDynamic(des, n"IcarusA5DanteWS", this.m_danteWsId);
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
        this.m_rooftopMode = false;
        this.m_epilogueMode = false;
        this.m_epilogueFlightTime = 0.00;
        this.m_sys.HideWorldInteractionForRange(500, 519);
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
            gms.AddGodMode(npcId, gameGodModeType.Immortal, n"IcarusAct05");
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

    private final func EnsureTeamSpawned(player: ref<PlayerPuppet>, watchPlayer: Bool) -> Vector4 {
        let game: GameInstance = this.m_sys.GetGameInstance();
        let salBase: Vector4 = this.GetSalgadoBasePos();
        let salPos: Vector4 = new Vector4(salBase.X, salBase.Y, this.SafeRooftopZ(salBase), 1.00);
        if this.EnsureDynamicNpc(n"IcarusA5Salgado", t"Character.Icarus_Salgado", salPos, 64.30, this.m_salgadoId) {
            this.m_salgadoWsAttempts = 0;
            this.m_salgadoWsLastTry = 0.00;
        }
        this.EnsureWorkspotAnchor(n"IcarusA5SalgadoWS", r"project_icarus\\entities\\icarus_ws_salgado.ent", salPos, 64.30, this.m_salgadoWsId);

        let inesBase: Vector4 = this.GetInesBasePos();
        let inesPos: Vector4 = new Vector4(inesBase.X, inesBase.Y, this.SafeRooftopZ(inesBase), 1.00);
        if this.EnsureDynamicNpc(n"IcarusA5Ines", t"Character.Icarus_Ines", inesPos, 105.00, this.m_inesId) {
            this.m_inesWsAttempts = 0;
            this.m_inesWsLastTry = 0.00;
        }
        this.EnsureWorkspotAnchor(n"IcarusA5InesWS", r"project_icarus\\entities\\icarus_ws_ines.ent", inesPos, 105.00, this.m_inesWsId);

        let danBase: Vector4 = this.GetDanteBasePos();
        let danPos: Vector4 = new Vector4(danBase.X, danBase.Y, this.SafeRooftopZ(danBase), 1.00);
        if this.EnsureDynamicNpc(n"IcarusA5Dante", t"Character.Icarus_Dante", danPos, 28.00, this.m_danteId) {
            this.m_danteWsAttempts = 0;
            this.m_danteWsLastTry = 0.00;
        }
        this.EnsureWorkspotAnchor(n"IcarusA5DanteWS", r"project_icarus\\entities\\icarus_ws_dante.ent", danPos, 28.00, this.m_danteWsId);

        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let tSal: Bool = false;
        let salNpc: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_salgadoId, this.m_salgadoWsId, this.m_salgadoWsAttempts, this.m_salgadoWsLastTry, tSal);
        if tSal {
            this.m_salgadoWsAttempts += 1;
            this.m_salgadoWsLastTry = nowSim;
        }

        let tInes: Bool = false;
        let inesNpc: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_inesId, this.m_inesWsId, this.m_inesWsAttempts, this.m_inesWsLastTry, tInes);
        if tInes {
            this.m_inesWsAttempts += 1;
            this.m_inesWsLastTry = nowSim;
        }

        let tDan: Bool = false;
        let danNpc: ref<NPCPuppet> = this.TryDriveNpcPose(this.m_danteId, this.m_danteWsId, this.m_danteWsAttempts, this.m_danteWsLastTry, tDan);
        if tDan {
            this.m_danteWsAttempts += 1;
            this.m_danteWsLastTry = nowSim;
        }

        if watchPlayer && IsDefined(player) {
            if IsDefined(salNpc) {
                this.m_sys.ApplyNpcLookAt(salNpc, player);
            }
            if IsDefined(inesNpc) {
                this.m_sys.ApplyNpcLookAt(inesNpc, player);
            }
            if IsDefined(danNpc) {
                this.m_sys.ApplyNpcLookAt(danNpc, player);
            }
        } else if IsDefined(salNpc) && IsDefined(inesNpc) && IsDefined(danNpc) {
            this.m_sys.ApplyNpcLookAtTarget(salNpc, inesNpc, false);
            this.m_sys.ApplyNpcLookAtTarget(inesNpc, salNpc, false);
            this.m_sys.ApplyNpcLookAtTarget(danNpc, salNpc, false);
        }
        return salPos;
    }

    private final func OpenAct5DialogHub() -> Void {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let askedInes: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a5_asked_ines") > 0;
        let askedDante: Bool = IsDefined(qs) && qs.GetFact(n"icarus_a5_asked_dante") > 0;

        let choices: array<ListChoiceData>;
        let optionIds: array<Int32>;
        if !askedInes {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a5_ines", "¿Qué has encontrado exactamente en los metadatos del archivo, Inés?"), false, false));
            ArrayPush(optionIds, 5011);
        }
        if !askedDante {
            ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a5_dante", "¿Qué has detectado en la capa de telemetría de gran altitud, Dante?"), false, false));
            ArrayPush(optionIds, 5012);
        }
        ArrayPush(choices, this.m_sys.MakeDialogChoice(this.m_sys.GetLoc(n"icarus_dlg_a5_legacy", "Asumir el legado de Proyecto Ícaro y alzar el vuelo."), true, false));
        ArrayPush(optionIds, 5013);

        this.m_sys.PushDialogHub(n"act5_rooftop", this.m_sys.GetLoc(n"icarus_dlg_a5_title", "Salgado, Inés y Dante"), choices, optionIds, 0);
    }

    public final func HandleDialogOption(optionId: Int32) -> Bool {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        let steps: array<ref<IcarusQuestSpeechStep>>;
        if optionId == 5011 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a5_asked_ines", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_v_ask_ines", n"v", n"V", 6.44, 0));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_ines_metadata", n"ines", n"Inés Navarro", 20.11, 10));
            this.m_sys.PlaySpeechSequence(steps, true, 501);
            return true;
        }
        if optionId == 5012 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a5_asked_dante", 1);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_dante_orbit", n"dante", n"Dante Morales", 15.51, 14));
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_salgado_orbit", n"salgado", n"Dr. Tomás Salgado", 8.88, 13));
            this.m_sys.PlaySpeechSequence(steps, true, 501);
            return true;
        }
        if optionId == 5013 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_a5_state", 30);
            }
            ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_v_legacy", n"v", n"V", 13.48, 0));
            this.m_sys.PlaySpeechSequence(steps, true, 502);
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

        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let dt: Float = (this.m_lastSimTime > 0.00 && nowSim > this.m_lastSimTime) ? MinF(0.50, nowSim - this.m_lastSimTime) : 0.00;
        this.m_lastSimTime = nowSim;

        let a4State: Int32 = qs.GetFact(n"icarus_a4_state");
        let a5State: Int32 = qs.GetFact(n"icarus_a5_state");
        if a4State < 60 && a5State == 0 {
            return 0.80;
        }

        if a5State == 0 {
            if this.m_sys.IsPlayingDialogueSequence() || this.m_sys.IsDialogActive() {
                return 0.35;
            }
            qs.SetFact(n"icarus_a5_state", 10);
            this.m_rooftopMode = false;
            this.m_epilogueMode = false;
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
            return 0.30;
        }

        let playerPos: Vector4 = player.GetWorldPosition();
        let salBase: Vector4 = this.GetSalgadoBasePos();
        let distSalSq: Float = this.m_sys.ComputeDistanceSq(playerPos, salBase);

        if a5State == 10 {
            if !this.m_rooftopMode && distSalSq <= 676.00 {
                this.m_rooftopMode = true;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            } else if this.m_rooftopMode && distSalSq > 1296.00 {
                this.m_rooftopMode = false;
                this.m_sys.ClearMappin();
            }

            if distSalSq <= 67600.00 {
                let salPos: Vector4 = this.EnsureTeamSpawned(player, distSalSq <= 324.00);
                if this.m_rooftopMode {
                    this.m_sys.UpdateAlwaysVisibleMappin(
                        501,
                        new Vector4(salPos.X, salPos.Y, salPos.Z + 1.95, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a5", "Proyecto Ícaro: Acto V"),
                        this.m_sys.GetLoc(n"icarus_mappin_a5_rooftop", "Azotea Panorámica de North Oak (Acto V)")
                    );
                } else {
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
                        new Vector4(salPos.X, salPos.Y, salPos.Z + 1.95, 1.00),
                        this.m_sys.GetLoc(n"icarus_map_title_a5", "Proyecto Ícaro: Acto V"),
                        this.m_sys.GetLoc(n"icarus_mappin_a5_rooftop", "Azotea Panorámica de North Oak (Acto V)")
                    );
                }

                if distSalSq <= 14400.00 && qs.GetFact(n"icarus_a5_narr_played") == 0 && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                    qs.SetFact(n"icarus_a5_narr_played", 1);
                    let narrSteps: array<ref<IcarusQuestSpeechStep>>;
                    ArrayPush(narrSteps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_narrator_reunion", n"narrator", n"Narrador", 17.44, 0));
                    this.m_sys.PlaySpeechSequence(narrSteps, true, 0);
                }

                if ready && distSalSq <= 30.25 && !this.m_sys.IsUiBlockingWorldInput() && !this.m_sys.IsNativeInteractionHubBlocking() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                    this.m_sys.ShowWorldInteraction(
                        501,
                        n"icarus_npc_salgado_name",
                        "Dr. Tomás Salgado",
                        n"icarus_inter_a5_salgado",
                        "Reunirte con Salgado, Inés y Dante",
                        true
                    );
                    return 0.12;
                }
                this.m_sys.HideWorldInteractionForRange(500, 519);
                return 0.20;
            } else {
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
                    new Vector4(salBase.X, salBase.Y, salBase.Z + 1.95, 1.00),
                    this.m_sys.GetLoc(n"icarus_map_title_a5", "Proyecto Ícaro: Acto V"),
                    this.m_sys.GetLoc(n"icarus_mappin_a5_rooftop", "Azotea Panorámica de North Oak (Acto V)")
                );
                this.m_sys.HideWorldInteractionForRange(500, 519);
                return 0.45;
            }
        }

        this.m_sys.HideWorldInteractionForRange(500, 519);

        if a5State == 20 || a5State == 30 {
            if distSalSq <= 67600.00 {
                this.EnsureTeamSpawned(player, true);
            }
            return 0.25;
        }

        if a5State == 40 {
            if distSalSq <= 78400.00 {
                this.EnsureTeamSpawned(player, true);
            }
            if this.m_sys.HasActiveMappin() {
                this.m_sys.ClearMappin();
            }
            if !this.m_epilogueMode || this.m_sys.HasActiveJournalQuestMappin("quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights") || this.m_sys.HasActiveJournalQuestMappin("quests/side_quest/project_icarus_quest/phase_05/02_a5_beyond_the_neon") {
                this.m_epilogueMode = true;
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            }

            let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
            if IsDefined(flightSys) && flightSys.IsFlightActive() && !this.m_sys.IsPlayingDialogueSequence() && !this.m_sys.IsDialogActive() {
                this.m_epilogueFlightTime += dt;
                if this.m_epilogueFlightTime >= 1.20 || playerPos.Z >= 258.50 || distSalSq >= 484.00 {
                    qs.SetFact(n"icarus_a5_state", 50);
                    this.m_epilogueMode = false;
                    this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                    this.m_sys.ClearMappin();
                    this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
                    this.m_sys.ShowRelicBanner(n"icarus_banner_a5_epilogue", "EPÍLOGO — MÁS ALLÁ DE LOS NEONES");

                    let epiSteps: array<ref<IcarusQuestSpeechStep>>;
                    ArrayPush(epiSteps, this.m_sys.MakeSpeechStep(n"icarus_a5_s2_v_epilogue", n"v", n"V", 14.16, 0));
                    ArrayPush(epiSteps, this.m_sys.MakeSpeechStep(n"icarus_a5_s2_alt_whisper", n"alt", n"Alt Cunningham", 7.86, 0));
                    ArrayPush(epiSteps, this.m_sys.MakeSpeechStep(n"icarus_a5_s2_narrator_finale", n"narrator", n"Narrador", 13.86, 0));
                    this.m_sys.PlaySpeechSequence(epiSteps, true, 503);
                    return 0.25;
                }
                return 0.12;
            }
            this.m_epilogueFlightTime = 0.00;
            return 0.18;
        }

        if a5State == 50 {
            if this.m_sys.HasActiveMappin() {
                this.m_sys.ClearMappin();
            }
            if this.m_sys.HasActiveJournalQuestMappin("quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights") || this.m_sys.HasActiveJournalQuestMappin("quests/side_quest/project_icarus_quest/phase_05/02_a5_beyond_the_neon") {
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            }
            if distSalSq <= 78400.00 {
                this.EnsureTeamSpawned(player, true);
            }
            return 0.25;
        }

        if a5State >= 60 {
            if distSalSq > 102400.00 {
                this.CleanupEntities();
            } else if distSalSq <= 67600.00 {
                this.EnsureTeamSpawned(player, true);
            }
        }

        return 0.65;
    }

    public final func HandleInteraction(kind: Int32) -> Bool {
        if kind != 501 {
            return false;
        }
        let game: GameInstance = this.m_sys.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) || qs.GetFact(n"icarus_a5_state") != 10 {
            return false;
        }
        qs.SetFact(n"icarus_a5_state", 20);
        this.m_sys.HideWorldInteractionForRange(500, 519);
        this.m_sys.ClearMappin();
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");

        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_salgado_consolidate", n"salgado", n"Dr. Tomás Salgado", 19.19, 12));
        ArrayPush(steps, this.m_sys.MakeSpeechStep(n"icarus_a5_s1_ines_warning", n"ines", n"Inés Navarro", 13.25, 9));
        this.m_sys.PlaySpeechSequence(steps, true, 501);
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

        if actionId == 501 {
            this.OpenAct5DialogHub();
            return;
        }

        if actionId == 502 {
            if IsDefined(player) {
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts) {
                    ts.GiveItemByTDBID(player, t"Items.money", 4000);
                }
            }
            qs.SetFact(n"icarus_a5_state", 40);
            this.m_epilogueFlightTime = 0.00;
            this.m_epilogueMode = true;
            if IsDefined(jm) {
                jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a5_orbital_beacon", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.Notify);
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
            }
            this.m_sys.ActivateObjectiveWithPin(
                502,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_05",
                "quests/side_quest/project_icarus_quest/phase_05/02_a5_beyond_the_neon",
                "",
                "",
                this.m_sys.GetAllJournalPinPaths(),
                true
            );
            this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            this.m_sys.ClearMappin();
            this.m_sys.ShowRelicBanner(n"icarus_banner_a5_consolidated", "IMPLANTE ÍCARO CONSOLIDADO (+4000 €$) — SALTA AL VACÍO Y ALZA EL VUELO");
            return;
        }

        if actionId == 503 {
            if IsDefined(player) {
                let ts2: ref<TransactionSystem> = GameInstance.GetTransactionSystem(game);
                if IsDefined(ts2) {
                    ts2.GiveItemByTDBID(player, t"Items.money", 5000);
                }
            }
            qs.SetFact(n"icarus_a5_state", 60);
            this.m_rooftopMode = false;
            this.m_epilogueMode = false;
            this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
            this.m_sys.ClearMappin();
            if IsDefined(jm) {
                jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_a5_beyond_neon", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.Notify);
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_05/02_a5_beyond_the_neon", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest", "gameJournalQuest", gameJournalEntryState.Succeeded, JournalNotifyOption.Notify);
            }
            this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
            this.m_sys.ShowRelicBanner(n"icarus_banner_campaign_complete", "PROYECTO ÍCARO COMPLETADO (+5000 €$) — EL CIELO DE NIGHT CITY ES TUYO");
        }
    }

    public final func GetStatusText() -> String {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.m_sys.GetGameInstance());
        if !IsDefined(qs) {
            return "Sin QuestsSystem";
        }
        let s: Int32 = qs.GetFact(n"icarus_a5_state");
        if s == 0 {
            return "a5=0 (Esperando fin Acto IV 4.2)";
        }
        if s == 10 {
            return "a5=10 (5.1 Reunion final en North Oak)";
        }
        if s == 20 {
            return "a5=20 (5.1 Dialogo con Salgado, Ines y Dante)";
        }
        if s == 30 {
            return "a5=30 (5.1 Cierre en azotea)";
        }
        if s == 40 {
            return "a5=40 (5.2 Listo para despegar al Epilogo)";
        }
        if s == 50 {
            return "a5=50 (5.2 Epilogo en vuelo sobre Night City)";
        }
        return "a5=60 (CAMPAÑA PROYECTO ICARO COMPLETADA)";
    }

    private final func PrepareFactsForAct5(qs: ref<QuestsSystem>, jm: ref<JournalManager>, targetA5State: Int32) -> Void {
        if IsDefined(qs) {
            qs.SetFact(n"icarus_p0_state", 20);
            qs.SetFact(n"icarus_a1_state", 60);
            qs.SetFact(n"icarus_a2_state", 60);
            qs.SetFact(n"icarus_a3_state", 40);
            qs.SetFact(n"icarus_a4_state", 60);
            qs.SetFact(n"icarus_a5_state", targetA5State);
            qs.SetFact(n"icarus_a5_narr_played", targetA5State >= 40 ? 1 : 0);
            qs.SetFact(n"icarus_a5_asked_ines", 0);
            qs.SetFact(n"icarus_a5_asked_dante", 0);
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
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);

            if targetA5State < 40 {
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_05/02_a5_beyond_the_neon", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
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
            } else {
                jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights", "gameJournalQuestObjective", gameJournalEntryState.Succeeded, JournalNotifyOption.DoNotNotify);
                this.m_sys.ActivateObjectiveWithPin(
                    502,
                    "quests/side_quest/project_icarus_quest",
                    "quests/side_quest/project_icarus_quest/phase_05",
                    "quests/side_quest/project_icarus_quest/phase_05/02_a5_beyond_the_neon",
                    "",
                    "",
                    this.m_sys.GetAllJournalPinPaths(),
                    true
                );
                this.m_sys.ClearJournalPinsAndResetSync(this.m_sys.GetAllJournalPinPaths());
                this.m_sys.ClearMappin();
            }
        }
    }

    public final func DebugTeleportToAct5S1() -> Void {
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
        this.PrepareFactsForAct5(qs, jm, 10);
        if IsDefined(player) {
            let z: Float = this.SafeRooftopZ(this.GetSalgadoBasePos());
            GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(-131.60, 1024.40, z + 0.10, 1.00), this.YawEuler(-115.70));
        }
        this.EnsureTeamSpawned(player, true);
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
    }

    public final func DebugTeleportToAct5Epilogue() -> Void {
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
        this.PrepareFactsForAct5(qs, jm, 40);
        if IsDefined(player) {
            let z: Float = this.SafeRooftopZ(this.GetSalgadoBasePos());
            GameInstance.GetTeleportationFacility(game).Teleport(player, new Vector4(-127.34, 1026.31, z + 0.10, 1.00), this.YawEuler(-115.70));
        }
        this.EnsureTeamSpawned(player, true);
        this.m_sys.PlayUiTransitionSfx(n"ui_menu_onpress");
    }

    public final func DebugResetAct5() -> Void {
        this.DebugTeleportToAct5S1();
    }
}
