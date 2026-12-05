import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/cloud_session_store.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/brand_logo.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    final complete = await ref.read(onboardingRepositoryProvider).isComplete();
    final security = ref.read(securityServiceProvider);
    final store = CloudSessionStore();
    final signedIn = await store.isConnected;
    final recents = await store.recentAccounts();

    if (!complete) {
      context.go(AppRoutes.onboarding);
      return;
    }

    // Prefer account login so data can restore after reinstall.
    if (!signedIn) {
      if (recents.isNotEmpty || await security.hasPin()) {
        context.go(AppRoutes.login);
        return;
      }
      // First-time after onboarding → show sign-in (can skip offline).
      context.go(AppRoutes.login);
      return;
    }

    if (await security.hasPin() && await security.isLocked()) {
      context.go(AppRoutes.lock);
      return;
    }
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF07111F), Color(0xFF12203A), Color(0xFF0B1730)],
          ),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandLogo(onDark: true, height: 56),
              SizedBox(height: 18),
              Text(
                'Personal finance, clearly tracked',
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
