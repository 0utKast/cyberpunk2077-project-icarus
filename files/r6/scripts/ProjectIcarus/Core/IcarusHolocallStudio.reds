// Proyecto Ícaro (Project Icarus) — Estudio de Grabación de Videollamada (Dr. Tomás Salgado)
// Preámbulo Fase A: genera escena limpia frente a V con iluminación de retrato, retícula oculta,
// JALI 30 FPS hablando + gestos naturales y transición a postura callada/escuchando.

module ProjectIcarus

public class IcarusStudioTickCallback extends DelayCallback {
    public let system: wref<IcarusHolocallStudioSystem>;
    public let token: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnStudioTick(this.token);
        }
    }
}

public class IcarusStudioSequenceCallback extends DelayCallback {
    public let system: wref<IcarusHolocallStudioSystem>;
    public let token: Int32;
    public let phase: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.ExecuteStudioSequencePhase(this.token, this.phase);
        }
    }
}

public class IcarusStudioGestureCallback extends DelayCallback {
    public let system: wref<IcarusHolocallStudioSystem>;
    public let token: Int32;
    public let entryId: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.ExecuteStudioGesture(this.token, this.entryId);
        }
    }
}

public class IcarusHolocallStudioSystem extends ScriptableSystem {
    private let m_studioActive: Bool;
    private let m_studioToken: Int32;
    private let m_takeToken: Int32;
    private let m_studioState: Int32; // 0=Inactivo, 1=Listo (Idle), 2=Hablando, 3=Callado
    private let m_salgadoId: EntityID;
    private let m_anchorId: EntityID;
    private let m_lightsId: EntityID;
    private let m_wsAttempts: Int32;
    private let m_wsLastTryAt: Float;
    private let m_lookAtEvt: ref<LookAtAddEvent>;
    private let m_lipSlot: Int32;
    private let m_nextClip: Int32;
    private let m_crosshairCtrl: wref<gameuiCrosshairContainerController>;
    private let m_persistentDotCtrl: wref<CrosshairGameControllerPersistentDot>;

    public static func GetInstance(game: GameInstance) -> ref<IcarusHolocallStudioSystem> {
        return GameInstance.GetScriptableSystemsContainer(game).Get(n"ProjectIcarus.IcarusHolocallStudioSystem") as IcarusHolocallStudioSystem;
    }

    private func OnAttach() -> Void {
        this.m_studioActive = false;
        this.m_studioToken = 0;
        this.m_takeToken = 0;
        this.m_studioState = 0;
        this.m_lipSlot = 0;
        this.m_nextClip = 1;
    }

    private func OnDetach() -> Void {
        this.m_studioActive = false;
        this.m_studioToken += 1;
        this.m_takeToken += 1;
    }

    public final func IsStudioActive() -> Bool = this.m_studioActive;

    public final func GetStudioStatusText() -> String {
        if !this.m_studioActive {
            return "Inactivo (pulsa [1] para colocar al Dr. Salgado frente a ti)";
        }
        if this.m_studioState == 2 {
            return "HABLANDO (JALI 30 FPS + Gestos calmados)";
        }
        if this.m_studioState == 3 {
            return "CALLADO / ESCUCHANDO (Idle natural con boca cerrada)";
        }
        return "Listo (Callado / Idle — cierra CET tras pulsar [2] para grabar toma)";
    }

    public final func RegisterCrosshairController(ctrl: wref<gameuiCrosshairContainerController>) -> Void {
        this.m_crosshairCtrl = ctrl;
    }

    public final func RegisterPersistentDotController(ctrl: wref<CrosshairGameControllerPersistentDot>) -> Void {
        this.m_persistentDotCtrl = ctrl;
    }

