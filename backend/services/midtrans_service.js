const crypto = require('crypto');

class MidtransService {
  constructor() {
    this.serverKey = process.env.MIDTRANS_SERVER_KEY || '';
    this.isProduction = process.env.MIDTRANS_IS_PRODUCTION === 'true';
    this.baseUrl = this.isProduction
      ? 'https://api.midtrans.com/v2'
      : 'https://api.sandbox.midtrans.com/v2';
  }

  getAuthHeader() {
    const key = process.env.MIDTRANS_SERVER_KEY || this.serverKey;
    const base64Auth = Buffer.from(`${key}:`).toString('base64');
    return `Basic ${base64Auth}`;
  }

  isKeyConfigured() {
    const key = process.env.MIDTRANS_SERVER_KEY || this.serverKey;
    return key && !key.includes('YOUR_SANDBOX_SERVER_KEY') && key.trim().length > 5;
  }

  /**
   * Membuat transaksi QRIS melalui Midtrans charge API
   * POST /v2/charge
   */
  async createQrisCharge({ orderId, grossAmount, items, customer }) {
    // Validasi kelayakan key
    if (!this.isKeyConfigured()) {
      console.warn('⚠️ MIDTRANS_SERVER_KEY belum diisi di backend/.env. Silakan masukkan Server Key Sandbox resmi.');
      // Berikan fallback pengujian jika user belum memasukkan Server Key agar server tidak crash
      return {
        is_mock: true,
        status_code: '201',
        status_message: 'Midtrans QRIS Mock Test (Silakan isi MIDTRANS_SERVER_KEY di backend/.env untuk live sandbox)',
        transaction_id: `mock-tx-${Date.now()}`,
        order_id: orderId,
        gross_amount: String(Math.round(grossAmount)),
        payment_type: 'qris',
        transaction_status: 'pending',
        transaction_time: new Date().toISOString(),
        expiry_time: new Date(Date.now() + 15 * 60 * 1000).toISOString(),
        actions: [
          {
            name: 'generate-qr-code',
            method: 'GET',
            url: `https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=MIDTRANS-QRIS-TEST-${orderId}`,
          },
        ],
        qr_string: `00020101021226680016ID.CO.GOPAY.WWW011893600914382952875902150000000000000000303UME51440014ID.CO.QRIS.WWW02150000000000000000303UME5204549953033605406${Math.round(grossAmount)}5802ID5911Glow Beauty6007Jakarta61051234062070703A016304TEST`,
      };
    }

    const payload = {
      payment_type: 'qris',
      transaction_details: {
        order_id: orderId,
        gross_amount: Math.round(grossAmount),
      },
      item_details: (items || []).map((item) => ({
        id: String(item.id || item.productId || 'item').substring(0, 50),
        price: Math.round(Number(item.price) || 0),
        quantity: Math.max(1, parseInt(item.quantity, 10) || 1),
        name: String(item.title || item.name || 'Produk Kosmetik').substring(0, 50),
      })),
      customer_details: {
        first_name: customer?.name || 'Pelanggan Glow Beauty',
        email: customer?.email || 'pelanggan@glowbeauty.com',
        phone: customer?.phone || '081234567890',
      },
      qris: {
        acquirer: 'gopay',
      },
    };

    console.log(`[Midtrans] Sending charge request for Order ${orderId}:`, JSON.stringify(payload));

    const response = await fetch(`${this.baseUrl}/charge`, {
      method: 'POST',
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': this.getAuthHeader(),
      },
      body: JSON.stringify(payload),
    });

    const data = await response.json();
    console.log(`[Midtrans] Response for Order ${orderId}:`, data);

    if (!response.ok) {
      const errorMsg = data.status_message || data.error_messages?.join(', ') || 'Gagal memproses transaksi Midtrans';
      throw new Error(`Midtrans API Error (${response.status}): ${errorMsg}`);
    }

    return data;
  }

  /**
   * Pengecekan status transaksi langsung ke Midtrans API
   * GET /v2/{order_id}/status
   */
  async checkTransactionStatus(orderId) {
    if (!this.isKeyConfigured()) {
      return {
        is_mock: true,
        order_id: orderId,
        transaction_status: 'pending',
        status_message: 'Mock status check (MIDTRANS_SERVER_KEY belum diisi)',
      };
    }

    const response = await fetch(`${this.baseUrl}/${encodeURIComponent(orderId)}/status`, {
      method: 'GET',
      headers: {
        'Accept': 'application/json',
        'Authorization': this.getAuthHeader(),
      },
    });

    const data = await response.json();
    console.log(`[Midtrans] Status check for Order ${orderId}:`, data);

    if (!response.ok) {
      const errorMsg = data.status_message || 'Gagal mengecek status transaksi';
      throw new Error(`Midtrans Status Error (${response.status}): ${errorMsg}`);
    }

    return data;
  }

  /**
   * Membatalkan transaksi di Midtrans
   * POST /v2/{order_id}/cancel
   */
  async cancelTransaction(orderId) {
    if (!this.isKeyConfigured()) {
      return {
        is_mock: true,
        order_id: orderId,
        transaction_status: 'cancel',
        status_message: 'Mock transaction cancelled',
      };
    }

    const response = await fetch(`${this.baseUrl}/${encodeURIComponent(orderId)}/cancel`, {
      method: 'POST',
      headers: {
        'Accept': 'application/json',
        'Authorization': this.getAuthHeader(),
      },
    });

    const data = await response.json();
    if (!response.ok) {
      throw new Error(`Midtrans Cancel Error (${response.status}): ${data.status_message || 'Gagal membatalkan transaksi'}`);
    }

    return data;
  }

  /**
   * Verifikasi signature resmi Midtrans
   * SHA512(order_id + status_code + gross_amount + ServerKey)
   */
  verifySignature(notification) {
    const { order_id, status_code, gross_amount, signature_key } = notification;
    const serverKey = process.env.MIDTRANS_SERVER_KEY || this.serverKey;

    if (!order_id || !status_code || !gross_amount || !signature_key) {
      return false;
    }

    // Midtrans gross_amount dalam signature adalah exact string seperti "150000.00" atau "150000"
    const input = `${order_id}${status_code}${gross_amount}${serverKey}`;
    const calculatedHash = crypto.createHash('sha512').update(input).digest('hex');

    return calculatedHash.toLowerCase() === signature_key.toLowerCase();
  }

  /**
   * Mapping status transaksi Midtrans ke status lokal aplikasi
   */
  mapStatus(transactionStatus, fraudStatus) {
    let paymentStatus = 'pending';
    let orderStatus = 'diproses';

    const s = (transactionStatus || '').toLowerCase();
    const f = (fraudStatus || '').toLowerCase();

    if (s === 'settlement') {
      paymentStatus = 'paid';
      orderStatus = 'diproses';
    } else if (s === 'capture') {
      if (f === 'accept' || !fraudStatus) {
        paymentStatus = 'paid';
        orderStatus = 'diproses';
      } else {
        paymentStatus = 'pending';
        orderStatus = 'diproses';
      }
    } else if (s === 'pending') {
      paymentStatus = 'pending';
      orderStatus = 'diproses';
    } else if (s === 'deny') {
      paymentStatus = 'failed';
      orderStatus = 'diproses';
    } else if (s === 'expire') {
      paymentStatus = 'expired';
      orderStatus = 'diproses';
    } else if (s === 'cancel') {
      paymentStatus = 'cancelled';
      orderStatus = 'diproses';
    }

    return { paymentStatus, orderStatus };
  }
}

module.exports = new MidtransService();
