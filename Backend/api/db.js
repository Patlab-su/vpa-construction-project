require("dotenv").config();

const { Pool } = require("pg");

const pool = new Pool({
  host: process.env.DB_HOST,
  port: 5432,
  user: "admin",
  password: "admin",
  database: "vpa_construction"
});



module.exports = pool;
