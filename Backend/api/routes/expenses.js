const express = require('express');
const router = express.Router();
const db = require('../config/database');
const pool = db.pool || db;
const verifyToken = require('../middleware/auth');
const { allowRoles } = require('../middleware/role');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { logActivity } = require('../middleware/logActivity');

// config multer
const uploadDir = path.join(__dirname, "../uploads/receipts");
if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir, { recursive: true });
}

const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, uploadDir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + "-" + Math.round(Math.random() * 1e9);
    cb(null, uniqueSuffix + path.extname(file.originalname));
  }
});
const upload = multer({ storage });

/**
 * GET /api/expenses/summary
 * ✅ FIXED: Removed strict site_id check to allow "All Sites"
 */
router.get('/summary', verifyToken, async (req, res) => {
  try {
    const { site_id, start_date, end_date } = req.query;

    // 1. Start with base query (Approved only)
    let query = `
      SELECT expense_type, SUM(amount) AS total_amount
      FROM expenses
      WHERE status = 'Approved'
    `;
    
    // 2. Prepare params array
    const params = [];
    let i = 1;

    // 3. Dynamic Filtering
    // Only filter by site if site_id is provided AND it is not "all"
    if (site_id && site_id !== 'all') {
      query += ` AND site_id = $${i++}`;
      params.push(site_id);
    }

    if (start_date) { 
        query += ` AND expense_date >= $${i++}`; 
        params.push(start_date); 
    }
    if (end_date) { 
        query += ` AND expense_date <= $${i++}`; 
        params.push(end_date); 
    }

    // 4. Grouping
    query += ` GROUP BY expense_type ORDER BY total_amount DESC`;

    const { rows } = await pool.query(query, params);

    res.json({ success: true, data: rows });
  } catch (error) {
    console.error("Summary Error:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * GET /api/expenses
 * ✅ Existing logic maintained
 */
router.get('/', verifyToken, async (req, res) => {
  try {
    const { site_id, status, start_date, end_date } = req.query;
    const cond = ['1=1'];
    const params = [];
    let i = 1;

    if (site_id && site_id !== 'all') {
      cond.push(`e.site_id = $${i++}`);
      params.push(site_id);
    }

    if (status) {
      cond.push(`e.status = $${i++}`);
      params.push(status);
    } else {
      cond.push(`e.status = 'Approved'`);
    }

    if (start_date) {
      cond.push(`e.expense_date >= $${i++}`);
      params.push(start_date);
    }
    if (end_date) {
      cond.push(`e.expense_date <= $${i++}`);
      params.push(end_date);
    }

    const { rows } = await pool.query(
      `
      SELECT 
        e.*, 
        s.site_name, 
        u1.display_name AS requested_by_name,
        u1.role AS requested_by_role,
        u2.display_name AS approved_by_name,
        u2.role AS approved_by_role
      FROM expenses e
      LEFT JOIN sites s ON e.site_id = s.site_id
      LEFT JOIN users u1 ON e.requested_by = u1.user_id
      LEFT JOIN users u2 ON e.approved_by = u2.user_id
      WHERE ${cond.join(' AND ')}
      ORDER BY e.expense_date DESC, e.expense_id DESC
      `,
      params
    );

    res.json({ success: true, data: rows });
  } catch (error) {
    console.error("❌ Error fetching expenses:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * GET /api/expenses/:id/logs
 */
router.get('/:id/logs', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;
    const { rows } = await pool.query(
      `SELECT l.*, u.display_name AS actor_name, u.role AS actor_role
       FROM activity_logs l
       LEFT JOIN users u ON l.user_id = u.user_id
       WHERE l.target_type = 'expense' AND l.target_id = $1
       ORDER BY l.created_at ASC`,
      [id]
    );

    res.json({ success: true, data: rows });
  } catch (error) {
    console.error("❌ Error fetching logs:", error);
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
 */
router.post(
  '/',
  verifyToken,
  allowRoles('Secretary', 'admin', 'CEO', 'Foreman'),
  upload.single("receipt_image"),
  async (req, res) => {
    let fileCleanup = false;
    req._auditLogged = true; 
    
    try {
      const { site_id, expense_type, amount, expense_date, description, receipt_number, vendor_name } = req.body;
      const filePath = req.file ? `/uploads/receipts/${req.file.filename}` : null;

      if (req.file) fileCleanup = true;

      const result = await pool.query(
        `INSERT INTO expenses (
          site_id, expense_type, amount, expense_date, description,
          receipt_number, vendor_name, status, requested_by, created_at, updated_at, receipt_image
        ) VALUES ($1,$2,$3,$4,$5,$6,$7,'Pending',$8,NOW(),NOW(),$9)
        RETURNING *`,
        [site_id, expense_type, amount, expense_date, description, receipt_number, vendor_name, req.user.user_id, filePath]
      );

      const expense = result.rows[0];

      await logActivity({
        user_id: req.user.user_id,
        username: req.user.username,
        action: "CREATE",
        subject: `ส่งบิล: ${expense_type} ${Number(amount).toLocaleString()} บาท`, 
        detail: `API: POST /api/expenses (ID: ${expense.expense_id})`,
        meta: { expenseId: expense.expense_id, expense_type, amount, site_id }
      });
      
      if (fileCleanup && req.file) fileCleanup = false;

      res.json({ success: true, data: expense });
    } catch (error) {
      console.error(error);
      if (fileCleanup && req.file) fs.unlink(req.file.path, (err) => console.error("Error cleaning up file:", err));
      res.status(500).json({ success: false, error: error.message });
    }
  }
);

/**
 * PUT /api/expenses/:id/approve
 */
router.put('/:id/approve', verifyToken, allowRoles('Secretary', 'admin', 'CEO'), async (req, res) => {
  req._auditLogged = true;

  try {
    const expenseId = req.params.id;
    const result = await pool.query(
      `UPDATE expenses
       SET status='Approved', approved_by=$1, approved_at=NOW(), updated_at=NOW()
       WHERE expense_id=$2 RETURNING *`,
      [req.user.user_id, expenseId]
    );

    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Not found' });

    const expense = result.rows[0];
    
    await logActivity({
      user_id: req.user.user_id,
      username: req.user.username,
      action: "UPDATE",
      subject: `อนุมัติบิล ID: ${expenseId}`, 
      detail: `API: PUT /api/expenses/${expenseId}/approve (รายการ: ${expense.expense_type})`,
      meta: { expenseId, status: 'Approved' }
    });

    res.json({ success: true, data: expense });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * PUT /api/expenses/:id/reject
 */
router.put('/:id/reject', verifyToken, allowRoles('Secretary', 'admin', 'CEO'), async (req, res) => {
  req._auditLogged = true;
  
  try {
    const expenseId = req.params.id;
    const { reason } = req.body;
    const result = await pool.query(
      `UPDATE expenses
       SET status='Rejected', rejection_reason=$1, approved_by=$2, approved_at=NOW(), updated_at=NOW()
       WHERE expense_id=$3 RETURNING *`,
      [reason || null, req.user.user_id, expenseId]
    );

    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Not found' });

    const expense = result.rows[0];
    
    await logActivity({
      user_id: req.user.user_id,
      username: req.user.username,
      action: "UPDATE",
      subject: `ปฏิเสธบิล ID: ${expenseId}`, 
      detail: `API: PUT /api/expenses/${expenseId}/reject (เหตุผล: ${reason || 'ไม่ระบุ'})`,
      meta: { expenseId, status: 'Rejected', reason }
    });

    res.json({ success: true, data: expense });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// Serve static files
router.use("/uploads/receipts", express.static("api/uploads/receipts"));

module.exports = router;