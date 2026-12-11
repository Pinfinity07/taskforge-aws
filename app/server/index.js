const express = require("express");
const helmet = require("helmet");
const pool = require("./db");

const {
  createTaskSchema,
  updateTaskSchema,
  taskIdSchema,
} = require("./validation/taskSchemas");

const validate = require("./validation/validate");

const app = express();
const PORT = process.env.PORT || 5003;

app.use(helmet());
app.use(express.json());

app.get("/api/health", (req, res) => {
  res.json({ status: "ok" });
});

// Not used by the load balancer (see docs/decisions/0006): a database outage must
// not make ECS kill healthy tasks. Deploy scripts and people use this one.
app.get("/api/ready", async (req, res) => {
  const version = process.env.APP_VERSION || "dev";

  try {
    await pool.query("SELECT 1");
    res.json({ status: "ready", version });
  } catch (error) {
    console.error(error);
    res.status(503).json({ status: "database unavailable", version });
  }
});

app.get("/api/tasks", async (req, res) => {
  try {
    const [rows] = await pool.query("SELECT * FROM tasks");

    res.json(rows);
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "Failed to fetch tasks" });
  }
});

app.post("/api/tasks", async (req, res) => {
  try {
    const validation = validate(createTaskSchema, req.body ?? {});

    if (!validation.success) {
      return res.status(400).json({
        error: validation.error,
      });
    }

    const { title, description } = validation.data;

    const [result] = await pool.query(
      "INSERT INTO tasks (title, description) VALUES (?, ?)",
      [title, description || null],
    );

    const [rows] = await pool.query("SELECT * FROM tasks WHERE id = ?", [
      result.insertId,
    ]);

    res.status(201).json(rows[0]);
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "Failed to create task" });
  }
});

app.patch("/api/tasks/:id", async (req, res) => {
  try {
    const idValidation = validate(taskIdSchema, req.params.id);

    if (!idValidation.success) {
      return res.status(400).json({
        error: "Invalid task ID",
      });
    }

    const validation = validate(updateTaskSchema, req.body ?? {});

    if (!validation.success) {
      return res.status(400).json({
        error: validation.error,
      });
    }

    const id = idValidation.data;

    // Only the fields that were sent are updated. Keys come from the Zod
    // schema (unknown keys are stripped), and mysql2 escapes the SET object.
    const changes = { ...validation.data };

    if ("description" in changes) {
      changes.description = changes.description || null;
    }

    const [result] = await pool.query("UPDATE tasks SET ? WHERE id = ?", [
      changes,
      id,
    ]);

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Task not found" });
    }

    const [rows] = await pool.query("SELECT * FROM tasks WHERE id = ?", [id]);

    res.json(rows[0]);
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "Failed to update task" });
  }
});

app.delete("/api/tasks/:id", async (req, res) => {
  try {
    const idValidation = validate(taskIdSchema, req.params.id);

    if (!idValidation.success) {
      return res.status(400).json({
        error: "Invalid task ID",
      });
    }

    const id = idValidation.data;

    const [result] = await pool.query(
      "DELETE FROM tasks WHERE id = ?",
      [id],
    );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Task not found" });
    }

    res.status(204).send();
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "Failed to delete task" });
  }
});

// Only listen when run directly, so tests can import the app without a port.
if (require.main === module) {
  const server = app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
  });

  // The ALB reuses connections for up to 60s. Node's default is 5s, so Node could
  // close one just as the ALB sends a request on it, which users see as a 502.
  server.keepAliveTimeout = 65_000;
  server.headersTimeout = 66_000;

  // ECS sends SIGTERM when it replaces a task, then SIGKILL 30s later.
  process.on("SIGTERM", () => {
    console.log("SIGTERM received, finishing in-flight requests");
    setTimeout(() => process.exit(1), 25_000).unref();
    server.close(async () => {
      await pool.end();
      console.log("Shutdown complete");
      process.exit(0);
    });
  });
}

module.exports = app;
