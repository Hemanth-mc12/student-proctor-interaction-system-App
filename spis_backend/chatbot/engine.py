# apps/chatbot/engine.py

# Hybrid chatbot:
# 1. Personal database answers
# 2. Fixed SPIS information
# 3. Keyword rules
# 4. Claude AI fallback

import re

from django.conf import settings

from .models import KeywordRule
from attendance.models import AttendanceRecord


# ─────────────────────────────────────────────
# DEFAULT KEYWORD RULES
# ─────────────────────────────────────────────

DEFAULT_RULES = [
    {
        'keywords': 'attendance, attendence, absent, present, percentage, classes',
        'response': (
            'You can ask me about your actual attendance percentage, '
            'subject-wise attendance, present classes, or absent classes.'
        ),
        'category': 'attendance',
        'priority': 10,
    },

    {
        'keywords': 'marks, exam, result, score',
        'response': (
            'You can view your marks in the "Marks" section. '
            'It shows subject-wise marks and semester results.'
        ),
        'category': 'marks',
        'priority': 10,
    },

    {
        'keywords': 'notes, material, lab manual, download, pdf, syllabus',
        'response': (
            'Notes, lab manuals, and study materials are available '
            'under the "Notes" section.'
        ),
        'category': 'notes',
        'priority': 10,
    },

    {
        'keywords': 'proctor, teacher, contact, message, chat',
        'response': (
            'You can message your assigned proctor from the "Chat" section.'
        ),
        'category': 'chat',
        'priority': 10,
    },

    {
        'keywords': 'fee, fees, payment, challan, due',
        'response': (
            'For fee-related queries, please contact the accounts office '
            'or college administration.'
        ),
        'category': 'fees',
        'priority': 8,
    },

    {
        'keywords': 'hall ticket, admit card, exam schedule, timetable',
        'response': (
            'Please check the examination cell or official college '
            'notifications for hall tickets and exam schedules.'
        ),
        'category': 'exam',
        'priority': 8,
    },

    {
        'keywords': 'holiday, leave, vacation, break',
        'response': (
            'Holiday and leave information is normally shared through '
            'college or proctor announcements.'
        ),
        'category': 'leave',
        'priority': 7,
    },

    {
        'keywords': 'password, login, forgot, reset, account',
        'response': (
            'If you have trouble logging in, contact your proctor or '
            'department administrator.'
        ),
        'category': 'account',
        'priority': 9,
    },

    {
        'keywords': 'hello, hi, hey, good morning, good evening, greetings',
        'response': (
            "Hello! 👋 I'm the SPIS Assistant.\n\n"
            "I can help you with:\n"
            "• Attendance\n"
            "• Marks and results\n"
            "• Notes and materials\n"
            "• Proctor information\n"
            "• Academic information\n\n"
            "What would you like to know?"
        ),
        'category': 'greeting',
        'priority': 5,
    },

    {
        'keywords': 'thank, thanks, thank you, okay, ok, bye',
        'response': (
            "You're welcome! 😊 Feel free to ask if you have more questions."
        ),
        'category': 'greeting',
        'priority': 5,
    },
]


# ─────────────────────────────────────────────
# SEED DEFAULT RULES
# ─────────────────────────────────────────────

def seed_rules():
    """Seed keyword rules if DB is empty."""

    if not KeywordRule.objects.exists():

        for rule in DEFAULT_RULES:
            KeywordRule.objects.create(**rule)


# ─────────────────────────────────────────────
# KEYWORD MATCH
# ─────────────────────────────────────────────

def keyword_match(user_message: str) -> str | None:
    """Check if message matches any keyword rule."""

    msg_lower = user_message.lower()

    rules = KeywordRule.objects.filter(
        is_active=True
    ).order_by(
        '-priority'
    )

    for rule in rules:

        for kw in rule.keywords.split(','):

            kw = kw.strip().lower()

            if kw and re.search(
                r'\b' + re.escape(kw) + r'\b',
                msg_lower
            ):
                return rule.response

    return None


# ─────────────────────────────────────────────
# ATTENDANCE QUESTION DETECTION
# ─────────────────────────────────────────────

def is_attendance_question(message: str) -> bool:
    """
    Detect whether the user is asking about attendance.
    """

    text = message.lower().strip()

    attendance_words = [
        'attendance',
        'attendence',
        'absent',
        'present',
        'attendance percentage',
        'attendance percent',
        'how many classes',
        'classes attended',
        'classes missed',
        'low attendance',
    ]

    return any(
        word in text
        for word in attendance_words
    )


# ─────────────────────────────────────────────
# FIND ATTENDANCE SUBJECT
# ─────────────────────────────────────────────

def find_attendance_subject(message: str):
    """
    Find a subject mentioned in the attendance question.
    """

    from attendance.models import Subject

    text = message.lower()

    subjects = Subject.objects.all()

    for subject in subjects:

        name = subject.name.lower()
        code = subject.code.lower()

        if name in text or code in text:
            return subject

    return None


# ─────────────────────────────────────────────
# PERSONAL ATTENDANCE
# ─────────────────────────────────────────────

