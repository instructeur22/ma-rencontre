import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/akwaba_theme.dart';
import '../core/widgets/akwaba_logo.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/screens/forgot_password_screen.dart';
import '../features/auth/presentation/screens/welcome_auth_screen.dart';
import '../features/auth/presentation/screens/whatsapp_otp_screen.dart';
import '../features/chat/application/chat_controller.dart';
import '../features/chat/data/chat_models.dart';
import '../features/chat/presentation/screens/chat_conversation_screen.dart';
import '../features/chat/presentation/screens/chat_tab_screen.dart';
import '../features/chat/presentation/widgets/direct_message_dialog.dart';
import '../features/dates/application/dates_controller.dart';
import '../features/dates/presentation/screens/dates_tab_screen.dart';
import '../features/discover/presentation/screens/discover_tab_screen.dart';
import '../features/likes/application/likes_controller.dart';
import '../features/likes/presentation/screens/likes_tab_screen.dart';
import '../features/payments/presentation/screens/wallet_tab_screen.dart';
import '../features/profile/presentation/screens/profile_tab_screen.dart';

class RouterRefreshNotifier extends ChangeNotifier {
  RouterRefreshNotifier(this._ref) {
    _sub = _ref.listen<AuthState>(
      authControllerProvider,
      (_, _) => notifyListeners(),
    );
  }

  final Ref _ref;
  late final ProviderSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (auth.status == AuthStatus.initializing) {
        return loc == '/splash' ? null : '/splash';
      }

      if (!auth.isAuthenticated) {
        if (loc == '/auth' || loc == '/auth/forgot-password') {
          return null;
        }
        return '/auth';
      }

      if (loc == '/splash' ||
          loc == '/auth' ||
          loc == '/auth/forgot-password') {
        return '/discover';
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _SplashScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => const WelcomeAuthScreen(),
      ),
      GoRoute(
        path: '/auth/forgot-password',
        builder: (context, state) => ForgotPasswordScreen(
          initialIdentifier: state.extra as String?,
        ),
      ),
      GoRoute(
        path: '/auth/otp',
        builder: (context, state) => WhatsAppOtpScreen(
          initialPhone: state.extra as String?,
        ),
      ),
      GoRoute(
        path: '/chat/:matchId',
        builder: (context, state) => ChatConversationScreen(
          matchId: state.pathParameters['matchId'] ?? '',
          initialPartner: state.extra as ChatPartner?,
          onInsufficientCauris: () => context.go('/store'),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AkwabaShellScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/discover',
                builder: (context, state) => DiscoverTabScreen(
                  onOpenChat: (matchId) => context.push('/chat/$matchId'),
                  onOpenDirectDm: (profile, presetText) =>
                      showDirectMessageDialog(
                    context,
                    target: DirectDmTarget(
                      id: profile.id,
                      name: profile.name,
                      commune: profile.commune,
                      avatarUrl: profile.avatarUrl,
                    ),
                    initialMessage: presetText ?? '',
                    onInsufficientCauris: () => context.go('/store'),
                    onSentOpenChat: (matchId) => context.push('/chat/$matchId'),
                  ),
                  onInsufficientCauris: () => context.go('/store'),
                  onOpenPassport: () => context.go('/profile'),
                  onProfileBlocked: (profileId) {
                    ref
                        .read(datesControllerProvider.notifier)
                        .removeBlockedMember(profileId);
                    unawaited(
                      ref
                          .read(likesControllerProvider.notifier)
                          .loadAll(silent: true),
                    );
                    unawaited(
                      ref
                          .read(chatThreadsControllerProvider.notifier)
                          .refreshSilently(),
                    );
                  },
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/dates',
                builder: (context, state) => DatesTabScreen(
                  onOpenChat: (matchId) => context.push('/chat/$matchId'),
                  onInsufficientCauris: () => context.go('/store'),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/likes',
                builder: (context, state) => LikesTabScreen(
                  onOpenChat: (matchId) => context.push('/chat/$matchId'),
                  onInsufficientCauris: () => context.go('/store'),
                  onGoToDiscover: () => context.go('/discover'),
                  onOpenDirectDm: (profile, presetText) =>
                      showDirectMessageDialog(
                    context,
                    target: DirectDmTarget(
                      id: profile.id,
                      name: profile.name,
                      commune: profile.commune,
                      avatarUrl: profile.avatarUrl,
                    ),
                    initialMessage: presetText ?? '',
                    onInsufficientCauris: () => context.go('/store'),
                    onSentOpenChat: (matchId) => context.push('/chat/$matchId'),
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/chat',
                builder: (context, state) => ChatTabScreen(
                  onOpenConversation: (thread) => context.push(
                    '/chat/${thread.id}',
                    extra: thread.partner,
                  ),
                  onInsufficientCauris: () => context.go('/store'),
                  onGoDiscover: () => context.go('/discover'),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/store',
                builder: (context, state) => const WalletTabScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileTabScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class AkwabaShellScaffold extends ConsumerWidget {
  const AkwabaShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final unreadMessages = ref.watch(
      chatThreadsControllerProvider.select((s) => s.unreadTotal),
    );
    final newAdmirers = ref.watch(
      likesControllerProvider.select((s) => s.admirers.length),
    );
    final locationLabel = user == null
        ? 'Abidjan'
        : (user.passportActive && user.passportTargetCity.isNotEmpty
            ? 'Passeport • ${user.passportTargetCity}'
            : user.commune);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: <Widget>[
            const AkwabaLogo(showTag: false, compact: true),
            const SizedBox(width: 10),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AkwabaColors.warm,
                  borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                ),
                child: Text(
                  locationLabel,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AkwabaColors.inkSoft,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (user?.incognito == true)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AkwabaColors.ink,
                  borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                ),
                child: const Text(
                  'Incognito',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              key: const Key('shell_cauris_chip'),
              backgroundColor: AkwabaColors.goldSoft,
              side: const BorderSide(color: AkwabaColors.border),
              avatar: const Icon(
                Icons.toll_rounded,
                size: 16,
                color: AkwabaColors.gold,
              ),
              label: Text(
                '${user?.caurisBalance ?? 0} Cauris',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AkwabaColors.ink,
                ),
              ),
              onPressed: () => navigationShell.goBranch(4),
            ),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Découvrir',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Safe Dates',
          ),
          NavigationDestination(
            icon: _NavBadge(
              count: newAdmirers,
              child: const Icon(Icons.favorite_outline),
            ),
            selectedIcon: _NavBadge(
              count: newAdmirers,
              child: const Icon(Icons.favorite),
            ),
            label: 'Matchs',
          ),
          NavigationDestination(
            icon: _NavBadge(
              count: unreadMessages,
              child: const Icon(Icons.chat_bubble_outline),
            ),
            selectedIcon: _NavBadge(
              count: unreadMessages,
              child: const Icon(Icons.chat_bubble),
            ),
            label: 'Salon',
          ),
          NavigationDestination(
            icon: Icon(Icons.toll_outlined),
            selectedIcon: Icon(Icons.toll),
            label: 'Cauris',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _NavBadge extends StatelessWidget {
  const _NavBadge({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) {
      return child;
    }
    return Badge(
      label: Text(count > 99 ? '99+' : '$count'),
      child: child,
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AkwabaLogo(),
            SizedBox(height: 20),
            CircularProgressIndicator(color: AkwabaColors.terracotta),
          ],
        ),
      ),
    );
  }
}

