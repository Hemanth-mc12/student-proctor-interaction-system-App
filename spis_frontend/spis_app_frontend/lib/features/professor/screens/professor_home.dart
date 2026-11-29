// lib/features/professor/screens/professor_home.dart

import 'package:flutter/material.dart';

import 'professor_notes_screen.dart';
import '../services/professor_service.dart';
import 'professor_attendance_screen.dart';
import 'professor_marks_screen.dart';
import '../../chatbot/screens/chatbot_screen.dart';

class ProfessorHome extends StatefulWidget {
  const ProfessorHome({super.key});

  @override
  State<ProfessorHome> createState() => _ProfessorHomeState();
}

class _ProfessorHomeState extends State<ProfessorHome> {
  final ProfessorService _service = ProfessorService();

  List<dynamic> _subjects = [];

  bool _loading = true;

  String? _error;

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadSubjects();
  }

  // ============================================================
  // LOAD PROFESSOR SUBJECTS
  // ============================================================

  Future<void> _loadSubjects() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final subjects = await _service.getMySubjects();

      if (!mounted) return;

      setState(() {
        _subjects = subjects;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _switchToProctorView() {
    Navigator.pushReplacementNamed(context, '/proctor-home');
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildDashboard(context),
          const ChatbotScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard, color: Colors.blue),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy, color: Colors.blue),
            label: 'Chatbot',
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),

      appBar: AppBar(
        title: const Text(
          'Professor Dashboard',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Center(
              child: TextButton.icon(
                onPressed: _switchToProctorView,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  foregroundColor: Colors.white,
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
                  'Proctor View',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _loadSubjects,

        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),

          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              // ==================================================
              // WELCOME
              // ==================================================

              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(20),

                decoration: BoxDecoration(
                  color: Colors.blue,

                  borderRadius: BorderRadius.circular(18),
                ),

                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Welcome, Professor',

                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    SizedBox(height: 8),

                    Text(
                      'Manage your subjects, attendance, marks and notes.',

                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              // ==================================================
              // MY SUBJECTS
              // ==================================================

              const Text(
                'My Subjects',

                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              // ==================================================
              // LOADING
              // ==================================================

              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(30),

                    child: CircularProgressIndicator(),
                  ),
                )

              // ==================================================
              // ERROR
              // ==================================================

              else if (_error != null)
                _buildErrorCard()

              // ==================================================
              // EMPTY
              // ==================================================

              else if (_subjects.isEmpty)
                _buildEmptyCard()

              // ==================================================
              // SUBJECTS
              // ==================================================

              else
                ..._subjects.map(
                  (subject) => _buildSubjectCard(
                    context,
                    subject,
                  ),
                ),

              const SizedBox(height: 25),

              // ==================================================
              // QUICK ACTIONS
              // ==================================================

              const Text(
                'Quick Actions',

                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              // ==================================================
              // SWITCH TO PROCTOR DASHBOARD
              // ==================================================

              _buildActionCard(
                context,
                icon: Icons.supervisor_account_outlined,
                title: 'Switch to Proctor Dashboard',
                subtitle: 'View and mentor your assigned proctor students',
                onTap: _switchToProctorView,
              ),

              // ==================================================
              // NOTES
              // ==================================================

              _buildActionCard(
                context,

                icon: Icons.menu_book_outlined,

                title: 'Notes',

                subtitle: 'Upload study materials and notes',

                onTap: () {
                  Navigator.push(
                    context,

                    MaterialPageRoute(
                      builder: (_) => const ProfessorNotesScreen(),
                    ),
                  );
                },
              ),

              // ==================================================
              // PROFILE
              // ==================================================

              _buildActionCard(
                context,

                icon: Icons.person_outline,

                title: 'My Profile',

                subtitle: 'View and update your profile',

                onTap: () {
                  Navigator.pushNamed(
                    context,
                    '/profile',
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // SUBJECT CARD
  // ============================================================

  Widget _buildSubjectCard(
    BuildContext context,
    dynamic subject,
  ) {
    final int subjectId =
        int.tryParse(
              subject['id']?.toString() ?? '',
            ) ??
            0;

    final String name =
        subject['name']?.toString() ?? 'Unknown Subject';

    final String code =
        subject['code']?.toString() ?? '';

    final String semester =
        subject['semester']?.toString() ?? '';

    final String section =
        subject['section']?.toString() ?? '';

    return Card(
      margin: const EdgeInsets.only(
        bottom: 14,
      ),

      elevation: 2,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),

      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // ==================================================
            // SUBJECT NAME
            // ==================================================

            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,

                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(
                      alpha: 0.10,
                    ),

                    borderRadius: BorderRadius.circular(
                      14,
                    ),
                  ),

                  child: const Icon(
                    Icons.menu_book,

                    color: Colors.blue,

                    size: 27,
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        name,

                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        code,

                        style: TextStyle(
                          color: Colors.grey.shade600,

                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ==================================================
            // SEMESTER + SECTION
            // ==================================================

            Row(
              children: [
                _buildInfoChip(
                  Icons.school_outlined,
                  'Semester $semester',
                ),

                if (section.isNotEmpty) ...[
                  const SizedBox(width: 8),

                  _buildInfoChip(
                    Icons.group_outlined,
                    'Section $section',
                  ),
                ],
              ],
            ),

            const SizedBox(height: 16),

            // ==================================================
            // ATTENDANCE + MARKS
            // ==================================================

            Row(
              children: [
                // ==================================================
                // ATTENDANCE
                // ==================================================

                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: subjectId == 0
                        ? null
                        : () {
                            Navigator.push(
                              context,

                              MaterialPageRoute(
                                builder: (_) => ProfessorAttendanceScreen(
                                  subjectId: subjectId,

                                  subjectName: name,

                                  subjectCode: code,

                                  section: section,

                                  semester: int.tryParse(
                                        semester,
                                      ) ??
                                      0,
                                ),
                              ),
                            );
                          },

                    icon: const Icon(
                      Icons.fact_check_outlined,
                    ),

                    label: const Text(
                      'Attendance',
                    ),

                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,

                      foregroundColor: Colors.white,

                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                      ),

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          14,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // ==================================================
                // MARKS
                // ==================================================

                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: subjectId == 0
                        ? null
                        : () {
                            Navigator.push(
                              context,

                              MaterialPageRoute(
                                builder: (_) => ProfessorMarksScreen(
                                  subjectId: subjectId,

                                  subjectName: name,

                                  subjectCode: code,

                                  section: section,

                                  semester: int.tryParse(
                                        semester,
                                      ) ??
                                      0,
                                ),
                              ),
                            );
                          },

                    icon: const Icon(
                      Icons.grade_outlined,
                    ),

                    label: const Text(
                      'Marks',
                    ),

                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.blue,

                      side: const BorderSide(
                        color: Colors.blue,
                        width: 2,
                      ),

                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                      ),

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          14,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // INFORMATION CHIP
  // ============================================================

  Widget _buildInfoChip(
    IconData icon,
    String text,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),

      decoration: BoxDecoration(
        color: Colors.grey.shade100,

        borderRadius: BorderRadius.circular(20),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            icon,

            size: 16,

            color: Colors.grey.shade700,
          ),

          const SizedBox(width: 5),

          Text(
            text,

            style: TextStyle(
              fontSize: 12,

              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ERROR CARD
  // ============================================================

  Widget _buildErrorCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          children: [
            const Icon(
              Icons.error_outline,

              color: Colors.red,

              size: 40,
            ),

            const SizedBox(height: 10),

            Text(
              _error!,

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 10),

            ElevatedButton(
              onPressed: _loadSubjects,

              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // EMPTY SUBJECT CARD
  // ============================================================

  Widget _buildEmptyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),

        child: Center(
          child: Column(
            children: [
              Icon(
                Icons.menu_book_outlined,

                size: 45,

                color: Colors.grey.shade500,
              ),

              const SizedBox(height: 10),

              const Text(
                'No subjects assigned',

                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                'Contact your HOD if you have not been assigned a subject.',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // QUICK ACTION CARD
  // ============================================================

  Widget _buildActionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(
        bottom: 14,
      ),

      elevation: 1,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(16),

        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.all(18),

          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,

                decoration: BoxDecoration(
                  color: Colors.blue.withValues(
                    alpha: 0.10,
                  ),

                  borderRadius: BorderRadius.circular(
                    14,
                  ),
                ),

                child: Icon(
                  icon,

                  color: Colors.blue,

                  size: 28,
                ),
              ),

              const SizedBox(width: 15),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      title,

                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      subtitle,

                      style: TextStyle(
                        fontSize: 13,

                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.arrow_forward_ios,

                size: 16,

                color: Colors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }
}