def get_attendance_response(
    user,
    message: str
) -> str:

    """
    Return the logged-in student's actual attendance.

    present + late + od = attended
    """

    records = AttendanceRecord.objects.filter(
        student=user
    ).select_related(
        'subject'
    )

    # No attendance records
    if not records.exists():

        return (
            "I couldn't find any attendance records "
            "for your account yet.\n\n"
            "Please ask your proctor if your attendance "
            "has been marked."
        )

    selected_subject = find_attendance_subject(
        message
    )

    # ─────────────────────────────────────────
    # SUBJECT-SPECIFIC ATTENDANCE
    # ─────────────────────────────────────────

    if selected_subject:

        subject_records = records.filter(
            subject=selected_subject
        )

        total = subject_records.count()

        if total == 0:

            return (
                f"I couldn't find attendance records for "
                f"{selected_subject.code} - "
                f"{selected_subject.name}."
            )

        present = subject_records.filter(
            status__in=[
                'present',
                'late',
                'od',
            ]
        ).count()

        absent = total - present

        percentage = round(
            present / total * 100,
            1
        )

        if percentage >= 75:

            status_message = (
                "You are above the required "
                "75% attendance."
            )

        else:

            status_message = (
                "Your attendance is below the "
                "required 75%. Please contact "
                "your proctor."
            )

        return (
            f"Your attendance for "
            f"{selected_subject.code} - "
            f"{selected_subject.name} is "
            f"{percentage:.1f}%.\n\n"
            f"Attended: {present}/{total}\n"
            f"Absent: {absent}\n\n"
            f"{status_message}"
        )

    # ─────────────────────────────────────────
    # OVERALL ATTENDANCE
    # ─────────────────────────────────────────

    total = records.count()

    present = records.filter(
        status__in=[
            'present',
            'late',
            'od',
        ]
    ).count()

    absent = total - present

    percentage = round(
        present / total * 100,
        1
    )

    if percentage >= 75:

        status_message = (
            "You are above the required "
            "75% attendance."
        )

    else:

        status_message = (
            "Your attendance is below the "
            "required 75%. Please contact "
            "your proctor."
        )

    # ─────────────────────────────────────────
    # SUBJECT-WISE BREAKDOWN
    # ─────────────────────────────────────────

    subject_lines = []

    subject_ids = records.values_list(
        'subject_id',
        flat=True
    ).distinct()

    for subject_id in subject_ids:

        first_record = records.filter(
            subject_id=subject_id
        ).first()

        if not first_record:
            continue

        subject_obj = first_record.subject

        subject_records = records.filter(
            subject_id=subject_id
        )

        subject_total = subject_records.count()

        subject_present = subject_records.filter(
            status__in=[
                'present',
                'late',
                'od',
            ]
        ).count()

        if subject_total > 0:

            subject_percentage = round(
                subject_present /
                subject_total *
                100,
                1
            )

        else:

            subject_percentage = 0.0

        subject_lines.append(
            f"• {subject_obj.code}: "
            f"{subject_percentage:.1f}% "
            f"({subject_present}/{subject_total})"
        )

    # ─────────────────────────────────────────
    # FINAL RESPONSE
    # ─────────────────────────────────────────

    response = (
        f"Your overall attendance is "
        f"{percentage:.1f}%.\n\n"
        f"Attended: {present}/{total}\n"
        f"Absent: {absent}\n\n"
        f"{status_message}"
    )

    if subject_lines:

        response += (
            "\n\nSubject-wise attendance:\n"
            + "\n".join(subject_lines)
        )

    return response


# ─────────────────────────────────────────────
# PROCTOR QUESTION DETECTION
# ─────────────────────────────────────────────

def is_proctor_question(message: str) -> bool:
    """
    Detect questions asking about the student's
    assigned proctor.
    """

    text = message.lower().strip()

    proctor_phrases = [
        'who is my proctor',
        'my proctor',
        'my assigned proctor',
        'assigned proctor',
        'which proctor',
        'proctor name',
        'proctor details',
        'proctor information',
        'contact my proctor',
        'contact proctor',
        'proctor email',
        'proctor phone',
        'proctor number',
    ]

    return any(
        phrase in text
        for phrase in proctor_phrases
    )


# ─────────────────────────────────────────────
# PERSONAL PROCTOR RESPONSE
# ─────────────────────────────────────────────

def get_proctor_response(user) -> str:
    """
    Get the student's assigned proctor
    from ProctorStudentMapping.
    """

    from accounts.models import ProctorStudentMapping

    mapping = (
        ProctorStudentMapping.objects
        .select_related('proctor')
        .filter(
            student=user
        )
        .first()
    )

    if not mapping:

        return (
            "You currently do not have a proctor "
            "assigned in the SPIS system.\n\n"
            "Please contact your HOD or department office."
        )

    proctor = mapping.proctor

    proctor_name = (
        proctor.full_name
        or proctor.get_full_name()
        or proctor.username
    )

    response = (
        f"Your assigned proctor is {proctor_name}."
    )

    if proctor.email:

        response += (
            f"\n\nEmail: {proctor.email}"
        )

    if proctor.phone:

        response += (
            f"\nPhone: {proctor.phone}"
        )

    return response


# ─────────────────────────────────────────────
# GRADING QUESTION DETECTION
# ─────────────────────────────────────────────

def is_grading_question(message: str) -> bool:
    """
    Detect questions about the SPIS grading system.
    """

    text = message.lower().strip()

    grading_phrases = [
        'grading system',
        'grading',
        'grade system',
        'grade scale',
        'grading scale',
        'grading scheme',
        'grading pattern',
        'explain grading',
        'explain the grading',
        'how grades work',
        'what is o grade',
        'what is a+ grade',
        'what is a grade',
        'what is b+ grade',
        'what is b grade',
        'what is c grade',
        'what is p grade',
        'what is f grade',
        'minimum passing',
        'passing percentage',
    ]

    return any(
        phrase in text
        for phrase in grading_phrases
    )


# ─────────────────────────────────────────────
# GRADING RESPONSE
# ─────────────────────────────────────────────