    private final func SetStudioCrosshairHidden(hidden: Bool) -> Void {
        if IsDefined(this.m_crosshairCtrl) {
            let rootW: wref<inkWidget> = this.m_crosshairCtrl.GetRootWidget();
            if IsDefined(rootW) {
                rootW.SetVisible(!hidden);
            }
        }
        if IsDefined(this.m_persistentDotCtrl) {
            let dotRoot: wref<inkWidget> = this.m_persistentDotCtrl.GetRootWidget();
            if IsDefined(dotRoot) {
                dotRoot.SetVisible(!hidden);
            }
        }
    }

    public final func EnsureStudioUnblurredAndLive() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let uiSysBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(game).Get(GetAllBlackboardDefs().UI_System);
        if IsDefined(uiSysBB) {
            uiSysBB.SetBool(GetAllBlackboardDefs().UI_System.CircularBlurEnabled, false);
            uiSysBB.SetFloat(GetAllBlackboardDefs().UI_System.CircularBlurBlendTime, 0.05);
        }
        let sysHandler: wref<inkISystemRequestsHandler> = GameInstance.GetSystemRequestsHandler();
        if IsDefined(sysHandler) && sysHandler.IsGamePaused() {
            sysHandler.UnpauseGame();
        }
    }

    public final func SetNightTime2200() -> Void {
        GameInstance.GetTimeSystem(this.GetGameInstance()).SetGameTimeByHMS(22, 0, 0, n"ProjectIcarus");
    }

    private final func NormalizeYaw180(yaw: Float) -> Float {
        let a: Float = yaw;
        while a > 180.00 {
            a -= 360.00;
        }
        while a < -180.00 {
            a += 360.00;
        }
        return a;
    }

    private final func ResolveStudioFloorZ(candPos: Vector4, playerZ: Float) -> Float {
        let sqs: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(this.GetGameInstance());
        if !IsDefined(sqs) {
            return playerZ;
        }
        let startPos: Vector4 = new Vector4(candPos.X, candPos.Y, playerZ + 0.55, 1.00);
        let endPos: Vector4 = new Vector4(candPos.X, candPos.Y, playerZ - 2.20, 1.00);
        let hitResult: TraceResult;
        if sqs.SyncRaycastByCollisionGroup(startPos, endPos, n"Static", hitResult, true, false) && TraceResult.IsValid(hitResult) {
            let hz: Float = hitResult.position.Z;
            if hz <= (playerZ + 0.55) && hz >= (playerZ - 2.20) {
                return hz;
            }
        }
        return playerZ;
    }

    private final func DespawnStudioEntities() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) {
            if EntityID.IsDefined(this.m_salgadoId) && des.IsSpawned(this.m_salgadoId) {
                let npc: ref<NPCPuppet> = des.GetEntity(this.m_salgadoId) as NPCPuppet;
                let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
                if IsDefined(npc) && IsDefined(ws) && ws.IsActorInWorkspot(npc) {
                    ws.SendFastExitSignal(npc, new Vector3(0.00, 0.00, 0.00), false, false, true, false);
                    ws.StopNpcInWorkspot(npc);
                }
            }
            des.DeleteTagged(n"IcarusStudioSalgado");
            des.DeleteTagged(n"IcarusStudioWS");
        }
        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) && EntityID.IsDefined(this.m_lightsId) && ses.IsSpawned(this.m_lightsId) {
            ses.DespawnEntity(this.m_lightsId);
        }
        this.m_salgadoId = new EntityID();
        this.m_anchorId = new EntityID();
        this.m_lightsId = new EntityID();
        this.m_lookAtEvt = null;
    }

    public final func StartSalgadoStudio() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            return;
        }
        this.DespawnStudioEntities();
        this.m_studioToken += 1;
        this.m_takeToken += 1;
        this.m_wsAttempts = 0;
        this.m_wsLastTryAt = 0.00;
        this.m_lipSlot = 0;
        this.m_nextClip = 1;

        let pPos: Vector4 = player.GetWorldPosition();
        let fwd: Vector4 = player.GetWorldForward();
        let lenSq: Float = fwd.X * fwd.X + fwd.Y * fwd.Y;
        if lenSq > 0.0001 {
            let inv: Float = 1.00 / SqrtF(lenSq);
            fwd.X *= inv;
            fwd.Y *= inv;
        } else {
            fwd.X = 0.00;
            fwd.Y = 1.00;
        }

        let salgadoPos: Vector4 = new Vector4(pPos.X + fwd.X * 1.35, pPos.Y + fwd.Y * 1.35, pPos.Z, 1.00);
        salgadoPos.Z = this.ResolveStudioFloorZ(salgadoPos, pPos.Z);
        let salgadoYaw: Float = this.NormalizeYaw180(player.GetWorldYaw() + 180.00);

        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) && des.IsReady() {
            let npcSpec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
            npcSpec.recordID = t"Character.Icarus_Salgado";
            npcSpec.appearanceName = n"default";
            npcSpec.position = salgadoPos;
            let npcAng: EulerAngles;
            npcAng.Yaw = salgadoYaw;
            npcSpec.orientation = EulerAngles.ToQuat(npcAng);
            npcSpec.persistState = false;
            npcSpec.persistSpawn = false;
            npcSpec.alwaysSpawned = true;
            npcSpec.spawnInView = true;
            npcSpec.active = true;
            npcSpec.tags = [n"IcarusNPC", n"IcarusStudioSalgado"];
            this.m_salgadoId = des.CreateEntity(npcSpec);

            let wsSpec: ref<DynamicEntitySpec> = new DynamicEntitySpec();
            wsSpec.templatePath = r"project_icarus\\entities\\icarus_ws_salgado.ent";
            wsSpec.position = salgadoPos;
            wsSpec.orientation = EulerAngles.ToQuat(npcAng);
            wsSpec.persistState = false;
            wsSpec.persistSpawn = false;
            wsSpec.alwaysSpawned = true;
            wsSpec.spawnInView = true;
            wsSpec.active = true;
            wsSpec.tags = [n"IcarusWorkspot", n"IcarusStudioWS"];
            this.m_anchorId = des.CreateEntity(wsSpec);
        }

        let ses: ref<StaticEntitySystem> = GameInstance.GetStaticEntitySystem();
        if IsDefined(ses) && ses.IsReady() {
            let lightSpec: ref<StaticEntitySpec> = new StaticEntitySpec();
            lightSpec.templatePath = r"project_icarus\\entities\\icarus_holo_record_lights.ent";
            lightSpec.position = salgadoPos;
            let lightAng: EulerAngles;
            lightAng.Yaw = salgadoYaw;
            lightSpec.orientation = EulerAngles.ToQuat(lightAng);
            lightSpec.attached = true;
            lightSpec.tags = [n"IcarusProp", n"IcarusStudioLights"];
            this.m_lightsId = ses.SpawnEntity(lightSpec);
        }

        this.m_studioActive = true;
        this.m_studioState = 1;
        this.EnsureStudioUnblurredAndLive();
        this.SetStudioCrosshairHidden(true);
        this.ScheduleStudioTick(this.m_studioToken, 0.25);
    }

    public final func StopSalgadoStudio() -> Void {
        this.m_studioActive = false;
        this.m_studioState = 0;
        this.m_studioToken += 1;
        this.m_takeToken += 1;
        this.ApplySalgadoLipSync(0, 1, 1, 0.00);
        this.DespawnStudioEntities();
        this.SetStudioCrosshairHidden(false);
    }

    public final func PlayStudioFullTake(delaySec: Float) -> Void {
        if !this.m_studioActive {
            this.StartSalgadoStudio();
        }
        this.m_takeToken += 1;
        let cb: ref<IcarusStudioSequenceCallback> = new IcarusStudioSequenceCallback();
        cb.system = this;
        cb.token = this.m_takeToken;
        cb.phase = 1;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, MaxF(0.10, delaySec), false);
    }

    public final func PlayStudioTalkOnly() -> Void {
        let justStarted: Bool = false;
        if !this.m_studioActive {
            this.StartSalgadoStudio();
            justStarted = true;
        }
        this.m_takeToken += 1;
        if justStarted {
            let cb: ref<IcarusStudioSequenceCallback> = new IcarusStudioSequenceCallback();
            cb.system = this;
            cb.token = this.m_takeToken;
            cb.phase = 3; // Talk only (without auto-switching to idle after 14s)
            GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, 0.45, false);
        } else {
            this.BeginSalgadoSpeaking(this.m_takeToken, false);
        }
    }

    public final func PlayStudioIdleOnly() -> Void {
        if !this.m_studioActive {
            return;
        }
        this.m_takeToken += 1;
        this.BeginSalgadoSilentIdle();
    }

    public final func ExecuteStudioSequencePhase(token: Int32, phase: Int32) -> Void {
        if !this.m_studioActive || token != this.m_takeToken {
            return;
        }
        if phase == 1 {
            this.BeginSalgadoSpeaking(token, true);
        } else if phase == 2 {
            this.BeginSalgadoSilentIdle();
        } else if phase == 3 {
            this.BeginSalgadoSpeaking(token, false);
        }
    }

    public final func ExecuteStudioGesture(token: Int32, entryId: Int32) -> Void {
        if !this.m_studioActive || token != this.m_takeToken || entryId <= 0 {
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !EntityID.IsDefined(this.m_salgadoId) || !des.IsSpawned(this.m_salgadoId) {
            return;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(this.m_salgadoId) as NPCPuppet;
        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
        if IsDefined(npc) && !npc.IsDead() && IsDefined(ws) && ws.IsActorInWorkspot(npc) {
            ws.SendJumpCommandEnt(npc, entryId, false);
        }
    }

    private final func BeginSalgadoSpeaking(token: Int32, scheduleIdleAfter: Bool) -> Void {
        this.EnsureStudioUnblurredAndLive();
        this.SetStudioCrosshairHidden(true);
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(this.GetGameInstance()).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            this.EnsureSalgadoInWorkspot(player);
        }

        this.m_studioState = 2;
        this.m_lipSlot = (this.m_lipSlot == 1) ? 2 : 1;
        this.m_nextClip = (this.m_nextClip == 1) ? 2 : 1;
        this.ApplySalgadoLipSync(this.m_lipSlot, 1, this.m_nextClip, 1.00);

        this.ScheduleGesture(token, 22, 0.60); // talk__02
        this.ScheduleGesture(token, 23, 3.30); // describe_front__01
        this.ScheduleGesture(token, 27, 6.10); // nod__respectful__01
        this.ScheduleGesture(token, 24, 8.90); // describe_left__01
        this.ScheduleGesture(token, 31, 11.50); // shrug__01

        if scheduleIdleAfter {
            let idleCb: ref<IcarusStudioSequenceCallback> = new IcarusStudioSequenceCallback();
            idleCb.system = this;
            idleCb.token = token;
            idleCb.phase = 2;
            GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(idleCb, 14.00, false);
        }
    }

    private final func BeginSalgadoSilentIdle() -> Void {
        this.m_studioState = 3;
        this.ApplySalgadoLipSync(0, 1, 1, 0.00);
        let game: GameInstance = this.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) && EntityID.IsDefined(this.m_salgadoId) && des.IsSpawned(this.m_salgadoId) {
            let npc: ref<NPCPuppet> = des.GetEntity(this.m_salgadoId) as NPCPuppet;
            let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
            if IsDefined(npc) && !npc.IsDead() && IsDefined(ws) && ws.IsActorInWorkspot(npc) {
                ws.SendJumpCommandEnt(npc, 4, false);
            }
        }
    }

    private final func ScheduleGesture(token: Int32, entryId: Int32, delaySec: Float) -> Void {
        let cb: ref<IcarusStudioGestureCallback> = new IcarusStudioGestureCallback();
        cb.system = this;
        cb.token = token;
        cb.entryId = entryId;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, delaySec, false);
    }

    private final func ApplySalgadoLipSync(slot: Int32, bank: Int32, clip: Int32, weight: Float) -> Void {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !EntityID.IsDefined(this.m_salgadoId) || !des.IsSpawned(this.m_salgadoId) {
            return;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(this.m_salgadoId) as NPCPuppet;
        if !IsDefined(npc) || npc.IsDead() {
            return;
        }
        let feat: ref<AnimFeature_IcarusLipSync> = new AnimFeature_IcarusLipSync();
        feat.slot = slot;
        feat.bank = bank;
        feat.clip = clip;
        feat.weight = weight;
        AnimationControllerComponent.ApplyFeatureToReplicate(npc, n"IcarusLipSync", feat);
    }

    private final func ScheduleStudioTick(token: Int32, delaySec: Float) -> Void {
        let cb: ref<IcarusStudioTickCallback> = new IcarusStudioTickCallback();
        cb.system = this;
        cb.token = token;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, delaySec, false);
    }

    public final func OnStudioTick(token: Int32) -> Void {
        if !this.m_studioActive || token != this.m_studioToken {
            return;
        }
        this.EnsureStudioUnblurredAndLive();
        this.SetStudioCrosshairHidden(true);
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(this.GetGameInstance()).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            this.EnsureSalgadoInWorkspot(player);
        }
        this.ScheduleStudioTick(token, 0.25);
    }

    private final func EnsureSalgadoInWorkspot(player: ref<PlayerPuppet>) -> Void {
        if !EntityID.IsDefined(this.m_salgadoId) || !EntityID.IsDefined(this.m_anchorId) {
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if !IsDefined(des) || !des.IsSpawned(this.m_salgadoId) || !des.IsSpawned(this.m_anchorId) {
            return;
        }
        let npc: ref<NPCPuppet> = des.GetEntity(this.m_salgadoId) as NPCPuppet;
        let anchor: ref<GameObject> = des.GetEntity(this.m_anchorId) as GameObject;
        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(game);
        if !IsDefined(npc) || npc.IsDead() || !IsDefined(anchor) || !IsDefined(ws) {
            return;
        }

        let gms: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
        if IsDefined(gms) {
            gms.AddGodMode(this.m_salgadoId, gameGodModeType.Immortal, n"ProjectIcarus");
        }
        npc.IcarusDisableVanillaInteraction();

        if ws.IsActorInWorkspot(npc) {
            if IsDefined(player) && !IsDefined(this.m_lookAtEvt) {
                this.ApplySalgadoLookAt(npc, player);
            }
            return;
        }

        NPCPuppet.ChangeHighLevelState(npc, gamedataNPCHighLevelState.Relaxed);
        NPCPuppet.ChangeStanceState(npc, gamedataNPCStanceState.Stand);

        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let interval: Float = this.m_wsAttempts <= 5 ? 0.45 : 2.50;
        if (nowSim - this.m_wsLastTryAt) < interval {
            return;
        }
        let tier: Int32 = (this.m_wsAttempts % 3) + 1;
        if tier == 1 {
            ws.PlayInDeviceSimple(anchor, npc, false, n"workspot", n"None", n"None", 0.00, WorkspotSlidingBehaviour.PlayAtResourcePosition);
        } else if tier == 2 {
            ws.PlayInDevice(anchor, npc, n"lockedCamera", n"workspot", n"None", n"None", 0.00, WorkspotSlidingBehaviour.PlayAtResourcePosition);
        } else {
            ws.PlayNpcInWorkspot(npc, anchor, anchor, n"workspot", n"None", 0.00);
        }
        this.m_wsAttempts += 1;
        this.m_wsLastTryAt = nowSim;
    }

    private final func ApplySalgadoLookAt(npc: ref<NPCPuppet>, player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(npc) || !IsDefined(player) || npc.IsDead() {
            return;
        }
        if IsDefined(this.m_lookAtEvt) {
            LookAtRemoveEvent.QueueRemoveLookatEvent(npc, this.m_lookAtEvt);
            this.m_lookAtEvt = null;
        }
        let lookEvt: ref<LookAtAddEvent> = new LookAtAddEvent();
        lookEvt.SetEntityTarget(player, n"pla_default_tgt", new Vector4(0.00, 0.00, 0.00, 0.00));
        lookEvt.SetStyle(animLookAtStyle.Normal);
        lookEvt.request.limits.softLimitDegrees = 360.00;
        lookEvt.request.limits.hardLimitDegrees = 270.00;
        lookEvt.request.limits.backLimitDegrees = 210.00;
        lookEvt.request.limits.hardLimitDistance = GetLookAtLimitDistanceValue(animLookAtLimitDistanceType.None);
        lookEvt.request.calculatePositionInParentSpace = true;
        lookEvt.bodyPart = n"Eyes";
        let parts: array<LookAtPartRequest>;
        let headReq: LookAtPartRequest;
        headReq.partName = n"Head";
        headReq.weight = 0.85;
        headReq.suppress = 0.72;
        headReq.mode = 0;
        ArrayPush(parts, headReq);
        let chestReq: LookAtPartRequest;
        chestReq.partName = n"Chest";
        chestReq.weight = 0.40;
        chestReq.suppress = 0.65;
        chestReq.mode = 0;
        ArrayPush(parts, chestReq);
        lookEvt.SetAdditionalPartsArray(parts);
        npc.QueueEvent(lookEvt);
        this.m_lookAtEvt = lookEvt;
    }
}

