// lib/features/proctor/screens/proctor_home.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';

import '../../chat/screens/chat_list_screen.dart' as chat;
import '../../notes/screens/notes_screen.dart';
import '../../chatbot/screens/chatbot_screen.dart';

class ProctorHome extends StatefulWidget {
  const ProctorHome({super.key});

  @override
  State<ProctorHome> createState() => _ProctorHomeState();
}

class _ProctorHomeState extends State<ProctorHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _ProctorDashTab(),
      const _MyStudentsTab(),
      const chat.ChatListScreen(embedded: true),
      const NotesScreen(embedded: true),
      const ChatbotScreen(),
    ];

    return Scaffold(
      body: pages[_tab],

      bottomNavigationBar: Consumer<ChatProvider>(
        builder: (context, chatProvider, child) {
          return NavigationBar(
            selectedIndex: _tab,

            onDestinationSelected: (index) {
              setState(() {
                _tab = index;
              });

              // Load chat groups when Chat tab is selected
              if (index == 2) {
                context.read<ChatProvider>().loadGroups();
              }
            },

            backgroundColor: Colors.white,

            indicatorColor: AppTheme.proctorColor.withValues(
              alpha: 0.12,
            ),

            destinations: [
              const NavigationDestination(
                icon: Icon(
                  Icons.dashboard_outlined,
                ),
                selectedIcon: Icon(
                  Icons.dashboard_rounded,
                  color: AppTheme.proctorColor,
                ),
                label: 'Dashboard',
              ),

              const NavigationDestination(
                icon: Icon(
                  Icons.people_outline,
                ),
                selectedIcon: Icon(
                  Icons.people_rounded,
                  color: AppTheme.proctorColor,
                ),
                label: 'Students',
              ),

              NavigationDestination(
                icon: Badge(
                  isLabelVisible: chatProvider.totalUnread > 0,

                  label: Text(
                    '${chatProvider.totalUnread}',
                  ),

                  child: const Icon(
                    Icons.chat_outlined,
                  ),
                ),

                selectedIcon: const Icon(
                  Icons.chat_rounded,
                  color: AppTheme.proctorColor,
                ),

                label: 'Chat',
              ),

              const NavigationDestination(
                icon: Icon(
                  Icons.upload_file_outlined,
                ),
                selectedIcon: Icon(
                  Icons.upload_file_rounded,
                  color: AppTheme.proctorColor,
                ),
                label: 'Notes',
              ),

              // ─────────────────────────────
              // CHATBOT
              // ─────────────────────────────

              const NavigationDestination(
                icon: Icon(
                  Icons.smart_toy_outlined,
                ),
                selectedIcon: Icon(
                  Icons.smart_toy_rounded,
                  color: AppTheme.proctorColor,
                ),
                label: 'Chatbot',
              ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================
// PROCTOR DASHBOARD
// ============================================================

class _ProctorDashTab extends StatefulWidget {
  const _ProctorDashTab();

  @override
  State<_ProctorDashTab> createState() => _ProctorDashTabState();
}

class _ProctorDashTabState extends State<_ProctorDashTab> {
  List<StudentProfile> _students = [];

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient().dio.get('/students/');

      if (!mounted) return;

      final data = response.data;

      debugPrint(
        'STUDENTS API STATUS: ${response.statusCode}',
      );

      debugPrint(
        'STUDENTS API DATA: $data',
      );

      List<dynamic> studentsData;

      if (data is Map<String, dynamic>) {
        final results = data['results'];

        if (results is List) {
          studentsData = results;
        } else if (data.containsKey('id') || data.containsKey('user')) {
          studentsData = <dynamic>[data];
        } else {
          studentsData = <dynamic>[];
        }
      } else if (data is List) {
        studentsData = data;
      } else {
        studentsData = <dynamic>[];
      }

      final loadedStudents = <StudentProfile>[];

      for (final item in studentsData) {
        try {
          if (item is Map) {
            loadedStudents.add(
              StudentProfile.fromJson(
                Map<String, dynamic>.from(item),
              ),
            );
          }
        } catch (e) {
          debugPrint(
            'Student parsing error: $e',
          );

          debugPrint(
            'Bad student data: $item',
          );
        }
      }

      debugPrint(
        'LOADED STUDENTS: ${loadedStudents.length}',
      );

      setState(() {
        _students = loadedStudents;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _switchToProfessorView() {
    Navigator.pushReplacementNamed(context, '/professor-home');
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user!;

    final atRisk = _students
        .where(
          (student) => student.cgpa < 5.0,
        )
        .length;

    double averageCgpa = 0;

    if (_students.isNotEmpty) {
      averageCgpa = _students.fold<double>(
            0,
            (sum, student) => sum + student.cgpa,
          ) /
          _students.length;
    }

    return Scaffold(
      backgroundColor: AppTheme.surface,

      appBar: AppBar(
        title: const Text(
          'Proctor Panel',
        ),

        automaticallyImplyLeading: false,

        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Center(
              child: TextButton.icon(
                onPressed: _switchToProfessorView,
                style: TextButton.styleFrom(
                  backgroundColor:
                      AppTheme.proctorColor.withValues(alpha: 0.12),
                  foregroundColor: AppTheme.proctorColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: const Text(
                  'Professor View',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.person_outline_rounded,
            ),

            onPressed: () {
              Navigator.pushNamed(
                context,
                '/profile',
              );
            },
          ),
        ],
      ),

      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _load,

              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),

                padding: const EdgeInsets.all(16),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    _GradientHeader(
                      greeting: 'Proctor Dashboard 🎓',

                      name: user.firstName,

                      subtitle: 'Managing ${_students.length} students',

                      startColor: AppTheme.proctorColor,

                      endColor: const Color(0xFF4A148C),

                      trailing: const Icon(
                        Icons.admin_panel_settings_rounded,
                        color: Colors.white24,
                        size: 56,
                      ),
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    // ==================================================
                    // QUICK ROLE SWITCH BANNER (PROCTOR -> PROFESSOR)
                    // ==================================================

                    InkWell(
                      onTap: _switchToProfessorView,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.blue.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.school_outlined,
                              color: Colors.blue,
                              size: 20,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Switch to Professor Dashboard (Subjects, Attendance & Marks)',
                                style: TextStyle(
                                  color: Colors.blue,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: Colors.blue,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    // ==================================================
                    // STATISTICS
                    // ==================================================

                    Row(
                      children: [
                        Expanded(
                          child: _StatsCard(
                            title: 'My Students',

                            value: '${_students.length}',

                            icon: Icons.people_outlined,

                            color: AppTheme.proctorColor,
                          ),
                        ),

                        const SizedBox(
                          width: 10,
                        ),

                        Expanded(
                          child: _StatsCard(
                            title: 'At Risk',

                            value: '$atRisk',

                            icon: Icons.warning_amber_outlined,

                            color: AppTheme.error,
                          ),
                        ),

                        const SizedBox(
                          width: 10,
                        ),

                        Expanded(
                          child: _StatsCard(
                            title: 'Avg CGPA',

                            value: _students.isEmpty
                                ? '—'
                                : averageCgpa.toStringAsFixed(
                                    1,
                                  ),

                            icon: Icons.emoji_events_outlined,

                            color: AppTheme.success,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    // ==================================================
                    // AT RISK ALERT
                    // ==================================================

                    if (atRisk > 0)
                      Container(
                        margin: const EdgeInsets.only(
                          bottom: 16,
                        ),

                        padding: const EdgeInsets.all(
                          14,
                        ),

                        decoration: BoxDecoration(
                          color: AppTheme.error.withValues(
                            alpha: 0.07,
                          ),

                          borderRadius: BorderRadius.circular(
                            12,
                          ),

                          border: Border.all(
                            color: AppTheme.error.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),

                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,

                              color: AppTheme.error,
                            ),

                            const SizedBox(
                              width: 10,
                            ),

                            Expanded(
                              child: Text(
                                '$atRisk student(s) have CGPA below 5.0 — consider scheduling a meeting.',

                                style: const TextStyle(
                                  color: AppTheme.error,

                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const _SectionTitle(
                      title: 'Recent Students',
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    if (_students.isEmpty)
                      const _EmptyView(
                        icon: Icons.people_outline,

                        title: 'No students found',
                      )
                    else
                      ..._students.take(5).map(
                            (student) => _StudentSummaryTile(
                              student: student,
                            ),
                          ),
                  ],
                ),
              ),
            ),
    );
  }
}

// ============================================================
// MY STUDENTS
// ============================================================

class _MyStudentsTab extends StatefulWidget {
  const _MyStudentsTab();

  @override
  State<_MyStudentsTab> createState() => _MyStudentsTabState();
}

class _MyStudentsTabState extends State<_MyStudentsTab> {
  List<StudentProfile> _students = [];

  bool _loading = true;

  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient().dio.get('/students/');

      if (!mounted) return;

      final data = response.data;

      debugPrint(
        'STUDENTS API STATUS: ${response.statusCode}',
      );

      debugPrint(
        'STUDENTS API DATA: $data',
      );

      List<dynamic> studentsData;

      if (data is Map<String, dynamic>) {
        final results = data['results'];

        if (results is List) {
          studentsData = results;
        } else if (data.containsKey('id') || data.containsKey('user')) {
          studentsData = <dynamic>[data];
        } else {
          studentsData = <dynamic>[];
        }
      } else if (data is List) {
        studentsData = data;
      } else {
        studentsData = <dynamic>[];
      }

      final loadedStudents = <StudentProfile>[];

      for (final item in studentsData) {
        try {
          if (item is Map) {
            loadedStudents.add(
              StudentProfile.fromJson(
                Map<String, dynamic>.from(item),
              ),
            );
          }
        } catch (e) {
          debugPrint(
            'Student parsing error: $e',
          );

          debugPrint(
            'Bad student data: $item',
          );
        }
      }

      debugPrint(
        'LOADED STUDENTS: ${loadedStudents.length}',
      );

      setState(() {
        _students = loadedStudents;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final search = _search.trim().toLowerCase();

    final filtered = _students.where((student) {
      return student.fullName.toLowerCase().contains(search) ||
          student.rollNumber.toLowerCase().contains(search);
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.surface,

      appBar: AppBar(
        title: const Text(
          'My Students',
        ),
      ),

      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),

            child: TextField(
              onChanged: (value) {
                setState(() {
                  _search = value;
                });
              },

              decoration: const InputDecoration(
                hintText: 'Search by name or roll number...',

                prefixIcon: Icon(
                  Icons.search,
                  size: 20,
                ),
              ),
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : filtered.isEmpty
                    ? const _EmptyView(
                        icon: Icons.people_outline,

                        title: 'No students found',
                      )
                    : RefreshIndicator(
                        onRefresh: _load,

                        child: ListView.builder(
                          itemCount: filtered.length,

                          itemBuilder: (context, index) {
                            return _StudentDetailTile(
                              student: filtered[index],
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// STUDENT SUMMARY TILE
// ============================================================

class _StudentSummaryTile extends StatelessWidget {
  final StudentProfile student;

  const _StudentSummaryTile({
    required this.student,
  });

  @override
  Widget build(BuildContext context) {
    final color = student.cgpa >= 7
        ? AppTheme.success
        : student.cgpa >= 5
            ? AppTheme.warning
            : AppTheme.error;

    final initials = student.fullName.isNotEmpty
        ? student.fullName[0].toUpperCase()
        : '?';

    return Container(
      margin: const EdgeInsets.only(
        bottom: 8,
      ),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(12),

        border: Border.all(
          color: const Color(0xFFEEEEEE),
        ),
      ),

      child: Row(
        children: [
          _UserAvatar(
            initials: initials,
            color: AppTheme.proctorColor,
          ),

          const SizedBox(
            width: 12,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  student.fullName,

                  style: const TextStyle(
                    fontWeight: FontWeight.w600,

                    fontSize: 14,
                  ),
                ),

                const SizedBox(
                  height: 2,
                ),

                Text(
                  '${student.rollNumber} • Sem ${student.semester}',

                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          Text(
            student.cgpa.toStringAsFixed(2),

            style: TextStyle(
              color: color,

              fontWeight: FontWeight.w800,

              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// STUDENT DETAIL TILE
// ============================================================

class _StudentDetailTile extends StatelessWidget {
  final StudentProfile student;

  const _StudentDetailTile({
    required this.student,
  });

  @override
  Widget build(BuildContext context) {
    final color = student.cgpa >= 7
        ? AppTheme.success
        : student.cgpa >= 5
            ? AppTheme.warning
            : AppTheme.error;

    final initials = student.fullName.isNotEmpty
        ? student.fullName[0].toUpperCase()
        : '?';

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 4,
      ),

      child: ListTile(
        contentPadding: const EdgeInsets.all(12),

        leading: _UserAvatar(
          initials: initials,

          color: AppTheme.proctorColor,

          size: 46,
        ),

        title: Text(
          student.fullName,

          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),

        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const SizedBox(
              height: 3,
            ),

            Text(
              '${student.rollNumber} • ${student.usn}',

              style: const TextStyle(
                fontSize: 12,
              ),
            ),

            Text(
              'Sem ${student.semester} • Batch ${student.batchYear}',

              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),

        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          crossAxisAlignment: CrossAxisAlignment.end,

          children: [
            Text(
              student.cgpa.toStringAsFixed(2),

              style: TextStyle(
                color: color,

                fontWeight: FontWeight.w900,

                fontSize: 18,
              ),
            ),

            const Text(
              'CGPA',

              style: TextStyle(
                color: Colors.grey,
                fontSize: 10,
              ),
            ),
          ],
        ),

        onTap: () {
          _showStudentSheet(
            context,
            student,
          );
        },
      ),
    );
  }

  void _showStudentSheet(
    BuildContext context,
    StudentProfile student,
  ) {
    final initials = student.fullName.isNotEmpty
        ? student.fullName[0].toUpperCase()
        : '?';

    showModalBottomSheet(
      context: context,

      backgroundColor: Colors.white,

      isScrollControlled: true,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),

      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Row(
                  children: [
                    _UserAvatar(
                      initials: initials,

                      color: AppTheme.proctorColor,

                      size: 54,
                    ),

                    const SizedBox(
                      width: 14,
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          Text(
                            student.fullName,

                            style: const TextStyle(
                              fontSize: 18,

                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(
                            height: 2,
                          ),

                          Text(
                            student.rollNumber,

                            style: const TextStyle(
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const _RoleBadge(
                      role: 'student',
                    ),
                  ],
                ),

                const SizedBox(
                  height: 20,
                ),

                const Divider(),

                const SizedBox(
                  height: 12,
                ),

                _InfoRow(
                  Icons.badge_outlined,
                  'USN',
                  student.usn,
                ),

                _InfoRow(
                  Icons.school_outlined,
                  'Semester',
                  'Sem ${student.semester}',
                ),

                _InfoRow(
                  Icons.calendar_today,
                  'Batch',
                  '${student.batchYear}',
                ),

                _InfoRow(
                  Icons.emoji_events_outlined,
                  'CGPA',
                  student.cgpa.toStringAsFixed(2),
                ),

                _InfoRow(
                  Icons.family_restroom,
                  'Parent',
                  student.parentName,
                ),

                _InfoRow(
                  Icons.phone_outlined,
                  'Parent Ph',
                  student.parentPhone,
                ),

                const SizedBox(
                  height: 16,
                ),

                _PrimaryButton(
                  label: 'Send Message',

                  icon: Icons.chat_outlined,

                  color: AppTheme.proctorColor,

                  onPressed: () {
                    Navigator.pop(
                      sheetContext,
                    );
                  },
                ),

                const SizedBox(
                  height: 8,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// INFO ROW
// ============================================================

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow(
    this.icon,
    this.label,
    this.value,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 10,
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(
            icon,
            size: 18,
            color: Colors.grey,
          ),

          const SizedBox(
            width: 10,
          ),

          SizedBox(
            width: 85,

            child: Text(
              label,

              style: const TextStyle(
                color: Colors.grey,
                fontSize: 13,
              ),
            ),
          ),

          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,

              style: const TextStyle(
                fontWeight: FontWeight.w600,

                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// USER AVATAR
// ============================================================

class _UserAvatar extends StatelessWidget {
  final String initials;
  final Color color;
  final double size;

  const _UserAvatar({
    required this.initials,
    required this.color,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,

      alignment: Alignment.center,

      decoration: BoxDecoration(
        color: color.withValues(
          alpha: 0.12,
        ),

        shape: BoxShape.circle,
      ),

      child: Text(
        initials,

        style: TextStyle(
          color: color,

          fontSize: size * 0.35,

          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

// ============================================================
// ROLE BADGE
// ============================================================

class _RoleBadge extends StatelessWidget {
  final String role;

  const _RoleBadge({
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.roleColor(role);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),

      decoration: BoxDecoration(
        color: color.withValues(
          alpha: 0.10,
        ),

        borderRadius: BorderRadius.circular(20),
      ),

      child: Text(
        role.toUpperCase(),

        style: TextStyle(
          color: color,

          fontSize: 10,

          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ============================================================
// PRIMARY BUTTON
// ============================================================

class _PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback onPressed;

  const _PrimaryButton({
    required this.label,
    this.icon,
    this.color = AppTheme.primary,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,

      child: ElevatedButton.icon(
        onPressed: onPressed,

        icon: Icon(
          icon,
          size: 19,
        ),

        label: Text(
          label,

          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),

        style: ElevatedButton.styleFrom(
          backgroundColor: color,

          foregroundColor: Colors.white,

          elevation: 0,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              12,
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// GRADIENT HEADER
// ============================================================

class _GradientHeader extends StatelessWidget {
  final String greeting;
  final String name;
  final String subtitle;
  final Color startColor;
  final Color endColor;
  final Widget? trailing;

  const _GradientHeader({
    required this.greeting,
    required this.name,
    required this.subtitle,
    required this.startColor,
    required this.endColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            startColor,
            endColor,
          ],

          begin: Alignment.topLeft,

          end: Alignment.bottomRight,
        ),

        borderRadius: BorderRadius.circular(18),
      ),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  greeting,

                  style: const TextStyle(
                    color: Colors.white70,

                    fontSize: 13,

                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                Text(
                  name.isEmpty ? 'Welcome' : name,

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    color: Colors.white,

                    fontSize: 24,

                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                Text(
                  subtitle,

                  style: const TextStyle(
                    color: Colors.white70,

                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ============================================================
// STATS CARD
// ============================================================

class _StatsCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatsCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(14),

        border: Border.all(
          color: const Color(0xFFE8EAED),
        ),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 34,
            height: 34,

            alignment: Alignment.center,

            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.10,
              ),

              borderRadius: BorderRadius.circular(
                9,
              ),
            ),

            child: Icon(
              icon,
              color: color,
              size: 18,
            ),
          ),

          const SizedBox(
            height: 9,
          ),

          Text(
            value,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: const TextStyle(
              fontSize: 19,

              fontWeight: FontWeight.w900,

              color: AppTheme.textPrimary,
            ),
          ),

          const SizedBox(
            height: 2,
          ),

          Text(
            title,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: const TextStyle(
              color: Colors.grey,

              fontSize: 10,

              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// SECTION TITLE
// ============================================================

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      title,

      style: const TextStyle(
        fontSize: 16,

        fontWeight: FontWeight.w800,

        color: AppTheme.textPrimary,
      ),
    );
  }
}

// ============================================================
// EMPTY VIEW
// ============================================================

class _EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const _EmptyView({
    required this.icon,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(
              icon,
              size: 58,
              color: Colors.grey,
            ),

            const SizedBox(
              height: 14,
            ),

            Text(
              title,

              textAlign: TextAlign.center,

              style: const TextStyle(
                fontSize: 16,

                fontWeight: FontWeight.w700,

                color: AppTheme.textPrimary,
              ),
            ),

            if (subtitle != null) ...[
              const SizedBox(
                height: 7,
              ),

              Text(
                subtitle!,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.grey,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}