const express = require("express");
const router = express.Router();
// ✅ ต้องถอยกลับ 1 ชั้น (..) ไปหา controllers
const reportController = require("../controllers/reportController");

// 🔴 เพิ่ม 2 บรรทัดนี้เข้าไปครับ เพื่อให้รู้จัก verifyToken และ allowRoles
const verifyToken = require('../middleware/auth'); 
const { allowRoles } = require('../middleware/role');

// Endpoint: /api/reports/expense-summary-export
// แนะนำให้ใส่ verifyToken คุมไว้ด้วยเพื่อความปลอดภัยครับ
router.get("/expense-summary-export", verifyToken, allowRoles('admin', 'CEO', 'Secretary'), reportController.exportExpenseSummary);

// Endpoint: /api/reports/income-summary-export
router.get('/income-summary-export', verifyToken, allowRoles('admin', 'CEO', 'Secretary'), reportController.exportIncomeSummary);

module.exports = router;