# Coolify Deployment Guide

This guide explains how to deploy the Flutter mobile app APK builder to Coolify.

## Overview

The Dockerfile is configured to:
1. Build the Flutter APK in release mode
2. Serve the APK via an nginx web server
3. Provide a simple download page

## Deployment Steps

### Option 1: Using Coolify UI (Recommended)

1. **Create a New Resource in Coolify:**
   - Go to your Coolify dashboard
   - Click "New Resource" → "Docker Compose" or "Dockerfile"
   - Select your Git repository or upload the code

2. **Configure the Application:**
   - **Name:** `flutter-apk-builder` (or any name you prefer)
   - **Build Pack:** Dockerfile
   - **Dockerfile Path:** `Dockerfile` (or `./Dockerfile`)
   - **Port:** `80` (nginx default port)
   - **Domain:** Set your desired domain (e.g., `apk.yourdomain.com`)

3. **Environment Variables:**
   - No environment variables required for basic build
   - If you need to configure API endpoints, you can add them:
     ```
     API_BASE_URL=https://api.yourdomain.com
     ```

4. **Deploy:**
   - Click "Deploy" or "Save & Deploy"
   - Coolify will build the Docker image and start the container

### Option 2: Using Docker Compose (if supported)

If your Coolify instance supports docker-compose:

1. Use the provided `coolify.yml` file
2. Coolify will automatically detect and use it
3. The service will be available on port 80

### Option 3: Manual Docker Deployment

If you prefer to deploy manually:

```bash
# Build the image
docker build -t flutter-apk-server:latest .

# Run the container
docker run -d \
  --name flutter-apk-server \
  -p 80:80 \
  --restart unless-stopped \
  flutter-apk-server:latest
```

## Accessing the APK

After deployment, you can access the APK in two ways:

### 1. Download Page (Recommended)
Visit your Coolify domain:
```
http://your-coolify-domain/
```
You'll see a nice download page with a download button.

### 2. Direct APK Link
Direct download link:
```
http://your-coolify-domain/app-release.apk
```

## Updating the APK

To update the APK with new code:

1. **Via Coolify UI:**
   - Go to your application in Coolify
   - Click "Redeploy" or "Rebuild"
   - Coolify will rebuild the image and restart the container

2. **Via Git:**
   - Push your changes to the repository
   - Coolify will automatically detect changes (if auto-deploy is enabled)
   - Or manually trigger a rebuild

3. **Via CLI:**
   ```bash
   # SSH into your Coolify server
   cd /path/to/your/app
   docker-compose down
   docker-compose build --no-cache
   docker-compose up -d
   ```

## Build Time

The first build may take 10-15 minutes as it:
- Downloads Flutter SDK
- Installs dependencies
- Builds the APK

Subsequent builds will be faster due to Docker layer caching.

## Troubleshooting

### Build Fails

1. **Check Build Logs:**
   - In Coolify, go to your application
   - Click on "Logs" to see build output
   - Look for error messages

2. **Common Issues:**
   - **Android licenses not accepted:** The Dockerfile handles this automatically
   - **Out of memory:** Increase Docker memory limit in Coolify settings
   - **Network issues:** Check if the server can access `ghcr.io` (Flutter image)

### APK Not Accessible

1. **Check Container Status:**
   ```bash
   docker ps | grep flutter-apk
   ```

2. **Check Nginx Logs:**
   ```bash
   docker logs flutter-apk-server
   ```

3. **Verify Port Mapping:**
   - Ensure port 80 is correctly mapped
   - Check Coolify port configuration

### APK File Not Found

1. **Verify Build Success:**
   - Check build logs for "Built app-release.apk" message
   - Ensure the build completed without errors

2. **Check File Location:**
   ```bash
   docker exec flutter-apk-server ls -la /usr/share/nginx/html/
   ```

## Customization

### Change Download Page

Edit the HTML in the Dockerfile (around line 30-40) to customize the download page.

### Add Version Information

You can add version information by:
1. Adding a `VERSION` file to your project
2. Reading it in the Dockerfile
3. Displaying it on the download page

### Multiple APK Variants

To build multiple APK variants (e.g., debug, release, split APKs), modify the Dockerfile to:
1. Build multiple variants
2. Serve them all via nginx
3. Create a download page with links to all variants

## CI/CD Integration

You can integrate this with your CI/CD pipeline:

```yaml
# Example GitHub Actions workflow
- name: Deploy to Coolify
  run: |
    # Trigger Coolify rebuild via webhook
    curl -X POST https://your-coolify-instance.com/api/webhooks/your-webhook-id
```

## Security Considerations

1. **HTTPS:** Configure SSL/TLS in Coolify for secure downloads
2. **Authentication:** Add basic auth or API key protection if needed
3. **Rate Limiting:** Configure nginx rate limiting to prevent abuse
4. **Access Control:** Restrict access to specific IPs if needed

## Performance

- **Build Time:** 10-15 minutes (first build), 5-10 minutes (cached builds)
- **Container Size:** ~2-3 GB (includes Flutter SDK and build tools)
- **Runtime Size:** ~50 MB (nginx + APK file)
- **Memory Usage:** ~500 MB during build, ~50 MB at runtime

## Support

For issues specific to:
- **Coolify:** Check [Coolify Documentation](https://coolify.io/docs)
- **Flutter Build:** Check Flutter build logs
- **Docker:** Check Docker logs and container status

