/**
 * @fileoverview Sub-sección: Barra flotante inferior con acciones de compra y WhatsApp.
 * @module pages/productodetalle/sessions/DetalleBottomBarSession
 */

import React from 'react';
import { ShoppingBag, MessageCircle } from 'lucide-react';

/**
 * Propiedades de `DetalleBottomBarSession`.
 * @interface DetalleBottomBarSessionProps
 * @property {number} precio - Precio monetario a mostrar en el CTA.
 * @property {() => void} onAddToCart - Handler disparado para agregar al carrito.
 * @property {() => void} onWhatsApp - Handler directo para consultar vía WhatsApp.
 * @property {boolean} [disabled=false] - Deshabilita la compra si el producto no tiene stock.
 */
interface DetalleBottomBarSessionProps {
  precio: number;
  onAddToCart: () => void;
  onWhatsApp: () => void;
  disabled?: boolean;
}

/**
 * Barra inferior fija de conversión (`DetalleBottomBarSession`).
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
    <footer className={`
      /* --- Posición --- */
      fixed                        /* Fija al pie de pantalla */
      bottom-0                     /* Anclada abajo */
      left-0                       /* Anclada a la izquierda */
      right-0                      /* Ocupa el 100% de ancho */
      z-40                         /* Por encima del scroll */
      flex                         /* Layout flexible */
      items-center                 /* Centrado vertical */
      gap-3                        /* Separación entre WhatsApp y Comprar */

      /* --- Dimensiones --- */
      w-full                       /* Ancho completo */
      h-20                         /* Altura táctil de 5rem */
      px-4                         /* Padding horizontal */
      pb-safe                      /* Soporte seguro para notch en iOS */

      /* --- Colores --- */
      bg-vete-surface/90           /* Fondo semántico con desenfoque */
      backdrop-blur-xl             /* Blur suave */
      border-t                     /* Borde superior divisorio */
      border-vete-subtle           /* Borde sutil */
      shadow-[0_-4px_16px_rgba(0,0,0,0.06)] /* Sombra superior */
    `}>
      {/* Botón WhatsApp */}
      <button
        type="button"
        onClick={onWhatsApp}
        aria-label="Consultar por WhatsApp"
        className={`
          /* --- Posición --- */
          flex                     /* Layout flexible */
          items-center             /* Centrado vertical */
          justify-center           /* Centrado horizontal */
          shrink-0                 /* No comprimir */

          /* --- Dimensiones --- */
          w-12                     /* Ancho fijo */
          h-12                     /* Alto fijo */
          rounded-2xl              /* Borde suave */

          /* --- Colores --- */
          bg-vete-tertiary         /* Color exclusivo de WhatsApp configurado */
          text-white               /* Icono blanco */
          shadow-sm                /* Sombra suave */

          /* --- Animación --- */
          transition-all           /* Transición */
          hover:opacity-90         /* Hover */
          active:scale-95          /* Feedback táctil */
        `}
      >
        <MessageCircle size={22} />
      </button>

      {/* Botón Comprar / Agregar al Carrito */}
      <button
        type="button"
        disabled={disabled}
        onClick={onAddToCart}
        className={`
          /* --- Posición --- */
          flex-1                   /* Ocupa todo el espacio restante */
          flex                     /* Layout flexible */
          items-center             /* Centrado vertical */
          justify-center           /* Centrado horizontal */
          gap-2                    /* Separación icono-texto */

          /* --- Dimensiones --- */
          h-12                     /* Altura táctil ergonómica */
          px-4                     /* Padding lateral */
          rounded-2xl              /* Bordes redondeados */

          /* --- Colores --- */
          bg-vete-primary          /* Color institucional primario */
          text-white               /* Texto blanco en contraste */
          shadow-md                /* Sombra para elevación */
          ${disabled ? 'opacity-50 cursor-not-allowed bg-vete-soft text-vete-muted' : 'hover:bg-vete-primary-hover'}

          /* --- Texto --- */
          text-sm                  /* Tamaño de lectura */
          md:text-base             /* Escalado en pantallas grandes */
          font-bold                /* Grosor 700 */

          /* --- Animación --- */
          transition-all           /* Transición en todas las propiedades */
          active:scale-[0.98]      /* Feedback táctil al presionar */
        `}
      >
        <ShoppingBag size={18} />
        <span>
          {disabled ? 'Sin Stock Disponible' : `Agregar al Carrito · $${precio.toLocaleString('es-UY')}`}
        </span>
      </button>
    </footer>
  );
};