def get_grading_response() -> str:
    """
    Return the grading system configured
    for the SPIS chatbot.
    """

    return (
        "Here is the SPIS grading system:\n\n"
        "• O — 90% and above\n"
        "• A+ — 80% to 89%\n"
        "• A — 70% to 79%\n"
        "• B+ — 60% to 69%\n"
        "• B — 55% to 59%\n"
        "• C — 50% to 54%\n"
        "• P — 40% to 49%\n"
        "• F — Below 40%\n\n"
        "Minimum passing percentage: 40%.\n\n"
        "CGPA is calculated from semester SGPAs."
    )


# ─────────────────────────────────────────────
# CLAUDE SYSTEM PROMPT
# ─────────────────────────────────────────────

def build_system_prompt(user) -> str:

    return f"""
You are SPIS Assistant, an intelligent academic helper for the
Student Proctor Interaction System (SPIS).

The user talking to you is:

{user.full_name}

Role:

{user.role}

Responsibilities:

Role-specific responsibilities:

STUDENT:
- Personal attendance, marks, profile, USN, semester, CGPA and assigned proctor.

PROCTOR:
- Assigned students, student attendance risk, low CGPA students, top-performing students and proctor features.

PROFESSOR:
- Students under assigned subjects, attendance risk, notes/materials, marks, meetings and subjects.

HOD:
- Department students, department proctors, department attendance risk, proctor monitoring, reassignment and department statistics.

Never answer a role-specific database question using another role's data.

College academic rules:

- Minimum attendance required: 75% per subject.
- O — 90% and above.
- A+ — 80% to 89%.
- A — 70% to 79%.
- B+ — 60% to 69%.
- B — 55% to 59%.
- C — 50% to 54%.
- P — 40% to 49%.
- F — below 40%.

SPIS features:

- Dashboard
- Attendance
- Marks
- Chat
- Notes
- Progress
- Chatbot

Always:

- Be friendly.
- Use simple English.
- Be concise.
- Never invent specific attendance or marks.
- For personal attendance and marks, use database information
  supplied by the application.
- If information is unavailable, tell the user to contact their proctor.
"""


# ─────────────────────────────────────────────
# ASYNC AI RESPONSE
# ─────────────────────────────────────────────

async def get_ai_response(
    user,
    message: str,
    history: list
) -> str:

    try:

        import anthropic

        client = anthropic.AsyncAnthropic(
            api_key=settings.ANTHROPIC_API_KEY
        )

        messages = []

        for h in history[-10:]:

            messages.append({
                'role':
                    'user'
                    if h['role'] == 'user'
                    else 'assistant',

                'content':
                    h['content'],
            })

        messages.append({
            'role': 'user',
            'content': message,
        })

        response = await client.messages.create(
            model='claude-sonnet-4-20250514',
            max_tokens=500,
            system=build_system_prompt(user),
            messages=messages,
        )

        return response.content[0].text

    except Exception:

        return (
            "I'm having trouble connecting to the AI service "
            "right now. Please try again in a moment, or "
            "contact your proctor."
        )


# ─────────────────────────────────────────────
# SYNCHRONOUS AI RESPONSE
# ─────────────────────────────────────────────

def get_ai_response_sync(
    user,
    message: str,
    history: list
) -> str:

    try:

        import anthropic

        client = anthropic.Anthropic(
            api_key=settings.ANTHROPIC_API_KEY
        )

        messages = []

        for h in history[-10:]:

            messages.append({
                'role':
                    'user'
                    if h['role'] == 'user'
                    else 'assistant',

                'content':
                    h['content'],
            })

        messages.append({
            'role': 'user',
            'content': message,
        })

        response = client.messages.create(
            model='claude-sonnet-4-20250514',
            max_tokens=500,
            system=build_system_prompt(user),
            messages=messages,
        )

        return response.content[0].text

    except Exception:

        return (
            "I'm having trouble with the AI service right now. "
            "Please try again shortly or ask your proctor directly."
        )
    
# ─────────────────────────────────────────────
# PROCTOR QUESTION
# ─────────────────────────────────────────────

def is_proctor_question(message: str) -> bool:
    """
    Detect questions about the student's assigned proctor.
    """

    text = message.lower().strip()

    phrases = [
        'who is my proctor',
        'my proctor',
        'my assigned proctor',
        'assigned proctor',
        'which proctor',
        'proctor name',
        'proctor details',
        'proctor information',
        'contact my proctor',
        'contact proctor',
        'proctor email',
        'proctor phone',
        'proctor number',
    ]

    return any(
        phrase in text
        for phrase in phrases
    )


# ─────────────────────────────────────────────
# GET PROCTOR FROM DATABASE
# ─────────────────────────────────────────────

def get_proctor_response(user) -> str:
    """
    Get the logged-in student's assigned proctor
    from ProctorStudentMapping.
    """

    from accounts.models import ProctorStudentMapping

    mapping = (
        ProctorStudentMapping.objects
        .select_related('proctor')
        .filter(student=user)
        .first()
    )

    # No mapping found
    if not mapping:
        return (
            "You currently do not have a proctor "
            "assigned in the SPIS system.\n\n"
            "Please contact your HOD or department office."
        )

    proctor = mapping.proctor

    # Get proctor name
    proctor_name = (
        proctor.full_name
        or proctor.get_full_name()
        or proctor.username
    )

    response = (
        f"Your assigned proctor is {proctor_name}."
    )

    # Email
    if proctor.email:
        response += (
            f"\n\nEmail: {proctor.email}"
        )

    # Phone
    if proctor.phone:
        response += (
            f"\nPhone: {proctor.phone}"
        )

    return response


