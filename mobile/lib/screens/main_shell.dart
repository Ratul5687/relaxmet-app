import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/mini_player.dart';
import 'audio_screen.dart';
import 'home_screen.dart';
import 'mood_screen.dart';
import 'profile_screen.dart';
import 'saved_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  var _index = 0;

  void _selectTab(int value) => setState(() => _index = value);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(
            onOpenMood: () => _selectTab(1),
            onOpenAudio: () => _selectTab(2),
            onOpenProfile: () => _selectTab(4),
          ),
          const MoodScreen(),
          const AudioScreen(),
          const SavedScreen(),
          ProfileScreen(onOpenSaved: () => _selectTab(3)),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0C1F37), AppColors.navy],
                ),
                border: Border(
                  top: BorderSide(
                    color: AppColors.cyan.withValues(alpha: 0.18),
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF020A18).withValues(alpha: 0.42),
                    blurRadius: 24,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _selectTab,
                destinations: [
                  NavigationDestination(
                    key: const Key('tab-home'),
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home_rounded),
                    label: context.tr('হোম', 'Home'),
                  ),
                  NavigationDestination(
                    key: const Key('tab-mood'),
                    icon: const Icon(Icons.mood_outlined),
                    selectedIcon: const Icon(Icons.mood_rounded),
                    label: context.tr('মুড', 'Mood'),
                  ),
                  NavigationDestination(
                    key: const Key('tab-audio'),
                    icon: const Icon(Icons.headphones_outlined),
                    selectedIcon: const Icon(Icons.headphones_rounded),
                    label: context.tr('অডিও', 'Audio'),
                  ),
                  NavigationDestination(
                    key: const Key('tab-saved'),
                    icon: const Icon(Icons.bookmark_border_rounded),
                    selectedIcon: const Icon(Icons.bookmark_rounded),
                    label: context.tr('সংরক্ষিত', 'Saved'),
                  ),
                  NavigationDestination(
                    key: const Key('tab-profile'),
                    icon: const Icon(Icons.person_outline_rounded),
                    selectedIcon: const Icon(Icons.person_rounded),
                    label: context.tr('প্রোফাইল', 'Profile'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
