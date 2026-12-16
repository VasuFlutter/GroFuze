import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/push_notification_service.dart';
import '../utils/app_config.dart';
import 'auth/login_screen.dart';
import 'home/home_screen.dart';
import 'tenant_store_selection_screen.dart';
import 'marketplace/marketplace_stores_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    if (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        // Check app flavor
        if (AppConfig.appFlavor == AppFlavor.marketplace) {
          // Marketplace mode: Allow browsing all stores
          // Check authentication
          final authProvider = Provider.of<AuthProvider>(context, listen: false);
          await authProvider.loadUser();
          
          if (mounted) {
            if (authProvider.isAuthenticated) {
              // Initialize push notifications if user is already logged in
              try {
                await PushNotificationService().initialize();
              } catch (e) {
                debugPrint('⚠️ Failed to initialize push notifications: $e');
              }
              
              // Go to HomeScreen - it will show marketplace if no store is selected
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const HomeScreen()),
              );
            } else {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            }
          }
        } else {
          // Standalone mode: Must select a store first
          final apiService = ApiService();
          final tenantId = await apiService.getTenantId();
          final storeId = await apiService.getStoreId();
          
          // If no tenant/store selected, go to selection screen
          if (tenantId == null || storeId == null) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const TenantStoreSelectionScreen()),
            );
            return;
          }
          
          // Check authentication
          final authProvider = Provider.of<AuthProvider>(context, listen: false);
          await authProvider.loadUser();
          
          if (mounted) {
            if (authProvider.isAuthenticated) {
              // Initialize push notifications if user is already logged in
              try {
                await PushNotificationService().initialize();
              } catch (e) {
                debugPrint('⚠️ Failed to initialize push notifications: $e');
              }
              
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const HomeScreen()),
              );
            } else {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            }
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFA5D6A7), // Light green
              const Color(0xFFC8E6C9), // Lighter green
              const Color(0xFFE8F5E9), // Very light green
              Colors.white, // White
            ],
            stops: const [0.0, 0.3, 0.6, 1.0],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildAppIcon(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppIcon() {
    // Load the app logo from assets
    return Image.asset(
      'assets/images/app_logo_banner.png',
      // width: 120,
      // height: 120,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        debugPrint('Error loading app logo: $error');
        // Fallback icon
        return const Icon(
          Icons.restaurant,
          size: 100,
          color: Colors.white,
        );
      },
    );
  }
}

