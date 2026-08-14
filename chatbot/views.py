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

        user_role = str(
            getattr(request.user, 'role', '')
        ).lower()

        # ====================================================
        # 8A. PROCTOR - LOW ATTENDANCE
        #
        # IMPORTANT:
        # Check this BEFORE normal attendance.
        #
        # Example:
        # "Which students have low attendance?"
        # ====================================================

        if (
            user_role == 'proctor'
            and is_low_attendance_students_question(
                message
            )
        ):

            bot_reply = (
                get_low_attendance_students_response(
                    request.user
                )
            )

        # ====================================================
        # 8B. PROCTOR - ASSIGNED STUDENTS
        #
        # Example:
        # "Who are my students?"
        # "How many students do I have?"
        # ====================================================

        elif (
            user_role == 'proctor'
            and is_proctor_students_question(
                message
            )
        ):

            bot_reply = (
                get_proctor_students_response(
                    request.user,
                    message
                )
            )

        # ====================================================
        # 8C. PERSONAL ATTENDANCE
        #
        # Mainly for students.
        #
        # Example:
        # "What is my attendance?"
        # ====================================================

        elif is_attendance_question(message):

            bot_reply = get_attendance_response(
                request.user,
                message
            )

        # ====================================================
        # 8D. PERSONAL PROCTOR
        #
        # Example:
        # "Who is my proctor?"
        # ====================================================

        elif is_proctor_question(message):

            bot_reply = get_proctor_response(
                request.user
            )

        # ====================================================
        # 8E. GRADING SYSTEM
        #
        # Example:
        # "Explain grading system"
        # ====================================================

        elif is_grading_question(message):

            bot_reply = get_grading_response()

        # ====================================================
        # 8F. STUDENT PROFILE
        #
        # Example:
        # "What is my USN?"
        # "What is my semester?"
        # "What is my CGPA?"
        # ====================================================

        elif is_profile_question(message):

            bot_reply = get_profile_response(
                request.user,
                message
            )

        # ====================================================
        # 8G. NORMAL KEYWORD MATCHING
        # ====================================================

        else:

            keyword_response = keyword_match(
                message
            )

            if keyword_response:

                bot_reply = keyword_response

            else:

                # ====================================================
                # 8H. AI FALLBACK
                #
                # IMPORTANT:
                # getattr() prevents Django from crashing when
                # ANTHROPIC_API_KEY is not defined in settings.py.
                # ====================================================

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
                        "I don't have a specific answer "
                        "for that yet.\n\n"
                        "You can ask me about:\n"
                        "• Attendance\n"
                        "• Your proctor\n"
                        "• Your students\n"
                        "• Low-attendance students\n"
                        "• Grading system\n"
                        "• USN\n"
                        "• Semester\n"
                        "• CGPA"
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