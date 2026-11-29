// lib/main.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'core/providers/auth_provider.dart';
import 'core/providers/chat_provider.dart';

// ============================================================
// AUTH
// ============================================================

import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/splash_screen.dart';

// ============================================================
// DASHBOARDS
// ============================================================

import 'features/student/screens/student_home.dart';
import 'features/student/screens/student_marks_screen.dart';
import 'features/proctor/screens/proctor_home.dart';
import 'features/hod/screens/hod_home.dart';
import 'features/professor/screens/professor_home.dart';
import 'features/admin/screens/admin_user_management_screen.dart';

// ============================================================
// ATTENDANCE
// ============================================================

import 'features/attendance/screens/attendance_screen.dart';

// ============================================================
// CHAT
// ============================================================

import 'features/chat/screens/chat_list_screen.dart';
import 'features/chat/screens/chat_room_screen.dart' as chat_room;

// ============================================================
// OTHER FEATURES
// ============================================================

import 'features/notes/screens/notes_screen.dart';
import 'features/chatbot/screens/chatbot_screen.dart';
import 'features/profile/screens/profile_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const SPISApp());
}

class SPISApp extends StatelessWidget {
  const SPISApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(),
        ),
        ChangeNotifierProvider<ChatProvider>(
          create: (_) => ChatProvider(),
        ),
      ],
      child: MaterialApp(
        title: 'SPIS',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.theme,

        // ======================================================
        // START SCREEN
        // ======================================================
        initialRoute: '/splash',

        // ======================================================
        // ROUTES
        // ======================================================
        routes: {
          // ----------------------------------------------------
          // AUTHENTICATION
          // ----------------------------------------------------
          '/splash': (context) => const SplashScreen(),
          '/login': (context) => const LoginScreen(),

          // ----------------------------------------------------
          // DASHBOARDS
          // ----------------------------------------------------
          '/student-home': (context) => const StudentHome(),
          '/proctor-home': (context) => const ProctorHome(),
          '/hod-home': (context) => const HODHome(),
          '/professor-home': (context) => const ProfessorHome(),
          '/admin-home': (context) => const AdminUserManagementScreen(),
          '/admin': (context) => const AdminUserManagementScreen(),
          '/admin-dashboard': (context) => const AdminUserManagementScreen(),

          // ----------------------------------------------------
          // ATTENDANCE
          // ----------------------------------------------------
          '/attendance': (context) => const AttendanceScreen(),

          // ----------------------------------------------------
          // MARKS
          // ----------------------------------------------------
          '/marks': (context) => const StudentMarksScreen(),
          '/student-marks': (context) => const StudentMarksScreen(),

          // ----------------------------------------------------
          // CHAT
          // ----------------------------------------------------
          '/chat': (context) => const ChatListScreen(),
          '/chat-room': (context) => const chat_room.ChatRoomScreen(),

          // ----------------------------------------------------
          // NOTES
          // ----------------------------------------------------
          '/notes': (context) => const NotesScreen(),

          // ----------------------------------------------------
          // CHATBOT
          // ----------------------------------------------------
          '/chatbot': (context) => const ChatbotScreen(),

          // ----------------------------------------------------
          // PROFILE
          // ----------------------------------------------------
          '/profile': (context) => const ProfileScreen(),
        },

        // ======================================================
        // FALLBACK ROUTE HANDLER (PREVENTS onUnknownRoute CRASH)
        // ======================================================
        onUnknownRoute: (settings) {
          final name = settings.name?.toLowerCase() ?? '';
          if (name.contains('admin')) {
            return MaterialPageRoute(
              builder: (_) => const AdminUserManagementScreen(),
            );
          }
          return MaterialPageRoute(
            builder: (_) => const LoginScreen(),
          );
        },
      ),
    );
  }
}