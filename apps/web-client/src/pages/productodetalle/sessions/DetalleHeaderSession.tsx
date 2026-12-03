// apps/web-client/src/pages/productodetalle/sessions/DetalleHeaderSession.tsx



/**
 * @fileoverview Sub-sección: Barra superior de navegación para detalle de producto.
 * @module pages/productodetalle/sessions/DetalleHeaderSession
 */

import React from 'react';
import { ArrowLeft, Share2 } from 'lucide-react';

/**
 * Propiedades de `DetalleHeaderSession`.
 * @interface DetalleHeaderSessionProps
 * @property {string} title - Título del producto o categoría a mostrar truncado.
 * @property {() => void} onBack - Handler disparado al presionar volver atrás.
 * @property {() => void} onShare - Handler para compartir vía Web Share API o portapapeles.
 */
interface DetalleHeaderSessionProps {
  title: string;
  onBack: () => void;
  onShare: () => void;
}

/**
 * Barra superior fija para la vista de detalle de producto (`DetalleHeaderSession`).
 * 
 * @component
 * @param {DetalleHeaderSessionProps} props - Propiedades de navegación.
 * @returns {JSX.Element}
 */
export const DetalleHeaderSession: React.FC<DetalleHeaderSessionProps> = ({
  title,
  onBack,
  onShare,
}) => {
  return (
    <header className={`
      /* --- Posición --- */
      fixed                        /* Fijo en la parte superior */
      top-0                        /* Anclado arriba */
      left-0                       /* Anclado a la izquierda */
      right-0                      /* Ocupa todo el ancho */
      z-40                         /* Por encima del contenido */
      flex                         /* Layout flexible */
      items-center                 /* Centrado vertical */
      justify-between              /* Distribución a los extremos */

      /* --- Dimensiones --- */
      w-full                       /* 100% del ancho del viewport */
      h-16                         /* Altura fija de 4rem */
      px-4                         /* Espaciado horizontal */

      /* --- Colores --- */
      bg-vete-surface/90           /* Fondo semántico con transparencia */
      backdrop-blur-md             /* Efecto de desenfoque de fondo */
      border-b                     /* Borde divisorio inferior */
      border-vete-subtle           /* Borde sutil institucional */
      shadow-sm                    /* Sombra suave */
    `}>
      {/* Botón Volver + Título */}
      <div className={`
        /* --- Posición --- */
        flex                       /* Layout flexible */
        items-center               /* Centrado vertical */
        gap-3                      /* Separación entre botón y título */

        /* --- Dimensiones --- */
        min-w-0                    /* Permite truncar el texto hijo */
        flex-1                     /* Toma todo el espacio disponible */
      `}>
        <button
          type="button"
          onClick={onBack}
          aria-label="Volver al catálogo"
          className={`
            /* --- Posición --- */
            flex                   /* Layout flexible */
            items-center           /* Centrado vertical */
            justify-center         /* Centrado horizontal */
            shrink-0               /* Evita compresión */

            /* --- Dimensiones --- */
            w-10                   /* Ancho del botón táctil */
            h-10                   /* Alto del botón táctil */
            rounded-full           /* Forma circular */

            /* --- Colores --- */
            bg-vete-soft           /* Fondo suave institucional */
            text-vete-primary      /* Color de marca en icono */

            /* --- Animación --- */
            transition-transform   /* Suavizado de transformación */
            active:scale-95        /* Feedback al presionar */
          `}
        >
          <ArrowLeft size={20} />
        </button>

        <span className={`
          /* --- Dimensiones --- */
          truncate                 /* Puntos suspensivos en textos largos */

          /* --- Colores --- */
          text-vete-base           /* Color tipográfico principal */

          /* --- Texto --- */
          text-base                /* Tamaño de texto legible */
          font-bold                /* Grosor 700 */
        `}>
          {title}
        </span>
      </div>

      {/* Botón Compartir */}
      <button
        type="button"
        onClick={onShare}
        aria-label="Compartir este producto"
        className={`
          /* --- Posición --- */
          flex                     /* Layout flexible */
          items-center             /* Centrado vertical */
          justify-center           /* Centrado horizontal */
          shrink-0                 /* Evita compresión */

          /* --- Dimensiones --- */
          w-10                     /* Ancho táctil */
          h-10                     /* Alto táctil */
          rounded-full             /* Forma circular */

          /* --- Colores --- */
          bg-vete-soft             /* Fondo institucional suave */
          text-vete-base           /* Color base */

          /* --- Animación --- */
          transition-transform     /* Transición suave */
          active:scale-95          /* Feedback táctil */
        `}
      >
        <Share2 size={18} />
      </button>
    </header>
  );
};