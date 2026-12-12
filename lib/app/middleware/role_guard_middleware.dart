import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Middleware that protects routes based on user role.
/// Add to GetPages with `middlewares: [RoleGuardMiddleware(['admin'])]`.
class RoleGuardMiddleware extends GetMiddleware {
  /// Roles allowed to access this route. Lowercase.
  final List<String> allowedRoles;
  RoleGuardMiddleware(this.allowedRoles);

  @override
  int? get priority => 1;

  @override
  RouteSettings? redirect(String? route) {
    final auth = Get.find<AuthController>();
    if (!auth.isAuthenticated) {
      return const RouteSettings(name: '/login');
    }
    // NOTE (security audit SEC-007): an unresolved role currently falls back to
    // the LEAST-privilege role. This is safe only because the database is the
    // real authorization boundary (verified: a student cannot read another
    // student's rows, and role/permission columns are trigger-guarded). Resolve
    // the role before routing to remove the fallback entirely.
    final role = auth.authRole.value?.value.trim().toLowerCase() ?? 'student';
    if (allowedRoles.contains(role) ||
        (allowedRoles.contains('admin') && role == 'super_admin')) {
      return null; // allow
    }
    // Wrong role — redirect to the user's actual home
    return RouteSettings(name: auth.homeRoute);
  }
}

/// Middleware that requires any authenticated user.
class AuthRequiredMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final auth = Get.find<AuthController>();
    if (!auth.isAuthenticated) {
      return const RouteSettings(name: '/login');
    }
    return null;
  }
}
