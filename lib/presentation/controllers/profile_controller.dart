import 'package:get/get.dart';

import '../../data/models/student.dart';
import '../../data/services/auth_service_supabase.dart';

/// GetX controller for the Profile screen.
///
/// Fetches the current student's profile from Supabase and allows
/// updating editable fields (name, phone, photo, address, etc.).
class ProfileController extends GetxController {
  final Rx<Student?> currentUser = Rx<Student?>(null);
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxString errorMessage = ''.obs;

  // Editable form fields (mirrored from Student)
  final RxString editName = ''.obs;
  final RxString editPhone = ''.obs;
  final RxString editAddress = ''.obs;
  final RxString editEmergencyContact = ''.obs;
  final RxString editBloodGroup = ''.obs;
  final RxString editPhotoUrl = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchProfile();
  }

  /// Fetches the latest profile for the logged-in user.
  Future<void> fetchProfile() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      final client = AuthService.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        errorMessage.value = 'Not signed in.';
        return;
      }

      // Real student profile: students row + identity from profiles
      var data = await client
          .from('students')
          .select('*, profile:profiles(full_name, email, phone, department, semester)')
          .eq('id', userId)
          .maybeSingle();

      if (data == null) {
        errorMessage.value = 'Profile not found.';
        return;
      }

      // Inject the email since it lives in auth.users.
      data['email'] = client.auth.currentUser?.email ?? '';
      final student = Student.fromJson(data);
      currentUser.value = student;

      // Populate edit fields.
      editName.value = student.name;
      editPhone.value = student.phone ?? '';
      editAddress.value = student.address ?? '';
      editEmergencyContact.value = student.emergencyContact ?? '';
      editBloodGroup.value = student.bloodGroup ?? '';
      editPhotoUrl.value = student.photoUrl ?? '';
    } catch (e) {
      errorMessage.value = 'Failed to load profile: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Persists the edited fields back to Supabase.
  Future<bool> saveProfile() async {
    isSaving.value = true;
    errorMessage.value = '';

    try {
      final client = AuthService.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return false;

      await client.from('students').update({
        'name': editName.value.trim(),
        'phone': editPhone.value.trim(),
        'address': editAddress.value.trim(),
        'emergency_contact': editEmergencyContact.value.trim(),
        'blood_group': editBloodGroup.value.trim(),
        'photo_url': editPhotoUrl.value.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);

      // Refresh the local view.
      await fetchProfile();
      return true;
    } catch (e) {
      errorMessage.value = 'Save failed: $e';
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}