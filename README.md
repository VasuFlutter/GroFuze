# Food Delivery Flutter App

A Flutter mobile application for the Food Delivery system with complete customer features.

## Features

- 🔐 **Authentication** - Sign up and sign in
- 🍕 **Product Browsing** - Browse products by category
- 🛒 **Shopping Cart** - Add, update, and remove items
- 📦 **Order Management** - Place orders, track status
- 💳 **Payment Integration** - Razorpay payment gateway
- ⭐ **Reviews & Ratings** - Rate and review products
- 🎫 **Support Tickets** - Create and track support tickets
- 📍 **Address Management** - Manage delivery addresses
- 👤 **Profile Management** - Update user profile

## Setup

### Prerequisites

- Flutter SDK (>=3.0.0)
- Dart SDK
- Android Studio / VS Code with Flutter extensions

### Installation

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```

2. **Configure API endpoint:**
   - Open `lib/utils/app_config.dart`
   - Update `baseUrl` to match your API server:
     ```dart
     static const String baseUrl = 'http://localhost:3000/api';
     // Or for production:
     // static const String baseUrl = 'https://api.yourdomain.com/api';
     ```

3. **Configure Razorpay (if using payments):**
   - Update `razorpayKeyId` in `lib/utils/app_config.dart`
   - Add Razorpay package configuration for Android/iOS

### Running the App

```bash
# Run on connected device/emulator
flutter run

# Run in release mode
flutter run --release

# Build APK locally
flutter build apk --release
```

## Docker Build (CI/CD & Coolify)

The project includes a Dockerfile for building APKs in CI/CD pipelines and Coolify deployments.

### Prerequisites

- Docker installed and running

### Building APK with Docker

#### Option 1: Using the build script (Recommended)

```bash
./build-apk.sh
```

This will:
- Build the Docker image
- Extract the APK to `./app-release.apk`

#### Option 2: Manual Docker commands

```bash
# Build the Docker image
docker build -t flutter-apk:latest .

# Extract the APK
docker create --name temp-container flutter-apk:latest
docker cp temp-container:/app/build/app/outputs/flutter-apk/app-release.apk ./app-release.apk
docker rm temp-container
```

### Coolify Deployment

The Dockerfile is optimized for Coolify deployment. It builds the APK and serves it via nginx.

**Quick Start:**
1. Create a new resource in Coolify
2. Select "Dockerfile" as the build pack
3. Set port to `80`
4. Deploy!

After deployment, access the APK at:
- Download page: `http://your-domain/`
- Direct download: `http://your-domain/app-release.apk`

See [COOLIFY_DEPLOYMENT.md](./COOLIFY_DEPLOYMENT.md) for detailed instructions.

### CI/CD Integration

#### GitHub Actions

The project includes a GitHub Actions workflow (`.github/workflows/build-apk.yml`) that:
- Builds the APK on push to main/master/develop branches
- Uploads the APK as an artifact
- Can be triggered manually via `workflow_dispatch`

#### Other CI/CD Platforms

The Dockerfile can be used with any CI/CD platform that supports Docker:

```yaml
# Example for GitLab CI
build_apk:
  image: docker:latest
  services:
    - docker:dind
  script:
    - docker build -t flutter-apk .
    - docker create --name temp flutter-apk
    - docker cp temp:/app/build/app/outputs/flutter-apk/app-release.apk ./app-release.apk
    - docker rm temp
  artifacts:
    paths:
      - app-release.apk
```

### Output

The built APK will be available at:
- Container path: `/app/build/app/outputs/flutter-apk/app-release.apk`
- Local path (after extraction): `./app-release.apk`

## Project Structure

```
lib/
├── main.dart                 # App entry point
├── models/                   # Data models
│   ├── user_model.dart
│   ├── product_model.dart
│   ├── cart_model.dart
│   └── order_model.dart
├── providers/                # State management
│   ├── auth_provider.dart
│   ├── product_provider.dart
│   ├── cart_provider.dart
│   └── order_provider.dart
├── services/                 # API services
│   └── api_service.dart
├── screens/                  # UI screens
│   ├── splash_screen.dart
│   ├── auth/
│   │   ├── login_screen.dart
│   │   └── signup_screen.dart
│   ├── home/
│   │   └── home_screen.dart
│   ├── products/
│   ├── cart/
│   ├── orders/
│   └── profile/
├── widgets/                  # Reusable widgets
└── utils/                    # Utilities
    └── app_config.dart
```

## API Integration

The app uses the same API endpoints as the web application:

- Base URL: Configured in `app_config.dart`
- Authentication: Bearer token stored in SharedPreferences
- All endpoints match the backend API structure

## Features Implementation Status

- ✅ Authentication (Sign up, Sign in)
- ✅ Product browsing
- ✅ Shopping cart
- ✅ Order management
- ⏳ Payment integration (Razorpay)
- ⏳ Reviews & ratings
- ⏳ Support tickets
- ⏳ Address management
- ⏳ Profile management

## Next Steps

1. Complete remaining screens (Products, Cart, Orders, Profile)
2. Implement Razorpay payment integration
3. Add reviews and ratings UI
4. Implement support ticket system
5. Add address management screens
6. Add product detail screen
7. Implement search functionality
8. Add pull-to-refresh
9. Add error handling and loading states
10. Add offline support

## Notes

- The app uses Provider for state management
- API service handles authentication tokens automatically
- All API calls are centralized in `api_service.dart`
- Models match the backend data structure


flutter pub run build_runner build --delete-conflicting-outputs