# ─────────────────────────────────────────────
# GRADING QUESTION
# ─────────────────────────────────────────────

def is_grading_question(message: str) -> bool:
    """
    Detect questions about the grading system.
    """

    text = message.lower().strip()

    phrases = [
        'grading system',
        'grading',
        'grade system',
        'grade scale',
        'grading scale',
        'grading scheme',
        'grading pattern',
        'explain grading',
        'explain the grading',
        'how grades work',
        'what is o grade',
        'what is a+ grade',
        'what is a grade',
        'what is b+ grade',
        'what is b grade',
        'what is c grade',
        'what is p grade',
        'what is f grade',
        'minimum passing',
        'passing percentage',
    ]

    return any(
        phrase in text
        for phrase in phrases
    )


# ─────────────────────────────────────────────
# GRADING RESPONSE
# ─────────────────────────────────────────────

def get_grading_response() -> str:

    return (
        "Here is the SPIS grading system:\n\n"
        "• O — 90% and above\n"
        "• A+ — 80% to 89%\n"
        "• A — 70% to 79%\n"
        "• B+ — 60% to 69%\n"
        "• B — 55% to 59%\n"
        "• C — 50% to 54%\n"
        "• P — 40% to 49%\n"
        "• F — Below 40%\n\n"
        "Minimum passing percentage: 40%.\n\n"
        "CGPA is calculated from semester SGPAs."
    )
# ─────────────────────────────────────────────
# STUDENT PROFILE QUESTIONS
# ─────────────────────────────────────────────

def is_profile_question(message: str) -> bool:
    """
    Detect questions about the logged-in student's
    personal academic profile.
    """

    text = message.lower().strip()

    profile_phrases = [
        'what is my usn',
        'what is my u s n',
        'my usn',
        'my usn number',

        'what is my semester',
        'which semester am i in',
        'which semester i am in',
        'my semester',

        'what is my cgpa',
        'what is my c g p a',
        'my cgpa',

        'what is my name',
        'what is my full name',
        'my name',

        'what is my roll number',
        'what is my roll no',
        'my roll number',
        'my roll no',

        'what is my section',
        'my section',

        'what is my email',
        'my email',

        'what is my phone',
        'my phone number',

        'what is my branch',
        'which branch am i in',
        'my branch',

        'what is my department',
        'which department am i in',
        'my department',
    ]

    return any(
        phrase in text
        for phrase in profile_phrases
    )


# ─────────────────────────────────────────────
# GET STUDENT PROFILE
# ─────────────────────────────────────────────

def get_profile_response(user, message: str) -> str:
    """
    Return actual information from StudentProfile.
    """

    from students.models import StudentProfile

    profile = (
        StudentProfile.objects
        .select_related('user')
        .filter(user=user)
        .first()
    )

    if not profile:
        return (
            "I couldn't find your student profile "
            "in the SPIS system.\n\n"
            "Please contact your proctor or department office."
        )

    text = message.lower().strip()

    # ─────────────────────────────────────────
    # USN
    # ─────────────────────────────────────────

    if (
        'usn' in text
        or 'u s n' in text
    ):
        return (
            f"Your USN is {profile.usn}."
        )

    # ─────────────────────────────────────────
    # SEMESTER
    # ─────────────────────────────────────────

    if 'semester' in text:

        return (
            f"You are currently in "
            f"semester {profile.semester}."
        )

    # ─────────────────────────────────────────
    # CGPA
    # ─────────────────────────────────────────

    if 'cgpa' in text:

        return (
            f"Your current CGPA is "
            f"{profile.cgpa}."
        )

    # ─────────────────────────────────────────
    # NAME
    # ─────────────────────────────────────────

    if 'name' in text:

        return (
            f"Your name is {profile.full_name}."
        )

    # ─────────────────────────────────────────
    # ROLL NUMBER
    # ─────────────────────────────────────────

    if (
        'roll number' in text
        or 'roll no' in text
    ):

        return (
            f"Your roll number is "
            f"{profile.roll_number}."
        )

    # ─────────────────────────────────────────
    # SECTION
    # ─────────────────────────────────────────

    if 'section' in text:

        return (
            f"Your section is "
            f"{profile.section}."
        )

    # ─────────────────────────────────────────
    # EMAIL
    # ─────────────────────────────────────────

    if 'email' in text:

        return (
            f"Your registered email is "
            f"{profile.email}."
        )

    # ─────────────────────────────────────────
    # PHONE
    # ─────────────────────────────────────────

    if (
        'phone' in text
        or 'mobile' in text
        or 'phone number' in text
    ):

        phone = getattr(
            user,
            'phone',
            ''
        )

        if phone:

            return (
                f"Your registered phone number "
                f"is {phone}."
            )

        return (
            "Your phone number is not available "
            "in your profile."
        )

    # ─────────────────────────────────────────
    # BRANCH / DEPARTMENT
    # ─────────────────────────────────────────

    if (
        'branch' in text
        or 'department' in text
    ):

        department = getattr(
            user.department,
            'name',
            None
        )

        if department:

            return (
                f"Your department is "
                f"{department}."
            )

        return (
            "Your department information is "
            "not available in your profile."
        )

    # ─────────────────────────────────────────
    # FALLBACK
    # ─────────────────────────────────────────

    return (
        f"Your profile information is:\n\n"
        f"Name: {profile.full_name}\n"
        f"USN: {profile.usn}\n"
        f"Roll Number: {profile.roll_number}\n"
        f"Semester: {profile.semester}\n"
        f"Section: {profile.section}\n"
        f"CGPA: {profile.cgpa}\n"
        f"Email: {profile.email}"
    )

