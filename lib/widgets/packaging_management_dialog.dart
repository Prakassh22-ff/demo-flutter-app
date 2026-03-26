import 'package:flutter/material.dart';
import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/packaging_material.dart';

class PackagingManagementDialog extends StatefulWidget {
  final List<CartItem> cartItems;

  const PackagingManagementDialog({super.key, required this.cartItems});

  @override
  State<PackagingManagementDialog> createState() =>
      _PackagingManagementDialogState();
}

class _PackagingManagementDialogState extends State<PackagingManagementDialog> {
  late List<CartItem> _localCartItems;
  int _selectedItemIndex = 0;

  @override
  void initState() {
    super.initState();
    // Create a deep copy to work with, so changes are only saved on confirmation
    _localCartItems = widget.cartItems
        .map((item) => CartItem(
            variant: item.variant,
            quantity: item.quantity,
            packagingMaterials: item.packagingMaterials
                .map((p) => PackagingMaterial(
                    name: p.name,
                    containers: p.containers,
                    unitsPerContainer: p.unitsPerContainer,
                    total: p.total))
                .toList()))
        .toList();
  }

  CartItem get _selectedItem => _localCartItems[_selectedItemIndex];

  void _addMaterial() {
    setState(() {
      _selectedItem.packagingMaterials.add(PackagingMaterial(
          name: '', containers: 1, unitsPerContainer: 1, total: 1));
    });
  }

  void _removeMaterial(int materialIndex) {
    setState(() {
      _selectedItem.packagingMaterials.removeAt(materialIndex);
    });
  }

