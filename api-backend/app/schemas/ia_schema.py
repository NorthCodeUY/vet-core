# api-backend/app/schemas/ia_schema.py
"""
=============================================================================
ESQUEMAS PYDANTIC V2: ASISTENTE IA PARA CATÁLOGO
=============================================================================
"""

from typing import Optional

from pydantic import BaseModel, Field


class ProductSuggestRequest(BaseModel):
    nombre_parcial: str = Field(default="", max_length=200)
    descripcion_borrador: Optional[str] = Field(
        default=None,
        max_length=500,
        description="Detalles o especificaciones borrador ingresadas por el usuario",
    )
    categoria: Optional[str] = Field(default=None, max_length=100)
    subcategorias: list[str] = Field(default_factory=list)
    precio: Optional[float] = Field(default=None, ge=0)
    tipo_negocio: Optional[str] = Field(default="comercio", max_length=60)
    instruccion_extra: Optional[str] = Field(default=None, max_length=250)


class ProductSuggestResponse(BaseModel):
    nombres_sugeridos: list[str]
    descripcion_sugerida: str