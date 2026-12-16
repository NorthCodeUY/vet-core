/* =============================================================================
   CÓDIGO CORREGIDO Y COMPLETO: apps/web-client/src/components/CategoryGroupCard.tsx
   ============================================================================= */

import { ChevronDown, ShoppingCart } from 'lucide-react';
import { ProductCard } from './ProductCard/ProductCard';
import { usePedidoStore } from '../context/pedido_context';
import { useCategoryProducts } from '../hooks/useProducts';

/**
 * Interfaz que define las props del componente CategoryGroupCard.
 * 
 * @interface CategoryGroupProps
 * @property {string} title - Nombre de la categoría.
 * @property {number} catId - ID de la categoría para solicitar productos.
 * @property {any[]} initialData - Datos iniciales provistos desde el backend.
 * @property {(producto: any) => void} [onOpenDetail] - Propagador opcional hacia el modal de detalle.
 */
interface CategoryGroupProps {
  title: string;
  catId: number;
  initialData: any[];
  onOpenDetail?: (producto: any) => void;
}

/**
 * Componente agrupador de productos por categoría (`CategoryGroupCard`).
 * Renderiza el título, badge de selección, disparador de acordeón circular y la grilla de productos.
 *
 * @component
 * @param {CategoryGroupProps} props - Propiedades de título, identificador y datos.
 * @returns {JSX.Element} Sección modular de catálogo.
 */
