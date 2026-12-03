// apps/web-client/src/pages/productodetalle/sessions/DetalleGallerySession.tsx

/**
 * @fileoverview Sub-sección: Galería interactiva de imágenes con soporte de transiciones,
 * gestos swipe y Lightbox modal a pantalla completa (Zoom Inmersivo).
 * 
 * @module pages/productodetalle/sessions/DetalleGallerySession
 */

import React, { useState, useRef, useTransition, useEffect } from 'react';
//  Importamos createPortal para el modal a pantalla completa
import { createPortal } from 'react-dom';
// --- Iconografía Lucide ---
//  Agregamos Maximize2 y X para el visor de zoom
import { ChevronLeft, ChevronRight, Camera, ImageOff, Maximize2, X } from 'lucide-react';

/**
 * Contrato de imagen individual consumible por la galería.
 * @interface GalleryImageItem
 * @property {number} [img_id] - Identificador único de la imagen en base de datos.
 * @property {string} img_url - Dirección URL absoluta o relativa de la fotografía.
 * @property {boolean} [img_principal] - Si corresponde a la portada del producto.
 */
export interface GalleryImageItem {
  img_id?: number;
  img_url: string;
  img_principal?: boolean;
}

/**
 * Propiedades del componente `DetalleGallerySession`.
 * @interface DetalleGallerySessionProps
 * @property {GalleryImageItem[]} [images=[]] - Colección de fotografías asociadas al producto.
 * @property {string} productName - Nombre del producto utilizado para textos de accesibilidad alt.
 */
interface DetalleGallerySessionProps {
  images?: GalleryImageItem[];
  productName: string;
}

/**
 * Fallback estático predeterminado para productos sin fotografía cargada.
 */
const DEFAULT_FALLBACK_IMAGE = '/tenant/producto_no_disponible.png';

/**
 * Galería interactiva con miniaturas, micro-animaciones y zoom lightbox (`DetalleGallerySession`).
 * 
 * @component
 * @param {DetalleGallerySessionProps} props - Propiedades de configuración.
 * @returns {JSX.Element}
 */
