# api-backend/app/models/categoria_model.py
"""
=============================================================================
MODELO ORM: CATEGORÍA PRINCIPAL DEL CATÁLOGO (SQLALCHEMY 2.0)
=============================================================================
"""

from sqlalchemy import Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class CategoriaModel(Base):
    """Entidad declarativa de la tabla 'categoria'."""

    __tablename__ = "categoria"

    cat_id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    cat_nombre: Mapped[str] = mapped_column(String(100), unique=True, nullable=False)
    cat_descripcion: Mapped[str | None] = mapped_column(Text, nullable=True)
    cat_orden: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=0,
        server_default="0",
    )