// lib/features/professor/screens/professor_attendance_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/utils/location_service.dart';
import '../services/professor_service.dart';


class ProfessorAttendanceScreen extends StatefulWidget {
  final int subjectId;
  final String subjectName;
  final String subjectCode;
  final String section;
  final int semester;

  const ProfessorAttendanceScreen({
    super.key,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.section,
    required this.semester,
  });

  @override
  State<ProfessorAttendanceScreen> createState() =>
      _ProfessorAttendanceScreenState();
}

class _ProfessorAttendanceScreenState
    extends State<ProfessorAttendanceScreen> {
  final ProfessorService _service = ProfessorService();

  List<dynamic> _students = [];
  final Map<int, String> _status = {};
  final Map<int, TextEditingController> _remarks = {};

  bool _loading = true;
  bool _saving = false;

  String? _error;

  DateTime _selectedDate = DateTime.now();
  int _selectedHour = 1;

  bool _geoActive = false;
  bool _geoLoading = false;
  final int _geoRadius = 50;
  Timer? _geoPollTimer;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  @override
  void dispose() {
    _geoPollTimer?.cancel();
    for (final controller in _remarks.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadStudents() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final students = await _service.getSubjectStudents(
        widget.subjectId,
      );

      if (!mounted) return;

      for (final student in students) {
        final id = int.tryParse(student['id'].toString());
        if (id == null) continue;

        _status[id] = 'present';
        _remarks[id] = TextEditingController();
      }

      setState(() {
        _students = students;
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

  void _startGeoPolling() {
    _geoPollTimer?.cancel();
    _geoPollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!_geoActive || !mounted) return;
      final date =
          '${_selectedDate.year}-'
          '${_selectedDate.month.toString().padLeft(2, '0')}-'
          '${_selectedDate.day.toString().padLeft(2, '0')}';

      final records = await _service.getSessionAttendanceRecords(
        subjectId: widget.subjectId,
        date: date,
        hour: _selectedHour,
      );

      if (!mounted || records.isEmpty) return;

      setState(() {
        for (final rec in records) {
          final id = int.tryParse(rec['student_id'].toString());
          if (id != null && rec['status'] != null) {
            _status[id] = rec['status'].toString();
          }
        }
      });
    });
  }

  Future<void> _toggleGeoSession() async {
    setState(() => _geoLoading = true);

    try {
      final date =
          '${_selectedDate.year}-'
          '${_selectedDate.month.toString().padLeft(2, '0')}-'
          '${_selectedDate.day.toString().padLeft(2, '0')}';

      if (!_geoActive) {
        final pos = await LocationService.getCurrentVerifiedPosition();
        final res = await _service.toggleGeoAttendanceSession(
          subjectId: widget.subjectId,
          action: 'open',
          date: date,
          hour: _selectedHour,
          latitude: pos.latitude,
          longitude: pos.longitude,
          radiusMeters: _geoRadius,
          durationMinutes: 10,
        );

        if (!mounted) return;
        setState(() {
          _geoActive = true;
          for (final student in _students) {
            final id = int.tryParse(student['id'].toString());
            if (id != null) {
              _status[id] = 'absent';
            }
          }
        });
        _startGeoPolling();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['detail']?.toString() ?? 'Geo check-in opened!',
            ),
          ),
        );
      } else {
        await _service.toggleGeoAttendanceSession(
          subjectId: widget.subjectId,
          action: 'close',
          date: date,
          hour: _selectedHour,
        );

        _geoPollTimer?.cancel();
        if (!mounted) return;
        setState(() => _geoActive = false);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Geo check-in closed.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _geoLoading = false);
      }
    }
  }

  Future<void> _saveAttendance() async {
    if (_students.isEmpty) return;

    setState(() {
      _saving = true;
    });

    try {
      final date =
          '${_selectedDate.year}-'
          '${_selectedDate.month.toString().padLeft(2, '0')}-'
          '${_selectedDate.day.toString().padLeft(2, '0')}';

      // First create or fetch session
      final session = await _service.createAttendanceSession(
        subjectId: widget.subjectId,
        date: date,
        hour: _selectedHour,
      );

      final sessionId = int.parse(session['id'].toString());

      final records = <dynamic>[];

      for (final student in _students) {
        final studentId = int.parse(student['id'].toString());

        records.add({
          'student_id': studentId,
          'status': _status[studentId] ?? 'present',
          'remark': _remarks[studentId]?.text ?? '',
        });
      }

      await _service.saveBulkAttendance(
        sessionId: sessionId,
        records: records.cast(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Attendance saved successfully.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Take Attendance'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 15),
                      ElevatedButton(
                        onPressed: _loadStudents,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        // =====================================================
        // SUBJECT HEADER & GEO-FENCE CONTROL
        // =====================================================
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.subjectName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${widget.subjectCode} • '
                'Semester ${widget.semester} • '
                'Section ${widget.section}',
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _selectDate,
                      child: Text(
                        '${_selectedDate.day}/'
                        '${_selectedDate.month}/'
                        '${_selectedDate.year}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _selectedHour,
                      decoration: const InputDecoration(
                        labelText: 'Hour',
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(
                        8,
                        (index) {
                          final hour = index + 1;
                          return DropdownMenuItem(
                            value: hour,
                            child: Text('Hour $hour'),
                          );
                        },
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          _geoPollTimer?.cancel();
                          setState(() {
                            _selectedHour = value;
                            _geoActive = false;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _geoActive
                      ? Colors.green.withValues(alpha: 0.1)
                      : Colors.blue.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _geoActive ? Colors.green : Colors.blue.shade200,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _geoActive
                          ? Icons.gps_fixed
                          : Icons.location_on_outlined,
                      color: _geoActive ? Colors.green : Colors.blue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _geoActive
                                ? 'Geo-Fence Live (${_geoRadius}m)'
                                : 'Geo-Fenced Self Check-In',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            _geoActive
                                ? 'Students in classroom are marked Present automatically via GPS'
                                : 'Capture classroom GPS for 10-min student check-in',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _geoLoading ? null : _toggleGeoSession,
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            _geoActive ? Colors.red : Colors.blue,
                        foregroundColor: Colors.white,
                      ),
                      child: _geoLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_geoActive ? 'Stop' : 'Start GPS'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // =====================================================
        // STUDENT LIST
        // =====================================================
        Expanded(
          child: _students.isEmpty
              ? const Center(
                  child: Text('No students found.'),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _students.length,
                  itemBuilder: (context, index) {
                    return _buildStudentCard(_students[index]);
                  },
                ),
        ),

        // =====================================================
        // SAVE BUTTON (MANUAL MODE ONLY)
        // =====================================================
        if (!_geoActive)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _saveAttendance,
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('SAVE ATTENDANCE'),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStudentCard(dynamic student) {
    final studentId = int.parse(student['id'].toString());
    final usn = student['usn']?.toString() ?? '';
    final name = student['name']?.toString() ?? '';
    final currentStatus = _status[studentId] ?? 'present';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              usn,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 3),
            Text(name),
            const SizedBox(height: 12),
            if (_geoActive) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: (currentStatus == 'present'
                          ? Colors.green
                          : Colors.red)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  currentStatus == 'present'
                      ? '✓ Present (GPS Verified)'
                      : 'Absent (Waiting for GPS)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: currentStatus == 'present'
                        ? Colors.green
                        : Colors.red,
                  ),
                ),
              ),
            ] else ...[
              Wrap(
                spacing: 6,
                children: [
                  _statusButton(
                    studentId,
                    'present',
                    'Present',
                    Colors.green,
                    currentStatus,
                  ),
                  _statusButton(
                    studentId,
                    'absent',
                    'Absent',
                    Colors.red,
                    currentStatus,
                  ),
                  _statusButton(
                    studentId,
                    'late',
                    'Late',
                    Colors.orange,
                    currentStatus,
                  ),
                  _statusButton(
                    studentId,
                    'od',
                    'OD',
                    Colors.blue,
                    currentStatus,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _remarks[studentId],
                decoration: const InputDecoration(
                  labelText: 'Remark',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusButton(
    int studentId,
    String value,
    String label,
    Color color,
    String current,
  ) {
    final selected = current == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: color.withValues(alpha: 0.20),
      onSelected: (_) {
        setState(() {
          _status[studentId] = value;
        });
      },
    );
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (date != null) {
      _geoPollTimer?.cancel();
      setState(() {
        _selectedDate = date;
        _geoActive = false;
      });
    }
  }
}