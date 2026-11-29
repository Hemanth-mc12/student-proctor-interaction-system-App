# apps/chat/views.py

from rest_framework import generics, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework.parsers import (
    MultiPartParser,
    FormParser,
    JSONParser,
)

from django.shortcuts import get_object_or_404

from .models import (
    ChatGroup,
    GroupMembership,
    Message,
    MessageReadStatus,
)

from .serializers import (
    ChatGroupSerializer,
    MessageSerializer,
    GroupMembershipSerializer,
    CreateGroupSerializer,
)

from accounts.models import (
    User,
    ProctorStudentMapping,
)


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def get_user_role(user):
    """
    Safely return the user's role.
    """
    role = getattr(user, 'role', '')

    if hasattr(role, 'value'):
        role = role.value

    return str(role).strip().lower()


def is_group_member(group, user):
    """
    Check whether a user belongs to a chat.
    """
    return GroupMembership.objects.filter(
        group=group,
        user=user,
    ).exists()


def is_group_admin(group, user):
    """
    Check whether a user is an admin/creator of the group.
    """
    return GroupMembership.objects.filter(
        group=group,
        user=user,
        role=GroupMembership.Role.ADMIN,
    ).exists()


def get_proctor_student_ids(proctor):
    """
    Return IDs of students assigned to this proctor.
    """
    return set(
        ProctorStudentMapping.objects.filter(
            proctor=proctor
        ).values_list(
            'student_id',
            flat=True,
        )
    )


def get_hod_department_user_ids(hod):
    """
    Return users belonging to the HOD's department.

    Includes:
    - Students
    - Proctors
    - Professors
    """
    department = getattr(
        hod,
        'department',
        None,
    )

    if not department:
        return set()

    return set(
        User.objects.filter(
            department=department,
            role__in=[
                User.Role.STUDENT,
                User.Role.PROCTOR,
                User.Role.PROFESSOR,
            ],
        ).values_list(
            'id',
            flat=True,
        )
    )


def can_chat_with_user(request_user, target_user):
    """
    Decide whether request_user is allowed to start
    an individual chat with target_user.
    """

    role = get_user_role(request_user)

    # --------------------------------------------------------
    # Cannot create a chat with yourself
    # --------------------------------------------------------

    if request_user.id == target_user.id:
        return False

    # --------------------------------------------------------
    # ADMIN
    # --------------------------------------------------------

    if role == User.Role.ADMIN:
        return True

    # --------------------------------------------------------
    # PROCTOR
    #
    # Proctor can directly chat with assigned students.
    # --------------------------------------------------------

    if role == User.Role.PROCTOR:

        return ProctorStudentMapping.objects.filter(
            proctor=request_user,
            student=target_user,
        ).exists()

    # --------------------------------------------------------
    # HOD
    #
    # HOD can chat with members of their department.
    # --------------------------------------------------------

    if role == User.Role.HOD:

        department = getattr(
            request_user,
            'department',
            None,
        )

        if not department:
            return False

        return (
            target_user.department_id == department.id
            and target_user.role in [
                User.Role.STUDENT,
                User.Role.PROCTOR,
                User.Role.PROFESSOR,
            ]
        )

    # --------------------------------------------------------
    # STUDENT
    #
    # Student can chat with their assigned proctor.
    # --------------------------------------------------------

    if role == User.Role.STUDENT:

        return ProctorStudentMapping.objects.filter(
            student=request_user,
            proctor=target_user,
        ).exists()

    # --------------------------------------------------------
    # PROFESSOR
    #
    # For now allow professor-to-department communication.
    # --------------------------------------------------------

    if role == User.Role.PROFESSOR:

        department = getattr(
            request_user,
            'department',
            None,
        )

        if not department:
            return False

        return (
            target_user.department_id == department.id
            and target_user.role in [
                User.Role.STUDENT,
                User.Role.PROCTOR,
                User.Role.HOD,
            ]
        )

    return False


def can_add_user_to_group(request_user, group, target_user):
    """
    Decide whether request_user can add target_user
    to a GROUP/BATCH chat.
    """

    role = get_user_role(request_user)

    # --------------------------------------------------------
    # ADMIN
    # --------------------------------------------------------

    if role == User.Role.ADMIN:
        return True

    # --------------------------------------------------------
    # Only group admins can add members.
    # --------------------------------------------------------

    if not is_group_admin(
        group,
        request_user,
    ):
        return False

    # --------------------------------------------------------
    # PROCTOR
    #
    # Can add only their assigned students.
    # --------------------------------------------------------

    if role == User.Role.PROCTOR:

        return ProctorStudentMapping.objects.filter(
            proctor=request_user,
            student=target_user,
        ).exists()

    # --------------------------------------------------------
    # HOD
    #
    # Can add department members.
    # --------------------------------------------------------

    if role == User.Role.HOD:

        department = getattr(
            request_user,
            'department',
            None,
        )

        if not department:
            return False

        return (
            target_user.department_id == department.id
            and target_user.role in [
                User.Role.STUDENT,
                User.Role.PROCTOR,
                User.Role.PROFESSOR,
            ]
        )

    # --------------------------------------------------------
    # PROFESSOR
    # --------------------------------------------------------

    if role == User.Role.PROFESSOR:

        department = getattr(
            request_user,
            'department',
            None,
        )

        if not department:
            return False

        return (
            target_user.department_id == department.id
            and target_user.role in [
                User.Role.STUDENT,
                User.Role.PROCTOR,
            ]
        )

    return False


