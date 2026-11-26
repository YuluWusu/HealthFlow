# HealthFlow 🌾

A Flutter-based personal healthcare and wellness application designed to help users manage their health, nutrition, and workout activities in one place.

HealthFlow aims to provide a simple and centralized way for users to record health metrics, track daily nutrition, manage workout progress, and view an overall summary through a personalized dashboard.

> **Academic Project**
> Developed as part of a Mobile Application Development course at Ho Chi Minh City University of Industry and Trade (HUIT).

---

## 📱 Project Overview

Managing personal health often involves tracking different types of information such as body measurements, blood pressure, meals, calories, and exercise activities.

HealthFlow brings these activities together into a single mobile application with an **Offline-first Hybrid Storage Architecture** combining **SQLite (`sqflite`)** for local persistence and **Firebase (Authentication & Cloud Firestore)** for cloud authentication and backup/sync.

The application is designed around four main areas:

* **Account Management, Dashboard & Cloud Sync** – Firebase Auth + SQLite accounts, onboarding, settings, reminders, and cloud backup/restore.
* **Health Tracking** – Recording and monitoring personal health metrics.
* **Nutrition** – Managing meals, calories, water intake, and macronutrients.
* **Workout** – Browsing exercises and recording completed workouts.

A centralized **Dashboard** provides a quick overview of the user's daily health, nutrition, workout, hydration, and streak achievements.

---

## ✨ Features

### 🔐 Authentication & Profile

* User registration & login powered by **Firebase Authentication** + **SQLite (`SqfliteAccountStore`)** offline fallback
* **Google Sign-In** (`google_sign_in`) and **Forgot Password** (`sendPasswordResetEmail` / local SQLite reset)
* Multi-step **Onboarding** flow with persisted completion state
* Personal profile management (display name, gender, avatar, height, weight, target weight)
* Health goal & daily calorie goal configuration
* Password change & account deletion

### ❤️ Health Tracking

Users can record and monitor health-related data, including:

* Weight, Blood pressure, Heart rate, Blood glucose, Sleep, Daily steps
* Automatic **BMI** calculation and trend tracking over time
* Health score & PDF/CSV report export

### 🍎 Nutrition Tracking

* Vietnamese & USDA food databases, barcode scanner, and on-device ML Kit label/food recognition
* Meal logging (Breakfast, Lunch, Dinner, Snack), custom recipes, and meal combos
* Macro & micronutrient tracking (Calories, Protein, Carbs, Fat, Sugar, Sodium, Fiber)
* Water intake tracking & meal/hydration reminders

### 🏋️ Workout Tracking

* Browse workout catalog by category and intensity
* Active workout timer, duration tracking, and calories burned

### 📊 Dashboard & Settings

* Centralized Dashboard showing daily calories, workouts, health metrics, macro ring, water progress, and **Streak & Achievement Badges**
* Live **Notification Drawer** aggregating daily hydration/calorie/workout progress, active reminders, and sync status
* **Cloud Backup & Restore** (`SyncService`) with SQLite `sync_logs` history viewer
* App-wide settings (`AppSettingsStore`) persisted in SQLite (`app_settings` table)

---

## 🏗️ Architecture

HealthFlow uses an **Offline-first Layered Architecture** separating UI, state management, repositories, local SQLite storage, and Firebase cloud sync:

```text
┌───────────────────────────────────────────────────────────┐
│                         UI Layer                          │
│                   Screens & Widgets                       │
└─────────────────────────────┬─────────────────────────────┘
                              │
┌─────────────────────────────▼─────────────────────────────┐
│                State & Repository Layer                   │
│         ChangeNotifier Repositories + Scopes              │
└──────────────┬─────────────────────────────┬──────────────┘
               │                             │
┌──────────────▼──────────────┐ ┌────────────▼──────────────┐
│     Local SQLite Store      │ │    Firebase Cloud Layer   │
│   AppDatabase (sqflite)     │ │  FirebaseAuth & Firestore │
│  healthflow.db (Offline)    │ │   SyncService (Backup)    │
└─────────────────────────────┘ └───────────────────────────┘
```

### Shared SQLite Database Schema (`lib/data/db/`)
Each module owns its own table file in `lib/data/db/tables/` to avoid merge conflicts:
* `core_tables.dart` — `users`, `app_settings`, `sync_logs`
* `health_tables.dart` — `health_metrics`
* `workout_tables.dart` — `workouts`, `workout_logs`
* `nutrition_tables.dart` — `food_items`, `meal_entries`, `meal_combos`, `water_logs`

All tables follow shared conventions in `lib/data/db/db_conventions.dart` (`id`, `user_id`, `updated_at`, `synced`).

---

## 🛠️ Tech Stack

### Frontend
* Flutter & Dart (`^3.13.2`)
* Material Design & Custom Theme (`BeVietnamPro` font)

### Local Persistence & Cloud Backend
* **SQLite (`sqflite` / `sqflite_common_ffi`)** – Primary offline local database (`healthflow.db`)
* **Firebase Core & Firebase Auth** – Email/Password authentication, password reset, Google Sign-In
* **Cloud Firestore** – Cloud profile & user data backup/restore (`users/{uid}/...`)
* **SharedPreferences** – Legacy session/nutrition compatibility

---

## 📂 Project Structure

```text
lib/
├── main.dart
├── firebase_options.dart
│
├── data/
│   ├── db/
│   │   ├── app_database.dart
│   │   ├── db_conventions.dart
│   │   ├── README_DB_CONVENTIONS.md
│   │   └── tables/
│   │       ├── core_tables.dart
│   │       ├── health_tables.dart
│   │       ├── nutrition_tables.dart
│   │       └── workout_tables.dart
│   ├── account_store.dart
│   ├── sqflite_account_store.dart
│   ├── app_settings_store.dart
│   ├── auth_repository.dart
│   ├── health_repository.dart
│   ├── nutrition_repository.dart
│   └── workout_repository.dart
│
├── models/
├── screens/
├── services/
│   ├── firebase_bootstrap.dart
│   ├── sync_service.dart
│   ├── audio_service.dart
│   ├── meal_reminder_service.dart
│   └── notification_service.dart
├── theme/
├── utils/
└── widgets/
```

---

## 🚀 Development Roadmap

### Phase 1 — Analysis & Design ✅
* UI/UX planning and requirement analysis.

### Phase 2 — Flutter UI Development ✅
* Complete navigation structure, Authentication, Dashboard, Health, Nutrition, and Workout screens.

### Phase 3 — SQLite & Firebase Integration 🚧 (In Progress)
* ✅ Shared SQLite foundation (`AppDatabase`, modular table schemas, `SqfliteAccountStore`, `AppSettingsStore`)
* ✅ Firebase Auth (Email/Password, Google Sign-In, Password Reset) + Cloud Firestore `SyncService`
* ✅ Dashboard & Settings upgrades (Streak summary, live Notification Drawer, Backup/Restore & Sync Logs)
* ⏳ Module SQLite stores for Health, Workout, and Nutrition teams

### Phase 4 — External API Integration ⏳ (Planned)
* Additional external health/nutrition API integrations.

---

## ⚠️ Disclaimer

HealthFlow is an academic software project intended for personal health tracking and educational purposes.
The application is **not intended to diagnose, treat, or replace professional medical advice**.

---

## 📄 License

This project was created for educational and academic purposes.
