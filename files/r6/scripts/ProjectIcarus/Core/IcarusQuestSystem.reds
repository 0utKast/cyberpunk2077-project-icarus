// Proyecto Ícaro (Project Icarus) — Motor de Misión, Videollamadas .bk2, Subtítulos y Diálogos
// Preámbulo (0.0 — La Llamada del Fantasma de 2022): Dr. Tomás Salgado + V
// 100% Juego Base 2.x (0 ep1), compatible con Untrack Quest Ultimate (#6328) y guarda SceneTier == 1.

module ProjectIcarus

import Codeware.Localization.*
import Codeware.UI.*

// ---------------------------------------------------------------------------
// Servicio de Ciclo de Sesión (Guarda Session/Ready + 150 ms)
// ---------------------------------------------------------------------------

public class IcarusSessionService extends ScriptableService {
    private let m_sessionReady: Bool;

    public static func IsSessionReady() -> Bool {
        let svc: ref<IcarusSessionService> = GameInstance.GetScriptableServiceContainer().GetService(n"ProjectIcarus.IcarusSessionService") as IcarusSessionService;
        return IsDefined(svc) && svc.m_sessionReady;
    }

    private cb func OnLoad() -> Void {
        this.m_sessionReady = false;
        let cbSys: ref<CallbackSystem> = GameInstance.GetCallbackSystem();
        cbSys.RegisterCallback(n"Session/BeforeStart", this, n"OnSessionEvent");
        cbSys.RegisterCallback(n"Session/Start", this, n"OnSessionEvent");
        cbSys.RegisterCallback(n"Session/Ready", this, n"OnSessionEvent");
        cbSys.RegisterCallback(n"Session/BeforeEnd", this, n"OnSessionEvent");
        cbSys.RegisterCallback(n"Session/End", this, n"OnSessionEvent");
    }

    private cb func OnSessionEvent(event: ref<GameSessionEvent>) -> Void {
        if event.IsPreGame() {
            this.m_sessionReady = false;
            return;
        }
        let name: CName = event.GetEventName();
        if Equals(name, n"Session/Ready") {
            this.m_sessionReady = true;
        } else if Equals(name, n"Session/BeforeStart") || Equals(name, n"Session/Start") || Equals(name, n"Session/BeforeEnd") || Equals(name, n"Session/End") {
            this.m_sessionReady = false;
        }
    }
}

// ---------------------------------------------------------------------------
// Callbacks Diferidos y Estructuras de Secuencia
// ---------------------------------------------------------------------------

public class IcarusQuestSpeechStep {
    public let eventName: CName;
    public let speakerTag: CName;
    public let speakerName: CName;
    public let fallbackDuration: Float;
    public let lipSyncClipId: Int32;
}

public class IcarusQuestTickCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnQuestTick();
        }
    }
}

public class IcarusHoloFadeCallback extends DelayCallback {
    public let ctrl: wref<HudPhoneAvatarController>;
    public let token: Int32;

    public func Call() -> Void {
        if IsDefined(this.ctrl) {
            this.ctrl.OnIcarusHoloFadeTick(this.token);
        }
    }
}

public class IcarusAltLimboFadeCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let token: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnAltLimboFadeTick(this.token);
        }
    }
}

public class IcarusAudioSyncCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.ExecuteDelayedAudioSync();
        }
    }
}

public class IcarusCallAnswerCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let contactName: CName;
    public let callToken: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.AnswerIncomingCallInternal(this.contactName, this.callToken, false);
        }
    }
}

public class IcarusSpeechSeqCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let token: Int32;
    public let nextIndex: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.AdvanceSpeechSequence(this.token, this.nextIndex);
        }
    }
}

public class IcarusSpeechSubtitleCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let token: Int32;
    public let nextPageIndex: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.AdvanceSpeechSubtitlePage(this.token, this.nextPageIndex);
        }
    }
}

public class IcarusFlushDeferredCallsCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.FlushDeferredVanillaCalls();
        }
    }
}

public class IcarusMappinData extends MappinScriptData {
}

public class IcarusLipSyncCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let token: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnLipSyncTick(this.token);
        }
    }
}

public class IcarusBodyBeatCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let token: Int32;
    public let entityId: EntityID;
    public let entryId: Int32;
    public let allowInstant: Bool;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnBodyBeatTick(this.token, this.entityId, this.entryId, this.allowInstant);
        }
    }
}

public class IcarusWorldMapTrackCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnDeferredWorldMapAutoTrack();
        }
    }
}

public class IcarusWorkshopTeleportCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let token: Int32;
    public let intoWorkshop: Bool;
    public let attempt: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnWorkshopTeleportPrewarmTick(this.token, this.intoWorkshop, this.attempt);
        }
    }
}

public class IcarusArchiveTeleportCallback extends DelayCallback {
    public let system: wref<IcarusQuestSystem>;
    public let token: Int32;
    public let intoArchive: Bool;
    public let attempt: Int32;

    public func Call() -> Void {
        if IsDefined(this.system) {
            this.system.OnArchiveTeleportPrewarmTick(this.token, this.intoArchive, this.attempt);
        }
    }
}

// ---------------------------------------------------------------------------
// Sistema Central de Campaña (IcarusQuestSystem)
// ---------------------------------------------------------------------------

public class IcarusQuestSystem extends ScriptableSystem {
    private let m_tickScheduled: Bool;
    private let m_spawnGraceEnded: Bool;
    private let m_sessionReadyTicks: Int32;
    private let m_autoCallTimer: Float;
    private let m_audioSyncedForSession: Bool;

    // Holollamada activa de Salgado
    private let m_holoCallActive: Bool;
    private let m_activeCallPendingPickup: Bool;
    private let m_activeCallToken: Int32;
    private let m_activeCallContact: CName;
    private let m_salgadoCallSpeaking: Bool;
    private let m_phoneAvatarCtrl: wref<HudPhoneAvatarController>;
    private let m_vanillaCallCooldownUntil: Float;
    private let m_deferredVanillaCalls: array<ref<questTriggerCallRequest>>;
    private let m_flushingDeferredCalls: Bool;

    // Reproducción de voz y subtítulos paginados
    private let m_speechToken: Int32;
    private let m_speechSeqDelayId: DelayID;
    private let m_speechSteps: array<ref<IcarusQuestSpeechStep>>;
    private let m_speechCurrentIdx: Int32;
    private let m_speechActionOnComplete: Int32; // 1 = abrir hub Preámbulo, 2 = completar Preámbulo
    private let m_isPlayingDialogueSequence: Bool;
    private let m_speechAllowManualSkip: Bool;
    private let m_speechSkipBlockedUntil: Float;
    private let m_flightActiveLastAt: Float;
    private let m_skipHintVisible: Bool;
    private let m_currentPlayingEvent: CName;
    private let m_currentPlayingEntity: EntityID;
    private let m_currentPlayingSpeaker: CName;
    private let m_currentPlayingBackend: Int32;
    private let m_currentPlayingVariant: CName;

    private let m_speechSubtitleToken: Int32;
    private let m_speechSubtitleSeq: Uint64;
    private let m_activeSpeechSubtitleCruid: CRUID;
    private let m_hasActiveSpeechSubtitle: Bool;
    private let m_speechSubtitlePages: array<String>;
    private let m_speechSubtitlePageDurs: array<Float>;
    private let m_speechSubCurrentPageIdx: Int32;
    private let m_speechSubDelayId: DelayID;
    private let m_speechSubtitleSpeakerObj: wref<GameObject>;
    private let m_speechSubtitleSpeakerName: String;
    private let m_speechSubExpectedDur: Float;

    // Diálogos nativos (Hub azul/amarillo)
    private let m_dialogWidgetCtrl: wref<dialogWidgetGameController>;
    private let m_subtitlesCtrl: wref<SubtitlesGameController>;
    private let m_dialogActive: Bool;
    private let m_dialogConfirmArmed: Bool;
    private let m_dialogHubSeqId: Int32;
    private let m_dialogSelectedIdx: Int32;
    private let m_dialogOptionIds: array<Int32>;
    private let m_dialogOptionCount: Int32;
    private let m_dialogOwnerTag: CName;
    private let m_dialogOpenedAt: Float;
    private let m_lastDialogNavAt: Float;
    private let m_cachedDialogHubs: DialogChoiceHubs;

    // Overlay fullscreen del Ciberespacio de Alt (.bk2 Escena 2.2B)
    private let m_altLimboActive: Bool;
    private let m_altLimboFadeToken: Int32;
    private let m_altLimboAlpha: Float;
    private let m_altLimboTargetAlpha: Float;
    private let m_altLimboPausedForMenu: Bool;
    private let m_altLimboOverlay: ref<inkCanvas>;
    private let m_altLimboVideo: ref<inkVideo>;
    private let m_altLimboBannerText: ref<inkText>;
    private let m_altLimboBannerHideAt: Float;
    private let m_limboHiddenHudWidgets: array<wref<inkWidget>>;
    private let m_limboRestrictionsApplied: Bool;

    // Módulos de Actos y Escenas en Vivo
    private let m_act01: ref<IcarusAct01Handler>;
    private let m_act01Archive: ref<IcarusAct01ArchiveHandler>;
    private let m_act02Ines: ref<IcarusAct02InesHandler>;
    private let m_act02Substation: ref<IcarusAct02SubstationHandler>;
    private let m_act02Takeoff: ref<IcarusAct02TakeoffHandler>;
    private let m_act03: ref<IcarusAct03Handler>;
    private let m_act04: ref<IcarusAct04Handler>;
    private let m_act05: ref<IcarusAct05Handler>;

    // Interacción nativa [F] en el mundo
    private let m_interactionShown: Bool;
    private let m_interactionKind: Int32;
    private let m_interactionGuardUntil: Float;

    // Marcador dinámico GPS de misión y sincronización de pines .journal
    private let m_mappinId: NewMappinID;
    private let m_hasMappin: Bool;
    private let m_isRegisteringMappin: Bool;
    private let m_mappinStageTag: Int32;
    private let m_mappinTitle: String;
    private let m_mappinDesc: String;
    private let m_journalPinSyncedTag: Int32;
    private let m_journalPinRetryTicks: Int32;
    private let m_activeWorldMap: wref<WorldMapMenuGameController>;
    private let m_activeMapPinCtrl: wref<BaseWorldMapMappinController>;
    private let m_worldMapReady: Bool;

    // Lip-sync JALI 30 FPS y coreografía de gestos en NPCs
    private let m_lipSyncToken: Int32;
    private let m_lipSyncSlot: Int32;
    private let m_lipSyncEntityId: EntityID;
    private let m_lipSyncSpeakerTag: CName;
    private let m_lipSyncStartedAt: Float;
    private let m_lipSyncRemaining: Float;
    private let m_lipSyncActiveClip: Int32;
    private let m_bodyBeatToken: Int32;

    public static func GetInstance(game: GameInstance) -> ref<IcarusQuestSystem> {
        return GameInstance.GetScriptableSystemsContainer(game).Get(n"ProjectIcarus.IcarusQuestSystem") as IcarusQuestSystem;
    }

    private func OnAttach() -> Void {
        this.m_tickScheduled = false;
        this.m_spawnGraceEnded = false;
        this.m_sessionReadyTicks = 0;
        this.m_autoCallTimer = 0.00;
        this.m_audioSyncedForSession = false;
        this.m_dialogHubSeqId = -984110;
        this.m_speechSeqDelayId = GetInvalidDelayID();
        this.m_speechSubDelayId = GetInvalidDelayID();
        this.m_speechSubtitleSeq = 0ul;
        this.m_currentPlayingEvent = n"None";
        this.m_currentPlayingSpeaker = n"None";
        this.m_currentPlayingVariant = n"None";
        this.m_activeCallContact = n"None";
        this.m_dialogOwnerTag = n"None";
        this.m_interactionShown = false;
        this.m_interactionKind = 0;
        this.m_interactionGuardUntil = 0.00;
        this.m_flightActiveLastAt = -10.00;
        this.m_hasMappin = false;
        this.m_isRegisteringMappin = false;
        this.m_mappinStageTag = -1;
        this.m_journalPinSyncedTag = 0;
        this.m_journalPinRetryTicks = 0;
        this.m_worldMapReady = false;
        this.m_lipSyncToken = 0;
        this.m_lipSyncSlot = 0;
        this.m_lipSyncSpeakerTag = n"None";
        this.m_lipSyncActiveClip = 0;
        this.m_bodyBeatToken = 0;
        this.m_altLimboActive = false;
        this.m_altLimboFadeToken = 0;
        this.m_altLimboAlpha = 0.00;
        this.m_altLimboTargetAlpha = 0.00;
        this.m_altLimboPausedForMenu = false;
        this.m_altLimboBannerHideAt = 0.00;
        this.m_limboRestrictionsApplied = false;
        this.m_act01 = new IcarusAct01Handler();
        this.m_act01.Initialize(this);
        this.m_act01Archive = new IcarusAct01ArchiveHandler();
        this.m_act01Archive.Initialize(this);
        this.m_act02Ines = new IcarusAct02InesHandler();
        this.m_act02Ines.Initialize(this);
        this.m_act02Substation = new IcarusAct02SubstationHandler();
        this.m_act02Substation.Initialize(this);
        this.m_act02Takeoff = new IcarusAct02TakeoffHandler();
        this.m_act02Takeoff.Initialize(this);
        this.m_act03 = new IcarusAct03Handler();
        this.m_act03.Initialize(this);
        this.m_act04 = new IcarusAct04Handler();
        this.m_act04.Initialize(this);
        this.m_act05 = new IcarusAct05Handler();
        this.m_act05.Initialize(this);
        this.ScheduleQuestTick(0.60);
    }

    private func OnDetach() -> Void {
        this.m_tickScheduled = false;
        this.m_speechToken += 1;
        this.m_speechSubtitleToken += 1;
        this.m_holoCallActive = false;
        this.m_activeCallPendingPickup = false;
        this.m_dialogActive = false;
        this.m_isPlayingDialogueSequence = false;
        this.ClearMappin();
        this.m_journalPinSyncedTag = 0;
        this.m_journalPinRetryTicks = 0;
        this.HideWorldInteraction();
        this.HideAltLimboVideoOverlay(true);
        this.StopNpcLipSyncInternal(true);
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        this.m_phoneAvatarCtrl = null;
        this.m_dialogWidgetCtrl = null;
        this.m_subtitlesCtrl = null;
        this.m_altLimboOverlay = null;
        this.m_altLimboVideo = null;
        this.m_altLimboBannerText = null;
        ArrayClear(this.m_limboHiddenHudWidgets);
        this.m_activeWorldMap = null;
        this.m_activeMapPinCtrl = null;
        this.m_worldMapReady = false;
    }

