// lib/features/hod/screens/hod_home.dart

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:dio/dio.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../chat/screens/chat_list_screen.dart' hide UserAvatar;
import '../../chatbot/screens/chatbot_screen.dart';


// ═══════════════════════════════════════════════
// HOD HOME
// ═══════════════════════════════════════════════

class HODHome extends StatefulWidget {
  const HODHome({super.key});

  @override
  State<HODHome> createState() => _HODHomeState();
}

class _HODHomeState extends State<HODHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _HODDashTab(),
      const _ProctorMonitorTab(),
      const ChatListScreen(embedded: true),
      const ChatbotScreen(),
    ];

    return Scaffold(
      body: pages[_tab],

      bottomNavigationBar: Consumer<ChatProvider>(
        builder: (_, chat, __) {
          return NavigationBar(
            selectedIndex: _tab,

            onDestinationSelected: (index) {
              setState(() {
                _tab = index;
              });

              if (index == 2) {
                context.read<ChatProvider>().loadGroups();
              }
            },

            backgroundColor: Colors.white,

            indicatorColor:
                AppTheme.hodColor.withOpacity(0.12),

            destinations: [
              NavigationDestination(
                icon: const Icon(
                  Icons.dashboard_outlined,
                ),
                selectedIcon: Icon(
                  Icons.dashboard_rounded,
                  color: AppTheme.hodColor,
                ),
                label: 'Dashboard',
              ),

              NavigationDestination(
                icon: const Icon(
                  Icons.supervisor_account_outlined,
                ),
                selectedIcon: Icon(
                  Icons.supervisor_account_rounded,
                  color: AppTheme.hodColor,
                ),
                label: 'Proctors',
              ),

              NavigationDestination(
                icon: Badge(
                  label: Text('${chat.totalUnread}'),
                  isLabelVisible: chat.totalUnread > 0,
                  child: const Icon(
                    Icons.chat_outlined,
                  ),
                ),
                selectedIcon: const Icon(
                  Icons.chat_rounded,
                  color: AppTheme.hodColor,
                ),
                label: 'Messages',
              ),

              NavigationDestination(
                icon: const Icon(
                  Icons.smart_toy_outlined,
                ),
                selectedIcon: const Icon(
                  Icons.smart_toy_rounded,
                  color: AppTheme.hodColor,
                ),
                label: 'Chatbot',
              ),
            ],
          );
        },
      ),
    );
  }
}


// ═══════════════════════════════════════════════
// HOD DASHBOARD
// ═══════════════════════════════════════════════

class _HODDashTab extends StatefulWidget {
  const _HODDashTab();

  @override
  State<_HODDashTab> createState() => _HODDashTabState();
}

class _HODDashTabState extends State<_HODDashTab> {
  HODDashboard? _dash;

  List<Map<String, dynamic>> _semStats = [];

  bool _loading = true;

  String? _error;


  @override
  void initState() {
    super.initState();

    _load();
  }


  // ═══════════════════════════════════════════
  // LOAD HOD DATA
  // ═══════════════════════════════════════════

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = ApiClient().dio;

      debugPrint('HOD: Loading dashboard...');

      final dashboardResponse =
          await api.get('/hod/dashboard/');

      debugPrint(
        'HOD dashboard response: '
        '${dashboardResponse.data}',
      );


      final statsResponse =
          await api.get('/hod/stats/');

      debugPrint(
        'HOD stats response: '
        '${statsResponse.data}',
      );


      if (!mounted) {
        return;
      }


      final dynamic semesterData =
          statsResponse.data['semester_stats'];


      List<Map<String, dynamic>> semesterStats = [];

      if (semesterData is List) {
        semesterStats =
            semesterData
                .map<Map<String, dynamic>>(
                  (item) => Map<String, dynamic>.from(item),
                )
                .toList();
      }


