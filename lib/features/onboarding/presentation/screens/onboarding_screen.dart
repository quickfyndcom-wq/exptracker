import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../data/repositories/onboarding_repository.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  int _index = 0;

  final _name = TextEditingController();
  String _country = 'AE';
  String _primary = AppConstants.defaultPrimaryCurrency;
  String _secondary = AppConstants.defaultSecondaryCurrency;
  final _salary = TextEditingController();
  final _salaryDay = TextEditingController(text: '1');
  final _cash = TextEditingController();
  final _bankName = TextEditingController();
  final _bankBalance = TextEditingController();
  final _familySupport = TextEditingController();
  final _savingsTarget = TextEditingController();
  final _pin = TextEditingController();
  bool _biometric = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _page.dispose();
    _name.dispose();
    _salary.dispose();
    _salaryDay.dispose();
    _cash.dispose();
    _bankName.dispose();
    _bankBalance.dispose();
    _familySupport.dispose();
    _savingsTarget.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_name.text.trim().isEmpty) {
        throw Exception('Name is required');
      }
      final banks = <SeedAccount>[];
      if (_bankName.text.trim().isNotEmpty &&
          _bankBalance.text.trim().isNotEmpty) {
        banks.add(
          SeedAccount(
            name: _bankName.text.trim(),
            type: AccountType.salary,
            balance: Money.fromMajorString(_bankBalance.text, _primary),
            bankName: _bankName.text.trim(),
          ),
        );
      }
      await ref.read(onboardingRepositoryProvider).complete(
            OnboardingData(
              name: _name.text.trim(),
              countryCode: _country,
              primaryCurrency: _primary,
              secondaryCurrency: _secondary,
              monthlySalary: _salary.text.trim().isEmpty
                  ? null
                  : Money.fromMajorString(_salary.text, _primary),
              salaryDay: int.tryParse(_salaryDay.text),
              cashBalance: _cash.text.trim().isEmpty
                  ? null
                  : Money.fromMajorString(_cash.text, _primary),
              bankAccounts: banks,
              monthlyFamilySupport: _familySupport.text.trim().isEmpty
                  ? null
                  : Money.fromMajorString(_familySupport.text, _primary),
              monthlySavingsTarget: _savingsTarget.text.trim().isEmpty
                  ? null
                  : Money.fromMajorString(_savingsTarget.text, _primary),
              pin: _pin.text.trim().isEmpty ? null : _pin.text.trim(),
              enableBiometric: _biometric,
            ),
          );
      if (mounted) context.go(AppRoutes.login);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_index < 4) {
      _page.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: Theme.of(context).brightness == Brightness.dark
                ? const [AppColors.navy, AppColors.navyMid]
                : const [Color(0xFFE0F7FA), AppColors.mist, Colors.white],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Row(
                  children: [
                    BrandLogo(
                      onDark: Theme.of(context).brightness == Brightness.dark,
                      height: 32,
                    ),
                    const Spacer(),
                    ColorAccentBadge(
                      label: 'Step ${_index + 1}/5',
                      color: AppColors.emerald,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (_index + 1) / 5,
                    minHeight: 6,
                    backgroundColor: AppColors.cyan.withValues(alpha: 0.15),
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _page,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    _pageProfile(),
                    _pageCurrency(),
                    _pageBalances(),
                    _pageGoals(),
                    _pageSecurity(),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              AnimatedPadding(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + bottomInset * 0.05),
                child: Row(
                  children: [
                    if (_index > 0)
                      OutlinedButton(
                        onPressed: () => _page.previousPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOut,
                        ),
                        child: const Text('Back'),
                      ),
                    const Spacer(),
                    if (_index < 4)
                      TextButton(onPressed: _next, child: const Text('Skip')),
                    const SizedBox(width: 8),
                    FinPrimaryButton(
                      label: _index == 4
                          ? (_saving ? 'Saving…' : 'Get started')
                          : 'Continue',
                      loading: _saving,
                      onPressed: _saving ? null : _next,
                      icon: _index == 4 ? Icons.check_circle : Icons.arrow_forward,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pageProfile() {
    return _OnboardPane(
      title: 'About you',
      subtitle: 'Personalize your finance workspace.',
      child: ResponsiveFormGrid(
        children: [
          FinTextField(
            controller: _name,
            label: 'Your name',
            hint: 'e.g. Rohith',
            prefixIcon: Icons.person_outline,
            textCapitalization: TextCapitalization.words,
            autofocus: true,
          ),
          FinDropdown<String>(
            value: _country,
            label: 'Country of residence',
            prefixIcon: Icons.public,
            items: const [
              DropdownMenuItem(value: 'AE', child: Text('United Arab Emirates')),
              DropdownMenuItem(value: 'IN', child: Text('India')),
              DropdownMenuItem(value: 'SA', child: Text('Saudi Arabia')),
              DropdownMenuItem(value: 'QA', child: Text('Qatar')),
              DropdownMenuItem(value: 'US', child: Text('United States')),
              DropdownMenuItem(value: 'GB', child: Text('United Kingdom')),
            ],
            onChanged: (v) => setState(() => _country = v ?? 'AE'),
          ),
        ],
      ),
    );
  }

  Widget _pageCurrency() {
    return _OnboardPane(
      title: 'Currencies & salary',
      subtitle: 'Defaults: AED primary, INR secondary.',
      child: ResponsiveFormGrid(
        children: [
          FinDropdown<String>(
            value: _primary,
            label: 'Primary currency',
            prefixIcon: Icons.currency_exchange,
            items: CurrencyCatalog.popular
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => _primary = v ?? 'AED'),
          ),
          FinDropdown<String>(
            value: _secondary,
            label: 'Secondary currency',
            prefixIcon: Icons.attach_money,
            items: CurrencyCatalog.popular
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => _secondary = v ?? 'INR'),
          ),
          FinAmountField(
            controller: _salary,
            label: 'Monthly salary',
            currency: _primary,
            helper: 'Optional — edit later',
          ),
          FinTextField(
            controller: _salaryDay,
            label: 'Salary receiving day',
            hint: '1–31',
            prefixIcon: Icons.event,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ],
      ),
    );
  }

  Widget _pageBalances() {
    return _OnboardPane(
      title: 'Starting balances',
      subtitle: 'Add what you have today. Skip anything optional.',
      child: ResponsiveFormGrid(
        children: [
          FinAmountField(
            controller: _cash,
            label: 'Cash balance',
            currency: _primary,
          ),
          FinTextField(
            controller: _bankName,
            label: 'Bank / salary account',
            hint: 'e.g. Emirates NBD',
            prefixIcon: Icons.account_balance,
            textCapitalization: TextCapitalization.words,
          ),
          FinAmountField(
            controller: _bankBalance,
            label: 'Bank balance',
            currency: _primary,
          ),
        ],
      ),
    );
  }

  Widget _pageGoals() {
    return _OnboardPane(
      title: 'Monthly targets',
      subtitle: 'Family support and savings goals keep planning clear.',
      child: ResponsiveFormGrid(
        children: [
          FinAmountField(
            controller: _familySupport,
            label: 'Family support',
            currency: _primary,
          ),
          FinAmountField(
            controller: _savingsTarget,
            label: 'Savings target',
            currency: _primary,
          ),
        ],
      ),
    );
  }

  Widget _pageSecurity() {
    return _OnboardPane(
      title: 'Protect your data',
      subtitle: 'PIN and biometrics stay on this device.',
      child: Column(
        children: [
          FinTextField(
            controller: _pin,
            label: 'App PIN (optional)',
            helper: '4 digits. Leave blank to skip.',
            prefixIcon: Icons.lock_outline,
            obscureText: true,
            maxLength: AppConstants.pinLength,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 8),
          Card(
            color: AppColors.cyan.withValues(alpha: 0.08),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              secondary: const Icon(Icons.fingerprint, color: AppColors.cyan),
              title: const Text('Enable biometric unlock'),
              subtitle: const Text(
                'Face ID / fingerprint — confirmed on this device',
              ),
              value: _biometric,
              activeThumbColor: AppColors.emerald,
              onChanged: (v) async {
                if (!v) {
                  setState(() => _biometric = false);
                  return;
                }
                final security = ref.read(securityServiceProvider);
                if (!await security.canCheckBiometrics()) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No biometrics enrolled. Add Face ID / fingerprint in system settings.',
                      ),
                    ),
                  );
                  return;
                }
                final ok = await security.enableBiometricUnlock(
                  reason: 'Confirm biometrics for FinTrack',
                );
                if (!mounted) return;
                setState(() => _biometric = ok);
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Biometric confirmation cancelled'),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardPane extends StatelessWidget {
  const _OnboardPane({
    required this.title,
    required this.child,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ResponsiveBody(
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.slate,
                  ),
            ),
          ],
          const SizedBox(height: 18),
          child,
          SizedBox(height: MediaQuery.viewInsetsOf(context).bottom + 24),
        ],
      ),
    );
  }
}
