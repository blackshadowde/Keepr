// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/platform_infos.dart';

/// Times and days in words, in the phone's language.
extension DateTimeExtension on DateTime {
  static const _week = Duration(days: 7);

  // languages that count the hours to 24; Android says it itself
  static const _until24 = {
    'ar', 'cs', 'da', 'de', 'el', 'es', 'fi', 'fr', 'he', 'hu', 'it', //
    'ja', 'ko', 'lt', 'nl', 'no', 'pl', 'pt', 'ru', 'sv', 'tr', 'zh',
  };

  static String _language(BuildContext context) =>
      Localizations.localeOf(context).languageCode;

  bool operator <(DateTime other) => isBefore(other);
  bool operator >(DateTime other) => isAfter(other);
  bool operator <=(DateTime other) => !isAfter(other);
  bool operator >=(DateTime other) => !isBefore(other);

  DateTime get dateOnly => DateTime(year, month, day);

  bool sameDay(DateTime other) => dateOnly == other.dateOnly;

  /// Written together: the same day, less than five minutes apart.
  bool sameEnvironment(DateTime other) =>
      sameDay(other) && difference(other).abs() < const Duration(minutes: 5);

  /// Does the clock go to 24 here?
  bool use24HourFormat(BuildContext context) {
    final set = MediaQuery.alwaysUse24HourFormatOf(context);
    if (PlatformInfos.isAndroid) return set;
    final usual = _until24.contains(_language(context));
    return PlatformInfos.isIOS ? set || usual : usual;
  }

  /// 18:40, or 6:40 PM.
  String localizedTimeOfDay(BuildContext context) => DateFormat(
    use24HourFormat(context) ? 'HH:mm' : 'h:mm a',
    _language(context),
  ).format(this);

  /// The time today, the weekday within a week, else the date.
  String localizedTimeShort(BuildContext context) {
    final now = DateTime.now();
    if (sameDay(now)) return localizedTimeOfDay(context);
    final language = _language(context);
    final day = now.difference(this).abs() < _week
        ? DateFormat.E(language)
        : year == now.year
        ? DateFormat.MMMd(language)
        : DateFormat.yMMMd(language);
    return day.format(this);
  }

  /// A day in full: today, yesterday, the weekday, else the date.
  String localizedDate(BuildContext context) {
    final words = L10n.of(context);
    final now = DateTime.now();
    if (sameDay(now)) return words.today;
    if (sameDay(DateTime(now.year, now.month, now.day - 1))) {
      return words.yesterday;
    }
    final language = _language(context);
    final day = now.difference(this).abs() < _week
        ? DateFormat.EEEE(language)
        : year == now.year
        ? DateFormat.MMMMd(language)
        : DateFormat.yMMMMd(language);
    return day.format(this);
  }

  /// Only the time today, otherwise with its day.
  String localizedTime(BuildContext context) => sameDay(DateTime.now())
      ? localizedTimeOfDay(context)
      : L10n.of(context).dateAndTimeOfDay(
          localizedTimeShort(context),
          localizedTimeOfDay(context),
        );

  /// The date and the time to the second.
  String localizedDetailedTime(BuildContext context) {
    final language = _language(context);
    return L10n.of(context).dateAndTimeOfDay(
      DateFormat.yMMMd(language).format(this),
      DateFormat(
        use24HourFormat(context) ? 'HH:mm:ss' : 'h:mm:ss a',
        language,
      ).format(this),
    );
  }
}
