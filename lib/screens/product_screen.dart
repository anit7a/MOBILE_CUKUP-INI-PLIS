import 'package:flutter/material.dart';

import '../models/product_model.dart';
import '../models/cart_item_model.dart';
import '../models/favorite_model.dart';
import '../services/api_service.dart';
import '../services/shared_pref_service.dart';
import '../database/db_helper.dart';
import '../utils/app_colors.dart';
import '../utils/currency_helper.dart';
import 'product_detail_screen.dart';

class ProductScreen extends StatefulWidget {
  final VoidCallback? onCartUpdated;

  const ProductScreen({super.key, this.onCartUpdated});

  @override
  State<ProductScreen> createState() => ProductScreenState();
}

class ProductScreenState extends State<ProductScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<ProductModel> _allProducts = [];
  List<ProductModel> _displayedProducts = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _selectedCategory = 'Semua';
  final String _selectedBrand = 'Semua';
  String _selectedSort = 'Default';

  int? _currentUserId;
  Set<int> _favoriteProductIds = {};

  final List<String> _categories = [
    'Semua',
    'Skincare',
    'Facial Wash',
    'Toner',
    'Moisturizer',
    'Serum',
    'Sunscreen',
    'Masker Wajah',
    'Makeup',
    'Foundation',
    'Cushion',
    'Lipstick',
    'Lip Tint',
    'Mascara',
    'Eyeliner',
    'Blush On',
    'Bedak',
    'Body Care',
    'Parfum',
  ];

  static const Set<String> _skincareCategories = {
    'skincare',
    'facial wash',
    'toner',
    'moisturizer',
    'serum',
    'sunscreen',
    'masker wajah',
  };

  static const Set<String> _makeupCategories = {
    'makeup',
    'foundation',
    'cushion',
    'lipstick',
    'lip tint',
    'mascara',
    'eyeliner',
    'blush on',
    'bedak',
  };

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
    _loadAllProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUser() async {
    final userId = await SharedPrefService.getUserId();
    setState(() {
      _currentUserId = userId;
    });
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    if (_currentUserId == null) {
      final userId = await SharedPrefService.getUserId();
      _currentUserId = userId;
    }
    if (_currentUserId == null) return;
    try {
      final favs = await DBHelper.instance.getFavorites(_currentUserId!);
      if (mounted) {
        setState(() {
          _favoriteProductIds = favs.map((e) => e.productId).toSet();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadAllProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final localProducts = await DBHelper.instance
          .getAllProductsFromLocalAndCache();

      List<ProductModel> apiProducts = [];
      try {
        apiProducts = await ApiService.getAllCosmeticApiProducts();
      } catch (_) {}

      final Map<int, ProductModel> combinedMap = {};
      for (final p in localProducts) {
        combinedMap[p.id] = p;
      }
      for (final p in apiProducts) {
        if (p.id < 1000) {
          combinedMap[p.id] = p;
        }
      }

      final combinedList = combinedMap.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id));

      if (mounted) {
        setState(() {
          _allProducts = combinedList;
          _isLoading = false;
        });
        _applyFilters();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  void _applyFilters() {
    List<ProductModel> temp = List.from(_allProducts);

    if (_selectedCategory != 'Semua') {
      final sel = _selectedCategory.toLowerCase();
      temp = temp.where((p) {
        final cat = p.category.toLowerCase();
        if (sel == 'skincare') {
          return _skincareCategories.contains(cat);
        }
        if (sel == 'makeup') {
          return _makeupCategories.contains(cat);
        }
        return cat == sel;
      }).toList();
    }

    if (_selectedBrand != 'Semua') {
      temp = temp
          .where((p) => p.brand.toLowerCase() == _selectedBrand.toLowerCase())
          .toList();
    }

    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      temp = temp.where((p) {
        return p.title.toLowerCase().contains(query) ||
            p.brand.toLowerCase().contains(query) ||
            p.category.toLowerCase().contains(query) ||
            p.description.toLowerCase().contains(query);
      }).toList();
    }

    if (_selectedSort == 'Harga Terendah') {
      temp.sort((a, b) => a.price.compareTo(b.price));
    } else if (_selectedSort == 'Harga Tertinggi') {
      temp.sort((a, b) => b.price.compareTo(a.price));
    } else if (_selectedSort == 'Rating Tertinggi') {
      temp.sort((a, b) => b.rating.compareTo(a.rating));
    }

    setState(() {
      _displayedProducts = temp;
    });
  }

  Future<void> _toggleFavorite(ProductModel product) async {
    if (_currentUserId == null) return;

    final fav = FavoriteModel(
      userId: _currentUserId!,
      productId: product.id,
      title: product.title,
      price: product.price,
      thumbnail: product.thumbnail,
      category: product.category,
      rating: product.rating,
    );

    final isFav = await DBHelper.instance.toggleFavorite(fav);
    setState(() {
      if (isFav) {
        _favoriteProductIds.add(product.id);
      } else {
        _favoriteProductIds.remove(product.id);
      }
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isFav
              ? '${product.title} ditambahkan ke favorit'
              : '${product.title} dihapus dari favorit',
        ),
        duration: const Duration(seconds: 1),
        backgroundColor: isFav ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }

  Future<void> _addToCart(ProductModel product) async {
    if (_currentUserId == null) return;

    final cartItem = CartItemModel(
      userId: _currentUserId!,
      productId: product.id,
      title: product.title,
      price: product.price,
      thumbnail: product.thumbnail,
      quantity: 1,
      category: product.category,
    );

    await DBHelper.instance.addToCart(cartItem);
    widget.onCartUpdated?.call();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${product.title} masuk ke keranjang'),
        duration: const Duration(seconds: 2),
        backgroundColor: AppColors.primary,
        action: SnackBarAction(
          label: 'OK',
          textColor: Colors.white,
          onPressed: () {},
        ),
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
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 30,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  Icon(Icons.spa, color: AppColors.primary),
            ),
            const SizedBox(width: 8),
            Text(
              'Glow Beauty Store',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            color: AppColors.surface,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText:
                    'Cari kosmetik (cth: facial wash, serum, lipstick)...',
                hintStyle: TextStyle(color: AppColors.textLight, fontSize: 13),
                prefixIcon: Icon(Icons.search, color: AppColors.primary),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: AppColors.textLight),
                        onPressed: () {
                          _searchController.clear();
                          _applyFilters();
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 0,
                  horizontal: 16,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: AppColors.primary, width: 1.5),
                ),
              ),
              onChanged: (_) => _applyFilters(),
            ),
          ),

          Container(
            height: 46,
            color: AppColors.surface,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategory == cat;

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 5,
                  ),
                  child: FilterChip(
                    label: Text(
                      cat,
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : AppColors.textSecondary,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        fontSize: 12,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.background,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                    showCheckmark: false,
                    onSelected: (selected) {
                      setState(() {
                        _selectedCategory = cat;
                      });
                      _applyFilters();
                    },
                  ),
                );
              },
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: AppColors.surface,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_displayedProducts.length} Produk Kosmetik',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedSort,
                    icon: Icon(Icons.sort, color: AppColors.primary, size: 18),
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Default',
                        child: Text('Urutkan: Rekomendasi'),
                      ),
                      DropdownMenuItem(
                        value: 'Harga Terendah',
                        child: Text('Harga: Termurah'),
                      ),
                      DropdownMenuItem(
                        value: 'Harga Tertinggi',
                        child: Text('Harga: Termahal'),
                      ),
                      DropdownMenuItem(
                        value: 'Rating Tertinggi',
                        child: Text('Rating: Terpopuler'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedSort = val;
                        });
                        _applyFilters();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, thickness: 1),

          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                await _loadAllProducts();
                await loadFavorites();
              },
              child: _buildBody(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(
              'Memuat katalog kosmetik...',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_off, size: 64, color: AppColors.error),
              const SizedBox(height: 16),
              Text(
                'Gagal Memuat Produk',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadAllProducts,
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text(
                  'Coba Lagi',
                  style: TextStyle(color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_displayedProducts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: AppColors.textLight),
            const SizedBox(height: 16),
            Text(
              'Produk tidak ditemukan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Coba kata kunci lain atau pilih kategori berbeda',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.58,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: _displayedProducts.length,
      itemBuilder: (context, index) {
        final product = _displayedProducts[index];
        final isFav = _favoriteProductIds.contains(product.id);
        return _buildProductCard(product, isFav);
      },
    );
  }

  Widget _buildProductCard(ProductModel product, bool isFav) {
    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailScreen(
              productId: product.id,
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
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    child: Container(
                      width: double.infinity,
                      color: Colors.white,
                      padding: const EdgeInsets.all(6),
                      child: product.thumbnail.isNotEmpty
                          ? Image.network(
                              product.thumbnail,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  Center(
                                    child: Icon(
                                      Icons.spa_outlined,
                                      color: AppColors.primary.withOpacity(
                                        0.45,
                                      ),
                                      size: 40,
                                    ),
                                  ),
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        AppColors.primary,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                          : Center(
                              child: Icon(
                                Icons.spa_outlined,
                                color: AppColors.primary.withOpacity(0.45),
                                size: 40,
                              ),
                            ),
                    ),
                  ),

                  if (product.discountPercentage > 0)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '-${product.discountPercentage.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                  Positioned(
                    bottom: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        product.category,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                      icon: Icon(
                        isFav ? Icons.favorite : Icons.favorite_border,
                        color: isFav
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        size: 20,
                      ),
                      onPressed: () => _toggleFavorite(product),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.brand,
                          style: TextStyle(
                            color: AppColors.primaryDark,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          product.title,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),

                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.star, size: 14, color: AppColors.star),
                            const SizedBox(width: 2),
                            Text(
                              product.rating.toStringAsFixed(1),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Stok: ${product.stock}',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                CurrencyHelper.formatRupiah(product.price),
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            InkWell(
                              onTap: () => _addToCart(product),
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
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
