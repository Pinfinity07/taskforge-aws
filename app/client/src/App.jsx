import { useEffect, useState } from "react";
import "./App.css";

const API_URL = "/api";

// Wraps fetch so every failure becomes an Error with a readable message:
// the API's own { error } message when it sends one, otherwise a fallback.
async function request(path, options) {
  let response;

  const unreachable = "Can't reach the server. Check that the API is running.";

  try {
    response = await fetch(`${API_URL}${path}`, options);
  } catch {
    throw new Error(unreachable);
  }

  // Nginx answers 502-504 when the API container is down or not responding.
  if (response.status >= 502 && response.status <= 504) {
    throw new Error(unreachable);
  }

  if (!response.ok) {
    const body = await response.json().catch(() => null);
    throw new Error(body?.error || `Request failed (${response.status})`);
  }

  return response.status === 204 ? null : response.json();
}

function App() {
  // null until the first load finishes, so the empty state doesn't flash.
  const [tasks, setTasks] = useState(null);
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [error, setError] = useState("");

  async function fetchTasks() {
    try {
      setTasks(await request("/tasks"));
      setError("");
    } catch (err) {
      setError(`Couldn't load tasks: ${err.message}`);
    }
  }

  useEffect(() => {
    request("/tasks")
      .then(setTasks)
      .catch((err) => setError(`Couldn't load tasks: ${err.message}`));
  }, []);

  async function createTask(event) {
    event.preventDefault();

    if (!title.trim()) return;

    try {
      await request("/tasks", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          title,
          description,
        }),
      });
    } catch (err) {
      setError(`Couldn't add task: ${err.message}`);
      return;
    }

    setTitle("");
    setDescription("");

    fetchTasks();
  }

  async function toggleTask(task) {
    try {
      await request(`/tasks/${task.id}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          completed: !task.completed,
        }),
      });
    } catch (err) {
      setError(`Couldn't update task: ${err.message}`);
      return;
    }

    fetchTasks();
  }

  async function deleteTask(id) {
    try {
      await request(`/tasks/${id}`, {
        method: "DELETE",
      });
    } catch (err) {
      setError(`Couldn't delete task: ${err.message}`);
      return;
    }

    fetchTasks();
  }

  const doneCount = tasks?.filter((task) => task.completed).length ?? 0;
  const openCount = (tasks?.length ?? 0) - doneCount;

  return (
    <main className="app">
      <header className="header">
        <h1>Task Manager</h1>
        {tasks?.length > 0 && (
          <p className="summary">
            {openCount} open · {doneCount} done
          </p>
        )}
      </header>

      <form className="new-task" onSubmit={createTask}>
        <div className="fields">
          <input
            className="title-input"
            type="text"
            placeholder="What needs doing?"
            aria-label="Task title"
            maxLength={255}
            value={title}
            onChange={(event) => setTitle(event.target.value)}
          />

          <input
            className="description-input"
            type="text"
            placeholder="Add a description (optional)"
            aria-label="Description"
            maxLength={5000}
            value={description}
            onChange={(event) => setDescription(event.target.value)}
          />
        </div>

        <button className="primary" type="submit" disabled={!title.trim()}>
          Add task
        </button>
      </form>

      {error && (
        <div className="error" role="alert">
          <span>{error}</span>
          <button type="button" onClick={() => setError("")}>
            Dismiss
          </button>
        </div>
      )}

      {tasks?.length === 0 && (
        <p className="empty">No tasks yet. Add your first one above.</p>
      )}

      {tasks?.length > 0 && (
        <ul className="tasks">
          {tasks.map((task) => (
            <li key={task.id} className={task.completed ? "task done" : "task"}>
              <label>
                <input
                  type="checkbox"
                  checked={Boolean(task.completed)}
                  onChange={() => toggleTask(task)}
                />
                <span className="task-text">
                  <span className="task-title">{task.title}</span>
                  {task.description && (
                    <span className="task-description">{task.description}</span>
                  )}
                </span>
              </label>

              <button
                type="button"
                className="icon-button"
                aria-label={`Delete "${task.title}"`}
                title="Delete"
                onClick={() => deleteTask(task.id)}
              >
                <svg
                  width="16"
                  height="16"
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth="2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  aria-hidden="true"
                >
                  <path d="M3 6h18" />
                  <path d="M8 6V4h8v2" />
                  <path d="M19 6l-1 14H6L5 6" />
                </svg>
              </button>
            </li>
          ))}
        </ul>
      )}
    </main>
  );
}

export default App;