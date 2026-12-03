// apps/web-client/src/pages/productodetalle/sessions/DetalleInfoSession.tsx



/**
 * @fileoverview Sub-sección: Bloque unificado de nombre, precio, stock y descripción.
 * @module pages/productodetalle/sessions/DetalleInfoSession
 */

import React from 'react';

/**
 * Propiedades de `DetalleInfoSession`.
 * @interface DetalleInfoSessionProps
 * @property {string} nombre - Nombre comercial del producto.
 * @property {number} precio - Precio monetario de venta.
 * @property {string} [descripcion] - Descripción y detalle extendido del producto.
 * @property {boolean} [enStock=true] - Indicador de disponibilidad física.
 */
//
interface DetalleInfoSessionProps {
  nombre: string;
  precio: number;
  descripcion?: string;
  enStock?: boolean;
}

/**
 * Información comercial y descripción de producto (`DetalleInfoSession`).
 *
 * @component
 * @param {DetalleInfoSessionProps} props - Propiedades de información.
 * @returns {JSX.Element}
 */
export const DetalleInfoSession: React.FC<DetalleInfoSessionProps> = ({
  nombre,
  precio,
  descripcion,
  enStock = true,
}) => {
  return (
    <section className={`
      /* --- Posición --- */
      flex                         /* Layout flexible */
      flex-col                     /* Disposición vertical */
      gap-3                        /* Separación interna */

      /* --- Dimensiones --- */
      w-full                       /* Ocupa el 100% */
    `}>
      {/* Badge de Stock */}
      <div className={`
        /* --- Posición --- */
        flex                       /* Layout flexible */
        items-center               /* Centrado vertical */
        gap-2                      /* Separación */
      `}>
        <span className={`
          /* --- Posición --- */
          inline-flex              /* Bloque en línea */
          items-center             /* Centrado vertical */
          gap-1.5                  /* Separación indicador-texto */

          /* --- Dimensiones --- */
          px-2.5                   /* Padding horizontal */
          py-1                     /* Padding vertical */
          rounded-full             /* Redondeado completo */

          /* --- Colores --- */
          ${enStock
            ? 'bg-vete-secondary/15 text-vete-secondary'
            : 'bg-vete-error/15 text-vete-error'}

          /* --- Texto --- */
          text-xs                  /* Tamaño compacto */
          font-bold                /* Grosor 700 */
        `}>
          <span className={`
            /* --- Dimensiones --- */
            w-2                    /* Punto indicador */
            h-2                    /* Punto indicador */
            rounded-full           /* Circular */

            /* --- Colores --- */
            ${enStock ? 'bg-vete-secondary animate-pulse' : 'bg-vete-error'}
          `} />
          {enStock ? 'En stock disponible' : 'Agotado momentáneamente'}
        </span>
      </div>
      

      {/* Nombre y Precio */}
      <div className={`
        /* --- Posición --- */
        flex                       /* Layout flexible */
        items-start                /* Alineación al tope */
        justify-between            /* Distribución a los extremos */
        gap-4                      /* Espacio entre título y precio */
      `}>
        
        <h1 className={`
          /* --- Colores --- */
          text-vete-primary           /* Color institucional principal <!> aca tengo que arreglarlo  */

          /* --- Texto --- */
          text-2xl                 /* Tamaño destacado en móvil */
          md:text-3xl              /* Tamaño amplio en escritorio */
          font-black               /* Grosor 900 */
          leading-tight            /* Interlineado ajustado */
          uppercase                /* Mayúsculas de catálogo */
        `}>
          {nombre}
        </h1>

        <div className={`
          /* --- Posición --- */
          flex                     /* Layout flexible */
          flex-col                 /* Disposición en columna */
          items-end                /* Alineado a la derecha */
          shrink-0                 /* Evita compresión */
        `}>
          <span className={`
            /* --- Colores --- */
            text-vete-primary      /* Color de marca para el precio */

            /* --- Texto --- */
            text-2xl                 /* Tamaño grande */
            md:text-3xl            /* Escalado en escritorio */
            font-black             /* Grosor 900 */
            tracking-tight         /* Espaciado compacto */
          `}>
            {/* <!> La moneda debe traerlo de el archivo de configuracion  */}
            ${precio.toLocaleString('es-UY')}
          </span>
        </div>
      </div>

      {/* Detalle / Descripción (Inmediatamente debajo del nombre) */}
      {descripcion && (
        <div className={`
          /* --- Dimensiones --- */
          pt-2                     /* Separación superior */
          border-t                 /* Borde tenue divisorio */
          border-vete-subtle       /* Borde semántico suave */
        `}>
          <p className={`
            /* --- Colores --- */
            text-vete-text-base        /* Color atenuado institucional  <!> Corregir */

            /* --- Texto --- */
            text-sm                /* Tamaño de lectura cómodo */
            md:text-base           /* Tamaño mayor en desktop */
            leading-relaxed        /* Altura de línea para legibilidad */
          `}>
            {descripcion}
          </p>
        </div>
      )}
    </section>
  );
};