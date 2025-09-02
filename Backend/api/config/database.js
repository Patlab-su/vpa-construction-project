const { Pool } = require("pg");

const pool = new Pool({
  host: process.env.DB_HOST || "localhost",
  port: process.env.DB_PORT || 5432,
  database: process.env.DB_NAME || "vpa_construction",
  user: process.env.DB_USER || "admin",
  password: process.env.DB_PASSWORD || "admin",
});

async function testConnection() {
  try {
    const res = await pool.query("SELECT NOW()");
    console.log(`✅ Database connected successfully at ${res.rows[0].now}`);
  } catch (err) {
    console.error("❌ Database connection failed", err);
  }
}

module.exports = { pool, testConnection };
