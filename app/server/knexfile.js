const dotenv = require("dotenv");

dotenv.config({
  path: process.env.NODE_ENV === "test" ? ".env.test" : ".env",
  quiet: true,
});

const config = {
  client: "mysql2",
  connection: require("./dbConfig"),
  migrations: { directory: "./migrations" },
};

// Knex picks the block named after NODE_ENV. Without "production" here,
// `npm run migrate` fails on ECS, where NODE_ENV=production.
module.exports = { development: config, test: config, production: config };
