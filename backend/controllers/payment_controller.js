const midtransService = require('../services/midtrans_service');

// Penyimpanan sementara untuk mencegah duplikasi notifikasi (idempotensi)
const processedNotifications = new Set();
// Cache in-memory status transaksi lokal
const transactionStore = new Map();

class PaymentController {
  /**
   * POST /api/payments/charge-qris
   * Membuat transaksi QRIS Midtrans Sandbox
   */
  async chargeQris(req, res) {
    try {
      const { order_id, items, customer } = req.body;

      if (!order_id) {
        return res.status(400).json({ success: false, message: 'order_id wajib disertakan' });
      }

      if (!items || !Array.isArray(items) || items.length === 0) {
        return res.status(400).json({ success: false, message: 'Daftar produk (items) tidak boleh kosong' });
      }

      if (!customer || !customer.name || !customer.phone) {
        return res.status(400).json({ success: false, message: 'Informasi nama dan nomor telepon pembeli wajib diisi' });
      }

      // Validasi dan kalkulasi ulang harga di sisi backend
      // (Backend tidak boleh percaya nominal total mentah yang dikirim client)
      let calculatedGross = 0;
      for (const item of items) {
        const itemPrice = Math.round(Number(item.price) || 0);
        const itemQty = Math.max(1, parseInt(item.quantity, 10) || 1);
        if (itemPrice <= 0) {
          return res.status(400).json({ success: false, message: `Harga tidak valid untuk produk: ${item.title || item.name}` });
        }
        calculatedGross += itemPrice * itemQty;
      }

      if (calculatedGross <= 0) {
        return res.status(400).json({ success: false, message: 'Total transaksi harus lebih dari Rp 0' });
      }

      console.log(`[PaymentController] Creating QRIS for Order: ${order_id}, Total: Rp${calculatedGross}`);

      // Panggil Midtrans Charge API
      const midtransResponse = await midtransService.createQrisCharge({
        orderId: order_id,
        grossAmount: calculatedGross,
        items,
        customer,
      });

      // Ekstrak URL QR Code dari actions
      let qrCodeUrl = '';
      if (Array.isArray(midtransResponse.actions)) {
        const qrAction = midtransResponse.actions.find(
          (act) => act.name === 'generate-qr-code'
        );
        if (qrAction && qrAction.url) {
          qrCodeUrl = qrAction.url;
        }
      }

      // Jika URL tidak ada di actions, gunakan fallback standar Midtrans QRIS jika ada qr_string
      if (!qrCodeUrl && midtransResponse.qr_string) {
        qrCodeUrl = `https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=${encodeURIComponent(midtransResponse.qr_string)}`;
      }

      const paymentData = {
        order_id: midtransResponse.order_id || order_id,
        transaction_id: midtransResponse.transaction_id || '',
        gross_amount: calculatedGross,
        transaction_status: midtransResponse.transaction_status || 'pending',
        payment_status: 'pending',
        order_status: 'diproses',
        qr_code_url: qrCodeUrl,
        qr_string: midtransResponse.qr_string || '',
        expiry_time: midtransResponse.expiry_time || '',
        created_at: new Date().toISOString(),
        is_mock: midtransResponse.is_mock || false,
      };

      // Simpan ke transaction store
      transactionStore.set(order_id, paymentData);

      return res.status(201).json({
        success: true,
        message: 'Transaksi QRIS berhasil dibuat',
        data: paymentData,
      });
    } catch (error) {
      console.error('[PaymentController] Error charging QRIS:', error);
      return res.status(500).json({
        success: false,
        message: error.message || 'Terjadi kesalahan pada backend payment',
      });
    }
  }

  /**
   * GET /api/payments/status/:order_id
   * Pengecekan status langsung ke Midtrans API
   */
  async getStatus(req, res) {
    try {
      const { order_id } = req.params;

      if (!order_id) {
        return res.status(400).json({ success: false, message: 'order_id wajib disertakan' });
      }

      console.log(`[PaymentController] Checking status for order: ${order_id}`);

      // Jika ada status di local cache yang sudah paid / cancelled / expired, utamakan
      const local = transactionStore.get(order_id);

      let midtransData;
      if (midtransService.isKeyConfigured()) {
        try {
          midtransData = await midtransService.checkTransactionStatus(order_id);
        } catch (err) {
          console.warn(`[PaymentController] Direct Midtrans check failed: ${err.message}. Checking local store...`);
          if (local) {
            return res.json({ success: true, data: local });
          }
          throw err;
        }
      } else {
        // Mode pengujian lokal tanpa server key
        if (local) {
          return res.json({ success: true, data: local });
        }
        midtransData = await midtransService.checkTransactionStatus(order_id);
      }

      const { paymentStatus, orderStatus } = midtransService.mapStatus(
        midtransData.transaction_status,
        midtransData.fraud_status
      );

      const result = {
        order_id,
        transaction_id: midtransData.transaction_id || (local ? local.transaction_id : ''),
        gross_amount: Number(midtransData.gross_amount) || (local ? local.gross_amount : 0),
        transaction_status: midtransData.transaction_status,
        payment_status: paymentStatus,
        order_status: orderStatus,
        status_message: midtransData.status_message,
        settlement_time: midtransData.settlement_time || null,
        qr_code_url: local ? local.qr_code_url : '',
      };

      // Update local cache
      const existing = transactionStore.get(order_id) || {};
      transactionStore.set(order_id, { ...existing, ...result });

      return res.json({
        success: true,
        data: result,
      });
    } catch (error) {
      console.error('[PaymentController] Error checking status:', error);
      return res.status(500).json({
        success: false,
        message: error.message || 'Gagal memeriksa status transaksi',
      });
    }
  }

