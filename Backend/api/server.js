require("dotenv").config();
const express = require("express");
const cors = require("cors");
const path = require("path");
const fs = require("fs");
const cookieParser = require("cookie-parser");
const { pool, testConnection } = require("./config/database");
const verifyToken = require("./middleware/auth");

// 📌 Swagger UI
const swaggerUi = require("swagger-ui-express");
const YAML = require("yamljs");
const swaggerDocument = YAML.load(path.join(__dirname, "docs", "openapi.yaml"));

const app = express();
const PORT = process.env.PORT || 3000;

// ——————————————————————————————
// เตรียมโฟลเดอร์ uploads ถ้ายังไม่มี
// ——————————————————————————————
["sites", "profiles", "receipts"].forEach((dir) => {
  const uploadDir = path.join(__dirname, "uploads", dir);
  fs.mkdirSync(uploadDir, { recursive: true });
});

// ——————————————————————————————
// Middleware
// ——————————————————————————————
app.use(cookieParser());
app.use(
  cors({
    origin: true,
    credentials: true,
  })
);

app.use(express.json({ limit: "20mb" }));
app.use(express.urlencoded({ extended: true, limit: "20mb" }));

// ✅ เสิร์ฟไฟล์รูปใน /uploads พร้อม no-cache
app.use(
  "/uploads",
  express.static(path.join(__dirname, "uploads"), {
    setHeaders: (res) => {
      res.set("Cache-Control", "no-store");
    },
  })
);

// ✅ Request log
app.use((req, res, next) => {
  const start = Date.now();
  res.on("finish", () => {
    console.log(
      `${new Date().toISOString()} - ${req.method} ${req.originalUrl} ${res.statusCode} - ${
        Date.now() - start
      }ms`
    );
  });
  next();
});

// ✅ Test DB connection
testConnection();

// ——————————————————————————————
// Swagger API Docs
// ——————————————————————————————
app.use("/api-docs", swaggerUi.serve, swaggerUi.setup(swaggerDocument));

// ——————————————————————————————
// Health-check endpoint
// ——————————————————————————————
app.get("/api/health", async (_req, res) => {
  try {
    const { rows } = await pool.query("SELECT NOW()");
    res.json({
      status: "healthy",
      database: "connected",
      timestamp: rows[0].now,
      environment: process.env.NODE_ENV || "development",
    });
  } catch (error) {
    console.error("Health check failed:", error);
    res.status(500).json({
      status: "error",
      message: error.message,
      database: "disconnected",
    });
  }
});

// ——————————————————————————————
// API Routes
// ——————————————————————————————
app.use("/api/auth", require("./routes/auth"));
app.use("/api/dashboard", verifyToken, require("./routes/dashboard"));
app.use("/api/users", verifyToken, require("./routes/users"));
app.use("/api/sites", verifyToken, require("./routes/sites"));
app.use("/api/workers", verifyToken, require("./routes/workers"));
app.use("/api/expenses", verifyToken, require("./routes/expenses"));
app.use("/api/reports", verifyToken, require("./routes/reports"));
app.use("/api/site-workers", verifyToken, require("./routes/site-workers"));
app.use("/api/upload", verifyToken, require("./routes/upload")); // ✅ upload.js เส้นนี้ตรงแล้ว

// ——————————————————————————————
// Production: เสิร์ฟ frontend build
// ——————————————————————————————
if (process.env.NODE_ENV === "production") {
  const frontendPath = path.join(__dirname, "../../web-app/dist");
  if (fs.existsSync(frontendPath)) {
    app.use(express.static(frontendPath));
    app.get("*", (_req, res) => {
      res.sendFile(path.join(frontendPath, "index.html"));
    });
  }
}

// ——————————————————————————————
// 404 handler
// ——————————————————————————————
app.use("*", (req, res) => {
  res.status(404).json({
    message: "Route not found",
    path: req.originalUrl,
    method: req.method,
  });
});

// ——————————————————————————————
// Global error handler
// ——————————————————————————————
app.use((err, req, res, _next) => {
  console.error("Error occurred:", err.stack);

  if (err.code && err.code.startsWith("23")) {
    return res.status(400).json({
      message: "Database constraint error",
      error: process.env.NODE_ENV === "development" ? err.message : "Invalid data",
    });
  }
  if (err.name === "JsonWebTokenError") {
    return res.status(401).json({ message: "Invalid token" });
  }
  if (err.name === "TokenExpiredError") {
    return res.status(401).json({ message: "Token expired" });
  }
  if (err.name === "ValidationError") {
    return res.status(400).json({
      message: "Validation error",
      errors: err.errors,
    });
  }

  res.status(err.status || 500).json({
    message: err.message || "Internal server error",
    error: process.env.NODE_ENV === "development" ? err.stack : undefined,
  });
});

// ——————————————————————————————
// Graceful shutdown
// ——————————————————————————————
process.on("SIGTERM", async () => {
  console.log("SIGTERM received, shutting down gracefully...");
  await pool.end();
  process.exit(0);
});

process.on("SIGINT", async () => {
  console.log("SIGINT received, shutting down gracefully...");
  await pool.end();
  process.exit(0);
});

// ——————————————————————————————
// Start server
// ——————————————————————————————
app.listen(PORT, "0.0.0.0", () => {
  console.log(`🚀 VPA Construction API running on port ${PORT}`);
  console.log(`🌍 Environment: ${process.env.NODE_ENV || "development"}`);
  console.log(`🔍 Health:       http://localhost:${PORT}/api/health`);
  console.log(`📂 Uploads:      http://localhost:${PORT}/uploads`);
  console.log(`📖 API Docs:     http://localhost:${PORT}/api-docs`);
});
