require('dotenv').config();
const express = require('express');
const cors = require('cors');
const paymentRoutes = require('./routes/payment_routes');

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Request Logger sederhana
app.use((req, res, next) => {
  console.log(`[${new Date().toISOString()}] ${req.method} ${req.originalUrl}`);
  next();
});

// Health check endpoint
app.get('/', (req, res) => {
  res.json({
    status: 'ok',
    service: 'Glow Beauty Store - Midtrans QRIS Backend',
    environment: process.env.MIDTRANS_IS_PRODUCTION === 'true' ? 'production' : 'sandbox',
    midtrans_key_configured: Boolean(
      process.env.MIDTRANS_SERVER_KEY &&
      !process.env.MIDTRANS_SERVER_KEY.includes('YOUR_SANDBOX_SERVER_KEY')
    ),
  });
});

// Routes
app.use('/api/payments', paymentRoutes);

// 404 Handler
app.use((req, res) => {
  res.status(404).json({ success: false, message: 'Endpoint tidak ditemukan' });
});

// Start Server
app.listen(PORT, '0.0.0.0', () => {
  console.log('==================================================');
  console.log(`🚀 Glow Beauty Backend berjalan di: http://0.0.0.0:${PORT}`);
  console.log(`📱 Akses Android Emulator : http://10.0.2.2:${PORT}`);
  console.log(`💻 Akses Chrome / Web      : http://localhost:${PORT}`);
  console.log(`🔑 Midtrans Environment    : ${process.env.MIDTRANS_IS_PRODUCTION === 'true' ? 'PRODUCTION' : 'SANDBOX'}`);
  console.log(`🔐 Server Key Terpasang    : ${process.env.MIDTRANS_SERVER_KEY && !process.env.MIDTRANS_SERVER_KEY.includes('YOUR_SANDBOX_SERVER_KEY') ? 'YA (Valid)' : 'BELUM (Perlu diisi di backend/.env)'}`);
  console.log('==================================================');
});
