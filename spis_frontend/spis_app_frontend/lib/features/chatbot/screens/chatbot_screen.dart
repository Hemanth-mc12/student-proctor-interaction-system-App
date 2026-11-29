// lib/features/chatbot/screens/chatbot_screen.dart

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';


// ============================================================
// BOT MESSAGE MODEL
// ============================================================

class _BotMessage {
  final String content;
  final bool isUser;
  final bool isAI;
  final DateTime time;

  _BotMessage({
    required this.content,
    required this.isUser,
    this.isAI = false,
    required this.time,
  });
}


// ============================================================
// CHATBOT SCREEN
// ============================================================

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}


// ============================================================
// CHATBOT STATE
// ============================================================

class _ChatbotScreenState extends State<ChatbotScreen> {

  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  final _msgs = <_BotMessage>[];

  int? _sessionId;

  bool _loading = false;


  // ==========================================================
  // STUDENT QUICK QUESTIONS
  //
  // These are based on functions already present in engine.py.
  // ==========================================================

  static const List<String> _studentSuggestions = [

    'What is my attendance?',

    'How to view my marks?',

    'Where are my notes?',

    'Who is my proctor?',

    'What is minimum attendance?',

    'Explain grading system',

    'What is my USN?',

    'What is my semester?',

    'What is my CGPA?',

    'What is my roll number?',

    'What is my section?',

    'What is my branch?',
  ];


  // ==========================================================
  // PROCTOR QUICK QUESTIONS
  //
  // These match the Proctor functions in engine.py.
  // ==========================================================

  static const List<String> _proctorSuggestions = [

    'Who are my students?',

    'How many students do I have?',

    'Show my assigned students.',

    'List my students.',

    'Which students have low attendance?',

    'Who have low attendance?',

    'Students below 75%',

    'Show low attendance students',

    'Who is below 75% attendance?',

    'Explain grading system',

    'What is minimum attendance?',

    'Who are my assigned students?',
  ];


  // ==========================================================
  // INIT
  // ==========================================================

  @override
  void initState() {
    super.initState();

    final auth = context.read<AuthProvider>();

    final role = auth.user?.role?.toLowerCase();

    if (role == 'proctor') {

      _msgs.add(
        _BotMessage(
          content:
              'Hi! 👋 I\'m your SPIS Proctor Assistant.\n\n'
              'I can help you with your assigned students, '
              'attendance, low-attendance students, grading '
              'and other academic information.',
          isUser: false,
          time: DateTime.now(),
        ),
      );

    } else {

      _msgs.add(
        _BotMessage(
          content:
              'Hi! 👋 I\'m your SPIS Assistant.\n\n'
              'I can help you with attendance, marks, '
              'your profile, proctor information, grading '
              'and more. How can I help you today?',
          isUser: false,
          time: DateTime.now(),
        ),
      );
    }
  }


