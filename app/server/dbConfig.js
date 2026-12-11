// One place for connection settings, shared by the API pool and Knex.
module.exports = {
  host: process.env.DB_HOST,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  port: Number(process.env.DB_PORT || 3306),
  // The RDS parameter group rejects plaintext connections. "Amazon RDS" is mysql2's
  // built-in CA bundle, so the certificate is really verified, not just encrypted.
  ...(process.env.DB_SSL === "true" ? { ssl: "Amazon RDS" } : {}),
};
