// SPDX-License-Identifier: AGPL-3.0-or-later

// The tablet layout: the chats stay on the left, what you open is on the
// right. On a phone it's only the home, and pages open over it as always.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/home/core_start.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// Opens a page: on the right of a tablet, over everything on a phone. A
/// chat or a space has an [id], and its row is marked while it's open.
/// Only a chat ([full]) uses the whole width there.
void openCorePage(
  BuildContext context,
  WidgetBuilder page, {
  String? id,
  bool full = false,
}) {
  final panes = CorePanes.of(context);
  if (panes != null && panes._takes(context, id)) {
    return panes._show(page, id, full);
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: panes == null || full ? page : (c) => _Fitted(page(c)),
    ),
  );
}

class CorePanes extends StatefulWidget {
  final CoreAccount account;
  final Widget home;
  const CorePanes({required this.account, required this.home, super.key});

  static CorePanesState? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Scope>()?.panes;

  /// Space between the panes, and round them.
  static const gap = 10.0;
  static const corner = 28.0;

  /// How the ids of the settings' pages begin.
  static const settings = 'settings/';

  @override
  State<CorePanes> createState() => CorePanesState();
}

class CorePanesState extends State<CorePanes> {
  static const _base = 'keepr-right';
  final _nav = GlobalKey<NavigatorState>();
  final _homeKey = GlobalKey();
  Route<void>? _open;
  String? _id;
  bool _wide = false;

  // a phone never builds the right side
  bool _used = false;

  /// Closes what lies over the chat; while it's set the list is dimmed too.
  final _cover = ValueNotifier<VoidCallback?>(null);

  /// Two panes beside each other right now.
  bool get wide => _wide;

  /// The chat or space on the right.
  String? get picked => _wide ? _id : null;

  /// Something is open on the right.
  bool get busy => _open != null;

  /// The page the list opened itself: it needs no Back beside the list.
  bool first(BuildContext context) =>
      _wide && ModalRoute.of(context)?.settings.name == _base;

  void cover(VoidCallback? close) => _cover.value = close;

  /// The settings go: their page on the right goes with them.
  void shutSettings() {
    if (_id?.startsWith(CorePanes.settings) ?? false) {
      _nav.currentState?.popUntil((r) => r.isFirst);
    }
  }

  /// From the list everything opens anew on the right. From a page there it
  /// goes over that page, except that a chat takes the place of the + page.
  bool _takes(BuildContext context, String? id) {
    final right = _nav.currentState;
    if (right == null) return false;
    if (!identical(Navigator.of(context), right)) return _wide;
    return !right.canPop() || (_id == null && id != null);
  }

