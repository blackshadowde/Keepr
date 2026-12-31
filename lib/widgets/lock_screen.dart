// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/widgets/app_lock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String? _errorText;
  int _coolDownSeconds = 5;
  bool _inputBlocked = false;
  final TextEditingController _textEditingController = TextEditingController();
  OverlayEntry? _entry;

  // the screen lives in its own overlay, which only redraws when told
  @override
  void setState(VoidCallback fn) {
    if (!mounted) return;
    super.setState(fn);
    _entry?.markNeedsBuild();
  }

  Future<void> tryUnlockWithBiometrics() async {
    setState(() {
      _errorText = null;
    });

    final success = await AppLock.of(context).unlockWithBiometrics();

    if (success) {
      setState(() {
        _inputBlocked = false;
        _errorText = null;
      });
      return;
    }

    setState(() {
      _errorText = L10n.of(context).wrongPinEntered(_coolDownSeconds);
      _inputBlocked = true;
    });
    Future.delayed(Duration(seconds: _coolDownSeconds)).then((_) {
      setState(() {
        _inputBlocked = false;
        _coolDownSeconds *= 2;
        _errorText = null;
      });
    });
    _textEditingController.clear();
  }

  Future<void> tryUnlock(String text) async {
    text = text.trim();
    setState(() {
      _errorText = null;
    });

    final enteredPin = int.tryParse(text);
    if (enteredPin == null) {
      setState(() {
        _errorText = L10n.of(context).invalidInput;
      });
      _textEditingController.clear();
      return;
    }

    if (AppLock.of(context).unlock(text)) {
      setState(() {
        _inputBlocked = false;
        _errorText = null;
      });
      _textEditingController.clear();
      return;
    }

    setState(() {
      _errorText = L10n.of(context).wrongPinEntered(_coolDownSeconds);
      _inputBlocked = true;
    });
    Future.delayed(Duration(seconds: _coolDownSeconds)).then((_) {
      setState(() {
        _inputBlocked = false;
        _coolDownSeconds *= 2;
        _errorText = null;
      });
    });
    _textEditingController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Overlay(
      initialEntries: [
        _entry ??= OverlayEntry(
          builder: (context) {
            final cs = Theme.of(context).colorScheme;
            final lock = AppLock.of(context);
            final n = lock.pinLength;
            final typed = _textEditingController.text.length;
            // one digit from the keys; at full length it tries the PIN
            void press(String d) {
              final t = _textEditingController.text;
              if (_inputBlocked || t.length >= n) return;
              HapticFeedback.selectionClick();
              setState(() => _textEditingController.text = t + d);
              if (t.length + 1 == n) tryUnlock(t + d);
            }

            Widget key(Widget child, VoidCallback? onTap, {String? tip}) {
              final k = SizedBox(
                width: 78,
                height: 78,
                child: Material(
                  color: tip == null
                      ? cs.surfaceContainerHigh
                      : Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onTap,
                    child: Center(child: child),
                  ),
                ),
              );
              return tip == null ? k : Tooltip(message: tip, child: k);
            }

            Widget digit(String d) => key(
              Text(
                d,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w500,
                  color: cs.onSurface,
                ),
              ),
              _inputBlocked ? null : () => press(d),
            );
            return Scaffold(
              body: SafeArea(
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: cs.primary, width: 3),
                      ),
                      child: Icon(
                        KeeprIcons.lock,
                        size: 38,
                        color: cs.primary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      L10n.of(context).pleaseEnterYourPin,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        _errorText ?? 'Keepr is locked',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          color: _errorText != null
                              ? cs.error
                              : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < n; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < typed ? cs.primary : null,
                              border: i < typed
                                  ? null
                                  : Border.all(color: cs.outline, width: 2),
                            ),
                          ),
                      ],
                    ),
                    const Spacer(flex: 3),
                    for (final r in const [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 26,
                          children: [for (final d in r) digit(d)],
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 26,
                      children: [
                        lock.useBiometrics
                            ? key(
                                FutureBuilder(
                                  future: LocalAuthentication()
                                      .getAvailableBiometrics(),
                                  builder: (context, snapshot) => Icon(
                                    (snapshot.data ?? []).contains(
                                          BiometricType.face,
                                        )
                                        ? KeeprIcons.face_unlock
                                        : KeeprIcons.fingerprint,
                                    size: 30,
                                    color: cs.primary,
                                  ),
                                ),
                                _inputBlocked ? null : tryUnlockWithBiometrics,
                                tip: L10n.of(context).unlockWithBiometrics,
                              )
                            : const SizedBox(width: 78),
                        digit('0'),
                        GestureDetector(
                          // hold to clear everything
                          onLongPress: () =>
                              setState(_textEditingController.clear),
                          child: key(
                            Icon(
                              KeeprIcons.backspace,
                              size: 26,
                              color: cs.onSurface,
                            ),
                            typed == 0 || _inputBlocked
                                ? null
                                : () => setState(() {
                                    final t = _textEditingController.text;
                                    _textEditingController.text = t.substring(
                                      0,
                                      t.length - 1,
                                    );
                                  }),
                            tip: L10n.of(context).delete,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 36),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }
}
