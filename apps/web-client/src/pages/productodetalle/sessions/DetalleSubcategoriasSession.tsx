// apps/web-client/src/pages/productodetalle/sessions/DetalleSubcategoriasSession.tsx

/**
 * @fileoverview Sub-sección: Chips de subcategorías e insignias de producto con iconografía agnóstica.
 * 
 * Renderiza las etiquetas de subcategoría vinculadas al producto soportando:
 * 1. Imágenes o logos personalizados desde CDN/R2 (`subc_imagen_url`).
 * 2. Iconos vectoriales dinámicos de Lucide (`subc_icono` vía DynamicIcon).
 * 3. Icono fallback de etiqueta (`Tag`) si no se define ninguno.
 * 
 * @module pages/productodetalle/sessions/DetalleSubcategoriasSession
 */

import React from 'react';
// --- Iconografía Lucide y Componentes Dinámicos ---
import { Tag } from 'lucide-react';
// <!> Importamos DynamicIcon para despachar iconos vectoriales agnósticos
import { DynamicIcon } from '../../../components/DynamicIcon';
// <!> Importación del contrato oficial de Subcategorías
import type { SubcategoriaItem } from '../../../types/product_types';

/**
 * Propiedades del componente `DetalleSubcategoriasSession`.
 * 
 * @interface DetalleSubcategoriasSessionProps
 * @property {SubcategoriaItem[]} [subcategorias=[]] - Colección de subcategorías con nombre, icono y/o logo.
 */
export interface DetalleSubcategoriasSessionProps {
  subcategorias?: SubcategoriaItem[];
}

/**
 * Insignias y etiquetas de subcategorías (`DetalleSubcategoriasSession`).
 * 
 * @component
 * @param {DetalleSubcategoriasSessionProps} props - Propiedades de renderizado.
 * @returns {JSX.Element | null} Retorna los chips visuales o `null` si no hay subcategorías.
 */
export const DetalleSubcategoriasSession: React.FC<DetalleSubcategoriasSessionProps> = ({
  subcategorias = [],
}) => {
  // Guardia de renderizado: si la lista está vacía, no ocupa espacio en el layout
  if (!subcategorias || subcategorias.length === 0) {
    return null;
  }

  return (
    <section
      aria-label="Subcategorías del producto"
      className={`
        /* --- Posición --- */
        flex                         /* Layout flexible en fila */
        flex-wrap                    /* Permite salto de línea fluido según el ancho */
        gap-2                        /* Espaciado de 8px entre badges */

        /* --- Dimensiones --- */
        w-full                       /* Ocupa el 100% del contenedor */
      `}
    >
      {subcategorias.map((sub) => {
        // Normalización de identificador para admitir subc_id o sub_id del backend
        const keyId = sub.subc_id || (sub as any).sub_id;
        const nombre = sub.subc_nombre || (sub as any).sub_nombre;

        return (
          <span
            key={keyId}
            className={`
              /* --- Posición --- */
              inline-flex            /* Envoltura en línea flexible */
              items-center           /* Centrado vertical */
              gap-1.5                /* Separación icono-texto */

              /* --- Dimensiones --- */
              px-3                   /* Padding horizontal cómodo */
              py-1.5                 /* Padding vertical */
              rounded-full           /* Píldora totalmente redondeada */

              /* --- Colores --- */
              bg-vete-soft           /* Fondo semántico suave del tema */
              text-vete-text-base    /* Color tipográfico institucional principal */
              border                 /* Borde visible */
              border-vete-border-subtle/50 /* Línea divisoria tenue */
              shadow-sm              /* Sombra sutil para elevación */

              /* --- Texto --- */
              text-xs                /* Tamaño de fuente compacto */
              font-semibold          /* Grosor tipográfico 600 */

              /* --- Animación --- */
              transition-colors      /* Suavizado de color */
              hover:border-vete-primary/40 /* Resalta al pasar el cursor */
            `}
          >
            {/* <!> 1. Si posee imagen/logo SVG personalizado en CDN/R2 */}
            {sub.subc_imagen_url ? (
              <img
                src={sub.subc_imagen_url}
                alt={nombre}
                className={`
                  /* --- Dimensiones --- */
                  w-3.5              /* Ancho del icono (14px) */
                  h-3.5              /* Alto del icono (14px) */

                  /* --- Estilo --- */
                  object-contain     /* Ajuste sin recortar */
                `}
              />
            ) : sub.subc_icono ? (
              /* <!> 2. Si posee icono dinámico vectorial de Lucide registrado */
              <DynamicIcon
                name={sub.subc_icono}
                size={13}
                className="text-vete-primary shrink-0"
              />
            ) : (
              /* <!> 3. Fallback genérico institucional */
              <Tag size={13} className="text-vete-primary shrink-0" />
            )}

            {/* Nombre de la subcategoría */}
            <span>{nombre}</span>
          </span>
        );
      })}
    </section>
  );
};

export default DetalleSubcategoriasSession;