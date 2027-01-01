import 'package:flutter/material.dart';
import '../models/store_config.dart';
import '../services/store_config_service.dart';

class StoreSettingsScreen extends StatefulWidget {
  final StoreConfig storeConfig;

  const StoreSettingsScreen({super.key, required this.storeConfig});

  @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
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
  bool _saving = false;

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
    _pharmRegCtrl = TextEditingController(text: c.pharmacist.registrationNumber);
    _pharmPhotoCtrl = TextEditingController(text: c.pharmacist.photoUrlOrData);
    _returnPolicyCtrl = TextEditingController(text: c.returnPolicyText);
    _cacheHoursCtrl = TextEditingController(text: c.snapshotCacheHours.toString());
    _expiryWarnCtrl = TextEditingController(text: c.expiryWarningDays.toString());
    _primaryColorCtrl = TextEditingController(text: c.theme.primaryColor);
    _accentColorCtrl = TextEditingController(text: c.theme.accentColor);
    _logoUrlCtrl = TextEditingController(text: c.theme.logoUrl);
    _storeMode = c.storeMode;
    _retailShowPricing = c.retailShowPricing;
  }

  @override
  void dispose() {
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

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pharmacy & UP Circular FSDA/OC/2026-27/3208 Details',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _pharmacyNameCtrl,
                    decoration: const InputDecoration(labelText: 'Pharmacy Display Name *'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _registeredNameCtrl,
                    decoration: const InputDecoration(labelText: 'Registered Entity Name *'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Full Address *'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _phoneCtrl,
                          decoration: const InputDecoration(labelText: 'Phone *'),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _emailCtrl,
                          decoration: const InputDecoration(labelText: 'Email *'),
                          validator: (v) =>
                              v == null || !v.contains('@') ? 'Valid email required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _licenceHolderCtrl,
                    decoration: const InputDecoration(labelText: 'Licence Holder Name *'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _form20Ctrl,
                          decoration: const InputDecoration(labelText: 'Form 20 Number *'),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _form21Ctrl,
                          decoration: const InputDecoration(labelText: 'Form 21 Number *'),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _pharmNameCtrl,
                          decoration: const InputDecoration(labelText: 'Registered Pharmacist Name *'),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _pharmRegCtrl,
                          decoration: const InputDecoration(labelText: 'UPPC Reg. No. *'),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _pharmPhotoCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Pharmacist Photo URL or Compressed Data URI',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _hoursCtrl,
                    decoration: const InputDecoration(labelText: 'Working Hours (optional)'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _bannerCtrl,
                    decoration: const InputDecoration(labelText: 'Website Notice Banner (optional)'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _returnPolicyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Return Policy Text'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Store Mode, Cache & White-Label Theme',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'retail', label: Text('Retail Store')),
                      ButtonSegment(value: 'hospital', label: Text('Hospital Pharmacy')),
                    ],
                    selected: {_storeMode},
                    onSelectionChanged: (v) => setState(() => _storeMode = v.first),
                  ),
                  SwitchListTile(
                    value: _retailShowPricing,
                    onChanged: (v) => setState(() => _retailShowPricing = v),
                    title: const Text('Show PTR / PTC publicly in Retail mode'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cacheHoursCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Public Cache TTL (hours, 24–48 recommended)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _expiryWarnCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Expiry Alert Horizon (days)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _primaryColorCtrl,
                          decoration: const InputDecoration(labelText: 'Primary Color (#hex)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _accentColorCtrl,
                          decoration: const InputDecoration(labelText: 'Accent Color (#hex)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _logoUrlCtrl,
                    decoration: const InputDecoration(labelText: 'Logo URL'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving…' : 'Save Store & Compliance Settings'),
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
