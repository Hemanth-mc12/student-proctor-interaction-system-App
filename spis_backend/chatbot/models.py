# apps/chatbot/models.py

from django.db import models
from accounts.models import User


class KeywordRule(models.Model):
    """Simple keyword → response rules for fast matching"""
    keywords  = models.TextField(help_text='Comma-separated keywords')
    response  = models.TextField()
    category  = models.CharField(max_length=50, blank=True)  # attendance, marks, etc.
    priority  = models.IntegerField(default=0)
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['-priority']

    def __str__(self):
        return f"Rule: {self.keywords[:40]}"


class ChatbotSession(models.Model):
    user       = models.ForeignKey(User, on_delete=models.CASCADE, related_name='chatbot_sessions')
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f"{self.user.full_name} session {self.id}"


class ChatbotMessage(models.Model):
    class Role(models.TextChoices):
        USER = 'user', 'User'
        BOT  = 'bot',  'Bot'

    session    = models.ForeignKey(ChatbotSession, on_delete=models.CASCADE, related_name='messages')
    role       = models.CharField(max_length=5, choices=Role.choices)
    content    = models.TextField()
    is_ai      = models.BooleanField(default=False)  # True if answered by Claude AI
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['created_at']
