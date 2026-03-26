// lib/widgets/billing/product_grid_panel.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/models/sale_mode.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';
import 'package:puliyadis_app/services/sync_service.dart';

class ProductGridPanel extends StatefulWidget {
  final List<ProductVariant> variants;
  final Function(List<ProductVariant>) onProductTapped;
  final Map<int, TempOutletAvailableStock> availableStock;
  final Set<int> approvedForNegativeSale;
  final SaleMode saleMode;
  final Function(List<int>)? onReorder;
  final bool isReorderEnabled;
  final double crossAxisExtent;
  final bool showPrice;
  final Function(ProductVariant, bool)? onFavoriteToggle;

  const ProductGridPanel({
    super.key,
    required this.variants,
    required this.onProductTapped,
    required this.availableStock,
    required this.approvedForNegativeSale,
    required this.saleMode,
    this.onReorder,
    this.isReorderEnabled = false,
    required this.crossAxisExtent,
    this.showPrice = true,
    this.onFavoriteToggle,
  });

  @override
  State<ProductGridPanel> createState() => _ProductGridPanelState();
}

class _ProductGridPanelState extends State<ProductGridPanel> {
  late List<List<ProductVariant>> _products;

  @override
  void initState() {
    super.initState();
    _groupProducts();
  }

  @override
  void didUpdateWidget(covariant ProductGridPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.variants != widget.variants) {
      _groupProducts();
    }
  }

  void _groupProducts() {
    final Map<int, List<ProductVariant>> productMap = {};
    for (var variant in widget.variants) {
      if (variant.product != null) {
        productMap.putIfAbsent(variant.product!.id, () => []).add(variant);
      }
    }
    _products = productMap.values.toList();
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      final item = _products.removeAt(oldIndex);
      _products.insert(newIndex, item);
    });

    if (widget.onReorder != null) {
      final List<int> sortedProductIds =
          _products.map((p) => p.first.product!.id).toList();
      widget.onReorder!(sortedProductIds);
    }
  }

  Widget _buildProductImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return Container(
        color: Colors.grey.shade100,
        child: const Center(
            child:
                Icon(Icons.image_not_supported, color: Colors.grey, size: 40)),
      );
    }

    String fileName = imageUrl.split('/').last;
    File localFile = File('${SyncService.localAppDirectory}/$fileName');

    if (localFile.existsSync()) {
      return Image.file(localFile, fit: BoxFit.cover);
    }

    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (ctx, err, st) => Container(
        color: Colors.grey.shade100,
        child: const Center(
            child:
                Icon(Icons.image_not_supported, color: Colors.grey, size: 40)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_products.isEmpty) {
      return const Center(child: Text("No products found."));
    }

    const priceColor = Color(0xFFF9A825);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: GridView.builder(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: widget.crossAxisExtent,
          childAspectRatio: 0.75,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: _products.length,
        itemBuilder: (context, index) {
          final productVariants = _products[index];
          final product = productVariants.first.product!;
          final bool isInStock = productVariants
              .any((v) => (widget.availableStock[v.id]?.quantity ?? 0) > 0);
          final bool isApproved = productVariants
              .any((v) => widget.approvedForNegativeSale.contains(v.id));

          final bool showOutOfStockOverlay =
              widget.saleMode == SaleMode.counter && !isInStock && !isApproved;

          final cardContent = _buildCardContent(
              product, productVariants, priceColor, showOutOfStockOverlay);

          if (!widget.isReorderEnabled) {
            return cardContent;
          }

          return LongPressDraggable<int>(
            data: index,
            feedback: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: widget.crossAxisExtent,
                height: widget.crossAxisExtent / 0.75,
                child: Opacity(
                  opacity: 0.8,
                  child: _buildCardContent(product, productVariants, priceColor,
                      showOutOfStockOverlay,
                      isFeedback: true),
                ),
              ),
            ),
            childWhenDragging: Opacity(
              opacity: 0.3,
              child: _buildCardContent(
                  product, productVariants, priceColor, showOutOfStockOverlay),
            ),
            child: DragTarget<int>(
              onWillAccept: (fromIndex) =>
                  fromIndex != null && fromIndex != index,
              onAccept: (fromIndex) => _onReorder(fromIndex, index),
              builder: (context, candidateData, rejectedData) {
                return _buildCardContent(
                    product, productVariants, priceColor, showOutOfStockOverlay,
                    isHighlighted: candidateData.isNotEmpty);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildCardContent(
      dynamic product,
      List<ProductVariant> productVariants,
      Color priceColor,
      bool showOutOfStockOverlay,
      {bool isHighlighted = false,
      bool isFeedback = false}) {
    String priceDisplay;
    if (productVariants.length > 1) {
      final prices = productVariants.map((v) => v.price).toList();
      prices.sort();
      priceDisplay =
          "₹${prices.first.toStringAsFixed(0)} - ${prices.last.toStringAsFixed(0)}";
    } else {
      priceDisplay = "₹${productVariants.first.price.toStringAsFixed(2)}";
    }

    final mainVariant = productVariants.first;

    return Card(
      elevation: isHighlighted ? 6 : 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: isHighlighted ? Colors.blue : Colors.transparent,
            width: isHighlighted ? 2 : 0),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap:
            isFeedback ? null : () => widget.onProductTapped(productVariants),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _buildProductImage(product.imageUrl),
                  ),
                  if (showOutOfStockOverlay)
                    Container(
                      color: Colors.white.withOpacity(0.7),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            "OUT OF STOCK",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.9),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            )
                          ]),
                      child: Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.hardEdge,
                        child: InkWell(
                          onTap: () {
                            if (widget.onFavoriteToggle != null) {
                              widget.onFavoriteToggle!(
                                  mainVariant, !mainVariant.isFavorite);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(6.0),
                            child: Icon(
                              mainVariant.isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: Colors.red,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(10.0),
                // --- FIX: Replaced Column with a more flexible Wrap ---
                child: Wrap(
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (widget.showPrice)
                          Flexible(
                            child: Text(
                              priceDisplay,
                              style: TextStyle(
                                color: priceColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        else
                          const Spacer(),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF8A80),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.red.withOpacity(0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                          child: const Icon(
                            Icons.add,
                            color: Colors.white,
                            size: 18,
                          ),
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
