import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../core/theme/akwaba_theme.dart';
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
