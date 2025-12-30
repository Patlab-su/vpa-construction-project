const express = require('express');
const bcrypt = require('bcryptjs');
const router = express.Router();
const path = require('path');
const multer = require('multer');
const fs = require('fs'); // เพิ่ม fs สำหรับ cleanup

const db = require('../config/database');
const pool = db.pool || db;

// ❗ ต้องแน่ใจว่าได้ import logActivity จาก Middleware ที่คุณได้แก้ไขไปแล้ว
const { logActivity } = require('../middleware/logActivity'); 

// 📂 config multer สำหรับ upload profile picture
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    // ใช้ path.join แบบที่ถูกต้องสำหรับ Node environment
    cb(null, path.join(process.cwd(), "uploads", "profiles"));
  },
  filename: (req, file, cb) => {
    const unique = Date.now() + "-" + Math.round(Math.random() * 1e9);
    cb(null, unique + path.extname(file.originalname));
  }
});
const upload = multer({ storage });

// =================================================================
// GET ROUTES (ไม่มีการเปลี่ยนแปลง Log เพราะไม่กระทบข้อมูล)
// =================================================================

router.get('/', async (req, res) => {
  try {
    const { role, active, page = 1, limit = 10 } = req.query;

    let query = `
      SELECT user_id, username, email, display_name, role, phone, is_active,
             first_name, last_name, nickname, profile_picture, created_at
      FROM users
      WHERE 1=1
    `;
    const params = [];
    let i = 1;

    if (role) { query += ` AND role = $${i++}`; params.push(role); }
    if (active !== undefined) { query += ` AND is_active = $${i++}`; params.push(active === 'true'); }

    const offset = (page - 1) * limit;
    query += ` ORDER BY created_at DESC LIMIT $${i++} OFFSET $${i++}`;
    params.push(limit, offset);

    const result = await pool.query(query, params);

    let countQuery = `SELECT COUNT(*) FROM users WHERE 1=1`;
    const countParams = [];
    let j = 1;
    if (role) { countQuery += ` AND role = $${j++}`; countParams.push(role); }
    if (active !== undefined) { countQuery += ` AND is_active = $${j++}`; countParams.push(active === 'true'); }

    const countResult = await pool.query(countQuery, countParams);
    const totalUsers = parseInt(countResult.rows[0].count);

    res.json({
      success: true,
      data: result.rows,
      pagination: {
        page: parseInt(page),
        limit: parseInt(limit),
        total: totalUsers,
        totalPages: Math.ceil(totalUsers / limit)
      }
    });
  } catch (error) {
    console.error("❌ Fetch users error:", error);
    res.status(500).json({ success: false, message: 'Failed to fetch users', error: error.message });
  }
});

router.get('/:id', async (req, res) => {
  try {
    const { id } = req.params;
    const result = await pool.query(`
      SELECT user_id, username, email, phone, role, display_name,
             first_name, last_name, nickname, profile_picture,
             is_active, created_at, updated_at, last_login
      FROM users WHERE user_id = $1
    `, [id]);
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'User not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (error) {
    console.error("❌ Fetch user error:", error);
    res.status(500).json({ success: false, message: 'Failed to fetch user', error: error.message });
  }
});

// =================================================================
// POST / PUT / DELETE ROUTES (มีการเปลี่ยนแปลงข้อมูล จึงต้องบันทึก Log)
// =================================================================

/**
 * POST /api/users
 * สร้าง user ใหม่
 */
router.post(
  '/',
  async (req, res) => {
    // ❗❗ [การแก้ไข] ตั้งค่า Audit Log Flag ก่อนเริ่มทำงาน
    req._auditLogged = true;

    try {
      const creator = req.user || {};
      
      const {
        username,
        password,
        email,
        phone,
        role,
        display_name,
        first_name,
        last_name,
        nickname,
        profile_picture,
        is_active = true
      } = req.body;

      if (!username || !password || !email || !role) {
        return res.status(400).json({ success: false, message: 'Missing required fields' });
      }

      const password_hash = await bcrypt.hash(password, 10);

      const result = await pool.query(`
        INSERT INTO users (username, password_hash, email, phone, role, display_name,
                           first_name, last_name, nickname, profile_picture, is_active)
        VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
        RETURNING user_id, username, email, role, display_name,
                  first_name, last_name, nickname, profile_picture, is_active, created_at
      `, [
        username,
        password_hash,
        email,
        phone || null,
        role,
        display_name || null,
        first_name || null,
        last_name || null,
        nickname || null,
        profile_picture || null,
        is_active
      ]);

      const newUser = result.rows[0];

      if (creator.user_id) {
        logActivity({
          user_id: creator.user_id,
          username: creator.username,
          action: 'CREATE',
          subject: `เพิ่มผู้ใช้งาน: ${newUser.display_name || newUser.username}`, // 🚨 แก้ Subject
          detail: `API: POST /api/users (ID: ${newUser.user_id}, Role: ${newUser.role})`, // 🚨 แก้ Detail
          meta: { targetUserId: newUser.user_id }
        });
      }

      res.status(201).json({
        success: true,
        message: 'User created successfully',
        data: newUser
      });
    } catch (error) {
      console.error("❌ Create user error:", error);
      if (error.code === '23505') {
        res.status(400).json({ success: false, message: 'Username or email already exists' });
      } else {
        res.status(500).json({ success: false, message: 'Failed to create user', error: error.message });
      }
    }
  }
);

