# Mobile App API Updates for Multi-Tenancy

This document summarizes the changes made to the Flutter app to support the new multi-tenant API structure.

## Overview

The Flutter app has been updated to support tenant and store context in all API calls. The app now automatically includes `tenantId` and `storeId` as query parameters when making API requests.

## Changes Made

### 1. ApiService (`lib/services/api_service.dart`)

**Added:**
- `getTenantId()` and `saveTenantId()` methods to manage tenant ID in SharedPreferences
- `getStoreId()` and `saveStoreId()` methods to manage store ID in SharedPreferences
- `clearTenantStore()` method to clear tenant/store data
- `_buildUrl()` method that automatically appends `tenantId` and `storeId` as query parameters

**Updated:**
- All HTTP methods (`get`, `post`, `put`, `delete`) now accept optional `tenantId` and `storeId` parameters
- If not provided, the methods automatically use stored values from SharedPreferences
- Query parameters are properly encoded and appended to URLs

### 2. StoreProvider (`lib/providers/store_provider.dart`) - NEW

**Created a new provider to manage tenant and store selection:**

- `loadTenants()` - Fetches all available tenants
- `loadStores(tenantId)` - Fetches stores for a specific tenant
- `selectTenant(tenantId)` - Selects a tenant and loads its stores
- `selectStore(storeId)` - Selects a store and saves it
- `initialize()` - Initializes the provider with saved tenant/store from SharedPreferences

**Models:**
- `Tenant` - Represents a tenant with branding, limits, etc.
- `Store` - Represents a store with address, contact, settings, etc.

### 3. ProductProvider (`lib/providers/product_provider.dart`)

**Updated methods to accept tenant/store context:**
- `loadCategories({tenantId, storeId})`
- `loadProducts({categoryId, search, tenantId, storeId})`
- `loadProductDetail(productId, {tenantId, storeId})`
- `loadBanners({tenantId, storeId})`

### 4. CartProvider (`lib/providers/cart_provider.dart`)

**Updated methods to accept tenant/store context:**
- `loadCart({tenantId, storeId})`
- `addToCart(productId, variantName, quantity, {tenantId, storeId})`
- `updateCartItem(itemId, quantity, {tenantId, storeId})`
- `removeCartItem(itemId, {tenantId, storeId})`
- `clearCart({tenantId, storeId})`

### 5. OrderProvider (`lib/providers/order_provider.dart`)

**Updated methods to accept tenant/store context:**
- `loadOrders({status, tenantId, storeId})`
- `createOrder({..., tenantId, storeId})`
- `cancelOrder(orderId, {tenantId, storeId})`

### 6. AddressProvider (`lib/providers/address_provider.dart`)

**Updated methods to accept tenant/store context:**
- `loadAddresses({tenantId, storeId})`
- `addAddress({..., tenantId, storeId})`
- `updateAddress(id, {..., tenantId, storeId})`
- `deleteAddress(id, {tenantId, storeId})`

### 7. AppConfig (`lib/utils/app_config.dart`)

**Added endpoints:**
- `stores = '/mobile/stores'`
- `tenants = '/mobile/tenants'`

## Usage in Screens

To use the new multi-tenant functionality in your screens:

### 1. Initialize StoreProvider

```dart
// In your main app or home screen
final storeProvider = Provider.of<StoreProvider>(context, listen: false);
await storeProvider.initialize();
```

### 2. Use StoreProvider to get current tenant/store

```dart
final storeProvider = Provider.of<StoreProvider>(context);
final tenantId = storeProvider.selectedTenant?.id;
final storeId = storeProvider.selectedStore?.id;
```

### 3. Pass tenant/store to provider methods

```dart
final productProvider = Provider.of<ProductProvider>(context, listen: false);
final storeProvider = Provider.of<StoreProvider>(context);

await productProvider.loadProducts(
  tenantId: storeProvider.selectedTenant?.id,
  storeId: storeProvider.selectedStore?.id,
);
```

### 4. Automatic fallback

If you don't pass `tenantId` and `storeId`, the `ApiService` will automatically use the stored values from SharedPreferences. This means existing code will continue to work, but you should update it to use the StoreProvider for better control.

## Example: Updated Home Screen

```dart
@override
void initState() {
  super.initState();
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    // Initialize store provider
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    await storeProvider.initialize();
    
    // Get tenant/store IDs
    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id;
    
    // Load data with tenant/store context
    final productProvider = Provider.of<ProductProvider>(context, listen: false);
    productProvider.loadBanners(tenantId: tenantId, storeId: storeId);
    productProvider.loadCategories(tenantId: tenantId, storeId: storeId);
    productProvider.loadProducts(tenantId: tenantId, storeId: storeId);
    
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    cartProvider.loadCart(tenantId: tenantId, storeId: storeId);
  });
}
```

## Store Selection UI

You may want to add a store selection UI (dropdown or screen) that allows users to switch between stores:

```dart
// Show store selector
final storeProvider = Provider.of<StoreProvider>(context);

DropdownButton<Store>(
  value: storeProvider.selectedStore,
  items: storeProvider.stores.map((store) {
    return DropdownMenuItem<Store>(
      value: store,
      child: Text(store.name),
    );
  }).toList(),
  onChanged: (Store? newStore) {
    if (newStore != null) {
      storeProvider.selectStore(newStore.id);
      // Reload data with new store
      // ...
    }
  },
);
```

## Migration Notes

1. **Backward Compatibility**: The API service automatically uses stored tenant/store IDs if not provided, so existing code will continue to work.

2. **Required Parameters**: Some API endpoints (like `/mobile/products`, `/mobile/categories`) now require `tenantId` and `storeId`. Make sure these are set before making requests.

3. **Default Values**: On first launch, the app should:
   - Load tenants
   - Select the first tenant (or a default one)
   - Load stores for that tenant
   - Select the first store (or a default one)

4. **Persistence**: Tenant and store selections are persisted in SharedPreferences, so they survive app restarts.

## Testing

To test the changes:

1. Ensure the backend API is running and accessible
2. The app should automatically load tenants and stores on initialization
3. All API calls should include `tenantId` and `storeId` query parameters
4. Switching stores should reload all data with the new store context

## Next Steps

1. Update your screens to use `StoreProvider` and pass tenant/store IDs
2. Add a store selection UI if needed
3. Handle cases where no tenant/store is selected
4. Add error handling for API failures related to missing tenant/store

