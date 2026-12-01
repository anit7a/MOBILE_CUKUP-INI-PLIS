import 'package:flutter/material.dart';
import '../models/favorite_model.dart';
import '../models/cart_item_model.dart';
import '../database/db_helper.dart';
import '../services/shared_pref_service.dart';
import '../utils/app_colors.dart';
import '../utils/currency_helper.dart';
import 'product_detail_screen.dart';

class FavoritesScreen extends StatefulWidget {
  final VoidCallback? onCartUpdated;

  const FavoritesScreen({super.key, this.onCartUpdated});

  @override
  State<FavoritesScreen> createState() => FavoritesScreenState();
}

class FavoritesScreenState extends State<FavoritesScreen> {
  List<FavoriteModel> _favorites = [];
  bool _isLoading = true;
  int? _userId;

  @override
  void initState() {
    super.initState();
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    setState(() {
      _isLoading = true;
    });

    final userId = await SharedPrefService.getUserId();
    if (userId != null) {
      _userId = userId;
      await DBHelper.instance.seedInitialProductsIfEmpty();
      final favs = await DBHelper.instance.getFavorites(userId);
      setState(() {
        _favorites = favs;
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _removeFavorite(FavoriteModel fav) async {
    if (_userId == null) return;
    await DBHelper.instance.removeFavorite(_userId!, fav.productId);
    loadFavorites();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${fav.title} dihapus dari favorit'),
        duration: const Duration(seconds: 1),
        backgroundColor: AppColors.textSecondary,
      ),
    );
  }

  Future<void> _addToCart(FavoriteModel fav) async {
    if (_userId == null) return;

    final cartItem = CartItemModel(
      userId: _userId!,
      productId: fav.productId,
      title: fav.title,
      price: fav.price,
      thumbnail: fav.thumbnail,
      quantity: 1,
      category: fav.category,
    );

    await DBHelper.instance.addToCart(cartItem);
    widget.onCartUpdated?.call();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${fav.title} ditambahkan ke keranjang'),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0.5,
        title: Text(
          'Produk Favorit',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
        ),
      );
    }

    if (_favorites.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.favorite_border, size: 80, color: AppColors.textLight),
              const SizedBox(height: 16),
              Text(
                'Belum Ada Produk Favorit',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Simpan produk kosmetik impian Anda dengan menekan ikon hati pada katalog produk.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: loadFavorites,
      child: GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.7,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _favorites.length,
        itemBuilder: (context, index) {
          final fav = _favorites[index];
          return _buildFavoriteCard(fav);
        },
      ),
    );
  }

  Widget _buildFavoriteCard(FavoriteModel fav) {
    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailScreen(
              productId: fav.productId,
              onCartUpdated: widget.onCartUpdated,
            ),
          ),
        );
        loadFavorites();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  child: Container(
                    height: 130,
                    width: double.infinity,
                    color: Colors.white,
                    padding: const EdgeInsets.all(6),
                    child: fav.thumbnail.isNotEmpty
                        ? Image.network(
                            fav.thumbnail,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.spa_outlined,
                              color: AppColors.primary.withOpacity(0.45),
                              size: 36,
                            ),
                          )
                        : Icon(
                            Icons.spa_outlined,
                            color: AppColors.primary.withOpacity(0.45),
                            size: 36,
                          ),
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    icon: Icon(Icons.favorite, color: AppColors.primary),
                    onPressed: () => _removeFavorite(fav),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fav.title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          CurrencyHelper.formatRupiah(fav.price),
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      InkWell(
                        onTap: () => _addToCart(fav),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add_shopping_cart,
                            color: Colors.white,
                            size: 15,
                          ),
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
    );
  }
}
