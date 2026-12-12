import 'package:flutter/material.dart';

/// Sewa category catalog — shared by student Sewa screens and the teacher
/// SEWA help-desk so both portals show identical category names and icons.
class SewaServiceCatalog {
  SewaServiceCatalog._();

  static const List<SewaCategoryDef> all = [
    SewaCategoryDef('academics', 'Academics', Icons.school_rounded),
    SewaCategoryDef('hostel', 'Hostel', Icons.bed_rounded),
    SewaCategoryDef('transport', 'Transport', Icons.directions_bus_rounded),
    SewaCategoryDef('it_wifi', 'IT & Wi-Fi', Icons.wifi_rounded),
    SewaCategoryDef('library', 'Library', Icons.local_library_rounded),
    SewaCategoryDef('fees', 'Fees & Accounts', Icons.receipt_long_rounded),
    SewaCategoryDef('facilities', 'Campus Facilities', Icons.apartment_rounded),
    SewaCategoryDef('other', 'Other', Icons.help_outline_rounded),
  ];

  static SewaCategoryDef byId(String id) => all.firstWhere(
        (c) => c.id == id,
        orElse: () => const SewaCategoryDef(
            'other', 'Other', Icons.help_outline_rounded),
      );
}

class SewaCategoryDef {
  final String id;
  final String label;
  final IconData icon;

  const SewaCategoryDef(this.id, this.label, this.icon);
}