      setState(() {
        _dash = HODDashboard.fromJson(
          dashboardResponse.data,
        );

        _semStats = semesterStats;

        _loading = false;
      });
    }

    catch (e) {
      debugPrint(
        'HOD DASHBOARD ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;

        _error =
            'Unable to load HOD dashboard.';
      });
    }
  }


  @override
  Widget build(BuildContext context) {

    final user =
        context.read<AuthProvider>().user;


    return Scaffold(
      backgroundColor: AppTheme.surface,

      appBar: AppBar(
        title: const Text(
          'HOD Dashboard',
        ),

        automaticallyImplyLeading: false,

        actions: [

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

                padding:
                    const EdgeInsets.all(16),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [

                    // ═══════════════════════════
                    // HEADER
                    // ═══════════════════════════

                    GradientHeader(
                      greeting:
                          'HOD Overview 🏛️',

                      name:
                          user?.firstName ??
                          'HOD',

                      subtitle:
                          _dash?.department ??
                          'Department Performance Dashboard',

                      startColor:
                          AppTheme.hodColor,

                      endColor:
                          const Color(
                            0xFF01579B,
                          ),

                      trailing:
                          const Icon(
                        Icons
                            .account_balance_outlined,
                        color:
                            Colors.white24,
                        size: 56,
                      ),
                    ),


                    const SizedBox(
                      height: 20,
                    ),


                    // ═══════════════════════════
                    // ERROR MESSAGE
                    // ═══════════════════════════

                    if (_error != null) ...[

                      Container(
                        width: double.infinity,

                        padding:
                            const EdgeInsets.all(14),

                        decoration:
                            BoxDecoration(
                          color:
                              Colors.red
                                  .withOpacity(0.06),

                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),

                          border:
                              Border.all(
                            color:
                                Colors.red
                                    .withOpacity(
                              0.2,
                            ),
                          ),
                        ),

                        child: Row(
                          children: [

                            const Icon(
                              Icons
                                  .error_outline,
                              color:
                                  Colors.red,
                            ),

                            const SizedBox(
                              width: 10,
                            ),

                            Expanded(
                              child: Text(
                                _error!,
                                style:
                                    const TextStyle(
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
                            ),

                            IconButton(
                              icon:
                                  const Icon(
                                Icons.refresh,
                              ),

                              onPressed:
                                  _load,
                            ),

                          ],
                        ),
                      ),

                      const SizedBox(
                        height: 16,
                      ),
                    ],


                    // ═══════════════════════════
                    // STATISTICS
                    // ═══════════════════════════

                    if (_dash != null) ...[

                      const SectionTitle(
                        title:
                            'Department Overview',
                      ),

                      const SizedBox(
                        height: 12,
                      ),


                      // FIRST ROW

                      Row(
                        children: [

                          Expanded(
                            child: StatsCard(
                              title:
                                  'Students',

                              value:
                                  '${_dash!.totalStudents}',

                              icon:
                                  Icons
                                      .people_outline,

                              color:
                                  AppTheme.hodColor,
                            ),
                          ),

                          const SizedBox(
                            width: 10,
                          ),

                          Expanded(
                            child: StatsCard(
                              title:
                                  'Proctors',

                              value:
                                  '${_dash!.totalProctors}',

                              icon:
                                  Icons
                                      .admin_panel_settings_outlined,

                              color:
                                  AppTheme.proctorColor,
                            ),
                          ),

                        ],
                      ),


                      const SizedBox(
                        height: 10,
                      ),


                      // SECOND ROW

                      Row(
                        children: [

                          Expanded(
                            child: StatsCard(
                              title:
                                  'Avg CGPA',

                              value:
                                  _dash!
                                      .averageCgpa
                                      .toStringAsFixed(
                                        2,
                                      ),

                              icon:
                                  Icons
                                      .emoji_events_outlined,

                              color:
                                  AppTheme.success,
                            ),
                          ),

                          const SizedBox(
                            width: 10,
                          ),

                          Expanded(
                            child: StatsCard(
                              title:
                                  'Professors',

                              value:
                                  '${_dash!.totalProfessors}',

                              icon:
                                  Icons
                                      .school_outlined,

                              color:
                                  AppTheme.profColor,
                            ),
                          ),

                        ],
                      ),


                      const SizedBox(
                        height: 10,
                      ),


                      // THIRD ROW

                      Row(
                        children: [

                          Expanded(
                            child: StatsCard(
                              title:
                                  'Low Attendance',

                              value:
                                  '${_dash!.lowAttendanceCount}',

                              subtitle:
                                  'Below 75%',

                              icon:
                                  Icons
                                      .warning_amber_outlined,

                              color:
                                  AppTheme.error,
                            ),
                          ),

                          const SizedBox(
                            width: 10,
                          ),

                          Expanded(
                            child: StatsCard(
                              title:
                                  'Department',

                              value:
                                  _dash!
                                      .department,

                              icon:
                                  Icons
                                      .business_outlined,

                              color:
                                  AppTheme.hodColor,
                            ),
                          ),

                        ],
                      ),


                      const SizedBox(
                        height: 24,
                      ),


                      // ═══════════════════════════
                      // LOW ATTENDANCE
                      // ═══════════════════════════

                      if (_dash!
                          .lowAttendanceStudents
                          .isNotEmpty) ...[

                        SectionTitle(
                          title:
                              '⚠️ At-Risk Students',

                          action:
                              'View All',

                          onAction: () {
                            _showAllLowAttendance(
                              context,
                            );
                          },
                        ),

                        const SizedBox(
                          height: 10,
                        ),


                        ..._dash!
                            .lowAttendanceStudents
                            .take(5)
                            .map(
                              (student) =>
                                  _AtRiskTile(
                                student:
                                    student,
                              ),
                            ),


                        const SizedBox(
                          height: 24,
                        ),
                      ],


                      // ═══════════════════════════
                      // SEMESTER PERFORMANCE
                      // ═══════════════════════════

                      if (_semStats.isNotEmpty) ...[

                        const SectionTitle(
                          title:
                              'Semester Performance',
                        ),

                        const SizedBox(
                          height: 10,
                        ),

                        _SGPABarChart(
                          semStats:
                              _semStats,
                        ),

                        const SizedBox(
                          height: 24,
                        ),
                      ],


                      // ═══════════════════════════
                      // PROCTOR WORKLOAD
                      // ═══════════════════════════

                      const SectionTitle(
                        title:
                            'Proctor Workload',
                      ),

                      const SizedBox(
                        height: 10,
                      ),


                      if (_dash!
                          .proctorStats
                          .isEmpty)

                        const EmptyView(
                          icon:
                              Icons
                                  .supervisor_account_outlined,

                          title:
                              'No proctor data',
                        )

                      else

                        ..._dash!
                            .proctorStats
                            .map(
                              (proctor) =>
                                  _ProctorStatTile(
                                data:
                                    proctor,
                              ),
                            ),

                    ],


                    const SizedBox(
                      height: 30,
                    ),
                  ],
                ),
              ),
            ),
    );
  }


  // ═══════════════════════════════════════════
  // SHOW ALL LOW ATTENDANCE
  // ═══════════════════════════════════════════

  void _showAllLowAttendance(
    BuildContext context,
  ) {

    if (_dash ==
        null) {
      return;
    }


    showModalBottomSheet(
      context: context,

      isScrollControlled:
          true,

      shape:
          const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(
          top: Radius.circular(
            20,
          ),
        ),
      ),

      builder: (_) {

        return SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.all(
              16,
            ),

            child: Column(
              mainAxisSize:
                  MainAxisSize.min,

              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [

                const Text(
                  'Low Attendance Students',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,

                    itemCount:
                        _dash!
                            .lowAttendanceStudents
                            .length,

                    itemBuilder:
                        (_, index) {

                      final student =
                          _dash!
                              .lowAttendanceStudents[
                            index
                          ];

                      return _AtRiskTile(
                        student:
                            student,
                      );
                    },
                  ),
                ),

              ],
            ),
          ),
        );
      },
    );
  }
}


