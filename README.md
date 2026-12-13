# ClubLink

ClubLink is a cross-platform Flutter application designed to help users discover, join, and manage club activities. It provides a seamless experience across Mobile (Android/iOS), Desktop (Windows/Linux), and Web.

## 🚀 Features

*   **User Authentication**: Persistent login sessions using `shared_preferences`.
*   **Club Management**:
    *   **Discover**: Search and browse available public clubs.
    *   **My Clubs**: Filter view to see clubs you have already joined.
    *   **Creation**: Create new clubs with specific categories and privacy settings.
*   **Profile Customization**: Update user display names and profile pictures (using local file storage).
*   **Cross-Platform Database**: Powered by `sqflite` with FFI support for Desktop and Web compatibility.
*   **Search & Filter**: Real-time search functionality to find specific clubs by name or category.

## 🛠 Tech Stack

*   **Frontend**: Flutter (Dart)
*   **Local Database**: sqflite / sqflite_common_ffi
*   **State & Storage**: shared_preferences for light metadata and auth state.
*   **Utilities**: 
    *   `crypto`: For password hashing and security.
    *   `image_picker`: For profile and club image selection.
    *   `path`: For cross-platform file system pathing.

## 📁 Project Structure

```text
lib/
├── main.dart                # Application entry point and initialization
├── pages/
│   ├── login.dart           # User login and registration interface
│   ├── home.dart            # Main dashboard with club listings and search
│   ├── profile.dart         # User profile management
│   ├── club_create.dart     # Form to create new clubs
│   └── club_detail.dart     # Detailed view of a specific club
├── services/
│   └── database_helper.dart # Singleton for SQLite database operations
└── models/                  # (Implicit) Data models for Clubs and Users
```

## ⚙️ Setup & Installation

### Prerequisites
*   Flutter SDK (^3.10.8)
*   Dart SDK (^3.10.8)
*   For Desktop: C++ build tools (Visual Studio for Windows, CMake/GCC for Linux)

### Steps
1.  **Clone the repository**:
    ```bash
    git clone <repository-url>
    cd clublink
    ```
2.  **Install dependencies**:
    ```bash
    flutter pub get
    ```
3.  **Run the application**:
    *   **Mobile/Desktop**:
        ```bash
        flutter run
        ```
    *   **Web**:
        ```bash
        flutter run -d chrome
        ```

## 🗄 Database Logic

The application uses a centralized `DatabaseHelper`. 

*   **On Mobile**: Uses standard `sqflite`.
*   **On Windows/Linux**: Initializes `sqflite_ffi_init()` to allow SQLite to run on desktop environments.
*   **On Web**: Uses `databaseFactoryFfiWeb` for indexedDB-backed SQLite storage.

### Key Tables (Inferred)
*   **Users**: Stores user credentials (hashed), profile paths, and names.
*   **Clubs**: Stores club names, categories, privacy status, and owner IDs.
*   **Memberships**: Maps users to clubs with specific roles (Owner, Admin, Member).

## 🧩 Development Guidelines

*   **Linter**: The project follows the `flutter_lints` package rules. See `analysis_options.yaml`.
*   **Build Modes**:
    *   `Debug`: Used for development with Hot Reload.
    *   `Release`: Optimized for performance (AOT compiled).

## 📝 Future Roadmap

1.  **Cloud Sync**: Integrating Firebase or a REST API for multi-device synchronization.
2.  **Push Notifications**: Notifying users of new club events.
3.  **Chat Integration**: Real-time messaging within club pages.

---
*Documentation generated for Mobile Computing Final Project.*