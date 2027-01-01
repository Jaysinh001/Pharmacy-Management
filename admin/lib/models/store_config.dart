import 'package:cloud_firestore/cloud_firestore.dart';

class PharmacistProfile {
  final String name;
  final String registrationNumber;
  final String photoUrlOrData;

  const PharmacistProfile({
    required this.name,
    required this.registrationNumber,
    required this.photoUrlOrData,
  });

  factory PharmacistProfile.fromMap(Map<String, dynamic>? map) {
    final data = map ?? const {};
    return PharmacistProfile(
      name: data['name'] as String? ?? '',
      registrationNumber: data['registrationNumber'] as String? ?? '',
      photoUrlOrData: data['photoUrlOrData'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name.trim(),
        'registrationNumber': registrationNumber.trim(),
        'photoUrlOrData': photoUrlOrData.trim(),
      };
}

class StoreThemeConfig {
  final String primaryColor;
  final String accentColor;
  final String logoUrl;
  final String fontPreset;

  const StoreThemeConfig({
    required this.primaryColor,
    required this.accentColor,
    required this.logoUrl,
    required this.fontPreset,
  });

  factory StoreThemeConfig.fromMap(Map<String, dynamic>? map) {
    final data = map ?? const {};
    return StoreThemeConfig(
      primaryColor: data['primaryColor'] as String? ?? '#0F766E',
      accentColor: data['accentColor'] as String? ?? '#0284C7',
      logoUrl: data['logoUrl'] as String? ?? '/assets/logo-placeholder.svg',
      fontPreset: data['fontPreset'] as String? ?? 'system-clean',
    );
  }

  Map<String, dynamic> toMap() => {
        'primaryColor': primaryColor.trim(),
        'accentColor': accentColor.trim(),
        'logoUrl': logoUrl.trim(),
        'fontPreset': fontPreset.trim(),
      };
}

class StoreConfig {
  final String pharmacyName;
  final String registeredName;
  final String address;
  final String phone;
  final String email;
  final String licenceHolderName;
  final String form20Number;
  final String form21Number;
  final PharmacistProfile pharmacist;
  final String storeMode; // 'retail' | 'hospital'
  final bool retailShowPricing;
  final int snapshotCacheHours;
  final String returnPolicyText;
  final StoreThemeConfig theme;
  final String hours;
  final String bannerText;
  final int expiryWarningDays;
  final DateTime? updatedAt;

  const StoreConfig({
    required this.pharmacyName,
    required this.registeredName,
    required this.address,
    required this.phone,
    required this.email,
    required this.licenceHolderName,
    required this.form20Number,
    required this.form21Number,
    required this.pharmacist,
    required this.storeMode,
    required this.retailShowPricing,
    required this.snapshotCacheHours,
    required this.returnPolicyText,
    required this.theme,
    this.hours = '',
    this.bannerText = '',
    this.expiryWarningDays = 90,
    this.updatedAt,
  });

  bool get isHospitalMode => storeMode == 'hospital';

  factory StoreConfig.empty() => const StoreConfig(
        pharmacyName: '',
        registeredName: '',
        address: '',
        phone: '',
        email: '',
        licenceHolderName: '',
        form20Number: '',
        form21Number: '',
        pharmacist: PharmacistProfile(
          name: '',
          registrationNumber: '',
          photoUrlOrData: '/assets/pharmacist-placeholder.svg',
        ),
        storeMode: 'retail',
        retailShowPricing: false,
        snapshotCacheHours: 24,
        returnPolicyText: '',
        theme: StoreThemeConfig(
          primaryColor: '#0F766E',
          accentColor: '#0284C7',
          logoUrl: '/assets/logo-placeholder.svg',
          fontPreset: 'system-clean',
        ),
      );

  factory StoreConfig.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return StoreConfig(
      pharmacyName: data['pharmacyName'] as String? ?? '',
      registeredName: data['registeredName'] as String? ?? '',
      address: data['address'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      email: data['email'] as String? ?? '',
      licenceHolderName: data['licenceHolderName'] as String? ?? '',
      form20Number: data['form20Number'] as String? ?? '',
      form21Number: data['form21Number'] as String? ?? '',
      pharmacist: PharmacistProfile.fromMap(
          data['pharmacist'] as Map<String, dynamic>?),
      storeMode: data['storeMode'] as String? ?? 'retail',
      retailShowPricing: data['retailShowPricing'] as bool? ?? false,
      snapshotCacheHours:
          (data['snapshotCacheHours'] as num?)?.toInt() ?? 24,
      returnPolicyText: data['returnPolicyText'] as String? ?? '',
      theme: StoreThemeConfig.fromMap(data['theme'] as Map<String, dynamic>?),
      hours: data['hours'] as String? ?? '',
      bannerText: data['bannerText'] as String? ?? '',
      expiryWarningDays:
          (data['expiryWarningDays'] as num?)?.toInt() ?? 90,
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
    );
  }

  /// Strictly emits only fields whitelisted by `isValidStoreConfigPublic` in firestore.rules.
  Map<String, dynamic> toFirestore() {
    final map = <String, dynamic>{
      'pharmacyName': pharmacyName.trim(),
      'registeredName': registeredName.trim(),
      'address': address.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'licenceHolderName': licenceHolderName.trim(),
      'form20Number': form20Number.trim(),
      'form21Number': form21Number.trim(),
      'pharmacist': pharmacist.toMap(),
      'storeMode': storeMode,
      'retailShowPricing': retailShowPricing,
      'snapshotCacheHours': snapshotCacheHours.clamp(1, 168),
      'returnPolicyText': returnPolicyText.trim(),
      'theme': theme.toMap(),
      'expiryWarningDays': expiryWarningDays.clamp(1, 365),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (hours.trim().isNotEmpty) {
      map['hours'] = hours.trim();
    }
    if (bannerText.trim().isNotEmpty) {
      map['bannerText'] = bannerText.trim();
    }
    return map;
  }
}
