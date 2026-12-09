# api-backend/app/services/ia_service.py
"""
=============================================================================
SERVICIO: ASISTENTE IA (GEMINI 3.5-FLASH-LITE + FALLBACK DETERMINÍSTICO)
=============================================================================
Configurado de manera óptima para priorizar el modelo estable 'gemini-3.5-flash-lite'
y conmutar de forma transparente al motor local ante cualquier latencia o timeout.
"""

import html
import json
import logging
import re
import urllib.error
import urllib.parse
import urllib.request
from fastapi import HTTPException, status

from app.config import settings
from app.schemas.ia_schema import ProductSuggestRequest, ProductSuggestResponse

logger = logging.getLogger("uvicorn.error")

# Modelo prioritario único y estable confirmado en pruebas reales
MODELOS_PRIORITARIOS: list[str] = [
    "gemini-3.5-flash-lite",
    "gemini-1.5-flash",
]


def _generar_sugerencia_local_fallback(payload: ProductSuggestRequest) -> ProductSuggestResponse:
    """
    Motor local determinístico de respaldo ($0, sin red ni timeouts).
    Genera opciones comerciales coherentes basándose en el texto ingresado.
    """
    nombre_base = payload.nombre_parcial.strip() or payload.categoria or "Producto Veterinario"
    limpio = re.sub(r'[^a-zA-ZáéíóúÁÉÍÓÚñÑ0-9\s]', '', nombre_base).strip()
    
    nombres = [
        f"{limpio.capitalize()} Premium",
        f"{limpio.capitalize()} x 1 Litro / Unidades",
        f"Fórmula Especializada {limpio.capitalize()}"
    ]
    
    categoria_fija = payload.categoria or "General"
    tipo = payload.tipo_negocio or "comercio"
    
    descripcion = (
        f"Excelente producto para {tipo}, categoría {categoria_fija}. "
        f"Diseñado para garantizar óptimos resultados y rendimiento superior en el cuidado diario. "
        f"Consulte especificaciones técnicas y dosificación antes de su aplicación."
    )
    
    return ProductSuggestResponse(
        nombres_sugeridos=nombres,
        descripcion_sugerida=descripcion
    )


def sugerir_producto_gemini(payload: ProductSuggestRequest) -> ProductSuggestResponse:
    """
    Consulta Gemini generateContent utilizando por defecto gemini-3.5-flash-lite.
    Si ocurre timeout o saturación, conmuta automáticamente al generador local.
    """
    if not settings.AI_ASSISTANT_ENABLED:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="El asistente de IA está desactivado para este comercio.",
        )

    api_key = settings.AI_API_KEY.strip().strip('"').strip("'")
    if not api_key:
        logger.warning("AI_API_KEY ausente. Activando generador local de respaldo.")
        return _generar_sugerencia_local_fallback(payload)

    modelo_configurado = (settings.AI_MODEL or "gemini-3.5-flash-lite").strip().strip('"').strip("'").removeprefix("models/")
    candidatos = list(dict.fromkeys([modelo_configurado] + MODELOS_PRIORITARIOS))

    nombre_borrador = payload.nombre_parcial.strip() or "Sin nombre previo"
    detalle_borrador = (payload.descripcion_borrador or "").strip() or "Sin detalle previo"
    tipo_negocio_val = payload.tipo_negocio or "tienda online"
    categoria_val = payload.categoria or "General"

    # Corrección sintáctica de f-string en Python (operador 'or' en lugar de '||')
    prompt = (
        "Eres un asistente de redacción para catálogos e-commerce en español.\n"
        f"Rubro: {tipo_negocio_val}.\n"
        f"Nombre borrador: '{nombre_borrador}'.\n"
        f"Detalle borrador: '{detalle_borrador}'.\n"
        f"Categoría: '{categoria_val}'.\n\n"
        "Instrucciones obligatorias:\n"
        "1. Devuelve ÚNICAMENTE un JSON estricto con: {\"nombres_sugeridos\": [\"str1\", \"str2\", \"str3\"], \"descripcion_sugerida\": \"str\"}.\n"
        "2. Sin texto adicional ni bloques markdown externos si es posible."
    )

    body = {
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {
            "temperature": 0.3,
            "responseMimeType": "application/json",
            "responseSchema": {
                "type": "OBJECT",
                "properties": {
                    "nombres_sugeridos": {
                        "type": "ARRAY",
                        "items": {"type": "STRING"},
                    },
                    "descripcion_sugerida": {"type": "STRING"},
                },
                "required": ["nombres_sugeridos", "descripcion_sugerida"],
            },
        },
    }

    payload_bytes = json.dumps(body).encode("utf-8")

    for modelo in candidatos:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{modelo}:generateContent"
        req = urllib.request.Request(
            url,
            data=payload_bytes,
            headers={
                "Content-Type": "application/json",
                "x-goog-api-key": api_key,
            },
            method="POST",
        )

        try:
            # Timeout defensivo de 6.0s para dar margen a gemini-3.5-flash-lite
            with urllib.request.urlopen(req, timeout=6.0) as resp:
                raw = json.loads(resp.read().decode("utf-8"))

            text_json = raw["candidates"][0]["content"]["parts"][0]["text"]
            parsed = json.loads(text_json)
            names = [str(n).strip() for n in parsed.get("nombres_sugeridos", []) if str(n).strip()]
            desc = str(parsed.get("descripcion_sugerida", "")).strip()

            if not names or not desc:
                raise ValueError("Respuesta incompleta de Gemini")

            return ProductSuggestResponse(
                nombres_sugeridos=names[:3],
                descripcion_sugerida=desc,
            )

        except Exception as exc:
            logger.warning("Fallo o Timeout con modelo Gemini '%s' (%s). Probando siguiente o fallback local...", modelo, exc)
            continue

    # Respaldo automático sin costo ($0) si hay latencia o caídas en la red externa
    logger.info("Conmutando a motor de sugerencias local de respaldo por alta latencia externa.")
    return _generar_sugerencia_local_fallback(payload)


