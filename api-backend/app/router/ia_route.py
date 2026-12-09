# api-backend/app/router/ia_route.py

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.concurrency import run_in_threadpool

from app.models.user_model import UserModel
from app.schemas.ia_schema import ProductSuggestRequest, ProductSuggestResponse
from app.security import require_funcionario
from app.services.ia_service import buscar_imagenes_web, sugerir_producto_gemini

router = APIRouter(prefix="/ia", tags=["Asistente IA"])


@router.get(
    "/buscar-imagenes",
    response_model=list[str],
    status_code=status.HTTP_200_OK,
    summary="Buscar URLs directas de imágenes comerciales",
)
async def buscar_imagenes(
    q: str = Query(..., min_length=2, max_length=150, description="Término o nombre del producto"),
    limit: int = Query(default=15, ge=1, le=30),
    _: UserModel = Depends(require_funcionario),
) -> list[str]:
    return await run_in_threadpool(buscar_imagenes_web, q, limit)


@router.post(
    "/sugerir-producto",
    response_model=ProductSuggestResponse,
    status_code=status.HTTP_200_OK,
    summary="Generar nombres y descripción normalizada mediante IA",
)
async def sugerir_producto(
    payload: ProductSuggestRequest,
    _: UserModel = Depends(require_funcionario),
) -> ProductSuggestResponse:
    if (
        not payload.nombre_parcial.strip()
        and not (payload.descripcion_borrador or "").strip()
        and not (payload.categoria or "").strip()
    ):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Debe ingresar nombre borrador, descripción previa o categoría.",
        )

    return await run_in_threadpool(sugerir_producto_gemini, payload)