const { pool } = require("../config/database");
const ExcelJS = require("exceljs");
const { logActivity } = require('../middleware/logActivity');

// ---------------------------------------------------------
// 1. Export รายจ่าย (Expenses)
// ---------------------------------------------------------
exports.exportExpenseSummary = async (req, res) => {
  try {
    const { site_id, start_date, end_date } = req.query;

    let query = `
      SELECT 
        e.expense_date, 
        e.description, 
        e.amount, 
        e.expense_type, 
        s.site_name, 
        u.username as requester
      FROM expenses e
      JOIN sites s ON e.site_id = s.site_id
      LEFT JOIN users u ON e.requested_by = u.user_id 
      WHERE e.status = 'Approved' 
    `;

    const queryParams = [];
    let paramIndex = 1;

    if (site_id && site_id !== "all" && site_id !== "undefined") {
      query += ` AND e.site_id = $${paramIndex++}`;
      queryParams.push(site_id);
    }

    if (start_date && start_date !== "undefined") {
      query += ` AND e.expense_date >= $${paramIndex++}`;
      queryParams.push(start_date);
    }

    if (end_date && end_date !== "undefined") {
      query += ` AND e.expense_date <= $${paramIndex++}`;
      queryParams.push(end_date);
    }

    query += ` ORDER BY e.expense_date DESC`;

    const result = await pool.query(query, queryParams);
    const expenses = result.rows;

    if (req.user) {
      await logActivity({
        user_id: req.user.user_id,
        username: req.user.username,
        action: "EXPORT",
        subject: "ดาวน์โหลดรายงานสรุปค่าใช้จ่าย (Excel)",
        detail: `Filter: Site=${site_id || 'All'}, Date=${start_date || '-'} to ${end_date || '-'}`,
        meta: { resultCount: expenses.length }
      });
    }

    const workbook = new ExcelJS.Workbook();
    const worksheet = workbook.addWorksheet("Expense Summary");

    worksheet.columns = [
      { header: "วันที่", key: "date", width: 15 },
      { header: "ไซต์งาน", key: "site", width: 20 },
      { header: "รายการ", key: "description", width: 30 },
      { header: "ประเภท", key: "type", width: 15 },
      { header: "ผู้เบิก", key: "requester", width: 15 },
      { header: "จำนวนเงิน", key: "amount", width: 15, style: { numFmt: '#,##0.00' } }, 
    ];
    
    worksheet.getRow(1).font = { bold: true };
    worksheet.getRow(1).alignment = { vertical: 'middle', horizontal: 'center' };

    const TYPE_LABEL = {
      Materials: "ค่าวัสดุก่อสร้าง",
      Labor: "ค่าแรงคนงาน",
      Equipment: "ค่าเช่าอุปกรณ์",
      Transportation: "ค่าขนส่ง",
      Utilities: "ค่าสาธารณูปโภค",
      Other: "อื่นๆ",
    };

    let totalAmount = 0;
    expenses.forEach((row) => {
      worksheet.addRow({
        date: new Date(row.expense_date),
        site: row.site_name,
        description: row.description,
        type: TYPE_LABEL[row.expense_type] || row.expense_type,
        requester: row.requester || "-",
        amount: Number(row.amount),
      });
      totalAmount += Number(row.amount);
    });

    worksheet.addRow({});
    const totalRow = worksheet.addRow({ description: "รวมสุทธิ", amount: totalAmount });
    totalRow.font = { bold: true, color: { argb: 'FF0000' } };
    totalRow.getCell('amount').numFmt = '#,##0.00';

    res.setHeader("Content-Type", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
    res.setHeader("Content-Disposition", `attachment; filename=Expense_Summary_${Date.now()}.xlsx`);

    await workbook.xlsx.write(res);
    res.end();
  } catch (err) {
    console.error("❌ Export Error:", err);
    res.status(500).json({ message: "Export Failed" });
  }
};

// ---------------------------------------------------------
// 2. Export รายรับ (Incomes)
// ---------------------------------------------------------
exports.exportIncomeSummary = async (req, res) => {
  try {
    const { site_id, start_date, end_date } = req.query;

    let query = `
      SELECT 
        COALESCE(s.site_name, i.custom_company_name, 'ไม่ระบุ') AS site_name,
        i.amount,
        i.transfer_date,
        i.check_date,
        u.display_name AS recorded_by_name
      FROM incomes i
      LEFT JOIN sites s ON i.site_id = s.site_id
      LEFT JOIN users u ON i.recorded_by = u.user_id
      WHERE 1=1
    `;

    const queryParams = [];
    let paramIndex = 1;

    if (site_id && site_id !== "all" && site_id !== "undefined") {
      query += ` AND i.site_id = $${paramIndex++}`;
      queryParams.push(site_id);
    }
    if (start_date && start_date !== "undefined") {
      query += ` AND (i.transfer_date >= $${paramIndex} OR i.check_date >= $${paramIndex})`;
      queryParams.push(start_date);
      paramIndex++;
    }
    if (end_date && end_date !== "undefined") {
      query += ` AND (i.transfer_date <= $${paramIndex} OR i.check_date <= $${paramIndex})`;
      queryParams.push(end_date);
      paramIndex++;
    }

    query += ` ORDER BY COALESCE(i.transfer_date, i.check_date, i.created_at) DESC`;

    const result = await pool.query(query, queryParams);
    const incomes = result.rows;

    if (req.user) {
      await logActivity({
        user_id: req.user.user_id,
        username: req.user.username,
        action: "EXPORT",
        subject: "ดาวน์โหลดรายงานสรุปรายรับ (Excel)",
        detail: `Filter: Site=${site_id || 'All'}, Date=${start_date || '-'} to ${end_date || '-'}`,
        meta: { resultCount: incomes.length }
      });
    }

    const workbook = new ExcelJS.Workbook();
    const worksheet = workbook.addWorksheet("Income Summary");

    worksheet.columns = [
      { header: "วันที่โอน/รับเช็ค", key: "date", width: 20 },
      { header: "ไซต์งาน / แหล่งที่มา", key: "site", width: 30 },
      { header: "ผู้บันทึก", key: "recorder", width: 20 },
      { header: "จำนวนเงิน", key: "amount", width: 15, style: { numFmt: '#,##0.00' } },
    ];
    
    worksheet.getRow(1).font = { bold: true };

    let totalIncome = 0;
    incomes.forEach((row) => {
      worksheet.addRow({
        date: row.transfer_date || row.check_date ? new Date(row.transfer_date || row.check_date) : "-",
        site: row.site_name,
        recorder: row.recorded_by_name || "-",
        amount: Number(row.amount),
      });
      totalIncome += Number(row.amount);
    });

    worksheet.addRow({});
    const totalRow = worksheet.addRow({ site: "รวมรายรับทั้งสิ้น", amount: totalIncome });
    totalRow.font = { bold: true, color: { argb: '008000' } };
    totalRow.getCell('amount').numFmt = '#,##0.00';

    res.setHeader("Content-Type", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
    res.setHeader("Content-Disposition", `attachment; filename=Income_Summary_${Date.now()}.xlsx`);

    await workbook.xlsx.write(res);
    res.end();
  } catch (err) {
    console.error("❌ Export Income Error:", err);
    res.status(500).json({ message: "Export Failed" });
  }
};