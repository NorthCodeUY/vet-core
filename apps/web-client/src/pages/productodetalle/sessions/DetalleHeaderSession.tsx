// apps/web-client/src/pages/productodetalle/sessions/DetalleHeaderSession.tsx

/* =============================================================================
   INYECCIÓN QUIRÚRGICA: apps/web-client/src/pages/productodetalle/sessions/DetalleHeaderSession.tsx
   ============================================================================= */

import React from 'react';
import { ArrowLeft, Share2, Trash2, ShoppingCart } from 'lucide-react'; //  Se importa ShoppingCart para el icono central

/**
 * Propiedades de `DetalleHeaderSession`.
 * 
 * @interface DetalleHeaderSessionProps
 * @property {string} title - Título del producto o categoría a mostrar truncado.
 * @property {() => void} onBack - Handler disparado al presionar volver atrás.
 * @property {() => void} onShare - Handler para compartir vía Web Share API o portapapeles.
 * @property {number} [cantidadEnCarrito] - Unidades actuales del producto en el pedido.
 * @property {() => void} [onDecrease] - Handler para restar una unidad (-1).
 * @property {() => void} [onClearAll] - Handler para eliminar completamente el producto del carrito (lleva a 0).
 */
interface DetalleHeaderSessionProps {
  title: string;
  onBack: () => void;
  onShare: () => void;
  cantidadEnCarrito?: number;
  onDecrease?: () => void;
  onClearAll?: () => void; // Prop diferenciada para vaciar por completo el producto
  onOpenCart?: () => void; // <!> Prop para abrir el carrito
}

/**
 * Barra superior modular para la vista de detalle de producto con widget de carrito integrado (`DetalleHeaderSession`).
 * 
 * @component
 * @param {DetalleHeaderSessionProps} props - Propiedades de navegación y control de stock en carrito.
 * @returns {JSX.Element}
 */
export const DetalleHeaderSession: React.FC<DetalleHeaderSessionProps> = ({
  title,
  onBack,
  onShare,
  cantidadEnCarrito = 0,
  onDecrease,
  onClearAll,
  onOpenCart,
}) => {
  return (
    <header className={`
      /* --- Posición --- */
      sticky                       /* Fijado en el tope superior del modal */
      top-0                        /* Anclado arriba dentro del contenedor */
      z-30                         /* Por encima del contenido interior del modal */
      flex                         /* Layout flexible */
      items-center                 /* Centrado vertical */
      justify-between              /* Distribución a los extremos */

      /* --- Dimensiones --- */
      w-full                       /* 100% del ancho del contenedor modal */
      h-16                         /* Altura fija de 4rem */
      px-4                         /* Espaciado horizontal */

      /* --- Colores --- */
      bg-vete-surface              /* Fondo sólido del tema */
      border-b                     /* Borde divisorio inferior */
      border-vete-border-subtle/40 /* Borde sutil institucional */
      shadow-sm                    /* Sombra suave */
    `}>
      {/* Botón Volver */}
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










































      {/*  WIDGET CENTRAL: Píldora con Icono de Carrito, Contador, Menos y Papelera a Cero */}
      {cantidadEnCarrito > 0 ? (
        <div 
          onClick={onOpenCart} // <!> Dispara la transición directa
          title="Finalizar compra"
          aria-label="Finalizar compra"
          
          className={`
          /* --- Posición --- */
          flex                         /* Flex central */
          items-center                 /* Centrado vertical */

          /* --- Dimensiones --- */=
          px-3                         /* Padding horizontal */
          py-1.5                       /* Padding vertical */
          gap-2                        /* Separación */
          rounded-full                 /* Píldora moderna */

          /* --- Colores --- */
          bg-vete-primary/10           /* Tinte translúcido de marca */
          border                       /* Borde perimetral */
          border-vete-primary/30       /* Borde acentuado */

          /* --- Animación --- */
          animate-in                   /* Entrada suave */
          zoom-in-95                   /* Zoom sutil */
        `}>
          {/* Icono de Carrito institucional en lugar del número plano */}
          <div className={`
            /* --- Posición --- */
            flex                       /* Flex para icono */
            items-center               /* Centrado */
            justify-center             /* Horizontal */

            /* --- Dimensiones --- */
            w-6                        /* Ancho del círculo */
            h-6                        /* Alto del círculo */
            rounded-full               /* Circular */

            /* --- Colores --- */
            bg-vete-primary            /* Fondo marca */
            text-white                 /* Icono blanco */
            `}
          >
            <ShoppingCart size={13} />
          </div>

          <div className={`
            /* --- Posición --- */
            flex                       /* Flex indicador de cantidad */
            items-center               /* Centrado */
            gap-1                      /* Espacio */
          `}>
            <span className={`
              /* --- Colores --- */
              text-vete-primary          /* Texto primario */

              /* --- Texto --- */
              text-xs                    /* Tamaño legible */
              font-black                 /* Peso destacado */
            `}>
              {cantidadEnCarrito}
            </span>
            <span className={`
              /* --- Colores --- */
              text-vete-muted            /* Texto secundario atenuado */

              /* --- Texto --- */
              text-[10px]                /* Micro */
              font-bold                  /* Negrita */
              uppercase                  /* Mayúsculas */
            `}>
              en carrito
            </span>
          </div>

          {/* Controles de Acción Diferenciados: (-) Resta uno | (🗑️) Borra todo (Lleva a 0) */}
          <div className={`
            /* --- Posición --- */
            flex                       /* Fila de controles */
            items-center               /* Centrado */
            gap-1.5                    /* Separación */
            ml-1                       /* Margen izquierdo */
            pl-2                       /* Padding izquierdo */
            border-l                   /* Línea divisoria */
            border-vete-primary/30     /* Color divisor */
          `}>
            {/* <!> este no hace nada  Botón 1: Restar de a una unidad */}
            <button
              type="button"
              onClick={onDecrease}
              title="Restar una unidad"
              aria-label="Restar una unidad"
              className={`
                /* --- Posición --- */
                flex
                items-center
                justify-center
                cursor-pointer

                /* --- Dimensiones --- */
                w-6
                h-6
                rounded-full

                /* --- Colores --- */
                bg-vete-surface
                border
                border-vete-subtle
                text-vete-base
                hover:border-vete-primary
                hover:text-vete-primary

                /* --- Texto --- */
                text-xs
                font-bold

                /* --- Animación --- */
                transition-all
                active:scale-95
              `}
            >
              -
            </button>

            {/* <!> Este no funciona no eleminta todo solo baja de a 1 Botón 2: Eliminar todo el producto del carrito (Llevar a 0) */}
            <button
              type="button"
              onClick={onClearAll}
              title="Eliminar producto completo del carrito"
              aria-label="Eliminar producto completo del carrito"
              className={`
                /* --- Posición --- */
                flex
                items-center
                justify-center
                cursor-pointer

                /* --- Dimensiones --- */
                w-6
                h-6
                rounded-full

                /* --- Colores --- */
                bg-vete-error/10
                text-vete-error
                hover:bg-vete-error
                hover:text-white

                /* --- Animación --- */
                transition-all
                active:scale-95
              `}
            >
              <Trash2 size={12} />
            </button>
          </div>
        </div>
      ) : (
        <div className="w-1" />
      )}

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