// ═══════════════════════════════════════════════
// SGPA BAR CHART
// ═══════════════════════════════════════════════

class _SGPABarChart
    extends StatelessWidget {

  final List<Map<String, dynamic>>
      semStats;

  const _SGPABarChart({
    required this.semStats,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    return Container(
      height: 230,

      padding:
          const EdgeInsets.fromLTRB(
        8,
        16,
        16,
        8,
      ),

      decoration:
          BoxDecoration(
        color:
            Colors.white,

        borderRadius:
            BorderRadius.circular(
          16,
        ),

        border:
            Border.all(
          color:
              const Color(
            0xFFEEEEEE,
          ),
        ),
      ),

      child:
          BarChart(
        BarChartData(

          minY: 0,

          maxY: 10,

          gridData:
              FlGridData(
            drawVerticalLine:
                false,

            getDrawingHorizontalLine:
                (_) => FlLine(
              color:
                  Colors.grey.shade100,

              strokeWidth:
                  1,
            ),
          ),

          borderData:
              FlBorderData(
            show: false,
          ),

          titlesData:
              FlTitlesData(

            leftTitles:
                AxisTitles(
              sideTitles:
                  SideTitles(
                showTitles:
                    true,

                reservedSize:
                    30,

                getTitlesWidget:
                    (value, _) =>
                        Text(
                  value
                      .toStringAsFixed(
                    0,
                  ),

                  style:
                      const TextStyle(
                    fontSize:
                        10,

                    color:
                        Colors.grey,
                  ),
                ),
              ),
            ),


            bottomTitles:
                AxisTitles(
              sideTitles:
                  SideTitles(
                showTitles:
                    true,

                getTitlesWidget:
                    (value, _) =>
                        Text(
                  'S${value.toInt()}',

                  style:
                      const TextStyle(
                    fontSize:
                        10,

                    color:
                        Colors.grey,
                  ),
                ),
              ),
            ),


            topTitles:
                const AxisTitles(
              sideTitles:
                  SideTitles(
                showTitles:
                    false,
              ),
            ),

            rightTitles:
                const AxisTitles(
              sideTitles:
                  SideTitles(
                showTitles:
                    false,
              ),
            ),
          ),


          barGroups:
              semStats.map(
            (data) {

              final semester =
                  (data['semester']
                          as num?)
                      ?.toInt() ??
                  0;

              final sgpa =
                  (data['avg_sgpa']
                          as num?)
                      ?.toDouble() ??
                  0.0;


              return BarChartGroupData(
                x: semester,

                barRods: [

                  BarChartRodData(
                    toY:
                        sgpa,

                    color:
                        AppTheme.hodColor,

                    width:
                        18,

                    borderRadius:
                        const BorderRadius
                            .vertical(
                      top:
                          Radius.circular(
                        6,
                      ),
                    ),
                  ),

                ],
              );
            },
          ).toList(),
        ),
      ),
    );
  }
}


// ═══════════════════════════════════════════════
// AT RISK STUDENT
// ═══════════════════════════════════════════════

class _AtRiskTile
    extends StatelessWidget {

  final Map<String, dynamic>
      student;

  const _AtRiskTile({
    required this.student,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    final pct =
        (student['pct']
                    as num?)
                ?.toDouble() ??
            0.0;


    final name =
        student['name']
            ?.toString() ??
        'Student';


    return Container(

      margin:
          const EdgeInsets.only(
        bottom: 8,
      ),

      padding:
          const EdgeInsets.all(
        12,
      ),

      decoration:
          BoxDecoration(
        color:
            AppTheme.error
                .withOpacity(
          0.04,
        ),

        borderRadius:
            BorderRadius.circular(
          12,
        ),

        border:
            Border.all(
          color:
              AppTheme.error
                  .withOpacity(
            0.2,
          ),
        ),
      ),

      child:
          Row(
        children: [

          Icon(
            Icons
                .warning_amber_rounded,

            color:
                AppTheme.error,

            size:
                22,
          ),

          const SizedBox(
            width: 10,
          ),


          Expanded(
            child:
                Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [

                Text(
                  name,

                  style:
                      const TextStyle(
                    fontWeight:
                        FontWeight.w700,

                    fontSize:
                        14,
                  ),
                ),

                const SizedBox(
                  height: 3,
                ),

                Text(
                  'Attendance: '
                  '${pct.toStringAsFixed(1)}%',

                  style:
                      TextStyle(
                    color:
                        AppTheme.error,

                    fontSize:
                        12,
                  ),
                ),

              ],
            ),
          ),


          Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),

            decoration:
                BoxDecoration(
              color:
                  AppTheme.error
                      .withOpacity(
                0.12,
              ),

              borderRadius:
                  BorderRadius.circular(
                8,
              ),
            ),

            child:
                Text(
              '${pct.toStringAsFixed(0)}%',

              style:
                  TextStyle(
                color:
                    AppTheme.error,

                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ),

        ],
      ),
    );
  }
}


// ═══════════════════════════════════════════════
// PROCTOR STAT
// ═══════════════════════════════════════════════

class _ProctorStatTile
    extends StatelessWidget {

  final Map<String, dynamic>
      data;

  const _ProctorStatTile({
    required this.data,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    final name =
        data['name']
            ?.toString() ??
        'Proctor';


    final students =
        (data['students']
                    as num?)
                ?.toInt() ??
            0;


    final initials =
        name.trim().isNotEmpty
            ? name
                .trim()
                .substring(
                  0,
                  1,
                )
                .toUpperCase()
            : 'P';


    return Container(

      margin:
          const EdgeInsets.only(
        bottom: 8,
      ),

      padding:
          const EdgeInsets.all(
        12,
      ),

      decoration:
          BoxDecoration(
        color:
            Colors.white,

        borderRadius:
            BorderRadius.circular(
          12,
        ),

        border:
            Border.all(
          color:
              const Color(
            0xFFEEEEEE,
          ),
        ),
      ),

      child:
          Row(
        children: [

          UserAvatar(
            initials:
                initials,

            color:
                AppTheme.proctorColor,
          ),

          const SizedBox(
            width: 12,
          ),


          Expanded(
            child:
                Text(
              name,

              style:
                  const TextStyle(
                fontWeight:
                    FontWeight.w600,

                fontSize:
                    14,
              ),
            ),
          ),


          Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),

            decoration:
                BoxDecoration(
              color:
                  AppTheme.proctorColor
                      .withOpacity(
                0.1,
              ),

              borderRadius:
                  BorderRadius.circular(
                10,
              ),
            ),

            child:
                Text(
              '$students students',

              style:
                  const TextStyle(
                color:
                    AppTheme.proctorColor,

                fontWeight:
                    FontWeight.w700,

                fontSize:
                    12,
              ),
            ),
          ),

        ],
      ),
    );
  }
}