/**
 * PUT /api/users/:id
 */
router.put(
  '/:id',
  upload.single("profile_picture"),
  async (req, res) => {
    let fileCleanup = false;
    // ❗❗ [การแก้ไข] ตั้งค่า Audit Log Flag ก่อนเริ่มทำงาน
    req._auditLogged = true;
    
    try {
      const editor = req.user || {};
      const { id } = req.params;

      const {
        email,
        phone,
        display_name,
        first_name,
        last_name,
        nickname,
        is_active,
        role
      } = req.body;

      const filePath = req.file ? `/uploads/profiles/${req.file.filename}` : null;
      if (req.file) fileCleanup = true;

      const result = await pool.query(`
        UPDATE users SET
          email = $1,
          phone = $2,
          display_name = $3,
          first_name = $4,
          last_name = $5,
          nickname = $6,
          is_active = $7,
          profile_picture = COALESCE($8, profile_picture),
          role = COALESCE($9, role),
          updated_at = CURRENT_TIMESTAMP
        WHERE user_id = $10
        RETURNING user_id, username, display_name, role, updated_at
      `, [email, phone, display_name, first_name, last_name, nickname, is_active, filePath, role, id]);

      if (!result.rows.length) return res.status(404).json({ success: false, message: 'User not found' });

      const updatedUser = result.rows[0];

      if (editor.user_id) {
        logActivity({
          user_id: editor.user_id,
          username: editor.username,
          action: 'UPDATE',
          subject: `แก้ไขข้อมูลผู้ใช้งาน: ${updatedUser.display_name || updatedUser.username}`, // 🚨 แก้ Subject
          detail: `API: PUT /api/users/${id}`,
          meta: { targetUserId: id }
        });
      }

      res.json({ success: true, message: 'User updated successfully', data: updatedUser });
    } catch (error) {
      console.error("❌ Update user error:", error);
      if (fileCleanup && req.file) {
        fs.unlink(req.file.path, () => {});
      }
      res.status(500).json({ success: false, message: 'Failed to update user', error: error.message });
    }
  }
);

/**
 * DELETE /api/users/:id
 */
router.delete(
  '/:id',
  async (req, res) => {
    // ❗❗ [การแก้ไข] ตั้งค่า Audit Log Flag ก่อนเริ่มทำงาน
    req._auditLogged = true;
    
    try {
      const deleter = req.user || {};
      const { id } = req.params;

      const userResult = await pool.query(
        `SELECT username, display_name FROM users WHERE user_id = $1`,
        [id]
      );
      const oldUser = userResult.rows[0];

      // โค้ดเดิมมีการใช้ DELETE แต่เปลี่ยนเป็น UPDATE is_active = false
      const result = await pool.query(`
        UPDATE users SET is_active = false, updated_at = CURRENT_TIMESTAMP
        WHERE user_id = $1 RETURNING user_id, username
      `, [id]);

      if (!result.rows.length) return res.status(404).json({ success: false, message: 'User not found' });

      if (deleter.user_id) {
        logActivity({
          user_id: deleter.user_id,
          username: deleter.username,
          action: 'DELETE',
          subject: `ปิดใช้งานบัญชี: ${oldUser.display_name || oldUser.username}`, // 🚨 แก้ Subject
          detail: `API: DELETE /api/users/${id}`,
          meta: { targetUserId: id }
        });
      }

      res.json({ success: true, message: 'User deleted successfully', data: result.rows[0] });
    } catch (error) {
      console.error("❌ Delete user error:", error);
      res.status(500).json({ success: false, message: 'Failed to delete user', error: error.message });
    }
  }
);


module.exports = router;