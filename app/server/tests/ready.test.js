const request = require("supertest");
const app = require("../index");
const pool = require("../db");

describe("GET /api/ready", () => {
  afterEach(() => jest.restoreAllMocks());

  test("is 200 when the database answers", async () => {
    const response = await request(app).get("/api/ready");

    expect(response.statusCode).toBe(200);
    expect(response.body.status).toBe("ready");
  });

  test("is 503 when the database is down, while /api/health stays 200", async () => {
    jest.spyOn(pool, "query").mockRejectedValue(new Error("db down"));
    jest.spyOn(console, "error").mockImplementation(() => {});

    expect((await request(app).get("/api/ready")).statusCode).toBe(503);
    expect((await request(app).get("/api/health")).statusCode).toBe(200);
  });
});
