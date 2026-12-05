# api-backend/app/services/ia_service.py

























# api-backend/app/services/ia_service.py


"""
=============================================================================
SERVICIO: ASISTENTE IA DE CATÁLOGO (GEMINI REST API)
=============================================================================
"""

import json
import logging
import urllib.error
import urllib.request

from fastapi import HTTPException, status

from app.config import settings
from app.schemas.ia_schema import ProductSuggestRequest, ProductSuggestResponse

logger = logging.getLogger("uvicorn.error")


def sugerir_producto_gemini(payload: ProductSuggestRequest) -> ProductSuggestResponse:
    """Llama a Gemini generateContent y devuelve 3 nombres + descripción comercial."""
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

    raw_model = (settings.AI_MODEL or "gemini-3.5-flash-lite").strip().strip('"').strip("'")
    model = raw_model.removeprefix("models/")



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
        "1. Usa tanto el nombre borrador como el detalle borrador (talles, telas, materiales, marcas, medidas o indicaciones) para corregir ortografía y mayúsculas.\n"
        "2. Genera exactamente 3 opciones de nombre comercial claro, atractivo y conciso para tienda online, conservando los atributos clave aportados por el usuario.\n"
        "3. Redacta 1 descripción comercial breve (2 a 4 oraciones) que refine y enriquezca el detalle borrador para el comprador, manteniendo fielmente las características técnicas indicadas sin inventar datos falsos.\n"
    )

    body = {
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {
            "temperature": 0.6,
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

    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{model}:generateContent"
    )
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "x-goog-api-key": api_key,
        },
        method="POST",
    )

    try:
        with urllib.request.urlopen(req, timeout=18) as resp:
            raw = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        err_body = exc.read().decode("utf-8", errors="ignore")
        logger.error("Gemini HTTPError %s (model=%s): %s", exc.code, model, err_body)
        if exc.code == 429:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Se alcanzó temporalmente el límite gratuito de la IA. Intenta en unos segundos.",
            ) from exc
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Error al consultar el proveedor de IA (HTTP {exc.code}).",
        ) from exc
    except Exception as exc:
        logger.error("Error de conexión con Gemini: %s", exc)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="No se pudo conectar con el servicio de IA.",
        ) from exc

    try:
        text_json = raw["candidates"][0]["content"]["parts"][0]["text"]
        parsed = json.loads(text_json)
        names = [str(n).strip() for n in parsed.get("nombres_sugeridos", []) if str(n).strip()]
        desc = str(parsed.get("descripcion_sugerida", "")).strip()
        if not names or not desc:
            raise ValueError("Respuesta incompleta")
        return ProductSuggestResponse(
            nombres_sugeridos=names[:3],
            descripcion_sugerida=desc,
        )
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="La IA devolvió un formato inesperado. Intenta nuevamente.",
        ) from exc








# (Agregar esta función al final del archivo)

# <!> aca dego arreglar en cadode que no busque en goge como quiero y comentamelo mejor a este metodo para entenderlo 


def buscar_imagenes_web(query: str, max_results: int = 15) -> list[str]:
    """
    Busca URLs directas de imágenes en la web para autocompletar catálogo.
    Falla de forma controlada devolviendo [] si hay timeout o rate-limit externo.
    """
    termino = query.strip()
    if len(termino) < 2:
        return []

    try:
        from ddgs import DDGS
    except ImportError:
        try:
            from duckduckgo_search import DDGS  # type: ignore[no-redef]
        except ImportError:
            logger.error("Librería 'ddgs' / 'duckduckgo_search' no instalada.")
            return []

    urls: list[str] = []
    vistas: set[str] = set()

    try:
        with DDGS() as ddgs:
            resultados = ddgs.images(
                termino,
                region="wt-wt",
                safesearch="moderate",
                max_results=max_results,
            )
            for item in resultados or []:
                img_url = str(item.get("image") or "").strip()
                if (
                    img_url.startswith(("http://", "https://"))
                    and not img_url.lower().endswith(".svg")
                    and img_url not in vistas
                ):
                    vistas.add(img_url)
                    urls.append(img_url)
    except Exception as exc:
        logger.warning("Fallo búsqueda web de imágenes para '%s': %s", termino, exc)
        return []

    return urls

