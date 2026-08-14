# apps/marks/urls.py
from django.urls import path
from .views import (
    SubjectMarkListCreateView, BulkMarkEntryView,
    SemesterResultView, MarksTrendView,
)

urlpatterns = [
    path('',                               SubjectMarkListCreateView.as_view(), name='my-marks'),
    path('<int:student_id>/',              SubjectMarkListCreateView.as_view(), name='student-marks'),
    path('bulk/',                          BulkMarkEntryView.as_view(),         name='bulk-marks'),
    path('results/',                       SemesterResultView.as_view(),        name='my-results'),
    path('<int:student_id>/results/',      SemesterResultView.as_view(),        name='student-results'),
    path('trend/',                         MarksTrendView.as_view(),            name='my-trend'),
    path('<int:student_id>/trend/',        MarksTrendView.as_view(),            name='student-trend'),
]
