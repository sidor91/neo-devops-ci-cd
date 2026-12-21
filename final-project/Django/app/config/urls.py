from django.db import connection
from django.http import HttpResponse
from django.urls import path


def home(request):
    return HttpResponse("Django is running.", content_type="text/plain")


def db(request):
    # Показує, до якої бази підключено застосунок (у кластері — Amazon RDS)
    with connection.cursor() as cursor:
        cursor.execute("SELECT version(), current_database(), inet_server_addr()")
        version, database, server = cursor.fetchone()
    body = (
        f"Host: {connection.settings_dict['HOST']}\n"
        f"Server address: {server}\n"
        f"Database: {database}\n"
        f"Version: {version}\n"
    )
    return HttpResponse(body, content_type="text/plain")


urlpatterns = [
    path("", home, name="home"),
    path("db/", db, name="db"),
]