    private func OnRestored(saveVersion: Int32, gameVersion: Int32) -> Void {
        this.m_tickScheduled = false;
        this.m_spawnGraceEnded = false;
        this.m_sessionReadyTicks = 0;
        this.m_audioSyncedForSession = false;
        this.m_holoCallActive = false;
        this.m_activeCallPendingPickup = false;
        this.m_activeCallContact = n"None";
        this.m_salgadoCallSpeaking = false;
        this.m_dialogActive = false;
        this.m_isPlayingDialogueSequence = false;
        this.m_autoCallTimer = 0.00;
        this.m_speechToken += 1;
        this.m_speechSubtitleToken += 1;
        this.m_interactionGuardUntil = 0.00;
        this.m_speechSkipBlockedUntil = 0.00;
        this.m_flightActiveLastAt = -10.00;
        this.ClearMappin();
        this.m_journalPinSyncedTag = 0;
        this.m_journalPinRetryTicks = 0;
        this.HideWorldInteraction();
        this.HideAltLimboVideoOverlay(true);
        this.StopNpcLipSyncInternal(true);
        this.m_phoneAvatarCtrl = null;
        this.m_dialogWidgetCtrl = null;
        this.m_subtitlesCtrl = null;
        this.m_altLimboOverlay = null;
        this.m_altLimboVideo = null;
        this.m_altLimboBannerText = null;
        ArrayClear(this.m_limboHiddenHudWidgets);
        this.m_activeWorldMap = null;
        this.m_activeMapPinCtrl = null;
        this.m_worldMapReady = false;
        if !IsDefined(this.m_act01) {
            this.m_act01 = new IcarusAct01Handler();
            this.m_act01.Initialize(this);
        } else {
            this.m_act01.OnSaveRestored();
        }
        if !IsDefined(this.m_act01Archive) {
            this.m_act01Archive = new IcarusAct01ArchiveHandler();
            this.m_act01Archive.Initialize(this);
        } else {
            this.m_act01Archive.OnSaveRestored();
        }
        if !IsDefined(this.m_act02Ines) {
            this.m_act02Ines = new IcarusAct02InesHandler();
            this.m_act02Ines.Initialize(this);
        } else {
            this.m_act02Ines.OnSaveRestored();
        }
        if !IsDefined(this.m_act02Substation) {
            this.m_act02Substation = new IcarusAct02SubstationHandler();
            this.m_act02Substation.Initialize(this);
        } else {
            this.m_act02Substation.OnSaveRestored();
        }
        if !IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff = new IcarusAct02TakeoffHandler();
            this.m_act02Takeoff.Initialize(this);
        } else {
            this.m_act02Takeoff.OnSaveRestored();
        }
        if !IsDefined(this.m_act03) {
            this.m_act03 = new IcarusAct03Handler();
            this.m_act03.Initialize(this);
        } else {
            this.m_act03.OnSaveRestored();
        }
        if !IsDefined(this.m_act04) {
            this.m_act04 = new IcarusAct04Handler();
            this.m_act04.Initialize(this);
        } else {
            this.m_act04.OnSaveRestored();
        }
        if !IsDefined(this.m_act05) {
            this.m_act05 = new IcarusAct05Handler();
            this.m_act05.Initialize(this);
        } else {
            this.m_act05.OnSaveRestored();
        }
        this.ScheduleQuestTick(0.60);
    }

    public final func OnPlayerSpawnGraceEnded() -> Void {
        this.m_spawnGraceEnded = true;
        this.m_audioSyncedForSession = false;
        let syncCb: ref<IcarusAudioSyncCallback> = new IcarusAudioSyncCallback();
        syncCb.system = this;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(syncCb, 0.18, false);
        this.ScheduleQuestTick(0.35);
    }

    public final func ExecuteDelayedAudioSync() -> Void {
        if !IcarusSessionService.IsSessionReady() {
            let retryCb: ref<IcarusAudioSyncCallback> = new IcarusAudioSyncCallback();
            retryCb.system = this;
            GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(retryCb, 0.15, false);
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        let locSys: ref<LocalizationSystem> = LocalizationSystem.GetInstance(game);
        if IsDefined(locSys) {
            locSys.QueueRequest(UpdateLocaleRequest.Create(n"VoiceOver"));
            locSys.QueueRequest(UpdateLocaleRequest.Create(n"Subtitles"));
            locSys.QueueRequest(UpdateGenderRequest.Create());
        }
        IcarusAudioBridge.SyncBackendState(game, true);
        this.m_audioSyncedForSession = true;
    }

    private final func ScheduleQuestTick(delaySec: Float) -> Void {
        if this.m_tickScheduled {
            return;
        }
        let cb: ref<IcarusQuestTickCallback> = new IcarusQuestTickCallback();
        cb.system = this;
        this.m_tickScheduled = true;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, delaySec, false);
    }

    public final func OnQuestTick() -> Void {
        this.m_tickScheduled = false;
        let game: GameInstance = this.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) || player.IsReplacer() || !IcarusSessionService.IsSessionReady() {
            this.m_sessionReadyTicks = 0;
            this.ScheduleQuestTick(0.50);
            return;
        }

        let inMenu: Bool = this.IsInSystemOrPauseMenu();
        let freeRoam: Bool = this.IsSceneTierFreeRoam(player);
        if freeRoam && !inMenu {
            if this.m_sessionReadyTicks < 100 {
                this.m_sessionReadyTicks += 1;
            }
            if this.m_sessionReadyTicks >= 3 {
                this.m_spawnGraceEnded = true;
            }
            if this.m_sessionReadyTicks == 1 || this.m_sessionReadyTicks == 3 || this.m_sessionReadyTicks == 7 {
                this.ExecuteDelayedAudioSync();
            }
        }
        if !this.m_audioSyncedForSession {
            this.ExecuteDelayedAudioSync();
        }
        if this.m_dialogActive {
            this.EnsureActiveDialogHubVisible();
        }
        this.SyncAltLimboOverlayInTick();
        let flightProtectSkip: Bool = this.IsFlightInputProtectingSkip();
        if this.m_isPlayingDialogueSequence && this.m_speechAllowManualSkip && !this.m_dialogActive {
            this.SetSkipSpeechHintVisible(!flightProtectSkip);
        }
        if this.IsSalgadoVideocallActive() && IsDefined(this.m_phoneAvatarCtrl) {
            this.m_phoneAvatarCtrl.EnsureIcarusSalgadoHoloVisible(this.m_salgadoCallSpeaking);
        }

        // Disparo automático del Preámbulo tras 6 s de juego libre fuera del Prólogo y del estudio
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(game);
        let studioBusy: Bool = IsDefined(studio) && studio.IsStudioActive();
        if IsDefined(qs) && qs.GetFact(n"icarus_p0_state") == 0 && !this.m_holoCallActive && !studioBusy {
            if this.m_spawnGraceEnded && !inMenu && !this.IsUiBlockingWorldInput() && freeRoam && this.HasReachedNightCityAct1(player) && !this.IsVanillaPhoneBusy() {
                this.m_autoCallTimer += 0.50;
                if this.m_autoCallTimer >= 6.00 {
                    this.StartSalgadoIntroCall();
                }
            } else {
                this.m_autoCallTimer = 0.00;
            }
        }

        let actDelay: Float = 0.50;
        let ready: Bool = this.m_spawnGraceEnded && !inMenu && freeRoam;
        if IsDefined(this.m_act01) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act01.Tick(player, ready));
        }
        if IsDefined(this.m_act01Archive) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act01Archive.Tick(player, ready));
        }
        if IsDefined(this.m_act02Ines) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act02Ines.Tick(player, ready));
        }
        if IsDefined(this.m_act02Substation) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act02Substation.Tick(player, ready));
        }
        if IsDefined(this.m_act02Takeoff) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act02Takeoff.Tick(player, ready));
        }
        if IsDefined(this.m_act03) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act03.Tick(player, ready));
        }
        if IsDefined(this.m_act04) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act04.Tick(player, ready));
        }
        if IsDefined(this.m_act05) && !this.m_holoCallActive && !studioBusy {
            actDelay = MinF(actDelay, this.m_act05.Tick(player, ready));
        }

        let nextDelay: Float = (this.m_holoCallActive || this.m_dialogActive || this.m_isPlayingDialogueSequence) ? 0.18 : MinF(0.50, actDelay);
        this.ScheduleQuestTick(nextDelay);
    }

    // ---------------------------------------------------------------------------
    // Estado, Localización y Guardas de Entorno
    // ---------------------------------------------------------------------------

    public final func GetLoc(key: CName, fallback: String) -> String {
        let txt: String = GetLocalizedTextByKey(key);
        if Equals(txt, "") {
            return fallback;
        }
        return txt;
    }

    public final func GetPreambleStatusText() -> String {
        let game: GameInstance = this.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) {
            return "Esperando partida cargada";
        }
        let st: Int32 = qs.GetFact(n"icarus_p0_state");
        if this.m_holoCallActive {
            return "Videollamada del Dr. Salgado EN CURSO";
        }
        if st >= 20 {
            return "Completado (SMS enviado y mision Acto I abierta)";
        }
        if st > 0 {
            return "En progreso";
        }
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) && this.HasReachedNightCityAct1(player) {
            let rem: Float = MaxF(0.00, 6.00 - this.m_autoCallTimer);
            return "Pendiente (auto-llamada en " + FloatToStringPrec(rem, 1) + " s)";
        }
        return "Esperando fin de prologo / modo libre";
    }

    public final func IsDialogActive() -> Bool = this.m_dialogActive;

    public final func IsOurDialogHubId(hubId: Int32) -> Bool {
        return hubId <= -984110 && hubId >= -984190;
    }

    public final func SetDialogWidgetController(ctrl: wref<dialogWidgetGameController>) -> Void {
        this.m_dialogWidgetCtrl = ctrl;
        if this.m_altLimboActive && IsDefined(ctrl) {
            this.EnsureAltLimboOverlayMounted();
        }
    }

    public final func SetSubtitlesController(ctrl: wref<SubtitlesGameController>) -> Void {
        this.m_subtitlesCtrl = ctrl;
        if this.m_altLimboActive && IsDefined(ctrl) {
            this.EnsureAltLimboOverlayMounted();
        }
    }

    public final func IsAltLimboVideoActive() -> Bool = this.m_altLimboActive;

    public final func IsInSystemOrPauseMenu() -> Bool {
        let sysHandler: wref<inkISystemRequestsHandler> = GameInstance.GetSystemRequestsHandler();
        if IsDefined(sysHandler) && (sysHandler.IsPreGame() || sysHandler.IsGamePaused()) {
            return true;
        }
        let uiSystemBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UI_System);
        return IsDefined(uiSystemBB) && uiSystemBB.GetBool(GetAllBlackboardDefs().UI_System.IsInMenu);
    }

    public final func IsPhoneOverlayOpen() -> Bool {
        let comBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UI_ComDevice);
        if !IsDefined(comBB) {
            return false;
        }
        let comDef: ref<UI_ComDeviceDef> = GetAllBlackboardDefs().UI_ComDevice;
        return comBB.GetBool(comDef.isDisplayingMessage)
            || comBB.GetBool(comDef.ContactsActive)
            || comBB.GetBool(comDef.SmsMessengerActive);
    }

    public final func IsUiBlockingWorldInput() -> Bool {
        return this.IsInSystemOrPauseMenu() || this.IsPhoneOverlayOpen();
    }

    private final func IsSceneTierFreeRoam(player: ref<PlayerPuppet>) -> Bool {
        if !IsDefined(player) {
            return false;
        }
        let psmBB: ref<IBlackboard> = player.GetPlayerStateMachineBlackboard();
        if !IsDefined(psmBB) {
            return false;
        }
        return psmBB.GetInt(GetAllBlackboardDefs().PlayerStateMachine.SceneTier) <= EnumInt(GameplayTier.Tier1_FullGameplay);
    }

    private final func HasReachedNightCityAct1(player: ref<PlayerPuppet>) -> Bool {
        let game: GameInstance = this.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) && qs.GetFact(n"icarus_force_start") > 0 {
            return true;
        }
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if !IsDefined(jm) {
            return false;
        }
        // Acto II / III / Epílogo
        if IsDefined(qs) && qs.GetFact(n"q101_done") > 0 {
            return true;
        }
        let qRes: wref<JournalEntry> = jm.GetEntryByString("quests/main_quest/act_01/q101_resurrection", "gameJournalQuest");
        if IsDefined(qRes) {
            let stRes: gameJournalEntryState = jm.GetEntryState(qRes);
            if Equals(stRes, gameJournalEntryState.Active) || Equals(stRes, gameJournalEntryState.Succeeded) {
                return true;
            }
        }
        let freeRoamQuests: array<String> = [
            "quests/main_quest/prologue/q003_chips",
            "quests/main_quest/prologue/q004_braindance",
            "quests/main_quest/prologue/q005_heist",
            "quests/main_quest/act_01/q003_chips",
            "quests/main_quest/act_01/q004_braindance",
            "quests/main_quest/act_01/q005_heist",
            "quests/main_quest/act_01/q103_afterlife",
            "quests/main_quest/act_01/q104_av",
            "quests/main_quest/act_01/q105_lizzies",
            "quests/main_quest/act_01/q110_voodoo",
            "quests/main_quest/act_01/q112_parade",
            "quests/main_quest/act_01/q115_afterlife",
            "quests/main_quest/epilogue/q201_space"
        ];
        for qp in freeRoamQuests {
            let qe: wref<JournalEntry> = jm.GetEntryByString(qp, "gameJournalQuest");
            if IsDefined(qe) {
                let st: gameJournalEntryState = jm.GetEntryState(qe);
                if Equals(st, gameJournalEntryState.Active) || Equals(st, gameJournalEntryState.Succeeded) {
                    return true;
                }
            }
        }
        // Acto I Watson libre tras completar rescate/despertar de q001
        if IsDefined(qs) && (qs.GetFact(n"q001_done") > 0 || qs.GetFact(n"q001_01_wakeup_done") > 0) {
            return true;
        }
        let qRescue: wref<JournalEntry> = jm.GetEntryByString("quests/main_quest/prologue/q001_01_rescue", "gameJournalQuest");
        if IsDefined(qRescue) && Equals(jm.GetEntryState(qRescue), gameJournalEntryState.Succeeded) {
            return true;
        }
        if IsDefined(qs) && qs.GetFact(n"q000_done") > 0 && IsDefined(player) && !player.IsReplacer() {
            let statsSys: ref<StatsSystem> = GameInstance.GetStatsSystem(game);
            if IsDefined(statsSys) {
                let playerLevel: Int32 = RoundF(statsSys.GetStatValue(Cast<StatsObjectID>(player.GetEntityID()), gamedataStatType.Level));
                if playerLevel >= 2 {
                    return true;
                }
            }
        }
        return false;
    }

    // ---------------------------------------------------------------------------
    // Holollamada del Preámbulo (Dr. Tomás Salgado)
    // ---------------------------------------------------------------------------

    public final func IsSalgadoVideocallActive() -> Bool {
        return this.m_holoCallActive && Equals(this.m_activeCallContact, n"icarus_salgado");
    }

    public final func RegisterPhoneAvatarController(ctrl: wref<HudPhoneAvatarController>) -> Void {
        this.m_phoneAvatarCtrl = ctrl;
    }

    public final func IsSalgadoCurrentlySpeakingInCall() -> Bool {
        return this.m_salgadoCallSpeaking;
    }

    public final func SetSalgadoCallSpeakingState(isSpeaking: Bool) -> Void {
        this.m_salgadoCallSpeaking = isSpeaking;
        if this.IsSalgadoVideocallActive() && IsDefined(this.m_phoneAvatarCtrl) {
            this.m_phoneAvatarCtrl.SetIcarusSalgadoHoloSpeaking(isSpeaking);
        }
    }

    public final func IsVanillaPhoneBusy() -> Bool {
        let game: GameInstance = this.GetGameInstance();
        let simNow: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        if simNow < this.m_vanillaCallCooldownUntil {
            return true;
        }
        let bb: ref<IBlackboard> = GameInstance.GetBlackboardSystem(game).Get(GetAllBlackboardDefs().UI_ComDevice);
        if IsDefined(bb) {
            let info: PhoneCallInformation = FromVariant<PhoneCallInformation>(bb.GetVariant(GetAllBlackboardDefs().UI_ComDevice.PhoneCallInformation));
            if IsNameValid(info.contactName) && NotEquals(info.contactName, n"icarus_salgado") {
                if Equals(info.callPhase, questPhoneCallPhase.IncomingCall) || Equals(info.callPhase, questPhoneCallPhase.StartCall) {
                    return true;
                }
            }
        }
        return false;
    }

    public final func ShouldDeferVanillaCall(request: ref<questTriggerCallRequest>) -> Bool {
        if this.m_flushingDeferredCalls || !IsDefined(request) {
            return false;
        }
        let contactName: CName;
        if IsNameValid(request.caller) && NotEquals(request.caller, n"player") && NotEquals(request.caller, n"Player") {
            contactName = request.caller;
        } else if IsNameValid(request.addressee) && NotEquals(request.addressee, n"player") && NotEquals(request.addressee, n"Player") {
            contactName = request.addressee;
        }
        if !IsNameValid(contactName) || Equals(contactName, n"icarus_salgado") {
            return false;
        }
        if this.IsSalgadoVideocallActive() {
            if Equals(request.callPhase, questPhoneCallPhase.EndCall) || Equals(request.callPhase, questPhoneCallPhase.Undefined) {
                return true;
            }
            if Equals(request.callPhase, questPhoneCallPhase.IncomingCall) || Equals(request.callPhase, questPhoneCallPhase.StartCall) {
                ArrayPush(this.m_deferredVanillaCalls, request);
                return true;
            }
        }
        return false;
    }

    public final func FlushDeferredVanillaCalls() -> Void {
        if ArraySize(this.m_deferredVanillaCalls) == 0 {
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        if this.IsSalgadoVideocallActive() || this.IsVanillaPhoneBusy() {
            let retryCb: ref<IcarusFlushDeferredCallsCallback> = new IcarusFlushDeferredCallsCallback();
            retryCb.system = this;
            GameInstance.GetDelaySystem(game).DelayCallback(retryCb, 2.00, false);
            return;
        }
        let req: ref<questTriggerCallRequest> = this.m_deferredVanillaCalls[0];
        ArrayErase(this.m_deferredVanillaCalls, 0);
        if IsDefined(req) {
            this.m_flushingDeferredCalls = true;
            GameInstance.GetScriptableSystemsContainer(game).QueueRequest(req);
            this.m_flushingDeferredCalls = false;
        }
        if ArraySize(this.m_deferredVanillaCalls) > 0 {
            let nextCb: ref<IcarusFlushDeferredCallsCallback> = new IcarusFlushDeferredCallsCallback();
            nextCb.system = this;
            GameInstance.GetDelaySystem(game).DelayCallback(nextCb, 1.50, false);
        }
    }

    public final func StartSalgadoIntroCall() -> Void {
        if this.m_holoCallActive || this.m_isPlayingDialogueSequence || this.IsVanillaPhoneBusy() {
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_p0_state", 10);
        }
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("contacts/icarus_salgado", "gameJournalContact", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
        }

        this.m_holoCallActive = true;
        this.m_salgadoCallSpeaking = false;
        this.m_activeCallToken += 1;
        this.m_activeCallContact = n"icarus_salgado";
        this.m_activeCallPendingPickup = true;

        let req: ref<questTriggerCallRequest> = new questTriggerCallRequest();
        req.caller = n"icarus_salgado";
        req.addressee = n"player";
        req.callMode = questPhoneCallMode.Video;
        req.callPhase = questPhoneCallPhase.IncomingCall;
        req.isPlayerTriggered = false;
        req.isRejectable = true;
        req.showAvatar = true;
        req.visuals = questPhoneCallVisuals.Default;
        GameInstance.GetScriptableSystemsContainer(game).QueueRequest(req);

        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            GameObject.PlaySoundEvent(player, n"ui_phone_incoming_call");
        }
    }

    public final func OnCustomCallPickedUp(contactName: CName, shouldBeRejected: Bool) -> Void {
        if !this.m_activeCallPendingPickup || NotEquals(contactName, this.m_activeCallContact) {
            return;
        }
        this.AnswerIncomingCallInternal(contactName, this.m_activeCallToken, shouldBeRejected);
    }

    public final func AnswerIncomingCallInternal(contactName: CName, token: Int32, rejected: Bool) -> Void {
        if !this.m_activeCallPendingPickup || token != this.m_activeCallToken || NotEquals(contactName, this.m_activeCallContact) {
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        if !rejected && this.IsInSystemOrPauseMenu() {
            let deferCb: ref<IcarusCallAnswerCallback> = new IcarusCallAnswerCallback();
            deferCb.system = this;
            deferCb.contactName = contactName;
            deferCb.callToken = token;
            GameInstance.GetDelaySystem(game).DelayCallback(deferCb, 1.20, false);
            return;
        }
        this.m_activeCallPendingPickup = false;

        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            GameObject.PlaySoundEvent(player, n"ui_phone_incoming_call_stop");
        }
        if rejected {
            this.EndSalgadoIntroCall();
            this.CompletePreambleWithQuestAndSms();
            return;
        }

        let startReq: ref<questTriggerCallRequest> = new questTriggerCallRequest();
        startReq.caller = contactName;
        startReq.addressee = n"player";
        startReq.callMode = questPhoneCallMode.Video;
        startReq.callPhase = questPhoneCallPhase.StartCall;
        startReq.isPlayerTriggered = false;
        startReq.isRejectable = false;
        startReq.showAvatar = true;
        startReq.visuals = questPhoneCallVisuals.Default;
        GameInstance.GetScriptableSystemsContainer(game).QueueRequest(startReq);

        let steps: array<ref<IcarusQuestSpeechStep>>;
        ArrayPush(steps, this.MakeStep(n"icarus_p0_call_salgado_01", n"salgado", n"Dr. Tomas Salgado", 9.70));
        ArrayPush(steps, this.MakeStep(n"icarus_p0_call_v_01", n"v", n"V", 6.95));
        ArrayPush(steps, this.MakeStep(n"icarus_p0_call_salgado_02", n"salgado", n"Dr. Tomas Salgado", 11.30));
        this.PlaySpeechSequence(steps, true, 1); // al terminar abre hub de diálogo Preámbulo
    }

    public final func EndSalgadoIntroCall() -> Void {
        let game: GameInstance = this.GetGameInstance();
        this.m_activeCallPendingPickup = false;
        this.m_holoCallActive = false;
        this.m_salgadoCallSpeaking = false;
        if NotEquals(this.m_activeCallContact, n"icarus_salgado") {
            return;
        }
        let endReq: ref<questTriggerCallRequest> = new questTriggerCallRequest();
        endReq.caller = n"icarus_salgado";
        endReq.addressee = n"player";
        endReq.callMode = questPhoneCallMode.Video;
        endReq.callPhase = questPhoneCallPhase.EndCall;
        endReq.isPlayerTriggered = false;
        endReq.isRejectable = false;
        endReq.showAvatar = true;
        endReq.visuals = questPhoneCallVisuals.Default;
        GameInstance.GetScriptableSystemsContainer(game).QueueRequest(endReq);
        this.m_activeCallContact = n"None";
        if IsDefined(this.m_phoneAvatarCtrl) {
            this.m_phoneAvatarCtrl.HideIcarusSalgadoHoloFeed(true);
        }
        if ArraySize(this.m_deferredVanillaCalls) > 0 {
            let flushCb: ref<IcarusFlushDeferredCallsCallback> = new IcarusFlushDeferredCallsCallback();
            flushCb.system = this;
            GameInstance.GetDelaySystem(game).DelayCallback(flushCb, 2.50, false);
        }
    }

    public final func YieldSalgadoCallToVanilla() -> Void {
        let game: GameInstance = this.GetGameInstance();
        this.m_speechToken += 1;
        this.StopCurrentSpeechAudio();
        this.HideActiveSpeechStepSubtitle();
        this.HideDialogChoices();
        this.m_isPlayingDialogueSequence = false;
        this.m_speechAllowManualSkip = false;
        this.m_speechActionOnComplete = 0;
        this.m_activeCallPendingPickup = false;
        this.m_holoCallActive = false;
        this.m_activeCallContact = n"None";
        this.m_salgadoCallSpeaking = false;
        if IsDefined(this.m_phoneAvatarCtrl) {
            this.m_phoneAvatarCtrl.HideIcarusSalgadoHoloFeed(true);
        }
        this.m_vanillaCallCooldownUntil = EngineTime.ToFloat(GameInstance.GetSimTime(game)) + 4.00;
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) && qs.GetFact(n"icarus_p0_state") < 20 {
            qs.SetFact(n"icarus_p0_state", 0);
            this.m_autoCallTimer = 0.00;
        }
    }

    // ---------------------------------------------------------------------------
    // Controles de Prueba desde CET
    // ---------------------------------------------------------------------------

    public final func DebugTriggerPreambleCall() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(game);
        if IsDefined(studio) && studio.IsStudioActive() {
            studio.StopSalgadoStudio();
        }
        this.DebugResetPreamble();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_force_start", 1);
        }
        this.StartSalgadoIntroCall();
    }

    public final func DebugResetPreamble() -> Void {
        let game: GameInstance = this.GetGameInstance();
        this.m_speechToken += 1;
        this.StopCurrentSpeechAudio();
        this.HideActiveSpeechStepSubtitle();
        this.HideDialogChoices();
        this.SetSkipSpeechHintVisible(false);
        this.m_isPlayingDialogueSequence = false;
        this.m_speechAllowManualSkip = false;
        this.m_speechActionOnComplete = 0;
        if this.m_holoCallActive {
            this.EndSalgadoIntroCall();
        }
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if IsDefined(qs) {
            qs.SetFact(n"icarus_p0_state", 0);
            qs.SetFact(n"icarus_p0_asked_why", 0);
            qs.SetFact(n"icarus_p0_asked_2022", 0);
        }
        this.m_autoCallTimer = 0.00;
        this.ClearJournalPinsAndResetSync(this.GetAllJournalPinPaths());
        this.ClearMappin();
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest", "gameJournalQuest", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante", "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
        }
    }

    public final func GetAct1StatusText() -> String {
        if IsDefined(this.m_act01) {
            return this.m_act01.GetStatusText();
        }
        return "Modulo Acto I no inicializado";
    }

    public final func DebugTeleportToDantePlaza() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(game);
        if IsDefined(studio) && studio.IsStudioActive() {
            studio.StopSalgadoStudio();
        }
        this.StopActiveSpeechAndDialog();
        if this.m_holoCallActive {
            this.EndSalgadoIntroCall();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act01) {
            this.m_act01.DebugTeleportToPlaza();
        }
    }

    public final func DebugResetAct1S1() -> Void {
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act01) {
            this.m_act01.DebugResetScene1();
        }
    }

    public final func DebugTeleportToSalgadoWorkshop() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(game);
        if IsDefined(studio) && studio.IsStudioActive() {
            studio.StopSalgadoStudio();
        }
        this.StopActiveSpeechAndDialog();
        if this.m_holoCallActive {
            this.EndSalgadoIntroCall();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act01) {
            this.m_act01.DebugTeleportToSalgadoWorkshop();
        }
    }

    public final func DebugResetAct1S2() -> Void {
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act01) {
            this.m_act01.DebugResetScene2();
        }
    }

    public final func DebugTeleportToArchive() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(game);
        if IsDefined(studio) && studio.IsStudioActive() {
            studio.StopSalgadoStudio();
        }
        this.StopActiveSpeechAndDialog();
        if this.m_holoCallActive {
            this.EndSalgadoIntroCall();
        }
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.DebugTeleportToArchive();
        }
    }

    public final func DebugResetAct1S3() -> Void {
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.DebugResetScene3();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
    }

    public final func GetAct2StatusText() -> String {
        return IsDefined(this.m_act02Ines) ? this.m_act02Ines.GetStatusText() : "Modulo Acto II no inicializado";
    }

    public final func DebugTeleportToInesRefuge() -> Void {
        this.StopActiveSpeechAndDialog();
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.DebugTeleportToInesRefuge();
        }
    }

    public final func DebugResetAct2S1() -> Void {
        this.StopActiveSpeechAndDialog();
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.DebugResetAct2S1();
        }
    }

    public final func GetAct2S2StatusText() -> String {
        return IsDefined(this.m_act02Substation) ? this.m_act02Substation.GetStatusText() : "Modulo Subestacion 2.2 no inicializado";
    }

    public final func DebugTeleportToSubstation() -> Void {
        this.StopActiveSpeechAndDialog();
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.DebugTeleportToSubstation();
        }
    }

    public final func DebugTeleportToLimbo() -> Void {
        this.StopActiveSpeechAndDialog();
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.DebugTeleportToLimbo();
        }
    }

    public final func DebugResetAct2S2() -> Void {
        this.StopActiveSpeechAndDialog();
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.DebugResetAct2S2();
        }
    }

    public final func GetAct2S3StatusText() -> String {
        return IsDefined(this.m_act02Takeoff) ? this.m_act02Takeoff.GetStatusText() : "Modulo Despegue 2.3 no inicializado";
    }

    public final func DebugTeleportToWorkshop23() -> Void {
        this.StopActiveSpeechAndDialog();
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.DebugTeleportToWorkshop23();
        }
    }

    public final func DebugResetAct2S3() -> Void {
        this.StopActiveSpeechAndDialog();
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.DebugResetAct2S3();
        }
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
        if IsDefined(this.m_act05) {
            this.m_act05.CleanupEntities();
        }
    }

    public final func GetAct3StatusText() -> String {
        if IsDefined(this.m_act03) {
            return this.m_act03.GetStatusText();
        }
        return "Modulo Acto III no inicializado";
    }

    private final func CleanupPreviousActsBeforeAct3Debug() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let studio: ref<IcarusHolocallStudioSystem> = IcarusHolocallStudioSystem.GetInstance(game);
        if IsDefined(studio) && studio.IsStudioActive() {
            studio.StopSalgadoStudio();
        }
        if this.m_holoCallActive {
            this.EndSalgadoIntroCall();
        }
        if IsDefined(this.m_act01) {
            this.m_act01.CleanupEntities();
        }
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.CleanupEntities();
        }
        if IsDefined(this.m_act02Ines) {
            this.m_act02Ines.CleanupEntities();
        }
        if IsDefined(this.m_act02Substation) {
            this.m_act02Substation.CleanupEntities();
        }
        if IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.CleanupEntities();
        }
    }

    public final func DebugTeleportToAct3S1() -> Void {
        this.CleanupPreviousActsBeforeAct3Debug();
        if IsDefined(this.m_act03) {
            this.m_act03.DebugTeleportToAct3S1();
        }
    }

    public final func DebugTeleportToAct3S2() -> Void {
        this.CleanupPreviousActsBeforeAct3Debug();
        if IsDefined(this.m_act03) {
            this.m_act03.DebugTeleportToAct3S2();
        }
    }

    public final func DebugResetAct3() -> Void {
        this.CleanupPreviousActsBeforeAct3Debug();
        if IsDefined(this.m_act03) {
            this.m_act03.DebugResetAct3();
        }
    }

    public final func GetAct4StatusText() -> String {
        if IsDefined(this.m_act04) {
            return this.m_act04.GetStatusText();
        }
        return "Modulo Acto IV no inicializado";
    }

    private final func CleanupPreviousActsBeforeAct4Debug() -> Void {
        this.CleanupPreviousActsBeforeAct3Debug();
        if IsDefined(this.m_act03) {
            this.m_act03.CleanupEntities();
        }
    }

    public final func DebugTeleportToAct4S1() -> Void {
        this.CleanupPreviousActsBeforeAct4Debug();
        if IsDefined(this.m_act04) {
            this.m_act04.DebugTeleportToAct4S1();
        }
    }

    public final func DebugTeleportToAct4S2() -> Void {
        this.CleanupPreviousActsBeforeAct4Debug();
        if IsDefined(this.m_act04) {
            this.m_act04.DebugTeleportToAct4S2();
        }
    }

    public final func DebugResetAct4() -> Void {
        this.CleanupPreviousActsBeforeAct4Debug();
        if IsDefined(this.m_act04) {
            this.m_act04.DebugResetAct4();
        }
    }

    public final func GetAct5StatusText() -> String {
        if IsDefined(this.m_act05) {
            return this.m_act05.GetStatusText();
        }
        return "Modulo Acto V no inicializado";
    }

    private final func CleanupPreviousActsBeforeAct5Debug() -> Void {
        this.CleanupPreviousActsBeforeAct4Debug();
        if IsDefined(this.m_act04) {
            this.m_act04.CleanupEntities();
        }
    }

    public final func DebugTeleportToAct5S1() -> Void {
        this.CleanupPreviousActsBeforeAct5Debug();
        if IsDefined(this.m_act05) {
            this.m_act05.DebugTeleportToAct5S1();
        }
    }

    public final func DebugTeleportToAct5Epilogue() -> Void {
        this.CleanupPreviousActsBeforeAct5Debug();
        if IsDefined(this.m_act05) {
            this.m_act05.DebugTeleportToAct5Epilogue();
        }
    }

    public final func DebugResetAct5() -> Void {
        this.CleanupPreviousActsBeforeAct5Debug();
        if IsDefined(this.m_act05) {
            this.m_act05.DebugResetAct5();
        }
    }

    public final func OnWorkshopTeleportPrewarmTick(token: Int32, intoWorkshop: Bool, attempt: Int32) -> Void {
        if IsDefined(this.m_act01) {
            this.m_act01.ProcessWorkshopTeleportTick(token, intoWorkshop, attempt);
        }
    }

    public final func OnArchiveTeleportPrewarmTick(token: Int32, intoArchive: Bool, attempt: Int32) -> Void {
        if IsDefined(this.m_act01Archive) {
            this.m_act01Archive.ProcessArchiveTeleportTick(token, intoArchive, attempt);
        }
    }

    public final func PlayUiTransitionSfx(sfx: CName) -> Void {
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(this.GetGameInstance()).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            GameObject.PlaySoundEvent(player, sfx);
        }
    }

    // ---------------------------------------------------------------------------
    // Diálogo Interactivo del Preámbulo y Cierre hacia Acto I
    // ---------------------------------------------------------------------------

    private final func OpenPreambleCallDialogHub() -> Void {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.GetGameInstance());
        let askedWhy: Bool = IsDefined(qs) && qs.GetFact(n"icarus_p0_asked_why") > 0;
        let asked2022: Bool = IsDefined(qs) && qs.GetFact(n"icarus_p0_asked_2022") > 0;

        let choices: array<ListChoiceData>;
        let optionIds: array<Int32>;
        ArrayPush(choices, this.MakeDialogChoice(this.GetLoc(n"icarus_dlg_p0_ask_why", "¿Por qué llamarme a mí en vez de acudir a un fixer?"), false, askedWhy));
        ArrayPush(optionIds, 1);
        ArrayPush(choices, this.MakeDialogChoice(this.GetLoc(n"icarus_dlg_p0_ask_2022", "¿De 2022? ¿Qué edad tienes y cómo te has ocultado?"), false, asked2022));
        ArrayPush(optionIds, 2);
        ArrayPush(choices, this.MakeDialogChoice(this.GetLoc(n"icarus_dlg_p0_accept", "Pásame los datos de tu enlace. Me interesa."), true, false));
        ArrayPush(optionIds, 3);

        let initialIdx: Int32 = 0;
        if askedWhy && !asked2022 {
            initialIdx = 1;
        } else if askedWhy && asked2022 {
            initialIdx = 2;
        }
        this.SetSalgadoCallSpeakingState(false);
        this.PushDialogHub(n"PreambleCall", this.GetLoc(n"icarus_dlg_p0_title", "Dr. Tomás Salgado — Videollamada Cifrada"), choices, optionIds, initialIdx);
    }

    public final func HandleDialogOption(ownerTag: CName, optionId: Int32) -> Bool {
        if Equals(ownerTag, n"act5_rooftop") && IsDefined(this.m_act05) {
            return this.m_act05.HandleDialogOption(optionId);
        }
        if Equals(ownerTag, n"act4_vera") && IsDefined(this.m_act04) {
            return this.m_act04.HandleDialogOption(optionId);
        }
        if Equals(ownerTag, n"Act02_AltLimbo") && IsDefined(this.m_act02Substation) {
            return this.m_act02Substation.HandleDialogOption(optionId);
        }
        if Equals(ownerTag, n"Act02_InesRefuge") && IsDefined(this.m_act02Ines) {
            return this.m_act02Ines.HandleDialogOption(optionId);
        }
        if Equals(ownerTag, n"Act01_DantePlaza") && IsDefined(this.m_act01) {
            return this.m_act01.HandleDialogOption(optionId);
        }
        if Equals(ownerTag, n"Act01_SalgadoWorkshop") && IsDefined(this.m_act01) {
            return this.m_act01.HandleWorkshopDialogOption(optionId);
        }
        if NotEquals(ownerTag, n"PreambleCall") {
            return false;
        }
        let game: GameInstance = this.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let steps: array<ref<IcarusQuestSpeechStep>>;

        if optionId == 1 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_p0_asked_why", 1);
            }
            ArrayPush(steps, this.MakeStep(n"icarus_p0_call_v_ask_why", n"v", n"V", 5.30));
            ArrayPush(steps, this.MakeStep(n"icarus_p0_call_salgado_ans_why", n"salgado", n"Dr. Tomas Salgado", 8.60));
            this.PlaySpeechSequence(steps, true, 1);
            return true;
        }
        if optionId == 2 {
            if IsDefined(qs) {
                qs.SetFact(n"icarus_p0_asked_2022", 1);
            }
            ArrayPush(steps, this.MakeStep(n"icarus_p0_call_v_ask_2022", n"v", n"V", 7.75));
            ArrayPush(steps, this.MakeStep(n"icarus_p0_call_salgado_ans_2022", n"salgado", n"Dr. Tomas Salgado", 10.55));
            this.PlaySpeechSequence(steps, true, 1);
            return true;
        }
        if optionId == 3 {
            ArrayPush(steps, this.MakeStep(n"icarus_p0_call_v_accept", n"v", n"V", 6.80));
            ArrayPush(steps, this.MakeStep(n"icarus_p0_call_salgado_accept", n"salgado", n"Dr. Tomas Salgado", 8.25));
            this.PlaySpeechSequence(steps, true, 2); // al terminar cierra llamada + envía SMS + abre diario
            return true;
        }
        return false;
    }

    private final func OnPostSpeech(actionId: Int32) -> Void {
        if actionId == 1 {
            this.OpenPreambleCallDialogHub();
        } else if actionId == 2 {
            this.EndSalgadoIntroCall();
            this.CompletePreambleWithQuestAndSms();
        } else if actionId >= 500 && actionId < 520 && IsDefined(this.m_act05) {
            this.m_act05.OnPostSpeech(actionId);
        } else if actionId >= 400 && actionId < 420 && IsDefined(this.m_act04) {
            this.m_act04.OnPostSpeech(actionId);
        } else if actionId >= 300 && actionId < 320 && IsDefined(this.m_act03) {
            this.m_act03.OnPostSpeech(actionId);
        } else if actionId >= 240 && actionId < 260 && IsDefined(this.m_act02Takeoff) {
            this.m_act02Takeoff.OnPostSpeech(actionId);
        } else if actionId >= 220 && actionId < 240 && IsDefined(this.m_act02Substation) {
            this.m_act02Substation.OnPostSpeech(actionId);
        } else if actionId >= 200 && actionId < 220 && IsDefined(this.m_act02Ines) {
            this.m_act02Ines.OnPostSpeech(actionId);
        } else if actionId >= 110 && actionId < 120 && IsDefined(this.m_act01Archive) {
            this.m_act01Archive.OnPostSpeech(actionId);
        } else if actionId >= 100 && IsDefined(this.m_act01) {
            this.m_act01.OnPostSpeech(actionId);
        }
    }

    private final func CompletePreambleWithQuestAndSms() -> Void {
        let game: GameInstance = this.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        let alreadyDone: Bool = IsDefined(qs) && qs.GetFact(n"icarus_p0_state") >= 20;
        if IsDefined(qs) {
            qs.SetFact(n"icarus_p0_state", 20);
        }

        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        if IsDefined(jm) {
            let optNotify: JournalNotifyOption = alreadyDone ? JournalNotifyOption.DoNotNotify : JournalNotifyOption.Notify;
            jm.ChangeEntryState("contacts/icarus_salgado/conv_icarus_salgado", "gameJournalPhoneConversation", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
            jm.ChangeEntryState("contacts/icarus_salgado/conv_icarus_salgado/msg_p0_call_recap", "gameJournalPhoneMessage", gameJournalEntryState.Active, optNotify);
            jm.ChangeEntryState("onscreens/project_icarus_shards/icarus_shard_p0_beacon", "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);

            // Norma CP77-EP-001 / CP77-EP-085: activar pin cocinado en orden sin forzar seguimiento si ya fue desmarcado.
            this.ActivateObjectiveWithPin(
                101,
                "quests/side_quest/project_icarus_quest",
                "quests/side_quest/project_icarus_quest/phase_00",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/mp_p0_meet_dante",
                "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/desc_p0_01",
                this.GetAllJournalPinPaths(),
                !alreadyDone
            );
        }
    }

    // ---------------------------------------------------------------------------
    // Motor de Secuencias de Voz y Subtítulos Paginados (<= 140 chars, CRUID)
    // ---------------------------------------------------------------------------

    private final func MakeStep(eventName: CName, speakerTag: CName, speakerName: CName, fallbackDuration: Float) -> ref<IcarusQuestSpeechStep> {
        return this.MakeSpeechStep(eventName, speakerTag, speakerName, fallbackDuration, 0);
    }

    public final func MakeSpeechStep(eventName: CName, speakerTag: CName, speakerName: CName, fallbackDuration: Float, lipClipId: Int32) -> ref<IcarusQuestSpeechStep> {
        let s: ref<IcarusQuestSpeechStep> = new IcarusQuestSpeechStep();
        s.eventName = eventName;
        s.speakerTag = speakerTag;
        s.speakerName = speakerName;
        s.fallbackDuration = fallbackDuration;
        s.lipSyncClipId = lipClipId;
        return s;
    }

    public final func IsPlayingDialogueSequence() -> Bool {
        return this.m_isPlayingDialogueSequence;
    }

    public final func GetActiveSpeechEvent() -> CName {
        return this.m_isPlayingDialogueSequence ? this.m_currentPlayingEvent : n"None";
    }

    public final func GetActiveSpeechSpeakerTag() -> CName {
        if !this.m_isPlayingDialogueSequence || this.m_speechCurrentIdx < 0 || this.m_speechCurrentIdx >= ArraySize(this.m_speechSteps) {
            return n"None";
        }
        let step: ref<IcarusQuestSpeechStep> = this.m_speechSteps[this.m_speechCurrentIdx];
        return IsDefined(step) ? step.speakerTag : n"None";
    }

    public final func IsFlightInputProtectingSkip() -> Bool {
        let game: GameInstance = this.GetGameInstance();
        let now: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        let flightSys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(game);
        if IsDefined(flightSys) && flightSys.IsFlightActive() {
            this.m_flightActiveLastAt = now;
            return true;
        }
        return this.m_flightActiveLastAt > 0.00 && (now - this.m_flightActiveLastAt) < 1.25;
    }

    public final func IsSkippableSpeechPlaying() -> Bool {
        return this.m_isPlayingDialogueSequence && this.m_speechAllowManualSkip && !this.m_dialogActive;
    }

    public final func StopActiveSpeechAndDialog() -> Void {
        this.m_speechToken += 1;
        if NotEquals(this.m_speechSeqDelayId, GetInvalidDelayID()) {
            GameInstance.GetDelaySystem(this.GetGameInstance()).CancelCallback(this.m_speechSeqDelayId);
            this.m_speechSeqDelayId = GetInvalidDelayID();
        }
        this.StopCurrentSpeechAudio();
        this.StopNpcLipSyncInternal(true);
        this.HideActiveSpeechStepSubtitle();
        this.HideDialogChoices();
        this.HideWorldInteraction();
        this.SetSkipSpeechHintVisible(false);
        this.m_isPlayingDialogueSequence = false;
        this.m_speechAllowManualSkip = false;
        this.m_speechActionOnComplete = 0;
    }

    public final func PlaySpeechSequence(steps: array<ref<IcarusQuestSpeechStep>>, allowManualSkip: Bool, actionOnComplete: Int32) -> Void {
        IcarusAudioBridge.SyncBackendState(this.GetGameInstance(), false);
        this.StopCurrentSpeechAudio();
        this.m_speechToken += 1;
        this.m_speechSteps = steps;
        this.m_speechCurrentIdx = 0;
        this.m_speechActionOnComplete = actionOnComplete;
        this.m_speechAllowManualSkip = allowManualSkip;
        this.m_speechSkipBlockedUntil = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance())) + 0.45;
        this.m_isPlayingDialogueSequence = ArraySize(steps) > 0;
        this.AdvanceSpeechSequence(this.m_speechToken, 0);
    }

    public final func AdvanceSpeechSequence(token: Int32, index: Int32) -> Void {
        if token != this.m_speechToken {
            return;
        }
        this.m_speechSeqDelayId = GetInvalidDelayID();
        let game: GameInstance = this.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) || index >= ArraySize(this.m_speechSteps) {
            this.m_currentPlayingEvent = n"None";
            this.SetSalgadoCallSpeakingState(false);
            this.StopNpcLipSyncInternal(true);
            this.SetSkipSpeechHintVisible(false);
            this.HideActiveSpeechStepSubtitle();
            this.m_isPlayingDialogueSequence = false;
            this.m_speechAllowManualSkip = false;
            let completedAction: Int32 = this.m_speechActionOnComplete;
            this.m_speechActionOnComplete = 0;
            if completedAction != 0 {
                this.OnPostSpeech(completedAction);
            }
            return;
        }

        this.m_speechCurrentIdx = index;
        let step: ref<IcarusQuestSpeechStep> = this.m_speechSteps[index];
        this.StopCurrentSpeechAudio();

        let speakerEntity: EntityID = player.GetEntityID();
        let resolvedSpeaker: CName = step.speakerName;
        if Equals(step.speakerTag, n"v") {
            let isFemale: Bool = Equals(player.GetResolvedGenderName(), n"Female");
            resolvedSpeaker = isFemale ? n"V (Fem)" : n"V (Male)";
            this.SetSalgadoCallSpeakingState(false);
            this.StopNpcLipSyncInternal(true);
        } else if Equals(step.speakerTag, n"narrator") {
            speakerEntity = player.GetEntityID();
            resolvedSpeaker = n"Narrador";
            this.SetSalgadoCallSpeakingState(false);
            this.StopNpcLipSyncInternal(true);
        } else if Equals(step.speakerTag, n"alt") {
            speakerEntity = player.GetEntityID();
            resolvedSpeaker = n"Alt Cunningham";
            this.SetSalgadoCallSpeakingState(false);
            this.StopNpcLipSyncInternal(true);
        } else if Equals(step.speakerTag, n"vera") {
            let desVera: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
            if IsDefined(this.m_act04) && EntityID.IsDefined(this.m_act04.GetVeraEntityID()) && (!IsDefined(desVera) || desVera.IsSpawned(this.m_act04.GetVeraEntityID())) {
                speakerEntity = this.m_act04.GetVeraEntityID();
            }
            resolvedSpeaker = n"Agente Vera Lindqvist";
            this.SetSalgadoCallSpeakingState(false);
        } else if Equals(step.speakerTag, n"ines") {
            let desInes: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
            if IsDefined(this.m_act05) && EntityID.IsDefined(this.m_act05.GetInesEntityID()) && (!IsDefined(desInes) || desInes.IsSpawned(this.m_act05.GetInesEntityID())) {
                speakerEntity = this.m_act05.GetInesEntityID();
            } else if IsDefined(this.m_act02Takeoff) && EntityID.IsDefined(this.m_act02Takeoff.GetInesEntityID()) && (!IsDefined(desInes) || desInes.IsSpawned(this.m_act02Takeoff.GetInesEntityID())) {
                speakerEntity = this.m_act02Takeoff.GetInesEntityID();
            } else if IsDefined(this.m_act02Substation) && EntityID.IsDefined(this.m_act02Substation.GetInesEntityID()) && (!IsDefined(desInes) || desInes.IsSpawned(this.m_act02Substation.GetInesEntityID())) {
                speakerEntity = this.m_act02Substation.GetInesEntityID();
            } else if IsDefined(this.m_act02Ines) && EntityID.IsDefined(this.m_act02Ines.GetInesEntityID()) && (!IsDefined(desInes) || desInes.IsSpawned(this.m_act02Ines.GetInesEntityID())) {
                speakerEntity = this.m_act02Ines.GetInesEntityID();
            }
            resolvedSpeaker = n"Ines Navarro";
            this.SetSalgadoCallSpeakingState(false);
        } else if Equals(step.speakerTag, n"dante") {
            let desDante: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
            if IsDefined(this.m_act05) && EntityID.IsDefined(this.m_act05.GetDanteEntityID()) && (!IsDefined(desDante) || desDante.IsSpawned(this.m_act05.GetDanteEntityID())) {
                speakerEntity = this.m_act05.GetDanteEntityID();
            } else if IsDefined(this.m_act02Takeoff) && EntityID.IsDefined(this.m_act02Takeoff.GetDanteEntityID()) && (!IsDefined(desDante) || desDante.IsSpawned(this.m_act02Takeoff.GetDanteEntityID())) {
                speakerEntity = this.m_act02Takeoff.GetDanteEntityID();
            } else if IsDefined(this.m_act02Substation) && EntityID.IsDefined(this.m_act02Substation.GetDanteEntityID()) && (!IsDefined(desDante) || desDante.IsSpawned(this.m_act02Substation.GetDanteEntityID())) {
                speakerEntity = this.m_act02Substation.GetDanteEntityID();
            } else if IsDefined(this.m_act02Ines) && EntityID.IsDefined(this.m_act02Ines.GetDanteEntityID()) && (!IsDefined(desDante) || desDante.IsSpawned(this.m_act02Ines.GetDanteEntityID())) {
                speakerEntity = this.m_act02Ines.GetDanteEntityID();
            } else if IsDefined(this.m_act01Archive) && EntityID.IsDefined(this.m_act01Archive.GetDanteEntityID()) && (!IsDefined(desDante) || desDante.IsSpawned(this.m_act01Archive.GetDanteEntityID())) {
                speakerEntity = this.m_act01Archive.GetDanteEntityID();
            } else if IsDefined(this.m_act01) && EntityID.IsDefined(this.m_act01.GetDanteEntityID()) {
                speakerEntity = this.m_act01.GetDanteEntityID();
            }
            resolvedSpeaker = n"Dante Morales";
            this.SetSalgadoCallSpeakingState(false);
        } else {
            let desSal: ref<DynamicEntitySystem> = GameInstance.GetDynamicEntitySystem();
            if !this.IsSalgadoVideocallActive() && IsDefined(this.m_act05) && EntityID.IsDefined(this.m_act05.GetSalgadoEntityID()) && (!IsDefined(desSal) || desSal.IsSpawned(this.m_act05.GetSalgadoEntityID())) {
                speakerEntity = this.m_act05.GetSalgadoEntityID();
                resolvedSpeaker = n"Dr. Tomas Salgado";
                this.SetSalgadoCallSpeakingState(false);
            } else if !this.IsSalgadoVideocallActive() && IsDefined(this.m_act02Takeoff) && EntityID.IsDefined(this.m_act02Takeoff.GetSalgadoEntityID()) && (!IsDefined(desSal) || desSal.IsSpawned(this.m_act02Takeoff.GetSalgadoEntityID())) {
                speakerEntity = this.m_act02Takeoff.GetSalgadoEntityID();
                resolvedSpeaker = n"Dr. Tomas Salgado";
                this.SetSalgadoCallSpeakingState(false);
            } else if !this.IsSalgadoVideocallActive() && IsDefined(this.m_act02Ines) && EntityID.IsDefined(this.m_act02Ines.GetSalgadoEntityID()) && (!IsDefined(desSal) || desSal.IsSpawned(this.m_act02Ines.GetSalgadoEntityID())) {
                speakerEntity = this.m_act02Ines.GetSalgadoEntityID();
                resolvedSpeaker = n"Dr. Tomas Salgado";
                this.SetSalgadoCallSpeakingState(false);
            } else if !this.IsSalgadoVideocallActive() && IsDefined(this.m_act01) && EntityID.IsDefined(this.m_act01.GetSalgadoEntityID()) {
                speakerEntity = this.m_act01.GetSalgadoEntityID();
                resolvedSpeaker = n"Dr. Tomas Salgado";
                this.SetSalgadoCallSpeakingState(false);
            } else {
                this.SetSalgadoCallSpeakingState(this.IsSalgadoVideocallActive());
            }
        }

        let playedVariant: CName = n"None";
        let backendUsed: Int32 = IcarusAudioBridge.PlaySpeech(game, step.eventName, speakerEntity, resolvedSpeaker, player, playedVariant);
        let dur: Float = IcarusAudioBridge.ResolveSpeechDuration(game, step.eventName, speakerEntity, backendUsed, playedVariant, step.fallbackDuration);
        dur = MaxF(1.20, dur);

        this.m_currentPlayingEvent = step.eventName;
        this.m_currentPlayingEntity = speakerEntity;
        this.m_currentPlayingSpeaker = resolvedSpeaker;
        this.m_currentPlayingBackend = backendUsed;
        this.m_currentPlayingVariant = playedVariant;

        if Equals(step.speakerTag, n"dante") || Equals(step.speakerTag, n"ines") || Equals(step.speakerTag, n"vera") || (Equals(step.speakerTag, n"salgado") && !this.IsSalgadoVideocallActive() && step.lipSyncClipId > 0) {
            this.StartNpcLipSync(step.eventName, step.speakerTag, speakerEntity, dur, step.lipSyncClipId);
        }

        this.ShowSpeechStepSubtitle(step, player, dur);
        if this.m_speechAllowManualSkip {
            this.SetSkipSpeechHintVisible(!this.IsFlightInputProtectingSkip());
        }

        let nextCb: ref<IcarusSpeechSeqCallback> = new IcarusSpeechSeqCallback();
        nextCb.system = this;
        nextCb.token = token;
        nextCb.nextIndex = index + 1;
        this.m_speechSeqDelayId = GameInstance.GetDelaySystem(game).DelayCallback(nextCb, dur + 0.18, false);
    }

    public final func TrySkipCurrentSpeechLine() -> Bool {
        if !this.IsSkippableSpeechPlaying() {
            return false;
        }
        let now: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
        if now < this.m_speechSkipBlockedUntil {
            return true;
        }
        this.m_speechSkipBlockedUntil = now + 0.35;
        let nextIdx: Int32 = this.m_speechCurrentIdx + 1;
        if NotEquals(this.m_speechSeqDelayId, GetInvalidDelayID()) {
            GameInstance.GetDelaySystem(this.GetGameInstance()).CancelCallback(this.m_speechSeqDelayId);
            this.m_speechSeqDelayId = GetInvalidDelayID();
        }
        this.StopCurrentSpeechAudio();
        this.StopNpcLipSyncInternal(false);
        this.HideActiveSpeechStepSubtitle();
        this.AdvanceSpeechSequence(this.m_speechToken, nextIdx);
        return true;
    }

    private final func StopCurrentSpeechAudio() -> Void {
        if IsNameValid(this.m_currentPlayingEvent) && NotEquals(this.m_currentPlayingEvent, n"None") {
            IcarusAudioBridge.StopSpeech(
                this.GetGameInstance(),
                this.m_currentPlayingBackend,
                this.m_currentPlayingEvent,
                this.m_currentPlayingVariant,
                this.m_currentPlayingEntity,
                this.m_currentPlayingSpeaker
            );
        }
        this.m_currentPlayingEvent = n"None";
        this.m_currentPlayingEntity = new EntityID();
        this.m_currentPlayingSpeaker = n"None";
        this.m_currentPlayingBackend = 0;
        this.m_currentPlayingVariant = n"None";
    }

    private final func SetSkipSpeechHintVisible(show: Bool) -> Void {
        if Equals(this.m_skipHintVisible, show) {
            return;
        }
        this.m_skipHintVisible = show;
        let data: InputHintData;
        data.action = n"Choice1";
        data.source = n"ProjectIcarus";
        data.localizedLabel = this.GetLoc(n"icarus_hint_skip_line", "Saltar línea");
        data.queuePriority = 10;
        data.sortingPriority = 10;
        SendInputHintData(this.GetGameInstance(), show, data);
    }

    // --- Subtítulos propios paginados (scnDialogLineType.Regular) ---

    private final func TrimSubtitleEdges(s: String) -> String {
        let res: String = s;
        let changed: Bool = true;
        while changed {
            changed = false;
            let n: Int32 = UTF8StrLen(res);
            if n > 0 && Equals(UTF8StrLeft(res, 1), " ") {
                res = UTF8StrRight(res, n - 1);
                changed = true;
            } else if n > 0 && Equals(UTF8StrRight(res, 1), " ") {
                res = UTF8StrLeft(res, n - 1);
                changed = true;
            }
        }
        return res;
    }

    private final func PaginateSubtitleText(fullText: String, maxCharsPerPage: Int32) -> array<String> {
        let pages: array<String>;
        let rem: String = this.TrimSubtitleEdges(fullText);
        if Equals(rem, "") {
            return pages;
        }
        let cap: Int32 = Max(60, maxCharsPerPage);
        while UTF8StrLen(rem) > cap {
            let remLen: Int32 = UTF8StrLen(rem);
            let idealSplit: Int32 = remLen <= cap * 2 ? (remLen / 2) : (cap - 15);
            let searchStart: Int32 = Max(20, idealSplit - 48);
            let searchEnd: Int32 = Min(cap, remLen - 16);
            let bestSentenceSplit: Int32 = -1;
            let bestSentenceDist: Int32 = 9999;
            let bestClauseSplit: Int32 = -1;
            let bestClauseDist: Int32 = 9999;
            let bestSpaceSplit: Int32 = -1;
            let bestSpaceDist: Int32 = 9999;
            let i: Int32 = searchStart;
            while i <= searchEnd && i < remLen {
                let ch: String = UTF8StrMid(rem, i, 1);
                if Equals(ch, " ") {
                    let dist: Int32 = Abs(i - idealSplit);
                    if i > 0 {
                        let prev: String = UTF8StrMid(rem, i - 1, 1);
                        if Equals(prev, ".") || Equals(prev, "?") || Equals(prev, "!") || Equals(prev, "…") {
                            if dist < bestSentenceDist {
                                bestSentenceDist = dist;
                                bestSentenceSplit = i;
                            }
                        } else if Equals(prev, ";") || Equals(prev, ":") || Equals(prev, ",") || Equals(prev, "—") {
                            if dist < bestClauseDist {
                                bestClauseDist = dist;
                                bestClauseSplit = i;
                            }
                        } else if dist < bestSpaceDist {
                            bestSpaceDist = dist;
                            bestSpaceSplit = i;
                        }
                    } else if dist < bestSpaceDist {
                        bestSpaceDist = dist;
                        bestSpaceSplit = i;
                    }
                } else if Equals(ch, "—") && (i + 1) <= searchEnd && (i + 1) < remLen {
                    let dashDist: Int32 = Abs((i + 1) - idealSplit);
                    if dashDist < bestClauseDist {
                        bestClauseDist = dashDist;
                        bestClauseSplit = i + 1;
                    }
                }
                i += 1;
            }
            let bestSplit: Int32 = -1;
            if bestSentenceSplit > 0 {
                bestSplit = bestSentenceSplit;
            } else if bestClauseSplit > 0 {
                bestSplit = bestClauseSplit;
            } else {
                bestSplit = bestSpaceSplit;
            }
            if bestSplit <= 0 || bestSplit >= remLen {
                bestSplit = cap;
            }
            let head: String = this.TrimSubtitleEdges(UTF8StrLeft(rem, bestSplit));
            let tail: String = this.TrimSubtitleEdges(UTF8StrRight(rem, remLen - bestSplit));
            if NotEquals(head, "") {
                ArrayPush(pages, head);
            }
            rem = tail;
        }
        if NotEquals(rem, "") {
            ArrayPush(pages, rem);
        }
        return pages;
    }

    private final func ComputeSubtitleSpeechWeight(pageText: String) -> Float {
        let n: Int32 = UTF8StrLen(pageText);
        let pauseWeight: Float = 0.00;
        let prevDot: Bool = false;
        let i: Int32 = 0;
        while i < n {
            let ch: String = UTF8StrMid(pageText, i, 1);
            if Equals(ch, ".") {
                if !prevDot {
                    pauseWeight += 10.00;
                }
                prevDot = true;
            } else {
                prevDot = false;
                if Equals(ch, "?") || Equals(ch, "!") || Equals(ch, "…") || Equals(ch, "—") {
                    pauseWeight += 10.00;
                } else if Equals(ch, ",") || Equals(ch, ";") || Equals(ch, ":") {
                    pauseWeight += 4.50;
                }
            }
            i += 1;
        }
        return Cast<Float>(Max(1, n)) + pauseWeight;
    }

    private final func HideCurrentSpeechSubtitleElementOnly() -> Void {
        if !this.m_hasActiveSpeechSubtitle {
            return;
        }
        let board: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIGameData);
        if IsDefined(board) {
            let hideIds: array<CRUID>;
            ArrayPush(hideIds, this.m_activeSpeechSubtitleCruid);
            board.SetVariant(GetAllBlackboardDefs().UIGameData.HideDialogLine, ToVariant(hideIds), true);
        }
        this.m_hasActiveSpeechSubtitle = false;
    }

    private final func HideActiveSpeechStepSubtitle() -> Void {
        this.m_speechSubtitleToken += 1;
        if NotEquals(this.m_speechSubDelayId, GetInvalidDelayID()) {
            GameInstance.GetDelaySystem(this.GetGameInstance()).CancelCallback(this.m_speechSubDelayId);
            this.m_speechSubDelayId = GetInvalidDelayID();
        }
        this.HideCurrentSpeechSubtitleElementOnly();
        this.m_speechSubCurrentPageIdx = -1;
        ArrayClear(this.m_speechSubtitlePages);
        ArrayClear(this.m_speechSubtitlePageDurs);
    }

    private final func ShowSpeechStepSubtitle(step: ref<IcarusQuestSpeechStep>, player: ref<PlayerPuppet>, duration: Float) -> Void {
        this.HideActiveSpeechStepSubtitle();
        let subText: String = this.GetLoc(step.eventName, "");
        if Equals(subText, "") || !IsDefined(player) {
            return;
        }
        let pages: array<String> = this.PaginateSubtitleText(subText, 138);
        let count: Int32 = ArraySize(pages);
        if count == 0 {
            return;
        }
        let totalDur: Float = MaxF(0.80, duration);
        let speechActiveDur: Float = MaxF(0.80, totalDur - 0.14);
        let durs: array<Float>;
        if count == 1 {
            ArrayPush(durs, totalDur);
        } else {
            let weights: array<Float>;
            let totalWeight: Float = 0.00;
            let k: Int32 = 0;
            while k < count {
                let w: Float = this.ComputeSubtitleSpeechWeight(pages[k]);
                ArrayPush(weights, w);
                totalWeight += w;
                k += 1;
            }
            let elapsed: Float = 0.00;
            k = 0;
            while k < count - 1 {
                let share: Float = speechActiveDur * (weights[k] / MaxF(1.00, totalWeight));
                let clamped: Float = MaxF(1.00, MinF(share, speechActiveDur - elapsed - Cast<Float>(count - 1 - k) * 0.90));
                ArrayPush(durs, clamped);
                elapsed += clamped;
                k += 1;
            }
            ArrayPush(durs, MaxF(0.90, totalDur - elapsed));
        }

        this.m_speechSubtitleToken += 1;
        this.m_speechSubtitlePages = pages;
        this.m_speechSubtitlePageDurs = durs;
        this.m_speechSubtitleSpeakerObj = player;
        if Equals(step.speakerTag, n"v") {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_v", "V");
        } else if Equals(step.speakerTag, n"alt") {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_alt", "Alt Cunningham");
        } else if Equals(step.speakerTag, n"ines") {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_ines", "Inés Navarro");
        } else if Equals(step.speakerTag, n"dante") {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_dante", "Dante Morales");
        } else if Equals(step.speakerTag, n"vera") {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_vera", "Agente Vera Lindqvist");
        } else if Equals(step.speakerTag, n"log2022") {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_log2022", "Caja Negra 2022");
        } else if Equals(step.speakerTag, n"narrator") {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_narrator", "Narrador");
        } else {
            this.m_speechSubtitleSpeakerName = this.GetLoc(n"icarus_spk_salgado", "Dr. Tomás Salgado");
        }
        this.AdvanceSpeechSubtitlePage(this.m_speechSubtitleToken, 0);
    }

    public final func AdvanceSpeechSubtitlePage(token: Int32, pageIndex: Int32) -> Void {
        if token != this.m_speechSubtitleToken {
            return;
        }
        this.m_speechSubDelayId = GetInvalidDelayID();
        this.HideCurrentSpeechSubtitleElementOnly();
        if pageIndex >= ArraySize(this.m_speechSubtitlePages) {
            this.m_speechSubCurrentPageIdx = -1;
            ArrayClear(this.m_speechSubtitlePages);
            ArrayClear(this.m_speechSubtitlePageDurs);
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        let pageDur: Float = (pageIndex < ArraySize(this.m_speechSubtitlePageDurs)) ? this.m_speechSubtitlePageDurs[pageIndex] : 3.00;
        let isLastPage: Bool = pageIndex >= (ArraySize(this.m_speechSubtitlePages) - 1);
        let schedDelay: Float = isLastPage ? MaxF(0.25, pageDur + 0.06) : MaxF(0.25, pageDur);
        this.m_speechSubCurrentPageIdx = pageIndex;
        this.m_speechSubtitleSeq += 1ul;
        this.m_activeSpeechSubtitleCruid = CreateCRUID(9841100000ul + this.m_speechSubtitleSeq);
        this.m_hasActiveSpeechSubtitle = true;
        this.m_speechSubExpectedDur = schedDelay;

        let line: scnDialogLineData;
        line.id = this.m_activeSpeechSubtitleCruid;
        line.duration = schedDelay;
        line.isPersistent = false;
        line.speaker = this.m_speechSubtitleSpeakerObj;
        line.speakerName = this.m_speechSubtitleSpeakerName;
        line.text = this.m_speechSubtitlePages[pageIndex];
        line.type = scnDialogLineType.Regular;

        let lines: array<scnDialogLineData>;
        ArrayPush(lines, line);
        let board: ref<IBlackboard> = GameInstance.GetBlackboardSystem(game).Get(GetAllBlackboardDefs().UIGameData);
        if IsDefined(board) {
            board.SetVariant(GetAllBlackboardDefs().UIGameData.ShowDialogLine, ToVariant(lines), true);
        }

        let cb: ref<IcarusSpeechSubtitleCallback> = new IcarusSpeechSubtitleCallback();
        cb.system = this;
        cb.token = token;
        cb.nextPageIndex = pageIndex + 1;
        this.m_speechSubDelayId = GameInstance.GetDelaySystem(game).DelayCallback(cb, schedDelay, false);
    }

    // ---------------------------------------------------------------------------
    // Cuadros de Diálogo Nativos (Hub azul/amarillo)
    // ---------------------------------------------------------------------------

    private final func NextDialogHubId() -> Int32 {
        this.m_dialogHubSeqId -= 1;
        if this.m_dialogHubSeqId < -984190 || this.m_dialogHubSeqId > -984110 {
            this.m_dialogHubSeqId = -984110;
        }
        return this.m_dialogHubSeqId;
    }

    public final func MakeDialogChoice(caption: String, isQuestYellow: Bool, disabled: Bool) -> ListChoiceData {
        let c: ListChoiceData;
        c.localizedName = caption;
        if disabled {
            ChoiceTypeWrapper.SetType(c.type, gameinteractionsChoiceType.Inactive);
        } else if isQuestYellow {
            ChoiceTypeWrapper.SetType(c.type, gameinteractionsChoiceType.QuestImportant);
        } else {
            ChoiceTypeWrapper.SetType(c.type, gameinteractionsChoiceType.Selected);
        }
        c.inputActionName = n"None";
        return c;
    }

    public final func PushDialogHub(ownerTag: CName, title: String, choices: array<ListChoiceData>, optionIds: array<Int32>, initialIdx: Int32) -> Void {
        let game: GameInstance = this.GetGameInstance();
        let uiBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(game).Get(GetAllBlackboardDefs().UIInteractions);
        if !IsDefined(uiBB) {
            return;
        }
        let hubDef: ref<UIInteractionsDef> = GetAllBlackboardDefs().UIInteractions;
        let hubId: Int32 = this.NextDialogHubId();
        let hub: ListChoiceHubData;
        hub.id = hubId;
        hub.activityState = EVisualizerActivityState.Active;
        hub.flags = EVisualizerDefinitionFlags.None;
        hub.isPhoneLockActive = false;
        hub.title = title;
        hub.choices = choices;

        let container: DialogChoiceHubs;
        ArrayPush(container.choiceHubs, hub);

        let visInfo: VisualizersInfo;
        visInfo.activeVisId = hubId;
        ArrayPush(visInfo.visIds, hubId);

        let clampedIdx: Int32 = Clamp(initialIdx, 0, Max(0, ArraySize(choices) - 1));
        let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        this.m_dialogOpenedAt = nowSim;
        this.m_dialogConfirmArmed = false;
        this.m_dialogSelectedIdx = clampedIdx;
        this.m_dialogOptionIds = optionIds;
        this.m_dialogOptionCount = ArraySize(choices);
        this.m_dialogOwnerTag = ownerTag;
        this.m_cachedDialogHubs = container;
        this.m_dialogActive = true;

        uiBB.SetInt(hubDef.SelectedIndex, -1, false);
        uiBB.SetVariant(hubDef.DialogChoiceHubs, ToVariant(container), true);
        uiBB.SetInt(hubDef.ActiveChoiceHubID, hubId, true);
        uiBB.SetInt(hubDef.SelectedIndex, clampedIdx, true);
        uiBB.SetVariant(hubDef.VisualizersInfo, ToVariant(visInfo), true);

        if IsDefined(this.m_dialogWidgetCtrl) {
            this.m_dialogWidgetCtrl.IcarusSyncAndReveal(ToVariant(container), hubId, clampedIdx);
        }
    }

    public final func HideDialogChoices() -> Void {
        if !this.m_dialogActive {
            return;
        }
        this.m_dialogActive = false;
        this.m_dialogConfirmArmed = false;
        this.m_dialogOwnerTag = n"None";
        this.m_dialogOptionCount = 0;
        ArrayClear(this.m_dialogOptionIds);
        ArrayClear(this.m_cachedDialogHubs.choiceHubs);

        let uiBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIInteractions);
        if IsDefined(uiBB) {
            let hubDef: ref<UIInteractionsDef> = GetAllBlackboardDefs().UIInteractions;
            let existing: DialogChoiceHubs = FromVariant<DialogChoiceHubs>(uiBB.GetVariant(hubDef.DialogChoiceHubs));
            let activeId: Int32 = uiBB.GetInt(hubDef.ActiveChoiceHubID);
            if (ArraySize(existing.choiceHubs) > 0 && this.IsOurDialogHubId(existing.choiceHubs[0].id)) || this.IsOurDialogHubId(activeId) {
                let empty: DialogChoiceHubs;
                let visInfo: VisualizersInfo;
                visInfo.activeVisId = -1;
                uiBB.SetVariant(hubDef.DialogChoiceHubs, ToVariant(empty), true);
                uiBB.SetInt(hubDef.ActiveChoiceHubID, -1, true);
                uiBB.SetInt(hubDef.SelectedIndex, -1, true);
                uiBB.SetVariant(hubDef.VisualizersInfo, ToVariant(visInfo), true);
            }
        }
        if IsDefined(this.m_dialogWidgetCtrl) {
            this.m_dialogWidgetCtrl.IcarusForceClose();
        }
    }

    public final func SelectDialogChoiceIndex(idx: Int32) -> Bool {
        if !this.m_dialogActive || idx < 0 || idx >= this.m_dialogOptionCount {
            return false;
        }
        this.m_dialogSelectedIdx = idx;
        let uiBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIInteractions);
        if IsDefined(uiBB) {
            uiBB.SetInt(GetAllBlackboardDefs().UIInteractions.SelectedIndex, this.m_dialogSelectedIdx, true);
        }
        if IsDefined(this.m_dialogWidgetCtrl) {
            this.m_dialogWidgetCtrl.OnDialogsSelectIndex(this.m_dialogSelectedIdx);
            this.m_dialogWidgetCtrl.IcarusEnsureVisible();
        }
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(this.GetGameInstance()).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            GameObject.PlaySoundEvent(player, n"ui_menu_hover");
        }
        return true;
    }

    public final func MoveDialogSelection(delta: Int32) -> Bool {
        if !this.m_dialogActive || this.m_dialogOptionCount <= 1 {
            return false;
        }
        let now: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
        if (now - this.m_lastDialogNavAt) < 0.06 {
            return true;
        }
        this.m_lastDialogNavAt = now;
        let nextIdx: Int32 = this.m_dialogSelectedIdx + delta;
        if nextIdx < 0 {
            nextIdx = this.m_dialogOptionCount - 1;
        } else if nextIdx >= this.m_dialogOptionCount {
            nextIdx = 0;
        }
        return this.SelectDialogChoiceIndex(nextIdx);
    }

    private final func EnsureActiveDialogHubVisible() -> Void {
        if !this.m_dialogActive || this.IsUiBlockingWorldInput() {
            return;
        }
        let uiBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIInteractions);
        if !IsDefined(uiBB) {
            return;
        }
        let hubDef: ref<UIInteractionsDef> = GetAllBlackboardDefs().UIInteractions;
        let existing: DialogChoiceHubs = FromVariant<DialogChoiceHubs>(uiBB.GetVariant(hubDef.DialogChoiceHubs));
        let curHubId: Int32 = this.m_dialogHubSeqId;
        let hasOurHub: Bool = ArraySize(existing.choiceHubs) > 0 && existing.choiceHubs[0].id == curHubId;
        let activeOk: Bool = uiBB.GetInt(hubDef.ActiveChoiceHubID) == curHubId;
        let visuallyOk: Bool = !IsDefined(this.m_dialogWidgetCtrl) || this.m_dialogWidgetCtrl.IcarusIsVisuallyOpen();
        if hasOurHub && activeOk && visuallyOk {
            return;
        }
        if ArraySize(this.m_cachedDialogHubs.choiceHubs) > 0 && IsDefined(this.m_dialogWidgetCtrl) {
            if !hasOurHub || !activeOk {
                let visInfo: VisualizersInfo;
                visInfo.activeVisId = curHubId;
                ArrayPush(visInfo.visIds, curHubId);
                uiBB.SetVariant(hubDef.DialogChoiceHubs, ToVariant(this.m_cachedDialogHubs), false);
                uiBB.SetInt(hubDef.ActiveChoiceHubID, curHubId, false);
                uiBB.SetInt(hubDef.SelectedIndex, this.m_dialogSelectedIdx, false);
                uiBB.SetVariant(hubDef.VisualizersInfo, ToVariant(visInfo), false);
            }
            if !visuallyOk {
                this.m_dialogWidgetCtrl.IcarusSyncAndReveal(ToVariant(this.m_cachedDialogHubs), curHubId, this.m_dialogSelectedIdx);
            } else {
                this.m_dialogWidgetCtrl.IcarusEnsureVisible();
            }
        }
    }

    public final func OnDialogConfirmPressed() -> Void {
        if !this.m_dialogActive {
            return;
        }
        if IsDefined(this.m_dialogWidgetCtrl) && !this.m_dialogWidgetCtrl.IcarusIsVisuallyOpen() && ArraySize(this.m_cachedDialogHubs.choiceHubs) > 0 {
            this.m_dialogWidgetCtrl.IcarusSyncAndReveal(ToVariant(this.m_cachedDialogHubs), this.m_dialogHubSeqId, this.m_dialogSelectedIdx);
        }
        let now: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
        if (now - this.m_dialogOpenedAt) >= 0.16 {
            this.m_dialogConfirmArmed = true;
        }
    }

    public final func ConfirmSelectedDialogChoice() -> Bool {
        if !this.m_dialogActive || this.m_dialogSelectedIdx < 0 || this.m_dialogSelectedIdx >= ArraySize(this.m_dialogOptionIds) {
            return false;
        }
        let now: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
        if !this.m_dialogConfirmArmed || (now - this.m_dialogOpenedAt) < 0.16 {
            return true;
        }
        this.m_dialogConfirmArmed = false;
        this.m_speechSkipBlockedUntil = now + 0.55;
        this.m_interactionGuardUntil = now + 0.55;
        let ownerTag: CName = this.m_dialogOwnerTag;
        let optionId: Int32 = this.m_dialogOptionIds[this.m_dialogSelectedIdx];
        this.HideDialogChoices();
        this.StopCurrentSpeechAudio();
        return this.HandleDialogOption(ownerTag, optionId);
    }

    // ---------------------------------------------------------------------------
    // Geometría Urbana, Look-At, Banners, Interacción [F], Mappin GPS y Lip-Sync
    // ---------------------------------------------------------------------------

    public final func FindGroundZUrban(pos: Vector4) -> Float {
        let startPos: Vector4 = new Vector4(pos.X, pos.Y, pos.Z + 0.55, 1.00);
        let endPos: Vector4 = new Vector4(pos.X, pos.Y, pos.Z - 3.50, 1.00);
        let sqs: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(this.GetGameInstance());
        if !IsDefined(sqs) {
            return pos.Z;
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
        return pos.Z;
    }

    public final func ComputeDistanceSq(a: Vector4, b: Vector4) -> Float {
        let dx: Float = a.X - b.X;
        let dy: Float = a.Y - b.Y;
        let dz: Float = a.Z - b.Z;
        return dx * dx + dy * dy + dz * dz;
    }

    public final func ApplyNpcLookAt(npc: ref<NPCPuppet>, player: ref<PlayerPuppet>) -> ref<LookAtAddEvent> {
        return this.ApplyNpcLookAtTarget(npc, player, true);
    }

    public final func ApplyNpcLookAtTarget(npc: ref<NPCPuppet>, target: ref<GameObject>, isPlayerTarget: Bool) -> ref<LookAtAddEvent> {
        if !IsDefined(npc) || !IsDefined(target) || npc.IsDead() {
            return null;
        }
        let lookEvt: ref<LookAtAddEvent> = new LookAtAddEvent();
        if isPlayerTarget {
            lookEvt.SetEntityTarget(target, n"pla_default_tgt", new Vector4(0.00, 0.00, 0.00, 0.00));
        } else {
            lookEvt.SetEntityTarget(target, n"Head", new Vector4(0.00, 0.00, 0.00, 0.00));
        }
        lookEvt.SetStyle(animLookAtStyle.Normal);
        lookEvt.request.transitionSpeed = 60.00;
        lookEvt.request.limits.softLimitDegrees = 360.00;
        lookEvt.request.limits.hardLimitDegrees = 270.00;
        lookEvt.request.limits.backLimitDegrees = 210.00;
        lookEvt.request.limits.hardLimitDistance = GetLookAtLimitDistanceValue(animLookAtLimitDistanceType.None);
        lookEvt.request.calculatePositionInParentSpace = true;
        lookEvt.bodyPart = n"Eyes";
        let parts: array<LookAtPartRequest>;
        let headReq: LookAtPartRequest;
        headReq.partName = n"Head";
        headReq.weight = isPlayerTarget ? 0.88 : 0.98;
        headReq.suppress = 0.72;
        headReq.mode = 0;
        ArrayPush(parts, headReq);
        let chestReq: LookAtPartRequest;
        chestReq.partName = n"Chest";
        chestReq.weight = isPlayerTarget ? 0.45 : 0.72;
        chestReq.suppress = 0.65;
        chestReq.mode = 0;
        ArrayPush(parts, chestReq);
        lookEvt.SetAdditionalPartsArray(parts);
        npc.QueueEvent(lookEvt);
        return lookEvt;
    }

    public final func ShowRelicBanner(key: CName, fallback: String) -> Void {
        let msgText: String = this.GetLoc(key, fallback);
        if Equals(msgText, "") {
            return;
        }
        let screenMsg: SimpleScreenMessage;
        screenMsg.isShown = true;
        screenMsg.message = msgText;
        screenMsg.duration = 5.50;
        screenMsg.type = SimpleMessageType.Relic;
        let notifBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UI_Notifications);
        if IsDefined(notifBB) {
            notifBB.SetVariant(GetAllBlackboardDefs().UI_Notifications.WarningMessage, ToVariant(screenMsg), true);
        }
    }

    // --- Interacción Nativa [F] en Mundo ---

    public final func IsOurInteractionHubId(id: Int32) -> Bool {
        return id == -985501;
    }

    public final func IsInteractionGuardActive() -> Bool {
        let now: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
        return now < this.m_interactionGuardUntil;
    }

    public final func IsNativeInteractionHubBlocking() -> Bool {
        let uiBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIInteractions);
        if !IsDefined(uiBB) {
            return false;
        }
        let hubDef: ref<UIInteractionsDef> = GetAllBlackboardDefs().UIInteractions;
        let existing: InteractionChoiceHubData = FromVariant<InteractionChoiceHubData>(uiBB.GetVariant(hubDef.InteractionChoiceHub));
        return existing.active && !this.IsOurInteractionHubId(existing.id);
    }

    public final func ShowWorldInteraction(
        kind: Int32,
        titleKey: CName,
        titleFallback: String,
        actionKey: CName,
        actionFallback: String,
        isTalkIcon: Bool,
        opt forceOverride: Bool
    ) -> Void {
        if this.IsInteractionGuardActive() || this.m_dialogActive || this.m_isPlayingDialogueSequence {
            this.HideWorldInteraction();
            return;
        }
        let uiBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIInteractions);
        if !IsDefined(uiBB) {
            return;
        }
        let hubDef: ref<UIInteractionsDef> = GetAllBlackboardDefs().UIInteractions;
        let existing: InteractionChoiceHubData = FromVariant<InteractionChoiceHubData>(uiBB.GetVariant(hubDef.InteractionChoiceHub));
        if existing.active && !this.IsOurInteractionHubId(existing.id) && !forceOverride {
            this.m_interactionShown = false;
            return;
        }
        if this.m_interactionShown && existing.active && this.IsOurInteractionHubId(existing.id) && this.m_interactionKind == kind {
            return;
        }

        let choice: InteractionChoiceData;
        choice.inputAction = n"Choice1";
        choice.rawInputKey = EInputKey.IK_F;
        choice.isHoldAction = false;
        choice.localizedName = this.GetLoc(actionKey, actionFallback);
        ChoiceTypeWrapper.SetType(choice.type, gameinteractionsChoiceType.QuestImportant);
        let iconRecord: wref<ChoiceCaptionIconPart_Record>;
        if isTalkIcon {
            iconRecord = TweakDBInterface.GetChoiceCaptionIconPartRecord(t"ChoiceCaptionParts.TalkIcon");
        }
        if !IsDefined(iconRecord) {
            iconRecord = TweakDBInterface.GetChoiceCaptionIconPartRecord(t"ChoiceCaptionParts.UseIcon");
        }
        if IsDefined(iconRecord) {
            InteractionChoiceCaption.AddPartFromRecord(choice.captionParts, iconRecord);
        }

        let data: InteractionChoiceHubData;
        data.id = -985501;
        data.active = true;
        data.flags = EVisualizerDefinitionFlags.None;
        data.title = this.GetLoc(titleKey, titleFallback);
        ArrayPush(data.choices, choice);

        let visInfo: VisualizersInfo;
        visInfo.activeVisId = -985501;
        ArrayPush(visInfo.visIds, -985501);

        uiBB.SetVariant(hubDef.InteractionChoiceHub, ToVariant(data), true);
        uiBB.SetVariant(hubDef.VisualizersInfo, ToVariant(visInfo), true);
        this.m_interactionShown = true;
        this.m_interactionKind = kind;
    }

    public final func HideWorldInteraction() -> Void {
        if !this.m_interactionShown {
            return;
        }
        this.m_interactionShown = false;
        this.m_interactionKind = 0;
        let uiBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIInteractions);
        if !IsDefined(uiBB) {
            return;
        }
        let hubDef: ref<UIInteractionsDef> = GetAllBlackboardDefs().UIInteractions;
        let existing: InteractionChoiceHubData = FromVariant<InteractionChoiceHubData>(uiBB.GetVariant(hubDef.InteractionChoiceHub));
        if this.IsOurInteractionHubId(existing.id) {
            let empty: InteractionChoiceHubData;
            empty.id = -985501;
            empty.active = false;
            let visInfo: VisualizersInfo;
            visInfo.activeVisId = -1;
            uiBB.SetVariant(hubDef.InteractionChoiceHub, ToVariant(empty), true);
            uiBB.SetVariant(hubDef.VisualizersInfo, ToVariant(visInfo), true);
        }
    }

    public final func HideWorldInteractionForRange(minKind: Int32, maxKind: Int32) -> Void {
        if this.m_interactionShown && this.m_interactionKind >= minKind && this.m_interactionKind <= maxKind {
            this.HideWorldInteraction();
        }
    }

    public final func TryHandleWorldInteractionInput() -> Bool {
        if !this.m_interactionShown || this.m_interactionKind <= 0 || this.m_isPlayingDialogueSequence || this.m_dialogActive || this.IsUiBlockingWorldInput() || this.IsInteractionGuardActive() {
            return false;
        }
        let now: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
        this.m_interactionGuardUntil = now + 0.45;
        this.m_speechSkipBlockedUntil = now + 0.45;
        let kind: Int32 = this.m_interactionKind;
        this.HideWorldInteraction();
        if kind >= 500 && kind < 520 && IsDefined(this.m_act05) {
            return this.m_act05.HandleInteraction(kind);
        }
        if kind >= 400 && kind < 420 && IsDefined(this.m_act04) {
            return this.m_act04.HandleInteraction(kind);
        }
        if kind >= 300 && kind < 320 && IsDefined(this.m_act03) {
            return this.m_act03.HandleInteraction(kind);
        }
        if kind >= 240 && kind < 260 && IsDefined(this.m_act02Takeoff) {
            return this.m_act02Takeoff.HandleInteraction(kind);
        }
        if kind >= 220 && kind < 240 && IsDefined(this.m_act02Substation) {
            return this.m_act02Substation.HandleInteraction(kind);
        }
        if kind >= 200 && kind < 220 && IsDefined(this.m_act02Ines) {
            return this.m_act02Ines.HandleInteraction(kind);
        }
        if kind >= 110 && kind < 120 && IsDefined(this.m_act01Archive) {
            return this.m_act01Archive.HandleInteraction(kind);
        }
        if kind >= 100 && kind < 200 && IsDefined(this.m_act01) {
            return this.m_act01.HandleInteraction(kind);
        }
        return false;
    }

    // --- Marcador GPS Amarillo Nativo (.journal gameJournalQuestMapPin + Fallback Anti-Duplicado) ---

    public final func GetAllJournalPinPaths() -> array<String> {
        let paths: array<String>;
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_00/01_p0_meet_dante/mp_p0_meet_dante");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_01/01_a1_meet_salgado/mp_a1_meet_salgado");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_01/02a_a1_meet_dante_archive/mp_a1_dante_briefing");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_01/02_a1_contractor_archive/mp_a1_contractor_archive");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_01/03_a1_contractor_vault/mp_a1_contractor_vault");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_02/01_a2_meet_ines/mp_a2_meet_ines");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_02/02_a2_border_substation/mp_a2_border_substation");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_02/03_a2_return_workshop/mp_a2_return_workshop");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_02/04_a2_first_flight/mp_a2_first_flight");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_03/01_a3_telemetry_tower/mp_a3_telemetry_tower");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_03/02_a3_silent_watch/mp_a3_silent_watch");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_04/01_a4_cloud_platform/mp_a4_cloud_platform");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_04/02_a4_confront_vera/mp_a4_confront_vera");
        ArrayPush(paths, "quests/side_quest/project_icarus_quest/phase_05/01_a5_above_the_lights/mp_a5_above_the_lights");
        return paths;
    }

    public final func ShouldUnlockArchiveWarehouseDoor(doorPos: Vector4) -> Bool {
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(this.GetGameInstance());
        if !IsDefined(qs) || qs.GetFact(n"icarus_a1_state") < 40 {
            return false;
        }
        let whCenter: Vector4 = new Vector4(-1580.00, 3042.00, 9.00, 1.00);
        let dx: Float = doorPos.X - whCenter.X;
        let dy: Float = doorPos.Y - whCenter.Y;
        return (dx * dx + dy * dy) <= 4225.00;
    }

    // Capa 3 (Saneamiento Universal de Interiores Reutilizados): ámbito activo del Almacén de Northside
    public final func IsArchiveWarehouseSanitizerActive() -> Bool {
        let game: GameInstance = this.GetGameInstance();
        let qs: ref<QuestsSystem> = GameInstance.GetQuestsSystem(game);
        if !IsDefined(qs) || qs.GetFact(n"icarus_p0_state") < 20 || qs.GetFact(n"icarus_a1_state") < 40 {
            return false;
        }
        if IsDefined(this.m_act01Archive) && this.m_act01Archive.IsInsideWarehouseSanitizedZone() {
            return true;
        }
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if IsDefined(player) {
            return this.ComputeDistanceSq(player.GetWorldPosition(), new Vector4(-1580.00, 3042.00, 9.00, 1.00)) <= 6400.00;
        }
        return false;
    }

    public final func IsInsideSanitizedArchiveInterior(pos: Vector4) -> Bool {
        if !this.IsArchiveWarehouseSanitizerActive() {
            return false;
        }
        if pos.Z < 3.00 || pos.Z > 24.00 {
            return false;
        }
        let whCenter: Vector4 = new Vector4(-1580.00, 3042.00, 9.00, 1.00);
        let dx: Float = pos.X - whCenter.X;
        let dy: Float = pos.Y - whCenter.Y;
        return (dx * dx + dy * dy) <= 4624.00;
    }

    public final func IsIcarusOwnedEntity(obj: wref<GameObject>) -> Bool {
        if !IsDefined(obj) {
            return false;
        }
        if IsDefined(this.m_act01Archive) && this.m_act01Archive.OwnsEntityId(obj.GetEntityID()) {
            return true;
        }
        return false;
    }

    public final func ClearPlayerSecurityZoneBanner(player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(player) {
            return;
        }
        let bbSystem: ref<BlackboardSystem> = GameInstance.GetBlackboardSystem(this.GetGameInstance());
        if !IsDefined(bbSystem) {
            return;
        }
        let psmBB: ref<IBlackboard> = bbSystem.GetLocalInstanced(player.GetEntityID(), GetAllBlackboardDefs().PlayerStateMachine);
        if IsDefined(psmBB) {
            let cleanZone: SecurityAreaData;
            cleanZone.securityAreaType = ESecurityAreaType.DISABLED;
            cleanZone.accessLevel = ESecurityAccessLevel.ESL_NONE;
            cleanZone.shouldHideOnMinimap = true;
            psmBB.SetVariant(GetAllBlackboardDefs().PlayerStateMachine.SecurityZoneData, ToVariant(cleanZone), true);
        }
    }

    public final func TrackQuestObjective(objectivePath: String) -> Void {
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(this.GetGameInstance());
        if !IsDefined(jm) || Equals(objectivePath, "") {
            return;
        }
        let objEntry: wref<JournalEntry> = jm.GetEntryByString(objectivePath, "gameJournalQuestObjective");
        if IsDefined(objEntry) {
            jm.TrackEntry(objEntry);
        }
    }

    public final func DeactivateJournalPinList(pinPaths: array<String>) -> Void {
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(this.GetGameInstance());
        if !IsDefined(jm) {
            return;
        }
        for pp in pinPaths {
            let pinEntry: wref<JournalEntry> = jm.GetEntryByString(pp, "gameJournalQuestMapPin");
            if IsDefined(pinEntry) && Equals(jm.GetEntryState(pinEntry), gameJournalEntryState.Active) {
                jm.ChangeEntryState(pp, "gameJournalQuestMapPin", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            }
        }
    }

    public final func ClearJournalPinsAndResetSync(pinPaths: array<String>) -> Void {
        this.DeactivateJournalPinList(pinPaths);
        this.m_journalPinSyncedTag = 0;
        this.m_journalPinRetryTicks = 0;
    }

    public final func HasActiveJournalQuestMappin(objectivePath: String) -> Bool {
        if Equals(objectivePath, "") {
            return false;
        }
        let game: GameInstance = this.GetGameInstance();
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(game);
        let ms: ref<MappinSystem> = GameInstance.GetMappinSystem(game);
        if !IsDefined(jm) || !IsDefined(ms) {
            return false;
        }
        let objEntry: wref<JournalEntry> = jm.GetEntryByString(objectivePath, "gameJournalQuestObjective");
        if !IsDefined(objEntry) {
            return false;
        }
        let positions: array<Vector3>;
        let hash: Uint32 = Cast<Uint32>(jm.GetEntryHash(objEntry));
        return ms.GetQuestMappinPositionsByObjective(hash, positions) && ArraySize(positions) > 0;
    }

    public final func ActivateObjectiveWithPin(
        stageTag: Int32,
        questPath: String,
        phasePath: String,
        objPath: String,
        pinPath: String,
        descPath: String,
        allPinPaths: array<String>,
        notifyObjective: Bool
    ) -> Void {
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(this.GetGameInstance());
        if !IsDefined(jm) || Equals(objPath, "") {
            return;
        }
        let qEntry: wref<JournalEntry> = jm.GetEntryByString(questPath, "gameJournalQuest");
        if IsDefined(qEntry) && NotEquals(jm.GetEntryState(qEntry), gameJournalEntryState.Active) {
            jm.ChangeEntryState(questPath, "gameJournalQuest", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
        }
        let pEntry: wref<JournalEntry> = jm.GetEntryByString(phasePath, "gameJournalQuestPhase");
        if IsDefined(pEntry) && NotEquals(jm.GetEntryState(pEntry), gameJournalEntryState.Active) {
            jm.ChangeEntryState(phasePath, "gameJournalQuestPhase", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
        }

        this.DeactivateJournalPinList(allPinPaths);

        if NotEquals(descPath, "") {
            jm.ChangeEntryState(descPath, "gameJournalQuestDescription", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
        }

        let shouldTrack: Bool = notifyObjective || this.IsIcarusQuestTrackedInJournal();
        let objEntry: wref<JournalEntry> = jm.GetEntryByString(objPath, "gameJournalQuestObjective");
        if IsDefined(objEntry) && Equals(jm.GetEntryState(objEntry), gameJournalEntryState.Active) {
            jm.ChangeEntryState(objPath, "gameJournalQuestObjective", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
        }
        if NotEquals(pinPath, "") {
            jm.ChangeEntryState(pinPath, "gameJournalQuestMapPin", gameJournalEntryState.Active, JournalNotifyOption.DoNotNotify);
        }
        jm.ChangeEntryState(objPath, "gameJournalQuestObjective", gameJournalEntryState.Active, notifyObjective ? JournalNotifyOption.Notify : JournalNotifyOption.DoNotNotify);
        for pp in allPinPaths {
            if NotEquals(pp, pinPath) {
                jm.ChangeEntryState(pp, "gameJournalQuestMapPin", gameJournalEntryState.Inactive, JournalNotifyOption.DoNotNotify);
            }
        }

        if shouldTrack {
            this.TrackQuestObjective(objPath);
        }
        if this.HasActiveJournalQuestMappin(objPath) {
            this.ClearMappin();
        }
        this.m_journalPinSyncedTag = stageTag;
        if notifyObjective {
            this.m_journalPinRetryTicks = 0;
        }
    }

    public final func SyncObjectivePinLoop(
        stageTag: Int32,
        questPath: String,
        phasePath: String,
        objPath: String,
        pinPath: String,
        allPinPaths: array<String>
    ) -> Void {
        if stageTag <= 0 || Equals(objPath, "") {
            if this.m_journalPinSyncedTag != 0 {
                this.ClearJournalPinsAndResetSync(allPinPaths);
            }
            return;
        }
        if this.m_journalPinSyncedTag != stageTag {
            this.m_journalPinRetryTicks = 0;
            this.ActivateObjectiveWithPin(stageTag, questPath, phasePath, objPath, pinPath, "", allPinPaths, false);
            return;
        }
        if !this.HasActiveJournalQuestMappin(objPath) && this.m_journalPinRetryTicks < 18 {
            this.m_journalPinRetryTicks += 1;
            if this.m_journalPinRetryTicks == 6 || this.m_journalPinRetryTicks == 15 {
                this.ActivateObjectiveWithPin(stageTag, questPath, phasePath, objPath, pinPath, "", allPinPaths, false);
            }
        }
    }

    public final func UpdateFallbackMappin(
        stageTag: Int32,
        objPath: String,
        pinPos: Vector4,
        title: String,
        desc: String
    ) -> Void {
        if this.HasActiveJournalQuestMappin(objPath) {
            this.ClearMappin();
            return;
        }
        let ms: ref<MappinSystem> = GameInstance.GetMappinSystem(this.GetGameInstance());
        if !IsDefined(ms) {
            return;
        }
        if this.m_hasMappin && this.m_mappinStageTag == stageTag && Equals(this.m_mappinDesc, desc) {
            ms.SetMappinPosition(this.m_mappinId, pinPos);
            return;
        }
        this.RegisterQuestMappin(pinPos, stageTag, title, desc);
    }

    public final func UpdateAlwaysVisibleMappin(
        stageTag: Int32,
        pinPos: Vector4,
        title: String,
        desc: String
    ) -> Void {
        let ms: ref<MappinSystem> = GameInstance.GetMappinSystem(this.GetGameInstance());
        if !IsDefined(ms) {
            return;
        }
        if this.m_hasMappin && this.m_mappinStageTag == stageTag && Equals(this.m_mappinDesc, desc) {
            ms.SetMappinPosition(this.m_mappinId, pinPos);
            return;
        }
        this.RegisterQuestMappin(pinPos, stageTag, title, desc);
    }

    public final func HasActiveMappin() -> Bool {
        return this.m_hasMappin;
    }

    public final func RegisterQuestMappin(pinPos: Vector4, stageTag: Int32, title: String, desc: String) -> Void {
        let ms: ref<MappinSystem> = GameInstance.GetMappinSystem(this.GetGameInstance());
        if !IsDefined(ms) {
            return;
        }
        if this.m_hasMappin {
            this.ClearMappin();
        }
        this.m_mappinTitle = title;
        this.m_mappinDesc = desc;
        let data: MappinData;
        data.mappinType = t"Mappins.IcarusQuestMappin";
        data.variant = gamedataMappinVariant.DefaultQuestVariant;
        data.active = true;
        data.visibleThroughWalls = true;
        data.debugCaption = this.m_mappinDesc;
        data.scriptData = new IcarusMappinData();
        this.m_isRegisteringMappin = true;
        this.m_mappinId = ms.RegisterMappin(data, pinPos);
        this.m_hasMappin = true;
        this.m_isRegisteringMappin = false;
        this.m_mappinStageTag = stageTag;
    }

    public final func ClearMappin() -> Void {
        this.m_activeMapPinCtrl = null;
        this.m_isRegisteringMappin = false;
        if !this.m_hasMappin {
            return;
        }
        let ms: ref<MappinSystem> = GameInstance.GetMappinSystem(this.GetGameInstance());
        if IsDefined(ms) {
            if Equals(ms.GetManuallyTrackedMappinID(), this.m_mappinId) {
                ms.UntrackMappin();
            }
            ms.UnregisterMappin(this.m_mappinId);
        }
        this.m_hasMappin = false;
        this.m_mappinStageTag = -1;
    }

    public final func IsIcarusMappin(mappin: wref<IMappin>) -> Bool {
        if !IsDefined(mappin) {
            return false;
        }
        if IsDefined(mappin.GetScriptData() as IcarusMappinData) {
            return true;
        }
        if this.m_isRegisteringMappin && Equals(mappin.GetVariant(), gamedataMappinVariant.DefaultQuestVariant) {
            return true;
        }
        return this.m_hasMappin && Equals(mappin.GetNewMappinID(), this.m_mappinId);
    }

    public final func GetMappinTitle() -> String = this.m_mappinTitle;
    public final func GetMappinDesc() -> String = this.m_mappinDesc;

    public final func IsIcarusQuestTrackedInJournal() -> Bool {
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(this.GetGameInstance());
        if !IsDefined(jm) {
            return false;
        }
        let tracked: wref<JournalEntry> = jm.GetTrackedEntry();
        if !IsDefined(tracked) {
            return false;
        }
        let tid: String = tracked.GetId();
        if Equals(tid, "01_p0_meet_dante") || Equals(tid, "01_a1_meet_salgado") || Equals(tid, "02a_a1_meet_dante_archive") || Equals(tid, "02_a1_contractor_archive") || Equals(tid, "03_a1_contractor_vault") || Equals(tid, "01_a2_meet_ines") || Equals(tid, "02_a2_border_substation") || Equals(tid, "03_a2_return_workshop") || Equals(tid, "04_a2_first_flight") || Equals(tid, "01_a3_telemetry_tower") || Equals(tid, "02_a3_silent_watch") || Equals(tid, "01_a4_cloud_platform") || Equals(tid, "02_a4_confront_vera") || Equals(tid, "01_a5_above_the_lights") || Equals(tid, "02_a5_beyond_the_neon") {
            return true;
        }
        let p1: wref<JournalEntry> = jm.GetParentEntry(tracked);
        let p2: wref<JournalEntry> = IsDefined(p1) ? jm.GetParentEntry(p1) : null;
        return IsDefined(p2) && Equals(p2.GetId(), "project_icarus_quest");
    }

    public final func IsIcarusJournalQuestMappin(mappin: wref<IMappin>) -> Bool {
        if !IsDefined(mappin) || !mappin.IsQuestMappin() || !this.IsIcarusQuestTrackedInJournal() {
            return false;
        }
        let qm: wref<QuestMappin> = mappin as QuestMappin;
        if !IsDefined(qm) {
            return false;
        }
        let jm: ref<JournalManager> = GameInstance.GetJournalManager(this.GetGameInstance());
        if !IsDefined(jm) {
            return false;
        }
        let hash: Uint32 = qm.GetJournalPathHash();
        let tracked: wref<JournalEntry> = jm.GetTrackedEntry();
        if IsDefined(tracked) && Equals(Cast<Uint32>(jm.GetEntryHash(tracked)), hash) {
            return true;
        }
        let pinPaths: array<String> = this.GetAllJournalPinPaths();
        for pp in pinPaths {
            let pinEntry: wref<JournalEntry> = jm.GetEntryByString(pp, "gameJournalQuestMapPin");
            if IsDefined(pinEntry) && Equals(Cast<Uint32>(jm.GetEntryHash(pinEntry)), hash) {
                return true;
            }
        }
        return false;
    }

    public final func IsIcarusAnyMappin(mappin: wref<IMappin>) -> Bool {
        return this.IsIcarusMappin(mappin) || this.IsIcarusJournalQuestMappin(mappin);
    }

    public final func SetActiveWorldMap(wm: wref<WorldMapMenuGameController>, ready: Bool) -> Void {
        this.m_activeWorldMap = wm;
        this.m_worldMapReady = ready;
        if !IsDefined(wm) {
            this.m_activeMapPinCtrl = null;
            return;
        }
        if ready && IsDefined(this.m_activeMapPinCtrl) {
            let cb: ref<IcarusWorldMapTrackCallback> = new IcarusWorldMapTrackCallback();
            cb.system = this;
            GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, 0.05, false);
        }
    }

    public final func NotifyWorldMapMappinReady(ctrl: ref<BaseWorldMapMappinController>) -> Void {
        this.m_activeMapPinCtrl = ctrl;
        if this.m_worldMapReady && IsDefined(this.m_activeWorldMap) {
            let cb: ref<IcarusWorldMapTrackCallback> = new IcarusWorldMapTrackCallback();
            cb.system = this;
            GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, 0.05, false);
        }
    }

    public final func OnDeferredWorldMapAutoTrack() -> Void {
        if IsDefined(this.m_activeWorldMap) && IsDefined(this.m_activeMapPinCtrl) && this.m_hasMappin && this.IsIcarusQuestTrackedInJournal() {
            this.m_activeWorldMap.IcarusTryAutoTrack(this.m_activeMapPinCtrl);
        }
    }

    // --- Sincronización Labial JALI 30 FPS & Gestos Workspot en NPCs ---

    public final func IsActiveLipSyncEntity(id: EntityID) -> Bool {
        return this.m_lipSyncActiveClip > 0 && EntityID.IsDefined(this.m_lipSyncEntityId) && Equals(this.m_lipSyncEntityId, id);
    }

    private final func ApplyIcarusNpcLipSync(npc: ref<NPCPuppet>, slot: Int32, bank: Int32, clip: Int32, weight: Float) -> Void {
        if !IsDefined(npc) {
            return;
        }
        let feat: ref<AnimFeature_IcarusLipSync> = new AnimFeature_IcarusLipSync();
        feat.slot = slot;
        feat.bank = bank;
        feat.clip = clip;
        feat.weight = weight;
        AnimationControllerComponent.ApplyFeatureToReplicate(npc, n"IcarusLipSync", feat);
    }

    private final func StartNpcLipSync(eventName: CName, speakerTag: CName, targetId: EntityID, duration: Float, clipId: Int32) -> Void {
        let game: GameInstance = this.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) || !EntityID.IsDefined(targetId) {
            return;
        }
        let npc: ref<NPCPuppet> = GameInstance.FindEntityByID(game, targetId) as NPCPuppet;
        if !IsDefined(npc) || npc.IsDead() {
            return;
        }
        if EntityID.IsDefined(this.m_lipSyncEntityId) && NotEquals(this.m_lipSyncEntityId, targetId) {
            this.StopNpcLipSyncInternal(true);
        }
        this.m_lipSyncToken += 1;
        this.m_lipSyncEntityId = targetId;
        this.m_lipSyncSpeakerTag = speakerTag;
        this.m_lipSyncRemaining = MaxF(0.80, duration);
        this.m_lipSyncStartedAt = EngineTime.ToFloat(GameInstance.GetSimTime(game));
        this.m_lipSyncActiveClip = clipId;
        this.m_lipSyncSlot = (this.m_lipSyncSlot == 1) ? 2 : 1;

        if (!IsDefined(this.m_act02Ines) || !this.m_act02Ines.OwnsActorEntity(targetId)) && (!IsDefined(this.m_act02Substation) || !this.m_act02Substation.OwnsActorEntity(targetId)) && (!IsDefined(this.m_act02Takeoff) || !this.m_act02Takeoff.OwnsActorEntity(targetId)) && (!IsDefined(this.m_act03) || !this.m_act03.OwnsActorEntity(targetId)) && (!IsDefined(this.m_act04) || !this.m_act04.OwnsActorEntity(targetId)) && (!IsDefined(this.m_act05) || !this.m_act05.OwnsActorEntity(targetId)) {
            this.ApplyNpcLookAt(npc, player);
        }
        if clipId > 0 {
            this.ApplyIcarusNpcLipSync(npc, this.m_lipSyncSlot, 1, clipId, 1.00);
        }
        this.ScheduleNpcBodyChoreography(npc, eventName, duration);

        let cb: ref<IcarusLipSyncCallback> = new IcarusLipSyncCallback();
        cb.system = this;
        cb.token = this.m_lipSyncToken;
        GameInstance.GetDelaySystem(game).DelayCallback(cb, 0.10, false);
    }

    public final func OnLipSyncTick(token: Int32) -> Void {
        if token != this.m_lipSyncToken || !EntityID.IsDefined(this.m_lipSyncEntityId) {
            return;
        }
        let game: GameInstance = this.GetGameInstance();
        let elapsed: Float = EngineTime.ToFloat(GameInstance.GetSimTime(game)) - this.m_lipSyncStartedAt;
        if elapsed >= this.m_lipSyncRemaining {
            this.StopNpcLipSyncInternal(true);
            return;
        }
        let cb: ref<IcarusLipSyncCallback> = new IcarusLipSyncCallback();
        cb.system = this;
        cb.token = token;
        GameInstance.GetDelaySystem(game).DelayCallback(cb, 0.10, false);
    }

    private final func StopNpcLipSyncInternal(returnBodyToIdle: Bool) -> Void {
        this.m_lipSyncToken += 1;
        this.m_bodyBeatToken += 1;
        this.m_lipSyncRemaining = 0.00;
        let prevEntity: EntityID = this.m_lipSyncEntityId;
        this.m_lipSyncActiveClip = 0;

        let game: GameInstance = this.GetGameInstance();
        if EntityID.IsDefined(prevEntity) {
            let npc: ref<NPCPuppet> = GameInstance.FindEntityByID(game, prevEntity) as NPCPuppet;
            if IsDefined(npc) && !npc.IsDead() {
                this.ApplyIcarusNpcLipSync(npc, 0, 1, 0, 0.00);
                if returnBodyToIdle {
                    this.TriggerNpcBodyGesture(npc, 4, true);
                }
            }
        }
        if returnBodyToIdle {
            this.m_lipSyncEntityId = new EntityID();
            this.m_lipSyncSpeakerTag = n"None";
        }
    }

    private final func TriggerNpcBodyGesture(npc: ref<NPCPuppet>, entryId: Int32, instant: Bool) -> Void {
        if !IsDefined(npc) || npc.IsDead() || entryId <= 0 {
            return;
        }
        let ws: ref<WorkspotGameSystem> = GameInstance.GetWorkspotSystem(this.GetGameInstance());
        if IsDefined(ws) && ws.IsActorInWorkspot(npc) {
            ws.SendJumpCommandEnt(npc, entryId, instant);
        }
    }

    public final func OnBodyBeatTick(token: Int32, entityId: EntityID, entryId: Int32, instant: Bool) -> Void {
        if token != this.m_bodyBeatToken || !EntityID.IsDefined(entityId) {
            return;
        }
        let npc: ref<NPCPuppet> = GameInstance.FindEntityByID(this.GetGameInstance(), entityId) as NPCPuppet;
        if IsDefined(npc) && !npc.IsDead() {
            this.TriggerNpcBodyGesture(npc, entryId, instant);
        }
    }

    private final func ScheduleBodyBeat(entityId: EntityID, delaySec: Float, entryId: Int32, instant: Bool) -> Void {
        let cb: ref<IcarusBodyBeatCallback> = new IcarusBodyBeatCallback();
        cb.system = this;
        cb.token = this.m_bodyBeatToken;
        cb.entityId = entityId;
        cb.entryId = entryId;
        cb.allowInstant = instant;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, MaxF(0.05, delaySec), false);
    }

    private final func ScheduleNpcBodyChoreography(npc: ref<NPCPuppet>, eventName: CName, duration: Float) -> Void {
        if !IsDefined(npc) {
            return;
        }
        let g1: Int32 = 22;
        let g2: Int32 = 23;
        let g3: Int32 = 27;
        switch eventName {
            case n"icarus_a5_s1_salgado_consolidate":
                g1 = 22;
                g2 = 24;
                g3 = 31;
                break;
            case n"icarus_a5_s1_ines_warning":
                g1 = 23;
                g2 = 29;
                g3 = 21;
                break;
            case n"icarus_a5_s1_ines_metadata":
                g1 = 22;
                g2 = 28;
                g3 = 24;
                break;
            case n"icarus_a5_s1_dante_orbit":
                g1 = 23;
                g2 = 29;
                g3 = 25;
                break;
            case n"icarus_a5_s1_salgado_orbit":
                g1 = 23;
                g2 = 27;
                g3 = 0;
                break;
            case n"icarus_a4_s2_vera_open":
                g1 = 21;
                g2 = 22;
                g3 = 23;
                break;
            case n"icarus_a4_s2_vera_blink_1":
                g1 = 23;
                g2 = 22;
                g3 = 21;
                break;
            case n"icarus_a4_s2_vera_blink_2":
                g1 = 22;
                g2 = 21;
                g3 = 24;
                break;
            case n"icarus_a4_s2_vera_control":
                g1 = 22;
                g2 = 23;
                g3 = 21;
                break;
            case n"icarus_a4_s2_vera_why_hunt":
                g1 = 21;
                g2 = 24;
                g3 = 22;
                break;
            case n"icarus_a4_s2_vera_leave":
                g1 = 24;
                g2 = 21;
                g3 = 0;
                break;
            case n"icarus_a1_s1_dante_intro":
                g1 = 22;
                g2 = 23;
                g3 = 27;
                break;
            case n"icarus_a1_s1_dante_ans_merc":
                g1 = 24;
                g2 = 31;
                g3 = 22;
                break;
            case n"icarus_a1_s1_dante_ans_krash":
                g1 = 23;
                g2 = 25;
                g3 = 28;
                break;
            case n"icarus_a1_s1_dante_go_workshop":
                g1 = 29;
                g2 = 34;
                g3 = 0;
                break;
            case n"icarus_a1_s2_dante_ask_bartmoss":
                g1 = 23;
                g2 = 31;
                g3 = 0;
                break;
            case n"icarus_a1_s2_salgado_intro":
                g1 = 22;
                g2 = 34;
                g3 = 23;
                break;
            case n"icarus_a1_s2_salgado_explains":
                g1 = 23;
                g2 = 25;
                g3 = 24;
                break;
            case n"icarus_a1_s2_salgado_ans_reprogram":
                g1 = 33;
                g2 = 26;
                g3 = 22;
                break;
            case n"icarus_a1_s2_salgado_ans_bartmoss_1":
                g1 = 24;
                g2 = 30;
                g3 = 22;
                break;
            case n"icarus_a1_s2_salgado_ans_bartmoss_2":
                g1 = 21;
                g2 = 23;
                g3 = 30;
                break;
            case n"icarus_a1_s2_salgado_ans_lead":
                g1 = 25;
                g2 = 28;
                g3 = 22;
                break;
            case n"icarus_a1_s2_salgado_accept":
                g1 = 29;
                g2 = 27;
                g3 = 0;
                break;
            case n"icarus_a1_s3_dante_bingo":
                g1 = 22;
                g2 = 31;
                g3 = 25;
                break;
            case n"icarus_a1_s3_dante_ines_lead":
                g1 = 29;
                g2 = 23;
                g3 = 27;
                break;
            case n"icarus_a1_s3_dante_brief_01":
                g1 = 23;
                g2 = 31;
                g3 = 25;
                break;
            case n"icarus_a1_s3_dante_brief_02":
                g1 = 29;
                g2 = 22;
                g3 = 0;
                break;
            case n"icarus_a2_s1_ines_intro":
                g1 = 22;
                g2 = 29;
                g3 = 31;
                break;
            case n"icarus_a2_s1_salgado_intro":
                g1 = 23;
                g2 = 25;
                g3 = 29;
                break;
            case n"icarus_a2_s1_ines_ans_2044_1":
                g1 = 28;
                g2 = 30;
                g3 = 23;
                break;
            case n"icarus_a2_s1_dante_ask_2044":
                g1 = 23;
                g2 = 31;
                g3 = 0;
                break;
            case n"icarus_a2_s1_ines_ans_2044_2":
                g1 = 24;
                g2 = 32;
                g3 = 22;
                break;
            case n"icarus_a2_s1_ines_ans_ice":
                g1 = 29;
                g2 = 25;
                g3 = 21;
                break;
            case n"icarus_a2_s1_dante_ans_2044":
                g1 = 26;
                g2 = 33;
                g3 = 22;
                break;
            case n"icarus_a2_s1_ines_accept":
                g1 = 31;
                g2 = 29;
                g3 = 24;
                break;
            case n"icarus_a2_s2_ines_open":
                g1 = 23;
                g2 = 29;
                g3 = 31;
                break;
            case n"icarus_a2_s2_dante_spike":
                g1 = 25;
                g2 = 34;
                g3 = 22;
                break;
            case n"icarus_a2_s2_alt_intro":
                g1 = 28;
                g2 = 21;
                g3 = 31;
                break;
            case n"icarus_a2_s2_alt_ans_who":
                g1 = 22;
                g2 = 29;
                g3 = 23;
                break;
            case n"icarus_a2_s2_alt_ans_beyond_1":
                g1 = 30;
                g2 = 28;
                g3 = 21;
                break;
            case n"icarus_a2_s2_alt_ans_beyond_2":
                g1 = 24;
                g2 = 32;
                g3 = 29;
                break;
            case n"icarus_a2_s2_alt_ans_why_1":
                g1 = 23;
                g2 = 29;
                g3 = 38;
                break;
            case n"icarus_a2_s2_alt_ans_why_2":
                g1 = 28;
                g2 = 31;
                g3 = 22;
                break;
            case n"icarus_a2_s2_alt_ans_accept":
                g1 = 31;
                g2 = 23;
                g3 = 0;
                break;
            case n"icarus_a2_s2_dante_wake":
                g1 = 24;
                g2 = 31;
                g3 = 0;
                break;
            case n"icarus_a2_s2_ines_wake":
                g1 = 34;
                g2 = 29;
                g3 = 23;
                break;
            default:
                g1 = 22;
                g2 = 0;
                g3 = 0;
                break;
        }
        let entId: EntityID = npc.GetEntityID();
        this.m_bodyBeatToken += 1;
        this.ScheduleBodyBeat(entId, 0.08, g1, true);
        if g2 > 0 && duration > 4.50 {
            let effT2: Float = (g3 > 0) ? (duration * 0.36) : (duration * 0.48);
            this.ScheduleBodyBeat(entId, effT2, g2, false);
        }
        if g3 > 0 && duration > 8.00 {
            this.ScheduleBodyBeat(entId, duration * 0.70, g3, false);
        }
    }

    // --- Overlay Fullscreen de Alt Cunningham en el Muro Negro (.bk2 Escena 2.2B) ---

    private final func FindHudVirtualWindowAndDirectChild(
        widget: wref<inkWidget>,
        out hudWindow: wref<inkCompoundWidget>,
        out directChild: wref<inkWidget>
    ) -> Bool {
        if !IsDefined(widget) {
            return false;
        }
        let cur: wref<inkWidget> = widget;
        let lastChild: wref<inkWidget> = widget;
        let topCompound: wref<inkCompoundWidget> = null;
        while IsDefined(cur) {
            let parent: wref<inkWidget> = cur.GetParentWidget();
            if !IsDefined(parent) {
                break;
            }
            if parent.IsA(n"inkVirtualWindow") {
                hudWindow = parent as inkCompoundWidget;
                directChild = cur;
                return IsDefined(hudWindow);
            }
            let asComp: wref<inkCompoundWidget> = parent as inkCompoundWidget;
            if IsDefined(asComp) {
                topCompound = asComp;
                lastChild = cur;
            }
            cur = parent;
        }
        if IsDefined(topCompound) {
            hudWindow = topCompound;
            directChild = lastChild;
            return true;
        }
        return false;
    }

    private final func RestoreLimboHiddenHudWidgets() -> Void {
        let count: Int32 = ArraySize(this.m_limboHiddenHudWidgets);
        let i: Int32 = 0;
        while i < count {
            let w: wref<inkWidget> = this.m_limboHiddenHudWidgets[i];
            if IsDefined(w) {
                w.SetVisible(true);
            }
            i += 1;
        }
        ArrayClear(this.m_limboHiddenHudWidgets);
    }

    private final func EnsureAltLimboOverlayMounted() -> Bool {
        let game: GameInstance = this.GetGameInstance();
        let hudWindow: wref<inkCompoundWidget> = null;
        let dlgSlot: wref<inkWidget> = null;
        let subSlot: wref<inkWidget> = null;

        if IsDefined(this.m_dialogWidgetCtrl) {
            let tmpWin: wref<inkCompoundWidget> = null;
            let tmpSlot: wref<inkWidget> = null;
            if this.FindHudVirtualWindowAndDirectChild(this.m_dialogWidgetCtrl.GetRootWidget(), tmpWin, tmpSlot) {
                hudWindow = tmpWin;
                dlgSlot = tmpSlot;
            }
        }
        if IsDefined(this.m_subtitlesCtrl) {
            let subWin: wref<inkCompoundWidget> = null;
            let tmpSubSlot: wref<inkWidget> = null;
            if this.FindHudVirtualWindowAndDirectChild(this.m_subtitlesCtrl.GetRootWidget(), subWin, tmpSubSlot) {
                if !IsDefined(hudWindow) {
                    hudWindow = subWin;
                }
                if Equals(hudWindow, subWin) {
                    subSlot = tmpSubSlot;
                }
            }
        }
        if !IsDefined(hudWindow) {
            let inkSys: ref<inkSystem> = GameInstance.GetInkSystem();
            if IsDefined(inkSys) {
                let hudLayer: ref<inkLayerWrapper> = inkSys.GetLayer(n"inkHUDLayer");
                if IsDefined(hudLayer) {
                    hudWindow = hudLayer.GetVirtualWindow() as inkCompoundWidget;
                }
            }
        }
        if !IsDefined(hudWindow) {
            return false;
        }

        if !IsDefined(this.m_altLimboOverlay) {
            let overlay: ref<inkCanvas> = new inkCanvas();
            overlay.SetName(n"IcarusAltLimboOverlay");
            overlay.SetAnchor(inkEAnchor.Fill);
            overlay.SetSize(3840.0, 2160.0);
            overlay.SetOpacity(0.00);
            overlay.SetVisible(false);

            let bg: ref<inkRectangle> = new inkRectangle();
            bg.SetName(n"IcarusAltLimboBackdrop");
            bg.SetAnchor(inkEAnchor.Fill);
            bg.SetTintColor(new HDRColor(0.00, 0.00, 0.00, 1.00));
            bg.Reparent(overlay);

            let vid: ref<inkVideo> = new inkVideo();
            vid.SetName(n"IcarusAltLimboVideo");
            vid.SetAnchor(inkEAnchor.Centered);
            vid.SetAnchorPoint(new Vector2(0.50, 0.50));
            vid.SetSize(3840.0, 2160.0);
            vid.SetTintColor(new HDRColor(1.00, 1.00, 1.00, 1.00));
            vid.SetOpacity(1.00);
            vid.Reparent(overlay);

            let banner: ref<inkText> = new inkText();
            banner.SetName(n"IcarusAltLimboBanner");
            banner.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
            banner.SetFontStyle(n"Semi-Bold");
            banner.SetFontSize(34);
            banner.SetAnchor(inkEAnchor.TopCenter);
            banner.SetAnchorPoint(new Vector2(0.50, 0.00));
            banner.SetMargin(new inkMargin(0.0, 74.0, 0.0, 0.0));
            banner.SetHorizontalAlignment(textHorizontalAlignment.Center);
            banner.SetTintColor(new HDRColor(0.95, 0.24, 0.36, 0.92));
            banner.SetText(this.GetLoc(n"icarus_banner_a2_s2_limbo", "UMBRAL DEL MURO NEGRO — TIEMPO FÍSICO DETENIDO EN 00:04,00"));
            banner.SetVisible(false);
            banner.Reparent(overlay);

            this.m_altLimboOverlay = overlay;
            this.m_altLimboVideo = vid;
            this.m_altLimboBannerText = banner;
        }

        let dlgIdx: Int32 = IsDefined(dlgSlot) ? hudWindow.GetChildIndex(dlgSlot) : -1;
        let subIdx: Int32 = IsDefined(subSlot) ? hudWindow.GetChildIndex(subSlot) : -1;
        let insertIdx: Int32 = 0;
        if dlgIdx >= 0 && subIdx >= 0 {
            insertIdx = dlgIdx < subIdx ? dlgIdx : subIdx;
        } else if dlgIdx >= 0 {
            insertIdx = dlgIdx;
        } else if subIdx >= 0 {
            insertIdx = subIdx;
        }

        let curParent: wref<inkWidget> = this.m_altLimboOverlay.GetParentWidget();
        let curIdx: Int32 = Equals(curParent, hudWindow) ? hudWindow.GetChildIndex(this.m_altLimboOverlay) : -1;
        let alreadyBelowBoth: Bool = curIdx >= 0 && (dlgIdx < 0 || curIdx < dlgIdx) && (subIdx < 0 || curIdx < subIdx);
        if !alreadyBelowBoth {
            this.m_altLimboOverlay.Reparent(hudWindow, insertIdx);
        }

        if this.m_altLimboActive && !this.m_altLimboPausedForMenu {
            let ovIdx: Int32 = hudWindow.GetChildIndex(this.m_altLimboOverlay);
            let numChildren: Int32 = hudWindow.GetNumChildren();
            let i: Int32 = ovIdx + 1;
            while i < numChildren {
                let sibling: wref<inkWidget> = hudWindow.GetWidgetByIndex(i);
                if IsDefined(sibling) && sibling != this.m_altLimboOverlay && sibling != dlgSlot && sibling != subSlot && sibling.IsVisible() {
                    sibling.SetVisible(false);
                    ArrayPush(this.m_limboHiddenHudWidgets, sibling);
                }
                i += 1;
            }
            if IsDefined(dlgSlot) {
                dlgSlot.SetVisible(true);
            }
            if IsDefined(subSlot) {
                subSlot.SetVisible(true);
            }
        }
        let _unusedGame: GameInstance = game;
        return true;
    }

    private final func ApplyLimboPlayerRestrictions(apply: Bool) -> Void {
        let game: GameInstance = this.GetGameInstance();
        let player: ref<PlayerPuppet> = GameInstance.GetPlayerSystem(game).GetLocalPlayerMainGameObject() as PlayerPuppet;
        if !IsDefined(player) {
            if !apply {
                this.m_limboRestrictionsApplied = false;
            }
            return;
        }
        let effIds: array<TweakDBID>;
        ArrayPush(effIds, t"GameplayRestriction.NoMovement");
        ArrayPush(effIds, t"GameplayRestriction.NoWeapons");
        ArrayPush(effIds, t"GameplayRestriction.NoPhone");
        ArrayPush(effIds, t"GameplayRestriction.NoScanning");
        ArrayPush(effIds, t"GameplayRestriction.NoJump");
        ArrayPush(effIds, t"GameplayRestriction.NoCameraControl");

        let i: Int32 = 0;
        let count: Int32 = ArraySize(effIds);
        while i < count {
            if apply {
                if !StatusEffectSystem.ObjectHasStatusEffect(player, effIds[i]) {
                    StatusEffectHelper.ApplyStatusEffect(player, effIds[i]);
                }
            } else if StatusEffectSystem.ObjectHasStatusEffect(player, effIds[i]) {
                StatusEffectHelper.RemoveStatusEffect(player, effIds[i]);
            }
            i += 1;
        }

        let gms: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
        if IsDefined(gms) {
            if apply {
                gms.AddGodMode(player.GetEntityID(), gameGodModeType.Immortal, n"IcarusAltLimbo");
            } else {
                gms.RemoveGodMode(player.GetEntityID(), gameGodModeType.Immortal, n"IcarusAltLimbo");
            }
        }
        this.m_limboRestrictionsApplied = apply;
    }

    private final func ScheduleAltLimboFadeTick(token: Int32) -> Void {
        let cb: ref<IcarusAltLimboFadeCallback> = new IcarusAltLimboFadeCallback();
        cb.system = this;
        cb.token = token;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, 0.03, false);
    }

    public final func OnAltLimboFadeTick(token: Int32) -> Void {
        if token != this.m_altLimboFadeToken || !IsDefined(this.m_altLimboOverlay) {
            return;
        }
        let diff: Float = this.m_altLimboTargetAlpha - this.m_altLimboAlpha;
        if AbsF(diff) <= 0.08 {
            this.m_altLimboAlpha = this.m_altLimboTargetAlpha;
            this.m_altLimboOverlay.SetOpacity(this.m_altLimboAlpha);
            if this.m_altLimboTargetAlpha <= 0.01 && !this.m_altLimboActive {
                if IsDefined(this.m_altLimboVideo) && this.m_altLimboVideo.IsPlayingVideo() {
                    this.m_altLimboVideo.Stop();
                }
                this.m_altLimboOverlay.SetVisible(false);
            }
            return;
        }
        this.m_altLimboAlpha += (diff > 0.00 ? 0.08 : -0.08);
        this.m_altLimboOverlay.SetOpacity(this.m_altLimboAlpha);
        this.ScheduleAltLimboFadeTick(token);
    }

    public final func ShowAltLimboVideoOverlay(showBanner: Bool) -> Void {
        this.m_altLimboActive = true;
        this.m_altLimboPausedForMenu = false;
        this.ApplyLimboPlayerRestrictions(true);

        if !this.EnsureAltLimboOverlayMounted() || !IsDefined(this.m_altLimboOverlay) || !IsDefined(this.m_altLimboVideo) {
            return;
        }
        this.m_altLimboOverlay.SetVisible(true);
        this.m_altLimboVideo.SetVisible(true);
        if !this.m_altLimboVideo.IsPlayingVideo() {
            this.m_altLimboVideo.SetVideoPath(r"project_icarus\\movies\\icarus_alt_limbo.bk2");
            this.m_altLimboVideo.SetLoop(true);
            this.m_altLimboVideo.Play();
        } else if this.m_altLimboVideo.IsPaused() {
            this.m_altLimboVideo.Resume();
        }

        if IsDefined(this.m_altLimboBannerText) {
            if showBanner {
                this.m_altLimboBannerText.SetText(this.GetLoc(n"icarus_banner_a2_s2_limbo", "UMBRAL DEL MURO NEGRO — TIEMPO FÍSICO DETENIDO EN 00:04,00"));
                this.m_altLimboBannerText.SetVisible(true);
                this.m_altLimboBannerHideAt = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance())) + 5.50;
            } else {
                this.m_altLimboBannerText.SetVisible(false);
                this.m_altLimboBannerHideAt = 0.00;
            }
        }

        this.m_altLimboTargetAlpha = 1.00;
        this.m_altLimboFadeToken += 1;
        this.m_altLimboOverlay.SetOpacity(this.m_altLimboAlpha);
        this.ScheduleAltLimboFadeTick(this.m_altLimboFadeToken);
    }

    public final func HideAltLimboVideoOverlay(immediate: Bool) -> Void {
        this.m_altLimboActive = false;
        this.m_altLimboPausedForMenu = false;
        this.m_altLimboBannerHideAt = 0.00;
        this.ApplyLimboPlayerRestrictions(false);
        this.RestoreLimboHiddenHudWidgets();

        if IsDefined(this.m_altLimboBannerText) {
            this.m_altLimboBannerText.SetVisible(false);
        }
        if !IsDefined(this.m_altLimboOverlay) {
            this.m_altLimboAlpha = 0.00;
            this.m_altLimboTargetAlpha = 0.00;
            return;
        }
        if immediate {
            this.m_altLimboFadeToken += 1;
            this.m_altLimboAlpha = 0.00;
            this.m_altLimboTargetAlpha = 0.00;
            if IsDefined(this.m_altLimboVideo) && this.m_altLimboVideo.IsPlayingVideo() {
                this.m_altLimboVideo.Stop();
            }
            this.m_altLimboOverlay.SetOpacity(0.00);
            this.m_altLimboOverlay.SetVisible(false);
            return;
        }
        this.m_altLimboTargetAlpha = 0.00;
        this.m_altLimboFadeToken += 1;
        this.ScheduleAltLimboFadeTick(this.m_altLimboFadeToken);
    }

    public final func SyncAltLimboOverlayInTick() -> Void {
        if !this.m_altLimboActive {
            return;
        }
        if this.IsInSystemOrPauseMenu() {
            if !this.m_altLimboPausedForMenu {
                this.m_altLimboPausedForMenu = true;
                if IsDefined(this.m_altLimboVideo) && this.m_altLimboVideo.IsPlayingVideo() && !this.m_altLimboVideo.IsPaused() {
                    this.m_altLimboVideo.Pause();
                }
                if IsDefined(this.m_altLimboOverlay) {
                    this.m_altLimboOverlay.SetVisible(false);
                }
            }
            return;
        }
        if this.m_altLimboPausedForMenu {
            this.m_altLimboPausedForMenu = false;
            if IsDefined(this.m_altLimboOverlay) {
                this.m_altLimboOverlay.SetVisible(true);
            }
            if IsDefined(this.m_altLimboVideo) {
                if !this.m_altLimboVideo.IsPlayingVideo() {
                    this.m_altLimboVideo.SetVideoPath(r"project_icarus\\movies\\icarus_alt_limbo.bk2");
                    this.m_altLimboVideo.SetLoop(true);
                    this.m_altLimboVideo.Play();
                } else if this.m_altLimboVideo.IsPaused() {
                    this.m_altLimboVideo.Resume();
                }
            }
        }
        if !this.EnsureAltLimboOverlayMounted() {
            return;
        }
        if IsDefined(this.m_altLimboVideo) && !this.m_altLimboVideo.IsPlayingVideo() {
            this.m_altLimboVideo.SetVideoPath(r"project_icarus\\movies\\icarus_alt_limbo.bk2");
            this.m_altLimboVideo.SetLoop(true);
            this.m_altLimboVideo.Play();
        }
        if IsDefined(this.m_altLimboBannerText) && this.m_altLimboBannerText.IsVisible() && this.m_altLimboBannerHideAt > 0.00 {
            let nowSim: Float = EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
            if nowSim >= this.m_altLimboBannerHideAt {
                this.m_altLimboBannerText.SetVisible(false);
                this.m_altLimboBannerHideAt = 0.00;
            }
        }
    }
}