// ═══════════════════════════════════════════════
// PROCTOR MONITOR TAB
// ═══════════════════════════════════════════════

class _ProctorMonitorTab
    extends StatefulWidget {

  const _ProctorMonitorTab();

  @override
  State<_ProctorMonitorTab>
      createState() =>
          _ProctorMonitorTabState();
}


class _ProctorMonitorTabState
    extends State<_ProctorMonitorTab> {

  List<User> _proctors = [];

  bool _loading = true;

  String? _error;


  @override
  void initState() {
    super.initState();

    _load();
  }


  Future<void> _load() async {

    setState(() {
      _loading = true;
      _error = null;
    });


    try {

      final res =
          await ApiClient()
              .dio
              .get(
        '/auth/users/',
        queryParameters: {
          'role': 'proctor',
        },
      );


      if (!mounted) {
        return;
      }


      final data =
          res.data;


      List<dynamic> list;


      if (data is Map &&
          data['results'] is List) {

        list =
            data['results'];
      }

      else if (data is List) {

        list =
            data;
      }

      else {

        list = [];
      }


      setState(() {

        _proctors =
            list
                .map(
                  (u) =>
                      User.fromJson(
                    Map<String, dynamic>
                        .from(u),
                  ),
                )
                .toList();

        _loading =
            false;
      });

    }

    catch (e) {

      debugPrint(
        'HOD proctor error: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {

        _loading =
            false;

        _error =
            'Unable to load proctors.';
      });
    }
  }


  @override
  Widget build(
    BuildContext context,
  ) {

    return Scaffold(
      backgroundColor:
          AppTheme.surface,

      appBar:
          AppBar(
        title:
            const Text(
          'Proctor Overview',
        ),
      ),


      body:
          _loading

              ? const Center(
                  child:
                      CircularProgressIndicator(),
                )

              : RefreshIndicator(
                  onRefresh:
                      _load,

                  child:
                      _error != null

                          ? ListView(
                              padding:
                                  const EdgeInsets.all(
                                20,
                              ),

                              children: [

                                const SizedBox(
                                  height: 100,
                                ),

                                Icon(
                                  Icons
                                      .error_outline,
                                  size: 50,
                                  color:
                                      AppTheme.error,
                                ),

                                const SizedBox(
                                  height: 12,
                                ),

                                Center(
                                  child:
                                      Text(
                                    _error!,
                                    textAlign:
                                        TextAlign.center,
                                  ),
                                ),

                                const SizedBox(
                                  height: 12,
                                ),

                                Center(
                                  child:
                                      ElevatedButton(
                                    onPressed:
                                        _load,

                                    child:
                                        const Text(
                                      'Retry',
                                    ),
                                  ),
                                ),
                              ],
                            )

                          : _proctors
                                  .isEmpty

                              ? ListView(
                                  children: const [

                                    SizedBox(
                                      height: 150,
                                    ),

                                    EmptyView(
                                      icon:
                                          Icons
                                              .supervisor_account_outlined,

                                      title:
                                          'No proctors found',
                                    ),

                                  ],
                                )

                              : ListView.builder(
                                  padding:
                                      const EdgeInsets.all(
                                    12,
                                  ),

                                  itemCount:
                                      _proctors.length,

                                  itemBuilder:
                                      (_, index) {

                                    return _ProctorCard(
                                      proctor:
                                          _proctors[
                                        index
                                      ],
                                    );
                                  },
                                ),
                ),
    );
  }
}


