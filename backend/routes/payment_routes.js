const express = require('express');
const router = express.Router();
const paymentController = require('../controllers/payment_controller');

// 1. Buat transaksi pembayaran QRIS
router.post('/charge-qris', (req, res) => paymentController.chargeQris(req, res));

// 2. Webhook HTTP Notification dari Midtrans
router.post('/midtrans-notification', (req, res) => paymentController.handleNotification(req, res));

// 3. Pengecekan status transaksi langsung ke Midtrans API
router.get('/status/:order_id', (req, res) => paymentController.getStatus(req, res));

// 4. Pembatalan transaksi
router.post('/cancel/:order_id', (req, res) => paymentController.cancelOrder(req, res));

// 5. Simulasi settlement lokal (untuk kebutuhan testing/praktikum)
router.post('/simulate-settlement/:order_id', (req, res) => paymentController.simulateSettlement(req, res));

module.exports = router;
