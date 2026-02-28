import 'google_auth_service.dart';
import 'google_auth_service_mobile.dart'
    if (dart.library.js_util) 'google_auth_service_web.dart' as impl;

GoogleAuthService createGoogleAuthService() => impl.createGoogleAuthService();
