// SPDX-License-Identifier: AGPL-3.0-or-later

// Sending a message on to other chats, on the new engine.
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

Future<void> showCoreForward(
  BuildContext context,
  CoreAccount account,
  CoreMessage m,
) async {
  final to = await showVibeSheet<Set<String>>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: VibeSettingsStyle.page(context),
    builder: (_) => _Pick(account),
  );
  if (to == null || to.isEmpty || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  var went = true;
  final ok = await coreTry(context, () async {
    for (final id in to) {
      went = await account.forward(m, id) && went;
    }
  });
  if (!ok) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(went ? 'Forwarded' : "This message can't be sent on."),
    ),
  );
}

/// Another app shared something: the chat to put it in.
Future<CoreChat?> showCoreShareTo(BuildContext context, CoreAccount account) =>
    showVibeSheet<CoreChat>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (_) => _Pick(account, one: true),
    );

class _Pick extends StatefulWidget {
  final CoreAccount account;

  /// Just one chat, opened at once.
  final bool one;
  const _Pick(this.account, {this.one = false});

  @override
  State<_Pick> createState() => _PickState();
}

class _PickState extends State<_Pick> {
  final _to = <String>{};
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chats = [
      for (final c in widget.account.chats.all)
        if (!c.invited && !VibeLock.isLocked(c.id) && c.name.toLowerCase().contains(_q)) c,
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .7,
          child: Column(
            children: [
              Text(
                widget.one ? 'Share to' : 'Forward to',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search',
                    prefixIcon: const Icon(KeeprIcons.search),
                    filled: true,
                    fillColor: VibeSettingsStyle.card(context),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: chats.length,
                  itemBuilder: (context, i) {
                    final c = chats[i];
                    final on = _to.contains(c.id);
                    return VibeSettingsRow(
                      key: ValueKey(c.id),
                      leading: CorePicture(
                        account: widget.account,
                        url: c.picture,
                        name: c.name,
                        size: 42,
                      ),
                      title: c.name,
                      trailing: widget.one
                          ? null
                          : Icon(
                        on
                            ? KeeprIcons.check_circle
                            : KeeprIcons.radio_button_unchecked,
                        color: on ? cs.primary : cs.outline,
                      ),
                      onTap: () {
                        VibeHaptics.selection();
                        if (widget.one) return Navigator.of(context).pop(c);
                        setState(() => on ? _to.remove(c.id) : _to.add(c.id));
                      },
                    );
                  },
                ),
              ),
              if (!widget.one)
                Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: _to.isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_to),
                    child: Text(
                      _to.length < 2 ? 'Send' : 'Send to ${_to.length} chats',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
