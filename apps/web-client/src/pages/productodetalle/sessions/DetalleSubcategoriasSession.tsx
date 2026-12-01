/**
 * @fileoverview Sub-sección: Chips de subcategorías e insignias de producto.
 * @module pages/productodetalle/sessions/DetalleSubcategoriasSession
 */

import React from 'react';
import { Tag } from 'lucide-react';

/**
 * Propiedades de `DetalleSubcategoriasSession`.
 * @interface DetalleSubcategoriasSessionProps
 * @property {Array<{ sub_id: number; sub_nombre: string }>} subcategorias - Lista de subcategorías vinculadas.
 */
interface DetalleSubcategoriasSessionProps {
  subcategorias?: Array<{ sub_id: number; sub_nombre: string }>;
}

/**
 * Insignias y etiquetas de subcategorías (`DetalleSubcategoriasSession`).
 * 
 * @component
 * @param {DetalleSubcategoriasSessionProps} props - Propiedades de categorías.
 * @returns {JSX.Element | null}
 */
export const DetalleSubcategoriasSession: React.FC<DetalleSubcategoriasSessionProps> = ({
  subcategorias = [],
}) => {
  if (!subcategorias || subcategorias.length === 0) {
    return null;
  }

  return (
    <section className={`
      /* --- Posición --- */
      flex                         /* Layout flexible */
      flex-wrap                    /* Permite salto de línea fluido */
      gap-2                        /* Espacio entre badges */

      /* --- Dimensiones --- */
      w-full                       /* Ocupa todo el ancho */
    `}>
      {subcategorias.map((sub) => (
        <span
          key={sub.sub_id}
          className={`
            /* --- Posición --- */
            inline-flex            /* En línea flexible */
            items-center           /* Centrado vertical */
            gap-1.5                /* Separación icono-texto */

            /* --- Dimensiones --- */
            px-3                   /* Padding horizontal */
            py-1.5                 /* Padding vertical */
            rounded-full           /* Redondeado */

            /* --- Colores --- */
            bg-vete-soft           /* Fondo semántico suave */
            text-vete-base         /* Color tipográfico institucional */
            border                 /* Borde sutil */
            border-vete-subtle     /* Línea tenue */

            /* --- Texto --- */
            text-xs                /* Tamaño compacto */
            font-semibold          /* Grosor 600 */
          `}
        >
          <Tag size={12} className="text-vete-primary" />
          <span>{sub.sub_nombre}</span>
        </span>
      ))}
    </section>
  );
};