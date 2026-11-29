// lib/features/student/screens/student_marks_screen.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/api/api_client.dart';

typedef JsonMap = Map<String, dynamic>;

class StudentMarksScreen extends StatefulWidget {
  const StudentMarksScreen({super.key});

  @override
  State<StudentMarksScreen> createState() => _StudentMarksScreenState();
}

class _StudentMarksScreenState extends State<StudentMarksScreen> {
  final ApiClient _api = ApiClient();

  bool _loading = true;
  String? _error;

  double _cgpa = 0.0;
  double _latestSgpa = 0.0;
  int _backlogs = 0;

  List<int> _semesters = [];
  List<JsonMap> _sgpaTrend = [];
  Map<String, List<JsonMap>> _subjectsBySem = {};

  int? _selectedSem; // null = All Semesters (SGPA/CGPA line chart)

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await _api.dio.get('/marks/student/dashboard/');
      final data = JsonMap.from(response.data as Map);

      final sems = (data['semesters'] as List? ?? [])
          .map((e) => int.tryParse(e.toString()) ?? 0)
          .where((e) => e > 0)
          .toList();

      final trend = (data['sgpa_trend'] as List? ?? [])
          .map((e) => JsonMap.from(e as Map))
          .toList();

      final rawMap = data['subjects_by_semester'] as Map? ?? {};
      final Map<String, List<JsonMap>> parsedMap = {};
      rawMap.forEach((key, value) {
        if (value is List) {
          parsedMap[key.toString()] =
              value.map((e) => JsonMap.from(e as Map)).toList();
        }
      });

