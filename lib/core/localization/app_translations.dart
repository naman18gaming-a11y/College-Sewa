import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Supported application locales.
class AppLocales {
  AppLocales._();
  static const Locale english = Locale('en', 'US');
  static const Locale hindi = Locale('hi', 'IN');

  static const List<Locale> all = [english, hindi];
}

/// Translation key catalogue.
///
/// Add new keys here when introducing new copy — never inline strings into
/// widgets. The lookup pattern is `'home.title'.tr`.
class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
        'en_US': _en,
        'hi_IN': _hi,
      };

  // ─────────────── English ───────────────
  static const Map<String, String> _en = {
    // Generic
    'app.welcome': 'Welcome',
    'app.search': 'Search',
    'app.cancel': 'Cancel',
    'app.save': 'Save',
    'app.done': 'Done',
    'app.continue': 'Continue',

    // Tabs / Drawer
    'nav.home': 'Home',
    'nav.settings': 'Settings',
    'nav.profile': 'Profile',
    'nav.library': 'Library',
    'nav.career': 'Career',
    'nav.sewa': 'Sewa',

    // Academics
    'home.timetable': 'Timetable',
    'home.attendance': 'Attendance',
    'home.notes': 'Notes',
    'home.syllabus': 'Syllabus',
    'home.assignments': 'Assignments',
    'home.exams': 'Exams',

    // Career / Community
    'home.placements': 'Placements',
    'home.internships': 'Internships',
    'home.hostel': 'Hostel',
    'home.alumni': 'Alumni',

    // Settings screen labels
    'settings.title': 'Settings',
    'settings.appearance': 'Appearance',
    'settings.notifications': 'Notifications',
    'settings.account': 'Account',
    'settings.privacy': 'Privacy & Security',
    'settings.language': 'Language & Region',
    'settings.about': 'About',
    'settings.themeMode': 'Theme Mode',
    'settings.accentColor': 'Accent Color',
    'settings.textSize': 'Text Size',
    'settings.animations': 'Animations',
    'settings.logout': 'Logout',
  };

  // ─────────────── Hindi ───────────────
  static const Map<String, String> _hi = {
    // Generic
    'app.welcome': 'स्वागत है',
    'app.search': 'खोजें',
    'app.cancel': 'रद्द करें',
    'app.save': 'सहेजें',
    'app.done': 'हो गया',
    'app.continue': 'जारी रखें',

    // Tabs / Drawer
    'nav.home': 'होम',
    'nav.settings': 'सेटिंग्स',
    'nav.profile': 'प्रोफ़ाइल',
    'nav.library': 'पुस्तकालय',
    'nav.career': 'करियर',
    'nav.sewa': 'सेवा',

    // Academics
    'home.timetable': 'समय सारिणी',
    'home.attendance': 'उपस्थिति',
    'home.notes': 'नोट्स',
    'home.syllabus': 'पाठ्यक्रम',
    'home.assignments': 'असाइनमेंट',
    'home.exams': 'परीक्षाएँ',

    // Career / Community
    'home.placements': 'प्लेसमेंट',
    'home.internships': 'इंटर्नशिप',
    'home.hostel': 'छात्रावास',
    'home.alumni': 'पूर्व छात्र',

    // Settings screen labels
    'settings.title': 'सेटिंग्स',
    'settings.appearance': 'दिखावट',
    'settings.notifications': 'सूचनाएँ',
    'settings.account': 'खाता',
    'settings.privacy': 'गोपनीयता और सुरक्षा',
    'settings.language': 'भाषा और क्षेत्र',
    'settings.about': 'के बारे में',
    'settings.themeMode': 'थीम मोड',
    'settings.accentColor': 'एक्सेंट रंग',
    'settings.textSize': 'टेक्स्ट का आकार',
    'settings.animations': 'एनिमेशन',
    'settings.logout': 'लॉग आउट',
  };
}