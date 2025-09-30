// Backend/api/routes/upload.js
const express = require("express");
const multer = require("multer");
const path = require("path");
const fs = require("fs");
const sharp = require("sharp");

const router = express.Router();

// โฟลเดอร์เก็บไฟล์ (sites)
const uploadDir = path.join(__dirname, "../uploads/sites");
if (!fs.existsSync(uploadDir)) {
  fs.mkdirSync(uploadDir, { recursive: true });
}

// ใช้ memoryStorage เก็บไฟล์ใน RAM ชั่วคราว
const storage = multer.memoryStorage();

// Filter เฉพาะไฟล์รูป
const fileFilter = (req, file, cb) => {
  const allowedTypes = /jpeg|jpg|png|webp/;
  const ext = path.extname(file.originalname).toLowerCase();
  if (allowedTypes.test(ext)) {
    cb(null, true);
  } else {
    cb(new Error("Only JPEG, JPG, PNG, and WebP files are allowed"), false);
  }
};

// ตั้งค่า Multer
const upload = multer({
  storage,
  fileFilter,
  limits: { fileSize: 5 * 1024 * 1024 }, // จำกัดขนาดไฟล์ 5MB
});

// API สำหรับอัปโหลดรูป (resize + บีบอัด + แปลงเป็น WebP)
router.post("/site-image", upload.single("image"), async (req, res) => {
  try {
    if (!req.file) {
      return res
        .status(400)
        .json({ success: false, error: "No file uploaded" });
    }

    // ใช้ชื่อไฟล์ใหม่แบบ unique
    const baseName = path
      .basename(req.file.originalname, path.extname(req.file.originalname))
      .replace(/\s+/g, "_");
    const uniqueName = `${Date.now()}-${baseName}.webp`;
    const filepath = path.join(uploadDir, uniqueName);

    // Sharp: resize กว้างสุด 1600px และบีบอัดเป็น WebP
    await sharp(req.file.buffer)
      .resize({ width: 1600, withoutEnlargement: true })
      .webp({ quality: 80 })
      .toFile(filepath);

    return res.json({
      success: true,
      message: "Upload successful",
      filename: uniqueName,
      url: `/uploads/sites/${uniqueName}`, // ✅ ส่ง url กลับไปใช้ตรง ๆ
    });
  } catch (err) {
    console.error("Upload error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
});

module.exports = router;
