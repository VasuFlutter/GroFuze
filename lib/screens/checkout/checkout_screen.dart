import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/cart_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/address_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/store_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/address_model.dart';
import '../../models/order_model.dart';
import '../../utils/currency_utils.dart';
import '../../services/razorpay_service.dart';
import '../../widgets/celebration_confetti.dart';
import '../../services/api_service.dart';
import '../addresses/add_address_screen.dart';
import '../coupons/coupons_list_screen.dart';
import 'coupon_dialog.dart';
import 'package:intl/intl.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String? _selectedAddressId;
  String _paymentMethod = 'cash';
  String? _paymentGateway;
  String? _couponCode;
  double _discount = 0.0;
  final TextEditingController _couponController = TextEditingController();
  bool _showAvailableCoupons = false;
  final RazorpayService _razorpayService = RazorpayService();
  String? _deliveryInstructions; // Store selected delivery instruction
  bool _showCelebration = false; // Flag to trigger celebration animation
  
  // Scheduled delivery state
  String _deliveryOption = 'now'; // 'now' or 'scheduled'
  DateTime? _selectedDate;
  String? _selectedTimeSlotId;
  List<Map<String, dynamic>> _availableTimeSlots = [];
  bool _loadingTimeSlots = false;
  Map<String, dynamic>? _scheduledDeliveryConfig;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      final addressProvider = Provider.of<AddressProvider>(context, listen: false);
      final cartProvider = Provider.of<CartProvider>(context, listen: false);
      final couponProvider = Provider.of<CouponProvider>(context, listen: false);
      // Get tenantId and storeId from storeProvider, with fallback to cart's currentStoreId
      final tenantId = storeProvider.selectedTenant?.id;
      final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;
      
      addressProvider.loadAddresses(tenantId: tenantId, storeId: storeId).then((_) {
        // Auto-select default address if available
        if (addressProvider.addresses.isNotEmpty) {
          final defaultAddress = addressProvider.addresses.firstWhere(
            (a) => a.isDefault,
            orElse: () => addressProvider.addresses.first,
          );
          if (mounted) {
            setState(() {
              _selectedAddressId = defaultAddress.id;
            });
          }
        }
      });
      
      // Load available coupons (use subtotal, not total)
      couponProvider.loadAvailableCoupons(
        cartProvider.subtotal,
        tenantId: tenantId,
        storeId: storeId,
      );
      
      // Check if scheduled delivery is enabled for this store
      _checkScheduledDeliveryEnabled(storeProvider);
      
      // Set default payment method based on store settings
      _setDefaultPaymentMethod(storeProvider);
    });
  }
  
  void _checkScheduledDeliveryEnabled(StoreProvider storeProvider) {
    final store = storeProvider.selectedStore;
    if (store?.settings != null) {
      final scheduledDelivery = store!.settings!['scheduledDelivery'];
      if (scheduledDelivery != null && scheduledDelivery['enabled'] == true) {
        setState(() {
          _scheduledDeliveryConfig = scheduledDelivery;
        });
      }
    }
  }
  
  void _setDefaultPaymentMethod(StoreProvider storeProvider) {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    
    // Priority: Use storeSettings from cart API if available, otherwise use store provider settings
    final cartStoreSettings = cartProvider.storeSettings;
    final store = storeProvider.selectedStore;
    final storeSettings = store?.settings;
    
    // Use cart storeSettings if available, otherwise fallback to store provider settings
    final settings = cartStoreSettings ?? storeSettings;
    
    // Check payment method availability
    // Note: If razorpayEnabled is not present in settings, it defaults to false
    // This means online payment won't be available unless explicitly enabled
    final cashOnDeliveryEnabled = settings?['cashOnDeliveryEnabled'] ?? true;
    final razorpayEnabled = settings?['razorpayEnabled'] ?? false;
    
    if (mounted) {
      setState(() {
        // Set default payment method based on what's available
        if (cashOnDeliveryEnabled) {
          _paymentMethod = 'cash';
          _paymentGateway = null;
        } else if (razorpayEnabled) {
          _paymentMethod = 'online';
          _paymentGateway = 'razorpay';
        }
        // If neither is enabled, keep default 'cash' (will show error when trying to place order)
      });
    }
  }
  
  Future<void> _loadTimeSlots(DateTime date) async {
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final storeId = storeProvider.selectedStore?.id;
    
    if (storeId == null) return;
    
    setState(() {
      _loadingTimeSlots = true;
    });
    
    try {
      final apiService = ApiService();
      final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final response = await apiService.get(
        '/mobile/stores/$storeId/delivery-slots?date=$dateStr',
        requiresAuth: false,
        tenantId: storeProvider.selectedTenant?.id,
        storeId: storeId,
      );
      
      if (mounted) {
        if (response['success'] == true && response['available'] == true) {
          setState(() {
            _availableTimeSlots = List<Map<String, dynamic>>.from(response['timeSlots'] ?? []);
            _loadingTimeSlots = false;
          });
        } else {
          setState(() {
            _availableTimeSlots = [];
            _loadingTimeSlots = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _availableTimeSlots = [];
          _loadingTimeSlots = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _couponController.dispose();
    _razorpayService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final orderProvider = Provider.of<OrderProvider>(context);
    final addressProvider = Provider.of<AddressProvider>(context);
    final couponProvider = Provider.of<CouponProvider>(context);
    final storeProvider = Provider.of<StoreProvider>(context);
    
    // Use subtotal, delivery fee, and tax from cart API response
    final subtotal = cartProvider.subtotal;
    final store = storeProvider.selectedStore;
    
    // Use tax information from cart API (already calculated)
    final tax = cartProvider.tax;
    final cgst = cartProvider.cgst;
    final sgst = cartProvider.sgst;
    final cgstRate = cartProvider.cgstRate;
    final sgstRate = cartProvider.sgstRate;
    final taxRate = cartProvider.taxRate;
    final isIndia = cartProvider.isIndia;
    
    // Calculate total: subtotal - discount + delivery fee + tax
    // Note: Tax from cart API is calculated on subtotal, but we need to adjust for discount
    // For simplicity, we'll use the tax from API and adjust total accordingly
    // In a real scenario, you might want to recalculate tax on (subtotal - discount)
    // But for now, we'll use the cart total which already includes everything
    final finalTotal = cartProvider.total - _discount; // Cart total already includes tax, just subtract discount
    final currencySymbol = CurrencyUtils.getCurrencySymbol(store?.settings);

    // Check for celebration trigger
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (cartProvider.getAndResetCelebration()) {
        setState(() {
          _showCelebration = true;
        });
        // Reset after animation
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _showCelebration = false;
            });
          }
        });
      }
    });

    return CelebrationConfetti(
      trigger: _showCelebration,
      onComplete: () {
        if (mounted) {
          setState(() {
            _showCelebration = false;
          });
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Checkout',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (storeProvider.selectedStore != null)
              Text(
                'Ordering from: ${storeProvider.selectedStore!.name}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                  color: Colors.white70,
                ),
              ),
          ],
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ordering from: Store Name
            if (storeProvider.selectedStore != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text(
                  'Ordering from: ${storeProvider.selectedStore!.name}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
              ),
            // SECTION 1: Items
            Text(
              'Items',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // Order Items
                    ...cartProvider.cart!.items.asMap().entries.map((entry) {
                      final index = entry.key;
                      final item = entry.value;
                      final isLast = index == cartProvider.cart!.items.length - 1;
                      
                      return Column(
                            children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                                    Text(
                                      item.productName,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                        color: const Color(0xFF333333),
                                      ),
                                    ),
                                    if (item.variantName.isNotEmpty && item.variantName != 'Default') ...[
                                      const SizedBox(height: 2),
                          Text(
                                        item.variantName,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                            ),
                          ),
                        ],
                                    const SizedBox(height: 2),
                                    Text(
                                      'Qty: ${item.quantity}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                          ),
                        ),
                        Text(
                                '${currencySymbol}${item.subtotal.toStringAsFixed(0)}',
                                style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: const Color(0xFF333333),
                          ),
                        ),
                      ],
                    ),
                          if (!isLast) ...[
                            const SizedBox(height: 12),
                            Divider(height: 1, color: Colors.grey.shade200),
                            const SizedBox(height: 12),
                          ],
                        ],
                      );
                    }).toList(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // SECTION 2: Coupons
            Text(
              'Coupons',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_couponCode != null)
                      // Applied coupon display
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                child: Row(
                  children: [
                            Icon(
                              Icons.local_offer,
                              color: Colors.green.shade700,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _couponCode!,
                                    style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.green.shade700,
                                        ),
                                      ),
                                  const SizedBox(height: 2),
                                      Text(
                                    'Discount: ${currencySymbol}${_discount.toStringAsFixed(0)}',
                                    style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              color: Colors.grey[600],
                              onPressed: () {
                                setState(() {
                                  _couponCode = null;
                                  _discount = 0.0;
                                  _couponController.clear();
                                });
                                couponProvider.clearCoupon();
                              },
                            ),
                          ],
                        ),
                      )
                    else
                      // Coupon input field
                    Row(
                      children: [
                          Expanded(
                            child: TextField(
                              controller: _couponController,
                              decoration: InputDecoration(
                                hintText: 'Enter coupon code',
                                hintStyle: GoogleFonts.plusJakartaSans(
                                  color: Colors.grey[400],
                                ),
                                prefixIcon: const Icon(Icons.local_offer_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFFFF6B35), width: 2),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                              style: GoogleFonts.plusJakartaSans(),
                              textCapitalization: TextCapitalization.characters,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: couponProvider.isLoading
                                ? null
                                : () async {
                                    final code = _couponController.text.trim().toUpperCase();
                                    if (code.isEmpty) return;
                                    
                              final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                              final cartProvider = Provider.of<CartProvider>(context, listen: false);
                              final tenantId = storeProvider.selectedTenant?.id;
                              final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;
                              
                              final validation = await couponProvider.validateCoupon(
                                code,
                                subtotal,
                                tenantId: tenantId,
                                storeId: storeId,
                              );
                              if (validation != null && mounted) {
                                setState(() {
                                        _couponCode = code;
                                  _discount = validation.discount;
                                });
                                      _couponController.clear();
                                    } else if (mounted && couponProvider.error != null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            couponProvider.error ?? 'Invalid coupon code',
                                            style: GoogleFonts.plusJakartaSans(),
                                          ),
                                          backgroundColor: Colors.red,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6B35),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: couponProvider.isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : Text(
                                    'Apply',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    // View available coupons button
                    InkWell(
                      onTap: () {
                                    setState(() {
                          _showAvailableCoupons = !_showAvailableCoupons;
                        });
                        if (_showAvailableCoupons && couponProvider.availableCoupons.isEmpty) {
                          final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                          final cartProvider = Provider.of<CartProvider>(context, listen: false);
                          final tenantId = storeProvider.selectedTenant?.id;
                          final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;
                          couponProvider.loadAvailableCoupons(
                            subtotal,
                            tenantId: tenantId,
                            storeId: storeId,
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.list,
                              size: 18,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'View Available Coupons',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                color: Colors.grey[700],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              _showAvailableCoupons ? Icons.expand_less : Icons.expand_more,
                              color: Colors.grey[600],
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Available coupons list
                    if (_showAvailableCoupons) ...[
                      const SizedBox(height: 12),
                      Divider(height: 1, color: Colors.grey.shade200),
                      const SizedBox(height: 12),
                      if (couponProvider.isLoading)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (couponProvider.availableCoupons.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'No coupons available',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      else
                        ...couponProvider.availableCoupons.map((coupon) {
                          return InkWell(
                            onTap: () async {
                              // Automatically apply the coupon when tapped
                              final code = coupon.code.toUpperCase();
                              _couponController.text = code;
                              
                              final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                              final cartProvider = Provider.of<CartProvider>(context, listen: false);
                              final tenantId = storeProvider.selectedTenant?.id;
                              final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;
                              
                              final validation = await couponProvider.validateCoupon(
                                code,
                                subtotal,
                                tenantId: tenantId,
                                storeId: storeId,
                              );
                              
                              if (mounted) {
                                if (validation != null) {
                                setState(() {
                                    _couponCode = code;
                                  _discount = validation.discount;
                                    _showAvailableCoupons = false;
                                  });
                                  _couponController.clear();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Coupon applied successfully!',
                                        style: GoogleFonts.plusJakartaSans(),
                                      ),
                                      backgroundColor: Colors.green,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        couponProvider.error ?? 'Invalid coupon code',
                                        style: GoogleFonts.plusJakartaSans(),
                                      ),
                                      backgroundColor: Colors.red,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF6B35).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.local_offer,
                                      size: 16,
                                      color: Color(0xFFFF6B35),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          coupon.code,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: const Color(0xFF333333),
                                          ),
                                        ),
                                        if (coupon.description != null && coupon.description!.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            coupon.description!,
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 12,
                                              color: Colors.grey[600],
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    coupon.type == 'percentage'
                                        ? '${coupon.value.toStringAsFixed(0)}% OFF'
                                        : '${currencySymbol}${coupon.value.toStringAsFixed(0)} OFF',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: const Color(0xFFFF6B35),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // SECTION 3: Delivery Instructions
            Text(
              'Delivery Instructions',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: InkWell(
                onTap: () => _showDeliveryInstructionsBottomSheet(context, currencySymbol),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(
                        Icons.note_outlined,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _deliveryInstructions ?? 'Add delivery instructions',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 15,
                                fontWeight: _deliveryInstructions != null ? FontWeight.w600 : FontWeight.normal,
                                color: _deliveryInstructions != null ? const Color(0xFF333333) : Colors.grey[600],
                              ),
                            ),
                            if (_deliveryInstructions != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Tap to change',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: Colors.grey[600],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Scheduled Delivery Section (only if enabled)
            if (_scheduledDeliveryConfig != null) ...[
              const SizedBox(height: 24),
              Text(
                'Delivery Time',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RadioListTile<String>(
                        title: Text(
                          'Deliver Now',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: 'now',
                        groupValue: _deliveryOption,
                        onChanged: (value) {
                          setState(() {
                            _deliveryOption = value!;
                            _selectedDate = null;
                            _selectedTimeSlotId = null;
                            _availableTimeSlots = [];
                          });
                        },
                        activeColor: const Color(0xFFFF6B35),
                      ),
                      Divider(height: 1, color: Colors.grey.shade200),
                      RadioListTile<String>(
                        title: Text(
                          'Schedule for Later',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: 'scheduled',
                        groupValue: _deliveryOption,
                        onChanged: (value) {
                          setState(() {
                            _deliveryOption = value!;
                            // Set default date to tomorrow if not set
                            if (_selectedDate == null) {
                              _selectedDate = DateTime.now().add(const Duration(days: 1));
                              _loadTimeSlots(_selectedDate!);
                            }
                          });
                        },
                        activeColor: const Color(0xFFFF6B35),
                      ),
                      if (_deliveryOption == 'scheduled') ...[
                        const SizedBox(height: 16),
                        // Date Picker
                        InkWell(
                          onTap: () async {
                            final now = DateTime.now();
                            final minDate = now.add(Duration(
                              hours: _scheduledDeliveryConfig!['advanceBookingHours'] ?? 2,
                            ));
                            final maxDate = now.add(Duration(
                              days: _scheduledDeliveryConfig!['maxAdvanceBookingDays'] ?? 7,
                            ));
                            
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate ?? minDate,
                              firstDate: minDate,
                              lastDate: maxDate,
                              helpText: 'Select delivery date',
                            );
                            
                            if (picked != null && mounted) {
                              setState(() {
                                _selectedDate = picked;
                                _selectedTimeSlotId = null;
                              });
                              await _loadTimeSlots(picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 20, color: Color(0xFFFF6B35)),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Delivery Date',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _selectedDate != null
                                            ? DateFormat('EEEE, MMMM d, y').format(_selectedDate!)
                                            : 'Select date',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF333333),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right, color: Colors.grey),
                              ],
                            ),
                          ),
                        ),
                        if (_selectedDate != null) ...[
                          const SizedBox(height: 16),
                          // Time Slot Selector
                          if (_loadingTimeSlots)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(),
                              ),
                            )
                          else if (_availableTimeSlots.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.orange.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, size: 20, color: Colors.orange.shade700),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'No time slots available for this date',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 14,
                                        color: Colors.orange.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Select Time Slot',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _availableTimeSlots.map((slot) {
                                    final isSelected = _selectedTimeSlotId == slot['id'];
                                    return InkWell(
                                      onTap: () {
                                        setState(() {
                                          _selectedTimeSlotId = slot['id'];
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(0xFFFF6B35).withOpacity(0.1)
                                              : Colors.grey.shade50,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isSelected
                                                ? const Color(0xFFFF6B35)
                                                : Colors.grey.shade300,
                                            width: isSelected ? 2 : 1,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.access_time,
                                              size: 16,
                                              color: isSelected
                                                  ? const Color(0xFFFF6B35)
                                                  : Colors.grey[600],
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '${slot['label']} (${slot['startTime']} - ${slot['endTime']})',
                                              style: GoogleFonts.plusJakartaSans(
                                                fontSize: 13,
                                                fontWeight: isSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.normal,
                                                color: isSelected
                                                    ? const Color(0xFFFF6B35)
                                                    : const Color(0xFF333333),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            // SECTION 4: Total Summary (Tappable to view breakdown)
            InkWell(
              onTap: () => _showPriceBreakdownBottomSheet(
                context,
                currencySymbol,
                subtotal,
                _discount,
                cartProvider.deliveryFeeCustomerAmount,
                cartProvider.deliveryFeeStoreAmount,
                cartProvider.deliveryFeePlatformAmount,
                cartProvider.totalFees ?? 0,
                cartProvider.fees,
                tax,
                cgst,
                sgst,
                cgstRate,
                sgstRate,
                taxRate,
                isIndia,
                finalTotal,
              ),
              child: Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Total',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF333333),
                                    ),
                                  ),
                                  if (_discount > 0) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '${currencySymbol}${(finalTotal + _discount).toStringAsFixed(2)}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 16,
                                        color: Colors.grey[500],
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap to view breakdown',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: Colors.grey[500],
                              decoration: TextDecoration.underline,
                              decorationStyle: TextDecorationStyle.dotted,
                            ),
                          ),
                            ],
                          ),
                          Text(
                            '${currencySymbol}${finalTotal.toStringAsFixed(2)}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                        ],
                      ),
                      if (_discount > 0) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green.shade300,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 16,
                                color: Colors.green.shade700,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Saved ${currencySymbol}${_discount.toStringAsFixed(2)}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.green.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            // Delivery fee upselling message (from deliveryFeeUpsell)
            if (cartProvider.cart?.deliveryFeeUpsell != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_shipping,
                      size: 18,
                      color: Colors.orange.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cartProvider.cart!.deliveryFeeUpsell!.message,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: Colors.orange.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (cartProvider.deliveryFeeCustomerAmount > 0 && 
                cartProvider.cart?.freeDeliveryThreshold != null &&
                cartProvider.cart!.freeDeliveryThreshold! > subtotal) ...[
              // Fallback to free delivery threshold message if no upsell
              const SizedBox(height: 12),
              Builder(
                builder: (context) {
                  final freeDeliveryThreshold = cartProvider.cart!.freeDeliveryThreshold!;
                  final amountNeeded = freeDeliveryThreshold - subtotal;
                  
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_shipping,
                          size: 18,
                          color: Colors.green.shade700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Add products worth ${currencySymbol}${amountNeeded.toStringAsFixed(2)} to get free delivery',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
                ],
              ),
            ),
          ),
          // Bottom Bar - Always visible
          _buildBottomBar(
            context,
            addressProvider,
            storeProvider,
            orderProvider,
            cartProvider,
            currencySymbol,
            finalTotal,
          ),
        ],
      ),
      ),
    );
  }

  // Build bottom bar with address and payment
  Widget _buildBottomBar(
    BuildContext context,
    AddressProvider addressProvider,
    StoreProvider storeProvider,
    OrderProvider orderProvider,
    CartProvider cartProvider,
    String currencySymbol,
    double finalTotal,
  ) {
    // Get selected address or default address
    Address? selectedAddress;
    if (addressProvider.addresses.isNotEmpty) {
      selectedAddress = addressProvider.addresses.firstWhere(
        (a) => a.id == _selectedAddressId,
        orElse: () => addressProvider.addresses.firstWhere(
          (a) => a.isDefault,
          orElse: () => addressProvider.addresses.first,
        ),
      );
      // Update selected address if it's different
      if (_selectedAddressId != selectedAddress.id) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _selectedAddressId = selectedAddress!.id;
            });
          }
        });
      }
    }

    // Get payment method display
    String paymentMethodText = 'Cash';
    IconData paymentIcon = Icons.money;
    if (_paymentMethod == 'online') {
      paymentMethodText = 'Online';
      paymentIcon = Icons.credit_card;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        border: Border.all(
          color: Colors.grey.shade300,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
                      ),
                    ],
                  ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // First Row: Address
            InkWell(
              onTap: () => _showAddressBottomSheet(context, addressProvider, storeProvider),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    // Address icon in grey bordered box
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        border: Border.all(
                          color: Colors.grey[300]!,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        selectedAddress != null && selectedAddress.label.toLowerCase() == 'home'
                            ? Icons.home
                            : Icons.location_on,
                      color: Colors.grey[700],
                      size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                children: [
                          Text(
                            selectedAddress != null
                                ? 'Delivery to ${selectedAddress.label}'
                                : 'Delivery to home',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selectedAddress != null
                                ? selectedAddress.fullAddress
                                : 'No address selected',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: const Color(0xFF333333),
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Dotted Divider
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CustomPaint(
                painter: DottedLinePainter(color: Colors.grey.shade300),
                child: const SizedBox(height: 1, width: double.infinity),
              ),
            ),
            // Second Row: Payment Method and Pay Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  // Payment Method - Left side
                  Expanded(
                    child: InkWell(
                      onTap: () => _showPaymentMethodBottomSheet(context, storeProvider),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Row 1: Pay via. with arrow
                            Row(
                              children: [
                            Text(
                                  'Pay via.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_drop_down,
                                  color: Colors.black,
                                  size: 20,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            // Row 2: Cash in bold with increased font size
                            Text(
                              paymentMethodText,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 18,
                                color: const Color(0xFF333333),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Pay Button - Right side with all rounded corners
                  InkWell(
                    onTap: orderProvider.isLoading || 
                           _selectedAddressId == null ||
                           (_deliveryOption == 'scheduled' && (_selectedDate == null || _selectedTimeSlotId == null))
                        ? null
                        : () {
                            // Validate scheduled delivery if selected
                            if (_deliveryOption == 'scheduled') {
                              if (_selectedDate == null || _selectedTimeSlotId == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Please select a delivery date and time slot',
                                      style: GoogleFonts.plusJakartaSans(),
                                    ),
                                    backgroundColor: Colors.orange,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                );
                                return;
                              }
                            }
                            _placeOrder(
                              context,
                              orderProvider,
                              cartProvider,
                              storeProvider,
                            );
                          },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      decoration: BoxDecoration(
                        color: orderProvider.isLoading || 
                               _selectedAddressId == null ||
                               (_deliveryOption == 'scheduled' && (_selectedDate == null || _selectedTimeSlotId == null))
                            ? Colors.grey[400]
                            : const Color(0xFFFF6B35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: orderProvider.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _deliveryOption == 'scheduled' && _selectedDate != null && _selectedTimeSlotId != null
                                      ? 'Schedule Order'
                                      : 'Pay',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '$currencySymbol${finalTotal.toStringAsFixed(0)}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // Place order function
  Future<void> _placeOrder(
    BuildContext context,
    OrderProvider orderProvider,
    CartProvider cartProvider,
    StoreProvider storeProvider,
  ) async {
                      final tenantId = storeProvider.selectedTenant?.id;
                      final storeId = storeProvider.selectedStore?.id;
                      
    // Calculate scheduled delivery time if scheduled option is selected
    String? scheduledDeliveryTime;
    String? scheduledTimeSlotId;
    
    if (_deliveryOption == 'scheduled' && _selectedDate != null && _selectedTimeSlotId != null) {
      final selectedSlot = _availableTimeSlots.firstWhere(
        (slot) => slot['id'] == _selectedTimeSlotId,
        orElse: () => {},
      );
      
      if (selectedSlot.isNotEmpty) {
        // Parse start time (e.g., "18:00")
        final timeParts = selectedSlot['startTime'].toString().split(':');
        final scheduledDateTime = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
          int.parse(timeParts[0]),
          int.parse(timeParts[1]),
        );
        
        scheduledDeliveryTime = scheduledDateTime.toIso8601String();
        scheduledTimeSlotId = _selectedTimeSlotId;
      }
    }
    
    final result = await orderProvider.createOrder(
      deliveryAddressId: _selectedAddressId!,
      paymentMethod: _paymentMethod,
      paymentGateway: _paymentGateway,
      couponCode: _couponCode,
      specialInstructions: _deliveryInstructions,
      scheduledDeliveryTime: scheduledDeliveryTime,
      scheduledTimeSlotId: scheduledTimeSlotId,
      tenantId: tenantId,
      storeId: storeId,
    );

    if (mounted) {
      if (result['success'] == true) {
        // Handle payment if online
        if (_paymentMethod == 'online' && result['payment'] != null) {
          final payment = result['payment'];
          final order = result['order'];
          
          // Check if Razorpay is selected
          if (_paymentGateway == 'razorpay' && payment['razorpayKeyId'] != null) {
            // Initialize Razorpay with key from order response
            _razorpayService.initialize(payment['razorpayKeyId']);
            
            // Get customer email for prefill
            final authProvider = Provider.of<AuthProvider>(context, listen: false);
            final customerEmail = authProvider.user?.email;
            final customerPhone = authProvider.user?.phone;
            
            // Open Razorpay checkout
            _razorpayService.openCheckout(
              keyId: payment['razorpayKeyId'],
              orderId: payment['gatewayPaymentId'],
              amount: (payment['amount'] * 100).round(),
              name: storeProvider.selectedStore?.name ?? 'GroFuze',
              description: 'Order ${order['orderNumber']}',
              prefillEmail: customerEmail,
              prefillContact: customerPhone,
              onSuccess: (paymentResponse) async {
                // Verify payment with backend
                final verifyResult = await orderProvider.verifyPayment(
                  paymentIntentId: payment['intentId'],
                  razorpayPaymentId: paymentResponse['payment_id'],
                  razorpayOrderId: paymentResponse['order_id'],
                  razorpaySignature: paymentResponse['signature'],
                  tenantId: tenantId,
                  storeId: storeId,
                );
                
                if (mounted) {
                  if (verifyResult['success'] == true) {
                    await cartProvider.clearCart();
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      '/home',
                      (route) => false,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Payment successful! Order placed.',
                          style: GoogleFonts.plusJakartaSans(),
                        ),
                        backgroundColor: Colors.green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          verifyResult['error'] ?? 'Payment verification failed',
                          style: GoogleFonts.plusJakartaSans(),
                        ),
                        backgroundColor: Colors.red,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    );
                  }
                }
              },
              onError: (error) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Payment failed: $error',
                        style: GoogleFonts.plusJakartaSans(),
                      ),
                      backgroundColor: Colors.red,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  );
                }
              },
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Payment gateway not supported',
                  style: GoogleFonts.plusJakartaSans(),
                ),
                backgroundColor: Colors.orange,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );
          }
        } else {
          // Cash on delivery - no payment needed
          await cartProvider.clearCart();
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/home',
            (route) => false,
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Order placed successfully!',
                style: GoogleFonts.plusJakartaSans(),
              ),
              backgroundColor: Colors.green,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['error'] ?? 'Failed to place order',
              style: GoogleFonts.plusJakartaSans(),
            ),
            backgroundColor: Colors.red,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    }
  }

  // Show payment method bottom sheet
  void _showPaymentMethodBottomSheet(
    BuildContext context,
    StoreProvider storeProvider,
  ) {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    
    // Priority: Use storeSettings from cart API if available, otherwise use store provider settings
    final cartStoreSettings = cartProvider.storeSettings;
    final store = storeProvider.selectedStore;
    final storeSettings = store?.settings;
    
    // Use cart storeSettings if available, otherwise fallback to store provider settings
    final settings = cartStoreSettings ?? storeSettings;
    
    // Check which payment methods are enabled
    // Note: cashOnDeliveryEnabled defaults to true for backward compatibility
    // razorpayEnabled defaults to false - if the field is not present in store settings,
    // it means Razorpay is not enabled for this store
    final cashOnDeliveryEnabled = settings?['cashOnDeliveryEnabled'] ?? true;
    final razorpayEnabled = settings?['razorpayEnabled'] ?? false; // Defaults to false if not present
    
    // Build list of available payment methods
    final List<Map<String, dynamic>> availableMethods = [];
    
    if (cashOnDeliveryEnabled) {
      availableMethods.add({
        'value': 'cash',
        'title': 'Cash on Delivery',
        'icon': Icons.money,
      });
    }
    
    if (razorpayEnabled) {
      availableMethods.add({
        'value': 'online',
        'title': 'Online Payment',
        'icon': Icons.credit_card,
      });
    }
    
    // If no payment methods are available, show a message
    if (availableMethods.isEmpty) {
      showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (context) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No payment methods available',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      );
      return;
    }
    
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Payment Method',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 20),
            ...availableMethods.asMap().entries.map((entry) {
              final index = entry.key;
              final method = entry.value;
              return Column(
                children: [
            RadioListTile<String>(
              title: Row(
                children: [
                        Icon(method['icon'], color: const Color(0xFFFF6B35)),
                  const SizedBox(width: 12),
                  Text(
                          method['title'],
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
                    value: method['value'],
              groupValue: _paymentMethod,
              onChanged: (value) {
                setState(() {
                  _paymentMethod = value!;
                        if (value == 'online') {
                          _paymentGateway = 'razorpay'; // Set default gateway
                        } else {
                  _paymentGateway = null;
                        }
                });
                Navigator.pop(context);
              },
              activeColor: const Color(0xFFFF6B35),
            ),
                  if (index < availableMethods.length - 1)
            Divider(height: 1, color: Colors.grey.shade200),
                ],
              );
            }).toList(),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  // Show payment gateway bottom sheet
  void _showPaymentGatewayBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Payment Gateway',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 20),
              RadioListTile<String>(
              title: Row(
                children: [
                  const Icon(Icons.payment, color: Color(0xFFFF6B35)),
                  const SizedBox(width: 12),
                  Text(
                    'Razorpay',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
                value: 'razorpay',
                groupValue: _paymentGateway,
                onChanged: (value) {
                  setState(() {
                    _paymentGateway = value;
                  });
                Navigator.pop(context);
              },
              activeColor: const Color(0xFFFF6B35),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, TextStyle style) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: style.copyWith(
            fontSize: 15,
            color: Colors.grey[700],
          ),
        ),
        Text(
          value,
          style: style.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF333333),
          ),
        ),
      ],
    );
  }

  // Subtotal row with larger font size
  Widget _buildSubtotalRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF333333),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF333333),
          ),
        ),
      ],
    );
  }

  // Fee row with smaller font size
  Widget _buildFeeRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            color: Colors.grey[600],
          ),
        ),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.grey[700],
          ),
        ),
      ],
    );
  }

  // Show delivery instructions bottom sheet
  void _showDeliveryInstructionsBottomSheet(BuildContext context, String currencySymbol) {
    final instructions = [
      {
        'title': 'Leave with Security Guard',
        'value': 'Leave with Security Guard',
      },
      {
        'title': 'Leave at door',
        'subtitle': 'The order will be left your doorstep',
        'value': 'Leave at door',
      },
      {
        'title': 'Beware of Pets',
        'subtitle': 'Delivery partner will be informed about the presence of pets',
        'value': 'Beware of Pets',
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Delivery Instructions',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 20),
            ...instructions.map((instruction) {
              final isSelected = _deliveryInstructions == instruction['value'];
              return InkWell(
                onTap: () {
                  setState(() {
                    // If already selected, deselect it; otherwise, select it
                    if (isSelected) {
                      _deliveryInstructions = null;
                            } else {
                      _deliveryInstructions = instruction['value'] as String;
                    }
                  });
                  Navigator.pop(context);
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFFF6B35).withOpacity(0.1) : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? const Color(0xFFFF6B35) : Colors.grey.shade200,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              instruction['title'] as String,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF333333),
                              ),
                            ),
                            if (instruction['subtitle'] != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                instruction['subtitle'] as String,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (isSelected)
                        const Icon(
                          Icons.check_circle,
                          color: Color(0xFFFF6B35),
                        ),
                    ],
                  ),
                ),
              );
            }).toList(),
            // Clear button
            if (_deliveryInstructions != null) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () {
                  setState(() {
                    _deliveryInstructions = null;
                  });
                  Navigator.pop(context);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.shade300,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.clear,
                        color: Colors.grey[700],
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Clear Selection',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
          ],
        ),
                                ),
                              );
                            }

  // Show price breakdown bottom sheet
  void _showPriceBreakdownBottomSheet(
    BuildContext context,
    String currencySymbol,
    double subtotal,
    double discount,
    double deliveryFeeCustomerAmount,
    double deliveryFeeStoreAmount,
    double deliveryFeePlatformAmount,
    double totalFees,
    List<FeeItem>? fees,
    double tax,
    double? cgst,
    double? sgst,
    double? cgstRate,
    double? sgstRate,
    double? taxRate,
    bool isIndia,
    double finalTotal,
  ) {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    final freeDeliveryThreshold = cartProvider.cart?.freeDeliveryThreshold;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Price Breakdown',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 20),
            // Item Total
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Item Total',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    color: Colors.grey[700],
                  ),
                ),
                Text(
                  '${currencySymbol}${subtotal.toStringAsFixed(2)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF333333),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Discount
            if (discount > 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Discount',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      color: Colors.grey[700],
                    ),
                  ),
                  Text(
                    '-${currencySymbol}${discount.toStringAsFixed(2)}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
            if (discount > 0) const SizedBox(height: 12),
            // Delivery Fee
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Delivery Fee',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    color: Colors.grey[700],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (deliveryFeeCustomerAmount == 0) ...[
                      if ((deliveryFeeStoreAmount + deliveryFeePlatformAmount) > 0) ...[
                        Text(
                          '${currencySymbol}${(deliveryFeeStoreAmount + deliveryFeePlatformAmount).toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                    Text(
                      '${currencySymbol}${deliveryFeeCustomerAmount.toStringAsFixed(2)}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: deliveryFeeCustomerAmount == 0 ? Colors.green : const Color(0xFF333333),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Group fees by type and show each group separately
            if (fees != null && fees.isNotEmpty) ...[
              // Calculate totals by type
              Builder(
                builder: (context) {
                  final feeTypeTotal = fees.where((fee) => fee.type == 'fee' && fee.amount > 0).fold<double>(0, (sum, fee) => sum + fee.amount);
                  final taxTypeTotal = fees.where((fee) => fee.type == 'tax' && fee.amount > 0).fold<double>(0, (sum, fee) => sum + fee.amount);
                  
                  return Column(
                    children: [
                      // Show Fees group (non-tax fees)
                      if (feeTypeTotal > 0) ...[
                        InkWell(
                          onTap: () => _showFeeDetailsPopup(
                            context,
                            currencySymbol,
                            fees.where((fee) => fee.type == 'fee' && fee.amount > 0).toList(),
                            feeTypeTotal,
                            'Fee Details',
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Fees',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  color: Colors.grey[700],
                                  decoration: TextDecoration.underline,
                                  decorationStyle: TextDecorationStyle.dotted,
                                ),
                              ),
                              Row(
                                children: [
                                  Text(
                                    '${currencySymbol}${feeTypeTotal.toStringAsFixed(2)}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF333333),
                                      decoration: TextDecoration.underline,
                                      decorationStyle: TextDecorationStyle.dotted,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.info_outline,
                                    size: 16,
                                    color: Colors.grey[600],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Show Taxes group
                      if (taxTypeTotal > 0) ...[
                        InkWell(
                          onTap: () => _showTaxDetailsPopup(
                            context,
                            currencySymbol,
                            taxTypeTotal,
                            cgst,
                            sgst,
                            cgstRate,
                            sgstRate,
                            taxRate,
                            isIndia,
                            fees.where((fee) => fee.type == 'tax' && fee.amount > 0).toList(),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Taxes',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  color: Colors.grey[700],
                                  decoration: TextDecoration.underline,
                                  decorationStyle: TextDecorationStyle.dotted,
                                ),
                              ),
                              Row(
                                children: [
                                  Text(
                                    '${currencySymbol}${taxTypeTotal.toStringAsFixed(2)}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF333333),
                                      decoration: TextDecoration.underline,
                                      decorationStyle: TextDecorationStyle.dotted,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.info_outline,
                                    size: 16,
                                    color: Colors.grey[600],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
            ] else if (totalFees > 0) ...[
              // Fallback: Show total fees if no breakdown available
              InkWell(
                onTap: () => _showFeeDetailsPopup(
                  context,
                  currencySymbol,
                  null,
                  totalFees,
                  'Fee Details',
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Fees',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        color: Colors.grey[700],
                        decoration: TextDecoration.underline,
                        decorationStyle: TextDecorationStyle.dotted,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          '${currencySymbol}${totalFees.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF333333),
                            decoration: TextDecoration.underline,
                            decorationStyle: TextDecorationStyle.dotted,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Legacy taxes display - only show if not using fees array
            if (tax > 0 && (fees == null || fees.isEmpty || !fees.any((fee) => fee.type == 'tax'))) ...[
              InkWell(
                onTap: () => _showTaxDetailsPopup(
                  context,
                  currencySymbol,
                  tax,
                  cgst,
                  sgst,
                  cgstRate,
                  sgstRate,
                  taxRate,
                  isIndia,
                  fees,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Taxes',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        color: Colors.grey[700],
                        decoration: TextDecoration.underline,
                        decorationStyle: TextDecorationStyle.dotted,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          '${currencySymbol}${tax.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF333333),
                            decoration: TextDecoration.underline,
                            decorationStyle: TextDecorationStyle.dotted,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            // Free delivery message (if applicable)
            if (deliveryFeeCustomerAmount > 0 && 
                freeDeliveryThreshold != null &&
                freeDeliveryThreshold > subtotal) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_shipping,
                      size: 18,
                      color: Colors.green.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Add products worth ${currencySymbol}${(freeDeliveryThreshold - subtotal).toStringAsFixed(2)} to get free delivery',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            // Dotted divider
            CustomPaint(
              painter: DottedLinePainter(),
              child: const SizedBox(height: 1, width: double.infinity),
            ),
            const SizedBox(height: 20),
            // To Pay Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'To Pay',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF333333),
                          ),
                        ),
                        if (discount > 0) ...[
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.green.shade300,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                  color: Colors.green.shade700,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Saved ${currencySymbol}${discount.toStringAsFixed(2)}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.green.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'inc. all taxes and charges',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
                Text(
                  '${currencySymbol}${finalTotal.toStringAsFixed(2)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF6B35),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
                              ),
                            );
                          }

  // Show tax details popup
  void _showTaxDetailsPopup(
    BuildContext context,
    String currencySymbol,
    double tax,
    double? cgst,
    double? sgst,
    double? cgstRate,
    double? sgstRate,
    double? taxRate,
    bool isIndia,
    List<FeeItem>? fees,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Tax Details',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // If fees are passed and already filtered, use them directly
              // Otherwise, filter from the fees list
              if (fees != null && fees.isNotEmpty) ...[
                ...fees.map((fee) {
                  String label = fee.name;
                  if (fee.feeType == 'percentage' && fee.rate != null) {
                    label = '${fee.name} (${fee.rate!.toStringAsFixed(2)}%)';
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          label,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: Colors.grey[700],
                          ),
                        ),
                        Text(
                          '${currencySymbol}${fee.amount.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF333333),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ] else if (isIndia && cgst != null && sgst != null) ...[
                if (cgstRate != null && cgstRate! > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'CGST (${cgstRate!.toStringAsFixed(2)}%)',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: Colors.grey[700],
                          ),
                        ),
                        Text(
                          '${currencySymbol}${cgst!.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF333333),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (sgstRate != null && sgstRate! > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'SGST (${sgstRate!.toStringAsFixed(2)}%)',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: Colors.grey[700],
                          ),
                        ),
                        Text(
                          '${currencySymbol}${sgst!.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF333333),
                          ),
                        ),
                      ],
                    ),
                  ),
              ] else if (taxRate != null && taxRate! > 0) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tax (${taxRate!.toStringAsFixed(2)}%)',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          color: Colors.grey[700],
                        ),
                      ),
                      Text(
                        '${currencySymbol}${tax.toStringAsFixed(2)}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF333333),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFFFF6B35),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show fee details popup - shows fees of a specific type
  void _showFeeDetailsPopup(
    BuildContext context,
    String currencySymbol,
    List<FeeItem>? fees,
    double totalFees,
    String title,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fees != null && fees.isNotEmpty) ...[
                // Show all fees in this group
                ...fees.map((fee) {
                  String label = fee.name;
                  if (fee.feeType == 'percentage' && fee.rate != null) {
                    label = '${fee.name} (${fee.rate!.toStringAsFixed(2)}%)';
                  } else if (fee.feeType == 'fixed') {
                    label = fee.name;
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          label,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: Colors.grey[700],
                          ),
                        ),
                        Text(
                          '${currencySymbol}${fee.amount.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF333333),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Fees',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          color: Colors.grey[700],
                        ),
                      ),
                      Text(
                        '${currencySymbol}${totalFees.toStringAsFixed(2)}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF333333),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFFFF6B35),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show address selection bottom sheet
  void _showAddressBottomSheet(
    BuildContext context,
    AddressProvider addressProvider,
    StoreProvider storeProvider,
  ) {
    String? tempSelectedAddressId = _selectedAddressId;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Delivery Address',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 20),
              // Add New Address Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    final tenantId = storeProvider.selectedTenant?.id;
                    final storeId = storeProvider.selectedStore?.id;
                    
                    final result = await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AddAddressScreen(),
                      ),
                    );
                    if (result == true && mounted) {
                      // Reload addresses to get the new one
                      final addressProvider = Provider.of<AddressProvider>(context, listen: false);
                      await addressProvider.loadAddresses(tenantId: tenantId, storeId: storeId);
                      if (addressProvider.addresses.isNotEmpty) {
                        setState(() {
                          _selectedAddressId = addressProvider.addresses.first.id;
                        });
                      }
                      // Reopen bottom sheet with updated addresses
                      _showAddressBottomSheet(context, addressProvider, storeProvider);
                    }
                  },
                  icon: const Icon(Icons.add),
                  label: Text(
                    'Add New Address',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Address List
              if (addressProvider.addresses.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'No addresses saved',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: addressProvider.addresses.length,
                    itemBuilder: (context, index) {
                      final address = addressProvider.addresses[index];
                      final isSelected = tempSelectedAddressId == address.id;
                      
                      return InkWell(
                        onTap: () {
                          setModalState(() {
                            tempSelectedAddressId = address.id;
                          });
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFFFF6B35)
                                  : Colors.grey.shade200,
                              width: isSelected ? 2.5 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                                spreadRadius: 0,
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Icon container
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFFF6B35).withOpacity(0.1)
                                        : Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFFFF6B35).withOpacity(0.3)
                                          : Colors.grey.shade200,
                                      width: 1,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.location_on_rounded,
                                    color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[600],
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                // Address details
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              address.label,
                                              style: GoogleFonts.plusJakartaSans(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18,
                                                color: const Color(0xFF1A1A1A),
                                                letterSpacing: -0.5,
                                              ),
                                            ),
                                          ),
                                          if (address.isDefault)
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFF6B35),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'Default',
                                                style: GoogleFonts.plusJakartaSans(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                  letterSpacing: 0.5,
                                                ),
              ),
            ),
          ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        address.address,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 14,
                                          color: Colors.grey[700],
                                          height: 1.5,
                                          letterSpacing: 0.1,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.place_outlined,
                                            size: 14,
                                            color: Colors.grey[500],
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${address.city} - ${address.zipCode}',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 13,
                                              color: Colors.grey[600],
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Selected check icon
                                if (isSelected)
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFFF6B35),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                              ],
                            ),
        ),
      ),
    );
                    },
                  ),
                ),
              const SizedBox(height: 20),
              // Change Address Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: tempSelectedAddressId != null
                      ? () {
                          setState(() {
                            _selectedAddressId = tempSelectedAddressId;
                          });
                          Navigator.pop(context);
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Change Address',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
            ],
          ),
        ),
      ),
    );
  }
}

// Custom painter for dotted line
class DottedLinePainter extends CustomPainter {
  final Color color;
  
  DottedLinePainter({this.color = Colors.grey});
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const dashWidth = 5.0;
    const dashSpace = 3.0;
    double startX = 0;

    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX + dashWidth, 0),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}


