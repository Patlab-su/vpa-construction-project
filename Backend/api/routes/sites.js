// routes/sites.js
const express = require("express");
const router = express.Router();
const path = require("path");
const fs = require("fs");
const multer = require("multer");

const { pool } = require("../config/database");
const verifyToken = require("../middleware/auth");
const { allowRoles } = require("../middleware/role");

/** ---------------------------
 *  Upload config (non-breaking)
 *  - รองรับ multipart/form-data เฉพาะ route ที่ต้องใช้
 *  - ถ้าไม่ได้ส่งไฟล์มา (ยังส่ง JSON แบบเดิม) ก็ทำงานได้
 * --------------------------- */
const uploadDir = path.join(process.cwd(), "uploads", "sites");
fs.mkdirSync(uploadDir, { recursive: true });

const storage = multer.diskStorage({
  destination: (_, __, cb) => cb(null, uploadDir),
  filename: (_, file, cb) => {
    const ts = Date.now();
    const ext = path.extname(file.originalname || "");
    cb(null, `site_${ts}${ext}`);
  },
});
const upload = multer({
  storage,
  limits: { fileSize: 10 * 1024 * 1024 }, // 10MB
});

/** ---------------------------
 *  Helpers (ไม่ทำให้พังของเดิม)
 * --------------------------- */
const STATUS_ENUM = new Set([
  "Planning",
  "In Progress",
  "Completed",
  "On Hold",
  "Cancelled",
  "Deleted",   // ถ้าไม่อยากให้ใครเลือก ก็ยังคง validate ไว้ แต่ฟรอนต์ไม่ต้องมี option
]);

const toNullable = (v) =>
  v === undefined || v === null || String(v).trim() === "" ? null : v;

const isDateYYYYMMDD = (s) => /^\d{4}-\d{2}-\d{2}$/.test(String(s || ""));

const normDate = (s) => {
  const v = toNullable(s);
  if (!v) return null;
  // รับทั้ง 'YYYY-MM-DD' หรือ ISO แล้วตัดให้เหลือ YYYY-MM-DD
  const str = String(v);
  if (isDateYYYYMMDD(str)) return str;
  const d = new Date(str);
  if (isNaN(d.getTime())) return null;
  return d.toISOString().slice(0, 10);
};

const normNumber = (n) => {
  const v = toNullable(n);
  if (v === null) return null;
  const num = Number(v);
  if (Number.isNaN(num)) return null;
  return num;
};

const cleanupFileIf = (file) => {
  if (file?.path) {
    try {
      fs.unlinkSync(file.path);
    } catch {}
  }
};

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
        [siteId, overall || 0, structure || null, electrical || null, plumbing || null, toNullable(image_url), req.user.user_id]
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
 * - รองรับทั้ง JSON เดิม และ multipart/form-data พร้อม field "image"
 */
router.post(
  "/",
  verifyToken,
  allowRoles("admin", "ceo"),
  upload.single("image"),
  async (req, res) => {
    try {
      // รองรับทั้ง JSON และ multipart: ค่าจะอยู่ใน req.body (string)
      const {
        site_name,
        site_address,
        start_date,
        end_date,
        description,
        status,
        budget,
        map_link,
        latitude,
        longitude,
        image_url, // กรณีส่ง URL เดิมมาเอง
      } = req.body;

      // normalize
      const startDate = normDate(start_date);
      const endDate = normDate(end_date);
      const budgetNum = normNumber(budget);
      const latNum = normNumber(latitude);
      const lngNum = normNumber(longitude);

      if (!site_name || !site_address || !status || !startDate) {
        cleanupFileIf(req.file);
        return res.status(400).json({
          success: false,
          message: "กรอกข้อมูลไม่ครบ (site_name, site_address, status, start_date)",
        });
      }
      if (!STATUS_ENUM.has(status)) {
        cleanupFileIf(req.file);
        return res.status(400).json({
          success: false,
          message: "สถานะไม่ถูกต้อง (เลือก: In Progress, Completed, On Hold)",
        });
      }
      if (endDate && new Date(endDate) < new Date(startDate)) {
        cleanupFileIf(req.file);
        return res.status(400).json({
          success: false,
          message: "วันที่สิ้นสุดต้องไม่น้อยกว่าวันที่เริ่ม",
        });
      }

      // handle image: ถ้ามีไฟล์ ใช้ไฟล์; ถ้าไม่มีไฟล์แต่ส่ง image_url มาก็ใช้ตามนั้น; ถ้าไม่มีทั้งคู่ = null
      const imagePath = req.file ? `/uploads/sites/${req.file.filename}` : toNullable(image_url);

      const sql = `
        INSERT INTO sites
          (site_name, site_address, start_date, end_date, description, status,
           budget, map_link, latitude, longitude, image_url, created_by, created_at, updated_at)
        VALUES ($1, $2, $3::date, $4::date, $5, $6,
                $7, $8, $9, $10, $11, $12, NOW(), NOW())
        RETURNING *;
      `;
      const values = [
        site_name,
        site_address,
        startDate,
        endDate,
        toNullable(description),
        status,
        budgetNum,
        toNullable(map_link),
        latNum,
        lngNum,
        imagePath,
        req.user.user_id,
      ];

      const { rows } = await pool.query(sql, values);
      return res.json({ success: true, data: rows[0] });
    } catch (err) {
      console.error("Create site error:", err?.stack || err);
      // ถ้า error ให้ลบไฟล์ที่เพิ่งอัปมาเพื่อไม่ให้ค้าง
      cleanupFileIf(req.file);
      return res.status(500).json({ success: false, error: err.message });
    }
  }
);

