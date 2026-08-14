from django.urls import path

from .views import (
    ChatbotView,
    ChatHistoryView,
    MySessions,
)

urlpatterns = [
    # Send message to chatbot
    path('', ChatbotView.as_view(), name='chatbot'),

    # User's chatbot sessions
    path(
        'sessions/',
        MySessions.as_view(),
        name='chatbot-sessions',
    ),

    # Messages from one session
    path(
        'sessions/<int:session_id>/messages/',
        ChatHistoryView.as_view(),
        name='chatbot-history',
    ),
]