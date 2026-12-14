# Fake Game vs Blizzard UI 1.60.1.71037 Audit (Wuber 2.7.0)

Scope: Comparison of `tests/harness.lua` and `tests/lib/*.lua` against Blizzard UI 1.60.1.71037 (`Blizzard_APIDocumentationGenerated` and `Interface/AddOns/Blizzard_*`) for all **329** APIs in `tests/fixtures/client/api/{chat,frames,units,world}.lua`, plus events, enums, and combat lockdown.

Pinned-assumption tests: [tests/fakegaps270/fake_gaps_270_test.lua](../../tests/fakegaps270/fake_gaps_270_test.lua)

## Verdict Summary

| Verdict | Count |
|---|---:|
| **same** | 281 |
| **differs** | 26 |
| **unknown** | 22 |
| **Total** | **329** |

## Key Findings by Area

### 1. Faction Values (`UnitFactionGroup`)
- **Same**: `tests/harness.lua:6625` returns `u.faction or "Horde", u.faction or "Horde"` (e.g., `"Horde", "Horde"` or `"Alliance", "Alliance"`), and returns nothing for nonexistent units. Matches `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1207` (`factionGroupTag`, `localized`). Wuber itself normalizes `"Horde"` -> `"H"` and `"Alliance"` -> `"A"` in `Wuber/Core/Base.lua:470` and `Wuber/Net/Base.lua:442`.

### 2. Taxi Node States (`TaxiNodeGetType`, `TAXIMAP_OPENED`)
- **Same**: `Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:15-32,69` defines `"CURRENT"`, `"REACHABLE"`, `"DISTANT"`, `"UNREACHABLE"`, and `"NONE"`. `tests/harness.lua:8055` returns `nodes[i] and nodes[i].type or "NONE"`, and `tests/harness.lua:8059` fires `TAXIMAP_OPENED` with 1 numeric argument (`system`), matching `Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:74`.

### 3. Chat Channel Numbering (`GetChannelName`, `GetChannelList`, `JoinChannelByName`)
- **Same**: `tests/harness.lua:6855-6870` returns 4 values for `GetChannelName(id)` (`index, name, 0, false`, or `0, nil, 0, false` when absent) and 3-tuples `(index, name, disabled, ...)` for `GetChannelList()`, matching `Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua:147,916` and `Blizzard_Channels/Classic/ChannelButton.lua:199`. `JoinChannelByName` assigns sequential 1-based channel slots (`tests/harness.lua:3310-3312`).

### 4. Events & Argument Order (`PARTY_INVITE_REQUEST`)
- **Differs**: `tests/harness.lua:4548` fires `PARTY_INVITE_REQUEST` with slot 7 = `"Player-1-x"` (string) and slot 8 = `false` (boolean). `Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua:342` specifies slot 7 = `allowMultipleRoles` (`bool`) and slot 8 = `inviterGUID` (`WOWGUID`).

### 5. Protected / Combat-Locked Calls
- **Same on `SecureActionButtonTemplate`**, **note on `tools/apidocs-known.txt`**: Runtime testing confirms `Show`, `Hide`, `SetPoint`, `ClearAllPoints`, `SetSize`, `Disable`, `Enable`, `SetFrameLevel`, and `RegisterForClicks` all record `ADDON_ACTION_BLOCKED` violations on a `SecureActionButtonTemplate` frame when `p.combat = true`. (`tools/apidocs-known.txt` flags 29 `protected:*` methods only because `tools/apidocs-check.lua` scans for literal `blocked(self, "Method")` calls rather than the `CreateFrame` secure proxy.)

### 6. Enums (`Enum.TooltipDataType`)
- **Differs**: `tests/harness.lua` defines 5 of 28 `Enum.TooltipDataType` values documented in `Blizzard_APIDocumentationGenerated/TooltipDataConstantsDocumentation.lua`.

## Concrete Fixes Needed in `tests/harness.lua` and `tests/lib/*.lua`