# ─────────────────────────────────────────────
# PROCTOR CHATBOT
# ─────────────────────────────────────────────

def is_proctor_students_question(message: str) -> bool:
    """
    Detect questions where a proctor asks about
    their assigned students.
    """

    text = message.lower().strip()

    phrases = [
        'who are my students',
        'show my students',
        'list my students',
        'my students',
        'assigned students',
        'who are my assigned students',
        'show assigned students',
        'list assigned students',
        'how many students do i have',
        'how many students are assigned to me',
        'student count',
        'number of students',
    ]

    return any(
        phrase in text
        for phrase in phrases
    )


def get_proctor_students_response(user, message: str) -> str:
    """
    Return the students assigned to the logged-in proctor.
    """

    from accounts.models import ProctorStudentMapping

    mappings = (
        ProctorStudentMapping.objects
        .select_related('student')
        .filter(proctor=user)
        .order_by('student__first_name')
    )

    if not mappings.exists():
        return (
            "You currently have no students assigned "
            "to you in the SPIS system."
        )

    students = [mapping.student for mapping in mappings]

    text = message.lower().strip()

    # Count question
    if (
        'how many' in text
        or 'count' in text
        or 'number of students' in text
    ):
        return (
            f"You currently have "
            f"{len(students)} student"
            f"{'s' if len(students) != 1 else ''} "
            f"assigned to you."
        )

    # Student list
    lines = []

    for index, student in enumerate(
        students,
        start=1
    ):
        name = (
            student.full_name
            or student.username
        )

        lines.append(
            f"{index}. {name} "
            f"({student.username})"
        )

    return (
        f"You have {len(students)} "
        f"assigned student"
        f"{'s' if len(students) != 1 else ''}:\n\n"
        + "\n".join(lines)
    )

# ─────────────────────────────────────────────
# PROCTOR → LOW ATTENDANCE STUDENTS
# ─────────────────────────────────────────────

def is_low_attendance_students_question(message: str) -> bool:
    """
    Detect questions where a proctor asks for
    students with low attendance.
    """

    text = message.lower().strip()

    phrases = [
        'low attendance students',
        'students with low attendance',
        'student with low attendance',
        'who has low attendance',
        'who have low attendance',
        'which students have low attendance',
        'which student has low attendance',
        'show low attendance',
        'show low attendance students',
        'students below 75',
        'student below 75',
        'students below 75%',
        'student below 75%',
        'attendance below 75',
        'attendance below 75%',
        'below 75 attendance',
        'below 75% attendance',
        'students under 75',
        'students under 75%',
        'who is below 75 attendance',
    ]

    return any(
        phrase in text
        for phrase in phrases
    )


def get_low_attendance_students_response(user) -> str:
    """
    Return students assigned to this proctor
    whose overall attendance is below 75%.

    Attendance calculation:
        Present + Late + OD = Attended
        Percentage = Attended / Total × 100
    """

    from accounts.models import ProctorStudentMapping
    from attendance.models import AttendanceRecord

    # ─────────────────────────────────────
    # Get only this proctor's students
    # ─────────────────────────────────────

    mappings = (
        ProctorStudentMapping.objects
        .select_related('student')
        .filter(proctor=user)
    )

    if not mappings.exists():
        return (
            "You currently have no students "
            "assigned to you."
        )

    low_students = []

    # ─────────────────────────────────────
    # Calculate attendance student by student
    # ─────────────────────────────────────

    for mapping in mappings:

        student = mapping.student

        records = AttendanceRecord.objects.filter(
            student=student
        )

        total = records.count()

        # No attendance records
        if total == 0:
            continue

        attended = records.filter(
            status__in=[
                'present',
                'late',
                'od',
            ]
        ).count()

        percentage = round(
            (attended / total) * 100,
            1
        )

        # Below 75%
        if percentage < 75:

            low_students.append({
                'student': student,
                'percentage': percentage,
                'attended': attended,
                'total': total,
            })

    # ─────────────────────────────────────
    # No low-attendance students
    # ─────────────────────────────────────

    if not low_students:

        return (
            "Good news! None of your assigned "
            "students currently have attendance "
            "below 75%."
        )

    # ─────────────────────────────────────
    # Sort lowest attendance first
    # ─────────────────────────────────────

    low_students.sort(
        key=lambda x: x['percentage']
    )

    # ─────────────────────────────────────
    # Build response
    # ─────────────────────────────────────

    lines = []

    for index, item in enumerate(
        low_students,
        start=1
    ):

        student = item['student']

        name = (
            student.full_name
            or student.get_full_name()
            or student.username
        )

        lines.append(
            f"{index}. {name}\n"
            f"   Attendance: {item['percentage']}% "
            f"({item['attended']}/{item['total']})"
        )

    count = len(low_students)

    return (
        f"{count} of your assigned student"
        f"{'s have' if count != 1 else ' has'} "
        f"attendance below 75%:\n\n"
        + "\n\n".join(lines)
        + "\n\n"
        "Students below 75% should improve their "
        "attendance to avoid a shortage warning."
    )

# ─────────────────────────────────────────────
# PROCTOR → LOW CGPA STUDENTS
# ─────────────────────────────────────────────