      if (!mounted) return;
      setState(() {
        _cgpa = (data['current_cgpa'] as num?)?.toDouble() ?? 0.0;
        _latestSgpa = (data['latest_sgpa'] as num?)?.toDouble() ?? 0.0;
        _backlogs = (data['total_backlogs'] as num?)?.toInt() ?? 0;
        _semesters = sems;
        _sgpaTrend = trend;
        _subjectsBySem = parsedMap;
        _selectedSem = sems.isNotEmpty ? sems.last : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  List<JsonMap> get _visibleSubjects {
    if (_selectedSem != null) {
      return _subjectsBySem[_selectedSem.toString()] ?? [];
    }
    return _subjectsBySem.values.expand((list) => list).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'My VTU Results & Marks',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _loading ? null : _loadDashboard,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadDashboard,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadDashboard,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      _buildSummaryCard(),
                      const SizedBox(height: 14),
                      _buildSemesterChips(),
                      const SizedBox(height: 14),
                      if (_selectedSem == null && _sgpaTrend.isNotEmpty)
                        _buildSgpaLineChart()
                      else if (_visibleSubjects.isNotEmpty)
                        _buildSubjectBarChart(),
                      const SizedBox(height: 14),
                      const Text(
                        'Subject-Wise Marks Breakdown',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_visibleSubjects.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(
                              child: Text('No marks published yet.'),
                            ),
                          ),
                        )
                      else
                        ..._visibleSubjects.map(_buildSubjectCard),
                    ],
                  ),
                ),
    );
  }

  // ============================================================
  // 1. TOP CGPA / SGPA SUMMARY CARD
  // ============================================================

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue.shade700, Colors.indigo.shade700],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _kpiItem('CGPA', _cgpa > 0 ? _cgpa.toStringAsFixed(2) : '--'),
          _divider(),
          _kpiItem(
            'Latest SGPA',
            _latestSgpa > 0 ? _latestSgpa.toStringAsFixed(2) : '--',
          ),
          _divider(),
          _kpiItem('Backlogs', '$_backlogs'),
        ],
      ),
    );
  }

  Widget _kpiItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _divider() => Container(width: 1, height: 34, color: Colors.white24);

  // ============================================================
  // 2. SEMESTER FILTER CHIPS
  // ============================================================

  Widget _buildSemesterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('SGPA Trend (All)'),
            selected: _selectedSem == null,
            onSelected: (_) => setState(() => _selectedSem = null),
          ),
          const SizedBox(width: 8),
          ..._semesters.map((sem) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('Sem $sem'),
                selected: _selectedSem == sem,
                onSelected: (_) => setState(() => _selectedSem = sem),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ============================================================
  // 3A. SGPA & CGPA LINE CHART (ALL SEMESTERS)
  // ============================================================

  Widget _buildSgpaLineChart() {
    final List<FlSpot> sgpaSpots = [];
    final List<FlSpot> cgpaSpots = [];

    for (final row in _sgpaTrend) {
      final sem = (row['semester'] as num).toDouble();
      final sgpa = (row['sgpa'] as num).toDouble();
      final cgpa = (row['cgpa'] as num).toDouble();
      sgpaSpots.add(FlSpot(sem, sgpa));
      cgpaSpots.add(FlSpot(sem, cgpa));
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SGPA & CGPA Progression',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 4),
            const Text(
              'Blue: SGPA   •   Green: Cumulative CGPA',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: 10,
                  gridData: const FlGridData(show: true, horizontalInterval: 2),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (val, _) => Text(
                          'S${val.toInt()}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: sgpaSpots,
                      isCurved: true,
                      color: Colors.blue,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                    ),
                    LineChartBarData(
                      spots: cgpaSpots,
                      isCurved: true,
                      color: Colors.green,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // 3B. SUBJECT CIE vs SEE BAR CHART (SELECTED SEMESTER)
  // ============================================================

  Widget _buildSubjectBarChart() {
    final subjects = _visibleSubjects;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sem $_selectedSem Performance (CIE /50 vs SEE /50)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 4),
            const Text(
              'Blue: Internal CIE (/50)   •   Teal: External SEE (/50)',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 210,
              child: BarChart(
                BarChartData(
                  maxY: 50,
                  gridData: const FlGridData(show: true, horizontalInterval: 10),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= subjects.length) {
                            return const SizedBox.shrink();
                          }
                          final code =
                              subjects[idx]['subject_code']?.toString() ?? '';
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              code,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(subjects.length, (i) {
                    final s = subjects[i];
                    final cie = (s['cie'] as num?)?.toDouble() ?? 0.0;
                    final see = (s['see_scaled'] as num?)?.toDouble() ?? 0.0;

                    return BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: cie,
                          color: cie >= 20 ? Colors.blue : Colors.red,
                          width: 12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: see,
                          color: Colors.teal,
                          width: 12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // 4. EXPANDABLE SUBJECT CARD
  // ============================================================

  Widget _buildSubjectCard(JsonMap s) {
    final result = s['result']?.toString() ?? 'PENDING';
    final grade = s['grade']?.toString() ?? '-';
    final cie = (s['cie'] as num?)?.toInt() ?? 0;
    final seeScaled = s['see_scaled'];
    final total = (s['total'] as num?)?.toInt() ?? cie;

    final isPass = result == 'PASS' || result == 'ELIGIBLE';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        title: Text(
          '${s['subject_code']} • ${s['subject_name']}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(
          'CIE: $cie/50   •   SEE: ${seeScaled ?? '-'}/50   •   Total: $total/100',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isPass ? Colors.green.shade100 : Colors.red.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            grade != '-' ? '$grade ($result)' : result,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 11,
              color: isPass ? Colors.green.shade900 : Colors.red.shade900,
            ),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                Text(
                  'IA-1: ${s['ia1']}/40   |   IA-2: ${s['ia2']}/40   |   IA Scaled: ${s['ia_scaled']}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  'Asgn-1: ${s['assignment1']}   |   Asgn-2: ${s['assignment2']}   |   Asgn Avg: ${s['assignment_avg']}'
                  '${s['has_lab'] == true ? '   |   Lab: ${s['lab_marks']}/25' : ''}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}