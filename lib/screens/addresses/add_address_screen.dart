import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../providers/address_provider.dart';
import '../../providers/store_provider.dart';
import '../../services/mapbox_geocoding_service.dart';
import '../../services/location_service.dart';

class AddAddressScreen extends StatefulWidget {
  const AddAddressScreen({super.key});

  @override
  State<AddAddressScreen> createState() => _AddAddressScreenState();
}

class _AddAddressScreenState extends State<AddAddressScreen> {
  final _formKey = GlobalKey<FormState>();
  final _apartmentController = TextEditingController();
  final _addressController = TextEditingController();
  final _zipCodeController = TextEditingController();
  final _scrollController = ScrollController();
  final _draggableController = DraggableScrollableController();
  
  GoogleMapController? _mapController;
  double? _selectedLatitude;
  double? _selectedLongitude;
  String? _selectedAddress;
  String? _selectedCity;
  String? _selectedZipCode;
  String _selectedLabel = 'Home'; // Home, Office, Other
  bool _isDefault = false;
  bool _isLoading = false;
  bool _isMapMoving = false;
  bool _isLoadingAddress = false;
  Timer? _debounceTimer;
  final LocationService _locationService = LocationService();
  
  // For draggable sheet
  double _sheetHeight = 0.4; // Initial height (40% of screen)
  double _minSheetHeight = 0.3; // Minimum height (30%)
  double _maxSheetHeight = 0.85; // Maximum height (85%)
  
  CameraPosition _initialCameraPosition = const CameraPosition(
    target: LatLng(17.398436, 78.541208), // Default: Hyderabad
    zoom: 14.0,
  );

