
const request = require("supertest");
const app = require("../src/app");

describe("notify-svc API", () => {
  describe("GET /health", () => {
    it("returns HTTP 200 and service health status", async () => {
      const response = await request(app).get("/health");

      expect(response.status).toBe(200);
      expect(response.body).toEqual({
        status: "ok",
        service: "notify-svc",
      });
    });
  });

  describe("GET /notify", () => {
    it("accepts a notification request", async () => {
      const response = await request(app).get("/notify");

      expect(response.status).toBe(200);
      expect(response.body.status).toBe("accepted");
      expect(response.body.message).toBe(
        "Notification request received"
      );
      expect(response.body.requestId).toBeTruthy();
    });

    it("uses the supplied request ID when provided", async () => {
      const requestId = "test-request-123";

      const response = await request(app)
        .get("/notify")
        .set("x-request-id", requestId);

      expect(response.status).toBe(200);
      expect(response.body.requestId).toBe(requestId);
    });
  });
});
