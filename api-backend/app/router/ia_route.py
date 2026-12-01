# api-backend/app/router/ia_route.py
"""
=============================================================================
CONTROLADOR HTTP: ASISTENTE IA PARA CATÁLOGO (PROTOTIPO $0 / GEMINI FREE TIER)
=============================================================================
Protegido por RBAC administrativo (require_funcionario).
"""

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.concurrency import run_in_threadpool

from app.models.user_model import UserModel
from app.schemas.ia_schema import ProductSuggestRequest, ProductSuggestResponse
from app.security import require_funcionario
from app.services.ia_service import sugerir_producto_gemini

router = APIRouter(prefix="/ia", tags=["Asistente IA"])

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
