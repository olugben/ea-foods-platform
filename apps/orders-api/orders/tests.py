from django.test import TestCase
from django.urls import reverse
from rest_framework.test import APITestCase
from rest_framework import status

from .models import Order


class HealthCheckTests(TestCase):
    def test_health_endpoint_returns_200(self):
        response = self.client.get("/health")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["status"], "ok")


class OrderAPITests(APITestCase):
    def setUp(self):
        Order.objects.create(
            customer_name="Test Customer",
            item="Rice",
            quantity=2,
            status=Order.Status.PENDING,
        )

    def test_list_orders_returns_200(self):
        response = self.client.get("/orders")

        self.assertEqual(response.status_code, status.HTTP_200_OK)

    def test_list_orders_returns_existing_order(self):
        response = self.client.get("/orders")

        self.assertEqual(len(response.data), 1)
        self.assertEqual(response.data[0]["customer_name"], "Test Customer")
