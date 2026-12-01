import 'dart:async';
import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../database/db_helper.dart';
import '../services/notification_service.dart';
import '../utils/app_colors.dart';
import '../utils/currency_helper.dart';
import 'payment_success_screen.dart';

class QrisPaymentScreen extends StatefulWidget {
  final OrderModel order;
  final bool clearCartOnSuccess;

  const QrisPaymentScreen({
    super.key,
    required this.order,
    this.clearCartOnSuccess = true,
  });

  @override
  State<QrisPaymentScreen> createState() => _QrisPaymentScreenState();
}

class _QrisPaymentScreenState extends State<QrisPaymentScreen> {
  late OrderModel _currentOrder;
  bool _isProcessing = false;
  bool _isCancelling = false;
  String? _expiryDisplay;

  @override
  void initState() {
    super.initState();
    _currentOrder = widget.order;
    _calculateExpiry();
  }

  void _calculateExpiry() {
    if (_currentOrder.expiryTime != null && _currentOrder.expiryTime!.isNotEmpty) {
      try {
        final dt = DateTime.parse(_currentOrder.expiryTime!).toLocal();
        final hour = dt.hour.toString().padLeft(2, '0');
        final min = dt.minute.toString().padLeft(2, '0');
        _expiryDisplay = 'Bayar sebelum $hour:$min WIB';
      } catch (_) {
        _expiryDisplay = 'Batas waktu pembayaran 15 menit';
      }
    } else {
      _expiryDisplay = 'Batas waktu pembayaran 15 menit';
    }
  }