/**
 * PUT /api/sites/:id
 * (admin, ceo)
 * - รองรับทั้ง JSON เดิม และ multipart/form-data (เปลี่ยนรูปใหม่ได้)
 */
router.put(
  "/:id",
  verifyToken,
  allowRoles("admin", "ceo"),
  upload.single("image"),
  async (req, res) => {
    try {
      const {
        site_name,
        site_address,
        start_date,
        end_date,
        description,
        status,
        budget,
        map_link,
        latitude,
        longitude,
        image_url, // ถ้าไม่ได้อัปไฟล์ใหม่ แต่มี URL เก่า
      } = req.body;

      const startDate = normDate(start_date);
      const endDate = normDate(end_date);
      const budgetNum = normNumber(budget);
      const latNum = normNumber(latitude);
      const lngNum = normNumber(longitude);

      if (!site_name || !site_address || !status || !startDate) {
        cleanupFileIf(req.file);
        return res.status(400).json({
          success: false,
          message: "กรอกข้อมูลไม่ครบ (site_name, site_address, status, start_date)",
        });
      }
      if (!STATUS_ENUM.has(status)) {
        cleanupFileIf(req.file);
        return res.status(400).json({
          success: false,
          message: "สถานะไม่ถูกต้อง (เลือก: In Progress, Completed, On Hold)",
        });
      }
      if (endDate && new Date(endDate) < new Date(startDate)) {
        cleanupFileIf(req.file);
        return res.status(400).json({
          success: false,
          message: "วันที่สิ้นสุดต้องไม่น้อยกว่าวันที่เริ่ม",
        });
      }

      // ถ้ามีไฟล์ใหม่ => ใช้ไฟล์ใหม่; ถ้าไม่มีก็ใช้ image_url เดิมที่ส่งมา; ถ้าไม่มีเลยให้ null
      const newImagePath = req.file ? `/uploads/sites/${req.file.filename}` : toNullable(image_url);

      const sql = `
        UPDATE sites
        SET site_name=$1,
            site_address=$2,
            start_date=$3::date,
            end_date=$4::date,
            description=$5,
            status=$6,
            budget=$7,
            map_link=$8,
            latitude=$9,
            longitude=$10,
            image_url=$11,
            updated_at=NOW()
        WHERE site_id=$12
        RETURNING *;
      `;
      const values = [
        site_name,
        site_address,
        startDate,
        endDate,
        toNullable(description),
        status,
        budgetNum,
        toNullable(map_link),
        latNum,
        lngNum,
        newImagePath,
        req.params.id,
      ];

      const { rows } = await pool.query(sql, values);
      if (!rows.length) {
        cleanupFileIf(req.file);
        return res.status(404).json({ success: false, message: "ไม่พบข้อมูลไซต์" });
      }

      res.json({ success: true, data: rows[0] });
    } catch (err) {
      console.error("Update site error:", err?.stack || err);
      cleanupFileIf(req.file);
      res.status(500).json({ success: false, error: err.message });
    }
  }
);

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
