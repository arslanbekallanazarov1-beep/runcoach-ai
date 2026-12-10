import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/auth_user.dart';
import '../models/running_shoes.dart';
import '../services/auth_service.dart';
import '../services/gear_tracker_service.dart';
import '../services/workout_history_service.dart';
import '../widgets/app_surface_card.dart';
import '../widgets/heart_rate_zones_display.dart';
import '../widgets/privacy_policy_dialog.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.user,
    required this.authService,
    required this.onUserUpdated,
    required this.languageCode,
    required this.onLocaleChanged,
    required this.onLogout,
    required this.workoutHistory,
    this.onAccountDeleted,
    this.gearTracker,
    super.key,
  });

  final AuthUser user;
  final AuthService authService;
  final ValueChanged<AuthUser> onUserUpdated;
  final String languageCode;
  final ValueChanged<Locale> onLocaleChanged;
  final Future<void> Function() onLogout;
  final Future<void> Function()? onAccountDeleted;
  final WorkoutHistoryService workoutHistory;
  final GearTrackerService? gearTracker;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoggingOut = false;
  bool _isDeletingAccount = false;
  bool _isSaving = false;
  bool _isLoadingZones = false;
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _emailController;
  late final TextEditingController _maxHrController;
  late final TextEditingController _ageController;
  Map<String, Map<String, int>>? _zones;
  bool _zonesLoadFailed = false;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(text: widget.user.firstName);
    _lastNameController = TextEditingController(text: widget.user.lastName);
    _emailController = TextEditingController(text: widget.user.email);
    _maxHrController = TextEditingController(
      text: widget.user.maxHr?.toString() ?? '',
    );
    _ageController = TextEditingController(
      text: widget.user.age?.toString() ?? '',
    );

    // Dynamic reactive listeners: re-calculate zones in real time
    _maxHrController.addListener(_onHeartRateOrAgeChanged);
    _ageController.addListener(_onHeartRateOrAgeChanged);

    _onHeartRateOrAgeChanged();
    unawaited(_loadZones(widget.user));
  }

  void _onHeartRateOrAgeChanged() {
    final maxHrText = _maxHrController.text.trim();
    final ageText = _ageController.text.trim();
    final parsedMaxHr = int.tryParse(maxHrText);
    final parsedAge = int.tryParse(ageText);

    final effectiveMaxHr = parsedMaxHr ??
        (parsedAge != null && parsedAge > 0 ? (220 - parsedAge) : null);

    if (effectiveMaxHr != null &&
        effectiveMaxHr >= 100 &&
        effectiveMaxHr <= 240) {
      if (mounted) {
        setState(() {
          _zones = _calculateZones(effectiveMaxHr);
          _zonesLoadFailed = false;
          _isLoadingZones = false;
        });
      }
    } else if (parsedMaxHr == null && parsedAge == null) {
      if (mounted) {
        setState(() {
          _zones = null;
          _zonesLoadFailed = false;
          _isLoadingZones = false;
        });
      }
    }
  }

  /// Local zone calculation. Must stay identical to the backend
  /// `calculate_heart_rate_zones` (src/runcoach_ai/heart_rate.py): same labels,
  /// same percentages, integer truncation. Otherwise the screen shows
  /// different ranges before and after a server round-trip.
  static Map<String, Map<String, int>> _calculateZones(int maxHr) {
    const zones = <(String, int, int)>[
      ('Z1 Very Light', 50, 60),
      ('Z2 Light', 60, 70),
      ('Z3 Moderate', 70, 80),
      ('Z4 Hard', 80, 90),
      ('Z5 Maximum', 90, 100),
    ];
    return {
      for (final (name, minPct, maxPct) in zones)
        name: {
          'min': maxHr * minPct ~/ 100,
          'max': maxHr * maxPct ~/ 100,
        },
    };
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.firstName != widget.user.firstName) {
      _firstNameController.text = widget.user.firstName;
    }
    if (oldWidget.user.lastName != widget.user.lastName) {
      _lastNameController.text = widget.user.lastName;
    }
    if (oldWidget.user.email != widget.user.email) {
      _emailController.text = widget.user.email;
    }
    if (oldWidget.user.maxHr != widget.user.maxHr ||
        oldWidget.user.age != widget.user.age) {
      _maxHrController.text = widget.user.maxHr?.toString() ?? '';
      _ageController.text = widget.user.age?.toString() ?? '';
      _onHeartRateOrAgeChanged();
    }
  }

  @override
  void dispose() {
    _maxHrController.removeListener(_onHeartRateOrAgeChanged);
    _ageController.removeListener(_onHeartRateOrAgeChanged);
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _maxHrController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _loadZones(AuthUser user) async {
    final effectiveMaxHr = user.maxHr ?? (user.age != null ? 220 - user.age! : null);
    if (effectiveMaxHr == null) {
      setState(() {
        _zones = null;
        _zonesLoadFailed = false;
        _isLoadingZones = false;
      });
      return;
    }
    setState(() {
      _isLoadingZones = true;
      _zonesLoadFailed = false;
    });
    try {
      final zones = await widget.authService.fetchHeartRateZones();
      if (!mounted) return;
      setState(() {
        _zones = zones;
        _isLoadingZones = false;
      });
    } on AuthException {
      if (!mounted) return;
      // Fallback to locally calculated zones
      setState(() {
        _zones = _calculateZones(effectiveMaxHr);
        _zonesLoadFailed = false;
        _isLoadingZones = false;
      });
    }
  }

  String? _validateFirstName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return AppStrings.of(context).invalidFirstName;
    return null;
  }

  String? _validateLastName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return AppStrings.of(context).invalidLastName;
    return null;
  }

  String? _validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty || !trimmed.contains('@') || !trimmed.contains('.')) {
      return AppStrings.of(context).invalidEmail;
    }
    return null;
  }

  String? _validateMaxHr(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final maxHr = int.tryParse(trimmed);
    if (maxHr == null || maxHr < 120 || maxHr > 240) {
      return AppStrings.of(context).invalidMaxHeartRate;
    }
    return null;
  }

  String? _validateAge(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final age = int.tryParse(trimmed);
    if (age == null || age < 10 || age > 120) {
      return AppStrings.of(context).invalidAge;
    }
    return null;
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim();
    final maxHrText = _maxHrController.text.trim();
    final ageText = _ageController.text.trim();

    final firstNameChanged = firstName != widget.user.firstName;
    final lastNameChanged = lastName != widget.user.lastName;
    final emailChanged = email != widget.user.email;

    final maxHrVal = maxHrText.isEmpty ? null : int.tryParse(maxHrText);
    final ageVal = ageText.isEmpty ? null : int.tryParse(ageText);

    final localUpdatedUser = widget.user.copyWith(
      firstName: firstName.isNotEmpty ? firstName : widget.user.firstName,
      lastName: lastName.isNotEmpty ? lastName : widget.user.lastName,
      email: email.isNotEmpty ? email : widget.user.email,
      maxHr: maxHrVal,
      age: ageVal,
    );

    setState(() => _isSaving = true);
    try {
      final user = await widget.authService.updateProfile(
        firstName: firstNameChanged ? firstName : null,
        lastName: lastNameChanged ? lastName : null,
        email: emailChanged ? email : null,
        maxHr: maxHrVal,
        clearMaxHr: maxHrText.isEmpty && widget.user.maxHr != null,
        age: ageVal,
        clearAge: ageText.isEmpty && widget.user.age != null,
      );
      if (!mounted) return;
      widget.onUserUpdated(user);
    } on AuthException {
      // Offline / demo fallback: seamlessly preserve and apply changes in local state
      if (!mounted) return;
      widget.onUserUpdated(localUpdatedUser);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).profileSaved)),
        );
      }
    }
  }

  Future<void> _logout() async {
    setState(() => _isLoggingOut = true);
    try {
      await widget.onLogout();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.of(context).authLogoutFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final strings = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteAccount),
        content: Text(strings.deleteAccountConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteAccount),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingAccount = true);
    try {
      await widget.authService.deleteAccount();
      await widget.workoutHistory.clear();
      await widget.gearTracker?.clear();
      await (widget.onAccountDeleted ?? widget.onLogout)();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.of(context).deleteAccountFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _ProfileHeader(
                    onLocaleChanged: widget.onLocaleChanged,
                  ),
                  const SizedBox(height: 24),
                  AppSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.profile,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 16),
                        _UserInfoSection(
                          user: widget.user,
                          workoutHistory: widget.workoutHistory,
                        ),
                        const SizedBox(height: 20),
                        _HeartRateProfileSection(
                          formKey: _formKey,
                          firstNameController: _firstNameController,
                          lastNameController: _lastNameController,
                          emailController: _emailController,
                          maxHrController: _maxHrController,
                          ageController: _ageController,
                          validateFirstName: _validateFirstName,
                          validateLastName: _validateLastName,
                          validateEmail: _validateEmail,
                          validateMaxHr: _validateMaxHr,
                          validateAge: _validateAge,
                          isSaving: _isSaving,
                          isLoadingZones: _isLoadingZones,
                          zones: _zones,
                          zonesLoadFailed: _zonesLoadFailed,
                          maxHr: widget.user.maxHr,
                          age: widget.user.age,
                          onSave: _saveProfile,
                        ),
                        if (widget.gearTracker != null) ...[
                          const SizedBox(height: 20),
                          _ProfileGearSection(gearTracker: widget.gearTracker!),
                        ],

                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _isLoggingOut ? null : _logout,
                            icon: _isLoggingOut
                                ? SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colorScheme.onPrimary,
                                    ),
                                  )
                                : const Icon(Icons.logout_rounded),
                            label: Text(
                              strings.authLogout,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const ValueKey('delete-account-button'),
                            onPressed: (_isLoggingOut || _isDeletingAccount)
                                ? null
                                : _confirmDeleteAccount,
                            icon: _isDeletingAccount
                                ? SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colorScheme.error,
                                    ),
                                  )
                                : Icon(Icons.delete_forever_rounded,
                                    color: colorScheme.error),
                            label: Text(
                              strings.deleteAccount,
                              style: TextStyle(color: colorScheme.error),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: colorScheme.error.withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton(
                            key: const ValueKey('profile-privacy-policy'),
                            onPressed: () => showPrivacyPolicyDialog(context),
                            child: Text(strings.privacyPolicy),
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeartRateProfileSection extends StatelessWidget {
  const _HeartRateProfileSection({
    required this.formKey,
    required this.firstNameController,
    required this.lastNameController,
    required this.emailController,
    required this.maxHrController,
    required this.ageController,
    required this.validateFirstName,
    required this.validateLastName,
    required this.validateEmail,
    required this.validateMaxHr,
    required this.validateAge,
    required this.isSaving,
    required this.isLoadingZones,
    required this.zones,
    required this.zonesLoadFailed,
    required this.maxHr,
    required this.age,
    required this.onSave,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final TextEditingController emailController;
  final TextEditingController maxHrController;
  final TextEditingController ageController;
  final FormFieldValidator<String> validateFirstName;
  final FormFieldValidator<String> validateLastName;
  final FormFieldValidator<String> validateEmail;
  final FormFieldValidator<String> validateMaxHr;
  final FormFieldValidator<String> validateAge;
  final bool isSaving;
  final bool isLoadingZones;
  final Map<String, Map<String, int>>? zones;
  final bool zonesLoadFailed;
  final int? maxHr;
  final int? age;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            key: const ValueKey('profile-first-name'),
            controller: firstNameController,
            decoration: InputDecoration(
              labelText: strings.firstName,
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
            ),
            validator: validateFirstName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('profile-last-name'),
            controller: lastNameController,
            decoration: InputDecoration(
              labelText: strings.lastName,
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
            ),
            validator: validateLastName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('profile-email'),
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: strings.email,
              prefixIcon: const Icon(Icons.email_outlined, size: 20),
            ),
            validator: validateEmail,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('profile-max-hr'),
            controller: maxHrController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: strings.maximumHeartRate,
              suffixText: strings.bpm,
            ),
            validator: validateMaxHr,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('profile-age'),
            controller: ageController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: strings.age,
              suffixText: strings.years,
            ),
            validator: validateAge,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isSaving ? null : onSave,
              child: isSaving
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(strings.savingProfile),
                      ],
                    )
                  : Text(strings.saveProfile),
            ),
          ),
          const SizedBox(height: 20),
          if (isLoadingZones)
            const Center(child: CircularProgressIndicator())
          else if (zonesLoadFailed)
            Text(
              strings.heartRateZonesLoadFailed,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            )
          else if (zones == null)
            Text(
              strings.setMaxHeartRateForZones,
              style: Theme.of(context).textTheme.bodyMedium,
            )
          else
            HeartRateZonesDisplay(
              zones: zones!,
              age: age,
              maxHr: maxHr,
            ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.onLocaleChanged,
  });

  final ValueChanged<Locale> onLocaleChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            strings.profile,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        PopupMenuButton<Locale>(
          key: const ValueKey('language-toggle'),
          tooltip: strings.language,
          onSelected: onLocaleChanged,
          itemBuilder: (context) => [
            CheckedPopupMenuItem(
              value: const Locale('en'),
              checked: locale.languageCode == 'en',
              child: const Text('English'),
            ),
            CheckedPopupMenuItem(
              value: const Locale('ru'),
              checked: locale.languageCode == 'ru',
              child: const Text('Русский'),
            ),
          ],
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              locale.languageCode.toUpperCase(),
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UserInfoSection extends StatelessWidget {
  const _UserInfoSection({
    required this.user,
    required this.workoutHistory,
  });

  final AuthUser user;
  final WorkoutHistoryService workoutHistory;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: workoutHistory,
      builder: (context, child) {
        final totalDist = '${workoutHistory.totalDistanceKm.toStringAsFixed(1)} km';
        final calories = '${(workoutHistory.totalDistanceKm * 65).toStringAsFixed(0)} kcal';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(
                    Icons.person_rounded,
                    size: 32,
                    color: colorScheme.onPrimary,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${user.firstName} ${user.lastName}',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.email,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Divider(color: colorScheme.outlineVariant, thickness: 1),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _InfoCard(
                    title: strings.kilometersOfProgress,
                    value: totalDist,
                    icon: Icons.directions_run_rounded,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _InfoCard(
                    title: strings.calories,
                    value: calories,
                    icon: Icons.local_fire_department_rounded,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}


class _ProfileGearSection extends StatelessWidget {
  const _ProfileGearSection({required this.gearTracker});

  final GearTrackerService gearTracker;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: gearTracker,
      builder: (context, _) {
        final shoes = gearTracker.shoes;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.directions_run_rounded, size: 20, color: cs.primary),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        strings.yourGear,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => _showAddShoeDialog(context, strings),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(strings.addShoe),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (shoes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  strings.noShoesInProfile,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              )
            else
              ...shoes.map((shoe) => _ShoeCard(shoe: shoe, tracker: gearTracker)),
          ],
        );
      },
    );
  }

  void _showAddShoeDialog(BuildContext context, AppStrings strings) {
    final nameCtrl = TextEditingController();
    final kmCtrl = TextEditingController(text: '0');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.addShoe),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: strings.shoeName),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: kmCtrl,
              decoration: InputDecoration(labelText: strings.startingKilometers),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(strings.cancel)),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final km = double.tryParse(kmCtrl.text.replaceAll(',', '.')) ?? 0.0;
              if (name.isNotEmpty) {
                gearTracker.addShoe(name: name, startingKilometers: km);
              }
              Navigator.pop(ctx);
            },
            child: Text(strings.saveShoe),
          ),
        ],
      ),
    );
  }
}

class _ShoeCard extends StatelessWidget {
  const _ShoeCard({required this.shoe, required this.tracker});

  final RunningShoes shoe;
  final GearTrackerService tracker;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final isSelected = shoe.id == tracker.selectedShoeId;
    final progress = (shoe.totalKilometers / 700.0).clamp(0.0, 1.0);
    final needsReplacement = shoe.totalKilometers >= 700;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: isSelected ? Border.all(color: cs.primary, width: 1.5) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  shoe.name,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (isSelected)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    strings.activeShoeBadge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                )
              else
                TextButton(
                  onPressed: () => tracker.selectShoe(shoe.id),
                  child: Text(strings.selectShoe),
                ),
              IconButton(
                key: ValueKey('delete-shoe-${shoe.id}'),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                onPressed: () => tracker.removeShoe(shoe.id),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: cs.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(
                needsReplacement ? Colors.red : progress > 0.7 ? Colors.orange : cs.primary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${shoe.totalKilometers.toStringAsFixed(1)} / 700 km',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                if (needsReplacement)
                  Text(
                    strings.replaceShoeAlert,
                    style: const TextStyle(fontSize: 11, color: Colors.red, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

