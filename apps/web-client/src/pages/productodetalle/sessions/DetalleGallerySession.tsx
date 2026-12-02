// apps/web-client/src/pages/productodetalle/sessions/DetalleGallerySession.tsx




/*

<!> este se ve espantoso y ademas no se ve la imagen por algun motivo hay que ver porque dejame bien comentado y factorizado

te paso un ejemplo en html de como deberia quedar si me gustaria que antes de darme codiog busquemos animacioens para llegar a algo paresido y que quede bonito 



    <!-- =======================================================================
         SECCIÓN: GALERÍA DE IMÁGENES  
          waro wa lo que quieor para las imagens 
         me gustaria ponerle alguna animacion que me recomiendes pero esta es la forma que me gusta 
         ======================================================================= -->
    <section aria-label="Galería interactiva" class="flex flex-col gap-3">
      
      <!-- Visualizador Principal -->
      <div class="relative w-full aspect-[4/5] rounded-2xl overflow-hidden bg-vete-soft border border-vete-border-subtle/40 shadow-sm">
        <img
          id="main-product-img"
          src="https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&w=800&q=80"
          alt="Buzo Negro Manga Larga"
          class="w-full h-full object-cover transition-opacity duration-200"
        />

        <!-- Contador de Fotografías -->
        <div class="absolute top-3 left-3 px-2.5 py-1 rounded-full bg-vete-dark/75 backdrop-blur-sm text-white text-xs font-bold flex items-center gap-1 shadow-sm">
          <span class="material-symbols-outlined text-[14px]">photo_camera</span>
          <span id="photo-counter">1 / 4</span>
        </div>

        <!-- Botones de Navegación Lateral -->
        <button
          type="button"
          aria-label="Foto anterior"
          onclick="prevPhoto()"
          class="absolute left-2.5 top-1/2 -translate-y-1/2 w-9 h-9 rounded-full bg-white/90 backdrop-blur-sm text-vete-dark shadow-md flex items-center justify-center active:scale-90 transition-transform"
        >
          <span class="material-symbols-outlined text-[20px]">chevron_left</span>
        </button>

        <button
          type="button"
          aria-label="Siguiente foto"
          onclick="nextPhoto()"
          class="absolute right-2.5 top-1/2 -translate-y-1/2 w-9 h-9 rounded-full bg-white/90 backdrop-blur-sm text-vete-dark shadow-md flex items-center justify-center active:scale-90 transition-transform"
        >
          <span class="material-symbols-outlined text-[20px]">chevron_right</span>
        </button>
      </div>

      <!-- Pista Scrolleable de Miniaturas -->
      <div id="thumbs-track" class="flex items-center gap-2 overflow-x-auto pb-1 no-scrollbar">
        <button type="button" onclick="setPhoto(0)" class="thumb-btn relative w-16 h-20 rounded-xl overflow-hidden shrink-0 border-2 border-vete-primary shadow-sm transition-all">
          <img src="https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&w=300&q=80" alt="Vista Frontal" class="w-full h-full object-cover" />
        </button>
        <button type="button" onclick="setPhoto(1)" class="thumb-btn relative w-16 h-20 rounded-xl overflow-hidden shrink-0 border-2 border-transparent opacity-60 hover:opacity-100 transition-all">
          <img src="https://images.unsplash.com/photo-1521572267360-ee0c2909d518?auto=format&fit=crop&w=300&q=80" alt="Vista Trasera" class="w-full h-full object-cover" />
        </button>
        <button type="button" onclick="setPhoto(2)" class="thumb-btn relative w-16 h-20 rounded-xl overflow-hidden shrink-0 border-2 border-transparent opacity-60 hover:opacity-100 transition-all">
          <img src="https://images.unsplash.com/photo-1503342217505-b0a15ec3261c?auto=format&fit=crop&w=300&q=80" alt="Detalle Textura" class="w-full h-full object-cover" />
        </button>
        <button type="button" onclick="setPhoto(3)" class="thumb-btn relative w-16 h-20 rounded-xl overflow-hidden shrink-0 border-2 border-transparent opacity-60 hover:opacity-100 transition-all">
          <img src="https://images.unsplash.com/photo-1509631179647-0177331693ae?auto=format&fit=crop&w=300&q=80" alt="En Modelo" class="w-full h-full object-cover" />
        </button>
      </div>
    </section>


*/







