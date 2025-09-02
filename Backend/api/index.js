// index.js
require("dotenv").config();

const express = require('express');
const cors = require('cors');
const dotenv = require('dotenv');

// โหลดค่าจากไฟล์ .env
dotenv.config();

const app = express();
const port = process.env.PORT || 3000;

// Middleware
app.use(cors());
app.use(express.json());

// เส้นทางทดสอบ
app.get('/', (req, res) => {
  res.send('✅ VPA API is running!');
});

app.get('/login', (req, res =>{
  res.send('✅ VPA API is running!');
}))

// ตัวอย่าง API เส้นทาง
app.get('/api/hello', (req, res) => {
  res.json({ message: 'Hello from VPA API 🎉' });
});

// เริ่มเซิร์ฟเวอร์
app.listen(port, () => {
  console.log(`🚀 Server is running at http://localhost:${port}`);
});
