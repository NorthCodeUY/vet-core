// apps/admin-portal/lib/screens/product_form/widgets/categories_manager_dialog.dart
// Propósito: Diálogo de gestión integral (crear, editar, reordenar y eliminar)
// de categorías principales sin salir del formulario de producto.

import 'package:flutter/material.dart';
import 'package:admin_portal/models/product/product.dart';

/// Modal presentacional que coordina operaciones CRUD y de ordenamiento sobre [Category].
///
/// Delega todas las llamadas HTTP al `ProductFormHandler` mediante callbacks
/// y bloquea la eliminación cuando el backend reporta productos vinculados (`409`
/// o `productsCount > 0`).
class CategoriesManagerDialog extends StatefulWidget {
  /// Lista inicial de categorías ordenada por posición.
  final List<Category> initialCategories;

  /// Callback para crear una categoría retornando la entidad persistida.
  final Future<Category> Function(String name, int order) onCreateCategory;

  /// Callback para modificar nombre y orden de una categoría existente.
  final Future<Category> Function(int id, String name, int order)
      onUpdateCategory;

  /// Callback para persistir el nuevo orden completo tras arrastrar o mover ítems.
  final Future<List<Category>> Function(List<Category> ordered)
      onReorderCategories;

  /// Callback para eliminar una categoría sin productos asociados.
  final Future<void> Function(int id) onDeleteCategory;

  const CategoriesManagerDialog({
    super.key,
    required this.initialCategories,
    required this.onCreateCategory,
    required this.onUpdateCategory,
    required this.onReorderCategories,
    required this.onDeleteCategory,
  });

  /// Abre el gestor y retorna la lista final actualizada (y opcionalmente el ID creado/activo).
  static Future<({List<Category> categories, int? createdId})?> show(
    BuildContext context, {
    required List<Category> initialCategories,
    required Future<Category> Function(String name, int order) onCreateCategory,
    required Future<Category> Function(int id, String name, int order)
        onUpdateCategory,
    required Future<List<Category>> Function(List<Category> ordered)
        onReorderCategories,
    required Future<void> Function(int id) onDeleteCategory,
  }) {
    return showDialog<({List<Category> categories, int? createdId})>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CategoriesManagerDialog(
        initialCategories: initialCategories,
        onCreateCategory: onCreateCategory,
        onUpdateCategory: onUpdateCategory,
        onReorderCategories: onReorderCategories,
        onDeleteCategory: onDeleteCategory,
      ),
    );
  }

  @override
  State<CategoriesManagerDialog> createState() =>
      _CategoriesManagerDialogState();
}

