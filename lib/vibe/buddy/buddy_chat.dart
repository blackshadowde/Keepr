// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/vibe_effects.dart';

enum BuddyNews { message, photo, checkIn, reaction, deletion, call, other }

/// Something in a chat, as far as Bujji cares.
class BuddyEvent {
  final String id;
  final BuddyNews what;
  final bool mine;
  final DateTime time;

  /// A message's words, or a reaction's emoji.
  final String text;

  /// The message a reaction is on, or what was deleted.
  final String? about;
  const BuddyEvent({
    required this.id,
    required this.what,
    required this.mine,
    required this.time,
    this.text = '',
    this.about,
  });

  bool get isMessage =>
      what == BuddyNews.message ||
      what == BuddyNews.photo ||
      what == BuddyNews.checkIn;
}

/// The chat Bujji is in: what it can see there and ask of it. Each engine
/// has its own.
abstract class BuddyChat {
  String get id;

  /// Whose chat it is, as shown to you.
  String name(BuildContext context);
  bool get direct;

  /// The text box, and what tells that the chat scrolled.
  TextEditingController get words;
  Listenable get scroll;

  bool get editing;
  bool get answering;
  bool get searching;

  /// The newest first.
  Iterable<BuddyEvent> get messages;

  /// What happens from now on.
  Stream<BuddyEvent> get events;

  /// In a direct chat: they begin or stop writing, and they come online.
  Stream<bool> get writing;
  Stream<void> get came;

  /// New messages get the quantum-safe layer.
  Future<bool> sealed();
  Future<bool> isMine(String id);
  Future<void> goTo(String id);
  void sendWith(VibeEffect effect);
  Future<void> later(BuildContext context);
  Future<void> remind(DateTime at, String who);

  /// Lets the other side see your Bujji.
  void share(Color color) {}

  /// Someone's device here isn't confirmed: where to look at that.
  Future<VoidCallback?> unverified(BuildContext context) async => null;

  /// The voice message that's playing or paused, and whether it plays.
  ValueNotifier<String?>? voice(BuildContext context);
  Stream<bool>? playing(BuildContext context);
}