// ---------------------------------------------------------------------------
// Video Holocall del Dr. Tomás Salgado (.bk2 doble capa sin salto hablando/callado)
// ---------------------------------------------------------------------------

@addField(HudPhoneAvatarController)
private let m_icarusSalgadoHoloFeed: wref<inkCanvas>;

@addField(HudPhoneAvatarController)
private let m_icarusSalgadoHoloVideoIdle: wref<inkVideo>;

@addField(HudPhoneAvatarController)
private let m_icarusSalgadoHoloVideoTalk: wref<inkVideo>;

@addField(HudPhoneAvatarController)
private let m_icarusSalgadoHoloTalkAlpha: Float;

@addField(HudPhoneAvatarController)
private let m_icarusSalgadoHoloTargetAlpha: Float;

@addField(HudPhoneAvatarController)
private let m_icarusSalgadoHoloFadeToken: Int32;

@addField(HudPhoneAvatarController)
private let m_icarusSalgadoHoloPlaying: Bool;

@addMethod(HudPhoneAvatarController)
public final func HideIcarusSalgadoHoloFeed(hideRoot: Bool) -> Void {
    this.m_icarusSalgadoHoloFadeToken += 1;
    this.m_icarusSalgadoHoloPlaying = false;
    this.m_icarusSalgadoHoloTalkAlpha = 0.00;
    this.m_icarusSalgadoHoloTargetAlpha = 0.00;
    if IsDefined(this.m_icarusSalgadoHoloVideoTalk) {
        if this.m_icarusSalgadoHoloVideoTalk.IsPlayingVideo() {
            this.m_icarusSalgadoHoloVideoTalk.Stop();
        }
        this.m_icarusSalgadoHoloVideoTalk.SetOpacity(0.00);
        this.m_icarusSalgadoHoloVideoTalk.SetVisible(false);
    }
    if IsDefined(this.m_icarusSalgadoHoloVideoIdle) {
        if this.m_icarusSalgadoHoloVideoIdle.IsPlayingVideo() {
            this.m_icarusSalgadoHoloVideoIdle.Stop();
        }
        this.m_icarusSalgadoHoloVideoIdle.SetOpacity(1.00);
        this.m_icarusSalgadoHoloVideoIdle.SetVisible(false);
    }
    if hideRoot && IsDefined(this.m_icarusSalgadoHoloFeed) {
        this.m_icarusSalgadoHoloFeed.SetVisible(false);
    }
}

