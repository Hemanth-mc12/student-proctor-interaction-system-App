// lib/core/models/models.dart
// All data models for SPIS Flutter app

// ── User & Auth ───────────────────────────────
class User {
  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String role;
  final String? phone;
  final String? profilePicUrl;
  final int? departmentId;
  final String? departmentName;
  final String? employeeId;

  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.phone,
    this.profilePicUrl,
    this.departmentId,
    this.departmentName,
    this.employeeId,
  });

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final parts = fullName.split(' ');

    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }

    return fullName.substring(
      0,
      fullName.length >= 2 ? 2 : 1,
    ).toUpperCase();
  }

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'],
        username: j['username'] ?? '',
        email: j['email'] ?? '',
        firstName: j['first_name'] ?? '',
        lastName: j['last_name'] ?? '',
        role: j['role'] ?? '',
        phone: j['phone'],
        profilePicUrl: j['profile_pic_url'],
        departmentId: j['department'],
        departmentName: j['department_name'],
        employeeId: j['employee_id'],
      );
}


// ── Student Profile ───────────────────────────
class StudentProfile {
  final int id;
  final int userId;
  final String fullName;
  final String email;
  final String rollNumber;
  final String usn;
  final int semester;
  final String section;
  final int batchYear;
  final String? dateOfBirth;
  final String? gender;
  final String? bloodGroup;
  final String? address;
  final String parentName;
  final String parentPhone;
  final double cgpa;

  const StudentProfile({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.email,
    required this.rollNumber,
    required this.usn,
    required this.semester,
    required this.section,
    required this.batchYear,
    this.dateOfBirth,
    this.gender,
    this.bloodGroup,
    this.address,
    required this.parentName,
    required this.parentPhone,
    required this.cgpa,
  });

  factory StudentProfile.fromJson(Map<String, dynamic> j) {
    return StudentProfile(
      id: j['id'] ?? 0,

      // FIX:
      // Backend does not currently return "user".
      // Therefore use 0 instead of null.
      userId: j['user'] ?? 0,

      fullName: j['full_name'] ?? '',
      email: j['email'] ?? '',
      rollNumber: j['roll_number'] ?? '',
      usn: j['usn'] ?? '',
      semester: j['semester'] ?? 1,
      section: j['section'] ?? '',
      batchYear: j['batch_year'] ?? 2022,
      dateOfBirth: j['date_of_birth'],
      gender: j['gender'],
      bloodGroup: j['blood_group'],
      address: j['address'],
      parentName: j['parent_name'] ?? '',
      parentPhone: j['parent_phone'] ?? '',
      cgpa: double.tryParse(
            j['cgpa']?.toString() ?? '',
          ) ??
          0.0,
    );
  }
}


// ── Attendance ────────────────────────────────
class AttendanceSummary {
  final int subjectId;
  final String subjectName;
  final String subjectCode;
  final int total;
  final int present;
  final int absent;
  final double percentage;

  const AttendanceSummary({
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.total,
    required this.present,
    required this.absent,
    required this.percentage,
  });

  factory AttendanceSummary.fromJson(Map<String, dynamic> j) =>
      AttendanceSummary(
        subjectId: j['subject_id'],
        subjectName: j['subject_name'] ?? '',
        subjectCode: j['subject_code'] ?? '',
        total: j['total'] ?? 0,
        present: j['present'] ?? 0,
        absent: j['absent'] ?? 0,
        percentage:
            double.tryParse(j['percentage'].toString()) ?? 0.0,
      );

  bool get isAtRisk => percentage < 75.0;
}


// ── Marks ─────────────────────────────────────
class SemesterResult {
  final int id;
  final int semester;
  final double sgpa;
  final double cgpa;
  final String result;
  final String academicYear;

  const SemesterResult({
    required this.id,
    required this.semester,
    required this.sgpa,
    required this.cgpa,
    required this.result,
    required this.academicYear,
  });

  factory SemesterResult.fromJson(Map<String, dynamic> j) =>
      SemesterResult(
        id: j['id'],
        semester: j['semester'],
        sgpa: double.tryParse(j['sgpa'].toString()) ?? 0.0,
        cgpa: double.tryParse(
              j['cgpa_at_time'].toString(),
            ) ??
            0.0,
        result: j['result'] ?? '',
        academicYear: j['academic_year'] ?? '',
      );
}


class SubjectMark {
  final int id;
  final String subjectName;
  final String subjectCode;
  final String examType;
  final int semester;
  final double marks;
  final double maxMarks;
  final String grade;
  final double percentage;

  const SubjectMark({
    required this.id,
    required this.subjectName,
    required this.subjectCode,
    required this.examType,
    required this.semester,
    required this.marks,
    required this.maxMarks,
    required this.grade,
    required this.percentage,
  });

  factory SubjectMark.fromJson(Map<String, dynamic> j) =>
      SubjectMark(
        id: j['id'],
        subjectName: j['subject_name'] ?? '',
        subjectCode: j['subject_code'] ?? '',
        examType: j['exam_type'] ?? '',
        semester: j['semester'] ?? 0,
        marks: double.tryParse(
              j['marks'].toString(),
            ) ??
            0.0,
        maxMarks: double.tryParse(
              j['max_marks'].toString(),
            ) ??
            100.0,
        grade: j['grade'] ?? '',
        percentage: double.tryParse(
              j['percentage'].toString(),
            ) ??
            0.0,
      );
}


