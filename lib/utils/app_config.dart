enum AppFlavor {
  marketplace,  // Browse all stores, order from any store
  standalone,   // Must select a store first, then browse that store only
}

class AppConfig {
  // API Configuration
  // static const String baseUrl = 'http://localhost:3000/api';
  // static const String baseUrl = 'https://e91cd2d6f04b.ngrok-free.app/api';
  // static const String baseUrl = 'https://food-delivery-vite.vercel.app/api';
  // static const String baseUrl = 'https://grofuze.online/api';
  static const String baseUrl = 'https://grofuze-market.grofuze.online/api';
  // For production, use: static const String baseUrl = 'https://api.yourdomain.com/api';
  
  // Razorpay Configuration
  static const String razorpayKeyId = 'rzp_test_bfJ59y5tYQRluS'; // Replace with your key

  
  // Google Maps Configuration
  static const String MAP_API_KEY = "AIzaSyC5qq_ZCa4vOMdiEZxtwtgUao0mL7JjGJc";
  
  // App Info
  static const String appName = 'GroFuze';
  static const String appVersion = '1.0.0';
  
  // App Flavor Configuration
  // Set to 'marketplace' to allow browsing all stores and ordering from any store
  // Set to 'standalone' to require selecting a specific store before browsing
  static const AppFlavor appFlavor = AppFlavor.marketplace;
  // static const AppFlavor appFlavor = AppFlavor.standalone;

  // Colors
  static const int primaryColor = 0xFFFF6B35; // Orange
  static const int secondaryColor = 0xFFF7931E;
  static const int backgroundColor = 0xFFF5F5F5;
  
  // API Endpoints
  static const String authSignup = '/mobile/auth/signup';
  static const String authSignin = '/mobile/auth/signin';
  static const String authGoogle = '/mobile/auth/google';
  static const String profile = '/mobile/profile';
  static const String categories = '/mobile/categories';
  static const String products = '/mobile/products';
  static const String productDetail = '/mobile/products';
  static const String cart = '/mobile/cart';
  static const String cartItems = '/mobile/cart/items';
  static const String addresses = '/mobile/addresses';
  static const String orders = '/mobile/orders';
  static const String orderFeedback = '/mobile/orders'; // Will be used as /mobile/orders/{id}/feedback
  static const String reviews = '/mobile/products';
  static const String support = '/mobile/support';
  static const String paymentVerify = '/mobile/payments/verify';
  static const String banners = '/mobile/banners';
  static const String wishlist = '/mobile/wishlist';
  static const String stores = '/mobile/stores';
  static const String tenants = '/mobile/tenants';
  static const String dashboardCategories = '/mobile/dashboard-categories';
  static const String dashboardCategoryProducts = '/mobile/dashboard-categories';
  static const String notifications = '/mobile/notifications';
  static const String deviceToken = '/mobile/device-token';
}