  void _updateMaterial(int materialIndex,
      {String? name, String? containers, String? units}) {
    final current = _selectedItem.packagingMaterials[materialIndex];
    final int cont =
        int.tryParse(containers ?? current.containers.toString()) ?? 1;
    final int uni =
        int.tryParse(units ?? current.unitsPerContainer.toString()) ?? 1;

    setState(() {
      _selectedItem.packagingMaterials[materialIndex] = PackagingMaterial(
        name: name ?? current.name,
        containers: cont,
        unitsPerContainer: uni,
        total: (cont * uni).toDouble(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Manage Packaging",
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              // --- RESPONSIVE LAYOUT IMPLEMENTATION ---
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Use a threshold for switching between Row and Column
                  const double wideScreenThreshold = 600.0;
                  bool isWide = constraints.maxWidth > wideScreenThreshold;

                  if (isWide) {
                    // DESKTOP/TABLET LAYOUT (Side-by-side)
                    return Row(
                      children: [
                        SizedBox(
                          width: 300, // Fixed width for item list on desktop
                          child: _buildItemListPanel(isWide: true),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: _buildPackagingEditorPanel(isWide: true)),
                      ],
                    );
                  } else {
                    // MOBILE LAYOUT (Stacked, with scrolling)
                    return SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildItemListPanel(isWide: false),
                          const Divider(height: 1),
                          _buildPackagingEditorPanel(isWide: false),
                        ],
                      ),
                    );
                  }
                },
              ),
            ),
            _buildFooterActions(),
          ],
        ),
      ),
    );
  }

  // Modified to accept isWide, but its logic remains mostly the same, 
  // only slightly simplifying the physics
  Widget _buildItemListPanel({required bool isWide}) {
    return ListView.builder(
      // shrinkWrap and physics are crucial for the mobile (Column + SingleChildScrollView) layout
      shrinkWrap: true,
      physics: isWide ? null : const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16.0),
      itemCount: _localCartItems.length,
      itemBuilder: (context, index) {
        final item = _localCartItems[index];
        final isSelected = index == _selectedItemIndex;
        double packagedQty =
            item.packagingMaterials.fold(0.0, (sum, p) => sum + p.total);
        final bool isComplete = packagedQty == item.quantity;

        return Card(
          elevation: 0,
          color: isSelected
              ? Theme.of(context).primaryColor.withOpacity(0.1)
              : Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                  color: isSelected
                      ? Theme.of(context).primaryColor
                      : Colors.grey.shade200)),
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: ListTile(
            onTap: () => setState(() => _selectedItemIndex = index),
            leading: CircleAvatar(
              backgroundColor:
                  isComplete ? Colors.green.shade100 : Colors.orange.shade100,
              child: Icon(
                isComplete ? Icons.check_circle : Icons.warning,
                color: isComplete
                    ? Colors.green.shade700
                    : Colors.orange.shade700,
                size: 20,
              ),
            ),
            title: Text(item.variant.product?.name ?? 'Product',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
                "Qty: ${item.quantity} | Packaged: ${packagedQty.toStringAsFixed(0)}"),
          ),
        );
      },
    );
  }

  // Modified to accept isWide and handle the inner list view's expansion
  Widget _buildPackagingEditorPanel({required bool isWide}) {
    double packagedQty =
        _selectedItem.packagingMaterials.fold(0.0, (sum, p) => sum + p.total);
    final bool isComplete = packagedQty == _selectedItem.quantity;

    // The inner ListView for materials
    final materialsList = _selectedItem.packagingMaterials.isEmpty
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 32.0),
            child: Center(
              child: Text("No packaging materials added yet."),
            ),
          )
        : ListView.builder(
            // Crucial: Use shrinkWrap and NeverScrollablePhysics on mobile
            // so the parent SingleChildScrollView can scroll.
            shrinkWrap: true,
            physics: isWide ? null : const NeverScrollableScrollPhysics(),
            itemCount: _selectedItem.packagingMaterials.length,
            itemBuilder: (context, index) {
              return _buildMaterialRow(index);
            },
          );

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        // Important: mainAxisSize.min is for the inner Column 
        // when inside SingleChildScrollView on mobile.
        mainAxisSize: isWide ? MainAxisSize.max : MainAxisSize.min, 
        children: [
          Text("Packaging for:",
              style: Theme.of(context).textTheme.titleSmall),
          Text(_selectedItem.variant.product?.name ?? 'Selected Item',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isComplete
                  ? Colors.green.withOpacity(0.1)
                  : Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              "Item Quantity: ${_selectedItem.quantity} / Total Packaged: ${packagedQty.toStringAsFixed(0)}",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isComplete
                    ? Colors.green.shade800
                    : Colors.orange.shade800,
              ),
            ),
          ),
          const Divider(height: 24),
          _buildHeaderRow(),
          const SizedBox(height: 8),
          // Use Expanded only on Wide screen (Desktop/Tablet)
          isWide ? Expanded(child: materialsList) : materialsList,
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: _addMaterial,
            icon: const Icon(Icons.add),
            label: const Text('Add Material'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderRow() => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
        child: Row(
          children: [
            Expanded(
                flex: 4,
                child: Text("Material Name",
                    style: TextStyle(fontWeight: FontWeight.bold))),
            Expanded(
                flex: 2,
                child: Text("Containers",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.bold))),
            Expanded(
                flex: 2,
                child: Text("Units/Cont.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.bold))),
            Expanded(
                flex: 2,
                child: Text("Total",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.bold))),
            SizedBox(width: 40)
          ],
        ),
      );

  Widget _buildMaterialRow(int index) {
    final material = _selectedItem.packagingMaterials[index];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 4,
            child: TextFormField(
              initialValue: material.name,
              onChanged: (val) => _updateMaterial(index, name: val),
              decoration: const InputDecoration(
                  hintText: 'e.g., Cover, Box', border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              initialValue: material.containers.toString(),
              onChanged: (val) => _updateMaterial(index, containers: val),
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              initialValue: material.unitsPerContainer.toString(),
              onChanged: (val) => _updateMaterial(index, units: val),
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Center(
                child: Text("= ${material.total.toStringAsFixed(0)}",
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16))),
          ),
          IconButton(
              onPressed: () => _removeMaterial(index),
              icon: const Icon(Icons.delete_outline, color: Colors.red)),
        ],
      ),
    );
  }

  Widget _buildFooterActions() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel")),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(context).pop(_localCartItems),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text("Confirm & Save Packaging"),
          )
        ],
      ),
    );
  }
}