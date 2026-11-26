// apps/admin-portal/lib/screens/product_form/widgets/variant_form_dialog.dart
// Propósito: Modal de alta y edición de variantes físicas (SKUs) con autocompletado
// desde el historial de variantes registradas en el comercio (tenant).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:admin_portal/models/product/product.dart';

/// Diálogo modal para crear o modificar una [ProductVariant] del producto actual.
///
/// Sigue el patrón presentacional desacoplado: recibe la lista de sugerencias
/// históricas (`variantHistory`) desde `ProductFormHandler` y retorna una
/// instancia validada de [ProductVariant] sin ejecutar llamadas HTTP directas.
class VariantFormDialog extends StatefulWidget {
  /// Variante existente a editar; si es `null`, opera en modo creación.
  final ProductVariant? initialVariant;

  /// ID del producto padre (0 si el producto aún no fue persistido).
  final int productId;

  /// Precio de venta sugerido por defecto desde el formulario maestro.
  final double defaultSalePrice;

  /// Costo sugerido por defecto desde el formulario maestro.
  final double? defaultCostPrice;

  /// Historial deduplicado de variantes del tenant para sugerencias en vivo.
  final List<ProductVariant> variantHistory;

  /// Variantes actuales del producto (usado para validar SKU/EAN único).
  final List<ProductVariant> existingVariants;

  /// Índice de la variante editada dentro de [existingVariants] (si aplica).
  final int? editingIndex;

  /// Crea el diálogo modal de gestión de variante.
  const VariantFormDialog({
    super.key,
    this.initialVariant,
    required this.productId,
    required this.defaultSalePrice,
    this.defaultCostPrice,
    required this.variantHistory,
    required this.existingVariants,
    this.editingIndex,
  });

  /// Despliega el diálogo y retorna la [ProductVariant] confirmada o `null` si se cancela.
  static Future<ProductVariant?> show(
    BuildContext context, {
    ProductVariant? initialVariant,
    required int productId,
    required double defaultSalePrice,
    double? defaultCostPrice,
    required List<ProductVariant> variantHistory,
    required List<ProductVariant> existingVariants,
    int? editingIndex,
  }) {
    return showDialog<ProductVariant>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VariantFormDialog(
        initialVariant: initialVariant,
        productId: productId,
        defaultSalePrice: defaultSalePrice,
        defaultCostPrice: defaultCostPrice,
        variantHistory: variantHistory,
        existingVariants: existingVariants,
        editingIndex: editingIndex,
      ),
    );
  }

  @override
  State<VariantFormDialog> createState() => _VariantFormDialogState();
}