  // ==========================================================
  // DISPOSE
  // ==========================================================

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }


  // ==========================================================
  // CURRENT USER ROLE
  // ==========================================================

  String get _userRole {

    final auth = context.read<AuthProvider>();

    return auth.user?.role.toLowerCase() ?? '';
  }


  bool get _isProctor {
    return _userRole == 'proctor';
  }


  // ==========================================================
  // QUICK QUESTIONS
  // ==========================================================

  List<String> get _suggestions {

    if (_isProctor) {
      return _proctorSuggestions;
    }

    return _studentSuggestions;
  }


  // ==========================================================
  // SEND MESSAGE
  // ==========================================================

  Future<void> _send([String? text]) async {

    final msg = (text ?? _ctrl.text).trim();

    if (msg.isEmpty || _loading) {
      return;
    }

    _ctrl.clear();

    setState(() {

      _msgs.add(
        _BotMessage(
          content: msg,
          isUser: true,
          time: DateTime.now(),
        ),
      );

      _loading = true;
    });

    _scrollBottom();


    try {

      // ======================================================
      // SEND MESSAGE TO DJANGO
      // ======================================================

      final res = await ApiClient().dio.post(
        '/chatbot/',
        data: {
          'message': msg,
          'session_id': _sessionId,
        },
      );


      if (!mounted) {
        return;
      }


      // ======================================================
      // GET RESPONSE
      // ======================================================

      final data = res.data;

      String reply = 'No response received from chatbot.';

      if (data is Map) {

        final serverReply = data['reply'];

        if (serverReply != null) {
          reply = serverReply.toString();
        }

        final session = data['session_id'];

        if (session is int) {
          _sessionId = session;
        } else if (session != null) {
          _sessionId = int.tryParse(
            session.toString(),
          );
        }
      }


      setState(() {

        _msgs.add(
          _BotMessage(
            content: reply,
            isUser: false,
            isAI: data is Map
                ? data['is_ai'] == true
                : false,
            time: DateTime.now(),
          ),
        );

        _loading = false;
      });


    } on DioException catch (e) {

      if (!mounted) {
        return;
      }

      final errorMessage = _getApiErrorMessage(e);

      setState(() {

        _msgs.add(
          _BotMessage(
            content: errorMessage,
            isUser: false,
            time: DateTime.now(),
          ),
        );

        _loading = false;
      });


    } catch (e) {

      if (!mounted) {
        return;
      }

      setState(() {

        _msgs.add(
          _BotMessage(
            content:
                'Unable to connect to the chatbot.\n\n'
                'Please check that the Django server is running '
                'and the phone is connected to the backend.',
            isUser: false,
            time: DateTime.now(),
          ),
        );

        _loading = false;
      });
    }

    _scrollBottom();
  }


  // ==========================================================
  // API ERROR MESSAGE
  // ==========================================================

  String _getApiErrorMessage(DioException e) {

    final statusCode = e.response?.statusCode;

    final responseData = e.response?.data;


    // --------------------------------------------------------
    // Django returned JSON
    // --------------------------------------------------------

    if (responseData is Map) {

      final detail = responseData['detail'];

      if (detail != null) {

        return 'Chatbot error ($statusCode):\n\n'
            '${detail.toString()}';
      }


      final error = responseData['error'];

      if (error != null) {

        return 'Chatbot error ($statusCode):\n\n'
            '${error.toString()}';
      }


      final reply = responseData['reply'];

      if (reply != null) {
        return reply.toString();
      }
    }


    // --------------------------------------------------------
    // HTTP error
    // --------------------------------------------------------

    if (statusCode != null) {

      return 'Chatbot server error: HTTP $statusCode.\n\n'
          'Please check the Django terminal for the exact error.';
    }


    // --------------------------------------------------------
    // Connection error
    // --------------------------------------------------------

    return 'Cannot connect to the Django server.\n\n'
        'Make sure:\n'
        '• Django is running\n'
        '• ADB reverse is active\n'
        '• The phone is connected\n'
        '• Port 8000 is available';
  }


  // ==========================================================
  // SCROLL TO BOTTOM
  // ==========================================================

  void _scrollBottom() {

    Future.delayed(
      const Duration(milliseconds: 150),
      () {

        if (_scroll.hasClients) {

          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      },
    );
  }


  // ==========================================================
  // CLEAR CHAT
  // ==========================================================

  void _clearChat() {

    setState(() {

      _msgs.clear();

      _sessionId = null;


      if (_isProctor) {

        _msgs.add(
          _BotMessage(
            content:
                'Chat cleared.\n\n'
                'I\'m ready to help you with your students, '
                'attendance and academic information.',
            isUser: false,
            time: DateTime.now(),
          ),
        );

      } else {

        _msgs.add(
          _BotMessage(
            content:
                'Chat cleared. How can I help you?',
            isUser: false,
            time: DateTime.now(),
          ),
        );
      }
    });
  }


  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      backgroundColor: const Color(0xFFF0F2F5),


      // ======================================================
      // APP BAR
      // ======================================================

      appBar: AppBar(

        title: Row(
          children: [

            Container(
              width: 34,
              height: 34,

              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppTheme.secondary,
                    AppTheme.primary,
                  ],
                ),

                borderRadius:
                    BorderRadius.circular(10),
              ),

              child: const Icon(
                Icons.smart_toy_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),

            const SizedBox(width: 10),


            Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [

                Text(
                  _isProctor
                      ? 'SPIS Proctor Assistant'
                      : 'SPIS Assistant',

                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                Text(
                  _isProctor
                      ? 'Student + Attendance Assistant'
                      : 'AI + Smart Replies',

                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ],
        ),


        backgroundColor: Colors.white,


        actions: [

          IconButton(
            icon: const Icon(
              Icons.refresh_outlined,
            ),

            onPressed: _clearChat,
          ),
        ],
      ),


      // ======================================================
      // BODY
      // ======================================================

      body: Column(
        children: [

          // ==================================================
          // MESSAGES
          // ==================================================

          Expanded(

            child: ListView.builder(

              controller: _scroll,

              padding:
                  const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),

              itemCount:
                  _msgs.length +
                  (_loading ? 1 : 0),

              itemBuilder: (_, i) {

                if (i == _msgs.length) {

                  return const _TypingIndicator();
                }

                return _ChatBubble(
                  msg: _msgs[i],
                );
              },
            ),
          ),


          // ==================================================
          // QUICK QUESTIONS
          // ==================================================

          if (_msgs.length <= 2)

            Container(

              width: double.infinity,

              color: Colors.white,

              padding:
                  const EdgeInsets.fromLTRB(
                12,
                8,
                12,
                4,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [

                  Text(
                    _isProctor
                        ? 'Proctor quick questions:'
                        : 'Quick questions:',

                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 6),


                  Wrap(
                    spacing: 8,
                    runSpacing: 6,

                    children:
                        _suggestions.map(
                      (s) {

                        return GestureDetector(

                          onTap: _loading
                              ? null
                              : () => _send(s),

                          child: Container(

                            padding:
                                const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),

                            decoration:
                                BoxDecoration(

                              color: AppTheme
                                  .primary
                                  .withOpacity(0.08),

                              borderRadius:
                                  BorderRadius.circular(16),

                              border: Border.all(
                                color: AppTheme
                                    .primary
                                    .withOpacity(0.2),
                              ),
                            ),

                            child: Text(
                              s,

                              style:
                                  const TextStyle(
                                color:
                                    AppTheme.primary,
                                fontSize: 12,
                                fontWeight:
                                    FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      },
                    ).toList(),
                  ),


                  const SizedBox(height: 4),
                ],
              ),
            ),


          // ==================================================
          // INPUT
          // ==================================================

          Container(

            color: Colors.white,

            padding: EdgeInsets.fromLTRB(
              12,
              8,
              12,
              MediaQuery.of(context)
                      .viewInsets
                      .bottom +
                  8,
            ),

            child: Row(
              children: [

                Expanded(

                  child: TextField(

                    controller: _ctrl,

                    maxLines: null,

                    textInputAction:
                        TextInputAction.send,

                    onSubmitted: (_) => _send(),

                    decoration:
                        InputDecoration(

                      hintText:
                          _isProctor
                              ? 'Ask about your students...'
                              : 'Ask anything...',

                      filled: true,

                      fillColor:
                          const Color(0xFFF0F2F5),

                      contentPadding:
                          const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),

                      border:
                          OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(24),
                        borderSide:
                            BorderSide.none,
                      ),
                    ),
                  ),
                ),


                const SizedBox(width: 8),


                GestureDetector(

                  onTap:
                      _loading ? null : _send,

                  child: Container(

                    width: 44,
                    height: 44,

                    decoration:
                        BoxDecoration(

                      color: _loading
                          ? Colors.grey.shade300
                          : AppTheme.primary,

                      shape: BoxShape.circle,
                    ),

                    child: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


// ============================================================
// CHAT BUBBLE
// ============================================================

class _ChatBubble extends StatelessWidget {

  final _BotMessage msg;

  const _ChatBubble({
    required this.msg,
  });


  @override
  Widget build(BuildContext context) {

    final isUser = msg.isUser;


    return Padding(

      padding:
          const EdgeInsets.only(bottom: 10),

      child: Row(

        mainAxisAlignment:
            isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,

        crossAxisAlignment:
            CrossAxisAlignment.end,

        children: [

          if (!isUser) ...[

            Container(

              width: 30,
              height: 30,

              decoration:
                  BoxDecoration(

                gradient:
                    const LinearGradient(
                  colors: [
                    AppTheme.secondary,
                    AppTheme.primary,
                  ],
                ),

                borderRadius:
                    BorderRadius.circular(10),
              ),

              child: const Icon(
                Icons.smart_toy_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),

            const SizedBox(width: 8),
          ],


          Flexible(

            child: Container(

              constraints:
                  BoxConstraints(
                maxWidth:
                    MediaQuery.of(context)
                            .size
                            .width *
                        0.75,
              ),

              padding:
                  const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),

              decoration:
                  BoxDecoration(

                color: isUser
                    ? AppTheme.primary
                    : Colors.white,

                borderRadius:
                    BorderRadius.only(

                  topLeft:
                      const Radius.circular(18),

                  topRight:
                      const Radius.circular(18),

                  bottomLeft:
                      Radius.circular(
                    isUser ? 18 : 4,
                  ),

                  bottomRight:
                      Radius.circular(
                    isUser ? 4 : 18,
                  ),
                ),

                boxShadow: [
                  BoxShadow(
                    color:
                        Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset:
                        const Offset(0, 2),
                  ),
                ],
              ),

              child: Column(

                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [

                  Text(
                    msg.content,

                    style: TextStyle(
                      color: isUser
                          ? Colors.white
                          : AppTheme.textPrimary,

                      fontSize: 14,

                      height: 1.5,
                    ),
                  ),


                  const SizedBox(height: 4),


                  Row(

                    mainAxisSize:
                        MainAxisSize.min,

                    children: [

                      if (!isUser && msg.isAI) ...[

                        const Icon(
                          Icons.auto_awesome,
                          size: 11,
                          color:
                              AppTheme.secondary,
                        ),

                        const SizedBox(width: 3),

                        const Text(
                          'AI',
                          style: TextStyle(
                            fontSize: 10,
                            color:
                                AppTheme.secondary,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),

                        const SizedBox(width: 6),
                      ],


                      Text(

                        '${msg.time.hour.toString().padLeft(2, '0')}:'
                        '${msg.time.minute.toString().padLeft(2, '0')}',

                        style: TextStyle(
                          fontSize: 10,

                          color: isUser
                              ? Colors.white60
                              : Colors.grey.shade400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// ============================================================
// TYPING INDICATOR
// ============================================================

class _TypingIndicator extends StatelessWidget {

  const _TypingIndicator();


  @override
  Widget build(BuildContext context) {

    return Row(
      children: [

        Container(

          width: 30,
          height: 30,

          decoration:
              BoxDecoration(

            gradient:
                const LinearGradient(
              colors: [
                AppTheme.secondary,
                AppTheme.primary,
              ],
            ),

            borderRadius:
                BorderRadius.circular(10),
          ),

          child: const Icon(
            Icons.smart_toy_rounded,
            color: Colors.white,
            size: 16,
          ),
        ),


        const SizedBox(width: 8),


        Container(

          padding:
              const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),

          decoration:
              BoxDecoration(

            color: Colors.white,

            borderRadius:
                BorderRadius.circular(18),

            boxShadow: [
              BoxShadow(
                color:
                    Colors.black.withOpacity(0.05),
                blurRadius: 4,
              ),
            ],
          ),

          child: Row(

            children: [

              ...List.generate(
                3,
                (i) => Container(

                  margin:
                      EdgeInsets.only(
                    right: i < 2 ? 4 : 0,
                  ),

                  width: 7,
                  height: 7,

                  decoration:
                      BoxDecoration(
                    color:
                        Colors.grey.shade400,
                    shape:
                        BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}