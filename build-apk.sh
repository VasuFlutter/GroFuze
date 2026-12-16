#!/bin/bash

# Build Flutter APK using Docker
# This script builds the APK and extracts it to the current directory

set -e

echo "🚀 Building Flutter APK with Docker..."

# Build the Docker image
docker build -t flutter-apk:latest .

echo "📦 Extracting APK from container..."

# Create a temporary container and extract the APK
CONTAINER_ID=$(docker create flutter-apk:latest)
docker cp ${CONTAINER_ID}:/app/build/app/outputs/flutter-apk/app-release.apk ./app-release.apk
docker rm ${CONTAINER_ID}

echo "✅ APK built successfully!"
echo "📱 Output: $(pwd)/app-release.apk"

# Optional: Show APK info
if command -v aapt &> /dev/null; then
    echo ""
    echo "📋 APK Information:"
    aapt dump badging ./app-release.apk | grep -E "package|versionCode|versionName" | head -3
fi

