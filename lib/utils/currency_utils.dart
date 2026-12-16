class CurrencyUtils {
  /// Get currency symbol from store settings
  /// Returns the currency symbol based on the currency code in store settings
  /// Defaults to ₹ (rupee) if currency is not provided or is INR
  static String getCurrencySymbol(Map<String, dynamic>? settings) {
    if (settings == null) {
      return '₹';
    }
    
    final currency = settings['currency'] as String?;
    
    if (currency == null || currency.isEmpty || currency.toUpperCase() == 'INR') {
      return '₹';
    }
    
    // Map common currency codes to their symbols
    final currencyMap = {
      'USD': '\$',
      'EUR': '€',
      'GBP': '£',
      'JPY': '¥',
      'AUD': 'A\$',
      'CAD': 'C\$',
      'CHF': 'CHF',
      'CNY': '¥',
      'SGD': 'S\$',
      'AED': 'د.إ',
      'SAR': '﷼',
      'QAR': '﷼',
      'KWD': 'د.ك',
      'BHD': '.د.ب',
      'OMR': '﷼',
      'MYR': 'RM',
      'THB': '฿',
      'IDR': 'Rp',
      'PHP': '₱',
      'VND': '₫',
      'KRW': '₩',
      'INR': '₹',
    };
    
    return currencyMap[currency.toUpperCase()] ?? currency.toUpperCase();
  }
  
  /// Format price with currency symbol
  static String formatPrice(double price, Map<String, dynamic>? settings, {int decimals = 0}) {
    final symbol = getCurrencySymbol(settings);
    return '$symbol${price.toStringAsFixed(decimals)}';
  }
}

