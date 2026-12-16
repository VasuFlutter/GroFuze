# Tenant & Store Selection Implementation

## Overview

A tenant and store selection screen has been added to the Flutter app. Users must select a tenant and store before logging in. This ensures all API calls include the required `tenantId` and `storeId` parameters.

## Changes Made

### 1. New Screen: `TenantStoreSelectionScreen`

**Location:** `lib/screens/tenant_store_selection_screen.dart`

**Features:**
- Displays a dropdown to select a tenant
- Displays a dropdown to select a store (populated based on selected tenant)
- Automatically loads and selects saved tenant/store if available
- Validates selection before allowing user to continue
- Navigates to login screen after successful selection

**UI Elements:**
- Welcome message with store icon
- Tenant dropdown (populated from API)
- Store dropdown (populated based on selected tenant)
- Continue button (disabled until both are selected)
- Loading states and error handling

### 2. Updated App Flow

**Splash Screen (`lib/screens/splash_screen.dart`):**
- Now checks for tenant/store selection first
- If not selected, navigates to `TenantStoreSelectionScreen`
- If selected, proceeds with authentication check

**Flow:**
```
Splash Screen
  ↓
Check Tenant/Store Selected?
  ├─ No → TenantStoreSelectionScreen
  │         ↓
  │       Select Tenant & Store
  │         ↓
  │       Login Screen
  │         ↓
  │       Home Screen
  │
  └─ Yes → Check Authentication?
            ├─ Authenticated → Home Screen
            └─ Not Authenticated → Login Screen
```

### 3. Updated Main App (`lib/main.dart`)

**Added:**
- `StoreProvider` to the provider list
- Route for tenant/store selection screen

### 4. Updated Home Screen (`lib/screens/home/home_screen.dart`)

**Changes:**
- Now uses `StoreProvider` to get current tenant/store IDs
- Passes `tenantId` and `storeId` to all provider methods:
  - `loadBanners(tenantId, storeId)`
  - `loadCategories(tenantId, storeId)`
  - `loadProducts(tenantId, storeId)`
  - `loadCart(tenantId, storeId)`

## How It Works

### 1. First Launch

1. App starts → Splash Screen
2. Splash Screen checks for saved tenant/store → None found
3. Navigates to TenantStoreSelectionScreen
4. User selects tenant → Stores are loaded for that tenant
5. User selects store → Selection is saved
6. User clicks Continue → Navigates to Login Screen

### 2. Subsequent Launches

1. App starts → Splash Screen
2. Splash Screen checks for saved tenant/store → Found
3. Validates saved tenant/store still exists
4. If valid → Proceeds to authentication check
5. If invalid → Navigates to TenantStoreSelectionScreen

### 3. API Calls

All API calls automatically include `tenantId` and `storeId` as query parameters:

```
GET /api/mobile/products?tenantId=xxx&storeId=yyy
GET /api/mobile/categories?tenantId=xxx&storeId=yyy
GET /api/mobile/banners?tenantId=xxx&storeId=yyy
```

## Storage

Tenant and store selections are persisted in SharedPreferences:
- Key: `tenant_id` → Stores selected tenant ID
- Key: `store_id` → Stores selected store ID

These are automatically loaded by `ApiService` for all API requests.

## Error Handling

The selection screen handles:
- No tenants available → Shows error message
- No stores for selected tenant → Shows warning message
- Network errors → Shows error snackbar
- Invalid saved selections → Resets and shows selection screen

## Testing

To test the implementation:

1. **First Launch:**
   - Clear app data or uninstall/reinstall
   - App should show tenant/store selection screen
   - Select tenant and store
   - Should navigate to login screen

2. **Subsequent Launches:**
   - App should remember selection
   - Should skip selection screen if valid
   - Should show selection screen if saved selection is invalid

3. **API Calls:**
   - All API calls should include `tenantId` and `storeId`
   - Check network logs to verify query parameters

## Future Enhancements

Possible improvements:
1. Add ability to change tenant/store from settings
2. Show tenant/store name in app header
3. Cache tenant/store data for offline access
4. Add search/filter for tenants and stores
5. Show store details (address, contact) in selection screen

## Troubleshooting

**Issue:** "Tenant ID and Store ID are required" error
- **Solution:** Make sure tenant/store selection screen is shown before any API calls
- Check that `StoreProvider` is initialized in `main.dart`
- Verify selections are saved in SharedPreferences

**Issue:** Selection screen shows "No tenants available"
- **Solution:** Check API endpoint `/api/mobile/tenants` is accessible
- Verify backend is running and returning tenants

**Issue:** Stores dropdown is empty after selecting tenant
- **Solution:** Check API endpoint `/api/mobile/stores?tenantId=xxx` is working
- Verify tenant has stores in database

