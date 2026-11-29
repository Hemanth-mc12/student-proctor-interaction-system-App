// lib/features/admin/services/admin_service.dart

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/api/api_client.dart';

class AdminService {
  final ApiClient _api = ApiClient();

  Future<dynamic> getUsers() async {
    final res = await _api.dio.get('/auth/admin/users/');
    return Map<String, dynamic>.from(res.data);
  }

  Future<dynamic> uploadRosterCsv(PlatformFile file) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path!, filename: file.name),
    });
    final res = await _api.dio.post('/auth/admin/upload-csv/', data: formData);
    return Map<String, dynamic>.from(res.data);
  }

  Future<String> assignProctor({
    required int proctorId,
    required List<int> studentIds,
  }) async {
    final res = await _api.dio.post(
      '/auth/admin/assign-proctor/',
      data: {'proctor_id': proctorId, 'student_ids': studentIds},
    );
    return res.data['detail']?.toString() ?? 'Proctor assigned.';
  }

  Future<String> assignHod({
    required int facultyId,
    required String departmentCode,
  }) async {
    final res = await _api.dio.post(
      '/auth/admin/assign-hod/',
      data: {'faculty_id': facultyId, 'department_code': departmentCode},
    );
    return res.data['detail']?.toString() ?? 'HOD assigned.';
  }

  Future<String> controlUser({
    required int userId,
    required String action,
    String? newPassword,
  }) async {
    final Map<String, dynamic> payload = {'action': action};
    if (newPassword != null) {
      payload['new_password'] = newPassword;
    }

    final res = await _api.dio.post(
      '/auth/admin/users/$userId/control/',
      data: payload,
    );
    return res.data['detail']?.toString() ?? 'Updated.';
  }
}