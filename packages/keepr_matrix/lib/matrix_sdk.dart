// ignore_for_file: unused_import

library keepr_matrix;

import "dart:async";
import "dart:convert";
import "dart:ffi";
import "dart:io" show Platform, File, Directory;
import "dart:isolate";
import "dart:typed_data";

import "package:ffi/ffi.dart";

import "uniffi_runtime.dart";
export "uniffi_runtime.dart";

class ServerVendorInfo {
  final String serverName;
  final String version;
  ServerVendorInfo({required this.serverName, required this.version});
}

class FfiConverterServerVendorInfo {
  static ServerVendorInfo lift(RustBuffer buf) {
    return FfiConverterServerVendorInfo.read(buf.asUint8List()).value;
  }

  static LiftRetVal<ServerVendorInfo> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final serverName_lifted = FfiConverterString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final serverName = serverName_lifted.value;
    new_offset += serverName_lifted.bytesRead;
    final version_lifted = FfiConverterString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final version = version_lifted.value;
    new_offset += version_lifted.bytesRead;
    return LiftRetVal(
      ServerVendorInfo(serverName: serverName, version: version),
      new_offset - buf.offsetInBytes,
    );
  }

  static RustBuffer lower(ServerVendorInfo value) {
    final total_length =
        FfiConverterString.allocationSize(value.serverName) +
        FfiConverterString.allocationSize(value.version) +
        0;
    final buf = Uint8List(total_length);
    write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(ServerVendorInfo value, Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    new_offset += FfiConverterString.write(
      value.serverName,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterString.write(
      value.version,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset - buf.offsetInBytes;
  }

  static int allocationSize(ServerVendorInfo value) {
    return FfiConverterString.allocationSize(value.serverName) +
        FfiConverterString.allocationSize(value.version) +
        0;
  }
}

class TileServerInfo {
  final String mapStyleUrl;
  TileServerInfo({required this.mapStyleUrl});
}

class FfiConverterTileServerInfo {
  static TileServerInfo lift(RustBuffer buf) {
    return FfiConverterTileServerInfo.read(buf.asUint8List()).value;
  }

  static LiftRetVal<TileServerInfo> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final mapStyleUrl_lifted = FfiConverterString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final mapStyleUrl = mapStyleUrl_lifted.value;
    new_offset += mapStyleUrl_lifted.bytesRead;
    return LiftRetVal(
      TileServerInfo(mapStyleUrl: mapStyleUrl),
      new_offset - buf.offsetInBytes,
    );
  }

  static RustBuffer lower(TileServerInfo value) {
    final total_length =
        FfiConverterString.allocationSize(value.mapStyleUrl) + 0;
    final buf = Uint8List(total_length);
    write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(TileServerInfo value, Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    new_offset += FfiConverterString.write(
      value.mapStyleUrl,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset - buf.offsetInBytes;
  }

  static int allocationSize(TileServerInfo value) {
    return FfiConverterString.allocationSize(value.mapStyleUrl) + 0;
  }
}

class RoomPowerLevelChanges {
  final int? ban;
  final int? invite;
  final int? kick;
  final int? redact;
  final int? eventsDefault;
  final int? stateDefault;
  final int? usersDefault;
  final int? roomName;
  final int? roomAvatar;
  final int? roomTopic;
  final int? spaceChild;
  final int? beacon;
  final int? beaconInfo;
  RoomPowerLevelChanges({
    this.ban = null,
    this.invite = null,
    this.kick = null,
    this.redact = null,
    this.eventsDefault = null,
    this.stateDefault = null,
    this.usersDefault = null,
    this.roomName = null,
    this.roomAvatar = null,
    this.roomTopic = null,
    this.spaceChild = null,
    this.beacon = null,
    this.beaconInfo = null,
  });
}

class FfiConverterRoomPowerLevelChanges {
  static RoomPowerLevelChanges lift(RustBuffer buf) {
    return FfiConverterRoomPowerLevelChanges.read(buf.asUint8List()).value;
  }

  static LiftRetVal<RoomPowerLevelChanges> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final ban_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final ban = ban_lifted.value;
    new_offset += ban_lifted.bytesRead;
    final invite_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final invite = invite_lifted.value;
    new_offset += invite_lifted.bytesRead;
    final kick_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final kick = kick_lifted.value;
    new_offset += kick_lifted.bytesRead;
    final redact_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final redact = redact_lifted.value;
    new_offset += redact_lifted.bytesRead;
    final eventsDefault_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final eventsDefault = eventsDefault_lifted.value;
    new_offset += eventsDefault_lifted.bytesRead;
    final stateDefault_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final stateDefault = stateDefault_lifted.value;
    new_offset += stateDefault_lifted.bytesRead;
    final usersDefault_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final usersDefault = usersDefault_lifted.value;
    new_offset += usersDefault_lifted.bytesRead;
    final roomName_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final roomName = roomName_lifted.value;
    new_offset += roomName_lifted.bytesRead;
    final roomAvatar_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final roomAvatar = roomAvatar_lifted.value;
    new_offset += roomAvatar_lifted.bytesRead;
    final roomTopic_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final roomTopic = roomTopic_lifted.value;
    new_offset += roomTopic_lifted.bytesRead;
    final spaceChild_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final spaceChild = spaceChild_lifted.value;
    new_offset += spaceChild_lifted.bytesRead;
    final beacon_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final beacon = beacon_lifted.value;
    new_offset += beacon_lifted.bytesRead;
    final beaconInfo_lifted = FfiConverterOptionalInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final beaconInfo = beaconInfo_lifted.value;
    new_offset += beaconInfo_lifted.bytesRead;
    return LiftRetVal(
      RoomPowerLevelChanges(
        ban: ban,
        invite: invite,
        kick: kick,
        redact: redact,
        eventsDefault: eventsDefault,
        stateDefault: stateDefault,
        usersDefault: usersDefault,
        roomName: roomName,
        roomAvatar: roomAvatar,
        roomTopic: roomTopic,
        spaceChild: spaceChild,
        beacon: beacon,
        beaconInfo: beaconInfo,
      ),
      new_offset - buf.offsetInBytes,
    );
  }

  static RustBuffer lower(RoomPowerLevelChanges value) {
    final total_length =
        FfiConverterOptionalInt64.allocationSize(value.ban) +
        FfiConverterOptionalInt64.allocationSize(value.invite) +
        FfiConverterOptionalInt64.allocationSize(value.kick) +
        FfiConverterOptionalInt64.allocationSize(value.redact) +
        FfiConverterOptionalInt64.allocationSize(value.eventsDefault) +
        FfiConverterOptionalInt64.allocationSize(value.stateDefault) +
        FfiConverterOptionalInt64.allocationSize(value.usersDefault) +
        FfiConverterOptionalInt64.allocationSize(value.roomName) +
        FfiConverterOptionalInt64.allocationSize(value.roomAvatar) +
        FfiConverterOptionalInt64.allocationSize(value.roomTopic) +
        FfiConverterOptionalInt64.allocationSize(value.spaceChild) +
        FfiConverterOptionalInt64.allocationSize(value.beacon) +
        FfiConverterOptionalInt64.allocationSize(value.beaconInfo) +
        0;
    final buf = Uint8List(total_length);
    write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(RoomPowerLevelChanges value, Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    new_offset += FfiConverterOptionalInt64.write(
      value.ban,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.invite,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.kick,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.redact,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.eventsDefault,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.stateDefault,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.usersDefault,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.roomName,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.roomAvatar,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.roomTopic,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.spaceChild,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.beacon,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalInt64.write(
      value.beaconInfo,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset - buf.offsetInBytes;
  }

  static int allocationSize(RoomPowerLevelChanges value) {
    return FfiConverterOptionalInt64.allocationSize(value.ban) +
        FfiConverterOptionalInt64.allocationSize(value.invite) +
        FfiConverterOptionalInt64.allocationSize(value.kick) +
        FfiConverterOptionalInt64.allocationSize(value.redact) +
        FfiConverterOptionalInt64.allocationSize(value.eventsDefault) +
        FfiConverterOptionalInt64.allocationSize(value.stateDefault) +
        FfiConverterOptionalInt64.allocationSize(value.usersDefault) +
        FfiConverterOptionalInt64.allocationSize(value.roomName) +
        FfiConverterOptionalInt64.allocationSize(value.roomAvatar) +
        FfiConverterOptionalInt64.allocationSize(value.roomTopic) +
        FfiConverterOptionalInt64.allocationSize(value.spaceChild) +
        FfiConverterOptionalInt64.allocationSize(value.beacon) +
        FfiConverterOptionalInt64.allocationSize(value.beaconInfo) +
        0;
  }
}

class VirtualElementCallWidgetConfig {
  final Intent? intent;
  final bool? skipLobby;
  final HeaderStyle? header;
  final bool? hideHeader;
  final bool? preload;
  final bool? appPrompt;
  final bool? confineToRoom;
  final bool? hideScreensharing;
  final bool? controlledAudioDevices;
  final NotificationType? sendNotificationType;
  VirtualElementCallWidgetConfig({
    this.intent,
    this.skipLobby = null,
    this.header = null,
    this.hideHeader = null,
    this.preload = null,
    this.appPrompt = null,
    this.confineToRoom = null,
    this.hideScreensharing = null,
    this.controlledAudioDevices = null,
    this.sendNotificationType = null,
  });
}

class FfiConverterVirtualElementCallWidgetConfig {
  static VirtualElementCallWidgetConfig lift(RustBuffer buf) {
    return FfiConverterVirtualElementCallWidgetConfig.read(buf.asUint8List())
        .value;
  }

  static LiftRetVal<VirtualElementCallWidgetConfig> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final intent_lifted = FfiConverterOptionalIntent.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final intent = intent_lifted.value;
    new_offset += intent_lifted.bytesRead;
    final skipLobby_lifted = FfiConverterOptionalBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final skipLobby = skipLobby_lifted.value;
    new_offset += skipLobby_lifted.bytesRead;
    final header_lifted = FfiConverterOptionalHeaderStyle.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final header = header_lifted.value;
    new_offset += header_lifted.bytesRead;
    final hideHeader_lifted = FfiConverterOptionalBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final hideHeader = hideHeader_lifted.value;
    new_offset += hideHeader_lifted.bytesRead;
    final preload_lifted = FfiConverterOptionalBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final preload = preload_lifted.value;
    new_offset += preload_lifted.bytesRead;
    final appPrompt_lifted = FfiConverterOptionalBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final appPrompt = appPrompt_lifted.value;
    new_offset += appPrompt_lifted.bytesRead;
    final confineToRoom_lifted = FfiConverterOptionalBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final confineToRoom = confineToRoom_lifted.value;
    new_offset += confineToRoom_lifted.bytesRead;
    final hideScreensharing_lifted = FfiConverterOptionalBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final hideScreensharing = hideScreensharing_lifted.value;
    new_offset += hideScreensharing_lifted.bytesRead;
    final controlledAudioDevices_lifted = FfiConverterOptionalBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final controlledAudioDevices = controlledAudioDevices_lifted.value;
    new_offset += controlledAudioDevices_lifted.bytesRead;
    final sendNotificationType_lifted =
        FfiConverterOptionalNotificationType.read(
          Uint8List.view(buf.buffer, new_offset),
        );
    final sendNotificationType = sendNotificationType_lifted.value;
    new_offset += sendNotificationType_lifted.bytesRead;
    return LiftRetVal(
      VirtualElementCallWidgetConfig(
        intent: intent,
        skipLobby: skipLobby,
        header: header,
        hideHeader: hideHeader,
        preload: preload,
        appPrompt: appPrompt,
        confineToRoom: confineToRoom,
        hideScreensharing: hideScreensharing,
        controlledAudioDevices: controlledAudioDevices,
        sendNotificationType: sendNotificationType,
      ),
      new_offset - buf.offsetInBytes,
    );
  }

  static RustBuffer lower(VirtualElementCallWidgetConfig value) {
    final total_length =
        FfiConverterOptionalIntent.allocationSize(value.intent) +
        FfiConverterOptionalBool.allocationSize(value.skipLobby) +
        FfiConverterOptionalHeaderStyle.allocationSize(value.header) +
        FfiConverterOptionalBool.allocationSize(value.hideHeader) +
        FfiConverterOptionalBool.allocationSize(value.preload) +
        FfiConverterOptionalBool.allocationSize(value.appPrompt) +
        FfiConverterOptionalBool.allocationSize(value.confineToRoom) +
        FfiConverterOptionalBool.allocationSize(value.hideScreensharing) +
        FfiConverterOptionalBool.allocationSize(value.controlledAudioDevices) +
        FfiConverterOptionalNotificationType.allocationSize(
          value.sendNotificationType,
        ) +
        0;
    final buf = Uint8List(total_length);
    write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(VirtualElementCallWidgetConfig value, Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    new_offset += FfiConverterOptionalIntent.write(
      value.intent,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalBool.write(
      value.skipLobby,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalHeaderStyle.write(
      value.header,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalBool.write(
      value.hideHeader,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalBool.write(
      value.preload,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalBool.write(
      value.appPrompt,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalBool.write(
      value.confineToRoom,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalBool.write(
      value.hideScreensharing,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalBool.write(
      value.controlledAudioDevices,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalNotificationType.write(
      value.sendNotificationType,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset - buf.offsetInBytes;
  }

  static int allocationSize(VirtualElementCallWidgetConfig value) {
    return FfiConverterOptionalIntent.allocationSize(value.intent) +
        FfiConverterOptionalBool.allocationSize(value.skipLobby) +
        FfiConverterOptionalHeaderStyle.allocationSize(value.header) +
        FfiConverterOptionalBool.allocationSize(value.hideHeader) +
        FfiConverterOptionalBool.allocationSize(value.preload) +
        FfiConverterOptionalBool.allocationSize(value.appPrompt) +
        FfiConverterOptionalBool.allocationSize(value.confineToRoom) +
        FfiConverterOptionalBool.allocationSize(value.hideScreensharing) +
        FfiConverterOptionalBool.allocationSize(value.controlledAudioDevices) +
        FfiConverterOptionalNotificationType.allocationSize(
          value.sendNotificationType,
        ) +
        0;
  }
}

class VirtualElementCallWidgetProperties {
  final String elementCallUrl;
  final String widgetId;
  final String? parentUrl;
  final double? fontScale;
  final String? font;
  final EncryptionSystem encryption;
  final String? posthogUserId;
  final String? posthogApiHost;
  final String? posthogApiKey;
  final String? rageshakeSubmitUrl;
  final String? sentryDsn;
  final String? sentryEnvironment;
  VirtualElementCallWidgetProperties({
    required this.elementCallUrl,
    required this.widgetId,
    this.parentUrl = null,
    this.fontScale = null,
    this.font = null,
    required this.encryption,
    this.posthogUserId = null,
    this.posthogApiHost = null,
    this.posthogApiKey = null,
    this.rageshakeSubmitUrl = null,
    this.sentryDsn = null,
    this.sentryEnvironment = null,
  });
}

class FfiConverterVirtualElementCallWidgetProperties {
  static VirtualElementCallWidgetProperties lift(RustBuffer buf) {
    return FfiConverterVirtualElementCallWidgetProperties.read(
      buf.asUint8List(),
    ).value;
  }

  static LiftRetVal<VirtualElementCallWidgetProperties> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final elementCallUrl_lifted = FfiConverterString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final elementCallUrl = elementCallUrl_lifted.value;
    new_offset += elementCallUrl_lifted.bytesRead;
    final widgetId_lifted = FfiConverterString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final widgetId = widgetId_lifted.value;
    new_offset += widgetId_lifted.bytesRead;
    final parentUrl_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final parentUrl = parentUrl_lifted.value;
    new_offset += parentUrl_lifted.bytesRead;
    final fontScale_lifted = FfiConverterOptionalDouble64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final fontScale = fontScale_lifted.value;
    new_offset += fontScale_lifted.bytesRead;
    final font_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final font = font_lifted.value;
    new_offset += font_lifted.bytesRead;
    final encryption_lifted = FfiConverterEncryptionSystem.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final encryption = encryption_lifted.value;
    new_offset += encryption_lifted.bytesRead;
    final posthogUserId_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final posthogUserId = posthogUserId_lifted.value;
    new_offset += posthogUserId_lifted.bytesRead;
    final posthogApiHost_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final posthogApiHost = posthogApiHost_lifted.value;
    new_offset += posthogApiHost_lifted.bytesRead;
    final posthogApiKey_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final posthogApiKey = posthogApiKey_lifted.value;
    new_offset += posthogApiKey_lifted.bytesRead;
    final rageshakeSubmitUrl_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final rageshakeSubmitUrl = rageshakeSubmitUrl_lifted.value;
    new_offset += rageshakeSubmitUrl_lifted.bytesRead;
    final sentryDsn_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final sentryDsn = sentryDsn_lifted.value;
    new_offset += sentryDsn_lifted.bytesRead;
    final sentryEnvironment_lifted = FfiConverterOptionalString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final sentryEnvironment = sentryEnvironment_lifted.value;
    new_offset += sentryEnvironment_lifted.bytesRead;
    return LiftRetVal(
      VirtualElementCallWidgetProperties(
        elementCallUrl: elementCallUrl,
        widgetId: widgetId,
        parentUrl: parentUrl,
        fontScale: fontScale,
        font: font,
        encryption: encryption,
        posthogUserId: posthogUserId,
        posthogApiHost: posthogApiHost,
        posthogApiKey: posthogApiKey,
        rageshakeSubmitUrl: rageshakeSubmitUrl,
        sentryDsn: sentryDsn,
        sentryEnvironment: sentryEnvironment,
      ),
      new_offset - buf.offsetInBytes,
    );
  }

  static RustBuffer lower(VirtualElementCallWidgetProperties value) {
    final total_length =
        FfiConverterString.allocationSize(value.elementCallUrl) +
        FfiConverterString.allocationSize(value.widgetId) +
        FfiConverterOptionalString.allocationSize(value.parentUrl) +
        FfiConverterOptionalDouble64.allocationSize(value.fontScale) +
        FfiConverterOptionalString.allocationSize(value.font) +
        FfiConverterEncryptionSystem.allocationSize(value.encryption) +
        FfiConverterOptionalString.allocationSize(value.posthogUserId) +
        FfiConverterOptionalString.allocationSize(value.posthogApiHost) +
        FfiConverterOptionalString.allocationSize(value.posthogApiKey) +
        FfiConverterOptionalString.allocationSize(value.rageshakeSubmitUrl) +
        FfiConverterOptionalString.allocationSize(value.sentryDsn) +
        FfiConverterOptionalString.allocationSize(value.sentryEnvironment) +
        0;
    final buf = Uint8List(total_length);
    write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(VirtualElementCallWidgetProperties value, Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    new_offset += FfiConverterString.write(
      value.elementCallUrl,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterString.write(
      value.widgetId,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.parentUrl,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalDouble64.write(
      value.fontScale,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.font,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterEncryptionSystem.write(
      value.encryption,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.posthogUserId,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.posthogApiHost,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.posthogApiKey,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.rageshakeSubmitUrl,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.sentryDsn,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalString.write(
      value.sentryEnvironment,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset - buf.offsetInBytes;
  }

  static int allocationSize(VirtualElementCallWidgetProperties value) {
    return FfiConverterString.allocationSize(value.elementCallUrl) +
        FfiConverterString.allocationSize(value.widgetId) +
        FfiConverterOptionalString.allocationSize(value.parentUrl) +
        FfiConverterOptionalDouble64.allocationSize(value.fontScale) +
        FfiConverterOptionalString.allocationSize(value.font) +
        FfiConverterEncryptionSystem.allocationSize(value.encryption) +
        FfiConverterOptionalString.allocationSize(value.posthogUserId) +
        FfiConverterOptionalString.allocationSize(value.posthogApiHost) +
        FfiConverterOptionalString.allocationSize(value.posthogApiKey) +
        FfiConverterOptionalString.allocationSize(value.rageshakeSubmitUrl) +
        FfiConverterOptionalString.allocationSize(value.sentryDsn) +
        FfiConverterOptionalString.allocationSize(value.sentryEnvironment) +
        0;
  }
}

enum QrCodeLoginException implements Exception {
  oAuth,
  loginFailure,
  unexpectedMessage,
  secureChannel,
  notFound,
  crossProcessRefreshLock,
  userIdDiscovery,
  sessionTokens,
  deviceKeyUpload,
  secretImport,
  serverReset,
}

class FfiConverterQrCodeLoginException {
  static LiftRetVal<QrCodeLoginException> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(QrCodeLoginException.oAuth, 4);
      case 2:
        return LiftRetVal(QrCodeLoginException.loginFailure, 4);
      case 3:
        return LiftRetVal(QrCodeLoginException.unexpectedMessage, 4);
      case 4:
        return LiftRetVal(QrCodeLoginException.secureChannel, 4);
      case 5:
        return LiftRetVal(QrCodeLoginException.notFound, 4);
      case 6:
        return LiftRetVal(QrCodeLoginException.crossProcessRefreshLock, 4);
      case 7:
        return LiftRetVal(QrCodeLoginException.userIdDiscovery, 4);
      case 8:
        return LiftRetVal(QrCodeLoginException.sessionTokens, 4);
      case 9:
        return LiftRetVal(QrCodeLoginException.deviceKeyUpload, 4);
      case 10:
        return LiftRetVal(QrCodeLoginException.secretImport, 4);
      case 11:
        return LiftRetVal(QrCodeLoginException.serverReset, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static QrCodeLoginException lift(RustBuffer buffer) {
    return FfiConverterQrCodeLoginException.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(QrCodeLoginException input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(QrCodeLoginException _value) {
    return 4;
  }

  static int write(QrCodeLoginException value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

class QrCodeLoginExceptionErrorHandler
    extends UniffiRustCallStatusErrorHandler {
  @override
  Exception lift(RustBuffer errorBuf) {
    return FfiConverterQrCodeLoginException.lift(errorBuf);
  }
}

final QrCodeLoginExceptionErrorHandler qrCodeLoginExceptionErrorHandler =
    QrCodeLoginExceptionErrorHandler();

enum QrCodeLoginSupport { unsupported, scanOnly, scanAndGenerate }

class FfiConverterQrCodeLoginSupport {
  static LiftRetVal<QrCodeLoginSupport> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(QrCodeLoginSupport.unsupported, 4);
      case 2:
        return LiftRetVal(QrCodeLoginSupport.scanOnly, 4);
      case 3:
        return LiftRetVal(QrCodeLoginSupport.scanAndGenerate, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static QrCodeLoginSupport lift(RustBuffer buffer) {
    return FfiConverterQrCodeLoginSupport.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(QrCodeLoginSupport input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(QrCodeLoginSupport _value) {
    return 4;
  }

  static int write(QrCodeLoginSupport value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum BackupDownloadStrategy { oneShot, afterDecryptionFailure, manual }

class FfiConverterBackupDownloadStrategy {
  static LiftRetVal<BackupDownloadStrategy> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(BackupDownloadStrategy.oneShot, 4);
      case 2:
        return LiftRetVal(BackupDownloadStrategy.afterDecryptionFailure, 4);
      case 3:
        return LiftRetVal(BackupDownloadStrategy.manual, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static BackupDownloadStrategy lift(RustBuffer buffer) {
    return FfiConverterBackupDownloadStrategy.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(BackupDownloadStrategy input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(BackupDownloadStrategy _value) {
    return 4;
  }

  static int write(BackupDownloadStrategy value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum RoomKeyImportException implements Exception {
  serdeJson,
  storeClosed,
  io,
  cryptoStore,
  export_,
}

class FfiConverterRoomKeyImportException {
  static LiftRetVal<RoomKeyImportException> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(RoomKeyImportException.serdeJson, 4);
      case 2:
        return LiftRetVal(RoomKeyImportException.storeClosed, 4);
      case 3:
        return LiftRetVal(RoomKeyImportException.io, 4);
      case 4:
        return LiftRetVal(RoomKeyImportException.cryptoStore, 4);
      case 5:
        return LiftRetVal(RoomKeyImportException.export_, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RoomKeyImportException lift(RustBuffer buffer) {
    return FfiConverterRoomKeyImportException.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(RoomKeyImportException input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(RoomKeyImportException _value) {
    return 4;
  }

  static int write(RoomKeyImportException value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

class RoomKeyImportExceptionErrorHandler
    extends UniffiRustCallStatusErrorHandler {
  @override
  Exception lift(RustBuffer errorBuf) {
    return FfiConverterRoomKeyImportException.lift(errorBuf);
  }
}

final RoomKeyImportExceptionErrorHandler roomKeyImportExceptionErrorHandler =
    RoomKeyImportExceptionErrorHandler();

abstract class PaginationStatus {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterPaginationStatus {
  static PaginationStatus lift(RustBuffer buffer) {
    return FfiConverterPaginationStatus.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<PaginationStatus> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = IdlePaginationStatus.read(subview);
        return LiftRetVal<PaginationStatus>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = PaginatingPaginationStatus.read(subview);
        return LiftRetVal<PaginationStatus>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RustBuffer lower(PaginationStatus value) {
    return value.lower();
  }

  static int allocationSize(PaginationStatus value) {
    return value.allocationSize();
  }

  static int write(PaginationStatus value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class IdlePaginationStatus extends PaginationStatus {
  final bool hitTimelineStart;
  IdlePaginationStatus(bool this.hitTimelineStart);
  IdlePaginationStatus._(bool this.hitTimelineStart);
  static LiftRetVal<IdlePaginationStatus> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final hitTimelineStart_lifted = FfiConverterBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final hitTimelineStart = hitTimelineStart_lifted.value;
    new_offset += hitTimelineStart_lifted.bytesRead;
    return LiftRetVal(IdlePaginationStatus._(hitTimelineStart), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterBool.allocationSize(hitTimelineStart) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 1);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterBool.write(
      hitTimelineStart,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

class PaginatingPaginationStatus extends PaginationStatus {
  PaginatingPaginationStatus();
  PaginatingPaginationStatus._();
  static LiftRetVal<PaginatingPaginationStatus> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PaginatingPaginationStatus._(), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 2);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

enum SearchBackfillStrategy { foreground, background }

class FfiConverterSearchBackfillStrategy {
  static LiftRetVal<SearchBackfillStrategy> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(SearchBackfillStrategy.foreground, 4);
      case 2:
        return LiftRetVal(SearchBackfillStrategy.background, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static SearchBackfillStrategy lift(RustBuffer buffer) {
    return FfiConverterSearchBackfillStrategy.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(SearchBackfillStrategy input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(SearchBackfillStrategy _value) {
    return 4;
  }

  static int write(SearchBackfillStrategy value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum PaginatorState { initial, fetchingTargetEvent, idle, paginating }

class FfiConverterPaginatorState {
  static LiftRetVal<PaginatorState> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(PaginatorState.initial, 4);
      case 2:
        return LiftRetVal(PaginatorState.fetchingTargetEvent, 4);
      case 3:
        return LiftRetVal(PaginatorState.idle, 4);
      case 4:
        return LiftRetVal(PaginatorState.paginating, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static PaginatorState lift(RustBuffer buffer) {
    return FfiConverterPaginatorState.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(PaginatorState input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(PaginatorState _value) {
    return 4;
  }

  static int write(PaginatorState value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum RoomMemberRole { creator, administrator, moderator, user }

class FfiConverterRoomMemberRole {
  static LiftRetVal<RoomMemberRole> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(RoomMemberRole.creator, 4);
      case 2:
        return LiftRetVal(RoomMemberRole.administrator, 4);
      case 3:
        return LiftRetVal(RoomMemberRole.moderator, 4);
      case 4:
        return LiftRetVal(RoomMemberRole.user, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RoomMemberRole lift(RustBuffer buffer) {
    return FfiConverterRoomMemberRole.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(RoomMemberRole input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(RoomMemberRole _value) {
    return 4;
  }

  static int write(RoomMemberRole value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

abstract class EncryptionSystem {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterEncryptionSystem {
  static EncryptionSystem lift(RustBuffer buffer) {
    return FfiConverterEncryptionSystem.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<EncryptionSystem> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = UnencryptedEncryptionSystem.read(subview);
        return LiftRetVal<EncryptionSystem>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = PerParticipantKeysEncryptionSystem.read(subview);
        return LiftRetVal<EncryptionSystem>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = SharedSecretEncryptionSystem.read(subview);
        return LiftRetVal<EncryptionSystem>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RustBuffer lower(EncryptionSystem value) {
    return value.lower();
  }

  static int allocationSize(EncryptionSystem value) {
    return value.allocationSize();
  }

  static int write(EncryptionSystem value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class UnencryptedEncryptionSystem extends EncryptionSystem {
  UnencryptedEncryptionSystem();
  UnencryptedEncryptionSystem._();
  static LiftRetVal<UnencryptedEncryptionSystem> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(UnencryptedEncryptionSystem._(), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 1);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PerParticipantKeysEncryptionSystem extends EncryptionSystem {
  PerParticipantKeysEncryptionSystem();
  PerParticipantKeysEncryptionSystem._();
  static LiftRetVal<PerParticipantKeysEncryptionSystem> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PerParticipantKeysEncryptionSystem._(), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 2);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SharedSecretEncryptionSystem extends EncryptionSystem {
  final String secret;
  SharedSecretEncryptionSystem(String this.secret);
  SharedSecretEncryptionSystem._(String this.secret);
  static LiftRetVal<SharedSecretEncryptionSystem> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final secret_lifted = FfiConverterString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final secret = secret_lifted.value;
    new_offset += secret_lifted.bytesRead;
    return LiftRetVal(SharedSecretEncryptionSystem._(secret), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterString.allocationSize(secret) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterString.write(
      secret,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

enum HeaderStyle { standard, appBar, none }

class FfiConverterHeaderStyle {
  static LiftRetVal<HeaderStyle> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(HeaderStyle.standard, 4);
      case 2:
        return LiftRetVal(HeaderStyle.appBar, 4);
      case 3:
        return LiftRetVal(HeaderStyle.none, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static HeaderStyle lift(RustBuffer buffer) {
    return FfiConverterHeaderStyle.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(HeaderStyle input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(HeaderStyle _value) {
    return 4;
  }

  static int write(HeaderStyle value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum Intent {
  startCall,
  joinExisting,
  joinExistingDm,
  startCallDm,
  startCallDmVoice,
  joinExistingDmVoice,
}

class FfiConverterIntent {
  static LiftRetVal<Intent> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(Intent.startCall, 4);
      case 2:
        return LiftRetVal(Intent.joinExisting, 4);
      case 3:
        return LiftRetVal(Intent.joinExistingDm, 4);
      case 4:
        return LiftRetVal(Intent.startCallDm, 4);
      case 5:
        return LiftRetVal(Intent.startCallDmVoice, 4);
      case 6:
        return LiftRetVal(Intent.joinExistingDmVoice, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static Intent lift(RustBuffer buffer) {
    return FfiConverterIntent.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(Intent input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(Intent _value) {
    return 4;
  }

  static int write(Intent value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum NotificationType { notification, ring }

class FfiConverterNotificationType {
  static LiftRetVal<NotificationType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(NotificationType.notification, 4);
      case 2:
        return LiftRetVal(NotificationType.ring, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static NotificationType lift(RustBuffer buffer) {
    return FfiConverterNotificationType.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(NotificationType input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(NotificationType _value) {
    return 4;
  }

  static int write(NotificationType value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

abstract class OAuthAuthorizationDataInterface {
  String loginUrl();
}

final _OAuthAuthorizationDataFinalizer = Finalizer<Pointer<Void>>((ptr) {
  rustCall(
    (status) => uniffi_matrix_sdk_fn_free_oauthauthorizationdata(ptr, status),
  );
});

class OAuthAuthorizationData implements OAuthAuthorizationDataInterface {
  late final Pointer<Void> _ptr;
  bool _uniffiDisposed = false;
  OAuthAuthorizationData._(this._ptr) {
    _OAuthAuthorizationDataFinalizer.attach(this, _ptr, detach: this);
  }
  factory OAuthAuthorizationData.lift(Pointer<Void> ptr) {
    return OAuthAuthorizationData._(ptr);
  }
  Pointer<Void> uniffiClonePointer() {
    if (_uniffiDisposed) {
      throw StateError("Cannot use a disposed OAuthAuthorizationData");
    }
    return rustCall(
      (status) =>
          uniffi_matrix_sdk_fn_clone_oauthauthorizationdata(_ptr, status),
    );
  }

  void dispose() {
    if (_uniffiDisposed) {
      return;
    }
    final status = calloc<RustCallStatus>();
    _uniffiDisposed = true;
    _OAuthAuthorizationDataFinalizer.detach(this);
    try {
      uniffi_matrix_sdk_fn_free_oauthauthorizationdata(_ptr, status);
      checkCallStatus(NullRustCallStatusErrorHandler(), status);
    } finally {
      calloc.free(status);
    }
  }

  String loginUrl() {
    return rustCallWithLifter(
      (status) => uniffi_matrix_sdk_fn_method_oauthauthorizationdata_login_url(
        uniffiClonePointer(),
        status,
      ),
      FfiConverterString.lift,
      null,
    );
  }
}

class FfiConverterOAuthAuthorizationData {
  static OAuthAuthorizationData lift(Pointer<Void> ptr) {
    return OAuthAuthorizationData.lift(ptr);
  }

  static Pointer<Void> lower(OAuthAuthorizationData value) {
    return value.uniffiClonePointer();
  }

  static int allocationSize(OAuthAuthorizationData value) {
    return 8;
  }

  static LiftRetVal<OAuthAuthorizationData> read(Uint8List buf) {
    final handle = buf.buffer.asByteData(buf.offsetInBytes).getInt64(0);
    final pointer = Pointer<Void>.fromAddress(handle);
    return LiftRetVal(OAuthAuthorizationData.lift(pointer), 8);
  }

  static int write(OAuthAuthorizationData value, Uint8List buf) {
    final handle = lower(value);
    buf.buffer.asByteData(buf.offsetInBytes).setInt64(0, handle.address);
    return 8;
  }
}

class FfiConverterBool {
  static bool lift(int value) {
    return value == 1;
  }

  static int lower(bool value) {
    return value ? 1 : 0;
  }

  static LiftRetVal<bool> read(Uint8List buf) {
    return LiftRetVal(FfiConverterBool.lift(buf.first), 1);
  }

  static RustBuffer lowerIntoRustBuffer(bool value) {
    return toRustBuffer(Uint8List.fromList([FfiConverterBool.lower(value)]));
  }

  static int allocationSize([bool value = false]) {
    return 1;
  }

  static int write(bool value, Uint8List buf) {
    buf.setAll(0, [value ? 1 : 0]);
    return allocationSize();
  }
}

class FfiConverterDouble64 {
  static double lift(double value) => value;
  static LiftRetVal<double> read(Uint8List buf) {
    return LiftRetVal(
      buf.buffer.asByteData(buf.offsetInBytes).getFloat64(0),
      8,
    );
  }

  static double lower(double value) => value;
  static int allocationSize([double value = 0]) {
    return 8;
  }

  static int write(double value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setFloat64(0, value);
    return FfiConverterDouble64.allocationSize();
  }
}

class FfiConverterInt64 {
  static int lift(int value) => value;
  static LiftRetVal<int> read(Uint8List buf) {
    return LiftRetVal(buf.buffer.asByteData(buf.offsetInBytes).getInt64(0), 8);
  }

  static int lower(int value) {
    if (value < -9223372036854775808 || value > 9223372036854775807) {
      throw ArgumentError("Value out of range for i64: " + value.toString());
    }
    return value;
  }

  static int allocationSize([int value = 0]) {
    return 8;
  }

  static int write(int value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt64(0, lower(value));
    return 8;
  }
}

class FfiConverterOptionalBool {
  static bool? lift(RustBuffer buf) {
    return FfiConverterOptionalBool.read(buf.asUint8List()).value;
  }

  static LiftRetVal<bool?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterBool.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<bool?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([bool? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterBool.allocationSize(value) + 1;
  }

  static RustBuffer lower(bool? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalBool.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalBool.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(bool? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterBool.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterOptionalDouble64 {
  static double? lift(RustBuffer buf) {
    return FfiConverterOptionalDouble64.read(buf.asUint8List()).value;
  }

  static LiftRetVal<double?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterDouble64.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<double?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([double? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterDouble64.allocationSize(value) + 1;
  }

  static RustBuffer lower(double? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalDouble64.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalDouble64.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(double? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterDouble64.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterOptionalHeaderStyle {
  static HeaderStyle? lift(RustBuffer buf) {
    return FfiConverterOptionalHeaderStyle.read(buf.asUint8List()).value;
  }

  static LiftRetVal<HeaderStyle?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterHeaderStyle.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<HeaderStyle?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([HeaderStyle? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterHeaderStyle.allocationSize(value) + 1;
  }

  static RustBuffer lower(HeaderStyle? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalHeaderStyle.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalHeaderStyle.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(HeaderStyle? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterHeaderStyle.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterOptionalInt64 {
  static int? lift(RustBuffer buf) {
    return FfiConverterOptionalInt64.read(buf.asUint8List()).value;
  }

  static LiftRetVal<int?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterInt64.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<int?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([int? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterInt64.allocationSize(value) + 1;
  }

  static RustBuffer lower(int? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalInt64.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalInt64.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(int? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterInt64.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterOptionalIntent {
  static Intent? lift(RustBuffer buf) {
    return FfiConverterOptionalIntent.read(buf.asUint8List()).value;
  }

  static LiftRetVal<Intent?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterIntent.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<Intent?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([Intent? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterIntent.allocationSize(value) + 1;
  }

  static RustBuffer lower(Intent? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalIntent.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalIntent.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(Intent? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterIntent.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterOptionalNotificationType {
  static NotificationType? lift(RustBuffer buf) {
    return FfiConverterOptionalNotificationType.read(buf.asUint8List()).value;
  }

  static LiftRetVal<NotificationType?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterNotificationType.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<NotificationType?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([NotificationType? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterNotificationType.allocationSize(value) + 1;
  }

  static RustBuffer lower(NotificationType? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalNotificationType.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalNotificationType.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(NotificationType? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterNotificationType.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterOptionalString {
  static String? lift(RustBuffer buf) {
    return FfiConverterOptionalString.read(buf.asUint8List()).value;
  }

  static LiftRetVal<String?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterString.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<String?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([String? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterString.allocationSize(value) + 1;
  }

  static RustBuffer lower(String? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalString.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalString.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(String? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterString.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

const _uniffiAssetId = "package:keepr_matrix/uniffi:matrix_sdk_ffi";
@Native<Pointer<Void> Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external Pointer<Void> uniffi_matrix_sdk_fn_clone_oauthauthorizationdata(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void uniffi_matrix_sdk_fn_free_oauthauthorizationdata(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_matrix_sdk_fn_method_oauthauthorizationdata_login_url(
  Pointer<Void> ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_u8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_u8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_u8(Pointer<Void> handle);

@Native<Uint8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_u8(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_i8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_i8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_i8(Pointer<Void> handle);

@Native<Int8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_i8(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_u16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_u16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_u16(Pointer<Void> handle);

@Native<Uint16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_u16(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_i16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_i16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_i16(Pointer<Void> handle);

@Native<Int16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_i16(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_u32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_u32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_u32(Pointer<Void> handle);

@Native<Uint32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_u32(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_i32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_i32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_i32(Pointer<Void> handle);

@Native<Int32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_i32(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_u64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_u64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_u64(Pointer<Void> handle);

@Native<Uint64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_u64(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_i64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_i64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_i64(Pointer<Void> handle);

@Native<Int64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_rust_future_complete_i64(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_f32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_f32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_f32(Pointer<Void> handle);

@Native<Float Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_rust_future_complete_f32(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_f64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_f64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_f64(Pointer<Void> handle);

@Native<Double Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_rust_future_complete_f64(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_rust_buffer(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_rust_buffer(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_rust_buffer(Pointer<Void> handle);

@Native<RustBuffer Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer ffi_matrix_sdk_rust_future_complete_rust_buffer(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_poll_void(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_cancel_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_rust_future_free_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void ffi_matrix_sdk_rust_future_complete_void(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int
uniffi_matrix_sdk_checksum_method_oauthauthorizationdata_login_url();

@Native<Uint32 Function()>(assetId: _uniffiAssetId)
external int ffi_matrix_sdk_uniffi_contract_version();

void _checkApiVersion() {
  final bindingsVersion = 30;
  final scaffoldingVersion = ffi_matrix_sdk_uniffi_contract_version();
  if (bindingsVersion != scaffoldingVersion) {
    throw UniffiInternalError.panicked(
      "UniFFI contract version mismatch: bindings version \$bindingsVersion, scaffolding version \$scaffoldingVersion",
    );
  }
}

void _checkApiChecksums() {
  if (uniffi_matrix_sdk_checksum_method_oauthauthorizationdata_login_url() !=
      7277) {
    throw UniffiInternalError.panicked("UniFFI API checksum mismatch");
  }
}

void ensureInitialized() {
  _checkApiVersion();
  _checkApiChecksums();
}

@Deprecated("Use ensureInitialized instead")
void initialize() {
  ensureInitialized();
}
