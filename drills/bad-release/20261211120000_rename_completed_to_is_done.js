// Deliberately NOT expand/contract: the running version breaks the moment this runs.
exports.up = (knex) => knex.schema.alterTable("tasks", (t) => t.renameColumn("completed", "is_done"));
exports.down = (knex) => knex.schema.alterTable("tasks", (t) => t.renameColumn("is_done", "completed"));
