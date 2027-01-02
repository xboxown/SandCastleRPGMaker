# Parity audit: Apple IIgs and MEGA65 against the Windows Ultima 6 engine

The Windows Ultima 6 engine (`Editor/U6/U6GameWindow*.cs`) is the only reference. Each area: read the Windows code, list its
rules, check the packer packs every setting they use, check each player, prove it by running the same scene from a copy of the
user's project (Windows test harness, KEGS, xemu), fix by porting Windows, rerun the earlier scenes.

Status: **Match** (same behaviour seen), **Fixed** (was different, ported - build), **Limit** (the machine can't; what and why),
**Open** (found, not fixed yet), **Unchecked** (not run yet).

| # | Area | State |
|---|------|-------|
| 1 | Game start and the title | in progress |
| 2 | Input | not started |
| 3 | Walking and the map | not started |
| 4 | Objects | not started |
| 5 | Containers and the inventory | not started |
| 6 | Equipment | started (weapon powers) |
| 7 | Characters and stats | not started |
| 8 | Combat | not started |
| 9 | AI and factions | not started |
| 10 | Talking and text | not started |
| 11 | Events | not started |
| 12 | Magic | not started |
| 13 | Economy | not started |
| 14 | The HUD | started (panel views) |
| 15 | Sound and music | not started |
| 16 | Time and the world | not started |
| 17 | Saving and loading | not started |
| 18 | Apple IIgs final compare | not started |
| 19 | MEGA65 final compare | not started |

## 1. Game start and the title

| Windows rule | Apple IIgs | MEGA65 | Status |
|---|---|---|---|
| The HUD's default panel view at the start (`ShowDefaultHudView`, `RefreshHudPanel` first call) | `VwDef` set at load and on a new game (title.s) | not ported | IIgs Fixed b1194; MEGA65 Open |
| Nothing of the panel over the title menu | `PlCheck` skips modes 12/13 | not checked | IIgs Fixed b1194; MEGA65 Unchecked |
| The Avatar's death: the title comes back clean | the Party List is still drawn while the death screen / title draws (seen in KEGS, snake test) | a new game after dying froze (the music interrupt) | IIgs Open; MEGA65 Fixed b1188 (freeze) |

## 6. Equipment

| Windows rule | Apple IIgs | MEGA65 | Status |
|---|---|---|---|
| `LandBlow`: the weapon's powers after a blow that lands - sleep, charm, curse, poison, paralyze (that order), magebane (mana 0), no damage (powers without damage); ammo that poisons adds poison | weapon powers packed (weapon word / weapons table high byte), `BlowPow` + `BlowPowers` (combat.s); seen in KEGS: "Andrew is poisoned!", poison + curse set | reads the low bytes only (unaffected); powers not applied | IIgs Fixed b1196 (poisoning ammo still Open); MEGA65 Open |
| A ranged shot flies across the screen (`Shoot` -> `LaunchToward`: projectile, else ammo, else the weapon) | missile.s flies it | ported (b1044-) | Windows: user reports no rock seen - Open (to run in the harness) |

## 14. The HUD

| Windows rule | Apple IIgs | MEGA65 | Status |
|---|---|---|---|
| Panel views: custom views (pieces by `HudDesign.Shown`), keys, default, the Party List / Member Name in their view | ported (2 custom views), seen in KEGS | not ported | IIgs Fixed b1194; MEGA65 Open |
| The Party List clears its rows with the view's own picture | `PanRestore` | not ported | IIgs Fixed b1194; MEGA65 Open |
| The Party List's colours | 0-255 vs 0-15 lookup bug fixed; far-off colours reserved (3) | same lookup fix (shared data) | IIgs Fixed b1195 (16-colour limit: nearest colour); MEGA65 Unchecked |


## The checklist (generated from the code, 2027-01-02)

Built from the engine itself, not from memory: every gameplay enum value and every settings property (iigsreal `inventory` mode,
reflection over SandcastleRpgMaker.Engine), every key, mouse action, sound call and message in the Windows Ultima 6 engine, every
message word the Apple IIgs / MEGA65 use, and every Windows engine source file. A line is ticked when it is Match, Fixed (build) or
Machine limit on both machines; its result goes in the area tables above.

### Windows Ultima 6 engine source files - each read start to finish, every rule in it checked (134)

- [ ] U6GameWindow.Actions.cs (901 lines)
- [ ] U6GameWindow.AlwaysPages.cs (59 lines)
- [ ] U6GameWindow.Ambient.cs (50 lines)
- [ ] U6GameWindow.AnimScene.cs (59 lines)
- [ ] U6GameWindow.Beds.cs (119 lines)
- [ ] U6GameWindow.Blood.cs (167 lines)
- [ ] U6GameWindow.Bodies.cs (155 lines)
- [ ] U6GameWindow.Burst.cs (144 lines)
- [ ] U6GameWindow.Cave.cs (37 lines)
- [ ] U6GameWindow.Characters.cs (255 lines)
- [ ] U6GameWindow.Cinema.cs (42 lines)
- [ ] U6GameWindow.Combat.cs (706 lines)
- [ ] U6GameWindow.CombatMusic.cs (212 lines)
- [ ] U6GameWindow.Combine.cs (91 lines)
- [ ] U6GameWindow.Conditions.cs (251 lines)
- [ ] U6GameWindow.Consumables.cs (350 lines)
- [ ] U6GameWindow.Crafting.cs (235 lines)
- [ ] U6GameWindow.DiskProgress.cs (67 lines)
- [ ] U6GameWindow.DollControls.cs (356 lines)
- [ ] U6GameWindow.DollLinks.cs (97 lines)
- [ ] U6GameWindow.Dolls.cs (864 lines)
- [ ] U6GameWindow.Doors.cs (147 lines)
- [ ] U6GameWindow.Dungeon3D.cs (217 lines)
- [ ] U6GameWindow.Effects.cs (139 lines)
- [ ] U6GameWindow.Errors.cs (82 lines)
- [ ] U6GameWindow.EventCommands.cs (330 lines)
- [ ] U6GameWindow.Factions.cs (66 lines)
- [ ] U6GameWindow.FindThing.cs (134 lines)
- [ ] U6GameWindow.Floors.cs (148 lines)
- [ ] U6GameWindow.Fonts.cs (81 lines)
- [ ] U6GameWindow.Furniture.cs (491 lines)
- [ ] U6GameWindow.Hearing.cs (88 lines)
- [ ] U6GameWindow.HitFlash.cs (157 lines)
- [ ] U6GameWindow.HudPanels.cs (246 lines)
- [ ] U6GameWindow.Interaction.cs (1710 lines)
- [ ] U6GameWindow.Joining.cs (295 lines)
- [ ] U6GameWindow.KeyEvents.cs (37 lines)
- [ ] U6GameWindow.Kit.cs (506 lines)
- [ ] U6GameWindow.KitCommands.cs (280 lines)
- [ ] U6GameWindow.Kite.cs (130 lines)
- [ ] U6GameWindow.Levels.cs (55 lines)
- [ ] U6GameWindow.LightCommand.cs (70 lines)
- [ ] U6GameWindow.Lighting.cs (152 lines)
- [ ] U6GameWindow.Locks.cs (426 lines)
- [ ] U6GameWindow.Magic.cs (260 lines)
- [ ] U6GameWindow.MagicItems.cs (195 lines)
- [ ] U6GameWindow.MapView.cs (63 lines)
- [ ] U6GameWindow.Meals.cs (450 lines)
- [ ] U6GameWindow.Mechanisms.cs (385 lines)
- [ ] U6GameWindow.Money.cs (48 lines)
- [ ] U6GameWindow.MoveAside.cs (126 lines)
- [ ] U6GameWindow.Movement.cs (268 lines)
- [ ] U6GameWindow.Noticing.cs (52 lines)
- [ ] U6GameWindow.ObjectCombat.cs (176 lines)
- [ ] U6GameWindow.ObjectKits.cs (159 lines)
- [ ] U6GameWindow.Objects.cs (603 lines)
- [ ] U6GameWindow.ObjectsTick.cs (258 lines)
- [ ] U6GameWindow.Overlay.cs (74 lines)
- [ ] U6GameWindow.PaperdollButtons.cs (394 lines)
- [ ] U6GameWindow.PartyList.cs (99 lines)
- [ ] U6GameWindow.Pause.cs (99 lines)
- [ ] U6GameWindow.Perf.cs (359 lines)
- [ ] U6GameWindow.Pets.cs (161 lines)
- [ ] U6GameWindow.Physics.cs (547 lines)
- [ ] U6GameWindow.PlayerWalk.cs (153 lines)
- [ ] U6GameWindow.Pointer.cs (191 lines)
- [ ] U6GameWindow.Projectiles.cs (345 lines)
- [ ] U6GameWindow.Reach.cs (358 lines)
- [ ] U6GameWindow.Replies.cs (176 lines)
- [ ] U6GameWindow.Ride.cs (125 lines)
- [ ] U6GameWindow.SaveLoad.cs (736 lines)
- [ ] U6GameWindow.Scenarios.cs (82 lines)
- [ ] U6GameWindow.Schedules.cs (786 lines)
- [ ] U6GameWindow.Script.cs (528 lines)
- [ ] U6GameWindow.ScriptDolls.cs (215 lines)
- [ ] U6GameWindow.ScriptGame.cs (464 lines)
- [ ] U6GameWindow.ScriptWorld.cs (585 lines)
- [ ] U6GameWindow.Shop.cs (200 lines)
- [ ] U6GameWindow.SlotsOnObjects.cs (52 lines)
- [ ] U6GameWindow.Spawns.cs (273 lines)
- [ ] U6GameWindow.SpellSystems.cs (95 lines)
- [ ] U6GameWindow.Spells.cs (437 lines)
- [ ] U6GameWindow.StatusOutline.cs (98 lines)
- [ ] U6GameWindow.Sweep.cs (64 lines)
- [ ] U6GameWindow.Talk.cs (390 lines)
- [ ] U6GameWindow.Temperature.cs (79 lines)
- [ ] U6GameWindow.TextColours.cs (72 lines)
- [ ] U6GameWindow.ThingsOn.cs (70 lines)
- [ ] U6GameWindow.TileAnimation.cs (79 lines)
- [ ] U6GameWindow.Tiles.cs (158 lines)
- [ ] U6GameWindow.Title.cs (141 lines)
- [ ] U6GameWindow.Toughness.cs (351 lines)
- [ ] U6GameWindow.Travel.cs (336 lines)
- [ ] U6GameWindow.Types.cs (312 lines)
- [ ] U6GameWindow.U5.cs (91 lines)
- [ ] U6GameWindow.U5Combat.cs (106 lines)
- [ ] U6GameWindow.U6Blood.cs (65 lines)
- [ ] U6GameWindow.U6Cast.cs (180 lines)
- [ ] U6GameWindow.U6Combat.cs (225 lines)
- [ ] U6GameWindow.U6CombatModes.cs (110 lines)
- [ ] U6GameWindow.U6Create.cs (186 lines)
- [ ] U6GameWindow.U6Hud.cs (650 lines)
- [ ] U6GameWindow.U6Keys.cs (173 lines)
- [ ] U6GameWindow.U6Levels.cs (473 lines)
- [ ] U6GameWindow.U6Scene.cs (251 lines)
- [ ] U6GameWindow.U6Sight.cs (211 lines)
- [ ] U6GameWindow.U6Solo.cs (100 lines)
- [ ] U6GameWindow.U6Steps.cs (91 lines)
- [ ] U6GameWindow.U6Talk.cs (225 lines)
- [ ] U6GameWindow.U6TalkStyle.cs (156 lines)
- [ ] U6GameWindow.U6Things.cs (326 lines)
- [ ] U6GameWindow.U6Title.cs (296 lines)
- [ ] U6GameWindow.U6Verbs.cs (930 lines)
- [ ] U6GameWindow.Unconscious.cs (94 lines)
- [ ] U6GameWindow.UpperFloorOrder.cs (109 lines)
- [ ] U6GameWindow.VehicleTravel.cs (256 lines)
- [ ] U6GameWindow.Vehicles.cs (374 lines)
- [ ] U6GameWindow.Verbose.cs (52 lines)
- [ ] U6GameWindow.Video.cs (102 lines)
- [ ] U6GameWindow.Vitals.cs (513 lines)
- [ ] U6GameWindow.WallSets.cs (22 lines)
- [ ] U6GameWindow.Walls.cs (219 lines)
- [ ] U6GameWindow.WeaponInHand.cs (82 lines)
- [ ] U6GameWindow.Weapons.cs (265 lines)
- [ ] U6GameWindow.Weather.cs (242 lines)
- [ ] U6GameWindow.Weight.cs (79 lines)
- [ ] U6GameWindow.Wind.cs (70 lines)
- [ ] U6GameWindow.WizardEye.cs (72 lines)
- [ ] U6GameWindow.Work.cs (767 lines)
- [ ] U6GameWindow.Worlds.cs (124 lines)
- [ ] U6GameWindow.WornLooks.cs (53 lines)
- [ ] U6GameWindow.Wrap.cs (174 lines)
- [ ] U6GameWindow.Zones.cs (90 lines)
- [ ] U6GameWindow.xaml.cs (2736 lines)

### Object types (`ObjectType`, 42)

- [ ] ObjectType.Junk
- [ ] ObjectType.Tile
- [ ] ObjectType.Wall
- [ ] ObjectType.Door
- [ ] ObjectType.LightSource
- [ ] ObjectType.Ammo
- [ ] ObjectType.Money
- [ ] ObjectType.Chair
- [ ] ObjectType.Bed
- [ ] ObjectType.Trap
- [ ] ObjectType.Key
- [ ] ObjectType.Lockpick
- [ ] ObjectType.Window
- [ ] ObjectType.Plant
- [ ] ObjectType.Keychain
- [ ] ObjectType.Sextant
- [ ] ObjectType.Map
- [ ] ObjectType.Food
- [ ] ObjectType.Potion
- [ ] ObjectType.BreakableGlass
- [ ] ObjectType.Spellbook
- [ ] ObjectType.UseableObject
- [ ] ObjectType.Lever
- [ ] ObjectType.Stairs
- [ ] ObjectType.Roof
- [ ] ObjectType.Clock
- [ ] ObjectType.Tool
- [ ] ObjectType.CraftingStation
- [ ] ObjectType.MusicalInstrument
- [ ] ObjectType.Explosive
- [ ] ObjectType.Bedroll
- [ ] ObjectType.Reagent
- [ ] ObjectType.Table
- [ ] ObjectType.LiquidContainer
- [ ] ObjectType.Projectile
- [ ] ObjectType.Weapon
- [ ] ObjectType.Armor
- [ ] ObjectType.Kite
- [ ] ObjectType.Vehicle
- [ ] ObjectType.Custom
- [ ] ObjectType.Container
- [ ] ObjectType.Book

### Object uses (`ObjectUse`, 3)

- [ ] ObjectUse.Nothing
- [ ] ObjectUse.Key
- [ ] ObjectUse.Lockpick

### Event commands (`EventCommandType`, 268)

- [ ] EventCommandType.ShowText
- [ ] EventCommandType.SetSwitch
- [ ] EventCommandType.SetVariable
- [ ] EventCommandType.ConditionalBranchSwitch
- [ ] EventCommandType.ConditionalBranchVariable
- [ ] EventCommandType.Else
- [ ] EventCommandType.EndBranch
- [ ] EventCommandType.Teleport
- [ ] EventCommandType.Wait
- [ ] EventCommandType.PlaySound
- [ ] EventCommandType.PlayMusic
- [ ] EventCommandType.ChangeTile
- [ ] EventCommandType.GiveItem
- [ ] EventCommandType.RemoveItem
- [ ] EventCommandType.Label
- [ ] EventCommandType.GoToLabel
- [ ] EventCommandType.ChangeHp
- [ ] EventCommandType.ShakeScreen
- [ ] EventCommandType.ChangeDayNight
- [ ] EventCommandType.ApplyPaletteColor
- [ ] EventCommandType.ChangeSelfBookContent
- [ ] EventCommandType.ChangeExternalBookContent
- [ ] EventCommandType.ChangeBookSettings
- [ ] EventCommandType.ChangeFactionRelationship
- [ ] EventCommandType.ChangeFaction
- [ ] EventCommandType.ChangeBehavior
- [ ] EventCommandType.ChangeFoodLevel
- [ ] EventCommandType.ModifyAilments
- [ ] EventCommandType.Attack
- [ ] EventCommandType.End
- [ ] EventCommandType.WhenChoice
- [ ] EventCommandType.EndChoices
- [ ] EventCommandType.StopConversation
- [ ] EventCommandType.Paperdoll
- [ ] EventCommandType.SleepOnBed
- [ ] EventCommandType.ExchangeCurrency
- [ ] EventCommandType.ChangeWeather
- [ ] EventCommandType.AdvancedIf
- [ ] EventCommandType.StopSound
- [ ] EventCommandType.ChangeStat
- [ ] EventCommandType.ResetStat
- [ ] EventCommandType.Train
- [ ] EventCommandType.KillCharacter
- [ ] EventCommandType.PickupItem
- [ ] EventCommandType.DropItem
- [ ] EventCommandType.EquipItem
- [ ] EventCommandType.UnequipItem
- [ ] EventCommandType.PlayPose
- [ ] EventCommandType.WalkToLocation
- [ ] EventCommandType.ChangePose
- [ ] EventCommandType.AttackObject
- [ ] EventCommandType.PlayAnimation
- [ ] EventCommandType.Sit
- [ ] EventCommandType.Stand
- [ ] EventCommandType.OpenDoor
- [ ] EventCommandType.PicklockDoor
- [ ] EventCommandType.TakeFromContainer
- [ ] EventCommandType.CinemaMode
- [ ] EventCommandType.EndCinemaMode
- [ ] EventCommandType.WalkToFloorLocation
- [ ] EventCommandType.PlayVideo
- [ ] EventCommandType.OpenPaperdoll
- [ ] EventCommandType.InputNumber
- [ ] EventCommandType.SelectItem
- [ ] EventCommandType.ControlSelfSwitch
- [ ] EventCommandType.ChangeState
- [ ] EventCommandType.Calculate
- [ ] EventCommandType.InputText
- [ ] EventCommandType.TextOperation
- [ ] EventCommandType.GetGameData
- [ ] EventCommandType.SwapVariables
- [ ] EventCommandType.CreateArray
- [ ] EventCommandType.SetElement
- [ ] EventCommandType.GetElement
- [ ] EventCommandType.AddToArray
- [ ] EventCommandType.InsertAt
- [ ] EventCommandType.RemoveAt
- [ ] EventCommandType.ArrayLength
- [ ] EventCommandType.FindInArray
- [ ] EventCommandType.ReorderArray
- [ ] EventCommandType.FillArray
- [ ] EventCommandType.ClearArray
- [ ] EventCommandType.CopyArray
- [ ] EventCommandType.ArrayStatistic
- [ ] EventCommandType.CreateGrid
- [ ] EventCommandType.SetCell
- [ ] EventCommandType.GetCell
- [ ] EventCommandType.FillGrid
- [ ] EventCommandType.GridSize
- [ ] EventCommandType.ResizeGrid
- [ ] EventCommandType.FindInGrid
- [ ] EventCommandType.GridLineToArray
- [ ] EventCommandType.ArrayToGridLine
- [ ] EventCommandType.GridFromMap
- [ ] EventCommandType.GridToMap
- [ ] EventCommandType.While
- [ ] EventCommandType.EndWhile
- [ ] EventCommandType.RepeatTimes
- [ ] EventCommandType.EndRepeat
- [ ] EventCommandType.ForEach
- [ ] EventCommandType.EndForEach
- [ ] EventCommandType.BreakLoop
- [ ] EventCommandType.NextLoop
- [ ] EventCommandType.SelectCase
- [ ] EventCommandType.Case
- [ ] EventCommandType.CaseElse
- [ ] EventCommandType.EndSelect
- [ ] EventCommandType.WaitUntil
- [ ] EventCommandType.CallCommonEvent
- [ ] EventCommandType.ReturnFromCommon
- [ ] EventCommandType.Comment
- [ ] EventCommandType.ClosePaperdoll
- [ ] EventCommandType.ShowHidePart
- [ ] EventCommandType.SetPartLook
- [ ] EventCommandType.SetPartText
- [ ] EventCommandType.SetPartValue
- [ ] EventCommandType.GetPartValue
- [ ] EventCommandType.FillListFromArray
- [ ] EventCommandType.GetPickedChoice
- [ ] EventCommandType.EnablePart
- [ ] EventCommandType.MovePart
- [ ] EventCommandType.PutItemInSlot
- [ ] EventCommandType.TakeItemFromSlot
- [ ] EventCommandType.MovePaperdoll
- [ ] EventCommandType.FocusTextBox
- [ ] EventCommandType.JoinParty
- [ ] EventCommandType.ChangeSchedule
- [ ] EventCommandType.PlaceCharacter
- [ ] EventCommandType.TurnToFace
- [ ] EventCommandType.FollowCharacter
- [ ] EventCommandType.ChangeName
- [ ] EventCommandType.ChangeLook
- [ ] EventCommandType.SetAttackMode
- [ ] EventCommandType.Resurrect
- [ ] EventCommandType.ShowBark
- [ ] EventCommandType.CreateObject
- [ ] EventCommandType.DeleteObject
- [ ] EventCommandType.MoveObject
- [ ] EventCommandType.ChangeObjectLook
- [ ] EventCommandType.SetDoorState
- [ ] EventCommandType.CountItems
- [ ] EventCommandType.SetContainerContents
- [ ] EventCommandType.FadeScreen
- [ ] EventCommandType.FlashScreen
- [ ] EventCommandType.MoveCamera
- [ ] EventCommandType.CameraFollow
- [ ] EventCommandType.ShowPicture
- [ ] EventCommandType.ErasePicture
- [ ] EventCommandType.SetTime
- [ ] EventCommandType.ChangeMap
- [ ] EventCommandType.StopMusic
- [ ] EventCommandType.FadeMusicIn
- [ ] EventCommandType.SetVolume
- [ ] EventCommandType.ResumeMapMusic
- [ ] EventCommandType.SaveGame
- [ ] EventCommandType.LoadGame
- [ ] EventCommandType.OpenSaveLoadScreen
- [ ] EventCommandType.AllowSaving
- [ ] EventCommandType.AllowControls
- [ ] EventCommandType.GameOver
- [ ] EventCommandType.ReturnToTitle
- [ ] EventCommandType.QuitGame
- [ ] EventCommandType.LearnSpell
- [ ] EventCommandType.CastSpell
- [ ] EventCommandType.DebugLog
- [ ] EventCommandType.PauseHere
- [ ] EventCommandType.ShowError
- [ ] EventCommandType.DriveVehicle
- [ ] EventCommandType.StopDriving
- [ ] EventCommandType.TravelVehicle
- [ ] EventCommandType.SetVehicleSpeed
- [ ] EventCommandType.Earthquake
- [ ] EventCommandType.LearnLanguage
- [ ] EventCommandType.Shop
- [ ] EventCommandType.U8AskKey
- [ ] EventCommandType.U8SetKey
- [ ] EventCommandType.U8GetKeyName
- [ ] EventCommandType.U8ResetKeys
- [ ] EventCommandType.DeleteObjectSelf
- [ ] EventCommandType.FeignDeath
- [ ] EventCommandType.WithstandDeath
- [ ] EventCommandType.Changeling
- [ ] EventCommandType.FindObjectsInArea
- [ ] EventCommandType.DeleteObjectsInArea
- [ ] EventCommandType.ItemsInside
- [ ] EventCommandType.ItemCharges
- [ ] EventCommandType.HurtInArea
- [ ] EventCommandType.U8BuildUpStat
- [ ] EventCommandType.U8MovePlatform
- [ ] EventCommandType.U8WeightOn
- [ ] EventCommandType.U8FlipScreen
- [ ] EventCommandType.U8Speak
- [ ] EventCommandType.U8ReadingScreen
- [ ] EventCommandType.U8Keypad
- [ ] EventCommandType.U8Computer
- [ ] EventCommandType.U8Recharge
- [ ] EventCommandType.U8Alarm
- [ ] EventCommandType.CallCharacter
- [ ] EventCommandType.OrderOnTarget
- [ ] EventCommandType.SniffAndLead
- [ ] EventCommandType.U8ControlCharacter
- [ ] EventCommandType.U8ReturnControl
- [ ] EventCommandType.U6AskKey
- [ ] EventCommandType.U6SetKey
- [ ] EventCommandType.U6GetKeyName
- [ ] EventCommandType.U6ResetKeys
- [ ] EventCommandType.U6ChangeHudFrame
- [ ] EventCommandType.U6Meditate
- [ ] EventCommandType.U6SetCombatMode
- [ ] EventCommandType.U6RiseLevel
- [ ] EventCommandType.U6RunLevelEvent
- [ ] EventCommandType.U6ChangePortrait
- [ ] EventCommandType.U6ConversationStyle
- [ ] EventCommandType.LightSource
- [ ] EventCommandType.U6SceneTypeText
- [ ] EventCommandType.U6ScenePickPicture
- [ ] EventCommandType.U6SetGender
- [ ] EventCommandType.U6SceneDistributePoints
- [ ] EventCommandType.U6SceneBegin
- [ ] EventCommandType.U6ScenePicture
- [ ] EventCommandType.U6SceneText
- [ ] EventCommandType.U6SceneWaitKey
- [ ] EventCommandType.U6SceneChoice
- [ ] EventCommandType.U6SceneRemove
- [ ] EventCommandType.U6SceneEnd
- [ ] EventCommandType.CurseItem
- [ ] EventCommandType.LiftCurse
- [ ] EventCommandType.EnchantItem
- [ ] EventCommandType.RemoveEnchantments
- [ ] EventCommandType.GetEquippedItem
- [ ] EventCommandType.IsItemCursed
- [ ] EventCommandType.CombineItems
- [ ] EventCommandType.GetMagicBonus
- [ ] EventCommandType.FindThing
- [ ] EventCommandType.ThingInfo
- [ ] EventCommandType.U6ShowHidePiece
- [ ] EventCommandType.U6SetPiecePicture
- [ ] EventCommandType.U6SetPieceText
- [ ] EventCommandType.U6MovePiece
- [ ] EventCommandType.U6ShowHidePanel
- [ ] EventCommandType.U6EnablePanelKey
- [ ] EventCommandType.U6DisablePanelKey
- [ ] EventCommandType.U6TitleAction
- [ ] EventCommandType.U6EnterCave
- [ ] EventCommandType.U6PlayAnimScene
- [ ] EventCommandType.U6AskDirection
- [ ] EventCommandType.U6DungeonWall
- [ ] EventCommandType.U6RunEventHere
- [ ] EventCommandType.U6DoVerb
- [ ] EventCommandType.U6SayText
- [ ] EventCommandType.U6ShowMapView
- [ ] EventCommandType.U6SetWind
- [ ] EventCommandType.U6FireMissile
- [ ] EventCommandType.U6HudPanel
- [ ] EventCommandType.U6WizardEye
- [ ] EventCommandType.KitGrow
- [ ] EventCommandType.KitShorten
- [ ] EventCommandType.KitSetLength
- [ ] EventCommandType.KitStepToward
- [ ] EventCommandType.KitStepAway
- [ ] EventCommandType.KitHidePart
- [ ] EventCommandType.KitShowPart
- [ ] EventCommandType.KitSetAi
- [ ] EventCommandType.KitTint
- [ ] EventCommandType.KitPullPush
- [ ] EventCommandType.KitFaceTarget
- [ ] EventCommandType.KitStrike
- [ ] EventCommandType.ChangeMovement

### Character triggers (`BookTriggerConditionBased`, 36)

- [ ] BookTriggerConditionBased.Always
- [ ] BookTriggerConditionBased.ByTradeItem
- [ ] BookTriggerConditionBased.ByUseItem
- [ ] BookTriggerConditionBased.ByDropItem
- [ ] BookTriggerConditionBased.ByDestroyItem
- [ ] BookTriggerConditionBased.ByAfterReadItem
- [ ] BookTriggerConditionBased.ByPickupItem
- [ ] BookTriggerConditionBased.ByHavingAnItem
- [ ] BookTriggerConditionBased.ByNotHavingAnItem
- [ ] BookTriggerConditionBased.ByEnter
- [ ] BookTriggerConditionBased.ByStay
- [ ] BookTriggerConditionBased.ByExit
- [ ] BookTriggerConditionBased.ByEquip
- [ ] BookTriggerConditionBased.ByUnEquip
- [ ] BookTriggerConditionBased.ByHit
- [ ] BookTriggerConditionBased.ByAilmentEffect
- [ ] BookTriggerConditionBased.ByDeath
- [ ] BookTriggerConditionBased.ByCombineItem
- [ ] BookTriggerConditionBased.ByCombinePart
- [ ] BookTriggerConditionBased.ByHitTarget
- [ ] BookTriggerConditionBased.ByLook
- [ ] BookTriggerConditionBased.ByGotHit
- [ ] BookTriggerConditionBased.ByCast
- [ ] BookTriggerConditionBased.ByEnterView
- [ ] BookTriggerConditionBased.ByLeaveView
- [ ] BookTriggerConditionBased.ByStolen
- [ ] BookTriggerConditionBased.ByRunEventHere
- [ ] BookTriggerConditionBased.ByStrike
- [ ] BookTriggerConditionBased.ByItemPutIn
- [ ] BookTriggerConditionBased.ByItemTakenOut
- [ ] BookTriggerConditionBased.ByPutDown
- [ ] BookTriggerConditionBased.ByPushed
- [ ] BookTriggerConditionBased.ByUseSelf
- [ ] BookTriggerConditionBased.ByThrowAway
- [ ] BookTriggerConditionBased.ByItemPutOn
- [ ] BookTriggerConditionBased.ByItemTakenOff

### Game conditions (`GameConditionKind`, 49)

- [ ] GameConditionKind.Variable
- [ ] GameConditionKind.Equipped
- [ ] GameConditionKind.NotHavingItem
- [ ] GameConditionKind.Gender
- [ ] GameConditionKind.Age
- [ ] GameConditionKind.Destroyed
- [ ] GameConditionKind.Stolen
- [ ] GameConditionKind.Used
- [ ] GameConditionKind.Stat
- [ ] GameConditionKind.ExplosiveIgnited
- [ ] GameConditionKind.SeesCharacter
- [ ] GameConditionKind.Unequipped
- [ ] GameConditionKind.CharacterKilled
- [ ] GameConditionKind.SoundPlayed
- [ ] GameConditionKind.Picklocked
- [ ] GameConditionKind.LeverOnOff
- [ ] GameConditionKind.TimeDate
- [ ] GameConditionKind.SoundStopped
- [ ] GameConditionKind.UnequipAction
- [ ] GameConditionKind.EquipAction
- [ ] GameConditionKind.SoldTo
- [ ] GameConditionKind.TradedTo
- [ ] GameConditionKind.TradedWithin
- [ ] GameConditionKind.EventExecuted
- [ ] GameConditionKind.EventPageExecuted
- [ ] GameConditionKind.EventNamePageExecuted
- [ ] GameConditionKind.HavingItem
- [ ] GameConditionKind.DoorOpen
- [ ] GameConditionKind.UnlockedByKey
- [ ] GameConditionKind.MagicallyUnlocked
- [ ] GameConditionKind.LightBurnedOut
- [ ] GameConditionKind.LightPutOut
- [ ] GameConditionKind.LightLit
- [ ] GameConditionKind.LastCommandSucceeded
- [ ] GameConditionKind.InParty
- [ ] GameConditionKind.CharacterState
- [ ] GameConditionKind.EnemyNear
- [ ] GameConditionKind.ObjectsInArea
- [ ] GameConditionKind.ItemCharges
- [ ] GameConditionKind.WeightOnObject
- [ ] GameConditionKind.UsedItemCarried
- [ ] GameConditionKind.UsedItemOnMap
- [ ] GameConditionKind.ThingOnIt
- [ ] GameConditionKind.KitDistance
- [ ] GameConditionKind.KitHealthPercent
- [ ] GameConditionKind.KitParts
- [ ] GameConditionKind.KitLength
- [ ] GameConditionKind.KitSeesTarget
- [ ] GameConditionKind.RandomChance

### Advanced If sub-conditions (`ComplexSubConditionType`, 16)

- [ ] ComplexSubConditionType.InACondition
- [ ] ComplexSubConditionType.EventTriggerCompleted
- [ ] ComplexSubConditionType.StatCondition
- [ ] ComplexSubConditionType.CombineItemCondition
- [ ] ComplexSubConditionType.DropToSelfCondition
- [ ] ComplexSubConditionType.JoinedPartyCondition
- [ ] ComplexSubConditionType.Always
- [ ] ComplexSubConditionType.ByTradeItem
- [ ] ComplexSubConditionType.ByUseItem
- [ ] ComplexSubConditionType.ByDropItem
- [ ] ComplexSubConditionType.ByDestroyItem
- [ ] ComplexSubConditionType.ByAfterReadItem
- [ ] ComplexSubConditionType.ByPickupItem
- [ ] ComplexSubConditionType.ByHavingAnItem
- [ ] ComplexSubConditionType.ByNotHavingAnItem
- [ ] ComplexSubConditionType.GameCondition

### Condition operators (`ConditionComparisonOperator`, 6)

- [ ] ConditionComparisonOperator.Equal
- [ ] ConditionComparisonOperator.NotEqual
- [ ] ConditionComparisonOperator.GreaterThan
- [ ] ConditionComparisonOperator.GreaterOrEqual
- [ ] ConditionComparisonOperator.LessThan
- [ ] ConditionComparisonOperator.LessOrEqual

### Condition logic (`ConditionLogicOperator`, 2)

- [ ] ConditionLogicOperator.And
- [ ] ConditionLogicOperator.Or

### Advanced If logic (`ComplexLogicOperator`, 3)

- [ ] ComplexLogicOperator.And
- [ ] ComplexLogicOperator.Or
- [ ] ComplexLogicOperator.Xor

### Cycle conditions (`CycleConditionType`, 4)

- [ ] CycleConditionType.Once
- [ ] CycleConditionType.SpecificNumberOfTimes
- [ ] CycleConditionType.UntilConditionMet
- [ ] CycleConditionType.Always

### Variable condition modes (`VariableConditionMode`, 3)

- [ ] VariableConditionMode.Variable
- [ ] VariableConditionMode.String
- [ ] VariableConditionMode.Boolean

### Variable scopes (`VariableScope`, 2)

- [ ] VariableScope.Local
- [ ] VariableScope.Global

### Variable types (`VariableValueType`, 5)

- [ ] VariableValueType.Integer
- [ ] VariableValueType.Float
- [ ] VariableValueType.Decimal
- [ ] VariableValueType.String
- [ ] VariableValueType.Boolean

### Stats (`BuiltInStatKind`, 12)

- [ ] BuiltInStatKind.None
- [ ] BuiltInStatKind.Strength
- [ ] BuiltInStatKind.Dexterity
- [ ] BuiltInStatKind.Intelligence
- [ ] BuiltInStatKind.Combat
- [ ] BuiltInStatKind.Magic
- [ ] BuiltInStatKind.Hits
- [ ] BuiltInStatKind.Mana
- [ ] BuiltInStatKind.Level
- [ ] BuiltInStatKind.Exp
- [ ] BuiltInStatKind.TrainingPoints
- [ ] BuiltInStatKind.NextExp

### Ailments (`Ailment`, 11)

- [ ] Ailment.None
- [ ] Ailment.Poisoned
- [ ] Ailment.Asleep
- [ ] Ailment.Paralyzed
- [ ] Ailment.Charmed
- [ ] Ailment.Cursed
- [ ] Ailment.Invisible
- [ ] Ailment.Protected
- [ ] Ailment.FeignDeath
- [ ] Ailment.WithstandDeath
- [ ] Ailment.Surrendered

### Damage types (`DamageType`, 13)

- [ ] DamageType.Normal
- [ ] DamageType.Fire
- [ ] DamageType.Magic
- [ ] DamageType.Lightning
- [ ] DamageType.Ethereal
- [ ] DamageType.Sonic
- [ ] DamageType.Freezing
- [ ] DamageType.Blade
- [ ] DamageType.Blunt
- [ ] DamageType.Undead
- [ ] DamageType.Slayer
- [ ] DamageType.Pierce
- [ ] DamageType.Falling

### Damage responses (`DamageResponseKind`, 4)

- [ ] DamageResponseKind.Normal
- [ ] DamageResponseKind.Immune
- [ ] DamageResponseKind.Half
- [ ] DamageResponseKind.Adjust

### Attack modes (`AttackMode`, 10)

- [ ] AttackMode.Nearest
- [ ] AttackMode.Weakest
- [ ] AttackMode.Strongest
- [ ] AttackMode.Berserk
- [ ] AttackMode.Protect
- [ ] AttackMode.Defend
- [ ] AttackMode.Flank
- [ ] AttackMode.Flee
- [ ] AttackMode.Random
- [ ] AttackMode.Manual

### Faction behaviours (`FactionBehavior`, 4)

- [ ] FactionBehavior.Attack
- [ ] FactionBehavior.Ignore
- [ ] FactionBehavior.Ally
- [ ] FactionBehavior.Flee

### Faction incidents (`FactionIncident`, 3)

- [ ] FactionIncident.Attack
- [ ] FactionIncident.Theft
- [ ] FactionIncident.Kill

### Schedule activities (`ScheduleType`, 18)

- [ ] ScheduleType.HorizPace
- [ ] ScheduleType.VertPace
- [ ] ScheduleType.Dance
- [ ] ScheduleType.Farm
- [ ] ScheduleType.Miner
- [ ] ScheduleType.Stand
- [ ] ScheduleType.Loiter
- [ ] ScheduleType.Wander
- [ ] ScheduleType.Blacksmith
- [ ] ScheduleType.Sleep
- [ ] ScheduleType.Wait
- [ ] ScheduleType.Sit
- [ ] ScheduleType.Bake
- [ ] ScheduleType.Sew
- [ ] ScheduleType.Lab
- [ ] ScheduleType.Waiter
- [ ] ScheduleType.EatAtInn
- [ ] ScheduleType.Custom

### Schedule rule conditions (`ScheduleRuleCondition`, 3)

- [ ] ScheduleRuleCondition.Hungry
- [ ] ScheduleRuleCondition.Injured
- [ ] ScheduleRuleCondition.Variable

### Movement (`MovementKind`, 5)

- [ ] MovementKind.Land
- [ ] MovementKind.Sea
- [ ] MovementKind.Air
- [ ] MovementKind.Stationary
- [ ] MovementKind.Ghost

### Equipment slots (`EquipmentSlot`, 15)

- [ ] EquipmentSlot.Head
- [ ] EquipmentSlot.Neck
- [ ] EquipmentSlot.Body
- [ ] EquipmentSlot.Arms
- [ ] EquipmentSlot.Gloves
- [ ] EquipmentSlot.Belt
- [ ] EquipmentSlot.Back
- [ ] EquipmentSlot.Legs
- [ ] EquipmentSlot.Feet
- [ ] EquipmentSlot.RightHand
- [ ] EquipmentSlot.LeftHand
- [ ] EquipmentSlot.Ring1
- [ ] EquipmentSlot.Ring2
- [ ] EquipmentSlot.Backpack
- [ ] EquipmentSlot.Pouch

### Weapon uses (`WeaponUse`, 4)

- [ ] WeaponUse.Melee
- [ ] WeaponUse.PoorThrown
- [ ] WeaponUse.GoodThrown
- [ ] WeaponUse.Ranged

### Weapon ammo (`WeaponAmmo`, 4)

- [ ] WeaponAmmo.None
- [ ] WeaponAmmo.Ammo
- [ ] WeaponAmmo.Charges
- [ ] WeaponAmmo.ThrowsItself

### Weapon powers (`WeaponPowers`, 8)

- [ ] WeaponPowers.None
- [ ] WeaponPowers.Sleep
- [ ] WeaponPowers.Charm
- [ ] WeaponPowers.Curse
- [ ] WeaponPowers.Poison
- [ ] WeaponPowers.Paralyze
- [ ] WeaponPowers.Magebane
- [ ] WeaponPowers.NoDamage

### Weapon swings (`WeaponSwing`, 4)

- [ ] WeaponSwing.Reach
- [ ] WeaponSwing.Raise
- [ ] WeaponSwing.FastSwing
- [ ] WeaponSwing.SlowSwing

### Magic effects (`MagicEffectKind`, 46)

- [ ] MagicEffectKind.Heal
- [ ] MagicEffectKind.RestoreMana
- [ ] MagicEffectKind.CurePoison
- [ ] MagicEffectKind.Poison
- [ ] MagicEffectKind.Sleep
- [ ] MagicEffectKind.Awaken
- [ ] MagicEffectKind.Paralyze
- [ ] MagicEffectKind.CureParalysis
- [ ] MagicEffectKind.Curse
- [ ] MagicEffectKind.RemoveCurse
- [ ] MagicEffectKind.Protection
- [ ] MagicEffectKind.Invisibility
- [ ] MagicEffectKind.Light
- [ ] MagicEffectKind.Damage
- [ ] MagicEffectKind.Nourish
- [ ] MagicEffectKind.Custom
- [ ] MagicEffectKind.Teleport
- [ ] MagicEffectKind.Mark
- [ ] MagicEffectKind.Recall
- [ ] MagicEffectKind.Summon
- [ ] MagicEffectKind.CreateItem
- [ ] MagicEffectKind.CreateField
- [ ] MagicEffectKind.MagicUnlock
- [ ] MagicEffectKind.MagicLock
- [ ] MagicEffectKind.DouseLights
- [ ] MagicEffectKind.IgniteLights
- [ ] MagicEffectKind.RevealTraps
- [ ] MagicEffectKind.DestroyTraps
- [ ] MagicEffectKind.Telekinesis
- [ ] MagicEffectKind.Charm
- [ ] MagicEffectKind.Fear
- [ ] MagicEffectKind.Dance
- [ ] MagicEffectKind.Resurrect
- [ ] MagicEffectKind.Clone
- [ ] MagicEffectKind.RevealInvisible
- [ ] MagicEffectKind.TimeStop
- [ ] MagicEffectKind.Tremor
- [ ] MagicEffectKind.Locate
- [ ] MagicEffectKind.DestroyField
- [ ] MagicEffectKind.CommonEvent
- [ ] MagicEffectKind.Levitate
- [ ] MagicEffectKind.Translate
- [ ] MagicEffectKind.FeignDeath
- [ ] MagicEffectKind.WithstandDeath
- [ ] MagicEffectKind.Peer
- [ ] MagicEffectKind.WizardEye

### Magic bonuses (`MagicBonusKind`, 5)

- [ ] MagicBonusKind.Stat
- [ ] MagicBonusKind.Defense
- [ ] MagicBonusKind.Damage
- [ ] MagicBonusKind.Reach
- [ ] MagicBonusKind.Light

### Spell affects (`SpellAffects`, 3)

- [ ] SpellAffects.Everyone
- [ ] SpellAffects.Foes
- [ ] SpellAffects.Friends

### Spell cast styles (`SpellCastStyle`, 3)

- [ ] SpellCastStyle.SpellbookWords
- [ ] SpellCastStyle.FetishIngredient
- [ ] SpellCastStyle.EventsOnly

### HUD piece kinds (`HudPieceKind`, 19)

- [ ] HudPieceKind.Picture
- [ ] HudPieceKind.GameView
- [ ] HudPieceKind.TextArea
- [ ] HudPieceKind.Panel
- [ ] HudPieceKind.BodySlot
- [ ] HudPieceKind.CarriedItems
- [ ] HudPieceKind.Portrait
- [ ] HudPieceKind.Stats
- [ ] HudPieceKind.MemberName
- [ ] HudPieceKind.CommandButton
- [ ] HudPieceKind.CustomButton
- [ ] HudPieceKind.Compass
- [ ] HudPieceKind.SunMoon
- [ ] HudPieceKind.DateText
- [ ] HudPieceKind.CombatMode
- [ ] HudPieceKind.Label
- [ ] HudPieceKind.CharacterSprite
- [ ] HudPieceKind.Weights
- [ ] HudPieceKind.PartyList

### HUD verbs (`HudVerb`, 10)

- [ ] HudVerb.Attack
- [ ] HudVerb.Cast
- [ ] HudVerb.Talk
- [ ] HudVerb.Look
- [ ] HudVerb.Get
- [ ] HudVerb.Drop
- [ ] HudVerb.Move
- [ ] HudVerb.Use
- [ ] HudVerb.Rest
- [ ] HudVerb.Combat

### HUD panel views (`HudPanelView`, 3)

- [ ] HudPanelView.Always
- [ ] HudPanelView.Inventory
- [ ] HudPanelView.Portrait

### Kit triggers (`KitTrigger`, 18)

- [ ] KitTrigger.Create
- [ ] KitTrigger.EachTurn
- [ ] KitTrigger.OnKilled
- [ ] KitTrigger.OnLeaderDestroyed
- [ ] KitTrigger.OnPartDestroyed
- [ ] KitTrigger.OnHit
- [ ] KitTrigger.OnHealthBelow
- [ ] KitTrigger.OnSeesTarget
- [ ] KitTrigger.OnLosesTarget
- [ ] KitTrigger.OnStrikes
- [ ] KitTrigger.OnCollide
- [ ] KitTrigger.OnStuck
- [ ] KitTrigger.OnPartGrown
- [ ] KitTrigger.OnPartEmerges
- [ ] KitTrigger.OnAilmentGained
- [ ] KitTrigger.OnAilmentCured
- [ ] KitTrigger.OnHealed
- [ ] KitTrigger.OnProtected

### Kit AI (`KitAi`, 3)

- [ ] KitAi.Engine
- [ ] KitAi.Mixed
- [ ] KitAi.Events

### Kit part movement (`KitPartMovement`, 4)

- [ ] KitPartMovement.FollowsTrail
- [ ] KitPartMovement.StaysBeside
- [ ] KitPartMovement.Free
- [ ] KitPartMovement.DoesNotMove

### Kit stat rules (`KitStatRule`, 3)

- [ ] KitStatRule.Combined
- [ ] KitStatRule.Separate
- [ ] KitStatRule.AsCreature

### Kit rooms (`KitRoom`, 3)

- [ ] KitRoom.Trail
- [ ] KitRoom.SolidBlock
- [ ] KitRoom.Rooted

### Kit piece kinds (`KitPieceKind`, 3)

- [ ] KitPieceKind.Object
- [ ] KitPieceKind.Book
- [ ] KitPieceKind.Container

### Verbose kinds (`VerboseKind`, 30)

- [ ] VerboseKind.Hungry
- [ ] VerboseKind.VeryHungry
- [ ] VerboseKind.Starving
- [ ] VerboseKind.Hurt
- [ ] VerboseKind.Fleeing
- [ ] VerboseKind.CallForHelp
- [ ] VerboseKind.TheftWarning
- [ ] VerboseKind.HeardNoise
- [ ] VerboseKind.WrongKey
- [ ] VerboseKind.LockpickFailed
- [ ] VerboseKind.Uneasy
- [ ] VerboseKind.Munching
- [ ] VerboseKind.WantsFood
- [ ] VerboseKind.FoodStolen
- [ ] VerboseKind.WaiterAsks
- [ ] VerboseKind.WaiterServes
- [ ] VerboseKind.CantSit
- [ ] VerboseKind.OutdoorsOnly
- [ ] VerboseKind.FeelingCold
- [ ] VerboseKind.VeryCold
- [ ] VerboseKind.Frostbite
- [ ] VerboseKind.Frozen
- [ ] VerboseKind.WarmingUp
- [ ] VerboseKind.FeelingHot
- [ ] VerboseKind.VeryHot
- [ ] VerboseKind.Heatstroke
- [ ] VerboseKind.Scorched
- [ ] VerboseKind.CoolingDown
- [ ] VerboseKind.PartyFull
- [ ] VerboseKind.CarryFull

### Traps (`TrapKind`, 3)

- [ ] TrapKind.Ground
- [ ] TrapKind.Shooting
- [ ] TrapKind.Explosive

### Trap triggers (`TrapTrigger`, 2)

- [ ] TrapTrigger.StepOn
- [ ] TrapTrigger.LineOfFire

### Trap ailments (`TrapAilment`, 4)

- [ ] TrapAilment.None
- [ ] TrapAilment.Poisoned
- [ ] TrapAilment.Asleep
- [ ] TrapAilment.Paralyzed

### Tile effect triggers (`TileEffectTrigger`, 3)

- [ ] TileEffectTrigger.OnEnter
- [ ] TileEffectTrigger.OnStay
- [ ] TileEffectTrigger.OnExit

### Doors (`DoorOpening`, 4)

- [ ] DoorOpening.Swing
- [ ] DoorOpening.Animation
- [ ] DoorOpening.Slide
- [ ] DoorOpening.Fade

### Stairs (`StairsKind`, 2)

- [ ] StairsKind.Stairs
- [ ] StairsKind.Ladder

### Levers (`LeverKind`, 3)

- [ ] LeverKind.Lever
- [ ] LeverKind.Switch
- [ ] LeverKind.Button

### Lights (`LightGives`, 3)

- [ ] LightGives.ExultLevels
- [ ] LightGives.DuskLook
- [ ] LightGives.FullDaylight

### Weather (`WeatherKind`, 5)

- [ ] WeatherKind.Clear
- [ ] WeatherKind.Rain
- [ ] WeatherKind.Snow
- [ ] WeatherKind.Hail
- [ ] WeatherKind.Storm

### Eggs (`EggKind`, 9)

- [ ] EggKind.Monster
- [ ] EggKind.Music
- [ ] EggKind.Sound
- [ ] EggKind.Usecode
- [ ] EggKind.Missile
- [ ] EggKind.Teleport
- [ ] EggKind.Weather
- [ ] EggKind.Path
- [ ] EggKind.Button

### Egg criteria (`EggCriteria`, 8)

- [ ] EggCriteria.CachedIn
- [ ] EggCriteria.PartyNear
- [ ] EggCriteria.AvatarNear
- [ ] EggCriteria.AvatarFar
- [ ] EggCriteria.AvatarFootpad
- [ ] EggCriteria.PartyFootpad
- [ ] EggCriteria.SomethingOn
- [ ] EggCriteria.External

### Join growth (`JoinGrowth`, 3)

- [ ] JoinGrowth.OurEngine
- [ ] JoinGrowth.Ultima7
- [ ] JoinGrowth.Both

### Item categories (`ReferencedItemCategory`, 6)

- [ ] ReferencedItemCategory.Weapon
- [ ] ReferencedItemCategory.Armor
- [ ] ReferencedItemCategory.Item
- [ ] ReferencedItemCategory.Book
- [ ] ReferencedItemCategory.Object
- [ ] ReferencedItemCategory.Container

### Mouse pointers (`MousePointerKind`, 10)

- [ ] MousePointerKind.Hand
- [ ] MousePointerKind.RedX
- [ ] MousePointerKind.GreenSelect
- [ ] MousePointerKind.TooHeavy
- [ ] MousePointerKind.OutOfRange
- [ ] MousePointerKind.OutOfAmmo
- [ ] MousePointerKind.WontFit
- [ ] MousePointerKind.GreenSquare
- [ ] MousePointerKind.Blocked
- [ ] MousePointerKind.Attack

### Hit targets (`HitTargetKind`, 3)

- [ ] HitTargetKind.Any
- [ ] HitTargetKind.Character
- [ ] HitTargetKind.Object

### Sound attributes (`SoundAttributeMode`, 4)

- [ ] SoundAttributeMode.UncompressedNotStreamed
- [ ] SoundAttributeMode.CompressedNotStreamed
- [ ] SoundAttributeMode.UncompressOnLoadNotStreamed
- [ ] SoundAttributeMode.CompressedStreamed

### Facing (`SpriteDirection`, 8)

- [ ] SpriteDirection.North
- [ ] SpriteDirection.NorthEast
- [ ] SpriteDirection.East
- [ ] SpriteDirection.SouthEast
- [ ] SpriteDirection.South
- [ ] SpriteDirection.SouthWest
- [ ] SpriteDirection.West
- [ ] SpriteDirection.NorthWest

### Genders (`CharacterGender`, 2)

- [ ] CharacterGender.Male
- [ ] CharacterGender.Female

### Answers (`Answer`, 4)

- [ ] Answer.Accept
- [ ] Answer.TooLow
- [ ] Answer.Counter
- [ ] Answer.GiveUp

### Object (all types) (`WorldObject`, 88)

- [ ] WorldObject.Id (Int32)
- [ ] WorldObject.Container (ContainerData)
- [ ] WorldObject.Book (BookData)
- [ ] WorldObject.UpgradedFrom (String)
- [ ] WorldObject.OwnerKitId (Int32)
- [ ] WorldObject.Name (String)
- [ ] WorldObject.Description (String)
- [ ] WorldObject.IconPath (String)
- [ ] WorldObject.IsPortable (Boolean)
- [ ] WorldObject.Volume (Double)
- [ ] WorldObject.IsStackable (Boolean)
- [ ] WorldObject.MaxStackSize (Int32)
- [ ] WorldObject.IsContainer (Boolean)
- [ ] WorldObject.IsInteractable (Boolean)
- [ ] WorldObject.IsNpc (Boolean)
- [ ] WorldObject.IsCellStackable (Boolean)
- [ ] WorldObject.AllowCellElevation (Boolean)
- [ ] WorldObject.SizeX (Int32)
- [ ] WorldObject.SizeY (Int32)
- [ ] WorldObject.SizeZ (Int32)
- [ ] WorldObject.SolidOffsetX (Int32)
- [ ] WorldObject.SolidOffsetY (Int32)
- [ ] WorldObject.Occludes (Boolean)
- [ ] WorldObject.SoundPasses (Boolean)
- [ ] WorldObject.IsSolid (Boolean)
- [ ] WorldObject.IsFloorTile (Boolean)
- [ ] WorldObject.IsTwoHanded (Boolean)
- [ ] WorldObject.Weight (Double)
- [ ] WorldObject.UseAs (ObjectUse)
- [ ] WorldObject.Type (ObjectType)
- [ ] WorldObject.TypeChosen (Boolean)
- [ ] WorldObject.SpriteGroup (String)
- [ ] WorldObject.SpriteName (String)
- [ ] WorldObject.Price (Int32)
- [ ] WorldObject.BelongToId (Int32)
- [ ] WorldObject.FactionId (Int32)
- [ ] WorldObject.HitPoints (Int32)
- [ ] WorldObject.Defense (Int32)
- [ ] WorldObject.CannotBeDestroyed (Boolean)
- [ ] WorldObject.NoiseTiles (Int32)
- [ ] WorldObject.ThingSpots (List`1)
- [ ] WorldObject.IsPressurePlate (Boolean)
- [ ] WorldObject.DestroyedSoundResourceId (Int32)
- [ ] WorldObject.FramesAreStates (Boolean)
- [ ] WorldObject.Door (DoorSettings)
- [ ] WorldObject.Light (LightSettings)
- [ ] WorldObject.Bundle (BundleSettings)
- [ ] WorldObject.Ammo (AmmoSettings)
- [ ] WorldObject.Weapon (WeaponSettings)
- [ ] WorldObject.Armor (ArmorSettings)
- [ ] WorldObject.Magic (MagicSettings)
- [ ] WorldObject.Money (MoneySettings)
- [ ] WorldObject.Furniture (FurnitureSettings)
- [ ] WorldObject.VehicleRole (VehiclePartRole)
- [ ] WorldObject.TurnLooks (Dictionary`2)
- [ ] WorldObject.MovingLook (SpriteLink)
- [ ] WorldObject.Trap (TrapSettings)
- [ ] WorldObject.Window (WindowSettings)
- [ ] WorldObject.Ride (RideSettings)
- [ ] WorldObject.Plant (PlantSettings)
- [ ] WorldObject.Keychain (KeychainSettings)
- [ ] WorldObject.Sextant (SextantSettings)
- [ ] WorldObject.MapPicture (MapSettings)
- [ ] WorldObject.Food (FoodSettings)
- [ ] WorldObject.Potion (PotionSettings)
- [ ] WorldObject.Glass (GlassSettings)
- [ ] WorldObject.Spellbook (SpellbookSettings)
- [ ] WorldObject.Useable (UseableSettings)
- [ ] WorldObject.Lever (LeverSettings)
- [ ] WorldObject.Stairs (StairsSettings)
- [ ] WorldObject.Wall (WallSettings)
- [ ] WorldObject.Roof (RoofSettings)
- [ ] WorldObject.Clock (ClockSettings)
- [ ] WorldObject.Tool (ToolSettings)
- [ ] WorldObject.Crafting (CraftingSettings)
- [ ] WorldObject.Instrument (InstrumentSettings)
- [ ] WorldObject.Kite (KiteSettings)
- [ ] WorldObject.Explosive (ExplosiveSettings)
- [ ] WorldObject.Projectile (ProjectileSettings)
- [ ] WorldObject.Bedroll (BedrollSettings)
- [ ] WorldObject.Liquid (LiquidContainerSettings)
- [ ] WorldObject.Kit (ObjectKitSettings)
- [ ] WorldObject.LiquidSourceId (Int32)
- [ ] WorldObject.DollDesignId (Int32)
- [ ] WorldObject.FolderId (Int32)
- [ ] WorldObject.Worn (WornLookSettings)
- [ ] WorldObject.EventPages (List`1)
- [ ] WorldObject.LocalVariables (List`1)

### Weapon (`WeaponSettings`, 26)

- [ ] WeaponSettings.EquipSlot (Nullable`1)
- [ ] WeaponSettings.CustomSlotName (String)
- [ ] WeaponSettings.Damage (Int32)
- [ ] WeaponSettings.InHandSprite (SpriteLink)
- [ ] WeaponSettings.U8DamageModifier (Int32)
- [ ] WeaponSettings.U8DexAttackBonus (Int32)
- [ ] WeaponSettings.U8DexDefendBonus (Int32)
- [ ] WeaponSettings.U8ArmourBonus (Int32)
- [ ] WeaponSettings.DamageType (DamageType)
- [ ] WeaponSettings.Powers (WeaponPowers)
- [ ] WeaponSettings.Use (WeaponUse)
- [ ] WeaponSettings.RangeTiles (Int32)
- [ ] WeaponSettings.Swing (WeaponSwing)
- [ ] WeaponSettings.ShootSwing (WeaponSwing)
- [ ] WeaponSettings.AttackPose (String)
- [ ] WeaponSettings.ShootPose (String)
- [ ] WeaponSettings.Ammo (WeaponAmmo)
- [ ] WeaponSettings.AmmoFamily (String)
- [ ] WeaponSettings.Charges (Int32)
- [ ] WeaponSettings.GoneWhenEmpty (Boolean)
- [ ] WeaponSettings.ProjectileObjectId (Int32)
- [ ] WeaponSettings.Lucky (Boolean)
- [ ] WeaponSettings.AutoHit (Boolean)
- [ ] WeaponSettings.Returns (Boolean)
- [ ] WeaponSettings.AttackSoundResourceId (Int32)
- [ ] WeaponSettings.HitSoundResourceId (Int32)

### Armour (`ArmorSettings`, 8)

- [ ] ArmorSettings.EquipSlot (Nullable`1)
- [ ] ArmorSettings.CustomSlotName (String)
- [ ] ArmorSettings.ArmorPoints (Int32)
- [ ] ArmorSettings.Warmth (Int32)
- [ ] ArmorSettings.Cooling (Int32)
- [ ] ArmorSettings.U8KickBonus (Int32)
- [ ] ArmorSettings.Immunities (List`1)
- [ ] ArmorSettings.ImmuneSoundResourceId (Int32)

### Ammo (`AmmoSettings`, 11)

- [ ] AmmoSettings.PreferredEquipSlot (Nullable`1)
- [ ] AmmoSettings.PreferredCustomSlotName (String)
- [ ] AmmoSettings.Family (String)
- [ ] AmmoSettings.DamageBonus (Int32)
- [ ] AmmoSettings.Poisons (Boolean)
- [ ] AmmoSettings.Explodes (Boolean)
- [ ] AmmoSettings.HitSoundResourceId (Int32)
- [ ] AmmoSettings.FlyNorth (SpriteLink)
- [ ] AmmoSettings.FlyEast (SpriteLink)
- [ ] AmmoSettings.FlySouth (SpriteLink)
- [ ] AmmoSettings.FlyWest (SpriteLink)

### Container (`ContainerData`, 73)

- [ ] ContainerData.IsBodyContainer (Boolean)
- [ ] ContainerData.HitPoints (Int32)
- [ ] ContainerData.Defense (Int32)
- [ ] ContainerData.MaxVolume (Double)
- [ ] ContainerData.U6Columns (Int32)
- [ ] ContainerData.U6Rows (Int32)
- [ ] ContainerData.U6CellSize (Int32)
- [ ] ContainerData.U6EmptyCell (SpriteLink)
- [ ] ContainerData.PaperDollSpriteGroup (String)
- [ ] ContainerData.PaperDollSpriteName (String)
- [ ] ContainerData.Frame (BookTextFrame)
- [ ] ContainerData.OpenSoundResourceId (Int32)
- [ ] ContainerData.HasCloseButton (Boolean)
- [ ] ContainerData.CloseButtonSpriteGroup (String)
- [ ] ContainerData.CloseButtonSpriteName (String)
- [ ] ContainerData.CloseButtonX (Double)
- [ ] ContainerData.CloseButtonY (Double)
- [ ] ContainerData.CloseButtonOwnSize (Boolean)
- [ ] ContainerData.CloseSoundResourceId (Int32)
- [ ] ContainerData.NavigateSoundResourceId (Int32)
- [ ] ContainerData.PreferredEquipSlot (Nullable`1)
- [ ] ContainerData.PreferredCustomSlotName (String)
- [ ] ContainerData.IsLocked (Boolean)
- [ ] ContainerData.RequiredKeyCategory (ReferencedItemCategory)
- [ ] ContainerData.RequiredKeyItemId (Int32)
- [ ] ContainerData.LockedSpriteGroup (String)
- [ ] ContainerData.LockedSpriteName (String)
- [ ] ContainerData.MagicLockedSpriteGroup (String)
- [ ] ContainerData.MagicLockedSpriteName (String)
- [ ] ContainerData.OpenSpriteGroup (String)
- [ ] ContainerData.OpenSpriteName (String)
- [ ] ContainerData.IsMagicallyLocked (Boolean)
- [ ] ContainerData.ExtradimensionalStorage (Boolean)
- [ ] ContainerData.LockSoundResourceId (Int32)
- [ ] ContainerData.UnlockSoundResourceId (Int32)
- [ ] ContainerData.WrongKeySoundResourceId (Int32)
- [ ] ContainerData.LockpickBrokeSoundResourceId (Int32)
- [ ] ContainerData.LockedRattleSoundResourceId (Int32)
- [ ] ContainerData.PickLockDifficulty (Int32)
- [ ] ContainerData.EventPages (List`1)
- [ ] ContainerData.LocalVariables (List`1)
- [ ] ContainerData.StartingContents (List`1)
- [ ] ContainerData.Id (Int32)
- [ ] ContainerData.Name (String)
- [ ] ContainerData.Worn (WornLookSettings)
- [ ] ContainerData.BelongToId (Int32)
- [ ] ContainerData.Weight (Single)
- [ ] ContainerData.Volume (Single)
- [ ] ContainerData.Price (Int32)
- [ ] ContainerData.Destructible (Boolean)
- [ ] ContainerData.DestructibleSoundResourceId (Int32)
- [ ] ContainerData.CanBeSold (Boolean)
- [ ] ContainerData.CanBeTraded (Boolean)
- [ ] ContainerData.CanBeDropped (Boolean)
- [ ] ContainerData.CanBePicked (Boolean)
- [ ] ContainerData.SpriteGroup (String)
- [ ] ContainerData.SpriteName (String)
- [ ] ContainerData.ChatteredSpriteGroup (String)
- [ ] ContainerData.ChatteredSpriteName (String)
- [ ] ContainerData.DestroyedSpriteGroup (String)
- [ ] ContainerData.DestroyedSpriteName (String)
- [ ] ContainerData.FactionId (Int32)
- [ ] ContainerData.IsStackable (Boolean)
- [ ] ContainerData.AllowElevation (Boolean)
- [ ] ContainerData.SizeX (Int32)
- [ ] ContainerData.SizeY (Int32)
- [ ] ContainerData.SizeZ (Int32)
- [ ] ContainerData.SolidOffsetX (Int32)
- [ ] ContainerData.SolidOffsetY (Int32)
- [ ] ContainerData.Occludes (Boolean)
- [ ] ContainerData.SoundPasses (Boolean)
- [ ] ContainerData.IsSolid (Boolean)
- [ ] ContainerData.IsTwoHanded (Boolean)

### Book (`BookData`, 44)

- [ ] BookData.OpenSoundResourceId (Int32)
- [ ] BookData.CloseSoundResourceId (Int32)
- [ ] BookData.PageFlipSoundResourceId (Int32)
- [ ] BookData.PaperDollSpriteGroup (String)
- [ ] BookData.PaperDollSpriteName (String)
- [ ] BookData.TextFontSpriteName (String)
- [ ] BookData.LanguageId (Int32)
- [ ] BookData.Frames (List`1)
- [ ] BookData.FullContentXaml (String)
- [ ] BookData.Pages (List`1)
- [ ] BookData.U6Text (String)
- [ ] BookData.EventPages (List`1)
- [ ] BookData.LocalVariables (List`1)
- [ ] BookData.Id (Int32)
- [ ] BookData.Name (String)
- [ ] BookData.Worn (WornLookSettings)
- [ ] BookData.BelongToId (Int32)
- [ ] BookData.Weight (Single)
- [ ] BookData.Volume (Single)
- [ ] BookData.Price (Int32)
- [ ] BookData.Destructible (Boolean)
- [ ] BookData.DestructibleSoundResourceId (Int32)
- [ ] BookData.CanBeSold (Boolean)
- [ ] BookData.CanBeTraded (Boolean)
- [ ] BookData.CanBeDropped (Boolean)
- [ ] BookData.CanBePicked (Boolean)
- [ ] BookData.SpriteGroup (String)
- [ ] BookData.SpriteName (String)
- [ ] BookData.ChatteredSpriteGroup (String)
- [ ] BookData.ChatteredSpriteName (String)
- [ ] BookData.DestroyedSpriteGroup (String)
- [ ] BookData.DestroyedSpriteName (String)
- [ ] BookData.FactionId (Int32)
- [ ] BookData.IsStackable (Boolean)
- [ ] BookData.AllowElevation (Boolean)
- [ ] BookData.SizeX (Int32)
- [ ] BookData.SizeY (Int32)
- [ ] BookData.SizeZ (Int32)
- [ ] BookData.SolidOffsetX (Int32)
- [ ] BookData.SolidOffsetY (Int32)
- [ ] BookData.Occludes (Boolean)
- [ ] BookData.SoundPasses (Boolean)
- [ ] BookData.IsSolid (Boolean)
- [ ] BookData.IsTwoHanded (Boolean)

### Food (`FoodSettings`, 6)

- [ ] FoodSettings.IsLiquid (Boolean)
- [ ] FoodSettings.PutsOutFires (Boolean)
- [ ] FoodSettings.Undrinkable (Boolean)
- [ ] FoodSettings.Nutrition (Int32)
- [ ] FoodSettings.EatSoundResourceId (Int32)
- [ ] FoodSettings.Effects (List`1)

### Potion (`PotionSettings`, 3)

- [ ] PotionSettings.Effects (List`1)
- [ ] PotionSettings.DrinkSoundResourceId (Int32)
- [ ] PotionSettings.EmptyObjectId (Int32)

### Light (`LightSettings`, 13)

- [ ] LightSettings.LitSprite (SpriteLink)
- [ ] LightSettings.SpentSprite (SpriteLink)
- [ ] LightSettings.StartsLit (Boolean)
- [ ] LightSettings.Brightness (Int32)
- [ ] LightSettings.Gives (LightGives)
- [ ] LightSettings.BurnMinutes (Int32)
- [ ] LightSettings.LitSoundResourceId (Int32)
- [ ] LightSettings.OffSoundResourceId (Int32)
- [ ] LightSettings.SpentSoundResourceId (Int32)
- [ ] LightSettings.BurnsWhenLit (Boolean)
- [ ] LightSettings.BurnDamageMin (Int32)
- [ ] LightSettings.BurnDamageMax (Int32)
- [ ] LightSettings.SolidOnlyWhileLit (Boolean)

### Door (`DoorSettings`, 29)

- [ ] DoorSettings.OpenSprite (SpriteLink)
- [ ] DoorSettings.OpenOffsetX (Int32)
- [ ] DoorSettings.OpenOffsetY (Int32)
- [ ] DoorSettings.IIgsHinge (Boolean)
- [ ] DoorSettings.LockedSprite (SpriteLink)
- [ ] DoorSettings.StartsOpen (Boolean)
- [ ] DoorSettings.StartsLocked (Boolean)
- [ ] DoorSettings.RequiredKeyItemId (Int32)
- [ ] DoorSettings.PickLockDifficulty (Int32)
- [ ] DoorSettings.MagicallyLocked (Boolean)
- [ ] DoorSettings.Opening (DoorOpening)
- [ ] DoorSettings.OpeningSprite (SpriteLink)
- [ ] DoorSettings.ClosingSprite (SpriteLink)
- [ ] DoorSettings.SlideX (Int32)
- [ ] DoorSettings.SlideY (Int32)
- [ ] DoorSettings.SlideHidden (Boolean)
- [ ] DoorSettings.MotionMs (Int32)
- [ ] DoorSettings.NotByHand (Boolean)
- [ ] DoorSettings.OpensWithNeighbours (Boolean)
- [ ] DoorSettings.OpensByItself (Boolean)
- [ ] DoorSettings.OpensWithinCells (Int32)
- [ ] DoorSettings.StaysOpenMs (Int32)
- [ ] DoorSettings.OpenSoundResourceId (Int32)
- [ ] DoorSettings.CloseSoundResourceId (Int32)
- [ ] DoorSettings.UnlockSoundResourceId (Int32)
- [ ] DoorSettings.LockSoundResourceId (Int32)
- [ ] DoorSettings.WrongKeySoundResourceId (Int32)
- [ ] DoorSettings.LockpickBrokeSoundResourceId (Int32)
- [ ] DoorSettings.LockedRattleSoundResourceId (Int32)

### Key chain (`KeychainSettings`, 2)

- [ ] KeychainSettings.StartingKeyIds (List`1)
- [ ] KeychainSettings.AddKeySoundResourceId (Int32)

### Usable (`UseableSettings`, 6)

- [ ] UseableSettings.Charges (Int32)
- [ ] UseableSettings.RemovedWhenUsedUp (Boolean)
- [ ] UseableSettings.UsedUpSprite (SpriteLink)
- [ ] UseableSettings.AsksForTarget (Boolean)
- [ ] UseableSettings.Effects (List`1)
- [ ] UseableSettings.UseSoundResourceId (Int32)

### Tool (`ToolSettings`, 2)

- [ ] ToolSettings.ToolKind (String)
- [ ] ToolSettings.UseSoundResourceId (Int32)

### Furniture (`FurnitureSettings`, 12)

- [ ] FurnitureSettings.Facings (Dictionary`2)
- [ ] FurnitureSettings.CoverObjectId (Int32)
- [ ] FurnitureSettings.SitSoundResourceId (Int32)
- [ ] FurnitureSettings.AsksSleepHours (Boolean)
- [ ] FurnitureSettings.SleepQuestion (String)
- [ ] FurnitureSettings.SleepMinHours (Int32)
- [ ] FurnitureSettings.SleepMaxHours (Int32)
- [ ] FurnitureSettings.SleepDefaultHours (Int32)
- [ ] FurnitureSettings.SleepStepHours (Int32)
- [ ] FurnitureSettings.CancelSleepLine (String)
- [ ] FurnitureSettings.Muted (Boolean)
- [ ] FurnitureSettings.Volume (Int32)

### Bedroll (`BedrollSettings`, 3)

- [ ] BedrollSettings.SleepHours (Int32)
- [ ] BedrollSettings.WakeAtDawn (Boolean)
- [ ] BedrollSettings.LaidOutSprite (SpriteLink)

### Plant (`PlantSettings`, 11)

- [ ] PlantSettings.Stages (List`1)
- [ ] PlantSettings.HoursPerStage (Double)
- [ ] PlantSettings.ProduceObjectId (Int32)
- [ ] PlantSettings.ProduceQuantity (Int32)
- [ ] PlantSettings.HarvestToolKind (String)
- [ ] PlantSettings.OnlyWhenRipe (Boolean)
- [ ] PlantSettings.StageAfterHarvest (Int32)
- [ ] PlantSettings.RemovedWhenHarvested (Boolean)
- [ ] PlantSettings.HarvestSoundResourceId (Int32)
- [ ] PlantSettings.SeedObjectId (Int32)
- [ ] PlantSettings.SoilObjectId (Int32)

### Instrument (`InstrumentSettings`, 4)

- [ ] InstrumentSettings.SongSoundIds (List`1)
- [ ] InstrumentSettings.PlayingPose (String)
- [ ] InstrumentSettings.MusicBox (Boolean)
- [ ] InstrumentSettings.OpenSprite (SpriteLink)

### Liquid container (`LiquidContainerSettings`, 6)

- [ ] LiquidContainerSettings.Liquids (List`1)
- [ ] LiquidContainerSettings.StartsFullOfId (Int32)
- [ ] LiquidContainerSettings.FillSoundResourceId (Int32)
- [ ] LiquidContainerSettings.PourSoundResourceId (Int32)
- [ ] LiquidContainerSettings.SpillObjectId (Int32)
- [ ] LiquidContainerSettings.UsedUpWhenPouredOut (Boolean)

### Explosive (`ExplosiveSettings`, 10)

- [ ] ExplosiveSettings.LitByDoubleClick (Boolean)
- [ ] ExplosiveSettings.ExplodesWhenStruck (Boolean)
- [ ] ExplosiveSettings.FuseSeconds (Double)
- [ ] ExplosiveSettings.RadiusTiles (Int32)
- [ ] ExplosiveSettings.DamageMin (Int32)
- [ ] ExplosiveSettings.DamageMax (Int32)
- [ ] ExplosiveSettings.LitSprite (SpriteLink)
- [ ] ExplosiveSettings.ExplosionSprite (SpriteLink)
- [ ] ExplosiveSettings.FuseSoundResourceId (Int32)
- [ ] ExplosiveSettings.ExplosionSoundResourceId (Int32)

### Glass (`GlassSettings`, 2)

- [ ] GlassSettings.BreaksFromLifts (Int32)
- [ ] GlassSettings.ShardsObjectId (Int32)

### Trap (`TrapSettings`, 16)

- [ ] TrapSettings.Kind (TrapKind)
- [ ] TrapSettings.ProjectileObjectId (Int32)
- [ ] TrapSettings.TriggeredBy (TrapTrigger)
- [ ] TrapSettings.ShootDirection (Int32)
- [ ] TrapSettings.RangeTiles (Int32)
- [ ] TrapSettings.RadiusTiles (Int32)
- [ ] TrapSettings.ExplosionSprite (SpriteLink)
- [ ] TrapSettings.ExplosionSoundResourceId (Int32)
- [ ] TrapSettings.RemovedAfterExplosion (Boolean)
- [ ] TrapSettings.DamageMin (Int32)
- [ ] TrapSettings.DamageMax (Int32)
- [ ] TrapSettings.Ailment (TrapAilment)
- [ ] TrapSettings.Hidden (Boolean)
- [ ] TrapSettings.OneShot (Boolean)
- [ ] TrapSettings.RearmSeconds (Double)
- [ ] TrapSettings.TriggerSoundResourceId (Int32)

### Projectile (`ProjectileSettings`, 13)

- [ ] ProjectileSettings.SpeedTiles (Double)
- [ ] ProjectileSettings.RangeTiles (Int32)
- [ ] ProjectileSettings.DamageMin (Int32)
- [ ] ProjectileSettings.DamageMax (Int32)
- [ ] ProjectileSettings.Ailment (TrapAilment)
- [ ] ProjectileSettings.RotatesToDirection (Boolean)
- [ ] ProjectileSettings.Explodes (Boolean)
- [ ] ProjectileSettings.ExplodesAtEnd (Boolean)
- [ ] ProjectileSettings.RadiusTiles (Int32)
- [ ] ProjectileSettings.ExplosionSprite (SpriteLink)
- [ ] ProjectileSettings.LaunchSoundResourceId (Int32)
- [ ] ProjectileSettings.HitSoundResourceId (Int32)
- [ ] ProjectileSettings.ExplosionSoundResourceId (Int32)

### Spellbook (`SpellbookSettings`, 8)

- [ ] SpellbookSettings.Spells (List`1)
- [ ] SpellbookSettings.StartsWithAllSpells (Boolean)
- [ ] SpellbookSettings.U8Focus (Boolean)
- [ ] SpellbookSettings.U8FocusCharges (Int32)
- [ ] SpellbookSettings.AllowedCharacterIds (List`1)
- [ ] SpellbookSettings.OpenBookSprite (SpriteLink)
- [ ] SpellbookSettings.BookmarkSprite (SpriteLink)
- [ ] SpellbookSettings.PageTurnSoundResourceId (Int32)

### Lever (`LeverSettings`, 6)

- [ ] LeverSettings.Kind (LeverKind)
- [ ] LeverSettings.OnSprite (SpriteLink)
- [ ] LeverSettings.StartsOn (Boolean)
- [ ] LeverSettings.ButtonResetSeconds (Double)
- [ ] LeverSettings.OnSoundResourceId (Int32)
- [ ] LeverSettings.OffSoundResourceId (Int32)

### Stairs (`StairsSettings`, 4)

- [ ] StairsSettings.Kind (StairsKind)
- [ ] StairsSettings.RisesToward (SpriteDirection)
- [ ] StairsSettings.ClimbSoundResourceId (Int32)
- [ ] StairsSettings.DesignId (Int32)

### Vehicle (`VehicleSettings`, 8)

- [ ] VehicleSettings.Movement (MovementKind)
- [ ] VehicleSettings.CellsPerSecond (Double)
- [ ] VehicleSettings.DeedObjectId (Int32)
- [ ] VehicleSettings.NeedDeedText (String)
- [ ] VehicleSettings.StartSoundResourceId (Int32)
- [ ] VehicleSettings.MovingSoundResourceId (Int32)
- [ ] VehicleSettings.StopSoundResourceId (Int32)
- [ ] VehicleSettings.DashboardDollId (Int32)

### Ride (`RideSettings`, 9)

- [ ] RideSettings.Kind (MovementKind)
- [ ] RideSettings.Idle (SpriteLink[])
- [ ] RideSettings.Mounted (SpriteLink[])
- [ ] RideSettings.Moving (SpriteLink[])
- [ ] RideSettings.DeedObjectId (Int32)
- [ ] RideSettings.NeedDeedText (String)
- [ ] RideSettings.Sails (Boolean)
- [ ] RideSettings.BoardSoundResourceId (Int32)
- [ ] RideSettings.LeaveSoundResourceId (Int32)

### Kite (`KiteSettings`, 11)

- [ ] KiteSettings.FlyFloors (Int32)
- [ ] KiteSettings.RiseFirstFrame (Int32)
- [ ] KiteSettings.RiseLastFrame (Int32)
- [ ] KiteSettings.FlyFirstFrame (Int32)
- [ ] KiteSettings.FlyLastFrame (Int32)
- [ ] KiteSettings.LandFirstFrame (Int32)
- [ ] KiteSettings.LandLastFrame (Int32)
- [ ] KiteSettings.FrameMilliseconds (Int32)
- [ ] KiteSettings.FlySeconds (Int32)
- [ ] KiteSettings.OutdoorsOnly (Boolean)
- [ ] KiteSettings.SoundResourceId (Int32)

### Sextant (`SextantSettings`, 3)

- [ ] SextantSettings.OriginCellX (Int32)
- [ ] SextantSettings.OriginCellY (Int32)
- [ ] SextantSettings.TilesPerDegree (Int32)

### Money (`MoneySettings`, 1)

- [ ] MoneySettings.CurrencyId (Int32)

### Bundle (`BundleSettings`, 1)

- [ ] BundleSettings.Levels (List`1)

### Roof (`RoofSettings`, 1)

- [ ] RoofSettings.HeightLifts (Int32)

### Wall (`WallSettings`, 1)

- [ ] WallSettings.DesignId (Int32)

### Object Kit (`ObjectKitSettings`, 1)

- [ ] ObjectKitSettings.Looks (Dictionary`2)

### Worn look (`WornLookSettings`, 5)

- [ ] WornLookSettings.Look (SpriteLink)
- [ ] WornLookSettings.LeftHand (SpriteLink)
- [ ] WornLookSettings.Female (SpriteLink)
- [ ] WornLookSettings.OffsetX (Int32)
- [ ] WornLookSettings.OffsetY (Int32)

### Weapon in hand (`WeaponInHandSettings`, 2)

- [ ] WeaponInHandSettings.Smooth (Boolean)
- [ ] WeaponInHandSettings.SwingFrames (Int32)

### Crafting (`CraftingSettings`, 3)

- [ ] CraftingSettings.Recipes (List`1)
- [ ] CraftingSettings.WorkingSprite (SpriteLink)
- [ ] CraftingSettings.Hint (String)

### Slider (`SliderSettings`, 16)

- [ ] SliderSettings.Background (SpriteLink)
- [ ] SliderSettings.LeftArrow (SpriteLink)
- [ ] SliderSettings.RightArrow (SpriteLink)
- [ ] SliderSettings.Diamond (SpriteLink)
- [ ] SliderSettings.CheckMark (SpriteLink)
- [ ] SliderSettings.SliderX (Int32)
- [ ] SliderSettings.SliderY (Int32)
- [ ] SliderSettings.TrackWidth (Int32)
- [ ] SliderSettings.NumberX (Int32)
- [ ] SliderSettings.NumberY (Int32)
- [ ] SliderSettings.CheckX (Int32)
- [ ] SliderSettings.CheckY (Int32)
- [ ] SliderSettings.ClickSoundResourceId (Int32)
- [ ] SliderSettings.QuantityQuestion (String)
- [ ] SliderSettings.Style (SliderStyle)
- [ ] SliderSettings.Custom (CustomSliderDesign)

### Placed object (`PlacedItemInstance`, 23)

- [ ] PlacedItemInstance.KitBodyId (Int32)
- [ ] PlacedItemInstance.KitIndex (Int32)
- [ ] PlacedItemInstance.FineX (Int32)
- [ ] PlacedItemInstance.FineY (Int32)
- [ ] PlacedItemInstance.Category (ReferencedItemCategory)
- [ ] PlacedItemInstance.ItemId (Int32)
- [ ] PlacedItemInstance.BelongsToId (Int32)
- [ ] PlacedItemInstance.X (Int32)
- [ ] PlacedItemInstance.Y (Int32)
- [ ] PlacedItemInstance.InstanceId (Int32)
- [ ] PlacedItemInstance.Contents (List`1)
- [ ] PlacedItemInstance.IsLockedRuntime (Nullable`1)
- [ ] PlacedItemInstance.IsMagicLockedRuntime (Nullable`1)
- [ ] PlacedItemInstance.IsOpenRuntime (Nullable`1)
- [ ] PlacedItemInstance.Z (Int32)
- [ ] PlacedItemInstance.OffsetX (Int32)
- [ ] PlacedItemInstance.OffsetY (Int32)
- [ ] PlacedItemInstance.LiesUnder (Boolean)
- [ ] PlacedItemInstance.HangsOnWall (Boolean)
- [ ] PlacedItemInstance.StaysPut (Boolean)
- [ ] PlacedItemInstance.OwnContents (List`1)
- [ ] PlacedItemInstance.OwnKeyItemId (Nullable`1)
- [ ] PlacedItemInstance.OwnPickLockDifficulty (Nullable`1)

### Carried item (`InventoryItemInstance`, 25)

- [ ] InventoryItemInstance.InstanceId (Int32)
- [ ] InventoryItemInstance.Category (ReferencedItemCategory)
- [ ] InventoryItemInstance.ItemId (Int32)
- [ ] InventoryItemInstance.Quantity (Int32)
- [ ] InventoryItemInstance.HudCellRuntime (Int32)
- [ ] InventoryItemInstance.ContainerX (Double)
- [ ] InventoryItemInstance.ContainerY (Double)
- [ ] InventoryItemInstance.Contents (List`1)
- [ ] InventoryItemInstance.LearnedSpellsRuntime (List`1)
- [ ] InventoryItemInstance.IsLitRuntime (Nullable`1)
- [ ] InventoryItemInstance.BurnLeftRuntime (Double)
- [ ] InventoryItemInstance.IsSpentRuntime (Boolean)
- [ ] InventoryItemInstance.FrameRuntime (Int32)
- [ ] InventoryItemInstance.FacingRuntime (SpriteDirection)
- [ ] InventoryItemInstance.KitStateRuntime (String)
- [ ] InventoryItemInstance.HitPointsRuntime (Int32)
- [ ] InventoryItemInstance.KeyIdsRuntime (List`1)
- [ ] InventoryItemInstance.ChargesRuntime (Int32)
- [ ] InventoryItemInstance.LiquidIdRuntime (Nullable`1)
- [ ] InventoryItemInstance.BelongsToId (Int32)
- [ ] InventoryItemInstance.IsLockedRuntime (Nullable`1)
- [ ] InventoryItemInstance.IsMagicLockedRuntime (Nullable`1)
- [ ] InventoryItemInstance.DollRuntime (DollState)
- [ ] InventoryItemInstance.CursedRuntime (Nullable`1)
- [ ] InventoryItemInstance.EnchantsRuntime (List`1)

### Character (`CharacterDefinition`, 73)

- [ ] CharacterDefinition.Id (Int32)
- [ ] CharacterDefinition.Name (String)
- [ ] CharacterDefinition.Age (Int32)
- [ ] CharacterDefinition.Gender (CharacterGender)
- [ ] CharacterDefinition.ClassName (String)
- [ ] CharacterDefinition.FactionId (Int32)
- [ ] CharacterDefinition.FaceSpriteGroup (String)
- [ ] CharacterDefinition.FaceSpriteName (String)
- [ ] CharacterDefinition.U6OwnFace (String)
- [ ] CharacterDefinition.BarkColor (String)
- [ ] CharacterDefinition.BarkFont (String)
- [ ] CharacterDefinition.StatValues (Dictionary`2)
- [ ] CharacterDefinition.PoseSprites (Dictionary`2)
- [ ] CharacterDefinition.GivesLiquidFoodId (Int32)
- [ ] CharacterDefinition.GivesLiquidBark (String)
- [ ] CharacterDefinition.GivesLiquidSoundResourceId (Int32)
- [ ] CharacterDefinition.WaiterServesFoodIds (List`1)
- [ ] CharacterDefinition.LocksHouseDoor (Boolean)
- [ ] CharacterDefinition.IsTestPlayer (Boolean)
- [ ] CharacterDefinition.Schedules (List`1)
- [ ] CharacterDefinition.ScheduleRules (List`1)
- [ ] CharacterDefinition.TalkCommands (List`1)
- [ ] CharacterDefinition.Survival (SurvivalSettings)
- [ ] CharacterDefinition.IsHuman (Boolean)
- [ ] CharacterDefinition.DeathDrops (List`1)
- [ ] CharacterDefinition.BreaksClosedDoors (Boolean)
- [ ] CharacterDefinition.Verbose (VerboseLines)
- [ ] CharacterDefinition.Kit (CharacterKitSettings)
- [ ] CharacterDefinition.Immortal (Boolean)
- [ ] CharacterDefinition.RequiresWeapon (Boolean)
- [ ] CharacterDefinition.RequiredWeaponId (Int32)
- [ ] CharacterDefinition.RequiresSpell (Boolean)
- [ ] CharacterDefinition.RequiredSpellName (String)
- [ ] CharacterDefinition.Joining (JoiningSettings)
- [ ] CharacterDefinition.DamageResponses (List`1)
- [ ] CharacterDefinition.GetsBackUp (Boolean)
- [ ] CharacterDefinition.BackUpMinSeconds (Int32)
- [ ] CharacterDefinition.BackUpMaxSeconds (Int32)
- [ ] CharacterDefinition.BackUpNotFrom (List`1)
- [ ] CharacterDefinition.U8MaxStrength (Int32)
- [ ] CharacterDefinition.U8MaxDexterity (Int32)
- [ ] CharacterDefinition.U8MaxIntelligence (Int32)
- [ ] CharacterDefinition.DeathPieces (List`1)
- [ ] CharacterDefinition.U8SurrenderPercent (Int32)
- [ ] CharacterDefinition.U8SurrenderWords (String)
- [ ] CharacterDefinition.U8ShieldPercent (Int32)
- [ ] CharacterDefinition.FooledByFeignDeath (Boolean)
- [ ] CharacterDefinition.CanHear (Boolean)
- [ ] CharacterDefinition.HearingTiles (Int32)
- [ ] CharacterDefinition.Blind (Boolean)
- [ ] CharacterDefinition.BloodSpriteName (String)
- [ ] CharacterDefinition.Body (BodySettings)
- [ ] CharacterDefinition.EventPages (List`1)
- [ ] CharacterDefinition.SizeX (Int32)
- [ ] CharacterDefinition.SizeY (Int32)
- [ ] CharacterDefinition.SizeZ (Int32)
- [ ] CharacterDefinition.IsInParty (Boolean)
- [ ] CharacterDefinition.CanCastMagic (Boolean)
- [ ] CharacterDefinition.Movement (MovementKind)
- [ ] CharacterDefinition.LevelLock (Int32)
- [ ] CharacterDefinition.Levels (LevelSettings)
- [ ] CharacterDefinition.LevelGraphColor (String)
- [ ] CharacterDefinition.KnownLanguages (List`1)
- [ ] CharacterDefinition.AttackMode (AttackMode)
- [ ] CharacterDefinition.U6CombatMode (String)
- [ ] CharacterDefinition.U6LevelNoticed (Int32)
- [ ] CharacterDefinition.CombatProtected (Boolean)
- [ ] CharacterDefinition.Inventory (List`1)
- [ ] CharacterDefinition.EquippedSlots (Dictionary`2)
- [ ] CharacterDefinition.CustomEquippedSlots (Dictionary`2)
- [ ] CharacterDefinition.MagicAppliedRuntime (List`1)
- [ ] CharacterDefinition.MagicWornRuntime (List`1)
- [ ] CharacterDefinition.Paperdoll (PaperdollDefinition)

### Placed character (`PlacedCharacter`, 13)

- [ ] PlacedCharacter.Id (Int32)
- [ ] PlacedCharacter.CharacterId (Int32)
- [ ] PlacedCharacter.X (Int32)
- [ ] PlacedCharacter.Y (Int32)
- [ ] PlacedCharacter.PoseId (Int32)
- [ ] PlacedCharacter.Facing (SpriteDirection)
- [ ] PlacedCharacter.Floor (Int32)
- [ ] PlacedCharacter.Dead (Boolean)
- [ ] PlacedCharacter.BodyInstanceId (Int32)
- [ ] PlacedCharacter.SavedCharacterIndex (Int32)
- [ ] PlacedCharacter.PixelXRuntime (Nullable`1)
- [ ] PlacedCharacter.PixelYRuntime (Nullable`1)
- [ ] PlacedCharacter.LiftRuntime (Nullable`1)

### Verbose lines (`VerboseLines`, 2)

- [ ] VerboseLines.Lines (Dictionary`2)
- [ ] VerboseLines.Disabled (HashSet`1)

### Body (`BodySettings`, 4)

- [ ] BodySettings.Weight (Single)
- [ ] BodySettings.Volume (Single)
- [ ] BodySettings.TooHeavy (Boolean)
- [ ] BodySettings.NoBody (Boolean)

### Survival (`SurvivalSettings`, 19)

- [ ] SurvivalSettings.CanGetHungry (Boolean)
- [ ] SurvivalSettings.EatsOwnFood (Boolean)
- [ ] SurvivalSettings.EatsCarriedFood (Boolean)
- [ ] SurvivalSettings.GoesToInn (Boolean)
- [ ] SurvivalSettings.InnX (Int32)
- [ ] SurvivalSettings.InnY (Int32)
- [ ] SurvivalSettings.InnZonePurpose (String)
- [ ] SurvivalSettings.StartingFood (Int32)
- [ ] SurvivalSettings.HungryAtOrBelow (Int32)
- [ ] SurvivalSettings.FoodUsedPerHourMax (Int32)
- [ ] SurvivalSettings.StarvingChancePercent (Int32)
- [ ] SurvivalSettings.StarvingDamage (Int32)
- [ ] SurvivalSettings.PoisonWearsOff (Boolean)
- [ ] SurvivalSettings.PoisonCureMinSeconds (Int32)
- [ ] SurvivalSettings.PoisonCureMaxSeconds (Int32)
- [ ] SurvivalSettings.PoisonDamageMax (Int32)
- [ ] SurvivalSettings.Immunities (Ailment)
- [ ] SurvivalSettings.ColdImmune (Boolean)
- [ ] SurvivalSettings.HeatImmune (Boolean)

### Joining (`JoiningSettings`, 7)

- [ ] JoiningSettings.Growth (JoinGrowth)
- [ ] JoiningSettings.NoSplitFrom (List`1)
- [ ] JoiningSettings.TrailSpriteName (String)
- [ ] JoiningSettings.TrailHurts (Boolean)
- [ ] JoiningSettings.TrailDamage (Int32)
- [ ] JoiningSettings.JoinedSprite (SpriteLink)
- [ ] JoiningSettings.Rules (List`1)

### Levels (`LevelSettings`, 2)

- [ ] LevelSettings.MaxLevel (Int32)
- [ ] LevelSettings.Steps (List`1)

### Kit settings (`CharacterKitSettings`, 16)

- [ ] CharacterKitSettings.Enabled (Boolean)
- [ ] CharacterKitSettings.Ai (KitAi)
- [ ] CharacterKitSettings.StatRule (KitStatRule)
- [ ] CharacterKitSettings.Room (KitRoom)
- [ ] CharacterKitSettings.Events (List`1)
- [ ] CharacterKitSettings.TrailCharacterId (Int32)
- [ ] CharacterKitSettings.TrailLength (Int32)
- [ ] CharacterKitSettings.TrailLooks (KitTrailLooks)
- [ ] CharacterKitSettings.NoReverse (Boolean)
- [ ] CharacterKitSettings.HeadSeeks (Boolean)
- [ ] CharacterKitSettings.DamageToLeader (Int32)
- [ ] CharacterKitSettings.PartsCanBeHit (Boolean)
- [ ] CharacterKitSettings.PartsBlock (Boolean)
- [ ] CharacterKitSettings.LeaderDeathEndsAll (Boolean)
- [ ] CharacterKitSettings.PartKinds (List`1)
- [ ] CharacterKitSettings.Grower (KitGrower)

### Kit piece (`KitPiece`, 9)

- [ ] KitPiece.Kind (KitPieceKind)
- [ ] KitPiece.Id (Int32)
- [ ] KitPiece.X (Int32)
- [ ] KitPiece.Y (Int32)
- [ ] KitPiece.Lift (Int32)
- [ ] KitPiece.Facing (SpriteDirection)
- [ ] KitPiece.StartsOpen (Nullable`1)
- [ ] KitPiece.StartsLocked (Nullable`1)
- [ ] KitPiece.StartsLit (Nullable`1)

### Kit event page (`KitEventPage`, 6)

- [ ] KitEventPage.Trigger (KitTrigger)
- [ ] KitEventPage.Part (Int32)
- [ ] KitEventPage.Ailment (Ailment)
- [ ] KitEventPage.Value (Int32)
- [ ] KitEventPage.Note (String)
- [ ] KitEventPage.Commands (List`1)

### Kit grower (`KitGrower`, 5)

- [ ] KitGrower.Enabled (Boolean)
- [ ] KitGrower.EveryTurns (Int32)
- [ ] KitGrower.Most (Int32)
- [ ] KitGrower.Radius (Int32)
- [ ] KitGrower.OnlyOnSpots (Boolean)

### Schedule entry (`ScheduleEntry`, 12)

- [ ] ScheduleEntry.Period (Int32)
- [ ] ScheduleEntry.Type (ScheduleType)
- [ ] ScheduleEntry.X (Int32)
- [ ] ScheduleEntry.Y (Int32)
- [ ] ScheduleEntry.CustomName (String)
- [ ] ScheduleEntry.CustomCommands (List`1)
- [ ] ScheduleEntry.ZoneId (Int32)
- [ ] ScheduleEntry.ZonePurpose (String)
- [ ] ScheduleEntry.WorkAreaTiles (Int32)
- [ ] ScheduleEntry.OutputX (Int32)
- [ ] ScheduleEntry.OutputY (Int32)
- [ ] ScheduleEntry.WorkPose (String)

### Schedule rule (`ScheduleRule`, 7)

- [ ] ScheduleRule.Condition (ScheduleRuleCondition)
- [ ] ScheduleRule.InjuredAtOrBelowPercent (Int32)
- [ ] ScheduleRule.HealedAtPercent (Int32)
- [ ] ScheduleRule.VariableName (String)
- [ ] ScheduleRule.Comparison (ConditionComparisonOperator)
- [ ] ScheduleRule.Value (Double)
- [ ] ScheduleRule.Do (ScheduleEntry)

### Faction (`Faction`, 9)

- [ ] Faction.Id (Int32)
- [ ] Faction.Name (String)
- [ ] Faction.Notes (String)
- [ ] Faction.FaceSpriteGroup (String)
- [ ] Faction.FaceSpriteName (String)
- [ ] Faction.Relations (Dictionary`2)
- [ ] Faction.AttackPenalty (Int32)
- [ ] Faction.TheftPenalty (Int32)
- [ ] Faction.KillPenalty (Int32)

### Faction band (`FactionBand`, 4)

- [ ] FactionBand.Name (String)
- [ ] FactionBand.WidthPercent (Int32)
- [ ] FactionBand.Behavior (FactionBehavior)
- [ ] FactionBand.ColorHex (String)

### Stat (`StatDefinition`, 4)

- [ ] StatDefinition.Id (Int32)
- [ ] StatDefinition.Name (String)
- [ ] StatDefinition.Type (VariableValueType)
- [ ] StatDefinition.Kind (BuiltInStatKind)

### Damage response (`DamageResponse`, 3)

- [ ] DamageResponse.Type (DamageType)
- [ ] DamageResponse.Response (DamageResponseKind)
- [ ] DamageResponse.Amount (Int32)

### Magic effect (`MagicEffect`, 7)

- [ ] MagicEffect.Kind (MagicEffectKind)
- [ ] MagicEffect.Min (Int32)
- [ ] MagicEffect.Max (Int32)
- [ ] MagicEffect.CustomEffectId (Int32)
- [ ] MagicEffect.ThingId (Int32)
- [ ] MagicEffect.Seconds (Double)
- [ ] MagicEffect.CommonEventId (Int32)

### Magic bonus (`MagicBonus`, 3)

- [ ] MagicBonus.Kind (MagicBonusKind)
- [ ] MagicBonus.StatId (Int32)
- [ ] MagicBonus.Amount (Int32)

### Spell (`SpellDefinition`, 15)

- [ ] SpellDefinition.Name (String)
- [ ] SpellDefinition.Circle (Int32)
- [ ] SpellDefinition.ManaCost (Int32)
- [ ] SpellDefinition.Words (String)
- [ ] SpellDefinition.NeedsTarget (Boolean)
- [ ] SpellDefinition.ReagentObjectIds (List`1)
- [ ] SpellDefinition.Reagents (List`1)
- [ ] SpellDefinition.Effects (List`1)
- [ ] SpellDefinition.CastSoundResourceId (Int32)
- [ ] SpellDefinition.Icon (SpriteLink)
- [ ] SpellDefinition.MissileObjectId (Int32)
- [ ] SpellDefinition.RadiusTiles (Int32)
- [ ] SpellDefinition.Affects (SpellAffects)
- [ ] SpellDefinition.Animation (SpriteLink)
- [ ] SpellDefinition.School (String)

### Spell system (`SpellSystemSettings`, 2)

- [ ] SpellSystemSettings.Systems (List`1)
- [ ] SpellSystemSettings.ActiveId (Int32)

### Currency (`Currency`, 3)

- [ ] Currency.Id (Int32)
- [ ] Currency.Name (String)
- [ ] Currency.Value (Double)

### Shop (`ShopDefinition`, 8)

- [ ] ShopDefinition.SpeakerId (String)
- [ ] ShopDefinition.CurrencyObjectId (Int32)
- [ ] ShopDefinition.Root (ShopNode)
- [ ] ShopDefinition.Buys (List`1)
- [ ] ShopDefinition.Haggle (Boolean)
- [ ] ShopDefinition.HaggleTries (Int32)
- [ ] ShopDefinition.LowestPercent (Int32)
- [ ] ShopDefinition.Texts (ShopTexts)

### Shop item (`ShopItem`, 7)

- [ ] ShopItem.Category (ReferencedItemCategory)
- [ ] ShopItem.ItemId (Int32)
- [ ] ShopItem.Infinite (Boolean)
- [ ] ShopItem.Quantity (Int32)
- [ ] ShopItem.Price (Int32)
- [ ] ShopItem.PriceLine (String)
- [ ] ShopItem.SoldRuntime (Int32)

### Event page (book) (`BookEventPage`, 2)

- [ ] BookEventPage.Conditions (BookEventConditions)
- [ ] BookEventPage.Commands (List`1)

### Event conditions (`BookEventConditions`, 27)

- [ ] BookEventConditions.TriggerConditionBased (BookTriggerConditionBased)
- [ ] BookEventConditions.TriggerItemReference (ItemReference)
- [ ] BookEventConditions.SteppedOnBy (String)
- [ ] BookEventConditions.CombinedPartId (Int32)
- [ ] BookEventConditions.HitTarget (HitTargetKind)
- [ ] BookEventConditions.ConditionInACondition (Boolean)
- [ ] BookEventConditions.VariableConditions (List`1)
- [ ] BookEventConditions.ConditionEventTriggerCompleted (Boolean)
- [ ] BookEventConditions.EventCompletedReference (BookEventPageReference)
- [ ] BookEventConditions.EventCompletedExpectedState (Boolean)
- [ ] BookEventConditions.ConditionStatCondition (Boolean)
- [ ] BookEventConditions.StatConditions (List`1)
- [ ] BookEventConditions.ConditionCombineItem (Boolean)
- [ ] BookEventConditions.CombineItemSlot1 (CombineItemSlot)
- [ ] BookEventConditions.CombineItemSlot2 (CombineItemSlot)
- [ ] BookEventConditions.ConditionDropToSelf (Boolean)
- [ ] BookEventConditions.DropToSelfItemReference (ItemReference)
- [ ] BookEventConditions.ConditionJoinedParty (Boolean)
- [ ] BookEventConditions.JoinedPartyNpcId (Int32)
- [ ] BookEventConditions.JoinedPartyNpcName (String)
- [ ] BookEventConditions.ConditionDistance (Boolean)
- [ ] BookEventConditions.DistanceValue (Double)
- [ ] BookEventConditions.ConditionComplex (Boolean)
- [ ] BookEventConditions.ComplexConditions (List`1)
- [ ] BookEventConditions.CycleCondition (CycleConditionType)
- [ ] BookEventConditions.UntilConditions (List`1)
- [ ] BookEventConditions.CycleSpecificTimes (Int32)

### Game event (`GameEvent`, 7)

- [ ] GameEvent.KitBodyId (Int32)
- [ ] GameEvent.Id (Int32)
- [ ] GameEvent.Name (String)
- [ ] GameEvent.X (Int32)
- [ ] GameEvent.Y (Int32)
- [ ] GameEvent.Floor (Int32)
- [ ] GameEvent.EventPages (List`1)

### Game condition (`GameCondition`, 15)

- [ ] GameCondition.Kind (GameConditionKind)
- [ ] GameCondition.Not (Boolean)
- [ ] GameCondition.NextOperator (ComplexLogicOperator)
- [ ] GameCondition.CharacterId (Int32)
- [ ] GameCondition.Item (ItemReference)
- [ ] GameCondition.VariableName (String)
- [ ] GameCondition.Comparison (ConditionComparisonOperator)
- [ ] GameCondition.Value (String)
- [ ] GameCondition.StatId (Int32)
- [ ] GameCondition.Gender (CharacterGender)
- [ ] GameCondition.Number (Int32)
- [ ] GameCondition.Number2 (Int32)
- [ ] GameCondition.SoundId (Int32)
- [ ] GameCondition.On (Boolean)
- [ ] GameCondition.EventName (String)

### Advanced If group (`ComplexConditionGroup`, 2)

- [ ] ComplexConditionGroup.Name (String)
- [ ] ComplexConditionGroup.SubConditions (List`1)

### Advanced If test (`ComplexSubCondition`, 14)

- [ ] ComplexSubCondition.Type (ComplexSubConditionType)
- [ ] ComplexSubCondition.Invert (Boolean)
- [ ] ComplexSubCondition.NextOperator (ComplexLogicOperator)
- [ ] ComplexSubCondition.InACondition (VariableConditionEntry)
- [ ] ComplexSubCondition.EventCompletedReference (BookEventPageReference)
- [ ] ComplexSubCondition.EventCompletedExpectedState (Boolean)
- [ ] ComplexSubCondition.StatCondition (StatConditionEntry)
- [ ] ComplexSubCondition.CombineItemSlot1 (CombineItemSlot)
- [ ] ComplexSubCondition.CombineItemSlot2 (CombineItemSlot)
- [ ] ComplexSubCondition.DropToSelfItemReference (ItemReference)
- [ ] ComplexSubCondition.JoinedPartyNpcId (Int32)
- [ ] ComplexSubCondition.JoinedPartyNpcName (String)
- [ ] ComplexSubCondition.TriggerItemReference (ItemReference)
- [ ] ComplexSubCondition.Game (GameCondition)

### Common event (`CommonEventDefinition`, 4)

- [ ] CommonEventDefinition.Id (Int32)
- [ ] CommonEventDefinition.Name (String)
- [ ] CommonEventDefinition.Parameters (List`1)
- [ ] CommonEventDefinition.Commands (List`1)

### Variable (`VariableDefinition`, 3)

- [ ] VariableDefinition.Id (Int32)
- [ ] VariableDefinition.Name (String)
- [ ] VariableDefinition.Type (VariableValueType)

### Map (`MapData`, 33)

- [ ] MapData.Id (Int32)
- [ ] MapData.MapName (String)
- [ ] MapData.Width (Int32)
- [ ] MapData.Height (Int32)
- [ ] MapData.WrapsAround (Boolean)
- [ ] MapData.IsCombatMap (Boolean)
- [ ] MapData.CombatMapId (Int32)
- [ ] MapData.CombatStarts (List`1)
- [ ] MapData.IsDungeon3D (Boolean)
- [ ] MapData.U5MinutesPerTurn (Int32)
- [ ] MapData.DungeonWalls (List`1)
- [ ] MapData.DungeonLook (DungeonLook)
- [ ] MapData.Tileset (TilesetDefinition)
- [ ] MapData.Layers (List`1)
- [ ] MapData.ObjectDatabasePath (String)
- [ ] MapData.TilePropertiesPath (String)
- [ ] MapData.Objects (List`1)
- [ ] MapData.Events (List`1)
- [ ] MapData.StartX (Int32)
- [ ] MapData.StartY (Int32)
- [ ] MapData.StartFloor (Int32)
- [ ] MapData.FiredPagesRuntime (List`1)
- [ ] MapData.Heights (List`1)
- [ ] MapData.Items (List`1)
- [ ] MapData.Characters (List`1)
- [ ] MapData.SpawnPoints (List`1)
- [ ] MapData.Weather (WeatherSettings)
- [ ] MapData.Ambient (AmbientSounds)
- [ ] MapData.Houses (List`1)
- [ ] MapData.KitAnchors (List`1)
- [ ] MapData.KitTiles (List`1)
- [ ] MapData.VehicleStates (List`1)
- [ ] MapData.Zones (List`1)

### Map settings (`MapSettings`, 15)

- [ ] MapSettings.Picture (SpriteLink)
- [ ] MapSettings.PaperdollSprite (SpriteLink)
- [ ] MapSettings.PictureLeft (Int32)
- [ ] MapSettings.PictureTop (Int32)
- [ ] MapSettings.PictureWidth (Int32)
- [ ] MapSettings.PictureHeight (Int32)
- [ ] MapSettings.OpenSoundResourceId (Int32)
- [ ] MapSettings.ShowLocation (Boolean)
- [ ] MapSettings.UseAs (Int32)
- [ ] MapSettings.LocationNeedsSextant (Boolean)
- [ ] MapSettings.OutdoorsOnly (Boolean)
- [ ] MapSettings.AreaLeft (Int32)
- [ ] MapSettings.AreaTop (Int32)
- [ ] MapSettings.AreaRight (Int32)
- [ ] MapSettings.AreaBottom (Int32)

### Map zone (`MapZone`, 12)

- [ ] MapZone.Id (Int32)
- [ ] MapZone.Name (String)
- [ ] MapZone.Purpose (String)
- [ ] MapZone.X (Int32)
- [ ] MapZone.Y (Int32)
- [ ] MapZone.Width (Int32)
- [ ] MapZone.Height (Int32)
- [ ] MapZone.Floor (Int32)
- [ ] MapZone.Color (String)
- [ ] MapZone.AmbientSoundId (Int32)
- [ ] MapZone.CombatMapId (Int32)
- [ ] MapZone.Darkness (Double)

### Spawn point (`SpawnPoint`, 33)

- [ ] SpawnPoint.KitBodyId (Int32)
- [ ] SpawnPoint.Id (Int32)
- [ ] SpawnPoint.X (Int32)
- [ ] SpawnPoint.Y (Int32)
- [ ] SpawnPoint.Floor (Int32)
- [ ] SpawnPoint.Kind (EggKind)
- [ ] SpawnPoint.Criteria (EggCriteria)
- [ ] SpawnPoint.Probability (Int32)
- [ ] SpawnPoint.Distance (Int32)
- [ ] SpawnPoint.Nocturnal (Boolean)
- [ ] SpawnPoint.Once (Boolean)
- [ ] SpawnPoint.AutoReset (Boolean)
- [ ] SpawnPoint.Entries (List`1)
- [ ] SpawnPoint.WanderTiles (Int32)
- [ ] SpawnPoint.Free (Boolean)
- [ ] SpawnPoint.SoundId (Int32)
- [ ] SpawnPoint.Continuous (Boolean)
- [ ] SpawnPoint.CommonEventId (Int32)
- [ ] SpawnPoint.ProjectileId (Int32)
- [ ] SpawnPoint.Direction (Int32)
- [ ] SpawnPoint.DelaySeconds (Double)
- [ ] SpawnPoint.RangeTiles (Int32)
- [ ] SpawnPoint.TeleportWorld (Int32)
- [ ] SpawnPoint.TeleportX (Int32)
- [ ] SpawnPoint.TeleportY (Int32)
- [ ] SpawnPoint.TeleportFloor (Int32)
- [ ] SpawnPoint.TeleportPath (Int32)
- [ ] SpawnPoint.PathNumber (Int32)
- [ ] SpawnPoint.WeatherKind (String)
- [ ] SpawnPoint.WeatherIntensity (Int32)
- [ ] SpawnPoint.WeatherMinutes (Int32)
- [ ] SpawnPoint.HatchedRuntime (Boolean)
- [ ] SpawnPoint.GoneRuntime (Boolean)

### Thing spot (`ThingSpot`, 4)

- [ ] ThingSpot.X (Int32)
- [ ] ThingSpot.Y (Int32)
- [ ] ThingSpot.Accepts (List`1)
- [ ] ThingSpot.StartsWith (Int32)

### Seat spot (`SeatSpot`, 2)

- [ ] SeatSpot.X (Double)
- [ ] SeatSpot.Y (Double)

### HUD (`HudDesign`, 14)

- [ ] HudDesign.Name (String)
- [ ] HudDesign.Width (Int32)
- [ ] HudDesign.Height (Int32)
- [ ] HudDesign.Frame (SpriteLink)
- [ ] HudDesign.Pieces (List`1)
- [ ] HudDesign.IntroCommands (List`1)
- [ ] HudDesign.CreateCommands (List`1)
- [ ] HudDesign.DiskSwap (DiskSwapScreen)
- [ ] HudDesign.CustomViews (List`1)
- [ ] HudDesign.InventoryViewName (String)
- [ ] HudDesign.PortraitViewName (String)
- [ ] HudDesign.InventoryKeys (String)
- [ ] HudDesign.PortraitKeys (String)
- [ ] HudDesign.DefaultView (Int32)

### HUD piece (`HudPiece`, 30)

- [ ] HudPiece.Id (Int32)
- [ ] HudPiece.Name (String)
- [ ] HudPiece.Kind (HudPieceKind)
- [ ] HudPiece.Locked (Boolean)
- [ ] HudPiece.ViewId (Int32)
- [ ] HudPiece.X (Int32)
- [ ] HudPiece.Y (Int32)
- [ ] HudPiece.Width (Int32)
- [ ] HudPiece.Height (Int32)
- [ ] HudPiece.Sprite (SpriteLink)
- [ ] HudPiece.PressedSprite (SpriteLink)
- [ ] HudPiece.HoverSprite (SpriteLink)
- [ ] HudPiece.Verb (HudVerb)
- [ ] HudPiece.Slot (EquipmentSlot)
- [ ] HudPiece.WhileTwoHanded (Int32)
- [ ] HudPiece.TwoHandedSprite (SpriteLink)
- [ ] HudPiece.InFront (Boolean)
- [ ] HudPiece.Columns (Int32)
- [ ] HudPiece.Rows (Int32)
- [ ] HudPiece.CellSize (Int32)
- [ ] HudPiece.FontName (String)
- [ ] HudPiece.TextColor (String)
- [ ] HudPiece.StatIds (List`1)
- [ ] HudPiece.EventPages (List`1)
- [ ] HudPiece.PanelId (Int32)
- [ ] HudPiece.Key (String)
- [ ] HudPiece.StartsOpen (Boolean)
- [ ] HudPiece.Text (String)
- [ ] HudPiece.CommonEventId (Int32)
- [ ] HudPiece.Party (PartyListSettings)

### HUD custom view (`HudPanelViewDef`, 3)

- [ ] HudPanelViewDef.Id (Int32)
- [ ] HudPanelViewDef.Name (String)
- [ ] HudPanelViewDef.Keys (String)

### Party List (`PartyListSettings`, 19)

- [ ] PartyListSettings.Rows (Int32)
- [ ] PartyListSettings.RowHeight (Int32)
- [ ] PartyListSettings.ShowSprite (Boolean)
- [ ] PartyListSettings.SpriteX (Int32)
- [ ] PartyListSettings.SpriteY (Int32)
- [ ] PartyListSettings.ShowName (Boolean)
- [ ] PartyListSettings.NameX (Int32)
- [ ] PartyListSettings.NameY (Int32)
- [ ] PartyListSettings.ShowHp (Boolean)
- [ ] PartyListSettings.HpX (Int32)
- [ ] PartyListSettings.HpY (Int32)
- [ ] PartyListSettings.HpText (String)
- [ ] PartyListSettings.IconX (Int32)
- [ ] PartyListSettings.IconY (Int32)
- [ ] PartyListSettings.NameColor (String)
- [ ] PartyListSettings.Ailments (List`1)
- [ ] PartyListSettings.HpColors (List`1)
- [ ] PartyListSettings.UpArrow (SpriteLink)
- [ ] PartyListSettings.DownArrow (SpriteLink)

### Ultima 6 settings (`Ultima6Settings`, 29)

- [ ] Ultima6Settings.PartySize (Int32)
- [ ] Ultima6Settings.Hud (HudDesign)
- [ ] Ultima6Settings.U5CommandKeys (List`1)
- [ ] Ultima6Settings.KeyEvents (Dictionary`2)
- [ ] Ultima6Settings.DungeonWallSlots (List`1)
- [ ] Ultima6Settings.OtherHuds (List`1)
- [ ] Ultima6Settings.TitleHud (String)
- [ ] Ultima6Settings.SpellSystems (SpellSystemSettings)
- [ ] Ultima6Settings.KeywordColor (String)
- [ ] Ultima6Settings.ConversationMusicId (Int32)
- [ ] Ultima6Settings.AfterTalkMusic (String)
- [ ] Ultima6Settings.Keys (Dictionary`2)
- [ ] Ultima6Settings.Words (Dictionary`2)
- [ ] Ultima6Settings.UseUltima7Leveling (Boolean)
- [ ] Ultima6Settings.UseUltima7Food (Boolean)
- [ ] Ultima6Settings.FloatingTextTab (Boolean)
- [ ] Ultima6Settings.FloatingFont (String)
- [ ] Ultima6Settings.FloatingColor (String)
- [ ] Ultima6Settings.FloatingSize (Int32)
- [ ] Ultima6Settings.LevelSystems (List`1)
- [ ] Ultima6Settings.ActiveLevelSystem (String)
- [ ] Ultima6Settings.LevelUpWay (String)
- [ ] Ultima6Settings.NoteRules (List`1)
- [ ] Ultima6Settings.ShowOtherNotes (Boolean)
- [ ] Ultima6Settings.HiddenDebugNotes (List`1)
- [ ] Ultima6Settings.DebugNoteWords (Dictionary`2)
- [ ] Ultima6Settings.LineOfSight (Boolean)
- [ ] Ultima6Settings.TitleSprite (SpriteLink)
- [ ] Ultima6Settings.Acknowledgments (String)

### U6 talk style (`U6TalkStyle`, 13)

- [ ] U6TalkStyle.Answers (String)
- [ ] U6TalkStyle.MarkKeywords (Boolean)
- [ ] U6TalkStyle.KeywordColor (String)
- [ ] U6TalkStyle.Portrait (String)
- [ ] U6TalkStyle.Words (String)
- [ ] U6TalkStyle.BoxX (Int32)
- [ ] U6TalkStyle.BoxY (Int32)
- [ ] U6TalkStyle.BoxWidth (Int32)
- [ ] U6TalkStyle.BoxHeight (Int32)
- [ ] U6TalkStyle.BoxColor (String)
- [ ] U6TalkStyle.BoxSprite (SpriteLink)
- [ ] U6TalkStyle.Font (String)
- [ ] U6TalkStyle.TextColor (String)

### U6 level system (`U6LevelSystem`, 7)

- [ ] U6LevelSystem.Name (String)
- [ ] U6LevelSystem.LevelExperience (List`1)
- [ ] U6LevelSystem.HitsPerLevel (Int32)
- [ ] U6LevelSystem.MostHits (Int32)
- [ ] U6LevelSystem.StatCap (Int32)
- [ ] U6LevelSystem.RiseByThemselves (Boolean)
- [ ] U6LevelSystem.Events (List`1)

### Combat (`CombatSettings`, 2)

- [ ] CombatSettings.ShowHitNumbers (Boolean)
- [ ] CombatSettings.Music (CombatMusicSettings)

### Combat music (`CombatMusicSettings`, 9)

- [ ] CombatMusicSettings.Danger (CombatMusicCue)
- [ ] CombatMusicSettings.Battle (CombatMusicCue)
- [ ] CombatMusicSettings.Battle2 (CombatMusicCue)
- [ ] CombatMusicSettings.RunAway (CombatMusicCue)
- [ ] CombatMusicSettings.Escaped (CombatMusicCue)
- [ ] CombatMusicSettings.Victory (CombatMusicCue)
- [ ] CombatMusicSettings.BattleOver (CombatMusicCue)
- [ ] CombatMusicSettings.NearDeath (CombatMusicCue)
- [ ] CombatMusicSettings.Death (CombatMusicCue)

### Conversation (`ConversationSettings`, 1)

- [ ] ConversationSettings.RepliesUnderMainCharacter (Boolean)

### Day and night (`DayNightSettings`, 10)

- [ ] DayNightSettings.Enabled (Boolean)
- [ ] DayNightSettings.DawnStartHour (Int32)
- [ ] DayNightSettings.DayStartHour (Int32)
- [ ] DayNightSettings.DuskStartHour (Int32)
- [ ] DayNightSettings.NightStartHour (Int32)
- [ ] DayNightSettings.NightColor (String)
- [ ] DayNightSettings.NightStrength (Double)
- [ ] DayNightSettings.DuskColor (String)
- [ ] DayNightSettings.DuskStrength (Double)
- [ ] DayNightSettings.OvercastStrength (Double)

### Weather settings (`WeatherSettings`, 9)

- [ ] WeatherSettings.Kind (WeatherKind)
- [ ] WeatherSettings.Intensity (Int32)
- [ ] WeatherSettings.Clouds (Boolean)
- [ ] WeatherSettings.CloudCover (Int32)
- [ ] WeatherSettings.Wind (SpriteDirection)
- [ ] WeatherSettings.Changes (Boolean)
- [ ] WeatherSettings.ChangeChancePercent (Int32)
- [ ] WeatherSettings.RainSoundResourceId (Int32)
- [ ] WeatherSettings.ThunderSoundResourceId (Int32)

### Clock (`GameClockSettings`, 2)

- [ ] GameClockSettings.StartHour (Int32)
- [ ] GameClockSettings.TimeRate (Int32)

### Magic settings (`MagicSettings`, 9)

- [ ] MagicSettings.ReachCells (Int32)
- [ ] MagicSettings.DefenseBonus (Int32)
- [ ] MagicSettings.StatBonuses (List`1)
- [ ] MagicSettings.LightBrightness (Int32)
- [ ] MagicSettings.Immunities (List`1)
- [ ] MagicSettings.Cursed (Boolean)
- [ ] MagicSettings.CursedText (String)
- [ ] MagicSettings.OnEquipCommonEventId (Int32)
- [ ] MagicSettings.OnUnequipCommonEventId (Int32)

### Sound settings (`SoundSettings`, 4)

- [ ] SoundSettings.DropOnMapSoundId (Int32)
- [ ] SoundSettings.NavigateSoundId (Int32)
- [ ] SoundSettings.PaperdollOpenSoundEnabled (Boolean)
- [ ] SoundSettings.PaperdollOpenSoundId (Int32)

### Title screen (`TitleScreenSettings`, 5)

- [ ] TitleScreenSettings.DollDesignId (Int32)
- [ ] TitleScreenSettings.MusicId (Int32)
- [ ] TitleScreenSettings.MusicLoops (Boolean)
- [ ] TitleScreenSettings.IntroVideoId (Int32)
- [ ] TitleScreenSettings.InGameTest (Boolean)

### Scenario (`ScenarioSettings`, 3)

- [ ] ScenarioSettings.Scenarios (List`1)
- [ ] ScenarioSettings.StartScenarioId (Int32)
- [ ] ScenarioSettings.NextKey (String)

### Save and load (`SaveLoadSettings`, 5)

- [ ] SaveLoadSettings.DollDesignId (Int32)
- [ ] SaveLoadSettings.ConfirmDollDesignId (Int32)
- [ ] SaveLoadSettings.SavedDollDesignId (Int32)
- [ ] SaveLoadSettings.ProgressDollDesignId (Int32)
- [ ] SaveLoadSettings.ProgressShownAtLeastMs (Int32)

### Auto save (`AutoSaveSettings`, 2)

- [ ] AutoSaveSettings.Enabled (Boolean)
- [ ] AutoSaveSettings.Minutes (Int32)

### Saved game (`GameSaveData`, 33)

- [ ] GameSaveData.Format (Int32)
- [ ] GameSaveData.Map (MapData)
- [ ] GameSaveData.Characters (CharacterDatabase)
- [ ] GameSaveData.Containers (ContainerDatabase)
- [ ] GameSaveData.Factions (FactionDatabase)
- [ ] GameSaveData.Day (Int32)
- [ ] GameSaveData.Hour (Int32)
- [ ] GameSaveData.Minute (Int32)
- [ ] GameSaveData.Ticks (Int32)
- [ ] GameSaveData.PlayerPixelX (Double)
- [ ] GameSaveData.PlayerPixelY (Double)
- [ ] GameSaveData.PlayerLift (Int32)
- [ ] GameSaveData.PlayerFacing (SpriteDirection)
- [ ] GameSaveData.CombatMode (Boolean)
- [ ] GameSaveData.CombatReturn (U5CombatReturn)
- [ ] GameSaveData.FleeGrace (Int32)
- [ ] GameSaveData.DungeonFacing (Int32)
- [ ] GameSaveData.WindSet (String)
- [ ] GameSaveData.WindSetUntilHour (Int64)
- [ ] GameSaveData.ControlledCharacterIndex (Int32)
- [ ] GameSaveData.ControlLocked (Boolean)
- [ ] GameSaveData.U6HudFrame (SpriteLink)
- [ ] GameSaveData.U6HudPieces (List`1)
- [ ] GameSaveData.U6TalkStyle (U6TalkStyle)
- [ ] GameSaveData.Variables (Dictionary`2)
- [ ] GameSaveData.Script (SavedScriptData)
- [ ] GameSaveData.BookContents (List`1)
- [ ] GameSaveData.BookSettings (List`1)
- [ ] GameSaveData.ReadBooks (List`1)
- [ ] GameSaveData.Vitals (List`1)
- [ ] GameSaveData.FiredPages (List`1)
- [ ] GameSaveData.WorldStates (Dictionary`2)
- [ ] GameSaveData.Weather (WeatherSettings)

### Saved vitals (`SavedVitals`, 23)

- [ ] SavedVitals.Cold (Int32)
- [ ] SavedVitals.Heat (Int32)
- [ ] SavedVitals.CharacterId (Int32)
- [ ] SavedVitals.CharacterIndex (Int32)
- [ ] SavedVitals.Food (Int32)
- [ ] SavedVitals.Ailments (Int32)
- [ ] SavedVitals.PoisonRemainingMs (Double)
- [ ] SavedVitals.SleepRemainingMs (Double)
- [ ] SavedVitals.ParalyzeRemainingMs (Double)
- [ ] SavedVitals.CharmRemainingMs (Double)
- [ ] SavedVitals.CurseRemainingMs (Double)
- [ ] SavedVitals.InvisibleRemainingMs (Double)
- [ ] SavedVitals.ProtectedRemainingMs (Double)
- [ ] SavedVitals.FeignRemainingMs (Double)
- [ ] SavedVitals.BuiltStrength (Int32)
- [ ] SavedVitals.BuiltDexterity (Int32)
- [ ] SavedVitals.BuiltIntelligence (Int32)
- [ ] SavedVitals.U8Hunger (Int32)
- [ ] SavedVitals.HealClockMs (Double)
- [ ] SavedVitals.FeignSoundId (Int32)
- [ ] SavedVitals.RiseRemainingMs (Double)
- [ ] SavedVitals.Dead (Boolean)
- [ ] SavedVitals.Unconscious (Boolean)

### Mouse pointers (`MousePointerSettings`, 4)

- [ ] MousePointerSettings.Width (Int32)
- [ ] MousePointerSettings.Height (Int32)
- [ ] MousePointerSettings.Sprites (Dictionary`2)
- [ ] MousePointerSettings.U8Arrows (Dictionary`2)

### Paperdoll (`PaperdollDefinition`, 25)

- [ ] PaperdollDefinition.BodySpriteGroup (String)
- [ ] PaperdollDefinition.BodySpriteName (String)
- [ ] PaperdollDefinition.WornOnBody (Boolean)
- [ ] PaperdollDefinition.ExitButtonSpriteGroup (String)
- [ ] PaperdollDefinition.ExitButtonSpriteName (String)
- [ ] PaperdollDefinition.ExitButtonX (Double)
- [ ] PaperdollDefinition.ExitButtonY (Double)
- [ ] PaperdollDefinition.ExitButtonOwnSize (Boolean)
- [ ] PaperdollDefinition.NavigateSoundResourceId (Int32)
- [ ] PaperdollDefinition.OpenSoundResourceId (Int32)
- [ ] PaperdollDefinition.SlotPositions (Dictionary`2)
- [ ] PaperdollDefinition.CustomSlots (List`1)
- [ ] PaperdollDefinition.DisabledSlots (List`1)
- [ ] PaperdollDefinition.WeightCurrent (PaperdollReadout)
- [ ] PaperdollDefinition.WeightMax (PaperdollReadout)
- [ ] PaperdollDefinition.WeightGauge (PaperdollGauge)
- [ ] PaperdollDefinition.Labels (List`1)
- [ ] PaperdollDefinition.CombatButton (PaperdollButton)
- [ ] PaperdollDefinition.CombatModeButton (PaperdollButton)
- [ ] PaperdollDefinition.StatsButton (PaperdollButton)
- [ ] PaperdollDefinition.DiskButton (PaperdollButton)
- [ ] PaperdollDefinition.DiskDollDesignId (Int32)
- [ ] PaperdollDefinition.HaloButton (PaperdollButton)
- [ ] PaperdollDefinition.StatsDoll (StatsDollDefinition)
- [ ] PaperdollDefinition.DollLinks (List`1)

### Stats doll (`StatsDollDefinition`, 7)

- [ ] StatsDollDefinition.Background (SpriteLink)
- [ ] StatsDollDefinition.CloseButton (SpriteLink)
- [ ] StatsDollDefinition.CloseX (Double)
- [ ] StatsDollDefinition.CloseY (Double)
- [ ] StatsDollDefinition.OpenSoundResourceId (Int32)
- [ ] StatsDollDefinition.Elements (List`1)
- [ ] StatsDollDefinition.ControlsDesignId (Int32)

### Tile type (`TileTypeProperties`, 19)

- [ ] TileTypeProperties.TilesetSpriteName (String)
- [ ] TileTypeProperties.TileIndex (Int32)
- [ ] TileTypeProperties.TerrainLabel (String)
- [ ] TileTypeProperties.Preset (String)
- [ ] TileTypeProperties.Walkable (Boolean)
- [ ] TileTypeProperties.IsWater (Boolean)
- [ ] TileTypeProperties.Ramp (Boolean)
- [ ] TileTypeProperties.Sight (Int32)
- [ ] TileTypeProperties.BlocksMissiles (Boolean)
- [ ] TileTypeProperties.SoundPasses (Boolean)
- [ ] TileTypeProperties.SlowMinutes (Int32)
- [ ] TileTypeProperties.Variants (List`1)
- [ ] TileTypeProperties.U8Liquid (U8Liquid)
- [ ] TileTypeProperties.UnderTileIndex (Int32)
- [ ] TileTypeProperties.RequiredObjectIds (List`1)
- [ ] TileTypeProperties.CustomEffects (List`1)
- [ ] TileTypeProperties.AnimationSpriteName (String)
- [ ] TileTypeProperties.AnimationOwnPace (Boolean)
- [ ] TileTypeProperties.EventPages (List`1)

### Custom tile effect (`CustomTileEffect`, 9)

- [ ] CustomTileEffect.Name (String)
- [ ] CustomTileEffect.Trigger (TileEffectTrigger)
- [ ] CustomTileEffect.TickIntervalSeconds (Double)
- [ ] CustomTileEffect.DamagePerTick (Double)
- [ ] CustomTileEffect.RampingDamage (Boolean)
- [ ] CustomTileEffect.RampIncreasePerTick (Double)
- [ ] CustomTileEffect.MitigatingObjectIds (List`1)
- [ ] CustomTileEffect.RecoverySeconds (Double)
- [ ] CustomTileEffect.Notes (String)

### System settings (`SystemSettings`, 25)

- [ ] SystemSettings.Scenarios (ScenarioSettings)
- [ ] SystemSettings.StarvationKills (Nullable`1)
- [ ] SystemSettings.KitFootprintWhilePlacing (Nullable`1)
- [ ] SystemSettings.KitFootprintAlways (Nullable`1)
- [ ] SystemSettings.Languages (List`1)
- [ ] SystemSettings.AutoSave (AutoSaveSettings)
- [ ] SystemSettings.Display (DisplaySettings)
- [ ] SystemSettings.Title (TitleScreenSettings)
- [ ] SystemSettings.Quit (QuitSettings)
- [ ] SystemSettings.CommonEvents (List`1)
- [ ] SystemSettings.SaveLoad (SaveLoadSettings)
- [ ] SystemSettings.Errors (ErrorSettings)
- [ ] SystemSettings.Slider (SliderSettings)
- [ ] SystemSettings.WeaponInHand (WeaponInHandSettings)
- [ ] SystemSettings.Ultima8 (Ultima8Settings)
- [ ] SystemSettings.Ultima6 (Ultima6Settings)
- [ ] SystemSettings.Commodore64 (Commodore64Settings)
- [ ] SystemSettings.MousePointers (MousePointerSettings)
- [ ] SystemSettings.Sounds (SoundSettings)
- [ ] SystemSettings.Clock (GameClockSettings)
- [ ] SystemSettings.Combat (CombatSettings)
- [ ] SystemSettings.Conversation (ConversationSettings)
- [ ] SystemSettings.Levels (LevelSettings)
- [ ] SystemSettings.DayNight (DayNightSettings)
- [ ] SystemSettings.BodyContainer (ContainerData)

### Keys the Windows Ultima 6 engine handles (65)

- [ ] Key.A
- [ ] Key.Add
- [ ] Key.Back
- [ ] Key.C
- [ ] Key.D0
- [ ] Key.D1
- [ ] Key.D2
- [ ] Key.D3
- [ ] Key.D4
- [ ] Key.D5
- [ ] Key.D6
- [ ] Key.D7
- [ ] Key.D8
- [ ] Key.D9
- [ ] Key.Down
- [ ] Key.Enter
- [ ] Key.Escape
- [ ] Key.F10
- [ ] Key.F4
- [ ] Key.F6
- [ ] Key.F9
- [ ] Key.I
- [ ] Key.Id
- [ ] Key.LWin
- [ ] Key.Left
- [ ] Key.LeftAlt
- [ ] Key.LeftCtrl
- [ ] Key.LeftShift
- [ ] Key.Name
- [ ] Key.None
- [ ] Key.NumPad0
- [ ] Key.NumPad1
- [ ] Key.NumPad2
- [ ] Key.NumPad3
- [ ] Key.NumPad4
- [ ] Key.NumPad5
- [ ] Key.NumPad6
- [ ] Key.NumPad7
- [ ] Key.NumPad8
- [ ] Key.NumPad9
- [ ] Key.OemComma
- [ ] Key.OemMinus
- [ ] Key.OemPeriod
- [ ] Key.OemPlus
- [ ] Key.OemQuestion
- [ ] Key.OemQuotes
- [ ] Key.PageDown
- [ ] Key.PageUp
- [ ] Key.Q
- [ ] Key.RWin
- [ ] Key.Return
- [ ] Key.Right
- [ ] Key.RightAlt
- [ ] Key.RightCtrl
- [ ] Key.RightShift
- [ ] Key.S
- [ ] Key.Space
- [ ] Key.StartsWith
- [ ] Key.Subtract
- [ ] Key.System
- [ ] Key.Tab
- [ ] Key.Trim
- [ ] Key.TryGetValue
- [ ] Key.Up
- [ ] Key.Z

### Mouse actions in the Windows Ultima 6 engine (15)

- [ ] U6GameWindow.Dolls.cs: MouseLeftButtonDown
- [ ] U6GameWindow.Dolls.cs: MouseLeftButtonUp
- [ ] U6GameWindow.Dolls.cs: MouseMove
- [ ] U6GameWindow.Magic.cs: MouseLeftButtonDown
- [ ] U6GameWindow.PaperdollButtons.cs: MouseLeftButtonDown
- [ ] U6GameWindow.PaperdollButtons.cs: MouseLeftButtonUp
- [ ] U6GameWindow.PaperdollButtons.cs: MouseMove
- [ ] U6GameWindow.PartyList.cs: MouseLeftButtonDown
- [ ] U6GameWindow.PartyList.cs: MouseWheel
- [ ] U6GameWindow.SaveLoad.cs: MouseWheel
- [ ] U6GameWindow.Script.cs: MouseDoubleClick
- [ ] U6GameWindow.U6Hud.cs: MouseLeftButtonDown
- [ ] U6GameWindow.xaml.cs: MouseLeftButtonDown
- [ ] U6GameWindow.xaml.cs: MouseLeftButtonUp
- [ ] U6GameWindow.xaml.cs: MouseMove

### Sound and music moments - every call in the Windows Ultima 6 engine (115)

- [ ] U6GameWindow.Actions.cs:786 PlaySoundAt
- [ ] U6GameWindow.Actions.cs:811 PlaySoundAt
- [ ] U6GameWindow.Actions.cs:848 PlaySoundFrom
- [ ] U6GameWindow.Actions.cs:869 PlaySoundFrom
- [ ] U6GameWindow.Beds.cs:117 PlaySound
- [ ] U6GameWindow.Combat.cs:488 PlaySoundFrom
- [ ] U6GameWindow.Consumables.cs:109 PlaySound
- [ ] U6GameWindow.Consumables.cs:153 PlaySound
- [ ] U6GameWindow.Consumables.cs:166 PlaySound
- [ ] U6GameWindow.Consumables.cs:167 PlaySound
- [ ] U6GameWindow.Consumables.cs:217 PlaySound
- [ ] U6GameWindow.Consumables.cs:232 PlaySound
- [ ] U6GameWindow.Consumables.cs:242 PlaySound
- [ ] U6GameWindow.Consumables.cs:262 PlaySound
- [ ] U6GameWindow.Consumables.cs:290 PlaySound
- [ ] U6GameWindow.Consumables.cs:306 PlaySound
- [ ] U6GameWindow.Consumables.cs:340 PlaySound
- [ ] U6GameWindow.Consumables.cs:58 PlaySound
- [ ] U6GameWindow.Consumables.cs:81 PlaySound
- [ ] U6GameWindow.Crafting.cs:144 PlaySound
- [ ] U6GameWindow.Crafting.cs:158 PlaySoundAt
- [ ] U6GameWindow.Crafting.cs:225 PlaySound
- [ ] U6GameWindow.Crafting.cs:82 PlaySound
- [ ] U6GameWindow.DollControls.cs:167 PlaySound
- [ ] U6GameWindow.Dolls.cs:141 PlaySound
- [ ] U6GameWindow.Furniture.cs:264 PlaySound
- [ ] U6GameWindow.Hearing.cs:54 PlaySoundFrom
- [ ] U6GameWindow.Hearing.cs:57 PlaySound
- [ ] U6GameWindow.Hearing.cs:65 PlaySoundAt
- [ ] U6GameWindow.Hearing.cs:68 PlaySound
- [ ] U6GameWindow.Hearing.cs:69 PlaySoundAt
- [ ] U6GameWindow.Hearing.cs:72 PlaySoundAt
- [ ] U6GameWindow.Hearing.cs:75 PlaySound
- [ ] U6GameWindow.Joining.cs:146 PlaySoundFrom
- [ ] U6GameWindow.Kite.cs:60 PlaySound
- [ ] U6GameWindow.LightCommand.cs:58 PlaySound
- [ ] U6GameWindow.LightCommand.cs:59 PlaySound
- [ ] U6GameWindow.Locks.cs:276 PlaySound
- [ ] U6GameWindow.Locks.cs:283 PlaySound
- [ ] U6GameWindow.Locks.cs:300 PlaySound
- [ ] U6GameWindow.Locks.cs:323 PlaySound
- [ ] U6GameWindow.Locks.cs:331 PlaySound
- [ ] U6GameWindow.Locks.cs:342 PlaySound
- [ ] U6GameWindow.Locks.cs:382 PlaySound
- [ ] U6GameWindow.Magic.cs:173 PlaySound
- [ ] U6GameWindow.Magic.cs:190 PlaySound
- [ ] U6GameWindow.Magic.cs:233 PlaySoundFrom
- [ ] U6GameWindow.Meals.cs:231 PlaySoundFrom
- [ ] U6GameWindow.Meals.cs:412 PlaySoundAt
- [ ] U6GameWindow.Meals.cs:444 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:104 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:109 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:132 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:145 PlaySound
- [ ] U6GameWindow.Mechanisms.cs:263 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:291 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:365 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:42 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:65 PlaySoundAt
- [ ] U6GameWindow.Mechanisms.cs:80 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:328 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:341 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:362 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:379 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:386 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:396 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:413 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:422 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:454 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:468 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:480 PlaySound
- [ ] U6GameWindow.Objects.cs:496 PlaySoundAt
- [ ] U6GameWindow.Objects.cs:509 PlaySound
- [ ] U6GameWindow.ObjectsTick.cs:115 PlaySoundAt
- [ ] U6GameWindow.PaperdollButtons.cs:76 PlaySound
- [ ] U6GameWindow.Pets.cs:21 PlaySound
- [ ] U6GameWindow.Projectiles.cs:125 PlaySoundAt
- [ ] U6GameWindow.Projectiles.cs:205 PlaySoundAt
- [ ] U6GameWindow.Projectiles.cs:299 PlaySoundAt
- [ ] U6GameWindow.Projectiles.cs:300 PlaySoundAt
- [ ] U6GameWindow.Projectiles.cs:313 PlaySoundAt
- [ ] U6GameWindow.Projectiles.cs:329 PlaySoundAt
- [ ] U6GameWindow.Projectiles.cs:339 PlaySoundAt
- [ ] U6GameWindow.Projectiles.cs:82 PlaySoundAt
- [ ] U6GameWindow.Ride.cs:29 PlaySoundAt
- [ ] U6GameWindow.Ride.cs:73 PlaySoundAt
- [ ] U6GameWindow.ScriptGame.cs:263 PlaySound
- [ ] U6GameWindow.SpellSystems.cs:69 PlaySoundFrom
- [ ] U6GameWindow.SpellSystems.cs:90 PlaySoundFrom
- [ ] U6GameWindow.Spells.cs:202 PlaySound
- [ ] U6GameWindow.Spells.cs:209 PlaySound
- [ ] U6GameWindow.Spells.cs:218 PlaySound
- [ ] U6GameWindow.Spells.cs:226 PlaySound
- [ ] U6GameWindow.Toughness.cs:92 PlaySoundFrom
- [ ] U6GameWindow.Travel.cs:178 PlaySound
- [ ] U6GameWindow.Travel.cs:50 PlaySound
- [ ] U6GameWindow.Travel.cs:62 PlaySound
- [ ] U6GameWindow.Travel.cs:72 PlaySound
- [ ] U6GameWindow.Travel.cs:94 PlaySound
- [ ] U6GameWindow.U6Cast.cs:147 PlaySoundFrom
- [ ] U6GameWindow.U6Levels.cs:367 PlaySound
- [ ] U6GameWindow.U6Levels.cs:371 PlaySound
- [ ] U6GameWindow.U6Things.cs:229 PlaySound
- [ ] U6GameWindow.VehicleTravel.cs:90 PlaySound
- [ ] U6GameWindow.Vehicles.cs:156 PlaySound
- [ ] U6GameWindow.Vehicles.cs:94 PlaySound
- [ ] U6GameWindow.Weapons.cs:115 PlaySoundFrom
- [ ] U6GameWindow.Weapons.cs:245 PlaySoundFrom
- [ ] U6GameWindow.Weapons.cs:90 PlaySoundFrom
- [ ] U6GameWindow.Weather.cs:237 PlaySound
- [ ] U6GameWindow.Work.cs:429 PlaySoundFrom
- [ ] U6GameWindow.Work.cs:595 PlaySound
- [ ] U6GameWindow.Work.cs:595 PlaySoundFrom
- [ ] U6GameWindow.Work.cs:642 PlaySoundFrom
- [ ] U6GameWindow.xaml.cs:1164 PlaySound

### Message words the Apple IIgs / MEGA65 use (121) - each checked word for word against Windows

- [ ] W_AQUEST
- [ ] W_ATTACKS
- [ ] W_BARELY
- [ ] W_BEGIN
- [ ] W_BREAK
- [ ] W_BREAKS
- [ ] W_BURNING
- [ ] W_BURNTOUT
- [ ] W_CANTSEAT
- [ ] W_CARRYFULL
- [ ] W_CAST
- [ ] W_CLEAR
- [ ] W_COLD
- [ ] W_DEXTERITY
- [ ] W_EAST
- [ ] W_EATS
- [ ] W_ECHO
- [ ] W_FOESNEAR
- [ ] W_FOESREST
- [ ] W_FREEZING
- [ ] W_GAINS
- [ ] W_GIVES
- [ ] W_GOODGIRL
- [ ] W_HAIL
- [ ] W_HASFOOD
- [ ] W_HEALED
- [ ] W_HOLDSTILL
- [ ] W_HOT
- [ ] W_HOURS
- [ ] W_HOWMANY
- [ ] W_INTEL
- [ ] W_KAIR
- [ ] W_KEGBOOM
- [ ] W_KEGDOUSE
- [ ] W_KEGLIT
- [ ] W_KEYSADDED
- [ ] W_KILLED
- [ ] W_KNOCKED
- [ ] W_KOUT
- [ ] W_KUP
- [ ] W_LEVELLOW
- [ ] W_LOCATE
- [ ] W_LOGERR
- [ ] W_LQCANT
- [ ] W_LQDOUSE
- [ ] W_LQDRUNK
- [ ] W_LQEMPTY
- [ ] W_LQFILL
- [ ] W_LQFULL
- [ ] W_LQNOTHANKS
- [ ] W_LQPOUR
- [ ] W_LQSPILT
- [ ] W_LQSTOP
- [ ] W_MEALTIME
- [ ] W_MISSED
- [ ] W_MONEYLINE
- [ ] W_MORE
- [ ] W_NEWLEVEL
- [ ] W_NOBOOK
- [ ] W_NODAMAGE
- [ ] W_NOEFFECT
- [ ] W_NOFIT
- [ ] W_NOFOOD
- [ ] W_NOFREEHAND
- [ ] W_NOKEYS
- [ ] W_NOLAND
- [ ] W_NOMANA
- [ ] W_NOONE
- [ ] W_NOREAGENTS
- [ ] W_NORTH
- [ ] W_NOSAVING
- [ ] W_NOSHADOW
- [ ] W_NOSPELLS
- [ ] W_NOTCOMBAT
- [ ] W_NOTHINGWRITTEN
- [ ] W_NOTINBOOK
- [ ] W_NOTONRING
- [ ] W_NOTREADY
- [ ] W_NOTSOLO
- [ ] W_ONWHAT
- [ ] W_ONWHOM
- [ ] W_OTHERSNEAR
- [ ] W_PARTYFULL
- [ ] W_PARTYMODE
- [ ] W_PASS
- [ ] W_PICKBROKE
- [ ] W_POINTSLEFT
- [ ] W_POISONED
- [ ] W_POISONGONE
- [ ] W_PRESSKEY
- [ ] W_PUTDOWN
- [ ] W_RAIN
- [ ] W_READIES
- [ ] W_REST
- [ ] W_RESTSOLO
- [ ] W_SAY0
- [ ] W_SAYSLINE
- [ ] W_SKYHIDDEN
- [ ] W_SNOW
- [ ] W_SOLO
- [ ] W_SOUTH
- [ ] W_STANDS
- [ ] W_STORM
- [ ] W_STRENGTH
- [ ] W_TACKS
- [ ] W_TCREATE
- [ ] W_TINTRO
- [ ] W_TJOURNEY
- [ ] W_TOOHEAVY
- [ ] W_TOWHOM
- [ ] W_TRAPOFF
- [ ] W_UNLOCKED
- [ ] W_UNREADIES
- [ ] W_WEST
- [ ] W_WHOGUARDS
- [ ] W_WRONGREG
- [ ] W_YOUCURSED
- [ ] W_YOUINVISIBLE
- [ ] W_YOUMILK
- [ ] W_YOUPOISONED
- [ ] W_YOUPROTECTED

### Windows Ultima 6 messages: W() words, barks, U6Say (133)

- [ ] AvatarBark("Ahhh, how refreshing.")
- [ ] AvatarBark("Hold still...")
- [ ] AvatarBark("I should put it down first.")
- [ ] AvatarBark("No, thank thee.")
- [ ] AvatarBark("That's a good girl!")
- [ ] AvatarBark("The {name} is empty.")
- [ ] AvatarBark("The {name} is full.")
- [ ] AvatarBark("The {other.Obj.Name.ToLowerInvariant()} is full.")
- [ ] AvatarBark("We cannot rest with foes about!")
- [ ] Cancel("A video is already playing.")
- [ ] Cancel("It isn't there any more.")
- [ ] Cancel("Open Door: that door isn't there.")
- [ ] Cancel("Open Paperdoll: \")
- [ ] Cancel("Pick Item From Container: that container isn't there.")
- [ ] Cancel("Picklock Door: that door isn't there.")
- [ ] Cancel("Play Animation: there's no sprite \")
- [ ] Cancel("Play Video: that video isn't in the Video Library any more.")
- [ ] Cancel("Play Video: the file of \")
- [ ] Cancel("Sit: that chair isn't there.")
- [ ] Cancel("Someone is on it.")
- [ ] Cancel("That's too heavy to lift.")
- [ ] Cancel("There's no pose \")
- [ ] Cancel("\")
- [ ] Cancel("{me.Name} can't fit any more into \")
- [ ] Cancel("{who.Name} can't get a seat on \")
- [ ] Cancel("{who.Name} gives up on \")
- [ ] Cancel("{who.Name} has no lockpick left, and \")
- [ ] Cancel("{who.Name} hasn't got it to drop.")
- [ ] Cancel("{who.Name} hasn't got it to ready.")
- [ ] Cancel("{who.Name} hasn't got {quantity} of it to drop.")
- [ ] Cancel("{who.Name} isn't wearing or holding it.")
- [ ] Cancel("{who.Name} takes nothing from \")
- [ ] PartySay("Added {added} keys")
- [ ] PartySay("Perhaps we could use a {needs.ToLowerInvariant()} on that.")
- [ ] U6Say("(")
- [ ] U6Say("Combat!")
- [ ] U6Say("Escaped!")
- [ ] U6Say("Use an ingredient with thy fetish.")
- [ ] U6Say("Victory!")
- [ ] U6Say("\")
- [ ] U6Say("{animal.Name}: \")
- [ ] U6Say("{asker.Name}: Don't we have a quest?")
- [ ] U6Say("{hour}:{_clock.Minute:00}{(_clock.Hour < 12 ? ")
- [ ] U6Say("{i + 1}. {choices[i]}")
- [ ] U6Say("{who.Name}: \")
- [ ] W("Attacks")
- [ ] W("Blood")
- [ ] W("BreaksApart")
- [ ] W("Bye")
- [ ] W("Cast")
- [ ] W("Cliff")
- [ ] W("CombatBegin")
- [ ] W("CombatBreakOff")
- [ ] W("Drop")
- [ ] W("Drops")
- [ ] W("DungeonBlocked")
- [ ] W("DungeonLocked")
- [ ] W("DungeonTurnLeft")
- [ ] W("DungeonTurnRight")
- [ ] W("ErrorLine")
- [ ] W("FoesNear")
- [ ] W("FunnyNoResponse")
- [ ] W("Gains")
- [ ] W("Gets")
- [ ] W("Gives")
- [ ] W("HasFood")
- [ ] W("Healed")
- [ ] W("HowMany")
- [ ] W("HowManyHours")
- [ ] W("IntoTheWind")
- [ ] W("LevelTooLow")
- [ ] W("Locked")
- [ ] W("Look")
- [ ] W("Mealtime")
- [ ] W("Missed")
- [ ] W("Mode")
- [ ] W("Move")
- [ ] W("NewLevel")
- [ ] W("NoDamage")
- [ ] W("NoEffect")
- [ ] W("NoFood")
- [ ] W("NoFreeHand")
- [ ] W("NoHelp")
- [ ] W("NoMagicPoints")
- [ ] W("NoOne")
- [ ] W("NoReagents")
- [ ] W("NoResponse")
- [ ] W("NoSavedGame")
- [ ] W("NoSaving")
- [ ] W("NoShadow")
- [ ] W("NoSpellbook")
- [ ] W("NoSpells")
- [ ] W("NoWind")
- [ ] W("NotInBook")
- [ ] W("NotInSolo")
- [ ] W("NotPossible")
- [ ] W("NotReady")
- [ ] W("NotWhileCombat")
- [ ] W("Nothing")
- [ ] W("NothingWritten")
- [ ] W("OnWhat")
- [ ] W("OnWhom")
- [ ] W("OthersNear")
- [ ] W("Out of range!")
- [ ] W("OutOfAmmo")
- [ ] W("OutOfRange")
- [ ] W("PartyFull")
- [ ] W("PartyMode")
- [ ] W("Pass")
- [ ] W("PickReply")
- [ ] W("PointsLeft")
- [ ] W("PoisonGone")
- [ ] W("Poisoned")
- [ ] W("QuitAsk")
- [ ] W("Readies")
- [ ] W("Rest")
- [ ] W("RestNotSolo")
- [ ] W("Saved")
- [ ] W("SaysLine")
- [ ] W("SearchNothing")
- [ ] W("Searching")
- [ ] W("SkyHidden")
- [ ] W("Solo")
- [ ] W("StandsGuard")
- [ ] W("TalkSelf")
- [ ] W("ToWhom")
- [ ] W("TooHeavy")
- [ ] W("TurnOf")
- [ ] W("Unreadies")
- [ ] W("WhatPlace")
- [ ] W("WhoGuards")
- [ ] W("YouSay")
- [ ] W("YouSee")
