// lib/features/student/screens/student_home.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';

import '../../attendance/screens/attendance_screen.dart';
import '../../chat/screens/chat_list_screen.dart';
import '../../notes/screens/notes_screen.dart';
import 'student_marks_screen.dart';

class StudentHome extends StatefulWidget {
  const StudentHome({super.key});

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _StudentDashTab(),
      const AttendanceScreen(embedded: true),
      const StudentMarksScreen(),
      const ChatListScreen(embedded: true),
      const NotesScreen(embedded: true),
    ];

    return Scaffold(
      body: pages[_tab],

      bottomNavigationBar: Consumer<ChatProvider>(
        builder: (context, chat, child) {
          return NavigationBar(
            selectedIndex: _tab,

            onDestinationSelected: (index) {
              setState(() {
                _tab = index;
              });

              if (index == 3) {
                context.read<ChatProvider>().loadGroups();
              }
            },

            backgroundColor: Colors.white,

            indicatorColor: AppTheme.primary.withValues(
              alpha: 0.12,
            ),

            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(
                  Icons.dashboard_rounded,
                  color: AppTheme.primary,
                ),
                label: 'Home',
              ),

              const NavigationDestination(
                icon: Icon(Icons.how_to_reg_outlined),
                selectedIcon: Icon(
                  Icons.how_to_reg_rounded,
                  color: AppTheme.primary,
                ),
                label: 'Attendance',
              ),

              const NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(
                  Icons.bar_chart_rounded,
                  color: AppTheme.primary,
                ),
                label: 'Marks',
              ),

              NavigationDestination(
                icon: Badge(
                  isLabelVisible: chat.totalUnread > 0,

                  label: chat.totalUnread > 0
                      ? Text('${chat.totalUnread}')
                      : null,

                  child: const Icon(
                    Icons.chat_outlined,
                  ),
                ),

                selectedIcon: const Icon(
                  Icons.chat_rounded,
                  color: AppTheme.primary,
                ),

                label: 'Chat',
              ),

              const NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(
                  Icons.menu_book_rounded,
                  color: AppTheme.primary,
                ),
                label: 'Notes',
              ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================================
// STUDENT DASHBOARD
// ============================================================================

class _StudentDashTab extends StatefulWidget {
  const _StudentDashTab();

  @override
  State<_StudentDashTab> createState() => _StudentDashTabState();
}

class _StudentDashTabState extends State<_StudentDashTab> {
  StudentProfile? _profile;

  List<AttendanceSummary> _attendance = [];

  List<SemesterResult> _results = [];

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = ApiClient().dio;

    try {
      final r1 = await api.get('/students/profile/');
      final r2 = await api.get('/attendance/summary/');
      final r3 = await api.get('/marks/results/');

      if (!mounted) return;

      setState(() {
        _profile = StudentProfile.fromJson(r1.data);

        _attendance = (r2.data as List)
            .map(
              (a) => AttendanceSummary.fromJson(a),
            )
            .toList();

        _results = (r3.data['results'] ?? r3.data as List)
            .map<SemesterResult>(
              (r) => SemesterResult.fromJson(r),
            )
            .toList();

        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    }
  }

  void _openMarksDashboard() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const StudentMarksScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('User information not available'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.surface,

      appBar: AppBar(
        title: const Text('Dashboard'),
        automaticallyImplyLeading: false,

        actions: [
          IconButton(
            icon: const Icon(
              Icons.smart_toy_outlined,
            ),
            tooltip: 'AI Assistant',
            onPressed: () {
              Navigator.pushNamed(
                context,
                '/chatbot',
              );
            },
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
                physics:
                    const AlwaysScrollableScrollPhysics(),

                padding: const EdgeInsets.all(16),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    // ========================================================
                    // WELCOME HEADER
                    // ========================================================

                    _GradientHeader(
                      greeting: 'Good day, student 📚',
                      name: user.firstName,
                      subtitle:
                          'Semester ${_profile?.semester ?? ''} • ${_profile?.rollNumber ?? ''}',
                      startColor: AppTheme.primary,
                      endColor:
                          const Color(0xFF1565C0),
                      trailing: const Icon(
                        Icons.school_rounded,
                        color: Colors.white24,
                        size: 56,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ========================================================
                    // STATISTICS
                    // ========================================================

                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: _openMarksDashboard,
                            child: _StatsCard(
                              title: 'CGPA',
                              value: _profile?.cgpa
                                      .toStringAsFixed(2) ??
                                  '—',
                              icon:
                                  Icons.emoji_events_outlined,
                              color:
                                  AppTheme.primary,
                            ),
                          ),
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: _StatsCard(
                            title: 'Semester',
                            value:
                                '${_profile?.semester ?? '—'}',
                            icon:
                                Icons.calendar_today_outlined,
                            color:
                                AppTheme.proctorColor,
                          ),
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: _StatsCard(
                            title: 'Subjects',
                            value:
                                '${_attendance.length}',
                            icon:
                                Icons.book_outlined,
                            color:
                                AppTheme.success,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // ========================================================
                    // ATTENDANCE
                    // ========================================================

                    _SectionTitle(
                      title: 'Attendance Overview',
                      action: 'See All',
                      onAction: () {
                        Navigator.pushNamed(
                          context,
                          '/attendance',
                        );
                      },
                    ),

                    const SizedBox(height: 10),

                    if (_attendance.isEmpty)
                      const _EmptyView(
                        icon:
                            Icons.how_to_reg_outlined,
                        title:
                            'No attendance data yet',
                      )
                    else
                      ..._attendance.take(3).map(
                        (attendance) {
                          return _AttendanceBar(
                            subjectName:
                                attendance.subjectName,
                            subjectCode:
                                attendance.subjectCode,
                            percentage:
                                attendance.percentage,
                            present:
                                attendance.present,
                            total:
                                attendance.total,
                          );
                        },
                      ),

                    // ========================================================
                    // AT RISK
                    // ========================================================

                    if (_attendance.any(
                      (a) => a.isAtRisk,
                    )) ...[
                      const SizedBox(height: 6),

                      Container(
                        padding:
                            const EdgeInsets.all(12),

                        decoration: BoxDecoration(
                          color:
                              AppTheme.error.withValues(
                            alpha: 0.07,
                          ),

                          borderRadius:
                              BorderRadius.circular(
                            10,
                          ),

                          border: Border.all(
                            color:
                                AppTheme.error.withValues(
                              alpha: 0.30,
                            ),
                          ),
                        ),

                        child: Row(
                          children: [
                            const Icon(
                              Icons
                                  .warning_amber_rounded,
                              color:
                                  AppTheme.error,
                              size: 18,
                            ),

                            const SizedBox(width: 8),

                            Expanded(
                              child: Text(
                                '${_attendance.where((a) => a.isAtRisk).length} subject(s) below 75%. Contact your proctor.',

                                style:
                                    const TextStyle(
                                  color:
                                      AppTheme.error,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // ========================================================
                    // MARKS
                    // ========================================================

                    _SectionTitle(
                      title: 'Academic Results',
                      action: 'See All',
                      onAction: _openMarksDashboard,
                    ),

                    const SizedBox(height: 10),

                    if (_results.isEmpty)
                      GestureDetector(
                        onTap: _openMarksDashboard,
                        child: const _EmptyView(
                          icon:
                              Icons.bar_chart_outlined,
                          title:
                              'Tap to view VTU Marks & Graphs',
                        ),
                      )
                    else
                      ..._results.map(
                        (result) => GestureDetector(
                          onTap: _openMarksDashboard,
                          child: _ResultTile(
                            result: result,
                          ),
                        ),
                      ),

                    // ========================================================
                    // QUICK ACTIONS
                    // ========================================================

                    const SizedBox(height: 20),

                    const _SectionTitle(
                      title: 'Quick Actions',
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        _QuickAction(
                          icon:
                              Icons.bar_chart_rounded,
                          label:
                              'Marks &\nGraphs',
                          color:
                              AppTheme.primary,
                          onTap: _openMarksDashboard,
                        ),

                        const SizedBox(width: 10),

                        _QuickAction(
                          icon:
                              Icons.chat_rounded,
                          label:
                              'Message\nProctor',
                          color:
                              AppTheme.proctorColor,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/chat',
                            );
                          },
                        ),

                        const SizedBox(width: 10),

                        _QuickAction(
                          icon:
                              Icons.menu_book_rounded,
                          label:
                              'Download\nNotes',
                          color:
                              AppTheme.success,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/notes',
                            );
                          },
                        ),

                        const SizedBox(width: 10),

                        _QuickAction(
                          icon:
                              Icons.smart_toy_rounded,
                          label:
                              'Ask\nAI Bot',
                          color:
                              AppTheme.secondary,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/chatbot',
                            );
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}

// ============================================================================
// GRADIENT HEADER
// ============================================================================

class _GradientHeader extends StatelessWidget {
  final String greeting;
  final String name;
  final String subtitle;
  final Color startColor;
  final Color endColor;
  final Widget trailing;

  const _GradientHeader({
    required this.greeting,
    required this.name,
    required this.subtitle,
    required this.startColor,
    required this.endColor,
    required this.trailing,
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

        borderRadius:
            BorderRadius.circular(18),
      ),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text(
                  greeting,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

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

          trailing,
        ],
      ),
    );
  }
}

// ============================================================================
// STATS CARD
// ============================================================================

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

        borderRadius:
            BorderRadius.circular(14),

        border: Border.all(
          color:
              const Color(0xFFEEEEEE),
        ),
      ),

      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,

            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.10,
              ),

              shape: BoxShape.circle,
            ),

            child: Icon(
              icon,
              color: color,
              size: 20,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 2),

          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// SECTION TITLE
// ============================================================================

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const _SectionTitle({
    required this.title,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),

        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              action!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

// ============================================================================
// EMPTY VIEW
// ============================================================================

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
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(
        vertical: 30,
        horizontal: 20,
      ),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(12),

        border: Border.all(
          color:
              const Color(0xFFEEEEEE),
        ),
      ),

      child: Column(
        children: [
          Icon(
            icon,
            size: 42,
            color: Colors.grey.shade400,
          ),

          const SizedBox(height: 10),

          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),

          if (subtitle != null) ...[
            const SizedBox(height: 5),
            Text(
              subtitle!,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// ATTENDANCE BAR
// ============================================================================

class _AttendanceBar extends StatelessWidget {
  final String subjectName;
  final String subjectCode;
  final double percentage;
  final int present;
  final int total;

  const _AttendanceBar({
    required this.subjectName,
    required this.subjectCode,
    required this.percentage,
    required this.present,
    required this.total,
  });

  Color get _color {
    if (percentage >= 85) {
      return AppTheme.success;
    }

    if (percentage >= 75) {
      return AppTheme.warning;
    }

    return AppTheme.error;
  }

  @override
  Widget build(BuildContext context) {
    final safePercentage =
        percentage.clamp(0.0, 100.0);

    return Container(
      margin:
          const EdgeInsets.only(bottom: 10),

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(12),

        border: Border.all(
          color:
              const Color(0xFFEEEEEE),
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      subjectName,
                      style:
                          const TextStyle(
                        fontWeight:
                            FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      subjectCode,
                      style:
                          const TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              Text(
                '${percentage.toStringAsFixed(1)}%',
                style: TextStyle(
                  color: _color,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          ClipRRect(
            borderRadius:
                BorderRadius.circular(10),

            child: LinearProgressIndicator(
              value:
                  safePercentage / 100,

              minHeight: 7,

              backgroundColor:
                  Colors.grey.shade200,

              valueColor:
                  AlwaysStoppedAnimation<Color>(
                _color,
              ),
            ),
          ),

          const SizedBox(height: 6),

          Text(
            '$present / $total classes attended',
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// RESULT TILE
// ============================================================================

class _ResultTile extends StatelessWidget {
  final SemesterResult result;

  const _ResultTile({
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    final color = result.sgpa >= 7.0
        ? AppTheme.success
        : result.sgpa >= 5.0
            ? AppTheme.warning
            : AppTheme.error;

    return Container(
      margin:
          const EdgeInsets.only(bottom: 8),

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(12),

        border: Border.all(
          color:
              const Color(0xFFEEEEEE),
        ),
      ),

      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.10,
              ),

              borderRadius:
                  BorderRadius.circular(10),
            ),

            alignment: Alignment.center,

            child: Text(
              'S${result.semester}',
              style: TextStyle(
                color: color,
                fontWeight:
                    FontWeight.w900,
                fontSize: 14,
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text(
                  'Semester ${result.semester}',
                  style:
                      const TextStyle(
                    fontWeight:
                        FontWeight.w600,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  result.academicYear,
                  style:
                      const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment:
                CrossAxisAlignment.end,

            children: [
              Text(
                'SGPA ${result.sgpa.toStringAsFixed(2)}',
                style: TextStyle(
                  color: color,
                  fontWeight:
                      FontWeight.w800,
                  fontSize: 15,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                'CGPA ${result.cgpa.toStringAsFixed(2)}',
                style:
                    const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// QUICK ACTION
// ============================================================================

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,

        child: Container(
          padding:
              const EdgeInsets.symmetric(
            vertical: 16,
          ),

          decoration: BoxDecoration(
            color: color.withValues(
              alpha: 0.08,
            ),

            borderRadius:
                BorderRadius.circular(14),

            border: Border.all(
              color: color.withValues(
                alpha: 0.20,
              ),
            ),
          ),

          child: Column(
            children: [
              Icon(
                icon,
                color: color,
                size: 26,
              ),

              const SizedBox(height: 8),

              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight:
                      FontWeight.w600,
                ),
                textAlign:
                    TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}