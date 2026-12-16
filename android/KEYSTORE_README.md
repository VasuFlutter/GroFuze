# Android Keystore Configuration

## Files Created

1. **`android/app/upload-keystore.jks`** - Your signing keystore file
2. **`android/app/key.properties`** - Keystore configuration file

## ⚠️ IMPORTANT SECURITY NOTES

1. **NEVER commit these files to version control!** They are already added to `.gitignore`
2. **Backup your keystore file** - If you lose it, you won't be able to update your app on Play Store
3. **Change the default passwords** - The current passwords are placeholders

## Current Configuration

- **Keystore Password**: `android` (CHANGE THIS!)
- **Key Password**: `android` (CHANGE THIS!)
- **Key Alias**: `upload`
- **Validity**: 10,000 days (~27 years)

## How to Change Passwords

### Option 1: Create a new keystore (Recommended for production)

```bash
cd android/app
keytool -genkey -v -keystore grofuze-customer-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

You'll be prompted to enter:
- Keystore password (create a strong password)
- Key password (can be same as keystore password)
- Your name, organization, etc.

Then update `key.properties` with your new passwords.

### Option 2: Change passwords of existing keystore

```bash
cd android/app
keytool -storepasswd -keystore grofuze-customer-keystore.jks
keytool -keypasswd -alias upload -keystore grofuze-customer-keystore.jks
```

## Building Release APK

Once configured, build your release APK:

```bash
flutter build apk --release
```

Or for App Bundle (recommended for Play Store):

```bash
flutter build appbundle --release
```

The signed APK/AAB will be in:
- APK: `build/app/outputs/flutter-apk/app-release.apk`
- AAB: `build/app/outputs/bundle/release/app-release.aab`

## Play Store Upload

1. Go to [Google Play Console](https://play.google.com/console)
2. Create a new app or select existing app
3. Go to "Production" → "Create new release"
4. Upload the `.aab` file (recommended) or `.apk` file
5. Fill in release notes and submit for review

## Backup Instructions

**CRITICAL**: Store your keystore file and passwords in a secure location:

1. Copy `upload-keystore.jks` to a secure backup location
2. Save your passwords in a password manager
3. Consider using Google Play App Signing (recommended) - Google manages your signing key

## Troubleshooting

If you get signing errors:
- Verify `key.properties` file exists and has correct paths
- Check that passwords in `key.properties` match your keystore
- Ensure `upload-keystore.jks` is in `android/app/` directory

