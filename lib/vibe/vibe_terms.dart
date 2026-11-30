// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';

/// Keepr's terms of use and privacy policy in plain words, inside the app.
/// The same text is on get-keepr.github.io/terms.html and privacy.html.
abstract class VibeTerms {
  /// Raise this when the terms change, so people are asked to accept again.
  static const version = 1;

  static bool get accepted => AppSettings.vibeTermsAccepted.value >= version;

  static Future<void> accept(bool yes) =>
      AppSettings.vibeTermsAccepted.setItem(yes ? version : 0);

  /// Before any sign-in or new account: asks once, if the box on the first
  /// page wasn't ticked (other sign-in pages lead here too).
  static Future<bool> ensure(BuildContext context) async {
    if (accepted) return true;
    final r = await showOkCancelAlertDialog(
      context: context,
      title: 'Accept Keepr\'s terms?',
      message:
          'Signing in or creating an account means you accept the Terms of '
          'use and the Privacy policy:\nhttps://get-keepr.github.io/terms.html'
          '\nhttps://get-keepr.github.io/privacy.html',
      okLabel: 'I accept',
      cancelLabel: 'Not now',
    );
    if (r != OkCancelResult.ok) return false;
    await accept(true);
    return true;
  }

  static Future<void> show(BuildContext context, {bool privacy = false}) =>
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => VibeTermsPage(privacy: privacy)),
      );

  static const _terms = <(String, List<String>)>[
    (
      'What Keepr is',
      [
        'Keepr is a free, open-source messaging app for Matrix, an open chat '
            'network. Keepr has no servers and no accounts of its own: your '
            'account and your messages live on the Matrix server you choose '
            '(unredacted.org unless you pick another), and that server\'s own '
            'terms apply too.',
        'By ticking the box and signing in or creating an account, you accept '
            'these terms and the privacy policy. If you don\'t accept them, '
            'please don\'t use Keepr.',
      ],
    ),
    (
      'Who can use it',
      [
        'You need to be at least 16, or older if the law in your country says '
            'so.',
      ],
    ),
    (
      'What you must not do',
      [
        '• Share child sexual abuse material, or anything that sexualises, '
            'grooms or endangers children.',
        '• Harass, threaten or bully people, or post hate speech.',
        '• Share illegal content, or use Keepr for fraud, spam, scams or '
            'malware.',
        '• Share someone\'s private information or intimate images without '
            'their consent.',
        '• Pretend to be someone else to mislead people.',
        'Server admins can remove content and close accounts that break these '
            'rules or the law.',
      ],
    ),
    (
      'Report and block',
      [
        'Hold a message and choose Report, or open a person\'s profile to '
            'report or block them. Reports go to the admins of your Matrix '
            'server. Keepr has zero tolerance for child sexual abuse: report it '
            'in the app and to the police or NCMEC\'s CyberTipline.',
      ],
    ),
    (
      'Your account',
      [
        'Keep your password and recovery key safe. Encrypted messages can only '
            'be opened with your keys; nobody else, not the server and not '
            'Keepr\'s developer, can get them back for you.',
      ],
    ),
    (
      'No warranty',
      [
        'Keepr is given as it is, without any warranty (GNU AGPL v3). Its '
            'developer isn\'t responsible for the servers you use, for what '
            'other people send you, or for messages lost when keys are lost.',
      ],
    ),
    (
      'Changes',
      [
        'If these terms change, Keepr asks you to accept the new ones, and the '
            'change is listed in the changelog.',
      ],
    ),
  ];

  static const _privacy = <(String, List<String>)>[
    (
      'In short',
      [
        'Keepr has no accounts of its own, no analytics, no ads, no tracking '
            'and no Firebase. Its developer receives nothing about you.',
      ],
    ),
    (
      'On your phone',
      [
        'Your chats, keys and settings are kept in an encrypted database on '
            'your phone; its key sits in the phone\'s secure storage. In the web '
            'version the browser keeps them without that encryption.',
        'Bujji, finding the eyes for a living portrait, and the quantum-safe '
            'keys all work on the phone. Nothing about them is sent anywhere.',
        'Camera, microphone, photos, location and contacts are asked for only '
            'when you use them. A contact leaves the phone only if you send it.',
      ],
    ),
    (
      'Your Matrix server',
      [
        'Your messages, files, name, picture and the chats you\'re in are kept '
            'by your Matrix server (its own privacy policy applies). In '
            'encrypted chats they\'re encrypted on your phone first, so the '
            'server keeps scrambled data, but it can see who talks to whom and '
            'when.',
        'Your status, local time, what you\'re listening to and your group tag '
            'are encrypted too, and sent only to the people you chat with, as '
            'your privacy settings allow.',
        'Link previews are fetched by your server; in encrypted chats they\'re '
            'off unless you switch them on. Signing in with a QR code uses a '
            'one-time code from your server.',
      ],
    ),
    (
      'Notifications (Android)',
      [
        'Direct connection (the default): Keepr stays connected to your Matrix '
            'server, and nothing else is involved.',
        'Built-in: uses ntfy.sh, which sees only a chat and message ID and the '
            'time, never the message, and keeps it for up to 12 hours.',
        'UnifiedPush: goes through the app you choose for it.',
      ],
    ),
    (
      'Calls',
      [
        'Calls use Element Call (call.element.io, or the call server set in '
            'Settings). Sound and video are encrypted; the call service sees '
            'the name you join with and your IP address.',
      ],
    ),
    (
      'Only when you use them',
      [
        '• Maps: map pictures come from OpenFreeMap and OpenStreetMap, which '
            'see your IP address and the area you look at. Your location comes '
            'from Android\'s location service.',
        '• Music: if you connect Last.fm or ListenBrainz, Keepr asks them what '
            'that username is playing, and covers come from them or the Cover '
            'Art Archive.',
        '• Animated emoji are downloaded from Google Fonts when shown (Low '
            'data mode turns them off).',
        '• Updates: the version from GitHub checks GitHub for new versions; '
            'the Google Play version is updated by Google Play.',
        '• Imported HyDE themes and wallpapers come from GitHub, and imported '
            'sticker packs from Sticker.ly.',
      ],
    ),
    (
      'How long, and your rights',
      [
        'On your phone: until you sign out or uninstall Keepr. On your server: '
            'as long as that server keeps it. You can export or delete your '
            'data on your server and delete your account at any time (see '
            'get-keepr.github.io/delete-account.html).',
        'Data may go to servers in other countries, depending on the server '
            'and services you use; each has its own privacy policy.',
      ],
    ),
    (
      'Contact',
      [
        'Questions: open an issue at github.com/blackshadowde/Keepr. Security '
            'problems: report them privately through GitHub\'s security '
            'advisories on the same page.',
      ],
    ),
  ];
}

class VibeTermsPage extends StatelessWidget {
  final bool privacy;
  const VibeTermsPage({this.privacy = false, super.key});

  @override
  Widget build(BuildContext context) {
    final parts = privacy ? VibeTerms._privacy : VibeTerms._terms;
    final cs = Theme.of(context).colorScheme;
    return VibeTitledPage(
      title: privacy ? 'Privacy policy' : 'Terms of use',
      children: [
        for (final (head, lines) in parts) ...[
          VibeSectionLabel(head),
          VibeCard(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    for (final l in lines)
                      Text(
                        l,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.45,
                          color: cs.onSurface,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => VibeTerms.show(context, privacy: !privacy),
                child: Text(privacy ? 'Terms of use' : 'Privacy policy'),
              ),
              TextButton(
                onPressed: () => launchUrlString(
                  privacy
                      ? 'https://get-keepr.github.io/privacy.html'
                      : 'https://get-keepr.github.io/terms.html',
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text('Read it on the website'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
