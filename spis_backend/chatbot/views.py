# chatbot/views.py

from rest_framework import permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework import generics, serializers

from django.conf import settings

from .models import (
    ChatbotSession,
    ChatbotMessage,
)

from .engine import (
    keyword_match,
    get_ai_response_sync,
    seed_rules,

    # Attendance
    is_attendance_question,
    get_attendance_response,

    # Personal Proctor
    is_proctor_question,
    get_proctor_response,

    # Proctor -> Assigned Students
    is_proctor_students_question,
    get_proctor_students_response,

    # Proctor -> Low Attendance Students
    is_low_attendance_students_question,
    get_low_attendance_students_response,

    # Grading
    is_grading_question,
    get_grading_response,

    # Student Profile
    is_profile_question,
    get_profile_response,

    # Professor
    is_professor_students_question,
    get_professor_students_response,
    is_professor_attendance_risk_question,
    get_professor_attendance_risk_response,
    is_professor_general_question,
    get_professor_general_response,

    # HOD
    is_hod_department_question,
    get_hod_department_response,
    is_hod_proctor_count_question,
    get_hod_proctor_count_response,
    is_hod_attendance_risk_question,
    get_hod_attendance_risk_response,
    is_hod_general_question,
    get_hod_general_response,
)


# ============================================================
# CHATBOT MESSAGE SERIALIZER
# ============================================================

class ChatbotMessageSerializer(serializers.ModelSerializer):

    class Meta:
        model = ChatbotMessage

        fields = [
            'id',
            'role',
            'content',
            'is_ai',
            'created_at',
        ]


# ============================================================
# CHATBOT SESSION SERIALIZER
# ============================================================

class ChatbotSessionSerializer(serializers.ModelSerializer):

    messages = ChatbotMessageSerializer(
        many=True,
        read_only=True
    )

    class Meta:
        model = ChatbotSession

        fields = [
            'id',
            'created_at',
            'messages',
        ]


# ============================================================
# MAIN CHATBOT API
# ============================================================