# ============================================================
# MY CHATS
# ============================================================

class MyChatsView(generics.ListAPIView):
    """
    Return all chats belonging to the logged-in user.
    """

    serializer_class = ChatGroupSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        return (
            ChatGroup.objects
            .filter(
                members=self.request.user
            )
            .prefetch_related(
                'members',
                'messages',
            )
            .distinct()
        )


# ============================================================
# CREATE DIRECT / GROUP / BATCH CHAT
# ============================================================

class CreateGroupView(APIView):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def post(self, request):

        serializer = CreateGroupSerializer(
            data=request.data
        )

        serializer.is_valid(
            raise_exception=True
        )

        data = serializer.validated_data

        group_type = data['group_type']

        member_ids = list(
            dict.fromkeys(
                data.get(
                    'member_ids',
                    []
                )
            )
        )

        # ----------------------------------------------------
        # DIRECT CHAT
        # ----------------------------------------------------

        if group_type == ChatGroup.GroupType.DIRECT:

            # Exactly one other person
            if len(member_ids) != 1:

                return Response(
                    {
                        'detail':
                            'Direct chat requires exactly one '
                            'other user.'
                    },
                    status=status.HTTP_400_BAD_REQUEST,
                )

            target_user = get_object_or_404(
                User,
                id=member_ids[0],
            )

            # Cannot chat with yourself
            if target_user.id == request.user.id:

                return Response(
                    {
                        'detail':
                            'You cannot create a chat with yourself.'
                    },
                    status=status.HTTP_400_BAD_REQUEST,
                )

            # Permission check
            if not can_chat_with_user(
                request.user,
                target_user,
            ):

                return Response(
                    {
                        'detail':
                            'You are not allowed to chat with '
                            'this user.'
                    },
                    status=status.HTTP_403_FORBIDDEN,
                )

            # ------------------------------------------------
            # Check existing DM
            # ------------------------------------------------

            existing = (
                ChatGroup.objects
                .filter(
                    group_type=ChatGroup.GroupType.DIRECT,
                    members=request.user,
                )
                .filter(
                    members=target_user
                )
                .distinct()
                .first()
            )

            if existing:

                return Response(
                    ChatGroupSerializer(
                        existing,
                        context={
                            'request': request
                        },
                    ).data
                )

            # ------------------------------------------------
            # Create DM
            # ------------------------------------------------

            group = ChatGroup.objects.create(
                name='',
                group_type=ChatGroup.GroupType.DIRECT,
                created_by=request.user,
                description='',
            )

            GroupMembership.objects.create(
                group=group,
                user=request.user,
                role=GroupMembership.Role.ADMIN,
            )

            GroupMembership.objects.create(
                group=group,
                user=target_user,
                role=GroupMembership.Role.MEMBER,
            )

            return Response(
                ChatGroupSerializer(
                    group,
                    context={
                        'request': request
                    },
                ).data,
                status=status.HTTP_201_CREATED,
            )

        # ----------------------------------------------------
        # GROUP / BATCH
        # ----------------------------------------------------

        if group_type not in [
            ChatGroup.GroupType.GROUP,
            ChatGroup.GroupType.BATCH,
        ]:

            return Response(
                {
                    'detail':
                        'Invalid chat group type.'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        # ----------------------------------------------------
        # Group name required
        # ----------------------------------------------------

        name = data.get(
            'name',
            ''
        ).strip()

        if not name:

            return Response(
                {
                    'detail':
                        'Group name is required.'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        # ----------------------------------------------------
        # Get requested users
        # ----------------------------------------------------

        users = list(
            User.objects.filter(
                id__in=member_ids
            )
        )

        found_ids = {
            user.id
            for user in users
        }

        missing_ids = [
            uid
            for uid in member_ids
            if uid not in found_ids
        ]

        if missing_ids:

            return Response(
                {
                    'detail':
                        f'User(s) not found: {missing_ids}'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        # ----------------------------------------------------
        # BATCH CHAT
        #
        # Intended for HOD.
        # ----------------------------------------------------

        if group_type == ChatGroup.GroupType.BATCH:

            if get_user_role(request.user) != User.Role.HOD:

                return Response(
                    {
                        'detail':
                            'Only HOD can create a batch chat.'
                    },
                    status=status.HTTP_403_FORBIDDEN,
                )

        # ----------------------------------------------------
        # Validate every member
        # ----------------------------------------------------

        invalid_users = []

        for user in users:

            if user.id == request.user.id:
                continue

            if not can_add_user_to_group(
                request.user,
                # Temporary object is not available yet.
                # We validate membership rules below.
                None,
                user,
            ):
                # For creation, creator is the future admin,
                # so perform role-specific validation directly.
                role = get_user_role(
                    request.user
                )

                allowed = False

                if role == User.Role.ADMIN:
                    allowed = True

                elif role == User.Role.PROCTOR:

                    allowed = (
                        ProctorStudentMapping.objects.filter(
                            proctor=request.user,
                            student=user,
                        ).exists()
                    )

                elif role == User.Role.HOD:

                    department = getattr(
                        request.user,
                        'department',
                        None,
                    )

                    allowed = bool(
                        department
                        and user.department_id == department.id
                        and user.role in [
                            User.Role.STUDENT,
                            User.Role.PROCTOR,
                            User.Role.PROFESSOR,
                        ]
                    )

                elif role == User.Role.PROFESSOR:

                    department = getattr(
                        request.user,
                        'department',
                        None,
                    )

                    allowed = bool(
                        department
                        and user.department_id == department.id
                        and user.role in [
                            User.Role.STUDENT,
                            User.Role.PROCTOR,
                        ]
                    )

                if not allowed:
                    invalid_users.append(
                        user.full_name
                    )

        if invalid_users:

            return Response(
                {
                    'detail':
                        'You are not allowed to add '
                        'these users to this group.',
                    'users':
                        invalid_users,
                },
                status=status.HTTP_403_FORBIDDEN,
            )

        # ----------------------------------------------------
        # Create group
        # ----------------------------------------------------

        group = ChatGroup.objects.create(
            name=name,
            group_type=group_type,
            created_by=request.user,
            description=data.get(
                'description',
                ''
            ),
        )

        # Creator
        GroupMembership.objects.create(
            group=group,
            user=request.user,
            role=GroupMembership.Role.ADMIN,
        )

        # Other members
        for user in users:

            if user.id == request.user.id:
                continue

            GroupMembership.objects.create(
                group=group,
                user=user,
                role=GroupMembership.Role.MEMBER,
            )

        # ----------------------------------------------------
        # System message
        # ----------------------------------------------------

        Message.objects.create(
            group=group,
            sender=request.user,
            content=(
                f'{request.user.full_name} created '
                f'the group "{group.name}".'
            ),
            msg_type=Message.MessageType.SYSTEM,
        )

        return Response(
            ChatGroupSerializer(
                group,
                context={
                    'request': request
                },
            ).data,
            status=status.HTTP_201_CREATED,
        )


# ============================================================
# MESSAGE LIST
# ============================================================

class MessageListView(generics.ListAPIView):

    serializer_class = MessageSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        group = get_object_or_404(
            ChatGroup,
            id=self.kwargs['group_id'],
        )

        # ----------------------------------------------------
        # IMPORTANT:
        # Only members can see messages.
        # ----------------------------------------------------

        if not is_group_member(
            group,
            self.request.user,
        ):

            return Message.objects.none()

        # ----------------------------------------------------
        # Mark unread messages as read
        # ----------------------------------------------------

        unread_messages = (
            group.messages
            .exclude(
                sender=self.request.user
            )
            .exclude(
                read_by__user=self.request.user
            )
        )

        for message in unread_messages:

            MessageReadStatus.objects.get_or_create(
                message=message,
                user=self.request.user,
            )

        return (
            group.messages
            .filter(
                is_deleted=False
            )
            .select_related(
                'sender',
                'reply_to',
            )
            .order_by(
                'sent_at'
            )
        )


# ============================================================
# SEND MESSAGE
# ============================================================

class SendMessageView(APIView):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    parser_classes = [
        MultiPartParser,
        FormParser,
        JSONParser,
    ]

    def post(
        self,
        request,
        group_id,
    ):

        # ----------------------------------------------------
        # User must belong to group
        # ----------------------------------------------------

        group = get_object_or_404(
            ChatGroup,
            id=group_id,
            members=request.user,
        )

        content = request.data.get(
            'content',
            ''
        )

        msg_type = request.data.get(
            'msg_type',
            Message.MessageType.TEXT,
        )

        reply_to = request.data.get(
            'reply_to'
        )

        file = request.FILES.get(
            'file'
        )

        # ----------------------------------------------------
        # Validate message type
        # ----------------------------------------------------

        valid_types = [
            choice[0]
            for choice in Message.MessageType.choices
        ]

        if msg_type not in valid_types:

            return Response(
                {
                    'detail':
                        'Invalid message type.'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        # ----------------------------------------------------
        # Text message needs content
        # ----------------------------------------------------

        if (
            msg_type == Message.MessageType.TEXT
            and not str(content).strip()
        ):

            return Response(
                {
                    'detail':
                        'Message content cannot be empty.'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        # ----------------------------------------------------
        # Reply must belong to same group
        # ----------------------------------------------------

        reply_message = None

        if reply_to:

            reply_message = get_object_or_404(
                Message,
                id=reply_to,
                group=group,
            )

        # ----------------------------------------------------
        # Create message
        # ----------------------------------------------------

        message = Message.objects.create(
            group=group,
            sender=request.user,
            content=content,
            msg_type=msg_type,
            file=file,
            file_name=(
                file.name
                if file
                else ''
            ),
            reply_to=reply_message,
        )

        # Update group ordering
        group.save(
            update_fields=[
                'updated_at'
            ]
        )

        return Response(
            MessageSerializer(
                message,
                context={
                    'request': request
                },
            ).data,
            status=status.HTTP_201_CREATED,
        )


# ============================================================
# DELETE MESSAGE
# ============================================================

class DeleteMessageView(APIView):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def delete(
        self,
        request,
        msg_id,
    ):

        message = get_object_or_404(
            Message,
            id=msg_id,
        )

        # ----------------------------------------------------
        # Only sender can delete own message
        # ----------------------------------------------------

        if message.sender_id != request.user.id:

            return Response(
                {
                    'detail':
                        'You can only delete your own messages.'
                },
                status=status.HTTP_403_FORBIDDEN,
            )

        message.is_deleted = True

        message.content = (
            'This message was deleted.'
        )

        message.save(
            update_fields=[
                'is_deleted',
                'content',
            ]
        )

        return Response(
            {
                'detail':
                    'Message deleted.'
            }
        )


# ============================================================
# GROUP MEMBERS
# ============================================================

class GroupMembersView(
    generics.ListAPIView
):

    serializer_class = GroupMembershipSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        group = get_object_or_404(
            ChatGroup,
            id=self.kwargs['group_id'],
        )

        # ----------------------------------------------------
        # Only group members can see group members
        # ----------------------------------------------------

        if not is_group_member(
            group,
            self.request.user,
        ):

            return GroupMembership.objects.none()

        return (
            GroupMembership.objects
            .filter(
                group=group
            )
            .select_related(
                'user'
            )
        )


# ============================================================
# ADD MEMBER
# ============================================================

class AddMemberView(APIView):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def post(
        self,
        request,
        group_id,
    ):

        group = get_object_or_404(
            ChatGroup,
            id=group_id,
        )

        # ----------------------------------------------------
        # Only group admins can add members
        # ----------------------------------------------------

        if not is_group_admin(
            group,
            request.user,
        ):

            return Response(
                {
                    'detail':
                        'Only the group admin can add members.'
                },
                status=status.HTTP_403_FORBIDDEN,
            )

        # ----------------------------------------------------
        # Direct chat cannot have additional members
        # ----------------------------------------------------

        if group.group_type == ChatGroup.GroupType.DIRECT:

            return Response(
                {
                    'detail':
                        'Members cannot be added to a direct chat.'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        # ----------------------------------------------------
        # Get target user
        # ----------------------------------------------------

        uid = request.data.get(
            'user_id'
        )

        if not uid:

            return Response(
                {
                    'detail':
                        'user_id is required.'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        target_user = get_object_or_404(
            User,
            id=uid,
        )

        # ----------------------------------------------------
        # Already member?
        # ----------------------------------------------------

        if is_group_member(
            group,
            target_user,
        ):

            return Response(
                {
                    'detail':
                        'User is already a member.'
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        # ----------------------------------------------------
        # Check permission
        # ----------------------------------------------------

        if not can_add_user_to_group(
            request.user,
            group,
            target_user,
        ):

            return Response(
                {
                    'detail':
                        'You are not allowed to add this user.'
                },
                status=status.HTTP_403_FORBIDDEN,
            )

        # ----------------------------------------------------
        # Add member
        # ----------------------------------------------------

        GroupMembership.objects.create(
            group=group,
            user=target_user,
            role=GroupMembership.Role.MEMBER,
        )

        # ----------------------------------------------------
        # System message
        # ----------------------------------------------------

        Message.objects.create(
            group=group,
            sender=request.user,
            content=(
                f'{target_user.full_name} '
                f'was added to the group.'
            ),
            msg_type=Message.MessageType.SYSTEM,
        )

        return Response(
            {
                'detail':
                    f'{target_user.full_name} added.'
            },
            status=status.HTTP_201_CREATED,
        )