// ═══════════════════════════════════════════════
// PROCTOR CARD
// ═══════════════════════════════════════════════

class _ProctorCard
    extends StatelessWidget {

  final User proctor;

  const _ProctorCard({
    required this.proctor,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    return Card(

      margin:
          const EdgeInsets.only(
        bottom: 10,
      ),

      child:
          ListTile(

        contentPadding:
            const EdgeInsets.all(
          14,
        ),

        leading:
            UserAvatar(
          initials:
              proctor.initials,

          color:
              AppTheme.proctorColor,

          size:
              48,
        ),


        title:
            Text(
          proctor.fullName,

          style:
              const TextStyle(
            fontWeight:
                FontWeight.w700,

            fontSize:
                15,
          ),
        ),


        subtitle:
            Text(
          proctor.email,

          style:
              const TextStyle(
            fontSize:
                12,

            color:
                Colors.grey,
          ),
        ),


        trailing:
            const Icon(
          Icons
              .chevron_right_rounded,

          color:
              Colors.grey,
        ),


        onTap: () {

          Navigator.push(
            context,

            MaterialPageRoute(
              builder: (_) =>
                  _ProctorDetailScreen(
                proctorId:
                    proctor.id,

                name:
                    proctor.fullName,
              ),
            ),
          );
        },
      ),
    );
  }
}


// ═══════════════════════════════════════════════
// PROCTOR DETAIL
// ═══════════════════════════════════════════════

class _ProctorDetailScreen
    extends StatefulWidget {

  final int proctorId;

  final String name;


  const _ProctorDetailScreen({
    required this.proctorId,
    required this.name,
  });


  @override
  State<_ProctorDetailScreen>
      createState() =>
          _ProctorDetailScreenState();
}


class _ProctorDetailScreenState
    extends State<_ProctorDetailScreen> {

  List<Map<String, dynamic>>
      _students = [];

  bool _loading =
      true;

  String? _error;


  @override
  void initState() {
    super.initState();

    _load();
  }


  Future<void> _load() async {

    try {

      final res =
          await ApiClient()
              .dio
              .get(
        '/hod/proctor/${widget.proctorId}/',
      );


      if (!mounted) {
        return;
      }


      final students =
          res.data['students'];


      setState(() {

        _students =
            students is List
                ? students
                    .map(
                      (item) =>
                          Map<String, dynamic>
                              .from(item),
                    )
                    .toList()
                : [];

        _loading =
            false;
      });

    }

    catch (e) {

      debugPrint(
        'Proctor detail error: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {

        _loading =
            false;

        _error =
            'Unable to load students.';
      });
    }
  }


  @override
  Widget build(
    BuildContext context,
  ) {

    return Scaffold(

      backgroundColor:
          AppTheme.surface,

      appBar:
          AppBar(
        title:
            Text(widget.name),
        actions: [
          IconButton(
            tooltip: 'Assign Students',
            icon: const Icon(
              Icons.person_add_alt_1_rounded,
            ),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _AssignStudentsScreen(
                    proctorId: widget.proctorId,
                    proctorName: widget.name,
                  ),
                ),
              );

              if (result == true && mounted) {
                await _load();
              }
            },
          ),
        ],
      ),


      body:
          _loading

              ? const Center(
                  child:
                      CircularProgressIndicator(),
                )

              : _error != null

                  ? Center(
                      child:
                          Column(
                        mainAxisSize:
                            MainAxisSize.min,

                        children: [

                          Icon(
                            Icons
                                .error_outline,
                            color:
                                AppTheme.error,
                            size: 45,
                          ),

                          const SizedBox(
                            height: 10,
                          ),

                          Text(
                            _error!,
                          ),

                          const SizedBox(
                            height: 10,
                          ),

                          ElevatedButton(
                            onPressed:
                                _load,

                            child:
                                const Text(
                              'Retry',
                            ),
                          ),

                        ],
                      ),
                    )

                  : _students.isEmpty

                      ? const EmptyView(
                          icon:
                              Icons
                                  .people_outline,

                          title:
                              'No students assigned',
                        )

                      : ListView.builder(

                          padding:
                              const EdgeInsets.all(
                            12,
                          ),

                          itemCount:
                              _students.length,

                          itemBuilder:
                              (_, index) {

                            final student =
                                _students[
                              index
                            ];


                            final attendance =
                                (student[
                                            'attendance']
                                        as num?)
                                    ?.toDouble() ??
                                0.0;


                            final cgpa =
                                (student[
                                            'cgpa']
                                        as num?)
                                    ?.toDouble() ??
                                0.0;


                            final status =
                                student[
                                        'status']
                                    ?.toString() ??
                                'Unknown';


                            final statusColor =
                                status ==
                                        'Good'

                                    ? AppTheme
                                        .success

                                    : AppTheme
                                        .error;


                            final studentName =
                                student[
                                            'name']
                                        ?.toString() ??
                                    'Student';


                            final initials =
                                studentName
                                        .trim()
                                        .isNotEmpty

                                    ? studentName
                                        .trim()
                                        .substring(
                                          0,
                                          1,
                                        )
                                        .toUpperCase()

                                    : 'S';


                            return Card(

                              margin:
                                  const EdgeInsets
                                      .only(
                                bottom: 8,
                              ),

                              child:
                                  ListTile(

                                leading:
                                    UserAvatar(
                                  initials:
                                      initials,

                                  color:
                                      AppTheme.primary,
                                ),


                                title:
                                    Text(
                                  studentName,

                                  style:
                                      const TextStyle(
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),


                                subtitle:
                                    Text(
                                  'Roll: '
                                  '${student['roll_no'] ?? '-'}'
                                  ' • Sem '
                                  '${student['semester'] ?? '-'}',

                                  style:
                                      const TextStyle(
                                    fontSize:
                                        12,
                                  ),
                                ),


                                trailing:
                                    Row(
                                  mainAxisSize:
                                      MainAxisSize.min,
                                  children: [
                                    Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${attendance.toStringAsFixed(0)}% att',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: attendance < 75
                                                ? AppTheme.error
                                                : Colors.grey,
                                          ),
                                        ),
                                        Text(
                                          'CGPA ${cgpa.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: statusColor.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            status,
                                            style: TextStyle(
                                              color: statusColor,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                  ],
                                ),
                              ),
                            );
                          },
                        ),
    );


  }
}

