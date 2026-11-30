// apps/admin-portal/lib/screens/product_form/widgets/categories_manager_dialog.dart
// Propósito: Diálogo de gestión integral (listar desde BD, crear, editar, reordenar
// y eliminar) de categorías principales sin salir del formulario de producto.

import 'package:flutter/material.dart';
import 'package:admin_portal/models/product/product.dart';

/// Modal presentacional que coordina el ciclo de vida CRUD y ordenamiento sobre [Category].
///
/// Sigue el patrón `Screen + Handler` sin acoplarse a `Dio` ni repositorios:
/// - Al abrirse, invoca [onRefreshCategories] (si se provee) para hidratar el
///   catálogo real desde PostgreSQL (`GET /api/categorias`).
/// - Delega creación, edición, reordenamiento y borrado mediante callbacks.
/// - Bloquea preventivamente el borrado cuando `productsCount > 0` y muestra
///   cualquier rechazo `HTTP 409` del backend sin cerrar ni romper el modal.
class CategoriesManagerDialog extends StatefulWidget {
  /// Lista inicial de respaldo mientras se consulta la base de datos.
  final List<Category> initialCategories;

  /// Callback opcional para consultar el catálogo vivo desde FastAPI al abrir.
  final Future<List<Category>> Function()? onRefreshCategories;

  /// Callback para persistir una nueva categoría (`POST /api/categorias`).
  final Future<Category> Function(String name, int order) onCreateCategory;

  /// Callback para modificar nombre y orden (`PUT /api/categorias/{id}`).
  final Future<Category> Function(int id, String name, int order)
      onUpdateCategory;

  /// Callback para persistir el nuevo orden tras arrastrar ítems.
  final Future<List<Category>> Function(List<Category> ordered)
      onReorderCategories;

  /// Callback para eliminar una categoría sin productos asociados (`DELETE`).
  final Future<void> Function(int id) onDeleteCategory;

  /// Crea el modal gestor de categorías.
  const CategoriesManagerDialog({
    super.key,
    required this.initialCategories,
    this.onRefreshCategories,
    required this.onCreateCategory,
    required this.onUpdateCategory,
    required this.onReorderCategories,
    required this.onDeleteCategory,
  });

