// lib/features/attendance/screens/attendance_screen.dart

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/location_service.dart';

class AttendanceScreen extends StatefulWidget {
  final bool embedded;

  const AttendanceScreen({
    super.key,
    this.embedded = false,
  });

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  List<AttendanceSummary> _summary = [];
  bool _loading = true;
  bool _autoCheckingIn = false;
  Timer? _geoTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _geoTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _load(),
    );
  }

  @override
  void dispose() {
    _geoTimer?.cancel();
    super.dispose();
  }

  // ═════════════════════════════════════════════
  // LOAD ATTENDANCE & AUTO GEO CHECK-IN
  // ═════════════════════════════════════════════

  Future<void> _load() async {
    try {
      // 1. Check for any live geo-session and auto-verify student location
      await _autoVerifyGeoSessions();

      // 2. Load updated attendance summary
      final response = await ApiClient().dio.get('/attendance/summary/');

      if (!mounted) return;

      final dynamic data = response.data;
      List<dynamic> results;

      if (data is Map<String, dynamic>) {
        results = (data['results'] as List?) ?? [];
      } else if (data is List) {
        results = data;
      } else {
        results = [];
      }

      setState(() {
        _summary = results
            .map(
              (item) => AttendanceSummary.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList();
        _loading = false;
      });
    } catch (e) {
      debugPrint('Attendance loading error: $e');
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _autoVerifyGeoSessions() async {
    if (_autoCheckingIn) return;
    _autoCheckingIn = true;

    try {
      final geoResponse = await ApiClient().dio.get('/attendance/geo/active/');
      final List<dynamic> sessions =
          geoResponse.data is List ? geoResponse.data : [];

      for (final session in sessions) {
        if (session['already_marked'] == true) continue;

        final int sessionId = session['session_id'];
        final pos = await LocationService.getCurrentVerifiedPosition();

        final res = await ApiClient().dio.post(
          '/attendance/geo/checkin/',
          data: {
            'session_id': sessionId,
            'latitude': pos.latitude,
            'longitude': pos.longitude,
            'is_mocked': pos.isMocked,
          },
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.success,
            content: Text(
              res.data['detail']?.toString() ??
                  '${session['subject_code']}: Geo-attendance marked Present!',
            ),
          ),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response?.data['detail']?.toString() ??
              'Auto geo check-in failed.')
          : 'Auto geo check-in failed.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppTheme.error, content: Text(msg)),
      );
    } catch (e) {
      debugPrint('Auto geo check-in error: $e');
    } finally {
      _autoCheckingIn = false;
    }
  }

  // ═════════════════════════════════════════════
  // OVERALL PERCENTAGE
  // ═════════════════════════════════════════════

  double get _overallPct {
    if (_summary.isEmpty) {
      return 0;
    }

    int total = 0;
    int present = 0;

    for (final attendance in _summary) {
      total += attendance.total;
      present += attendance.present;
    }

    if (total == 0) {
      return 0;
    }

    return (present / total) * 100;
  }

  // ═════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Attendance'),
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
                    // ═══════════════════════
                    // EMBEDDED TITLE
                    // ═══════════════════════
                    if (widget.embedded)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Attendance',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),

                    // ═══════════════════════
                    // OVERALL CARD
                    // ═══════════════════════
                    _OverallCard(
                      percentage: _overallPct,
                    ),

                    const SizedBox(height: 20),

                    // ═══════════════════════
                    // PIE CHART
                    // ═══════════════════════
                    if (_summary.isNotEmpty) ...[
                      const SectionTitle(
                        title: 'Subject-wise Breakdown',
                      ),
                      const SizedBox(height: 12),
                      _AttendancePieChart(
                        summary: _summary,
                      ),
                      const SizedBox(height: 20),
                    ],

                    // ═══════════════════════
                    // SUBJECT DETAILS
                    // ═══════════════════════
                    const SectionTitle(
                      title: 'Subject Details',
                    ),

                    const SizedBox(height: 10),

                    if (_summary.isEmpty)
                      const EmptyView(
                        icon: Icons.how_to_reg_outlined,
                        title: 'No attendance data',
                      )
                    else
                      ..._summary.map(
                        (attendance) => AttendanceBar(
                          subjectName: attendance.subjectName,
                          subjectCode: attendance.subjectCode,
                          percentage: attendance.percentage,
                          present: attendance.present,
                          total: attendance.total,
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

// ═══════════════════════════════════════════════
// SECTION TITLE
// ═══════════════════════════════════════════════

class SectionTitle extends StatelessWidget {
  final String title;

  const SectionTitle({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppTheme.textPrimary,
      ),
    );
  }
}

// ═══════════════════════════════════════════════
// EMPTY VIEW
// ═══════════════════════════════════════════════

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const EmptyView({
    super.key,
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
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 60,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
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

// ═══════════════════════════════════════════════
// ATTENDANCE BAR
// ═══════════════════════════════════════════════

class AttendanceBar extends StatelessWidget {
  final String subjectName;
  final String subjectCode;
  final double percentage;
  final int present;
  final int total;

  const AttendanceBar({
    super.key,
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
    final double progress = (percentage / 100).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE8EAED),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subjectName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subjectCode,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${percentage.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(_color),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$present / $total classes attended',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════
// OVERALL ATTENDANCE CARD
// ═══════════════════════════════════════════════

class _OverallCard extends StatelessWidget {
  final double percentage;

  const _OverallCard({
    required this.percentage,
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _color,
            _color.withValues(alpha: 0.7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Overall Attendance',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${percentage.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  percentage >= 85
                      ? 'Excellent!'
                      : percentage >= 75
                          ? 'Borderline — attend more classes'
                          : 'At risk — contact your proctor',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 72,
            height: 72,
            child: CircularProgressIndicator(
              value: (percentage / 100).clamp(0.0, 1.0),
              strokeWidth: 7,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════
// ATTENDANCE PIE CHART
// ═══════════════════════════════════════════════

class _AttendancePieChart extends StatelessWidget {
  final List<AttendanceSummary> summary;

  const _AttendancePieChart({
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    final colors = [
      AppTheme.primary,
      AppTheme.proctorColor,
      AppTheme.success,
      AppTheme.warning,
      AppTheme.secondary,
      AppTheme.error,
    ];

    return SizedBox(
      height: 200,
      child: Row(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                sections: summary.asMap().entries.map(
                  (entry) {
                    final index = entry.key;
                    final attendance = entry.value;

                    return PieChartSectionData(
                      value: attendance.percentage,
                      color: colors[index % colors.length],
                      radius: 60,
                      title: '${attendance.percentage.toStringAsFixed(0)}%',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  },
                ).toList(),
                sectionsSpace: 2,
                centerSpaceRadius: 30,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: summary.asMap().entries.take(5).map(
                (entry) {
                  final index = entry.key;
                  final attendance = entry.value;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: colors[index % colors.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            attendance.subjectCode,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ).toList(),
            ),
          ),
        ],
      ),
    );
  }
}