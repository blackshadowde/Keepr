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

abstract class EphemeralRoomEventType {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterEphemeralRoomEventType {
  static EphemeralRoomEventType lift(RustBuffer buffer) {
    return FfiConverterEphemeralRoomEventType.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<EphemeralRoomEventType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = ReceiptEphemeralRoomEventType.read(subview);
        return LiftRetVal<EphemeralRoomEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = TypingEphemeralRoomEventType.read(subview);
        return LiftRetVal<EphemeralRoomEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = CustomEphemeralRoomEventType.read(subview);
        return LiftRetVal<EphemeralRoomEventType>(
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

  static RustBuffer lower(EphemeralRoomEventType value) {
    return value.lower();
  }

  static int allocationSize(EphemeralRoomEventType value) {
    return value.allocationSize();
  }

  static int write(EphemeralRoomEventType value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class ReceiptEphemeralRoomEventType extends EphemeralRoomEventType {
  ReceiptEphemeralRoomEventType();
  ReceiptEphemeralRoomEventType._();
  static LiftRetVal<ReceiptEphemeralRoomEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ReceiptEphemeralRoomEventType._(), new_offset);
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

class TypingEphemeralRoomEventType extends EphemeralRoomEventType {
  TypingEphemeralRoomEventType();
  TypingEphemeralRoomEventType._();
  static LiftRetVal<TypingEphemeralRoomEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(TypingEphemeralRoomEventType._(), new_offset);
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

class CustomEphemeralRoomEventType extends EphemeralRoomEventType {
  final PrivOwnedStr v0;
  CustomEphemeralRoomEventType(PrivOwnedStr this.v0);
  CustomEphemeralRoomEventType._(PrivOwnedStr this.v0);
  static LiftRetVal<CustomEphemeralRoomEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterPrivOwnedStr.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(CustomEphemeralRoomEventType._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterPrivOwnedStr.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterPrivOwnedStr.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

abstract class GlobalAccountDataEventType {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterGlobalAccountDataEventType {
  static GlobalAccountDataEventType lift(RustBuffer buffer) {
    return FfiConverterGlobalAccountDataEventType.read(buffer.asUint8List())
        .value;
  }

  static LiftRetVal<GlobalAccountDataEventType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = DirectGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = IdentityServerGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = InvitePermissionConfigGlobalAccountDataEventType.read(
          subview,
        );
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 4:
        final lifted = IgnoredUserListGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 5:
        final lifted = ImagePackRoomsGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 6:
        final lifted = PushRulesGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 7:
        final lifted = SecretStorageDefaultKeyGlobalAccountDataEventType.read(
          subview,
        );
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 8:
        final lifted = SecretStorageKeyGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 9:
        final lifted = MediaPreviewConfigGlobalAccountDataEventType.read(
          subview,
        );
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 10:
        final lifted =
            UnstableMediaPreviewConfigGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 11:
        final lifted = RecentEmojiGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 12:
        final lifted = KeyBackupGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 13:
        final lifted = CustomGlobalAccountDataEventType.read(subview);
        return LiftRetVal<GlobalAccountDataEventType>(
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

  static RustBuffer lower(GlobalAccountDataEventType value) {
    return value.lower();
  }

  static int allocationSize(GlobalAccountDataEventType value) {
    return value.allocationSize();
  }

  static int write(GlobalAccountDataEventType value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class DirectGlobalAccountDataEventType extends GlobalAccountDataEventType {
  DirectGlobalAccountDataEventType();
  DirectGlobalAccountDataEventType._();
  static LiftRetVal<DirectGlobalAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(DirectGlobalAccountDataEventType._(), new_offset);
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

class IdentityServerGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  IdentityServerGlobalAccountDataEventType();
  IdentityServerGlobalAccountDataEventType._();
  static LiftRetVal<IdentityServerGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(IdentityServerGlobalAccountDataEventType._(), new_offset);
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

class InvitePermissionConfigGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  InvitePermissionConfigGlobalAccountDataEventType();
  InvitePermissionConfigGlobalAccountDataEventType._();
  static LiftRetVal<InvitePermissionConfigGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      InvitePermissionConfigGlobalAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class IgnoredUserListGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  IgnoredUserListGlobalAccountDataEventType();
  IgnoredUserListGlobalAccountDataEventType._();
  static LiftRetVal<IgnoredUserListGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      IgnoredUserListGlobalAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 4);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class ImagePackRoomsGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  ImagePackRoomsGlobalAccountDataEventType();
  ImagePackRoomsGlobalAccountDataEventType._();
  static LiftRetVal<ImagePackRoomsGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ImagePackRoomsGlobalAccountDataEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 5);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PushRulesGlobalAccountDataEventType extends GlobalAccountDataEventType {
  PushRulesGlobalAccountDataEventType();
  PushRulesGlobalAccountDataEventType._();
  static LiftRetVal<PushRulesGlobalAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PushRulesGlobalAccountDataEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 6);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SecretStorageDefaultKeyGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  SecretStorageDefaultKeyGlobalAccountDataEventType();
  SecretStorageDefaultKeyGlobalAccountDataEventType._();
  static LiftRetVal<SecretStorageDefaultKeyGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      SecretStorageDefaultKeyGlobalAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 7);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SecretStorageKeyGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  final String v0;
  SecretStorageKeyGlobalAccountDataEventType(String this.v0);
  SecretStorageKeyGlobalAccountDataEventType._(String this.v0);
  static LiftRetVal<SecretStorageKeyGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterString.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(
      SecretStorageKeyGlobalAccountDataEventType._(v0),
      new_offset,
    );
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterString.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 8);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterString.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

class MediaPreviewConfigGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  MediaPreviewConfigGlobalAccountDataEventType();
  MediaPreviewConfigGlobalAccountDataEventType._();
  static LiftRetVal<MediaPreviewConfigGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      MediaPreviewConfigGlobalAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 9);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstableMediaPreviewConfigGlobalAccountDataEventType
    extends GlobalAccountDataEventType {
  UnstableMediaPreviewConfigGlobalAccountDataEventType();
  UnstableMediaPreviewConfigGlobalAccountDataEventType._();
  static LiftRetVal<UnstableMediaPreviewConfigGlobalAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      UnstableMediaPreviewConfigGlobalAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 10);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RecentEmojiGlobalAccountDataEventType extends GlobalAccountDataEventType {
  RecentEmojiGlobalAccountDataEventType();
  RecentEmojiGlobalAccountDataEventType._();
  static LiftRetVal<RecentEmojiGlobalAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RecentEmojiGlobalAccountDataEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 11);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyBackupGlobalAccountDataEventType extends GlobalAccountDataEventType {
  KeyBackupGlobalAccountDataEventType();
  KeyBackupGlobalAccountDataEventType._();
  static LiftRetVal<KeyBackupGlobalAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyBackupGlobalAccountDataEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 12);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CustomGlobalAccountDataEventType extends GlobalAccountDataEventType {
  final PrivOwnedStr v0;
  CustomGlobalAccountDataEventType(PrivOwnedStr this.v0);
  CustomGlobalAccountDataEventType._(PrivOwnedStr this.v0);
  static LiftRetVal<CustomGlobalAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterPrivOwnedStr.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(CustomGlobalAccountDataEventType._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterPrivOwnedStr.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 13);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterPrivOwnedStr.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

abstract class MessageLikeEventType {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterMessageLikeEventType {
  static MessageLikeEventType lift(RustBuffer buffer) {
    return FfiConverterMessageLikeEventType.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<MessageLikeEventType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = AudioMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = CallAnswerMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = CallInviteMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 4:
        final lifted = CallHangupMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 5:
        final lifted = CallCandidatesMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 6:
        final lifted = CallNegotiateMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 7:
        final lifted = CallRejectMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 8:
        final lifted = CallSdpStreamMetadataChangedMessageLikeEventType.read(
          subview,
        );
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 9:
        final lifted = CallSelectAnswerMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 10:
        final lifted = EmoteMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 11:
        final lifted = EncryptedMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 12:
        final lifted = FileMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 13:
        final lifted = ImageMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 14:
        final lifted = KeyVerificationReadyMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 15:
        final lifted = KeyVerificationStartMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 16:
        final lifted = KeyVerificationCancelMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 17:
        final lifted = KeyVerificationAcceptMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 18:
        final lifted = KeyVerificationKeyMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 19:
        final lifted = KeyVerificationMacMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 20:
        final lifted = KeyVerificationDoneMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 21:
        final lifted = LocationMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 22:
        final lifted = MessageMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 23:
        final lifted = PollStartMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 24:
        final lifted = UnstablePollStartMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 25:
        final lifted = PollResponseMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 26:
        final lifted = UnstablePollResponseMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 27:
        final lifted = PollEndMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 28:
        final lifted = UnstablePollEndMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 29:
        final lifted = BeaconMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 30:
        final lifted = ReactionMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 31:
        final lifted = RoomEncryptedMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 32:
        final lifted = RoomMessageMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 33:
        final lifted = RoomRedactionMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 34:
        final lifted = StickerMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 35:
        final lifted = VideoMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 36:
        final lifted = VoiceMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 37:
        final lifted = CallNotifyMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 38:
        final lifted = RtcNotificationMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 39:
        final lifted = RtcDeclineMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 40:
        final lifted = CustomMessageLikeEventType.read(subview);
        return LiftRetVal<MessageLikeEventType>(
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

  static RustBuffer lower(MessageLikeEventType value) {
    return value.lower();
  }

  static int allocationSize(MessageLikeEventType value) {
    return value.allocationSize();
  }

  static int write(MessageLikeEventType value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class AudioMessageLikeEventType extends MessageLikeEventType {
  AudioMessageLikeEventType();
  AudioMessageLikeEventType._();
  static LiftRetVal<AudioMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(AudioMessageLikeEventType._(), new_offset);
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

class CallAnswerMessageLikeEventType extends MessageLikeEventType {
  CallAnswerMessageLikeEventType();
  CallAnswerMessageLikeEventType._();
  static LiftRetVal<CallAnswerMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallAnswerMessageLikeEventType._(), new_offset);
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

class CallInviteMessageLikeEventType extends MessageLikeEventType {
  CallInviteMessageLikeEventType();
  CallInviteMessageLikeEventType._();
  static LiftRetVal<CallInviteMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallInviteMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallHangupMessageLikeEventType extends MessageLikeEventType {
  CallHangupMessageLikeEventType();
  CallHangupMessageLikeEventType._();
  static LiftRetVal<CallHangupMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallHangupMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 4);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallCandidatesMessageLikeEventType extends MessageLikeEventType {
  CallCandidatesMessageLikeEventType();
  CallCandidatesMessageLikeEventType._();
  static LiftRetVal<CallCandidatesMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallCandidatesMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 5);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallNegotiateMessageLikeEventType extends MessageLikeEventType {
  CallNegotiateMessageLikeEventType();
  CallNegotiateMessageLikeEventType._();
  static LiftRetVal<CallNegotiateMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallNegotiateMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 6);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallRejectMessageLikeEventType extends MessageLikeEventType {
  CallRejectMessageLikeEventType();
  CallRejectMessageLikeEventType._();
  static LiftRetVal<CallRejectMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallRejectMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 7);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallSdpStreamMetadataChangedMessageLikeEventType
    extends MessageLikeEventType {
  CallSdpStreamMetadataChangedMessageLikeEventType();
  CallSdpStreamMetadataChangedMessageLikeEventType._();
  static LiftRetVal<CallSdpStreamMetadataChangedMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      CallSdpStreamMetadataChangedMessageLikeEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 8);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallSelectAnswerMessageLikeEventType extends MessageLikeEventType {
  CallSelectAnswerMessageLikeEventType();
  CallSelectAnswerMessageLikeEventType._();
  static LiftRetVal<CallSelectAnswerMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallSelectAnswerMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 9);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class EmoteMessageLikeEventType extends MessageLikeEventType {
  EmoteMessageLikeEventType();
  EmoteMessageLikeEventType._();
  static LiftRetVal<EmoteMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(EmoteMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 10);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class EncryptedMessageLikeEventType extends MessageLikeEventType {
  EncryptedMessageLikeEventType();
  EncryptedMessageLikeEventType._();
  static LiftRetVal<EncryptedMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(EncryptedMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 11);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class FileMessageLikeEventType extends MessageLikeEventType {
  FileMessageLikeEventType();
  FileMessageLikeEventType._();
  static LiftRetVal<FileMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(FileMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 12);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class ImageMessageLikeEventType extends MessageLikeEventType {
  ImageMessageLikeEventType();
  ImageMessageLikeEventType._();
  static LiftRetVal<ImageMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ImageMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 13);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationReadyMessageLikeEventType extends MessageLikeEventType {
  KeyVerificationReadyMessageLikeEventType();
  KeyVerificationReadyMessageLikeEventType._();
  static LiftRetVal<KeyVerificationReadyMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationReadyMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 14);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationStartMessageLikeEventType extends MessageLikeEventType {
  KeyVerificationStartMessageLikeEventType();
  KeyVerificationStartMessageLikeEventType._();
  static LiftRetVal<KeyVerificationStartMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationStartMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 15);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationCancelMessageLikeEventType extends MessageLikeEventType {
  KeyVerificationCancelMessageLikeEventType();
  KeyVerificationCancelMessageLikeEventType._();
  static LiftRetVal<KeyVerificationCancelMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      KeyVerificationCancelMessageLikeEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 16);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationAcceptMessageLikeEventType extends MessageLikeEventType {
  KeyVerificationAcceptMessageLikeEventType();
  KeyVerificationAcceptMessageLikeEventType._();
  static LiftRetVal<KeyVerificationAcceptMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      KeyVerificationAcceptMessageLikeEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 17);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationKeyMessageLikeEventType extends MessageLikeEventType {
  KeyVerificationKeyMessageLikeEventType();
  KeyVerificationKeyMessageLikeEventType._();
  static LiftRetVal<KeyVerificationKeyMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationKeyMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 18);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationMacMessageLikeEventType extends MessageLikeEventType {
  KeyVerificationMacMessageLikeEventType();
  KeyVerificationMacMessageLikeEventType._();
  static LiftRetVal<KeyVerificationMacMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationMacMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 19);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationDoneMessageLikeEventType extends MessageLikeEventType {
  KeyVerificationDoneMessageLikeEventType();
  KeyVerificationDoneMessageLikeEventType._();
  static LiftRetVal<KeyVerificationDoneMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationDoneMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 20);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class LocationMessageLikeEventType extends MessageLikeEventType {
  LocationMessageLikeEventType();
  LocationMessageLikeEventType._();
  static LiftRetVal<LocationMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(LocationMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 21);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class MessageMessageLikeEventType extends MessageLikeEventType {
  MessageMessageLikeEventType();
  MessageMessageLikeEventType._();
  static LiftRetVal<MessageMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(MessageMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 22);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PollStartMessageLikeEventType extends MessageLikeEventType {
  PollStartMessageLikeEventType();
  PollStartMessageLikeEventType._();
  static LiftRetVal<PollStartMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PollStartMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 23);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstablePollStartMessageLikeEventType extends MessageLikeEventType {
  UnstablePollStartMessageLikeEventType();
  UnstablePollStartMessageLikeEventType._();
  static LiftRetVal<UnstablePollStartMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(UnstablePollStartMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 24);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PollResponseMessageLikeEventType extends MessageLikeEventType {
  PollResponseMessageLikeEventType();
  PollResponseMessageLikeEventType._();
  static LiftRetVal<PollResponseMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PollResponseMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 25);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstablePollResponseMessageLikeEventType extends MessageLikeEventType {
  UnstablePollResponseMessageLikeEventType();
  UnstablePollResponseMessageLikeEventType._();
  static LiftRetVal<UnstablePollResponseMessageLikeEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(UnstablePollResponseMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 26);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PollEndMessageLikeEventType extends MessageLikeEventType {
  PollEndMessageLikeEventType();
  PollEndMessageLikeEventType._();
  static LiftRetVal<PollEndMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PollEndMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 27);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstablePollEndMessageLikeEventType extends MessageLikeEventType {
  UnstablePollEndMessageLikeEventType();
  UnstablePollEndMessageLikeEventType._();
  static LiftRetVal<UnstablePollEndMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(UnstablePollEndMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 28);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class BeaconMessageLikeEventType extends MessageLikeEventType {
  BeaconMessageLikeEventType();
  BeaconMessageLikeEventType._();
  static LiftRetVal<BeaconMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(BeaconMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 29);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class ReactionMessageLikeEventType extends MessageLikeEventType {
  ReactionMessageLikeEventType();
  ReactionMessageLikeEventType._();
  static LiftRetVal<ReactionMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ReactionMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 30);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomEncryptedMessageLikeEventType extends MessageLikeEventType {
  RoomEncryptedMessageLikeEventType();
  RoomEncryptedMessageLikeEventType._();
  static LiftRetVal<RoomEncryptedMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomEncryptedMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 31);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomMessageMessageLikeEventType extends MessageLikeEventType {
  RoomMessageMessageLikeEventType();
  RoomMessageMessageLikeEventType._();
  static LiftRetVal<RoomMessageMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomMessageMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 32);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomRedactionMessageLikeEventType extends MessageLikeEventType {
  RoomRedactionMessageLikeEventType();
  RoomRedactionMessageLikeEventType._();
  static LiftRetVal<RoomRedactionMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomRedactionMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 33);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class StickerMessageLikeEventType extends MessageLikeEventType {
  StickerMessageLikeEventType();
  StickerMessageLikeEventType._();
  static LiftRetVal<StickerMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(StickerMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 34);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class VideoMessageLikeEventType extends MessageLikeEventType {
  VideoMessageLikeEventType();
  VideoMessageLikeEventType._();
  static LiftRetVal<VideoMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(VideoMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 35);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class VoiceMessageLikeEventType extends MessageLikeEventType {
  VoiceMessageLikeEventType();
  VoiceMessageLikeEventType._();
  static LiftRetVal<VoiceMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(VoiceMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 36);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallNotifyMessageLikeEventType extends MessageLikeEventType {
  CallNotifyMessageLikeEventType();
  CallNotifyMessageLikeEventType._();
  static LiftRetVal<CallNotifyMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallNotifyMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 37);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RtcNotificationMessageLikeEventType extends MessageLikeEventType {
  RtcNotificationMessageLikeEventType();
  RtcNotificationMessageLikeEventType._();
  static LiftRetVal<RtcNotificationMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RtcNotificationMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 38);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RtcDeclineMessageLikeEventType extends MessageLikeEventType {
  RtcDeclineMessageLikeEventType();
  RtcDeclineMessageLikeEventType._();
  static LiftRetVal<RtcDeclineMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RtcDeclineMessageLikeEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 39);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CustomMessageLikeEventType extends MessageLikeEventType {
  final PrivOwnedStr v0;
  CustomMessageLikeEventType(PrivOwnedStr this.v0);
  CustomMessageLikeEventType._(PrivOwnedStr this.v0);
  static LiftRetVal<CustomMessageLikeEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterPrivOwnedStr.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(CustomMessageLikeEventType._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterPrivOwnedStr.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 40);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterPrivOwnedStr.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

abstract class RoomAccountDataEventType {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterRoomAccountDataEventType {
  static RoomAccountDataEventType lift(RustBuffer buffer) {
    return FfiConverterRoomAccountDataEventType.read(buffer.asUint8List())
        .value;
  }

  static LiftRetVal<RoomAccountDataEventType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = FullyReadRoomAccountDataEventType.read(subview);
        return LiftRetVal<RoomAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = TagRoomAccountDataEventType.read(subview);
        return LiftRetVal<RoomAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = MarkedUnreadRoomAccountDataEventType.read(subview);
        return LiftRetVal<RoomAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 4:
        final lifted = UnstableMarkedUnreadRoomAccountDataEventType.read(
          subview,
        );
        return LiftRetVal<RoomAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 5:
        final lifted = MediaPreviewConfigRoomAccountDataEventType.read(subview);
        return LiftRetVal<RoomAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 6:
        final lifted = UnstableMediaPreviewConfigRoomAccountDataEventType.read(
          subview,
        );
        return LiftRetVal<RoomAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 7:
        final lifted = SpaceOrderRoomAccountDataEventType.read(subview);
        return LiftRetVal<RoomAccountDataEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 8:
        final lifted = CustomRoomAccountDataEventType.read(subview);
        return LiftRetVal<RoomAccountDataEventType>(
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

  static RustBuffer lower(RoomAccountDataEventType value) {
    return value.lower();
  }

  static int allocationSize(RoomAccountDataEventType value) {
    return value.allocationSize();
  }

  static int write(RoomAccountDataEventType value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class FullyReadRoomAccountDataEventType extends RoomAccountDataEventType {
  FullyReadRoomAccountDataEventType();
  FullyReadRoomAccountDataEventType._();
  static LiftRetVal<FullyReadRoomAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(FullyReadRoomAccountDataEventType._(), new_offset);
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

class TagRoomAccountDataEventType extends RoomAccountDataEventType {
  TagRoomAccountDataEventType();
  TagRoomAccountDataEventType._();
  static LiftRetVal<TagRoomAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(TagRoomAccountDataEventType._(), new_offset);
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

class MarkedUnreadRoomAccountDataEventType extends RoomAccountDataEventType {
  MarkedUnreadRoomAccountDataEventType();
  MarkedUnreadRoomAccountDataEventType._();
  static LiftRetVal<MarkedUnreadRoomAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(MarkedUnreadRoomAccountDataEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstableMarkedUnreadRoomAccountDataEventType
    extends RoomAccountDataEventType {
  UnstableMarkedUnreadRoomAccountDataEventType();
  UnstableMarkedUnreadRoomAccountDataEventType._();
  static LiftRetVal<UnstableMarkedUnreadRoomAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      UnstableMarkedUnreadRoomAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 4);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class MediaPreviewConfigRoomAccountDataEventType
    extends RoomAccountDataEventType {
  MediaPreviewConfigRoomAccountDataEventType();
  MediaPreviewConfigRoomAccountDataEventType._();
  static LiftRetVal<MediaPreviewConfigRoomAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      MediaPreviewConfigRoomAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 5);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstableMediaPreviewConfigRoomAccountDataEventType
    extends RoomAccountDataEventType {
  UnstableMediaPreviewConfigRoomAccountDataEventType();
  UnstableMediaPreviewConfigRoomAccountDataEventType._();
  static LiftRetVal<UnstableMediaPreviewConfigRoomAccountDataEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      UnstableMediaPreviewConfigRoomAccountDataEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 6);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SpaceOrderRoomAccountDataEventType extends RoomAccountDataEventType {
  SpaceOrderRoomAccountDataEventType();
  SpaceOrderRoomAccountDataEventType._();
  static LiftRetVal<SpaceOrderRoomAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SpaceOrderRoomAccountDataEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 7);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CustomRoomAccountDataEventType extends RoomAccountDataEventType {
  final PrivOwnedStr v0;
  CustomRoomAccountDataEventType(PrivOwnedStr this.v0);
  CustomRoomAccountDataEventType._(PrivOwnedStr this.v0);
  static LiftRetVal<CustomRoomAccountDataEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterPrivOwnedStr.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(CustomRoomAccountDataEventType._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterPrivOwnedStr.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 8);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterPrivOwnedStr.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

abstract class StateEventType {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterStateEventType {
  static StateEventType lift(RustBuffer buffer) {
    return FfiConverterStateEventType.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<StateEventType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = PolicyRuleRoomStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = PolicyRuleServerStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = PolicyRuleUserStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 4:
        final lifted = RoomAvatarStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 5:
        final lifted = RoomCanonicalAliasStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 6:
        final lifted = RoomCreateStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 7:
        final lifted = RoomEncryptionStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 8:
        final lifted = RoomGuestAccessStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 9:
        final lifted = RoomHistoryVisibilityStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 10:
        final lifted = RoomImagePackStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 11:
        final lifted = RoomJoinRulesStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 12:
        final lifted = RoomLanguageStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 13:
        final lifted = RoomMemberStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 14:
        final lifted = RoomNameStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 15:
        final lifted = RoomPinnedEventsStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 16:
        final lifted = RoomPolicyStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 17:
        final lifted = RoomPowerLevelsStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 18:
        final lifted = RoomRetentionStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 19:
        final lifted = RoomServerAclStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 20:
        final lifted = RoomThirdPartyInviteStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 21:
        final lifted = RoomTombstoneStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 22:
        final lifted = RoomTopicStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 23:
        final lifted = SpaceChildStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 24:
        final lifted = SpaceParentStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 25:
        final lifted = BeaconInfoStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 26:
        final lifted = CallMemberStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 27:
        final lifted = MemberHintsStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 28:
        final lifted = CustomStateEventType.read(subview);
        return LiftRetVal<StateEventType>(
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

  static RustBuffer lower(StateEventType value) {
    return value.lower();
  }

  static int allocationSize(StateEventType value) {
    return value.allocationSize();
  }

  static int write(StateEventType value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class PolicyRuleRoomStateEventType extends StateEventType {
  PolicyRuleRoomStateEventType();
  PolicyRuleRoomStateEventType._();
  static LiftRetVal<PolicyRuleRoomStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PolicyRuleRoomStateEventType._(), new_offset);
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

class PolicyRuleServerStateEventType extends StateEventType {
  PolicyRuleServerStateEventType();
  PolicyRuleServerStateEventType._();
  static LiftRetVal<PolicyRuleServerStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PolicyRuleServerStateEventType._(), new_offset);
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

class PolicyRuleUserStateEventType extends StateEventType {
  PolicyRuleUserStateEventType();
  PolicyRuleUserStateEventType._();
  static LiftRetVal<PolicyRuleUserStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PolicyRuleUserStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomAvatarStateEventType extends StateEventType {
  RoomAvatarStateEventType();
  RoomAvatarStateEventType._();
  static LiftRetVal<RoomAvatarStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomAvatarStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 4);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomCanonicalAliasStateEventType extends StateEventType {
  RoomCanonicalAliasStateEventType();
  RoomCanonicalAliasStateEventType._();
  static LiftRetVal<RoomCanonicalAliasStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomCanonicalAliasStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 5);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomCreateStateEventType extends StateEventType {
  RoomCreateStateEventType();
  RoomCreateStateEventType._();
  static LiftRetVal<RoomCreateStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomCreateStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 6);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomEncryptionStateEventType extends StateEventType {
  RoomEncryptionStateEventType();
  RoomEncryptionStateEventType._();
  static LiftRetVal<RoomEncryptionStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomEncryptionStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 7);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomGuestAccessStateEventType extends StateEventType {
  RoomGuestAccessStateEventType();
  RoomGuestAccessStateEventType._();
  static LiftRetVal<RoomGuestAccessStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomGuestAccessStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 8);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomHistoryVisibilityStateEventType extends StateEventType {
  RoomHistoryVisibilityStateEventType();
  RoomHistoryVisibilityStateEventType._();
  static LiftRetVal<RoomHistoryVisibilityStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomHistoryVisibilityStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 9);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomImagePackStateEventType extends StateEventType {
  RoomImagePackStateEventType();
  RoomImagePackStateEventType._();
  static LiftRetVal<RoomImagePackStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomImagePackStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 10);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomJoinRulesStateEventType extends StateEventType {
  RoomJoinRulesStateEventType();
  RoomJoinRulesStateEventType._();
  static LiftRetVal<RoomJoinRulesStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomJoinRulesStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 11);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomLanguageStateEventType extends StateEventType {
  RoomLanguageStateEventType();
  RoomLanguageStateEventType._();
  static LiftRetVal<RoomLanguageStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomLanguageStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 12);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomMemberStateEventType extends StateEventType {
  RoomMemberStateEventType();
  RoomMemberStateEventType._();
  static LiftRetVal<RoomMemberStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomMemberStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 13);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomNameStateEventType extends StateEventType {
  RoomNameStateEventType();
  RoomNameStateEventType._();
  static LiftRetVal<RoomNameStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomNameStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 14);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomPinnedEventsStateEventType extends StateEventType {
  RoomPinnedEventsStateEventType();
  RoomPinnedEventsStateEventType._();
  static LiftRetVal<RoomPinnedEventsStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomPinnedEventsStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 15);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomPolicyStateEventType extends StateEventType {
  RoomPolicyStateEventType();
  RoomPolicyStateEventType._();
  static LiftRetVal<RoomPolicyStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomPolicyStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 16);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomPowerLevelsStateEventType extends StateEventType {
  RoomPowerLevelsStateEventType();
  RoomPowerLevelsStateEventType._();
  static LiftRetVal<RoomPowerLevelsStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomPowerLevelsStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 17);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomRetentionStateEventType extends StateEventType {
  RoomRetentionStateEventType();
  RoomRetentionStateEventType._();
  static LiftRetVal<RoomRetentionStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomRetentionStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 18);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomServerAclStateEventType extends StateEventType {
  RoomServerAclStateEventType();
  RoomServerAclStateEventType._();
  static LiftRetVal<RoomServerAclStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomServerAclStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 19);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomThirdPartyInviteStateEventType extends StateEventType {
  RoomThirdPartyInviteStateEventType();
  RoomThirdPartyInviteStateEventType._();
  static LiftRetVal<RoomThirdPartyInviteStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomThirdPartyInviteStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 20);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomTombstoneStateEventType extends StateEventType {
  RoomTombstoneStateEventType();
  RoomTombstoneStateEventType._();
  static LiftRetVal<RoomTombstoneStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomTombstoneStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 21);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomTopicStateEventType extends StateEventType {
  RoomTopicStateEventType();
  RoomTopicStateEventType._();
  static LiftRetVal<RoomTopicStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomTopicStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 22);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SpaceChildStateEventType extends StateEventType {
  SpaceChildStateEventType();
  SpaceChildStateEventType._();
  static LiftRetVal<SpaceChildStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SpaceChildStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 23);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SpaceParentStateEventType extends StateEventType {
  SpaceParentStateEventType();
  SpaceParentStateEventType._();
  static LiftRetVal<SpaceParentStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SpaceParentStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 24);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class BeaconInfoStateEventType extends StateEventType {
  BeaconInfoStateEventType();
  BeaconInfoStateEventType._();
  static LiftRetVal<BeaconInfoStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(BeaconInfoStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 25);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallMemberStateEventType extends StateEventType {
  CallMemberStateEventType();
  CallMemberStateEventType._();
  static LiftRetVal<CallMemberStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallMemberStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 26);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class MemberHintsStateEventType extends StateEventType {
  MemberHintsStateEventType();
  MemberHintsStateEventType._();
  static LiftRetVal<MemberHintsStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(MemberHintsStateEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 27);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CustomStateEventType extends StateEventType {
  final PrivOwnedStr v0;
  CustomStateEventType(PrivOwnedStr this.v0);
  CustomStateEventType._(PrivOwnedStr this.v0);
  static LiftRetVal<CustomStateEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterPrivOwnedStr.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(CustomStateEventType._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterPrivOwnedStr.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 28);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterPrivOwnedStr.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

abstract class TimelineEventType {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterTimelineEventType {
  static TimelineEventType lift(RustBuffer buffer) {
    return FfiConverterTimelineEventType.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<TimelineEventType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = AudioTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = CallAnswerTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = CallInviteTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 4:
        final lifted = CallHangupTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 5:
        final lifted = CallCandidatesTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 6:
        final lifted = CallNegotiateTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 7:
        final lifted = CallRejectTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 8:
        final lifted = CallSdpStreamMetadataChangedTimelineEventType.read(
          subview,
        );
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 9:
        final lifted = CallSelectAnswerTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 10:
        final lifted = EmoteTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 11:
        final lifted = EncryptedTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 12:
        final lifted = FileTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 13:
        final lifted = ImageTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 14:
        final lifted = KeyVerificationReadyTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 15:
        final lifted = KeyVerificationStartTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 16:
        final lifted = KeyVerificationCancelTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 17:
        final lifted = KeyVerificationAcceptTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 18:
        final lifted = KeyVerificationKeyTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 19:
        final lifted = KeyVerificationMacTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 20:
        final lifted = KeyVerificationDoneTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 21:
        final lifted = LocationTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 22:
        final lifted = MessageTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 23:
        final lifted = PollStartTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 24:
        final lifted = UnstablePollStartTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 25:
        final lifted = PollResponseTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 26:
        final lifted = UnstablePollResponseTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 27:
        final lifted = PollEndTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 28:
        final lifted = UnstablePollEndTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 29:
        final lifted = BeaconTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 30:
        final lifted = ReactionTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 31:
        final lifted = RoomEncryptedTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 32:
        final lifted = RoomMessageTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 33:
        final lifted = RoomRedactionTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 34:
        final lifted = StickerTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 35:
        final lifted = VideoTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 36:
        final lifted = VoiceTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 37:
        final lifted = CallNotifyTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 38:
        final lifted = RtcNotificationTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 39:
        final lifted = RtcDeclineTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 40:
        final lifted = PolicyRuleRoomTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 41:
        final lifted = PolicyRuleServerTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 42:
        final lifted = PolicyRuleUserTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 43:
        final lifted = RoomAvatarTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 44:
        final lifted = RoomCanonicalAliasTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 45:
        final lifted = RoomCreateTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 46:
        final lifted = RoomEncryptionTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 47:
        final lifted = RoomGuestAccessTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 48:
        final lifted = RoomHistoryVisibilityTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 49:
        final lifted = RoomImagePackTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 50:
        final lifted = RoomJoinRulesTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 51:
        final lifted = RoomLanguageTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 52:
        final lifted = RoomMemberTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 53:
        final lifted = RoomNameTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 54:
        final lifted = RoomPinnedEventsTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 55:
        final lifted = RoomPolicyTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 56:
        final lifted = RoomPowerLevelsTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 57:
        final lifted = RoomRetentionTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 58:
        final lifted = RoomServerAclTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 59:
        final lifted = RoomThirdPartyInviteTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 60:
        final lifted = RoomTombstoneTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 61:
        final lifted = RoomTopicTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 62:
        final lifted = SpaceChildTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 63:
        final lifted = SpaceParentTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 64:
        final lifted = BeaconInfoTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 65:
        final lifted = CallMemberTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 66:
        final lifted = MemberHintsTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 67:
        final lifted = CustomTimelineEventType.read(subview);
        return LiftRetVal<TimelineEventType>(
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

  static RustBuffer lower(TimelineEventType value) {
    return value.lower();
  }

  static int allocationSize(TimelineEventType value) {
    return value.allocationSize();
  }

  static int write(TimelineEventType value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class AudioTimelineEventType extends TimelineEventType {
  AudioTimelineEventType();
  AudioTimelineEventType._();
  static LiftRetVal<AudioTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(AudioTimelineEventType._(), new_offset);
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

class CallAnswerTimelineEventType extends TimelineEventType {
  CallAnswerTimelineEventType();
  CallAnswerTimelineEventType._();
  static LiftRetVal<CallAnswerTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallAnswerTimelineEventType._(), new_offset);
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

class CallInviteTimelineEventType extends TimelineEventType {
  CallInviteTimelineEventType();
  CallInviteTimelineEventType._();
  static LiftRetVal<CallInviteTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallInviteTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallHangupTimelineEventType extends TimelineEventType {
  CallHangupTimelineEventType();
  CallHangupTimelineEventType._();
  static LiftRetVal<CallHangupTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallHangupTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 4);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallCandidatesTimelineEventType extends TimelineEventType {
  CallCandidatesTimelineEventType();
  CallCandidatesTimelineEventType._();
  static LiftRetVal<CallCandidatesTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallCandidatesTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 5);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallNegotiateTimelineEventType extends TimelineEventType {
  CallNegotiateTimelineEventType();
  CallNegotiateTimelineEventType._();
  static LiftRetVal<CallNegotiateTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallNegotiateTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 6);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallRejectTimelineEventType extends TimelineEventType {
  CallRejectTimelineEventType();
  CallRejectTimelineEventType._();
  static LiftRetVal<CallRejectTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallRejectTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 7);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallSdpStreamMetadataChangedTimelineEventType extends TimelineEventType {
  CallSdpStreamMetadataChangedTimelineEventType();
  CallSdpStreamMetadataChangedTimelineEventType._();
  static LiftRetVal<CallSdpStreamMetadataChangedTimelineEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      CallSdpStreamMetadataChangedTimelineEventType._(),
      new_offset,
    );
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 8);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallSelectAnswerTimelineEventType extends TimelineEventType {
  CallSelectAnswerTimelineEventType();
  CallSelectAnswerTimelineEventType._();
  static LiftRetVal<CallSelectAnswerTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallSelectAnswerTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 9);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class EmoteTimelineEventType extends TimelineEventType {
  EmoteTimelineEventType();
  EmoteTimelineEventType._();
  static LiftRetVal<EmoteTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(EmoteTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 10);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class EncryptedTimelineEventType extends TimelineEventType {
  EncryptedTimelineEventType();
  EncryptedTimelineEventType._();
  static LiftRetVal<EncryptedTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(EncryptedTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 11);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class FileTimelineEventType extends TimelineEventType {
  FileTimelineEventType();
  FileTimelineEventType._();
  static LiftRetVal<FileTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(FileTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 12);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class ImageTimelineEventType extends TimelineEventType {
  ImageTimelineEventType();
  ImageTimelineEventType._();
  static LiftRetVal<ImageTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ImageTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 13);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationReadyTimelineEventType extends TimelineEventType {
  KeyVerificationReadyTimelineEventType();
  KeyVerificationReadyTimelineEventType._();
  static LiftRetVal<KeyVerificationReadyTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationReadyTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 14);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationStartTimelineEventType extends TimelineEventType {
  KeyVerificationStartTimelineEventType();
  KeyVerificationStartTimelineEventType._();
  static LiftRetVal<KeyVerificationStartTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationStartTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 15);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationCancelTimelineEventType extends TimelineEventType {
  KeyVerificationCancelTimelineEventType();
  KeyVerificationCancelTimelineEventType._();
  static LiftRetVal<KeyVerificationCancelTimelineEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationCancelTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 16);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationAcceptTimelineEventType extends TimelineEventType {
  KeyVerificationAcceptTimelineEventType();
  KeyVerificationAcceptTimelineEventType._();
  static LiftRetVal<KeyVerificationAcceptTimelineEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationAcceptTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 17);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationKeyTimelineEventType extends TimelineEventType {
  KeyVerificationKeyTimelineEventType();
  KeyVerificationKeyTimelineEventType._();
  static LiftRetVal<KeyVerificationKeyTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationKeyTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 18);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationMacTimelineEventType extends TimelineEventType {
  KeyVerificationMacTimelineEventType();
  KeyVerificationMacTimelineEventType._();
  static LiftRetVal<KeyVerificationMacTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationMacTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 19);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationDoneTimelineEventType extends TimelineEventType {
  KeyVerificationDoneTimelineEventType();
  KeyVerificationDoneTimelineEventType._();
  static LiftRetVal<KeyVerificationDoneTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationDoneTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 20);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class LocationTimelineEventType extends TimelineEventType {
  LocationTimelineEventType();
  LocationTimelineEventType._();
  static LiftRetVal<LocationTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(LocationTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 21);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class MessageTimelineEventType extends TimelineEventType {
  MessageTimelineEventType();
  MessageTimelineEventType._();
  static LiftRetVal<MessageTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(MessageTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 22);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PollStartTimelineEventType extends TimelineEventType {
  PollStartTimelineEventType();
  PollStartTimelineEventType._();
  static LiftRetVal<PollStartTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PollStartTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 23);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstablePollStartTimelineEventType extends TimelineEventType {
  UnstablePollStartTimelineEventType();
  UnstablePollStartTimelineEventType._();
  static LiftRetVal<UnstablePollStartTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(UnstablePollStartTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 24);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PollResponseTimelineEventType extends TimelineEventType {
  PollResponseTimelineEventType();
  PollResponseTimelineEventType._();
  static LiftRetVal<PollResponseTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PollResponseTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 25);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstablePollResponseTimelineEventType extends TimelineEventType {
  UnstablePollResponseTimelineEventType();
  UnstablePollResponseTimelineEventType._();
  static LiftRetVal<UnstablePollResponseTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(UnstablePollResponseTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 26);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PollEndTimelineEventType extends TimelineEventType {
  PollEndTimelineEventType();
  PollEndTimelineEventType._();
  static LiftRetVal<PollEndTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PollEndTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 27);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class UnstablePollEndTimelineEventType extends TimelineEventType {
  UnstablePollEndTimelineEventType();
  UnstablePollEndTimelineEventType._();
  static LiftRetVal<UnstablePollEndTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(UnstablePollEndTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 28);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class BeaconTimelineEventType extends TimelineEventType {
  BeaconTimelineEventType();
  BeaconTimelineEventType._();
  static LiftRetVal<BeaconTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(BeaconTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 29);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class ReactionTimelineEventType extends TimelineEventType {
  ReactionTimelineEventType();
  ReactionTimelineEventType._();
  static LiftRetVal<ReactionTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ReactionTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 30);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomEncryptedTimelineEventType extends TimelineEventType {
  RoomEncryptedTimelineEventType();
  RoomEncryptedTimelineEventType._();
  static LiftRetVal<RoomEncryptedTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomEncryptedTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 31);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomMessageTimelineEventType extends TimelineEventType {
  RoomMessageTimelineEventType();
  RoomMessageTimelineEventType._();
  static LiftRetVal<RoomMessageTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomMessageTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 32);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomRedactionTimelineEventType extends TimelineEventType {
  RoomRedactionTimelineEventType();
  RoomRedactionTimelineEventType._();
  static LiftRetVal<RoomRedactionTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomRedactionTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 33);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class StickerTimelineEventType extends TimelineEventType {
  StickerTimelineEventType();
  StickerTimelineEventType._();
  static LiftRetVal<StickerTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(StickerTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 34);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class VideoTimelineEventType extends TimelineEventType {
  VideoTimelineEventType();
  VideoTimelineEventType._();
  static LiftRetVal<VideoTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(VideoTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 35);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class VoiceTimelineEventType extends TimelineEventType {
  VoiceTimelineEventType();
  VoiceTimelineEventType._();
  static LiftRetVal<VoiceTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(VoiceTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 36);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallNotifyTimelineEventType extends TimelineEventType {
  CallNotifyTimelineEventType();
  CallNotifyTimelineEventType._();
  static LiftRetVal<CallNotifyTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallNotifyTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 37);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RtcNotificationTimelineEventType extends TimelineEventType {
  RtcNotificationTimelineEventType();
  RtcNotificationTimelineEventType._();
  static LiftRetVal<RtcNotificationTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RtcNotificationTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 38);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RtcDeclineTimelineEventType extends TimelineEventType {
  RtcDeclineTimelineEventType();
  RtcDeclineTimelineEventType._();
  static LiftRetVal<RtcDeclineTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RtcDeclineTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 39);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PolicyRuleRoomTimelineEventType extends TimelineEventType {
  PolicyRuleRoomTimelineEventType();
  PolicyRuleRoomTimelineEventType._();
  static LiftRetVal<PolicyRuleRoomTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PolicyRuleRoomTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 40);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PolicyRuleServerTimelineEventType extends TimelineEventType {
  PolicyRuleServerTimelineEventType();
  PolicyRuleServerTimelineEventType._();
  static LiftRetVal<PolicyRuleServerTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PolicyRuleServerTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 41);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class PolicyRuleUserTimelineEventType extends TimelineEventType {
  PolicyRuleUserTimelineEventType();
  PolicyRuleUserTimelineEventType._();
  static LiftRetVal<PolicyRuleUserTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(PolicyRuleUserTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 42);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomAvatarTimelineEventType extends TimelineEventType {
  RoomAvatarTimelineEventType();
  RoomAvatarTimelineEventType._();
  static LiftRetVal<RoomAvatarTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomAvatarTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 43);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomCanonicalAliasTimelineEventType extends TimelineEventType {
  RoomCanonicalAliasTimelineEventType();
  RoomCanonicalAliasTimelineEventType._();
  static LiftRetVal<RoomCanonicalAliasTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomCanonicalAliasTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 44);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomCreateTimelineEventType extends TimelineEventType {
  RoomCreateTimelineEventType();
  RoomCreateTimelineEventType._();
  static LiftRetVal<RoomCreateTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomCreateTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 45);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomEncryptionTimelineEventType extends TimelineEventType {
  RoomEncryptionTimelineEventType();
  RoomEncryptionTimelineEventType._();
  static LiftRetVal<RoomEncryptionTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomEncryptionTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 46);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomGuestAccessTimelineEventType extends TimelineEventType {
  RoomGuestAccessTimelineEventType();
  RoomGuestAccessTimelineEventType._();
  static LiftRetVal<RoomGuestAccessTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomGuestAccessTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 47);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomHistoryVisibilityTimelineEventType extends TimelineEventType {
  RoomHistoryVisibilityTimelineEventType();
  RoomHistoryVisibilityTimelineEventType._();
  static LiftRetVal<RoomHistoryVisibilityTimelineEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomHistoryVisibilityTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 48);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomImagePackTimelineEventType extends TimelineEventType {
  RoomImagePackTimelineEventType();
  RoomImagePackTimelineEventType._();
  static LiftRetVal<RoomImagePackTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomImagePackTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 49);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomJoinRulesTimelineEventType extends TimelineEventType {
  RoomJoinRulesTimelineEventType();
  RoomJoinRulesTimelineEventType._();
  static LiftRetVal<RoomJoinRulesTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomJoinRulesTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 50);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomLanguageTimelineEventType extends TimelineEventType {
  RoomLanguageTimelineEventType();
  RoomLanguageTimelineEventType._();
  static LiftRetVal<RoomLanguageTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomLanguageTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 51);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomMemberTimelineEventType extends TimelineEventType {
  RoomMemberTimelineEventType();
  RoomMemberTimelineEventType._();
  static LiftRetVal<RoomMemberTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomMemberTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 52);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomNameTimelineEventType extends TimelineEventType {
  RoomNameTimelineEventType();
  RoomNameTimelineEventType._();
  static LiftRetVal<RoomNameTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomNameTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 53);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomPinnedEventsTimelineEventType extends TimelineEventType {
  RoomPinnedEventsTimelineEventType();
  RoomPinnedEventsTimelineEventType._();
  static LiftRetVal<RoomPinnedEventsTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomPinnedEventsTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 54);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomPolicyTimelineEventType extends TimelineEventType {
  RoomPolicyTimelineEventType();
  RoomPolicyTimelineEventType._();
  static LiftRetVal<RoomPolicyTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomPolicyTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 55);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomPowerLevelsTimelineEventType extends TimelineEventType {
  RoomPowerLevelsTimelineEventType();
  RoomPowerLevelsTimelineEventType._();
  static LiftRetVal<RoomPowerLevelsTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomPowerLevelsTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 56);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomRetentionTimelineEventType extends TimelineEventType {
  RoomRetentionTimelineEventType();
  RoomRetentionTimelineEventType._();
  static LiftRetVal<RoomRetentionTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomRetentionTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 57);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomServerAclTimelineEventType extends TimelineEventType {
  RoomServerAclTimelineEventType();
  RoomServerAclTimelineEventType._();
  static LiftRetVal<RoomServerAclTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomServerAclTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 58);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomThirdPartyInviteTimelineEventType extends TimelineEventType {
  RoomThirdPartyInviteTimelineEventType();
  RoomThirdPartyInviteTimelineEventType._();
  static LiftRetVal<RoomThirdPartyInviteTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomThirdPartyInviteTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 59);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomTombstoneTimelineEventType extends TimelineEventType {
  RoomTombstoneTimelineEventType();
  RoomTombstoneTimelineEventType._();
  static LiftRetVal<RoomTombstoneTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomTombstoneTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 60);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomTopicTimelineEventType extends TimelineEventType {
  RoomTopicTimelineEventType();
  RoomTopicTimelineEventType._();
  static LiftRetVal<RoomTopicTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomTopicTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 61);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SpaceChildTimelineEventType extends TimelineEventType {
  SpaceChildTimelineEventType();
  SpaceChildTimelineEventType._();
  static LiftRetVal<SpaceChildTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SpaceChildTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 62);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SpaceParentTimelineEventType extends TimelineEventType {
  SpaceParentTimelineEventType();
  SpaceParentTimelineEventType._();
  static LiftRetVal<SpaceParentTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SpaceParentTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 63);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class BeaconInfoTimelineEventType extends TimelineEventType {
  BeaconInfoTimelineEventType();
  BeaconInfoTimelineEventType._();
  static LiftRetVal<BeaconInfoTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(BeaconInfoTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 64);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CallMemberTimelineEventType extends TimelineEventType {
  CallMemberTimelineEventType();
  CallMemberTimelineEventType._();
  static LiftRetVal<CallMemberTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(CallMemberTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 65);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class MemberHintsTimelineEventType extends TimelineEventType {
  MemberHintsTimelineEventType();
  MemberHintsTimelineEventType._();
  static LiftRetVal<MemberHintsTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(MemberHintsTimelineEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 66);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CustomTimelineEventType extends TimelineEventType {
  final PrivOwnedStr v0;
  CustomTimelineEventType(PrivOwnedStr this.v0);
  CustomTimelineEventType._(PrivOwnedStr this.v0);
  static LiftRetVal<CustomTimelineEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterPrivOwnedStr.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(CustomTimelineEventType._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterPrivOwnedStr.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 67);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterPrivOwnedStr.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

abstract class ToDeviceEventType {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterToDeviceEventType {
  static ToDeviceEventType lift(RustBuffer buffer) {
    return FfiConverterToDeviceEventType.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<ToDeviceEventType> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = DummyToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = RoomKeyToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = RoomKeyBundleToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 4:
        final lifted = RoomKeyRequestToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 5:
        final lifted = RoomKeyWithheldToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 6:
        final lifted = ForwardedRoomKeyToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 7:
        final lifted = KeyVerificationRequestToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 8:
        final lifted = KeyVerificationReadyToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 9:
        final lifted = KeyVerificationStartToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 10:
        final lifted = KeyVerificationCancelToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 11:
        final lifted = KeyVerificationAcceptToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 12:
        final lifted = KeyVerificationKeyToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 13:
        final lifted = KeyVerificationMacToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 14:
        final lifted = KeyVerificationDoneToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 15:
        final lifted = RoomEncryptedToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 16:
        final lifted = SecretRequestToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 17:
        final lifted = SecretSendToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 18:
        final lifted = SecretPushToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 19:
        final lifted = CustomToDeviceEventType.read(subview);
        return LiftRetVal<ToDeviceEventType>(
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

  static RustBuffer lower(ToDeviceEventType value) {
    return value.lower();
  }

  static int allocationSize(ToDeviceEventType value) {
    return value.allocationSize();
  }

  static int write(ToDeviceEventType value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class DummyToDeviceEventType extends ToDeviceEventType {
  DummyToDeviceEventType();
  DummyToDeviceEventType._();
  static LiftRetVal<DummyToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(DummyToDeviceEventType._(), new_offset);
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

class RoomKeyToDeviceEventType extends ToDeviceEventType {
  RoomKeyToDeviceEventType();
  RoomKeyToDeviceEventType._();
  static LiftRetVal<RoomKeyToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomKeyToDeviceEventType._(), new_offset);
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

class RoomKeyBundleToDeviceEventType extends ToDeviceEventType {
  RoomKeyBundleToDeviceEventType();
  RoomKeyBundleToDeviceEventType._();
  static LiftRetVal<RoomKeyBundleToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomKeyBundleToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 3);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomKeyRequestToDeviceEventType extends ToDeviceEventType {
  RoomKeyRequestToDeviceEventType();
  RoomKeyRequestToDeviceEventType._();
  static LiftRetVal<RoomKeyRequestToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomKeyRequestToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 4);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomKeyWithheldToDeviceEventType extends ToDeviceEventType {
  RoomKeyWithheldToDeviceEventType();
  RoomKeyWithheldToDeviceEventType._();
  static LiftRetVal<RoomKeyWithheldToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomKeyWithheldToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 5);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class ForwardedRoomKeyToDeviceEventType extends ToDeviceEventType {
  ForwardedRoomKeyToDeviceEventType();
  ForwardedRoomKeyToDeviceEventType._();
  static LiftRetVal<ForwardedRoomKeyToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ForwardedRoomKeyToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 6);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationRequestToDeviceEventType extends ToDeviceEventType {
  KeyVerificationRequestToDeviceEventType();
  KeyVerificationRequestToDeviceEventType._();
  static LiftRetVal<KeyVerificationRequestToDeviceEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationRequestToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 7);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationReadyToDeviceEventType extends ToDeviceEventType {
  KeyVerificationReadyToDeviceEventType();
  KeyVerificationReadyToDeviceEventType._();
  static LiftRetVal<KeyVerificationReadyToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationReadyToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 8);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationStartToDeviceEventType extends ToDeviceEventType {
  KeyVerificationStartToDeviceEventType();
  KeyVerificationStartToDeviceEventType._();
  static LiftRetVal<KeyVerificationStartToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationStartToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 9);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationCancelToDeviceEventType extends ToDeviceEventType {
  KeyVerificationCancelToDeviceEventType();
  KeyVerificationCancelToDeviceEventType._();
  static LiftRetVal<KeyVerificationCancelToDeviceEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationCancelToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 10);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationAcceptToDeviceEventType extends ToDeviceEventType {
  KeyVerificationAcceptToDeviceEventType();
  KeyVerificationAcceptToDeviceEventType._();
  static LiftRetVal<KeyVerificationAcceptToDeviceEventType> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationAcceptToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 11);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationKeyToDeviceEventType extends ToDeviceEventType {
  KeyVerificationKeyToDeviceEventType();
  KeyVerificationKeyToDeviceEventType._();
  static LiftRetVal<KeyVerificationKeyToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationKeyToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 12);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationMacToDeviceEventType extends ToDeviceEventType {
  KeyVerificationMacToDeviceEventType();
  KeyVerificationMacToDeviceEventType._();
  static LiftRetVal<KeyVerificationMacToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationMacToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 13);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class KeyVerificationDoneToDeviceEventType extends ToDeviceEventType {
  KeyVerificationDoneToDeviceEventType();
  KeyVerificationDoneToDeviceEventType._();
  static LiftRetVal<KeyVerificationDoneToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(KeyVerificationDoneToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 14);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class RoomEncryptedToDeviceEventType extends ToDeviceEventType {
  RoomEncryptedToDeviceEventType();
  RoomEncryptedToDeviceEventType._();
  static LiftRetVal<RoomEncryptedToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(RoomEncryptedToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 15);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SecretRequestToDeviceEventType extends ToDeviceEventType {
  SecretRequestToDeviceEventType();
  SecretRequestToDeviceEventType._();
  static LiftRetVal<SecretRequestToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SecretRequestToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 16);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SecretSendToDeviceEventType extends ToDeviceEventType {
  SecretSendToDeviceEventType();
  SecretSendToDeviceEventType._();
  static LiftRetVal<SecretSendToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SecretSendToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 17);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class SecretPushToDeviceEventType extends ToDeviceEventType {
  SecretPushToDeviceEventType();
  SecretPushToDeviceEventType._();
  static LiftRetVal<SecretPushToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(SecretPushToDeviceEventType._(), new_offset);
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
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 18);
    int new_offset = buf.offsetInBytes + 4;
    return new_offset;
  }
}

class CustomToDeviceEventType extends ToDeviceEventType {
  final PrivOwnedStr v0;
  CustomToDeviceEventType(PrivOwnedStr this.v0);
  CustomToDeviceEventType._(PrivOwnedStr this.v0);
  static LiftRetVal<CustomToDeviceEventType> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterPrivOwnedStr.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(CustomToDeviceEventType._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterPrivOwnedStr.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 19);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterPrivOwnedStr.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

abstract class PrivateStringInterface {}

final _PrivateStringFinalizer = Finalizer<Pointer<Void>>((ptr) {
  rustCall((status) => uniffi_ruma_events_fn_free_privatestring(ptr, status));
});

class PrivateString implements PrivateStringInterface {
  late final Pointer<Void> _ptr;
  bool _uniffiDisposed = false;
  PrivateString._(this._ptr) {
    _PrivateStringFinalizer.attach(this, _ptr, detach: this);
  }
  factory PrivateString.lift(Pointer<Void> ptr) {
    return PrivateString._(ptr);
  }
  Pointer<Void> uniffiClonePointer() {
    if (_uniffiDisposed) {
      throw StateError("Cannot use a disposed PrivateString");
    }
    return rustCall(
      (status) => uniffi_ruma_events_fn_clone_privatestring(_ptr, status),
    );
  }

  void dispose() {
    if (_uniffiDisposed) {
      return;
    }
    final status = calloc<RustCallStatus>();
    _uniffiDisposed = true;
    _PrivateStringFinalizer.detach(this);
    try {
      uniffi_ruma_events_fn_free_privatestring(_ptr, status);
      checkCallStatus(NullRustCallStatusErrorHandler(), status);
    } finally {
      calloc.free(status);
    }
  }
}

class FfiConverterPrivateString {
  static PrivateString lift(Pointer<Void> ptr) {
    return PrivateString.lift(ptr);
  }

  static Pointer<Void> lower(PrivateString value) {
    return value.uniffiClonePointer();
  }

  static int allocationSize(PrivateString value) {
    return 8;
  }

  static LiftRetVal<PrivateString> read(Uint8List buf) {
    final handle = buf.buffer.asByteData(buf.offsetInBytes).getInt64(0);
    final pointer = Pointer<Void>.fromAddress(handle);
    return LiftRetVal(PrivateString.lift(pointer), 8);
  }

  static int write(PrivateString value, Uint8List buf) {
    final handle = lower(value);
    buf.buffer.asByteData(buf.offsetInBytes).setInt64(0, handle.address);
    return 8;
  }
}

typedef PrivOwnedStr = PrivateString;
typedef FfiConverterPrivOwnedStr = FfiConverterPrivateString;
const _uniffiAssetId = "package:keepr_matrix/uniffi:matrix_sdk_ffi";
EphemeralRoomEventType ephemeralRoomEventTypeFromString({required String s}) {
  return rustCallWithLifter(
    (status) =>
        uniffi_ruma_events_fn_func_ephemeral_room_event_type_from_string(
          FfiConverterString.lower(s),
          status,
        ),
    FfiConverterEphemeralRoomEventType.lift,
    null,
  );
}

GlobalAccountDataEventType globalAccountDataEventTypeFromString({
  required String s,
}) {
  return rustCallWithLifter(
    (status) =>
        uniffi_ruma_events_fn_func_global_account_data_event_type_from_string(
          FfiConverterString.lower(s),
          status,
        ),
    FfiConverterGlobalAccountDataEventType.lift,
    null,
  );
}

MessageLikeEventType messageLikeEventTypeFromString({required String s}) {
  return rustCallWithLifter(
    (status) => uniffi_ruma_events_fn_func_message_like_event_type_from_string(
      FfiConverterString.lower(s),
      status,
    ),
    FfiConverterMessageLikeEventType.lift,
    null,
  );
}

RoomAccountDataEventType roomAccountDataEventTypeFromString({
  required String s,
}) {
  return rustCallWithLifter(
    (status) =>
        uniffi_ruma_events_fn_func_room_account_data_event_type_from_string(
          FfiConverterString.lower(s),
          status,
        ),
    FfiConverterRoomAccountDataEventType.lift,
    null,
  );
}

StateEventType stateEventTypeFromString({required String s}) {
  return rustCallWithLifter(
    (status) => uniffi_ruma_events_fn_func_state_event_type_from_string(
      FfiConverterString.lower(s),
      status,
    ),
    FfiConverterStateEventType.lift,
    null,
  );
}

TimelineEventType timelineEventTypeFromString({required String s}) {
  return rustCallWithLifter(
    (status) => uniffi_ruma_events_fn_func_timeline_event_type_from_string(
      FfiConverterString.lower(s),
      status,
    ),
    FfiConverterTimelineEventType.lift,
    null,
  );
}

ToDeviceEventType toDeviceEventTypeFromString({required String s}) {
  return rustCallWithLifter(
    (status) => uniffi_ruma_events_fn_func_to_device_event_type_from_string(
      FfiConverterString.lower(s),
      status,
    ),
    FfiConverterToDeviceEventType.lift,
    null,
  );
}

@Native<Pointer<Void> Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external Pointer<Void> uniffi_ruma_events_fn_clone_privatestring(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void uniffi_ruma_events_fn_free_privatestring(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_method_ephemeralroomeventtype_uniffi_trait_display(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_ephemeralroomeventtype_uniffi_trait_eq_eq(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_ephemeralroomeventtype_uniffi_trait_eq_ne(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint64 Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_ephemeralroomeventtype_uniffi_trait_hash(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_method_globalaccountdataeventtype_uniffi_trait_display(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_globalaccountdataeventtype_uniffi_trait_eq_eq(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_globalaccountdataeventtype_uniffi_trait_eq_ne(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint64 Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_globalaccountdataeventtype_uniffi_trait_hash(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_method_messagelikeeventtype_uniffi_trait_display(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_messagelikeeventtype_uniffi_trait_eq_eq(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_messagelikeeventtype_uniffi_trait_eq_ne(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint64 Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_messagelikeeventtype_uniffi_trait_hash(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_method_roomaccountdataeventtype_uniffi_trait_display(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_roomaccountdataeventtype_uniffi_trait_eq_eq(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_roomaccountdataeventtype_uniffi_trait_eq_ne(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint64 Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int
uniffi_ruma_events_fn_method_roomaccountdataeventtype_uniffi_trait_hash(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_method_stateeventtype_uniffi_trait_display(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_stateeventtype_uniffi_trait_eq_eq(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_stateeventtype_uniffi_trait_eq_ne(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint64 Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_stateeventtype_uniffi_trait_hash(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_method_timelineeventtype_uniffi_trait_display(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_timelineeventtype_uniffi_trait_eq_eq(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_timelineeventtype_uniffi_trait_eq_ne(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint64 Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_timelineeventtype_uniffi_trait_hash(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_method_todeviceeventtype_uniffi_trait_display(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_todeviceeventtype_uniffi_trait_eq_eq(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Int8 Function(RustBuffer, RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_todeviceeventtype_uniffi_trait_eq_ne(
  RustBuffer ptr,
  RustBuffer other,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint64 Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int uniffi_ruma_events_fn_method_todeviceeventtype_uniffi_trait_hash(
  RustBuffer ptr,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_func_ephemeral_room_event_type_from_string(
  RustBuffer s,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_func_global_account_data_event_type_from_string(
  RustBuffer s,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_func_message_like_event_type_from_string(
  RustBuffer s,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer
uniffi_ruma_events_fn_func_room_account_data_event_type_from_string(
  RustBuffer s,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer uniffi_ruma_events_fn_func_state_event_type_from_string(
  RustBuffer s,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer uniffi_ruma_events_fn_func_timeline_event_type_from_string(
  RustBuffer s,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<RustBuffer Function(RustBuffer, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer uniffi_ruma_events_fn_func_to_device_event_type_from_string(
  RustBuffer s,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_poll_u8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_u8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_u8(Pointer<Void> handle);

@Native<Uint8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_u8(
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
external void ffi_ruma_events_rust_future_poll_i8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_i8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_i8(Pointer<Void> handle);

@Native<Int8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_i8(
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
external void ffi_ruma_events_rust_future_poll_u16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_u16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_u16(Pointer<Void> handle);

@Native<Uint16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_u16(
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
external void ffi_ruma_events_rust_future_poll_i16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_i16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_i16(Pointer<Void> handle);

@Native<Int16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_i16(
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
external void ffi_ruma_events_rust_future_poll_u32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_u32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_u32(Pointer<Void> handle);

@Native<Uint32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_u32(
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
external void ffi_ruma_events_rust_future_poll_i32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_i32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_i32(Pointer<Void> handle);

@Native<Int32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_i32(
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
external void ffi_ruma_events_rust_future_poll_u64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_u64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_u64(Pointer<Void> handle);

@Native<Uint64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_u64(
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
external void ffi_ruma_events_rust_future_poll_i64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_i64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_i64(Pointer<Void> handle);

@Native<Int64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_ruma_events_rust_future_complete_i64(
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
external void ffi_ruma_events_rust_future_poll_f32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_f32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_f32(Pointer<Void> handle);

@Native<Float Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_ruma_events_rust_future_complete_f32(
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
external void ffi_ruma_events_rust_future_poll_f64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_f64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_f64(Pointer<Void> handle);

@Native<Double Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_ruma_events_rust_future_complete_f64(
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
external void ffi_ruma_events_rust_future_poll_rust_buffer(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_rust_buffer(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_rust_buffer(
  Pointer<Void> handle,
);

@Native<RustBuffer Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer ffi_ruma_events_rust_future_complete_rust_buffer(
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
external void ffi_ruma_events_rust_future_poll_void(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_cancel_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_ruma_events_rust_future_free_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void ffi_ruma_events_rust_future_complete_void(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int
uniffi_ruma_events_checksum_func_ephemeral_room_event_type_from_string();

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int
uniffi_ruma_events_checksum_func_global_account_data_event_type_from_string();

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int
uniffi_ruma_events_checksum_func_message_like_event_type_from_string();

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int
uniffi_ruma_events_checksum_func_room_account_data_event_type_from_string();

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int uniffi_ruma_events_checksum_func_state_event_type_from_string();

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int uniffi_ruma_events_checksum_func_timeline_event_type_from_string();

@Native<Uint16 Function()>(assetId: _uniffiAssetId)
external int
uniffi_ruma_events_checksum_func_to_device_event_type_from_string();

@Native<Uint32 Function()>(assetId: _uniffiAssetId)
external int ffi_ruma_events_uniffi_contract_version();

void _checkApiVersion() {
  final bindingsVersion = 30;
  final scaffoldingVersion = ffi_ruma_events_uniffi_contract_version();
  if (bindingsVersion != scaffoldingVersion) {
    throw UniffiInternalError.panicked(
      "UniFFI contract version mismatch: bindings version \$bindingsVersion, scaffolding version \$scaffoldingVersion",
    );
  }
}

void _checkApiChecksums() {
  if (uniffi_ruma_events_checksum_func_ephemeral_room_event_type_from_string() !=
      51810) {
    throw UniffiInternalError.panicked("UniFFI API checksum mismatch");
  }
  if (uniffi_ruma_events_checksum_func_global_account_data_event_type_from_string() !=
      52367) {
    throw UniffiInternalError.panicked("UniFFI API checksum mismatch");
  }
  if (uniffi_ruma_events_checksum_func_message_like_event_type_from_string() !=
      24196) {
    throw UniffiInternalError.panicked("UniFFI API checksum mismatch");
  }
  if (uniffi_ruma_events_checksum_func_room_account_data_event_type_from_string() !=
      53674) {
    throw UniffiInternalError.panicked("UniFFI API checksum mismatch");
  }
  if (uniffi_ruma_events_checksum_func_state_event_type_from_string() !=
      63281) {
    throw UniffiInternalError.panicked("UniFFI API checksum mismatch");
  }
  if (uniffi_ruma_events_checksum_func_timeline_event_type_from_string() !=
      30144) {
    throw UniffiInternalError.panicked("UniFFI API checksum mismatch");
  }
  if (uniffi_ruma_events_checksum_func_to_device_event_type_from_string() !=
      26044) {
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
