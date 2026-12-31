// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_text_sticker.dart';
import 'package:vibe/vibe/vibe_stickers.dart';
import 'package:vibe/vibe/vibe_emoji_pack.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/url_launcher.dart';
import 'package:vibe/widgets/layouts/max_width_body.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/widgets/mxc_image.dart';
import 'package:vibe/widgets/mxc_image_viewer.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

import 'package:vibe/widgets/matrix.dart';
import 'settings_emotes.dart';

enum PopupMenuEmojiActions { import, export }

class EmotesSettingsView extends StatelessWidget {
  final EmotesSettingsController controller;

  const EmotesSettingsView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    if (controller.widget.roomId != null && controller.room == null) {
      return Scaffold(
        appBar: AppBar(title: Text(L10n.of(context).oopsSomethingWentWrong)),
        body: Center(
          child: Text(L10n.of(context).youAreNoLongerParticipatingInThisChat),
        ),
      );
    }
    final theme = Theme.of(context);

    final client = Matrix.of(context).client;
    final imageKeys = controller.pack!.images.keys.toList();
    final packKeys = controller.packKeys;
    if (packKeys != null && packKeys.isEmpty) {
      packKeys.add('');
    }
    final attributionUrl = Uri.tryParse(
      controller.packAttributionController.text,
    );

    return Scaffold(
      appBar: AppBar(
        leading: controller.showSave
            ? TextButton(
                onPressed: controller.resetAction,
                child: Text(L10n.of(context).cancel),
              )
            : null,
        title: const Text(
          'Stickers and emoji',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (controller.showSave)
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: TextButton(
                onPressed: () => controller.save(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                ),
                child: Text(L10n.of(context).saveChanges),
              ),
            )
          else
            VibeMenuButton<PopupMenuEmojiActions>(
              useRootNavigator: true,
              onSelected: (value) {
                switch (value) {
                  case PopupMenuEmojiActions.export:
                    controller.exportAsZip();
                    break;
                  case PopupMenuEmojiActions.import:
                    controller.importEmojiZip();
                    break;
                }
              },
              itemBuilder: (context) => [
                if (!controller.readonly)
                  PopupMenuItem(
                    value: PopupMenuEmojiActions.import,
                    child: Text(L10n.of(context).importFromZipFile),
                  ),
                if (imageKeys.isNotEmpty)
                  PopupMenuItem(
                    value: PopupMenuEmojiActions.export,
                    child: Text(L10n.of(context).exportEmotePack),
                  ),
              ],
            ),
        ],
        bottom: packKeys == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: packKeys.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          if (controller.readonly) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4.0,
                            ),
                            child: FilterChip(
                              label: const Icon(KeeprIcons.add, size: 20),
                              onSelected: controller.showSave
                                  ? null
                                  : (_) => controller.createImagePack(),
                            ),
                          );
                        }
                        i--;
                        final key = packKeys[i];
                        final event = controller.room?.getState(
                          'im.ponies.room_emotes',
                          packKeys[i],
                        );

                        final eventPack = event?.content
                            .tryGetMap<String, Object?>('pack');
                        final packName =
                            eventPack?.tryGet<String>('display_name') ??
                            eventPack?.tryGet<String>('name') ??
                            (key.isNotEmpty ? key : 'Default');

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: FilterChip(
                            label: Text(packName),
                            selected:
                                controller.stateKey == key ||
                                (controller.stateKey == null && key.isEmpty),
                            onSelected: controller.showSave
                                ? null
                                : (_) => controller.setStateKey(key),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
      ),
      body: MaxWidthBody(
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: <Widget>[
            if (controller.room != null) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: TextField(
                  maxLength: 256,
                  controller: controller.packDisplayNameController,
                  readOnly: controller.readonly,
                  onSubmitted: (_) => controller.submitDisplaynameAction(),
                  decoration: InputDecoration(
                    counter: const SizedBox.shrink(),
                    hintText: controller.stateKey,
                    labelText: L10n.of(context).stickerPackName,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: TextField(
                  maxLength: 256,
                  controller: controller.packAttributionController,
                  readOnly: controller.readonly,
                  keyboardType: TextInputType.url,
                  onSubmitted: (_) => controller.submitAttributionAction(),
                  decoration: InputDecoration(
                    counter: const SizedBox.shrink(),
                    labelText: L10n.of(context).attribution,
                    suffixIcon: attributionUrl == null
                        ? null
                        : IconButton(
                            icon: const Icon(KeeprIcons.link),
                            onPressed: () => UrlLauncher(
                              context,
                              attributionUrl.toString(),
                            ).launchUrl(),
                          ),
                  ),
                ),
              ),
            ],
            if (!controller.readonly) ...[
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                  onPressed: controller.createStickers,
                  icon: const Icon(KeeprIcons.upload),
                  label: Text(L10n.of(context).createSticker),
                ),
              ),
              // Vibe's own animated pack (Vibey)
              if (controller.room == null &&
                  !VibeEmojiPack.installed(client))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: controller.addVibePack,
                    icon: const Icon(KeeprIcons.auto_awesome),
                    label: const Text('Add Keepr animated emoji pack'),
                  ),
                ),
              if (controller.room == null &&
                  VibeStickers.packNames(client).length > 1)
                StatefulBuilder(
                  builder: (context, setLocal) {
                    final hidden = VibeStickers.hidden();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const VibeSectionLabel('Shown in the sticker tray'),
                        VibeCard(
                          children: [
                            for (final name in VibeStickers.packNames(client))
                              VibeSwitchRow(
                                icon: KeeprIcons.sticky_note_2,
                                title: name,
                                value: !hidden.contains(name),
                                onChanged: (v) async {
                                  await VibeStickers.setShown(name, v);
                                  setLocal(() {});
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  },
                ),
              if (controller.room == null &&
                  !VibeStickers.packNames(client).contains(VibeTeluguPack.name))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: controller.addTeluguPack,
                    icon: const Icon(KeeprIcons.translate),
                    label: const Text('Add Keepr Telugu sticker pack'),
                  ),
                ),
              if (controller.room == null &&
                  !VibeEmojiPack.installed(client, 'love_heart'))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: () => controller.addVibePack(love: true),
                    icon: const Icon(KeeprIcons.favorite),
                    label: const Text('Add Keepr love pack'),
                  ),
                ),
            ],
            if (controller.room != null && imageKeys.isNotEmpty)
              VibeCard(
                children: [
                  VibeSwitchRow(
                    icon: KeeprIcons.public,
                    title: L10n.of(context).enableEmotesGlobally,
                    value: controller.isGloballyActive(client),
                    onChanged: controller.setIsGloballyActive,
                  ),
                ],
              ),
            if (imageKeys.isNotEmpty) const VibeSectionLabel('In this pack'),
            imageKeys.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        L10n.of(context).noEmotesFound,
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                  )
                // a grid of the pack; tap one to name it, pick where it
                // shows, or delete it
                : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 92,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 8,
                          childAspectRatio: .8,
                        ),
                    itemCount: imageKeys.length,
                    itemBuilder: (context, i) {
                      final imageCode = imageKeys[i];
                      final image = controller.pack!.images[imageCode]!;
                      return InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: controller.readonly
                            ? null
                            : () => _editEmote(
                                context,
                                controller,
                                imageCode,
                                image,
                              ),
                        child: Column(
                          children: [
                            AspectRatio(
                              aspectRatio: 1,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                alignment: Alignment.center,
                                child: _EmoteImage(image.url),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ':$imageCode:',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ],
        ),
      ),
    );
  }
}