  void _show(WidgetBuilder page, String? id, bool full) {
    if (id != null && id == _id && _nav.currentState?.canPop() == true) {
      // already there: only what lies over it goes
      return _nav.currentState!.popUntil((r) => r.settings.name == _base);
    }
    final route = PageRouteBuilder<void>(
      settings: const RouteSettings(name: _base),
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (c, _, _) => full
          ? page(c)
          : VibeNoBack(
              on:
                  (id?.startsWith(CorePanes.settings) ?? false) &&
                  (CorePanes.of(c)?.wide ?? false),
              child: _Fitted(page(c)),
            ),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: child,
      ),
    );
    _cover.value = null;
    setState(() {
      _open = route;
      _id = id;
    });
    unawaited(
      route.popped.whenComplete(() {
        if (!mounted || !identical(_open, route)) return;
        setState(() => _open = _id = null);
      }),
    );
    unawaited(
      _nav.currentState!.pushAndRemoveUntil(route, (r) => r.isFirst),
    );
  }

  @override
  void dispose() {
    _cover.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      _wide = w >= 700 && h >= 560;
      _used |= _wide;
      final wide = _wide;
      final list = !wide
          ? w
          : w >= 1000
          ? 360.0
          : 290.0;
      final mq = MediaQuery.of(context);
      final safe = mq.viewPadding;
      const gap = CorePanes.gap;
      final edge = wide
          ? EdgeInsets.fromLTRB(
              gap / 2,
              math.max(gap, safe.top),
              gap + safe.right,
              math.max(gap, safe.bottom),
            )
          : EdgeInsets.zero;
      final right = w - (wide ? list + safe.left : 0) - edge.horizontal;
      return _Scope(
        panes: this,
        wide: wide,
        picked: picked,
        child: ColoredBox(
          color: VibeLight.page(
            context,
            Theme.of(context).colorScheme.surfaceContainerLowest,
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: wide ? list + safe.left : w,
                child: MediaQuery.removePadding(
                  context: context,
                  removeRight: wide,
                  child: KeyedSubtree(key: _homeKey, child: widget.home),
                ),
              ),
              if (_used) ...[
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: wide ? list + safe.left : 0,
                  child: ValueListenableBuilder(
                    valueListenable: _cover,
                    builder: (context, close, _) => IgnorePointer(
                      ignoring: close == null,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: close,
                        child: AnimatedOpacity(
                          opacity: close == null ? 0 : 1,
                          duration: const Duration(milliseconds: 240),
                          child: const ColoredBox(color: Colors.black54),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: wide ? list + safe.left : 0,
                  top: 0,
                  bottom: 0,
                  right: 0,
                  child: Offstage(
                    // the window got narrow with nothing open
                    offstage: !wide && _open == null,
                    child: Padding(
                      padding: edge,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          wide ? CorePanes.corner : 0,
                        ),
                        child: MediaQuery(
                          // pages there measure themselves by their pane
                          data: wide
                              ? mq.copyWith(
                                  size: Size(right, h - edge.vertical),
                                  padding: EdgeInsets.zero,
                                  viewPadding: EdgeInsets.zero,
                                  viewInsets: EdgeInsets.only(
                                    bottom: math.max(
                                      0,
                                      mq.viewInsets.bottom - edge.bottom,
                                    ),
                                  ),
                                )
                              : mq,
                          child: NavigatorPopHandler<Object?>(
                            onPopWithResult: (_) =>
                                _nav.currentState?.maybePop(),
                            child: Navigator(
                              key: _nav,
                              onGenerateRoute: (_) => PageRouteBuilder<void>(
                                pageBuilder: (_, _, _) =>
                                    VibePageLight(
                                      child: _Nothing(widget.account),
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _Scope extends InheritedWidget {
  final CorePanesState panes;
  final bool wide;
  final String? picked;
  const _Scope({
    required this.panes,
    required this.wide,
    required this.picked,
    required super.child,
  });

  @override
  bool updateShouldNotify(_Scope old) =>
      wide != old.wide || picked != old.picked;
}

/// A page made for a phone keeps a comfortable width.
class _Fitted extends StatelessWidget {
  final Widget page;
  const _Fitted(this.page);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final back = VibeLight.page(context, VibeSettingsStyle.page(context));
    // one colour from edge to edge
    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: back,
        appBarTheme: theme.appBarTheme.copyWith(backgroundColor: back),
      ),
      child: ColoredBox(
        color: back,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: page,
          ),
        ),
      ),
    );
  }
}

/// The right side with no chat open.
class _Nothing extends StatelessWidget {
  final CoreAccount account;
  const _Nothing(this.account);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget tile(IconData icon, String words, VoidCallback tap) => SizedBox(
      width: 168,
      height: 104,
      child: VibePressable(
        scale: .96,
        child: Material(
          color: VibeLight.card(context, cs.surfaceContainerHigh),
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: tap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  VibeIconTile(icon),
                  Text(
                    words,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Material(
      color: VibeLight.page(context, cs.surface),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (VibeBuddy.on)
                VibeBuddyFace(
                  size: 120,
                  color: cs.primary,
                  mood: BuddyMood.happy,
                  outfit: VibeBuddy.outfit,
                ),
              const SizedBox(height: 24),
              const Text(
                'Pick up where you left off',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  tile(
                    KeeprIcons.add,
                    'New chat',
                    () => CoreStartPage.open(context, account),
                  ),
                  tile(
                    KeeprIcons.group_add,
                    'New group',
                    () => CoreCreatePage.open(context, account),
                  ),
                  tile(
                    KeeprIcons.person_search,
                    'Find people',
                    () => CoreFindPerson.show(context, account),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
