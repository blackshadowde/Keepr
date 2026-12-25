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
import "ruma_events.dart";

enum RoomListFilterCategory { group, people }

class FfiConverterRoomListFilterCategory {
  static LiftRetVal<RoomListFilterCategory> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(RoomListFilterCategory.group, 4);
      case 2:
        return LiftRetVal(RoomListFilterCategory.people, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RoomListFilterCategory lift(RustBuffer buffer) {
    return FfiConverterRoomListFilterCategory.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(RoomListFilterCategory input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(RoomListFilterCategory _value) {
    return 4;
  }

  static int write(RoomListFilterCategory value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum RoomListFilterReadReceipts { mentions, notifications, messages }

class FfiConverterRoomListFilterReadReceipts {
  static LiftRetVal<RoomListFilterReadReceipts> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(RoomListFilterReadReceipts.mentions, 4);
      case 2:
        return LiftRetVal(RoomListFilterReadReceipts.notifications, 4);
      case 3:
        return LiftRetVal(RoomListFilterReadReceipts.messages, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RoomListFilterReadReceipts lift(RustBuffer buffer) {
    return FfiConverterRoomListFilterReadReceipts.read(buffer.asUint8List())
        .value;
  }

  static RustBuffer lower(RoomListFilterReadReceipts input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(RoomListFilterReadReceipts _value) {
    return 4;
  }

  static int write(RoomListFilterReadReceipts value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

abstract class SpaceRoomListPaginationState {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterSpaceRoomListPaginationState {
  static SpaceRoomListPaginationState lift(RustBuffer buffer) {
    return FfiConverterSpaceRoomListPaginationState.read(buffer.asUint8List())
        .value;
  }

  static LiftRetVal<SpaceRoomListPaginationState> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = IdleSpaceRoomListPaginationState.read(subview);
        return LiftRetVal<SpaceRoomListPaginationState>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = LoadingSpaceRoomListPaginationState.read(subview);
        return LiftRetVal<SpaceRoomListPaginationState>(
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

  static RustBuffer lower(SpaceRoomListPaginationState value) {
    return value.lower();
  }

  static int allocationSize(SpaceRoomListPaginationState value) {
    return value.allocationSize();
  }

  static int write(SpaceRoomListPaginationState value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class IdleSpaceRoomListPaginationState extends SpaceRoomListPaginationState {
  final bool endReached;
  IdleSpaceRoomListPaginationState(bool this.endReached);
  IdleSpaceRoomListPaginationState._(bool this.endReached);
  static LiftRetVal<IdleSpaceRoomListPaginationState> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final endReached_lifted = FfiConverterBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final endReached = endReached_lifted.value;
    new_offset += endReached_lifted.bytesRead;
    return LiftRetVal(
      IdleSpaceRoomListPaginationState._(endReached),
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
    return FfiConverterBool.allocationSize(endReached) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 1);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterBool.write(
      endReached,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

class LoadingSpaceRoomListPaginationState extends SpaceRoomListPaginationState {
  LoadingSpaceRoomListPaginationState();
  LoadingSpaceRoomListPaginationState._();
  static LiftRetVal<LoadingSpaceRoomListPaginationState> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(LoadingSpaceRoomListPaginationState._(), new_offset);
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

abstract class TimelineEventFocusThreadMode {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterTimelineEventFocusThreadMode {
  static TimelineEventFocusThreadMode lift(RustBuffer buffer) {
    return FfiConverterTimelineEventFocusThreadMode.read(buffer.asUint8List())
        .value;
  }

  static LiftRetVal<TimelineEventFocusThreadMode> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = ForceThreadTimelineEventFocusThreadMode.read(subview);
        return LiftRetVal<TimelineEventFocusThreadMode>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = AutomaticTimelineEventFocusThreadMode.read(subview);
        return LiftRetVal<TimelineEventFocusThreadMode>(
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

  static RustBuffer lower(TimelineEventFocusThreadMode value) {
    return value.lower();
  }

  static int allocationSize(TimelineEventFocusThreadMode value) {
    return value.allocationSize();
  }

  static int write(TimelineEventFocusThreadMode value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class ForceThreadTimelineEventFocusThreadMode
    extends TimelineEventFocusThreadMode {
  ForceThreadTimelineEventFocusThreadMode();
  ForceThreadTimelineEventFocusThreadMode._();
  static LiftRetVal<ForceThreadTimelineEventFocusThreadMode> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ForceThreadTimelineEventFocusThreadMode._(), new_offset);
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

class AutomaticTimelineEventFocusThreadMode
    extends TimelineEventFocusThreadMode {
  final bool hideThreadedEvents;
  AutomaticTimelineEventFocusThreadMode(bool this.hideThreadedEvents);
  AutomaticTimelineEventFocusThreadMode._(bool this.hideThreadedEvents);
  static LiftRetVal<AutomaticTimelineEventFocusThreadMode> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final hideThreadedEvents_lifted = FfiConverterBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final hideThreadedEvents = hideThreadedEvents_lifted.value;
    new_offset += hideThreadedEvents_lifted.bytesRead;
    return LiftRetVal(
      AutomaticTimelineEventFocusThreadMode._(hideThreadedEvents),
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
    return FfiConverterBool.allocationSize(hideThreadedEvents) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 2);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterBool.write(
      hideThreadedEvents,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

enum TimelineReadReceiptTracking { allEvents, messageLikeEvents, disabled }

class FfiConverterTimelineReadReceiptTracking {
  static LiftRetVal<TimelineReadReceiptTracking> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(TimelineReadReceiptTracking.allEvents, 4);
      case 2:
        return LiftRetVal(TimelineReadReceiptTracking.messageLikeEvents, 4);
      case 3:
        return LiftRetVal(TimelineReadReceiptTracking.disabled, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static TimelineReadReceiptTracking lift(RustBuffer buffer) {
    return FfiConverterTimelineReadReceiptTracking.read(buffer.asUint8List())
        .value;
  }

  static RustBuffer lower(TimelineReadReceiptTracking input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(TimelineReadReceiptTracking _value) {
    return 4;
  }

  static int write(TimelineReadReceiptTracking value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum MembershipChangeFilter { any, join, leave, invite, ban, knock }

class FfiConverterMembershipChangeFilter {
  static LiftRetVal<MembershipChangeFilter> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(MembershipChangeFilter.any, 4);
      case 2:
        return LiftRetVal(MembershipChangeFilter.join, 4);
      case 3:
        return LiftRetVal(MembershipChangeFilter.leave, 4);
      case 4:
        return LiftRetVal(MembershipChangeFilter.invite, 4);
      case 5:
        return LiftRetVal(MembershipChangeFilter.ban, 4);
      case 6:
        return LiftRetVal(MembershipChangeFilter.knock, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static MembershipChangeFilter lift(RustBuffer buffer) {
    return FfiConverterMembershipChangeFilter.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(MembershipChangeFilter input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(MembershipChangeFilter _value) {
    return 4;
  }

  static int write(MembershipChangeFilter value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

abstract class TimelineEventCondition {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterTimelineEventCondition {
  static TimelineEventCondition lift(RustBuffer buffer) {
    return FfiConverterTimelineEventCondition.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<TimelineEventCondition> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = EventTypeTimelineEventCondition.read(subview);
        return LiftRetVal<TimelineEventCondition>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = MembershipChangeTimelineEventCondition.read(subview);
        return LiftRetVal<TimelineEventCondition>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 3:
        final lifted = ProfileChangeTimelineEventCondition.read(subview);
        return LiftRetVal<TimelineEventCondition>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 4:
        final lifted = AnyCustomMessageLikeEventTimelineEventCondition.read(
          subview,
        );
        return LiftRetVal<TimelineEventCondition>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 5:
        final lifted = AnyCustomStateEventTimelineEventCondition.read(subview);
        return LiftRetVal<TimelineEventCondition>(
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

  static RustBuffer lower(TimelineEventCondition value) {
    return value.lower();
  }

  static int allocationSize(TimelineEventCondition value) {
    return value.allocationSize();
  }

  static int write(TimelineEventCondition value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class EventTypeTimelineEventCondition extends TimelineEventCondition {
  final TimelineEventType v0;
  EventTypeTimelineEventCondition(TimelineEventType this.v0);
  EventTypeTimelineEventCondition._(TimelineEventType this.v0);
  static LiftRetVal<EventTypeTimelineEventCondition> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterTimelineEventType.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(EventTypeTimelineEventCondition._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterTimelineEventType.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 1);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterTimelineEventType.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

class MembershipChangeTimelineEventCondition extends TimelineEventCondition {
  final MembershipChangeFilter v0;
  MembershipChangeTimelineEventCondition(MembershipChangeFilter this.v0);
  MembershipChangeTimelineEventCondition._(MembershipChangeFilter this.v0);
  static LiftRetVal<MembershipChangeTimelineEventCondition> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterMembershipChangeFilter.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(MembershipChangeTimelineEventCondition._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterMembershipChangeFilter.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 2);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterMembershipChangeFilter.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

class ProfileChangeTimelineEventCondition extends TimelineEventCondition {
  ProfileChangeTimelineEventCondition();
  ProfileChangeTimelineEventCondition._();
  static LiftRetVal<ProfileChangeTimelineEventCondition> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(ProfileChangeTimelineEventCondition._(), new_offset);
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

class AnyCustomMessageLikeEventTimelineEventCondition
    extends TimelineEventCondition {
  AnyCustomMessageLikeEventTimelineEventCondition();
  AnyCustomMessageLikeEventTimelineEventCondition._();
  static LiftRetVal<AnyCustomMessageLikeEventTimelineEventCondition> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      AnyCustomMessageLikeEventTimelineEventCondition._(),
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

class AnyCustomStateEventTimelineEventCondition extends TimelineEventCondition {
  AnyCustomStateEventTimelineEventCondition();
  AnyCustomStateEventTimelineEventCondition._();
  static LiftRetVal<AnyCustomStateEventTimelineEventCondition> read(
    Uint8List buf,
  ) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(
      AnyCustomStateEventTimelineEventCondition._(),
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

abstract class TimelineEventFilter {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterTimelineEventFilter {
  static TimelineEventFilter lift(RustBuffer buffer) {
    return FfiConverterTimelineEventFilter.read(buffer.asUint8List()).value;
  }

  static LiftRetVal<TimelineEventFilter> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = IncludeTimelineEventFilter.read(subview);
        return LiftRetVal<TimelineEventFilter>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = ExcludeTimelineEventFilter.read(subview);
        return LiftRetVal<TimelineEventFilter>(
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

  static RustBuffer lower(TimelineEventFilter value) {
    return value.lower();
  }

  static int allocationSize(TimelineEventFilter value) {
    return value.allocationSize();
  }

  static int write(TimelineEventFilter value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class IncludeTimelineEventFilter extends TimelineEventFilter {
  final List<TimelineEventCondition> v0;
  IncludeTimelineEventFilter(List<TimelineEventCondition> this.v0);
  IncludeTimelineEventFilter._(List<TimelineEventCondition> this.v0);
  static LiftRetVal<IncludeTimelineEventFilter> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterSequenceTimelineEventCondition.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(IncludeTimelineEventFilter._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterSequenceTimelineEventCondition.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 1);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterSequenceTimelineEventCondition.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

class ExcludeTimelineEventFilter extends TimelineEventFilter {
  final List<TimelineEventCondition> v0;
  ExcludeTimelineEventFilter(List<TimelineEventCondition> this.v0);
  ExcludeTimelineEventFilter._(List<TimelineEventCondition> this.v0);
  static LiftRetVal<ExcludeTimelineEventFilter> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final v0_lifted = FfiConverterSequenceTimelineEventCondition.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final v0 = v0_lifted.value;
    new_offset += v0_lifted.bytesRead;
    return LiftRetVal(ExcludeTimelineEventFilter._(v0), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterSequenceTimelineEventCondition.allocationSize(v0) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 2);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterSequenceTimelineEventCondition.write(
      v0,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

enum EventItemOrigin { local, sync_, pagination, cache }

class FfiConverterEventItemOrigin {
  static LiftRetVal<EventItemOrigin> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(EventItemOrigin.local, 4);
      case 2:
        return LiftRetVal(EventItemOrigin.sync_, 4);
      case 3:
        return LiftRetVal(EventItemOrigin.pagination, 4);
      case 4:
        return LiftRetVal(EventItemOrigin.cache, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static EventItemOrigin lift(RustBuffer buffer) {
    return FfiConverterEventItemOrigin.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(EventItemOrigin input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(EventItemOrigin _value) {
    return 4;
  }

  static int write(EventItemOrigin value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum TimelineEventShieldStateCode {
  authenticityNotGuaranteed,
  unknownDevice,
  unsignedDevice,
  unverifiedIdentity,
  verificationViolation,
  mismatchedSender,
  sentInClear,
}

class FfiConverterTimelineEventShieldStateCode {
  static LiftRetVal<TimelineEventShieldStateCode> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(
          TimelineEventShieldStateCode.authenticityNotGuaranteed,
          4,
        );
      case 2:
        return LiftRetVal(TimelineEventShieldStateCode.unknownDevice, 4);
      case 3:
        return LiftRetVal(TimelineEventShieldStateCode.unsignedDevice, 4);
      case 4:
        return LiftRetVal(TimelineEventShieldStateCode.unverifiedIdentity, 4);
      case 5:
        return LiftRetVal(
          TimelineEventShieldStateCode.verificationViolation,
          4,
        );
      case 6:
        return LiftRetVal(TimelineEventShieldStateCode.mismatchedSender, 4);
      case 7:
        return LiftRetVal(TimelineEventShieldStateCode.sentInClear, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static TimelineEventShieldStateCode lift(RustBuffer buffer) {
    return FfiConverterTimelineEventShieldStateCode.read(buffer.asUint8List())
        .value;
  }

  static RustBuffer lower(TimelineEventShieldStateCode input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(TimelineEventShieldStateCode _value) {
    return 4;
  }

  static int write(TimelineEventShieldStateCode value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum RoomPinnedEventsChange { added, removed, changed }

class FfiConverterRoomPinnedEventsChange {
  static LiftRetVal<RoomPinnedEventsChange> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(RoomPinnedEventsChange.added, 4);
      case 2:
        return LiftRetVal(RoomPinnedEventsChange.removed, 4);
      case 3:
        return LiftRetVal(RoomPinnedEventsChange.changed, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static RoomPinnedEventsChange lift(RustBuffer buffer) {
    return FfiConverterRoomPinnedEventsChange.read(buffer.asUint8List()).value;
  }

  static RustBuffer lower(RoomPinnedEventsChange input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(RoomPinnedEventsChange _value) {
    return 4;
  }

  static int write(RoomPinnedEventsChange value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

enum LatestEventValueLocalState { isSending, hasBeenSent, cannotBeSent }

class FfiConverterLatestEventValueLocalState {
  static LiftRetVal<LatestEventValueLocalState> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    switch (index) {
      case 1:
        return LiftRetVal(LatestEventValueLocalState.isSending, 4);
      case 2:
        return LiftRetVal(LatestEventValueLocalState.hasBeenSent, 4);
      case 3:
        return LiftRetVal(LatestEventValueLocalState.cannotBeSent, 4);
      default:
        throw UniffiInternalError(
          UniffiInternalError.unexpectedEnumCase,
          "Unable to determine enum variant",
        );
    }
  }

  static LatestEventValueLocalState lift(RustBuffer buffer) {
    return FfiConverterLatestEventValueLocalState.read(buffer.asUint8List())
        .value;
  }

  static RustBuffer lower(LatestEventValueLocalState input) {
    return toRustBuffer(createUint8ListFromInt(input.index + 1));
  }

  static int allocationSize(LatestEventValueLocalState _value) {
    return 4;
  }

  static int write(LatestEventValueLocalState value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.index + 1);
    return 4;
  }
}

abstract class ThreadListPaginationState {
  RustBuffer lower();
  int allocationSize();
  int write(Uint8List buf);
}

class FfiConverterThreadListPaginationState {
  static ThreadListPaginationState lift(RustBuffer buffer) {
    return FfiConverterThreadListPaginationState.read(buffer.asUint8List())
        .value;
  }

  static LiftRetVal<ThreadListPaginationState> read(Uint8List buf) {
    final index = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    final subview = Uint8List.view(buf.buffer, buf.offsetInBytes + 4);
    switch (index) {
      case 1:
        final lifted = IdleThreadListPaginationState.read(subview);
        return LiftRetVal<ThreadListPaginationState>(
          lifted.value,
          lifted.bytesRead - subview.offsetInBytes + 4,
        );
      case 2:
        final lifted = LoadingThreadListPaginationState.read(subview);
        return LiftRetVal<ThreadListPaginationState>(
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

  static RustBuffer lower(ThreadListPaginationState value) {
    return value.lower();
  }

  static int allocationSize(ThreadListPaginationState value) {
    return value.allocationSize();
  }

  static int write(ThreadListPaginationState value, Uint8List buf) {
    return value.write(buf) - buf.offsetInBytes;
  }
}

class IdleThreadListPaginationState extends ThreadListPaginationState {
  final bool endReached;
  IdleThreadListPaginationState(bool this.endReached);
  IdleThreadListPaginationState._(bool this.endReached);
  static LiftRetVal<IdleThreadListPaginationState> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    final endReached_lifted = FfiConverterBool.read(
      Uint8List.view(buf.buffer, new_offset),
    );
    final endReached = endReached_lifted.value;
    new_offset += endReached_lifted.bytesRead;
    return LiftRetVal(IdleThreadListPaginationState._(endReached), new_offset);
  }

  @override
  RustBuffer lower() {
    final buf = Uint8List(allocationSize());
    write(buf);
    return toRustBuffer(buf);
  }

  @override
  int allocationSize() {
    return FfiConverterBool.allocationSize(endReached) + 4;
  }

  @override
  int write(Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, 1);
    int new_offset = buf.offsetInBytes + 4;
    new_offset += FfiConverterBool.write(
      endReached,
      Uint8List.view(buf.buffer, new_offset),
    );
    return new_offset;
  }
}

class LoadingThreadListPaginationState extends ThreadListPaginationState {
  LoadingThreadListPaginationState();
  LoadingThreadListPaginationState._();
  static LiftRetVal<LoadingThreadListPaginationState> read(Uint8List buf) {
    int new_offset = buf.offsetInBytes;
    return LiftRetVal(LoadingThreadListPaginationState._(), new_offset);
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

class FfiConverterSequenceTimelineEventCondition {
  static List<TimelineEventCondition> lift(RustBuffer buf) {
    return FfiConverterSequenceTimelineEventCondition.read(buf.asUint8List())
        .value;
  }

  static LiftRetVal<List<TimelineEventCondition>> read(Uint8List buf) {
    List<TimelineEventCondition> res = [];
    final length = buf.buffer.asByteData(buf.offsetInBytes).getInt32(0);
    int offset = buf.offsetInBytes + 4;
    for (var i = 0; i < length; i++) {
      final ret = FfiConverterTimelineEventCondition.read(
        Uint8List.view(buf.buffer, offset),
      );
      offset += ret.bytesRead;
      res.add(ret.value);
    }
    return LiftRetVal(res, offset - buf.offsetInBytes);
  }

  static int write(List<TimelineEventCondition> value, Uint8List buf) {
    buf.buffer.asByteData(buf.offsetInBytes).setInt32(0, value.length);
    int offset = buf.offsetInBytes + 4;
    for (var i = 0; i < value.length; i++) {
      offset += FfiConverterTimelineEventCondition.write(
        value[i],
        Uint8List.view(buf.buffer, offset),
      );
    }
    return offset - buf.offsetInBytes;
  }

  static int allocationSize(List<TimelineEventCondition> value) {
    return value
            .map((l) => FfiConverterTimelineEventCondition.allocationSize(l))
            .fold(0, (a, b) => a + b) +
        4;
  }

  static RustBuffer lower(List<TimelineEventCondition> value) {
    final buf = Uint8List(allocationSize(value));
    write(value, buf);
    return toRustBuffer(buf);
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
external void ffi_matrix_sdk_ui_rust_future_poll_u8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_u8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_u8(Pointer<Void> handle);

@Native<Uint8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_u8(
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
external void ffi_matrix_sdk_ui_rust_future_poll_i8(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_i8(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_i8(Pointer<Void> handle);

@Native<Int8 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_i8(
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
external void ffi_matrix_sdk_ui_rust_future_poll_u16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_u16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_u16(Pointer<Void> handle);

@Native<Uint16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_u16(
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
external void ffi_matrix_sdk_ui_rust_future_poll_i16(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_i16(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_i16(Pointer<Void> handle);

@Native<Int16 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_i16(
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
external void ffi_matrix_sdk_ui_rust_future_poll_u32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_u32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_u32(Pointer<Void> handle);

@Native<Uint32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_u32(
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
external void ffi_matrix_sdk_ui_rust_future_poll_i32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_i32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_i32(Pointer<Void> handle);

@Native<Int32 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_i32(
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
external void ffi_matrix_sdk_ui_rust_future_poll_u64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_u64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_u64(Pointer<Void> handle);

@Native<Uint64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_u64(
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
external void ffi_matrix_sdk_ui_rust_future_poll_i64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_i64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_i64(Pointer<Void> handle);

@Native<Int64 Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external int ffi_matrix_sdk_ui_rust_future_complete_i64(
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
external void ffi_matrix_sdk_ui_rust_future_poll_f32(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_f32(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_f32(Pointer<Void> handle);

@Native<Float Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_ui_rust_future_complete_f32(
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
external void ffi_matrix_sdk_ui_rust_future_poll_f64(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_f64(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_f64(Pointer<Void> handle);

@Native<Double Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external double ffi_matrix_sdk_ui_rust_future_complete_f64(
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
external void ffi_matrix_sdk_ui_rust_future_poll_rust_buffer(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_rust_buffer(
  Pointer<Void> handle,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_rust_buffer(
  Pointer<Void> handle,
);

@Native<RustBuffer Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external RustBuffer ffi_matrix_sdk_ui_rust_future_complete_rust_buffer(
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
external void ffi_matrix_sdk_ui_rust_future_poll_void(
  Pointer<Void> handle,
  Pointer<NativeFunction<UniffiRustFutureContinuationCallback>> callback,
  Pointer<Void> callback_data,
);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_cancel_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>)>(assetId: _uniffiAssetId)
external void ffi_matrix_sdk_ui_rust_future_free_void(Pointer<Void> handle);

@Native<Void Function(Pointer<Void>, Pointer<RustCallStatus>)>(
  assetId: _uniffiAssetId,
)
external void ffi_matrix_sdk_ui_rust_future_complete_void(
  Pointer<Void> handle,
  Pointer<RustCallStatus> uniffiStatus,
);

@Native<Uint32 Function()>(assetId: _uniffiAssetId)
external int ffi_matrix_sdk_ui_uniffi_contract_version();

void _checkApiVersion() {
  final bindingsVersion = 30;
  final scaffoldingVersion = ffi_matrix_sdk_ui_uniffi_contract_version();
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
