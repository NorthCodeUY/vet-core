/**
 * @fileoverview Sub-sección: Selector interactivo de talles, colores o presentaciones.
 * @module pages/productodetalle/sessions/DetalleVariantesSession
 */

import React from 'react';

export interface VarianteItem {
  var_id: number;
  var_nombre: string;
  var_stock?: number;
  var_precio_venta?: number;
  var_disponible?: boolean;
}

/**
 * Propiedades de `DetalleVariantesSession`.
 * @interface DetalleVariantesSessionProps
 * @property {VarianteItem[]} variantes - Lista de variantes del producto.
 * @property {VarianteItem | null} selectedVariante - Variante actualmente activa.
 * @property {(v: VarianteItem) => void} onSelectVariante - Handler disparado al elegir variante.
 */
interface DetalleVariantesSessionProps {
  variantes?: VarianteItem[];
  selectedVariante: VarianteItem | null;
  onSelectVariante: (v: VarianteItem) => void;
}

/**
 * Selector de variantes de producto con control de stock (`DetalleVariantesSession`).
 * 
 * @component
 * @param {DetalleVariantesSessionProps} props - Propiedades del selector.
 * @returns {JSX.Element | null}
 */
export const DetalleVariantesSession: React.FC<DetalleVariantesSessionProps> = ({
  variantes = [],
  selectedVariante,
  onSelectVariante,
}) => {
  if (!variantes || variantes.length === 0) {
    return null;
  }

  return (
    <section className={`
      /* --- Posición --- */
      flex                         /* Layout flexible */
      flex-col                     /* Disposición vertical */
      gap-2.5                      /* Separación etiqueta-opciones */

      /* --- Dimensiones --- */
      w-full                       /* Ancho completo */
    `}>
      {/* Título de sección con variante activa */}
      <div className={`
        /* --- Posición --- */
        flex                       /* Layout flexible */
        items-center               /* Centrado vertical */
        justify-between            /* Distribución a los extremos */
      `}>
        <span className={`
          /* --- Colores --- */
          text-vete-base           /* Color base */

          /* --- Texto --- */
          text-sm                  /* Tamaño estándar */
          font-bold                /* Grosor 700 */
        `}>
          Seleccionar Opción:
        </span>

        {selectedVariante && (
          <span className={`
            /* --- Colores --- */
            text-vete-primary      /* Color de marca */

            /* --- Texto --- */
            text-xs                /* Tamaño compacto */
            font-bold              /* Grosor 700 */
          `}>
            {selectedVariante.var_nombre}
            {selectedVariante.var_stock !== undefined
              ? ` (${selectedVariante.var_stock} disponibles)`
              : ''}
          </span>
        )}
      </div>

      {/* Grilla responsiva de opciones */}
      <div className={`
        /* --- Posición --- */
        grid                       /* Grilla de botones */
        grid-cols-4                /* 4 columnas en móvil */
        sm:grid-cols-6             /* 6 columnas en pantallas mayores */
        gap-2                      /* Espacio entre botones */

        /* --- Dimensiones --- */
        w-full                       /* Ancho total */
      `}>
        {variantes.map((v) => {
          const isSelected = selectedVariante?.var_id === v.var_id;
          const isAgotado = v.var_disponible === false || (v.var_stock !== undefined && v.var_stock <= 0);

          return (
            <button
              key={v.var_id}
              type="button"
              disabled={isAgotado}
              onClick={() => onSelectVariante(v)}
              className={`
                /* --- Posición --- */
                flex               /* Layout flexible */
                flex-col           /* Columna para nombre y stock */
                items-center       /* Centrado horizontal */
                justify-center     /* Centrado vertical */

                /* --- Dimensiones --- */
                py-2.5             /* Padding vertical */
                px-2               /* Padding horizontal */
                rounded-xl         /* Redondeado armónico */

                /* --- Colores --- */
                ${isSelected
                  ? 'bg-vete-primary text-white shadow-md'
                  : 'bg-vete-surface text-vete-base border border-vete-subtle shadow-sm hover:border-vete-primary/50'}
                ${isAgotado ? 'opacity-40 cursor-not-allowed bg-vete-soft line-through' : ''}

                /* --- Texto --- */
                text-xs            /* Tamaño compacto */
                font-bold          /* Grosor 700 */

                /* --- Animación --- */
                transition-all     /* Transición suave */
                active:scale-95    /* Feedback táctil */
              `}
            >
              <span>{v.var_nombre}</span>
              {isAgotado && (
                <span className={`
                  /* --- Texto --- */
                  text-[9px]       /* Micro-texto */
                  font-normal      /* Peso estándar */
                `}>
                  Agotado
                </span>
              )}
            </button>
          );
        })}
      </div>
    </section>
  );
};