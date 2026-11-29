from django.urls import path

from .views import (
    MyChatsView,
    CreateGroupView,
    MessageListView,
    SendMessageView,
    DeleteMessageView,
    GroupMembersView,
    AddMemberView,
)

urlpatterns = [
    # Get current user's chats
    path('', MyChatsView.as_view(), name='my-chats'),

    # Create direct/group/batch chat
    path('groups/', CreateGroupView.as_view(), name='create-group'),

    # Messages
    path(
        'groups/<int:group_id>/messages/',
        MessageListView.as_view(),
        name='messages',
    ),

    path(
        'groups/<int:group_id>/messages/send/',
        SendMessageView.as_view(),
        name='send-message',
    ),

    # Delete message
    path(
        'messages/<int:msg_id>/',
        DeleteMessageView.as_view(),
        name='delete-message',
    ),

    # Group members
    path(
        'groups/<int:group_id>/members/',
        GroupMembersView.as_view(),
        name='group-members',
    ),

    path(
        'groups/<int:group_id>/members/add/',
        AddMemberView.as_view(),
        name='add-member',
    ),
]