// lib/features/profile/screens/profile_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  StudentProfile? _studentProfile;
  bool _loading = false;

  @override
  void initState() {
    super.initState();

    final user = context.read<AuthProvider>().user;

    if (user?.role == 'student') {
      _loadStudentProfile();
    }
  }

  Future<void> _loadStudentProfile() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
    });

    try {
      final response =
          await ApiClient().dio.get('/students/profile/');

      if (!mounted) return;

      setState(() {
        _studentProfile = StudentProfile.fromJson(response.data);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Sign Out?'),
          content: const Text(
            'Are you sure you want to sign out?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Sign Out'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true || !mounted) return;

    await context.read<AuthProvider>().logout();

    if (!mounted) return;

    Navigator.of(context).pushNamedAndRemoveUntil(
      '/login',
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('User information not available'),
        ),
      );
    }

    final roleColor = AppTheme.roleColor(user.role);

    return Scaffold(
      backgroundColor: AppTheme.surface,

      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
      ),

      body: RefreshIndicator(
        onRefresh: () async {
          if (user.role == 'student') {
            await _loadStudentProfile();
          }
        },

        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),

          padding: const EdgeInsets.all(20),

          child: Column(
            children: [
              // ============================================================
              // PROFILE CARD
              // ============================================================

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),

                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          _ProfileAvatar(
                            initials: user.initials,
                            color: roleColor,
                            size: 80,
                            imageUrl: user.profilePicUrl,
                          ),

                          Container(
                            decoration: BoxDecoration(
                              color: roleColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                            ),
                            padding: const EdgeInsets.all(5),

                            child: const Icon(
                              Icons.edit,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      Text(
                        user.fullName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 4),

                      Text(
                        user.email,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 12),

                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _RoleBadge(
                            role: user.role,
                          ),

                          if (user.departmentName != null &&
                              user.departmentName!.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),

                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(
                                  alpha: 0.10,
                                ),
                                borderRadius:
                                    BorderRadius.circular(20),
                              ),

                              child: Text(
                                user.departmentName!,
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ============================================================
              // LOADING
              // ============================================================

              if (_loading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: LinearProgressIndicator(),
                ),

              // ============================================================
              // STUDENT ACADEMIC DETAILS
              // ============================================================

              if (user.role == 'student' &&
                  _studentProfile != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        const Text(
                          'Academic Details',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: AppTheme.textPrimary,
                          ),
                        ),

                        const SizedBox(height: 14),

                        Row(
                          children: [
                            Expanded(
                              child: _StatBox(
                                label: 'CGPA',
                                value: _studentProfile!.cgpa
                                    .toStringAsFixed(2),
                                color: AppTheme.primary,
                              ),
                            ),

                            const SizedBox(width: 10),

                            Expanded(
                              child: _StatBox(
                                label: 'Semester',
                                value:
                                    '${_studentProfile!.semester}',
                                color:
                                    AppTheme.proctorColor,
                              ),
                            ),

                            const SizedBox(width: 10),

                            Expanded(
                              child: _StatBox(
                                label: 'Batch',
                                value:
                                    '${_studentProfile!.batchYear}',
                                color: AppTheme.success,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        const Divider(height: 1),

                        const SizedBox(height: 14),

                        _ProfileRow(
                          Icons.badge_outlined,
                          'Roll No',
                          _studentProfile!.rollNumber,
                        ),

                        _ProfileRow(
                          Icons.numbers_outlined,
                          'USN',
                          _studentProfile!.usn,
                        ),

                        _ProfileRow(
                          Icons.group_outlined,
                          'Section',
                          _studentProfile!.section,
                        ),

                        if (_studentProfile!.gender?.isNotEmpty ==
                            true)
                          _ProfileRow(
                            Icons.person_outline,
                            'Gender',
                            _studentProfile!.gender!,
                          ),

                        if (_studentProfile!
                                .bloodGroup
                                ?.isNotEmpty ==
                            true)
                          _ProfileRow(
                            Icons.bloodtype_outlined,
                            'Blood Group',
                            _studentProfile!.bloodGroup!,
                          ),

                        if (_studentProfile!
                                .address
                                ?.isNotEmpty ==
                            true)
                          _ProfileRow(
                            Icons.location_on_outlined,
                            'Address',
                            _studentProfile!.address!,
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // ==========================================================
                // PARENT INFORMATION
                // ==========================================================

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        const Text(
                          'Parent / Guardian',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: AppTheme.textPrimary,
                          ),
                        ),

                        const SizedBox(height: 14),

                        _ProfileRow(
                          Icons.family_restroom_outlined,
                          'Name',
                          _studentProfile!.parentName,
                        ),

                        _ProfileRow(
                          Icons.phone_outlined,
                          'Phone',
                          _studentProfile!.parentPhone,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
              ],

              // ============================================================
              // ACCOUNT DETAILS
              // ============================================================

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),

                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      const Text(
                        'Account',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: AppTheme.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 14),

                      _ProfileRow(
                        Icons.person_outline,
                        'Username',
                        user.username,
                      ),

                      _ProfileRow(
                        Icons.email_outlined,
                        'Email',
                        user.email,
                      ),

                      if (user.phone?.isNotEmpty == true)
                        _ProfileRow(
                          Icons.phone_outlined,
                          'Phone',
                          user.phone!,
                        ),

                      if (user.employeeId?.isNotEmpty == true)
                        _ProfileRow(
                          Icons.badge_outlined,
                          'Employee ID',
                          user.employeeId!,
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ============================================================
              // SETTINGS
              // ============================================================

              Card(
                child: Column(
                  children: [
                    _MenuTile(
                      Icons.lock_outline,
                      'Change Password',
                      onTap: () {},
                    ),

                    _MenuTile(
                      Icons.notifications_outlined,
                      'Notifications',
                      onTap: () {},
                    ),

                    _MenuTile(
                      Icons.info_outline_rounded,
                      'About SPIS v2.0',
                      onTap: () {},
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ============================================================
              // LOGOUT BUTTON
              // ============================================================

              _ProfilePrimaryButton(
                label: 'Sign Out',
                icon: Icons.logout_rounded,
                color: AppTheme.error,
                onPressed: _logout,
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================================================
// PROFILE AVATAR
// ==========================================================================

class _ProfileAvatar extends StatelessWidget {
  final String initials;
  final Color color;
  final double size;
  final String? imageUrl;

  const _ProfileAvatar({
    required this.initials,
    required this.color,
    required this.size,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage =
        imageUrl != null && imageUrl!.trim().isNotEmpty;

    return Container(
      width: size,
      height: size,

      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.12),

        image: hasImage
            ? DecorationImage(
                image: NetworkImage(imageUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),

      alignment: Alignment.center,

      child: hasImage
          ? null
          : Text(
              initials.isEmpty
                  ? '?'
                  : initials.toUpperCase(),
              style: TextStyle(
                color: color,
                fontSize: size * 0.30,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}

// ==========================================================================
// ROLE BADGE
// ==========================================================================

class _RoleBadge extends StatelessWidget {
  final String role;

  const _RoleBadge({
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.roleColor(role);

    final label = role.isEmpty
        ? 'User'
        : role[0].toUpperCase() + role.substring(1);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 5,
      ),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),

      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ==========================================================================
// PRIMARY BUTTON
// ==========================================================================

class _ProfilePrimaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  const _ProfilePrimaryButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,

        icon: Icon(
          icon,
          size: 20,
        ),

        label: Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),

        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,

          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 14,
          ),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

// ==========================================================================
// STAT BOX
// ==========================================================================

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),

      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),

          const SizedBox(height: 3),

          Text(
            label,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 11,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ==========================================================================
// PROFILE ROW
// ==========================================================================

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ProfileRow(
    this.icon,
    this.label,
    this.value,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(
            icon,
            size: 18,
            color: Colors.grey,
          ),

          const SizedBox(width: 10),

          Text(
            '$label: ',
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          ),

          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================================
// MENU TILE
// ==========================================================================

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MenuTile(
    this.icon,
    this.label, {
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: AppTheme.primary,
        size: 22,
      ),

      title: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
        ),
      ),

      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: Colors.grey,
        size: 20,
      ),

      onTap: onTap,
    );
  }
}