/**
 * @fileoverview Sub-sección: Galería interactiva de imágenes con soporte de transiciones y gestos swipe.
 * 
 * Gestiona el carrusel de fotografías en alta resolución para la ficha de producto.
 * Implementa normalización resiliente de URLs, transiciones fluidas de fundido cruzado,
 * soporte táctil para móviles y selector scrolleable de miniaturas.
 * 
 * @module pages/productodetalle/sessions/DetalleGallerySession
 */

import React, { useState, useRef, useTransition } from 'react';
// --- Iconografía Lucide ---
import { ChevronLeft, ChevronRight, Camera, ImageOff } from 'lucide-react';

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
 * Galería interactiva con miniaturas y micro-animaciones (`DetalleGallerySession`).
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
  // Filtra URLs vacías y asegura al menos un placeholder visible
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
  const [, startTransition] = useTransition();

  // Referencias para gestos swipe táctiles en smartphones
  const touchStartX = useRef<number>(0);
  const touchEndX = useRef<number>(0);

  /* ===========================================================================
     3. HANDLERS DE NAVEGACIÓN ENTRE FOTOGRAFÍAS
     =========================================================================== */
  /**
   * Cambia el índice activo disparando un pulso de animación de fundido cruzado.
   * @param {number} newIndex - Nuevo índice seleccionado.
   */
  const handleSelectPhoto = (newIndex: number) => {
    if (newIndex === currentIndex || isAnimating) return;
    setIsAnimating(true);
    startTransition(() => {
      setCurrentIndex(newIndex);
    });
    // Duración sincronizada con la transición CSS (180ms)
    setTimeout(() => {
      setIsAnimating(false);
    }, 180);
  };

  /**
   * Navega hacia la fotografía anterior con ciclo circular infinito.
   */
  const handlePrev = (e?: React.MouseEvent) => {
    if (e) e.stopPropagation();
    const prev = (currentIndex - 1 + validImages.length) % validImages.length;
    handleSelectPhoto(prev);
  };

  /**
   * Navega hacia la siguiente fotografía con ciclo circular infinito.
   */
  const handleNext = (e?: React.MouseEvent) => {
    if (e) e.stopPropagation();
    const next = (currentIndex + 1) % validImages.length;
    handleSelectPhoto(next);
  };

  /* ===========================================================================
     4. CONTROLADORES DE GESTOS SWIPE (TÁCTIL MÓVIL)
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
    const threshold = 40; // Sensibilidad de 40px para activar el cambio

    if (diffX > threshold) {
      handleNext(); // Arrastre hacia la izquierda -> Siguiente foto
    } else if (diffX < -threshold) {
      handlePrev(); // Arrastre hacia la derecha -> Foto anterior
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
        className={`
          /* --- Posición --- */
          relative                   /* Contexto relativo para botones absolutos */
          flex                       /* Layout flexible */
          items-center               /* Centrado vertical */
          justify-center             /* Centrado horizontal */
          overflow-hidden            /* Oculta esquinas para borde curvo */

          /* --- Dimensiones --- */
          w-full                     /* 100% del contenedor */
          aspect-[4/5]               /* Proporción editorial esbelta de alta costura */
          rounded-2xl                /* Curvatura de bordes semántica */

          /* --- Colores --- */
          bg-vete-soft               /* Fondo de carga sutil institucional */
          border                     /* Habilita trazo perimetral */
          border-vete-border-subtle/50 /* Línea divisoria tenue */
          shadow-sm                  /* Sombra suave */

          /* --- Animación --- */
          select-none                /* Evita selección de imagen al arrastrar */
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
            gap-2                    /* Separación icono-texto */

            /* --- Dimensiones --- */
            w-full                   /* Ancho total */
            h-full                   /* Alto total */
            p-6                      /* Padding interno */

            /* --- Colores --- */
            bg-vete-soft             /* Fondo semántico */
            text-vete-text-muted     /* Color tenue */
          `}>
            <ImageOff size={40} className="opacity-40" />
            <span className={`
              /* --- Texto --- */
              text-xs                /* Tamaño compacto */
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
              object-cover           /* Recorte armónico sin deformación */

              /* --- Animación --- */
              transition-all         /* Transición completa */
              duration-200           /* 200 milisegundos */
              ease-out               /* Curva de desaceleración natural */
              ${isAnimating ? 'opacity-40 scale-95 blur-[2px]' : 'opacity-100 scale-100 blur-0'}
            `}
          />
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
            gap-1.5                  /* Separación icono-número */

            /* --- Dimensiones --- */
            px-3                     /* Padding horizontal */
            py-1                     /* Padding vertical */
            rounded-full             /* Pastilla redondeada */

            /* --- Colores --- */
            bg-vete-dark/80          /* Fondo oscuro translúcido */
            backdrop-blur-md         /* Desenfoque de vidrio esmerilado */
            text-white               /* Texto en contraste absoluto */
            shadow-md                /* Sombra para legibilidad */

            /* --- Texto --- */
            text-xs                  /* Micro-fuente */
            font-bold                /* Negrita */
            tracking-wider           /* Separación entre caracteres */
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
              left-3                 /* 12px de margen */
              top-1/2                /* Centrado vertical */
              -translate-y-1/2       /* Ajuste de eje Y */
              z-10                   /* Superior */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */
              justify-center         /* Centrado horizontal */

              /* --- Dimensiones --- */
              w-9                    /* Ancho ergonómico */
              h-9                    /* Alto ergonómico */
              rounded-full           /* Circular */

              /* --- Colores --- */
              bg-vete-surface/90     /* Superficie clara/oscura según tema */
              backdrop-blur-md       /* Desenfoque de fondo */
              text-vete-text-base    /* Color del icono del tema activo */
              shadow-md              /* Elevación tridimensional */
              border                 /* Borde sutil */
              border-vete-border-subtle/40

              /* --- Animación --- */
              transition-transform   /* Suavizado */
              active:scale-90        /* Feedback elástico */
              hover:scale-105        /* Expansión ligera al posar */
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
              right-3                /* 12px de margen */
              top-1/2                /* Centrado vertical */
              -translate-y-1/2       /* Ajuste de eje Y */
              z-10                   /* Superior */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */
              justify-center         /* Centrado horizontal */

              /* --- Dimensiones --- */
              w-9                    /* Ancho ergonómico */
              h-9                    /* Alto ergonómico */
              rounded-full           /* Circular */

              /* --- Colores --- */
              bg-vete-surface/90     /* Superficie según tema */
              backdrop-blur-md       /* Desenfoque de fondo */
              text-vete-text-base    /* Color del icono */
              shadow-md              /* Elevación tridimensional */
              border                 /* Borde sutil */
              border-vete-border-subtle/40

              /* --- Animación --- */
              transition-transform   /* Suavizado */
              active:scale-90        /* Feedback elástico */
              hover:scale-105        /* Expansión ligera al posar */
            `}
          >
            <ChevronRight size={20} />
          </button>
        )}
      </div>

      {/* =====================================================================
         PISTA SCROLLEABLE DE MINIATURAS (THUMBNAILS SCROLLER)
         ===================================================================== */}
      {hasMultipleImages && (
        <div className={`
          /* --- Posición --- */
          flex                       /* Disposición en fila */
          items-center               /* Alineación vertical */
          gap-2.5                    /* Espacio horizontal entre tarjetas */
          overflow-x-auto            /* Habilita desplazamiento horizontal continuo */

          /* --- Dimensiones --- */
          w-full                     /* Ocupa todo el ancho */
          py-1.5                     /* Margen vertical para no cortar el anillo activo */
          px-0.5                     /* Espacio lateral de resguardo */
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
                  shrink-0                 /* Evita compresión en listas largas */
                  overflow-hidden          /* Contención de bordes */

                  /* --- Dimensiones --- */
                  w-16                     /* Ancho idéntico al prototipo (4rem) */
                  h-20                     /* Alto vertical (5rem) */
                  rounded-xl               /* Curvatura de esquinas */

                  /* --- Colores --- */
                  bg-vete-soft             /* Fondo base neutro */
                  border-2                 /* Grosor del borde */
                  ${isSelected
                    ? 'border-vete-primary shadow-sm ring-2 ring-vete-primary/30 ring-offset-2 scale-105'
                    : 'border-transparent opacity-60 hover:opacity-100 hover:scale-100'
                  }

                  /* --- Animación --- */
                  transition-all           /* Transición fluida de todas las propiedades */
                  duration-200             /* 200 milisegundos */
                  active:scale-95          /* Feedback táctil al tocar */
                `}
              >
                <img
                  src={img.img_url}
                  alt={`Miniatura ${idx + 1}`}
                  className={`
                    /* --- Dimensiones --- */
                    w-full                 /* Ancho completo */
                    h-full                 /* Alto completo */

                    /* --- Estilo --- */
                    object-cover           /* Recorte exacto */
                  `}
                />
              </button>
            );
          })}
        </div>
      )}
    </section>
  );
};

export default DetalleGallerySession;