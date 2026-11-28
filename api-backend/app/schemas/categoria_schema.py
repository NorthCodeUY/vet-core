# api-backend/app/schemas/categoria_schema.py
"""
=============================================================================
ESQUEMAS PYDANTIC V2: CATEGORÍAS PRINCIPALES DEL CATÁLOGO
=============================================================================
Contratos DTO para la validación y serialización de categorías de primer nivel.

<!> mejora documetacion 
"""

from typing import Optional
from pydantic import BaseModel, ConfigDict, Field

class CategoriaBaseSchema(BaseModel):
    cat_nombre: str = Field(
        ...,
        min_length=2,
        max_length=100,
        description="Nombre de la categoría",
    )
    cat_descripcion: Optional[str] = Field(
        default=None,
        description="Descripción opcional",
    )
    cat_orden: int = Field(
        default=0,
        ge=0,
        description="Orden de visualización en tienda pública",
    )


class CategoriaCreateSchema(CategoriaBaseSchema):
    pass


class CategoriaUpdateSchema(BaseModel):
    cat_nombre: Optional[str] = Field(default=None, min_length=2, max_length=100)
    cat_descripcion: Optional[str] = None
    cat_orden: Optional[int] = Field(default=None, ge=0)


class CategoriaResponseSchema(CategoriaBaseSchema):
    model_config = ConfigDict(from_attributes=True)

    cat_id: int = Field(..., description="ID único de la categoría")
    products_count: int = Field(
        default=0,
        ge=0,
        description="Cantidad de productos vinculados a la categoría",
    )


class CategoriaOrdenItem(BaseModel):
    cat_id: int = Field(..., gt=0, description="ID de la categoría")
    cat_orden: int = Field(..., ge=0, description="Nueva posición de ordenamiento")


class CategoriaReordenarSchema(BaseModel):
    ordenes: list[CategoriaOrdenItem] = Field(
        default_factory=list,
        description="Lista de categorías con su nuevo cat_orden",
    )


class CategoriaAccionResponseSchema(BaseModel):
    message: str
    cat_id: int