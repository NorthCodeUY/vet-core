// apps/web-client/src/pages/productodetalle/sessions/DetalleBottomBarSession.tsx

/**
 * @fileoverview Sub-sección: Barra flotante de conversión con selector de cantidad libre (- / input / +) y WhatsApp.
 * 
 * Permite al cliente especificar la cantidad deseada (sin restricciones de stock) antes de agregar al carrito global
 * o iniciar una conversación comercial directa en WhatsApp.
 * 
 * @module pages/productodetalle/sessions/DetalleBottomBarSession
 */

import React, { useState } from 'react';
// --- Iconografía Lucide ---
import { ShoppingBag, MessageCircle, Minus, Plus } from 'lucide-react';

/**
 * Propiedades del componente `DetalleBottomBarSession`.
 * 
 * @interface DetalleBottomBarSessionProps
 * @property {number} precio - Monto económico unitario del producto o variante activa.
 * @property {(cantidad: number) => void} onAddToCart - Despachador de adición al carrito con la cantidad elegida.
 * @property {() => void} onWhatsApp - Despachador de apertura de WhatsApp con mensaje y enlace directo.
 */
export interface DetalleBottomBarSessionProps {
  precio: number;
  onAddToCart: (cantidad: number) => void;
  onWhatsApp: () => void;
  disabled?: boolean;
  maxStock?: number;
}

/**
 * Barra flotante elevada de conversión (`DetalleBottomBarSession`).
 * 
 * @component
 * @param {DetalleBottomBarSessionProps} props - Propiedades comerciales y de interacción.
 * @returns {JSX.Element}
 */
