const express = require('express');
const router = express.Router();
const db = require('../config/database');
const pool = db.pool || db;
const verifyToken = require('../middleware/auth');
const { allowRoles } = require('../middleware/role');
const multer = require('multer');
const path = require('path');

// ✅ config multer
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, path.join(__dirname, "../uploads/receipts"));
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + "-" + Math.round(Math.random() * 1e9);
    cb(null, uniqueSuffix + path.extname(file.originalname));
  }
});
const upload = multer({ storage });

/**
 * GET /api/expenses/summary
 * รองรับ filter: site_id, start_date, end_date
 * ✅ แสดงเฉพาะ Approved เท่านั้น
 */
router.get('/summary', verifyToken, async (req, res) => {
  try {
    const { site_id, start_date, end_date } = req.query;

    if (!site_id) {
      return res.status(400).json({ success: false, message: 'Missing site_id' });
    }

    let conditions = [`site_id = $1`, `status = 'Approved'`];
    let params = [site_id];
    let i = 2;

    if (start_date) {
      conditions.push(`expense_date >= $${i++}`);
      params.push(start_date);
    }
    if (end_date) {
      conditions.push(`expense_date <= $${i++}`);
      params.push(end_date);
    }

    const { rows } = await pool.query(
      `SELECT expense_type, SUM(amount) AS total_amount
       FROM expenses
       WHERE ${conditions.join(" AND ")}
       GROUP BY expense_type
       ORDER BY total_amount DESC;`,
      params
    );

    res.json({ success: true, data: rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * GET /api/expenses
 * รองรับ query: site_id, status, start_date, end_date
 * ✅ ถ้าไม่ส่ง status มา → แสดงเฉพาะ Approved
 * ⚡ เพิ่ม join กับ sites + users เพื่อเอา site_name และ requested_by_display
 */
router.get('/', verifyToken, async (req, res) => {
  try {
    const { site_id, status, start_date, end_date } = req.query;

    const cond = ['1=1'];
    const params = [];
    let i = 1;

    if (site_id) { cond.push(`e.site_id = $${i++}`); params.push(site_id); }
    if (status) {
      cond.push(`e.status = $${i++}`);
      params.push(status);
    } else {
      cond.push(`e.status = 'Approved'`); // ✅ default = Approved
    }
    if (start_date) { cond.push(`e.expense_date >= $${i++}`); params.push(start_date); }
    if (end_date)   { cond.push(`e.expense_date <= $${i++}`); params.push(end_date); }

    const { rows } = await pool.query(
      `SELECT e.*,
              s.site_name,
              u.display_name AS requested_by_display
       FROM expenses e
       LEFT JOIN sites s ON e.site_id = s.site_id
       LEFT JOIN users u ON e.requested_by = u.user_id
       WHERE ${cond.join(' AND ')}
       ORDER BY e.expense_date DESC, e.expense_id DESC`,
      params
    );

    res.json({ success: true, data: rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * GET /api/expenses/:id
 */
router.get('/:id', verifyToken, async (req, res) => {
  try {
    const { rows } = await pool.query(`SELECT * FROM expenses WHERE expense_id=$1`, [req.params.id]);
    if (!rows.length) return res.status(404).json({ success: false, message: 'Not found' });
    res.json({ success: true, data: rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * POST /api/expenses
 * เพิ่ม expense (secretary, admin, ceo) + upload receipt
 * ✅ บันทึกเป็น Pending เสมอ
 */
router.post(
  '/',
  verifyToken,
  allowRoles('Secretary', 'admin', 'CEO','Foreman'),
  upload.single("receipt_image"),
  async (req, res) => {
    try {
      const { site_id, expense_type, amount, expense_date, description, receipt_number, vendor_name } = req.body;
      const filePath = req.file ? `/uploads/receipts/${req.file.filename}` : null;

      const result = await pool.query(
        `INSERT INTO expenses (
          site_id, expense_type, amount, expense_date, description,
          receipt_number, vendor_name, status, requested_by, created_at, updated_at, receipt_image
        ) VALUES ($1,$2,$3,$4,$5,$6,$7,'Pending',$8,NOW(),NOW(),$9)
        RETURNING *`,
        [site_id, expense_type, amount, expense_date, description, receipt_number, vendor_name, req.user.user_id, filePath]
      );

      res.json({ success: true, data: result.rows[0] });
    } catch (error) {
      console.error(error);
      res.status(500).json({ success: false, error: error.message });
    }
  }
);

/**
 * PUT /api/expenses/:id/approve
 */
router.put('/:id/approve', verifyToken, allowRoles('secretary', 'admin', 'ceo'), async (req, res) => {
  try {
    const result = await pool.query(
      `UPDATE expenses
       SET status='Approved', approved_by=$1, approved_at=NOW(), updated_at=NOW()
       WHERE expense_id=$2 RETURNING *`,
      [req.user.user_id, req.params.id]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * PUT /api/expenses/:id/reject
 */
router.put('/:id/reject', verifyToken, allowRoles('secretary', 'admin', 'ceo'), async (req, res) => {
  try {
    const { reason } = req.body;
    const result = await pool.query(
      `UPDATE expenses
       SET status='Rejected', rejection_reason=$1, approved_by=$2, approved_at=NOW(), updated_at=NOW()
       WHERE expense_id=$3 RETURNING *`,
      [reason || null, req.user.user_id, req.params.id]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// ✅ Static route สำหรับโหลดไฟล์
router.use("/uploads/receipts", express.static("api/uploads/receipts"));

module.exports = router;
