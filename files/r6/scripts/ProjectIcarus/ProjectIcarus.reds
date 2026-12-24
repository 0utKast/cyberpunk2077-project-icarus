// Project Icarus (Proyecto Ícaro) — Hito 1.2
// Motor físico 3D antigravedad, animaciones full-body 1P/3P, cabeza TPP nativa, HUD y audio Audioware.

module ProjectIcarus

import Audioware.*

public class ProjectIcarusSystem extends ScriptableSystem {
    // Estado de vuelo
    private let m_isFlying: Bool;
    private let m_isCruising: Bool;
    private let m_flightPhase: Int32; // 0=Ground, 1=Ascend, 2=Hover, 3=Cruise, 4=Descend
    private let m_currentVel: Vector4;
    private let m_lastSimTime: Float;
    private let m_lastAltitudeZ: Float;
    private let m_lastSpeed: Float;

    // Control de activación y corte rápido con mando (A / B)
    private let m_jumpAirHoldTime: Float;
    private let m_jumpReleasedInAir: Bool;
    private let m_descendHoldTime: Float;
    private let m_lastDescendTapTime: Float;
    private let m_descendWasPressed: Bool;
    private let m_landingProtectUntil: Float;
    private let m_diveDown: Bool;
    private let m_dodgeDown: Bool;
    private let m_crouchDown: Bool;
    private let m_toggleCrouchDown: Bool;
    private let m_ffHoldDown: Bool;
    private let m_sceneFfDown: Bool;
    private let m_groundContactTime: Float;
    private let m_blockCallVehicleUntil: Float;
    private let m_cruiseToggleQueued: Bool;
    private let m_hudHintsVisible: Bool;

    // Ajustes configurables desde CET (v1.0.6: tecla dedicada, doble salto e inmunidad a caídas)
    private let m_settingsInit: Bool;
    private let m_activationMode: Int32; // 0=Clasico, 1=Mantener Salto (Doble Salto OK), 2=Solo Tecla CET
    private let m_fallImmunityAlways: Bool;
    private let m_configSyncedFromCET: Bool;
    private let m_hotkeyLaunchQueued: Bool;
    private let m_hotkeyLaunchUntil: Float;
    private let m_liftoffGraceUntil: Float;
    private let m_lastDescendPressTime: Float;
    private let m_descendCutQueued: Bool;

    // Cámara 1P / 3P estilo vehículo (D-Pad Derecha / V)
    private let m_cameraMode: Int32; // 0=FPP, 1=TPP Close, 2=TPP Mid, 3=TPP Far
    private let m_preferredAirCamMode: Int32;
    private let m_currentCamDist: Float;
    private let m_camSideOffset: Float;
    private let m_tppHeadActive: Bool;
    private let m_hadTppFlightThisSession: Bool;
    private let m_headVisualsHiddenByIcarus: Bool;
    private let m_nativeTppActive: Bool;
    private let m_pendingHeadAttach: Bool;
    private let m_headAttachReqTime: Float;
    private let m_pendingHeadRestore: Bool;
    private let m_headRestoreReqTime: Float;
    private let m_savedFppHeadItemID: ItemID;
    private let m_activeTppHeadItemID: ItemID;
    private let m_gaveTempTppHead: Bool;
    private let m_baseFovSaved: Bool;
    private let m_baseFov: Float;
    private let m_fovOverridden: Bool;

    // Animaciones 1P/3P, armamento aéreo y audio antigravedad silencioso (Hitos 1.2–1.3)
    private let m_animWeight: Float;
    private let m_legsAnimWeight: Float;
    private let m_armsAnimWeight: Float;
    private let m_isAdsOverride: Bool;
    private let m_lastWeaponWarnTime: Float;
    private let m_lastHolsterReqTime: Float;
    private let m_tppSwappedSlots: array<TweakDBID>;
    private let m_tppSwappedItems: array<ItemID>;
    private let m_tppSwappedOrigApps: array<CName>;
    private let m_stowedSniperForTpp: Bool;
    private let m_lastStowReqTime: Float;
    private let m_stowGraceUntil: Float;
    private let m_lastDrawReqTime: Float;
    private let m_adsReleaseGraceUntil: Float;
    private let m_drawGraceUntil: Float;
    private let m_flightHolsterGraceUntil: Float;
    private let m_pendingFlightEquipItem: ItemID;
    private let m_pendingFlightEquipSlot: TweakDBID;
    private let m_pendingFlightEquipAt: Float;
    private let m_pendingFlightEquipDone: Bool;
    private let m_weaponVisualsHidden: Bool;
    private let m_hiddenWeaponEntityID: EntityID;
    private let m_activeLoopSfx: CName;
    private let m_lastLoopMode: Int32;

    // Zoom telescópico variable de 4 niveles para mira aérea (Hito 1.4 Paso 2)
    private let m_scopeZoomInit: Bool;
    private let m_scopeZoomStep: Int32; // 0=2.5x, 1=5.0x, 2=8.0x, 3=11.0x
    private let m_isAerialScopeAiming: Bool;
    private let m_scopeHudHintsVisible: Bool;

    // Parámetros configurables en tiempo real desde el panel CET
    private let m_ascentSpeed: Float;
    private let m_descentSpeed: Float;
    private let m_hoverSpeed: Float;
    private let m_cruiseSpeed: Float;
    private let m_accelResponse: Float;
    private let m_brakeResponse: Float;
    private let m_tppDistClose: Float;
    private let m_tppDistMid: Float;
    private let m_tppDistFar: Float;

    public static func GetInstance(game: GameInstance) -> ref<ProjectIcarusSystem> {
        return GameInstance.GetScriptableSystemsContainer(game).Get(n"ProjectIcarus.ProjectIcarusSystem") as ProjectIcarusSystem;
    }

    private func OnAttach() -> Void {
        this.InitDefaults();
    }

