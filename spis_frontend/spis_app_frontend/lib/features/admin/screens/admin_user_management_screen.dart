// lib/features/admin/screens/admin_user_management_screen.dart

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../services/admin_service.dart';

class AdminUserManagementScreen extends StatefulWidget {
  const AdminUserManagementScreen({super.key});

  @override
  State<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen> {
  final AdminService _service = AdminService();

  bool _loading = true;
  bool _uploadingCsv = false;
  bool _assigningProctor = false;
  bool _assigningHod = false;

  List<dynamic> _students = [];
  List<dynamic> _faculty = [];
  List<dynamic> _departments = [];

  final Set<int> _selectedStudentIds = {};
  int? _selectedProctorId;
  int? _selectedHodFacultyId;
  String? _selectedDepartmentCode;

  String _searchQuery = '';
  int? _filterSemester;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _loading = true);
    try {
      final data = await _service.getUsers();
      if (!mounted) return;
      setState(() {
        _students = (data['students'] as List?) ?? [];
        _faculty = (data['faculty'] as List?) ?? [];
        _departments = (data['departments'] as List?) ?? [];
        _selectedStudentIds.clear();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack('Failed to load users: $e', isError: true);
    }
  }

  Future<void> _pickAndUploadCsv() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (result.isEmpty) return;

      final file = result.first;
      if (file.path == null) {
        _showSnack('Unable to read selected CSV file.', isError: true);
        return;
      }

      setState(() => _uploadingCsv = true);
      final res = await _service.uploadRosterCsv(file);

      if (!mounted) return;
      _showSnack(
        res['detail']?.toString() ?? 'CSV uploaded successfully!',
      );
      await _loadUsers();
    } catch (e) {
      if (!mounted) return;
      _showSnack('CSV upload failed: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _uploadingCsv = false);
      }
    }
  }

  Future<void> _assignSelectedToProctor() async {
    if (_selectedProctorId == null) {
      _showSnack('Select a Proctor from the dropdown first.', isError: true);
      return;
    }
    if (_selectedStudentIds.isEmpty) {
      _showSnack('Select at least one student.', isError: true);
      return;
    }

    setState(() => _assigningProctor = true);
    try {
      final msg = await _service.assignProctor(
        proctorId: _selectedProctorId!,
        studentIds: _selectedStudentIds.toList(),
      );
      if (!mounted) return;
      _showSnack(msg);
      await _loadUsers();
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to assign proctor: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _assigningProctor = false);
      }
    }
  }

  Future<void> _assignHodToDepartment() async {
    if (_selectedHodFacultyId == null) {
      _showSnack('Select a faculty member first.', isError: true);
      return;
    }
    if (_selectedDepartmentCode == null) {
      _showSnack('Select a department first.', isError: true);
      return;
    }

    setState(() => _assigningHod = true);
    try {
      final msg = await _service.assignHod(
        facultyId: _selectedHodFacultyId!,
        departmentCode: _selectedDepartmentCode!,
      );
      if (!mounted) return;
      _showSnack(msg);
      await _loadUsers();
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to assign HOD: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _assigningHod = false);
      }
    }
  }

  Future<void> _toggleUserActive(int userId) async {
    try {
      final msg = await _service.controlUser(
        userId: userId,
        action: 'toggle_active',
      );
      if (!mounted) return;
      _showSnack(msg);
      await _loadUsers();
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to update account status: $e', isError: true);
    }
  }

  Future<void> _resetUserPassword(int userId, String label) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content:
            Text('Reset password for $label to their default USN / Spis@1234?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final msg = await _service.controlUser(
        userId: userId,
        action: 'reset_password',
      );
      if (!mounted) return;
      _showSnack(msg);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Password reset failed: $e', isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? AppTheme.error : AppTheme.success,
        content: Text(message),
      ),
    );
  }

  List<dynamic> get _filteredStudents {
    return _students.where((s) {
      final matchesSem =
          _filterSemester == null || s['semester'] == _filterSemester;
      final q = _searchQuery.trim().toLowerCase();
      final matchesSearch = q.isEmpty ||
          (s['name']?.toString().toLowerCase().contains(q) ?? false) ||
          (s['usn']?.toString().toLowerCase().contains(q) ?? false);
      return matchesSem && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredStudents;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppTheme.surface,
        appBar: AppBar(
          title: const Text('Admin • User & Role Management'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: _loadUsers,
            ),
            IconButton(
              tooltip: 'Logout',
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await context.read<AuthProvider>().logout();
                if (!mounted) return;
                Navigator.of(context)
                    .pushNamedAndRemoveUntil('/login', (route) => false);
              },
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Students & Proctors'),
              Tab(text: 'Faculty & HODs'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  // ═════════════════════════════════════════════
                  // TOP CARD — BULK CSV UPLOAD
                  // ═════════════════════════════════════════════
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE8EAED)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.upload_file,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Bulk CSV Roster Upload',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Columns: role, usn, name, email, department, semester, section',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _uploadingCsv ? null : _pickAndUploadCsv,
                            icon: _uploadingCsv
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.file_upload_outlined,
                                    size: 18),
                            label:
                                Text(_uploadingCsv ? 'Uploading' : 'Upload CSV'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ═════════════════════════════════════════════
                  // TAB VIEWS
                  // ═════════════════════════════════════════════
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildStudentsTab(filtered),
                        _buildFacultyTab(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildStudentsTab(List<dynamic> filtered) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      initialValue: _selectedProctorId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Proctor',
                        border: OutlineInputBorder(),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: _faculty.map((f) {
                        final id = int.parse(f['id'].toString());
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text(
                            '${f['name']} (${f['department']})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) =>
                          setState(() => _selectedProctorId = val),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed:
                        _assigningProctor ? null : _assignSelectedToProctor,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 14),
                    ),
                    child: _assigningProctor
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text('Assign (${_selectedStudentIds.length})'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search USN or name...',
                        prefixIcon: Icon(Icons.search, size: 20),
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: _filterSemester,
                      decoration: const InputDecoration(
                        labelText: 'Sem',
                        border: OutlineInputBorder(),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('All'),
                        ),
                        ...List.generate(
                          8,
                          (i) => DropdownMenuItem<int?>(
                            value: i + 1,
                            child: Text('Sem ${i + 1}'),
                          ),
                        ),
                      ],
                      onChanged: (val) => setState(() => _filterSemester = val),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadUsers,
            child: filtered.isEmpty
                ? const Center(
                    child: Text(
                      'No students found. Upload a CSV to add students.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final s = filtered[index];
                      final int id = int.parse(s['id'].toString());
                      final bool isSelected = _selectedStudentIds.contains(id);
                      final bool isActive = s['is_active'] == true;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: CheckboxListTile(
                          value: isSelected,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (checked) {
                            setState(() {
                              if (checked == true) {
                                _selectedStudentIds.add(id);
                              } else {
                                _selectedStudentIds.remove(id);
                              }
                            });
                          },
                          title: Text(
                            '${s['usn']} • ${s['name']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            'Sem ${s['semester']} Sec ${s['section']} • Proctor: ${s['proctor_name']}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          secondary: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Reset Password',
                                icon: const Icon(Icons.lock_reset, size: 20),
                                onPressed: () =>
                                    _resetUserPassword(id, s['usn'].toString()),
                              ),
                              Switch(
                                value: isActive,
                                onChanged: (_) => _toggleUserActive(id),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildFacultyTab() {
    return Column(
      children: [
        // ═════════════════════════════════════════════
        // ASSIGN HOD TO DEPARTMENT BAR
        // ═════════════════════════════════════════════
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<int>(
                  initialValue: _selectedHodFacultyId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Faculty',
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: _faculty.map((f) {
                    final id = int.parse(f['id'].toString());
                    return DropdownMenuItem<int>(
                      value: id,
                      child: Text(
                        f['name']?.toString() ?? '',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) =>
                      setState(() => _selectedHodFacultyId = val),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedDepartmentCode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Dept',
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: _departments.map((d) {
                    final code = d['code'].toString();
                    return DropdownMenuItem<String>(
                      value: code,
                      child: Text(code),
                    );
                  }).toList(),
                  onChanged: (val) =>
                      setState(() => _selectedDepartmentCode = val),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _assigningHod ? null : _assignHodToDepartment,
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
                child: _assigningHod
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Set HOD'),
              ),
            ],
          ),
        ),

        // ═════════════════════════════════════════════
        // FACULTY & HOD LIST
        // ═════════════════════════════════════════════
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadUsers,
            child: _faculty.isEmpty
                ? const Center(child: Text('No faculty accounts found.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _faculty.length,
                    itemBuilder: (context, index) {
                      final f = _faculty[index];
                      final int id = int.parse(f['id'].toString());
                      final bool isActive = f['is_active'] == true;
                      final bool isHod =
                          f['role']?.toString().toLowerCase() == 'hod';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  f['name']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isHod) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.primary.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'HOD',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            '${f['role'].toString().toUpperCase()} • ${f['department']} • ${f['email']}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Reset Password',
                                icon: const Icon(Icons.lock_reset, size: 20),
                                onPressed: () => _resetUserPassword(
                                    id, f['name'].toString()),
                              ),
                              Switch(
                                value: isActive,
                                onChanged: (_) => _toggleUserActive(id),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}