class _CategoriesManagerDialogState extends State<CategoriesManagerDialog> {
  final _newNameController = TextEditingController();
  late List<Category> _categories;
  int? _lastCreatedId;
  bool _isBusy = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _categories = List<Category>.from(widget.initialCategories)
      ..sort((a, b) {
        final byOrder = a.order.compareTo(b.order);
        return byOrder != 0
            ? byOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  @override
  void dispose() {
    _newNameController.dispose();
    super.dispose();
  }

  /// Ejecuta una operación asíncrona mostrando bloqueo de progreso y capturando errores legibles.
  Future<void> _runGuarded(Future<void> Function() action) async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _createCategory() async {
    final name = _newNameController.text.trim();
    if (name.length < 2) {
      setState(() => _errorMessage = 'El nombre debe tener al menos 2 letras.');
      return;
    }

    await _runGuarded(() async {
      final nextOrder = _categories.isEmpty
          ? 1
          : _categories
                  .map((c) => c.order)
                  .reduce((a, b) => a > b ? a : b) +
              1;
      final created = await widget.onCreateCategory(name, nextOrder);
      if (!mounted) return;
      _newNameController.clear();
      setState(() {
        _categories = [..._categories, created];
        _lastCreatedId = created.id;
      });
    });
  }

  Future<void> _editCategory(Category category) async {
    final nameCtrl = TextEditingController(text: category.name);
    final orderCtrl = TextEditingController(text: category.order.toString());

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgContext) {
        return AlertDialog(
          title: const Text('Editar Categoría'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: orderCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Orden en Storefront',
                  helperText: 'Menor número aparece primero en la tienda',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgContext).pop(true),
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );

    final nextName = nameCtrl.text.trim();
    final nextOrder = int.tryParse(orderCtrl.text.trim()) ?? category.order;
    nameCtrl.dispose();
    orderCtrl.dispose();

    if (confirmed != true || !mounted) return;
    if (nextName.length < 2) {
      setState(() => _errorMessage = 'El nombre debe tener al menos 2 letras.');
      return;
    }

    await _runGuarded(() async {
      final updated =
          await widget.onUpdateCategory(category.id, nextName, nextOrder);
      if (!mounted) return;
      setState(() {
        _categories = _categories
            .map((c) => c.id == updated.id ? updated : c)
            .toList()
          ..sort((a, b) {
            final byOrder = a.order.compareTo(b.order);
            return byOrder != 0
                ? byOrder
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
      });
    });
  }

  Future<void> _applyReorder(int oldIndex, int newIndex) async {
    if (oldIndex < newIndex) newIndex -= 1;
    if (oldIndex == newIndex) return;

    final previous = List<Category>.from(_categories);
    final reordered = List<Category>.from(_categories);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    setState(() {
      _categories = reordered
          .asMap()
          .entries
          .map((e) => e.value.copyWith(order: e.key + 1))
          .toList();
    });

    await _runGuarded(() async {
      try {
        final persisted = await widget.onReorderCategories(_categories);
        if (!mounted) return;
        setState(() => _categories = persisted);
      } catch (e) {
        if (!mounted) return;
        // Revierte visualmente si falló la persistencia en backend.
        setState(() => _categories = previous);
        rethrow;
      }
    });
  }

  Future<void> _deleteCategory(Category category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgContext) => AlertDialog(
        title: const Text('Eliminar Categoría'),
        content: Text(
          '¿Seguro que deseas eliminar "${category.name}"? Solo se permite si no tiene productos asignados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dlgContext).colorScheme.error,
              foregroundColor: Theme.of(dlgContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dlgContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _runGuarded(() async {
      await widget.onDeleteCategory(category.id);
      if (!mounted) return;
      setState(() {
        _categories = _categories.where((c) => c.id != category.id).toList();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Icon(Icons.category_outlined, color: colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Categorías y Orden en Tienda',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Arrastra para reordenar cómo se muestran al cliente',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: _isBusy
                        ? null
                        : () => Navigator.of(context).pop(
                              (categories: _categories, createdId: _lastCreatedId),
                            ),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            if (_isBusy)
              const LinearProgressIndicator(minHeight: 2)
            else
              const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newNameController,
                      enabled: !_isBusy,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _createCategory(),
                      decoration: const InputDecoration(
                        labelText: 'Nueva categoría',
                        hintText: 'Ej: Accesorios, Ofertas...',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _isBusy ? null : _createCategory,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar'),
                  ),
                ],
              ),
            ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Flexible(
              child: _categories.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No hay categorías registradas.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                      buildDefaultDragHandles: false,
                      itemCount: _categories.length,
                      onReorder: _applyReorder,
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final count = cat.productsCount;
                        final isLocked = count != null && count > 0;

                        return Card(
                          key: ValueKey('cat_mgr_${cat.id}'),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          elevation: 0,
                          color: colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: colorScheme.outlineVariant
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: ReorderableDragStartListener(
                              index: index,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.drag_indicator,
                                      size: 16,
                                      color: colorScheme.onSecondaryContainer,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '#${index + 1}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: colorScheme.onSecondaryContainer,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            title: Text(
                              cat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: count != null
                                ? Text(
                                    count == 0
                                        ? 'Sin productos asignados'
                                        : '$count producto(s) asignado(s)',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  )
                                : null,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Editar nombre u orden',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed:
                                      _isBusy ? null : () => _editCategory(cat),
                                ),
                                IconButton(
                                  tooltip: isLocked
                                      ? 'En uso por $count producto(s)'
                                      : 'Eliminar categoría',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: isLocked
                                        ? colorScheme.outline
                                        : colorScheme.error,
                                  ),
                                  onPressed: (_isBusy || isLocked)
                                      ? null
                                      : () => _deleteCategory(cat),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FilledButton(
                    onPressed: _isBusy
                        ? null
                        : () => Navigator.of(context).pop(
                              (categories: _categories, createdId: _lastCreatedId),
                            ),
                    child: const Text('Listo'),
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