@addMethod(HudPhoneAvatarController)
private final func EnsureIcarusDualVideoLayersRunning() -> Void {
    if IsDefined(this.m_icarusSalgadoHoloVideoIdle) {
        this.m_icarusSalgadoHoloVideoIdle.SetVisible(true);
        this.m_icarusSalgadoHoloVideoIdle.SetOpacity(1.00);
        if !this.m_icarusSalgadoHoloPlaying || !this.m_icarusSalgadoHoloVideoIdle.IsPlayingVideo() {
            this.m_icarusSalgadoHoloVideoIdle.SetVideoPath(r"project_icarus\\movies\\icarus_salgado_holocall_idle.bk2");
            this.m_icarusSalgadoHoloVideoIdle.SetLoop(true);
            this.m_icarusSalgadoHoloVideoIdle.Play();
        } else if this.m_icarusSalgadoHoloVideoIdle.IsPaused() {
            this.m_icarusSalgadoHoloVideoIdle.Resume();
        }
    }
    if IsDefined(this.m_icarusSalgadoHoloVideoTalk) {
        this.m_icarusSalgadoHoloVideoTalk.SetVisible(true);
        this.m_icarusSalgadoHoloVideoTalk.SetOpacity(this.m_icarusSalgadoHoloTalkAlpha);
        if !this.m_icarusSalgadoHoloPlaying || !this.m_icarusSalgadoHoloVideoTalk.IsPlayingVideo() {
            this.m_icarusSalgadoHoloVideoTalk.SetVideoPath(r"project_icarus\\movies\\icarus_salgado_holocall.bk2");
            this.m_icarusSalgadoHoloVideoTalk.SetLoop(true);
            this.m_icarusSalgadoHoloVideoTalk.Play();
        } else if this.m_icarusSalgadoHoloVideoTalk.IsPaused() {
            this.m_icarusSalgadoHoloVideoTalk.Resume();
        }
    }
    if IsDefined(this.m_icarusSalgadoHoloVideoIdle) && IsDefined(this.m_icarusSalgadoHoloVideoTalk) {
        this.m_icarusSalgadoHoloPlaying = true;
    }
}

