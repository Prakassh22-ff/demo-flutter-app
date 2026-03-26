import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:puliyadis_app/api/packaging_service.dart';
import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/packaging_material.dart';
import 'package:puliyadis_app/models/packaging_material_master.dart';
import 'package:puliyadis_app/models/product_in_order.dart';

// Model for "Unordered" mode packages
class UnorderedPackage {
  String materialName;
  final TextEditingController containersController = TextEditingController(text: '1');
  final Map<int, TextEditingController> unitsPerProduct = {};
  UnorderedPackage({this.materialName = ''});
}

class PackagingMaterialDialog extends StatefulWidget {
  final List<CartItem> initialOrderItems;

  const PackagingMaterialDialog({
    super.key,
    required this.initialOrderItems,
  });

  @override
  State<PackagingMaterialDialog> createState() => _PackagingMaterialDialogState();
}

class _PackagingMaterialDialogState extends State<PackagingMaterialDialog> {
  final PackagingService _packagingService = PackagingService();
  late Future<void> _initFuture;
  List<PackagingMaterialMaster> _masterMaterials = [];

  // --- STATE SEPARATION: These are now the two independent sources of truth ---
  late List<CartItem> _orderedModeCartItems; // State for "Ordered" mode
  final List<UnorderedPackage> _unorderedPackages = []; // State for "Unordered" mode

  bool _isOrdered = true;
  int _selectedItemIndex = 0;
  
  // Computed property to always get the correct item for the "Ordered" UI
  CartItem get _selectedOrderedItem => _orderedModeCartItems[_selectedItemIndex];

  // State for "Unordered" mode UI
  late List<ProductInOrder> _productsInOrder;
  
  @override
  void initState() {
    super.initState();
    _initFuture = _initializeAndFetchData();
  }