  // Proses Konfirmasi Pembayaran Internal Aplikasi
  Future<void> _processInternalPayment() async {
    if (_isProcessing || _currentOrder.isPaid) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      // 1. Tampilkan loading singkat simulasi pemrosesan pembayaran
      await Future.delayed(const Duration(milliseconds: 1000));

      // 2. Ubah payment_status menjadi paid dan order_status menjadi diproses di SQLite
      await DBHelper.instance.updatePaymentStatusByOrderNumber(
        orderNumber: _currentOrder.orderNumber,
        paymentStatus: 'paid',
        orderStatus: 'diproses',
      );

      // 3. Kosongkan keranjang jika pembayaran berhasil
      if (widget.clearCartOnSuccess) {
        final db = await DBHelper.instance.database;
        await db.delete('cart', where: 'user_id = ?', whereArgs: [_currentOrder.userId]);
      }

      // 4. Update state lokal
      _currentOrder = _currentOrder.copyWith(
        paymentStatus: 'paid',
        orderStatus: 'diproses',
      );

      // 5. Picu Local Notification hanya satu kali
      await NotificationService.instance.showPaymentSuccess(_currentOrder.orderNumber);

      if (!mounted) return;

      // 6. Arahkan pengguna ke halaman Pembayaran Berhasil
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PaymentSuccessScreen(
            orderNumber: _currentOrder.orderNumber,
            totalAmount: _currentOrder.totalAmount,
            paymentMethod: 'QRIS',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memproses pembayaran: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _cancelPayment() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Batalkan Transaksi?'),
        content: const Text('Apakah Anda yakin ingin membatalkan transaksi pembayaran ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Tidak', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              elevation: 0,
            ),
            child: const Text('Ya, Batalkan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isCancelling = true;
    });

    try {
      await DBHelper.instance.updatePaymentStatusByOrderNumber(
        orderNumber: _currentOrder.orderNumber,
        paymentStatus: 'cancelled',
      );

      setState(() {
        _currentOrder = _currentOrder.copyWith(paymentStatus: 'cancelled');
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaksi pembayaran berhasil dibatalkan'),
            backgroundColor: Colors.grey,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membatalkan transaksi: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCancelling = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPaid = _currentOrder.isPaid;
    final isCancelled = _currentOrder.isCancelled;
    final isExpired = _currentOrder.isExpired;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0.5,
        centerTitle: true,
        title: Text(
          'Pembayaran QRIS',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context, isPaid),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Card Utama Pembayaran Minimalis & Elegan
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // 1. Logo QRIS & Badge Status
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red.shade700,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'QRIS',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      _buildStatusBadge(),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 2. Nominal Pembayaran Rupiah (Menonjol)
                  Text(
                    'Total Pembayaran',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    CurrencyHelper.formatRupiah(_currentOrder.totalAmount),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      letterSpacing: -0.5,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // 3. Nomor Pesanan & Batas Waktu
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'No. Pesanan: ${_currentOrder.orderNumber}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (_expiryDisplay != null && !isPaid && !isCancelled && !isExpired) ...[
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.access_time, size: 12, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Text(
                                _expiryDisplay!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 4. Gambar QR Code sebagai Elemen Visual
                  if (isPaid) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          Icon(Icons.check_circle, color: AppColors.success, size: 76),
                          const SizedBox(height: 14),
                          const Text(
                            'Pembayaran Lunas',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Terima kasih, pesanan Anda sedang dipersiapkan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ] else if (isCancelled) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          Icon(Icons.cancel_outlined, color: AppColors.error, size: 76),
                          const SizedBox(height: 14),
                          const Text(
                            'Transaksi Dibatalkan',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Pesanan ini telah dibatalkan oleh pengguna.',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Container Visual QR Code Bersih
                    Container(
                      width: 230,
                      height: 230,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: CustomPaint(
                        painter: _VisualQrPainter(seed: _currentOrder.orderNumber),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Teks "Pindai QR Code untuk membayar"
                    Text(
                      'Pindai QR Code untuk membayar',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Keterangan singkat pembayaran
                    Text(
                      'Gunakan aplikasi e-wallet atau mobile banking apa pun yang mendukung pembayaran QRIS.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Tombol Aksi Pembayaran
            if (!isPaid && !isCancelled && !isExpired) ...[
              // Tombol "Saya Sudah Bayar" (Tombol Utama)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : _processInternalPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text(
                          'Saya Sudah Bayar',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 10),

              // Tombol Batalkan Transaksi
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _isCancelling ? null : _cancelPayment,
                  child: Text(
                    _isCancelling ? 'Membatalkan...' : 'Batalkan Transaksi',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, isPaid),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text(
                    'Kembali ke Pesanan',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge() {
    final status = _currentOrder.paymentStatus.toLowerCase();
    Color bg;
    Color fg;
    String label;

    switch (status) {
      case 'paid':
      case 'settlement':
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
        label = 'Lunas';
        break;
      case 'pending':
        bg = Colors.amber.shade50;
        fg = Colors.amber.shade900;
        label = 'Menunggu Pembayaran';
        break;
      case 'cancelled':
        bg = Colors.grey.shade100;
        fg = Colors.grey.shade800;
        label = 'Dibatalkan';
        break;
      case 'failed':
      default:
        bg = Colors.red.shade50;
        fg = Colors.red.shade800;
        label = 'Gagal';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// CustomPainter untuk menggambar pola QR Code yang presisi, tajam, dan elegan
class _VisualQrPainter extends CustomPainter {
  final String seed;

  _VisualQrPainter({required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final paintDark = Paint()
      ..color = const Color(0xFF1A1A1A)
      ..style = PaintingStyle.fill;

    const int gridSize = 25;
    final cellSize = size.width / gridSize;

    // 1. Gambar Finder Pattern (Top-Left, Top-Right, Bottom-Left)
    _drawFinderPattern(canvas, 0, 0, cellSize, paintDark);
    _drawFinderPattern(canvas, gridSize - 7, 0, cellSize, paintDark);
    _drawFinderPattern(canvas, 0, gridSize - 7, cellSize, paintDark);

    // 2. Gambar modul data berbasis seed yang stabil
    final int hash = seed.hashCode.abs();
    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        // Lewati area 3 corner finder pattern (7x7 + 1 padding)
        final inTopLeft = r <= 7 && c <= 7;
        final inTopRight = r <= 7 && c >= gridSize - 8;
        final inBottomLeft = r >= gridSize - 8 && c <= 7;
        // Lewati area tengah untuk logo mini QRIS
        final inCenter = r >= 10 && r <= 14 && c >= 10 && c <= 14;

        if (inTopLeft || inTopRight || inBottomLeft || inCenter) continue;

        // Pseudo-random bit deterministik dari posisi dan seed
        final val = (hash * (r * 31 + c * 17) + (r ^ c * 23)) % 100;
        if (val > 44) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(c * cellSize, r * cellSize, cellSize * 0.9, cellSize * 0.9),
              Radius.circular(cellSize * 0.15),
            ),
            paintDark,
          );
        }
      }
    }

    // 3. Logo Mini di tengah QR
    final centerRect = Rect.fromLTWH(
      10 * cellSize,
      10 * cellSize,
      5 * cellSize,
      5 * cellSize,
    );
    final centerPaint = Paint()..color = Colors.white;
    canvas.drawRRect(RRect.fromRectAndRadius(centerRect, Radius.circular(cellSize * 0.8)), centerPaint);

    final borderPaint = Paint()
      ..color = Colors.red.shade700
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(RRect.fromRectAndRadius(centerRect, Radius.circular(cellSize * 0.8)), borderPaint);

    // Mini QRIS Badge Text di tengah
    final textPainter = TextPainter(
      text: TextSpan(
        text: 'QR',
        style: TextStyle(
          color: Colors.red.shade700,
          fontWeight: FontWeight.w900,
          fontSize: cellSize * 2.1,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        centerRect.center.dx - textPainter.width / 2,
        centerRect.center.dy - textPainter.height / 2,
      ),
    );
  }

  void _drawFinderPattern(Canvas canvas, int col, int row, double cellSize, Paint paint) {
    final x = col * cellSize;
    final y = row * cellSize;

    // Outer 7x7
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, 7 * cellSize, 7 * cellSize),
        Radius.circular(cellSize * 0.8),
      ),
      paint,
    );

    // Inner white 5x5
    final whitePaint = Paint()..color = Colors.white;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + cellSize, y + cellSize, 5 * cellSize, 5 * cellSize),
        Radius.circular(cellSize * 0.4),
      ),
      whitePaint,
    );

    // Center dark 3x3
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 2 * cellSize, y + 2 * cellSize, 3 * cellSize, 3 * cellSize),
        Radius.circular(cellSize * 0.4),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _VisualQrPainter oldDelegate) => oldDelegate.seed != seed;
}