@addMethod(HudPhoneAvatarController)
private final func ScheduleIcarusHoloFadeTick(token: Int32) -> Void {
    let cb: ref<IcarusHoloFadeCallback> = new IcarusHoloFadeCallback();
    cb.ctrl = this;
    cb.token = token;
    GameInstance.GetDelaySystem(GetGameInstance()).DelayCallback(cb, 0.03, false);
}

@addMethod(HudPhoneAvatarController)
public final func OnIcarusHoloFadeTick(token: Int32) -> Void {
    if token != this.m_icarusSalgadoHoloFadeToken || !this.m_icarusSalgadoHoloPlaying || !IsDefined(this.m_icarusSalgadoHoloVideoTalk) {
        return;
    }
    let diff: Float = this.m_icarusSalgadoHoloTargetAlpha - this.m_icarusSalgadoHoloTalkAlpha;
    if AbsF(diff) <= 0.125 {
        this.m_icarusSalgadoHoloTalkAlpha = this.m_icarusSalgadoHoloTargetAlpha;
        this.m_icarusSalgadoHoloVideoTalk.SetOpacity(this.m_icarusSalgadoHoloTalkAlpha);
        return;
    }
    this.m_icarusSalgadoHoloTalkAlpha += (diff > 0.00 ? 0.125 : -0.125);
    this.m_icarusSalgadoHoloVideoTalk.SetOpacity(this.m_icarusSalgadoHoloTalkAlpha);
    this.ScheduleIcarusHoloFadeTick(token);
}

