// lib/features/professor/services/professor_service.dart

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart';

typedef JsonMap = Map<String, dynamic>;

class ProfessorService {
  final ApiClient _api = ApiClient();

  // ============================================================
  // SUBJECTS
  // ============================================================

  Future<List<dynamic>> getMySubjects() async {
    try {
      final response = await _api.dio.get('/attendance/subjects/');
      return _extractList(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load subjects.'));
    } catch (e) {
      throw Exception('Failed to load subjects: $e');
    }
  }

  // ============================================================
  // STUDENTS OF SUBJECT
  // ============================================================

  Future<List<dynamic>> getSubjectStudents(int subjectId) async {
    try {
      final response = await _api.dio.get('/attendance/subjects/$subjectId/students/');
      return _extractList(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load students.'));
    } catch (e) {
      throw Exception('Failed to load students: $e');
    }
  }

  // ============================================================
  // ATTENDANCE - CREATE SESSION
  // ============================================================

  Future<JsonMap> createAttendanceSession({
    required int subjectId,
    required String date,
    required int hour,
    String topic = '',
  }) async {
    try {
      final response = await _api.dio.post(
        '/attendance/subjects/$subjectId/sessions/',
        data: {
          'date': date,
          'hour': hour,
          'topic': topic,
        },
      );
      return _extractMap(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to create attendance session.'));
    } catch (e) {
      throw Exception('Failed to create attendance session: $e');
    }
  }

  // ============================================================
  // ATTENDANCE - GET SESSIONS
  // ============================================================

  Future<List<dynamic>> getAttendanceSessions(int subjectId) async {
    try {
      final response = await _api.dio.get('/attendance/subjects/$subjectId/sessions/');
      return _extractList(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load attendance sessions.'));
    } catch (e) {
      throw Exception('Failed to load attendance sessions: $e');
    }
  }

  // ============================================================
  // ATTENDANCE - SAVE BULK
  // ============================================================

  Future<JsonMap> saveBulkAttendance({
    required int sessionId,
    required List<JsonMap> records,
  }) async {
    try {
      final response = await _api.dio.post(
        '/attendance/bulk/',
        data: {
          'session_id': sessionId,
          'records': records,
        },
      );
      return _extractMap(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to save attendance.'));
    } catch (e) {
      throw Exception('Failed to save attendance: $e');
    }
  }

  // ============================================================
  // ATTENDANCE - SUMMARY
  // ============================================================

  Future<List<dynamic>> getStudentAttendanceSummary({
    int? studentId,
    int? semester,
  }) async {
    try {
      final String endpoint = studentId != null
          ? '/attendance/$studentId/summary/'
          : '/attendance/summary/';

      final JsonMap queryParameters = {};
      if (semester != null) {
        queryParameters['semester'] = semester;
      }

      final response = await _api.dio.get(
        endpoint,
        queryParameters: queryParameters,
      );
      return _extractList(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load attendance summary.'));
    } catch (e) {
      throw Exception('Failed to load attendance summary: $e');
    }
  }

  // ============================================================
  // ATTENDANCE - DETAILS
  // ============================================================

  Future<List<dynamic>> getAttendanceDetails({
    required int studentId,
    required int subjectId,
  }) async {
    try {
      final response = await _api.dio.get('/attendance/$studentId/subject/$subjectId/');
      return _extractList(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load attendance details.'));
    } catch (e) {
      throw Exception('Failed to load attendance details: $e');
    }
  }

  // ============================================================
  // MARKS - GET PROFESSOR MARKS
  // ============================================================

  Future<JsonMap> getProfessorMarks(int subjectId) async {
    try {
      final response = await _api.dio.get('/marks/professor/$subjectId/');
      return _extractMap(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load marks.'));
    } catch (e) {
      throw Exception('Failed to load marks: $e');
    }
  }

  // ============================================================
  // MARKS - SAVE PROFESSOR MARKS (VTU 25/25 & 15/10/25)
  // ============================================================

  Future<JsonMap> saveProfessorMarks({
    required int subjectId,
    required bool hasLab,
    required List<JsonMap> entries,
  }) async {
    try {
      final response = await _api.dio.post(
        '/marks/professor/$subjectId/',
        data: {
          'has_lab': hasLab,
          'entries': entries,
        },
      );
      return _extractMap(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to save marks.'));
    } catch (e) {
      throw Exception('Failed to save marks: $e');
    }
  }

  // ============================================================
  // MARKS - EXPORT PROFESSOR MARKS AS CSV
  // ============================================================

  Future<String> exportProfessorMarksCsv(int subjectId) async {
    try {
      final response = await _api.dio.get<String>(
        '/marks/professor/$subjectId/export-csv/',
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to export marks CSV.'));
    } catch (e) {
      throw Exception('Failed to export marks CSV: $e');
    }
  }

  // ============================================================
  // MARKS - GET STUDENT MARKS
  // ============================================================

  Future<List<dynamic>> getStudentMarks({
    required int studentId,
    int? semester,
  }) async {
    try {
      final JsonMap queryParameters = {};
      if (semester != null) {
        queryParameters['semester'] = semester;
      }

      final response = await _api.dio.get(
        '/marks/$studentId/',
        queryParameters: queryParameters,
      );
      return _extractList(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load student marks.'));
    } catch (e) {
      throw Exception('Failed to load student marks: $e');
    }
  }

  // ============================================================
  // LEGACY BULK MARK METHODS
  // ============================================================

  Future<JsonMap> saveIA1Marks({
    required int subjectId,
    required int semester,
    required List<JsonMap> entries,
  }) async {
    return _saveBulkMarks(
      subjectId: subjectId,
      semester: semester,
      examType: 'ia1',
      maxMarks: 25,
      entries: entries,
    );
  }

  Future<JsonMap> saveIA2Marks({
    required int subjectId,
    required int semester,
    required List<JsonMap> entries,
  }) async {
    return _saveBulkMarks(
      subjectId: subjectId,
      semester: semester,
      examType: 'ia2',
      maxMarks: 25,
      entries: entries,
    );
  }

  Future<JsonMap> saveExternalMarks({
    required int subjectId,
    required int semester,
    required List<JsonMap> entries,
  }) async {
    return _saveBulkMarks(
      subjectId: subjectId,
      semester: semester,
      examType: 'semester',
      maxMarks: 100,
      entries: entries,
    );
  }

  Future<JsonMap> _saveBulkMarks({
    required int subjectId,
    required int semester,
    required String examType,
    required int maxMarks,
    required List<JsonMap> entries,
  }) async {
    try {
      final response = await _api.dio.post(
        '/marks/bulk/',
        data: {
          'subject_id': subjectId,
          'semester': semester,
          'exam_type': examType,
          'max_marks': maxMarks,
          'entries': entries,
        },
      );
      return _extractMap(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to save marks.'));
    } catch (e) {
      throw Exception('Failed to save marks: $e');
    }
  }

  // ============================================================
  // NOTES - GET / UPLOAD / DELETE (WEB + MOBILE SAFE)
  // ============================================================

  Future<List<dynamic>> getProfessorNotes() async {
    try {
      final response = await _api.dio.get('/notes/my-uploads/');
      return _extractList(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to load your uploaded notes.'));
    } catch (e) {
      throw Exception('Failed to load your uploaded notes: $e');
    }
  }

  Future<JsonMap> uploadNote({
    required int subjectId,
    required String category,
    required String title,
    String description = '',
    required PlatformFile file,
    Uint8List? fileBytes,
  }) async {
    try {
      final MultipartFile multipartFile;

      if (kIsWeb || fileBytes != null) {
        final bytes = fileBytes ?? await file.xFile.readAsBytes();
        if (bytes.isEmpty) {
          throw Exception('Unable to read selected file.');
        }
        multipartFile = MultipartFile.fromBytes(
          bytes,
          filename: file.name,
        );
      } else {
        if (file.path == null || file.path!.isEmpty) {
          throw Exception('Unable to read selected file.');
        }
        multipartFile = await MultipartFile.fromFile(
          file.path!,
          filename: file.name,
        );
      }

      final FormData formData = FormData.fromMap({
        'subject': subjectId,
        'title': title,
        'description': description,
        'category': category,
        'file': multipartFile,
      });

      final response = await _api.dio.post(
        '/notes/',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      return _extractMap(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to upload note.'));
    } catch (e) {
      throw Exception('Failed to upload note: $e');
    }
  }

  Future<void> deleteNote(int noteId) async {
    try {
      await _api.dio.delete('/notes/$noteId/');
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to delete note.'));
    } catch (e) {
      throw Exception('Failed to delete note: $e');
    }
  }

  // ============================================================
  // GEO-FENCED ATTENDANCE - OPEN / CLOSE SESSION
  // ============================================================

  Future<JsonMap> toggleGeoAttendanceSession({
    required int subjectId,
    required String action,
    required String date,
    required int hour,
    double? latitude,
    double? longitude,
    int radiusMeters = 50,
    int durationMinutes = 10,
  }) async {
    try {
      final response = await _api.dio.post(
        '/attendance/subjects/$subjectId/geo-session/',
        data: {
          'action': action,
          'date': date,
          'hour': hour,
          'latitude': ?latitude,
          'longitude': ?longitude,
          'radius_meters': radiusMeters,
          'duration_minutes': durationMinutes,
        },
      );
      return _extractMap(response.data);
    } on DioException catch (e) {
      throw Exception(_getErrorMessage(e, 'Failed to update geo-attendance session.'));
    } catch (e) {
      throw Exception('Failed to update geo-attendance session: $e');
    }
  }

  Future<List<dynamic>> getSessionAttendanceRecords({
    required int subjectId,
    required String date,
    required int hour,
  }) async {
    try {
      final response = await _api.dio.get(
        '/attendance/subjects/$subjectId/session-records/',
        queryParameters: {'date': date, 'hour': hour},
      );
      if (response.data is List) return response.data;
      if (response.data is Map && response.data['records'] is List) {
        return response.data['records'];
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // ============================================================
  // EXTRACTORS & ERROR HANDLING
  // ============================================================

  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;
    if (data is Map && data['results'] is List) {
      return List<dynamic>.from(data['results']);
    }
    if (data is Map && data['students'] is List) {
      return List<dynamic>.from(data['students']);
    }
    return [];
  }

  JsonMap _extractMap(dynamic data) {
    if (data is Map) return JsonMap.from(data);
    return {};
  }

  String _getErrorMessage(DioException error, String defaultMessage) {
    final data = error.response?.data;

    if (data is Map) {
      final detail = data['detail'];
      if (detail != null) return detail.toString();

      final message = data['message'];
      if (message != null) return message.toString();

      final errors = data.entries
          .map((entry) => '${entry.key}: ${entry.value}')
          .join('\n');
      if (errors.isNotEmpty) return errors;
    }

    switch (error.response?.statusCode) {
      case 400:
        return 'Invalid request. Please check the entered information.';
      case 401:
        return 'Authentication failed. Please login again.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'Requested resource was not found.';
      case 500:
        return 'Django server error.';
      default:
        break;
    }

    if (error.type == DioExceptionType.connectionError) {
      return 'Cannot connect to Django server.';
    }
    if (error.type == DioExceptionType.connectionTimeout) {
      return 'Connection to Django server timed out.';
    }
    if (error.type == DioExceptionType.receiveTimeout) {
      return 'Server response timed out.';
    }

    return defaultMessage;
  }
}