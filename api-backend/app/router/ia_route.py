# api-backend/app/router/ia_route.py
"""
=============================================================================
CONTROLADOR HTTP: ASISTENTE IA PARA CATÁLOGO (PROTOTIPO $0 / GEMINI FREE TIER)
=============================================================================
Protegido por RBAC administrativo (require_funcionario).
"""

from fastapi import APIRouter, Depends, HTTPException, status, Query
from fastapi.concurrency import run_in_threadpool

from app.models.user_model import UserModel
from app.schemas.ia_schema import ProductSuggestRequest, ProductSuggestResponse
from app.security import require_funcionario
from app.services.ia_service import sugerir_producto_gemini, buscar_imagenes_web




router = APIRouter(prefix="/ia", tags=["Asistente IA"])

















# api-backend/app/router/ia_route.py

# <!> aca no enteindo bien om trabajo con el buscado de googke aver que onda que s eso loqu euqiro 
@router.get(
    "/buscar-imagenes",
    response_model=list[str],
    status_code=status.HTTP_200_OK,
    summary="Buscar URLs de imágenes de producto en la web",
)
async def buscar_imagenes(
    q: str = Query(..., min_length=2, max_length=150, description="Nombre o término del producto"),
    limit: int = Query(default=15, ge=1, le=30),
    _: UserModel = Depends(require_funcionario),
):
    return await run_in_threadpool(buscar_imagenes_web, q, limit)


@router.post(
    "/sugerir-producto",
    response_model=ProductSuggestResponse,
    status_code=status.HTTP_200_OK,
    summary="Sugerir y corregir nombre y descripción de producto con IA",
)
async def sugerir_producto(
    payload: ProductSuggestRequest,
    _: UserModel = Depends(require_funcionario),
):
    if (
        not payload.nombre_parcial.strip()
        and not (payload.descripcion_borrador or "").strip()
        and not (payload.categoria or "").strip()
    ):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Ingresa al menos un nombre borrador, detalle borrador o categoría para sugerir.",
        )

    return await run_in_threadpool(sugerir_producto_gemini, payload)
