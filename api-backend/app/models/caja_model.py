# api-backend/app/models/caja_model.py
"""
Modelo ORM de Caja Logística (`caja`).

Representa una unidad física de almacenamiento/inventario (caja o lote) ubicada
en un depósito o domicilio, identificada por un código único (`caja_codigo`)
impreso como QR para trazabilidad operativa.
"""

from datetime import datetime
from typing import List, Optional, TYPE_CHECKING

from sqlalchemy import DateTime, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base

if TYPE_CHECKING:
    from app.models.caja_item_model import CajaItemModel


class CajaModel(Base):
    """Entidad logística de caja física y su responsable asignado."""

    __tablename__ = "caja"

    caja_id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)

    # Código único legible impreso en el QR físico (ej: "CJ-07FA9B")
    caja_codigo: Mapped[str] = mapped_column(
        String(50), unique=True, index=True, nullable=False
    )

    # Etiqueta operativa del lote o categoría contenida (ej: "Lote Ropa Verano")
    caja_nombre: Mapped[str] = mapped_column(String(100), nullable=False)

    # Ubicación física del depósito o domicilio
    direccion: Mapped[str] = mapped_column(String(255), nullable=False)

    # Referencia interna y/o URL completa de Google Maps (Text evita truncamiento >100 chars)
    deposito_referencia: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    # Datos de contacto del responsable a cargo de la caja
    contacto_nombre: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    contacto_telefono: Mapped[Optional[str]] = mapped_column(String(30), nullable=True)

    # Ciclo de vida operativo: "DISPONIBLE" | "EN_TRANSITO" | "LLENA"
    estado: Mapped[str] = mapped_column(
        String(30), default="DISPONIBLE", nullable=False
    )

    # Timestamp naive UTC consistente con el resto de columnas TIMESTAMP en PostgreSQL
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)

    # Ítems/productos contenidos en la caja (eliminación en cascada si se borra la caja)
    rel_items: Mapped[List["CajaItemModel"]] = relationship(
        "CajaItemModel",
        back_populates="rel_caja",
        cascade="all, delete-orphan",
        lazy="selectin",
    )