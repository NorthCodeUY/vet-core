# api-backend/app/services/ia_service.py
# (Agregar esta función al final del archivo)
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