export const DetalleGallerySession: React.FC<DetalleGallerySessionProps> = ({
  images = [],
  productName,
}) => {
  /* ===========================================================================
     1. NORMALIZACIÓN Y RESILIENCIA DE FOTOGRAFÍAS
     =========================================================================== */
  const validImages: GalleryImageItem[] = React.useMemo(() => {
    const filtered = (images || []).filter((img) => img && typeof img.img_url === 'string' && img.img_url.trim() !== '');
    if (filtered.length > 0) return filtered;
    return [{ img_id: 0, img_url: DEFAULT_FALLBACK_IMAGE, img_principal: true }];
  }, [images]);

  /* ===========================================================================
     2. ESTADOS LOCALES Y TRANSICIONES VISUALES
     =========================================================================== */
  const [currentIndex, setCurrentIndex] = useState<number>(0);
  const [isAnimating, setIsAnimating] = useState<boolean>(false);
  const [imageError, setImageError] = useState<Record<number, boolean>>({});
  //  Estado para el visor de zoom a pantalla completa
  const [isZoomOpen, setIsZoomOpen] = useState<boolean>(false);
  const [, startTransition] = useTransition();

  // Referencias para gestos swipe táctiles en smartphones
  const touchStartX = useRef<number>(0);
  const touchEndX = useRef<number>(0);

  /* ===========================================================================
     3. CONTROL DE TECLA ESCAPE PARA EL LIGHTBOX
     =========================================================================== */
  useEffect(() => {
    if (!isZoomOpen) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setIsZoomOpen(false);
      if (e.key === 'ArrowRight') handleNext();
      if (e.key === 'ArrowLeft') handlePrev();
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isZoomOpen, currentIndex, validImages.length]);

  /* ===========================================================================
     4. HANDLERS DE NAVEGACIÓN ENTRE FOTOGRAFÍAS
     =========================================================================== */
  const handleSelectPhoto = (newIndex: number) => {
    if (newIndex === currentIndex || isAnimating) return;
    setIsAnimating(true);
    startTransition(() => {
      setCurrentIndex(newIndex);
    });
    setTimeout(() => {
      setIsAnimating(false);
    }, 180);
  };

  const handlePrev = (e?: React.MouseEvent) => {
    if (e) e.stopPropagation();
    const prev = (currentIndex - 1 + validImages.length) % validImages.length;
    handleSelectPhoto(prev);
  };

  const handleNext = (e?: React.MouseEvent) => {
    if (e) e.stopPropagation();
    const next = (currentIndex + 1) % validImages.length;
    handleSelectPhoto(next);
  };

  /* ===========================================================================
     5. CONTROLADORES DE GESTOS SWIPE (TÁCTIL MÓVIL)
     =========================================================================== */
  const handleTouchStart = (e: React.TouchEvent) => {
    touchStartX.current = e.targetTouches[0].clientX;
  };

  const handleTouchMove = (e: React.TouchEvent) => {
    touchEndX.current = e.targetTouches[0].clientX;
  };

  const handleTouchEnd = () => {
    if (!touchStartX.current || !touchEndX.current) return;
    const diffX = touchStartX.current - touchEndX.current;
    const threshold = 40;

    if (diffX > threshold) {
      handleNext();
    } else if (diffX < -threshold) {
      handlePrev();
    }

    touchStartX.current = 0;
    touchEndX.current = 0;
  };

  const currentPhoto = validImages[currentIndex] || validImages[0];
  const hasMultipleImages = validImages.length > 1;

  return (
    <section aria-label="Galería interactiva" className={`
      /* --- Posición --- */
      flex                         /* Layout flexible */
      flex-col                     /* Disposición en columna */
      gap-3                        /* Separación entre visor principal y miniaturas */

      /* --- Dimensiones --- */
      w-full                       /* Ocupa el 100% del ancho */
    `}>
      {/* =====================================================================
         VISUALIZADOR PRINCIPAL DE LA FOTOGRAFÍA
         ===================================================================== */}
      <div
        onTouchStart={handleTouchStart}
        onTouchMove={handleTouchMove}
        onTouchEnd={handleTouchEnd}
        //  Al hacer clic en el contenedor principal se abre el Lightbox
        onClick={() => !imageError[currentIndex] && setIsZoomOpen(true)}
        className={`
          /* --- Posición --- */
          relative                   /* Contexto relativo */
          flex                       /* Layout flexible */
          items-center               /* Centrado vertical */
          justify-center             /* Centrado horizontal */
          overflow-hidden            /* Oculta esquinas */

          /* --- Dimensiones --- */
          w-full                     /* 100% del contenedor */
          aspect-[4/5]               /* Proporción editorial */
          rounded-2xl                /* Curvatura de bordes */

          /* --- Colores --- */
          bg-vete-soft               /* Fondo institucional suave */
          border                     /* Trazo perimetral */
          border-vete-border-subtle/50
          shadow-sm                  /* Sombra suave */

          /* --- Animación --- */
          cursor-zoom-in             /* Cursor indicador de zoom */
          select-none                /* Evita selección al arrastrar */
          group                      /* Agrupador para efectos de hover */
        `}
      >
        {/* Imagen Activa con Fallback de Error */}
        {imageError[currentIndex] ? (
          <div className={`
            /* --- Posición --- */
            flex                     /* Flexible */
            flex-col                 /* Columna */
            items-center             /* Centrado */
            justify-center           /* Centrado */
            gap-2                    /* Separación */

            /* --- Dimensiones --- */
            w-full                   /* Ancho total */
            h-full                   /* Alto total */
            p-6                      /* Padding */

            /* --- Colores --- */
            bg-vete-soft             /* Fondo */
            text-vete-text-muted     /* Color tenue */
          `}>
            <ImageOff size={40} className="opacity-40" />
            <span className={`
              /* --- Texto --- */
              text-xs                /* Tamaño */
              font-semibold          /* Grosor 600 */
              text-center            /* Centrado */
            `}>
              Imagen no disponible
            </span>
          </div>
        ) : (
          <img
            key={currentPhoto.img_url}
            src={currentPhoto.img_url}
            alt={`${productName} - Vista ${currentIndex + 1}`}
            onError={() => setImageError((prev) => ({ ...prev, [currentIndex]: true }))}
            className={`
              /* --- Dimensiones --- */
              w-full                 /* Ocupa todo el ancho */
              h-full                 /* Ocupa todo el alto */

              /* --- Estilo --- */
              object-cover           /* Recorte sin deformación */

              /* --- Animación --- */
              transition-all         /* Transición completa */
              duration-200           /* 200ms */
              ease-out               /* Desaceleración natural */
              ${isAnimating ? 'opacity-40 scale-95 blur-[2px]' : 'opacity-100 scale-100 blur-0'}
            `}
          />
        )}

        {/* Botón flotante indicador de Zoom (Top-Right) */}
        {!imageError[currentIndex] && (
          <div className={`
            /* --- Posición --- */
            absolute                 /* Flotante */
            top-3                    /* 12px desde arriba */
            right-3                  /* 12px desde la derecha */
            z-10                     /* Sobre la foto */
            flex                     /* Flexible */
            items-center             /* Centrado */
            justify-center           /* Centrado */

            /* --- Dimensiones --- */
            w-8                      /* Ancho */
            h-8                      /* Alto */
            rounded-full             /* Circular */

            /* --- Colores --- */
            bg-vete-dark/70          /* Fondo oscuro translúcido */
            backdrop-blur-sm         /* Blur suave */
            text-white               /* Icono blanco */

            /* --- Animación --- */
            transition-transform     /* Suavizado */
            group-hover:scale-110    /* Expansión en hover */
          `}>
            <Maximize2 size={15} />
          </div>
        )}

        {/* Contador Flotante de Fotos (Top-Left) */}
        {hasMultipleImages && (
          <div className={`
            /* --- Posición --- */
            absolute                 /* Anclado flotante */
            top-3                    /* 12px desde arriba */
            left-3                   /* 12px desde la izquierda */
            z-10                     /* Sobre la imagen */
            flex                     /* Flexible */
            items-center             /* Centrado */
            gap-1.5                  /* Separación */

            /* --- Dimensiones --- */
            px-3                     /* Padding horizontal */
            py-1                     /* Padding vertical */
            rounded-full             /* Pastilla redondeada */

            /* --- Colores --- */
            bg-vete-dark/80          /* Fondo oscuro */
            backdrop-blur-md         /* Blur */
            text-white               /* Texto blanco */
            shadow-md                /* Sombra */

            /* --- Texto --- */
            text-xs                  /* Micro-fuente */
            font-bold                /* Negrita */
            tracking-wider           /* Espaciado */
          `}>
            <Camera size={13} />
            <span>{currentIndex + 1} / {validImages.length}</span>
          </div>
        )}

        {/* Flecha Izquierda (Anterior) */}
        {hasMultipleImages && (
          <button
            type="button"
            onClick={handlePrev}
            aria-label="Foto anterior"
            className={`
              /* --- Posición --- */
              absolute               /* Anclado a la izquierda */
              left-3                 /* Margen */
              top-1/2                /* Centrado vertical */
              -translate-y-1/2       /* Eje Y */
              z-10                   /* Superior */
              flex                   /* Flexible */
              items-center           /* Centrado */
              justify-center         /* Centrado */

              /* --- Dimensiones --- */
              w-9                    /* Tamaño */
              h-9                    /* Tamaño */
              rounded-full           /* Circular */

              /* --- Colores --- */
              bg-vete-surface/90     /* Superficie */
              backdrop-blur-md       /* Blur */
              text-vete-text-base    /* Color icono */
              shadow-md              /* Sombra */
              border                 /* Borde tenue */
              border-vete-border-subtle/40

              /* --- Animación --- */
              transition-transform   /* Suavizado */
              active:scale-90        /* Feedback */
              hover:scale-105        /* Expansión */
            `}
          >
            <ChevronLeft size={20} />
          </button>
        )}

        {/* Flecha Derecha (Siguiente) */}
        {hasMultipleImages && (
          <button
            type="button"
            onClick={handleNext}
            aria-label="Siguiente foto"
            className={`
              /* --- Posición --- */
              absolute               /* Anclado a la derecha */
              right-3                /* Margen */
              top-1/2                /* Centrado vertical */
              -translate-y-1/2       /* Eje Y */
              z-10                   /* Superior */
              flex                   /* Flexible */
              items-center           /* Centrado */
              justify-center         /* Centrado */

              /* --- Dimensiones --- */
              w-9                    /* Tamaño */
              h-9                    /* Tamaño */
              rounded-full           /* Circular */

              /* --- Colores --- */
              bg-vete-surface/90     /* Superficie */
              backdrop-blur-md       /* Blur */
              text-vete-text-base    /* Color icono */
              shadow-md              /* Sombra */
              border                 /* Borde tenue */
              border-vete-border-subtle/40

              /* --- Animación --- */
              transition-transform   /* Suavizado */
              active:scale-90        /* Feedback */
              hover:scale-105        /* Expansión */
            `}
          >
            <ChevronRight size={20} />
          </button>
        )}
      </div>

      {/* =====================================================================
         PISTA SCROLLEABLE DE MINIATURAS
         ===================================================================== */}
      {hasMultipleImages && (
        <div className={`
          /* --- Posición --- */
          flex                       /* Disposición en fila */
          items-center               /* Alineación vertical */
          gap-2.5                    /* Espacio horizontal */
          overflow-x-auto            /* Scroll horizontal */

          /* --- Dimensiones --- */
          w-full                     /* Ancho completo */
          py-1.5                     /* Margen vertical */
          px-0.5                     /* Margen lateral */
        `}>
          {validImages.map((img, idx) => {
            const isSelected = idx === currentIndex;

            return (
              <button
                key={img.img_id || idx}
                type="button"
                onClick={() => handleSelectPhoto(idx)}
                aria-label={`Ver fotografía ${idx + 1}`}
                className={`
                  /* --- Posición --- */
                  relative                 /* Contenedor relativo */
                  shrink-0                 /* No comprimir */
                  overflow-hidden          /* Contención de bordes */

                  /* --- Dimensiones --- */
                  w-16                     /* Ancho 4rem */
                  h-20                     /* Alto 5rem */
                  rounded-xl               /* Curvatura */

                  /* --- Colores --- */
                  bg-vete-soft             /* Fondo neutro */
                  border-2                 /* Grosor de borde */
                  ${isSelected
                    ? 'border-vete-primary shadow-sm ring-2 ring-vete-primary/30 ring-offset-2 scale-105'
                    : 'border-transparent opacity-60 hover:opacity-100 hover:scale-100'
                  }

                  /* --- Animación --- */
                  transition-all           /* Transición fluida */
                  duration-200             /* 200ms */
                  active:scale-95          /* Feedback */
                `}
              >
                <img
                  src={img.img_url}
                  alt={`Miniatura ${idx + 1}`}
                  className={`
                    /* --- Dimensiones --- */
                    w-full                 /* Ancho total */
                    h-full                 /* Alto total */

                    /* --- Estilo --- */
                    object-cover           /* Recorte armónico */
                  `}
                />
              </button>
            );
          })}
        </div>
      )}

      {/* =====================================================================
         LIGHTBOX MODAL: ZOOM A PANTALLA COMPLETA (createPortal)
         ===================================================================== */}
      {/*  Montado en document.body con z-[300] para superar cualquier elemento */}
      {isZoomOpen && createPortal(
        <div
          role="dialog"
          aria-modal="true"
          onClick={() => setIsZoomOpen(false)}
          className={`
            /* --- Posición --- */
            fixed                    /* Fijo sobre toda la ventana */
            inset-0                  /* Top, Right, Bottom, Left en 0 */
            z-[300]                  /* Nivel superior absoluto */
            flex                     /* Flexible */
            flex-col                 /* Disposición en columna */
            items-center             /* Centrado horizontal */
            justify-center           /* Centrado vertical */
            p-4                      /* Padding perimetral */

            /* --- Colores --- */
            bg-black/95              /* Fondo casi negro para destacar la imagen */
            backdrop-blur-lg         /* Blur intenso del fondo */

            /* --- Animación --- */
            animate-in               /* Entrada animada */
            fade-in                  /* Desvanecimiento */
            duration-200             /* 200ms */
            select-none              /* Evita selecciones indeseadas */
          `}
        >
          {/* Barra Superior del Lightbox: Título, Contador y Botón Cerrar (X) */}
          <div
            onClick={(e) => e.stopPropagation()}
            className={`
              /* --- Posición --- */
              absolute               /* Anclado arriba */
              top-4                  /* 16px del techo */
              left-4                 /* 16px de la izquierda */
              right-4                /* 16px de la derecha */
              z-20                   /* Frente */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */
              justify-between        /* Distribución a los extremos */

              /* --- Dimensiones --- */
              max-w-5xl              /* Ancho contenido */
              mx-auto                /* Centrado */
            `}
          >
            {/* Contador de fotos */}
            <span className={`
              /* --- Dimensiones --- */
              px-3.5                 /* Padding horizontal */
              py-1.5                 /* Padding vertical */
              rounded-full           /* Circular */

              /* --- Colores --- */
              bg-white/10            /* Blanco translúcido */
              text-white             /* Texto blanco */
              border                 /* Borde sutil */
              border-white/20

              /* --- Texto --- */
              text-xs                /* Micro-fuente */
              font-bold              /* Negrita */
              tracking-wider         /* Espaciado */
            `}>
              {currentIndex + 1} / {validImages.length}
            </span>

            {/* Botón de Cierre Destacado (X) */}
            <button
              type="button"
              onClick={() => setIsZoomOpen(false)}
              aria-label="Cerrar imagen ampliada"
              className={`
                /* --- Posición --- */
                flex                 /* Flexible */
                items-center         /* Centrado */
                justify-center       /* Centrado */

                /* --- Dimensiones --- */
                w-11                 /* 44px táctil */
                h-11                 /* 44px táctil */
                rounded-full         /* Circular */

                /* --- Colores --- */
                bg-white/10          /* Fondo translúcido */
                hover:bg-red-500     /* Rojo al pasar el cursor */
                text-white           /* Icono blanco */
                border               /* Borde tenue */
                border-white/20

                /* --- Animación --- */
                transition-all       /* Suavizado */
                active:scale-95      /* Feedback */
              `}
            >
              <X size={24} />
            </button>
          </div>

          {/* Contenedor Central de la Imagen Ampliada */}
          <div
            onClick={(e) => e.stopPropagation()}
            onTouchStart={handleTouchStart}
            onTouchMove={handleTouchMove}
            onTouchEnd={handleTouchEnd}
            className={`
              /* --- Posición --- */
              relative               /* Contexto */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */
              justify-center         /* Centrado horizontal */

              /* --- Dimensiones --- */
              w-full                 /* 100% disponible */
              h-full                 /* 100% disponible */
              max-w-4xl              /* Límite desktop */
              max-h-[82vh]           /* 82% del alto de ventana */
            `}
          >
            <img
              src={currentPhoto.img_url}
              alt={`${productName} - Vista ampliada ${currentIndex + 1}`}
              className={`
                /* --- Dimensiones --- */
                w-full               /* Ancho adaptativo */
                h-full               /* Alto adaptativo */

                /* --- Estilo --- */
                object-contain       /* Muestra la prenda completa sin recortar nada */

                /* --- Animación --- */
                animate-in           /* Entrada suave */
                zoom-in-95           /* Micro-zoom de apertura */
                duration-200         /* 200ms */
              `}
            />

            {/* Flecha Izquierda Lightbox */}
            {hasMultipleImages && (
              <button
                type="button"
                onClick={handlePrev}
                aria-label="Foto anterior"
                className={`
                  /* --- Posición --- */
                  absolute           /* Anclado a la izquierda */
                  left-2             /* 8px */
                  top-1/2            /* Centrado */
                  -translate-y-1/2   /* Ajuste Y */
                  z-20               /* Frente */
                  flex               /* Flexible */
                  items-center       /* Centrado */
                  justify-center     /* Centrado */

                  /* --- Dimensiones --- */
                  w-12               /* Ancho ergonómico */
                  h-12               /* Alto ergonómico */
                  rounded-full       /* Circular */

                  /* --- Colores --- */
                  bg-black/60        /* Oscuro */
                  hover:bg-black/90  /* Más oscuro en hover */
                  text-white         /* Icono blanco */
                  border             /* Borde */
                  border-white/20

                  /* --- Animación --- */
                  transition-transform /* Suavizado */
                  active:scale-90    /* Feedback */
                `}
              >
                <ChevronLeft size={28} />
              </button>
            )}

            {/* Flecha Derecha Lightbox */}
            {hasMultipleImages && (
              <button
                type="button"
                onClick={handleNext}
                aria-label="Siguiente foto"
                className={`
                  /* --- Posición --- */
                  absolute           /* Anclado a la derecha */
                  right-2            /* 8px */
                  top-1/2            /* Centrado */
                  -translate-y-1/2   /* Ajuste Y */
                  z-20               /* Frente */
                  flex               /* Flexible */
                  items-center       /* Centrado */
                  justify-center     /* Centrado */

                  /* --- Dimensiones --- */
                  w-12               /* Ancho ergonómico */
                  h-12               /* Alto ergonómico */
                  rounded-full       /* Circular */

                  /* --- Colores --- */
                  bg-black/60        /* Oscuro */
                  hover:bg-black/90  /* Más oscuro en hover */
                  text-white         /* Icono blanco */
                  border             /* Borde */
                  border-white/20

                  /* --- Animación --- */
                  transition-transform /* Suavizado */
                  active:scale-90    /* Feedback */
                `}
              >
                <ChevronRight size={28} />
              </button>
            )}
          </div>
        </div>,
        document.body
      )}
    </section>
  );
};

export default DetalleGallerySession;