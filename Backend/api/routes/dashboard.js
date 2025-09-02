const express = require("express");
const router = express.Router();
const { pool } = require("../config/database");

const verifyToken = require("../middleware/auth");

router.get("/", verifyToken, async (req, res) => {
  try {
    console.log("👤 req.user =", req.user);
    if (!req.user || !req.user.user_id) {
      return res.status(401).json({ message: "Unauthorized" });
    }

    const userId = req.user.user_id;

    // ✅ ดึงข้อมูลผู้ใช้
    const userResult = await pool.query(
      `SELECT user_id, username, display_name, first_name, last_name, email, role
       FROM users
       WHERE user_id = $1`,
      [userId]
    );

    // ✅ ดึงข้อมูลไซต์ เพิ่ม map_link เข้าไป
    const sitesResult = await pool.query(
      `SELECT site_id, site_name, description, status, budget, site_address,
              start_date, end_date, image_url, map_link
       FROM sites
       WHERE status != 'Cancelled'
       ORDER BY site_id`
    );

    const siteIds = sitesResult.rows.map(s => s.site_id);

    let workers = [];
    let expenses = [];

    // ✅ ถ้ามี site_ids ค่อยไปดึงข้อมูลเพิ่มเติม
    if (siteIds.length > 0) {
      const workersResult = await pool.query(
        `SELECT * FROM site_workers WHERE site_id = ANY($1)`,
        [siteIds]
      );

      const expensesResult = await pool.query(
        `SELECT * FROM expenses WHERE site_id = ANY($1)`,
        [siteIds]
      );

      workers = workersResult.rows;
      expenses = expensesResult.rows;
    }

    res.json({
      user: userResult.rows[0],
      sites: sitesResult.rows,
      workers,
      expenses
    });

  } catch (err) {
    console.error("❌ Dashboard error:", err);
    res.status(500).json({
      message: "Internal server error",
      error: err.message
    });
  }
});

module.exports = router;
