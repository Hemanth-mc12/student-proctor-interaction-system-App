// lib/features/auth/screens/login_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() =>
      _LoginScreenState();
}

class _LoginScreenState
    extends State<LoginScreen> {

  // ============================================================
  // FORM
  // ============================================================

  final GlobalKey<FormState> _formKey =
      GlobalKey<FormState>();

  // ============================================================
  // CONTROLLERS
  // ============================================================

  final TextEditingController
      _usernameController =
      TextEditingController();

  final TextEditingController
      _passwordController =
      TextEditingController();

  // ============================================================
  // VARIABLES
  // ============================================================

  bool _obscurePassword = true;

  String _selectedRole = 'student';

  // ============================================================
  // ROLE LIST
  // ============================================================

  final List _roles = [
    {
      'value': 'student',
      'label': 'Student',
    },
    {
      'value': 'proctor',
      'label': 'Proctor',
    },
    {
      'value': 'professor',
      'label': 'Professor',
    },
    {
      'value': 'hod',
      'label': 'HOD',
    },
    {
      'value': 'admin',
      'label': 'Admin',
    },
  ];

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final auth =
        context.read<AuthProvider>();

    // Clear previous error
    auth.clearError();

    // ----------------------------------------------------------
    // CALL BACKEND LOGIN
    // ----------------------------------------------------------

    final bool success = await auth.login(
      _usernameController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) {
      return;
    }

    // ----------------------------------------------------------
    // LOGIN FAILED
    // ----------------------------------------------------------

    if (!success) {
      return;
    }

    // ----------------------------------------------------------
    // ACTUAL ROLE FROM DJANGO
    // ----------------------------------------------------------

    final String? actualRole =
        auth.user?.role;

    // Allow professors and proctors to log into either role view
    final bool isFacultyRole =
        actualRole == 'professor' || actualRole == 'proctor';
    final bool selectedFacultyRole =
        _selectedRole == 'professor' || _selectedRole == 'proctor';

    final bool isAllowed = (actualRole == _selectedRole) ||
        (isFacultyRole && selectedFacultyRole);

    // ----------------------------------------------------------
    // CHECK SELECTED ROLE
    // ----------------------------------------------------------

    if (!isAllowed) {
      await auth.logout();

      if (!mounted) {
        return;
      }

      final roleName =
          _getRoleDisplayName(
        _selectedRole,
      );

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'This account is not registered as $roleName.',
          ),
          backgroundColor: Colors.red,
        ),
      );

      return;
    }

    // ----------------------------------------------------------
    // OPEN SELECTED DASHBOARD
    // ----------------------------------------------------------

    String targetRoute = auth.dashboardRoute;
    if (isFacultyRole && selectedFacultyRole) {
      targetRoute = _selectedRole == 'proctor'
          ? '/proctor-home'
          : '/professor-home';
    }

    Navigator.pushReplacementNamed(
      context,
      targetRoute,
    );
  }

  // ============================================================
  // ROLE DISPLAY NAME
  // ============================================================

  String _getRoleDisplayName(
    String role,
  ) {
    switch (role) {
      case 'student':
        return 'Student';

      case 'proctor':
        return 'Proctor';

      case 'professor':
        return 'Professor';

      case 'hod':
        return 'HOD';

      case 'admin':
        return 'Admin';

      default:
        return 'selected role';
    }
  }

  // ============================================================
  // FORGOT PASSWORD
  // ============================================================

  void _openForgotPassword() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const ForgotPasswordScreen(),
      ),
    );
  }

  // ============================================================
  // ROLE DROPDOWN
  // ============================================================

  Widget _buildRoleDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedRole,

      decoration: InputDecoration(
        labelText: 'Role',
        hintText: 'Select your role',

        prefixIcon: const Icon(
          Icons.badge_outlined,
        ),

        filled: true,
        fillColor: Colors.white,

        border: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(12),
        ),

        enabledBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.grey.shade300,
          ),
        ),

        focusedBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(12),
          borderSide:
              const BorderSide(
            color: Colors.blue,
            width: 2,
          ),
        ),
      ),

      items: _roles.map(
        (role) {
          return DropdownMenuItem<String>(
            value: role['value'],
            child: Text(
              role['label']!,
            ),
          );
        },
      ).toList(),

      onChanged: (value) {
        if (value == null) {
          return;
        }

        setState(() {
          _selectedRole = value;
        });
      },

      validator: (value) {
        if (value == null ||
            value.isEmpty) {
          return 'Please select your role';
        }

        return null;
      },
    );
  }

  // ============================================================
  // ERROR MESSAGE
  // ============================================================

  Widget _buildErrorMessage(
    AuthProvider auth,
  ) {
    if (auth.error == null ||
        auth.error!.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,

      margin: const EdgeInsets.only(
        bottom: 16,
      ),

      padding:
          const EdgeInsets.all(13),

      decoration: BoxDecoration(
        color: Colors.red.withValues(
          alpha: 0.08,
        ),

        borderRadius:
            BorderRadius.circular(12),

        border: Border.all(
          color: Colors.red.withValues(
            alpha: 0.20,
          ),
        ),
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.red,
            size: 21,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              auth.error!,

              style: const TextStyle(
                color: Colors.red,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor:
          const Color(0xFFF7F8FA),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding:
                const EdgeInsets.all(24),

            child: Form(
              key: _formKey,

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .stretch,

                children: [
                  const SizedBox(
                    height: 25,
                  ),

                  // ==================================================
                  // LOGO
                  // ==================================================

                  Center(
                    child: Container(
                      width: 88,
                      height: 88,

                      decoration:
                          BoxDecoration(
                        gradient:
                            const LinearGradient(
                          colors: [
                            Color(0xFF1976D2),
                            Color(0xFF0D47A1),
                          ],

                          begin:
                              Alignment.topLeft,

                          end: Alignment
                              .bottomRight,
                        ),

                        borderRadius:
                            BorderRadius
                                .circular(
                          24,
                        ),

                        boxShadow: [
                          BoxShadow(
                            color: Colors.blue
                                .withValues(
                              alpha: 0.20,
                            ),

                            blurRadius: 18,

                            offset:
                                const Offset(
                              0,
                              8,
                            ),
                          ),
                        ],
                      ),

                      child: const Icon(
                        Icons.school_rounded,
                        size: 46,
                        color:
                            Colors.white,
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 22,
                  ),

                  // ==================================================
                  // TITLE
                  // ==================================================

                  const Text(
                    'Welcome to SPIS',

                    textAlign:
                        TextAlign.center,

                    style: TextStyle(
                      fontSize: 28,
                      fontWeight:
                          FontWeight.w800,
                      color:
                          Colors.black87,
                    ),
                  ),

                  const SizedBox(
                    height: 7,
                  ),

                  const Text(
                    'Student Proctor Interaction System',

                    textAlign:
                        TextAlign.center,

                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(
                    height: 34,
                  ),

                  // ==================================================
                  // INFORMATION CARD
                  // ==================================================

                  Container(
                    padding:
                        const EdgeInsets
                            .all(14),

                    decoration:
                        BoxDecoration(
                      color: Colors.blue
                          .withValues(
                        alpha: 0.06,
                      ),

                      borderRadius:
                          BorderRadius
                              .circular(
                        12,
                      ),

                      border:
                          Border.all(
                        color: Colors.blue
                            .withValues(
                          alpha: 0.15,
                        ),
                      ),
                    ),

                    child: const Row(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,

                      children: [
                        Icon(
                          Icons
                              .info_outline_rounded,
                          color:
                              Colors.blue,
                          size: 20,
                        ),

                        SizedBox(
                          width: 10,
                        ),

                        Expanded(
                          child: Text(
                            'Use the official username and password '
                            'provided by your college.',

                            style:
                                TextStyle(
                              fontSize: 13,
                              color: Colors
                                  .black87,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(
                    height: 24,
                  ),

                  // ==================================================
                  // ROLE
                  // ==================================================

                  _buildRoleDropdown(),

                  const SizedBox(
                    height: 16,
                  ),

                  // ==================================================
                  // USERNAME
                  // ==================================================

                  TextFormField(
                    controller:
                        _usernameController,

                    keyboardType:
                        TextInputType.text,

                    textInputAction:
                        TextInputAction.next,

                    decoration:
                        InputDecoration(
                      labelText:
                          'Username / USN',

                      hintText:
                          'Enter your username or USN',

                      prefixIcon:
                          const Icon(
                        Icons
                            .person_outline_rounded,
                      ),

                      filled: true,
                      fillColor:
                          Colors.white,

                      border:
                          OutlineInputBorder(
                        borderRadius:
                            BorderRadius
                                .circular(
                          12,
                        ),
                      ),

                      enabledBorder:
                          OutlineInputBorder(
                        borderRadius:
                            BorderRadius
                                .circular(
                          12,
                        ),

                        borderSide:
                            BorderSide(
                          color: Colors
                              .grey
                              .shade300,
                        ),
                      ),

                      focusedBorder:
                          OutlineInputBorder(
                        borderRadius:
                            BorderRadius
                                .circular(
                          12,
                        ),

                        borderSide:
                            const BorderSide(
                          color:
                              Colors.blue,
                          width: 2,
                        ),
                      ),
                    ),

                    validator: (value) {
                      if (value == null ||
                          value
                              .trim()
                              .isEmpty) {
                        return 'Please enter your username or USN';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(
                    height: 16,
                  ),

                  // ==================================================
                  // PASSWORD
                  // ==================================================

                  TextFormField(
                    controller:
                        _passwordController,

                    obscureText:
                        _obscurePassword,

                    textInputAction:
                        TextInputAction.done,

                    onFieldSubmitted:
                        (_) {
                      if (!_isLoading) {
                        _login();
                      }
                    },

                    decoration:
                        InputDecoration(
                      labelText:
                          'Password',

                      hintText:
                          'Enter your password',

                      prefixIcon:
                          const Icon(
                        Icons
                            .lock_outline_rounded,
                      ),

                      suffixIcon:
                          IconButton(
                        onPressed: () {
                          setState(() {
                            _obscurePassword =
                                !_obscurePassword;
                          });
                        },

                        icon: Icon(
                          _obscurePassword
                              ? Icons
                                  .visibility_off_outlined
                              : Icons
                                  .visibility_outlined,
                        ),
                      ),

                      filled: true,
                      fillColor:
                          Colors.white,

                      border:
                          OutlineInputBorder(
                        borderRadius:
                            BorderRadius
                                .circular(
                          12,
                        ),
                      ),

                      enabledBorder:
                          OutlineInputBorder(
                        borderRadius:
                            BorderRadius
                                .circular(
                          12,
                        ),

                        borderSide:
                            BorderSide(
                          color: Colors
                              .grey
                              .shade300,
                        ),
                      ),

                      focusedBorder:
                          OutlineInputBorder(
                        borderRadius:
                            BorderRadius
                                .circular(
                          12,
                        ),

                        borderSide:
                            const BorderSide(
                          color:
                              Colors.blue,
                          width: 2,
                        ),
                      ),
                    ),

                    validator: (value) {
                      if (value == null ||
                          value.isEmpty) {
                        return 'Please enter your password';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(
                    height: 8,
                  ),

                  // ==================================================
                  // FORGOT PASSWORD
                  // ==================================================

                  Align(
                    alignment:
                        Alignment.centerRight,

                    child: TextButton(
                      onPressed:
                          _openForgotPassword,

                      child:
                          const Text(
                        'Forgot Password?',

                        style: TextStyle(
                          fontWeight:
                              FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 4,
                  ),

                  // ==================================================
                  // ERROR
                  // ==================================================

                  Consumer<AuthProvider>(
                    builder: (
                      context,
                      auth,
                      child,
                    ) {
                      return _buildErrorMessage(
                        auth,
                      );
                    },
                  ),

                  // ==================================================
                  // LOGIN BUTTON
                  // ==================================================

                  Consumer<AuthProvider>(
                    builder: (
                      context,
                      auth,
                      child,
                    ) {
                      final bool loading =
                          auth.state ==
                              AuthState.loading;

                      return SizedBox(
                        width:
                            double.infinity,

                        height: 52,

                        child:
                            ElevatedButton(
                          onPressed:
                              loading
                                  ? null
                                  : _login,

                          style:
                              ElevatedButton
                                  .styleFrom(
                            backgroundColor:
                                const Color(
                              0xFF1976D2,
                            ),

                            foregroundColor:
                                Colors.white,

                            disabledBackgroundColor:
                                const Color(
                              0xFF1976D2,
                            ).withValues(
                              alpha: 0.70,
                            ),

                            disabledForegroundColor:
                                Colors.white,

                            elevation: 2,

                            shape:
                                RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                12,
                              ),
                            ),
                          ),

                          child: loading
                              ? const Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .center,

                                  children: [
                                    SizedBox(
                                      width: 21,
                                      height: 21,

                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth:
                                            2,
                                        color:
                                            Colors
                                                .white,
                                      ),
                                    ),

                                    SizedBox(
                                      width: 12,
                                    ),

                                    Text(
                                      'Signing in...',
                                      style:
                                          TextStyle(
                                        fontSize:
                                            16,
                                        fontWeight:
                                            FontWeight
                                                .w700,
                                      ),
                                    ),
                                  ],
                                )
                              : const Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .center,

                                  children: [
                                    Icon(
                                      Icons
                                          .login_rounded,
                                    ),

                                    SizedBox(
                                      width: 8,
                                    ),

                                    Text(
                                      'Sign In',
                                      style:
                                          TextStyle(
                                        fontSize:
                                            16,
                                        fontWeight:
                                            FontWeight
                                                .w700,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(
                    height: 24,
                  ),

                  // ==================================================
                  // ACCOUNT INFORMATION
                  // ==================================================

                  Container(
                    padding:
                        const EdgeInsets
                            .all(15),

                    decoration:
                        BoxDecoration(
                      color: Colors.grey
                          .withValues(
                        alpha: 0.07,
                      ),

                      borderRadius:
                          BorderRadius
                              .circular(
                        12,
                      ),
                    ),

                    child: const Column(
                      children: [
                        Icon(
                          Icons
                              .admin_panel_settings_outlined,
                          color:
                              Colors.grey,
                          size: 24,
                        ),

                        SizedBox(
                          height: 8,
                        ),

                        Text(
                          'Account not available?',

                          textAlign:
                              TextAlign
                                  .center,

                          style: TextStyle(
                            fontWeight:
                                FontWeight
                                    .w700,
                            fontSize: 13,
                          ),
                        ),

                        SizedBox(
                          height: 5,
                        ),

                        Text(
                          'Contact your college administration. '
                          'Student, teacher, HOD and staff accounts '
                          'are created by authorized college administrators.',

                          textAlign:
                              TextAlign
                                  .center,

                          style: TextStyle(
                            color:
                                Colors.grey,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(
                    height: 28,
                  ),

                  const Text(
                    'SPIS • College Academic Communication Platform',

                    textAlign:
                        TextAlign.center,

                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // LOADING
  // ============================================================

  bool get _isLoading {
    final auth =
        context.read<AuthProvider>();

    return auth.state ==
        AuthState.loading;
  }
}