@addMethod(HudPhoneAvatarController)
public final func SetIcarusSalgadoHoloSpeaking(isSpeaking: Bool) -> Void {
    if IsDefined(this.m_icarusSalgadoHoloFeed) {
        this.m_icarusSalgadoHoloFeed.SetVisible(true);
    }
    if !IsDefined(this.m_icarusSalgadoHoloVideoIdle) || !IsDefined(this.m_icarusSalgadoHoloVideoTalk) {
        return;
    }
    let firstStart: Bool = !this.m_icarusSalgadoHoloPlaying;
    let desiredAlpha: Float = isSpeaking ? 1.00 : 0.00;
    if firstStart {
        this.m_icarusSalgadoHoloTalkAlpha = desiredAlpha;
        this.m_icarusSalgadoHoloTargetAlpha = desiredAlpha;
    }
    this.EnsureIcarusDualVideoLayersRunning();
    if !firstStart && AbsF(this.m_icarusSalgadoHoloTargetAlpha - desiredAlpha) > 0.01 {
        this.m_icarusSalgadoHoloTargetAlpha = desiredAlpha;
        this.m_icarusSalgadoHoloFadeToken += 1;
        this.ScheduleIcarusHoloFadeTick(this.m_icarusSalgadoHoloFadeToken);
    }
}