export const CategoryGroupCard = ({ title, catId, initialData, onOpenDetail }: CategoryGroupProps) => {
  // Lógica para posicionar la vista directamente sobre un producto seleccionado vía Deep Linking
  const hash = window.location.hash; // Ej: "#prod-03"

  if (hash && hash.startsWith('#prod-')) {
    const targetId = hash.replace('#', ''); 
    setTimeout(() => {
      const el = document.getElementById(targetId);
      if (el) {
        el.scrollIntoView({ behavior: 'smooth', block: 'center' });
      }
    }, 1500);
  }

  /* --- Fachada de Lógica (Hook) --- */
  const {
    products,
    isExpanded,
    toggleExpand
  } = useCategoryProducts(catId, initialData, title);

  /* --- Fachada de Pedidos (Para el contador del título) --- */
  const { pedido } = usePedidoStore();

  const cantidadComprada = (pedido || [])
    .filter(item => item?.producto?.cat_id === catId)
    .reduce((acc, item) => acc + (item?.cantidad || 0), 0);

  return (
    <div className={`
      /* --- Dimensiones --- */
      w-full                       /* Ocupa el ancho total del contenedor */
    `}>
      {/* Contenedor del título y botón de acción */}
      <div className={`
        /* --- Posición --- */
        flex                         /* Activa el contenedor flexible */
        justify-between              /* Separa el título del botón */
        items-end                    /* Alinea los elementos al fondo */
        gap-3                        /* Espacio entre título y botón */
        
        /* --- Dimensiones --- */
        mb-8                         /* Margen inferior de 2rem */
        pb-4                         /* Padding inferior de 1rem */
        w-full                       /* Ocupa el ancho total del contenedor */
        
        /* --- Colores --- */
        border-b                     /* Agrega borde en la parte inferior */
        border-vete-primary/30       /* Color verde marca con transparencia */
      `}>
        {/* Bloque Izquierdo: Título + Badge */}
        <div className={`
          /* --- Posición --- */
          flex                         /* Alineación horizontal */
          items-center                 /* Centrado vertical */
          gap-3                        /* Espacio entre letras y badge */
          
          /* --- Dimensiones --- */
          min-w-0                      /* CRÍTICO: Permite que el hijo trunque */
          flex-1                       /* Toma el espacio disponible */
        `}>
          {/* Título de la categoría */}
          <h3 className={`
            /* --- Texto --- */
            text-2xl                     /* Tamaño reducido en móvil */
            md:text-4xl                  /* Tamaño escalado para desktop */
            font-black                   /* Peso de fuente máximo (900) */
            leading-none                 /* Altura de línea mínima */
            uppercase                    /* Transforma texto a mayúsculas */
            italic                       /* Estilo de letra cursiva */
            
            /* --- Estilo --- */
            truncate                     /* Agrega puntos suspensivos si el texto es largo */

            /* --- Colores --- */
            text-vete-primary            /* Color verde principal de la marca */
          `}>
            {title}
          </h3>

          {/* Badge de Carrito */}
          {cantidadComprada > 0 && (
            <div className={`
              /* --- Posición --- */
              flex                         /* Contenedor flexible */
              items-center                 /* Centrado vertical */
              gap-2                        /* Espacio entre icono y texto */
              flex-shrink-0                /* Evita que el badge se achique */

              /* --- Dimensiones --- */
              px-3                         /* Padding horizontal */
              py-1.5                       /* Padding vertical */
              
              /* --- Colores --- */
              bg-vete-primary              /* Fondo verde */
              text-white                   /* Texto blanco */
              rounded-full                 /* Forma redondeada */
              shadow-md                    /* Sombra pronunciada */
            `}>
              <ShoppingCart size={18} />
              <span className={`
                /* --- Texto --- */
                font-bold                    /* Peso de fuente negrita */
                text-sm                      /* Tamaño de fuente pequeño */
              `}>
                {cantidadComprada}
              </span>
            </div>
          )}
        </div>












{/* ===================================================================
           <!> BOTÓN DE ACORDEÓN REDISEÑADO CON AFFORDANCE EXPLÍCITA (MÓVIL & DESKTOP)
           =================================================================== */}
        <button
          type="button"
          onClick={toggleExpand}
          aria-expanded={isExpanded}
          aria-label={`Alternar visualización de categoría ${title}`}
          className={`
            /* --- Posición --- */
            flex                         /* Layout flexible en fila */
            items-center                 /* Centrado vertical */
            gap-2                        /* Espacio entre texto y círculo de flecha */
            shrink-0                     /* Evita que se encoja */

            /* --- Dimensiones --- */
            py-1.5                       /* Padding vertical compacto */
            px-3                         /* Padding horizontal ergonómico */
            rounded-full                 /* Forma de píldora moderna */

            /* --- Colores --- */
            bg-vete-surface              /* Superficie contrastante */
            border                       /* Borde perimetral */
            border-vete-primary/35       /* Borde suave institucional */
            shadow-sm                    /* Sombra sutil */

            /* --- Animación --- */
            transition-all               /* Transición fluida */
            duration-300                 /* 300ms */
            hover:bg-vete-soft           /* Tinte suave en hover */
            hover:border-vete-primary/60 /* Resalta borde */
            active:scale-95              /* Feedback táctil */
          `}
        >
          {/* Texto explícito de affordance (Muestra la cantidad oculta o estado) */}
          <span className={`
            /* --- Colores --- */
            text-vete-primary            /* Color primario de marca */
            
            /* --- Texto --- */
            text-[11px]                  /* Tamaño ultra legible en móvil */
            font-black                   /* Negrita extrema */
            uppercase                    /* Mayúsculas sostenidas */
            tracking-wider               /* Espaciado */
          `}>
            {isExpanded ? 'Ver menos' : 'Ver más'}
          </span>

          {/* Círculo contenedor del ícono con rotación fluida */}
          <div className={`
            /* --- Posición --- */
            flex
            items-center
            justify-center

            /* --- Dimensiones --- */
            w-6
            h-6
            rounded-full

            /* --- Colores --- */
            bg-vete-primary
            text-white
          `}>
            <ChevronDown
              size={14}
              className={`
                /* --- Animación --- */
                transition-transform
                duration-300
                ${isExpanded ? 'rotate-180' : 'rotate-0'}
              `}
            />
          </div>
        </button>
















      </div>

      {/* Grid de productos adaptado con columnas responsivas */}
      <div className={`
        /* --- Posición --- */
        grid                         /* Activa el sistema de grilla */
        grid-cols-2                  /* 2 columnas por defecto en móvil */
        sm:grid-cols-2               /* 2 columnas en móvil amplio */
        md:grid-cols-3               /* 3 columnas en tablet (768px+) */
        lg:grid-cols-4               /* 4 columnas en laptop */
        xl:grid-cols-5               /* 5 columnas en desktop grande */
        justify-items-center         /* Centrado simétrico de las tarjetas */

        /* --- Dimensiones --- */
        gap-3                        /* Espaciado compacto en móvil (12px) */
        sm:gap-4                     /* Espaciado intermedio (16px) */
        md:gap-4                     /* Espaciado controlado en tablet */
        lg:gap-6                     /* Espaciado generoso en desktop */
        w-full                       /* Ocupa todo el ancho disponible */
      `}>
        {products.map((p, index) => {
          const isHiddenMobile = !isExpanded && index >= 2;
          const isHiddenTablet = !isExpanded && index >= 3;
          const isHiddenDesktop = !isExpanded && index >= 5;

          return (
            <div
              key={p.prod_id}
              className={`
                /* --- Posición --- */
                w-full                       /* Ocupa el 100% de la celda */
                min-w-0                      /* Previene desbordamiento horizontal */
                flex-col                     /* Disposición vertical */

                /* --- Visibilidad según Breakpoints --- */
                ${isHiddenMobile ? 'hidden' : 'flex'}
                ${isHiddenTablet ? 'md:hidden' : 'md:flex'}
                ${isHiddenDesktop ? 'lg:hidden' : 'lg:flex'}

                /* --- Animación --- */
                animate-in                   /* Animación de entrada nativa */
                fade-in                      /* Desvanecimiento de entrada */
                duration-300                 /* Duración de transición fluida */
              `}
            >
              <ProductCard producto={p} onOpenDetail={onOpenDetail} />
            </div>
          );
        })}
      </div>
    </div>
  );
};