// ============================================================
// ASSIGN STUDENTS SCREEN
// ============================================================

class _AssignStudentsScreen extends StatefulWidget {
  final int proctorId;
  final String proctorName;

  const _AssignStudentsScreen({
    required this.proctorId,
    required this.proctorName,
  });

  @override
  State<_AssignStudentsScreen> createState() =>
      _AssignStudentsScreenState();
}


class _AssignStudentsScreenState
    extends State<_AssignStudentsScreen> {

  final ApiClient _api = ApiClient();

  List<User> _students = [];

  final Set<int> _selectedStudentIds = {};

  bool _loading = true;
  bool _assigning = false;

  String? _error;


  @override
  void initState() {
    super.initState();

    _loadStudents();
  }


  // ==========================================================
  // LOAD ALL STUDENTS
  // ==========================================================

  Future<void> _loadStudents() async {

    setState(() {
      _loading = true;
      _error = null;
    });

    try {

      final response = await _api.dio.get(
        '/auth/users/',
        queryParameters: {
          'role': 'student',
        },
      );

      final dynamic data = response.data;

      List<dynamic> list;

      if (data is Map &&
          data['results'] is List) {

        list = data['results'];
      }
      else if (data is List) {

        list = data;
      }
      else {

        list = [];
      }


      if (!mounted) {
        return;
      }


      setState(() {

        _students = list
            .map(
              (item) => User.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList();

        _loading = false;
      });

    }

    catch (e) {

      debugPrint(
        'Load students for assignment error: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {

        _loading = false;

        _error =
            'Unable to load students.';
      });
    }
  }


  // ==========================================================
  // ASSIGN SELECTED STUDENTS
  // ==========================================================

  Future<void> _assignStudents() async {

    if (_selectedStudentIds.isEmpty) {

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please select at least one student.',
          ),
        ),
      );

      return;
    }


    setState(() {
      _assigning = true;
    });


    try {

      final response = await _api.dio.post(
        '/hod/assign-students/',
        data: {
          'proctor_id':
              widget.proctorId,

          'student_ids':
              _selectedStudentIds.toList(),
        },
      );


      if (!mounted) {
        return;
      }


      final data =
          Map<String, dynamic>.from(
        response.data,
      );


      final assigned =
          (data['total_assigned'] as num?)
                  ?.toInt() ??
              0;

      final moved =
          (data['total_moved'] as num?)
                  ?.toInt() ??
              0;

      final alreadyAssigned =
          (data['total_already_assigned'] as num?)
                  ?.toInt() ??
              0;


      String message;


      if (moved > 0) {

        message =
            '$moved student(s) moved to '
            '${widget.proctorName}.';

      }
      else if (assigned > 0) {

        message =
            '$assigned student(s) assigned to '
            '${widget.proctorName}.';

      }
      else if (alreadyAssigned > 0) {

        message =
            'Selected students are already '
            'assigned to this proctor.';

      }
      else {

        message =
            'Assignment completed.';
      }


      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );


      Navigator.pop(
        context,
        true,
      );

    }

    on DioException catch (e) {

      debugPrint(
        'Assign students Dio error: $e',
      );

      if (!mounted) {
        return;
      }


      final responseData =
          e.response?.data;


      String message =
          'Unable to assign students.';


      if (responseData is Map) {

        if (responseData['error'] != null) {

          message =
              responseData['error']
                  .toString();
        }
      }


      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppTheme.error,
        ),
      );

    }

    catch (e) {

      debugPrint(
        'Assign students error: $e',
      );

      if (!mounted) {
        return;
      }


      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Something went wrong while assigning students.',
          ),
        ),
      );

    }

    finally {

      if (mounted) {

        setState(() {
          _assigning = false;
        });
      }
    }
  }


  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(
    BuildContext context,
  ) {

    return Scaffold(

      backgroundColor:
          AppTheme.surface,

      appBar: AppBar(

        title: const Text(
          'Assign Students',
        ),

        actions: [

          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
            ),
            onPressed:
                _loading
                    ? null
                    : _loadStudents,
          ),
        ],
      ),


      body: _loading

          ? const Center(
              child:
                  CircularProgressIndicator(),
            )


          : _error != null

              ? Center(
                  child: Column(
                    mainAxisSize:
                        MainAxisSize.min,
                    children: [

                      Icon(
                        Icons
                            .error_outline,
                        size: 50,
                        color:
                            AppTheme.error,
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      Text(
                        _error!,
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      ElevatedButton(
                        onPressed:
                            _loadStudents,
                        child:
                            const Text(
                          'Retry',
                        ),
                      ),
                    ],
                  ),
                )


              : Column(
                  children: [

                    // ==================================================
                    // PROCTOR HEADER
                    // ==================================================

                    Container(
                      width:
                          double.infinity,

                      margin:
                          const EdgeInsets.all(
                        12,
                      ),

                      padding:
                          const EdgeInsets.all(
                        16,
                      ),

                      decoration:
                          BoxDecoration(
                        color:
                            Colors.white,

                        borderRadius:
                            BorderRadius.circular(
                          16,
                        ),

                        border:
                            Border.all(
                          color:
                              const Color(
                            0xFFEEEEEE,
                          ),
                        ),
                      ),

                      child: Row(
                        children: [

                          UserAvatar(
                            initials:
                                widget.proctorName
                                    .trim()
                                    .isNotEmpty
                                    ? widget.proctorName
                                        .trim()
                                        .substring(
                                          0,
                                          1,
                                        )
                                        .toUpperCase()
                                    : 'P',

                            color:
                                AppTheme.proctorColor,

                            size: 48,
                          ),

                          const SizedBox(
                            width: 12,
                          ),

                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,

                              children: [

                                const Text(
                                  'Assign students to',
                                  style:
                                      TextStyle(
                                    fontSize:
                                        12,
                                    color:
                                        Colors.grey,
                                  ),
                                ),

                                const SizedBox(
                                  height: 3,
                                ),

                                Text(
                                  widget.proctorName,
                                  style:
                                      const TextStyle(
                                    fontSize:
                                        17,
                                    fontWeight:
                                        FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Container(
                            padding:
                                const EdgeInsets
                                    .symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),

                            decoration:
                                BoxDecoration(
                              color:
                                  AppTheme.proctorColor
                                      .withOpacity(
                                0.1,
                              ),

                              borderRadius:
                                  BorderRadius.circular(
                                10,
                              ),
                            ),

                            child: Text(
                              '${_selectedStudentIds.length} selected',

                              style:
                                  const TextStyle(
                                color:
                                    AppTheme.proctorColor,
                                fontSize:
                                    12,
                                fontWeight:
                                    FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),


                    // ==================================================
                    // STUDENT LIST
                    // ==================================================

                    Expanded(

                      child:
                          _students.isEmpty

                              ? const EmptyView(
                                  icon:
                                      Icons
                                          .people_outline,
                                  title:
                                      'No students found',
                                )

                              : RefreshIndicator(

                                  onRefresh:
                                      _loadStudents,

                                  child:
                                      ListView.builder(

                                    padding:
                                        const EdgeInsets
                                            .fromLTRB(
                                      12,
                                      0,
                                      12,
                                      100,
                                    ),

                                    itemCount:
                                        _students.length,

                                    itemBuilder:
                                        (
                                      context,
                                      index,
                                    ) {

                                      final student =
                                          _students[
                                        index
                                      ];

                                      final selected =
                                          _selectedStudentIds
                                              .contains(
                                        student.id,
                                      );


                                      return Card(

                                        margin:
                                            const EdgeInsets
                                                .only(
                                          bottom: 8,
                                        ),

                                        child:
                                            CheckboxListTile(

                                          value:
                                              selected,

                                          onChanged:
                                              (value) {

                                            setState(() {

                                              if (value ==
                                                  true) {

                                                _selectedStudentIds
                                                    .add(
                                                  student.id,
                                                );

                                              }
                                              else {

                                                _selectedStudentIds
                                                    .remove(
                                                  student.id,
                                                );
                                              }
                                            });
                                          },

                                          activeColor:
                                              AppTheme
                                                  .hodColor,

                                          secondary:
                                              UserAvatar(
                                            initials:
                                                student
                                                    .initials,

                                            color:
                                                AppTheme
                                                    .primary,

                                            size:
                                                42,
                                          ),

                                          title:
                                              Text(
                                            student
                                                .fullName,

                                            style:
                                                const TextStyle(
                                              fontWeight:
                                                  FontWeight
                                                      .w600,
                                            ),
                                          ),

                                          subtitle:
                                              Text(
                                            student.email,
                                            style:
                                                const TextStyle(
                                              fontSize:
                                                  12,
                                            ),
                                          ),

                                          controlAffinity:
                                              ListTileControlAffinity
                                                  .leading,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                    ),
                  ],
                ),


      // ========================================================
      // ASSIGN BUTTON
      // ========================================================

      bottomNavigationBar:
          SafeArea(
        child: Padding(
          padding:
              const EdgeInsets.all(
            12,
          ),

          child: SizedBox(
            height: 52,

            child: ElevatedButton.icon(

              onPressed:
                  _assigning
                      ? null
                      : _assignStudents,

              icon:
                  _assigning
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child:
                              CircularProgressIndicator(
                            strokeWidth:
                                2,
                            color:
                                Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons
                              .person_add_alt_1_rounded,
                        ),

              label:
                  Text(
                _assigning
                    ? 'Assigning...'
                    : 'Assign Selected Students',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GradientHeader extends StatelessWidget {
  final String greeting, name, subtitle;
  final Color startColor, endColor;
  final Widget? trailing;
  const GradientHeader({super.key, required this.greeting, required this.name, required this.subtitle, required this.startColor, required this.endColor, this.trailing});
  @override Widget build(BuildContext context) => Container(width: double.infinity, padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: LinearGradient(colors: [startColor,endColor], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(20)), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(greeting, style: const TextStyle(color: Colors.white70,fontSize:13,fontWeight:FontWeight.w600)), const SizedBox(height:6), Text(name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w800)), const SizedBox(height:6), Text(subtitle,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:12))])), if(trailing!=null) ...[const SizedBox(width:12),trailing!]]));
}

class SectionTitle extends StatelessWidget {
  final String title; final String? action; final VoidCallback? onAction;
  const SectionTitle({super.key,required this.title,this.action,this.onAction});
  @override Widget build(BuildContext context)=>Row(children:[Expanded(child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800))),if(action!=null)TextButton(onPressed:onAction,child:Text(action!))]);
}

class StatsCard extends StatelessWidget {
  final String title,value; final String? subtitle; final IconData icon; final Color color;
  const StatsCard({super.key,required this.title,required this.value,this.subtitle,required this.icon,required this.color});
  @override Widget build(BuildContext context)=>Container(constraints:const BoxConstraints(minHeight:105),padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:Color(0xFFEEEEEE))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:color.withValues(alpha:.10),borderRadius:BorderRadius.circular(10)),child:Icon(icon,color:color,size:20)),const Spacer(),Flexible(child:Text(title,textAlign:TextAlign.right,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600,color:Colors.grey)))]),const SizedBox(height:10),Text(value,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:21,fontWeight:FontWeight.w800)),if(subtitle!=null)Text(subtitle!,style:TextStyle(fontSize:11,color:color,fontWeight:FontWeight.w600))]));
}

class EmptyView extends StatelessWidget {
  final IconData icon; final String title;
  const EmptyView({super.key,required this.icon,required this.title});
  @override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:48,color:Colors.grey),const SizedBox(height:12),Text(title,textAlign:TextAlign.center,style:const TextStyle(color:Colors.grey,fontWeight:FontWeight.w600))])));
}
