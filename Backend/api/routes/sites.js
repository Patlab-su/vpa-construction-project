const express = require("express");
const router = express.Router();
const { pool } = require("../config/database");
const verifyToken = require("../middleware/auth");
const { allowRoles } = require("../middleware/role");

/**
 * GET /api/sites
 * รายการไซต์งานทั้งหมด (ทุก role login ดูได้)
 */
router.get("/", verifyToken, async (req, res) => {
  try {
    const sql = `
      SELECT site_id, site_name, site_address, start_date, end_date,
             description, status, budget, map_link, latitude, longitude,
             image_url, created_by, created_at, updated_at
      FROM sites
      ORDER BY site_id;
    `;
    const { rows } = await pool.query(sql);
    res.json({ success: true, data: rows });
  } catch (err) {
    console.error(err);
    res.status(500).json({ success: false, error: err.message });
  }
});

/**
 * GET /api/sites/:id
 */
router.get("/:id", verifyToken, async (req, res) => {
  try {
    const sql = `
      SELECT site_id, site_name, site_address, start_date, end_date, description,
             status, budget, map_link, latitude, longitude, image_url, created_by,
             created_at, updated_at
      FROM sites
      WHERE site_id = $1
    `;
    const { rows } = await pool.query(sql, [req.params.id]);
    if (!rows.length) return res.status(404).json({ success: false, message: "ไม่พบข้อมูลไซต์" });
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    console.error(err);
    res.status(500).json({ success: false, error: err.message });
  }
});

/**
 * GET /api/sites/:id/progress
 */
router.get("/:id/progress", verifyToken, async (req, res) => {
  try {
    const siteId = req.params.id;
    const { rows } = await pool.query(
      `SELECT overall, structure, electrical, plumbing, image_url, created_at
       FROM site_progress_updates
       WHERE site_id = $1
       ORDER BY created_at DESC
       LIMIT 1`,
      [siteId]
    );
    if (!rows.length) {
      return res.json({ success: true, data: { overall: 0, breakdown: {}, last_updated: null } });
    }
    const latest = rows[0];
    res.json({
      success: true,
      data: {
        overall: latest.overall,
        breakdown: {
          structure: latest.structure,
          electrical: latest.electrical,
          plumbing: latest.plumbing,
        },
        last_updated: latest.created_at,
        image_url: latest.image_url,
      },
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ success: false, error: err.message });
  }
});

/**
 * POST /api/sites/:id/progress
 * (staff, foreman, secretary, admin, ceo)
 */
router.post(
  "/:id/progress",
  verifyToken,
  allowRoles("staff", "foreman", "secretary", "admin", "ceo"),
  async (req, res) => {
    try {
      const { overall, structure, electrical, plumbing, image_url } = req.body;
      const siteId = req.params.id;

      await pool.query(
        `INSERT INTO site_progress_updates
         (site_id, overall, structure, electrical, plumbing, image_url, updated_by)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [siteId, overall || 0, structure || null, electrical || null, plumbing || null, image_url || null, req.user.user_id]
      );

      if (image_url) {
        await pool.query(
          `UPDATE sites SET image_url = $1, updated_at = NOW() WHERE site_id = $2`,
          [image_url, siteId]
        );
      }

      res.json({ success: true, message: "อัปเดทความคืบหน้าเรียบร้อย" });
    } catch (err) {
      console.error(err);
      res.status(500).json({ success: false, error: err.message });
    }
  }
);

/**
 * POST /api/sites
 * (admin, ceo)
 */
router.post("/", verifyToken, allowRoles("admin", "ceo"), async (req, res) => {
  try {
    const { site_name, site_address, start_date, end_date, description, status, budget, map_link, latitude, longitude, image_url } = req.body;
    const sql = `
      INSERT INTO sites
        (site_name, site_address, start_date, end_date, description, status,
         budget, map_link, latitude, longitude, image_url, created_by, created_at, updated_at)
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, NOW(), NOW())
      RETURNING *;
    `;
    const values = [site_name, site_address, start_date || null, end_date || null, description, status, budget || null, map_link, latitude || null, longitude || null, image_url, req.user.user_id];
    const { rows } = await pool.query(sql, values);
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    console.error(err);
    res.status(500).json({ success: false, error: err.message });
  }
});

/**
 * PUT /api/sites/:id
 * (admin, ceo)
 */
router.put("/:id", verifyToken, allowRoles("admin", "ceo"), async (req, res) => {
  try {
    const { site_name, site_address, start_date, end_date, description, status, budget, map_link, latitude, longitude, image_url } = req.body;
    const sql = `
      UPDATE sites
      SET site_name=$1, site_address=$2, start_date=$3, end_date=$4, description=$5,
          status=$6, budget=$7, map_link=$8, latitude=$9, longitude=$10, image_url=$11, updated_at=NOW()
      WHERE site_id=$12 RETURNING *;
    `;
    const values = [site_name, site_address, start_date || null, end_date || null, description, status, budget || null, map_link, latitude || null, longitude || null, image_url, req.params.id];
    const { rows } = await pool.query(sql, values);
    if (!rows.length) return res.status(404).json({ success: false, message: "ไม่พบข้อมูลไซต์" });
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    console.error(err);
    res.status(500).json({ success: false, error: err.message });
  }
});

/**
 * DELETE /api/sites/:id
 * (admin, ceo)
 */
router.delete("/:id", verifyToken, allowRoles("admin", "ceo"), async (req, res) => {
  try {
    const sql = `DELETE FROM sites WHERE site_id=$1 RETURNING *`;
    const { rows } = await pool.query(sql, [req.params.id]);
    if (!rows.length) return res.status(404).json({ success: false, message: "ไม่พบข้อมูลไซต์" });
    res.json({ success: true, message: "ลบไซต์งานสำเร็จ" });
  } catch (err) {
    console.error(err);
    res.status(500).json({ success: false, error: err.message });
  }
});

module.exports = router;
