// apps/admin-portal/lib/repositories/ai_assistant_repository.dart
// Propósito: Cliente HTTP tipado para solicitar sugerencias y correcciones de catálogo con IA.

import 'package:dio/dio.dart';
import 'package:admin_portal/network/api_client.dart';
import 'package:admin_portal/network/api_endpoints.dart';

/// Resultado estructurado retornado por el asistente IA para un producto.
class ProductAiSuggestion {
  final List<String> suggestedNames;
  final String suggestedDescription;

  const ProductAiSuggestion({
    required this.suggestedNames,
    required this.suggestedDescription,
  });

  factory ProductAiSuggestion.fromJson(Map<String, dynamic> json) {
    // Extracción defensiva de nombres sugeridos con sanitización
    final rawNames = json['nombres_sugeridos'] as List<dynamic>? ?? const [];
    return ProductAiSuggestion(
      suggestedNames: rawNames
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false),
      suggestedDescription:
          (json['descripcion_sugerida'] as String? ?? '').trim(),
    );
  }
}

/// Repositorio desacoplado que consume `/api/ia/sugerir-producto` en FastAPI.
class AiAssistantRepository {
  final ApiClient _apiClient;

  AiAssistantRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Solicita a FastAPI nombres comerciales corregidos y descripción optimizada para SEO.
  ///
  /// Envía el borrador actual, la descripción previa, categoría y contexto comercial 
  /// para que la IA genere un resultado preciso ajustado al tenant activo.
  Future<ProductAiSuggestion> suggestProduct({
    required String partialName,
    String? draftDescription,
    String? categoryName,
    List<String> subcategories = const [],
    double? salePrice,
    String? businessType,
    String? extraInstruction,
  }) async {
    try {
      final response = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.aiSuggestProduct,
        data: <String, dynamic>{
          'nombre_parcial': partialName.trim(),
          if (draftDescription != null && draftDescription.trim().isNotEmpty)
            'descripcion_borrador': draftDescription.trim(),
          if (categoryName != null && categoryName.trim().isNotEmpty)
            'categoria': categoryName.trim(),
          'subcategorias': subcategories,
          if (salePrice != null && salePrice > 0) 'precio': salePrice,
          if (businessType != null && businessType.trim().isNotEmpty)
            'tipo_negocio': businessType.trim(),
          if (extraInstruction != null && extraInstruction.trim().isNotEmpty)
            'instruccion_extra': extraInstruction.trim(),
        },
        options: Options(
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 22),
        ),
      );

      return ProductAiSuggestion.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final data = e.response?.data;
      if (data is Map<String, dynamic> &&
          data['detail'] is String &&
          (data['detail'] as String).trim().isNotEmpty) {
        throw Exception((data['detail'] as String).trim());
      }
      throw Exception(switch (statusCode) {
        429 => 'Límite gratuito de IA alcanzado temporalmente. Reintenta en unos segundos.',
        503 => 'El asistente de IA está desactivado en este comercio.',
        _ => 'No se pudo obtener sugerencias de IA.',
      });
    }
  }
}