/// One sticker's pane: its short code, where it shows, delete.
Future<void> _editEmote(
  BuildContext context,
  EmotesSettingsController controller,
  String imageCode,
  ImagePackImageContent image,
) {
  final text = TextEditingController(text: imageCode);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) {
        final cs = Theme.of(context).colorScheme;
        bool uses(ImagePackUsage u) => image.usage?.contains(u) ?? true;
        Widget chip(ImagePackUsage u, String label) => FilterChip(
          label: Text(label),
          selected: uses(u),
          showCheckmark: false,
          shape: const StadiumBorder(),
          side: BorderSide.none,
          backgroundColor: cs.surfaceContainerHigh,
          selectedColor: cs.primaryContainer,
          onSelected: (_) {
            controller.toggleUsage(imageCode, u);
            setLocal(() {});
          },
        );
        void save() {
          controller.submitImageAction(imageCode, image, text);
          Navigator.of(context).pop();
        }

        return Padding(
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
              Row(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: _EmoteImage(image.url),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: TextField(
                      controller: text,
                      autocorrect: false,
                      maxLength: 128,
                      decoration: InputDecoration(
                        hintText: L10n.of(context).emoteShortcode,
                        prefixText: ':',
                        suffixText: ':',
                        counter: const SizedBox.shrink(),
                      ),
                      onSubmitted: (_) => save(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  chip(ImagePackUsage.sticker, L10n.of(context).useAsSticker),
                  chip(ImagePackUsage.emoticon, L10n.of(context).useAsEmoji),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: cs.errorContainer,
                        foregroundColor: cs.onErrorContainer,
                      ),
                      onPressed: () {
                        controller.removeImageAction(imageCode);
                        Navigator.of(context).pop();
                      },
                      child: Text(L10n.of(context).delete),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: save,
                      child: Text(L10n.of(context).save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  ).whenComplete(text.dispose);
}

class _EmoteImage extends StatelessWidget {
  final Uri mxc;

  const _EmoteImage(this.mxc);

  @override
  Widget build(BuildContext context) {
    const size = 44.0;
    final key = 'sticker_preview_$mxc';
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () =>
          showVibeDialog(context: context, builder: (_) => MxcImageViewer(mxc)),
      child: MxcImage(
        key: ValueKey(key),
        cacheKey: key,
        uri: mxc,
        fit: BoxFit.contain,
        width: size,
        height: size,
        isThumbnail: true,
        animated: true,
      ),
    );
  }
}

class SubmitLineIntent extends Intent {}