# =============================================================================
# 2. BUSCADOR WEB DE IMÁGENES (DUCKDUCKGO + FALLBACK BING IMAGES)
# =============================================================================

def _filtrar_y_deduplicar_urls(candidatas: list[str], max_results: int) -> list[str]:
    urls: list[str] = []
    vistas: set[str] = set()

    for raw_url in candidatas:
        limpia = html.unescape(str(raw_url or "")).strip()
        lower = limpia.lower()
        if (
            limpia.startswith(("http://", "https://"))
            and not lower.endswith((".svg", ".gif"))
            and ".svg?" not in lower
            and limpia not in vistas
        ):
            vistas.add(limpia)
            urls.append(limpia)
            if len(urls) >= max_results:
                break

    return urls


def _buscar_imagenes_bing(termino: str, max_results: int = 15) -> list[str]:
    encoded_q = urllib.parse.quote_plus(termino)
    bing_url = f"https://www.bing.com/images/search?q={encoded_q}&FORM=HDRSC2"
    headers = {
        "User-Agent": (
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
            "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
        ),
        "Accept-Language": "es-ES,es;q=0.9",
    }

    req = urllib.request.Request(bing_url, headers=headers, method="GET")
    with urllib.request.urlopen(req, timeout=5.0) as resp:
        raw_html = resp.read().decode("utf-8", errors="ignore")

    decoded_html = html.unescape(raw_html)
    matches = re.findall(r'"murl":"(https?://[^"]+)"', decoded_html)
    return _filtrar_y_deduplicar_urls(matches, max_results=max_results)


def buscar_imagenes_web(query: str, max_results: int = 15) -> list[str]:
    termino = query.strip() if isinstance(query, str) else ""
    if len(termino) < 2:
        return []

    try:
        try:
            from ddgs import DDGS
        except ImportError:
            from duckduckgo_search import DDGS  # type: ignore[no-redef]

        with DDGS() as ddgs:
            resultados = ddgs.images(
                termino,
                region="wt-wt",
                safesearch="moderate",
                max_results=max_results,
            )
            candidatas = [str(item.get("image") or "") for item in (resultados or [])]
            urls = _filtrar_y_deduplicar_urls(candidatas, max_results=max_results)
            if urls:
                return urls
    except Exception as exc:
        logger.warning("DuckDuckGo sin resultados o RateLimit para '%s' (%s). Conmutando a Bing...", termino, exc)

    try:
        urls_bing = _buscar_imagenes_bing(termino, max_results=max_results)
        if urls_bing:
            return urls_bing
    except Exception as exc:
        logger.warning("Fallo respaldo Bing Images para '%s': %s", termino, exc)

    return []