def is_low_cgpa_students_question(message: str) -> bool:
    """
    Detect questions where a proctor asks for
    students with low CGPA.
    """

    text = message.lower().strip()

    phrases = [
        'low cgpa',
        'low cgpa students',
        'students with low cgpa',
        'student with low cgpa',
        'which students have low cgpa',
        'which student has low cgpa',
        'who has low cgpa',
        'who have low cgpa',
        'show low cgpa students',
        'students below 5 cgpa',
        'students below 5.0 cgpa',
        'student below 5 cgpa',
        'student below 5.0 cgpa',
        'cgpa below 5',
        'cgpa below 5.0',
        'below 5 cgpa',
        'below 5.0 cgpa',
        'students under 5 cgpa',
        'students under 5.0 cgpa',
    ]

    return any(phrase in text for phrase in phrases)


def get_low_cgpa_students_response(user) -> str:
    """
    Return this Proctor's assigned students whose
    CGPA is below 5.0.
    """

    from accounts.models import ProctorStudentMapping
    from students.models import StudentProfile

    mappings = (
        ProctorStudentMapping.objects
        .select_related('student')
        .filter(proctor=user)
    )

    if not mappings.exists():
        return (
            "You currently have no students assigned "
            "to you in the SPIS system."
        )

    low_students = []

    for mapping in mappings:
        student = mapping.student

        profile = (
            StudentProfile.objects
            .filter(user=student)
            .first()
        )

        if not profile:
            continue

        try:
            cgpa = float(profile.cgpa)
        except (TypeError, ValueError):
            continue

        if cgpa < 5.0:
            name = (
                student.full_name
                or student.get_full_name()
                or student.username
            )

            low_students.append({
                'name': name,
                'cgpa': cgpa,
            })

    if not low_students:
        return (
            "Good news! 🎉\n\n"
            "None of your assigned students "
            "have a CGPA below 5.0."
        )

    low_students.sort(key=lambda x: x['cgpa'])

    lines = []

    for index, student in enumerate(low_students, start=1):
        lines.append(
            f"{index}. {student['name']} — "
            f"CGPA: {student['cgpa']:.2f}"
        )

    return (
        "Students with CGPA below 5.0:\n\n"
        + "\n".join(lines)
        + f"\n\nTotal: {len(low_students)} student(s)"
    )


# ─────────────────────────────────────────────
# PROCTOR → TOP PERFORMING STUDENTS
# ─────────────────────────────────────────────

def is_top_performing_students_question(message: str) -> bool:
    """
    Detect questions where a proctor asks for
    top-performing students.
    """

    text = message.lower().strip()

    phrases = [
        'top performing students',
        'top performing student',
        'top students',
        'best performing students',
        'best performing student',
        'best students',
        'highest cgpa students',
        'highest cgpa student',
        'students with highest cgpa',
        'students with the highest cgpa',
        'who has the highest cgpa',
        'who have the highest cgpa',
        'who are my top students',
        'who are my top performing students',
        'show top performing students',
        'show my top students',
        'top performers',
    ]

    return any(phrase in text for phrase in phrases)


def get_top_performing_students_response(user) -> str:
    """
    Return this Proctor's assigned students sorted
    by highest CGPA.
    """

    from accounts.models import ProctorStudentMapping
    from students.models import StudentProfile

    mappings = (
        ProctorStudentMapping.objects
        .select_related('student')
        .filter(proctor=user)
    )

    if not mappings.exists():
        return (
            "You currently have no students assigned "
            "to you in the SPIS system."
        )

    students = []

    for mapping in mappings:
        student = mapping.student

        profile = (
            StudentProfile.objects
            .filter(user=student)
            .first()
        )

        if not profile:
            continue

        try:
            cgpa = float(profile.cgpa)
        except (TypeError, ValueError):
            continue

        name = (
            student.full_name
            or student.get_full_name()
            or student.username
        )

        students.append({
            'name': name,
            'cgpa': cgpa,
        })

    if not students:
        return (
            "I couldn't find CGPA information "
            "for your assigned students."
        )

    students.sort(key=lambda x: x['cgpa'], reverse=True)

    top_students = students[:5]

    lines = []

    for index, student in enumerate(top_students, start=1):
        lines.append(
            f"{index}. {student['name']} — "
            f"CGPA: {student['cgpa']:.2f}"
        )

    return (
        "Top-performing students based on CGPA:\n\n"
        + "\n".join(lines)
        + f"\n\nShowing top {len(top_students)} "
          f"of {len(students)} students."
    )


# ============================================================
# PROFESSOR CHATBOT
# ============================================================

def is_professor_students_question(message: str) -> bool:
    """Detect Professor questions about students they teach/manage."""
    text = message.lower().strip()

    has_student = any(
        word in text
        for word in [
            'student', 'students', 'learner', 'learners'
        ]
    )

    has_ownership = any(
        phrase in text
        for phrase in [
            'my students',
            'my student',
            'assigned students',
            'students assigned',
            'students under me',
            'under me',
            'i teach',
            'i handle',
            'i manage',
            'assigned to me',
            'students do i have',
            'students are assigned',
            'student count',
            'number of students',
            'how many students',
            'list students',
            'show students',
            'show my students',
            'list my students',
        ]
    )

    return has_student and has_ownership

def _get_professor_student_queryset(user):
    from accounts.models import User
    from attendance.models import Subject

    subjects = Subject.objects.filter(
        professor=user
    ).select_related(
        'department'
    )

    student_ids = set()

    for subject in subjects:
        ids = User.objects.filter(
            role='student',
            department=subject.department,
            student_profile__semester=subject.semester,
            student_profile__section=subject.section,
        ).values_list(
            'id',
            flat=True,
        )

        student_ids.update(ids)

    return User.objects.filter(
        id__in=student_ids,
        role='student',
    ).order_by(
        'first_name',
        'last_name',
    )


