# api-backend/app/services/ia_service.py
"""
=============================================================================
SERVICIO: ASISTENTE IA (GEMINI) Y BUSCADOR WEB DE IMÁGENES (DDGS + BING)
=============================================================================
Aísla las integraciones externas del router HTTP (`ia_route.py`):
1. Sugerencias de título y descripción comercial con Google Gemini REST API.
2. Búsqueda de imágenes de producto en DuckDuckGo con fallback a Bing Images.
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


# Modelos activos autorizados para la serie 3.x (sin modelos deprecados)
MODELOS_PRIORITARIOS: list[str] = [
    "gemini-3.5-flash-lite",
    "gemini-3.5-flash",
    "gemini-3.1-flash-lite",
    "gemini-3-flash-preview",
]




# =============================================================================
# 1. ASISTENTE DE REDACCIÓN COMERCIAL (GOOGLE GEMINI)
# =============================================================================

def sugerir_producto_gemini(payload: ProductSuggestRequest) -> ProductSuggestResponse:
    """
    Consulta Gemini generateContent con esquema JSON estricto.
    Aplica fallback automático entre modelos autorizados ante 503 (saturación) o 404.
    """
    if not settings.AI_ASSISTANT_ENABLED:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="El asistente de IA está desactivado para este comercio.",
        )

    api_key = settings.AI_API_KEY.strip().strip('"').strip("'")
    if not api_key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Asistente IA no configurado (falta AI_API_KEY en el servidor).",
        )

    modelo_configurado = (settings.AI_MODEL or "gemini-2.5-flash").strip().strip('"').strip("'").removeprefix("models/")

    # Armar lista ordenada de modelos sin duplicados, priorizando el del .env
    candidatos = list(dict.fromkeys([modelo_configurado] + MODELOS_PRIORITARIOS))

    nombre_borrador = payload.nombre_parcial.strip() or "Sin nombre previo"
    detalle_borrador = (payload.descripcion_borrador or "").strip() or "Sin detalle previo"

    prompt = (
        "Eres un asistente de redacción para catálogos e-commerce en español rioplatense/latinoamericano.\n"
        f"Rubro del comercio: {payload.tipo_negocio or 'tienda online'}.\n"
        f"Texto o nombre borrador ingresado por el usuario: '{nombre_borrador}'.\n"
        f"Detalle o especificaciones borrador ingresadas por el usuario: '{detalle_borrador}'.\n"
        f"Categoría principal: '{payload.categoria or 'Sin especificar'}'.\n"
        f"Subcategorías/etiquetas: {', '.join(payload.subcategorias) if payload.subcategorias else 'Ninguna'}.\n"
        f"Precio público referencial: {payload.precio if payload.precio is not None else 'No especificado'}.\n"
        f"Instrucción adicional del operador: '{payload.instruccion_extra or 'Ninguna'}'.\n\n"
        "Tareas:\n"
        "1. Usa tanto el nombre borrador como el detalle borrador para corregir ortografía y mayúsculas.\n"
        "2. Genera exactamente 3 opciones de nombre comercial claro, atractivo y conciso para tienda online.\n"
        "3. Redacta 1 descripción comercial breve (2 a 4 oraciones) que refine el detalle borrador sin inventar datos falsos.\n"
    )

    body = {
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {
            "temperature": 0.4,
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
    ultimo_error_msg = "Error desconocido al invocar IA"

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
            with urllib.request.urlopen(req, timeout=8) as resp:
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

        except urllib.error.HTTPError as exc:
            err_body = exc.read().decode("utf-8", errors="ignore")
            logger.warning(
                "Gemini HTTP %s en modelo '%s'. Detalle: %s. Intentando siguiente modelo...",
                exc.code,
                modelo,
                err_body,
            )
            ultimo_error_msg = f"HTTP {exc.code} en {modelo}: {err_body}"

            if exc.code == 429:
                # Si es agotamiento de cuota de la cuenta completa, no continuar
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Límite de cuota alcanzado en la API de IA. Intente en unos segundos.",
                ) from exc

            # En caso de 503 (alta demanda) o 404 (no encontrado), el bucle continúa con el siguiente modelo
            continue

        except Exception as exc:
            logger.error("Error no controlado con modelo '%s': %s", modelo, exc)
            ultimo_error_msg = str(exc)
            continue

    raise HTTPException(
        status_code=status.HTTP_502_BAD_GATEWAY,
        detail=f"No se pudo obtener sugerencia tras consultar los modelos disponibles. {ultimo_error_msg}",
    )


# =============================================================================
# 2. BUSCADOR WEB DE IMÁGENES (DUCKDUCKGO + FALLBACK BING IMAGES)
# =============================================================================

def _filtrar_y_deduplicar_urls(
    candidatas: list[str],
    max_results: int,
) -> list[str]:
    """Filtra URLs HTTP válidas (excluyendo .svg y .gif) manteniendo orden y unicidad."""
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
    """Motor de respaldo sobre Bing Images (resistente a IPs de datacenter/VPS)."""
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
    with urllib.request.urlopen(req, timeout=8) as resp:
        raw_html = resp.read().decode("utf-8", errors="ignore")

    decoded_html = html.unescape(raw_html)
    matches = re.findall(r'"murl":"(https?://[^"]+)"', decoded_html)
    return _filtrar_y_deduplicar_urls(matches, max_results=max_results)


def buscar_imagenes_web(query: str, max_results: int = 15) -> list[str]:
    """
    Busca URLs directas de imágenes para catálogo:
    1) Intenta con DuckDuckGo (`ddgs` o `duckduckgo_search`).
    2) Si sufre RateLimit (`202`) o no trae resultados, conmuta a Bing Images.
    3) Falla de forma controlada devolviendo `[]` sin tumbar el endpoint.
    """
    termino = query.strip()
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
        logger.warning(
            "DuckDuckGo sin resultados o RateLimit para '%s' (%s). Conmutando a Bing...",
            termino,
            exc,
        )

    try:
        urls_bing = _buscar_imagenes_bing(termino, max_results=max_results)
        if urls_bing:
            logger.info("Bing Images OK para '%s': %d URLs.", termino, len(urls_bing))
            return urls_bing
    except Exception as exc:
        logger.warning("Fallo respaldo Bing Images para '%s': %s", termino, exc)

    return []