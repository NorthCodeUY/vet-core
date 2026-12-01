/**
 * @fileoverview Sub-sección: Galería interactiva con vista principal y miniaturas.
 * @module pages/productodetalle/sessions/DetalleGallerySession
 */

import React, { useState } from 'react';
import { ChevronLeft, ChevronRight, Camera } from 'lucide-react';

/**
 * Propiedades de `DetalleGallerySession`.
 * @interface DetalleGallerySessionProps
 * @property {Array<{ img_id: number; img_url: string; img_principal?: boolean }>} images - Lista de imágenes del producto.
 * @property {string} productName - Nombre del producto para atributo alt.
 */
interface DetalleGallerySessionProps {
  images: Array<{ img_id: number; img_url: string; img_principal?: boolean }>;
  productName: string;
}

/**
 * Galería interactiva de imágenes de producto (`DetalleGallerySession`).
 * 
 * @component
 * @param {DetalleGallerySessionProps} props - Propiedades de la galería.
 * @returns {JSX.Element}
 */
export const DetalleGallerySession: React.FC<DetalleGallerySessionProps> = ({
  images,
  productName,
}) => {
  const [currentIndex, setCurrentIndex] = useState(0);

  // Fallback seguro si el producto no tiene fotos
  const galleryList = images.length > 0
    ? images
    : [{ img_id: 0, img_url: '/assets/producto_no_disponible.png' }];

  const handleNext = () => {
    setCurrentIndex((prev) => (prev + 1) % galleryList.length);
  };

  const handlePrev = () => {
    setCurrentIndex((prev) => (prev - 1 + galleryList.length) % galleryList.length);
  };

  return (
    <section className={`
      /* --- Posición --- */
      flex                         /* Layout flexible */
      flex-col                     /* Disposición vertical */
      gap-3                        /* Separación entre imagen principal y miniaturas */

      /* --- Dimensiones --- */
      w-full                       /* Ancho total */
    `}>
      {/* Vista Principal de la Imagen */}
      <div className={`
        /* --- Posición --- */
        relative                   /* Contexto para botones y badges absolutos */
        overflow-hidden            /* Oculta desbordes */

        /* --- Dimensiones --- */
        w-full                     /* Ocupa el 100% */
        aspect-square              /* Proporción cuadrada 1:1 (u aspect-[4/5] para moda) */
        rounded-2xl                /* Bordes redondeados */

        /* --- Colores --- */
        bg-vete-soft               /* Fondo neutro de carga */
        border                     /* Habilita borde */
        border-vete-subtle         /* Borde suave institucional */
        shadow-sm                  /* Sombra suave */
      `}>
        <img
          src={galleryList[currentIndex]?.img_url}
          alt={`${productName} - Vista ${currentIndex + 1}`}
          className={`
            /* --- Dimensiones --- */
            w-full                 /* Ancho total */
            h-full                 /* Alto total */

            /* --- Animación --- */
            object-cover           /* Ajuste visual sin deformar */
            transition-opacity     /* Transición de opacidad al cambiar */
            duration-200           /* 200ms de transición */
          `}
        />

        {/* Contador de Fotos */}
        {galleryList.length > 1 && (
          <div className={`
            /* --- Posición --- */
            absolute               /* Flotante */
            top-3                  /* 12px desde arriba */
            left-3                 /* 12px desde la izquierda */
            flex                   /* Layout flexible */
            items-center           /* Centrado vertical */
            gap-1.5                /* Separación icono-texto */

            /* --- Dimensiones --- */
            px-2.5                 /* Padding horizontal */
            py-1                   /* Padding vertical */
            rounded-full           /* Forma redondeada */

            /* --- Colores --- */
            bg-vete-dark/70        /* Fondo oscuro translúcido */
            backdrop-blur-sm       /* Desenfoque */
            text-white             /* Texto en contraste */

            /* --- Texto --- */
            text-xs                /* Tamaño compacto */
            font-bold              /* Grosor 700 */
          `}>
            <Camera size={13} />
            <span>{currentIndex + 1} / {galleryList.length}</span>
          </div>
        )}

        {/* Flechas de Navegación (visibles si hay más de 1 imagen) */}
        {galleryList.length > 1 && (
          <>
            <button
              type="button"
              onClick={handlePrev}
              aria-label="Foto anterior"
              className={`
                /* --- Posición --- */
                absolute           /* Flotante */
                left-2.5           /* A la izquierda */
                top-1/2            /* Centrado vertical */
                -translate-y-1/2   /* Ajuste de eje Y */
                flex               /* Layout flexible */
                items-center       /* Centrado vertical */
                justify-center     /* Centrado horizontal */

                /* --- Dimensiones --- */
                w-9                /* Ancho táctil */
                h-9                /* Alto táctil */
                rounded-full       /* Circular */

                /* --- Colores --- */
                bg-vete-surface/85 /* Superficie semántica */
                backdrop-blur-sm   /* Desenfoque */
                text-vete-base     /* Color de icono */
                shadow-md          /* Elevación */

                /* --- Animación --- */
                transition-transform /* Suavizado */
                active:scale-90    /* Feedback al presionar */
              `}
            >
              <ChevronLeft size={20} />
            </button>

            <button
              type="button"
              onClick={handleNext}
              aria-label="Siguiente foto"
              className={`
                /* --- Posición --- */
                absolute           /* Flotante */
                right-2.5          /* A la derecha */
                top-1/2            /* Centrado vertical */
                -translate-y-1/2   /* Ajuste de eje Y */
                flex               /* Layout flexible */
                items-center       /* Centrado vertical */
                justify-center     /* Centrado horizontal */

                /* --- Dimensiones --- */
                w-9                /* Ancho táctil */
                h-9                /* Alto táctil */
                rounded-full       /* Circular */

                /* --- Colores --- */
                bg-vete-surface/85 /* Superficie semántica */
                backdrop-blur-sm   /* Desenfoque */
                text-vete-base     /* Color de icono */
                shadow-md          /* Elevación */

                /* --- Animación --- */
                transition-transform /* Suavizado */
                active:scale-90    /* Feedback al presionar */
              `}
            >
              <ChevronRight size={20} />
            </button>
          </>
        )}
      </div>

      {/* Miniaturas Inferiores Scrolleables */}
      {galleryList.length > 1 && (
        <div className={`
          /* --- Posición --- */
          flex                     /* Disposición horizontal */
          items-center             /* Alineación central */
          gap-2                    /* Espacio entre miniaturas */
          overflow-x-auto          /* Scroll horizontal */

          /* --- Dimensiones --- */
          w-full                   /* Ancho total */
          pb-1                     /* Espacio para scrollbar si aplica */
        `}>
          {galleryList.map((img, idx) => (
            <button
              key={img.img_id || idx}
              type="button"
              onClick={() => setCurrentIndex(idx)}
              className={`
                /* --- Posición --- */
                relative           /* Posicionamiento */
                overflow-hidden    /* Contención de imagen */
                shrink-0           /* No encoger */

                /* --- Dimensiones --- */
                w-16               /* Ancho miniatura */
                h-16               /* Alto miniatura */
                rounded-xl         /* Borde redondeado */

                /* --- Colores --- */
                bg-vete-soft       /* Fondo de soporte */
                border-2           /* Borde indicador */
                ${idx === currentIndex
                  ? 'border-vete-primary shadow-sm'
                  : 'border-transparent opacity-60 hover:opacity-100'}

                /* --- Animación --- */
                transition-all     /* Transición fluida */
              `}
            >
              <img
                src={img.img_url}
                alt={`Miniatura ${idx + 1}`}
                className={`
                  /* --- Dimensiones --- */
                  w-full           /* Ancho completo */
                  h-full           /* Alto completo */

                  /* --- Estilo --- */
                  object-cover     /* Recorte armónico */
                `}
              />
            </button>
          ))}
        </div>
      )}
    </section>
  );
};