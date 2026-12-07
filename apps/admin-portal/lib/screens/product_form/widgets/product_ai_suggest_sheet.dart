// apps/admin-portal/lib/screens/product_form/widgets/product_ai_suggest_sheet.dart

// Propósito: Modal táctil para previsualizar, ajustar y aplicar en 1 toque
// nombres comerciales corregidos y descripciones sugeridas por IA.

import 'package:flutter/material.dart';
import 'package:admin_portal/repositories/ai_assistant_repository.dart';

/// Hoja modal interactiva que muestra sugerencias generadas por IA para un producto.
///
/// Sigue Zero Hardcoding (`Theme.of(context).colorScheme`) y delega la llamada de
/// red al callback [onRequestSuggestion] provisto por `ProductFormHandler`.
class ProductAiSuggestSheet extends StatefulWidget {
  final String initialDraftName;
  final Future<ProductAiSuggestion> Function(String? extraInstruction)
      onRequestSuggestion;

  const ProductAiSuggestSheet({
    super.key,
    required this.initialDraftName,
    required this.onRequestSuggestion,
  });

  /// Abre el modal y retorna `(name, description)` elegidos o `null` si se cancela.
  static Future<({String? name, String? description})?> show(
    BuildContext context, {
    required String initialDraftName,
    required Future<ProductAiSuggestion> Function(String? extraInstruction)
        onRequestSuggestion,
  }) {
    return showModalBottomSheet<({String? name, String? description})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ProductAiSuggestSheet(
        initialDraftName: initialDraftName,
        onRequestSuggestion: onRequestSuggestion,
      ),
    );
  }

  @override
  State<ProductAiSuggestSheet> createState() => _ProductAiSuggestSheetState();
}

class _ProductAiSuggestSheetState extends State<ProductAiSuggestSheet> {
  final _extraInstructionController = TextEditingController();
  final _descriptionController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  List<String> _names = const [];
  String? _selectedName;

  @override
  void initState() {
    super.initState();
    _fetchSuggestions();
  }

  @override
  void dispose() {
    _extraInstructionController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _fetchSuggestions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await widget.onRequestSuggestion(
        _extraInstructionController.text.trim().isEmpty
            ? null
            : _extraInstructionController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _names = result.suggestedNames;
        _selectedName = _names.isNotEmpty ? _names.first : null;
        _descriptionController.text = result.suggestedDescription;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Asistente IA de Catálogo',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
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
            if (widget.initialDraftName.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Borrador: "${widget.initialDraftName.trim()}"',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Generando sugerencias y corrigiendo texto...'),
                  ],
                ),
              )
            else if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onErrorContainer,
                  ),
                ),
              )
            else ...[
              Text(
                'Elige un nombre corregido:',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _names.map((name) {
                  final isSelected = _selectedName == name;
                  return ChoiceChip(
                    label: Text(name),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedName = name),
                  );
                }).toList(growable: false),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Descripción sugerida (editable)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _extraInstructionController,
                    enabled: !_isLoading,
                    decoration: const InputDecoration(
                      labelText: 'Ajustar pedido (opcional)',
                      hintText: 'Ej: más corto, destacar tela algodón...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Regenerar sugerencias',
                  onPressed: _isLoading ? null : _fetchSuggestions,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading || _selectedName == null
                        ? null
                        : () => Navigator.of(context).pop(
                              (name: _selectedName, description: null),
                            ),
                    child: const Text('Solo Nombre'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isLoading ||
                            (_selectedName == null &&
                                _descriptionController.text.trim().isEmpty)
                        ? null
                        : () => Navigator.of(context).pop((
                              name: _selectedName,
                              description:
                                  _descriptionController.text.trim(),
                            )),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Aplicar Todo'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}