// ── Chat ──────────────────────────────────────
class ChatGroup {
  final int id;
  final String name;
  final String displayName;
  final String groupType;
  final String? description;
  final int unreadCount;
  final ChatMessage? lastMessage;
  final List<User> members;

  const ChatGroup({
    required this.id,
    required this.name,
    required this.displayName,
    required this.groupType,
    this.description,
    required this.unreadCount,
    this.lastMessage,
    required this.members,
  });

  bool get isDirect => groupType == 'direct';

  bool get isGroup => groupType == 'group';

  factory ChatGroup.fromJson(Map<String, dynamic> j) =>
      ChatGroup(
        id: j['id'],
        name: j['name'] ?? '',
        displayName:
            j['display_name'] ?? j['name'] ?? '',
        groupType:
            j['group_type'] ?? 'direct',
        description: j['description'],
        unreadCount:
            j['unread_count'] ?? 0,
        lastMessage:
            j['last_message'] != null
                ? ChatMessage.fromJsonPreview(
                    j['last_message'],
                  )
                : null,
        members:
            (j['members_detail'] as List? ?? [])
                .map(
                  (m) => User.fromJson(m),
                )
                .toList(),
      );
}


class ChatMessage {
  final int id;
  final int groupId;
  final int senderId;
  final String senderName;
  final String senderRole;
  final String content;
  final String msgType;
  final String? fileUrl;
  final String? fileName;
  final String sentAt;
  final bool isDeleted;
  final Map<String, dynamic>? replyTo;

  const ChatMessage({
    required this.id,
    required this.groupId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.content,
    required this.msgType,
    this.fileUrl,
    this.fileName,
    required this.sentAt,
    required this.isDeleted,
    this.replyTo,
  });

  bool get isImage => msgType == 'image';

  bool get isFile => msgType == 'file';

  bool get isText => msgType == 'text';

  factory ChatMessage.fromJson(
    Map<String, dynamic> j,
  ) =>
      ChatMessage(
        id: j['id'],
        groupId: j['group'] ?? 0,
        senderId: j['sender'] ?? 0,
        senderName: j['sender_name'] ?? '',
        senderRole: j['sender_role'] ?? '',
        content: j['content'] ?? '',
        msgType: j['msg_type'] ?? 'text',
        fileUrl: j['file_url'],
        fileName: j['file_name'],
        sentAt: j['sent_at'] ?? '',
        isDeleted: j['is_deleted'] ?? false,
        replyTo: j['reply_preview'],
      );

  factory ChatMessage.fromJsonPreview(
    Map<String, dynamic> j,
  ) =>
      ChatMessage(
        id: j['id'] ?? 0,
        groupId: 0,
        senderId: 0,
        senderName: j['sender'] ?? '',
        senderRole: '',
        content: j['content'] ?? '',
        msgType: j['msg_type'] ?? 'text',
        sentAt: j['sent_at'] ?? '',
        isDeleted: false,
      );
}


// ── Notes ─────────────────────────────────────
class Note {
  final int id;
  final String title;
  final String description;
  final String category;
  final String subjectName;
  final String subjectCode;
  final int semester;
  final String uploadedByName;
  final String fileUrl;
  final String fileSizeDisplay;
  final int downloadCount;
  final String createdAt;

  const Note({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.subjectName,
    required this.subjectCode,
    required this.semester,
    required this.uploadedByName,
    required this.fileUrl,
    required this.fileSizeDisplay,
    required this.downloadCount,
    required this.createdAt,
  });

  factory Note.fromJson(
    Map<String, dynamic> j,
  ) =>
      Note(
        id: j['id'],
        title: j['title'] ?? '',
        description: j['description'] ?? '',
        category: j['category'] ?? '',
        subjectName: j['subject_name'] ?? '',
        subjectCode: j['subject_code'] ?? '',
        semester: j['semester'] ?? 0,
        uploadedByName:
            j['uploaded_by_name'] ?? '',
        fileUrl: j['file_url'] ?? '',
        fileSizeDisplay:
            j['file_size_display'] ?? '',
        downloadCount:
            j['download_count'] ?? 0,
        createdAt:
            j['created_at'] ?? '',
      );
}


// ── HOD ───────────────────────────────────────
class HODDashboard {
  final String department;
  final int totalStudents;
  final int totalProctors;
  final int totalProfessors;
  final double averageCgpa;
  final int lowAttendanceCount;
  final List<Map<String, dynamic>>
      lowAttendanceStudents;
  final List<Map<String, dynamic>> proctorStats;

  const HODDashboard({
    required this.department,
    required this.totalStudents,
    required this.totalProctors,
    required this.totalProfessors,
    required this.averageCgpa,
    required this.lowAttendanceCount,
    required this.lowAttendanceStudents,
    required this.proctorStats,
  });

  factory HODDashboard.fromJson(
    Map<String, dynamic> j,
  ) =>
      HODDashboard(
        department:
            j['department'] ?? '',
        totalStudents:
            j['total_students'] ?? 0,
        totalProctors:
            j['total_proctors'] ?? 0,
        totalProfessors:
            j['total_professors'] ?? 0,
        averageCgpa:
            double.tryParse(
                  j['average_cgpa'].toString(),
                ) ??
                0.0,
        lowAttendanceCount:
            j['low_attendance_count'] ?? 0,
        lowAttendanceStudents:
            List<Map<String, dynamic>>.from(
              j['low_attendance_students'] ?? [],
            ),
        proctorStats:
            List<Map<String, dynamic>>.from(
              j['proctor_stats'] ?? [],
            ),
      );
}