@addMethod(HudPhoneAvatarController)
public final func EnsureIcarusSalgadoHoloVisible(isSpeaking: Bool) -> Void {
    if IsDefined(this.m_icarusSalgadoHoloFeed) {
        let needShow: Bool = !this.m_icarusSalgadoHoloFeed.IsVisible() || !this.m_icarusSalgadoHoloPlaying;
        if IsDefined(this.m_icarusSalgadoHoloVideoIdle) && (!this.m_icarusSalgadoHoloVideoIdle.IsVisible() || !this.m_icarusSalgadoHoloVideoIdle.IsPlayingVideo()) {
            needShow = true;
        }
        if IsDefined(this.m_icarusSalgadoHoloVideoTalk) && (!this.m_icarusSalgadoHoloVideoTalk.IsVisible() || !this.m_icarusSalgadoHoloVideoTalk.IsPlayingVideo()) {
            needShow = true;
        }
        if needShow {
            this.m_icarusSalgadoHoloFeed.SetVisible(true);
            this.SetIcarusSalgadoHoloSpeaking(isSpeaking);
        }
    }
}

@wrapMethod(HudPhoneAvatarController)
protected cb func OnStateChanged(widget: wref<inkWidget>, oldState: CName, newState: CName) -> Bool {
    let res: Bool = wrappedMethod(widget, oldState, newState);
    let currentState: EHudPhoneVisibility = this.GetStateFromName(newState);
    if Equals(currentState, EHudPhoneVisibility.Hiding) || Equals(currentState, EHudPhoneVisibility.Invisible) {
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if !IsDefined(sys) || !sys.IsSalgadoVideocallActive() || Equals(currentState, EHudPhoneVisibility.Invisible) {
            this.HideIcarusSalgadoHoloFeed(true);
        }
    }
    return res;
}

@wrapMethod(HudPhoneAvatarController)
private final func RefreshView(avatarID: TweakDBID, const contactName: script_ref<String>, mode: EHudAvatarMode) -> Void {
    wrappedMethod(avatarID, contactName, mode);

    let game: GameInstance = GetGameInstance();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(game);
    if IsDefined(sys) {
        sys.RegisterPhoneAvatarController(this);
    }
    let isSalgadoContact: Bool = false;
    let bb: ref<IBlackboard> = GameInstance.GetBlackboardSystem(game).Get(GetAllBlackboardDefs().UI_ComDevice);
    if IsDefined(bb) {
        let callInfo: PhoneCallInformation = FromVariant<PhoneCallInformation>(bb.GetVariant(GetAllBlackboardDefs().UI_ComDevice.PhoneCallInformation));
        isSalgadoContact = Equals(callInfo.contactName, n"icarus_salgado") || (!IsNameValid(callInfo.contactName) && IsDefined(sys) && sys.IsSalgadoVideocallActive());
    } else if IsDefined(sys) && sys.IsSalgadoVideocallActive() {
        isSalgadoContact = true;
    }
    let showFeed: Bool = IsDefined(sys) && sys.IsSalgadoVideocallActive() && isSalgadoContact && (Equals(mode, EHudAvatarMode.Holocall) || Equals(mode, EHudAvatarMode.Connecting));

    if showFeed {
        inkWidgetRef.SetVisible(this.m_HolocallRenderTexture, false);
        if !IsDefined(this.m_icarusSalgadoHoloFeed) {
            let parent: wref<inkCompoundWidget> = inkWidgetRef.Get(this.m_HolocallHolder) as inkCompoundWidget;
            if !IsDefined(parent) {
                parent = this.GetRootCompoundWidget();
            }
            if IsDefined(parent) {
                let feed: ref<inkCanvas> = new inkCanvas();
                feed.SetName(n"IcarusSalgadoHoloFeed");
                feed.SetHAlign(inkEHorizontalAlign.Left);
                feed.SetVAlign(inkEVerticalAlign.Top);
                feed.SetSize(440.0, 440.0);
                feed.Reparent(parent);

                let bg: ref<inkRectangle> = new inkRectangle();
                bg.SetAnchor(inkEAnchor.Fill);
                bg.SetTintColor(new HDRColor(0.02, 0.05, 0.08, 0.92));
                bg.Reparent(feed);

                let topBar: ref<inkRectangle> = new inkRectangle();
                topBar.SetAnchor(inkEAnchor.TopCenter);
                topBar.SetAnchorPoint(new Vector2(0.50, 0.00));
                topBar.SetMargin(new inkMargin(0.0, 14.0, 0.0, 0.0));
                topBar.SetSize(396.0, 3.0);
                topBar.SetTintColor(new HDRColor(0.18, 0.85, 1.00, 0.90));
                topBar.Reparent(feed);

                let header: ref<inkText> = new inkText();
                header.SetName(n"IcarusHoloHeader");
                header.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
                header.SetFontStyle(n"Semi-Bold");
                header.SetFontSize(19);
                header.SetAnchor(inkEAnchor.TopCenter);
                header.SetAnchorPoint(new Vector2(0.50, 0.00));
                header.SetHorizontalAlignment(textHorizontalAlignment.Center);
                header.SetMargin(new inkMargin(0.0, 22.0, 0.0, 0.0));
                header.SetTintColor(new HDRColor(0.32, 0.94, 1.00, 0.92));
                header.SetText("LINEA 2021 // PROYECTO ICARO");
                header.Reparent(feed);

                let videoIdle: ref<inkVideo> = new inkVideo();
                videoIdle.SetName(n"IcarusSalgadoHoloVideoIdle");
                videoIdle.SetAnchor(inkEAnchor.Centered);
                videoIdle.SetAnchorPoint(new Vector2(0.50, 0.50));
                videoIdle.SetMargin(new inkMargin(0.0, 8.0, 0.0, 0.0));
                videoIdle.SetSize(348.0, 348.0);
                videoIdle.SetTintColor(new HDRColor(1.00, 1.00, 1.00, 1.00));
                videoIdle.SetOpacity(1.00);
                videoIdle.Reparent(feed);

                let videoTalk: ref<inkVideo> = new inkVideo();
                videoTalk.SetName(n"IcarusSalgadoHoloVideoTalk");
                videoTalk.SetAnchor(inkEAnchor.Centered);
                videoTalk.SetAnchorPoint(new Vector2(0.50, 0.50));
                videoTalk.SetMargin(new inkMargin(0.0, 8.0, 0.0, 0.0));
                videoTalk.SetSize(348.0, 348.0);
                videoTalk.SetTintColor(new HDRColor(1.00, 1.00, 1.00, 1.00));
                videoTalk.SetOpacity(0.00);
                videoTalk.Reparent(feed);

                this.m_icarusSalgadoHoloFeed = feed;
                this.m_icarusSalgadoHoloVideoIdle = videoIdle;
                this.m_icarusSalgadoHoloVideoTalk = videoTalk;
                this.m_icarusSalgadoHoloTalkAlpha = 0.00;
                this.m_icarusSalgadoHoloTargetAlpha = 0.00;
                this.m_icarusSalgadoHoloFadeToken = 0;
                this.m_icarusSalgadoHoloPlaying = false;
            }
        }
        if IsDefined(this.m_icarusSalgadoHoloFeed) {
            this.m_icarusSalgadoHoloFeed.SetVisible(true);
        }
        if Equals(mode, EHudAvatarMode.Holocall) {
            this.SetIcarusSalgadoHoloSpeaking(sys.IsSalgadoCurrentlySpeakingInCall());
        } else {
            this.SetIcarusSalgadoHoloSpeaking(false);
        }
    } else {
        this.HideIcarusSalgadoHoloFeed(true);
    }
}

// ---------------------------------------------------------------------------
// Hooks en PhoneSystem y Diálogo Nativo (Mando + Teclado + LinearWipe_0)
// ---------------------------------------------------------------------------

@wrapMethod(PhoneSystem)
private final func OnTriggerCall(request: ref<questTriggerCallRequest>) -> Void {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.GetGameInstance());
    if IsDefined(sys) && sys.ShouldDeferVanillaCall(request) {
        return;
    }
    wrappedMethod(request);
}

@wrapMethod(PhoneSystem)
private final func OnPickupPhone(request: ref<PickupPhoneRequest>) -> Void {
    wrappedMethod(request);
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.GetGameInstance());
    if !IsDefined(sys) {
        return;
    }
    if Equals(request.CallInformation.contactName, n"icarus_salgado") {
        sys.OnCustomCallPickedUp(request.CallInformation.contactName, request.shouldBeRejected);
    } else if sys.IsSalgadoVideocallActive() {
        sys.YieldSalgadoCallToVanilla();
    }
}

@addMethod(dialogWidgetGameController)
public final func IcarusEnsureVisible() -> Void {
    let root: wref<inkWidget> = this.GetRootWidget();
    if IsDefined(root) {
        root.SetVisible(true);
        root.SetOpacity(1.00);
        let parent: wref<inkWidget> = root.GetParentWidget();
        if IsDefined(parent) {
            parent.SetVisible(true);
            parent.SetOpacity(1.00);
        }
    }
}

@addMethod(dialogWidgetGameController)
public final func IcarusSyncAndReveal(hubsVar: Variant, hubId: Int32, selectedIdx: Int32) -> Void {
    this.OnDialogsData(hubsVar);
    this.OnDialogsActivateHub(hubId);
    this.OnDialogsSelectIndex(selectedIdx);
    this.IcarusEnsureVisible();
}

@addMethod(dialogWidgetGameController)
public final func IcarusForceClose() -> Void {
    let empty: DialogChoiceHubs;
    this.OnDialogsData(ToVariant(empty));
    this.OnDialogsActivateHub(-1);
    let root: wref<inkWidget> = this.GetRootWidget();
    if IsDefined(root) {
        root.SetVisible(false);
    }
}

@addMethod(dialogWidgetGameController)
public final func IcarusIsVisuallyOpen() -> Bool {
    let root: wref<inkWidget> = this.GetRootWidget();
    return this.m_AreDialogsOpen && IsDefined(root) && root.IsVisible() && root.GetOpacity() > 0.50;
}

@wrapMethod(InteractionUIBase)
protected cb func OnDialogsData(value: Variant) -> Bool {
    if IsDefined(this as dialogWidgetGameController) {
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if IsDefined(sys) && sys.IsDialogActive() {
            let incoming: DialogChoiceHubs = FromVariant<DialogChoiceHubs>(value);
            if ArraySize(incoming.choiceHubs) == 0 || !sys.IsOurDialogHubId(incoming.choiceHubs[0].id) {
                (this as dialogWidgetGameController).IcarusEnsureVisible();
                return true;
            }
        }
    }
    return wrappedMethod(value);
}

@wrapMethod(dialogWidgetGameController)
protected cb func OnDialogsActivateHub(activeHubId: Int32) -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsDialogActive() && !sys.IsOurDialogHubId(activeHubId) {
        this.IcarusEnsureVisible();
        return true;
    }
    return wrappedMethod(activeHubId);
}

@wrapMethod(dialogWidgetGameController)
protected cb func OnDialogsSelectIndex(index: Int32) -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsDialogActive() && index < 0 {
        return true;
    }
    return wrappedMethod(index);
}

@wrapMethod(dialogWidgetGameController)
protected cb func OnInitialize() -> Bool {
    let res: Bool = wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) {
        sys.SetDialogWidgetController(this);
    }
    return res;
}

@wrapMethod(dialogWidgetGameController)
protected cb func OnUninitialize() -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) {
        sys.SetDialogWidgetController(null);
    }
    return wrappedMethod();
}

@wrapMethod(SubtitlesGameController)
protected cb func OnInitialize() -> Bool {
    let res: Bool = wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) {
        sys.SetSubtitlesController(this);
    }
    return res;
}

@wrapMethod(SubtitlesGameController)
protected cb func OnUninitialize() -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) {
        sys.SetSubtitlesController(null);
    }
    return wrappedMethod();
}

