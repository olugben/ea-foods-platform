
from django.db import connection
from django.db.utils import OperationalError
from django.http import JsonResponse

from rest_framework.generics import ListAPIView

from .models import Order
from .serializers import OrderSerializer


def health_check(request):
    return JsonResponse({
        "status": "ok",
        "service": "orders-api",
    })


def readiness_check(request):
    try:
        connection.ensure_connection()
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()

        return JsonResponse({
            "status": "ready",
            "database": "connected",
        })

    except OperationalError:
        return JsonResponse(
            {
                "status": "not_ready",
                "database": "unavailable",
            },
            status=503,
        )


class OrderListView(ListAPIView):
    serializer_class = OrderSerializer

    def get_queryset(self):
        return Order.objects.all()
