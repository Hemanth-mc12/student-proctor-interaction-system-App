// lib/features/professor/screens/professor_marks_screen.dart

import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

import '../services/professor_service.dart';

class ProfessorMarksScreen extends StatefulWidget {
  final int subjectId;
  final String subjectName;
  final String subjectCode;
  final String section;
  final int semester;

  const ProfessorMarksScreen({
    super.key,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.section,
    required this.semester,
  });

  @override
  State<ProfessorMarksScreen> createState() => _ProfessorMarksScreenState();
}

class _ProfessorMarksScreenState extends State<ProfessorMarksScreen> {
  final ProfessorService _service = ProfessorService();

  List _students = [];

  final Map<int, TextEditingController> _ia1Controllers = {};
  final Map<int, TextEditingController> _ia2Controllers = {};
  final Map<int, TextEditingController> _asgn1Controllers = {};
  final Map<int, TextEditingController> _asgn2Controllers = {};
  final Map<int, TextEditingController> _labControllers = {};
  final Map<int, TextEditingController> _externalControllers = {};

  bool _hasLab = false;
  bool _loading = true;
  bool _saving = false;
  bool _exporting = false;

  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMarks();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  // ============================================================
  // DISPOSE CONTROLLERS
  // ============================================================

  void _disposeControllers() {
    for (final c in _ia1Controllers.values) {
      c.dispose();
    }
    for (final c in _ia2Controllers.values) {
      c.dispose();
    }
    for (final c in _asgn1Controllers.values) {
      c.dispose();
    }
    for (final c in _asgn2Controllers.values) {
      c.dispose();
    }
    for (final c in _labControllers.values) {
      c.dispose();
    }
    for (final c in _externalControllers.values) {
      c.dispose();
    }

    _ia1Controllers.clear();
    _ia2Controllers.clear();
    _asgn1Controllers.clear();
    _asgn2Controllers.clear();
    _labControllers.clear();
    _externalControllers.clear();
  }

  // ============================================================
  // POPULATE STATE FROM BACKEND PAYLOAD
  // ============================================================

  void _applySheetPayload(Map<String, dynamic> payload) {
    final subjectInfo = payload['subject'];
    if (subjectInfo is Map && subjectInfo['has_lab'] != null) {
      _hasLab = subjectInfo['has_lab'] == true;
    }

    final rawStudents =
        payload['students'] is List ? payload['students'] as List : [];

    final List result = [];

    for (final item in rawStudents) {
      if (item is! Map) continue;
      final student = Map<String, dynamic>.from(item);

      final studentIdValue =
          student['student_id'] ?? student['id'] ?? student['user_id'];
      final studentId = int.tryParse(studentIdValue?.toString() ?? '') ?? 0;
      if (studentId == 0) continue;

      student['student_id'] = studentId;
      result.add(student);
    }

    _disposeControllers();

    for (final item in result) {
      final student = item as Map<String, dynamic>;
      final id = student['student_id'] as int;

      _ia1Controllers[id] = TextEditingController(
        text: _numberText(student['ia1']),
      );
      _ia2Controllers[id] = TextEditingController(
        text: _numberText(student['ia2']),
      );

      final a1Val = student['assignment1'] ?? student['assignment'];
      final a2Val = student['assignment2'] ?? student['assignment'];

      _asgn1Controllers[id] = TextEditingController(
        text: _numberText(a1Val),
      );
      _asgn2Controllers[id] = TextEditingController(
        text: _numberText(a2Val),
      );
      _labControllers[id] = TextEditingController(
        text: _numberText(student['lab_marks']),
      );

      dynamic extRaw = student['external_raw'];
      if (extRaw == null &&
          student['external'] != null &&
          (double.tryParse(student['external'].toString()) ?? 0) > 0) {
        extRaw = (double.tryParse(student['external'].toString()) ?? 0) * 2;
      }

      _externalControllers[id] = TextEditingController(
        text: _numberText(extRaw),
      );
    }

    setState(() {
      _students = result;
      _loading = false;
      _error = null;
    });
  }

