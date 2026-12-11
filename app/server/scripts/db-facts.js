// Prints the database settings the decision records rely on. Reads only.
//   scripts/migrate.sh node scripts/db-facts.js
const mysql = require("mysql2/promise");

async function main() {
  const db = await mysql.createConnection(require("../dbConfig"));
  const show = async (sql) => console.log(sql, "\n  ", JSON.stringify((await db.query(sql))[0]));

  await show("SELECT VERSION() AS version");
  await show("SHOW VARIABLES LIKE 'max_connections'");
  await show("SHOW VARIABLES LIKE 'require_secure_transport'");
  await show("SHOW STATUS LIKE 'Ssl_cipher'");
  await show("SHOW GRANTS FOR task_app");
  await show("SELECT user, COUNT(*) AS connections FROM information_schema.processlist GROUP BY user");
  await db.end();
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
