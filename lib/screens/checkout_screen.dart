import 'dart:math';

import 'package:flutter/material.dart';

import '../models/cart_item_model.dart';
import '../models/order_model.dart';
import '../database/db_helper.dart';
import '../services/shared_pref_service.dart';
import '../services/notification_service.dart';
import '../screens/qris_payment_screen.dart';
import '../utils/app_colors.dart';
import '../utils/currency_helper.dart';

class CheckoutScreen extends StatefulWidget {
  final List<CartItemModel> cartItems;
  final double totalPrice;
  final bool isDirectPurchase;

  const CheckoutScreen({
    super.key,
    required this.cartItems,
    required this.totalPrice,
    this.isDirectPurchase = false,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  String _selectedPayment = 'QRIS';
  bool _isProcessing = false;
  int? _userId;

  final List<String> _paymentMethods = [
    'QRIS',
    'Transfer Bank (BCA / Mandiri / BRI)',
    'E-Wallet (GoPay / OVO / ShopeePay)',
    'COD (Bayar di Tempat)',
  ];

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadUserInfo() async {
    final userId = await SharedPrefService.getUserId();
    if (userId != null) {
      _userId = userId;
      final user = await DBHelper.instance.getUserById(userId);
      if (user != null) {
        if (_nameController.text.isEmpty) _nameController.text = user.name;
        if (_phoneController.text.isEmpty && user.phone.isNotEmpty)
          _phoneController.text = user.phone;
        if (_addressController.text.isEmpty)
          _addressController.text = user.address;
      }
    }
  }

  Future<void> _processCheckout() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Silakan masukkan nama pembeli'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Silakan masukkan alamat lengkap pengiriman'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Sesi pengguna tidak valid. Silakan login kembali.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      final user = await DBHelper.instance.getUserById(_userId!);
      if (user != null) {
        await DBHelper.instance.updateUserProfile(
          user.copyWith(
            name: name,
            phone: phone.isNotEmpty ? phone : user.phone,
            address: address,
          ),
        );
      }

      final randomNum = Random().nextInt(9000) + 1000;
      final orderNumber =
          'GB-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}-$randomNum';

      final fullShippingInfo = phone.isNotEmpty
          ? '$name ($phone)\n$address'
          : '$name\n$address';

      if (_selectedPayment.contains('QRIS')) {
        final expiryDt = DateTime.now().add(const Duration(minutes: 15));
        final expiryTime = expiryDt.toLocal().toString().split('.')[0];

        final order = OrderModel(
          userId: _userId!,
          orderNumber: orderNumber,
          totalAmount: widget.totalPrice,
          paymentMethod: 'QRIS',
          paymentStatus: 'pending',
          orderStatus: 'diproses',
          shippingAddress: fullShippingInfo,
          orderDate: DateTime.now().toLocal().toString().split('.')[0],
          expiryTime: expiryTime,
        );

        final orderItems = widget.cartItems
            .map(
              (c) => OrderItemModel(
                productId: c.productId,
                title: c.title,
                price: c.price,
                thumbnail: c.thumbnail,
                quantity: c.quantity,
              ),
            )
            .toList();

        await DBHelper.instance.createOrder(
          order: order,
          items: orderItems,
          clearUserCart: false,
        );

        if (!mounted) return;
        setState(() {
          _isProcessing = false;
        });

        await Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => QrisPaymentScreen(
              order: order,
              clearCartOnSuccess: !widget.isDirectPurchase,
            ),
          ),
        );
        return;
      }

      final order = OrderModel(
        userId: _userId!,
        orderNumber: orderNumber,
        totalAmount: widget.totalPrice,
        paymentMethod: _selectedPayment,
        paymentStatus: 'paid',
        orderStatus: 'diproses',
        shippingAddress: fullShippingInfo,
        orderDate: DateTime.now().toLocal().toString().split('.')[0],
      );

      final orderItems = widget.cartItems
          .map(
            (c) => OrderItemModel(
              productId: c.productId,
              title: c.title,
              price: c.price,
              thumbnail: c.thumbnail,
              quantity: c.quantity,
            ),
          )
          .toList();

      await DBHelper.instance.createOrder(
        order: order,
        items: orderItems,
        clearUserCart: !widget.isDirectPurchase,
      );

      await NotificationService.instance.showOrderSuccess(
        orderNumber,
        widget.totalPrice,
      );

      if (!mounted) return;
      setState(() {
        _isProcessing = false;
      });

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.success, size: 28),
              const SizedBox(width: 8),
              const Text('Pesanan Berhasil!'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nomor Pesanan: $orderNumber',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Total Pembayaran: ${CurrencyHelper.formatRupiah(widget.totalPrice)}',
              ),
              const SizedBox(height: 4),
              Text('Metode: $_selectedPayment'),
              const SizedBox(height: 12),
              Text(
                'Pesanan Anda sedang diproses. Cek notifikasi dan tab Pesanan untuk memantau status pengiriman.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(
                  context,
                  true,
                ); // Kembali dan refresh keranjang/pesanan
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              child: const Text(
                'Lihat Pesanan',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat pesanan: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0.5,
        title: Text(
          'Checkout Pembayaran',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.person_pin_outlined, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Informasi Pembeli & Pengiriman',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: 'Nama Pembeli',
                      labelStyle: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.person_outline,
                        color: AppColors.textLight,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Nomor Telepon / WhatsApp',
                      labelStyle: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.phone_outlined,
                        color: AppColors.textLight,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _addressController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Alamat Lengkap Pengiriman',
                      labelStyle: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                      hintText: 'Jl. Mawar No. 12, Kel. Sukajadi, Kota...',
                      hintStyle: TextStyle(
                        color: AppColors.textLight,
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.location_on_outlined,
                        color: AppColors.textLight,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.payment_outlined, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Metode Pembayaran',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._paymentMethods.map((method) {
                      return RadioListTile<String>(
                        title: Text(
                          method,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: _selectedPayment == method
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        value: method,
                        groupValue: _selectedPayment,
                        activeColor: AppColors.primary,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedPayment = val;
                            });
                          }
                        },
                      );
                    }),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Ringkasan Pesanan (${widget.cartItems.length} Produk)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  ...widget.cartItems.map((item) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              width: 44,
                              height: 44,
                              color: AppColors.background,
                              child: item.thumbnail.isNotEmpty
                                  ? Image.network(
                                      item.thumbnail,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) => Icon(
                                            Icons.image,
                                            size: 20,
                                            color: AppColors.textLight,
                                          ),
                                    )
                                  : Icon(
                                      Icons.image,
                                      size: 20,
                                      color: AppColors.textLight,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.quantity} x ${CurrencyHelper.formatRupiah(item.price)}',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            CurrencyHelper.formatRupiah(item.totalPrice),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Tagihan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        CurrencyHelper.formatRupiah(widget.totalPrice),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          child: ElevatedButton(
            onPressed: _isProcessing ? null : _processCheckout,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: _isProcessing
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    'Konfirmasi & Bayar (${CurrencyHelper.formatRupiah(widget.totalPrice)})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
