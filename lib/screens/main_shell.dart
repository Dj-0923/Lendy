// lib/screens/main_shell.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/equipment_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/request_provider.dart';
import '../theme/app_colors.dart';
import 'browse_screen.dart';
import 'my_requests_screen.dart';
import 'message_screen.dart';
import 'notification_screen.dart';
import 'qr_scan_screen.dart';
import 'profile_screen.dart';
import '../utils/responsive_layout.dart';
import '../widgets/app_notice.dart';

/// Hosts the main dashboard tabs for Student and Faculty accounts.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  int _previousTabIndex = 0;
  int _browseRefreshCount = 0;
  int _browseScrollResetToken = 0;
  DateTime? _lastBackPress;
  bool _hasOpenedMessages = false;
  late final List<ScrollController> _tabScrollControllers = List.generate(
    _notificationsTabIndex + 1,
    (_) => ScrollController(),
  );

  static const int _homeTabIndex = 0;
  static const int _loansTabIndex = 1;
  static const int _messagesTabIndex = 2;
  static const int _profileTabIndex = 3;
  static const int _notificationsTabIndex = 4;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateNotificationPage();
  }

  void _updateNotificationPage() {
    final page = switch (_currentIndex) {
      _loansTabIndex => 'loans',
      _messagesTabIndex => 'messages',
      _profileTabIndex => 'profile',
      _notificationsTabIndex => 'notifications',
      _ => 'home',
    };
    context.read<NotificationProvider?>()?.setActivePage(page);
    context.read<RequestProvider?>()?.setLoanPageVisible(
      _currentIndex == _loansTabIndex,
    );
  }

  void _goToTab(int index) {
    final changedTab = _currentIndex != index;
    if (index == _loansTabIndex || index == _notificationsTabIndex) {
      unawaited(
        context.read<NotificationProvider?>()?.markNotificationPageSeen() ??
            Future<void>.value(),
      );
    }
    if (index == _messagesTabIndex) {
      _hasOpenedMessages = true;
      unawaited(
        context
                .read<NotificationProvider?>()
                ?.markAdminChatNotificationsRead() ??
            Future<void>.value(),
      );
    }
    setState(() {
      if (changedTab && index == _homeTabIndex) {
        _browseScrollResetToken++;
      }
      if (_currentIndex != _notificationsTabIndex) {
        _previousTabIndex = _currentIndex;
      }
      _currentIndex = index;
      _lastBackPress = null;
    });
    if (changedTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final controller = _tabScrollControllers[index];
        if (mounted && controller.hasClients) controller.jumpTo(0);
      });
    }
    _updateNotificationPage();
  }

  void _openNotifications() => _goToTab(_notificationsTabIndex);

  void _handleHomeTap() {
    if (_currentIndex != _homeTabIndex) {
      _goToTab(_homeTabIndex);
      return;
    }

    context.read<EquipmentProvider>().resetBrowseFilters();
    setState(() {
      _browseRefreshCount++;
      _lastBackPress = null;
    });
  }

  void _openScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const QrScanScreen()),
    );
  }

  void _handleBackPress() {
    if (_currentIndex == _messagesTabIndex) {
      _goToTab(
        _previousTabIndex == _notificationsTabIndex
            ? _homeTabIndex
            : _previousTabIndex,
      );
      return;
    }
    if (_currentIndex == _notificationsTabIndex) {
      _goToTab(_homeTabIndex);
      return;
    }
    if (_currentIndex != _homeTabIndex) {
      _goToTab(_homeTabIndex);
      return;
    }

    final now = DateTime.now();
    final pressedTwice =
        _lastBackPress != null &&
        now.difference(_lastBackPress!) < const Duration(seconds: 2);
    if (pressedTwice) {
      SystemNavigator.pop();
      return;
    }

    _lastBackPress = now;
    AppNotice.show(context, 'Tap again to exit');
  }

  @override
  void dispose() {
    for (final controller in _tabScrollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider?>()?.currentUser?.id ?? '';
    final notificationProvider = context.watch<NotificationProvider?>();
    final requestProvider = context.watch<RequestProvider?>();
    final unreadLoanUpdates =
        (notificationProvider?.unseenLoanUpdateCount ?? 0) +
        (requestProvider?.rejectedReturnCount(userId) ?? 0);
    final loanBadgeCount =
        unreadLoanUpdates + (requestProvider?.dueSoonCount(userId) ?? 0);
    final screens = [
      BrowseScreen(
        key: ValueKey(_browseRefreshCount),
        scrollResetToken: _browseScrollResetToken,
        onProfileTap: () => _goToTab(_profileTabIndex),
        onNotificationTap: _openNotifications,
      ),
      MyRequestsScreen(onBackTap: () => _goToTab(_homeTabIndex)),
      _hasOpenedMessages
          ? MessageScreen(
              onBackTap: () => _goToTab(
                _previousTabIndex == _notificationsTabIndex
                    ? _homeTabIndex
                    : _previousTabIndex,
              ),
            )
          : const SizedBox.shrink(),
      ProfileScreen(
        onBack: () => _goToTab(_homeTabIndex),
        scrollController: _tabScrollControllers[_profileTabIndex],
      ),
      NotificationScreen(onBackTap: () => _goToTab(_homeTabIndex)),
    ];
    final tabScreens = List<Widget>.generate(
      screens.length,
      (index) => PrimaryScrollController(
        controller: _tabScrollControllers[index],
        child: screens[index],
      ),
    );

    final isOnProfileTab = _currentIndex == _profileTabIndex;
    final isOnNotificationsTab = _currentIndex == _notificationsTabIndex;
    final isOnMessagesTab = _currentIndex == _messagesTabIndex;
    final isOnLoansTab = _currentIndex == _loansTabIndex;

    final useNavigationRail =
        MediaQuery.sizeOf(context).width >= ResponsiveAppFrame.wideBreakpoint;
    final showNavigationRail =
        useNavigationRail && !isOnMessagesTab && !isOnLoansTab;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBackPress();
      },
      child: Scaffold(
        body: showNavigationRail
            ? Row(
                children: [
                  SafeArea(
                    child: NavigationRail(
                      selectedIndex: _currentIndex <= _profileTabIndex
                          ? _currentIndex
                          : _homeTabIndex,
                      onDestinationSelected: (index) {
                        if (index == _homeTabIndex) {
                          _handleHomeTap();
                        } else {
                          _goToTab(index);
                        }
                      },
                      labelType: NavigationRailLabelType.all,
                      selectedIconTheme: const IconThemeData(
                        color: AppColors.primaryLight,
                      ),
                      unselectedIconTheme: const IconThemeData(
                        color: Colors.grey,
                      ),
                      selectedLabelTextStyle: const TextStyle(
                        color: AppColors.primaryLight,
                        fontWeight: FontWeight.w600,
                      ),
                      destinations: [
                        const NavigationRailDestination(
                          icon: Icon(Icons.home_outlined),
                          label: Text('Home'),
                        ),
                        NavigationRailDestination(
                          icon: _NavigationRailBadgeIcon(
                            icon: Icons.bookmark_outline,
                            badgeCount: loanBadgeCount,
                          ),
                          selectedIcon: _NavigationRailBadgeIcon(
                            icon: Icons.bookmark,
                            badgeCount: loanBadgeCount,
                          ),
                          label: Text('Loans'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.forum_outlined),
                          label: Text('Messages'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.person_outline),
                          label: Text('Profile'),
                        ),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: IndexedStack(
                      index: _currentIndex,
                      children: tabScreens,
                    ),
                  ),
                ],
              )
            : IndexedStack(index: _currentIndex, children: tabScreens),
        // Notifications are opened from the dashboard header instead of the
        // bottom navigation.
        floatingActionButton:
            useNavigationRail ||
                isOnMessagesTab ||
                isOnLoansTab ||
                isOnProfileTab ||
                isOnNotificationsTab
            ? null
            : FloatingActionButton(
                key: const Key('main-scan-button'),
                onPressed: _openScanner,
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primaryLight,
                elevation: 3,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.primaryLight, width: 1.5),
                ),
                child: const Icon(Icons.qr_code_scanner_rounded, size: 26),
              ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar:
            useNavigationRail ||
                isOnMessagesTab ||
                isOnLoansTab ||
                isOnProfileTab ||
                isOnNotificationsTab
            ? null
            : BottomAppBar(
                shape: const CircularNotchedRectangle(),
                notchMargin: 7,
                color: Colors.white,
                elevation: 8,
                child: SizedBox(
                  height: 62,
                  child: Row(
                    children: [
                      Expanded(
                        child: _NavigationButton(
                          label: 'Home',
                          icon: Icons.home_outlined,
                          selectedIcon: Icons.home,
                          selected: _currentIndex == _homeTabIndex,
                          onTap: _handleHomeTap,
                        ),
                      ),
                      Expanded(
                        child: _NavigationButton(
                          label: 'Loans',
                          icon: Icons.bookmark_border,
                          selectedIcon: Icons.bookmark,
                          selected: _currentIndex == _loansTabIndex,
                          onTap: () => _goToTab(_loansTabIndex),
                          badgeCount: loanBadgeCount,
                          badgeDescription: 'due soon or unread updates',
                        ),
                      ),
                      SizedBox(
                        width: 56,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              'Scan',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _NavigationButton(
                          label: 'Messages',
                          icon: Icons.forum_outlined,
                          selectedIcon: Icons.forum,
                          selected: _currentIndex == _messagesTabIndex,
                          onTap: () => _goToTab(_messagesTabIndex),
                          badgeCount:
                              notificationProvider?.unreadAdminChatCount ?? 0,
                        ),
                      ),
                      Expanded(
                        child: _NavigationButton(
                          label: 'Profile',
                          icon: Icons.person_outline,
                          selectedIcon: Icons.person,
                          selected: _currentIndex == _profileTabIndex,
                          onTap: () => _goToTab(_profileTabIndex),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _NavigationRailBadgeIcon extends StatelessWidget {
  const _NavigationRailBadgeIcon({
    required this.icon,
    required this.badgeCount,
  });

  final IconData icon;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: badgeCount > 0
          ? '$badgeCount due soon or unread loan updates'
          : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon),
          if (badgeCount > 0)
            Positioned(
              top: -6,
              right: -9,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: const BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeCount > 9 ? '9+' : '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavigationButton extends StatelessWidget {
  const _NavigationButton({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
    this.badgeDescription = 'new updates',
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;
  final String badgeDescription;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primaryLight : Colors.grey;
    return Semantics(
      button: true,
      selected: selected,
      label: badgeCount > 0 ? '$label, $badgeCount $badgeDescription' : label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(selected ? selectedIcon : icon, color: color, size: 22),
                if (badgeCount > 0)
                  Positioned(
                    key: Key('${label.toLowerCase()}-nav-badge'),
                    top: -6,
                    right: -10,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: const BoxDecoration(
                        color: Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badgeCount > 9 ? '9+' : '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
