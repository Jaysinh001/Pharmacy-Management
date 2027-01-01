import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/store_config.dart';
import '../services/store_config_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class StoreSettingsScreen extends StatefulWidget {
  final StoreConfig storeConfig;
  final AdminDataStore dataStore;

  const StoreSettingsScreen({
    super.key,
    required this.storeConfig,
    required this.dataStore,
  });

  @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shakeCtrl = SoftShakeController();
  final _configService = StoreConfigService();

  late final TextEditingController _pharmacyNameCtrl;
  late final TextEditingController _registeredNameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _bannerCtrl;
  late final TextEditingController _licenceHolderCtrl;
  late final TextEditingController _form20Ctrl;
  late final TextEditingController _form21Ctrl;
  late final TextEditingController _pharmNameCtrl;
  late final TextEditingController _pharmRegCtrl;
  late final TextEditingController _pharmPhotoCtrl;
  late final TextEditingController _returnPolicyCtrl;
  late final TextEditingController _cacheHoursCtrl;
  late final TextEditingController _expiryWarnCtrl;
  late final TextEditingController _primaryColorCtrl;
  late final TextEditingController _accentColorCtrl;
  late final TextEditingController _logoUrlCtrl;

  late String _storeMode;
  late bool _retailShowPricing;

  static const _themePresets = [
    (label: 'Clinical Teal', primary: '#0F766E', accent: '#0284C7'),
    (label: 'Slate Navy', primary: '#1E3A8A', accent: '#0EA5E9'),
    (label: 'Emerald Care', primary: '#047857', accent: '#10B981'),
    (label: 'Burgundy Med', primary: '#881337', accent: '#E11D48'),
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.storeConfig;
    _pharmacyNameCtrl = TextEditingController(text: c.pharmacyName);
    _registeredNameCtrl = TextEditingController(text: c.registeredName);
    _addressCtrl = TextEditingController(text: c.address);
    _phoneCtrl = TextEditingController(text: c.phone);
    _emailCtrl = TextEditingController(text: c.email);
    _hoursCtrl = TextEditingController(text: c.hours);
    _bannerCtrl = TextEditingController(text: c.bannerText);
    _licenceHolderCtrl = TextEditingController(text: c.licenceHolderName);
    _form20Ctrl = TextEditingController(text: c.form20Number);
    _form21Ctrl = TextEditingController(text: c.form21Number);
    _pharmNameCtrl = TextEditingController(text: c.pharmacist.name);
    _pharmRegCtrl =
        TextEditingController(text: c.pharmacist.registrationNumber);
    _pharmPhotoCtrl = TextEditingController(text: c.pharmacist.photoUrlOrData);
    _returnPolicyCtrl = TextEditingController(text: c.returnPolicyText);
    _cacheHoursCtrl =
        TextEditingController(text: c.snapshotCacheHours.toString());
    _expiryWarnCtrl =
        TextEditingController(text: c.expiryWarningDays.toString());
    _primaryColorCtrl = TextEditingController(text: c.theme.primaryColor);
    _accentColorCtrl = TextEditingController(text: c.theme.accentColor);
    _logoUrlCtrl = TextEditingController(text: c.theme.logoUrl);
    _storeMode = c.storeMode;
    _retailShowPricing = c.retailShowPricing;
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _pharmacyNameCtrl.dispose();
    _registeredNameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _hoursCtrl.dispose();
    _bannerCtrl.dispose();
    _licenceHolderCtrl.dispose();
    _form20Ctrl.dispose();
    _form21Ctrl.dispose();
    _pharmNameCtrl.dispose();
    _pharmRegCtrl.dispose();
    _pharmPhotoCtrl.dispose();
    _returnPolicyCtrl.dispose();
    _cacheHoursCtrl.dispose();
    _expiryWarnCtrl.dispose();
    _primaryColorCtrl.dispose();
    _accentColorCtrl.dispose();
    _logoUrlCtrl.dispose();
    super.dispose();
  }

  Future<bool> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _shakeCtrl.shake();
      return false;
    }
    try {
      final updated = StoreConfig(
        pharmacyName: _pharmacyNameCtrl.text,
        registeredName: _registeredNameCtrl.text,
        address: _addressCtrl.text,
        phone: _phoneCtrl.text,
        email: _emailCtrl.text,
        licenceHolderName: _licenceHolderCtrl.text,
        form20Number: _form20Ctrl.text,
        form21Number: _form21Ctrl.text,
        pharmacist: PharmacistProfile(
          name: _pharmNameCtrl.text,
          registrationNumber: _pharmRegCtrl.text,
          photoUrlOrData: _pharmPhotoCtrl.text,
        ),
        storeMode: _storeMode,
        retailShowPricing: _retailShowPricing,
        snapshotCacheHours: int.tryParse(_cacheHoursCtrl.text.trim()) ?? 24,
        returnPolicyText: _returnPolicyCtrl.text,
        theme: StoreThemeConfig(
          primaryColor: _primaryColorCtrl.text,
          accentColor: _accentColorCtrl.text,
          logoUrl: _logoUrlCtrl.text,
          fontPreset: widget.storeConfig.theme.fontPreset,
        ),
        hours: _hoursCtrl.text,
        bannerText: _bannerCtrl.text,
        expiryWarningDays: int.tryParse(_expiryWarnCtrl.text.trim()) ?? 90,
      );
      await _configService.savePublicConfig(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Store & compliance settings saved.')),
        );
      }
      return true;
    } catch (e) {
      _shakeCtrl.shake();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;

    final hasLicence = _licenceHolderCtrl.text.trim().isNotEmpty &&
        _form20Ctrl.text.trim().isNotEmpty &&
        _form21Ctrl.text.trim().isNotEmpty;
    final hasPharm = _pharmNameCtrl.text.trim().isNotEmpty &&
        _pharmRegCtrl.text.trim().isNotEmpty;
    final hasPhoto = _pharmPhotoCtrl.text.trim().isNotEmpty &&
        !_pharmPhotoCtrl.text.contains('placeholder');

    return ShrinkingHeadlineScaffold(
      title: 'Store & Compliance',
      subtitle:
          'White-label store identity & UP Circular FSDA/OC/2026-27/3208 disclosures',
      body: Form(
        key: _formKey,
        child: SoftShake(
          controller: _shakeCtrl,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 940;

              final formPane = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GrowingCard(
                    staggerIndex: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DrawnUnderline(
                          child: Text(
                            'Pharmacy & Licence Details',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _pharmacyNameCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Pharmacy Display Name *'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _registeredNameCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Registered Entity Name *'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _addressCtrl,
                          maxLines: 2,
                          decoration:
                              const InputDecoration(labelText: 'Full Address *'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        ResponsiveFieldRow(
                          first: TextFormField(
                            controller: _phoneCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Phone *'),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          second: TextFormField(
                            controller: _emailCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Email *'),
                            validator: (v) => v == null || !v.contains('@')
                                ? 'Valid email required'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _licenceHolderCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Licence Holder Name *'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        ResponsiveFieldRow(
                          first: TextFormField(
                            controller: _form20Ctrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                                labelText: 'Form 20 Number *'),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          second: TextFormField(
                            controller: _form21Ctrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                                labelText: 'Form 21 Number *'),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ResponsiveFieldRow(
                          first: TextFormField(
                            controller: _pharmNameCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                                labelText: 'Registered Pharmacist Name *'),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          second: TextFormField(
                            controller: _pharmRegCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                                labelText: 'UPPC Reg. No. *'),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _pharmPhotoCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText:
                                'Pharmacist Photo URL or Compressed Data URI',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _hoursCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Working Hours (optional)'),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _bannerCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Website Notice Banner (optional)'),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _returnPolicyCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                              labelText: 'Return Policy Text'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GrowingCard(
                    staggerIndex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DrawnUnderline(
                          child: Text(
                            'Store Mode, Cache & White-Label Theme',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 16),
                        GlidingTabBar<String>(
                          expand: true,
                          selectedValue: _storeMode,
                          onChanged: (v) => setState(() => _storeMode = v),
                          items: const [
                            GlidingTabItem(
                              value: 'retail',
                              label: 'Retail Store',
                              icon: Icons.storefront_outlined,
                            ),
                            GlidingTabItem(
                              value: 'hospital',
                              label: 'Hospital Pharmacy',
                              icon: Icons.local_hospital_outlined,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          value: _retailShowPricing,
                          onChanged: (v) =>
                              setState(() => _retailShowPricing = v),
                          title: const Text(
                              'Show PTR / PTC publicly in Retail mode'),
                          contentPadding: EdgeInsets.zero,
                        ),
                        ResponsiveFieldRow(
                          first: TextFormField(
                            controller: _cacheHoursCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText:
                                  'Public Cache TTL (hours, 24–48 recommended)',
                            ),
                          ),
                          second: TextFormField(
                            controller: _expiryWarnCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Expiry Alert Horizon (days)',
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Quick Brand Theme Presets',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final preset in _themePresets)
                              ActionChip(
                                avatar: CircleAvatar(
                                  backgroundColor: AppTheme.parseHexColor(
                                      preset.primary, Colors.teal),
                                ),
                                label: Text(preset.label),
                                onPressed: () {
                                  setState(() {
                                    _primaryColorCtrl.text = preset.primary;
                                    _accentColorCtrl.text = preset.accent;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ResponsiveFieldRow(
                          first: TextFormField(
                            controller: _primaryColorCtrl,
                            decoration: const InputDecoration(
                                labelText: 'Primary Color (#hex)'),
                          ),
                          second: TextFormField(
                            controller: _accentColorCtrl,
                            decoration: const InputDecoration(
                                labelText: 'Accent Color (#hex)'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _logoUrlCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Logo URL'),
                        ),
                        const SizedBox(height: 18),
                        TickActionButton(
                          label: 'Save Store & Compliance Settings',
                          loadingLabel: 'Saving…',
                          successLabel: 'Saved',
                          icon: Icons.save_outlined,
                          onPressed: _save,
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final checklistPane = AnimatedBuilder(
                animation: widget.dataStore,
                builder: (context, _) {
                  final meta = widget.dataStore.snapshotMeta;
                  final snapshotCurrent = meta != null &&
                      meta.updatedAt != null &&
                      DateTime.now().difference(meta.updatedAt!).inDays < 7;

                  final items = [
                    (
                      title: 'Licence details (Form 20 / 21)',
                      ok: hasLicence,
                      okLabel: 'Added',
                      missLabel: 'Missing',
                    ),
                    (
                      title: 'Pharmacist details (UPPC)',
                      ok: hasPharm,
                      okLabel: 'Added',
                      missLabel: 'Missing',
                    ),
                    (
                      title: 'Pharmacist photo',
                      ok: hasPhoto,
                      okLabel: 'Added',
                      missLabel: 'Missing',
                    ),
                    (
                      title: 'Weekly stock list',
                      ok: snapshotCurrent,
                      okLabel: 'Current',
                      missLabel: 'Due',
                    ),
                    (
                      title: 'Mode disclosures',
                      ok: true,
                      okLabel: _storeMode.toUpperCase(),
                      missLabel: 'Review',
                    ),
                  ];

                  final doneCount = items.where((e) => e.ok).length;

                  return GrowingCard(
                    staggerIndex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DrawnUnderline(
                          child: Text(
                            'FSDA Checklist',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$doneCount of ${items.length} compliance checks complete',
                          style: TextStyle(
                              fontSize: 12.5, color: tokens.inkSecondary),
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: doneCount / items.length,
                            minHeight: 7,
                            backgroundColor: tokens.surfaceSubtle,
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (final item in items)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: tokens.borderSubtle),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                StatusPill(
                                  label: item.ok ? item.okLabel : item.missLabel,
                                  tone: item.ok
                                      ? StatusTone.success
                                      : StatusTone.warning,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: formPane),
                    const SizedBox(width: 16),
                    Expanded(flex: 4, child: checklistPane),
                  ],
                );
              }
              return Column(
                children: [
                  checklistPane,
                  const SizedBox(height: 16),
                  formPane,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
