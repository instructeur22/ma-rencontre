import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../core/theme/akwaba_theme.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/chat/application/chat_controller.dart';
import '../features/dates/application/dates_controller.dart';
import '../features/discover/application/discover_controller.dart';
import '../features/likes/application/likes_controller.dart';
import '../features/payments/application/wallet_controller.dart';
import '../features/profile/application/profile_controller.dart';
import '../features/safety/application/safety_controller.dart';
import 'router.dart';

class AkwabaApp extends ConsumerStatefulWidget {
  const AkwabaApp({
    super.key,
    this.useGoogleFonts = true,
  });

  final bool useGoogleFonts;

  @override
  ConsumerState<AkwabaApp> createState() => _AkwabaAppState();
}

class _AkwabaAppState extends ConsumerState<AkwabaApp> {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<ApiException>? _caurisSub;

  @override
  void initState() {
    super.initState();
    _caurisSub =
        ref.read(apiClientProvider).onInsufficientCauris.listen((error) {
      final router = ref.read(routerProvider);
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(error.message),
          action: SnackBarAction(
            label: 'Cauris',
            onPressed: () => router.go('/store'),
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _caurisSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      authControllerProvider.select((s) => s.user?.id),
      (previous, next) {
        if (previous != next) {
          ref.invalidate(discoverControllerProvider);
          ref.invalidate(likesControllerProvider);
          ref.invalidate(chatThreadsControllerProvider);
          ref.invalidate(chatRoomControllerProvider);
          ref.invalidate(datesControllerProvider);
          ref.invalidate(walletControllerProvider);
          ref.invalidate(profileControllerProvider);
          ref.invalidate(safetyControllerProvider);
        }
      },
    );

    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'AKWABA',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      theme: AkwabaTheme.light(useGoogleFonts: widget.useGoogleFonts),
      routerConfig: router,
    );
  }
}