  Future<void> _initializeAndFetchData() async {
    try {
      _masterMaterials = await _packagingService.fetchPackagingMaterials();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Could not load packaging materials: ${e.toString()}"),
            backgroundColor: Colors.red));
      }
    }

    // --- INITIALIZATION ---
    // This deep copy is now ONLY for the "Ordered" mode state.
    _orderedModeCartItems = widget.initialOrderItems
        .map((item) => CartItem(
              variant: item.variant,
              quantity: item.quantity,
              packagingMaterials: item.packagingMaterials
                  .map((p) => PackagingMaterial(
                      name: p.name,
                      containers: p.containers,
                      unitsPerContainer: p.unitsPerContainer,
                      total: p.total))
                  .toList(),
            ))
        .toList();

    // The state for "Unordered" mode is built separately.
    _productsInOrder = widget.initialOrderItems
        .map((item) => ProductInOrder(
              variant: item.variant,
              totalQuantity: item.quantity,
            ))
        .toList();

    if (_unorderedPackages.isEmpty) {
      _addUnorderedPackage();
    }
  }

  // --- THIS IS THE FINAL, CORRECTED SAVE METHOD ---
  void _saveAndPop() {
    if (_isOrdered) {
      // If the mode is "Ordered", return the state that the "Ordered" UI was modifying.
      Navigator.of(context).pop(_orderedModeCartItems);
    } else {
      // If the mode is "Unordered", we build the packaging rules and apply them
      // to a fresh copy of the cart items before returning.
      
      final List<PackagingMaterial> finalUnorderedRules = [];
      for (var packageDef in _unorderedPackages) {
        final containers = int.tryParse(packageDef.containersController.text) ?? 0;
        if (containers > 0 && packageDef.materialName.isNotEmpty) {
          int unitsPerContainer = 0;
          packageDef.unitsPerProduct.forEach((variantId, controller) {
            unitsPerContainer += int.tryParse(controller.text) ?? 0;
          });
          if (unitsPerContainer > 0) {
            finalUnorderedRules.add(PackagingMaterial(
              name: packageDef.materialName,
              containers: containers,
              unitsPerContainer: unitsPerContainer,
              total: (containers * unitsPerContainer).toDouble(),
            ));
          }
        }
      }

      // Create a fresh copy to return, ensuring no old data remains.
      final List<CartItem> resultCartItems = widget.initialOrderItems
          .map((item) => CartItem(variant: item.variant, quantity: item.quantity))
          .toList();

      // Apply the same global rules to every item.
      for (var item in resultCartItems) {
        item.packagingMaterials = finalUnorderedRules;
      }
      
      Navigator.of(context).pop(resultCartItems);
    }
  }

  // --- All other methods are unchanged, only the state they modify is now correct ---
  
  void _addOrderedMaterial() {
    setState(() {
      final defaultName = _selectedOrderedItem.variant.defaultPackagingMaterial?.name ?? '';
      _selectedOrderedItem.packagingMaterials.add(PackagingMaterial(
          name: defaultName, containers: 1, unitsPerContainer: 1, total: 1));
    });
  }

  void _removeOrderedMaterial(int materialIndex) {
    setState(() {
      _selectedOrderedItem.packagingMaterials.removeAt(materialIndex);
    });
  }

  void _updateOrderedMaterial(int materialIndex, {String? name, String? containers, String? units}) {
    final current = _selectedOrderedItem.packagingMaterials[materialIndex];
    final int cont = int.tryParse(containers ?? current.containers.toString()) ?? 1;
    final int uni = int.tryParse(units ?? current.unitsPerContainer.toString()) ?? 1;
    setState(() {
      _selectedOrderedItem.packagingMaterials[materialIndex] = PackagingMaterial(
        name: name ?? current.name,
        containers: cont,
        unitsPerContainer: uni,
        total: (cont * uni).toDouble(),
      );
    });
  }

  void _addUnorderedPackage() {
    setState(() {
      final newPackage = UnorderedPackage(
        materialName: _masterMaterials.isNotEmpty ? _masterMaterials.first.name : '',
      );
      for (var product in _productsInOrder) {
        // Initialize controllers for new package
        newPackage.unitsPerProduct[product.variant.id] = TextEditingController(); 
      }
      _unorderedPackages.add(newPackage);
      _recalculateRemainingQuantities();
    });
  }

  void _removeUnorderedPackage(int index) {
    setState(() {
      // Dispose controllers before removing
      for (var controller in _unorderedPackages[index].unitsPerProduct.values) {
        controller.dispose();
      }
      _unorderedPackages[index].containersController.dispose();
      _unorderedPackages.removeAt(index);
      _recalculateRemainingQuantities();
    });
  }

  void _recalculateRemainingQuantities() {
    for (var product in _productsInOrder) {
      product.remainingQuantity = product.totalQuantity;
    }
    for (var packageDef in _unorderedPackages) {
      final int numContainers = int.tryParse(packageDef.containersController.text) ?? 0;
      packageDef.unitsPerProduct.forEach((variantId, controller) {
        final int unitsInPackage = int.tryParse(controller.text) ?? 0;
        final product = _productsInOrder.firstWhere((p) => p.variant.id == variantId);
        product.remainingQuantity -= (numContainers * unitsInPackage);
      });
    }
    setState(() {});
  }
  
  // Dispose all controllers when the State is disposed
  @override
  void dispose() {
    for (var packageDef in _unorderedPackages) {
      packageDef.containersController.dispose();
      for (var controller in packageDef.unitsPerProduct.values) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 950, maxHeight: 800),
        child: Column(
          children: [
            _buildHeader(),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder(
                future: _initFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text("Error initializing dialog: ${snapshot.error}"));
                  }
                  
                  // --- FIX: Add LayoutBuilder for responsiveness in Ordered Mode ---
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      const double wideScreenThreshold = 600.0;
                      bool isWide = constraints.maxWidth > wideScreenThreshold;
                      bool isSingleItem = _orderedModeCartItems.length <= 1;

                      if (_isOrdered) {
                        return _buildOrderedBodyResponsive(isWide, isSingleItem);
                      } else {
                        // Unordered mode is a single vertical panel, 
                        // the existing _buildUnorderedBody handles its own scrolling logic
                        return _buildUnorderedBody(); 
                      }
                    },
                  );
                },
              ),
            ),
            _buildFooterActions(),
          ],
        ),
      ),
    );
  }
  
  Widget _buildHeader() {
    // --- FIX: Use LayoutBuilder to conditionally stack elements on narrow screens (Mobile/Tablet) ---
    return LayoutBuilder(
      builder: (context, constraints) {
        const double wideScreenThreshold = 600.0;
        bool isWide = constraints.maxWidth > wideScreenThreshold;
        
        // The core content of the header, which changes layout based on screen width
        Widget headerContent;

        if (isWide) {
          // DESKTOP/TABLET (Wide): Title, ToggleButtons, and Close Button all in one line
          headerContent = Row(
            children: [
              Text("Manage Packaging", style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const Spacer(),
              ToggleButtons(
                isSelected: [_isOrdered, !_isOrdered],
                onPressed: (index) => setState(() => _isOrdered = index == 0),
                borderRadius: BorderRadius.circular(8),
                children: const [
                  Padding(padding: EdgeInsets.symmetric(horizontal: 16.0), child: Text('Ordered')),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 16.0), child: Text('Unordered (Mix)')),
                ],
              ),
              const SizedBox(width: 16),
              IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
            ],
          );
        } else {
          // MOBILE (Narrow): Title and Close Button on one line, ToggleButtons on the next line
          headerContent = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Manage Packaging", style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 8), // Adds the new line separation
              ToggleButtons(
                isSelected: [_isOrdered, !_isOrdered],
                onPressed: (index) => setState(() => _isOrdered = index == 0),
                borderRadius: BorderRadius.circular(8),
                // Condensed padding for a neater mobile fit
                children: const [
                  Padding(padding: EdgeInsets.symmetric(horizontal: 12.0), child: Text('Ordered')),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 12.0), child: Text('Unordered (Mix)')),
                ],
              ),
            ],
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 16, 16),
          child: headerContent,
        );
      },
    );
  }

  Widget _buildFooterActions() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.grey.shade100, border: Border(top: BorderSide(color: Colors.grey.shade200))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text("Cancel")),
          const SizedBox(width: 8),
          ElevatedButton.icon(onPressed: _saveAndPop, icon: const Icon(Icons.check_circle_outline), label: const Text("Confirm & Save Packaging")),
        ],
      ),
    );
  }

  // --- RESPONSIVE ORDERED BODY ---
  Widget _buildOrderedBodyResponsive(bool isWide, bool isSingleItem) {
    if (isWide) {
      // DESKTOP/TABLET LAYOUT (Side-by-side)
      return Row(
        children: [
          _buildOrderedItemListPanel(isWide: true, isSingleItem: isSingleItem),
          const VerticalDivider(width: 1),
          _buildOrderedEditorPanel(isWide: true),
        ],
      );
    } else {
      // MOBILE LAYOUT (Stacked, with scrolling)
      return SingleChildScrollView(
        child: Column(
          children: [
            // Only show the item list if there are multiple items
            _buildOrderedItemListPanel(isWide: false, isSingleItem: isSingleItem),
            const Divider(height: 1),
            _buildOrderedEditorPanel(isWide: false),
          ],
        ),
      );
    }
  }

  // Modified to take isWide and isSingleItem for better mobile optimization
  Widget _buildOrderedItemListPanel({required bool isWide, required bool isSingleItem}) {
    // FIX: Hide the list entirely if it's a single item and it's not wide screen, 
    // to give more room to the editor view, matching the image provided.
    if (!isWide && isSingleItem) {
      return const SizedBox.shrink();
    }
    
    final panelContent = ListView.builder(
      // Crucial: Use shrinkWrap and NeverScrollableScrollPhysics on mobile
      shrinkWrap: true,
      physics: isWide ? null : const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      itemCount: _orderedModeCartItems.length,
      itemBuilder: (context, index) {
        final item = _orderedModeCartItems[index];
        final isSelected = index == _selectedItemIndex;
        double packagedQty = item.packagingMaterials.fold(0.0, (sum, p) => sum + p.total);
        final bool isComplete = packagedQty == item.quantity;
        return Card(
          elevation: 0,
          color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade200)),
          margin: const EdgeInsets.symmetric(vertical: 4), // Reduced margin for better fit
          child: ListTile(
            onTap: () => setState(() => _selectedItemIndex = index),
            leading: CircleAvatar(
              backgroundColor: isComplete ? Colors.green.shade100 : Colors.orange.shade100,
              child: Icon(isComplete ? Icons.check_circle : Icons.warning, color: isComplete ? Colors.green.shade700 : Colors.orange.shade700, size: 20),
            ),
            title: Text(item.variant.product?.name ?? 'Product', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("Qty: ${item.quantity} | Packaged: ${packagedQty.toStringAsFixed(0)}"),
          ),
        );
      },
    );
    
    // Wrap the panel content based on screen size
    if (isWide) {
      return SizedBox(width: 300, child: panelContent);
    } else {
      return panelContent;
    }
  }

  // Modified to take isWide and handle the inner list view's expansion/scrolling
  Widget _buildOrderedEditorPanel({required bool isWide}) {
    double packagedQty = _selectedOrderedItem.packagingMaterials.fold(0.0, (sum, p) => sum + p.total);
    final isComplete = packagedQty == _selectedOrderedItem.quantity;
    
    // The inner ListView for materials
    final materialsList = _selectedOrderedItem.packagingMaterials.isEmpty
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 32.0),
            child: Center(child: Text("No packaging materials added yet.")),
          )
        : ListView.builder(
            // Crucial: Use shrinkWrap and NeverScrollableScrollPhysics on mobile
            shrinkWrap: true, 
            physics: isWide ? null : const NeverScrollableScrollPhysics(),
            itemCount: _selectedOrderedItem.packagingMaterials.length,
            itemBuilder: (context, index) => _buildOrderedMaterialRow(index),
          );
    
    final mainContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      // Important: mainAxisSize.min is for the inner Column 
      // when inside SingleChildScrollView on mobile.
      mainAxisSize: isWide ? MainAxisSize.max : MainAxisSize.min, 
      children: [
        Text("Packaging for:", style: Theme.of(context).textTheme.titleSmall),
        Text(_selectedOrderedItem.variant.product?.name ?? 'Selected Item', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: isComplete ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Text(
            "Item Quantity: ${_selectedOrderedItem.quantity} / Total Packaged: ${packagedQty.toStringAsFixed(0)}",
            style: TextStyle(fontWeight: FontWeight.bold, color: isComplete ? Colors.green.shade800 : Colors.orange.shade800),
          ),
        ),
        const Divider(height: 24),
        _buildOrderedHeaderRow(),
        const SizedBox(height: 8),
        // Use Expanded only on Wide screen (Desktop/Tablet)
        isWide ? Expanded(child: materialsList) : materialsList,
        const SizedBox(height: 16),
        TextButton.icon(onPressed: _addOrderedMaterial, icon: const Icon(Icons.add), label: const Text('Add Material')),
      ],
    );
    
    // Wrap the content based on screen size
    if (isWide) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: mainContent,
        ),
      );
    } else {
      return Padding(
        padding: const EdgeInsets.all(24.0),
        child: mainContent,
      );
    }
  }

  Widget _buildOrderedHeaderRow() => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
    child: Row(
      children: [
        Expanded(flex: 4, child: Text("Material Name", style: TextStyle(fontWeight: FontWeight.bold))),
        // FIX: Condensed headers for mobile
        Expanded(flex: 2, child: Text("Cont.", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
        Expanded(flex: 2, child: Text("Units/Cont.", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
        Expanded(flex: 2, child: Text("Total", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
        SizedBox(width: 32) // Space for the delete button
      ],
    ),
  );

  Widget _buildOrderedMaterialRow(int index) {
    final material = _selectedOrderedItem.packagingMaterials[index];
    final List<DropdownMenuItem<String>> dropdownItems = [];
    final defaultMaterial = _selectedOrderedItem.variant.defaultPackagingMaterial;
    if (defaultMaterial != null) {
      dropdownItems.add(
        DropdownMenuItem(
          value: defaultMaterial.name,
          child: Row(
            children: [
              Text(defaultMaterial.name),
              const SizedBox(width: 8),
              const Text("(Default)", style: TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
      );
      dropdownItems.add(const DropdownMenuItem<String>(enabled: false, child: Divider()));
    }
    for (final masterMaterial in _masterMaterials) {
      if (masterMaterial.name != defaultMaterial?.name) {
        dropdownItems.add(
          DropdownMenuItem(
            value: masterMaterial.name,
            child: Text(masterMaterial.name),
          ),
        );
      }
    }
    final allMaterialNames = _masterMaterials.map((m) => m.name).toSet();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 4,
            child: DropdownButtonFormField<String>(
              value: material.name.isEmpty || !allMaterialNames.contains(material.name)
                  ? null
                  : material.name,
              hint: const Text('Select Material'),
              items: dropdownItems,
              onChanged: (val) => _updateOrderedMaterial(index, name: val),
              decoration: const InputDecoration(
                  border: OutlineInputBorder(borderSide: BorderSide(width: 0.5)),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2, 
            child: TextFormField(
              initialValue: material.containers.toString(), 
              onChanged: (val) => _updateOrderedMaterial(index, containers: val), 
              textAlign: TextAlign.center, 
              keyboardType: TextInputType.number, 
              decoration: const InputDecoration(
                border: OutlineInputBorder(borderSide: BorderSide(width: 0.5)),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)
              )
            )
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2, 
            child: TextFormField(
              initialValue: material.unitsPerContainer.toString(), 
              onChanged: (val) => _updateOrderedMaterial(index, units: val), 
              textAlign: TextAlign.center, 
              keyboardType: TextInputType.number, 
              decoration: const InputDecoration(
                border: OutlineInputBorder(borderSide: BorderSide(width: 0.5)),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)
              )
            )
          ),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: Center(child: Text("= ${material.total.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)))),
          IconButton(onPressed: () => _removeOrderedMaterial(index), icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20)),
        ],
      ),
    );
  }

  Widget _buildUnorderedBody() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          _buildUnorderedRemainingItems(),
          const Divider(height: 24),
          Expanded(
            child: _unorderedPackages.isEmpty
                ? const Center(child: Text("Click 'Add Package' to begin."))
                : ListView.builder(itemCount: _unorderedPackages.length, itemBuilder: (context, index) => _buildUnorderedPackageCard(index)),
          ),
          const SizedBox(height: 16),
          TextButton.icon(onPressed: _addUnorderedPackage, icon: const Icon(Icons.add), label: const Text('Add Another Package Type')),
        ],
      ),
    );
  }

  Widget _buildUnorderedRemainingItems() {
    return Card(
      elevation: 0,
      color: Colors.blue.withOpacity(0.05), // Changed from brown to blue
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Remaining Items to be Packed", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: _productsInOrder.map((p) {
                final isNegative = p.remainingQuantity < 0;
                return Chip(
                  label: Text("${p.variant.product?.name ?? ''} (${p.variant.name}): ${p.remainingQuantity}"),
                  backgroundColor: isNegative ? Colors.red.shade100 : Colors.green.shade100,
                  labelStyle: TextStyle(color: isNegative ? Colors.red.shade900 : Colors.green.shade900),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnorderedPackageCard(int index) {
    final packageDef = _unorderedPackages[index];
    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    value: packageDef.materialName.isEmpty || !_masterMaterials.any((m) => m.name == packageDef.materialName) ? null : packageDef.materialName,
                    hint: const Text('Select Material'),
                    items: _masterMaterials.map((master) => DropdownMenuItem(value: master.name, child: Text(master.name))).toList(),
                    onChanged: (val) => setState(() => packageDef.materialName = val ?? ''),
                    decoration: const InputDecoration(labelText: 'Packaging Material', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 1,
                  child: TextFormField(
                    controller: packageDef.containersController,
                    onChanged: (_) => _recalculateRemainingQuantities(),
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '# of Packages', border: OutlineInputBorder()),
                  ),
                ),
                IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _removeUnorderedPackage(index)),
              ],
            ),
            const Divider(height: 24),
            const Row(
              children: [
                Expanded(flex: 3, child: Text("Product", style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 2, child: Text("Units in This Package", style: TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
            const SizedBox(height: 8),
            ..._productsInOrder.map((product) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    Expanded(flex: 3, child: Text("${product.variant.product?.name} (${product.variant.name})")),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: packageDef.unitsPerProduct[product.variant.id],
                        onChanged: (_) => _recalculateRemainingQuantities(),
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(hintText: 'e.g., 2', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }
}