1. **`PARTY_INVITE_REQUEST` (`tests/harness.lua:4548`)**: Swap slots 7 and 8 so slot 7 is `false` (`allowMultipleRoles`) and slot 8 is `"Player-1-x"` (`inviterGUID`).
2. **`C_LFGList.GetSearchResults` (`tests/lib/fake_lfglist.lua:105-110`)**: Return `#out, out` (`totalResultsFound, results`) by default instead of gating it behind `L.retailShape`.
3. **`GetTradePlayerItemInfo` (`tests/harness.lua:7215-7219`)**: Return 8 values (`name, texture, numItems, quality, enchantment, canLoseTransmog, isBound, itemID`) per `Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:102` (currently returns 6 with `isUsable` at #5).
4. **`GetTradeTargetItemInfo` (`tests/harness.lua:7220-7224`)**: Return 7 values including `itemID` at slot 7 per `Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:151` (currently returns 6).
5. **`GetTradeTargetItemLink` (`tests/harness.lua`)**: Implement alongside `GetTradePlayerItemLink` (`TradeFrame.lua:192`).
6. **`GetInboxHeaderInfo` (`tests/lib/mail.lua:51-53`)**: Return 15 values including `firstItemQuantity, firstItemLink` per `Blizzard_MailFrame/MailFrame.lua:340` (currently returns 13).
7. **`C_Spell.GetSpellInfo` (`tests/harness.lua:6795-6799`)**: Populate all 7 non-nilable `SpellInfo` fields (`name, iconID, originalIconID, castTime, minRange, maxRange, spellID`) per `Blizzard_APIDocumentationGenerated/SpellDocumentation.lua:1183`.
8. **`C_Spell.GetSpellCooldown` (`tests/harness.lua:6801-6806`)**: Populate `isActive` and `modRate` in `SpellCooldownInfo` per `Blizzard_APIDocumentationGenerated/SpellSharedDocumentation.lua:19`.
9. **`GetNormalizedRealmName` (`tests/harness.lua:6357`)**: Avoid returning `nil` (docs mark `Nilable = false` in `PlayerScriptDocumentation.lua:651`).
10. **Unimplemented globals**: Stub `C_AddOns.GetNumAddOns`, `C_AddOns.GetAddOnInfo`, `InCinematic`, `IsInCinematicScene`, `IsResting`, `IsMacClient`, `GetMouseFocus`, `FCF_GetCurrentChatFrame`, `GetNumGuildMembers`, `GetSpellCooldown`, `C_Container.GetItemCooldown`, `C_Item.GetItemCooldown`, `GetTaxiMapID`, `C_TaxiMap.GetTaxiNodesForMap`, `debugstack`, and the remaining 23 `Enum.TooltipDataType` entries.

## Full API Table (329 Ledger APIs)

| Family | API | Verdict | Blizzard Source (1.60.1) | Notes |
|---|---|---|---|---|
| `chat` | `AddMessage` | **same** | `Blizzard_ChatFrameBase/Shared/ChatFrame.lua:35` | Matches Blizzard UI 1.60.1 usage. |
| `chat` | `C_ChatInfo.InChatMessagingLockdown` | **same** | `Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:293` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_ChatInfo.RegisterAddonMessagePrefix` | **same** | `Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:469` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_ChatInfo.RequestCanLocalWhisperTarget` | **same** | `Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:502` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_ChatInfo.SendAddonMessage` | **same** | `Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:516` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_ChatInfo.SendChatMessage` | **same** | `Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:564` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.AcceptInvitation` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:11` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.AddClubStreamChatChannel` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:23` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.GetClubMembers` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:433` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.GetInvitationsForSelf` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:580` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.GetMemberInfo` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:611` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.GetMemberInfoForSelf` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:629` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.GetStreams` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:762` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `C_Club.GetSubscribedClubs` | **same** | `Blizzard_APIDocumentationGenerated/ClubDocumentation.lua:779` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `FCF_GetCurrentChatFrame` | **differs** | `Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua:1073` | Not defined in `tests/harness.lua` (returns `nil`). |
| `chat` | `C_ChatInfo.SwapChatChannelsByChannelIndex` | **same** | `Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:579` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `chat` | `GetChannelList` | **same** | `Blizzard_Channels/Classic/ChannelButton.lua:12` | Matches Blizzard UI 1.60.1 usage. |
| `chat` | `GetChannelName` | **same** | `Blizzard_Channels/Classic/ChannelButton.lua:169` | Matches Blizzard UI 1.60.1 usage. |
| `chat` | `IsDisplayChannelOwner` | **unknown** | `Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua:2829` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `chat` | `JoinChannelByName` | **unknown** | `not found in 1.60.1 UI` | C-side API not present in `Blizzard_APIDocumentationGenerated` or UI AddOns Lua. |
| `chat` | `LeaveChannelByName` | **unknown** | `Blizzard_Channels/Classic/ChannelList.lua:396` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `chat` | `SetChannelPassword` | **unknown** | `Blizzard_ChatFrameBase/Shared/SlashCommands.lua:970` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `frames` | `:ClearAllPoints` | **same** | `Blizzard_APIDocumentationGenerated/SimpleLineAPIDocumentation.lua:10` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:ClearFocus` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPISimpleCheckoutDocumentation.lua:19` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Click` | **same** | `Blizzard_APIDocumentationGenerated/SimpleButtonAPIDocumentation.lua:42` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:CreateActor` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameDocumentation.lua:18` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:CreateAnimation` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimGroupAPIDocumentation.lua:10` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:CreateAnimationGroup` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimatableObjectAPIDocumentation.lua:10` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:CreateFontString` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:78` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:CreateLine` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:95` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:CreateTexture` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:131` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Disable` | **same** | `Blizzard_APIDocumentationGenerated/DurationTextBindingObjectAPIDocumentation.lua:74` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:DoesClipChildren` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:188` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Enable` | **same** | `Blizzard_APIDocumentationGenerated/DurationTextBindingObjectAPIDocumentation.lua:83` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:EnableKeyboard` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:247` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:EnableMouse` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:73` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:EnableMouseWheel` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:95` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetAlpha` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:32` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetBottom` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:130` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetCenter` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:145` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetChildren` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:323` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetDuration` | **same** | `Blizzard_APIDocumentationGenerated/DurationTextBindingObjectAPIDocumentation.lua:92` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetEffectiveAlpha` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:366` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetEffectiveScale` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:381` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetFont` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:116` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetFrameLevel` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:421` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetFrameStrata` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:435` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetHeight` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:161` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetLeft` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:178` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetName` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameScriptObjectAPIDocumentation.lua:107` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetNumLines` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:265` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetNumPoints` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:52` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetObjectType` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameScriptObjectAPIDocumentation.lua:134` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetParent` | **same** | `Blizzard_APIDocumentationGenerated/SimpleObjectAPIDocumentation.lua:34` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetPoint` | **same** | `Blizzard_APIDocumentationGenerated/LuaColorCurveObjectAPIDocumentation.lua:84` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetRegions` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:577` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetRight` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:211` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetScale` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:205` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetScript` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:90` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetSpacing` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:322` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetStringHeight` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:325` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetStringWidth` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:339` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetText` | **same** | `Blizzard_APIDocumentationGenerated/SimpleButtonAPIDocumentation.lua:217` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetTexture` | **same** | `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua:219` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetTop` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:308` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetUnboundedStringWidth` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:398` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetVertexColor` | **same** | `Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua:66` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetWidth` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:323` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:HasFocus` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:408` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Hide` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:244` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:HighlightText` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:435` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:HookScript` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:179` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Insert` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:446` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsEnabled` | **same** | `Blizzard_APIDocumentationGenerated/DurationTextBindingObjectAPIDocumentation.lua:236` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsForbidden` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameScriptObjectAPIDocumentation.lua:242` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsMouseEnabled` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:467` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsMouseOver` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:507` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsPlaying` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:240` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsProtected` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:540` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsShown` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:278` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsTruncated` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:442` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:IsVisible` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:306` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Play` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:276` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Raise` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1000` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:RegisterEvent` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1019` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:RegisterForClicks` | **same** | `Blizzard_APIDocumentationGenerated/SimpleButtonAPIDocumentation.lua:271` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:RegisterForDrag` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1054` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetAllPoints` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:111` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetAlpha` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:330` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetAttribute` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1169` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetAutoFocus` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:616` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetBlendMode` | **same** | `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua:383` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetClampRectInsets` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1193` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetClampedToScreen` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1207` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetClipsChildren` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1218` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetColorTexture` | **same** | `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua:403` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetDesaturated` | **same** | `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua:417` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:GetDrawLayer` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameDocumentation.lua:152` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetDrawLayer` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameDocumentation.lua:446` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetDuration` | **same** | `Blizzard_APIDocumentationGenerated/DurationTextBindingObjectAPIDocumentation.lua:250` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetEndPoint` | **same** | `Blizzard_APIDocumentationGenerated/SimpleLineAPIDocumentation.lua:77` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFlipBookColumns` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimFlipBookAPIDocumentation.lua:75` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFlipBookFrames` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimFlipBookAPIDocumentation.lua:105` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFlipBookRows` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimFlipBookAPIDocumentation.lua:115` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFocus` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPISimpleCheckoutDocumentation.lua:68` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFont` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:677` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFontObject` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:696` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFrameLevel` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1281` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFrameStrata` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1293` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetFromAlpha` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAlphaAPIDocumentation.lua:38` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetGradient` | **same** | `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua:439` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetHeight` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:124` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetHitRectInsets` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1315` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetJustifyH` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:739` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetJustifyV` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:749` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetLooping` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimGroupAPIDocumentation.lua:316` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetMaxBytes` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:759` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetMaxLetters` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:769` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetMaxLines` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:580` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetMinMaxValues` | **same** | `Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua:154` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetModelByFileID` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:415` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetMouseClickEnabled` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:631` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetMovable` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1405` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetMultiLine` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:779` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetNonSpaceWrap` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:590` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetObeyStepOnDrag` | **same** | `Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua:165` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetOffset` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimTextureCoordTranslationAPIDocumentation.lua:24` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetOrder` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:330` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetOrientation` | **same** | `Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua:175` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetOrigin` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimRotationAPIDocumentation.lua:61` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetParent` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:340` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetPoint` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:135` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetPropagateKeyboardInput` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1426` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetPropagateMouseClicks` | **differs** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:677` | Not modelled in `tests/harness.lua` (returns `nil`). |
| `frames` | `:SetRotation` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPICharacterModelBaseDocumentation.lua:229` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetScale` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:557` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetScaleTo` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimScaleAPIDocumentation.lua:101` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetScript` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:363` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetShadowColor` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:857` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetShadowOffset` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:870` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetShown` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:567` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetSize` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:163` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetSmoothing` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:386` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetSpacing` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:881` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetStartDelay` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:396` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetStartPoint` | **same** | `Blizzard_APIDocumentationGenerated/SimpleLineAPIDocumentation.lua:100` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetTexCoord` | **same** | `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua:580` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetText` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPITooltipDocumentation.lua:120` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetTextColor` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:902` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetTextInsets` | **same** | `Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua:915` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetTexture` | **same** | `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua:604` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetThickness` | **same** | `Blizzard_APIDocumentationGenerated/SimpleLineAPIDocumentation.lua:113` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetThumbTexture` | **same** | `Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua:195` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetToAlpha` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAlphaAPIDocumentation.lua:49` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetToFinalAlpha` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimGroupAPIDocumentation.lua:349` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetToplevel` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1496` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetValue` | **same** | `Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua:206` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetValueStep` | **same** | `Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua:217` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetVertexColor` | **same** | `Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua:191` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetWidth` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:175` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:SetWordWrap` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:720` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Show` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua:610` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:StartMoving` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1548` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:Stop` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua:469` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:StopMovingOrSizing` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1571` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `:UnregisterEvent` | **same** | `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1598` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `C_NamePlate.GetNamePlateForUnit` | **same** | `Blizzard_APIDocumentationGenerated/NamePlateDocumentation.lua:11` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `ClearOverrideBindings` | **unknown** | `Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua:24` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `frames` | `CreateColor` | **same** | `Blizzard_SharedXMLBase/Color.lua:3` | Matches Blizzard UI 1.60.1 usage. |
| `frames` | `CreateFont` | **unknown** | `Blizzard_CombatText/Shared/CombatText.lua:6` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `frames` | `CreateFrame` | **same** | `Blizzard_AuraContainer/Blizzard_AuraContainerFrameProviders.lua:75` | Matches Blizzard UI 1.60.1 usage. |
| `frames` | `GetCursorPosition` | **same** | `Blizzard_APIDocumentationGenerated/InputDocumentation.lua:30` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `GetMouseFoci` | **same** | `Blizzard_APIDocumentationGenerated/InputDocumentation.lua:64` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `GetMouseFocus` | **differs** | `Blizzard_ActionBar/WoWLabs/ActionButtonOverrides.lua:398` | Not defined in `tests/harness.lua` (returns `nil`). |
| `frames` | `GetPhysicalScreenSize` | **same** | `Blizzard_APIDocumentationGenerated/ScreenDocumentation.lua:19` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `IsAltKeyDown` | **same** | `Blizzard_APIDocumentationGenerated/InputDocumentation.lua:88` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `IsControlKeyDown` | **same** | `Blizzard_APIDocumentationGenerated/InputDocumentation.lua:97` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `IsShiftKeyDown` | **same** | `Blizzard_APIDocumentationGenerated/InputDocumentation.lua:236` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `frames` | `SetOverrideBindingClick` | **unknown** | `Blizzard_GamepadSharedUtility/InputBindingStack/InputButtonBinding.lua:28` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `frames` | `ShowUIPanel` | **same** | `Blizzard_CooldownViewer/CooldownViewerSettings.lua:1712` | Matches Blizzard UI 1.60.1 usage. |
| `frames` | `StaticPopup_FindVisible` | **same** | `Blizzard_StaticPopup/StaticPopup.lua:156` | Matches Blizzard UI 1.60.1 usage. |
| `frames` | `StaticPopup_Hide` | **same** | `Blizzard_StaticPopup/StaticPopup.lua:450` | Matches Blizzard UI 1.60.1 usage. |
| `frames` | `StaticPopup_Show` | **same** | `Blizzard_StaticPopup/StaticPopup.lua:309` | Matches Blizzard UI 1.60.1 usage. |
| `frames` | `:GetItem` | **differs** | `Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseSellFrame.lua:411` | Not modelled in `tests/harness.lua` (returns `nil`). |
| `frames` | `:RegisterCallback` | **differs** | `Blizzard_FrameXMLUtil/ItemUtil.lua:68` | Not modelled in `tests/harness.lua` (returns `nil`). |
| `units` | `AcceptGroup` | **unknown** | `Blizzard_FrameXML/QuestSession.lua:659` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `units` | `C_PartyInfo.InviteUnit` | **same** | `Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua:357` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `C_PartyInfo.LeaveParty` | **same** | `Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua:484` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `C_PartyInfo.PromoteToLeader` | **same** | `Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua:507` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `C_Spell.GetSpellCooldown` | **differs** | `Blizzard_APIDocumentationGenerated/SpellDocumentation.lua:309` | Returns `{ startTime, duration, isEnabled }`; `SpellCooldownInfo` docs also include non-nilable `isActive` and `modRate`. |
| `units` | `C_Spell.GetSpellInfo` | **differs** | `Blizzard_APIDocumentationGenerated/SpellDocumentation.lua:416` | Returns `{ name, spellID }`; `SpellInfo` docs specify 7 non-nilable fields (`name`, `iconID`, `originalIconID`, `castTime`, `minRange`, `maxRange`, `spellID`). |
| `units` | `C_Spell.GetSpellName` | **same** | `Blizzard_APIDocumentationGenerated/SpellDocumentation.lua:518` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `CheckInteractDistance` | **same** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:114` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `GetNormalizedRealmName` | **differs** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:651` | Returns `nil` when `client.realm == false`; docs mark return `Nilable = false`. |
| `units` | `GetNumGroupMembers` | **same** | `Blizzard_Calendar/Mainline/Blizzard_Calendar.lua:4022` | Matches Blizzard UI 1.60.1 usage. |
| `units` | `GetNumSubgroupMembers` | **same** | `Blizzard_CompactRaidFrames/Blizzard_CompactRaidFrameContainer.lua:378` | Matches Blizzard UI 1.60.1 usage. |
| `units` | `GetRaidRosterInfo` | **same** | `Blizzard_CompactRaidFrames/Blizzard_CompactRaidFrameContainer.lua:396` | Matches Blizzard UI 1.60.1 usage. |
| `units` | `GetRealmName` | **same** | `Blizzard_APIDocumentationGenerated/ConnectionDocumentation.lua:69` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `GetSpellCooldown` | **differs** | `Blizzard_CooldownBroadcaster/Blizzard_CooldownBroadcaster.lua:212` | Not defined in `tests/harness.lua` (returns `nil`). |
| `units` | `InCombatLockdown` | **same** | `Blizzard_AddOnPerformance/AddOnPerformance.lua:54` | Matches Blizzard UI 1.60.1 usage. |
| `units` | `InviteUnit` | **unknown** | `Blizzard_Calendar/Mainline/Blizzard_Calendar.lua:937` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `units` | `IsInGroup` | **same** | `Blizzard_Calendar/Mainline/Blizzard_Calendar.lua:4010` | Matches Blizzard UI 1.60.1 usage. |
| `units` | `IsInRaid` | **same** | `Blizzard_Calendar/Mainline/Blizzard_Calendar.lua:4010` | Matches Blizzard UI 1.60.1 usage. |
| `units` | `IsPlayerSpell` | **unknown** | `Blizzard_DeprecatedSpellBook/Deprecated_SpellBook.lua:11` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `units` | `IsSpellKnown` | **unknown** | `Blizzard_DeprecatedSpellBook/Deprecated_SpellBook.lua:16` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `units` | `LeaveParty` | **unknown** | `Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.lua:433` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `units` | `PromoteToLeader` | **unknown** | `Blizzard_DeprecatedPartyInfo/Deprecated_PartyInfo.lua:28` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `units` | `UnitAffectingCombat` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:614` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitCanAttack` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:763` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitCastingInfo` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:828` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitChannelInfo` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:870` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitClass` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:911` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitExists` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1192` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitFactionGroup` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1207` | Returns `"Horde"`/`"Alliance"` + localized string (never `"H"`/`"A"`), matching `UnitDocumentation.lua:1207`. |
| `units` | `UnitFullName` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1224` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitGUID` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1241` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitIsConnected` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1855` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitIsEnemy` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1946` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitIsGroupLeader` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2039` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitIsPlayer` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2271` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitIsUnit` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2410` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitIsVisible` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2428` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitLevel` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2474` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitName` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2489` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitOnTaxi` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2570` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `UnitIsAFK` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1778` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `units` | `DeclineGroup` | **unknown** | `Blizzard_FrameXML/QuestSession.lua:664` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `units` | `UnitIsDeadOrGhost` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1931` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `:AddLine` | **unknown** | `Blizzard_SharedMapDataProviders/QuestOfferDataProvider.lua:965` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `:GetMapID` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIBlobDocumentation.lua:57` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `:GetNormalizedCursorPosition` | **same** | `Blizzard_MapCanvas/Blizzard_MapCanvas.lua:968` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `:GetXY` | **same** | `Blizzard_SharedXML/Vector2D.lua:77` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `:NumLines` | **unknown** | `Blizzard_AchievementUI/Cata/Blizzard_AchievementUI.lua:2419` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `:RemoveChannel` | **same** | `Blizzard_ChatFrameBase/Shared/ChatFrame.lua:179` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `:SetFlipBookFrameHeight` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimFlipBookAPIDocumentation.lua:85` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `:SetFlipBookFrameWidth` | **same** | `Blizzard_APIDocumentationGenerated/SimpleAnimFlipBookAPIDocumentation.lua:95` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `:SetMapID` | **same** | `Blizzard_APIDocumentationGenerated/FrameAPIBlobDocumentation.lua:120` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `:SetMouseMotionEnabled` | **same** | `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:642` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_AddOns.DisableAddOn` | **same** | `Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua:11` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_AddOns.GetAddOnInfo` | **differs** | `Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua:114` | Not defined in `tests/harness.lua` (returns `nil` instead of 6 values). |
| `world` | `C_AddOns.GetAddOnMetadata` | **same** | `Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua:165` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_AddOns.GetNumAddOns` | **differs** | `Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua:256` | Not defined in `tests/harness.lua` (returns `nil` instead of `number`). |
| `world` | `C_AddOns.IsAddOnLoaded` | **same** | `Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua:322` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_CVar.GetCVar` | **same** | `Blizzard_APIDocumentationGenerated/CVarDocumentation.lua:20` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_CVar.GetCVarBool` | **same** | `Blizzard_APIDocumentationGenerated/CVarDocumentation.lua:51` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_CVar.SetCVar` | **same** | `Blizzard_APIDocumentationGenerated/CVarDocumentation.lua:131` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_IncomingSummon.IncomingSummonStatus` | **same** | `Blizzard_APIDocumentationGenerated/IncomingSummonDocumentation.lua:26` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_InputInterfaceStyle.GetCurrentStyle` | **same** | `Blizzard_APIDocumentationGenerated/InputInterfaceStyleDocumentation.lua:11` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Item.GetItemCount` | **same** | `Blizzard_APIDocumentationGenerated/ItemDocumentation.lua:451` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_LFGList.GetActiveEntryInfo` | **same** | `Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:139` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_LFGList.GetActivityInfoTable` | **same** | `Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:184` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_LFGList.GetAvailableActivities` | **unknown** | `Blizzard_GroupFinder/Mainline/LFGList.lua:653` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `C_LFGList.GetSearchResultInfo` | **same** | `Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:394` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_LFGList.GetSearchResultPlayerInfo` | **same** | `Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:428` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_LFGList.GetSearchResults` | **differs** | `Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:446` | `tests/lib/fake_lfglist.lua:108` returns 1 table by default (2 values only when `retailShape = true`); docs return `totalResultsFound, results`. |
| `world` | `C_LFGList.HasActiveEntryInfo` | **same** | `Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:456` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_LFGList.RemoveListing` | **same** | `Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua:330` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `C_LFGList.Search` | **same** | `Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:572` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetBestMapForUnit` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:49` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetMapArtLayerTextures` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:135` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetMapArtLayers` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:152` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetMapChildrenInfo` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:198` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetMapInfo` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:312` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetMapInfoAtPosition` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:328` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetMapPosFromWorldPos` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:381` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetPlayerMapPosition` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:437` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.GetWorldPosFromMapPos` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:506` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Map.OpenWorldMap` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:578` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_SummonInfo.ConfirmSummon` | **same** | `Blizzard_APIDocumentationGenerated/SummonInfoDocumentation.lua:15` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_SummonInfo.GetSummonConfirmSummoner` | **same** | `Blizzard_APIDocumentationGenerated/SummonInfoDocumentation.lua:28` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_TaxiMap.GetAllTaxiNodes` | **same** | `Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:11` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_TaxiMap.GetTaxiNodesForMap` | **differs** | `Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:27` | Not defined in `C_TaxiMap` (`tests/lib/fakes8.lua:214`, returns `nil`). |
| `world` | `C_Timer.After` | **same** | `Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua:11` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_Timer.NewTicker` | **same** | `Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua:22` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `CreateVector2D` | **same** | `Blizzard_SharedXML/Vector2D.lua:55` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `FlashClientIcon` | **same** | `Blizzard_APIDocumentationGenerated/ClientDocumentation.lua:10` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetBuildInfo` | **same** | `Blizzard_APIDocumentationGenerated/BuildDocumentation.lua:10` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetLocale` | **same** | `Blizzard_APIDocumentationGenerated/LocaleDocumentation.lua:49` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetCVar` | **same** | `Blizzard_SharedXMLBase/CvarUtil.lua:17` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `GetCVarBool` | **same** | `Blizzard_SharedXMLBase/CvarUtil.lua:33` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `GetGameTime` | **same** | `Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua:10` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetGuildInfo` | **unknown** | `Blizzard_DeprecatedGuildScript/Deprecated_GuildScript.lua:20` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `GetInboxHeaderInfo` | **differs** | `Blizzard_MailFrame/MailFrame.lua:340` | `tests/lib/mail.lua:51` returns 13 values; `MailFrame.lua:340` unpacks 15 values (`firstItemQuantity`, `firstItemLink`). |
| `world` | `GetInboxNumItems` | **same** | `Blizzard_MailFrame/MailFrame.lua:317` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `GetMoney` | **same** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:642` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetPlayerTradeMoney` | **same** | `Blizzard_MoneyFrame/Shared/MoneyFrame.lua:100` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `GetRealZoneText` | **same** | `Blizzard_APIDocumentationGenerated/ZoneScriptDocumentation.lua:28` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetServerTime` | **same** | `Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua:30` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetSubZoneText` | **same** | `Blizzard_APIDocumentationGenerated/ZoneScriptDocumentation.lua:43` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetTargetTradeMoney` | **same** | `Blizzard_MoneyFrame/Shared/MoneyFrame.lua:117` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `GetTaxiMapID` | **differs** | `Blizzard_FlightMap/Blizzard_FlightMap.lua:87` | Not defined in `tests/harness.lua` (returns `nil`). |
| `world` | `GetTime` | **same** | `Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua:57` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetTradePlayerItemInfo` | **differs** | `Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:102` | Returns 6 values with `isUsable` (`true`) at slot 5; `TradeFrame.lua:102` unpacks 8 values (`enchantment` at #5, `itemID` at #8). |
| `world` | `GetZoneText` | **same** | `Blizzard_APIDocumentationGenerated/ZoneScriptDocumentation.lua:52` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `InCinematic` | **differs** | `Blizzard_APIDocumentationGenerated/CinematicDocumentation.lua:43` | Not defined in `tests/harness.lua` (returns `nil` instead of `bool`). |
| `world` | `InitiateTrade` | **same** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:1242` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `IsInCinematicScene` | **differs** | `Blizzard_FrameXML/Shared/CinematicFrame.lua:123` | Not defined in `tests/harness.lua` (returns `nil` instead of `bool`). |
| `world` | `IsInGuild` | **same** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:1324` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `IsInInstance` | **same** | `Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua:170` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `IsMounted` | **same** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:1399` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `NumTaxiNodes` | **same** | `Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:54` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `PlaySound` | **unknown** | `Blizzard_AccountStore/Blizzard_AccountStore.lua:27` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `SetCVar` | **same** | `Blizzard_SharedXMLBase/CvarUtil.lua:9` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `TakeTaxiNode` | **same** | `Blizzard_FlightMap/FM_FlightPathDataProvider.lua:236` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `TaxiNodeCost` | **same** | `Blizzard_FlightMap/FM_FlightPathDataProvider.lua:250` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `TaxiNodeGetType` | **same** | `Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:66` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `TaxiNodeName` | **same** | `Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:138` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `TaxiNodePosition` | **same** | `Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:71` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `UnitIsGroupAssistant` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2023` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `UnitIsRaidOfficer` | **same** | `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:2334` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `canaccessvalue` | **same** | `Blizzard_APIDocumentationGenerated/FrameScriptDocumentation.lua:65` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `date` | **unknown** | `Blizzard_AccessibilityTemplates/TextSizeManager.lua:12` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `debugstack` | **differs** | `Blizzard_CooldownViewer/CooldownViewer.lua:543` | Not defined in `tests/harness.lua` (returns `nil`). |
| `world` | `geterrorhandler` | **unknown** | `Blizzard_PrintHandler/Blizzard_PrintHandler.lua:3` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `hooksecurefunc` | **same** | `Blizzard_Dispatcher/Blizzard_Dispatcher.lua:260` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `issecretvalue` | **same** | `Blizzard_APIDocumentationGenerated/FrameScriptDocumentation.lua:287` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `time` | **unknown** | `Blizzard_AccountStore/Blizzard_AccountStoreCardTemplates.lua:97` | Not in `Blizzard_APIDocumentationGenerated`; only call-site usage seen in UI Lua. |
| `world` | `GetTradePlayerItemLink` | **same** | `Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:132` | Matches Blizzard UI 1.60.1 usage. |
| `world` | `GetNumGuildMembers` | **differs** | `Blizzard_Calendar/Mainline/Blizzard_Calendar.lua:4162` | Not defined in `tests/harness.lua` (returns `nil`). |
| `world` | `GetTradeTargetItemLink` | **differs** | `Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:192` | Not defined in `tests/harness.lua` (returns `nil`). |
| `world` | `GetTradeTargetItemInfo` | **differs** | `Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:151` | Returns 6 values; `TradeFrame.lua:151` unpacks 7 values (`itemID` at #7). |
| `world` | `C_Container.GetItemCooldown` | **differs** | `Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua:337` | Not defined in `tests/harness.lua` (returns `nil`). |
| `world` | `C_Item.GetItemCooldown` | **differs** | `Blizzard_APIDocumentationGenerated/ItemDocumentation.lua:434` | Not defined in `tests/harness.lua` (returns `nil`). |
| `world` | `IsResting` | **differs** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:1471` | Not defined in `tests/harness.lua` (returns `nil` instead of `bool`). |
| `world` | `C_QuestLog.GetInfo` | **same** | `Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua:191` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `GetBindLocation` | **same** | `Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua:266` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `C_QuestLog.GetNumQuestLogEntries` | **same** | `Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua:303` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
| `world` | `IsMacClient` | **differs** | `Blizzard_APIDocumentationGenerated/BuildDocumentation.lua:75` | Not defined in `tests/harness.lua` (returns `nil` instead of `bool`). |
| `world` | `C_Map.GetUserWaypoint` | **same** | `Blizzard_APIDocumentationGenerated/MapDocumentation.lua:454` | Signature/return shape matches `Blizzard_APIDocumentationGenerated`. |
