// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat_search/chat_search_files_tab.dart';
import 'package:vibe/vibe/screens/chat_search/chat_search_images_tab.dart';
import 'package:vibe/vibe/screens/chat_search/chat_search_message_tab.dart';
import 'package:vibe/vibe/screens/chat_search/chat_search_page.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:vibe/widgets/layouts/max_width_body.dart';
import 'package:flutter/material.dart';

class ChatSearchView extends StatelessWidget {
  final ChatSearchController controller;

  const ChatSearchView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final room = controller.room;
    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: Text(L10n.of(context).oopsSomethingWentWrong)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(L10n.of(context).youAreNoLongerParticipatingInThisChat),
          ),
        ),
      );
    }

    final cs = Theme.of(context).colorScheme;
    final tabs = [
      L10n.of(context).messages,
      L10n.of(context).gallery,
      L10n.of(context).files,
    ];

    return Scaffold(
      body: MaxWidthBody(
        withScrolling: false,
        child: Column(
          children: [
            if (VibeThemes.isThreeColumnMode(context))
              const SizedBox(height: 16),
            // back, and the search box beside it
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: cs.surfaceContainerHigh,
                        foregroundColor: cs.onSurface,
                        fixedSize: const Size(46, 46),
                      ),
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(KeeprIcons.arrow_back),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: controller.searchController,
                        onSubmitted: (_) => controller.restartSearch(),
                        autofocus: true,
                        enabled: controller.tabController.index == 0,
                        style: const TextStyle(fontSize: 16),
                        decoration: InputDecoration(
                          hintText: L10n.of(context).searchIn(
                            room.getLocalizedDisplayname(
                              MatrixLocals(L10n.of(context)),
                            ),
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                          prefixIcon: const Icon(KeeprIcons.search),
                          filled: true,
                          fillColor: cs.surfaceContainerHigh,
                          border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          hintStyle: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Messages, Photos, Files as chips
            AnimatedBuilder(
              animation: controller.tabController,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Row(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      ChoiceChip(
                        label: Text(tabs[i]),
                        selected: controller.tabController.index == i,
                        showCheckmark: false,
                        onSelected: (_) => controller.tabController.animateTo(i),
                        shape: const StadiumBorder(),
                        side: BorderSide.none,
                        backgroundColor: cs.surfaceContainerHigh,
                        selectedColor: cs.primaryContainer,
                        labelStyle: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: controller.tabController.index == i
                              ? cs.onPrimaryContainer
                              : cs.onSurfaceVariant,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: controller.tabController,
                children: [
                  ChatSearchMessageTab(
                    searchQuery: controller.searchController.text,
                    room: room,
                    onStartSearch: controller.startSearch,
                    events: controller.messages,
                    endReached: controller.messagesEndReached,
                    isLoading: controller.isLoading,
                    searchedUntil: controller.searchedUntil,
                  ),
                  ChatSearchImagesTab(
                    room: room,
                    onStartSearch: controller.startSearch,
                    events: controller.images,
                    endReached: controller.imagesEndReached,
                    isLoading: controller.isLoading,
                    searchedUntil: controller.searchedUntil,
                  ),
                  ChatSearchFilesTab(
                    room: room,
                    onStartSearch: controller.startSearch,
                    events: controller.files,
                    endReached: controller.filesEndReached,
                    isLoading: controller.isLoading,
                    searchedUntil: controller.searchedUntil,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