class ChatbotView(APIView):

    """
    Main chatbot endpoint.

    POST:

    {
        "message": "What is my attendance?",
        "session_id": 1
    }

    If session_id is not provided,
    a new chatbot session is created.
    """

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def post(self, request):

        # ====================================================
        # 1. MAKE SURE DEFAULT RULES EXIST
        # ====================================================

        seed_rules()

        # ====================================================
        # 2. GET REQUEST DATA
        # ====================================================

        message = request.data.get(
            'message',
            ''
        ).strip()

        session_id = request.data.get(
            'session_id'
        )

        # ====================================================
        # 3. VALIDATE MESSAGE
        # ====================================================

        if not message:

            return Response(
                {
                    'error': 'Message is required.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # 4. GET EXISTING SESSION
        # ====================================================

        session = None

        if session_id:

            session = ChatbotSession.objects.filter(
                id=session_id,
                user=request.user
            ).first()

        # ====================================================
        # 5. CREATE NEW SESSION IF REQUIRED
        # ====================================================

        if not session:

            session = ChatbotSession.objects.create(
                user=request.user
            )

        # ====================================================
        # 6. GET PREVIOUS CHAT HISTORY
        # ====================================================

        previous_messages = list(
            session.messages.order_by(
                'created_at'
            )
        )

        history = [
            {
                'role': m.role,
                'content': m.content,
            }
            for m in previous_messages
        ]

        # ====================================================
        # 7. SAVE USER MESSAGE
        # ====================================================

        ChatbotMessage.objects.create(
            session=session,
            role='user',
            content=message
        )

        # ====================================================
        # 8. RESPONSE LOGIC
        #
        # STUDENT:
        #   Attendance
        #   Personal Proctor
        #   Grading
        #   Profile
        #
        # PROCTOR:
        #   Low Attendance Students
        #   Assigned Students
        #   Personal Proctor information
        #   Grading
        #
        # THEN:
        #   Keyword rules
        #   AI fallback
        # ====================================================

        is_ai = False

        # ====================================================
        # 8. ROLE NORMALIZATION
        #
        # Never trust the exact spelling/case of role values.
        # This also supports common aliases such as faculty/teacher.
        # ====================================================

        raw_role = getattr(request.user, 'role', '')

        # Django TextChoices may expose a .value.
        if hasattr(raw_role, 'value'):
            raw_role = raw_role.value

        user_role = str(raw_role).strip().lower()

        ROLE_ALIASES = {
            'faculty': 'professor',
            'teacher': 'professor',
            'lecturer': 'professor',
            'prof': 'professor',
            'head of department': 'hod',
            'head_of_department': 'hod',
        }

        user_role = ROLE_ALIASES.get(
            user_role,
            user_role,
        )

        # ====================================================
        # 8A. PROCTOR ROLE
        # ====================================================

        if user_role == 'proctor':

            if is_low_attendance_students_question(message):
                bot_reply = get_low_attendance_students_response(
                    request.user
                )

            elif is_proctor_students_question(message):
                bot_reply = get_proctor_students_response(
                    request.user,
                    message
                )

            elif is_grading_question(message):
                bot_reply = get_grading_response()

            else:
                # IMPORTANT:
                # Do NOT send Proctor questions to the student
                # attendance/proctor/profile handlers.
                keyword_response = keyword_match(message)

                if keyword_response:
                    bot_reply = keyword_response
                else:
                    anthropic_api_key = getattr(
                        settings,
                        'ANTHROPIC_API_KEY',
                        ''
                    )

                    if anthropic_api_key:
                        bot_reply = get_ai_response_sync(
                            request.user,
                            message,
                            history
                        )
                        is_ai = True
                    else:
                        bot_reply = (
                            "I can help you with Proctor features:\n\n"
                            "• Assigned students\n"
                            "• Low-attendance students\n"
                            "• Students below 5 CGPA\n"
                            "• Top-performing students\n"
                            "• Attendance information\n"
                            "• Grading system"
                        )

        # ====================================================
        # 8B. PROFESSOR ROLE
        # ====================================================

        elif user_role == 'professor':

            if is_professor_attendance_risk_question(message):
                bot_reply = get_professor_attendance_risk_response(
                    request.user
                )

            elif is_professor_students_question(message):
                bot_reply = get_professor_students_response(
                    request.user,
                    message
                )

            elif is_professor_general_question(message):
                bot_reply = get_professor_general_response(
                    message
                )

            elif is_grading_question(message):
                bot_reply = get_grading_response()

            else:
                # IMPORTANT:
                # Do NOT run student attendance/profile/proctor
                # handlers for a Professor.
                anthropic_api_key = getattr(
                    settings,
                    'ANTHROPIC_API_KEY',
                    ''
                )

                if anthropic_api_key:
                    bot_reply = get_ai_response_sync(
                        request.user,
                        message,
                        history
                    )
                    is_ai = True
                else:
                    bot_reply = (
                        "I can help you with Professor features:\n\n"
                        "• Assigned students\n"
                        "• Attendance risk\n"
                        "• Upload notes/materials\n"
                        "• Upload/update marks\n"
                        "• Meetings\n"
                        "• Assigned subjects\n"
                        "• Grading system"
                    )

        # ====================================================
        # 8C. HOD ROLE
        # ====================================================

        elif user_role == 'hod':

            if is_hod_attendance_risk_question(message):
                bot_reply = get_hod_attendance_risk_response(
                    request.user
                )

            elif is_hod_department_question(message):
                bot_reply = get_hod_department_response(
                    request.user,
                    message
                )

            elif is_hod_proctor_count_question(message):
                bot_reply = get_hod_proctor_count_response(
                    request.user
                )

            elif is_hod_general_question(message):
                bot_reply = get_hod_general_response(
                    message
                )

            elif is_grading_question(message):
                bot_reply = get_grading_response()

            else:
                # IMPORTANT:
                # Do NOT run student attendance/profile/proctor
                # handlers for an HOD.
                anthropic_api_key = getattr(
                    settings,
                    'ANTHROPIC_API_KEY',
                    ''
                )

                if anthropic_api_key:
                    bot_reply = get_ai_response_sync(
                        request.user,
                        message,
                        history
                    )
                    is_ai = True
                else:
                    bot_reply = (
                        "I can help you with HOD features:\n\n"
                        "• Department student count/list\n"
                        "• Department proctor count\n"
                        "• Department attendance risk\n"
                        "• Reassign students\n"
                        "• Proctor monitoring\n"
                        "• Department statistics\n"
                        "• Grading system"
                    )

        # ====================================================
        # 8D. STUDENT ROLE
        # ====================================================

        elif user_role == 'student':

            if is_attendance_question(message):
                bot_reply = get_attendance_response(
                    request.user,
                    message
                )

            elif is_proctor_question(message):
                bot_reply = get_proctor_response(
                    request.user
                )

            elif is_grading_question(message):
                bot_reply = get_grading_response()

            elif is_profile_question(message):
                bot_reply = get_profile_response(
                    request.user,
                    message
                )

            else:
                keyword_response = keyword_match(message)

                if keyword_response:
                    bot_reply = keyword_response
                else:
                    anthropic_api_key = getattr(
                        settings,
                        'ANTHROPIC_API_KEY',
                        ''
                    )

                    if anthropic_api_key:
                        bot_reply = get_ai_response_sync(
                            request.user,
                            message,
                            history
                        )
                        is_ai = True
                    else:
                        bot_reply = (
                            "I can help you with Student features:\n\n"
                            "• Attendance\n"
                            "• Assigned proctor\n"
                            "• USN, semester and CGPA\n"
                            "• Grading system\n"
                            "• Marks and results\n"
                            "• Notes and materials"
                        )

        # ====================================================
        # 8E. OTHER/UNKNOWN ROLE
        # ====================================================

        else:
            anthropic_api_key = getattr(
                settings,
                'ANTHROPIC_API_KEY',
                ''
            )

            if anthropic_api_key:
                bot_reply = get_ai_response_sync(
                    request.user,
                    message,
                    history
                )
                is_ai = True
            else:
                bot_reply = (
                    "Your account role is not recognized by the "
                    "chatbot. Please contact the administrator."
                )

        # ====================================================
        # 9. SAVE BOT RESPONSE
        # ====================================================

        ChatbotMessage.objects.create(
            session=session,
            role='bot',
            content=bot_reply,
            is_ai=is_ai,
        )

        # ====================================================
        # 10. RETURN RESPONSE
        # ====================================================

        return Response(
            {
                'session_id': session.id,
                'reply': bot_reply,
                'is_ai': is_ai,
            },
            status=status.HTTP_200_OK
        )


# ============================================================
# CHATBOT HISTORY
# ============================================================

class ChatHistoryView(generics.ListAPIView):

    """
    Get messages from one chatbot session.
    """

    serializer_class = ChatbotMessageSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        session_id = self.kwargs[
            'session_id'
        ]

        session = ChatbotSession.objects.filter(
            id=session_id,
            user=self.request.user
        ).first()

        if not session:

            return ChatbotMessage.objects.none()

        return session.messages.order_by(
            'created_at'
        )


# ============================================================
# MY CHATBOT SESSIONS
# ============================================================

class MySessions(generics.ListAPIView):

    """
    Return the current user's latest
    chatbot sessions.
    """

    serializer_class = ChatbotSessionSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        return ChatbotSession.objects.filter(
            user=self.request.user
        ).order_by(
            '-created_at'
        )[:10]