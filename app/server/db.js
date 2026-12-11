const mysql = require("mysql2/promise");

const pool = mysql.createPool({
  ...require("./dbConfig"),
  // Per task. tasks x this must stay under RDS max_connections (see docs/decisions/0008).
  connectionLimit: Number(process.env.DB_POOL_SIZE || 10),
});

module.exports = pool;
