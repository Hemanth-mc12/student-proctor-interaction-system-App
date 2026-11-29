// lib/features/marks/screens/marks_screen.dart
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';


class MarksScreen extends StatefulWidget {
  final bool embedded;
  const MarksScreen({super.key, this.embedded = false});
  @override
  State<MarksScreen> createState() => _MarksScreenState();
}

class _MarksScreenState extends State<MarksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<SemesterResult> _results = [];
  List<SubjectMark>    _marks   = [];
  bool _loading = true;
  int  _selSem  = 1;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _load() async {
    try {
      final api = ApiClient().dio;
      final r1  = await api.get('/marks/results/');
      final r2  = await api.get('/marks/', queryParameters: {'semester': _selSem});
      if (!mounted) return;
      setState(() {
        _results = (r1.data['results'] ?? r1.data as List)
            .map<SemesterResult>((r) => SemesterResult.fromJson(r)).toList();
        _marks = (r2.data['results'] ?? r2.data as List)
            .map<SubjectMark>((m) => SubjectMark.fromJson(m)).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Marks & Results'),
              bottom: TabBar(
                controller: _tabs,
                labelColor: AppTheme.primary,
                unselectedLabelColor: Colors.grey,
                indicatorColor: AppTheme.primary,
                tabs: const [Tab(text: 'Trend'), Tab(text: 'Subject-wise')],
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : widget.embedded
              ? _buildContent()
              : TabBarView(
                  controller: _tabs,
                  children: [_buildTrendTab(), _buildSubjectTab()],
                ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: Text('Marks & Results', style: TextStyle(
            fontSize: 20, fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary)),
        ),
        _buildTrendTab(),
      ]),
    );
  }

  Widget _buildTrendTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // SGPA trend chart
        if (_results.isNotEmpty) ...[
          const _MarksSectionTitle(title: 'SGPA Trend'),
          const SizedBox(height: 12),
          _SGPALineChart(results: _results),
          const SizedBox(height: 20),
        ],

        // Results list
        const _MarksSectionTitle(title: 'Semester Results'),
        const SizedBox(height: 10),
        if (_results.isEmpty)
          const _MarksEmptyView(icon: Icons.bar_chart_outlined, title: 'No results yet')
        else
          ..._results.map((r) => _SemResultCard(result: r)),
      ]),
    );
  }

  Widget _buildSubjectTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Semester picker
        Row(children: [
          const Text('Semester: ', style: TextStyle(fontWeight: FontWeight.w600)),
          DropdownButton<int>(
            value: _selSem,
            underline: const SizedBox(),
            items: List.generate(8, (i) => DropdownMenuItem(
              value: i + 1, child: Text('Sem ${i + 1}'))),
            onChanged: (v) {
              setState(() { _selSem = v!; _loading = true; });
              _load();
            },
          ),
        ]),
        const SizedBox(height: 12),

        if (_marks.isEmpty)
          const _MarksEmptyView(
              icon: Icons.assignment_outlined,
              title: 'No marks for this semester')
        else
          ..._marks.map((m) => _MarkCard(mark: m)),
      ]),
    );
  }
}

class _SGPALineChart extends StatelessWidget {
  final List<SemesterResult> results;
  const _SGPALineChart({required this.results});

  @override
  Widget build(BuildContext context) {
    final spots = results.map((r) =>
        FlSpot(r.semester.toDouble(), r.sgpa)).toList();

    return Container(
      height: 200,
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: LineChart(LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: Colors.grey.shade100, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 32,
            getTitlesWidget: (v, _) => Text(v.toStringAsFixed(1),
                style: const TextStyle(fontSize: 10, color: Colors.grey)),
          )),
          bottomTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: (v, _) => Text('S${v.toInt()}',
                style: const TextStyle(fontSize: 10, color: Colors.grey)),
          )),
          topTitles:   const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        minY: 0, maxY: 10,
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: AppTheme.primary,
            barWidth: 3,
            dotData: FlDotData(
              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                radius: 5, color: AppTheme.primary,
                strokeWidth: 2, strokeColor: Colors.white,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.primary.withOpacity(0.08),
            ),
          ),
        ],
      )),
    );
  }
}

class _SemResultCard extends StatelessWidget {
  final SemesterResult result;
  const _SemResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final color = result.sgpa >= 7 ? AppTheme.success
        : result.sgpa >= 5 ? AppTheme.warning : AppTheme.error;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Row(children: [
        Container(
          width: 50, height: 50,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text('S${result.semester}', style: TextStyle(
            color: color, fontWeight: FontWeight.w900, fontSize: 15)),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Semester ${result.semester}', style: const TextStyle(
            fontWeight: FontWeight.w700, fontSize: 15)),
          Text(result.academicYear.isNotEmpty
              ? result.academicYear : 'Academic Year',
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${result.sgpa.toStringAsFixed(2)}', style: TextStyle(
            color: color, fontWeight: FontWeight.w900, fontSize: 20)),
          const Text('SGPA', style: TextStyle(color: Colors.grey, fontSize: 11)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: (result.result == 'Pass' ? AppTheme.success : AppTheme.error)
                  .withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(result.result, style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600,
              color: result.result == 'Pass' ? AppTheme.success : AppTheme.error)),
          ),
        ]),
      ]),
    );
  }
}

class _MarkCard extends StatelessWidget {
  final SubjectMark mark;
  const _MarkCard({required this.mark});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Row(children: [
        _GradeChip(grade: mark.grade),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(mark.subjectName, style: const TextStyle(
            fontWeight: FontWeight.w600, fontSize: 14)),
          Text('${mark.subjectCode} • ${mark.examType.toUpperCase()}',
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${mark.marks.toStringAsFixed(0)}/${mark.maxMarks.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          Text('${mark.percentage.toStringAsFixed(1)}%',
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
      ]),
    );
  }
}


// ============================================================
// MARKS SCREEN LOCAL WIDGETS
// ============================================================

class _MarksSectionTitle extends StatelessWidget {
  final String title;

  const _MarksSectionTitle({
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

class _MarksEmptyView extends StatelessWidget {
  final IconData icon;
  final String title;

  const _MarksEmptyView({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 56,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GradeChip extends StatelessWidget {
  final String grade;

  const _GradeChip({
    required this.grade,
  });

  Color _gradeColor() {
    switch (grade.toUpperCase()) {
      case 'O':
      case 'A+':
        return AppTheme.success;
      case 'A':
      case 'B+':
        return AppTheme.primary;
      case 'B':
      case 'C':
        return AppTheme.warning;
      case 'D':
      case 'E':
      case 'F':
      case 'FAIL':
        return AppTheme.error;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _gradeColor();

    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        grade.isEmpty ? '-' : grade.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 15,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