  /**
   * POST /api/payments/cancel/:order_id
   * Membatalkan transaksi di Midtrans
   */
  async cancelOrder(req, res) {
    try {
      const { order_id } = req.params;
      console.log(`[PaymentController] Cancelling order: ${order_id}`);

      const cancelRes = await midtransService.cancelTransaction(order_id);
      const existing = transactionStore.get(order_id) || {};
      transactionStore.set(order_id, {
        ...existing,
        payment_status: 'cancelled',
        transaction_status: 'cancel',
      });

      return res.json({
        success: true,
        message: 'Transaksi berhasil dibatalkan',
        data: cancelRes,
      });
    } catch (error) {
      console.error('[PaymentController] Error cancelling order:', error);
      return res.status(500).json({
        success: false,
        message: error.message || 'Gagal membatalkan transaksi',
      });
    }
  }

  /**
   * POST /api/payments/midtrans-notification
   * Webhook HTTP Notification resmi dari Midtrans
   */
  async handleNotification(req, res) {
    try {
      const notification = req.body;
      console.log('[Midtrans Webhook] Received notification:', JSON.stringify(notification));

      const { order_id, status_code, gross_amount, signature_key, transaction_status, fraud_status } = notification;

      if (!order_id) {
        return res.status(400).json({ status: 'error', message: 'order_id tidak ditemukan' });
      }

      // Verifikasi Signature resmi Midtrans
      const isValidSignature = midtransService.verifySignature(notification);
      if (!isValidSignature && midtransService.isKeyConfigured()) {
        console.error(`[Midtrans Webhook] Invalid signature for order: ${order_id}`);
        return res.status(403).json({ status: 'error', message: 'Signature tidak valid' });
      }

      // Idempotensi: Cegah notifikasi duplikat
      const notifKey = `${order_id}-${transaction_status}-${status_code}`;
      if (processedNotifications.has(notifKey)) {
        console.log(`[Midtrans Webhook] Duplicate notification ignored for key: ${notifKey}`);
        return res.status(200).json({ status: 'ok', message: 'Notifikasi duplikat diabaikan' });
      }
      processedNotifications.add(notifKey);

      // Mapping status
      const { paymentStatus, orderStatus } = midtransService.mapStatus(transaction_status, fraud_status);

      // Simpan pembaruan status ke cache
      const existing = transactionStore.get(order_id) || {};
      transactionStore.set(order_id, {
        ...existing,
        order_id,
        transaction_id: notification.transaction_id || existing.transaction_id,
        gross_amount: Number(gross_amount) || existing.gross_amount,
        transaction_status,
        payment_status: paymentStatus,
        order_status: orderStatus,
        updated_at: new Date().toISOString(),
      });

      console.log(`[Midtrans Webhook] Order ${order_id} updated: payment_status=${paymentStatus}, order_status=${orderStatus}`);

      return res.status(200).json({
        status: 'ok',
        order_id,
        payment_status: paymentStatus,
        order_status: orderStatus,
      });
    } catch (error) {
      console.error('[Midtrans Webhook] Error processing notification:', error);
      return res.status(500).json({ status: 'error', message: error.message });
    }
  }

  /**
   * POST /api/payments/simulate-settlement/:order_id
   * Endpoint simulasi lokal khusus untuk pengujian tanpa menunggu webhook publik
   */
  async simulateSettlement(req, res) {
    try {
      const { order_id } = req.params;
      console.log(`[Simulator] Manually triggering settlement for order: ${order_id}`);

      const existing = transactionStore.get(order_id) || {};
      const updated = {
        ...existing,
        order_id,
        payment_status: 'paid',
        order_status: 'diproses',
        transaction_status: 'settlement',
        settlement_time: new Date().toISOString(),
      };
      transactionStore.set(order_id, updated);

      return res.json({
        success: true,
        message: 'Simulasi pelunasan (settlement) berhasil',
        data: updated,
      });
    } catch (error) {
      return res.status(500).json({ success: false, message: error.message });
    }
  }
}

module.exports = new PaymentController();