def get_professor_students_response(user, message='') -> str:
    students = _get_professor_student_queryset(user)

    if not students.exists():
        return (
            "I could not find any students for your assigned "
            "subjects in the SPIS system."
        )

    text = message.lower().strip()

    if (
        'how many' in text
        or 'count' in text
        or 'number of students' in text
    ):
        count = students.count()
        return (
            f"You currently have {count} student"
            f"{'s' if count != 1 else ''} "
            f"under your assigned subjects."
        )

    lines = []

    for index, student in enumerate(students, start=1):
        name = (
            student.full_name
            or student.get_full_name()
            or student.username
        )

        lines.append(
            f"{index}. {name} ({student.username})"
        )

    return (
        f"You have {students.count()} assigned student"
        f"{'s' if students.count() != 1 else ''}:\n\n"
        + "\n".join(lines)
    )


def is_professor_attendance_risk_question(message: str) -> bool:
    """Detect Professor questions about attendance risk."""
    text = message.lower().strip()

    has_attendance = any(
        word in text
        for word in [
            'attendance',
            'attendence',
            'shortage',
            'absent',
            'absence',
        ]
    )

    has_risk = any(
        phrase in text
        for phrase in [
            'risk',
            'low',
            'below 75',
            'below 75%',
            'under 75',
            'under 75%',
            'shortage',
            'at risk',
        ]
    )

    return has_attendance and has_risk

def get_professor_attendance_risk_response(user) -> str:
    students = _get_professor_student_queryset(user)

    if not students.exists():
        return (
            "I could not find any students for your assigned "
            "subjects in the SPIS system."
        )

    from attendance.models import AttendanceRecord

    low_students = []

    for student in students:
        records = AttendanceRecord.objects.filter(
            student=student
        )

        total = records.count()

        if total == 0:
            continue

        attended = records.filter(
            status__in=['present', 'late', 'od']
        ).count()

        percentage = round(
            (attended / total) * 100,
            1,
        )

        if percentage < 75:
            name = (
                student.full_name
                or student.get_full_name()
                or student.username
            )

            low_students.append({
                'name': name,
                'percentage': percentage,
                'attended': attended,
                'total': total,
            })

    if not low_students:
        return (
            "Good news! None of the students under your "
            "assigned subjects currently have attendance "
            "below 75%."
        )

    low_students.sort(
        key=lambda item: item['percentage']
    )

    lines = []

    for index, item in enumerate(
        low_students,
        start=1,
    ):
        lines.append(
            f"{index}. {item['name']}\n"
            f"   Attendance: {item['percentage']}% "
            f"({item['attended']}/{item['total']})"
        )

    count = len(low_students)

    return (
        f"⚠️ Attendance Risk Report\n\n"
        f"{count} student"
        f"{'s are' if count != 1 else ' is'} "
        f"below 75% attendance:\n\n"
        + "\n\n".join(lines)
        + "\n\n"
        "These students should improve their attendance "
        "to avoid an attendance shortage."
    )


def is_professor_general_question(message: str) -> bool:
    """Detect general Professor feature questions."""
    text = message.lower().strip()

    return any(
        phrase in text
        for phrase in [
            'upload notes',
            'upload note',
            'upload material',
            'upload study material',
            'upload pdf',
            'upload document',
            'add notes',
            'add material',
            'upload marks',
            'add marks',
            'enter marks',
            'update marks',
            'my uploaded materials',
            'uploaded materials',
            'uploaded notes',
            'schedule meeting',
            'create meeting',
            'book meeting',
            'manage meeting',
            'professor dashboard',
            'teacher dashboard',
            'my subjects',
            'assigned subjects',
            'what can i do',
            'what can you do',
            'what can i ask',
        ]
    )

def get_professor_general_response(message: str) -> str:
    text = message.lower().strip()

    if (
        'upload notes' in text
        or 'upload material' in text
        or 'upload study material' in text
        or 'upload pdf' in text
    ):
        return (
            "To upload notes/material:\n\n"
            "1. Open Professor Dashboard.\n"
            "2. Open Notes & Materials.\n"
            "3. Select the subject and category.\n"
            "4. Enter the title and description.\n"
            "5. Select the PDF/document.\n"
            "6. Tap Upload.\n\n"
            "The material will then be available to students "
            "and proctors."
        )

    if 'upload marks' in text:
        return (
            "To upload marks:\n\n"
            "1. Open Professor Dashboard.\n"
            "2. Open Marks.\n"
            "3. Select the subject and exam/internal.\n"
            "4. Enter the student marks.\n"
            "5. Save the marks."
        )

    if (
        'uploaded materials' in text
        or 'uploaded notes' in text
    ):
        return (
            "Open Professor Dashboard → Notes & Materials → "
            "My Uploaded Notes to see your uploaded materials."
        )

    if 'schedule' in text and 'meeting' in text:
        return (
            "To schedule a meeting, open the Meetings section "
            "from the Professor Dashboard and create a meeting "
            "with the required date, time and details."
        )

    return (
        "I can help you with students, attendance risks, "
        "notes, marks and meetings."
    )


# ============================================================
# HOD CHATBOT
# ============================================================

def is_hod_department_question(message: str) -> bool:
    """Detect HOD questions about department students."""
    text = message.lower().strip()

    has_student = 'student' in text or 'students' in text
    has_department = any(
        phrase in text
        for phrase in [
            'department',
            'my department',
            'in my dept',
            'my dept',
        ]
    )
    has_count_or_list = any(
        phrase in text
        for phrase in [
            'how many',
            'count',
            'number',
            'total',
            'show',
            'list',
            'students',
        ]
    )

    return has_student and has_department and has_count_or_list

