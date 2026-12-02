// apps/web-client/src/pages/productodetalle/sessions/DetalleBottomBarSession.tsx


// <!> esto me gustaria que fuese flotente qno pegado abajo si no un pouiqro arriba que siemrpe apresca a la vista de el clitge para comprar o volver para atras 
// tengo que mejorarlo 
/**
 * @fileoverview Sub-sección: Barra de conversión con acciones de compra y WhatsApp.
 * @module pages/productodetalle/sessions/DetalleBottomBarSession
 */

import React from 'react';
import { ShoppingBag, MessageCircle } from 'lucide-react';

/**
 * Propiedades del componente `DetalleBottomBarSession`.
 * 
 * @interface DetalleBottomBarSessionProps
 * @property {number} precio - Monto económico a exhibir en el botón principal.
 * @property {() => void} onAddToCart - Despachador de adición al carrito de compras.
 * @property {() => void} onWhatsApp - Despachador de apertura de WhatsApp con mensaje contextual.
 * @property {boolean} [disabled=false] - Deshabilita la compra si el producto no tiene stock disponible.
 */
interface DetalleBottomBarSessionProps {
  precio: number;
  onAddToCart: () => void;
  onWhatsApp: () => void;
  disabled?: boolean;
}

/**
 * Barra de conversión comercial (`DetalleBottomBarSession`).
 * 
 * @component
 * @param {DetalleBottomBarSessionProps} props - Propiedades comerciales.
 * @returns {JSX.Element}
 */
export const DetalleBottomBarSession: React.FC<DetalleBottomBarSessionProps> = ({
  precio,
  onAddToCart,
  onWhatsApp,
  disabled = false,
}) => {
  return (
    <div className={`
      /* --- Posición --- */
      flex                         /* Layout flexible */
      items-center                 /* Centrado vertical */
      gap-3                        /* Separación horizontal entre botones */

      /* --- Dimensiones --- */
      w-full                       /* Ocupa el 100% disponible */
    `}>
      {/* Botón de Consulta vía WhatsApp */}
      <button
        type="button"
        onClick={onWhatsApp}
        aria-label="Consultar por WhatsApp"
        className={`
          /* --- Posición --- */
          flex                     /* Layout flexible */
          items-center             /* Centrado vertical */
          justify-center           /* Centrado horizontal */
          shrink-0                 /* Evita compresión horizontal */

          /* --- Dimensiones --- */
          w-12                     /* Ancho fijo de 3rem */
          h-12                     /* Alto fijo de 3rem */
          rounded-2xl              /* Bordes redondeados modernos */

          /* --- Colores --- */
          bg-vete-tertiary         /* Color oficial de WhatsApp configurado en el tema */
          text-white               /* Icono en blanco */
          shadow-sm                /* Sombra suave */

          /* --- Animación --- */
          transition-all           /* Transición fluida */
          hover:opacity-90         /* Atenuación sutil al posar el cursor */
          active:scale-95          /* Feedback táctil al presionar */
        `}
      >
        <MessageCircle size={22} />
      </button>

      {/* Botón Principal: Agregar al Carrito */}
      <button
        type="button"
        disabled={disabled}
        onClick={onAddToCart}
        className={`
          /* --- Posición --- */
          flex-1                   /* Ocupa todo el espacio horizontal restante */
          flex                     /* Layout flexible */
          items-center             /* Centrado vertical */
          justify-center           /* Centrado horizontal */
          gap-2                    /* Espacio entre icono y etiqueta */

          /* --- Dimensiones --- */
          h-12                     /* Altura táctil ergonómica (3rem) */
          px-4                     /* Padding horizontal */
          rounded-2xl              /* Bordes redondeados */

          /* --- Colores --- */
          bg-vete-primary          /* Color institucional primario */
          text-white               /* Texto blanco en alto contraste */
          shadow-md                /* Elevación de botón principal */
          ${disabled 
            ? 'opacity-50 cursor-not-allowed bg-vete-soft text-vete-text-muted' 
            : 'hover:bg-vete-primary-hover active:scale-[0.98]'
          }

          /* --- Texto --- */
          text-sm                  /* Tamaño de lectura estándar */
          font-bold                /* Grosor 700 */

          /* --- Animación --- */
          transition-all           /* Transición en todas las propiedades */
        `}
      >
        <ShoppingBag size={18} />
        <span>
          {disabled 
            ? 'Sin Stock Disponible' 
            : `Agregar al Carrito · $${precio.toLocaleString('es-UY')}`
          }
        </span>
      </button>
    </div>
  );
};