// SPDX-License-Identifier: AGPL-3.0-or-later

// Photos sent together are saved together: one button, one after another,
// with how far it is. What's saved already isn't saved again.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart' show Logs;

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_media_saver.dart';
import 'package:vibe/vibe/vibe_notice.dart';

/// One photo to save: which one it is, and how.
typedef VibeSaveJob = ({
  String id,
  Future<void> Function() save,

  /// A small look at it, for the notice.
  Widget Function() look,
});

enum VibeSaveStep { ready, saving, saved, some }

class VibeSaveState {
  final VibeSaveStep step;
  final int done, all;
  const VibeSaveState(this.step, [this.done = 0, this.all = 0]);
}

abstract class VibeSaveAll {
  static final _saved = <String>{};
  static final _runs = <String, ValueNotifier<VibeSaveState>>{};

  static String _key(List<VibeSaveJob> jobs) =>
      jobs.map((j) => j.id).join(' ');

  /// How far these are. It goes on when they're scrolled out of sight.
  static ValueNotifier<VibeSaveState> of(List<VibeSaveJob> jobs) =>
      _runs.putIfAbsent(
        _key(jobs),
        () => ValueNotifier(
          jobs.every((j) => _saved.contains(j.id))
              ? const VibeSaveState(VibeSaveStep.saved)
              : const VibeSaveState(VibeSaveStep.ready),
        ),
      );

  static Future<void> run(BuildContext context, List<VibeSaveJob> jobs) async {
    final at = of(jobs);
    if (at.value.step == VibeSaveStep.saving) return;
    final looks = [for (final j in jobs.take(3)) j.look()];
    at.value = VibeSaveState(VibeSaveStep.saving, 0, jobs.length);
    if (!await VibeMediaSaver.requestPermission()) {
      at.value = const VibeSaveState(VibeSaveStep.ready);
      VibeNotices.show(
        const VibeNotice(
          'Allow Keepr to add photos in your phone settings, then try again',
          face: VibeNoticeMark(VibeNoticeKind.alert),
        ),
      );
      return;
    }
    var done = 0, missed = 0;
    // one capsule for all of them, with a ring that fills
    VibeNotice going() => VibeNotice(
      'Saving ${math.min(done + missed + 1, jobs.length)} of ${jobs.length}',
      face: VibeNoticePile(looks, done: done / jobs.length),
      stay: VibeNotice.forever,
    );
    final notice = VibeNotices.show(going());
    for (final j in jobs) {
      if (!_saved.contains(j.id)) {
        try {
          // one at a time, in the order they were sent
          await VibeMediaSaver.inTurn(j.save);
          _saved.add(j.id);
        } catch (e, s) {
          Logs().w('Keepr: could not save a photo', e, s);
          missed++;
        }
      }
      if (_saved.contains(j.id)) done++;
      at.value = VibeSaveState(VibeSaveStep.saving, done, jobs.length);
      VibeNotices.change(notice, going());
    }
    if (missed == 0) {
      at.value = VibeSaveState(VibeSaveStep.saved, done, jobs.length);
      VibeHaptics.light();
      VibeNotices.show(
        VibeNotice(
          done == 1 ? 'Photo saved' : '$done photos saved',
          face: VibeNoticePile(looks),
          action: VibeMediaSaver.canView ? 'View' : null,
          onAction: VibeMediaSaver.view,
        ),
      );
    } else {
      at.value = VibeSaveState(VibeSaveStep.some, done, jobs.length);
      VibeNotices.show(
        VibeNotice(
          done == 0 ? "Photos couldn't be saved" : '$done saved, $missed not',
          face: const VibeNoticeMark(VibeNoticeKind.alert),
          action: 'Try again',
          onAction: () {
            if (context.mounted) run(context, jobs);
          },
        ),
      );
    }
  }
}

/// Save all, 2 of 5 with a ring, then Saved.
class VibeSaveAllButton extends StatelessWidget {
  final List<VibeSaveJob> jobs;
  final Color ink;
  const VibeSaveAllButton({required this.jobs, required this.ink, super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<VibeSaveState>(
    valueListenable: VibeSaveAll.of(jobs),
    builder: (context, s, _) {
      final saving = s.step == VibeSaveStep.saving;
      final saved = s.step == VibeSaveStep.saved;
      return Material(
        color: ink.withValues(alpha: saved ? 0 : .12),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: saving || saved ? null : () => VibeSaveAll.run(context, jobs),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (saving)
                  SizedBox.square(
                    dimension: 16,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: s.all == 0 ? 0 : s.done / s.all),
                      duration: const Duration(milliseconds: 260),
                      builder: (_, v, _) => CircularProgressIndicator(
                        value: v < .04 ? .04 : v,
                        strokeWidth: 2.2,
                        color: ink,
                        backgroundColor: ink.withValues(alpha: .2),
                      ),
                    ),
                  )
                else
                  Icon(
                    saved ? KeeprIcons.check : KeeprIcons.download,
                    size: 18,
                    color: ink,
                  ),
                const SizedBox(width: 7),
                Text(
                  switch (s.step) {
                    VibeSaveStep.ready => 'Save all',
                    VibeSaveStep.saving => '${s.done} of ${s.all}',
                    VibeSaveStep.saved => 'Saved',
                    VibeSaveStep.some => 'Save the rest',
                  },
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
