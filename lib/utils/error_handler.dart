import 'package:flutter/foundation.dart';

/// Utility class for converting technical errors to user-friendly messages
class ErrorHandler {
  /// Convert any error to a user-friendly message
  /// Logs the actual error for debugging
  static String getUserFriendlyError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    
    // Log the actual error for debugging
    debugPrint('🔴 [ErrorHandler] Technical Error: $error');
    
    // Network errors
    if (errorString.contains('socketexception') || 
        errorString.contains('network') ||
        errorString.contains('connection') ||
        errorString.contains('timeout') ||
        errorString.contains('unreachable') ||
        errorString.contains('failed host lookup') ||
        errorString.contains('no internet') ||
        errorString.contains('no connection')) {
      return 'Unable to connect. Please check your internet connection and try again.';
    }
    
    // HTTP status code errors
    if (errorString.contains('401') || errorString.contains('unauthorized')) {
      return 'Your session has expired. Please sign in again.';
    }
    
    if (errorString.contains('403') || errorString.contains('forbidden')) {
      return 'You don\'t have permission to perform this action.';
    }
    
    if (errorString.contains('404') || errorString.contains('not found')) {
      return 'The requested resource was not found. Please try again.';
    }
    
    if (errorString.contains('500') || 
        errorString.contains('internal server') ||
        errorString.contains('server error')) {
      return 'Something went wrong on our end. Please try again in a moment.';
    }
    
    if (errorString.contains('502') || errorString.contains('bad gateway')) {
      return 'Service temporarily unavailable. Please try again in a moment.';
    }
    
    if (errorString.contains('503') || errorString.contains('service unavailable')) {
      return 'Service is temporarily unavailable. Please try again later.';
    }
    
    if (errorString.contains('504') || errorString.contains('gateway timeout')) {
      return 'Request took too long. Please check your connection and try again.';
    }
    
    // Google Sign-In specific errors
    if (errorString.contains('apiexception:10') || 
        errorString.contains('developer_error')) {
      return 'Google Sign-In is not properly configured. Please contact support.';
    }
    
    if (errorString.contains('sign_in_failed') || 
        errorString.contains('sign_in_cancelled')) {
      return 'Google Sign-In was cancelled or failed. Please try again.';
    }
    
    // Authentication errors
    if (errorString.contains('invalid email') || 
        errorString.contains('invalid password') ||
        errorString.contains('wrong password')) {
      return 'Invalid email or password. Please check and try again.';
    }
    
    if (errorString.contains('user not found') || 
        errorString.contains('email not found')) {
      return 'No account found with this email. Please sign up first.';
    }
    
    if (errorString.contains('email already exists') || 
        errorString.contains('already registered')) {
      return 'An account with this email already exists. Please sign in instead.';
    }
    
    // API/Request errors
    if (errorString.contains('request failed') ||
        errorString.contains('http error') ||
        errorString.contains('api error')) {
      return 'Unable to complete the request. Please try again.';
    }
    
    // JSON parsing errors
    if (errorString.contains('json') || 
        errorString.contains('parse') ||
        errorString.contains('format exception')) {
      return 'Invalid response from server. Please try again.';
    }
    
    // Generic fallback - hide technical details
    if (errorString.contains('exception') ||
        errorString.contains('error:') ||
        errorString.contains('failed:')) {
      return 'Something went wrong. Please try again.';
    }
    
    // If it's already a user-friendly message, return as-is
    // Otherwise return generic message
    return 'Something went wrong. Please try again.';
  }
  
  /// Check if error is a network error
  static bool isNetworkError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('socketexception') || 
           errorString.contains('network') ||
           errorString.contains('connection') ||
           errorString.contains('timeout') ||
           errorString.contains('unreachable') ||
           errorString.contains('failed host lookup') ||
           errorString.contains('no internet') ||
           errorString.contains('no connection');
  }
  
  /// Check if error is a server error (5xx)
  static bool isServerError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('500') ||
           errorString.contains('502') ||
           errorString.contains('503') ||
           errorString.contains('504') ||
           errorString.contains('internal server') ||
           errorString.contains('bad gateway') ||
           errorString.contains('service unavailable') ||
           errorString.contains('gateway timeout');
  }
}

