// Runs in the one-off migration task, connected as the RDS master user.
// Creates the user the API logs in as. It can read and write rows, but it
// can't change the schema, so a bug in the API can't drop a table.
const mysql = require("mysql2/promise");
const dbConfig = require("../dbConfig");

async function main() {
  const { APP_DB_USER, APP_DB_PASSWORD, DB_NAME } = process.env;
  if (!APP_DB_USER || !APP_DB_PASSWORD) throw new Error("APP_DB_USER and APP_DB_PASSWORD are required");

  const db = await mysql.createConnection(dbConfig);
  try {
    await db.query("CREATE USER IF NOT EXISTS ?@'%' IDENTIFIED BY ?", [APP_DB_USER, APP_DB_PASSWORD]);
    await db.query("ALTER USER ?@'%' IDENTIFIED BY ?", [APP_DB_USER, APP_DB_PASSWORD]);
    await db.query("GRANT SELECT, INSERT, UPDATE, DELETE ON ??.* TO ?@'%'", [DB_NAME, APP_DB_USER]);
    console.log(`Database user "${APP_DB_USER}" is ready (SELECT, INSERT, UPDATE, DELETE only)`);
  } finally {
    await db.end();
  }
}

main().catch((error) => {
  console.error("Failed to create the app database user:", error.message);
  process.exit(1);
});