    private func OnDetach() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if IsDefined(player) {
            this.StopFlight(player, false);
            this.RestoreFPPCamera(player);
        }
        this.HideFlightHudHints();
        this.HideScopeHudHints();
        this.ResetTransientState();
    }

    private final func OnPlayerAttach(request: ref<PlayerAttachRequest>) -> Void {
        this.InitDefaults();
        this.HideFlightHudHints();
        this.HideScopeHudHints();
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if IsDefined(player) {
            this.RestoreFPPCamera(player);
        }
    }

    private final func InitDefaults() -> Void {
        if this.m_ascentSpeed <= 0.0 {
            this.m_ascentSpeed = 7.50;
            this.m_descentSpeed = 7.50;
            this.m_hoverSpeed = 13.00;
            this.m_cruiseSpeed = 28.00;
            this.m_accelResponse = 6.50;
            this.m_brakeResponse = 9.00;
            this.m_tppDistClose = 2.40;
            this.m_tppDistMid = 3.80;
            this.m_tppDistFar = 5.60;
        }
        if !this.m_scopeZoomInit {
            this.m_scopeZoomStep = 1;
            this.m_scopeZoomInit = true;
        }
        if !this.m_settingsInit {
            this.m_activationMode = 0;
            this.m_fallImmunityAlways = true;
            this.m_settingsInit = true;
        }
        this.ResetTransientState();
    }

    private final func ResetTransientState() -> Void {
        this.m_isFlying = false;
        this.m_isCruising = false;
        this.m_flightPhase = 0;
        this.m_currentVel = new Vector4(0.0, 0.0, 0.0, 0.0);
        this.m_lastSimTime = 0.0;
        this.m_lastAltitudeZ = 0.0;
        this.m_lastSpeed = 0.0;
        this.m_jumpAirHoldTime = 0.0;
        this.m_jumpReleasedInAir = false;
        this.m_descendHoldTime = 0.0;
        this.m_lastDescendTapTime = -10.0;
        this.m_descendWasPressed = false;
        this.m_landingProtectUntil = 0.0;
        this.m_diveDown = false;
        this.m_dodgeDown = false;
        this.m_crouchDown = false;
        this.m_toggleCrouchDown = false;
        this.m_ffHoldDown = false;
        this.m_sceneFfDown = false;
        this.m_groundContactTime = 0.0;
        this.m_blockCallVehicleUntil = -10.0;
        this.m_cruiseToggleQueued = false;
        this.m_hudHintsVisible = false;
        this.m_configSyncedFromCET = false;
        this.m_hotkeyLaunchQueued = false;
        this.m_hotkeyLaunchUntil = -10.0;
        this.m_liftoffGraceUntil = -10.0;
        this.m_lastDescendPressTime = -10.0;
        this.m_descendCutQueued = false;
        this.m_cameraMode = 0;
        this.m_currentCamDist = 0.0;
        this.m_camSideOffset = 0.0;
        this.m_tppHeadActive = false;
        this.m_hadTppFlightThisSession = false;
        this.m_headVisualsHiddenByIcarus = false;
        this.m_nativeTppActive = false;
        this.m_pendingHeadAttach = false;
        this.m_headAttachReqTime = 0.0;
        this.m_pendingHeadRestore = false;
        this.m_headRestoreReqTime = 0.0;
        this.m_savedFppHeadItemID = ItemID.None();
        this.m_activeTppHeadItemID = ItemID.None();
        this.m_gaveTempTppHead = false;
        this.m_baseFovSaved = false;
        this.m_fovOverridden = false;
        this.m_animWeight = 0.0;
        this.m_legsAnimWeight = 0.0;
        this.m_armsAnimWeight = 0.0;
        this.m_isAdsOverride = false;
        this.m_lastWeaponWarnTime = -10.0;
        this.m_lastHolsterReqTime = -10.0;
        ArrayClear(this.m_tppSwappedSlots);
        ArrayClear(this.m_tppSwappedItems);
        ArrayClear(this.m_tppSwappedOrigApps);
        this.m_stowedSniperForTpp = false;
        this.m_lastStowReqTime = -10.0;
        this.m_stowGraceUntil = -10.0;
        this.m_lastDrawReqTime = -10.0;
        this.m_adsReleaseGraceUntil = -10.0;
        this.m_drawGraceUntil = -10.0;
        this.m_flightHolsterGraceUntil = -10.0;
        this.m_pendingFlightEquipItem = ItemID.None();
        this.m_pendingFlightEquipSlot = TDBID.None();
        this.m_pendingFlightEquipAt = -10.0;
        this.m_pendingFlightEquipDone = true;
        this.m_weaponVisualsHidden = false;
        this.m_hiddenWeaponEntityID = new EntityID();
        this.m_activeLoopSfx = n"";
        this.m_lastLoopMode = 0;
        this.m_isAerialScopeAiming = false;
        this.m_scopeHudHintsVisible = false;
    }

    private final func GetLocalPlayer() -> ref<PlayerPuppet> {
        let ps: ref<PlayerSystem> = GameInstance.GetPlayerSystem(this.GetGameInstance());
        if !IsDefined(ps) {
            return null;
        }
        return ps.GetLocalPlayerMainGameObject() as PlayerPuppet;
    }

    private final func GetSimSeconds() -> Float {
        return EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
    }

    private final func GetLoc(key: CName, fallback: String) -> String {
        let text: String = GetLocalizedTextByKey(key);
        if NotEquals(text, "") {
            return text;
        }
        return fallback;
    }

    private final func ShowBanner(msg: String) -> Void {
        let screenMsg: SimpleScreenMessage;
        screenMsg.isShown = true;
        screenMsg.duration = 2.50;
        screenMsg.message = msg;
        screenMsg.isInstant = true;
        screenMsg.type = SimpleMessageType.Neutral;
        let uiNotif: ref<IBlackboard> = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UI_Notifications);
        if IsDefined(uiNotif) {
            uiNotif.SetVariant(GetAllBlackboardDefs().UI_Notifications.WarningMessage, ToVariant(screenMsg), true);
        }
    }

    // -------------------------------------------------------------------------
    // Gestión del implante de Sistema Nervioso (Items.IcarusGravFieldImplant)
    // -------------------------------------------------------------------------

    private final func HasCyberwareInArea(player: ref<PlayerPuppet>, area: gamedataEquipmentArea, targetTDBID: TweakDBID) -> Bool {
        if !IsDefined(player) {
            return false;
        }
        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        if !IsDefined(es) {
            return false;
        }
        let pData: ref<EquipmentSystemPlayerData> = es.GetPlayerData(player);
        if !IsDefined(pData) {
            return false;
        }
        let maxSlots: Int32 = pData.GetNumberOfSlots(area);
        let i: Int32 = 0;
        while i < maxSlots {
            let itemID: ItemID = pData.GetItemInEquipSlot(area, i);
            if ItemID.IsValid(itemID) && Equals(ItemID.GetTDBID(itemID), targetTDBID) {
                return true;
            }
            i += 1;
        }
        return false;
    }

    public final func IsImplantEquipped(player: ref<PlayerPuppet>) -> Bool {
        return this.HasCyberwareInArea(player, gamedataEquipmentArea.NervousSystemCW, t"Items.IcarusGravFieldImplant");
    }

    public final func IsArmCannonEquipped(player: ref<PlayerPuppet>) -> Bool {
        return this.HasCyberwareInArea(player, gamedataEquipmentArea.ArmsCW, t"Items.IcarusAerialArmCannon");
    }

    public final func IsPlayerArmCannonEquipped() -> Bool {
        return this.IsArmCannonEquipped(this.GetLocalPlayer());
    }

    public final func GiveAndEquipArmCannon() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) {
            return;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        if !IsDefined(ts) || !IsDefined(es) {
            return;
        }
        let pData: ref<EquipmentSystemPlayerData> = es.GetPlayerData(player);
        if !IsDefined(pData) {
            return;
        }
        let armItemID: ItemID = ItemID.FromTDBID(t"Items.IcarusAerialArmCannon");
        if !ts.HasItem(player, armItemID) {
            ts.GiveItem(player, armItemID, 1);
        }
        if !this.IsArmCannonEquipped(player) {
            let eqReq: ref<EquipRequest> = new EquipRequest();
            eqReq.itemID = armItemID;
            eqReq.owner = player;
            eqReq.slotIndex = 0;
            eqReq.addToInventory = false;
            es.QueueRequest(eqReq);
        }
        pData.AssignItemToHotkey(armItemID, EHotkey.RB);
        let cb: ref<IcarusAssignArmHotkeyCallback> = new IcarusAssignArmHotkeyCallback();
        cb.m_sys = this;
        GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, 0.20);
        if this.m_isFlying {
            this.ShowOrRefreshFlightHudHints();
        }
        GameObject.PlaySoundEvent(player, n"ui_loot_ammo");
        this.ShowBanner(this.GetLoc(n"icarus_armcannon_equipped", "[PROJECT ICARUS] \"Typhoon-5\" EMP Arm Cannon equipped in Arms [RB]"));
    }

    public final func EnsureArmCannonHotkey() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) || !this.IsArmCannonEquipped(player) {
            return;
        }
        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        if !IsDefined(es) {
            return;
        }
        let pData: ref<EquipmentSystemPlayerData> = es.GetPlayerData(player);
        if IsDefined(pData) {
            pData.AssignItemToHotkey(ItemID.FromTDBID(t"Items.IcarusAerialArmCannon"), EHotkey.RB);
        }
        if this.m_isFlying {
            this.ShowOrRefreshFlightHudHints();
        }
    }

    public final func IsPlayerImplantEquipped() -> Bool {
        return this.IsImplantEquipped(this.GetLocalPlayer());
    }

    public final func GiveAndEquipImplant(forceSlotZero: Bool) -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) {
            return;
        }
        if this.IsImplantEquipped(player) {
            this.ShowBanner(this.GetLoc(n"icarus_implant_equipped", "[PROJECT ICARUS] \"Icarus Mk. I\" implant equipped in Nervous System"));
            return;
        }

        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        let pData: ref<EquipmentSystemPlayerData> = es.GetPlayerData(player);
        let maxSlots: Int32 = pData.GetNumberOfSlots(gamedataEquipmentArea.NervousSystemCW);
        let targetSlot: Int32 = -1;
        let i: Int32 = 0;
        while i < maxSlots {
            let existing: ItemID = pData.GetItemInEquipSlot(gamedataEquipmentArea.NervousSystemCW, i);
            if !ItemID.IsValid(existing) {
                targetSlot = i;
                break;
            }
            i += 1;
        }

        if targetSlot == -1 && forceSlotZero && maxSlots > 0 {
            targetSlot = 0;
        }

        if targetSlot >= 0 {
            let eqReq: ref<EquipRequest> = new EquipRequest();
            eqReq.itemID = ItemID.FromTDBID(t"Items.IcarusGravFieldImplant");
            eqReq.owner = player;
            eqReq.slotIndex = targetSlot;
            eqReq.addToInventory = true;
            es.QueueRequest(eqReq);
        } else {
            GameInstance.GetTransactionSystem(this.GetGameInstance()).GiveItem(player, ItemID.FromTDBID(t"Items.IcarusGravFieldImplant"), 1);
        }

        GameObject.PlaySoundEvent(player, n"ui_loot_ammo");
        this.ShowBanner(this.GetLoc(n"icarus_implant_equipped", "[PROJECT ICARUS] \"Icarus Mk. I\" implant equipped in Nervous System"));
    }

    // -------------------------------------------------------------------------
    // Armamento Aéreo (Items.IcarusAerialCarbine) y Política de Vuelo (Hito 1.4)
    // -------------------------------------------------------------------------

    public final func IsAerialWeaponItem(itemID: ItemID) -> Bool {
        if !ItemID.IsValid(itemID) {
            return false;
        }
        let tdbid: TweakDBID = ItemID.GetTDBID(itemID);
        if Equals(tdbid, t"Items.IcarusAerialCarbine") || Equals(tdbid, t"Items.IcarusAerialArmCannon") || Equals(tdbid, t"Items.IcarusAerialSniper") {
            return true;
        }
        let rec: wref<Item_Record> = TweakDBInterface.GetItemRecord(tdbid);
        if IsDefined(rec) && rec.TagsContains(n"IcarusAerialWeapon") {
            return true;
        }
        return false;
    }

    private final func GetActiveRightWeapon(player: ref<PlayerPuppet>) -> ref<WeaponObject> {
        if !IsDefined(player) {
            return null;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return null;
        }
        return ts.GetItemInSlot(player, t"AttachmentSlots.WeaponRight") as WeaponObject;
    }

    public final func IsPlayerHoldingAerialWeapon() -> Bool {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        let wpn: ref<WeaponObject> = this.GetActiveRightWeapon(player);
        if IsDefined(wpn) {
            return this.IsAerialWeaponItem(wpn.GetItemID());
        }
        return false;
    }

    public final func HasAerialSniperInInventory() -> Bool {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) {
            return false;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return false;
        }
        if ts.HasItem(player, ItemID.FromTDBID(t"Items.IcarusAerialCarbine")) {
            return true;
        }
        let itemList: array<wref<gameItemData>>;
        if ts.GetItemList(player, itemList) {
            let i: Int32 = 0;
            while i < ArraySize(itemList) {
                if IsDefined(itemList[i]) && this.IsAerialWeaponItem(itemList[i].GetID()) {
                    return true;
                }
                i += 1;
            }
        }
        return false;
    }

    public final func GiveAndEquipAerialSniper() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) {
            return;
        }
        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        let pData: ref<EquipmentSystemPlayerData> = IsDefined(es) ? es.GetPlayerData(player) : null;
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(es) || !IsDefined(pData) || !IsDefined(ts) {
            return;
        }

        // Retirar limpiamente el prototipo previo (Valquiria-7) si existe en inventario o ranuras
        let legacyTDBID: TweakDBID = t"Items.IcarusAerialSniper";
        let maxSlots: Int32 = pData.GetNumberOfSlots(gamedataEquipmentArea.Weapon);
        let legacyList: array<wref<gameItemData>>;
        if ts.GetItemList(player, legacyList) {
            let k: Int32 = 0;
            while k < ArraySize(legacyList) {
                if IsDefined(legacyList[k]) && Equals(ItemID.GetTDBID(legacyList[k].GetID()), legacyTDBID) {
                    let legID: ItemID = legacyList[k].GetID();
                    let qty: Int32 = ts.GetItemQuantity(player, legID);
                    if qty > 0 {
                        ts.RemoveItem(player, legID, qty);
                    }
                }
                k += 1;
            }
        }

        let targetTDBID: TweakDBID = t"Items.IcarusAerialCarbine";
        let weaponID: ItemID = ItemID.FromTDBID(targetTDBID);
        let alreadyOwned: Bool = false;
        let targetSlot: Int32 = -1;

        let i: Int32 = 0;
        while i < maxSlots {
            let existing: ItemID = pData.GetItemInEquipSlot(gamedataEquipmentArea.Weapon, i);
            if ItemID.IsValid(existing) && Equals(ItemID.GetTDBID(existing), targetTDBID) {
                weaponID = existing;
                alreadyOwned = true;
                targetSlot = i;
                break;
            }
            if targetSlot == -1 && !ItemID.IsValid(existing) {
                targetSlot = i;
            }
            i += 1;
        }

        if !alreadyOwned {
            let itemList: array<wref<gameItemData>>;
            if ts.GetItemList(player, itemList) {
                let j: Int32 = 0;
                while j < ArraySize(itemList) {
                    if IsDefined(itemList[j]) && Equals(ItemID.GetTDBID(itemList[j].GetID()), targetTDBID) {
                        weaponID = itemList[j].GetID();
                        alreadyOwned = true;
                        break;
                    }
                    j += 1;
                }
            }
        }

        if targetSlot == -1 && maxSlots > 0 {
            targetSlot = 0;
        }

        let eqReq: ref<EquipRequest> = new EquipRequest();
        eqReq.itemID = weaponID;
        eqReq.owner = player;
        eqReq.slotIndex = targetSlot;
        eqReq.addToInventory = !alreadyOwned;
        eqReq.equipToCurrentActiveSlot = true;
        this.RefillAerialSniperAmmo();
        es.QueueRequest(eqReq);
        if alreadyOwned {
            this.m_pendingFlightEquipDone = true;
            this.m_drawGraceUntil = this.GetSimSeconds() + 1.50;
            if this.m_isFlying && this.m_cameraMode == 0 {
                this.m_armsAnimWeight = 0.0;
                this.ApplyFlightAnimFeature(player, this.m_flightPhase, 0.0, this.m_legsAnimWeight, 0.0);
            }

            let drawReq: ref<DrawItemRequest> = new DrawItemRequest();
            drawReq.owner = player;
            drawReq.itemID = weaponID;
            drawReq.equipAnimationType = gameEquipAnimationType.HACK_ForceInstantEquip;
            es.QueueRequest(drawReq);
        }

        GameObject.PlaySoundEvent(player, n"ui_loot_ammo");
        this.ShowBanner(this.GetLoc(n"icarus_carbine_equipped", "[PROJECT ICARUS] Aerial Carbine \"Valkyrie-9\" added and equipped"));
    }

    public final func RefillAerialSniperAmmo() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) {
            return;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return;
        }
        let ammoID: ItemID = ItemID.FromTDBID(t"Ammo.RifleAmmo");
        let curAmmo: Int32 = ts.GetItemQuantity(player, ammoID);
        if curAmmo < 300 {
            ts.GiveItem(player, ammoID, 300 - curAmmo);
        }
    }

    public final func NotifyWeaponRestrictedInFlight() -> Void {
        let now: Float = this.GetSimSeconds();
        if (now - this.m_lastWeaponWarnTime) >= 3.00 {
            this.ShowBanner(this.GetLoc(n"icarus_weapon_restricted", "[PROJECT ICARUS] Only aerial weapons can be used in flight"));
            this.m_lastWeaponWarnTime = now;
        }
    }

    public final func IsItemAllowedInFlight(item: ItemID, slot: EquipmentManipulationRequestSlot) -> Bool {
        if !ItemID.IsValid(item) {
            return true;
        }
        if this.IsAerialWeaponItem(item) {
            return true;
        }
        if Equals(slot, EquipmentManipulationRequestSlot.Left) {
            let rec: wref<Item_Record> = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(item));
            if IsDefined(rec) && IsDefined(rec.ItemCategory()) {
                let cat: gamedataItemCategory = rec.ItemCategory().Type();
                if Equals(cat, gamedataItemCategory.Consumable) || Equals(cat, gamedataItemCategory.Gadget) {
                    return true;
                }
                if Equals(cat, gamedataItemCategory.Cyberware) && IsDefined(rec.ItemType()) {
                    let it: gamedataItemType = rec.ItemType().Type();
                    return NotEquals(it, gamedataItemType.Cyb_MantisBlades)
                        && NotEquals(it, gamedataItemType.Cyb_NanoWires)
                        && NotEquals(it, gamedataItemType.Cyb_StrongArms);
                }
            }
        }
        return false;
    }

    public final func HolsterWeaponInFlight(player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(player) {
            return;
        }
        let now: Float = this.GetSimSeconds();
        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        if IsDefined(es) {
            let req: ref<EquipmentSystemWeaponManipulationRequest> = new EquipmentSystemWeaponManipulationRequest();
            req.owner = player;
            req.requestType = EquipmentManipulationAction.UnequipWeapon;
            req.equipAnimType = gameEquipAnimationType.Instant;
            es.QueueRequest(req);
        }
        this.m_flightHolsterGraceUntil = now + 0.55;
        this.m_pendingFlightEquipDone = true;
        this.m_lastHolsterReqTime = now;
        this.SetActiveWeaponVisualsVisible(player, true);
    }

    public final func OnFlightSwitchItemPressed(player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(player) {
            return;
        }
        let now: Float = this.GetSimSeconds();
        if now < this.m_flightHolsterGraceUntil {
            return;
        }
        let wpn: ref<WeaponObject> = this.GetActiveRightWeapon(player);
        if IsDefined(wpn) && !WeaponObject.IsFists(wpn.GetItemID()) {
            this.HolsterWeaponInFlight(player);
            return;
        }
        if this.HasAerialSniperInInventory() {
            this.OnFlightDrawWeaponRequested(player);
        } else {
            this.NotifyWeaponRestrictedInFlight();
        }
    }

    private final func RequestHolsterNonAerial(player: ref<PlayerPuppet>, now: Float) -> Void {
        if (now - this.m_lastHolsterReqTime) >= 0.35 {
            this.HolsterWeaponInFlight(player);
        }
        this.NotifyWeaponRestrictedInFlight();
    }

    private final func EnforceFlightWeaponPolicy(player: ref<PlayerPuppet>, now: Float) -> Bool {
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return false;
        }
        let rightWpn: ref<WeaponObject> = ts.GetItemInSlot(player, t"AttachmentSlots.WeaponRight") as WeaponObject;
        if IsDefined(rightWpn) {
            let wid: ItemID = rightWpn.GetItemID();
            if !WeaponObject.IsFists(wid) {
                if !this.IsAerialWeaponItem(wid) {
                    this.RequestHolsterNonAerial(player, now);
                    return false;
                }
                return true;
            }
        }
        let leftWpn: ref<WeaponObject> = ts.GetItemInSlot(player, t"AttachmentSlots.WeaponLeft") as WeaponObject;
        if IsDefined(leftWpn) {
            let lid: ItemID = leftWpn.GetItemID();
            if !WeaponObject.IsFists(lid) && !this.IsAerialWeaponItem(lid) {
                this.RequestHolsterNonAerial(player, now);
            }
        }
        return false;
    }

    // -------------------------------------------------------------------------
    // Validaciones y estado público (para hooks redscript y panel CET)
    // -------------------------------------------------------------------------

    public final func IsFlightActive() -> Bool {
        return this.m_isFlying;
    }

    public final func IsCruising() -> Bool {
        return this.m_isFlying && this.m_isCruising;
    }

    public final func IsAscending() -> Bool {
        return this.m_isFlying && this.m_flightPhase == 1;
    }

    public final func ShouldAutoLand() -> Bool {
        if this.GetSimSeconds() < this.m_liftoffGraceUntil {
            return false;
        }
        // Aterrizaje inmediato al descender intencionalmente; sobre rasantes horizontales exige contacto sostenido
        return this.m_isFlying && (this.m_flightPhase == 4 || this.m_currentVel.Z < -0.50 || (this.m_flightPhase != 1 && this.m_groundContactTime >= 0.22));
    }

    public final func IsPostFlightProtected() -> Bool {
        return this.m_isFlying || (this.GetSimSeconds() <= this.m_landingProtectUntil);
    }

    public final func IsLandingProtectedFor(player: ref<PlayerPuppet>) -> Bool {
        if this.IsPostFlightProtected() {
            return true;
        }
        return this.m_fallImmunityAlways && IsDefined(player) && this.IsImplantEquipped(player);
    }

    public final func IsLandingProtected() -> Bool {
        return this.IsLandingProtectedFor(this.GetLocalPlayer());
    }

    public final func ClampSafeLandingState(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>, player: ref<PlayerPuppet>) -> Void {
        if !this.IsLandingProtectedFor(player) {
            return;
        }
        let curLand: Int32 = stateContext.GetIntParameter(n"LandingType", true);
        let isSuperhero: Bool = (curLand == EnumInt(LandingType.Superhero));
        if curLand > EnumInt(LandingType.Regular) && (!isSuperhero || this.IsPostFlightProtected()) {
            stateContext.SetPermanentIntParameter(n"LandingType", EnumInt(LandingType.Regular), true);
            let psmBB: ref<IBlackboard> = player.GetPlayerStateMachineBlackboard();
            if IsDefined(psmBB) {
                let fallState: Int32 = psmBB.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Fall);
                if fallState >= EnumInt(gamePSMFallStates.FastFall) {
                    psmBB.SetInt(GetAllBlackboardDefs().PlayerStateMachine.Fall, EnumInt(gamePSMFallStates.RegularFall));
                }
            }
            let landingAnim: ref<AnimFeature_Landing> = new AnimFeature_Landing();
            landingAnim.impactSpeed = 0.0;
            landingAnim.type = EnumInt(LandingType.Regular);
            scriptInterface.SetAnimationParameterFeature(n"Landing", landingAnim);
        }
    }

    public final func ToggleFlightFromHotkey() -> Bool {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) || this.IsMenuOrPaused() {
            return false;
        }
        if this.m_isFlying {
            this.StopFlight(player, false);
            return true;
        }
        if !this.CanEngageFlight(player) {
            return false;
        }
        this.m_hotkeyLaunchQueued = true;
        this.m_hotkeyLaunchUntil = this.GetSimSeconds() + 0.85;
        return true;
    }

    public final func IsHotkeyLaunchQueued() -> Bool {
        if this.m_hotkeyLaunchQueued && this.GetSimSeconds() <= this.m_hotkeyLaunchUntil {
            return true;
        }
        this.m_hotkeyLaunchQueued = false;
        return false;
    }

    public final func GetActivationMode() -> Int32 {
        return this.m_activationMode;
    }

    public final func SetActivationMode(mode: Int32) -> Void {
        this.m_activationMode = Clamp(mode, 0, 2);
    }

    public final func GetFallImmunityAlways() -> Bool {
        return this.m_fallImmunityAlways;
    }

    public final func SetFallImmunityAlways(enabled: Bool) -> Void {
        this.m_fallImmunityAlways = enabled;
    }

    public final func IsConfigSyncedFromCET() -> Bool {
        return this.m_configSyncedFromCET;
    }

    public final func MarkConfigSyncedFromCET() -> Void {
        this.m_configSyncedFromCET = true;
    }

    public final func GetFlightPhase() -> Int32 {
        return this.m_flightPhase;
    }

    public final func GetCameraMode() -> Int32 {
        return this.m_cameraMode;
    }

    public final func GetCurrentSpeed() -> Float {
        return this.m_lastSpeed;
    }

    private final func ClearDescendInputs() -> Void {
        this.m_diveDown = false;
        this.m_dodgeDown = false;
        this.m_crouchDown = false;
        this.m_toggleCrouchDown = false;
        this.m_ffHoldDown = false;
        this.m_sceneFfDown = false;
        this.m_descendHoldTime = 0.0;
        this.m_descendWasPressed = false;
        this.m_lastDescendTapTime = -10.0;
        this.m_lastDescendPressTime = -10.0;
        this.m_descendCutQueued = false;
    }

    public final func NotifyDescendJustPressed() -> Void {
        if !this.m_isFlying || this.IsMenuOrPaused() {
            return;
        }
        let now: Float = this.GetSimSeconds();
        let dtPress: Float = now - this.m_lastDescendPressTime;
        if dtPress >= 0.08 && dtPress <= 0.42 {
            this.m_descendCutQueued = true;
            this.m_lastDescendPressTime = -10.0;
        } else if this.m_lastDescendPressTime < 0.0 || dtPress >= 0.08 {
            this.m_lastDescendPressTime = now;
        }
    }

    public final func IsDescendHeld() -> Bool {
        return this.m_diveDown || this.m_dodgeDown || this.m_crouchDown || this.m_toggleCrouchDown || this.m_ffHoldDown || this.m_sceneFfDown;
    }

    public final func SetDescendKeyState(sourceIdx: Int32, isDown: Bool) -> Void {
        if sourceIdx == 0 {
            this.m_diveDown = isDown;
        } else if sourceIdx == 1 {
            this.m_dodgeDown = isDown;
        } else if sourceIdx == 2 {
            this.m_crouchDown = isDown;
        } else if sourceIdx == 3 {
            this.m_toggleCrouchDown = isDown;
        } else if sourceIdx == 4 {
            this.m_ffHoldDown = isDown;
        } else if sourceIdx == 5 {
            this.m_sceneFfDown = isDown;
        }
    }

    public final func BlockCallVehicleBriefly(duration: Float) -> Void {
        this.m_blockCallVehicleUntil = MaxF(this.m_blockCallVehicleUntil, this.GetSimSeconds() + duration);
    }

    public final func IsCallVehicleBlocked() -> Bool {
        return this.m_isFlying || (this.GetSimSeconds() <= this.m_blockCallVehicleUntil);
    }

    public final func QueueCruiseToggle() -> Void {
        this.m_cruiseToggleQueued = true;
    }

    public final func GetCurrentAltitudeZ() -> Float {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if IsDefined(player) {
            let pos: Vector4 = player.GetWorldPosition();
            return pos.Z;
        }
        return this.m_lastAltitudeZ;
    }

    private final func IsMenuOrPaused() -> Bool {
        let game: GameInstance = this.GetGameInstance();
        let sysHandler: wref<inkISystemRequestsHandler> = GameInstance.GetSystemRequestsHandler();
        if IsDefined(sysHandler) && sysHandler.IsGamePaused() {
            return true;
        }
        let uiSysBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(game).Get(GetAllBlackboardDefs().UI_System);
        if IsDefined(uiSysBB) && uiSysBB.GetBool(GetAllBlackboardDefs().UI_System.IsInMenu) {
            return true;
        }
        return false;
    }

    public final func CanEngageFlight(player: ref<PlayerPuppet>) -> Bool {
        if !IsDefined(player) || player.IsReplacer() || player.IsDead() {
            return false;
        }
        if !this.IsImplantEquipped(player) {
            return false;
        }
        let game: GameInstance = this.GetGameInstance();
        if VehicleComponent.IsMountedToVehicle(game, player) {
            return false;
        }
        let sysHandler: wref<inkISystemRequestsHandler> = GameInstance.GetSystemRequestsHandler();
        if IsDefined(sysHandler) && sysHandler.IsPreGame() {
            return false;
        }
        let psmBB: ref<IBlackboard> = player.GetPlayerStateMachineBlackboard();
        if !IsDefined(psmBB) {
            return false;
        }
        let tier: Int32 = psmBB.GetInt(GetAllBlackboardDefs().PlayerStateMachine.SceneTier);
        if tier != EnumInt(GameplayTier.Tier1_FullGameplay) {
            return false;
        }
        return true;
    }

    // -------------------------------------------------------------------------
    // Arranque y parada limpia del campo antigravedad
    // -------------------------------------------------------------------------

    public final func StartFlight(player: ref<PlayerPuppet>, initialVel: Vector4) -> Void {
        if this.m_isFlying || !IsDefined(player) {
            return;
        }
        this.m_isFlying = true;
        this.m_isCruising = false;
        this.m_flightPhase = 2;
        this.m_lastSimTime = this.GetSimSeconds();
        this.m_groundContactTime = 0.0;
        this.m_flightHolsterGraceUntil = -10.0;
        this.ClearDescendInputs();
        this.m_cruiseToggleQueued = false;
        this.EnforceFlightWeaponPolicy(player, this.m_lastSimTime);

        // Amortiguamos velocidad vertical negativa al enganchar en caída libre
        let initVz: Float = initialVel.Z;
        if initVz < 0.0 {
            initVz = initVz * 0.25;
        }
        this.m_currentVel = new Vector4(initialVel.X, initialVel.Y, initVz, 0.0);

        let camComp: ref<FPPCameraComponent> = player.GetFPPCameraComponent();
        if IsDefined(camComp) && !this.m_baseFovSaved {
            let curFov: Float = camComp.GetFOV();
            if curFov >= 30.0 && curFov <= 130.0 {
                this.m_baseFov = curFov;
                this.m_baseFovSaved = true;
            }
        }

        if this.m_preferredAirCamMode > 0 {
            this.ApplyCameraMode(player, this.m_preferredAirCamMode, false);
        }

        let holdingAerial: Bool = this.IsPlayerHoldingAerialWeapon();
        this.m_isAdsOverride = false;
        this.m_animWeight = (this.m_cameraMode > 0 && !holdingAerial) ? 0.50 : 0.0;
        this.m_legsAnimWeight = (this.m_cameraMode == 0 || holdingAerial) ? 0.50 : 0.0;
        this.m_armsAnimWeight = (this.m_cameraMode == 0 && !holdingAerial) ? 0.50 : 0.0;
        this.ApplyFlightAnimFeature(player, this.m_flightPhase, this.m_animWeight, this.m_legsAnimWeight, this.m_armsAnimWeight);

        GameObjectEffectHelper.StartEffectEvent(player, n"charged_jump", false);
        this.ShowOrRefreshFlightHudHints();
        this.PlayIcarusSfx(n"icarus_grav_engage", false, 0.65);
        this.UpdateFlightAudio();
    }

    public final func StopFlight(player: ref<PlayerPuppet>, landedSoftly: Bool) -> Void {
        if !this.m_isFlying {
            return;
        }
        this.m_isFlying = false;
        this.m_isCruising = false;
        this.m_flightPhase = 0;
        this.m_currentVel = new Vector4(0.0, 0.0, 0.0, 0.0);
        this.m_lastSpeed = 0.0;
        this.m_jumpAirHoldTime = 0.0;
        this.m_jumpReleasedInAir = false;
        this.m_groundContactTime = 0.0;
        this.ClearDescendInputs();
        this.m_cruiseToggleQueued = false;
        this.m_isAdsOverride = false;
        this.m_stowedSniperForTpp = false;
        this.m_stowGraceUntil = -10.0;
        this.m_adsReleaseGraceUntil = -10.0;
        this.m_drawGraceUntil = -10.0;
        this.m_flightHolsterGraceUntil = -10.0;
        this.m_pendingFlightEquipItem = ItemID.None();
        this.m_pendingFlightEquipSlot = TDBID.None();
        this.m_pendingFlightEquipAt = -10.0;
        this.m_pendingFlightEquipDone = true;
        this.m_animWeight = 0.0;
        this.m_legsAnimWeight = 0.0;
        this.m_armsAnimWeight = 0.0;
        this.m_fovOverridden = false;
        this.m_landingProtectUntil = this.GetSimSeconds() + 1.80;
        this.BlockCallVehicleBriefly(0.85);
        this.HideFlightHudHints();
        this.StopIcarusLoopAudio();

        if IsDefined(player) {
            let animFeature: ref<AnimFeature_AirThrusterData> = new AnimFeature_AirThrusterData();
            animFeature.state = 0;
            AnimationControllerComponent.ApplyFeature(player, n"AirThrusterData", animFeature);
            this.ApplyFlightAnimFeature(player, 0, 0.0, 0.0, 0.0);

            this.RestoreFPPCamera(player);

            if !landedSoftly {
                this.PlayIcarusSfx(n"icarus_grav_disengage", false, 0.60);
            } else {
                this.PlayIcarusSfx(n"icarus_grav_disengage", false, 0.45);
            }
        }
    }

    public final func EmergencyStopFromUI() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if IsDefined(player) {
            this.StopFlight(player, false);
            this.RestoreFPPCamera(player);
        }
    }

    public final func OnAirStateExit(player: ref<PlayerPuppet>, onGround: Bool) -> Void {
        if onGround {
            this.m_jumpAirHoldTime = 0.0;
            this.m_jumpReleasedInAir = false;
            this.m_descendWasPressed = false;
            this.m_diveDown = false;
            this.m_dodgeDown = false;
            this.m_crouchDown = false;
            this.m_toggleCrouchDown = false;
            this.m_cruiseToggleQueued = false;
            if this.m_isFlying {
                this.StopFlight(player, true);
            }
        }
    }

    // -------------------------------------------------------------------------
    // Motor físico de vuelo 3D (mando primero + teclado automático)
    // -------------------------------------------------------------------------

    public final func UpdateFlightPhysics(timeDelta: Float, stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>, player: ref<PlayerPuppet>, curVel: Vector4, opt baseLocoParams: ref<LocomotionParameters>) -> Void {
        if !IsDefined(player) || !IsDefined(stateContext) || !IsDefined(scriptInterface) {
            return;
        }

        let dt: Float = ClampF(timeDelta, 0.001, 0.050);
        let now: Float = this.GetSimSeconds();
        let playerPos: Vector4 = player.GetWorldPosition();
        this.m_lastAltitudeZ = playerPos.Z;

        // 1. Detección de activación (tecla dedicada CET o salto según modo configurado)
        if !this.m_isFlying {
            if this.IsMenuOrPaused() || !this.CanEngageFlight(player) {
                this.m_jumpAirHoldTime = 0.0;
                this.m_jumpReleasedInAir = false;
                this.m_hotkeyLaunchQueued = false;
                return;
            }
            if this.IsHotkeyLaunchQueued() {
                this.m_hotkeyLaunchQueued = false;
                if scriptInterface.IsOnGround() {
                    this.m_liftoffGraceUntil = now + 0.45;
                    this.StartFlight(player, new Vector4(curVel.X, curVel.Y, MaxF(curVel.Z, 4.5), 0.0));
                } else {
                    this.StartFlight(player, curVel);
                }
            } else if this.m_activationMode == 0 {
                // Clásico (por defecto): soltar y volver a pulsar Saltar en el aire, o mantener >= 0.20s
                let jumpHeld: Bool = scriptInterface.GetActionValue(n"Jump") > 0.0;
                if !jumpHeld {
                    this.m_jumpReleasedInAir = true;
                    this.m_jumpAirHoldTime = 0.0;
                } else {
                    this.m_jumpAirHoldTime += dt;
                    if this.m_jumpReleasedInAir || this.m_jumpAirHoldTime >= 0.20 {
                        this.StartFlight(player, curVel);
                    }
                }
            } else if this.m_activationMode == 1 {
                // Mantener Saltar (respeta Doble Salto en combate): solo activa si se mantiene >= 0.28s
                let jumpHeld: Bool = scriptInterface.GetActionValue(n"Jump") > 0.0;
                if !jumpHeld {
                    this.m_jumpReleasedInAir = true;
                    this.m_jumpAirHoldTime = 0.0;
                } else {
                    this.m_jumpAirHoldTime += dt;
                    if this.m_jumpAirHoldTime >= 0.28 {
                        this.StartFlight(player, curVel);
                    }
                }
            } else {
                // Modo 2: Solo tecla dedicada CET (salto y doble salto 100% vanilla)
                this.m_jumpAirHoldTime = 0.0;
                this.m_jumpReleasedInAir = false;
            }
            if !this.m_isFlying {
                return;
            }
        }

        // 2. Comprobación continua de condiciones válidas (pausar si se abre Inventario/Mapa sin cortar el vuelo)
        if !this.CanEngageFlight(player) {
            this.StopFlight(player, false);
            return;
        }
        if this.IsMenuOrPaused() {
            this.ClearDescendInputs();
            return;
        }
        this.TickPendingFlightEquip(player, now);
        let holdingAerialWeapon: Bool = this.EnforceFlightWeaponPolicy(player, now);
        let psmBB: ref<IBlackboard> = player.GetPlayerStateMachineBlackboard();
        let isAiming: Bool = IsDefined(psmBB) && (psmBB.GetInt(GetAllBlackboardDefs().PlayerStateMachine.UpperBody) == 6);
        let lhcwState: Int32 = IsDefined(psmBB) ? psmBB.GetInt(GetAllBlackboardDefs().PlayerStateMachine.LeftHandCyberware) : 0;
        let gadgetHeld: Bool = this.IsArmCannonEquipped(player) && (scriptInterface.GetActionValue(n"UseCombatGadget") > 0.0);
        let isUsingArmCannon: Bool = (lhcwState >= 2 && lhcwState != 3) || gadgetHeld;
        let aimHeld: Bool = (scriptInterface.GetActionValue(n"CameraAim") > 0.0) || (scriptInterface.GetActionValue(n"RangedADS") > 0.0);
        let isFiring: Bool = scriptInterface.GetActionValue(n"RangedAttack") > 0.0;
        let wantWeaponAds: Bool = isAiming || aimHeld || isFiring;
        let wantAds: Bool = wantWeaponAds || isUsingArmCannon;
        if wantAds {
            this.m_adsReleaseGraceUntil = now + 0.45;
        }
        let inAdsWindow: Bool = wantAds || (this.m_isAdsOverride && (now < this.m_adsReleaseGraceUntil));

        // Transición fluida 3P <-> 1P al apuntar/disparar o cargar el Cañón PEM y ocultación visual limpia en 3P
        if this.m_cameraMode > 0 {
            if inAdsWindow && (isUsingArmCannon || holdingAerialWeapon || this.HasAerialSniperInInventory()) {
                if !this.m_isAdsOverride {
                    this.m_isAdsOverride = true;
                    this.SetTppHeadEnabled(player, false);
                    this.SetActiveWeaponVisualsVisible(player, true);
                    this.m_currentCamDist = 0.0;
                    this.m_camSideOffset = 0.0;
                    let adsCamComp: ref<FPPCameraComponent> = player.GetFPPCameraComponent();
                    if IsDefined(adsCamComp) {
                        adsCamComp.SetLocalPosition(new Vector4(0.0, 0.0, 0.0, 0.0));
                    }
                }
                if wantWeaponAds && !isUsingArmCannon && !holdingAerialWeapon && this.HasAerialSniperInInventory() {
                    this.DrawAerialSniperInstant(player, now);
                } else if holdingAerialWeapon && this.m_weaponVisualsHidden {
                    this.SetActiveWeaponVisualsVisible(player, true);
                }
            } else {
                if this.m_isAdsOverride {
                    this.m_isAdsOverride = false;
                    if this.m_isFlying {
                        this.SetTppHeadEnabled(player, true);
                    }
                }
                if holdingAerialWeapon {
                    this.SetActiveWeaponVisualsVisible(player, false);
                }
            }
        } else {
            if this.m_isAdsOverride {
                this.m_isAdsOverride = false;
            }
            if this.m_weaponVisualsHidden {
                this.SetActiveWeaponVisualsVisible(player, true);
            }
        }

        // 3. Lectura de acciones nativas (Mando Xbox + Teclado/Ratón, incluido esquema Dinámico en combate y diálogo)
        stateContext.SetConditionBoolParameter(n"CrouchToggled", false, true);
        if scriptInterface.IsOnGround() {
            this.m_groundContactTime += dt;
        } else {
            this.m_groundContactTime = 0.0;
        }
        let moveX: Float = scriptInterface.GetActionValue(n"MoveX");
        let moveY: Float = scriptInterface.GetActionValue(n"MoveY");
        let ascendHeld: Bool = scriptInterface.GetActionValue(n"Jump") > 0.0;
        let descendHeld: Bool = this.IsDescendHeld()
            || (scriptInterface.GetActionValue(n"Dodge") > 0.0)
            || (scriptInterface.GetActionValue(n"Dive") > 0.0)
            || (scriptInterface.GetActionValue(n"Crouch") > 0.0)
            || (scriptInterface.GetActionValue(n"ToggleCrouch") > 0.0)
            || (scriptInterface.GetActionValue(n"FastForward_Hold") > 0.0)
            || (scriptInterface.GetActionValue(n"SceneFastForward") > 0.0);
        let sprintHeld: Bool = scriptInterface.GetActionValue(n"Sprint") > 0.0;
        let toggleSprintJustPressed: Bool = this.m_cruiseToggleQueued || scriptInterface.IsActionJustPressed(n"ToggleSprint");
        this.m_cruiseToggleQueued = false;

        // 4. Doble toque rápido en B (Crouch/ToggleCrouch/Ctrl/C) para cortar vuelo en el aire
        if this.m_descendCutQueued {
            this.m_descendCutQueued = false;
            this.StopFlight(player, false);
            return;
        }
        if descendHeld && !this.m_descendWasPressed {
            if (now - this.m_lastDescendTapTime) <= 0.42 {
                this.StopFlight(player, false);
                return;
            }
            this.m_descendHoldTime = 0.0;
        }
        if !descendHeld && this.m_descendWasPressed {
            if this.m_descendHoldTime <= 0.35 {
                this.m_lastDescendTapTime = now;
            } else {
                this.m_lastDescendTapTime = -10.0;
            }
            this.m_descendHoldTime = 0.0;
        }
        if descendHeld {
            this.m_descendHoldTime += dt;
        }
        this.m_descendWasPressed = descendHeld;

        // 5. Modo Crucero 3D (L3 / Sprint empujando adelante) vs Modo Hover híbrido (estabilizado en ADS o cañón PEM)
        let isPrecisionAiming: Bool = isAiming || isUsingArmCannon;
        if isPrecisionAiming {
            this.m_isCruising = false;
        } else if toggleSprintJustPressed && moveY > 0.20 {
            this.m_isCruising = !this.m_isCruising;
        } else if sprintHeld && moveY > 0.20 {
            this.m_isCruising = true;
        } else if moveY <= 0.15 {
            this.m_isCruising = false;
        }

        // 6. Cálculo de vector de velocidad objetivo según orientación de cámara
        let camComp: ref<FPPCameraComponent> = player.GetFPPCameraComponent();
        let camFwd: Vector4 = IsDefined(camComp) ? Matrix.GetDirectionVector(camComp.GetLocalToWorld()) : player.GetWorldForward();
        let camRight: Vector4 = IsDefined(camComp) ? Matrix.GetAxisX(camComp.GetLocalToWorld()) : player.GetWorldRight();

        let targetVel: Vector4 = new Vector4(0.0, 0.0, 0.0, 0.0);
        if this.m_isCruising {
            let dir3D: Vector4 = (camFwd * moveY) + (camRight * (moveX * 0.65));
            let len3D: Float = Vector4.Length(dir3D);
            if len3D > 0.01 {
                if len3D > 1.0 {
                    dir3D = dir3D / len3D;
                }
                targetVel = dir3D * this.m_cruiseSpeed;
            }
            if ascendHeld {
                targetVel.Z = MaxF(targetVel.Z + (this.m_ascentSpeed * 0.65), this.m_ascentSpeed * 0.75);
            } else if descendHeld {
                targetVel.Z = MinF(targetVel.Z - (this.m_descentSpeed * 0.65), -this.m_descentSpeed * 0.75);
            }
        } else {
            let fwdFlat: Vector4 = new Vector4(camFwd.X, camFwd.Y, 0.0, 0.0);
            let rightFlat: Vector4 = new Vector4(camRight.X, camRight.Y, 0.0, 0.0);
            if Vector4.Length2D(fwdFlat) > 0.001 {
                fwdFlat = Vector4.Normalize2D(fwdFlat);
            }
            if Vector4.Length2D(rightFlat) > 0.001 {
                rightFlat = Vector4.Normalize2D(rightFlat);
            }
            let moveHoriz: Vector4 = (fwdFlat * moveY) + (rightFlat * moveX);
            let horizLen: Float = Vector4.Length2D(moveHoriz);
            if horizLen > 1.0 {
                moveHoriz = moveHoriz / horizLen;
            }
            let hoverMult: Float = isPrecisionAiming ? 0.45 : 1.0;
            targetVel = moveHoriz * (this.m_hoverSpeed * hoverMult);

            if ascendHeld {
                targetVel.Z = this.m_ascentSpeed * hoverMult;
            } else if descendHeld {
                targetVel.Z = -this.m_descentSpeed * hoverMult;
            } else {
                targetVel.Z = 0.0;
            }
        }
        if now < (this.m_liftoffGraceUntil - 0.20) && !descendHeld {
            targetVel.Z = MaxF(targetVel.Z, 3.8);
        }

        // 7. Suavizado exponencial de inercia (aceleración vs frenado antigravedad giroscópico en ADS)
        let targetLen: Float = Vector4.Length(targetVel);
        let curTargetLen: Float = Vector4.Length(this.m_currentVel);
        let response: Float = (targetLen >= curTargetLen) ? this.m_accelResponse : (isPrecisionAiming ? (this.m_brakeResponse * 1.60) : this.m_brakeResponse);
        let alpha: Float = ClampF(dt * response, 0.0, 1.0);
        this.m_currentVel = Vector4.Interpolate(this.m_currentVel, targetVel, alpha);
        if isPrecisionAiming && targetLen < 0.01 && Vector4.Length(this.m_currentVel) < 0.08 {
            this.m_currentVel = new Vector4(0.0, 0.0, 0.0, 0.0);
        }
        if !isAiming && this.m_scopeHudHintsVisible {
            this.OnAerialScopeAimExit();
        }
        this.m_lastSpeed = Vector4.Length(this.m_currentVel);

        // 8. Clasificación de fase de vuelo (para animaciones Hito 1.2 y telemetría)
        let horizSpeed: Float = Vector4.Length2D(this.m_currentVel);
        if this.m_isCruising {
            this.m_flightPhase = 3;
        } else if ascendHeld {
            this.m_flightPhase = 1;
        } else if descendHeld {
            this.m_flightPhase = 4;
        } else if moveY > 0.20 && horizSpeed >= 1.80 {
            this.m_flightPhase = 5;
        } else {
            this.m_flightPhase = 2;
        }

        // 9. Gravedad cero e inyección física por impulso críticamente amortiguado (< 0.50 para evitar oscilación -v/+v de subpaso PhysX)
        let locoParams: ref<LocomotionParameters> = IsDefined(baseLocoParams) ? baseLocoParams : new LocomotionParameters();
        if !IsDefined(baseLocoParams) {
            locoParams.SetCapsuleHeight(1.80);
            locoParams.SetCapsuleRadius(0.40);
            locoParams.SetImperfectTurn(false);
            locoParams.SetUseCameraHeadingForMovement(false);
        }
        locoParams.SetUpwardsGravity(0.0);
        locoParams.SetDownwardsGravity(0.0);
        locoParams.SetIgnoreSlope(true);
        stateContext.SetTemporaryScriptableParameter(n"locomotionParameters", locoParams, true);

        let curVelLen: Float = Vector4.Length(curVel);
        let desiredVelLen: Float = Vector4.Length(this.m_currentVel);
        let stationaryDeadzone: Bool = (targetLen < 0.01) && (desiredVelLen < 0.02) && (curVelLen < 0.015);
        if !stationaryDeadzone {
            let deltaVel: Vector4 = this.m_currentVel - curVel;
            let deltaLen: Float = Vector4.Length(deltaVel);
            if deltaLen > 0.002 {
                let impulseGain: Float = isPrecisionAiming
                    ? ClampF(dt * 16.0, 0.18, 0.35)
                    : ClampF(dt * 24.0, 0.22, 0.48);
                deltaVel = deltaVel * impulseGain;
                let maxImpulse: Float = 28.0;
                let scaledLen: Float = Vector4.Length(deltaVel);
                if scaledLen > maxImpulse {
                    deltaVel = (deltaVel / scaledLen) * maxImpulse;
                }
                stateContext.SetTemporaryVectorParameter(n"impulse", deltaVel, true);
            }
        }

        // 10. Neutralizar parámetros de caída libre, animaciones 1P/3P, audio y cámara
        stateContext.SetPermanentIntParameter(n"LandingType", EnumInt(LandingType.Off), true);
        stateContext.SetPermanentFloatParameter(n"ImpactSpeed", 0.0, true);
        stateContext.SetPermanentFloatParameter(n"InAirDuration", 0.0, true);

        let showFullTppPose: Bool = this.m_isFlying && this.m_cameraMode > 0 && !inAdsWindow;
        let targetBodyWeight: Float = showFullTppPose ? 1.0 : 0.0;
        let targetLegsWeight: Float = (this.m_isFlying && !showFullTppPose && !inAdsWindow) ? 1.0 : 0.0;
        let drawingOrHolding: Bool = holdingAerialWeapon || inAdsWindow || (now < this.m_drawGraceUntil);
        let targetArmsWeight: Float = (this.m_isFlying && !showFullTppPose && !drawingOrHolding) ? 1.0 : 0.0;
        let blendStep: Float = ClampF(dt * (drawingOrHolding ? 24.0 : 8.0), 0.0, 1.0);
        this.m_animWeight = inAdsWindow ? 0.0 : (this.m_animWeight + ((targetBodyWeight - this.m_animWeight) * blendStep));
        this.m_legsAnimWeight = inAdsWindow ? 0.0 : (this.m_legsAnimWeight + ((targetLegsWeight - this.m_legsAnimWeight) * blendStep));
        this.m_armsAnimWeight = drawingOrHolding ? 0.0 : (this.m_armsAnimWeight + ((targetArmsWeight - this.m_armsAnimWeight) * blendStep));
        this.ApplyFlightAnimFeature(player, this.m_flightPhase, this.m_animWeight, this.m_legsAnimWeight, this.m_armsAnimWeight);
        this.UpdateFlightAudio();
        this.UpdateFlightCamera(dt, player, moveX, inAdsWindow);
    }

    // -------------------------------------------------------------------------
    // Animación full-body (AnimFeature_IcarusFlight) y Audio Antigravedad (Audioware)
    // -------------------------------------------------------------------------

    private final func ApplyFlightAnimFeature(player: ref<PlayerPuppet>, phase: Int32, bodyWeight: Float, legsWeight: Float, armsWeight: Float) -> Void {
        if !IsDefined(player) {
            return;
        }
        let af: ref<AnimFeature_IcarusFlight> = new AnimFeature_IcarusFlight();
        af.phase = phase;
        af.weight = ClampF(bodyWeight, 0.0, 1.0);
        af.legsWeight = ClampF(legsWeight, 0.0, 1.0);
        af.armsWeight = ClampF(armsWeight, 0.0, 1.0);
        AnimationControllerComponent.ApplyFeature(player, n"IcarusFlight", af);
    }

    private final func PlayIcarusSfx(evtName: CName, loop: Bool, vol: Float) -> Void {
        let audioExt: ref<AudioSystemExt> = GameInstance.GetAudioSystemExt(this.GetGameInstance());
        if !IsDefined(audioExt) {
            return;
        }
        let settings: ref<AudioSettingsExt> = new AudioSettingsExt();
        settings.affectedByTimeDilation = false;
        settings.loop = loop;
        settings.volume = vol;
        let eid: EntityID;
        audioExt.Play(evtName, eid, n"IcarusSFX", scnDialogLineType.Invisible, settings);
    }

    private final func StopIcarusLoopAudio() -> Void {
        if NotEquals(this.m_activeLoopSfx, n"") {
            let audioExt: ref<AudioSystemExt> = GameInstance.GetAudioSystemExt(this.GetGameInstance());
            if IsDefined(audioExt) {
                let eid: EntityID;
                audioExt.Stop(this.m_activeLoopSfx, eid, n"IcarusSFX", null);
            }
            this.m_activeLoopSfx = n"";
        }
        this.m_lastLoopMode = 0;
    }

    private final func UpdateFlightAudio() -> Void {
        if !this.m_isFlying {
            this.StopIcarusLoopAudio();
            return;
        }
        let desiredMode: Int32 = this.m_isCruising ? 2 : 1;
        if desiredMode == this.m_lastLoopMode {
            return;
        }
        this.StopIcarusLoopAudio();
        this.m_lastLoopMode = desiredMode;
        if desiredMode == 2 {
            this.m_activeLoopSfx = n"icarus_grav_cruise_loop";
            this.PlayIcarusSfx(this.m_activeLoopSfx, true, 0.55);
        } else {
            this.m_activeLoopSfx = n"icarus_grav_hover_loop";
            this.PlayIcarusSfx(this.m_activeLoopSfx, true, 0.48);
        }
    }

    // -------------------------------------------------------------------------
    // Cámara estilo vehículo (1.ª Persona + 3 distancias en 3.ª Persona)
    // -------------------------------------------------------------------------

    public final func CycleCameraMode(player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(player) {
            return;
        }
        this.BlockCallVehicleBriefly(0.85);
        let nextMode: Int32 = (this.m_cameraMode + 1) % 4;
        this.m_preferredAirCamMode = nextMode;
        this.ApplyCameraMode(player, nextMode, true);
        GameObject.PlaySoundEvent(player, n"ui_menu_onpress");
    }

    public final func CycleCameraModeFromUI() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if IsDefined(player) {
            this.CycleCameraMode(player);
        }
    }

    private final func GetTargetCameraDistance(mode: Int32) -> Float {
        switch mode {
            case 1: return this.m_tppDistClose;
            case 2: return this.m_tppDistMid;
            case 3: return this.m_tppDistFar;
            default: return 0.0;
        }
    }

    private final func ApplyCameraMode(player: ref<PlayerPuppet>, mode: Int32, notify: Bool) -> Void {
        this.m_cameraMode = mode;
        this.m_isAdsOverride = false;
        this.SetTppHeadEnabled(player, mode > 0);
        if mode > 0 {
            this.SetActiveWeaponVisualsVisible(player, false);
        } else {
            this.m_stowGraceUntil = -10.0;
            this.SetActiveWeaponVisualsVisible(player, true);
            this.m_currentCamDist = 0.0;
            let camComp: ref<FPPCameraComponent> = player.GetFPPCameraComponent();
            if IsDefined(camComp) {
                camComp.SetLocalPosition(new Vector4(0.0, 0.0, 0.0, 0.0));
                if this.m_fovOverridden && this.m_baseFovSaved {
                    camComp.SetFOV(this.m_baseFov);
                    this.m_fovOverridden = false;
                }
            }
        }
        if this.m_isFlying {
            this.ShowOrRefreshFlightHudHints();
        }
        if notify {
            switch mode {
                case 1:
                    this.ShowBanner(this.GetLoc(n"icarus_cam_tpp_close", "[PROJECT ICARUS] Camera: 3rd Person Close"));
                    break;
                case 2:
                    this.ShowBanner(this.GetLoc(n"icarus_cam_tpp_mid", "[PROJECT ICARUS] Camera: 3rd Person Medium"));
                    break;
                case 3:
                    this.ShowBanner(this.GetLoc(n"icarus_cam_tpp_far", "[PROJECT ICARUS] Camera: 3rd Person Far"));
                    break;
                default:
                    this.ShowBanner(this.GetLoc(n"icarus_cam_fpp", "[PROJECT ICARUS] Camera: 1st Person"));
                    break;
            }
        }
    }

    // -------------------------------------------------------------------------
    // HUD nativo de controles de vuelo y mira telescópica (GameplayInputHelper)
    // -------------------------------------------------------------------------

    private final func PushHudHintWithSource(source: CName, actionName: CName, label: String, holdType: inkInputHintHoldIndicationType, priority: Int32) -> Void {
        let uiSys: ref<UISystem> = GameInstance.GetUISystem(this.GetGameInstance());
        if !IsDefined(uiSys) {
            return;
        }
        let data: InputHintData;
        data.action = actionName;
        data.source = source;
        data.localizedLabel = label;
        data.holdIndicationType = holdType;
        data.enableHoldAnimation = false;
        data.sortingPriority = priority;
        let evt: ref<UpdateInputHintEvent> = new UpdateInputHintEvent();
        evt.data = data;
        evt.show = true;
        evt.targetHintContainer = n"GameplayInputHelper";
        uiSys.QueueEvent(evt);
    }

    private final func PushHudHint(actionName: CName, label: String, holdType: inkInputHintHoldIndicationType, priority: Int32) -> Void {
        this.PushHudHintWithSource(n"ProjectIcarusFlight", actionName, label, holdType, priority);
    }

    private final func HideHudHintsBySource(source: CName) -> Void {
        let uiSys: ref<UISystem> = GameInstance.GetUISystem(this.GetGameInstance());
        if IsDefined(uiSys) {
            let evt: ref<DeleteInputHintBySourceEvent> = new DeleteInputHintBySourceEvent();
            evt.source = source;
            evt.targetHintContainer = n"GameplayInputHelper";
            uiSys.QueueEvent(evt);
        }
    }

    private final func GetCameraHintLabel() -> String {
        switch this.m_cameraMode {
            case 1:
                return this.GetLoc(n"icarus_hint_cam_close", "Camera: 3rd Close");
            case 2:
                return this.GetLoc(n"icarus_hint_cam_mid", "Camera: 3rd Medium");
            case 3:
                return this.GetLoc(n"icarus_hint_cam_far", "Camera: 3rd Far");
            default:
                return this.GetLoc(n"icarus_hint_cam_fpp", "Camera: 1st Person");
        }
    }

    private final func ShowOrRefreshFlightHudHints() -> Void {
        if this.m_hudHintsVisible {
            this.HideFlightHudHints();
        }
        this.PushHudHint(n"Jump", this.GetLoc(n"icarus_hint_ascend", "Ascend"), inkInputHintHoldIndicationType.Hold, 1);
        this.PushHudHint(n"Dodge", this.GetLoc(n"icarus_hint_descend", "Descend (x2 Cut Flight)"), inkInputHintHoldIndicationType.Hold, 2);
        this.PushHudHint(n"ToggleSprint", this.GetLoc(n"icarus_hint_cruise", "3D Cruise"), inkInputHintHoldIndicationType.Press, 3);
        this.PushHudHint(n"CallVehicle", this.GetCameraHintLabel(), inkInputHintHoldIndicationType.Press, 4);
        if this.IsArmCannonEquipped(this.GetLocalPlayer()) {
            this.PushHudHint(n"UseCombatGadget", this.GetLoc(n"icarus_hint_armcannon", "EMP Cannon (Hold: 5x Burst)"), inkInputHintHoldIndicationType.Press, 5);
        }
        this.m_hudHintsVisible = true;
    }

    public final func HideFlightHudHints() -> Void {
        this.HideHudHintsBySource(n"ProjectIcarusFlight");
        this.m_hudHintsVisible = false;
    }

    public final func IsAerialScopedWeapon(wpn: ref<WeaponObject>) -> Bool {
        return IsDefined(wpn) && this.IsAerialWeaponItem(wpn.GetItemID()) && wpn.HasScope();
    }

    public final func GetAerialScopeZoomStep() -> Int32 {
        return this.m_scopeZoomStep;
    }

    public final func GetAerialScopeZoomValue() -> Float {
        switch this.m_scopeZoomStep {
            case 0: return 2.50;
            case 1: return 5.00;
            case 2: return 8.00;
            case 3: return 11.00;
            default: return 5.00;
        }
    }

    public final func GetAerialScopeZoomLabel() -> String {
        switch this.m_scopeZoomStep {
            case 0: return "2.5x";
            case 1: return "5.0x";
            case 2: return "8.0x";
            case 3: return "11.0x";
            default: return "5.0x";
        }
    }

    public final func StepAerialScopeZoom(delta: Int32) -> Bool {
        let nextStep: Int32 = Clamp(this.m_scopeZoomStep + delta, 0, 3);
        if nextStep == this.m_scopeZoomStep {
            return false;
        }
        this.m_scopeZoomStep = nextStep;
        if this.m_isAerialScopeAiming {
            this.ShowOrRefreshScopeHudHints();
        }
        return true;
    }

    public final func IsAerialScopeAiming() -> Bool {
        return this.m_isAerialScopeAiming;
    }

    public final func OnAerialScopeAimEnter() -> Void {
        this.m_isAerialScopeAiming = true;
        this.ShowOrRefreshScopeHudHints();
    }

    public final func OnAerialScopeAimExit() -> Void {
        this.m_isAerialScopeAiming = false;
        this.HideScopeHudHints();
    }

    private final func ShowOrRefreshScopeHudHints() -> Void {
        if this.m_scopeHudHintsVisible {
            this.HideScopeHudHints();
        }
        let zoomInLabel: String = this.GetLoc(n"icarus_hint_zoom_in", "Zoom +") + " (" + this.GetAerialScopeZoomLabel() + ")";
        this.PushHudHintWithSource(n"ProjectIcarusScope", n"ZoomIn", zoomInLabel, inkInputHintHoldIndicationType.Press, 10);
        this.PushHudHintWithSource(n"ProjectIcarusScope", n"ZoomOut", this.GetLoc(n"icarus_hint_zoom_out", "Zoom -"), inkInputHintHoldIndicationType.Press, 11);
        this.m_scopeHudHintsVisible = true;
    }

    public final func HideScopeHudHints() -> Void {
        this.HideHudHintsBySource(n"ProjectIcarusScope");
        this.m_scopeHudHintsVisible = false;
    }

    private final func ToggleEntityVisuals(ent: ref<Entity>, visible: Bool) -> Int32 {
        if !IsDefined(ent) {
            return 0;
        }
        let count: Int32 = 0;
        let comps: array<ref<IComponent>> = ent.GetComponents();
        let i: Int32 = 0;
        while i < ArraySize(comps) {
            let vc: ref<IVisualComponent> = comps[i] as IVisualComponent;
            if IsDefined(vc) {
                if visible {
                    vc.TemporaryHide(false);
                    vc.Toggle(true);
                } else {
                    vc.Toggle(false);
                    vc.TemporaryHide(true);
                }
                count += 1;
            }
            i += 1;
        }
        return count;
    }

    private final func SetActiveWeaponVisualsVisible(player: ref<PlayerPuppet>, visible: Bool) -> Void {
        if !IsDefined(player) {
            return;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return;
        }
        let wpn: ref<ItemObject> = ts.GetItemInSlot(player, t"AttachmentSlots.WeaponRight");
        if !IsDefined(wpn) {
            this.m_weaponVisualsHidden = false;
            this.m_hiddenWeaponEntityID = new EntityID();
            return;
        }
        let wpnID: EntityID = wpn.GetEntityID();
        if !visible && this.m_weaponVisualsHidden && Equals(this.m_hiddenWeaponEntityID, wpnID) {
            return;
        }
        if visible && !this.m_weaponVisualsHidden && Equals(this.m_hiddenWeaponEntityID, wpnID) {
            return;
        }

        this.ToggleEntityVisuals(wpn, visible);
        let partSlots: array<TweakDBID>;
        ArrayPush(partSlots, t"AttachmentSlots.Scope");
        ArrayPush(partSlots, t"AttachmentSlots.PowerModule");
        ArrayPush(partSlots, t"AttachmentSlots.Magazine");
        ArrayPush(partSlots, t"AttachmentSlots.MagazineEmpty");
        ArrayPush(partSlots, t"AttachmentSlots.Receiver");
        ArrayPush(partSlots, t"AttachmentSlots.Barrel");
        ArrayPush(partSlots, t"AttachmentSlots.Stock");
        ArrayPush(partSlots, t"AttachmentSlots.IronSight");
        ArrayPush(partSlots, t"AttachmentSlots.ScopeRail");
        let i: Int32 = 0;
        while i < ArraySize(partSlots) {
            let partObj: ref<ItemObject> = ts.GetItemInSlot(wpn, partSlots[i]);
            if IsDefined(partObj) {
                this.ToggleEntityVisuals(partObj, visible);
            }
            i += 1;
        }
        this.m_weaponVisualsHidden = !visible;
        this.m_hiddenWeaponEntityID = visible ? (new EntityID()) : wpnID;
    }

    private final func FindAerialSniperItemID(player: ref<PlayerPuppet>, out foundSlot: Int32) -> ItemID {
        foundSlot = -1;
        if !IsDefined(player) {
            return ItemID.None();
        }
        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        let pData: ref<EquipmentSystemPlayerData> = IsDefined(es) ? es.GetPlayerData(player) : null;
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        let targetTDBID: TweakDBID = t"Items.IcarusAerialCarbine";
        if IsDefined(pData) {
            let maxSlots: Int32 = pData.GetNumberOfSlots(gamedataEquipmentArea.Weapon);
            let i: Int32 = 0;
            while i < maxSlots {
                let existing: ItemID = pData.GetItemInEquipSlot(gamedataEquipmentArea.Weapon, i);
                if ItemID.IsValid(existing) && Equals(ItemID.GetTDBID(existing), targetTDBID) {
                    foundSlot = i;
                    return existing;
                }
                i += 1;
            }
            i = 0;
            while i < maxSlots {
                let existing: ItemID = pData.GetItemInEquipSlot(gamedataEquipmentArea.Weapon, i);
                if ItemID.IsValid(existing) && this.IsAerialWeaponItem(existing) {
                    foundSlot = i;
                    return existing;
                }
                i += 1;
            }
        }
        if IsDefined(ts) {
            let itemList: array<wref<gameItemData>>;
            if ts.GetItemList(player, itemList) {
                let j: Int32 = 0;
                while j < ArraySize(itemList) {
                    if IsDefined(itemList[j]) && Equals(ItemID.GetTDBID(itemList[j].GetID()), targetTDBID) {
                        return itemList[j].GetID();
                    }
                    j += 1;
                }
                j = 0;
                while j < ArraySize(itemList) {
                    if IsDefined(itemList[j]) && this.IsAerialWeaponItem(itemList[j].GetID()) {
                        return itemList[j].GetID();
                    }
                    j += 1;
                }
            }
        }
        return ItemID.None();
    }

    private final func DrawAerialSniperInstant(player: ref<PlayerPuppet>, now: Float) -> Void {
        if !IsDefined(player) || (now - this.m_lastDrawReqTime) < 0.85 {
            return;
        }
        let es: ref<EquipmentSystem> = EquipmentSystem.GetInstance(player);
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(es) || !IsDefined(ts) {
            return;
        }
        let foundSlot: Int32 = -1;
        let sniperID: ItemID = this.FindAerialSniperItemID(player, foundSlot);
        if !ItemID.IsValid(sniperID) {
            this.m_lastDrawReqTime = now;
            return;
        }

        this.m_pendingFlightEquipDone = true;
        this.m_drawGraceUntil = now + 1.50;
        if this.m_isFlying && this.m_cameraMode == 0 {
            this.m_armsAnimWeight = 0.0;
            this.ApplyFlightAnimFeature(player, this.m_flightPhase, 0.0, this.m_legsAnimWeight, 0.0);
        }

        let drawReq: ref<DrawItemRequest> = new DrawItemRequest();
        drawReq.owner = player;
        drawReq.itemID = sniperID;
        drawReq.equipAnimationType = gameEquipAnimationType.HACK_ForceInstantEquip;
        es.QueueRequest(drawReq);

        this.m_lastDrawReqTime = now;
    }

    public final func OnFlightDrawWeaponRequested(player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(player) {
            return;
        }
        if this.m_cameraMode > 0 {
            this.ApplyCameraMode(player, 0, false);
        }
        this.m_lastDrawReqTime = -10.0;
        this.DrawAerialSniperInstant(player, this.GetSimSeconds());
        this.SetActiveWeaponVisualsVisible(player, true);
    }

    private final func IsPlayerBodyProtectedComp(lowerName: String) -> Bool {
        if Equals(lowerName, "head_shadowmesh") || Equals(lowerName, "legs") || Equals(lowerName, "shoes")
            || Equals(lowerName, "shoe_lights") || Equals(lowerName, "torso") || Equals(lowerName, "q_blood_mesh_decal") {
            return true;
        }
        if StrFindFirst(lowerName, "a0_") == 0 || StrFindFirst(lowerName, "t0_") == 0 || StrFindFirst(lowerName, "n0_") == 0
            || StrFindFirst(lowerName, "l0_") == 0 || StrFindFirst(lowerName, "s0_") == 0 || StrFindFirst(lowerName, "g0_") == 0
            || StrFindFirst(lowerName, "q_") == 0 {
            return true;
        }
        return false;
    }

    private final func IsPlayerHeadVisualComp(comp: ref<IComponent>, lowerName: String) -> Bool {
        if this.IsPlayerBodyProtectedComp(lowerName) {
            return false;
        }
        if IsDefined(comp as entMorphTargetSkinnedMeshComponent) || IsDefined(comp as entCharacterCustomizationSkinnedMeshComponent) {
            return true;
        }
        if StrFindFirst(lowerName, "h0_") == 0 || StrFindFirst(lowerName, "hb_") == 0 || StrFindFirst(lowerName, "hh_") == 0
            || StrFindFirst(lowerName, "he_") == 0 || StrFindFirst(lowerName, "ht_") == 0 || StrFindFirst(lowerName, "hx_") == 0
            || StrFindFirst(lowerName, "i0_") == 0 {
            return true;
        }
        if StrContains(lowerName, "beard") || StrContains(lowerName, "hair") || StrContains(lowerName, "teeth")
            || StrContains(lowerName, "mouth") || StrContains(lowerName, "tongue") || StrContains(lowerName, "piercing")
            || StrContains(lowerName, "eyelash") || StrContains(lowerName, "eyebrow") || StrContains(lowerName, "face") {
            return true;
        }
        return false;
    }

    private final func SetPlayerHeadVisualsState(player: ref<PlayerPuppet>, visible: Bool, hideControllerInFpp: Bool) -> Int32 {
        if !IsDefined(player) {
            return 0;
        }
        let count: Int32 = 0;
        let comps: array<ref<IComponent>> = player.GetComponents();
        let i: Int32 = 0;
        while i < ArraySize(comps) {
            let headCtrl: ref<gameuiCharacterCustomizationHeadPartsController> = comps[i] as gameuiCharacterCustomizationHeadPartsController;
            if IsDefined(headCtrl) {
                headCtrl.isHiddenInFpp = hideControllerInFpp;
            }
            let vc: ref<IVisualComponent> = comps[i] as IVisualComponent;
            if IsDefined(vc) {
                let lowerName: String = StrLower(NameToString(vc.GetName()));
                if this.IsPlayerHeadVisualComp(vc, lowerName) {
                    if visible {
                        vc.TemporaryHide(false);
                        vc.Toggle(true);
                    } else {
                        vc.Toggle(false);
                        vc.TemporaryHide(true);
                    }
                    count += 1;
                }
            }
            i += 1;
        }
        return count;
    }

    private final func SetPlayerHeadVisualsVisible(player: ref<PlayerPuppet>, visible: Bool) -> Int32 {
        return this.SetPlayerHeadVisualsState(player, visible, !visible);
    }

    private final func IsAnyNativeTppActive(player: ref<PlayerPuppet>) -> Bool {
        if this.m_nativeTppActive {
            return true;
        }
        if !IsDefined(player) {
            return false;
        }
        let game: GameInstance = player.GetGame();
        let psmBB: ref<IBlackboard> = player.GetPlayerStateMachineBlackboard();
        if IsDefined(psmBB) && psmBB.GetBool(GetAllBlackboardDefs().PlayerStateMachine.IsVehicleInTPP) {
            return true;
        }
        let bbSys: ref<BlackboardSystem> = GameInstance.GetBlackboardSystem(game);
        if IsDefined(bbSys) {
            let uiVehBB: ref<IBlackboard> = bbSys.Get(GetAllBlackboardDefs().UI_ActiveVehicleData);
            if IsDefined(uiVehBB) && uiVehBB.GetBool(GetAllBlackboardDefs().UI_ActiveVehicleData.IsTPPCameraOn) {
                return true;
            }
        }
        let photoSys: ref<PhotoModeSystem> = GameInstance.GetPhotoModeSystem(game);
        if IsDefined(photoSys) && photoSys.IsPhotoModeActive() {
            return true;
        }
        let veh: wref<VehicleObject>;
        if VehicleComponent.GetVehicle(game, player, veh) && IsDefined(veh) {
            let camMgr: ref<VehicleCameraManager> = veh.GetCameraManager();
            if IsDefined(camMgr) && camMgr.IsTPPActive() {
                return true;
            }
        }
        return false;
    }

    private final func RestorePlayerHeadForNativeTpp(player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(player) || this.m_isFlying {
            return;
        }
        this.SetPlayerHeadVisualsState(player, true, true);
        this.m_headVisualsHiddenByIcarus = false;
    }

    public final func OnNativeTppChanged(player: ref<PlayerPuppet>, isNativeTpp: Bool) -> Void {
        if !IsDefined(player) {
            return;
        }
        this.m_nativeTppActive = isNativeTpp;
        if isNativeTpp {
            if !this.m_isFlying {
                this.m_pendingHeadRestore = false;
                let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
                if IsDefined(ts) {
                    let slotID: TweakDBID = t"AttachmentSlots.IcarusHead";
                    let headObj: ref<ItemObject> = ts.GetItemInSlot(player, slotID);
                    if IsDefined(headObj) {
                        let curTDBID: TweakDBID = ItemID.GetTDBID(headObj.GetItemID());
                        if Equals(curTDBID, t"Items.IcarusFppHead") || Equals(curTDBID, t"Items.IcarusTppHead") {
                            this.ToggleEntityVisuals(headObj, false);
                            ts.RemoveItemFromSlot(player, slotID, true);
                        }
                    }
                }
                if this.m_headVisualsHiddenByIcarus || this.m_hadTppFlightThisSession {
                    this.RestorePlayerHeadForNativeTpp(player);
                }
            }
        } else {
            if this.m_hadTppFlightThisSession && !this.m_isFlying && !this.IsAnyNativeTppActive(player) {
                this.SetPlayerHeadVisualsVisible(player, false);
                this.m_headVisualsHiddenByIcarus = true;
            }
        }
    }

    public final func RestoreFPPCamera(player: ref<PlayerPuppet>) -> Void {
        this.m_cameraMode = 0;
        this.m_isAdsOverride = false;
        this.m_stowedSniperForTpp = false;
        this.m_stowGraceUntil = -10.0;
        this.m_adsReleaseGraceUntil = -10.0;
        this.m_currentCamDist = 0.0;
        this.m_camSideOffset = 0.0;
        this.m_animWeight = 0.0;
        this.m_legsAnimWeight = 0.0;
        this.m_armsAnimWeight = 0.0;
        if IsDefined(player) {
            this.SetActiveWeaponVisualsVisible(player, true);
            this.ApplyFlightAnimFeature(player, 0, 0.0, 0.0, 0.0);
            let camComp: ref<FPPCameraComponent> = player.GetFPPCameraComponent();
            if IsDefined(camComp) {
                camComp.SetLocalPosition(new Vector4(0.0, 0.0, 0.0, 0.0));
                if this.m_fovOverridden && this.m_baseFovSaved {
                    camComp.SetFOV(this.m_baseFov);
                }
            }
            this.m_fovOverridden = false;
            this.SetTppHeadEnabled(player, false);
        } else {
            this.m_weaponVisualsHidden = false;
            this.m_hiddenWeaponEntityID = new EntityID();
        }
    }

    private final func OverrideDynamicAppearanceAttr(app: String, attrName: String, value: String) -> String {
        if !StrContains(app, "!") {
            return app;
        }
        let attr: String = attrName + "=";
        let base: String;
        let dynamic: String;
        StrSplitFirst(app, "!", base, dynamic);
        let variant: String = dynamic;
        let hash: String = "";
        if StrContains(dynamic, "%") {
            StrSplitFirst(dynamic, "%", variant, hash);
        }
        let parts: array<String> = StrSplit(variant, "+", false);
        let n: Int32 = ArraySize(parts);
        let i: Int32 = 0;
        while i < n {
            if StrFindFirst(parts[i], attr) == 0 {
                parts[i] = attr + value;
                break;
            }
            i += 1;
        }
        if i >= n {
            ArrayPush(parts, attr + value);
            n += 1;
        }
        let joined: String = parts[0];
        i = 1;
        while i < n {
            joined += "+" + parts[i];
            i += 1;
        }
        if StrLen(hash) > 0 {
            joined += "%" + hash;
        }
        return base + "!" + joined;
    }

    private final func ConvertAppearanceNameToTppStr(app: String) -> String {
        if StrContains(app, "!") {
            return this.OverrideDynamicAppearanceAttr(app, "camera", "tpp");
        }
        return StrReplace(app, "&FPP", "&TPP");
    }

    private final func SetHeadgearTppEnabled(player: ref<PlayerPuppet>, enable: Bool) -> Void {
        if !IsDefined(player) {
            return;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return;
        }
        if !enable {
            let i: Int32 = ArraySize(this.m_tppSwappedItems) - 1;
            while i >= 0 {
                let itemID: ItemID = this.m_tppSwappedItems[i];
                let origApp: CName = this.m_tppSwappedOrigApps[i];
                if ItemID.IsValid(itemID) {
                    if NotEquals(origApp, n"") && NotEquals(origApp, n"None") {
                        ts.ChangeItemAppearanceByName(player, itemID, origApp);
                    } else {
                        ts.ResetItemAppearance(player, itemID);
                    }
                }
                i -= 1;
            }
            ArrayClear(this.m_tppSwappedSlots);
            ArrayClear(this.m_tppSwappedItems);
            ArrayClear(this.m_tppSwappedOrigApps);
            return;
        }

        // Restaurar cualquier cambio previo antes de evaluar los slots actuales
        if ArraySize(this.m_tppSwappedItems) > 0 {
            this.SetHeadgearTppEnabled(player, false);
        }

        let slots: array<TweakDBID>;
        ArrayPush(slots, t"AttachmentSlots.Head");
        ArrayPush(slots, t"AttachmentSlots.Eyes");
        ArrayPush(slots, t"AttachmentSlots.Face");
        ArrayPush(slots, t"AttachmentSlots.Outfit");

        let sIdx: Int32 = 0;
        while sIdx < ArraySize(slots) {
            let slotID: TweakDBID = slots[sIdx];
            let obj: ref<ItemObject> = ts.GetItemInSlot(player, slotID);
            if IsDefined(obj) {
                let itemID: ItemID = obj.GetItemID();
                if ItemID.IsValid(itemID) {
                    let origApp: CName = ts.GetItemAppearance(player, itemID);
                    let origStr: String = NameToString(origApp);
                    if NotEquals(origStr, "") && NotEquals(origStr, "None") {
                        let tppStr: String = this.ConvertAppearanceNameToTppStr(origStr);
                        if NotEquals(tppStr, origStr) && NotEquals(tppStr, "") {
                            ArrayPush(this.m_tppSwappedSlots, slotID);
                            ArrayPush(this.m_tppSwappedItems, itemID);
                            ArrayPush(this.m_tppSwappedOrigApps, origApp);
                            ts.ChangeItemAppearanceByName(player, itemID, StringToName(tppStr));
                        }
                    }
                }
            }
            sIdx += 1;
        }
    }

    private final func SetTppHeadEnabled(player: ref<PlayerPuppet>, enable: Bool) -> Void {
        if !IsDefined(player) {
            return;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return;
        }
        let slotID: TweakDBID = t"AttachmentSlots.IcarusHead";
        let tppID: ItemID = ItemID.FromTDBID(t"Items.IcarusTppHead");
        let fppID: ItemID = ItemID.FromTDBID(t"Items.IcarusFppHead");
        if enable {
            this.m_pendingHeadRestore = false;
            if !this.m_tppHeadActive {
                if !ts.IsSlotEmpty(player, slotID) {
                    let existingObj: ref<ItemObject> = ts.GetItemInSlot(player, slotID);
                    if IsDefined(existingObj) {
                        let existingTDBID: TweakDBID = ItemID.GetTDBID(existingObj.GetItemID());
                        if !Equals(existingTDBID, t"Items.IcarusTppHead") && !Equals(existingTDBID, t"Items.IcarusFppHead") {
                            this.m_savedFppHeadItemID = existingObj.GetItemID();
                        }
                    }
                    ts.RemoveItemFromSlot(player, slotID, true);
                }
                let shownPlayer: Int32 = this.SetPlayerHeadVisualsVisible(player, true);
                this.m_hadTppFlightThisSession = true;
                this.m_headVisualsHiddenByIcarus = false;
                if !ts.HasItem(player, tppID) {
                    ts.GiveItem(player, tppID, 1);
                    this.m_gaveTempTppHead = true;
                } else {
                    this.m_gaveTempTppHead = false;
                }
                let addOk: Bool = ts.AddItemToSlot(player, slotID, tppID, true);
                if !addOk {
                    addOk = ts.ChangeItemToSlot(player, slotID, tppID);
                }
                this.m_activeTppHeadItemID = tppID;
                this.m_tppHeadActive = true;
                this.m_pendingHeadAttach = !addOk;
                this.m_headAttachReqTime = this.GetSimSeconds();
            }
            this.SetHeadgearTppEnabled(player, true);
        } else {
            this.m_pendingHeadAttach = false;
            this.SetHeadgearTppEnabled(player, false);
            let curHeadObj: ref<ItemObject> = ts.GetItemInSlot(player, slotID);
            let hasIcarusHead: Bool = IsDefined(curHeadObj) && (Equals(ItemID.GetTDBID(curHeadObj.GetItemID()), t"Items.IcarusTppHead") || Equals(ItemID.GetTDBID(curHeadObj.GetItemID()), t"Items.IcarusFppHead"));
            if this.m_tppHeadActive || hasIcarusHead {
                if IsDefined(curHeadObj) {
                    this.ToggleEntityVisuals(curHeadObj, false);
                }
                ts.RemoveItemFromSlot(player, slotID, true);
                if !ts.HasItem(player, fppID) {
                    ts.GiveItem(player, fppID, 1);
                }
                let fppOk: Bool = ts.AddItemToSlot(player, slotID, fppID, true);
                if !fppOk {
                    ts.ChangeItemToSlot(player, slotID, fppID);
                }
                if !this.IsAnyNativeTppActive(player) {
                    this.SetPlayerHeadVisualsVisible(player, false);
                    this.m_headVisualsHiddenByIcarus = true;
                }
                this.m_tppHeadActive = false;
                this.m_pendingHeadRestore = true;
                this.m_headRestoreReqTime = this.GetSimSeconds();
                let cb: ref<IcarusRestoreHeadCallback> = new IcarusRestoreHeadCallback();
                cb.m_sys = this;
                GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, 0.06, false);
            }
        }
    }

    public final func ExecuteDeferredHeadRestore() -> Void {
        let player: ref<PlayerPuppet> = this.GetLocalPlayer();
        if !IsDefined(player) || !this.m_pendingHeadRestore || this.m_tppHeadActive {
            this.m_pendingHeadRestore = false;
            return;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !this.IsAnyNativeTppActive(player) {
            this.SetPlayerHeadVisualsVisible(player, false);
            this.m_headVisualsHiddenByIcarus = true;
        } else {
            this.RestorePlayerHeadForNativeTpp(player);
        }
        if IsDefined(ts) {
            let slotID: TweakDBID = t"AttachmentSlots.IcarusHead";
            if !ts.IsSlotEmpty(player, slotID) {
                let headObj: ref<ItemObject> = ts.GetItemInSlot(player, slotID);
                if IsDefined(headObj) {
                    let curTDBID: TweakDBID = ItemID.GetTDBID(headObj.GetItemID());
                    if Equals(curTDBID, t"Items.IcarusFppHead") || Equals(curTDBID, t"Items.IcarusTppHead") {
                        this.ToggleEntityVisuals(headObj, false);
                        ts.RemoveItemFromSlot(player, slotID, true);
                    }
                }
            }
            if ItemID.IsValid(this.m_savedFppHeadItemID) && ts.IsSlotEmpty(player, slotID) {
                ts.AddItemToSlot(player, slotID, this.m_savedFppHeadItemID, true);
            }
        }
        this.m_pendingHeadRestore = false;
        this.m_gaveTempTppHead = false;
        this.m_savedFppHeadItemID = ItemID.None();
        this.m_activeTppHeadItemID = ItemID.None();
    }

    private final func TickPendingHeadAttach(player: ref<PlayerPuppet>) -> Void {
        if !IsDefined(player) {
            return;
        }
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            this.m_pendingHeadAttach = false;
            this.m_pendingHeadRestore = false;
            return;
        }
        let slotID: TweakDBID = t"AttachmentSlots.IcarusHead";
        let now: Float = this.GetSimSeconds();
        if this.m_pendingHeadRestore {
            let isEmptyRes: Bool = ts.IsSlotEmpty(player, slotID);
            if isEmptyRes || (now - this.m_headRestoreReqTime) >= 0.08 {
                this.ExecuteDeferredHeadRestore();
            }
            return;
        }
        if !this.m_pendingHeadAttach {
            return;
        }
        let isEmpty: Bool = ts.IsSlotEmpty(player, slotID);
        let elapsed: Float = now - this.m_headAttachReqTime;
        if !isEmpty && elapsed < 0.08 {
            return;
        }
        this.m_pendingHeadAttach = false;
        let addOk: Bool = ts.AddItemToSlot(player, slotID, this.m_activeTppHeadItemID, true);
        if !addOk {
            ts.ChangeItemToSlot(player, slotID, this.m_activeTppHeadItemID);
        }
    }

    public final func OnFlightEquipCycleInitEntered(player: ref<PlayerPuppet>, item: ItemID, placementSlot: TweakDBID) -> Void {
        if !IsDefined(player) || !ItemID.IsValid(item) || !this.IsAerialWeaponItem(item) {
            return;
        }
        let slotID: TweakDBID = TDBID.IsValid(placementSlot) ? placementSlot : t"AttachmentSlots.WeaponRight";
        this.m_pendingFlightEquipItem = item;
        this.m_pendingFlightEquipSlot = slotID;
        this.m_pendingFlightEquipAt = this.GetSimSeconds();
        this.m_pendingFlightEquipDone = false;
    }

    private final func TickPendingFlightEquip(player: ref<PlayerPuppet>, now: Float) -> Void {
        if this.m_pendingFlightEquipDone || !ItemID.IsValid(this.m_pendingFlightEquipItem) || (now - this.m_pendingFlightEquipAt) < 0.04 {
            return;
        }
        this.m_pendingFlightEquipDone = true;
        let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(this.GetGameInstance());
        if !IsDefined(ts) {
            return;
        }
        let slotID: TweakDBID = this.m_pendingFlightEquipSlot;
        let item: ItemID = this.m_pendingFlightEquipItem;
        let curObj: ref<ItemObject> = ts.GetItemInSlot(player, slotID);
        let spNow: Bool = ts.IsSlotSpawningAnyItem(player, slotID);
        let emptyNow: Bool = ts.IsSlotEmpty(player, slotID);
        if !IsDefined(curObj) && !spNow {
            if !emptyNow {
                ts.RemoveItemFromSlot(player, slotID, true);
            }
            let addOk: Bool = ts.AddItemToSlot(player, slotID, item, true, null, ERenderingPlane.RPl_Weapon, false, true);
            if !addOk {
                ts.SetActiveItemInSlot(player, slotID, item);
                ts.EquipActiveItemInSlot(player, slotID, true);
            }
        }
    }

    private final func UpdateFlightCamera(dt: Float, player: ref<PlayerPuppet>, moveX: Float, isAiming: Bool) -> Void {
        this.TickPendingHeadAttach(player);

        let camComp: ref<FPPCameraComponent> = player.GetFPPCameraComponent();
        if !IsDefined(camComp) {
            return;
        }

        // Durante ADS telescópico dejamos el FOV y la cámara 1P 100% libres para la mira
        if isAiming {
            if this.m_fovOverridden && this.m_baseFovSaved {
                camComp.SetFOV(this.m_baseFov);
                this.m_fovOverridden = false;
            }
            if this.m_currentCamDist > 0.01 {
                this.m_currentCamDist = 0.0;
                this.m_camSideOffset = 0.0;
                camComp.SetLocalPosition(new Vector4(0.0, 0.0, 0.0, 0.0));
            }
            return;
        }

        // FOV sutil dinámico exclusivamente en crucero 3P (en 1P no tocamos SetFOV para respetar el zoom de la mira)
        if this.m_cameraMode > 0 && (this.m_isCruising || this.m_fovOverridden) {
            if this.m_baseFovSaved {
                let speedNorm: Float = ClampF((this.m_lastSpeed - this.m_hoverSpeed) / MaxF(this.m_cruiseSpeed - this.m_hoverSpeed, 1.0), 0.0, 1.0);
                let targetFov: Float = this.m_isCruising ? (this.m_baseFov + (speedNorm * 10.0)) : this.m_baseFov;
                let curFov: Float = camComp.GetFOV();
                if curFov >= 30.0 && curFov <= 130.0 {
                    let nextFov: Float = curFov + ((targetFov - curFov) * ClampF(dt * 5.0, 0.0, 1.0));
                    camComp.SetFOV(nextFov);
                    this.m_fovOverridden = this.m_isCruising || AbsF(nextFov - this.m_baseFov) > 0.15;
                    if !this.m_fovOverridden {
                        camComp.SetFOV(this.m_baseFov);
                    }
                }
            }
        } else if this.m_fovOverridden && this.m_baseFovSaved {
            camComp.SetFOV(this.m_baseFov);
            this.m_fovOverridden = false;
        }

        if this.m_cameraMode <= 0 {
            if this.m_currentCamDist > 0.01 {
                this.m_currentCamDist = 0.0;
                this.m_camSideOffset = 0.0;
                camComp.SetLocalPosition(new Vector4(0.0, 0.0, 0.0, 0.0));
            }
            return;
        }

        let desiredDist: Float = this.GetTargetCameraDistance(this.m_cameraMode);
        let camFwd: Vector4 = Matrix.GetDirectionVector(camComp.GetLocalToWorld());
        let headPos: Vector4 = player.GetWorldPosition() + new Vector4(0.0, 0.0, 1.55, 0.0);
        let rayEnd: Vector4 = headPos - (camFwd * (desiredDist + 0.35));

        let safeDist: Float = desiredDist;
        let hitResult: TraceResult;
        if GameInstance.GetSpatialQueriesSystem(this.GetGameInstance()).SyncRaycastByCollisionGroup(headPos, rayEnd, n"Static", hitResult, true, false) && TraceResult.IsValid(hitResult) {
            let hitPos: Vector4 = new Vector4(hitResult.position.X, hitResult.position.Y, hitResult.position.Z, 1.0);
            let hitDist: Vector4 = hitPos - headPos;
            let distVal: Float = Vector4.Length(hitDist) - 0.30;
            safeDist = ClampF(distVal, 0.65, desiredDist);
        }

        let camAlpha: Float = ClampF(dt * 10.0, 0.0, 1.0);
        this.m_currentCamDist = this.m_currentCamDist + ((safeDist - this.m_currentCamDist) * camAlpha);
        let targetSide: Float = ClampF(moveX * 0.28, -0.28, 0.28);
        this.m_camSideOffset = this.m_camSideOffset + ((targetSide - this.m_camSideOffset) * ClampF(dt * 6.0, 0.0, 1.0));
        let targetZOff: Float = (this.m_isCruising || this.m_flightPhase == 5) ? 0.68 : 0.40;
        camComp.SetLocalPosition(new Vector4(this.m_camSideOffset, -this.m_currentCamDist, targetZOff, 0.0));
    }

    // -------------------------------------------------------------------------
    // Getters / Setters para ajuste fino desde CET
    // -------------------------------------------------------------------------

    public final func GetAscentSpeed() -> Float { return this.m_ascentSpeed; }
    public final func SetAscentSpeed(v: Float) -> Void { this.m_ascentSpeed = ClampF(v, 2.0, 25.0); }

    public final func GetDescentSpeed() -> Float { return this.m_descentSpeed; }
    public final func SetDescentSpeed(v: Float) -> Void { this.m_descentSpeed = ClampF(v, 2.0, 25.0); }

    public final func GetHoverSpeed() -> Float { return this.m_hoverSpeed; }
    public final func SetHoverSpeed(v: Float) -> Void { this.m_hoverSpeed = ClampF(v, 3.0, 35.0); }

    public final func GetCruiseSpeed() -> Float { return this.m_cruiseSpeed; }
    public final func SetCruiseSpeed(v: Float) -> Void { this.m_cruiseSpeed = ClampF(v, 10.0, 65.0); }

    public final func GetTppDistClose() -> Float { return this.m_tppDistClose; }
    public final func SetTppDistClose(v: Float) -> Void { this.m_tppDistClose = ClampF(v, 1.2, 4.5); }

    public final func GetTppDistMid() -> Float { return this.m_tppDistMid; }
    public final func SetTppDistMid(v: Float) -> Void { this.m_tppDistMid = ClampF(v, 2.0, 7.0); }

    public final func GetTppDistFar() -> Float { return this.m_tppDistFar; }
    public final func SetTppDistFar(v: Float) -> Void { this.m_tppDistFar = ClampF(v, 3.0, 10.0); }
}

