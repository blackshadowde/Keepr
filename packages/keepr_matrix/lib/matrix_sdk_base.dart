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

class MediaRetentionPolicy {
  final int? maxCacheSize;
  final int? maxFileSize;
  final Duration? lastAccessExpiry;
  final Duration? cleanupFrequency;
  MediaRetentionPolicy({
    this.maxCacheSize,
    this.maxFileSize,
    this.lastAccessExpiry,
    this.cleanupFrequency,
  });
}

class FfiConverterMediaRetentionPolicy {
  static MediaRetentionPolicy lift(RustBuffer buf) {
    return FfiConverterMediaRetentionPolicy.read(buf.asUint8List()).value;
  }

  static LiftRetVal<MediaRetentionPolicy> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final maxCacheSize_lifted = FfiConverterOptionalUInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final maxCacheSize = maxCacheSize_lifted.value;
    new_offset += maxCacheSize_lifted.bytesRead;
    final maxFileSize_lifted = FfiConverterOptionalUInt64.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final maxFileSize = maxFileSize_lifted.value;
    new_offset += maxFileSize_lifted.bytesRead;
    final lastAccessExpiry_lifted = FfiConverterOptionalDuration.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final lastAccessExpiry = lastAccessExpiry_lifted.value;
    new_offset += lastAccessExpiry_lifted.bytesRead;
    final cleanupFrequency_lifted = FfiConverterOptionalDuration.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final cleanupFrequency = cleanupFrequency_lifted.value;
    new_offset += cleanupFrequency_lifted.bytesRead;
    return LiftRetVal(
      MediaRetentionPolicy(
        maxCacheSize: maxCacheSize,
        maxFileSize: maxFileSize,
        lastAccessExpiry: lastAccessExpiry,
        cleanupFrequency: cleanupFrequency,
      ),
      new_offset - buf.offsetInBytes,
    );
  }

  static RustBuffer lower(MediaRetentionPolicy value) {
    final total_length =
        FfiConverterOptionalUInt64.allocationSize(value.maxCacheSize) +
        FfiConverterOptionalUInt64.allocationSize(value.maxFileSize) +
        FfiConverterOptionalDuration.allocationSize(value.lastAccessExpiry) +
        FfiConverterOptionalDuration.allocationSize(value.cleanupFrequency) +
        0;
    final buf = Uint8List(total_length);
    write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(MediaRetentionPolicy value, Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    new_offset += FfiConverterOptionalUInt64.write(
      value.maxCacheSize,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalUInt64.write(
      value.maxFileSize,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalDuration.write(
      value.lastAccessExpiry,
      Uint8List.view(buf.buffer, new_offset),
    );
    new_offset += FfiConverterOptionalDuration.write(
      value.cleanupFrequency,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset - buf.offsetInBytes;
  }

  static int allocationSize(MediaRetentionPolicy value) {
    return FfiConverterOptionalUInt64.allocationSize(value.maxCacheSize) +
        FfiConverterOptionalUInt64.allocationSize(value.maxFileSize) +
        FfiConverterOptionalDuration.allocationSize(value.lastAccessExpiry) +
        FfiConverterOptionalDuration.allocationSize(value.cleanupFrequency) +
        0;
  }
}

enum DmRoomDefinition { matrixSpec, twoMembers }

class FfiConverterDmRoomDefinition {
  static LiftRetVal<DmRoomDefinition> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(DmRoomDefinition.matrixSpec, 4);
      case 2:
        return LiftRetVal(DmRoomDefinition.twoMembers, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static DmRoomDefinition lift(RustBuffer buffer) {
    return FfiConverterDmRoomDefinition.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(DmRoomDefinition input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(DmRoomDefinition _value) {
    return 4;
  }

  static int write(DmRoomDefinition value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum EncryptionState { encrypted, notEncrypted, unknown }

class FfiConverterEncryptionState {
  static LiftRetVal<EncryptionState> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(EncryptionState.encrypted, 4);
      case 2:
        return LiftRetVal(EncryptionState.notEncrypted, 4);
      case 3:
        return LiftRetVal(EncryptionState.unknown, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static EncryptionState lift(RustBuffer buffer) {
    return FfiConverterEncryptionState.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(EncryptionState input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(EncryptionState _value) {
    return 4;
  }

  static int write(EncryptionState value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum RemovalReason { expired, replaced, roomLeft }

class FfiConverterRemovalReason {
  static LiftRetVal<RemovalReason> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(RemovalReason.expired, 4);
      case 2:
        return LiftRetVal(RemovalReason.replaced, 4);
      case 3:
        return LiftRetVal(RemovalReason.roomLeft, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RemovalReason lift(RustBuffer buffer) {
    return FfiConverterRemovalReason.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(RemovalReason input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(RemovalReason _value) {
    return 4;
  }

  static int write(RemovalReason value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

class FfiConverterDuration {
  static void _checkNonNegative(Duration value) {
    if (value.isNegative) {
      throw ArgumentError.value(
        value,
        "value",
        "Duration must not be negative",
      );
    }
  }

  static Duration lift(RustBuffer buf) {
    return FfiConverterDuration.read(buf.asUint8List()).value;
  }

  static RustBuffer lower(Duration value) {
    final buf = Uint8List(allocationSize(value));
    write(value, buf);
    return toRustBuffer(buf);
  }

  static LiftRetVal<Duration> read(Uint8List buf) {
    final bytes = buf.buffer.asByteData(buf.offsetInBytes, 12);
    final seconds = bytes.getUint64(0);
    final nanos = bytes.getUint32(8);
    if (nanos >= 1000000000) {
      throw FormatException("Invalid duration nanoseconds");
    }
    final micros = nanos ~/ 1000;
    const maxSeconds = 9223372036854;
    const maxRemainderMicros = 775807;
    if (seconds < 0 ||
        seconds > maxSeconds ||
        (seconds == maxSeconds && micros > maxRemainderMicros)) {
      throw RangeError("Duration outside Dart microsecond range");
    }
    return LiftRetVal(Duration(seconds: seconds, microseconds: micros), 12);
  }

  static int allocationSize([Duration value = const Duration()]) {
    _checkNonNegative(value);
    return 12;
  }

  static int write(Duration value, Uint8List buf) {
    _checkNonNegative(value);
    final bytes = buf.buffer.asByteData(buf.offsetInBytes, 12);
    bytes.setUint64(0, value.inSeconds);
    final ms = (value.inMicroseconds - (value.inSeconds * 1000000)) * 1000;
    bytes.setUint32(8, ms.toInt());
    return 12;
  }
}

class FfiConverterOptionalDuration {
  static Duration? lift(RustBuffer buf) {
    return FfiConverterOptionalDuration.read(buf.asUint8List()).value;
  }

  static LiftRetVal<Duration?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterDuration.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<Duration?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([Duration? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterDuration.allocationSize(value) + 1;
  }

  static RustBuffer lower(Duration? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalDuration.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalDuration.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(Duration? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterDuration.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterOptionalUInt64 {
  static int? lift(RustBuffer buf) {
    return FfiConverterOptionalUInt64.read(buf.asUint8List()).value;
  }

  static LiftRetVal<int?> read(Uint8List buf) {
    if (ByteData.view(buf.buffer, buf.offsetInBytes).getInt8(0) == 0) {
      return LiftRetVal(null, 1);
    }
    final result = FfiConverterUInt64.read(
      Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
    );
    return LiftRetVal<int?>(result.value, result.bytesRead + 1);
  }

  static int allocationSize([int? value]) {
    if (value == null) {
      return 1;
    }
    return FfiConverterUInt64.allocationSize(value) + 1;
  }

  static RustBuffer lower(int? value) {
    if (value == null) {
      return toRustBuffer(Uint8List.fromList([0]));
    }
    final length = FfiConverterOptionalUInt64.allocationSize(value);
    final buf = Uint8List(length);
    FfiConverterOptionalUInt64.write(value, buf);
    return toRustBuffer(buf);
  }

  static int write(int? value, Uint8List buf) {
    if (value == null) {
      buf[0] = 0;
      return 1;
    }
    buf[0] = 1;
    return FfiConverterUInt64.write(
          value,
          Uint8List.view(buf.buffer, buf.offsetInBytes + 1),
        ) +
        1;
  }
}

class FfiConverterUInt64 {
  static int lift(int value) => value;
  static LiftRetVal<int> read(Uint8List buf) {
    return LiftRetVal(buf.buffer.asByteData(buf.offsetInBytes).getUint64(0), 8);
  }

  static int lower(int value) {
    if (value < 0) {
      throw ArgumentError("Value out of range for u64: " + value.toString());
    }
    return value;
  }

  static int allocationSize([int value = 0]) {
    return 8;
  }

  static int write(int value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setUint64(0, lower(value));
    return 8;
  }
}

const _uniffiAssetId = "package:keepr_matrix/uniffi:matrix_sdk_ffi";
@Native<
  Void Function(
    Pointer<Void>,
    Pointer<NativeFunction<UniffiRustFutureContinuationCallback>>,
    Pointer<Void>,
  )
>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_poll_u8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_u8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_u8(Pointer<Void> handle);

@Native<Uint8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_u8(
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
external void ffi_matrix_sdk_base_rust_future_poll_i8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_i8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_i8(Pointer<Void> handle);

@Native<Int8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_i8(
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
external void ffi_matrix_sdk_base_rust_future_poll_u16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_u16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_u16(Pointer<Void> handle);

@Native<Uint16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_u16(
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
external void ffi_matrix_sdk_base_rust_future_poll_i16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_i16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_i16(Pointer<Void> handle);

@Native<Int16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_i16(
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
external void ffi_matrix_sdk_base_rust_future_poll_u32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_u32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_u32(Pointer<Void> handle);

@Native<Uint32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_u32(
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
external void ffi_matrix_sdk_base_rust_future_poll_i32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_i32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_i32(Pointer<Void> handle);

@Native<Int32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_i32(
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
external void ffi_matrix_sdk_base_rust_future_poll_u64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_u64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_u64(Pointer<Void> handle);

@Native<Uint64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_u64(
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
external void ffi_matrix_sdk_base_rust_future_poll_i64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_i64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_i64(Pointer<Void> handle);

@Native<Int64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_base_rust_future_complete_i64(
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
external void ffi_matrix_sdk_base_rust_future_poll_f32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_f32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_f32(Pointer<Void> handle);

@Native<Float Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_base_rust_future_complete_f32(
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
external void ffi_matrix_sdk_base_rust_future_poll_f64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_f64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_f64(Pointer<Void> handle);

@Native<Double Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_base_rust_future_complete_f64(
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
external void ffi_matrix_sdk_base_rust_future_poll_rust_buffer(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_rust_buffer(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_rust_buffer(
  Pointer<Void> handle,
);

@Native<RustBuffer Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer ffi_matrix_sdk_base_rust_future_complete_rust_buffer(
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
external void ffi_matrix_sdk_base_rust_future_poll_void(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_cancel_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_base_rust_future_free_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void ffi_matrix_sdk_base_rust_future_complete_void(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint32 Function()>(assetId: _uniffiAssetId)
external int ffi_matrix_sdk_base_uniffi_contract_version();

void _checkApiVersion() {
  final bindingsVersion = 30;
  final scaffoldingVersion = ffi_matrix_sdk_base_uniffi_contract_version();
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