@addMethod(NPCPuppet)
public final func IcarusDisableVanillaInteraction() -> Void {
    if IsDefined(this.m_interactionComponent) {
        this.m_interactionComponent.Toggle(false);
    }
    let ic: ref<IComponent> = this.FindComponentByName(n"interactions");
    if IsDefined(ic) {
        ic.Toggle(false);
    }
}

@wrapMethod(GameObject)
public final static func PlayVoiceOver(
    self: ref<GameObject>,
    voName: CName,
    debugInitialContext: CName,
    opt delay: Float,
    opt answeringEntityID: EntityID,
    opt canPlayInVehicle: Bool
) -> DelayID {
    if IsDefined(self) {
        let des: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
        if IsDefined(des) && (des.IsTagged(self.GetEntityID(), n"IcarusNPC") || des.IsTagged(self.GetEntityID(), n"IcarusStudioSalgado")) {
            return GetInvalidDelayID();
        }
    }
    return wrappedMethod(self, voName, debugInitialContext, delay, answeringEntityID, canPlayInVehicle);
}

@wrapMethod(gameuiCrosshairContainerController)
protected cb func OnInitialize() -> Bool {
    let ok: Bool = wrappedMethod();
    let player: ref<GameObject> = this.GetPlayerControlledObject();
    if IsDefined(player) {
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(player.GetGame());
        if IsDefined(studio) {
            studio.RegisterCrosshairController(this);
            if studio.IsStudioActive() {
                let rootW: wref<inkWidget> = this.GetRootWidget();
                if IsDefined(rootW) {
                    rootW.SetVisible(false);
                }
            }
        }
    }
    return ok;
}

@wrapMethod(CrosshairGameControllerPersistentDot)
protected cb func OnInitialize() -> Bool {
    let ok: Bool = wrappedMethod();
    let player: ref<GameObject> = this.GetPlayerControlledObject();
    if IsDefined(player) {
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(player.GetGame());
        if IsDefined(studio) {
            studio.RegisterPersistentDotController(this);
            if studio.IsStudioActive() {
                let rootW: wref<inkWidget> = this.GetRootWidget();
                if IsDefined(rootW) {
                    rootW.SetVisible(false);
                }
            }
        }
    }
    return ok;
}