@wrapMethod(dialogWidgetGameController)
protected func OnInteractionsChanged() -> Void {
    wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsDialogActive() {
        this.IcarusEnsureVisible();
    }
}

@wrapMethod(DialogChoiceLogicController)
public final func AnimateSelection() -> Void {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    let ourDlg: Bool = IsDefined(sys) && sys.IsDialogActive();
    if ourDlg {
        this.m_isPreserveSelectionFadeOut = false;
        let r: wref<inkWidget> = this.GetRootWidget();
        if IsDefined(r) {
            r.SetVisible(true);
            r.SetOpacity(1.00);
        }
        if this.m_isSelected && !this.m_prevIsSelected && IsDefined(this.m_InActiveTextRoot) {
            let curWipe: Float = this.m_InActiveTextRoot.GetEffectParamValue(inkEffectType.LinearWipe, n"LinearWipe_0", n"transition");
            if curWipe > 0.90 {
                this.m_InActiveTextRoot.SetEffectParamValue(inkEffectType.LinearWipe, n"LinearWipe_0", n"transition", 0.00);
            }
        }
    }
    wrappedMethod();
    if ourDlg && Equals(this.m_prevIsSelected, this.m_isSelected) {
        let targetWipe: Float = this.m_isSelected ? 1.00 : 0.00;
        if IsDefined(this.m_InActiveTextRoot) {
            this.m_InActiveTextRoot.SetEffectEnabled(inkEffectType.LinearWipe, n"LinearWipe_0", true);
            this.m_InActiveTextRoot.SetEffectParamValue(inkEffectType.LinearWipe, n"LinearWipe_0", n"transition", targetWipe);
        }
    }
}

// ---------------------------------------------------------------------------
// Listener de Entrada de Diálogo / Salto de Línea en PlayerPuppet
// ---------------------------------------------------------------------------

public class IcarusQuestInputListener extends IScriptable {
    public let m_player: wref<PlayerPuppet>;

    protected cb func OnAction(action: ListenerAction, consumer: ListenerActionConsumer) -> Bool {
        if !IsDefined(this.m_player) {
            return false;
        }
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.m_player.GetGame());
        if IsDefined(sys) && !sys.IsUiBlockingWorldInput() {
            let actionName: CName = ListenerAction.GetName(action);
            if sys.IsDialogActive() {
                if Equals(actionName, n"ChoiceScrollUp") || Equals(actionName, n"UI_MoveUp") || Equals(actionName, n"dpad_up") || Equals(actionName, n"UI_DPadUp") || Equals(actionName, n"up_button") {
                    if ListenerAction.IsButtonJustPressed(action) {
                        sys.MoveDialogSelection(-1);
                    }
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
                if Equals(actionName, n"ChoiceScrollDown") || Equals(actionName, n"UI_MoveDown") || Equals(actionName, n"dpad_down") || Equals(actionName, n"UI_DPadDown") || Equals(actionName, n"down_button") {
                    if ListenerAction.IsButtonJustPressed(action) {
                        sys.MoveDialogSelection(1);
                    }
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
                if Equals(actionName, n"Keyboard_1") || Equals(actionName, n"WeaponSlot1") {
                    if ListenerAction.IsButtonJustPressed(action) {
                        sys.SelectDialogChoiceIndex(0);
                    }
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
                if Equals(actionName, n"Keyboard_2") || Equals(actionName, n"WeaponSlot2") {
                    if ListenerAction.IsButtonJustPressed(action) {
                        sys.SelectDialogChoiceIndex(1);
                    }
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
                if Equals(actionName, n"Keyboard_3") || Equals(actionName, n"WeaponSlot3") {
                    if ListenerAction.IsButtonJustPressed(action) {
                        sys.SelectDialogChoiceIndex(2);
                    }
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
                if Equals(actionName, n"Choice1") || Equals(actionName, n"ChoiceApply") || Equals(actionName, n"UI_Apply") {
                    if ListenerAction.IsButtonJustPressed(action) {
                        sys.OnDialogConfirmPressed();
                    } else if ListenerAction.IsButtonJustReleased(action) {
                        sys.ConfirmSelectedDialogChoice();
                    }
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
            } else if sys.IsSkippableSpeechPlaying() {
                if sys.IsFlightInputProtectingSkip() {
                    return false;
                }
                if Equals(actionName, n"SceneFastForward") || Equals(actionName, n"FastForward_Hold") || Equals(actionName, n"Choice1") {
                    if ListenerAction.IsButtonJustReleased(action) {
                        sys.TrySkipCurrentSpeechLine();
                    }
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
            } else if Equals(actionName, n"Choice1") {
                if ListenerAction.IsButtonJustReleased(action) && sys.TryHandleWorldInteractionInput() {
                    ListenerActionConsumer.Consume(consumer);
                    return true;
                }
            }
        }
        return false;
    }
}

@addField(PlayerPuppet)
private let m_icarusQuestInputListener: ref<IcarusQuestInputListener>;

@addMethod(PlayerPuppet)
private final func SetIcarusQuestInputListeners(attach: Bool) -> Void {
    if IsDefined(this.m_icarusQuestInputListener) {
        this.UnregisterInputListener(this.m_icarusQuestInputListener);
        this.m_icarusQuestInputListener.m_player = null;
        this.m_icarusQuestInputListener = null;
    }
    if !attach {
        return;
    }
    let actions: array<CName> = [
        n"Choice1", n"ChoiceApply", n"UI_Apply",
        n"ChoiceScrollUp", n"UI_MoveUp", n"dpad_up", n"UI_DPadUp", n"up_button",
        n"ChoiceScrollDown", n"UI_MoveDown", n"dpad_down", n"UI_DPadDown", n"down_button",
        n"Keyboard_1", n"Keyboard_2", n"Keyboard_3",
        n"WeaponSlot1", n"WeaponSlot2", n"WeaponSlot3",
        n"SceneFastForward", n"FastForward_Hold"
    ];
    let listener: ref<IcarusQuestInputListener> = new IcarusQuestInputListener();
    listener.m_player = this;
    this.m_icarusQuestInputListener = listener;
    for act in actions {
        this.RegisterInputListener(listener, act);
    }
}

@wrapMethod(PlayerPuppet)
protected cb func OnGameAttached() -> Bool {
    let res: Bool = wrappedMethod();
    this.SetIcarusQuestInputListeners(true);
    return res;
}

@wrapMethod(PlayerPuppet)
protected cb func OnMakePlayerVisibleAfterSpawn(evt: ref<EndGracePeriodAfterSpawn>) -> Bool {
    let res: Bool = wrappedMethod(evt);
    let qsys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.GetGame());
    if IsDefined(qsys) {
        qsys.OnPlayerSpawnGraceEnded();
    }
    return res;
}

@wrapMethod(PlayerPuppet)
protected cb func OnDetach() -> Bool {
    this.SetIcarusQuestInputListeners(false);
    return wrappedMethod();
}

// ---------------------------------------------------------------------------
// Marcadores Amarillos de Mapa, Minimapa y Guarda Facial en Lip-Sync
// ---------------------------------------------------------------------------

@addMethod(WorldMapMenuGameController)
public final func IcarusTryAutoTrack(ctrl: ref<BaseWorldMapMappinController>) -> Void {
    if !IsDefined(ctrl) || ctrl.IsTracked() || this.IsFastTravelEnabled() || this.IsDelamainTaxiEnabled() {
        return;
    }
    let ms: ref<MappinSystem> = GameInstance.GetMappinSystem(GetGameInstance());
    if IsDefined(ms) && !IsDefined(ms.GetMappin(ms.GetManuallyTrackedMappinID())) {
        let mappin: wref<IMappin> = ctrl.GetMappin();
        if IsDefined(mappin) && this.CanQuestTrackMappin(mappin) && !this.IsMappinQuestTracked(mappin) {
            this.UntrackCustomPositionMappin();
            this.TrackQuestMappin(ctrl);
        }
    }
}

@wrapMethod(WorldMapMenuGameController)
protected cb func OnInitialize() -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) {
        sys.SetActiveWorldMap(this, false);
    }
    return wrappedMethod();
}

@wrapMethod(WorldMapMenuGameController)
protected cb func OnRemovePreloader(widget: wref<inkWidget>) -> Bool {
    let res: Bool = wrappedMethod(widget);
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) {
        sys.SetActiveWorldMap(this, true);
    }
    return res;
}

@wrapMethod(WorldMapMenuGameController)
protected cb func OnUninitialize() -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) {
        sys.SetActiveWorldMap(null, false);
    }
    return wrappedMethod();
}

@addField(BaseWorldMapMappinController)
private let m_icarusPinCache: Int32;

@addMethod(BaseWorldMapMappinController)
private final func IsIcarusOwnMappin() -> Bool {
    if this.m_icarusPinCache != 0 {
        return this.m_icarusPinCache == 2;
    }
    if this.IsExactlyA(n"WorldMapPlayerMappinController") {
        this.m_icarusPinCache = 1;
        return false;
    }
    let mappin: wref<IMappin> = this.GetMappin();
    if !IsDefined(mappin) || NotEquals(mappin.GetVariant(), gamedataMappinVariant.DefaultQuestVariant) {
        this.m_icarusPinCache = 1;
        return false;
    }
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsIcarusMappin(mappin) {
        this.m_icarusPinCache = 2;
        return true;
    }
    this.m_icarusPinCache = 1;
    return false;
}

@wrapMethod(BaseWorldMapMappinController)
protected cb func OnIntro() -> Bool {
    this.m_icarusPinCache = 0;
    let res: Bool = wrappedMethod();
    if this.IsIcarusOwnMappin() {
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if IsDefined(sys) {
            sys.NotifyWorldMapMappinReady(this);
        }
    }
    return res;
}

@wrapMethod(BaseWorldMapMappinController)
private final func GetDesiredOpacityAndInteractivity(out opacity: Float, out interactive: Bool) -> Void {
    wrappedMethod(opacity, interactive);
    if this.IsIcarusOwnMappin() {
        interactive = true;
        opacity = 1.00;
        this.isVisibleInFilterAndZoom = true;
    }
}

@wrapMethod(BaseWorldMapMappinController)
protected func ComputeRootState() -> CName {
    let st: CName = wrappedMethod();
    if this.IsIcarusOwnMappin() {
        return n"Quest";
    }
    return st;
}

@wrapMethod(WorldMapTooltipController)
public func SetData(const data: script_ref<WorldMapTooltipData>, menu: ref<WorldMapMenuGameController>) -> Void {
    wrappedMethod(data, menu);
    let mappin: wref<IMappin> = Deref(data).mappin;
    if IsDefined(mappin) && Equals(mappin.GetVariant(), gamedataMappinVariant.DefaultQuestVariant) {
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if IsDefined(sys) && sys.IsIcarusMappin(mappin) {
            inkTextRef.SetText(this.m_titleText, sys.GetMappinTitle());
            inkTextRef.SetText(this.m_descText, sys.GetMappinDesc());
            inkWidgetRef.SetVisible(this.m_descText, true);
            this.GetRootWidget().SetState(n"Quest");
        }
    }
}

@wrapMethod(WorldMappinsContainerController)
public func CreateMappinUIProfile(mappin: wref<IMappin>, mappinVariant: gamedataMappinVariant, customData: ref<MappinControllerCustomData>) -> MappinUIProfile {
    if IsDefined(mappin) && Equals(mappinVariant, gamedataMappinVariant.DefaultQuestVariant) {
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if IsDefined(sys) && sys.IsIcarusMappin(mappin) {
            return MappinUIProfile.Create(
                r"base\\gameplay\\gui\\widgets\\mappins\\quest\\default_mappin.inkwidget",
                t"MappinUISpawnProfile.Always",
                t"WorldMappinUIProfile.Quest"
            );
        }
    }
    return wrappedMethod(mappin, mappinVariant, customData);
}

@wrapMethod(MinimapContainerController)
public func CreateMappinUIProfile(mappin: wref<IMappin>, mappinVariant: gamedataMappinVariant, customData: ref<MappinControllerCustomData>) -> MappinUIProfile {
    if IsDefined(mappin) && Equals(mappinVariant, gamedataMappinVariant.DefaultQuestVariant) {
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if IsDefined(sys) && sys.IsIcarusAnyMappin(mappin) {
            return MappinUIProfile.Create(
                r"base\\gameplay\\gui\\widgets\\minimap\\minimap_quest_mappin.inkwidget",
                t"MappinUISpawnProfile.Always",
                t"MinimapMappinUIProfile.Quest"
            );
        }
    }
    return wrappedMethod(mappin, mappinVariant, customData);
}

@wrapMethod(QuestMappinController)
protected cb func OnIntro() -> Bool {
    let res: Bool = wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsIcarusMappin(this.m_mappin) {
        let showPin: Bool = !sys.IsUiBlockingWorldInput() && sys.IsIcarusQuestTrackedInJournal();
        this.SetIgnorePriority(true);
        this.OverrideClamp(true);
        this.OverrideClampX(true);
        this.OverrideClampY(true);
        this.SetRootVisible(showPin);
        inkWidgetRef.SetVisible(this.iconWidget, showPin);
        inkWidgetRef.SetOpacity(this.iconWidget, 1.00);
        this.GetRootWidget().SetState(n"Quest");
    }
    return res;
}

@wrapMethod(QuestMappinController)
protected cb func OnUpdate() -> Bool {
    let res: Bool = wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsIcarusMappin(this.m_mappin) {
        let showPin: Bool = !sys.IsUiBlockingWorldInput() && sys.IsIcarusQuestTrackedInJournal();
        this.SetIgnorePriority(true);
        this.OverrideClamp(true);
        this.OverrideClampX(true);
        this.OverrideClampY(true);
        this.SetRootVisible(showPin);
        inkWidgetRef.SetVisible(this.iconWidget, showPin);
        inkWidgetRef.SetOpacity(this.iconWidget, 1.00);
        this.GetRootWidget().SetState(n"Quest");
    }
    return res;
}

@wrapMethod(BaseMinimapMappinController)
protected func KeepIconOnClamping() -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsIcarusAnyMappin(this.GetMappin()) && sys.IsIcarusQuestTrackedInJournal() {
        return true;
    }
    return wrappedMethod();
}

@wrapMethod(MinimapQuestMappinController)
protected func Intro() -> Void {
    wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    let mappin: wref<IMappin> = this.GetMappin();
    if IsDefined(sys) && sys.IsIcarusAnyMappin(mappin) {
        let isTracked: Bool = sys.IsIcarusQuestTrackedInJournal();
        this.OverrideClamp(true);
        this.SetForceHide(!isTracked);
        this.SetForceShow(isTracked);
        if sys.IsIcarusMappin(mappin) {
            inkImageRef.SetTexturePart(this.iconWidget, MappinUIUtils.MappinToTexturePart(gamedataMappinVariant.DefaultQuestVariant));
        }
        this.UpdateClamping();
        this.UpdateRootState();
        this.UpdateAboveBelowVerticalRelation();
    }
}

@wrapMethod(MinimapQuestMappinController)
protected func Update() -> Void {
    wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsIcarusAnyMappin(this.GetMappin()) {
        let isTracked: Bool = sys.IsIcarusQuestTrackedInJournal();
        this.OverrideClamp(true);
        this.SetForceHide(!isTracked);
        this.SetForceShow(isTracked);
        this.UpdateClamping();
        this.UpdateRootState();
        this.UpdateAboveBelowVerticalRelation();
    }
}

@wrapMethod(ReactionManagerComponent)
protected cb func OnResetFacialEvent(evt: ref<ResetFacialEvent>) -> Bool {
    let owner: ref<GameObject> = this.GetOwner();
    if IsDefined(owner) {
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(owner.GetGame());
        if IsDefined(sys) && sys.IsActiveLipSyncEntity(owner.GetEntityID()) {
            return true;
        }
    }
    return wrappedMethod(evt);
}

@addMethod(DoorControllerPS)
public final func IcarusTryUnlockWarehouseDoor() -> Void {
    let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
    if !IsDefined(owner) {
        return;
    }
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.GetGameInstance());
    if !IsDefined(sys) || !sys.ShouldUnlockArchiveWarehouseDoor(owner.GetWorldPosition()) {
        return;
    }
    if this.IsLocked() {
        this.SetIsLocked(false);
    }
    if this.IsSealed() {
        this.SetIsSealed(false);
    }
    this.m_isPlayerAuthorised = true;
    this.m_authorizationProperties.m_isAuthorizationModuleOn = false;
    this.m_doorProperties.m_automaticallyClosesItself = false;
    if IsDefined(this.m_skillCheckContainer) {
        let demoSlot: ref<DemolitionSkillCheck> = this.m_skillCheckContainer.GetDemolitionSlot();
        if IsDefined(demoSlot) && demoSlot.IsActive() {
            demoSlot.SetIsActive(false);
            demoSlot.SetIsPassed(true);
        }
        let engSlot: ref<EngineeringSkillCheck> = this.m_skillCheckContainer.GetEngineeringSlot();
        if IsDefined(engSlot) && engSlot.IsActive() {
            engSlot.SetIsActive(false);
            engSlot.SetIsPassed(true);
        }
        let hackSlot: ref<HackingSkillCheck> = this.m_skillCheckContainer.GetHackingSlot();
        if IsDefined(hackSlot) && hackSlot.IsActive() {
            hackSlot.SetIsActive(false);
            hackSlot.SetIsPassed(true);
        }
    }
    if Equals(this.m_doorProperties.m_doorType, EDoorType.NONE) || Equals(this.m_doorProperties.m_doorType, EDoorType.REMOTELY_CONTROLLED) {
        this.m_doorProperties.m_doorType = EDoorType.INTERACTIVE;
    }
    if Equals(this.m_doorProperties.m_doorTypeSideOne, EDoorType.NONE) || Equals(this.m_doorProperties.m_doorTypeSideOne, EDoorType.REMOTELY_CONTROLLED) {
        this.m_doorProperties.m_doorTypeSideOne = EDoorType.INTERACTIVE;
    }
    if Equals(this.m_doorProperties.m_doorTypeSideTwo, EDoorType.NONE) || Equals(this.m_doorProperties.m_doorTypeSideTwo, EDoorType.REMOTELY_CONTROLLED) {
        this.m_doorProperties.m_doorTypeSideTwo = EDoorType.INTERACTIVE;
    }
}

@wrapMethod(DoorControllerPS)
public func GetActions(out actions: [ref<DeviceAction>], context: GetActionsContext) -> Bool {
    this.IcarusTryUnlockWarehouseDoor();
    return wrappedMethod(actions, context);
}

@wrapMethod(Door)
protected cb func OnAreaEnter(evt: ref<AreaEnteredEvent>) -> Bool {
    let ps: ref<DoorControllerPS> = this.GetDevicePS();
    if IsDefined(ps) {
        ps.IcarusTryUnlockWarehouseDoor();
    }
    return wrappedMethod(evt);
}

// ---------------------------------------------------------------------------
// Capa 3 — Neutralización Coordinada de Seguridad y Dispositivos Vanilla en Interiores Saneados
// ---------------------------------------------------------------------------

@wrapMethod(SecurityArea)
protected cb func OnGameAttached() -> Bool {
    let res: Bool = wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(this.GetWorldPosition()) {
        let disableEvt: ref<ManageAreaComponent> = new ManageAreaComponent();
        disableEvt.enable = false;
        this.QueueEvent(disableEvt);
    }
    return res;
}

@wrapMethod(SecurityArea)
protected cb func OnAreaEnter(evt: ref<AreaEnteredEvent>) -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(this.GetWorldPosition()) {
        let disableEvt: ref<ManageAreaComponent> = new ManageAreaComponent();
        disableEvt.enable = false;
        this.QueueEvent(disableEvt);
        return false;
    }
    return wrappedMethod(evt);
}

@wrapMethod(SecurityAreaControllerPS)
public final func AreaEntered(evt: ref<AreaEnteredEvent>) -> Void {
    let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(owner) && IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(owner.GetWorldPosition()) {
        return;
    }
    wrappedMethod(evt);
}

@wrapMethod(SecurityAreaControllerPS)
public final const func GetSecurityAreaType() -> ESecurityAreaType {
    let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(owner) && IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(owner.GetWorldPosition()) {
        return ESecurityAreaType.DISABLED;
    }
    return wrappedMethod();
}

@wrapMethod(SecurityAreaControllerPS)
public final const func IsActive() -> Bool {
    let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(owner) && IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(owner.GetWorldPosition()) {
        return false;
    }
    return wrappedMethod();
}

@wrapMethod(SecuritySystemControllerPS)
private final func SetSecurityStateAndTriggerResponse(newState: ESecuritySystemState, evt: ref<SecuritySystemInput>, opt isComingFromQuest: Bool) -> Bool {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(sys) && sys.IsArchiveWarehouseSanitizerActive() {
        return false;
    }
    return wrappedMethod(newState, evt, isComingFromQuest);
}

@wrapMethod(SurveillanceCamera)
protected func ResolveGameplayState() -> Void {
    wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.GetGame());
    if IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(this.GetWorldPosition()) && !sys.IsIcarusOwnedEntity(this) {
        this.TurnOffDevice();
        let ps: ref<SurveillanceCameraControllerPS> = this.GetDevicePS();
        if IsDefined(ps) {
            ps.ForceDisableDevice();
        }
    }
}

@wrapMethod(SurveillanceCameraControllerPS)
public func GetActions(out actions: [ref<DeviceAction>], context: GetActionsContext) -> Bool {
    let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(owner) && IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(owner.GetWorldPosition()) && !sys.IsIcarusOwnedEntity(owner) {
        this.ForceDisableDevice();
        ArrayClear(actions);
        return false;
    }
    return wrappedMethod(actions, context);
}

@wrapMethod(SecurityTurret)
protected cb func OnGameAttached() -> Bool {
    let res: Bool = wrappedMethod();
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.GetGame());
    if IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(this.GetWorldPosition()) && !sys.IsIcarusOwnedEntity(this) {
        this.TurnOffDevice();
        let ps: ref<SecurityTurretControllerPS> = this.GetDevicePS();
        if IsDefined(ps) {
            ps.ForceDisableDevice();
        }
    }
    return res;
}

@wrapMethod(SecurityTurret)
protected func TurnOnDevice() -> Void {
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(this.GetGame());
    if IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(this.GetWorldPosition()) && !sys.IsIcarusOwnedEntity(this) {
        this.TurnOffDevice();
        return;
    }
    wrappedMethod();
}

@wrapMethod(SecurityTurretControllerPS)
public func GetActions(out actions: [ref<DeviceAction>], context: GetActionsContext) -> Bool {
    let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
    let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
    if IsDefined(owner) && IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(owner.GetWorldPosition()) && !sys.IsIcarusOwnedEntity(owner) {
        this.ForceDisableDevice();
        ArrayClear(actions);
        return false;
    }
    return wrappedMethod(actions, context);
}

@wrapMethod(ScriptableDeviceComponentPS)
public func GetActions(out outActions: [ref<DeviceAction>], context: GetActionsContext) -> Bool {
    if !IsDefined(this as DoorControllerPS) {
        let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if IsDefined(owner) && IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(owner.GetWorldPosition()) && !sys.IsIcarusOwnedEntity(owner) {
            ArrayClear(outActions);
            return false;
        }
    }
    return wrappedMethod(outActions, context);
}

@wrapMethod(ScriptableDeviceComponentPS)
protected func GetQuickHackActions(out outActions: [ref<DeviceAction>], const context: script_ref<GetActionsContext>) -> Void {
    if !IsDefined(this as DoorControllerPS) {
        let owner: wref<GameObject> = this.GetOwnerEntityWeak() as GameObject;
        let sys: ref<IcarusQuestSystem> = IcarusQuestSystem.GetInstance(GetGameInstance());
        if IsDefined(owner) && IsDefined(sys) && sys.IsInsideSanitizedArchiveInterior(owner.GetWorldPosition()) && !sys.IsIcarusOwnedEntity(owner) {
            ArrayClear(outActions);
            return;
        }
    }
    wrappedMethod(outActions, context);
}