class _VariantFormDialogState extends State<VariantFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _typeController;
  late final TextEditingController _salePriceController;
  late final TextEditingController _costPriceController;
  late final TextEditingController _stockController;
  late final TextEditingController _minStockController;
  late final TextEditingController _skuController;
  late final TextEditingController _barcodeController;

  late bool _isVisible;
  late bool _isAvailable;
  late bool _allowBackorder;

  /// Tipos base recomendados combinados con tipos históricos del tenant.
  late final List<String> _availableTypes;

  /// Subconjunto filtrado del historial de variantes según el texto tipeado en Nombre.
  List<ProductVariant> _filteredSuggestions = const [];

  bool get _isEditing => widget.initialVariant != null;

  @override
  void initState() {
    super.initState();
    final v = widget.initialVariant;

    _nameController = TextEditingController(text: v?.name ?? '');
    _typeController = TextEditingController(text: v?.type ?? 'Presentación');
    _salePriceController = TextEditingController(
      text: (v?.salePrice ?? widget.defaultSalePrice).toStringAsFixed(0),
    );
    final cost = v?.costPrice ?? widget.defaultCostPrice;
    _costPriceController = TextEditingController(
      text: cost != null ? cost.toStringAsFixed(0) : '',
    );
    _stockController = TextEditingController(
      text: (v?.stock ?? 10).toString(),
    );
    _minStockController = TextEditingController(
      text: v?.minStock?.toString() ?? '',
    );
    _skuController = TextEditingController(text: v?.sku ?? '');
    _barcodeController = TextEditingController(text: v?.barcode ?? '');

    _isVisible = v?.isVisibleInShowcase ?? true;
    _isAvailable = v?.isAvailable ?? true;
    _allowBackorder = v?.allowBackorder ?? false;

    final typeSet = <String>{
      'Presentación',
      'Peso',
      'Volumen',
      'Talle',
      'Medida',
      ...widget.variantHistory
          .map((h) => h.type.trim())
          .where((t) => t.isNotEmpty),
    };
    _availableTypes = typeSet.toList(growable: false);

    _updateSuggestions(_nameController.text);
    _nameController.addListener(_onNameChanged);
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _typeController.dispose();
    _salePriceController.dispose();
    _costPriceController.dispose();
    _stockController.dispose();
    _minStockController.dispose();
    _skuController.dispose();
    _barcodeController.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    _updateSuggestions(_nameController.text);
  }

  /// Filtra el historial por coincidencia en nombre o tipo, priorizando coincidencias iniciales.
  void _updateSuggestions(String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    final matches = widget.variantHistory.where((item) {
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query) ||
          item.type.toLowerCase().contains(query);
    }).toList();

    matches.sort((a, b) {
      if (query.isNotEmpty) {
        final aStarts = a.name.toLowerCase().startsWith(query) ? 0 : 1;
        final bStarts = b.name.toLowerCase().startsWith(query) ? 0 : 1;
        if (aStarts != bStarts) return aStarts.compareTo(bStarts);
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    if (!mounted) return;
    setState(() {
      _filteredSuggestions = matches.take(8).toList(growable: false);
    });
  }

  /// Aplica una sugerencia histórica normalizando nombre y tipo para mantener consistencia.
  void _applySuggestion(ProductVariant suggestion) {
    _nameController.text = suggestion.name;
    _nameController.selection = TextSelection.collapsed(
      offset: suggestion.name.length,
    );
    if (suggestion.type.trim().isNotEmpty) {
      _typeController.text = suggestion.type.trim();
    }
    // Solo sugiere precio de venta si el campo actual está vacío o en cero.
    final currentSale = double.tryParse(_salePriceController.text.trim()) ?? 0;
    if (currentSale <= 0 && suggestion.salePrice > 0) {
      _salePriceController.text = suggestion.salePrice.toStringAsFixed(0);
    }
    setState(() {});
  }

  /// Valida que [value] no colisione con otra variante del mismo producto.
  bool _isDuplicateInProduct({
    required String value,
    required String? Function(ProductVariant v) selector,
  }) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return false;

    for (var i = 0; i < widget.existingVariants.length; i++) {
      if (i == widget.editingIndex) continue;
      final other = (selector(widget.existingVariants[i]) ?? '')
          .trim()
          .toLowerCase();
      if (other.isNotEmpty && other == normalized) {
        return true;
      }
    }
    return false;
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;

    final existing = widget.initialVariant;
    final trimmedSku = _skuController.text.trim();
    final trimmedBarcode = _barcodeController.text.trim();
    final parsedCost = double.tryParse(_costPriceController.text.trim());
    final parsedMinStock = int.tryParse(_minStockController.text.trim());

    final result = ProductVariant(
      id: existing?.id ?? DateTime.now().millisecondsSinceEpoch,
      productId: existing?.productId ?? widget.productId,
      color: existing?.color,
      type: _typeController.text.trim(),
      name: _nameController.text.trim(),
      sku: trimmedSku.isEmpty ? null : trimmedSku,
      barcode: trimmedBarcode.isEmpty ? null : trimmedBarcode,
      salePrice: double.tryParse(_salePriceController.text.trim()) ?? 0.0,
      costPrice: parsedCost,
      stock: int.tryParse(_stockController.text.trim()) ?? 0,
      minStock: parsedMinStock,
      isActive: existing?.isActive ?? true,
      isVisibleInShowcase: _isVisible,
      isAvailable: _isAvailable,
      allowBackorder: _allowBackorder,
    );

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(theme, colorScheme),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildNameField(theme, colorScheme),
                      if (_filteredSuggestions.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _buildHistorySuggestions(theme, colorScheme),
                      ],
                      const SizedBox(height: 14),
                      _buildTypeField(theme),
                      const SizedBox(height: 14),
                      _buildPricingRow(),
                      const SizedBox(height: 14),
                      _buildStockRow(),
                      const SizedBox(height: 14),
                      _buildCodesRow(),
                      const SizedBox(height: 10),
                      _buildSwitches(theme, colorScheme),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Icon(Icons.layers_outlined, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _isEditing ? 'Editar Variante / SKU' : 'Nueva Variante / SKU',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildNameField(ThemeData theme, ColorScheme colorScheme) {
    return TextFormField(
      controller: _nameController,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: 'Nombre de la Variante *',
        hintText: 'Ej: 15 kg, 250cc frasco, Talle M',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _nameController.text.isNotEmpty
            ? IconButton(
                tooltip: 'Limpiar',
                icon: const Icon(Icons.clear, size: 18),
                onPressed: () => _nameController.clear(),
              )
            : null,
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        final trimmed = value?.trim() ?? '';
        if (trimmed.isEmpty) {
          return 'Ingresa un nombre para la variante';
        }
        final duplicatedName = _isDuplicateInProduct(
          value: trimmed,
          selector: (v) => '${v.type}::${v.name}',
        );
        // Valida también combinación exacta tipo + nombre contra otra variante del mismo producto.
        final currentKey =
            '${_typeController.text.trim()}::$trimmed'.toLowerCase();
        final hasExactDuplicate = widget.existingVariants
            .asMap()
            .entries
            .any(
              (e) =>
                  e.key != widget.editingIndex &&
                  '${e.value.type.trim()}::${e.value.name.trim()}'
                          .toLowerCase() ==
                      currentKey,
            );
        if (duplicatedName || hasExactDuplicate) {
          return 'Ya existe una variante con este nombre y tipo en el producto';
        }
        return null;
      },
    );
  }

  Widget _buildHistorySuggestions(ThemeData theme, ColorScheme colorScheme) {
    final currentText = _nameController.text.trim().toLowerCase();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history, size: 15, color: colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Historial de variantes del catálogo (toca para reutilizar nombre)',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _filteredSuggestions.map((item) {
              final isSelected = item.name.trim().toLowerCase() == currentText;
              return ActionChip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  isSelected ? Icons.check_circle : Icons.label_outline,
                  size: 16,
                  color: isSelected
                      ? colorScheme.onSecondaryContainer
                      : colorScheme.primary,
                ),
                backgroundColor: isSelected
                    ? colorScheme.secondaryContainer
                    : null,
                label: Text('${item.name} · ${item.type}'),
                onPressed: () => _applySuggestion(item),
              );
            }).toList(growable: false),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeField(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _typeController,
          decoration: const InputDecoration(
            labelText: 'Tipo / Eje de Variación *',
            hintText: 'Ej: Presentación, Peso, Volumen, Talle',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'El tipo es obligatorio' : null,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: _availableTypes.map((typeLabel) {
            final selected =
                _typeController.text.trim().toLowerCase() ==
                typeLabel.toLowerCase();
            return ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(typeLabel, style: theme.textTheme.labelSmall),
              selected: selected,
              onSelected: (_) {
                setState(() => _typeController.text = typeLabel);
              },
            );
          }).toList(growable: false),
        ),
      ],
    );
  }

  Widget _buildPricingRow() {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: _salePriceController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            ],
            decoration: const InputDecoration(
              labelText: 'Precio Venta (PVP) *',
              prefixText: '\$ ',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              final val = double.tryParse(v?.trim() ?? '');
              if (val == null || val < 0) return 'Precio inválido';
              return null;
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            controller: _costPriceController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            ],
            decoration: const InputDecoration(
              labelText: 'Costo Proveedor',
              prefixText: '\$ ',
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStockRow() {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: _stockController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Stock Actual *',
              suffixText: 'un.',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              final val = int.tryParse(v?.trim() ?? '');
              if (val == null || val < 0) return 'Stock inválido';
              return null;
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            controller: _minStockController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Stock Mínimo',
              suffixText: 'un.',
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCodesRow() {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: _skuController,
            decoration: const InputDecoration(
              labelText: 'SKU Interno',
              hintText: 'Opcional',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              final text = v?.trim() ?? '';
              if (text.isNotEmpty &&
                  _isDuplicateInProduct(
                    value: text,
                    selector: (item) => item.sku,
                  )) {
                return 'SKU duplicado en este producto';
              }
              return null;
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            controller: _barcodeController,
            decoration: const InputDecoration(
              labelText: 'Código EAN / Barras',
              hintText: 'Opcional',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              final text = v?.trim() ?? '';
              if (text.isNotEmpty &&
                  _isDuplicateInProduct(
                    value: text,
                    selector: (item) => item.barcode,
                  )) {
                return 'EAN duplicado en este producto';
              }
              return null;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSwitches(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      children: [
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('Visible en vitrina', style: theme.textTheme.bodyMedium),
          value: _isVisible,
          onChanged: (v) => setState(() => _isVisible = v),
        ),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Disponible para la venta',
            style: theme.textTheme.bodyMedium,
          ),
          value: _isAvailable,
          onChanged: (v) => setState(() => _isAvailable = v),
        ),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Permitir encargar sin stock',
            style: theme.textTheme.bodyMedium,
          ),
          value: _allowBackorder,
          onChanged: (v) => setState(() => _allowBackorder = v),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: _confirm,
            icon: const Icon(Icons.check),
            label: Text(_isEditing ? 'Guardar Cambios' : 'Agregar Variante'),
          ),
        ],
      ),
    );
  }
}