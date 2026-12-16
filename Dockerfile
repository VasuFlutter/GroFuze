# Flutter APK Build Dockerfile for CI/CD and Coolify
# This Dockerfile builds a release APK and serves it via HTTP
# Output: build/app/outputs/flutter-apk/app-release.apk
# Access: http://your-coolify-domain/app-release.apk

FROM ghcr.io/cirruslabs/flutter:stable AS builder

# Set environment variables to suppress Flutter warnings
ENV FLUTTER_GIT_URL=https://github.com/flutter/flutter.git
ENV FLUTTER_ROOT=/sdks/flutter

# Set working directory
WORKDIR /app

# Switch to stable channel (ignore errors if already on stable or can't switch)
RUN flutter channel stable || true

# Enable Flutter for Android (suppress root warning - it's fine in Docker)
# The warnings are non-fatal, so we continue even if doctor shows issues
RUN flutter doctor 2>&1 | head -20 || true

# Accept Android licenses (required for building)
RUN yes | flutter doctor --android-licenses || true

# Copy pubspec files first for better Docker layer caching
# This allows dependencies to be cached if pubspec files don't change
COPY pubspec.yaml pubspec.lock* ./

# Get Flutter dependencies
# This layer will be cached unless pubspec files change
RUN flutter pub get

# Copy the rest of the application source code
COPY . .

# Build APK in release mode
# The APK will be created at: build/app/outputs/flutter-apk/app-release.apk
RUN flutter build apk --release

# Final stage: Serve the APK via HTTP (for Coolify)
FROM nginx:alpine

# Copy the built APK to nginx html directory
COPY --from=builder /app/build/app/outputs/flutter-apk/app-release.apk /usr/share/nginx/html/app-release.apk

# Create a simple HTML page for downloading the APK
RUN cat > /usr/share/nginx/html/index.html << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>GroFuze - APK Download</title>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
        body { font-family: Arial, sans-serif; text-align: center; padding: 50px; background: #f5f5f5; }
        .container { max-width: 600px; margin: 0 auto; background: white; padding: 40px; border-radius: 10px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }
        h1 { color: #333; margin-bottom: 20px; }
        .download-btn { display: inline-block; padding: 15px 30px; background: #4CAF50; color: white; text-decoration: none; border-radius: 5px; font-size: 18px; margin-top: 20px; }
        .download-btn:hover { background: #45a049; }
        .info { margin-top: 30px; color: #666; }
    </style>
</head>
<body>
    <div class="container">
        <h1>📱 GroFuze App</h1>
        <p>Download the latest Android APK</p>
        <a href="/app-release.apk" class="download-btn" download>Download APK</a>
        <div class="info">
            <p><strong>Version:</strong> 1.0.0</p>
            <p><strong>Build Date:</strong> Built on deployment</p>
        </div>
    </div>
</body>
</html>
EOF

# Configure nginx to listen on port 3000 (Coolify default)
RUN sed -i 's/listen       80;/listen       3000;/' /etc/nginx/conf.d/default.conf && \
    sed -i 's/listen  \[::\]:80;/listen  [::]:3000;/' /etc/nginx/conf.d/default.conf

# Expose port 3000 (Coolify expects this port)
EXPOSE 3000

# Start nginx
CMD ["nginx", "-g", "daemon off;"]

