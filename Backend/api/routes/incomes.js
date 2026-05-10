const express = require('express');
const router = express.Router();
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { pool } = require('../config/database');
const verifyToken = require('../middleware/auth'); // ใช้ตัวเดียวกับระบบหลัก
const { allowRoles } = require('../middleware/role'); // ใช้ตัวเดียวกับระบบหลัก
const { logActivity } = require('../middleware/logActivity'); // นำเข้าฟังก์ชันเก็บ Log

// 🟢 สร้างโฟลเดอร์สำหรับเก็บสลิปรายรับ
const uploadDir = path.join(__dirname, '../uploads/slips');
if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir, { recursive: true });
}

// 🟢 ตั้งค่า Multer สำหรับอัปโหลดสลิป
const storage = multer.diskStorage({
    destination: function (req, file, cb) {
        cb(null, 'uploads/slips/'); 
    },
    filename: function (req, file, cb) {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
        cb(null, file.fieldname + '-' + uniqueSuffix + path.extname(file.originalname));
    }
});
const upload = multer({ storage: storage });

// ---------------------------------------------------------
// 1. API: ดึงข้อมูลสรุปรายรับ (หน้ากราฟวงกลม)
// ---------------------------------------------------------
router.get('/summary', verifyToken, allowRoles('admin', 'CEO', 'Secretary'), async (req, res) => {
    try {
        const { site_id, start_date, end_date } = req.query;
        let query = `
            SELECT 
                COALESCE(s.site_name, i.custom_company_name, 'ไม่ระบุ') AS site_name,
                SUM(i.amount) AS total_amount
            FROM incomes i
            LEFT JOIN sites s ON i.site_id = s.site_id
            WHERE 1=1
        `;
        const values = [];
        let paramIndex = 1;

        if (site_id && site_id !== 'all') {
            query += ` AND i.site_id = $${paramIndex++}`;
            values.push(site_id);
        }
        if (start_date) {
            query += ` AND (i.transfer_date >= $${paramIndex} OR i.check_date >= $${paramIndex})`;
            values.push(start_date);
            paramIndex++;
        }
        if (end_date) {
            query += ` AND (i.transfer_date <= $${paramIndex} OR i.check_date <= $${paramIndex})`;
            values.push(end_date);
            paramIndex++;
        }

        query += ` GROUP BY s.site_name, i.custom_company_name ORDER BY total_amount DESC;`;

        const result = await pool.query(query, values);
        res.json({ success: true, data: result.rows });
    } catch (error) {
        console.error("Error income summary:", error);
        res.status(500).json({ success: false, message: "Internal server error" });
    }
});

// ---------------------------------------------------------
// 2. API: ดึงรายการรายรับทั้งหมด (หน้าประวัติ)
// ---------------------------------------------------------
router.get('/', verifyToken, allowRoles('admin', 'CEO', 'Secretary'), async (req, res) => {
    try {
        const query = `
            SELECT i.*, s.site_name, u.display_name AS recorded_by_name
            FROM incomes i
            LEFT JOIN sites s ON i.site_id = s.site_id
            LEFT JOIN users u ON i.recorded_by = u.user_id
            ORDER BY COALESCE(i.transfer_date, i.check_date, i.created_at) DESC;
        `;
        const result = await pool.query(query);
        res.json({ success: true, data: result.rows });
    } catch (error) {
         console.error("Error fetching incomes:", error);
         res.status(500).json({ success: false, message: "Internal server error" });
    }
});

// ---------------------------------------------------------
// 3. API: บันทึกรายรับใหม่ + เก็บ Activity Logs ✅
// ---------------------------------------------------------
router.post('/', verifyToken, allowRoles('admin', 'CEO', 'Secretary'), upload.single('slip_image'), async (req, res) => {
    req._auditLogged = true; // แจ้ง Middleware audit ว่าเราจะบันทึก Log เอง
    
    try {
        const { site_id, custom_company_name, amount, check_date, transfer_date } = req.body;
        const recorded_by = req.user.user_id; 
        let slip_image_url = null;

        if (req.file) {
            slip_image_url = `/uploads/slips/${req.file.filename}`;
        }

        const query = `
            INSERT INTO incomes (site_id, custom_company_name, amount, check_date, transfer_date, slip_image_url, recorded_by)
            VALUES ($1, $2, $3, $4, $5, $6, $7)
            RETURNING *;
        `;
        
        const finalSiteId = site_id && site_id !== 'null' && site_id !== 'custom' ? site_id : null;
        const finalCustomName = custom_company_name || null;
        const finalCheckDate = check_date || null;
        const finalTransferDate = transfer_date || null;

        const result = await pool.query(query, [finalSiteId, finalCustomName, amount, finalCheckDate, finalTransferDate, slip_image_url, recorded_by]);
        const income = result.rows[0];

        // ✅ บันทึก Log กิจกรรม (เหมือนในระบบ Expenses)
        await logActivity({
            user_id: req.user.user_id,
            username: req.user.username,
            action: "CREATE",
            subject: `บันทึกรายรับ: ${finalCustomName || 'จากไซต์งาน'} ${Number(amount).toLocaleString()} บาท`, 
            detail: `API: POST /api/incomes (ID: ${income.income_id})`,
            meta: { income_id: income.income_id, amount, site_id: finalSiteId }
        });

        res.status(201).json({ success: true, message: "บันทึกรายรับสำเร็จ", data: income });

    } catch (error) {
        console.error("Error creating income:", error);
        res.status(500).json({ success: false, message: "Internal server error" });
    }
});
router.get('/income-summary-export', verifyToken, allowRoles('admin', 'CEO', 'Secretary'), async (req, res) => {
    try {
        const { site_id, start_date, end_date } = req.query;
        let query = `
            SELECT 
                COALESCE(s.site_name, i.custom_company_name, 'ไม่ระบุ') AS site_name,
                SUM(i.amount) AS total_amount
            FROM incomes i
            LEFT JOIN sites s ON i.site_id = s.site_id
            WHERE 1=1
        `;
        const values = [];
        let paramIndex = 1;

        if (site_id && site_id !== 'all') {
            query += ` AND i.site_id = $${paramIndex++}`;
            values.push(site_id);
        }
        if (start_date) {
            query += ` AND (i.transfer_date >= $${paramIndex} OR i.check_date >= $${paramIndex})`;
            values.push(start_date);
            paramIndex++;
        }
        if (end_date) {
            query += ` AND (i.transfer_date <= $${paramIndex} OR i.check_date <= $${paramIndex})`;
            values.push(end_date);
            paramIndex++;
        }

        query += ` GROUP BY s.site_name, i.custom_company_name ORDER BY total_amount DESC;`;

        const result = await pool.query(query, values);
        
        // ส่งข้อมูลกลับไปให้หน้าบ้านทำไฟล์ Excel/CSV
        res.json({ success: true, data: result.rows });
    } catch (error) {
        console.error("Error exporting income summary:", error);
        res.status(500).json({ success: false, message: "Internal server error" });
    }
});
module.exports = router;