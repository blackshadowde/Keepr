// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:async/async.dart';
import 'package:flutter/material.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/localized_exception_extension.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/widgets/adaptive_dialogs/adaptive_dialog_action.dart';

/// Does some work and shows a pane while it lasts. What's done within a
/// moment shows nothing; what goes wrong is said in the pane. Never throws:
/// the answer holds the result or the problem.
Future<Result<T>> showFutureLoadingDialog<T>({
  required BuildContext context,
  Future<T> Function()? future,

  /// The same, telling how far it is (0 to 1).
  Future<T> Function(void Function(double?) setProgress)? futureWithProgress,
  String? title,
  String? backLabel,
  bool barrierDismissible = false,

  /// Wait a moment before the pane comes up.
  bool delay = true,
  ExceptionContext? exceptionContext,
}) async {
  assert(future != null || futureWithProgress != null);
  final progress = ValueNotifier<double?>(null);
  final work = Result.capture(
    futureWithProgress?.call((p) => progress.value = p) ?? future!(),
  );
  if (delay) {
    final quick = await _within(const Duration(milliseconds: 300), work);
    if (quick != null && !quick.isError) return quick;
  }
  // its screen is gone: nobody to show a pane to
  if (!context.mounted) return work;
  final shown = await showVibeDialog<Result<T>>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (_) => _Waiting<T>(
      work: work,
      progress: progress,
      title: title,
      backLabel: backLabel,
      about: exceptionContext,
    ),
  );
  return shown ?? Result.error(Exception('Closed before it was done'));
}

/// What [work] gives, or null when it takes longer than [time].
Future<R?> _within<R extends Object>(Duration time, Future<R> work) {
  final done = Completer<R?>();
  final timer = Timer(time, () => done.complete(null));
  work.then((r) {
    if (done.isCompleted) return;
    timer.cancel();
    done.complete(r);
  });
  return done.future;
}

class _Waiting<T> extends StatefulWidget {
  final Future<Result<T>> work;
  final ValueNotifier<double?> progress;
  final String? title;
  final String? backLabel;
  final ExceptionContext? about;
  const _Waiting({
    required this.work,
    required this.progress,
    required this.title,
    required this.backLabel,
    required this.about,
  });

  @override
  State<_Waiting<T>> createState() => _WaitingState<T>();
}

class _WaitingState<T> extends State<_Waiting<T>> {
  ErrorResult? _problem;

  @override
  void initState() {
    super.initState();
    widget.work.then((r) {
      if (!mounted) return;
      final problem = r.asError;
      if (problem != null) return setState(() => _problem = problem);
      final nav = Navigator.of(context);
      if (nav.canPop()) nav.pop(r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final words = L10n.of(context);
    final problem = _problem;
    if (problem != null) {
      return AlertDialog(
        title: Icon(
          KeeprIcons.error_outline,
          size: 48,
          color: Theme.of(context).colorScheme.error,
        ),
        content: Text(
          problem.error.toLocalizedString(context, widget.about),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          AdaptiveDialogAction(
            onPressed: () => Navigator.of(context).pop<Result<T>>(problem),
            child: Text(widget.backLabel ?? words.close),
          ),
        ],
      );
    }
    return AlertDialog(
      content: Row(
        children: [
          ValueListenableBuilder(
            valueListenable: widget.progress,
            builder: (_, far, _) =>
                CircularProgressIndicator.adaptive(value: far),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Text(
              widget.title ?? words.loadingPleaseWait,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shorter ways to what [showFutureLoadingDialog] gives.
extension DeprecatedApiAccessExtension<T> on Result<T> {
  T? get result => asValue?.value;

  Object? get error => asError?.error;
}