  /// Despliega el gestor y retorna las categorías actualizadas junto al último ID creado.
  static Future<({List<Category> categories, int? createdId})?> show(
    BuildContext context, {
    required List<Category> initialCategories,
    Future<List<Category>> Function()? onRefreshCategories,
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
        onRefreshCategories: onRefreshCategories,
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
    _categories = _sortCategories(widget.initialCategories);
    // Consulta en vivo GET /api/categorias al abrir para garantizar sincronización con BD.
    if (widget.onRefreshCategories != null) {
      _refreshFromBackend();
    }
  }

  @override
  void dispose() {
    _newNameController.dispose();
    super.dispose();
  }

  /// Ordena categorías por `order` ascendente y luego alfabéticamente por `name`.
  List<Category> _sortCategories(List<Category> items) {
    final copy = List<Category>.from(items);
    copy.sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0
          ? byOrder
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return copy;
  }

  /// Ejecuta operaciones de red mostrando bloqueo de carga y capturando errores legibles.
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

  /// Consulta `GET /api/categorias` y reemplaza la lista local con la de PostgreSQL.
  Future<void> _refreshFromBackend() async {
    final fetcher = widget.onRefreshCategories;
    if (fetcher == null) return;
    await _runGuarded(() async {
      final remote = await fetcher();
      if (!mounted) return;
      setState(() => _categories = _sortCategories(remote));
    });
  }

  /// Valida el nombre ingresado y crea una categoría al final del orden actual.
  Future<void> _createCategory() async {
    final name = _newNameController.text.trim();
    if (name.length < 2) {
      setState(() => _errorMessage = 'El nombre debe tener al menos 2 letras.');
      return;
    }

    await _runGuarded(() async {
      final nextOrder = _categories.isEmpty
          ? 1
          : _categories.map((c) => c.order).reduce((a, b) => a > b ? a : b) +
              1;
      final created = await widget.onCreateCategory(name, nextOrder);
      if (!mounted) return;

      _newNameController.clear();
      setState(() {
        _categories = _sortCategories([..._categories, created]);
        _lastCreatedId = created.id;
      });
    });
  }

  /// Abre un subdiálogo para editar nombre y posición de orden de [category].
  Future<void> _editCategory(Category category) async {
    final edited = await _EditCategoryPrompt.show(context, category: category);
    if (edited == null || !mounted) return;

    if (edited.name.length < 2) {
      setState(() => _errorMessage = 'El nombre debe tener al menos 2 letras.');
      return;
    }

    await _runGuarded(() async {
      final updated = await widget.onUpdateCategory(
        category.id,
        edited.name,
        edited.order,
      );
      if (!mounted) return;
      setState(() {
        _categories = _sortCategories(
          _categories.map((c) => c.id == updated.id ? updated : c).toList(),
        );
      });
    });
  }

  /// Reordena la lista usando `onReorderItem` (donde `newIndex` ya viene ajustado).
  Future<void> _applyReorder(int oldIndex, int newIndex) async {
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
        setState(() => _categories = _sortCategories(persisted));
      } catch (e) {
        if (!mounted) return;
        // Revierte visualmente si falla la persistencia en backend.
        setState(() => _categories = previous);
        rethrow;
      }
    });
  }

  /// Solicita confirmación y elimina [category] si no posee productos vinculados.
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

  void _closeDialog() {
    Navigator.of(context).pop(
      (categories: _categories, createdId: _lastCreatedId),
    );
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
            _buildHeader(theme, colorScheme),
            if (_isBusy)
              const LinearProgressIndicator(minHeight: 2)
            else
              const Divider(height: 1),
            _buildQuickCreateBar(),
            if (_errorMessage != null) _buildErrorBanner(theme, colorScheme),
            Flexible(child: _buildCategoryList(theme, colorScheme)),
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
          if (widget.onRefreshCategories != null)
            IconButton(
              tooltip: 'Recargar desde base de datos',
              onPressed: _isBusy ? null : _refreshFromBackend,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: 'Cerrar',
            onPressed: _isBusy ? null : _closeDialog,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickCreateBar() {
    return Padding(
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
    );
  }

  Widget _buildErrorBanner(ThemeData theme, ColorScheme colorScheme) {
    return Padding(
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
    );
  }

  Widget _buildCategoryList(ThemeData theme, ColorScheme colorScheme) {
    if (_categories.isEmpty && _isBusy) {
      return const SizedBox(
        height: 160,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_categories.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'No hay categorías registradas en la base de datos. Crea la primera arriba.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      buildDefaultDragHandles: false,
      itemCount: _categories.length,
      // onReorderItem reemplaza al obsoleto onReorder y entrega `newIndex` ya ajustado.
      onReorderItem: _applyReorder,
      itemBuilder: (context, index) => _CategoryManagerTile(
        key: ValueKey('cat_mgr_${_categories[index].id}'),
        index: index,
        category: _categories[index],
        isBusy: _isBusy,
        onEdit: () => _editCategory(_categories[index]),
        onDelete: () => _deleteCategory(_categories[index]),
      ),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FilledButton(
            onPressed: _isBusy ? null : _closeDialog,
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }
}

/// Ítem individual dentro de la lista reordenable de categorías.
class _CategoryManagerTile extends StatelessWidget {
  final int index;
  final Category category;
  final bool isBusy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CategoryManagerTile({
    super.key,
    required this.index,
    required this.category,
    required this.isBusy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final count = category.productsCount;
    final isLocked = count != null && count > 0;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: ListTile(
        dense: true,
        leading: ReorderableDragStartListener(
          index: index,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
        title: Text(
          category.name,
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
              onPressed: isBusy ? null : onEdit,
            ),
            IconButton(
              tooltip: isLocked
                  ? 'En uso por $count producto(s)'
                  : 'Eliminar categoría',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.delete_outline,
                size: 18,
                color: isLocked ? colorScheme.outline : colorScheme.error,
              ),
              onPressed: (isBusy || isLocked) ? null : onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

/// Subdiálogo encapsulado para editar nombre y posición de orden de una [Category].
class _EditCategoryPrompt extends StatefulWidget {
  final Category category;

  const _EditCategoryPrompt({required this.category});

  static Future<({String name, int order})?> show(
    BuildContext context, {
    required Category category,
  }) {
    return showDialog<({String name, int order})>(
      context: context,
      builder: (_) => _EditCategoryPrompt(category: category),
    );
  }

  @override
  State<_EditCategoryPrompt> createState() => _EditCategoryPromptState();
}

class _EditCategoryPromptState extends State<_EditCategoryPrompt> {
  late final TextEditingController _nameController;
  late final TextEditingController _orderController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category.name);
    _orderController =
        TextEditingController(text: widget.category.order.toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _orderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar Categoría'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Nombre *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _orderController,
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop((
              name: _nameController.text.trim(),
              order: int.tryParse(_orderController.text.trim()) ??
                  widget.category.order,
            ));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}