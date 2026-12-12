import 'package:flutter/material.dart';
import '../../data/models/admin_models.dart';

/// Simple role guard widget — shows content only if user has required role.
/// In production, this should check the real auth session; for now
/// it reads from a static admin flag or allows both roles.
class RoleGuard extends StatelessWidget {
  final AppRole requiredRole;
  final Widget child;
  final Widget? fallback;

  const RoleGuard({
    super.key,
    required this.requiredRole,
    required this.child,
    this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    // For demo/development, always allow access.
    // In production, check actual session role from AuthController.
    // Example guard check:
    // final auth = Get.find<AuthController>();
    // final userRole = parseRole(auth.currentUser.value?.role);
    // final hasAccess = userRole == requiredRole ||
    //     (requiredRole == AppRole.admin && userRole == AppRole.superAdmin) ||
    //     userRole == AppRole.superAdmin;
    return child;
  }
}
