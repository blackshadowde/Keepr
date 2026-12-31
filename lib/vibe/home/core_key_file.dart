// SPDX-License-Identifier: AGPL-3.0-or-later

// A file with the keys of your messages, locked with a password: made here,
// or read from another device or app.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_security_ui.dart'
    show VibeButton, VibeHeroIcon, vibeFieldDecoration;
import 'package:vibe/vibe/vibe_settings_style.dart';

class CoreKeyFilePane extends StatefulWidget {
  final CoreAccount account;
  const CoreKeyFilePane({required this.account, super.key});

  static Future<void> show(BuildContext context, CoreAccount account) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await showVibeSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (_) => CoreKeyFilePane(account: account),
    );
    if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
  }

  @override
  State<CoreKeyFilePane> createState() => _CoreKeyFilePaneState();
}

class _CoreKeyFilePaneState extends State<CoreKeyFilePane> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;

  /// The file being read; null while one is made.
  String? _from;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await FilePicker.pickFile();
    final path = file?.path;
    if (path != null && mounted) {
      setState(() {
        _from = path;
        _problem = null;
      });
    }
  }

  Future<void> _go() async {
    if (_busy) return;
    final password = _password.text, from = _from;
    final wrong = password.isEmpty
        ? 'It needs a password.'
        : from == null && password.length < 8
        ? 'At least 8 characters.'
        : from == null && password != _again.text
        ? "The two passwords aren't the same."
        : null;
    setState(() {
      _problem = wrong;
      _busy = wrong == null;
    });
    if (wrong != null) return;
    final keys = widget.account.keys;
    String? done;
    try {
      if (from != null) {
        final n = await keys.read(from, password);
        done = n == 0
            ? 'You had all of these keys already.'
            : 'Read. Older messages open as you get to them.';
      } else {
        final folder = await (await getTemporaryDirectory()).createTemp('keys');
        try {
          final file = File('${folder.path}/keys.txt');
          await keys.save(file.path, password);
          final day = DateTime.now().toIso8601String().substring(0, 10);
          final to = await FilePicker.saveFile(
            fileName: 'Keepr-Keys-$day.txt',
            bytes: await file.readAsBytes(),
          );
          if (to != null) done = 'Key file saved.';
        } finally {
          await folder.delete(recursive: true);
        }
      }
    } catch (e) {
      _problem = coreSay(e, chat: true);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (done != null) Navigator.of(context).pop(done);
  }

  @override
  Widget build(BuildContext context) {
    final reading = _from != null;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: VibeHeroIcon(KeeprIcons.description, size: 60),
            ),
            const SizedBox(height: 14),
            Text(
              reading ? 'Read a key file' : 'Key file',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              reading
                  ? 'Enter the password it was locked with.'
                  : 'It holds the keys of all messages you can read here. '
                        'Anyone with the file and its password can read them.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: VibeSettingsStyle.text2(context),
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _password,
              obscureText: true,
              onSubmitted: reading ? (_) => _go() : null,
              decoration: vibeFieldDecoration(
                context,
                hint: reading ? 'Its password' : 'A password for the file',
                errorText: reading ? _problem : null,
              ),
            ),
            if (!reading) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _again,
                obscureText: true,
                onSubmitted: (_) => _go(),
                decoration: vibeFieldDecoration(
                  context,
                  hint: 'Once more',
                  errorText: _problem,
                ),
              ),
            ],
            const SizedBox(height: 18),
            VibeButton(
              label: reading ? 'Read it' : 'Save a key file',
              loading: _busy,
              onPressed: _go,
            ),
            const SizedBox(height: 8),
            VibeButton(
              label: reading ? 'Cancel' : 'Read a key file',
              tonal: true,
              onPressed: _busy
                  ? null
                  : reading
                  ? () => Navigator.of(context).pop()
                  : _pick,
            ),
          ],
        ),
      ),
    );
  }
}