public class IcarusRestoreHeadCallback extends DelayCallback {
    public let m_sys: wref<ProjectIcarusSystem>;

    public func Call() -> Void {
        if IsDefined(this.m_sys) {
            this.m_sys.ExecuteDeferredHeadRestore();
        }
    }
}

public class IcarusAssignArmHotkeyCallback extends DelayCallback {
    public let m_sys: wref<ProjectIcarusSystem>;

    public func Call() -> Void {
        if IsDefined(this.m_sys) {
            this.m_sys.EnsureArmCannonHotkey();
        }
    }
}

// =============================================================================
// Hooks en PlayerStateMachine (LocomotionAir) y PlayerPuppet
// =============================================================================

@wrapMethod(LocomotionTransition)
public func SetLocomotionParameters(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> ref<LocomotionParameters> {
    let params: ref<LocomotionParameters> = wrappedMethod(stateContext, scriptInterface);
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) && IsDefined(params) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            params.SetUpwardsGravity(0.0);
            params.SetDownwardsGravity(0.0);
            params.SetIgnoreSlope(true);
        }
    }
    return params;
}

@wrapMethod(LocomotionAirEvents)
protected func OnUpdate(timeDelta: Float, stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(timeDelta, stateContext, scriptInterface);
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if !IsDefined(player) {
        return;
    }
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
    if !IsDefined(sys) {
        return;
    }
    let curVel: Vector4 = DefaultTransition.GetLinearVelocity(scriptInterface);
    let baseLocoParams: ref<LocomotionParameters> = new LocomotionParameters();
    this.GetStateDefaultLocomotionParameters(baseLocoParams);
    sys.UpdateFlightPhysics(timeDelta, stateContext, scriptInterface, player, curVel, baseLocoParams);
    sys.ClampSafeLandingState(stateContext, scriptInterface, player);
    if sys.IsFlightActive() {
        this.StopEffect(scriptInterface, n"falling");
        GameObject.StopSoundEvent(player, n"lcm_falling_wind_loop");
    }
}

