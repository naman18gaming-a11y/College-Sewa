# College Sewa – The Ultimate Campus Super App

<div align="center">

![Flutter](https://img.shields.io/badge/Flutter-3.19+-02569B?logo=flutter)
![Dart](https://img.shields.io/badge/Dart-3.3+-0175C2?logo=dart)
![GetX](https://img.shields.io/badge/GetX-4.6.6-9B59B6)
![License](https://img.shields.io/badge/License-MIT-green)

**Your campus, one tap away.**

A production-ready Flutter super app for college students featuring AI assistance, grievance management, academics tracking, career services, and more — all with buttery-smooth 60fps animations and a delightful UX.

[Features](#-features) • [Screenshots](#-screenshots) • [Setup](#-setup) • [Architecture](#-architecture) • [Demo](#-demo-credentials)

</div>

---

## ✨ Features

### 🏠 Smart Dashboard
- **Live urgency alerts** with auto-rotating marquee
- **Quick-action floating dock** with glassmorphic chips
- **Assessment Hub** hero card with 3D tilt effect
- **3×3 category grid** with live data (attendance %, fees, events)
- Pull-to-refresh with custom loader
- Parallax gradient background

### 🤖 AI Assistant
- **Floating orb** with continuous 3D rotation, bob animation, and pulsing aura
- **Context-aware chat** with streaming responses (token-by-token)
- Intent recognition for 11+ campus commands (attendance, admit card, bus, CGPA, fees, library, assignments, hostel, events, complaints, greeting)
- Dark gradient background with ambient floating orbs
- Suggested prompt chips (8 quick actions)
- Full conversation history with message threading

### 🛠️ Sewa Hub (Grievance Management)
- **Raise tickets** with category selection (WiFi, Hostel, Academics, Library, Canteen, Safety, Transport)
- Priority levels (Low / Medium / High / Urgent)
- Real-time ticket tracking with status badges
- Filter chips (All / Open / In-Progress / Resolved / Closed)
- Swipe actions and detail sheets
- Live helpdesk floating action button

### 📚 Academic Tools
- **Attendance** tracking with live percentage (color-coded: red <75%, amber 75-85%, green >85%)
- **Assignments** with countdown chips, upload progress, grading
- **Notes library** organized by semester → subject → unit
- **CGPA calculator** with animated results (spring scale effect)
- **Syllabus** with progress tracking per unit
- **Timetable** with next-class preview

### 📋 Assessment Hub
- **Admit cards** with QR codes
- **Seating plans** with room/seat allocation
- **Exam forms** submission
- **Report cards** with semester-wise SGPA/CGPA

### 💼 Career & Placement
- **Placement drives** with company details, CTC, eligibility, deadlines
- **Internships** with stipend and duration
- **Resume vault** with version history
- **Faculty rating** with animated 5-star system
- **Campus polls** with live results

### 📖 Library Management
- Currently issued books with due dates and fine calculation
- Search catalog with availability status
- Book request system
- Overdue alerts

### 🚌 Transport & Hostel
- **Bus tracker** with live ETA and route map
- **Mess menu** (weekly, breakfast/lunch/dinner tabs)
- Room maintenance requests

### 🪪 Digital ID
- **3D flip card** with photo, QR code, barcode
- Front: Name, roll, course, validity, QR
- Back: Address, emergency contact, blood group
- Download and share functionality

### 🎨 Design System
- **60fps animations** on mid-range Android (Snapdragon 6-series)
- **Spring-based transitions** (Curves.elasticOut, easeOutCubic)
- **Haptic feedback** on every interaction (light/medium/heavy/selection/error)
- **Full dark mode** with semantic colors
- **Glassmorphism** (backdrop blur, semi-transparent containers)
- **WCAG AA** color contrast (4.5:1 body, 3:1 large text)
- **Accessibility** labels, screen reader support, respects `prefers-reduced-motion`

---

## 📱 Screenshots

> **Note:** Screenshots will be added after first build. Run the app to see the magic! ✨

---

## 🚀 Setup

### Prerequisites
- **Flutter SDK:** 3.19.0 or higher
- **Dart SDK:** 3.3.0 or higher
- **Android Studio / Xcode** (for device emulators)
- **Git**

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/naman18gaming-a11y/college-sewa.git
   cd college-sewa
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   # On Android emulator/device
   flutter run

   # On iOS simulator/device (macOS only)
   flutter run -d ios

   # For web (demo only)
   flutter run -d chrome
   ```

4. **Build release APK (Android)**
   ```bash
   flutter build apk --release
   # Output: build/app/outputs/flutter-apk/app-release.apk
   ```

5. **Build iOS (macOS only)**
   ```bash
   flutter build ios --release
   ```

### Configuration

#### Assets
The project references placeholder assets. To add real assets:

1. **Images** → Place in `assets/images/`
   - `logo.png` — App logo (512×512 PNG)
   - `campus.png` — Campus photo
   - `avatar.png` — Default avatar
   - `empty.png` — Empty state illustration
   - `bus_map.png` — Bus route map

2. **Animations** → Place in `assets/animations/` (Lottie JSON)
   - `confetti.json` — Success celebration
   - `success.json` — Checkmark animation
   - `empty.json` — Empty state animation
   - `wave.json` — Voice waveform

3. **Fonts** → Place in `assets/fonts/`
   - Inter font family (Regular, Medium, SemiBold, Bold, ExtraBold)
   - Download from [Google Fonts](https://fonts.google.com/specimen/Inter)

After adding assets, run:
```bash
flutter pub get
```

---

## 🏗️ Architecture

### Project Structure
```
lib/
├── main.dart                          # Entry point
├── app/
│   ├── app.dart                       # GetMaterialApp root
│   ├── routes.dart                    # GetPage definitions (35+ routes)
│   ├── theme.dart                     # Light + dark themes
│   └── bindings/                      # GetX dependency injection
│       ├── initial_binding.dart       # Global deps (auth, storage)
│       ├── home_binding.dart
│       ├── ai_binding.dart
│       ├── sewa_binding.dart
│       ├── assignment_binding.dart
│       ├── library_binding.dart
│       ├── career_binding.dart
│       └── shell_binding.dart         # Bottom nav controllers
├── core/
│   ├── constants/
│   │   ├── app_strings.dart           # All user-facing copy
│   │   ├── app_routes.dart            # Route names
│   │   └── app_assets.dart            # Asset paths
│   └── utils/
│       ├── haptic.dart                # Haptic feedback helpers
│       ├── formatters.dart            # Currency, date, percentage
│       ├── validators.dart            # Form validation
│       └── extensions.dart            # Dart/Flutter extensions
├── data/
│   ├── models/                        # Data models (Student, Complaint, Assignment, etc.)
│   ├── services/                      # Mock services (Auth, AI, Complaint, Assignment)
│   └── repositories/                  # (Future) Combine remote + local
├── presentation/
│   ├── controllers/                   # GetX controllers (Home, AI, Sewa, Assignment, Library, Auth)
│   ├── screens/                       # 40+ screens (Home, AI Chat, Sewa Hub, etc.)
│   └── widgets/                       # Reusable widgets
│       ├── tilt_card.dart             # 3D tilt effect
│       ├── ai_orb.dart                # Animated AI assistant orb
│       ├── glass_container.dart       # Glassmorphism container
│       ├── animated_button.dart       # Scale animation button
│       ├── shimmer_loader.dart        # Skeleton loader
│       ├── empty_state.dart           # Empty state component
│       ├── status_badge.dart          # Colored status badges
│       └── gradient_card.dart         # Gradient background card
└── (generated files omitted)
```

### Tech Stack
- **Framework:** Flutter 3.19+ (Dart 3.3+)
- **State Management:** GetX 4.6.6 (reactive `.obs`)
- **Routing:** GetX Navigation (named routes + bindings)
- **UI/Animations:** flutter_animate, animations, rive, lottie
- **Fonts:** Google Fonts (Inter family)
- **Charts:** fl_chart, percent_indicator
- **Local Storage:** Hive, SharedPreferences
- **HTTP:** http package
- **Utilities:** intl, uuid, path_provider

### Design Patterns
- **MVC** (Model-View-Controller via GetX)
- **Repository Pattern** (data layer abstraction)
- **Dependency Injection** (GetX bindings)
- **Singleton Services** (Auth, AI, Complaint services)
- **Reactive Programming** (Obx, GetBuilder)

---

## 🎮 Demo Credentials

The app runs with **mock data** by default — no backend required!

### Sample Student
- **Name:** Aarav Sharma
- **Roll Number:** CS21B007
- **Branch:** Computer Science (Semester 5)
- **Email:** aarav.sharma@college.edu.in
- **Phone:** +91 98765 43210

### Pre-loaded Demo Data
- **Attendance:** 5 subjects with percentages (72.5% to 94.3%)
- **Assignments:** 4 pending + 1 graded
- **Tickets:** 4 complaints (Open, In-Progress, Resolved, Closed)
- **Books:** 2 issued (Clean Code, Operating System Concepts)
- **Admit Card:** Semester End Examination (5 subjects)
- **Events:** Tech Fest, Guest Lecture, Placement Drive

### AI Commands to Try
- "How's my attendance?"
- "Check my CGPA"
- "Fee status"
- "Exam admit card"
- "Pending assignments"
- "Mess menu today"
- "Upcoming events"
- "Raise a complaint"

---

## 🧪 Testing

### Run Tests
```bash
# Unit tests
flutter test

# Widget tests
flutter test test/widgets

# Integration tests
flutter test integration_test
```

### Lint & Analyze
```bash
flutter analyze
```

**Target:** 0 issues ✅

---

## 📊 Performance

### Benchmarks (Target Device: Snapdragon 720G, 6GB RAM)
- ✅ Cold start: **< 2.5s**
- ✅ Screen transition: **< 250ms**
- ✅ Frame time: **< 16ms** (60fps)
- ✅ Image cache: **100MB max, 200 entries**
- ✅ List virtualization: **50 items off-screen max**

### Optimization Techniques
- `const` constructors everywhere
- `RepaintBoundary` around animated widgets
- Lazy loading (GetX `.lazyPut()`)
- Virtualized lists (`ListView.builder`, `SliverList`)
- Image caching (`cached_network_image`)
- Code splitting (GetX routing)

---

## 🎯 Roadmap

### Phase 1 (Current) — ✅ Completed
- [x] Core UI/UX with 60fps animations
- [x] AI Assistant with intent recognition
- [x] Sewa Hub (grievance management)
- [x] Academic tools (attendance, assignments, CGPA)
- [x] Assessment Hub (admit card, report card)
- [x] Career services (placement, internships)
- [x] Library & transport modules
- [x] Digital ID with QR code
- [x] Dark mode support
- [x] Mock data services

### Phase 2 (Next) — 🚧 In Progress
- [ ] Firebase integration (Firestore, Auth, Storage)
- [ ] Push notifications (FCM)
- [ ] Real-time sync
- [ ] Offline mode (local persistence)
- [ ] Voice input for AI assistant
- [ ] Live bus tracking (GPS integration)
- [ ] Biometric authentication
- [ ] Multi-language support (Hindi, regional)

### Phase 3 (Future) — 📅 Planned
- [ ] OpenAI / Gemini integration for AI
- [ ] Video lectures & resources
- [ ] Study groups & peer chat
- [ ] Calendar sync (Google, Outlook)
- [ ] Parent portal
- [ ] Faculty dashboard
- [ ] Admin panel (web)
- [ ] Analytics & insights

---

## 🤝 Contributing

Contributions are welcome! Please follow these steps:

1. **Fork** the repository
2. **Create** a feature branch (`git checkout -b feature/AmazingFeature`)
3. **Commit** your changes (`git commit -m 'Add AmazingFeature'`)
4. **Push** to the branch (`git push origin feature/AmazingFeature`)
5. **Open** a Pull Request

### Code Style
- Follow [Effective Dart](https://dart.dev/guides/language/effective-dart)
- Run `flutter analyze` before committing
- Write meaningful commit messages
- Add tests for new features

---

## 📄 License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.

---

## 👨💻 Authors

**College Sewa Team**
- Naman Yadav — Developer
- Built with ❤️ using Flutter & GetX

---

## 🙏 Acknowledgments

- **Flutter Team** for the amazing framework
- **GetX Community** for the reactive state management
- **Google Fonts** for the Inter typeface
- **Lucide Icons** for the beautiful icon set
- **Lottie** for animation files
- All open-source contributors

---

## 📞 Support

- **Issues:** [GitHub Issues](https://github.com/yourusername/college-sewa/issues)
- **Email:** support@collegesewa.app
- **Documentation:** [Wiki](https://github.com/yourusername/college-sewa/wiki)

---

<div align="center">

**Made with ❤️ for students, by students**

⭐️ Star this repo if you found it helpful!

</div>