export const DetalleBottomBarSession: React.FC<DetalleBottomBarSessionProps> = ({
  precio,
  onAddToCart,
  onWhatsApp,
}) => {
  /* ===========================================================================
     ESTADO LOCAL: CANTIDAD SELECCIONADA (SIN BLOQUEO DE STOCK)
     =========================================================================== */
  // <!> Selector de cantidad inicializado en 1, libre de restricciones de inventario
  const [cantidad, setCantidad] = useState<number>(1);

  // Incremento libre hasta un límite de seguridad de 99 unidades
  const handleIncrement = () => {
    if (cantidad >= 99) return;
    setCantidad((prev) => prev + 1);
  };

  // Decremento con piso obligatorio en 1 (nunca 0 ni negativo)
  const handleDecrement = () => {
    if (cantidad <= 1) return;
    setCantidad((prev) => prev - 1);
  };

  // Permite digitar la cantidad directamente con el teclado del teléfono o PC
  const handleInputChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const val = parseInt(e.target.value, 10);
    if (isNaN(val) || val < 1) {
      setCantidad(1);
      return;
    }
    if (val > 99) {
      setCantidad(99);
      return;
    }
    setCantidad(val);
  };

  const subtotal = (precio || 0) * cantidad;

  return (
    <div
      className={`
        /* --- Posición --- */
        flex                         /* Layout flexible */
        items-center                 /* Centrado vertical */
        gap-2                        /* Separación horizontal compacta */
        sm:gap-3                     /* Separación estándar en desktop */

        /* --- Dimensiones --- */
        w-full                       /* Ocupa el ancho del contenedor */
        p-2                          /* Padding interno cómodo */
        rounded-2xl                  /* Curvatura de isla flotante */
        sm:rounded-3xl

        /* --- Colores --- */
        bg-vete-surface              /* Superficie clara del tema */
        border                       /* Trazo perimetral */
        border-vete-border-subtle/50 /* Borde sutil institucional */
        shadow-xl                    /* Elevación destacada */
      `}
    >
      {/* =====================================================================
         1. BOTÓN DE CONSULTA VÍA WHATSAPP (Con enlace canónico)
         ===================================================================== */}
      <button
        type="button"
        onClick={onWhatsApp}
        aria-label="Consultar por WhatsApp con enlace"
        title="Consultar por WhatsApp"
        className={`
          /* --- Posición --- */
          flex                       /* Layout flexible */
          items-center               /* Centrado vertical */
          justify-center             /* Centrado horizontal */
          shrink-0                   /* Evita compresión horizontal */

          /* --- Dimensiones --- */
          w-11                       /* Ancho ergonómico */
          h-11                       /* Alto ergonómico */
          rounded-xl                 /* Curvatura */
          sm:rounded-2xl

          /* --- Colores --- */
          bg-vete-tertiary           /* Color oficial de WhatsApp configurado en el tema */
          text-white                 /* Icono blanco */
          shadow-sm                  /* Sombra suave */

          /* --- Animación --- */
          transition-all             /* Transición fluida */
          hover:opacity-90           /* Atenuación en hover */
          active:scale-95            /* Feedback táctil al presionar */
        `}
      >
        <MessageCircle size={22} />
      </button>

      {/* =====================================================================
         2. SELECTOR DE CANTIDAD (- / Input Numérico / +) (SIEMPRE DISPONIBLE)
         ===================================================================== */}
      {/* <!> Selector numérico 100% activo sin bloqueos de stock */}
      <div
        className={`
          /* --- Posición --- */
          flex                       /* Layout flexible */
          items-center               /* Centrado vertical */
          justify-between            /* Distribución a los extremos */
          shrink-0                   /* Ancho estable */

          /* --- Dimensiones --- */
          h-11                       /* Altura equivalente a los botones */
          px-1                       /* Padding horizontal */
          rounded-xl                 /* Redondeado */
          sm:rounded-2xl

          /* --- Colores --- */
          bg-vete-surface            /* Fondo blanco limpio */
          border                     /* Borde visible */
          border-vete-border-subtle  /* Borde institucional */
          shadow-sm                  /* Sombra suave */
        `}
      >
        {/* Botón Decrementar (-) */}
        <button
          type="button"
          disabled={cantidad <= 1}
          onClick={handleDecrement}
          aria-label="Disminuir cantidad"
          className={`
            /* --- Posición --- */
            flex                     /* Flexible */
            items-center             /* Centrado */
            justify-center           /* Centrado */

            /* --- Dimensiones --- */
            w-7                      /* Ancho táctil */
            h-7                      /* Alto táctil */
            rounded-lg               /* Redondeado */

            /* --- Colores --- */
            text-vete-text-base      /* Color del tema */
            hover:bg-vete-dark/5     /* Resalta en hover */
            ${cantidad <= 1 ? 'opacity-30 cursor-not-allowed' : 'active:scale-90'}

            /* --- Animación --- */
            transition-all           /* Suavizado */
          `}
        >
          <Minus size={14} />
        </button>

        {/* Input Numérico Editable con Teclado */}
        {/* <!> Permite ingresar cantidades directamente con el teclado */}
        <input
          type="number"
          min="1"
          max="99"
          value={cantidad}
          onChange={handleInputChange}
          aria-label="Cantidad a comprar"
          className={`
            /* --- Dimensiones --- */
            w-9                      /* Ancho para 2 cifras */
            h-full                   /* Ocupa el alto del contenedor */

            /* --- Colores --- */
            bg-transparent           /* Sin fondo */
            text-vete-text-base      /* Color de número del tema */

            /* --- Texto --- */
            text-center              /* Centrado horizontal */
            text-sm                  /* Tamaño de texto */
            font-black               /* Grosor 900 */

            /* --- Estilo --- */
            outline-none             /* Sin borde azul de foco */
            [appearance:textfield]   /* Quita flechitas nativas */
            [&::-webkit-outer-spin-button]:appearance-none
            [&::-webkit-inner-spin-button]:appearance-none
          `}
        />

        {/* Botón Incrementar (+) (Sin límite de stock) */}
        <button
          type="button"
          disabled={cantidad >= 99}
          onClick={handleIncrement}
          aria-label="Aumentar cantidad"
          className={`
            /* --- Posición --- */
            flex                     /* Flexible */
            items-center             /* Centrado */
            justify-center           /* Centrado */

            /* --- Dimensiones --- */
            w-7                      /* Ancho táctil */
            h-7                      /* Alto táctil */
            rounded-lg               /* Redondeado */

            /* --- Colores --- */
            text-vete-text-base      /* Color del tema */
            hover:bg-vete-dark/5     /* Resalta en hover */
            ${cantidad >= 99 ? 'opacity-30 cursor-not-allowed' : 'active:scale-90'}

            /* --- Animación --- */
            transition-all           /* Suavizado */
          `}
        >
          <Plus size={14} />
        </button>
      </div>

      {/* =====================================================================
         3. BOTÓN PRINCIPAL DE COMPRA / AGREGAR AL CARRITO
         ===================================================================== */}
      {/* <!> Siempre habilitado para compras inmediatas */}
      <button
        type="button"
        onClick={() => onAddToCart(cantidad)}
        className={`
          /* --- Posición --- */
          flex-1                     /* Toma todo el espacio disponible */
          flex                       /* Layout flexible */
          items-center               /* Centrado vertical */
          justify-center             /* Centrado horizontal */
          gap-2                      /* Separación icono-texto */

          /* --- Dimensiones --- */
          h-11                       /* Altura táctil estándar */
          px-3                       /* Padding horizontal */
          rounded-xl                 /* Curvatura */
          sm:rounded-2xl

          /* --- Colores --- */
          bg-vete-primary            /* Color institucional primario */
          text-white                 /* Texto blanco en alto contraste */
          shadow-md                  /* Elevación de botón principal */
          hover:bg-vete-primary-hover /* Color más oscuro en hover */

          /* --- Texto --- */
          text-xs                    /* Compacto en móviles */
          sm:text-sm                 /* Estándar en desktop */
          font-bold                  /* Grosor 700 */

          /* --- Animación --- */
          transition-all             /* Transición fluida */
          active:scale-[0.98]        /* Feedback táctil al presionar */
        `}
      >
        <ShoppingBag size={17} className="shrink-0" />
        <span className="truncate">
          Agregar · ${subtotal.toLocaleString('es-UY')}
        </span>
      </button>
    </div>
  );
};

export default DetalleBottomBarSession;