  @override
  void initState() {
    super.initState();
    _draggableController.addListener(_onSheetChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _getCurrentLocation();
    });
  }

  @override
  void dispose() {
    _draggableController.removeListener(_onSheetChanged);
    _draggableController.dispose();
    _apartmentController.dispose();
    _addressController.dispose();
    _zipCodeController.dispose();
    _scrollController.dispose();
    _debounceTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  void _onSheetChanged() {
    if (_draggableController.isAttached) {
      final height = _draggableController.size;
      if ((height - _sheetHeight).abs() > 0.01) {
        setState(() {
          _sheetHeight = height;
        });
      }
    }
  }

  void _onCameraMoveStarted() {
    // Map movement started - clear any loading state
    setState(() {
      _isMapMoving = true;
      _isLoadingAddress = false;
    });
  }

  void _onCameraMove(CameraPosition position) {
    // Update selected location immediately as map moves
    // This ensures the pin always represents the map center
    setState(() {
      _selectedLatitude = position.target.latitude;
      _selectedLongitude = position.target.longitude;
      _isMapMoving = true;
    });
    
    // Cancel any pending geocoding
    _debounceTimer?.cancel();
  }

  void _onCameraIdle() {
    setState(() {
      _isMapMoving = false;
    });
    
    // Debounce reverse geocoding - wait 500ms after map stops moving
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (_selectedLatitude != null && _selectedLongitude != null && mounted) {
        _fetchAddressForLocation(_selectedLatitude!, _selectedLongitude!);
      }
    });
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final position = await _locationService.getCurrentLocation();
      
      if (_mapController != null) {
        await _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(position.latitude, position.longitude),
            16.0,
          ),
        );
      }

      setState(() {
        _selectedLatitude = position.latitude;
        _selectedLongitude = position.longitude;
        _isLoading = false;
      });

      // Fetch address for current location
      _fetchAddressForLocation(position.latitude, position.longitude);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error getting location: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _fetchAddressForLocation(double latitude, double longitude) async {
    setState(() {
      _isLoadingAddress = true;
    });

    try {
      final place = await MapboxGeocodingService.reverseGeocode(latitude, longitude);
      if (place != null && mounted) {
        setState(() {
          _selectedAddress = place.fullAddress;
          _selectedCity = place.city;
          _selectedZipCode = place.zipCode;
          
          // Auto-fill address and zip code fields
          _addressController.text = place.fullAddress;
          if (place.zipCode != null && place.zipCode!.isNotEmpty) {
            _zipCodeController.text = place.zipCode!;
          }
          _isLoadingAddress = false;
        });
      } else if (mounted) {
        setState(() {
          _isLoadingAddress = false;
        });
      }
    } catch (e) {
      debugPrint('Error reverse geocoding: $e');
      if (mounted) {
        setState(() {
          _isLoadingAddress = false;
        });
      }
    }
  }

  bool _requiresLocation() {
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final store = storeProvider.selectedStore;
    if (store?.settings != null) {
      final deliveryRadius = store!.settings?['deliveryRadius'];
      return deliveryRadius != null && deliveryRadius > 0;
    }
    return false;
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate that latitude and longitude are set only if delivery is enabled
    final requiresLocation = _requiresLocation();
    if (requiresLocation && (_selectedLatitude == null || _selectedLongitude == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please select a location on the map for delivery',
            style: GoogleFonts.plusJakartaSans(),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Build final address: prepend apartment/building if provided
    String finalAddress = _addressController.text.trim();
    if (_apartmentController.text.trim().isNotEmpty) {
      finalAddress = '${_apartmentController.text.trim()}, $finalAddress';
    }

    final addressProvider = Provider.of<AddressProvider>(context, listen: false);
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id;
    
    final success = await addressProvider.addAddress(
      label: _selectedLabel,
      address: finalAddress,
      city: _selectedCity ?? '',
      zipCode: _zipCodeController.text.trim(),
      isDefault: _isDefault,
      latitude: _selectedLatitude,
      longitude: _selectedLongitude,
      tenantId: tenantId,
      storeId: storeId,
    );

    if (mounted) {
      if (success) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Address added successfully',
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
              addressProvider.error ?? 'Failed to add address',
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

  @override
  Widget build(BuildContext context) {
    final addressProvider = Provider.of<AddressProvider>(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final hasKeyboard = keyboardHeight > 0;

    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true, // Handle keyboard properly
      appBar: AppBar(
        title: Text(
          'Add Address',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: _getCurrentLocation,
            tooltip: 'Get current location',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Map Section (Full Screen)
          GoogleMap(
            initialCameraPosition: _initialCameraPosition,
            onMapCreated: _onMapCreated,
            onCameraMoveStarted: _onCameraMoveStarted,
            onCameraMove: _onCameraMove,
            onCameraIdle: _onCameraIdle,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            markers: const {},
            padding: EdgeInsets.only(
              bottom: screenHeight * _sheetHeight + keyboardHeight,
            ),
          ),
          
          // Centered Pin Marker (adjusted for bottom sheet)
          // This pin always points to the map's center point
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: screenHeight * _sheetHeight + keyboardHeight,
            child: IgnorePointer(
              // Ignore pointer events so map can be dragged through the pin
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pin icon with animation when map is moving
                    AnimatedScale(
                      scale: _isMapMoving ? 1.1 : 1.0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.location_on,
                        size: 48,
                        color: const Color(0xFFFF6B35),
                        shadows: [
                          Shadow(
                            blurRadius: 4,
                            color: Colors.black.withOpacity(0.3),
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    // Center dot
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          
          // Draggable Bottom Sheet
          DraggableScrollableSheet(
            controller: _draggableController,
            initialChildSize: _sheetHeight,
            minChildSize: _minSheetHeight,
            maxChildSize: _maxSheetHeight,
            builder: (context, scrollController) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Loading indicator at top of bottom sheet
                    if (_isLoadingAddress && !_isMapMoving)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4),
                        child: Center(
                          child: _LoadingProgressIndicator(),
                        ),
                      ),
                    
                    // Drag Handle (hide when keyboard is open)
                    if (!hasKeyboard)
                      Container(
                        margin: EdgeInsets.only(
                          top: _isLoadingAddress && !_isMapMoving ? 4 : 12,
                          bottom: 8,
                        ),
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    
                    // Form Content
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scrollController,
                        padding: EdgeInsets.only(
                          left: 20,
                          right: 20,
                          top: hasKeyboard ? 20 : 0,
                          bottom: hasKeyboard ? keyboardHeight : 0,
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Label Selector (Home/Office/Other)
                              Text(
                                'Label',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF333333),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildLabelChip('Home', Icons.home),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildLabelChip('Office', Icons.business),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildLabelChip('Other', Icons.location_on),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              
                              // Apartment/Building Field
                              TextFormField(
                                controller: _apartmentController,
                                decoration: InputDecoration(
                                  labelText: 'Apartment / Building (Optional)',
                                  hintText: 'e.g., 106, ABC Apartments',
                                  labelStyle: GoogleFonts.plusJakartaSans(),
                                  hintStyle: GoogleFonts.plusJakartaSans(),
                                  prefixIcon: const Icon(Icons.apartment),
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
                                  filled: true,
                                  fillColor: Colors.grey.shade50,
                                ),
                                style: GoogleFonts.plusJakartaSans(),
                              ),
                              const SizedBox(height: 20),
                              
                              // Address Field (Auto-filled, but editable)
                              TextFormField(
                                controller: _addressController,
                                decoration: InputDecoration(
                                  labelText: 'Address *',
                                  labelStyle: GoogleFonts.plusJakartaSans(),
                                  prefixIcon: const Icon(Icons.location_on_outlined),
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
                                  filled: true,
                                  fillColor: Colors.grey.shade50,
                                ),
                                style: GoogleFonts.plusJakartaSans(),
                                maxLines: 2,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please select a location on the map';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              
                              // Postal Code/Zip Code Field (Auto-filled, but editable)
                              TextFormField(
                                controller: _zipCodeController,
                                decoration: InputDecoration(
                                  labelText: 'Postal Code / Zip Code *',
                                  labelStyle: GoogleFonts.plusJakartaSans(),
                                  prefixIcon: const Icon(Icons.pin_outlined),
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
                                  filled: true,
                                  fillColor: Colors.grey.shade50,
                                ),
                                style: GoogleFonts.plusJakartaSans(),
                                keyboardType: TextInputType.number,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter postal code';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              
                              // Default Address Checkbox
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: _isDefault,
                                      onChanged: (value) {
                                        setState(() {
                                          _isDefault = value ?? false;
                                        });
                                      },
                                      activeColor: const Color(0xFFFF6B35),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        'Set as default address',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 15,
                                          color: const Color(0xFF333333),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              
                              // Submit Button
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: addressProvider.isLoading ? null : _handleSubmit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF6B35),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 2,
                                  ),
                                  child: addressProvider.isLoading
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        )
                                      : Text(
                                          'Save Address',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),
                              // Extra padding at bottom
                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLabelChip(String label, IconData icon) {
    final isSelected = _selectedLabel == label;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedLabel = label;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFF6B35) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFFFF6B35) : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : Colors.grey.shade600,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Animated loading indicator - 50px wide orange indicator moving left to right and back
class _LoadingProgressIndicator extends StatefulWidget {
  @override
  State<_LoadingProgressIndicator> createState() => _LoadingProgressIndicatorState();
}

class _LoadingProgressIndicatorState extends State<_LoadingProgressIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat(reverse: true); // Reverse makes it go back and forth
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final containerWidth = screenWidth * 0.6; // 60% of screen width for the track
    final indicatorWidth = 50.0;
    final maxOffset = containerWidth - indicatorWidth; // Maximum position for the indicator

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Calculate position: 0.0 to 1.0 maps to left (0) to right (maxOffset)
        final position = _controller.value * maxOffset;

        return Container(
          width: containerWidth,
          height: 3,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: Colors.grey.shade200,
          ),
          child: Stack(
            children: [
              // Animated orange indicator (50px wide) moving left to right and back
              Positioned(
                left: position,
                child: Container(
                  width: indicatorWidth,
                  height: 3,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
