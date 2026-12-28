// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_online.dart';
import 'package:vibe/vibe/vibe_connection.dart'
    show vibeDotGreen, vibeDotOrange;

/// Follows whether someone is online while it's on the screen.
class CoreOnlineBuilder extends StatefulWidget {
  final CoreAccount account;

  /// Nobody (a group): never online.
  final String? person;
  final Widget Function(BuildContext context, CorePresence? presence) builder;
  const CoreOnlineBuilder({
    required this.account,
    required this.person,
    required this.builder,
    super.key,
  });

  @override
  State<CoreOnlineBuilder> createState() => _CoreOnlineBuilderState();
}

class _CoreOnlineBuilderState extends State<CoreOnlineBuilder> {
  // kept: the account may be closed by the time this goes
  late CoreOnline _online = widget.account.online;
  StreamSubscription<void>? _heard;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(CoreOnlineBuilder old) {
    super.didUpdateWidget(old);
    if (old.person == widget.person && old.account == widget.account) return;
    _stop(old.person);
    _online = widget.account.online;
    _start();
  }

  @override
  void dispose() {
    _stop(widget.person);
    super.dispose();
  }

  void _start() {
    final who = widget.person;
    if (who == null) return;
    _online.show(who);
    _heard = _online.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _stop(String? who) {
    _heard?.cancel();
    _heard = null;
    if (who != null) _online.leave(who);
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    widget.person == null ? null : _online.of(widget.person!),
  );
}

/// The dot on someone's picture while they're online. [ring] is the colour
/// behind the picture.
class CoreOnlineDot extends StatelessWidget {
  final CoreAccount account;
  final String? person;
  final Color ring;
  final Widget child;
  const CoreOnlineDot({
    required this.account,
    required this.person,
    required this.ring,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) => person == null
      ? child
      : Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            Positioned(
              right: -3,
              bottom: -3,
              child: CoreOnlineBuilder(
                account: account,
                person: person,
                builder: (context, p) => p == null || !(p.online || p.away)
                    ? const SizedBox.shrink()
                    : Semantics(
                        label: p.online ? 'Online' : 'Away',
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: p.online ? vibeDotGreen : vibeDotOrange,
                            shape: BoxShape.circle,
                            border: Border.all(color: ring, width: 3),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        );
}