@wrapMethod(LocomotionAirEvents)
public func OnExit(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) {
            sys.OnAirStateExit(player, scriptInterface.IsOnGround());
        }
    }
    wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(FallDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsHotkeyLaunchQueued() && sys.CanEngageFlight(player) {
            return true;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(LocomotionAirDecisions)
protected const func ToRegularLand(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) {
            if sys.IsFlightActive() {
                if !this.IsTouchingGround(scriptInterface) || !sys.ShouldAutoLand() {
                    return false;
                }
                sys.StopFlight(player, true);
                return true;
            }
            if sys.IsLandingProtectedFor(player) {
                if this.IsTouchingGround(scriptInterface) && (this.GetVerticalSpeed(scriptInterface) <= 0.0) {
                    if stateContext.GetIntParameter(n"LandingType", true) != EnumInt(LandingType.Superhero) {
                        return true;
                    }
                }
            }
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(LocomotionAirDecisions)
protected const func ToHardLand(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsLandingProtectedFor(player) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(LocomotionAirDecisions)
protected const func ToVeryHardLand(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsLandingProtectedFor(player) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(LocomotionAirDecisions)
protected const func ToDeathLand(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsLandingProtectedFor(player) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(LocomotionAirDecisions)
protected final const func ToSuperheroLand(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsPostFlightProtected() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(SuperheroFallDecisions)
protected const func ToDeathLand(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsLandingProtectedFor(player) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(ClimbDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(ChargeJumpDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(DoubleJumpDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(HoverJumpDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(AirThrustersDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(AirHoverDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(DodgeAirDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(VehicleWheelDecisions)
protected const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && (sys.IsFlightActive() || sys.IsCallVehicleBlocked()) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(DefaultTransition)
protected final const func CheckGenericEquipItemConditions(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let res: Bool = wrappedMethod(stateContext, scriptInterface);
    if res {
        return true;
    }
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            let vehicleState: CName = stateContext.GetStateMachineCurrentState(n"Vehicle");
            return scriptInterface.localBlackboard.GetInt(GetAllBlackboardDefs().PlayerStateMachine.HighLevel) < 5
                && !stateContext.IsStateActive(n"Locomotion", n"vault")
                && (!this.IsEmptyHandsForced(stateContext, scriptInterface) || this.HasActiveConsumable(scriptInterface))
                && !this.IsInItemWheelState(stateContext)
                && !this.IsInFocusMode(scriptInterface)
                && NotEquals(vehicleState, n"idle")
                && NotEquals(vehicleState, n"entering")
                && NotEquals(vehicleState, n"exiting")
                && NotEquals(vehicleState, n"switchSeats");
        }
    }
    return false;
}

@wrapMethod(EquipmentBaseTransition)
protected final const func CanProcessEquip(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let res: Bool = wrappedMethod(stateContext, scriptInterface);
    if res {
        return true;
    }
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return !this.IsPlayerInAnyMenu(scriptInterface);
        }
    }
    return false;
}

@wrapMethod(UnequippedWaitingForExternalFactorsDecisions)
protected final const func ExitCondition(stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let res: Bool = wrappedMethod(stateContext, scriptInterface);
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) && Equals(this.stateMachineInstanceData.referenceName, n"RightHand") {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            if !res && !this.IsPlayerInAnyMenu(scriptInterface) && ItemID.IsValid(this.GetSlotActiveItem(scriptInterface, this.stateMachineInstanceData)) {
                return true;
            }
        }
    }
    return res;
}

@wrapMethod(EquipCycleInitEvents)
protected func OnEnter(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(stateContext, scriptInterface);
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) && Equals(this.stateMachineInstanceData.referenceName, n"RightHand") {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            let item: ItemID = this.GetSlotActiveItem(scriptInterface, this.stateMachineInstanceData);
            let placementSlot: TweakDBID = EquipmentSystem.GetPlacementSlot(item, false);
            sys.OnFlightEquipCycleInitEntered(player, item, placementSlot);
        }
    }
}

@wrapMethod(EmptyHandsDecisions)
protected final const func EnterCondition(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let res: Bool = wrappedMethod(stateContext, scriptInterface);
    if res {
        return true;
    }
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            return !DefaultTransition.HasRightWeaponEquipped(scriptInterface);
        }
    }
    return false;
}

@addField(PlayerPuppet) private let m_icarusVehTppCbId: ref<CallbackHandle>;
@addField(PlayerPuppet) private let m_icarusUiVehTppCbId: ref<CallbackHandle>;

@wrapMethod(PlayerPuppet)
protected cb func OnGameAttached() -> Bool {
    let res: Bool = wrappedMethod();
    this.RegisterInputListener(this, n"Dive");
    this.RegisterInputListener(this, n"Dodge");
    this.RegisterInputListener(this, n"Crouch");
    this.RegisterInputListener(this, n"ToggleCrouch");
    this.RegisterInputListener(this, n"FastForward_Hold");
    this.RegisterInputListener(this, n"SceneFastForward");
    this.RegisterInputListener(this, n"ToggleSprint");
    this.RegisterInputListener(this, n"SwitchItem");
    this.RegisterInputListener(this, n"HolsterWeapon");
    this.RegisterInputListener(this, n"NextWeapon");
    this.RegisterInputListener(this, n"PreviousWeapon");
    let psmBB: ref<IBlackboard> = this.GetPlayerStateMachineBlackboard();
    if IsDefined(psmBB) {
        this.m_icarusVehTppCbId = psmBB.RegisterListenerBool(GetAllBlackboardDefs().PlayerStateMachine.IsVehicleInTPP, this, n"OnIcarusVehicleInTPPChanged", true);
    }
    let bbSys: ref<BlackboardSystem> = GameInstance.GetBlackboardSystem(this.GetGame());
    if IsDefined(bbSys) {
        let uiVehBB: ref<IBlackboard> = bbSys.Get(GetAllBlackboardDefs().UI_ActiveVehicleData);
        if IsDefined(uiVehBB) {
            this.m_icarusUiVehTppCbId = uiVehBB.RegisterListenerBool(GetAllBlackboardDefs().UI_ActiveVehicleData.IsTPPCameraOn, this, n"OnIcarusActiveVehicleCameraChanged", true);
        }
    }
    return res;
}

@addMethod(PlayerPuppet)
protected cb func OnIcarusVehicleInTPPChanged(value: Bool) -> Bool {
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(this.GetGame());
    if IsDefined(sys) {
        sys.OnNativeTppChanged(this, value);
    }
    return true;
}

@addMethod(PlayerPuppet)
protected cb func OnIcarusActiveVehicleCameraChanged(value: Bool) -> Bool {
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(this.GetGame());
    if IsDefined(sys) {
        sys.OnNativeTppChanged(this, value);
    }
    return true;
}

// Dedicated ScriptableComponent + Codeware Entity/Assemble service so Project Icarus
// NEVER uses @addMethod(PlayerPuppet) on vanilla TPP event callbacks (zero collision
// with TrueFirstPersonCamera, Immersive First Person, or any other camera/TPP mod).
public class IcarusTppEventListenerComponent extends ScriptableComponent {
    protected cb func OnActivateTPPRepresentationEvent(evt: ref<ActivateTPPRepresentationEvent>) -> Bool {
        let player: ref<PlayerPuppet> = this.GetOwner() as PlayerPuppet;
        if IsDefined(player) {
            let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
            if IsDefined(sys) {
                sys.OnNativeTppChanged(player, true);
            }
        }
        return false;
    }

    protected cb func OnFinalizeActivationTPPRepresentationEvent(evt: ref<FinalizeActivationTPPRepresentationEvent>) -> Bool {
        let player: ref<PlayerPuppet> = this.GetOwner() as PlayerPuppet;
        if IsDefined(player) {
            let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
            if IsDefined(sys) {
                sys.OnNativeTppChanged(player, true);
            }
        }
        return false;
    }

    protected cb func OnDeactivateTPPRepresentationEvent(evt: ref<DeactivateTPPRepresentationEvent>) -> Bool {
        let player: ref<PlayerPuppet> = this.GetOwner() as PlayerPuppet;
        if IsDefined(player) {
            let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
            if IsDefined(sys) {
                sys.OnNativeTppChanged(player, false);
            }
        }
        return false;
    }
}

public class IcarusTppBridgeService extends ScriptableService {
    private cb func OnLoad() -> Void {
        let cbSys: ref<CallbackSystem> = GameInstance.GetCallbackSystem();
        if IsDefined(cbSys) {
            cbSys.RegisterCallback(n"Entity/Assemble", this, n"OnPlayerAssemble")
                .AddTarget(EntityTarget.Type(n"PlayerPuppet"));
        }
    }

    private cb func OnPlayerAssemble(event: ref<EntityLifecycleEvent>) -> Void {
        let entity: ref<Entity> = event.GetEntity();
        if !IsDefined(entity) {
            return;
        }
        let comps: array<ref<IComponent>> = entity.GetComponents();
        let i: Int32 = 0;
        while i < ArraySize(comps) {
            if IsDefined(comps[i] as IcarusTppEventListenerComponent) {
                return;
            }
            i += 1;
        }
        let comp: ref<IcarusTppEventListenerComponent> = new IcarusTppEventListenerComponent();
        entity.AddComponent(comp);
    }
}

@wrapMethod(PlayerPuppet)
protected cb func OnMountingEvent(evt: ref<MountingEvent>) -> Bool {
    let res: Bool = wrappedMethod(evt);
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(this.GetGame());
    if IsDefined(sys) && IsDefined(this.m_mountedVehicle) {
        let camMgr: ref<VehicleCameraManager> = this.m_mountedVehicle.GetCameraManager();
        if IsDefined(camMgr) && camMgr.IsTPPActive() {
            sys.OnNativeTppChanged(this, true);
        }
    }
    return res;
}

@wrapMethod(PlayerPuppet)
protected cb func OnUnmountingEvent(evt: ref<UnmountingEvent>) -> Bool {
    let res: Bool = wrappedMethod(evt);
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(this.GetGame());
    if IsDefined(sys) {
        sys.OnNativeTppChanged(this, false);
    }
    return res;
}

@wrapMethod(PlayerPuppet)
private final func ProcessCallVehicleAction(type: gameinputActionType) -> Void {
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(this.GetGame());
    if IsDefined(sys) && sys.IsCallVehicleBlocked() {
        return;
    }
    wrappedMethod(type);
}

@wrapMethod(PlayerPuppet)
protected cb func OnAction(action: ListenerAction, consumer: ListenerActionConsumer) -> Bool {
    let actionName: CName = ListenerAction.GetName(action);
    let actType: gameinputActionType = ListenerAction.GetType(action);
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(this.GetGame());

    if IsDefined(sys) {
        let isDown: Bool = !Equals(actType, gameinputActionType.BUTTON_RELEASED)
            && (Equals(actType, gameinputActionType.BUTTON_PRESSED)
                || Equals(actType, gameinputActionType.BUTTON_HOLD_COMPLETE)
                || ListenerAction.GetValue(action) > 0.0);

        if Equals(actionName, n"Dive") {
            sys.SetDescendKeyState(0, isDown);
            if ListenerAction.IsButtonJustPressed(action) {
                sys.NotifyDescendJustPressed();
            }
        } else if Equals(actionName, n"Dodge") {
            sys.SetDescendKeyState(1, isDown);
            if ListenerAction.IsButtonJustPressed(action) {
                sys.NotifyDescendJustPressed();
            }
        } else if Equals(actionName, n"Crouch") {
            sys.SetDescendKeyState(2, isDown);
            if ListenerAction.IsButtonJustPressed(action) {
                sys.NotifyDescendJustPressed();
            }
        } else if Equals(actionName, n"ToggleCrouch") {
            sys.SetDescendKeyState(3, isDown);
            if ListenerAction.IsButtonJustPressed(action) {
                sys.NotifyDescendJustPressed();
            }
        } else if Equals(actionName, n"FastForward_Hold") {
            sys.SetDescendKeyState(4, isDown);
            if ListenerAction.IsButtonJustPressed(action) {
                sys.NotifyDescendJustPressed();
            }
            if sys.IsFlightActive() {
                ListenerActionConsumer.Consume(consumer);
                return true;
            }
        } else if Equals(actionName, n"SceneFastForward") {
            sys.SetDescendKeyState(5, isDown);
            if ListenerAction.IsButtonJustPressed(action) {
                sys.NotifyDescendJustPressed();
            }
            if sys.IsFlightActive() {
                ListenerActionConsumer.Consume(consumer);
                return true;
            }
        } else if Equals(actionName, n"ToggleSprint") {
            if sys.IsFlightActive() && ListenerAction.IsButtonJustPressed(action) {
                sys.QueueCruiseToggle();
            }
        } else if Equals(actionName, n"SwitchItem") {
            if sys.IsFlightActive() {
                if ListenerAction.IsButtonJustPressed(action) {
                    sys.OnFlightSwitchItemPressed(this);
                }
                ListenerActionConsumer.Consume(consumer);
                ListenerActionConsumer.DontSendReleaseEvent(consumer);
                return true;
            }
        } else if Equals(actionName, n"HolsterWeapon") {
            if sys.IsFlightActive() {
                if ListenerAction.IsButtonJustPressed(action) {
                    sys.HolsterWeaponInFlight(this);
                }
                ListenerActionConsumer.Consume(consumer);
                ListenerActionConsumer.DontSendReleaseEvent(consumer);
                return true;
            }
        } else if Equals(actionName, n"NextWeapon") || Equals(actionName, n"PreviousWeapon") {
            if sys.IsFlightActive() {
                ListenerActionConsumer.Consume(consumer);
                return true;
            }
        } else if Equals(actionName, n"CallVehicle") && sys.IsCallVehicleBlocked() {
            if sys.IsFlightActive() && ListenerAction.IsButtonJustPressed(action) {
                sys.CycleCameraMode(this);
                ListenerActionConsumer.DontSendReleaseEvent(consumer);
            }
            return true;
        }
    }
    return wrappedMethod(action, consumer);
}

@wrapMethod(UpperBodyEventsTransition)
protected final func UpdateSwitchItem(timeDelta: Float, stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    let player: ref<PlayerPuppet> = scriptInterface.executionOwner as PlayerPuppet;
    if IsDefined(player) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            this.ResetEquipVars(stateContext);
            return false;
        }
    }
    return wrappedMethod(timeDelta, stateContext, scriptInterface);
}

@wrapMethod(EquipmentSystemPlayerData)
private final func DrawItem(itemToDraw: ItemID, drawAnimationType: gameEquipAnimationType) -> Void {
    let player: ref<PlayerPuppet> = this.m_owner as PlayerPuppet;
    if IsDefined(player) && ItemID.IsValid(itemToDraw) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            let slot: EquipmentManipulationRequestSlot = this.GetRequestSlotFromItemID(itemToDraw);
            if !sys.IsItemAllowedInFlight(itemToDraw, slot) {
                sys.NotifyWeaponRestrictedInFlight();
                return;
            }
        }
    }
    wrappedMethod(itemToDraw, drawAnimationType);
}

@wrapMethod(EquipmentSystemPlayerData)
private final func WeaponManipulation(request: ref<EquipmentSystemWeaponManipulationRequest>, item: ItemID, slot: EquipmentManipulationRequestSlot, opt isDual: Bool, opt tempEquipOverWeapon: Bool, opt dualWieldLoadoutEdit: Bool) -> Void {
    let player: ref<PlayerPuppet> = this.m_owner as PlayerPuppet;
    if IsDefined(player) && ItemID.IsValid(item) {
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(player.GetGame());
        if IsDefined(sys) && sys.IsFlightActive() {
            if !this.CheckCyberwareItemForActivatedAction(item) && !sys.IsItemAllowedInFlight(item, slot) {
                sys.NotifyWeaponRestrictedInFlight();
                return;
            }
        }
    }
    wrappedMethod(request, item, slot, isDual, tempEquipOverWeapon, dualWieldLoadoutEdit);
}

@wrapMethod(PlayerPuppet)
protected cb func OnDetach() -> Bool {
    let psmBB: ref<IBlackboard> = this.GetPlayerStateMachineBlackboard();
    if IsDefined(psmBB) && IsDefined(this.m_icarusVehTppCbId) {
        psmBB.UnregisterListenerBool(GetAllBlackboardDefs().PlayerStateMachine.IsVehicleInTPP, this.m_icarusVehTppCbId);
    }
    let bbSys: ref<BlackboardSystem> = GameInstance.GetBlackboardSystem(this.GetGame());
    if IsDefined(bbSys) && IsDefined(this.m_icarusUiVehTppCbId) {
        let uiVehBB: ref<IBlackboard> = bbSys.Get(GetAllBlackboardDefs().UI_ActiveVehicleData);
        if IsDefined(uiVehBB) {
            uiVehBB.UnregisterListenerBool(GetAllBlackboardDefs().UI_ActiveVehicleData.IsTPPCameraOn, this.m_icarusUiVehTppCbId);
        }
    }
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(this.GetGame());
    if IsDefined(sys) {
        sys.StopFlight(this, false);
        sys.RestoreFPPCamera(this);
    }
    return wrappedMethod();
}

// -----------------------------------------------------------------------------
// Mira telescópica variable (4 niveles: 2.5x / 5.0x / 8.0x / 11.0x) durante ADS
// -----------------------------------------------------------------------------

@wrapMethod(ZoomLevelAimDecisions)
public final const func ToScanZoomLevel(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    if !this.IsInVisionModeActiveState(stateContext, scriptInterface) {
        let rightWeapon: ref<WeaponObject> = DefaultTransition.GetRightActiveWeapon(scriptInterface);
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
        if IsDefined(sys) && sys.IsAerialScopedWeapon(rightWeapon) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(ZoomLevelAimDecisions)
public final const func ToZoomLevel3(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    if !this.IsInVisionModeActiveState(stateContext, scriptInterface) {
        let rightWeapon: ref<WeaponObject> = DefaultTransition.GetRightActiveWeapon(scriptInterface);
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
        if IsDefined(sys) && sys.IsAerialScopedWeapon(rightWeapon) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(ZoomLevelAimDecisions)
public final const func ToZoomLevel4(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    if !this.IsInVisionModeActiveState(stateContext, scriptInterface) {
        let rightWeapon: ref<WeaponObject> = DefaultTransition.GetRightActiveWeapon(scriptInterface);
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
        if IsDefined(sys) && sys.IsAerialScopedWeapon(rightWeapon) {
            return false;
        }
    }
    return wrappedMethod(stateContext, scriptInterface);
}

@wrapMethod(ZoomTransition)
protected final func SendZoomAnimFeatureData(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(stateContext, scriptInterface);
    if this.GetShouldUseWeaponZoomData(stateContext) && !this.IsInVisionModeActiveState(stateContext, scriptInterface) {
        let rightWeapon: ref<WeaponObject> = DefaultTransition.GetRightActiveWeapon(scriptInterface);
        let leftWeapon: ref<WeaponObject> = DefaultTransition.GetLeftActiveWeapon(scriptInterface);
        if IsDefined(rightWeapon) && !IsDefined(leftWeapon) {
            let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
            if IsDefined(sys) && sys.IsAerialScopedWeapon(rightWeapon) {
                let stats: ref<StatsSystem> = scriptInterface.GetStatsSystem();
                let animFeatureData: ref<AnimFeature_Zoom> = new AnimFeature_Zoom();
                animFeatureData.finalZoomLevel = this.GetCurrentZoomLevel(stateContext);
                animFeatureData.weaponZoomLevel = sys.GetAerialScopeZoomValue();
                if IsDefined(stats) {
                    animFeatureData.weaponScopeFov = stats.GetStatValue(Cast<StatsObjectID>(rightWeapon.GetEntityID()), gamedataStatType.ScopeFOV);
                    animFeatureData.weaponAimFOV = stats.GetStatValue(Cast<StatsObjectID>(rightWeapon.GetEntityID()), gamedataStatType.AimFOV);
                }
                animFeatureData.worldFOV = GameInstance.GetCameraSystem(scriptInterface.owner.GetGame()).GetActiveCameraFOV();
                animFeatureData.zoomLevelNum = this.GetZoomLevelNumber(stateContext);
                animFeatureData.noWeaponAimInTime = this.GetStaticFloatParameterDefault("noWeaponAimInTime", 0.20);
                animFeatureData.noWeaponAimOutTime = this.GetStaticFloatParameterDefault("noWeaponAimOutTime", 0.20);
                animFeatureData.shouldUseWeaponZoomStats = this.GetShouldUseWeaponZoomData(stateContext);
                animFeatureData.focusModeActive = this.IsInVisionModeActiveState(stateContext, scriptInterface) || stateContext.IsStateActive(n"UpperBody", n"temporaryUnequip");
                scriptInterface.SetAnimationParameterFeature(n"ZoomAnimData", animFeatureData);
            }
        }
    }
}

@wrapMethod(ZoomLevelAimEvents)
public func OnEnter(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(stateContext, scriptInterface);
    if !this.IsInVisionModeActiveState(stateContext, scriptInterface) {
        let rightWeapon: ref<WeaponObject> = DefaultTransition.GetRightActiveWeapon(scriptInterface);
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
        if IsDefined(sys) && sys.IsAerialScopedWeapon(rightWeapon) {
            sys.OnAerialScopeAimEnter();
            this.SetBlackboardFloatVariable(scriptInterface, GetAllBlackboardDefs().PlayerStateMachine.ZoomLevel, sys.GetAerialScopeZoomValue());
        }
    }
}

@wrapMethod(ZoomLevelAimEvents)
protected final func OnUpdate(timeDelta: Float, stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(timeDelta, stateContext, scriptInterface);
    if !this.IsInVisionModeActiveState(stateContext, scriptInterface) {
        let rightWeapon: ref<WeaponObject> = DefaultTransition.GetRightActiveWeapon(scriptInterface);
        let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
        if IsDefined(sys) && sys.IsAerialScopedWeapon(rightWeapon) {
            let stepDelta: Int32 = 0;
            if scriptInterface.IsActionJustPressed(n"ZoomIn") {
                stepDelta = 1;
            } else if scriptInterface.IsActionJustPressed(n"ZoomOut") {
                stepDelta = -1;
            }
            if stepDelta != 0 && sys.StepAerialScopeZoom(stepDelta) {
                this.PlaySound(n"ui_focus_mode_zooming_in_step_change", scriptInterface);
                this.SetBlackboardFloatVariable(scriptInterface, GetAllBlackboardDefs().PlayerStateMachine.ZoomLevel, sys.GetAerialScopeZoomValue());
                this.SendZoomAnimFeatureData(stateContext, scriptInterface);
            }
        }
    }
}

@wrapMethod(ZoomLevelAimEvents)
protected final func OnExit(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(stateContext, scriptInterface);
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
    if IsDefined(sys) {
        sys.OnAerialScopeAimExit();
    }
}

@wrapMethod(ZoomLevelAimEvents)
public func OnExitToZoomLevelBase(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(stateContext, scriptInterface);
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
    if IsDefined(sys) {
        sys.OnAerialScopeAimExit();
    }
}

@wrapMethod(AimingStateEvents)
protected func OnExit(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    wrappedMethod(stateContext, scriptInterface);
    let sys: ref<ProjectIcarusSystem> = ProjectIcarusSystem.GetInstance(scriptInterface.GetGame());
    if IsDefined(sys) {
        sys.OnAerialScopeAimExit();
    }
}

// -----------------------------------------------------------------------------
// Cañón de Brazo PEM «Tifón-5» — Ráfaga cargada de 5 proyectiles sin DLC (0 ep1)
// -----------------------------------------------------------------------------

@wrapMethod(LeftHandCyberwareTransition)
protected final func HasMeleewarePerkStatFlag(scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    if this.LeftHandCyberwareHasTag(scriptInterface, n"IcarusArmCannon") {
        return true;
    }
    return wrappedMethod(scriptInterface);
}

@wrapMethod(LeftHandCyberwareTransition)
protected final const func HasProjectileLauncherWithStatFlag(scriptInterface: ref<StateGameScriptInterface>) -> Bool {
    if this.LeftHandCyberwareHasTag(scriptInterface, n"IcarusArmCannon") {
        return true;
    }
    return wrappedMethod(scriptInterface);
}

@wrapMethod(ProjectileLauncherRound)
protected final func SetAttackRecordBasedOnAction() -> Void {
    wrappedMethod();
    if IsDefined(this.m_weapon) && Equals(ItemID.GetTDBID(this.m_weapon.GetItemID()), t"Items.IcarusAerialArmCannon") {
        if Equals(this.m_actionType, ELauncherActionType.ChargeAction) {
            this.m_attackRecord = TweakDBInterface.GetAttackRecord(t"Attacks.IcarusArmCannonEMPCharged");
        } else {
            this.m_attackRecord = TweakDBInterface.GetAttackRecord(t"Attacks.IcarusArmCannonEMPQuick");
        }
    }
}

@wrapMethod(ProjectileLauncherRound)
protected final func SetLaunchVelocityBasedOnAction() -> Void {
    wrappedMethod();
    if IsDefined(this.m_weapon) && Equals(ItemID.GetTDBID(this.m_weapon.GetItemID()), t"Items.IcarusAerialArmCannon") {
        if Equals(this.m_actionType, ELauncherActionType.ChargeAction) {
            this.m_initialLaunchVelocity = MaxF(this.m_initialLaunchVelocity, 75.0);
        } else {
            this.m_initialLaunchVelocity = MaxF(this.m_initialLaunchVelocity, 65.0);
        }
    }
}
