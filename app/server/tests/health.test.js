const request = require("supertest");
const app = require("../index");

describe("GET /api/health", () => {
  test("should return API health status", async () => {
    const response = await request(app)
      .get("/api/health");

    expect(response.statusCode).toBe(200);
    expect(response.body).toEqual({ status: "ok" });
  });

  test("should not allow cross-origin requests", async () => {
    // The browser reaches the API through Nginx on the same origin,
    // so no CORS headers should be sent to other sites.
    const response = await request(app)
      .get("/api/health")
      .set("Origin", "https://example.com");

    expect(response.headers).not.toHaveProperty("access-control-allow-origin");
  });
});