  // ============================================================
  // LOAD MARKS
  // ============================================================

  Future<void> _loadMarks() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final payload = await _service.getProfessorMarks(widget.subjectId);
      if (!mounted) return;
      _applySheetPayload(payload);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // ============================================================
  // NUMBER HELPERS
  // ============================================================

  String _numberText(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return '';
    }
    final number = double.tryParse(value.toString());
    if (number == null) return '';
    if (number == number.toInt()) {
      return number.toInt().toString();
    }
    return number.toString();
  }

  double _value(TextEditingController? controller) {
    if (controller == null) return 0;
    return double.tryParse(controller.text.trim()) ?? 0;
  }

  double? _nullableValue(TextEditingController? controller) {
    if (controller == null) return null;
    final raw = controller.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  // ============================================================
  // VTU LIVE CALCULATIONS (WITH 2-ASSIGNMENT AVERAGE)
  // ============================================================

  double _calcIaScaled(int id) {
    final ia1 = _value(_ia1Controllers[id]).clamp(0.0, 40.0);
    final ia2 = _value(_ia2Controllers[id]).clamp(0.0, 40.0);
    final sum = ia1 + ia2;
    return _hasLab ? (sum / 80.0) * 15.0 : (sum / 80.0) * 25.0;
  }

  double _calcAsgnAvg(int id) {
    final maxAsgn = _hasLab ? 10.0 : 25.0;
    final a1 = _value(_asgn1Controllers[id]).clamp(0.0, maxAsgn);
    final a2 = _value(_asgn2Controllers[id]).clamp(0.0, maxAsgn);
    return (a1 + a2) / 2.0;
  }

  int _calcCieTotal(int id) {
    final iaScaled = _calcIaScaled(id);
    final asgnAvg = _calcAsgnAvg(id);
    if (_hasLab) {
      final lab = _value(_labControllers[id]).clamp(0.0, 25.0);
      return min(50, (iaScaled + asgnAvg + lab).ceil());
    } else {
      return min(50, (iaScaled + asgnAvg).ceil());
    }
  }

  int? _calcSeeScaled(int id) {
    final raw = _nullableValue(_externalControllers[id]);
    if (raw == null) return null;
    return (raw.clamp(0.0, 100.0) / 2.0).ceil();
  }

  int? _calcGrandTotal(int id) {
    final seeScaled = _calcSeeScaled(id);
    if (seeScaled == null) return null;
    return min(100, _calcCieTotal(id) + seeScaled);
  }

  String _calcGrade(int id) {
    final rawSee = _nullableValue(_externalControllers[id]);
    final total = _calcGrandTotal(id);
    if (rawSee == null || total == null) return '-';

    final cie = _calcCieTotal(id);
    if (cie < 20 || rawSee < 35 || total < 40) return 'F';
    if (total >= 90) return 'O';
    if (total >= 80) return 'A+';
    if (total >= 70) return 'A';
    if (total >= 60) return 'B+';
    if (total >= 55) return 'B';
    if (total >= 50) return 'C';
    return 'P';
  }

  String _calcResultStatus(int id) {
    final cie = _calcCieTotal(id);
    final rawSee = _nullableValue(_externalControllers[id]);
    final total = _calcGrandTotal(id);

    if (rawSee == null || total == null) {
      return cie >= 20 ? 'ELIGIBLE' : 'SHORTAGE';
    }
    if (cie < 20 || rawSee < 35 || total < 40) {
      return 'FAIL';
    }
    return 'PASS';
  }

  // ============================================================
  // UPDATE / SAVE MARKS
  // ============================================================

  Future<void> _saveMarks() async {
    if (_students.isEmpty) {
      _showMessage('No students found.', error: true);
      return;
    }

    final maxAsgn = _hasLab ? 10.0 : 25.0;

    for (final item in _students) {
      final student = item as Map<String, dynamic>;
      final id = student['student_id'] as int;
      final usn = _studentUSN(student);

      final ia1 = _value(_ia1Controllers[id]);
      final ia2 = _value(_ia2Controllers[id]);
      final asgn1 = _value(_asgn1Controllers[id]);
      final asgn2 = _value(_asgn2Controllers[id]);
      final lab = _value(_labControllers[id]);
      final extRaw = _nullableValue(_externalControllers[id]);

      if (ia1 < 0 || ia1 > 40) {
        _showMessage('$usn: IA1 must be between 0 and 40.', error: true);
        return;
      }
      if (ia2 < 0 || ia2 > 40) {
        _showMessage('$usn: IA2 must be between 0 and 40.', error: true);
        return;
      }
      if (asgn1 < 0 || asgn1 > maxAsgn) {
        _showMessage(
          '$usn: Assignment 1 must be between 0 and ${maxAsgn.toInt()}.',
          error: true,
        );
        return;
      }
      if (asgn2 < 0 || asgn2 > maxAsgn) {
        _showMessage(
          '$usn: Assignment 2 must be between 0 and ${maxAsgn.toInt()}.',
          error: true,
        );
        return;
      }
      if (_hasLab && (lab < 0 || lab > 25)) {
        _showMessage('$usn: Lab marks must be between 0 and 25.', error: true);
        return;
      }
      if (extRaw != null && (extRaw < 0 || extRaw > 100)) {
        _showMessage('$usn: External SEE must be between 0 and 100.', error: true);
        return;
      }
    }

    setState(() => _saving = true);

    try {
      final List<JsonMap> entries = [];

      for (final item in _students) {
        final student = item as Map<String, dynamic>;
        final id = student['student_id'] as int;
        final extRaw = _nullableValue(_externalControllers[id]);

        entries.add({
          'student_id': id,
          'ia1': _value(_ia1Controllers[id]),
          'ia2': _value(_ia2Controllers[id]),
          'assignment1': _value(_asgn1Controllers[id]),
          'assignment2': _value(_asgn2Controllers[id]),
          'assignment': _calcAsgnAvg(id),
          'lab_marks': _hasLab ? _value(_labControllers[id]) : 0,
          'external_raw': extRaw,
        });
      }

      final updatedPayload = await _service.saveProfessorMarks(
        subjectId: widget.subjectId,
        hasLab: _hasLab,
        entries: entries,
      );

      if (!mounted) return;

      if (updatedPayload['students'] is List) {
        _applySheetPayload(updatedPayload);
      } else {
        await _loadMarks();
      }

      _showMessage('VTU marks updated and saved successfully.');
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ============================================================
  // EXPORT & OPEN CSV DIRECTLY ON PHONE
  // ============================================================

  // ============================================================
  // EXPORT & OPEN CSV DIRECTLY ON PHONE
  // ============================================================

  Future<void> _exportCsv() async {
    setState(() => _exporting = true);
    try {
      final csvContent =
          await _service.exportProfessorMarksCsv(widget.subjectId);

      if (csvContent.trim().isEmpty) {
        throw Exception('Received empty CSV file.');
      }

      final fileName =
          '${widget.subjectCode}_Sem${widget.semester}_${widget.section}_Marks.csv';

      final tempDir = await getTemporaryDirectory();
      final csvFile = File('${tempDir.path}/$fileName');
      await csvFile.create(recursive: true);
      await csvFile.writeAsString(csvContent);

      await Clipboard.setData(ClipboardData(text: csvContent));

      final result = await OpenFile.open(csvFile.path, type: 'text/csv');

      if (!mounted) return;
      if (result.type == ResultType.done) {
        _showMessage('Opened $fileName (also copied to clipboard).');
      } else {
        _showMessage(
          'CSV copied to clipboard! (${result.message})',
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  // ============================================================
  // VIEW SUMMARY SHEET MODAL
  // ============================================================

  void _showViewMarksSheet() {
    int passCount = 0;
    int failCount = 0;
    int pendingCount = 0;

    for (final item in _students) {
      final student = item as Map<String, dynamic>;
      final id = student['student_id'] as int;
      final status = _calcResultStatus(id);
      if (status == 'PASS') {
        passCount++;
      } else if (status == 'FAIL' || status == 'SHORTAGE') {
        failCount++;
      } else {
        pendingCount++;
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${widget.subjectCode} — VTU Marks Sheet',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Total: ${_students.length}  •  Pass: $passCount  •  Fail/Shortage: $failCount  •  Eligible: $pendingCount',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.all(14),
                    itemCount: _students.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final student = _students[index] as Map<String, dynamic>;
                      final id = student['student_id'] as int;
                      final asgnAvg = _calcAsgnAvg(id);
                      final cie = _calcCieTotal(id);
                      final seeScaled = _calcSeeScaled(id);
                      final total = _calcGrandTotal(id);
                      final grade = _calcGrade(id);
                      final status = _calcResultStatus(id);

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _studentUSN(student),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    _studentName(student),
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Asgn Avg: ${asgnAvg.toStringAsFixed(1)}  •  CIE: $cie/50  •  SEE: ${seeScaled ?? '-'}/50  •  Total: ${total ?? '-'}/100',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Grade: $grade',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: grade == 'F'
                                        ? Colors.red
                                        : Colors.indigo,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _statusBadge(status),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _exporting
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _exportCsv();
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text(
                          'EXPORT & OPEN CSV FILE',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message.replaceFirst('Exception: ', '')),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'VTU Marks Entry',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: (_loading || _exporting || _students.isEmpty)
                ? null
                : _exportCsv,
            tooltip: 'Open / Export CSV',
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_rounded),
          ),
          IconButton(
            onPressed: _loading ? null : _loadMarks,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : _buildBody(),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 50),
            const SizedBox(height: 15),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: _loadMarks,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    final maxAsgn = _hasLab ? 10.0 : 25.0;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          color: Colors.white,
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
                          widget.subjectName,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${widget.subjectCode} • Sem ${widget.semester} • Sec ${widget.section}',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _hasLab
                          ? Colors.indigo.shade50
                          : Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _hasLab
                            ? Colors.indigo.shade200
                            : Colors.teal.shade200,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _hasLab ? 'Lab (IPCC)' : 'Pure Theory',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: _hasLab
                                ? Colors.indigo.shade900
                                : Colors.teal.shade900,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Switch.adaptive(
                          value: _hasLab,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (val) {
                            setState(() => _hasLab = val);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _hasLab
                      ? 'VTU IPCC: (IA1+IA2)/80×15 + Avg(Asgn1,2 /10) + Lab(25) = 50 CIE'
                      : 'VTU Theory: (IA1+IA2)/80×25 + Avg(Asgn1,2 /25) = 50 CIE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.blue.shade900,
                  ),
                ),
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        Expanded(
          child: _students.isEmpty
              ? const Center(
                  child: Text('No students found for this subject.'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(
                        Colors.blue.shade50,
                      ),
                      columnSpacing: 14,
                      columns: [
                        const DataColumn(label: Text('USN')),
                        const DataColumn(label: Text('Student Name')),
                        const DataColumn(label: Text('IA-1\n(40)')),
                        const DataColumn(label: Text('IA-2\n(40)')),
                        DataColumn(
                          label: Text(
                            _hasLab ? 'IA Scaled\n(15)' : 'IA Scaled\n(25)',
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Asgn-1\n(${maxAsgn.toInt()})',
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Asgn-2\n(${maxAsgn.toInt()})',
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Asgn Avg\n(${maxAsgn.toInt()})',
                          ),
                        ),
                        if (_hasLab)
                          const DataColumn(label: Text('Lab\n(25)')),
                        const DataColumn(label: Text('CIE\n(50)')),
                        const DataColumn(label: Text('SEE\n(100)')),
                        const DataColumn(label: Text('SEE\n(50)')),
                        const DataColumn(label: Text('Total\n(100)')),
                        const DataColumn(label: Text('Grade')),
                        const DataColumn(label: Text('Status')),
                      ],
                      rows: _students.map((item) {
                        final student = item as Map<String, dynamic>;
                        final id = student['student_id'] as int;
                        final cie = _calcCieTotal(id);
                        final iaScaled = _calcIaScaled(id);
                        final asgnAvg = _calcAsgnAvg(id);
                        final seeScaled = _calcSeeScaled(id);
                        final grandTotal = _calcGrandTotal(id);
                        final grade = _calcGrade(id);
                        final statusText = _calcResultStatus(id);

                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                _studentUSN(student),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              SizedBox(
                                width: 150,
                                child: Text(
                                  _studentName(student),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(
                              _markField(_ia1Controllers[id], max: 40),
                            ),
                            DataCell(
                              _markField(_ia2Controllers[id], max: 40),
                            ),
                            DataCell(
                              Text(
                                iaScaled.toStringAsFixed(1),
                                style: TextStyle(
                                  color: Colors.grey.shade800,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            DataCell(
                              _markField(
                                _asgn1Controllers[id],
                                max: maxAsgn,
                              ),
                            ),
                            DataCell(
                              _markField(
                                _asgn2Controllers[id],
                                max: maxAsgn,
                              ),
                            ),
                            DataCell(
                              Text(
                                asgnAvg.toStringAsFixed(1),
                                style: TextStyle(
                                  color: Colors.indigo.shade800,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (_hasLab)
                              DataCell(
                                _markField(_labControllers[id], max: 25),
                              ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: cie >= 20
                                      ? Colors.green.shade50
                                      : Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '$cie / 50',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: cie >= 20
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              _markField(
                                _externalControllers[id],
                                max: 100,
                              ),
                            ),
                            DataCell(
                              Text(
                                seeScaled != null ? '$seeScaled' : '-',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                grandTotal != null ? '$grandTotal' : '-',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                grade,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: grade == 'F'
                                      ? Colors.red
                                      : Colors.indigo,
                                ),
                              ),
                            ),
                            DataCell(_statusBadge(statusText)),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
        ),

        // ------------------------------------------------------
        // BOTTOM ACTION BAR: VIEW & UPDATE MARKS BUTTONS
        // ------------------------------------------------------
        SafeArea(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _students.isEmpty ? null : _showViewMarksSheet,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blue.shade800,
                        side: BorderSide(color: Colors.blue.shade700, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text(
                        'VIEW',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _saveMarks,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: Text(
                        _saving ? 'UPDATING...' : 'UPDATE MARKS',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  String _studentUSN(Map<String, dynamic> student) {
    return student['usn']?.toString() ??
        student['student_usn']?.toString() ??
        student['username']?.toString() ??
        '-';
  }

  String _studentName(Map<String, dynamic> student) {
    return student['student_name']?.toString() ??
        student['full_name']?.toString() ??
        student['name']?.toString() ??
        '-';
  }

  Widget _markField(
    TextEditingController? controller, {
    required double max,
  }) {
    return SizedBox(
      width: 68,
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          hintText: '0-${max.toInt()}',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color bg;
    Color fg;

    switch (status) {
      case 'PASS':
      case 'ELIGIBLE':
        bg = Colors.green.shade100;
        fg = Colors.green.shade900;
        break;
      case 'FAIL':
      case 'SHORTAGE':
        bg = Colors.red.shade100;
        fg = Colors.red.shade900;
        break;
      default:
        bg = Colors.grey.shade200;
        fg = Colors.grey.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 11,
          color: fg,
        ),
      ),
    );
  }
}