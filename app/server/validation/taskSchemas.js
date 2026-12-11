const { z } = require("zod");

const taskTitle = z
  .string({
    error: (issue) =>
      issue.input === undefined
        ? "Title is required"
        : "Title must be a string",
  })
  .min(1, "Title is required")
  .max(255, "Title must be 255 characters or less");

const taskDescription = z
  .string()
  .max(5000, "Description must be 5000 characters or less")
  .optional();

const createTaskSchema = z.object({
  title: taskTitle,
  description: taskDescription,
});

// PATCH is a partial update: every field is optional, but at least one
// must be sent. Description may be null to clear it.
const updateTaskSchema = z
  .object({
    title: taskTitle.optional(),
    description: taskDescription.nullable(),
    completed: z
      .boolean({
        error: "Completed must be a boolean",
      })
      .optional(),
  })
  .refine((data) => Object.keys(data).length > 0, {
    error: "At least one field must be provided",
  });

const taskIdSchema = z.coerce.number().int().positive();

module.exports = {
  createTaskSchema,
  updateTaskSchema,
  taskIdSchema,
};