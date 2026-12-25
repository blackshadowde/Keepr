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

class DecryptionSettings {
  final TrustRequirement senderDeviceTrustRequirement;
  DecryptionSettings({required this.senderDeviceTrustRequirement});
}

class FfiConverterDecryptionSettings {
  static DecryptionSettings lift(RustBuffer buf) {
    return FfiConverterDecryptionSettings.read(buf.asUint8List()).value;
  }

  static LiftRetVal<DecryptionSettings> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final senderDeviceTrustRequirement_lifted =
        FfiConverterTrustRequirement.read(
          Uint8List.view(buf.buffer, new_offset),
        );
    final senderDeviceTrustRequirement =
        senderDeviceTrustRequirement_lifted.value;
    new_offset += senderDeviceTrustRequirement_lifted.bytesRead;
    return LiftRetVal(
      DecryptionSettings(
        senderDeviceTrustRequirement: senderDeviceTrustRequirement,
      ),
      new_offset - buf.offsetInBytes,
    );
  }

  static RustBuffer lower(DecryptionSettings value) {
    final total_length =
        FfiConverterTrustRequirement.allocationSize(
          value.senderDeviceTrustRequirement,
        ) +
        0;
    final buf = Uint8List(total_length);
    write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(DecryptionSettings value, Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    new_offset += FfiConverterTrustRequirement.write(
      value.senderDeviceTrustRequirement,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset - buf.offsetInBytes;
  }

  static int allocationSize(DecryptionSettings value) {
    return FfiConverterTrustRequirement.allocationSize(
          value.senderDeviceTrustRequirement,
        ) +
        0;
  }
}

enum TrustRequirement { untrusted, crossSignedOrLegacy, crossSigned }

class FfiConverterTrustRequirement {
  static LiftRetVal<TrustRequirement> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(TrustRequirement.untrusted, 4);
      case 2:
        return LiftRetVal(TrustRequirement.crossSignedOrLegacy, 4);
      case 3:
        return LiftRetVal(TrustRequirement.crossSigned, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static TrustRequirement lift(RustBuffer buffer) {
    return FfiConverterTrustRequirement.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(TrustRequirement input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(TrustRequirement _value) {
    return 4;
  }

  static int write(TrustRequirement value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum SignatureState { missing, invalid, validButNotTrusted, validAndTrusted }

class FfiConverterSignatureState {
  static LiftRetVal<SignatureState> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(SignatureState.missing, 4);
      case 2:
        return LiftRetVal(SignatureState.invalid, 4);
      case 3:
        return LiftRetVal(SignatureState.validButNotTrusted, 4);
      case 4:
        return LiftRetVal(SignatureState.validAndTrusted, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static SignatureState lift(RustBuffer buffer) {
    return FfiConverterSignatureState.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(SignatureState input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(SignatureState _value) {
    return 4;
  }

  static int write(SignatureState value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum LocalTrust { verified, blackListed, ignored, unset }

class FfiConverterLocalTrust {
  static LiftRetVal<LocalTrust> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(LocalTrust.verified, 4);
      case 2:
        return LiftRetVal(LocalTrust.blackListed, 4);
      case 3:
        return LiftRetVal(LocalTrust.ignored, 4);
      case 4:
        return LiftRetVal(LocalTrust.unset, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static LocalTrust lift(RustBuffer buffer) {
    return FfiConverterLocalTrust.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(LocalTrust input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(LocalTrust _value) {
    return 4;
  }

  static int write(LocalTrust value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum IdentityState { verified, pinned, pinViolation, verificationViolation }

class FfiConverterIdentityState {
  static LiftRetVal<IdentityState> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(IdentityState.verified, 4);
      case 2:
        return LiftRetVal(IdentityState.pinned, 4);
      case 3:
        return LiftRetVal(IdentityState.pinViolation, 4);
      case 4:
        return LiftRetVal(IdentityState.verificationViolation, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static IdentityState lift(RustBuffer buffer) {
    return FfiConverterIdentityState.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(IdentityState input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(IdentityState _value) {
    return 4;
  }

  static int write(IdentityState value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum CollectStrategy {
  allDevices,
  errorOnVerifiedUserProblem,
  identityBasedStrategy,
  onlyTrustedDevices,
}

class FfiConverterCollectStrategy {
  static LiftRetVal<CollectStrategy> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(CollectStrategy.allDevices, 4);
      case 2:
        return LiftRetVal(CollectStrategy.errorOnVerifiedUserProblem, 4);
      case 3:
        return LiftRetVal(CollectStrategy.identityBasedStrategy, 4);
      case 4:
        return LiftRetVal(CollectStrategy.onlyTrustedDevices, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static CollectStrategy lift(RustBuffer buffer) {
    return FfiConverterCollectStrategy.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(CollectStrategy input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(CollectStrategy _value) {
    return 4;
  }

  static int write(CollectStrategy value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum UtdCause {
  unknown,
  sentBeforeWeJoined,
  verificationViolation,
  unsignedDevice,
  unknownDevice,
  historicalMessageAndBackupIsDisabled,
  withheldForUnverifiedOrInsecureDevice,
  withheldBySender,
  historicalMessageAndDeviceIsUnverified,
  malformed,
}

class FfiConverterUtdCause {
  static LiftRetVal<UtdCause> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(UtdCause.unknown, 4);
      case 2:
        return LiftRetVal(UtdCause.sentBeforeWeJoined, 4);
      case 3:
        return LiftRetVal(UtdCause.verificationViolation, 4);
      case 4:
        return LiftRetVal(UtdCause.unsignedDevice, 4);
      case 5:
        return LiftRetVal(UtdCause.unknownDevice, 4);
      case 6:
        return LiftRetVal(UtdCause.historicalMessageAndBackupIsDisabled, 4);
      case 7:
        return LiftRetVal(UtdCause.withheldForUnverifiedOrInsecureDevice, 4);
      case 8:
        return LiftRetVal(UtdCause.withheldBySender, 4);
      case 9:
        return LiftRetVal(UtdCause.historicalMessageAndDeviceIsUnverified, 4);
      case 10:
        return LiftRetVal(UtdCause.malformed, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static UtdCause lift(RustBuffer buffer) {
    return FfiConverterUtdCause.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(UtdCause input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(UtdCause _value) {
    return 4;
  }

  static int write(UtdCause value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum LoginQrCodeDecodeException implements Exception {
  notEnoughData,
  notUtf8,
  urlParse,
  invalidIntent,
  invalidType,
  base64,
  invalidPrefix,
}

class FfiConverterLoginQrCodeDecodeException {
  static LiftRetVal<LoginQrCodeDecodeException> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(LoginQrCodeDecodeException.notEnoughData, 4);
      case 2:
        return LiftRetVal(LoginQrCodeDecodeException.notUtf8, 4);
      case 3:
        return LiftRetVal(LoginQrCodeDecodeException.urlParse, 4);
      case 4:
        return LiftRetVal(LoginQrCodeDecodeException.invalidIntent, 4);
      case 5:
        return LiftRetVal(LoginQrCodeDecodeException.invalidType, 4);
      case 6:
        return LiftRetVal(LoginQrCodeDecodeException.base64, 4);
      case 7:
        return LiftRetVal(LoginQrCodeDecodeException.invalidPrefix, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static LoginQrCodeDecodeException lift(RustBuffer buffer) {
    return FfiConverterLoginQrCodeDecodeException.read(buffer.asUint8List())
        .value;
  }

  static RustBuffer lower(LoginQrCodeDecodeException input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(LoginQrCodeDecodeException _value) {
    return 4;
  }

  static int write(LoginQrCodeDecodeException value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

class LoginQrCodeDecodeExceptionErrorHandler
    extends UniffiRustCallStatusErrorHandler {
  @override
  Exception lift(RustBuffer errorBuf) {
    return FfiConverterLoginQrCodeDecodeException.lift(errorBuf);
  }
}

final LoginQrCodeDecodeExceptionErrorHandler
loginQrCodeDecodeExceptionErrorHandler =
    LoginQrCodeDecodeExceptionErrorHandler();

enum QrCodeCreationException implements Exception {
  tooLongBaseUrl,
  tooLongRendezvousId,
}

class FfiConverterQrCodeCreationException {
  static LiftRetVal<QrCodeCreationException> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(QrCodeCreationException.tooLongBaseUrl, 4);
      case 2:
        return LiftRetVal(QrCodeCreationException.tooLongRendezvousId, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static QrCodeCreationException lift(RustBuffer buffer) {
    return FfiConverterQrCodeCreationException.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(QrCodeCreationException input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(QrCodeCreationException _value) {
    return 4;
  }

  static int write(QrCodeCreationException value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

class QrCodeCreationExceptionErrorHandler
    extends UniffiRustCallStatusErrorHandler {
  @override
  Exception lift(RustBuffer errorBuf) {
    return FfiConverterQrCodeCreationException.lift(errorBuf);
  }
}

final QrCodeCreationExceptionErrorHandler qrCodeCreationExceptionErrorHandler =
    QrCodeCreationExceptionErrorHandler();

enum QrCodeIntent { login, reciprocate }

class FfiConverterQrCodeIntent {
  static LiftRetVal<QrCodeIntent> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(QrCodeIntent.login, 4);
      case 2:
        return LiftRetVal(QrCodeIntent.reciprocate, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static QrCodeIntent lift(RustBuffer buffer) {
    return FfiConverterQrCodeIntent.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(QrCodeIntent input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(QrCodeIntent _value) {
    return 4;
  }

  static int write(QrCodeIntent value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

abstract class BackupSecretsInterface {}

final _BackupSecretsFinalizer = Finalizer<Pointer<Void>>((ptr) {
  rustCall(
    (status) => uniffi_matrix_sdk_crypto_fn_free_backupsecrets(ptr, status),
  );
});

class BackupSecrets implements BackupSecretsInterface {
  late final Pointer<Void> _ptr;
  bool _uniffiDisposed = false;
  BackupSecrets._(this._ptr) {
    _BackupSecretsFinalizer.attach(this, _ptr, detach: this);
  }
  factory BackupSecrets.lift(Pointer<Void> ptr) {
    return BackupSecrets._(ptr);
  }
  Pointer<Void> uniffiClonePointer() {
    if (_uniffiDisposed) {
      throw StateError("Cannot use a disposed BackupSecrets");
    }
    return rustCall(
      (status) => uniffi_matrix_sdk_crypto_fn_clone_backupsecrets(_ptr, status),
    );
  }

  void dispose() {
    if (_uniffiDisposed) {
      return;
    }
    final status = calloc<RustCallStatus>();
    _uniffiDisposed = true;
    _BackupSecretsFinalizer.detach(this);
    try {
      uniffi_matrix_sdk_crypto_fn_free_backupsecrets(_ptr, status);
      checkCallStatus(NullRustCallStatusErrorHandler(), status);
    } finally {
      calloc.free(status);
    }
  }
}

class FfiConverterBackupSecrets {
  static BackupSecrets lift(Pointer<Void> ptr) {
    return BackupSecrets.lift(ptr);
  }

  static Pointer<Void> lower(BackupSecrets value) {
    return value.uniffiClonePointer();
  }

  static int allocationSize(BackupSecrets value) {
    return 8;
  }

  static LiftRetVal<BackupSecrets> read(Uint8List buf) {
    final handle = buf.buffer.asByteData(buf.offsetInBytes).getInt64(0);
    final pointer = Pointer<Void>.fromAddress(handle);
    return LiftRetVal(BackupSecrets.lift(pointer), 8);
  }

  static int write(BackupSecrets value, Uint8List buf) {
    final handle = lower(value);
    buf.buffer.asByteData(buf.offsetInBytes).setInt64(0, handle.address);
    return 8;
  }
}

abstract class CrossSigningSecretsInterface {}

final _CrossSigningSecretsFinalizer = Finalizer<Pointer<Void>>((ptr) {
  rustCall(
    (status) =>
        uniffi_matrix_sdk_crypto_fn_free_crosssigningsecrets(ptr, status),
  );
});

class CrossSigningSecrets implements CrossSigningSecretsInterface {
  late final Pointer<Void> _ptr;
  bool _uniffiDisposed = false;
  CrossSigningSecrets._(this._ptr) {
    _CrossSigningSecretsFinalizer.attach(this, _ptr, detach: this);
  }
  factory CrossSigningSecrets.lift(Pointer<Void> ptr) {
    return CrossSigningSecrets._(ptr);
  }
  Pointer<Void> uniffiClonePointer() {
    if (_uniffiDisposed) {
      throw StateError("Cannot use a disposed CrossSigningSecrets");
    }
    return rustCall(
      (status) =>
          uniffi_matrix_sdk_crypto_fn_clone_crosssigningsecrets(_ptr, status),
    );
  }

  void dispose() {
    if (_uniffiDisposed) {
      return;
    }
    final status = calloc<RustCallStatus>();
    _uniffiDisposed = true;
    _CrossSigningSecretsFinalizer.detach(this);
    try {
      uniffi_matrix_sdk_crypto_fn_free_crosssigningsecrets(_ptr, status);
      checkCallStatus(NullRustCallStatusErrorHandler(), status);
    } finally {
      calloc.free(status);
    }
  }
}

class FfiConverterCrossSigningSecrets {
  static CrossSigningSecrets lift(Pointer<Void> ptr) {
    return CrossSigningSecrets.lift(ptr);
  }

  static Pointer<Void> lower(CrossSigningSecrets value) {
    return value.uniffiClonePointer();
  }

  static int allocationSize(CrossSigningSecrets value) {
    return 8;
  }

  static LiftRetVal<CrossSigningSecrets> read(Uint8List buf) {
    final handle = buf.buffer.asByteData(buf.offsetInBytes).getInt64(0);
    final pointer = Pointer<Void>.fromAddress(handle);
    return LiftRetVal(CrossSigningSecrets.lift(pointer), 8);
  }

  static int write(CrossSigningSecrets value, Uint8List buf) {
    final handle = lower(value);
    buf.buffer.asByteData(buf.offsetInBytes).setInt64(0, handle.address);
    return 8;
  }
}

abstract class SecretsBundleInterface {}

final _SecretsBundleFinalizer = Finalizer<Pointer<Void>>((ptr) {
  rustCall(
    (status) => uniffi_matrix_sdk_crypto_fn_free_secretsbundle(ptr, status),
  );
});

class SecretsBundle implements SecretsBundleInterface {
  late final Pointer<Void> _ptr;
  bool _uniffiDisposed = false;
  SecretsBundle._(this._ptr) {
    _SecretsBundleFinalizer.attach(this, _ptr, detach: this);
  }
  factory SecretsBundle.lift(Pointer<Void> ptr) {
    return SecretsBundle._(ptr);
  }
  Pointer<Void> uniffiClonePointer() {
    if (_uniffiDisposed) {
      throw StateError("Cannot use a disposed SecretsBundle");
    }
    return rustCall(
      (status) => uniffi_matrix_sdk_crypto_fn_clone_secretsbundle(_ptr, status),
    );
  }

  void dispose() {
    if (_uniffiDisposed) {
      return;
    }
    final status = calloc<RustCallStatus>();
    _uniffiDisposed = true;
    _SecretsBundleFinalizer.detach(this);
    try {
      uniffi_matrix_sdk_crypto_fn_free_secretsbundle(_ptr, status);
      checkCallStatus(NullRustCallStatusErrorHandler(), status);
    } finally {
      calloc.free(status);
    }
  }
}

class FfiConverterSecretsBundle {
  static SecretsBundle lift(Pointer<Void> ptr) {
    return SecretsBundle.lift(ptr);
  }

  static Pointer<Void> lower(SecretsBundle value) {
    return value.uniffiClonePointer();
  }

  static int allocationSize(SecretsBundle value) {
    return 8;
  }

  static LiftRetVal<SecretsBundle> read(Uint8List buf) {
    final handle = buf.buffer.asByteData(buf.offsetInBytes).getInt64(0);
    final pointer = Pointer<Void>.fromAddress(handle);
    return LiftRetVal(SecretsBundle.lift(pointer), 8);
  }

  static int write(SecretsBundle value, Uint8List buf) {
    final handle = lower(value);
    buf.buffer.asByteData(buf.offsetInBytes).setInt64(0, handle.address);
    return 8;
  }
}

const _uniffiAssetId = "package:keepr_matrix/uniffi:matrix_sdk_ffi";
@Native<Pointer<Void> Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external Pointer<Void> uniffi_matrix_sdk_crypto_fn_clone_backupsecrets(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void uniffi_matrix_sdk_crypto_fn_free_backupsecrets(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Pointer<Void> Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external Pointer<Void> uniffi_matrix_sdk_crypto_fn_clone_crosssigningsecrets(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void uniffi_matrix_sdk_crypto_fn_free_crosssigningsecrets(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Pointer<Void> Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external Pointer<Void> uniffi_matrix_sdk_crypto_fn_clone_secretsbundle(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void uniffi_matrix_sdk_crypto_fn_free_secretsbundle(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_u8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_u8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_u8(Pointer<Void> handle);

@Native<Uint8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_u8(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_i8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_i8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_i8(Pointer<Void> handle);

@Native<Int8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_i8(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_u16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_u16(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_u16(Pointer<Void> handle);

@Native<Uint16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_u16(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_i16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_i16(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_i16(Pointer<Void> handle);

@Native<Int16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_i16(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_u32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_u32(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_u32(Pointer<Void> handle);

@Native<Uint32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_u32(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_i32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_i32(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_i32(Pointer<Void> handle);

@Native<Int32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_i32(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_u64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_u64(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_u64(Pointer<Void> handle);

@Native<Uint64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_u64(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_i64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_i64(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_i64(Pointer<Void> handle);

@Native<Int64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_crypto_rust_future_complete_i64(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_f32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_f32(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_f32(Pointer<Void> handle);

@Native<Float Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_crypto_rust_future_complete_f32(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_f64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_f64(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_f64(Pointer<Void> handle);

@Native<Double Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_crypto_rust_future_complete_f64(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_rust_buffer(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_rust_buffer(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_rust_buffer(
  Pointer<Void> handle,
);

@Native<RustBuffer Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer ffi_matrix_sdk_crypto_rust_future_complete_rust_buffer(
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
external void ffi_matrix_sdk_crypto_rust_future_poll_void(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_cancel_void(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_crypto_rust_future_free_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void ffi_matrix_sdk_crypto_rust_future_complete_void(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint32 Function()>(assetId: _uniffiAssetId)
external int ffi_matrix_sdk_crypto_uniffi_contract_version();

void _checkApiVersion() {
  final bindingsVersion = 30;
  final scaffoldingVersion = ffi_matrix_sdk_crypto_uniffi_contract_version();
  if (bindingsVersion != scaffoldingVersion) {
    throw UniffiInternalError.panicked(
      "UniFFI contract version mismatch: bindings version \$bindingsVersion, scaffolding version \$scaffoldingVersion",
    );
  }
}

void _checkApiChecksums() {}
void ensureInitialized() {
  _checkApiVersion();
  _checkApiChecksums();
}

@Deprecated("Use ensureInitialized instead")
void initialize() {
  ensureInitialized();
}