def get_hod_department_response(user, message='') -> str:
    from accounts.models import User

    department = getattr(
        user,
        'department',
        None,
    )

    if not department:
        return (
            "Your HOD account is not linked to a department. "
            "Please update the department for your HOD account."
        )

    students = User.objects.filter(
        role='student',
        department=department,
    ).order_by(
        'first_name',
        'last_name',
    )

    count = students.count()
    text = message.lower().strip()

    if (
        'show' in text
        or 'list' in text
    ):
        if count == 0:
            return (
                f"No students were found in "
                f"{department.name}."
            )

        lines = []

        for index, student in enumerate(
            students,
            start=1,
        ):
            name = (
                student.full_name
                or student.get_full_name()
                or student.username
            )

            lines.append(
                f"{index}. {name} ({student.username})"
            )

        return (
            f"{department.name} has {count} student"
            f"{'s' if count != 1 else ''}:\n\n"
            + "\n".join(lines)
        )

    return (
        f"Your department ({department.name}) currently "
        f"has {count} student"
        f"{'s' if count != 1 else ''}."
    )


def is_hod_proctor_count_question(message: str) -> bool:
    """Detect HOD questions about department proctors."""
    text = message.lower().strip()

    has_proctor = any(
        word in text
        for word in [
            'proctor', 'proctors'
        ]
    )

    has_count = any(
        phrase in text
        for phrase in [
            'how many',
            'count',
            'number',
            'total',
            'show',
            'list',
        ]
    )

    return has_proctor and has_count

def get_hod_proctor_count_response(user) -> str:
    from accounts.models import User

    department = getattr(
        user,
        'department',
        None,
    )

    if not department:
        return (
            "Your HOD account is not linked to a department."
        )

    count = User.objects.filter(
        role='proctor',
        department=department,
    ).count()

    return (
        f"Your department ({department.name}) has "
        f"{count} proctor"
        f"{'s' if count != 1 else ''}."
    )


def is_hod_attendance_risk_question(message: str) -> bool:
    """Detect HOD questions about department attendance risk."""
    text = message.lower().strip()

    has_attendance = any(
        word in text
        for word in [
            'attendance',
            'attendence',
            'shortage',
            'absent',
            'absence',
        ]
    )

    has_risk = any(
        phrase in text
        for phrase in [
            'risk',
            'low',
            'below 75',
            'below 75%',
            'under 75',
            'under 75%',
            'shortage',
            'at risk',
        ]
    )

    return has_attendance and has_risk

def get_hod_attendance_risk_response(user) -> str:
    from accounts.models import User
    from attendance.models import AttendanceRecord

    department = getattr(
        user,
        'department',
        None,
    )

    if not department:
        return (
            "Your HOD account is not linked to a department."
        )

    students = User.objects.filter(
        role='student',
        department=department,
    )

    low_students = []

    for student in students:
        records = AttendanceRecord.objects.filter(
            student=student
        )

        total = records.count()

        if total == 0:
            continue

        attended = records.filter(
            status__in=['present', 'late', 'od']
        ).count()

        percentage = round(
            (attended / total) * 100,
            1,
        )

        if percentage < 75:
            name = (
                student.full_name
                or student.get_full_name()
                or student.username
            )

            low_students.append({
                'name': name,
                'percentage': percentage,
                'attended': attended,
                'total': total,
            })

    if not low_students:
        return (
            f"Good news! No students in "
            f"{department.name} currently have "
            f"attendance below 75%."
        )

    low_students.sort(
        key=lambda item: item['percentage']
    )

    lines = []

    for index, item in enumerate(
        low_students,
        start=1,
    ):
        lines.append(
            f"{index}. {item['name']} — "
            f"{item['percentage']}% "
            f"({item['attended']}/{item['total']})"
        )

    return (
        f"⚠️ {department.name} Attendance Risk\n\n"
        f"{len(low_students)} student"
        f"{'s are' if len(low_students) != 1 else ' is'} "
        f"below 75% attendance:\n\n"
        + "\n".join(lines)
    )


def is_hod_general_question(message: str) -> bool:
    """Detect general HOD management questions."""
    text = message.lower().strip()

    return any(
        phrase in text
        for phrase in [
            'reassign student',
            'reassign a student',
            'assign student to another proctor',
            'change student proctor',
            'change a student proctor',
            'move student to another proctor',
            'monitor a proctor',
            'proctor monitoring',
            'department statistics',
            'department stats',
            'department performance',
            'hod dashboard',
            'proctor management',
            'what can i do',
            'what can you do',
            'what can i ask',
        ]
    )

def get_hod_general_response(message: str) -> str:
    text = message.lower().strip()

    if (
        'reassign' in text
        or 'another proctor' in text
        or 'change student proctor' in text
        or 'change a student proctor' in text
        or 'move student' in text
    ):
        return (
            "To reassign a student:\n\n"
            "1. Open HOD Dashboard.\n"
            "2. Open Proctor Management.\n"
            "3. Select the student assignment.\n"
            "4. Choose the new proctor.\n"
            "5. Confirm the reassignment."
        )

    if (
        'monitor' in text
        or 'proctor monitoring' in text
    ):
        return (
            "Open HOD Dashboard → Proctor Monitoring. "
            "Select a proctor to view their assigned students "
            "and related information."
        )

    if (
        'department statistics' in text
        or 'department stats' in text
    ):
        return (
            "You can view department statistics from "
            "HOD Dashboard → Department Statistics."
        )

    return (
        "I can help you with department students, proctors, "
        "attendance risks, monitoring and reassignment."
    )